-- GuildSR - checkpoint race a lov pokladov (eventy s polohou)
-- Checkpoint race: data = { cps = { { x, y, inst, n } }, r = polomer v yardoch, startAt }
--   e.me[meno] = { i = posledný dosiahnutý checkpoint, s = { [i] = sekundy od štartu } }
-- Lov pokladov:   data = { clues = { { t = hádanka, how = "place" | "trade" | "wave", x, y, inst, r, item } } }
--   e.me[meno] = { i = počet vyriešených stôp, s = { [i] = čas } }
-- Polohu kontroluje addon hráča (iba vonku); trade a /wave zapíše addon hosta.
local ADDON, ns = ...
local E = ns.Events
local CP = {}
E.Checkpoint = CP

local function D(e) return type(e.data) == "table" and e.data or {} end
local function Update(e, fn)
    local d = ns.DeepCopy(D(e))
    fn(d)
    return ns:DoOp({ op = "evset", id = e.id, data = d })
end

-- ďalší krok hráča: musí ísť po poradí
local function NextStep(e, who, op, sender, cur, total)
    local i = tonumber(op.i)
    local done = tonumber(cur.i) or 0
    if not i or i ~= done + 1 or i > total then return nil, "wrong step" end
    local new = ns.DeepCopy(cur)
    new.i = i
    new.s = type(new.s) == "table" and new.s or {}
    local start = tonumber(D(e).startAt) or tonumber(e.startedAt) or ns.OpNow()
    new.s[i] = math.max(0, ns.OpNow() - start)
    return new
end

E.MeCheck.checkpoint = function(e, who, op, sender, cur)
    local d = D(e)
    if not d.startAt or ns.OpNow() < d.startAt - 5 then return nil, "the race hasn't started" end
    return NextStep(e, who, op, sender, cur, #(d.cps or {}))
end

E.MeCheck.treasure = function(e, who, op, sender, cur)
    local d = D(e)
    local i = tonumber(op.i)
    local clue = i and (d.clues or {})[i]
    if not clue then return nil, "no such clue" end
    -- trade a /wave potvrdzuje iba host
    if clue.how ~= "place" and not E:CanEdit(e, sender) then return nil, "the host confirms this clue" end
    return NextStep(e, who, op, sender, cur, #(d.clues or {}))
end

-- poradie: viac krokov, potom kratší čas posledného kroku
function CP:Standings(e, total)
    local list = {}
    for n, m in pairs(type(e.me) == "table" and e.me or {}) do
        local i = tonumber(m.i) or 0
        local t = type(m.s) == "table" and tonumber(m.s[i]) or nil
        list[#list + 1] = { name = n, i = i, time = t or 0, finished = i >= total and total > 0 }
    end
    table.sort(list, function(a, b)
        if a.i ~= b.i then return a.i > b.i end
        if a.time ~= b.time then return a.time < b.time end
        return a.name < b.name
    end)
    return list
end

local function Clock(s)
    s = tonumber(s) or 0
    return string.format("%d:%04.1f", math.floor(s / 60), s % 60)
end
CP.Clock = Clock

---------------------------------------------------------------------------
-- Kontrola polohy (addon hráča), dvakrát za sekundu
---------------------------------------------------------------------------
local reported = {} -- [eventId] = posledný odoslaný krok (aby sa neposielalo dookola)
local acc = 0
local watcher = CreateFrame("Frame")
watcher:SetScript("OnUpdate", function(_, el)
    acc = acc + el
    if acc < 0.5 then return end
    acc = 0
    local x, y, inst
    local me = ns.PlayerName()
    for _, e in pairs(E:State().events) do
        if type(e) == "table" and e.status == "live" and (e.kind == "checkpoint" or e.kind == "treasure") and E:IsJoined(e) then
            local d = D(e)
            local mine = type(e.me) == "table" and e.me[me]
            local done = mine and tonumber(mine.i) or 0
            local target, r
            if e.kind == "checkpoint" then
                if d.startAt and ns.Now() >= d.startAt then target = (d.cps or {})[done + 1] r = tonumber(d.r) or 25 end
            else
                local c = (d.clues or {})[done + 1]
                if c and c.how == "place" then target = c r = tonumber(c.r) or 25 end
            end
            if target and (reported[e.id] or 0) < done + 1 then
                if not x then x, y, inst = E.MyPos() end
                local dist = E.Dist(x, y, inst, tonumber(target.x), tonumber(target.y), target.inst)
                if dist and dist <= r then
                    reported[e.id] = done + 1
                    if ns:DoOp({ op = "evme", id = e.id, i = done + 1 }) then
                        local total = e.kind == "checkpoint" and #(d.cps or {}) or #(d.clues or {})
                        ns:Print(e.kind == "checkpoint" and string.format("Checkpoint %d/%d reached!", done + 1, total)
                            or string.format("Clue %d/%d solved!", done + 1, total), "important")
                        if PlaySound and SOUNDKIT and SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01 then pcall(PlaySound, SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01) end
                    else
                        reported[e.id] = nil
                    end
                end
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Lov pokladov: trade itemu hostovi a /wave na hosta (zapisuje addon hosta)
---------------------------------------------------------------------------
local function HostClue(who, how, item)
    local me = ns.PlayerName()
    for _, e in pairs(E:State().events) do
        if type(e) == "table" and e.kind == "treasure" and e.status == "live" and e.host and ns.SameName(e.host, me) and E:IsJoined(e, who) then
            local d = D(e)
            local m = type(e.me) == "table" and e.me[who]
            local nexti = (m and tonumber(m.i) or 0) + 1
            local c = (d.clues or {})[nexti]
            if c and c.how == how and (how ~= "trade" or (item and c.item and item:lower() == c.item:lower())) then
                if ns:DoOp({ op = "evme", id = e.id, name = who, i = nexti }) then
                    ns:Print("Treasure hunt: " .. who .. " solved clue " .. nexti .. ".", "important")
                end
                return
            end
        end
    end
end
CP.HostClue = HostClue

local tradeWho, tradeItems = nil, {}
ns:On("TRADE_SHOW", function()
    local n = UnitName("NPC")
    tradeWho = (n and not ns.IsSecret(n)) and ns.Short(n) or nil
    wipe(tradeItems)
end)
ns:On("TRADE_ACCEPT_UPDATE", function()
    wipe(tradeItems)
    for i = 1, 6 do
        local name = GetTradeTargetItemInfo and GetTradeTargetItemInfo(i)
        if type(name) == "string" and not ns.IsSecret(name) then tradeItems[#tradeItems + 1] = name end
    end
end)
ns:On("UI_INFO_MESSAGE", function(_, msg)
    if msg ~= ERR_TRADE_COMPLETE or not tradeWho then return end
    local who = tradeWho
    tradeWho = nil
    for _, item in ipairs(tradeItems) do HostClue(who, "trade", item) end
end)
ns:On("CHAT_MSG_TEXT_EMOTE", function(msg, sender)
    if type(msg) ~= "string" or type(sender) ~= "string" or ns.IsSecret(msg) or ns.IsSecret(sender) then return end
    -- "Bob waves at you."
    local wave = msg:lower():find("waves at you")
    if wave then HostClue(ns.Short(sender), "wave") end
end)

local function FinishGeneric(e, list)
    local first = list[1] and list[1].finished and list[1].name
    local second = list[2] and list[2].finished and list[2].name
    ns.UI.W.Ask("1st " .. (first or "-") .. ", 2nd " .. (second or "-") .. " (only those who finished place). Gold for them (e.g. 80 40) - 0 = no gold:", "0", function(txt)
        local g1, g2 = (txt or ""):match("(%d+)%D*(%d*)")
        local res, owed = E:BuildResults(e, first or nil, second or nil, g1, g2)
        local pts = e.pts or {}
        for _, r in ipairs(list) do if not res[r.name] then res[r.name] = { pts = tonumber(pts.join) or 0 } end end
        ns:DoOp({ op = "evresult", id = e.id, results = res, owed = owed, finish = true })
    end)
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

local function PosOrWarn()
    local x, y, inst = E.MyPos()
    if not x then ns:Print("The game doesn't give your position here (dungeons and some places). Go outside.", "important") end
    return x, y, inst
end

-- checkpoint race
E.KindUI.checkpoint = {
    tick = true,
    desc = "The host sets checkpoints where they stand; each racer's addon notices when they reach the next one and records the time.",
    SetupBuild = function(f)
        local o = { cps = {} }
        o.r = Field(f, "Checkpoint radius (yards)", 60, 0, 0, "25")
        local cap = W.Caption(f, "CHECKPOINTS IN ORDER (RIDE THE ROUTE AND ADD EACH WHERE YOU STAND)")
        cap:SetPoint("TOPLEFT", f, "TOPLEFT", 220, 0)
        o.list = W.CreateList(f, { { w = 480 } }, 6, 24)
        o.list.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 220, -18)
        o.list.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 34)
        o.add = W.Btn(f, "Add where I stand", 140, function()
            local x, y, inst = PosOrWarn()
            if not x then return end
            local zone = E.ZoneName() or "?"
            o.cps[#o.cps + 1] = { x = math.floor(x * 10) / 10, y = math.floor(y * 10) / 10, inst = inst, n = zone }
            o:Show()
        end, "primary", 26)
        o.add:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 2)
        function o:Show()
            local data = {}
            for i, c in ipairs(self.cps) do
                data[#data + 1] = { noIcon = true, cols = { (i == 1 and "Start: " or (i == #self.cps and "Finish: " or "")) .. i .. ". " .. (c.n or "?") },
                    btn = { text = "Remove", w = 70, style = "danger", fn = function() table.remove(self.cps, i) self:Show() end } }
            end
            if #data == 0 then data[1] = { noIcon = true, wide = true, cols = { W.HEX.muted .. "No checkpoints yet. Stand at the start and press Add where I stand, then ride to the next one.|r" } } end
            self.list:SetData(data)
        end
        function o:Load(d)
            d = d or {}
            self.r:SetText(tostring(d.r or 25))
            self.cps = ns.DeepCopy(type(d.cps) == "table" and d.cps or {})
            self:Show()
        end
        function o:Get()
            if #self.cps < 2 then return nil, "Add at least 2 checkpoints (start and finish)." end
            local r = tonumber(strtrim(self.r:GetText() or "")) or 25
            return { r = math.max(5, math.min(100, math.floor(r))), cps = self.cps }
        end
        return o
    end,
    startLabel = "Start countdown",
    Start = function(e) E.StartIn(e, 10) if E.Chat then E.Chat("[GSR] " .. e.title .. " starts in 10 seconds!", ns.Comm and ns.Comm:GroupChannel() or "GUILD") end end,
    Stats = function(e)
        local d = D(e)
        local list = CP:Standings(e, #(d.cps or {}))
        local best
        for _, r in ipairs(list) do if r.finished and (not best or r.time < best) then best = r.time end end
        local st = "-"
        if d.startAt then
            local s = ns.Now() - d.startAt
            st = s < 0 and (W.HEX.yellow .. "starts in " .. (-s) .. " s|r") or "running"
        end
        return { { "RACERS", tostring(#E:Joined(e)) }, { "BEST TIME", best and Clock(best) or "-" }, { "START", st } }
    end,
    DetailBuild = function(f)
        local o = {}
        o.list = W.CreateList(f, { { w = 24 }, { w = 200 }, { w = 100, align = "RIGHT" }, { w = 80, align = "RIGHT" }, { w = 90, align = "RIGHT" } }, 6, 26)
        o.list.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        o.list.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 30)
        o.info = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        o.info:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 6)
        o.info:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        o.info:SetJustifyH("LEFT")
        function o:Refresh(e)
            local d = D(e)
            local total = #(d.cps or {})
            local data = { { header = true, noIcon = true, cols = { "#", "RACER", "CHECKPOINTS", "TIME", "STATUS" } } }
            for i, r in ipairs(CP:Standings(e, total)) do
                data[#data + 1] = { noIcon = true, cols = { tostring(i), E.ColoredName(r.name), r.i .. " / " .. total, Clock(r.time), r.finished and (W.HEX.green .. "finished|r") or "racing" } }
            end
            if #data == 1 then data[2] = { noIcon = true, wide = true, cols = { W.HEX.muted .. "Signed up: " .. #E:Joined(e) .. ". Times show here when the race runs.|r" } } end
            o.list:SetData(data)
            local names = {}
            for i, c in ipairs(d.cps or {}) do names[#names + 1] = i .. ". " .. (c.n or "?") end
            o.info:SetText("Route: " .. table.concat(names, "  >  ") .. "  ·  radius " .. (d.r or 25) .. " yd. Racers need GuildSR; outdoor zones only.")
        end
        return o
    end,
    Finish = function(e) FinishGeneric(e, CP:Standings(e, #(D(e).cps or {}))) end,
}

-- lov pokladov
local HOW = { place = "go to the spot", trade = "trade the host an item", wave = "/wave at the host" }
E.KindUI.treasure = {
    desc = "Riddles; each clue unlocks when the player reaches the spot, trades the host an item or waves at the host. First to solve the last one wins.",
    SetupBuild = function(f)
        local o = { clues = {} }
        local cap = W.Caption(f, "CLUES IN ORDER (PLAYERS SEE ONLY THE ONE THEY'RE ON)")
        cap:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        o.list = W.CreateList(f, { { w = 660 } }, 6, 24)
        o.list.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -18)
        o.list.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 34)
        local function addClue(how)
            local q = how == "trade" and "Riddle | item name to trade, e.g.  Hand me a Copper Ore | Copper Ore"
                or (how == "place" and "Riddle for this spot (you must stand there now), e.g.  Under the waterfall the trolls call sacred" or "Riddle (the player waves at you), e.g.  Say hello to the host")
            W.Ask(q, "", function(txt)
                txt = strtrim((txt or ""):gsub("||", "|"))
                if txt == "" then return end
                local c = { how = how }
                if how == "trade" then
                    local t, item = txt:match("^(.-)%s*|%s*(.+)$")
                    if not t then ns:Print("Write: riddle | item name", "important") return end
                    c.t, c.item = t, strtrim(item)
                else
                    c.t = txt
                end
                if how == "place" then
                    local x, y, inst = PosOrWarn()
                    if not x then return end
                    c.x, c.y, c.inst, c.r = math.floor(x * 10) / 10, math.floor(y * 10) / 10, inst, 25
                end
                o.clues[#o.clues + 1] = c
                o:Show()
            end)
        end
        o.addW = W.Btn(f, "Add: /wave", 100, function() addClue("wave") end, nil, 26)
        o.addW:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 2)
        o.addT = W.Btn(f, "Add: trade item", 120, function() addClue("trade") end, nil, 26)
        o.addT:SetPoint("RIGHT", o.addW, "LEFT", -6, 0)
        o.addP = W.Btn(f, "Add: this spot", 120, function() addClue("place") end, "primary", 26)
        o.addP:SetPoint("RIGHT", o.addT, "LEFT", -6, 0)
        function o:Show()
            local data = {}
            for i, c in ipairs(self.clues) do
                data[#data + 1] = { noIcon = true, cols = { i .. ". " .. (c.t or "") .. W.HEX.muted .. "  (" .. HOW[c.how] .. (c.item and (": " .. c.item) or "") .. ")|r" },
                    btn = { text = "Remove", w = 70, style = "danger", fn = function() table.remove(self.clues, i) self:Show() end } }
            end
            if #data == 0 then data[1] = { noIcon = true, wide = true, cols = { W.HEX.muted .. "No clues yet. For a spot clue, stand there and press Add: this spot.|r" } } end
            self.list:SetData(data)
        end
        function o:Load(d)
            self.clues = ns.DeepCopy(type(d) == "table" and type(d.clues) == "table" and d.clues or {})
            self:Show()
        end
        function o:Get()
            if #self.clues == 0 then return nil, "Add at least one clue." end
            return { clues = self.clues }
        end
        return o
    end,
    Stats = function(e)
        local n = #(D(e).clues or {})
        local list = CP:Standings(e, n)
        return { { "HUNTERS", tostring(#E:Joined(e)) }, { "CLUES", tostring(n) }, { "LEADER", list[1] and (list[1].name .. " " .. list[1].i .. "/" .. n) or "-" } }
    end,
    DetailBuild = function(f)
        local o = {}
        o.clue = W.Label(f, "", "GameFontHighlightLarge", { 0.945, 0.957, 0.973 })
        o.clue:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        o.clue:SetPoint("RIGHT", f, "RIGHT", -300, 0)
        o.clue:SetJustifyH("LEFT")
        o.how = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        o.how:SetPoint("TOPLEFT", o.clue, "BOTTOMLEFT", 0, -8)
        o.how:SetPoint("RIGHT", f, "RIGHT", -300, 0)
        o.how:SetJustifyH("LEFT")
        o.list = W.CreateList(f, { { w = 140 }, { w = 50, align = "RIGHT" }, { w = 60, align = "RIGHT" } }, 6, 24)
        o.list.sf:SetPoint("TOPLEFT", f, "TOPRIGHT", -280, 0)
        o.list.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 10)
        o.host = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        o.host:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 6)
        o.host:SetPoint("RIGHT", f, "RIGHT", -300, 0)
        o.host:SetJustifyH("LEFT")
        function o:Refresh(e)
            local d = D(e)
            local clues = d.clues or {}
            local mine = type(e.me) == "table" and e.me[ns.PlayerName()]
            local done = mine and tonumber(mine.i) or 0
            local edit = E:CanEdit(e)
            local c = clues[done + 1]
            if e.status ~= "live" then
                o.clue:SetText(W.HEX.muted .. "The hunt hasn't started. Sign up - your first clue shows here when it starts.|r")
                o.how:SetText("")
            elseif not E:IsJoined(e) and not edit then
                o.clue:SetText(W.HEX.muted .. "Sign up to get the clues.|r")
                o.how:SetText("")
            elseif c then
                o.clue:SetText("Clue " .. (done + 1) .. " of " .. #clues .. "\n" .. (c.t or ""))
                o.how:SetText("Solve it: " .. HOW[c.how] .. (c.how == "place" and " (within " .. (c.r or 25) .. " yards - your addon notices)" or (c.how == "trade" and " - the right item" or "")) .. ".")
            else
                o.clue:SetText(W.HEX.green .. "You solved every clue!|r")
                o.how:SetText("")
            end
            local data = { { header = true, noIcon = true, cols = { "HUNTER", "CLUE", "TIME" } } }
            for _, r in ipairs(CP:Standings(e, #clues)) do
                data[#data + 1] = { noIcon = true, cols = { E.ColoredName(r.name), r.i .. "/" .. #clues, r.finished and (W.HEX.green .. Clock(r.time) .. "|r") or Clock(r.time) } }
            end
            o.list:SetData(data)
            o.host:SetText(edit and "Host: trades and /waves are confirmed by your addon. Spot clues are checked by each hunter's addon." or "")
        end
        return o
    end,
    Finish = function(e) FinishGeneric(e, CP:Standings(e, #(D(e).clues or {}))) end,
}
