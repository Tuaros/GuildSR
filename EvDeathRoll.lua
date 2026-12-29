-- GuildSR - death roll (event)
-- Hráči pri stole sa striedajú: prvý /roll 1000, ďalší /roll do posledného čísla. Kto hodí 1, vypadáva.
-- Posledný pri stole vyhráva stôl; víťazi stolov hrajú finálový stôl.
-- data = { buyin, size, split = { win, second, bank }, paid = { [meno] = zlato },
--          tables = { { p = { mená }, cur = index, last = 1000, out = { [meno] = true }, win = meno, at = čas ťahu, hist = { "Meno 342" } } },
--          final = { ... ako stôl }, second = meno }
-- Ťahy kontroluje addon hosta (vidí /roll hráčov v raide alebo partii) a posiela stav ostatným.
local ADDON, ns = ...
local E = ns.Events
local DR = {}
E.DeathRoll = DR

local START = 1000
local TURN = 30 -- sekúnd na ťah

local function D(e) return type(e.data) == "table" and e.data or {} end

local function Update(e, fn)
    local d = ns.DeepCopy(D(e))
    fn(d)
    return ns:DoOp({ op = "evset", id = e.id, data = d })
end

local function Alive(t)
    local n = 0
    for _, p in ipairs(t.p or {}) do if not (t.out or {})[p] then n = n + 1 end end
    return n
end

-- ďalší hráč, ktorý ešte nevypadol
local function Next(t)
    local n = #(t.p or {})
    if n == 0 then return end
    local i = t.cur or 1
    for _ = 1, n do
        i = i % n + 1
        if not (t.out or {})[t.p[i]] then t.cur = i return end
    end
end

local function NewTable(players)
    return { p = players, cur = 1, last = START, out = {}, hist = {}, at = ns.Now() }
end

-- rozdelí prihlásených (a tých, čo zaplatili) do stolov po 4-5 hráčoch, náhodne
function DR:MakeTables(e)
    local d = D(e)
    local list = E:Joined(e)
    if (tonumber(d.buyin) or 0) > 0 then
        local paid = {}
        for _, n in ipairs(list) do if (tonumber((d.paid or {})[n]) or 0) >= tonumber(d.buyin) then paid[#paid + 1] = n end end
        list = paid
    end
    if #list < 2 then ns:Print("At least 2 players are needed" .. ((tonumber(d.buyin) or 0) > 0 and " (signed up and paid the buy-in)" or "") .. ".", "important") return end
    for i = #list, 2, -1 do
        local j = math.random(1, i)
        list[i], list[j] = list[j], list[i]
    end
    local size = math.max(3, math.min(8, tonumber(d.size) or 5))
    local nt = math.max(1, math.ceil(#list / size))
    local tables = {}
    for i = 1, nt do tables[i] = {} end
    for i, n in ipairs(list) do table.insert(tables[(i - 1) % nt + 1], n) end
    Update(e, function(dd)
        dd.tables = {}
        for i, p in ipairs(tables) do dd.tables[i] = NewTable(p) end
        dd.final, dd.second = nil, nil
        if nt == 1 then dd.final = dd.tables[1] dd.tables = {} end
    end)
    if e.status == "planned" then ns:DoOp({ op = "evset", id = e.id, status = "live" }) end
    if E.Chat then
        local parts = {}
        local dd = D(E:Get(e.id) or e)
        for i, t in ipairs(dd.tables or {}) do parts[#parts + 1] = "T" .. i .. ": " .. table.concat(t.p, ", ") end
        if dd.final then parts[1] = "Final: " .. table.concat(dd.final.p, ", ") end
        local msg = "[GSR] " .. e.title .. " - " .. table.concat(parts, " | ")
        if #msg > 250 then msg = msg:sub(1, 247) .. "..." end
        E.Chat(msg, ns.Comm and ns.Comm.GroupChannel and ns.Comm:GroupChannel() or "GUILD")
    end
end

-- stôl, kde je teraz na ťahu tento hráč
local function TableOf(d, name)
    local all = {}
    for i, t in ipairs(d.tables or {}) do all[#all + 1] = { t = t, i = i } end
    if d.final then all[#all + 1] = { t = d.final, i = 0 } end
    for _, x in ipairs(all) do
        local t = x.t
        if not t.win and t.p[t.cur or 1] and ns.SameName(t.p[t.cur or 1], name) then return t, x.i end
    end
end

-- po víťazovi stola: finále, keď majú víťaza všetky stoly
local function AfterWin(d)
    if d.final then return end
    local wins = {}
    for _, t in ipairs(d.tables or {}) do
        if not t.win then return end
        wins[#wins + 1] = t.win
    end
    if #wins >= 2 then d.final = NewTable(wins) elseif #wins == 1 then d.final = { p = wins, win = wins[1], out = {}, hist = {} } end
end

-- platný hod: (meno, číslo, max) -> zmeny stola
function DR:ApplyRoll(e, name, roll, hi)
    local d = ns.DeepCopy(D(e))
    local t, ti = TableOf(d, name)
    if not t then return false end
    if hi ~= (t.last or START) then return false end
    t.hist = t.hist or {}
    table.insert(t.hist, name .. " " .. roll .. " (1-" .. hi .. ")")
    while #t.hist > 6 do table.remove(t.hist, 1) end
    if roll == 1 then
        t.out = t.out or {}
        t.out[name] = true
        t.last = START -- stôl začína znova od 1000 bez neho
        if Alive(t) <= 1 then
            for _, p in ipairs(t.p) do if not t.out[p] then t.win = p end end
            -- vo finále: kto vypadol posledný, je druhý
            if ti == 0 then d.second = name end
        end
    else
        t.last = roll
    end
    if not t.win then Next(t) end
    t.at = ns.Now()
    if ti ~= 0 then AfterWin(d) end
    ns:DoOp({ op = "evset", id = e.id, data = d })
    return true, t
end

-- host: hráč na ťahu vypadáva (nehodil včas)
function DR:Skip(e, ti)
    Update(e, function(d)
        local t = ti == 0 and d.final or (d.tables or {})[ti]
        if not t or t.win then return end
        local name = t.p[t.cur or 1]
        t.out = t.out or {}
        t.out[name] = true
        t.hist = t.hist or {}
        table.insert(t.hist, name .. " - out (no roll in time)")
        while #t.hist > 6 do table.remove(t.hist, 1) end
        t.last = START
        if Alive(t) <= 1 then
            for _, p in ipairs(t.p) do if not t.out[p] then t.win = p end end
            if ti == 0 then d.second = name end
        else Next(t) end
        t.at = ns.Now()
        if ti ~= 0 then AfterWin(d) end
    end)
end

-- addon hosta sleduje /roll hráčov
ns:On("CHAT_MSG_SYSTEM", function(msg)
    if type(msg) ~= "string" or ns.IsSecret(msg) or not ns.ParseRoll then return end
    local name, roll, lo, hi = ns.ParseRoll(msg)
    if not name or lo ~= 1 then return end
    local me = ns.PlayerName()
    for _, e in pairs(E:State().events) do
        if type(e) == "table" and e.kind == "deathroll" and e.status == "live" and e.host and ns.SameName(e.host, me) then
            local ok, t = DR:ApplyRoll(e, name, roll, hi)
            if ok and t then
                local ch = ns.Comm and ns.Comm.GroupChannel and ns.Comm:GroupChannel()
                if roll == 1 and ch and E.Chat then
                    local txt = "[GSR] " .. name .. " rolled 1 and is out" .. (t.win and (" - " .. t.win .. " wins the table!") or ".")
                    E.Chat(txt, ch)
                end
                return
            end
        end
    end
end)

-- vklad: trade zlata hostovi
E.GoldTakers.deathroll = {
    takes = function(e) return (tonumber(D(e).buyin) or 0) > 0 and not D(e).tables and not D(e).final end,
    add = function(e, who, gold)
        if Update(e, function(d)
            d.paid = type(d.paid) == "table" and d.paid or {}
            d.paid[who] = (tonumber(d.paid[who]) or 0) + gold
        end) then
            ns:Print(string.format("Death roll %s: %s paid %d g.", e.title, who, gold), "important")
            if not E:IsJoined(e, who) then ns:DoOp({ op = "evjoin", id = e.id, name = who }) end
        end
    end,
}

function DR:Pot(e)
    local pot = 0
    for _, g in pairs(type(D(e).paid) == "table" and D(e).paid or {}) do pot = pot + (tonumber(g) or 0) end
    return pot
end

function DR:Finish(e)
    local d = D(e)
    local w = d.final and d.final.win
    if not w then
        ns.UI.W.Confirm("The final table has no winner yet. Finish " .. e.title .. " without a winner?", function()
            ns:DoOp({ op = "evresult", id = e.id, results = {}, owed = {}, finish = true })
        end)
        return
    end
    local res, owed = E:BuildResults(e, w, d.second)
    local sp = type(d.split) == "table" and d.split or {}
    local pot = self:Pot(e)
    local g1 = math.floor(pot * (tonumber(sp.win) or 0) / 100)
    local g2 = math.floor(pot * (tonumber(sp.second) or 0) / 100)
    if g1 > 0 then owed[w] = { g = g1 } end
    if d.second and g2 > 0 then owed[d.second] = { g = g2 } end
    ns:DoOp({ op = "evresult", id = e.id, results = res, owed = owed, finish = true })
end

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local UI = ns.UI
local W = UI.W
local C = W.C

local function Field(parent, label, w, x, y, ph)
    local l = W.Label(parent, label, "GameFontHighlightSmall", C.muted)
    l:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local e = W.EditBox(parent, w, ph)
    e:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -4)
    e:SetHeight(24)
    return e
end

local function TableText(t, title)
    if not t then return "" end
    local lines = { W.HEX.muted .. title .. "|r" .. (t.win and (W.HEX.green .. "  winner: " .. t.win .. "|r") or ("  " .. W.HEX.yellow .. "/roll " .. (t.last or START) .. "|r")) }
    for i, p in ipairs(t.p or {}) do
        local s
        if (t.out or {})[p] then s = W.HEX.muted .. p .. " - out|r"
        elseif t.win == p then s = W.HEX.green .. p .. " - won|r"
        elseif i == (t.cur or 1) and not t.win then
            local left = TURN - (ns.Now() - (tonumber(t.at) or ns.Now()))
            s = W.HEX.yellow .. "> " .. p .. "  your turn" .. (left >= 0 and (" · " .. left .. " s") or " · late") .. "|r"
        else s = E.ColoredName(p) .. W.HEX.muted .. " - waiting|r" end
        lines[#lines + 1] = s
    end
    if t.hist and #t.hist > 0 then lines[#lines + 1] = W.HEX.muted .. "last: " .. t.hist[#t.hist] .. "|r" end
    return table.concat(lines, "\n")
end

E.KindUI.deathroll = {
    desc = "Tables of 4-5 players roll down from 1000; whoever rolls 1 is out. Table winners meet at the final table.",
    SetupBuild = function(f)
        local o = {}
        o.buyin = Field(f, "Buy-in (gold traded to the host, 0 = free)", 120, 0, 0, "20")
        o.size = Field(f, "Players per table", 60, 0, -48, "5")
        o.win = Field(f, "Winner % of the pot", 54, 0, -96, "70")
        o.second = Field(f, "2nd %", 54, 120, -96, "20")
        o.bank = Field(f, "Guild bank %", 54, 200, -96, "10")
        local rules = W.Label(f, "Rules (the host's addon keeps track):\n1. The first player at a table types /roll 1000.\n2. The next one rolls up to the last number (e.g. /roll 342).\n3. Whoever rolls 1 is out; the table starts again from 1000 without them.\n4. 30 s per turn - the host can put a slow player out. A roll by the wrong player or with the wrong range doesn't count.\n5. The last player left wins the table and goes to the final table.\n\nThe host must be in the same raid or party as the players to see their rolls.", "GameFontHighlightSmall", C.muted)
        rules:SetPoint("TOPLEFT", f, "TOPLEFT", 320, 0)
        rules:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        rules:SetJustifyH("LEFT")
        rules:SetSpacing(2)
        function o:Load(d)
            d = d or {}
            self.buyin:SetText(tostring(d.buyin or 0))
            self.size:SetText(tostring(d.size or 5))
            local sp = type(d.split) == "table" and d.split or {}
            self.win:SetText(tostring(sp.win or 70))
            self.second:SetText(tostring(sp.second or 20))
            self.bank:SetText(tostring(sp.bank or 10))
        end
        function o:Get()
            local function n(b, lo, hi, def) local v = tonumber(strtrim(b:GetText() or "")) if not v then return def end return math.max(lo, math.min(hi, math.floor(v))) end
            local win, second, bank = n(self.win, 0, 100, 70), n(self.second, 0, 100, 20), n(self.bank, 0, 100, 10)
            if win + second + bank > 100 then return nil, "The pot split adds up to more than 100 %." end
            return { buyin = n(self.buyin, 0, 100000, 0), size = n(self.size, 3, 8, 5), split = { win = win, second = second, bank = bank } }
        end
        return o
    end,
    Stats = function(e)
        local d = D(e)
        local nt = #(d.tables or {})
        return { { "PLAYERS", tostring(#E:Joined(e)) }, { "POT", DR:Pot(e) .. " g" .. ((tonumber(d.buyin) or 0) > 0 and (W.HEX.muted .. "  (buy-in " .. d.buyin .. " g)|r") or "") },
            { "STAGE", d.final and (d.final.win and ("won by " .. d.final.win) or "final table") or (nt > 0 and (nt .. " tables") or "sign-ups") } }
    end,
    DetailBuild = function(f)
        local o = { cols = {} }
        for i = 1, 4 do
            local c = CreateFrame("Frame", nil, f)
            W.Skin(c, { 0.106, 0.133, 0.188, 1 }, false)
            c:SetSize(10, 150)
            c.text = W.Label(c, "", "GameFontHighlightSmall", C.text)
            c.text:SetPoint("TOPLEFT", c, "TOPLEFT", 10, -8)
            c.text:SetPoint("RIGHT", c, "RIGHT", -8, 0)
            c.text:SetJustifyH("LEFT")
            c.text:SetSpacing(3)
            c.skip = W.Btn(c, "Out", 44, nil, "danger", 20)
            c.skip:SetPoint("TOPRIGHT", c, "TOPRIGHT", -6, -6)
            W.Tip(c.skip, "Out", "The player on turn didn't roll in time - put them out.")
            o.cols[i] = c
        end
        o.more = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        o.make = W.Btn(f, "Make tables", 120, nil, "primary", 26)
        o.make:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 2)
        W.Tip(o.make, "Make tables", "Shuffles everyone who signed up (and paid the buy-in) into tables of 4-5 and posts them to the raid. Then the first player at each table types /roll 1000.")
        o.info = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        o.info:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 6)
        o.info:SetPoint("RIGHT", o.make, "LEFT", -12, 0)
        o.info:SetJustifyH("LEFT")
        function o:Refresh(e)
            local d = D(e)
            local edit = E:CanEdit(e)
            local live = e.status ~= "done" and e.status ~= "cancelled"
            local boxes = {}
            for i, t in ipairs(d.tables or {}) do boxes[#boxes + 1] = { t = t, title = "TABLE " .. i, i = i } end
            if d.final then boxes[#boxes + 1] = { t = d.final, title = "FINAL TABLE", i = 0 } end
            local w = f:GetWidth() or 600
            local shown = math.min(4, #boxes)
            -- najviac 4 stoly naraz: finále a nedohrané majú prednosť
            if #boxes > 4 then
                table.sort(boxes, function(a, b)
                    local fa, fb = a.i == 0 and 0 or (a.t.win and 2 or 1), b.i == 0 and 0 or (b.t.win and 2 or 1)
                    if fa ~= fb then return fa < fb end
                    return a.i < b.i
                end)
            end
            local cw = shown > 0 and math.floor((w - (shown - 1) * 8) / shown) or w
            for i, c in ipairs(o.cols) do
                local b = boxes[i]
                c:SetShown(b ~= nil and i <= 4)
                if b then
                    c:ClearAllPoints()
                    c:SetPoint("TOPLEFT", f, "TOPLEFT", (i - 1) * (cw + 8), 0)
                    c:SetWidth(cw)
                    c:SetHeight(math.max(110, 40 + #(b.t.p or {}) * 16))
                    c.text:SetText(TableText(b.t, b.title))
                    c.skip:SetShown(edit and live and not b.t.win)
                    c.skip:SetScript("OnClick", function() DR:Skip(e, b.i) end)
                end
            end
            o.more:SetText(#boxes > 4 and (W.HEX.muted .. (#boxes - 4) .. " finished table(s) not shown|r") or "")
            local hasTables = #boxes > 0
            o.make:SetShown(edit and live and not hasTables)
            o.make:SetScript("OnClick", function() DR:MakeTables(e) end)
            local paid = {}
            for n, g in pairs(type(d.paid) == "table" and d.paid or {}) do paid[#paid + 1] = n .. " " .. g .. " g" end
            local info
            if not hasTables then
                info = "Signed up: " .. #E:Joined(e) .. ((tonumber(d.buyin) or 0) > 0 and (". Buy-in " .. d.buyin .. " g - trade it to " .. (e.host or "the host") .. (#paid > 0 and (". Paid: " .. table.concat(paid, ", ")) or "") ) or "") .. "."
            elseif d.final and d.final.win then
                info = W.HEX.green .. d.final.win .. " wins!|r" .. (d.second and ("  2nd: " .. d.second) or "") .. (edit and live and "  Press Finish to give the points and prize." or "")
            else
                info = "Whose turn it is shows in yellow. A roll by the wrong player or with the wrong range doesn't count."
            end
            o.info:SetText(info)
        end
        return o
    end,
    Finish = function(e) DR:Finish(e) end,
}

-- odpočet ťahu: obnoviť detail raz za sekundu, kým beží death roll
local acc = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, el)
    acc = acc + el
    if acc < 1 then return end
    acc = 0
    local UI2 = ns.UI
    if not (UI2 and UI2.frame and UI2.frame:IsShown() and UI2.page == "events" and UI2.evView == "list") then return end
    local e = UI2.EvSelected and UI2:EvSelected()
    if e and e.kind == "deathroll" and e.status == "live" then UI2:EvRefreshDetail() end
end)
