-- GuildSR - duel cup (event): vyraďovací pavúk
-- data = { rounds = { { { a, b, w }, ... }, ... } }  (w = víťaz zápasu; b = nil -> voľný postup)
-- Víťaza zápasu zapíše addon hosta zo systémovej správy hry o dueli (keď je host nablízku),
-- alebo ho host nastaví ručne.
local ADDON, ns = ...
local E = ns.Events
local DU = {}
E.Duel = DU

local function D(e) return type(e.data) == "table" and e.data or {} end
local function Update(e, fn)
    local d = ns.DeepCopy(D(e))
    fn(d)
    return ns:DoOp({ op = "evset", id = e.id, data = d })
end

-- pavúk z prihlásených: náhodné poradie, doplnené voľnými postupmi do mocniny 2
function DU:MakeBracket(e)
    local list = E:Joined(e)
    if #list < 2 then ns:Print("At least 2 players must sign up.", "important") return end
    for i = #list, 2, -1 do local j = math.random(1, i) list[i], list[j] = list[j], list[i] end
    local size = 2
    while size < #list do size = size * 2 end
    local slots = {}
    -- voľné postupy rozdeliť (každý zápas má najviac jedno prázdne miesto)
    local byes = size - #list
    local idx = 1
    for m = 1, size / 2 do
        local a = list[idx] idx = idx + 1
        local b
        if byes > 0 then byes = byes - 1 else b = list[idx] idx = idx + 1 end
        slots[#slots + 1] = { a = a, b = b, w = (b == nil) and a or nil }
    end
    Update(e, function(d) d.rounds = { slots } DU.Advance(d) end)
    if e.status == "planned" then ns:DoOp({ op = "evset", id = e.id, status = "live" }) end
end

-- keď má celé kolo víťazov, vytvorí ďalšie kolo
function DU.Advance(d)
    while true do
        local r = d.rounds[#d.rounds]
        if not r or #r <= 1 then return end
        for _, m in ipairs(r) do if not m.w then return end end
        local nxt = {}
        for i = 1, #r, 2 do
            local m = { a = r[i].w, b = r[i + 1] and r[i + 1].w or nil }
            if not m.b then m.w = m.a end
            nxt[#nxt + 1] = m
        end
        d.rounds[#d.rounds + 1] = nxt
    end
end

function DU.Champion(d)
    local r = d.rounds and d.rounds[#d.rounds]
    if r and #r == 1 and r[1].w then
        local m = r[1]
        return m.w, (m.w == m.a) and m.b or m.a
    end
end

-- zápas, v ktorom hrajú títo dvaja (v poslednom kole bez víťaza)
local function FindMatch(d, x, y)
    for ri = #(d.rounds or {}), 1, -1 do
        for mi, m in ipairs(d.rounds[ri]) do
            if not m.w and m.a and m.b and ((ns.SameName(m.a, x) and ns.SameName(m.b, y)) or (ns.SameName(m.a, y) and ns.SameName(m.b, x))) then
                return ri, mi, m
            end
        end
    end
end

function DU:SetWinner(e, ri, mi, name)
    Update(e, function(d)
        local m = d.rounds[ri] and d.rounds[ri][mi]
        if not m then return end
        m.w = name
        -- zmena v staršom kole: neskoršie kolá od neho preč (pavúk sa prepočíta)
        for i = #d.rounds, ri + 1, -1 do d.rounds[i] = nil end
        DU.Advance(d)
    end)
end

-- "%1$s has defeated %2$s in a duel" / "%2$s has fled from %1$s in a duel" v jazyku klienta
local function Pattern(fmt)
    if not fmt then return nil end
    local order = {}
    local p = fmt:gsub("%%(%d)%$s", function(n) order[#order + 1] = tonumber(n) return "\001" end)
    if #order == 0 then
        local i = 0
        p = p:gsub("%%s", function() i = i + 1 order[#order + 1] = i return "\001" end)
    end
    p = p:gsub("([%(%)%.%+%-%*%?%[%]%^%$%%])", "%%%1"):gsub("\001", "(.+)")
    return "^" .. p .. "$", order
end
local pats
local function ParseDuel(msg)
    if not pats then
        pats = {}
        local function str(v, def) return type(v) == "string" and v or def end
        for _, g in ipairs({ str(DUEL_WINNER_KNOCKOUT, "%1$s has defeated %2$s in a duel"), str(DUEL_WINNER_RETREAT, "%2$s has fled from %1$s in a duel") }) do
            local p, o = Pattern(g)
            if p then pats[#pats + 1] = { p = p, o = o } end
        end
    end
    for _, x in ipairs(pats) do
        local c = { msg:match(x.p) }
        if #c == 2 then
            local v = {}
            for i, n in ipairs(x.o) do v[n] = c[i] end
            return ns.Short(v[1]), ns.Short(v[2]) -- víťaz, porazený
        end
    end
end
DU.ParseDuel = ParseDuel

ns:On("CHAT_MSG_SYSTEM", function(msg)
    if type(msg) ~= "string" or ns.IsSecret(msg) then return end
    local win, lose = ParseDuel(msg)
    if not win or not lose then return end
    local me = ns.PlayerName()
    for _, e in pairs(E:State().events) do
        if type(e) == "table" and e.kind == "duel" and e.status == "live" and e.host and ns.SameName(e.host, me) then
            local ri, mi, m = FindMatch(D(e), win, lose)
            if ri then
                local name = ns.SameName(m.a, win) and m.a or m.b
                DU:SetWinner(e, ri, mi, name)
                local ch = ns.Comm and ns.Comm.GroupChannel and ns.Comm:GroupChannel() or "GUILD"
                if E.Chat then E.Chat("[GSR] " .. e.title .. ": " .. name .. " beats " .. (name == m.a and m.b or m.a) .. ".", ch) end
                return
            end
        end
    end
end)

function DU:Finish(e)
    local champ, second = DU.Champion(D(e))
    if not champ then
        ns.UI.W.Confirm("The final has no winner yet. Finish " .. e.title .. " without a winner?", function()
            ns:DoOp({ op = "evresult", id = e.id, results = {}, owed = {}, finish = true })
        end)
        return
    end
    ns.UI.W.Ask("Gold for " .. champ .. " and " .. (second or "2nd") .. " (e.g. 100 50) - 0 = no gold:", "0", function(txt)
        local g1, g2 = (txt or ""):match("(%d+)%D*(%d*)")
        local res, owed = E:BuildResults(e, champ, second, g1, g2)
        ns:DoOp({ op = "evresult", id = e.id, results = res, owed = owed, finish = true })
    end)
end

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
local UI = ns.UI
local W = UI.W
local C = W.C

local function RoundName(n, total)
    local left = total - n
    if left == 0 then return "FINAL" elseif left == 1 then return "SEMI-FINALS" elseif left == 2 then return "QUARTER-FINALS" end
    return "ROUND " .. n
end

E.KindUI.duel = {
    desc = "Single-elimination bracket. The winner of each duel is read from the game's duel message.",
    Stats = function(e)
        local d = D(e)
        local champ = DU.Champion(d)
        local r = d.rounds and #d.rounds or 0
        local total = (r > 0) and (math.floor(math.log(#d.rounds[1]) / math.log(2) + 0.5) + 1) or 0
        return { { "PLAYERS", tostring(#E:Joined(e)) }, { "ROUND", r > 0 and (champ and "finished" or RoundName(r, total):lower()) or "sign-ups" },
            { "PRIZE", (e.prize and e.prize ~= "") and e.prize or "-" } }
    end,
    DetailBuild = function(f)
        local o = { cols = {} }
        for i = 1, 6 do
            local c = CreateFrame("Frame", nil, f)
            c.cap = W.Caption(c, "")
            c.cap:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
            c.rows = {}
            o.cols[i] = c
        end
        o.make = W.Btn(f, "Make bracket", 120, nil, "primary", 26)
        o.make:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 2)
        W.Tip(o.make, "Make bracket", "Draws the bracket from everyone who signed up (random order, byes if needed). The host's addon then reads each duel result by itself when the host is nearby; or set it with a click.")
        o.info = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        o.info:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 6)
        o.info:SetPoint("RIGHT", o.make, "LEFT", -12, 0)
        o.info:SetJustifyH("LEFT")
        function o:Refresh(e)
            local d = D(e)
            local rounds = d.rounds or {}
            local edit = E:CanEdit(e)
            local live = e.status ~= "done" and e.status ~= "cancelled"
            local total = 1
            if rounds[1] then total = math.floor(math.log(#rounds[1]) / math.log(2) + 0.5) + 1 end
            local nCols = math.min(6, math.max(#rounds, total))
            local w = f:GetWidth() or 600
            local cw = math.floor((w - (nCols - 1) * 8) / math.max(1, nCols))
            for i, c in ipairs(o.cols) do
                local r = rounds[i]
                c:SetShown(i <= nCols and rounds[1] ~= nil)
                if i <= nCols then
                    c:ClearAllPoints()
                    c:SetPoint("TOPLEFT", f, "TOPLEFT", (i - 1) * (cw + 8), 0)
                    c:SetSize(cw, 300)
                    c.cap:SetText(RoundName(i, total))
                    local ms = r or {}
                    local rowH = math.max(30, math.min(46, math.floor(280 / math.max(1, #ms))))
                    for mi, m in ipairs(ms) do
                        local b = c.rows[mi]
                        if not b then
                            b = W.Btn(c, "", cw, nil, nil, 26)
                            b:GetFontString():SetJustifyH("LEFT")
                            b:GetFontString():ClearAllPoints()
                            b:GetFontString():SetPoint("LEFT", 6, 0)
                            b:GetFontString():SetPoint("RIGHT", -6, 0)
                            c.rows[mi] = b
                        end
                        b:SetWidth(cw)
                        b:ClearAllPoints()
                        b:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -16 - (mi - 1) * rowH)
                        local function nm(x)
                            if not x then return W.HEX.muted .. "bye|r" end
                            if m.w == x then return W.HEX.green .. x .. "|r" end
                            if m.w then return W.HEX.muted .. x .. "|r" end
                            return E.ColoredName(x)
                        end
                        b:SetText(nm(m.a) .. W.HEX.muted .. " vs |r" .. nm(m.b))
                        local can = edit and live and m.a and m.b
                        b:SetEnabled(can and true or false)
                        b:SetScript("OnClick", function(btn)
                            UI:ShowMenu(btn, {
                                { text = W.HEX.muted .. "Who won?|r", fn = function() end },
                                { text = E.ColoredName(m.a), fn = function() DU:SetWinner(e, i, mi, m.a) end },
                                { text = E.ColoredName(m.b), fn = function() DU:SetWinner(e, i, mi, m.b) end },
                            })
                        end)
                        b:Show()
                    end
                    for mi = #ms + 1, #c.rows do c.rows[mi]:Hide() end
                end
            end
            o.make:SetShown(edit and live and e.status ~= "planned" and not rounds[1])
            o.make:SetScript("OnClick", function() DU:MakeBracket(e) end)
            local champ, second = DU.Champion(d)
            if champ then o.info:SetText(W.HEX.green .. champ .. " wins the cup!|r  2nd: " .. (second or "-") .. (edit and live and "  Press Finish to give the points and prize." or ""))
            elseif rounds[1] then o.info:SetText("The host's addon reads each duel result from the game's message when the host is nearby. Click a match to set its winner by hand.")
            else o.info:SetText("Signed up: " .. #E:Joined(e) .. ". When everyone is here, the host makes the bracket.") end
        end
        return o
    end,
    Start = function(e) DU:MakeBracket(e) end,
    startLabel = "Make bracket",
    Finish = function(e) DU:Finish(e) end,
}
