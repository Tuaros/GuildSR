-- GuildSR - tombola (event)
-- data = { price, max, from, split = { win, bank, second }, src = { raid, ontime, bench, flask, wbuff, events, manual },
--          bought = { [meno] = zlato }, manual = { [meno] = { n, why } }, draw = { ticket, winner, total }, draw2 = {...} }
-- Kúpené tikety (trade zlata hostovi) sú vždy zapnuté. Ostatné zdroje si host zapne / vypne.
local ADDON, ns = ...
local E = ns.Events
local R = {}
E.Raffle = R

R.SOURCES = {
    { key = "raid", label = "Raid attendance", detail = "+1 ticket per guild raid you were Present (or Late) at", def = true },
    { key = "ontime", label = "On time", detail = "+1 more ticket when you came on time (Present, not Late)", def = true },
    { key = "bench", label = "Bench", detail = "+1 ticket when you were on the bench", def = true },
    { key = "flask", label = "Flask at the ready check", detail = "+1 ticket per raid when the raid lead's buff overview showed your flask", def = true },
    { key = "wbuff", label = "World buffs at the ready check", detail = "+1 ticket per world buff (Onyxia, Rend, Songflower...), at most 2 per raid", def = false },
    { key = "events", label = "Other guild events", detail = "+1 ticket for each other finished guild event you took part in", def = true },
    { key = "manual", label = "Given by the host", detail = "The host adds tickets by hand with a reason, e.g. a gift to the guild bank or helping a guildmate", def = true },
}

local function D(e) return type(e.data) == "table" and e.data or {} end

-- Tikety každého hráča: { name, total, first, last, parts = { bought, raid, ontime, ... } }, súčet, pot
function R:Tickets(e)
    local d = D(e)
    local src = type(d.src) == "table" and d.src or {}
    local price = tonumber(d.price) or 0
    local from = tonumber(d.from) or tonumber(e.createdAt) or 0
    local to = (e.status == "done" and tonumber(e.endedAt)) or math.max(tonumber(e.date) or 0, ns.Now())
    local rows = {}
    local function add(n, k, v)
        if not n or not v or v <= 0 then return end
        local r = rows[n] or { name = n, parts = {}, total = 0 }
        r.parts[k] = (r.parts[k] or 0) + v
        rows[n] = r
    end
    local pot = 0
    for n, g in pairs(type(d.bought) == "table" and d.bought or {}) do
        g = tonumber(g) or 0
        pot = pot + g
        if price > 0 then add(n, "bought", math.floor(g / price)) end
    end
    local st = ns:S()
    for _, r in pairs(st.raids or {}) do
        local rd = (ns.RaidDate and ns.RaidDate(r)) or r.date or 0
        if type(r) == "table" and rd >= from and rd <= to then
            for n, a in pairs(type(r.attendance) == "table" and r.attendance or {}) do
                if (a == "present" or a == "late") and src.raid then add(n, "raid", 1) end
                if a == "present" and src.ontime then add(n, "ontime", 1) end
                if a == "bench" and src.bench then add(n, "bench", 1) end
            end
            for n, b in pairs(type(r.rcb) == "table" and r.rcb or {}) do
                if type(b) == "table" then
                    if b.f == 1 and src.flask then add(n, "flask", 1) end
                    if src.wbuff then add(n, "wbuff", math.min(2, tonumber(b.w) or 0)) end
                end
            end
        end
    end
    if src.events then
        for _, o in pairs(E:State().events) do
            local od = tonumber(o.date) or 0
            if type(o) == "table" and o.id ~= e.id and o.kind ~= "raffle" and o.status == "done" and od >= from and od <= to then
                local seen = {}
                for n in pairs(type(o.results) == "table" and o.results or {}) do seen[n] = true end
                for n, j in pairs(type(o.joined) == "table" and o.joined or {}) do if type(j) == "table" and not j.out then seen[n] = true end end
                for n in pairs(seen) do add(n, "events", 1) end
            end
        end
    end
    if src.manual then
        for n, m in pairs(type(d.manual) == "table" and d.manual or {}) do
            if type(m) == "table" then add(n, "manual", tonumber(m.n) or 0) end
        end
    end
    local max = tonumber(d.max) or 0
    local list = {}
    for _, r in pairs(rows) do
        local t = 0
        for _, v in pairs(r.parts) do t = t + v end
        if max > 0 then t = math.min(t, max) end
        r.total = t
        if t > 0 then list[#list + 1] = r end
    end
    -- čísla tiketov: podľa mena (každý vidí rovnaké poradie)
    table.sort(list, function(a, b) return a.name < b.name end)
    local n = 0
    for _, r in ipairs(list) do
        r.first = n + 1
        n = n + r.total
        r.last = n
    end
    return list, n, pot
end

function R:Owner(list, ticket)
    for _, r in ipairs(list) do if ticket >= r.first and ticket <= r.last then return r.name end end
end

local function PartsText(p)
    local names = { bought = "bought", raid = "raids", ontime = "on time", bench = "bench", flask = "flask", wbuff = "world buffs", events = "events", manual = "host" }
    local out = {}
    for _, k in ipairs({ "bought", "raid", "ontime", "bench", "flask", "wbuff", "events", "manual" }) do
        if p[k] then out[#out + 1] = p[k] .. " " .. names[k] end
    end
    return table.concat(out, ", ")
end
R.PartsText = PartsText

-- zmena dát tomboly (host): kópia, úprava, poslať
local function Update(e, fn)
    local d = ns.DeepCopy(D(e))
    fn(d)
    return ns:DoOp({ op = "evset", id = e.id, data = d })
end
R.Update = Update

-- zlato od trade-u
E.GoldTakers.raffle = {
    takes = function(e) return (tonumber(D(e).price) or 0) > 0 and not D(e).draw end,
    add = function(e, who, gold)
        if Update(e, function(d)
            d.bought = type(d.bought) == "table" and d.bought or {}
            d.bought[who] = (tonumber(d.bought[who]) or 0) + gold
        end) then
            local price = math.max(1, tonumber(D(e).price) or 1)
            local n = math.floor((tonumber(D(e).bought[who]) or 0) / price)
            local max = tonumber(D(e).max) or 0
            ns:Print(string.format("Raffle %s: %s paid %d g - %d g in total = %d bought ticket(s)%s.", e.title, who, gold, tonumber(D(e).bought[who]) or 0, n,
                (max > 0 and n > max) and (" (only " .. max .. " count, the limit per player)") or ""), "important")
        end
    end,
}

---------------------------------------------------------------------------
-- Žrebovanie: host napíše /roll 1-N (addon to urobí), hra vyberie číslo tiketu a všetci ho vidia
---------------------------------------------------------------------------
local pending
function R:Draw(e, second)
    local list, total = self:Tickets(e)
    if total == 0 then ns:Print("No tickets yet.", "important") return end
    if second then
        -- 2. miesto: bez tiketov víťaza
        local w = D(e).draw and D(e).draw.winner
        local rest = {}
        for _, r in ipairs(list) do if r.name ~= w then rest[#rest + 1] = { name = r.name, total = r.total } end end
        local n = 0
        for _, r in ipairs(rest) do r.first = n + 1 n = n + r.total r.last = n end
        if n == 0 then ns:Print("Nobody else has tickets.", "important") return end
        list, total = rest, n
    end
    pending = { id = e.id, total = total, list = list, second = second, t = GetTime() }
    if RandomRoll then RandomRoll(1, total) end
end

ns:On("CHAT_MSG_SYSTEM", function(msg)
    if not pending or type(msg) ~= "string" or ns.IsSecret(msg) or not ns.ParseRoll then return end
    local name, roll, lo, hi = ns.ParseRoll(msg)
    if not name or not ns.SameName(name, ns.PlayerName()) or lo ~= 1 or hi ~= pending.total then return end
    local p = pending
    pending = nil
    if GetTime() - p.t > 30 then return end
    local e = E:Get(p.id)
    if not e then return end
    local winner = R:Owner(p.list, roll)
    if not winner then return end
    Update(e, function(d)
        local rec = { ticket = roll, winner = winner, total = p.total, at = ns.Now() }
        if p.second then d.draw2 = rec else d.draw = rec end
    end)
    local msg2 = string.format("[GSR] %s: ticket #%d of %d - %s %s!", e.title, roll, p.total, winner, p.second and "takes 2nd place" or "wins")
    if E.Chat then E.Chat(msg2, "GUILD") end
end)

-- výsledky: všetci s tiketmi +body za účasť, víťaz / 2. miesto, zlato podľa rozdelenia potu
function R:Finish(e)
    local d = D(e)
    if not d.draw then
        ns.UI.W.Confirm("Nobody has been drawn yet. Finish " .. e.title .. " without a winner?", function()
            ns:DoOp({ op = "evresult", id = e.id, results = {}, owed = {}, finish = true })
        end)
        return
    end
    local list, _, pot = self:Tickets(e)
    local pts = e.pts or {}
    local res, owed = {}, {}
    for _, r in ipairs(list) do res[r.name] = { pts = tonumber(pts.join) or 0 } end
    local split = type(d.split) == "table" and d.split or {}
    local w = d.draw.winner
    res[w] = res[w] or { pts = 0 }
    res[w].pts = res[w].pts + (tonumber(pts.win) or 0)
    res[w].place = 1
    local g1 = math.floor(pot * (tonumber(split.win) or 0) / 100)
    if g1 > 0 then owed[w] = { g = g1 } end
    if d.draw2 and d.draw2.winner and d.draw2.winner ~= w then
        local s = d.draw2.winner
        res[s] = res[s] or { pts = 0 }
        res[s].pts = res[s].pts + (tonumber(pts.second) or 0)
        res[s].place = 2
        local g2 = math.floor(pot * (tonumber(split.second) or 0) / 100)
        if g2 > 0 then owed[s] = { g = g2 } end
    end
    ns:DoOp({ op = "evresult", id = e.id, results = res, owed = owed, finish = true })
end

---------------------------------------------------------------------------
-- UI: nastavenie a detail
---------------------------------------------------------------------------
local UI = ns.UI
local W = UI.W
local C = W.C

local function Toggle(parent, label, detail)
    local b = W.Btn(parent, "", 44, nil, nil, 20)
    b.lbl = W.Label(parent, label, "GameFontHighlight", C.text)
    b.lbl:SetPoint("LEFT", b, "RIGHT", 10, 6)
    b.det = W.Label(parent, detail, "GameFontHighlightSmall", C.muted)
    b.det:SetPoint("TOPLEFT", b.lbl, "BOTTOMLEFT", 0, -2)
    b.det:SetWidth(440)
    b.det:SetJustifyH("LEFT")
    b.det:SetWordWrap(false)
    function b:Set(on)
        self.on = on and true or false
        self:SetText(self.on and "On" or "Off")
        W.SetActive(self, self.on)
    end
    b:SetScript("OnClick", function(self) self:Set(not self.on) end)
    return b
end

local function Field(parent, label, w, x, y, ph)
    local l = W.Label(parent, label, "GameFontHighlightSmall", C.muted)
    l:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local e = W.EditBox(parent, w, ph)
    e:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -4)
    e:SetHeight(24)
    return e
end

E.KindUI.raffle = {
    desc = "Tickets from raids, events, buffs or gold traded to the host. The draw is a /roll everyone sees.",
    SetupBuild = function(f)
        local o = {}
        o.price = Field(f, "Ticket price (gold, 0 = no bought tickets)", 120, 0, 0, "10")
        o.max = Field(f, "Max tickets per player (0 = no limit)", 120, 0, -48, "20")
        o.from = Field(f, "Free tickets from (dd.mm.)", 120, 0, -96, "today")
        o.win = Field(f, "Winner % of the gold", 54, 0, -144, "70")
        o.second = Field(f, "2nd %", 54, 120, -144, "0")
        o.bank = Field(f, "Guild bank %", 54, 200, -144, "30")
        W.Tip(o.price, "Ticket price", "Players trade the gold to the host. The host's addon counts every trade by itself - nobody types anything.")
        local cap = W.Caption(f, "FREE TICKETS FROM (EACH ONE ON OR OFF)")
        cap:SetPoint("TOPLEFT", f, "TOPLEFT", 300, 0)
        o.toggles = {}
        for i, s in ipairs(R.SOURCES) do
            local t = Toggle(f, s.label, s.detail)
            t:SetPoint("TOPLEFT", f, "TOPLEFT", 300, -18 - (i - 1) * 34)
            o.toggles[s.key] = t
        end
        function o:Load(d)
            d = d or {}
            self.price:SetText(tostring(d.price or 10))
            self.max:SetText(tostring(d.max or 0))
            self.from:SetText(d.from and date("%d.%m.", d.from) or "")
            local sp = type(d.split) == "table" and d.split or {}
            self.win:SetText(tostring(sp.win or 70))
            self.second:SetText(tostring(sp.second or 0))
            self.bank:SetText(tostring(sp.bank or 30))
            local src = type(d.src) == "table" and d.src or nil
            for _, s in ipairs(R.SOURCES) do
                local on = s.def
                if src then on = src[s.key] and true or false end
                self.toggles[s.key]:Set(on)
            end
        end
        function o:Get()
            local function n(b, lo, hi) local v = tonumber(strtrim(b:GetText() or "")) if not v then return nil end return math.max(lo, math.min(hi, math.floor(v))) end
            local price, max = n(self.price, 0, 100000) or 0, n(self.max, 0, 10000) or 0
            local win, second, bank = n(self.win, 0, 100) or 0, n(self.second, 0, 100) or 0, n(self.bank, 0, 100) or 0
            if win + second + bank > 100 then return nil, "The gold split adds up to more than 100 %." end
            local fromTxt = strtrim(self.from:GetText() or "")
            local from = UI:ParseRaidDate(fromTxt ~= "" and fromTxt or date("%d.%m."), "00:00")
            if not from then return nil, "Free tickets from: write the date as dd.mm." end
            if from > ns.Now() + 86400 then from = from - 365 * 86400 end -- napr. 28.12. v januári = minulý rok
            local src = {}
            for _, s in ipairs(R.SOURCES) do src[s.key] = self.toggles[s.key].on or nil end
            return { price = price, max = max, from = from, split = { win = win, second = second, bank = bank }, src = src }
        end
        return o
    end,
    Stats = function(e)
        local _, total, pot = R:Tickets(e)
        local sp = type(D(e).split) == "table" and D(e).split or {}
        return { { "POT", pot .. " g" }, { "TICKETS", tostring(total) },
            { "PRIZE", (e.prize and e.prize ~= "" and (e.prize .. " · ") or "") .. "winner " .. (sp.win or 0) .. "%" .. ((tonumber(sp.second) or 0) > 0 and (" · 2nd " .. sp.second .. "%") or "") } }
    end,
    DetailBuild = function(f)
        local o = {}
        o.cap = W.Caption(f, "TICKETS")
        o.cap:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        o.list = W.CreateList(f, { { w = 140 }, { w = 260 }, { w = 110, align = "RIGHT" } }, 6, 24)
        o.list.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -18)
        o.list.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 64)
        o.result = W.Label(f, "", "GameFontHighlight", C.text)
        o.result:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 40)
        o.result:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        o.result:SetJustifyH("LEFT")
        o.info = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        o.info:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 6)
        o.info:SetPoint("RIGHT", f, "RIGHT", -330, 0)
        o.info:SetJustifyH("LEFT")
        o.draw = W.Btn(f, "Draw winner", 120, nil, "primary", 26)
        o.draw:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 2)
        W.Tip(o.draw, "Draw", "Your addon types /roll 1-N for you. The server's roll picks the ticket, everyone sees it in chat, and the winner is posted to guild chat.")
        o.add = W.Btn(f, "Add tickets...", 110, nil, nil, 26)
        o.add:SetPoint("RIGHT", o.draw, "LEFT", -6, 0)
        W.Tip(o.add, "Add tickets", "Give a player tickets by hand, with a reason (e.g. a gift to the guild bank). Everyone sees the reason.")
        o.gold = W.Btn(f, "Gold paid...", 96, nil, nil, 26)
        o.gold:SetPoint("RIGHT", o.add, "LEFT", -6, 0)
        W.Tip(o.gold, "Gold paid", "Trades are counted by themselves. Use this only for gold paid another way (mail, or before you had GuildSR).")
        function o:Refresh(e)
            local d = D(e)
            local list, total = R:Tickets(e)
            local data = { { header = true, noIcon = true, cols = { "PLAYER", "WHY", "TICKETS" } } }
            local me = ns.PlayerName()
            for _, r in ipairs(list) do
                local why = PartsText(r.parts)
                local m = type(d.manual) == "table" and d.manual[r.name]
                data[#data + 1] = { noIcon = true, cols = { E.ColoredName(r.name), W.HEX.muted .. why .. "|r",
                    r.total .. (r.total > 0 and (W.HEX.muted .. "  #" .. r.first .. (r.last > r.first and ("-" .. r.last) or "") .. "|r") or "") },
                    tip = (m and m.why) and ("Host: " .. m.why) or nil }
                if ns.SameName(r.name, me) then data[#data].cols[1] = data[#data].cols[1] .. W.HEX.green .. " (you)|r" end
            end
            if #list == 0 then data[2] = { noIcon = true, wide = true, cols = { W.HEX.muted .. "No tickets yet." .. ((tonumber(d.price) or 0) > 0 and (" Trade " .. d.price .. " g to " .. (e.host or "the host") .. " for a ticket.") or "") .. "|r" } } end
            o.list:SetData(data)
            local txt = ""
            if d.draw then txt = "Winner: " .. E.ColoredName(d.draw.winner) .. W.HEX.muted .. "  (ticket #" .. d.draw.ticket .. " of " .. d.draw.total .. ")|r" end
            if d.draw2 then txt = txt .. "    2nd: " .. E.ColoredName(d.draw2.winner) .. W.HEX.muted .. " (#" .. d.draw2.ticket .. ")|r" end
            o.result:SetText(txt)
            local fromTxt = d.from and date("%d.%m.", d.from) or "-"
            o.info:SetText(((tonumber(d.price) or 0) > 0 and ("1 ticket = " .. d.price .. " g, trade it to " .. (e.host or "the host") .. ". ") or "") .. "Free tickets count from " .. fromTxt .. ((tonumber(d.max) or 0) > 0 and (", max " .. d.max .. " per player") or "") .. ".")
            local edit = E:CanEdit(e)
            local live = e.status ~= "done" and e.status ~= "cancelled"
            local sp = type(d.split) == "table" and d.split or {}
            local needSecond = d.draw and not d.draw2 and (tonumber(sp.second) or 0) > 0
            o.draw:SetShown(edit and live and (not d.draw or needSecond))
            o.draw:SetText(needSecond and "Draw 2nd place" or "Draw winner")
            o.draw:SetScript("OnClick", function() R:Draw(e, needSecond) end)
            o.add:SetShown(edit and live)
            o.add:SetScript("OnClick", function()
                W.Ask("Tickets by hand: name, number, reason (e.g. Belad 2 gift to the guild bank):", "", function(txt)
                    local n, num, why = strtrim(txt or ""):match("^(%S+)%s+(%-?%d+)%s*(.*)$")
                    if not n then ns:Print("Write it as: Name 2 reason", "important") return end
                    Update(e, function(dd)
                        dd.manual = type(dd.manual) == "table" and dd.manual or {}
                        local cur = type(dd.manual[ns.Short(n)]) == "table" and dd.manual[ns.Short(n)] or { n = 0 }
                        cur.n = math.max(0, (tonumber(cur.n) or 0) + tonumber(num))
                        cur.why = (why ~= "" and why) or cur.why
                        dd.manual[ns.Short(n)] = cur.n > 0 and cur or nil
                    end)
                end)
            end)
            o.gold:SetShown(edit and live and (tonumber(d.price) or 0) > 0)
            o.gold:SetScript("OnClick", function()
                W.Ask("Gold paid another way: name and gold (e.g. Belad 20):", "", function(txt)
                    local n, g = strtrim(txt or ""):match("^(%S+)%s+(%-?%d+)$")
                    if not n then ns:Print("Write it as: Name 20", "important") return end
                    Update(e, function(dd)
                        dd.bought = type(dd.bought) == "table" and dd.bought or {}
                        local v = math.max(0, (tonumber(dd.bought[ns.Short(n)]) or 0) + tonumber(g))
                        dd.bought[ns.Short(n)] = v > 0 and v or nil
                    end)
                end)
            end)
        end
        return o
    end,
    Finish = function(e) R:Finish(e) end,
}
