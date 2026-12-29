-- GuildSR - rybárske preteky (event)
-- data = { mins, any = body za hocijakú rybu, pts = { [názov malými písmenami] = body }, startAt }
-- Každý rybár: e.me[meno].c = { [názov] = počet }. Ryby počíta addon rybára z hlásenia hry o loote,
-- keď loot okno bolo z rybárčenia (IsFishingLoot). Rybári potrebujú GuildSR.
local ADDON, ns = ...
local E = ns.Events
local FI = {}
E.Fishing = FI

local function D(e) return type(e.data) == "table" and e.data or {} end

function FI.EndAt(e)
    local d = D(e)
    return (tonumber(d.startAt) or 0) + (tonumber(d.mins) or 30) * 60
end

function FI.Running(e)
    local d = D(e)
    return e.status == "live" and d.startAt and ns.Now() >= d.startAt and ns.Now() <= FI.EndAt(e)
end

local function Points(d, name, n)
    local p = type(d.pts) == "table" and d.pts[(name or ""):lower()]
    return (tonumber(p) or tonumber(d.any) or 1) * n, tonumber(p) and tonumber(p) > (tonumber(d.any) or 1)
end

-- hlásenie rybára: celý jeho úlovok (iba počas pretekov, rozumné počty)
E.MeCheck.fishing = function(e, who, op, sender, cur)
    if type(op.c) ~= "table" then return nil, "bad catch" end
    local d = D(e)
    local t = ns.OpNow()
    if not d.startAt or t < d.startAt - 30 or t > FI.EndAt(e) + 120 then return nil, "the derby is not running" end
    local c, total = {}, 0
    for name, n in pairs(op.c) do
        n = tonumber(n)
        if type(name) ~= "string" or #name > 60 or not n or n < 0 or n % 1 ~= 0 then return nil, "bad catch" end
        total = total + n
        c[name] = n
    end
    local mins = tonumber(d.mins) or 30
    if total > mins * 12 then return nil, "too many fish" end
    return { c = c }
end

function FI:Standings(e)
    local d = D(e)
    local list = {}
    for n, m in pairs(type(e.me) == "table" and e.me or {}) do
        local r = { name = n, fish = 0, rare = 0, pts = 0 }
        for item, cnt in pairs(type(m.c) == "table" and m.c or {}) do
            local p, rare = Points(d, item, tonumber(cnt) or 0)
            r.fish = r.fish + (tonumber(cnt) or 0)
            r.pts = r.pts + p
            if rare then r.rare = r.rare + (tonumber(cnt) or 0) end
        end
        list[#list + 1] = r
    end
    table.sort(list, function(a, b)
        if a.pts ~= b.pts then return a.pts > b.pts end
        return a.name < b.name
    end)
    return list
end

---------------------------------------------------------------------------
-- Počítanie vlastných rýb
---------------------------------------------------------------------------
local fishingUntil = 0
local myCatch, dirty, lastSend = {}, false, 0
ns:On("LOOT_OPENED", function()
    if IsFishingLoot and IsFishingLoot() then fishingUntil = GetTime() + 8 end
end)

local lootPats
local function ParseSelfLoot(msg)
    if not lootPats then
        lootPats = {}
        local function str(v, def) return type(v) == "string" and v or def end
        for _, g in ipairs({ str(LOOT_ITEM_SELF_MULTIPLE, "You receive loot: %sx%d."), str(LOOT_ITEM_SELF, "You receive loot: %s.") }) do
            local p = g:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
            lootPats[#lootPats + 1] = "^" .. p .. "$"
        end
    end
    for _, p in ipairs(lootPats) do
        local link, n = msg:match(p)
        if link then return link, tonumber(n) or 1 end
    end
end

local function ActiveDerby()
    for _, e in pairs(E:State().events) do
        if type(e) == "table" and e.kind == "fishing" and FI.Running(e) and E:IsJoined(e) then return e end
    end
end

local function Send(e)
    if not e then return end
    dirty = false
    lastSend = GetTime()
    ns:DoOp({ op = "evme", id = e.id, c = myCatch[e.id] or {} })
end

ns:On("CHAT_MSG_LOOT", function(msg)
    if type(msg) ~= "string" or ns.IsSecret(msg) or GetTime() > fishingUntil then return end
    local link, n = ParseSelfLoot(msg)
    if not link then return end
    local e = ActiveDerby()
    if not e then return end
    local name = link:match("%[(.-)%]") or link
    myCatch[e.id] = myCatch[e.id] or {}
    -- po /reload: pokračovať od toho, čo už je v dátach
    local mine = type(e.me) == "table" and e.me[ns.PlayerName()]
    if not next(myCatch[e.id]) and mine and type(mine.c) == "table" then myCatch[e.id] = ns.DeepCopy(mine.c) end
    myCatch[e.id][name] = (myCatch[e.id][name] or 0) + n
    dirty = true
    if GetTime() - lastSend > 20 then Send(e) end
end)

-- odoslať zvyšok každých 20 s a na konci pretekov
C_Timer.NewTicker(10, function()
    if not dirty then return end
    for id in pairs(myCatch) do
        local e = E:Get(id)
        if e and e.status == "live" and ns.Now() <= FI.EndAt(e) + 60 then
            if GetTime() - lastSend > 20 or ns.Now() >= FI.EndAt(e) - 10 then Send(e) end
        end
    end
end)

function FI:Finish(e)
    local list = self:Standings(e)
    local first, second = list[1] and list[1].pts > 0 and list[1].name, list[2] and list[2].pts > 0 and list[2].name
    ns.UI.W.Ask("1st " .. (first or "-") .. ", 2nd " .. (second or "-") .. ". Gold for them (e.g. 100 50) - 0 = no gold:", "0", function(txt)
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

E.KindUI.fishing = {
    tick = true,
    desc = "Each fisher's addon counts the fish they catch while the derby runs. Points per fish, bonus fish worth more.",
    SetupBuild = function(f)
        local o = {}
        o.mins = Field(f, "Length (minutes)", 60, 0, 0, "30")
        o.any = Field(f, "Points for any fish", 60, 0, -48, "1")
        o.pts = Field(f, "Bonus fish: name = points, separated by commas", 520, 0, -96, "Old Crafty = 10, Old Ironjaw = 10, Stonescale Eel = 3")
        o.pts:SetMaxLetters(400)
        local info = W.Label(f, "The derby starts when the host presses Start event, and ends by itself after the set time. Only fish from fishing count (not bought or looted ones). Fishers need GuildSR and must be signed up.", "GameFontHighlightSmall", C.muted)
        info:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -150)
        info:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        info:SetJustifyH("LEFT")
        function o:Load(d)
            d = d or {}
            self.mins:SetText(tostring(d.mins or 30))
            self.any:SetText(tostring(d.any or 1))
            local parts = {}
            for k, v in pairs(type(d.pts) == "table" and d.pts or {}) do parts[#parts + 1] = k .. " = " .. v end
            table.sort(parts)
            self.pts:SetText(table.concat(parts, ", "))
        end
        function o:Get()
            local function n(b, lo, hi, def) local v = tonumber(strtrim(b:GetText() or "")) if not v then return def end return math.max(lo, math.min(hi, math.floor(v))) end
            local pts = {}
            for part in ((self.pts:GetText() or "") .. ","):gmatch("(.-),") do
                local name, p = part:match("^%s*(.-)%s*=%s*(%d+)%s*$")
                if name and name ~= "" then pts[name:lower()] = math.min(1000, tonumber(p)) end
            end
            return { mins = n(self.mins, 5, 240, 30), any = n(self.any, 0, 100, 1), pts = pts }
        end
        return o
    end,
    Start = function(e) E.StartIn(e, 0) end,
    Stats = function(e)
        local d = D(e)
        local list = FI:Standings(e)
        local fish = 0
        for _, r in ipairs(list) do fish = fish + r.fish end
        local left
        if FI.Running(e) then
            local s = FI.EndAt(e) - ns.Now()
            left = string.format("%d:%02d", math.floor(s / 60), s % 60)
        elseif e.status == "live" and d.startAt and ns.Now() > FI.EndAt(e) then left = "time's up"
        else left = (tonumber(d.mins) or 30) .. " min" end
        return { { "TIME LEFT", left }, { "FISHERS", tostring(#list > 0 and #list or #E:Joined(e)) }, { "FISH CAUGHT", tostring(fish) } }
    end,
    DetailBuild = function(f)
        local o = {}
        o.list = W.CreateList(f, { { w = 24 }, { w = 200 }, { w = 60, align = "RIGHT" }, { w = 60, align = "RIGHT" }, { w = 70, align = "RIGHT" } }, 6, 26)
        o.list.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        o.list.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -220, 20)
        o.rules = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        o.rules:SetPoint("TOPLEFT", f, "TOPRIGHT", -200, 0)
        o.rules:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        o.rules:SetJustifyH("LEFT")
        o.rules:SetSpacing(3)
        function o:Refresh(e)
            local d = D(e)
            local data = { { header = true, noIcon = true, cols = { "#", "FISHER", "FISH", "BONUS", "POINTS" } } }
            for i, r in ipairs(FI:Standings(e)) do
                data[#data + 1] = { noIcon = true, cols = { tostring(i), E.ColoredName(r.name), tostring(r.fish), tostring(r.rare), W.HEX.yellow .. r.pts .. "|r" } }
            end
            if #data == 1 then data[2] = { noIcon = true, wide = true, cols = { W.HEX.muted .. (FI.Running(e) and "No fish yet." or "The derby hasn't started.") .. "|r" } } end
            o.list:SetData(data)
            local lines = { W.HEX.muted .. "POINTS PER FISH|r", "Any fish: " .. (tonumber(d.any) or 1) }
            for k, v in pairs(type(d.pts) == "table" and d.pts or {}) do lines[#lines + 1] = k .. ": " .. W.HEX.yellow .. v .. "|r" end
            lines[#lines + 1] = ""
            lines[#lines + 1] = "Sign up, then fish while the derby runs - your addon counts your catch and sends it by itself."
            o.rules:SetText(table.concat(lines, "\n"))
        end
        return o
    end,
    Finish = function(e) FI:Finish(e) end,
}
