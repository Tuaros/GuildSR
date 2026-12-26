-- GuildSR - Ready check s prehľadom buffov a consumables (flask, elixíry, jedlo, olej/kameň,
-- world buffy, buffy od tried). Raid lead (kto ready check spustil) vidí prehľad vždy, officeri iba ak
-- to data owner zapne (Officer -> pravidlá: Buff check for officers = 1). Hráč vidí v chate, čo mu chýba.
local _, ns = ...

local RC = { members = {}, reports = {} }
ns.RaidCheck = RC

---------------------------------------------------------------------------
-- Zoznamy buffov (anglické názvy z hry)
---------------------------------------------------------------------------
local FLASKS = { ["Flask of the Titans"] = true, ["Distilled Wisdom"] = true, ["Supreme Power"] = true,
    ["Chromatic Resistance"] = true, ["Petrification"] = true }
local ELIXIRS = { ["Greater Agility"] = true, ["Shadow Power"] = true, ["Greater Firepower"] = true,
    ["Greater Arcane Elixir"] = true, ["Arcane Elixir"] = true, ["Mana Regeneration"] = true, ["Greater Armor"] = true,
    ["Health II"] = true, ["Frost Power"] = true, ["Greater Intellect"] = true, ["Gift of Arthas"] = true,
    ["Juju Power"] = true, ["Juju Might"] = true, ["Rage of Ages"] = true, ["Strike of the Scorpok"] = true,
    ["Infallible Mind"] = true, ["Spiritual Domination"] = true, ["Winterfall Firewater"] = true, ["Agility"] = true,
    ["Fire Power"] = true, ["Lesser Armor"] = true }
local WORLD = { ["Rallying Cry of the Dragonslayer"] = "Ony", ["Spirit of Zandalar"] = "ZG", ["Warchief's Blessing"] = "Rend",
    ["Songflower Serenade"] = "Songflower", ["Fengus' Ferocity"] = "DMT", ["Mol'dar's Moxie"] = "DMT", ["Slip'kik's Savvy"] = "DMT",
    ["Boon of Blackfathom"] = "BFD" }
-- buffy od tried: kľúč -> názvy (malý aj veľký variant), trieda, ktorá ho dáva, a či ho potrebujú iba triedy s manou
local CLASS_BUFFS = {
    { key = "Fort", class = "PRIEST", names = { "Power Word: Fortitude", "Prayer of Fortitude" } },
    { key = "Mark", class = "DRUID", names = { "Mark of the Wild", "Gift of the Wild" } },
    { key = "Int", class = "MAGE", mana = true, names = { "Arcane Intellect", "Arcane Brilliance" } },
    { key = "Spirit", class = "PRIEST", mana = true, names = { "Divine Spirit", "Prayer of Spirit" } },
}
local NO_MANA = { WARRIOR = true, ROGUE = true }

local function IsFlask(n) return FLASKS[n] or n:find("^Flask of") end
local function IsElixir(n) return ELIXIRS[n] or n:find("Elixir") end
local function IsFood(n) return n == "Well Fed" or n:find("Well Fed") end
local function IsWorld(n) return WORLD[n] or (n:find("^Sayge's Dark Fortune") and "DMF") end

local function AuraNames(unit)
    local out = {}
    for i = 1, 40 do
        local name
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local a = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
            name = a and a.name
        elseif UnitAura then
            name = UnitAura(unit, i, "HELPFUL")
        end
        if not name then break end
        if not (ns.IsSecret and ns.IsSecret(name)) then out[name] = true end
    end
    return out
end

-- olej / kameň na zbrani: hra to ukáže iba mne
local function MyWeapon()
    if not GetWeaponEnchantInfo then return nil end
    local mh, _, _, _, oh = GetWeaponEnchantInfo()
    local hasOH = GetInventoryItemID and GetInventoryItemID("player", 17)
    local ohWeapon = false
    if hasOH and GetItemInfo then
        local _, _, _, _, _, itemType = GetItemInfo(hasOH)
        ohWeapon = itemType == "Weapon"
    end
    return (mh and true or false) and (not ohWeapon or (oh and true or false))
end

local function Summ(names)
    local s = { flask = false, elixirs = 0, food = false, world = {}, names = names }
    for n in pairs(names) do
        if IsFlask(n) then s.flask = true
        elseif IsElixir(n) then s.elixirs = s.elixirs + 1 end
        if IsFood(n) then s.food = true end
        local w = IsWorld(n)
        if w then s.world[#s.world + 1] = w end
    end
    return s
end

---------------------------------------------------------------------------
-- Kto prehľad vidí
---------------------------------------------------------------------------
function RC:CanView(initiator)
    if initiator and ns.SameName(initiator, ns.PlayerName()) then return true end
    if UnitIsGroupLeader and (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then return true end
    return ns:IsOfficer() and (tonumber(ns:S().config.rcOfficers) or 0) == 1
end

-- okno sa samo otvorí pri ready checku (dá sa vypnúť v Settings)
local function AutoOpen() return not (GuildSRDB and GuildSRDB.ui and GuildSRDB.ui.rcAutoOpen == false) end

-- tlačidlo / príkaz: okno zapnúť / vypnúť kedykoľvek (bez ready checku ukáže buffy, Ready prázdne)
function RC:Toggle()
    if self.frame and self.frame:IsShown() then self.frame:Hide() return end
    if not self:CanView() then
        ns:Print("Only the raid leader and assistants (or officers, if the data owner allows it) can see the buff overview.", "important") return
    end
    if not IsInGroup() then ns:Print("You are not in a group.", "important") return end
    self:Scan()
    if ns.UI and ns.UI.ShowRaidCheck then ns.UI:ShowRaidCheck() end
end

function RC:Start()
    if not IsInGroup() then ns:Print("You are not in a group.", "important") return end
    if not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
        ns:Print("Only the group leader or an assistant can start a ready check.", "important") return
    end
    if DoReadyCheck then DoReadyCheck() end
end

local function Units()
    local out = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do out[#out + 1] = "raid" .. i end
    else
        out[1] = "player"
        for i = 1, GetNumSubgroupMembers() do out[#out + 1] = "party" .. i end
    end
    return out
end

function RC:Scan()
    for i, u in ipairs(Units()) do
        local name = (IsInRaid() and GetRaidRosterInfo(i)) or (GetUnitName and GetUnitName(u, true)) or UnitName(u)
        if name then
            name = ns.Short(name)
            local m = self.members[name] or { name = name }
            m.unit = u
            m.class = select(2, UnitClass(u))
            local names = AuraNames(u)
            local rep = self.reports[name]
            if rep and type(rep.b) == "table" then for _, n in ipairs(rep.b) do names[n] = true end end
            m.s = Summ(names)
            m.weapon = rep and rep.w
            m.addon = rep ~= nil
            self.members[name] = m
        end
    end
end

---------------------------------------------------------------------------
-- Udalosti ready checku
---------------------------------------------------------------------------
ns:On("READY_CHECK", function(initiator)
    RC.members, RC.reports = {}, {}
    RC.active, RC.initiator = true, initiator and ns.Short(initiator) or nil
    -- moje buffy a zbraň pošlem tomu, kto prehľad vidí (raid / party kanál)
    local mine = AuraNames("player")
    local list = {}
    for n in pairs(mine) do
        if IsFlask(n) or IsElixir(n) or IsFood(n) or IsWorld(n) then list[#list + 1] = n end
    end
    local w = MyWeapon()
    local ch = ns.Comm:GroupChannel()
    if ch then ns.Comm:Send("RCINFO", { b = list, w = w }, ch) end
    -- hráčovi: čo mu chýba
    local s = Summ(mine)
    local miss = {}
    if not s.flask then miss[#miss + 1] = "flask" end
    if s.elixirs == 0 and not s.flask then miss[#miss + 1] = "elixirs" end
    if not s.food then miss[#miss + 1] = "food buff" end
    if w == false then miss[#miss + 1] = "weapon oil / stone" end
    if #miss > 0 then ns:Print("Ready check - you have no " .. table.concat(miss, ", ") .. ".") end
    if RC:CanView(initiator) then
        if initiator then RC.members[ns.Short(initiator)] = { name = ns.Short(initiator), ready = "ready" } end
        RC:Scan()
        if AutoOpen() or (RC.frame and RC.frame:IsShown()) then
            if ns.UI and ns.UI.ShowRaidCheck then ns.UI:ShowRaidCheck() end
        end
        C_Timer.After(3, function() RC:Scan() ns:Fire("GSR_RC_UPDATE") end)
    end
end)

ns:On("READY_CHECK_CONFIRM", function(unit, isReady)
    if not RC.active or not unit then return end
    local raw = (GetUnitName and GetUnitName(unit, true)) or UnitName(unit)
    local n = raw and ns.Short(raw)
    if not n then return end
    RC.members[n] = RC.members[n] or { name = n }
    RC.members[n].ready = isReady and "ready" or "notready"
    ns:Fire("GSR_RC_UPDATE")
end)

ns:On("READY_CHECK_FINISHED", function()
    if not RC.active then return end
    RC.active = false
    for _, m in pairs(RC.members) do if not m.ready then m.ready = "afk" end end
    RC:Scan()
    ns:Fire("GSR_RC_UPDATE")
end)

-- správa od hráča s addonom: jeho consumables a zbraň
function RC:OnInfo(d, sender)
    if type(d) ~= "table" then return end
    local list = {}
    if type(d.b) == "table" then
        for i = 1, math.min(#d.b, 40) do if type(d.b[i]) == "string" then list[#list + 1] = d.b[i]:sub(1, 60) end end
    end
    self.reports[ns.Short(sender)] = { b = list, w = (d.w == true) or (d.w == false and false) or nil }
    if self.members[ns.Short(sender)] then self:Scan() end
    ns:Fire("GSR_RC_UPDATE")
end

---------------------------------------------------------------------------
-- Riadky pre prehľad
---------------------------------------------------------------------------
function RC:Rows()
    local have = {}
    for _, m in pairs(self.members) do if m.class then have[m.class] = true end end
    local rows = {}
    for _, m in pairs(self.members) do
        local s = m.s or Summ({})
        local missing = {}
        for _, cb in ipairs(CLASS_BUFFS) do
            if have[cb.class] and not (cb.mana and NO_MANA[m.class or ""]) then
                local ok = false
                for _, n in ipairs(cb.names) do if s.names[n] then ok = true end end
                if not ok then missing[#missing + 1] = cb.key end
            end
        end
        rows[#rows + 1] = { m = m, s = s, missing = missing }
    end
    table.sort(rows, function(a, b)
        local ra, rb = a.m.ready == "ready" and 1 or 0, b.m.ready == "ready" and 1 or 0
        if ra ~= rb then return ra < rb end
        return a.m.name < b.m.name
    end)
    return rows
end

---------------------------------------------------------------------------
-- Okno s prehľadom
---------------------------------------------------------------------------
local COLS = { { w = 150 }, { w = 70 }, { w = 46 }, { w = 56 }, { w = 46 }, { w = 60 }, { w = 120 }, { w = 120 } }

function RC:CreateWindow()
    local UI, W = ns.UI, ns.UI.W
    local C = W.C
    local f = W.Window("GuildSRRaidCheckFrame", 740, 460, "READY CHECK - BUFFS & CONSUMABLES")
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    f.summary = W.Label(f, "", "GameFontHighlight")
    f.summary:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -36)
    f.again = W.Btn(f, "Ready check", 110, function() RC:Start() end, "primary", 24)
    f.again:SetPoint("TOPRIGHT", f, "TOPRIGHT", -40, -32)
    f.rescan = W.Btn(f, "Refresh", 80, function() RC:Scan() RC:Refresh() end, nil, 24)
    f.rescan:SetPoint("RIGHT", f.again, "LEFT", -6, 0)
    local head = { "Player", "Ready", "Flask", "Elixirs", "Food", "Weapon", "World buffs", "Missing buffs" }
    local x = 8
    for i, t in ipairs(head) do
        local l = W.Label(f, t, "GameFontDisableSmall")
        l:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + x, -66)
        x = x + COLS[i].w + 8
    end
    f.list = W.CreateList(f, COLS, 8, 22)
    f.list.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -82)
    f.list.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 30)
    f.hint = W.Label(f, "Weapon oil / stone is known only from players with GuildSR (? = no addon). Players far away may show no buffs.", "GameFontDisableSmall")
    f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 16, 10)
    f:SetScale(UI:Scale())
    self.frame = f
    tinsert(UISpecialFrames, "GuildSRRaidCheckFrame")
end

function RC:Refresh()
    local f = self.frame
    if not f or not f:IsShown() then return end
    local H = ns.UI.W.HEX
    local yes, no, q = H.green .. "yes|r", H.red .. "no|r", H.muted .. "?|r"
    local rows = self:Rows()
    local nReady, nFlask, nFood, nWeap, total = 0, 0, 0, 0, #rows
    local data = {}
    for _, r in ipairs(rows) do
        local m, s = r.m, r.s
        if m.ready == "ready" then nReady = nReady + 1 end
        if not s.flask then nFlask = nFlask + 1 end
        if not s.food then nFood = nFood + 1 end
        if m.weapon == false then nWeap = nWeap + 1 end
        local ready = m.ready == "ready" and (H.green .. "Ready|r") or m.ready == "notready" and (H.red .. "Not ready|r")
            or m.ready == "afk" and (H.yellow .. "AFK|r") or (H.muted .. "...|r")
        local world = #s.world > 0 and table.concat(s.world, ", ") or (H.muted .. "-|r")
        local miss = #r.missing > 0 and (H.red .. table.concat(r.missing, ", ") .. "|r") or (H.green .. "all|r")
        local tipNames = {}
        for n in pairs(s.names or {}) do tipNames[#tipNames + 1] = n end
        table.sort(tipNames)
        data[#data + 1] = {
            cols = { ns:ClassColorName(m.name), ready, s.flask and yes or no,
                s.elixirs > 0 and (H.green .. s.elixirs .. "|r") or (s.flask and (H.muted .. "0|r") or no),
                s.food and yes or no, m.weapon == true and yes or (m.weapon == false and no or q), world, miss },
            tip = m.name .. "\n" .. (#tipNames > 0 and table.concat(tipNames, "\n") or "no buffs seen"),
        }
    end
    if #data == 0 then data[1] = { wide = true, cols = { H.muted .. "Waiting for the ready check...|r" } } end
    f.list:SetData(data)
    f.summary:SetText(string.format("Ready %s%d/%d|r   ·   no flask %d   ·   no food %d   ·   no weapon oil %d",
        nReady == total and H.green or H.yellow, nReady, total, nFlask, nFood, nWeap))
end

ns:On("GSR_RC_UPDATE", function() RC:Refresh() end)

ns:On("GSR_READY", function()
    local UI = ns.UI
    if not UI then return end
    function UI:ShowRaidCheck()
        if not RC.frame then RC:CreateWindow() end
        RC.frame:Show()
        RC:Refresh()
    end
end)
