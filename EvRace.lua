-- GuildSR - leveling race (event): level z guild rosteru (server ho drží aktuálny, hráči nič nehlásia)
-- data = { goal, maxStart, start = { [meno] = level pri štarte }, done = { [meno] = čas dosiahnutia } }
-- Pretekať môžu aj hráči bez GuildSR (stačí ich prihlásiť). Dosiahnutie cieľa zapíše addon hosta.
local ADDON, ns = ...
local E = ns.Events
local RC = {}
E.Race = RC

local function D(e) return type(e.data) == "table" and e.data or {} end
local function Update(e, fn)
    local d = ns.DeepCopy(D(e))
    fn(d)
    return ns:DoOp({ op = "evset", id = e.id, data = d })
end

local function Level(name)
    local r = ns.roster and ns.roster[name]
    if not r then
        for n, x in pairs(ns.roster or {}) do if ns.SameName(n, name) then r = x break end end
    end
    return r and r.level or nil
end
RC.Level = Level

-- štart: zapíše levely prihlásených; kto má viac ako maxStart, nepreteká
function RC:Start(e)
    local d = D(e)
    local maxStart = tonumber(d.maxStart) or 10
    local start, skipped = {}, {}
    for _, n in ipairs(E:Joined(e)) do
        local lv = Level(n)
        if lv and lv <= maxStart then start[n] = lv else skipped[#skipped + 1] = n .. (lv and (" (" .. lv .. ")") or " (not in the roster)") end
    end
    if not next(start) then ns:Print("Nobody who signed up is level " .. maxStart .. " or lower in the guild roster.", "important") return end
    Update(e, function(dd) dd.start, dd.done = start, {} end)
    ns:DoOp({ op = "evset", id = e.id, status = "live" })
    if #skipped > 0 then ns:Print("Not racing (level too high or not in the guild): " .. table.concat(skipped, ", "), "important") end
end

-- poradie: kto dosiahol cieľ (podľa času), potom podľa levelu
function RC:Standings(e)
    local d = D(e)
    local goal = tonumber(d.goal) or 40
    local list = {}
    for n, lv0 in pairs(type(d.start) == "table" and d.start or {}) do
        local lv = Level(n) or lv0
        local done = type(d.done) == "table" and d.done[n]
        list[#list + 1] = { name = n, start = lv0, level = done and math.max(lv, goal) or lv, done = done }
    end
    table.sort(list, function(a, b)
        if (a.done and 1 or 0) ~= (b.done and 1 or 0) then return a.done ~= nil end
        if a.done and b.done and a.done ~= b.done then return a.done < b.done end
        if a.level ~= b.level then return a.level > b.level end
        return a.name < b.name
    end)
    return list, goal
end

-- addon hosta: pri zmene rosteru zapíše, kto dosiahol cieľ
ns:On("GSR_ROSTER", function()
    local me = ns.PlayerName()
    for _, e in pairs(E:State().events) do
        if type(e) == "table" and e.kind == "race" and e.status == "live" and e.host and ns.SameName(e.host, me) then
            local d = D(e)
            local goal = tonumber(d.goal) or 40
            local new = {}
            for n in pairs(type(d.start) == "table" and d.start or {}) do
                local lv = Level(n)
                if lv and lv >= goal and not (type(d.done) == "table" and d.done[n]) then new[#new + 1] = n end
            end
            if #new > 0 then
                Update(e, function(dd)
                    dd.done = type(dd.done) == "table" and dd.done or {}
                    for _, n in ipairs(new) do dd.done[n] = ns.Now() end
                end)
                if E.Chat then for _, n in ipairs(new) do E.Chat("[GSR] " .. e.title .. ": " .. n .. " reached level " .. goal .. "!", "GUILD") end end
            end
        end
    end
end)

function RC:Finish(e)
    local list = self:Standings(e)
    local first = list[1] and list[1].done and list[1].name
    local second = list[2] and list[2].done and list[2].name
    ns.UI.W.Ask("1st " .. (first or "-") .. ", 2nd " .. (second or "-") .. " (only those who reached the goal place). Gold for them (e.g. 150 75) - 0 = no gold:", "0", function(txt)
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

E.KindUI.race = {
    desc = "Race new characters to a level. Levels come from the guild roster - racers don't need GuildSR.",
    SetupBuild = function(f)
        local o = {}
        o.goal = Field(f, "Goal level", 60, 0, 0, "40")
        o.max = Field(f, "Who can race: level at the start at most", 60, 0, -48, "10")
        local info = W.Label(f, "The race starts when the host presses Start event: the addon writes down the level of everyone who signed up. Characters above the limit don't race.\n\nWhen a racer reaches the goal level, the host's addon sees it in the guild roster and posts it to guild chat. The date in Details is when the race starts; set the end with Finish.", "GameFontHighlightSmall", C.muted)
        info:SetPoint("TOPLEFT", f, "TOPLEFT", 320, 0)
        info:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        info:SetJustifyH("LEFT")
        function o:Load(d)
            d = d or {}
            self.goal:SetText(tostring(d.goal or 40))
            self.max:SetText(tostring(d.maxStart or 10))
        end
        function o:Get()
            local function n(b, lo, hi, def) local v = tonumber(strtrim(b:GetText() or "")) if not v then return def end return math.max(lo, math.min(hi, math.floor(v))) end
            local goal, max = n(self.goal, 2, 60, 40), n(self.max, 1, 59, 10)
            if max >= goal then return nil, "The start level limit must be lower than the goal." end
            return { goal = goal, maxStart = max }
        end
        return o
    end,
    Stats = function(e)
        local list, goal = RC:Standings(e)
        return { { "RACERS", tostring(#list > 0 and #list or #E:Joined(e)) }, { "GOAL", "level " .. goal }, { "LEADER", list[1] and list[1].name or "-" } }
    end,
    DetailBuild = function(f)
        local o = {}
        o.list = W.CreateList(f, { { w = 24 }, { w = 170 }, { w = 50, align = "RIGHT" }, { w = 200 }, { w = 150 } }, 6, 26)
        o.list.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        o.list.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 34)
        o.start = W.Btn(f, "Start race", 110, nil, "primary", 26)
        o.start:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 2)
        W.Tip(o.start, "Start race", "Writes down the level of everyone who signed up (from the guild roster) and starts the race.")
        o.info = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        o.info:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 6)
        o.info:SetPoint("RIGHT", o.start, "LEFT", -12, 0)
        o.info:SetJustifyH("LEFT")
        function o:Refresh(e)
            local list, goal = RC:Standings(e)
            local data = { { header = true, noIcon = true, cols = { "#", "CHARACTER", "LVL", "PROGRESS", "STATUS" } } }
            for i, r in ipairs(list) do
                local span = math.max(1, goal - r.start)
                local pct = math.max(0, math.min(1, (r.level - r.start) / span))
                local bar = string.rep("|", math.floor(pct * 30))
                data[#data + 1] = { noIcon = true, cols = { tostring(i), E.ColoredName(r.name), tostring(r.level),
                    (r.done and W.HEX.green or W.HEX.yellow) .. bar .. "|r" .. W.HEX.muted .. string.rep("|", 30 - #bar) .. "|r",
                    r.done and (W.HEX.green .. "finished " .. date("%d.%m. %H:%M", r.done) .. "|r") or (W.HEX.muted .. "from level " .. r.start .. "|r") } }
            end
            if #list == 0 then
                local names = {}
                for _, n in ipairs(E:Joined(e)) do names[#names + 1] = E.ColoredName(n) .. W.HEX.muted .. " (" .. (Level(n) or "?") .. ")|r" end
                data[2] = { noIcon = true, wide = true, cols = { #names > 0 and ("Signed up: " .. table.concat(names, ", ")) or (W.HEX.muted .. "Nobody signed up yet.|r") } }
            end
            o.list:SetData(data)
            local edit = E:CanEdit(e)
            o.start:SetShown(edit and e.status == "planned")
            o.start:SetScript("OnClick", function() RC:Start(e) end)
            o.info:SetText("Levels from the guild roster. Goal: level " .. goal .. ".")
        end
        return o
    end,
    Start = function(e) RC:Start(e) end,
    startLabel = "Start race",
    Finish = function(e) RC:Finish(e) end,
}
