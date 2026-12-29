-- GuildSR - schovávačka (event): host sa schová, hľadajúci dostávajú horúco / studeno podľa vzdialenosti
-- Funguje bez partie a cez layery: addon hľadajúceho posiela svoju polohu iba hostovi (skrytá addon správa),
-- addon hosta odpovie iba "teplotou". Do ~10 yardov = nájdený (zapíše addon hosta).
-- data = { hints = { { after = minúty, t = text } }, found = yardy, startAt }
-- e.me[meno] = { f = sekundy od štartu, kedy ho našiel }
local ADDON, ns = ...
local E = ns.Events
local HS = {}
E.HideSeek = HS

local function D(e) return type(e.data) == "table" and e.data or {} end

HS.LEVELS = { "Freezing", "Cold", "Warm", "Hot", "Burning" }
local function LevelOf(dist)
    if not dist then return 1 end
    if dist > 800 then return 1 elseif dist > 300 then return 2 elseif dist > 120 then return 3 elseif dist > 40 then return 4 end
    return 5
end
HS.LevelOf = LevelOf

-- "nájdený" zapisuje iba host
E.MeCheck.hideseek = function(e, who, op, sender, cur)
    if not E:CanEdit(e, sender) then return nil, "only the host marks players as found" end
    if cur.f then return nil, "already found" end
    local start = tonumber(D(e).startAt) or tonumber(e.startedAt) or ns.OpNow()
    return { f = math.max(0, ns.OpNow() - start) }
end

local function Running()
    local me = ns.PlayerName()
    for _, e in pairs(E:State().events) do
        if type(e) == "table" and e.kind == "hideseek" and e.status == "live" and D(e).startAt and ns.Now() >= D(e).startAt then
            if e.host and ns.SameName(e.host, me) then return e, "host" end
            if E:IsJoined(e) then return e, "seeker" end
        end
    end
end

---------------------------------------------------------------------------
-- Správy: HSPOS (hľadajúci -> host), HSHOT (host -> hľadajúci)
---------------------------------------------------------------------------
HS.my = {}   -- moja posledná teplota { lvl, at }
HS.seen = {} -- (host) [meno] = { d = yardy, lvl, at }

local H = ns.Comm and ns.Comm.handlers
if H then
    H.HSPOS = function(d, sender)
        local e = type(d) == "table" and E:Get(d.id)
        if not e or e.status ~= "live" or not e.host or not ns.SameName(e.host, ns.PlayerName()) then return end
        if not E:IsJoined(e, sender) then return end
        local x, y, inst = E.MyPos()
        local dist = E.Dist(tonumber(d.x), tonumber(d.y), d.i, x, y, inst)
        local lvl = LevelOf(dist)
        HS.seen[sender] = { d = dist, lvl = lvl, at = GetTime() }
        local mine = type(e.me) == "table" and e.me[sender]
        if dist and dist <= (tonumber(D(e).found) or 10) and not (mine and mine.f) then
            if ns:DoOp({ op = "evme", id = e.id, name = sender }) and E.Chat then
                local n = 0
                for _, m in pairs(e.me or {}) do if m.f then n = n + 1 end end
                E.Chat(string.format("[GSR] %s found %s! (%d)", sender, ns.PlayerName(), n), "GUILD")
            end
        end
        ns.Comm:Send("HSHOT", { id = e.id, l = lvl, other = (dist == nil) and 1 or nil }, "WHISPER", sender)
    end
    H.HSHOT = function(d, sender)
        local e = type(d) == "table" and E:Get(d.id)
        if not e or not e.host or not ns.SameName(e.host, sender) then return end
        HS.my = { lvl = tonumber(d.l) or 1, other = d.other and true or nil, at = GetTime(), id = e.id }
        if HS.Paint then HS:Paint() end
    end
end

-- hľadajúci: poloha hostovi každých 5 s
C_Timer.NewTicker(5, function()
    local e, role = Running()
    if not e or role ~= "seeker" then
        if HS.frame and HS.frame:IsShown() and not (e and role) then HS.frame:Hide() end
        return
    end
    local mine = type(e.me) == "table" and e.me[ns.PlayerName()]
    if mine and mine.f then if HS.frame then HS:Paint() end return end
    local x, y, inst = E.MyPos()
    if not x then return end
    ns.Comm:Send("HSPOS", { id = e.id, x = math.floor(x), y = math.floor(y), i = inst }, "WHISPER", e.host)
    HS:ShowWindow(e)
end)

---------------------------------------------------------------------------
-- Malé okno hľadajúceho (teplomer)
---------------------------------------------------------------------------
local UI = ns.UI
local W = UI.W
local C = W.C

local COLORS = { { 0.35, 0.55, 1 }, { 0.45, 0.75, 1 }, { 1, 0.8, 0.3 }, { 1, 0.5, 0.15 }, { 1, 0.2, 0.15 } }

function HS:ShowWindow(e)
    if not self.frame then
        local f = W.Window("GuildSRHideSeekFrame", 300, 120, "HIDE & SEEK")
        f:SetPoint("TOP", UIParent, "TOP", 0, -140)
        f.bar = W.Bar(f, 12)
        f.bar:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -40)
        f.bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -40)
        f.lvl = W.Label(f, "", "GameFontNormalLarge", C.text)
        f.lvl:SetPoint("TOPLEFT", f.bar, "BOTTOMLEFT", 0, -10)
        f.hint = W.Label(f, "", "GameFontHighlightSmall", C.muted)
        f.hint:SetPoint("TOPLEFT", f.lvl, "BOTTOMLEFT", 0, -6)
        f.hint:SetPoint("RIGHT", f, "RIGHT", -16, 0)
        f.hint:SetJustifyH("LEFT")
        f.hint:SetWordWrap(false)
        self.frame = f
    end
    self.cur = e.id
    if not self.frame:IsShown() then self.frame:SetScale(UI:Scale()) self.frame:Show() end
    self:Paint()
end

function HS:Paint()
    local f = self.frame
    if not f then return end
    local e = E:Get(self.cur)
    if not e then f:Hide() return end
    local mine = type(e.me) == "table" and e.me[ns.PlayerName()]
    if mine and mine.f then
        W.SetBar(f.bar, 1, COLORS[5])
        f.lvl:SetText("|cff4ade80You found " .. (e.host or "the host") .. "!|r")
    else
        local l = (self.my and self.my.id == e.id and self.my.lvl) or 1
        W.SetBar(f.bar, l / 5, COLORS[l])
        local stale = not self.my or not self.my.at or GetTime() - self.my.at > 15
        f.lvl:SetText((self.my and self.my.other) and "Other zone - freezing" or (stale and "Waiting for the host..." or (HS.LEVELS[l] .. (l >= 4 and "!" or ""))))
    end
    -- posledná odhalená nápoveda
    local d = D(e)
    local last
    for _, h in ipairs(d.hints or {}) do
        if d.startAt and ns.Now() >= d.startAt + (tonumber(h.after) or 0) * 60 then last = h.t end
    end
    f.hint:SetText(last and ("Hint: " .. last) or "")
end

function HS:Finish(e)
    local list = {}
    for n, m in pairs(type(e.me) == "table" and e.me or {}) do if m.f then list[#list + 1] = { name = n, f = m.f } end end
    table.sort(list, function(a, b) return a.f < b.f end)
    local first, second = list[1] and list[1].name, list[2] and list[2].name
    ns.UI.W.Ask("1st to find you: " .. (first or "-") .. ", 2nd: " .. (second or "-") .. ". Gold for them (e.g. 50 25) - 0 = no gold:", "0", function(txt)
        local g1, g2 = (txt or ""):match("(%d+)%D*(%d*)")
        local res, owed = E:BuildResults(e, first, second, g1, g2)
        ns:DoOp({ op = "evresult", id = e.id, results = res, owed = owed, finish = true })
    end)
end

local function Field(parent, label, w, x, y, ph)
    local l = W.Label(parent, label, "GameFontHighlightSmall", C.muted)
    l:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local e = W.EditBox(parent, w, ph)
    e:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -4)
    e:SetHeight(24)
    return e
end

E.KindUI.hideseek = {
    tick = true,
    desc = "The host hides; seekers get hot / cold from the addon by distance. No party needed, works across layers. Outdoor zones only.",
    SetupBuild = function(f)
        local o = {}
        o.h1 = Field(f, "Hint after 5 minutes", 300, 0, 0, "e.g. Thousand Needles")
        o.h2 = Field(f, "Hint after 10 minutes", 300, 0, -48, "e.g. Shimmering Flats")
        o.h3 = Field(f, "Hint after 15 minutes", 300, 0, -96, "e.g. where the racers crash")
        local info = W.Label(f, "How it works:\n1. Every 5 s a seeker's addon sends their position to the host's addon (a hidden addon message - nobody else gets it).\n2. The host's addon answers only hot / cold.\n3. Within about 10 yards the seeker has found the host - guild chat shows who and in which order.\n4. Outdoor zones only (the game gives no position in dungeons). Positions come from the addon, so keep the prize for fun.", "GameFontHighlightSmall", C.muted)
        info:SetPoint("TOPLEFT", f, "TOPLEFT", 330, 0)
        info:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        info:SetJustifyH("LEFT")
        info:SetSpacing(2)
        function o:Load(d)
            local h = type(d) == "table" and d.hints or {}
            self.h1:SetText(h[1] and h[1].t or "")
            self.h2:SetText(h[2] and h[2].t or "")
            self.h3:SetText(h[3] and h[3].t or "")
        end
        function o:Get()
            local hints = {}
            for i, b in ipairs({ self.h1, self.h2, self.h3 }) do
                local t = strtrim(b:GetText() or "")
                if t ~= "" then hints[#hints + 1] = { after = i * 5, t = t } end
            end
            return { hints = hints, found = 10 }
        end
        return o
    end,
    Start = function(e) E.StartIn(e, 0) if E.Chat then E.Chat("[GSR] " .. e.title .. ": " .. (e.host or "the host") .. " is hidden - seekers, go! Your addon shows hot / cold.", "GUILD") end end,
    Stats = function(e)
        local n = 0
        for _, m in pairs(type(e.me) == "table" and e.me or {}) do if m.f then n = n + 1 end end
        local d = D(e)
        local t = d.startAt and math.max(0, ns.Now() - d.startAt) or 0
        return { { "SEEKERS", tostring(#E:Joined(e)) }, { "FOUND", n .. " / " .. #E:Joined(e) }, { "TIME", d.startAt and string.format("%d:%02d", math.floor(t / 60), t % 60) or "-" } }
    end,
    DetailBuild = function(f)
        local o = {}
        o.list = W.CreateList(f, { { w = 180 }, { w = 200 }, { w = 80, align = "RIGHT" } }, 6, 24)
        o.list.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
        o.list.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -260, 10)
        o.hints = W.Label(f, "", "GameFontHighlightSmall", C.text)
        o.hints:SetPoint("TOPLEFT", f, "TOPRIGHT", -240, 0)
        o.hints:SetPoint("RIGHT", f, "RIGHT", 0, 0)
        o.hints:SetJustifyH("LEFT")
        o.hints:SetSpacing(3)
        function o:Refresh(e)
            local d = D(e)
            local host = e.host and ns.SameName(e.host, ns.PlayerName())
            local rows = {}
            for _, n in ipairs(E:Joined(e)) do
                local m = type(e.me) == "table" and e.me[n]
                local s = HS.seen[n]
                local status
                if m and m.f then status = W.HEX.green .. string.format("found · %d:%02d", math.floor(m.f / 60), m.f % 60) .. "|r"
                elseif host and s and GetTime() - s.at < 20 then status = HS.LEVELS[s.lvl] .. (s.d and (W.HEX.muted .. string.format(" · %d yd", s.d) .. "|r") or " · other zone")
                else status = W.HEX.muted .. (host and "no signal" or "searching") .. "|r" end
                rows[#rows + 1] = { n = n, f = m and m.f, s = status }
            end
            table.sort(rows, function(a, b)
                if (a.f and 1 or 0) ~= (b.f and 1 or 0) then return a.f ~= nil end
                if a.f and b.f then return a.f < b.f end
                return a.n < b.n
            end)
            local data = { { header = true, noIcon = true, cols = { "SEEKER", host and "HOST VIEW" or "STATUS", "" } } }
            for _, r in ipairs(rows) do data[#data + 1] = { noIcon = true, cols = { E.ColoredName(r.n), r.s, "" } } end
            o.list:SetData(data)
            local lines = { W.HEX.muted .. "HINTS|r" }
            for _, h in ipairs(d.hints or {}) do
                local open = d.startAt and ns.Now() >= d.startAt + (tonumber(h.after) or 0) * 60
                lines[#lines + 1] = h.after .. " min: " .. ((open or host) and h.t or (W.HEX.muted .. "hidden|r"))
            end
            if #lines == 1 then lines[2] = W.HEX.muted .. "No hints.|r" end
            lines[#lines + 1] = ""
            lines[#lines + 1] = W.HEX.muted .. (host and "You hide - stay put outdoors. Your addon answers the seekers by itself." or "Signed-up seekers get a small hot / cold window while the game runs.") .. "|r"
            o.hints:SetText(table.concat(lines, "\n"))
        end
        return o
    end,
    Finish = function(e) HS:Finish(e) end,
}
