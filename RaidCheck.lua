-- GuildSR - Ready check s prehľadom buffov a consumables (štýl MRT): riadok = hráč, stĺpec = buff,
-- v bunke ikonka buffu a zostávajúce minúty, prázdna bunka = chýba.
-- Vidí ho raid leader a asistenti (officeri, ak to data owner zapne: Buff check for officers = 1).
-- Hráč vidí v chate, čo mu chýba.
local _, ns = ...

local RC = { members = {}, reports = {} }
ns.RaidCheck = RC

---------------------------------------------------------------------------
-- Buffy (anglické názvy z hry)
---------------------------------------------------------------------------
local FLASKS = { ["Flask of the Titans"] = true, ["Distilled Wisdom"] = true, ["Supreme Power"] = true,
    ["Chromatic Resistance"] = true, ["Petrification"] = true }
local ELIXIRS = { ["Greater Agility"] = true, ["Shadow Power"] = true, ["Greater Firepower"] = true,
    ["Greater Arcane Elixir"] = true, ["Arcane Elixir"] = true, ["Mana Regeneration"] = true, ["Greater Armor"] = true,
    ["Health II"] = true, ["Frost Power"] = true, ["Greater Intellect"] = true, ["Gift of Arthas"] = true,
    ["Juju Power"] = true, ["Juju Might"] = true, ["Rage of Ages"] = true, ["Strike of the Scorpok"] = true,
    ["Infallible Mind"] = true, ["Spiritual Domination"] = true, ["Winterfall Firewater"] = true, ["Agility"] = true,
    ["Fire Power"] = true, ["Lesser Armor"] = true }
local WORLD = { ["Rallying Cry of the Dragonslayer"] = true, ["Spirit of Zandalar"] = true, ["Warchief's Blessing"] = true,
    ["Songflower Serenade"] = true, ["Fengus' Ferocity"] = true, ["Mol'dar's Moxie"] = true, ["Slip'kik's Savvy"] = true,
    ["Boon of Blackfathom"] = true }

local function IsFlask(n) return FLASKS[n] or n:find("^Flask of") ~= nil end
local function IsElixir(n) return ELIXIRS[n] or n:find("Elixir") ~= nil end
local function IsFood(n) return n:find("Well Fed") ~= nil end
local function IsWorld(n) return WORLD[n] or n:find("^Sayge's Dark Fortune") ~= nil end

local MANA = { PRIEST = true, MAGE = true, WARLOCK = true, DRUID = true, SHAMAN = true, PALADIN = true, HUNTER = true }
local PHYS = { WARRIOR = true, ROGUE = true, HUNTER = true }
-- stĺpce buffov od tried: ukážu sa, iba ak je v skupine trieda, ktorá buff dáva.
-- need = komu buff patrí (nil = všetkým); kto ho nepotrebuje, má v bunke "-"
local CLASS_COLS = {
    -- Salvation vo WoW Forever nie je (odstránená pred spustením)
    { key = "Fort",   label = "Fortitude",   class = "PRIEST",  icon = "Spell_Holy_WordFortitude", names = { "Power Word: Fortitude", "Prayer of Fortitude" } },
    { key = "Spirit", label = "Spirit", class = "PRIEST",  icon = "Spell_Holy_DivineSpirit", need = MANA, names = { "Divine Spirit", "Prayer of Spirit" } },
    { key = "Shadow", label = "Shadow Protection", class = "PRIEST", icon = "Spell_Shadow_AntiShadow", names = { "Shadow Protection", "Prayer of Shadow Protection" } },
    { key = "Mark",   label = "Mark of the Wild", class = "DRUID", icon = "Spell_Nature_Regeneration", names = { "Mark of the Wild", "Gift of the Wild" } },
    { key = "Thorns", label = "Thorns (usually only on tanks)", class = "DRUID", icon = "Spell_Nature_Thorns", need = {}, names = { "Thorns" } },
    { key = "Int",    label = "Arcane Intellect", class = "MAGE", icon = "Spell_Holy_MagicalSentry", need = MANA, names = { "Arcane Intellect", "Arcane Brilliance" } },
    { key = "Kings",  label = "Blessing of Kings", class = "PALADIN", icon = "Spell_Magic_MageArmor", names = { "Blessing of Kings", "Greater Blessing of Kings" } },
    { key = "Might",  label = "Blessing of Might", class = "PALADIN", icon = "Spell_Holy_FistOfJustice", need = PHYS, names = { "Blessing of Might", "Greater Blessing of Might" } },
    { key = "Wisdom", label = "Blessing of Wisdom", class = "PALADIN", icon = "Spell_Holy_SealOfWisdom", need = MANA, names = { "Blessing of Wisdom", "Greater Blessing of Wisdom" } },
}

local WEAPON_ICON = "Interface\\Icons\\INV_Stone_SharpeningStone_05"

---------------------------------------------------------------------------
-- Čítanie buffov: { [meno] = { icon = ..., left = minúty alebo nil } }
---------------------------------------------------------------------------
local function Auras(unit)
    local out = {}
    for i = 1, 40 do
        local name, icon, exp
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local a = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
            if a then name, icon, exp = a.name, a.icon, a.expirationTime end
        elseif UnitAura then
            local n, ic, _, _, _, e = UnitAura(unit, i, "HELPFUL")
            name, icon, exp = n, ic, e
        end
        if not name then break end
        if not (ns.IsSecret and (ns.IsSecret(name) or ns.IsSecret(exp) or ns.IsSecret(icon))) then
            local left = (type(exp) == "number" and exp > 0) and math.max(0, math.floor((exp - GetTime()) / 60 + 0.5)) or nil
            out[name] = { icon = icon, left = left }
        end
    end
    return out
end

-- olej / kameň na zbrani: hra to ukáže iba mne
local function MyWeapon()
    if not GetWeaponEnchantInfo then return nil end
    local mh, mhLeft, _, _, oh = GetWeaponEnchantInfo()
    local ohID = GetInventoryItemID and GetInventoryItemID("player", 17)
    local ohWeapon = false
    if ohID then
        -- trieda predmetu podľa čísla (2 = zbraň), nie podľa textu - funguje v každom jazyku klienta
        local info = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
        local classID = info and select(6, info(ohID))
        ohWeapon = classID == 2
    end
    local ok = (mh and true or false) and (not ohWeapon or (oh and true or false))
    return ok, (type(mhLeft) == "number" and mh) and math.floor(mhLeft / 60000 + 0.5) or nil
end

local function Summ(auras)
    local s = { auras = auras, elixirs = {}, world = {} }
    for n, a in pairs(auras) do
        if IsFlask(n) then s.flask = { n = n, icon = a.icon, left = a.left }
        elseif IsElixir(n) then s.elixirs[#s.elixirs + 1] = { n = n, icon = a.icon, left = a.left } end
        if IsFood(n) then s.food = { n = n, icon = a.icon, left = a.left } end
        if IsWorld(n) then s.world[#s.world + 1] = { n = n, icon = a.icon, left = a.left } end
    end
    table.sort(s.elixirs, function(x, y) return x.n < y.n end)
    table.sort(s.world, function(x, y) return x.n < y.n end)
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

local function AutoOpen() return not (GuildSRDB and GuildSRDB.ui and GuildSRDB.ui.rcAutoOpen == false) end

function RC:Start()
    if not IsInGroup() then ns:Print("You are not in a group.", "important") return end
    if not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
        ns:Print("Only the group leader or an assistant can start a ready check.", "important") return
    end
    if DoReadyCheck then DoReadyCheck() end
    -- okno hneď, bez ďalšieho kliku (zavrie sa samo po konci ready checku)
    self.autoShown = not (self.frame and self.frame:IsShown())
    self.members, self.reports = {}, {}
    self:Scan()
    self:Show()
end

function RC:Toggle()
    if self.frame and self.frame:IsShown() then self.frame:Hide() return end
    self.autoShown = nil
    if not self:CanView() then
        ns:Print("Only the raid leader and assistants (or officers, if the data owner allows it) can see the buff overview.", "important") return
    end
    if not IsInGroup() then ns:Print("You are not in a group.", "important") return end
    self:Scan()
    self:Show()
end

local function Units()
    local out = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do out[#out + 1] = { "raid" .. i, i } end
    else
        out[1] = { "player" }
        for i = 1, GetNumSubgroupMembers() do out[#out + 1] = { "party" .. i } end
    end
    return out
end

function RC:Scan()
    local seen = {}
    for _, e in ipairs(Units()) do
        local u, ri = e[1], e[2]
        local name = (ri and GetRaidRosterInfo(ri)) or (GetUnitName and GetUnitName(u, true)) or UnitName(u)
        name = name and not ns.IsSecret(name) and ns.Short(name) or nil
        if name then
            seen[name] = true
            local m = self.members[name] or { name = name }
            m.class = select(2, UnitClass(u))
            local auras = Auras(u)
            local rep = self.reports[name]
            if rep then
                for n, a in pairs(rep.b) do if not auras[n] then auras[n] = a end end
                m.weapon, m.weaponLeft = rep.w, rep.wl
            end
            m.addon = rep ~= nil
            m.s = Summ(auras)
            self.members[name] = m
        end
    end
    for n in pairs(self.members) do if not seen[n] then self.members[n] = nil end end
end

---------------------------------------------------------------------------
-- Udalosti ready checku
---------------------------------------------------------------------------
ns:On("READY_CHECK", function(initiator)
    RC.members, RC.reports = {}, {}
    RC.closeToken = nil
    RC.active, RC.initiator = true, initiator and ns.Short(initiator) or nil
    -- moje consumables (meno, ikonka, minúty) a zbraň pošlem do skupiny
    local mine = Auras("player")
    local list = {}
    for n, a in pairs(mine) do
        if IsFlask(n) or IsElixir(n) or IsFood(n) or IsWorld(n) then list[#list + 1] = { n, a.icon, a.left } end
    end
    local w, wl = MyWeapon()
    local ch = ns.Comm:GroupChannel()
    if ch then ns.Comm:Send("RCINFO", { b = list, w = w, wl = wl }, ch) end
    -- hráčovi: čo mu chýba
    local s = Summ(mine)
    local miss = {}
    if not s.flask and #s.elixirs == 0 then miss[#miss + 1] = "flask or elixirs" end
    if not s.food then miss[#miss + 1] = "food buff" end
    if w == false then miss[#miss + 1] = "weapon oil / stone" end
    if #miss > 0 then ns:Print("Ready check - you have no " .. table.concat(miss, ", ") .. ".") end
    if RC:CanView(initiator) then
        RC:Scan()
        if initiator and RC.members[ns.Short(initiator)] then RC.members[ns.Short(initiator)].ready = "ready" end
        if not (RC.frame and RC.frame:IsShown()) then
            if AutoOpen() then RC.autoShown = true RC:Show() end
        else
            RC:Refresh()
        end
        C_Timer.After(3, function() RC:Scan() RC:Refresh() end)
    end
end)

ns:On("READY_CHECK_CONFIRM", function(unit, isReady)
    if not RC.active or not unit then return end
    local raw = (GetUnitName and GetUnitName(unit, true)) or UnitName(unit)
    local n = raw and ns.Short(raw)
    if not n then return end
    RC.members[n] = RC.members[n] or { name = n }
    RC.members[n].ready = isReady and "ready" or "notready"
    RC:Refresh()
end)

ns:On("READY_CHECK_FINISHED", function()
    if not RC.active then return end
    RC.active = false
    for _, m in pairs(RC.members) do if not m.ready then m.ready = "afk" end end
    RC:Scan()
    RC:Refresh()
    -- flask a world buffy k raidu, ktorý vediem (tikety do tomboly)
    local raid = ns.Events and ns.Events.CurrentGuildRaid and ns.Events:CurrentGuildRaid()
    if raid then
        local b, any = {}, false
        for n, m in pairs(RC.members) do
            local s = m.s
            if s and (s.flask or #(s.world or {}) > 0) then
                b[n] = { f = s.flask and 1 or nil, w = #(s.world or {}) }
                any = true
            end
        end
        if any then ns:DoOp({ op = "rcbuffs", id = raid.id, b = b }) end
    end
    -- okno otvorené ready checkom sa po jeho konci zavrie (otvorené cez Buffs ostane)
    if RC.autoShown and RC.frame and RC.frame:IsShown() then
        local token = {}
        RC.closeToken = token
        local function tryClose()
            if RC.closeToken ~= token or not RC.frame:IsShown() then return end
            if RC.frame:IsMouseOver() then C_Timer.After(2, tryClose) return end
            RC.frame:Hide()
            RC.autoShown = nil
        end
        C_Timer.After(3, tryClose)
    end
end)

-- správa od hráča s addonom: jeho consumables (meno, ikonka, minúty) a zbraň
function RC:OnInfo(d, sender)
    if type(d) ~= "table" then return end
    local b = {}
    if type(d.b) == "table" then
        for i = 1, math.min(#d.b, 40) do
            local e = d.b[i]
            if type(e) == "table" and type(e[1]) == "string" then
                local ic = e[2]
                b[e[1]:sub(1, 60)] = { icon = (type(ic) == "number" or type(ic) == "string") and ic or nil, left = tonumber(e[3]) }
            elseif type(e) == "string" then
                b[e:sub(1, 60)] = {}
            end
        end
    end
    self.reports[ns.Short(sender)] = { b = b, w = (d.w == true) or (d.w == false and false) or nil, wl = tonumber(d.wl) }
    if self.members[ns.Short(sender)] then self:Scan() end
    self:Refresh()
end

---------------------------------------------------------------------------
-- Okno (štýl MRT)
---------------------------------------------------------------------------
local ROW_H, NAME_W, CELL = 24, 140, 30

function RC:Columns()
    local have = {}
    for _, m in pairs(self.members) do if m.class then have[m.class] = true end end
    local cols = { { key = "food", label = "Food (Well Fed)", icon = "Spell_Misc_Food" },
        { key = "flask", label = "Flask or elixirs", icon = "INV_Potion_62" },
        { key = "weapon", label = "Weapon oil / sharpening stone", icon = "INV_Stone_SharpeningStone_05" } }
    -- buffy tried: stĺpce vždy (aj keď trieda v skupine nie je - vidno, že buff chýba)
    for _, c in ipairs(CLASS_COLS) do
        cols[#cols + 1] = { key = c.key, label = c.label .. (have[c.class] and "" or "  (no " .. c.class:lower() .. " in the group)"), icon = c.icon, def = c }
    end
    cols[#cols + 1] = { key = "world", label = "World buffs (Onyxia, ZG, Rend, Songflower, Dire Maul, Darkmoon)", icon = "INV_Misc_Head_Dragon_01", n = 4 }
    return cols
end

local function NewCell(parent)
    local c = CreateFrame("Frame", nil, parent)
    c:SetSize(CELL - 4, ROW_H - 2)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(ROW_H - 4, ROW_H - 4)
    c.icon:SetPoint("CENTER")
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.txt = c:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    c.txt:SetPoint("BOTTOMRIGHT", c.icon, "BOTTOMRIGHT", 3, -2)
    c.q = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    c.q:SetPoint("CENTER")
    c:EnableMouse(true)
    c:SetScript("OnEnter", function(self)
        if not self.tipText then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.tipText, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return c
end

local function SetCell(c, icon, left, tip, q)
    c.icon:SetTexture(icon)
    c.icon:SetShown(icon ~= nil)
    c.txt:SetText(left and tostring(left) or "")
    c.q:SetText(q or "")
    c.tipText = tip
    c:Show()
end

function RC:CreateWindow()
    local W = ns.UI.W
    local f = W.Window("GuildSRRaidCheckFrame", 600, 300, "READY CHECK - BUFFS")
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    f.summary = W.Label(f, "", "GameFontHighlightSmall")
    f.summary:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -34)
    f.again = W.Btn(f, "Ready check", 100, function() RC:Start() end, "primary", 22)
    f.again:SetPoint("TOPRIGHT", f, "TOPRIGHT", -36, -30)
    f.rescan = W.Btn(f, "Refresh", 70, function() RC:Scan() RC:Refresh() end, nil, 22)
    f.rescan:SetPoint("RIGHT", f.again, "LEFT", -6, 0)
    f.heads, f.rows = {}, {}
    -- zoznam hráčov sa posúva (40 hráčov by sa na obrazovku nezmestilo)
    f.sf = W.Scroll(f)
    f.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -78)
    f.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 28)
    f.body = f.sf.content
    f.hint = W.Label(f, "Number = minutes left. Empty = missing. Weapon oil / stone only from players with GuildSR (? = no addon).", "GameFontDisableSmall")
    f.hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 8)
    f:SetScale(ns.UI:Scale())
    tinsert(UISpecialFrames, "GuildSRRaidCheckFrame")
    self.frame = f
end

function RC:Show()
    if not self.frame then self:CreateWindow() end
    self.frame:Show()
    self:Refresh()
end

function RC:SortedMembers()
    local list = {}
    for _, m in pairs(self.members) do list[#list + 1] = m end
    local order = { notready = 1, afk = 2 }
    table.sort(list, function(a, b)
        local oa, ob = order[a.ready or ""] or 3, order[b.ready or ""] or 3
        if oa ~= ob then return oa < ob end
        if (a.class or "") ~= (b.class or "") then return (a.class or "") < (b.class or "") end
        return a.name < b.name
    end)
    return list
end

function RC:Refresh()
    local f = self.frame
    if not f or not f:IsShown() then return end
    local H = ns.UI.W.HEX
    local cols = self:Columns()

    -- hlavička
    local x = NAME_W + 24
    for i, col in ipairs(cols) do
        local h = f.heads[i]
        if not h then
            h = CreateFrame("Frame", nil, f)
            h:SetSize(20, 20)
            h.tex = h:CreateTexture(nil, "ARTWORK")
            h.tex:SetAllPoints()
            h.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            h:EnableMouse(true)
            h:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(self.label or "")
                GameTooltip:Show()
            end)
            h:SetScript("OnLeave", function() GameTooltip:Hide() end)
            f.heads[i] = h
        end
        local w = CELL * (col.n or 1)
        h:ClearAllPoints()
        h:SetPoint("BOTTOM", f.sf, "TOPLEFT", x + (col.n and 12 or w / 2 - 2), 4)
        h.tex:SetTexture("Interface\\Icons\\" .. col.icon)
        h.label = col.label
        h:Show()
        col.x = x
        x = x + w
    end
    for i = #cols + 1, #f.heads do f.heads[i]:Hide() end
    local width = x + 20

    local list = self:SortedMembers()
    local nReady, nNoCons, nNoFood = 0, 0, 0
    for i, m in ipairs(list) do
        local r = f.rows[i]
        if not r then
            r = CreateFrame("Frame", nil, f.body)
            r:SetHeight(ROW_H)
            r.bg = r:CreateTexture(nil, "BACKGROUND")
            r.bg:SetAllPoints()
            r.ready = r:CreateTexture(nil, "ARTWORK")
            r.ready:SetSize(16, 16)
            r.ready:SetPoint("LEFT", r, "LEFT", 4, 0)
            r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            r.name:SetPoint("LEFT", r, "LEFT", 24, 0)
            r.name:SetWidth(NAME_W - 4)
            r.name:SetJustifyH("LEFT")
            r.name:SetWordWrap(false)
            r.cells = {}
            f.rows[i] = r
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, -(i - 1) * (ROW_H + 1))
        r:SetWidth(width - 20)
        local cc = m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
        local cr, cg, cb = cc and cc.r or 0.6, cc and cc.g or 0.6, cc and cc.b or 0.6
        r.bg:SetColorTexture(cr * 0.35, cg * 0.35, cb * 0.35, 0.55)
        r.name:SetText(m.name:match("^(%S+)") or m.name)
        r.name:SetTextColor(cr, cg, cb)
        local tex = m.ready == "ready" and "Interface\\RaidFrame\\ReadyCheck-Ready"
            or m.ready == "notready" and "Interface\\RaidFrame\\ReadyCheck-NotReady"
            or ((self.active or m.ready == "afk") and "Interface\\RaidFrame\\ReadyCheck-Waiting") or nil
        r.ready:SetTexture(tex)
        r.ready:SetShown(tex ~= nil)
        if m.ready == "ready" then nReady = nReady + 1 end

        local s = m.s or Summ({})
        if not s.flask and #s.elixirs == 0 then nNoCons = nNoCons + 1 end
        if not s.food then nNoFood = nNoFood + 1 end
        local ci = 0
        local function cell(cx)
            ci = ci + 1
            local c = r.cells[ci]
            if not c then c = NewCell(r) r.cells[ci] = c end
            c:ClearAllPoints()
            c:SetPoint("LEFT", r, "LEFT", cx, 0)
            return c
        end
        for _, col in ipairs(cols) do
            if col.key == "world" then
                for k = 1, col.n do
                    local wb = s.world[k]
                    local c = cell(col.x + (k - 1) * CELL)
                    if wb then SetCell(c, wb.icon, wb.left, wb.n) else SetCell(c, nil, nil, nil) end
                end
            elseif col.key == "food" then
                local c = cell(col.x)
                if s.food then SetCell(c, s.food.icon, s.food.left, s.food.n) else SetCell(c, nil, nil, "No food buff") end
            elseif col.key == "flask" then
                local c = cell(col.x)
                if s.flask then SetCell(c, s.flask.icon, s.flask.left, s.flask.n)
                elseif #s.elixirs > 0 then
                    local names = {}
                    for _, e in ipairs(s.elixirs) do names[#names + 1] = e.n end
                    SetCell(c, s.elixirs[1].icon, #s.elixirs > 1 and ("x" .. #s.elixirs) or s.elixirs[1].left, table.concat(names, "\n"))
                else SetCell(c, nil, nil, "No flask or elixirs") end
            elseif col.key == "weapon" then
                local c = cell(col.x)
                if m.weapon == true then SetCell(c, WEAPON_ICON, m.weaponLeft, "Weapon oil / stone")
                elseif m.weapon == false then SetCell(c, nil, nil, "No weapon oil / stone")
                else SetCell(c, nil, nil, "Unknown - no GuildSR", "?") end
            else
                local def = col.def
                local c = cell(col.x)
                local got
                for _, n in ipairs(def.names) do if s.auras[n] then got = { n = n, a = s.auras[n] } break end end
                local need = not def.need or def.need[m.class or ""]
                if got then SetCell(c, got.a.icon, got.a.left, got.n)
                elseif need then SetCell(c, nil, nil, "Missing " .. def.names[1])
                else SetCell(c, nil, nil, nil, H.muted .. "-|r") end
            end
        end
        for k = ci + 1, #r.cells do r.cells[k]:Hide() end
        r:Show()
    end
    for i = #list + 1, #f.rows do f.rows[i]:Hide() end

    local total = #list
    f.summary:SetText(string.format("Ready %s%d/%d|r   ·   no flask / elixirs %d   ·   no food %d",
        nReady == total and H.green or H.yellow, nReady, total, nNoCons, nNoFood))
    f.sf:SetContentHeight(total * (ROW_H + 1))
    f:SetSize(math.max(width, 470), 78 + math.min(20, math.max(1, total)) * (ROW_H + 1) + 34)
end

ns:On("GSR_RC_UPDATE", function() RC:Refresh() end)
ns:On("GSR_READY", function()
    if ns.UI then function ns.UI:ShowRaidCheck() RC:Show() end end
end)

---------------------------------------------------------------------------
-- Panel raid control pri okraji obrazovky (party / raid leader a asistenti).
-- Ukáže sa sám v skupine; jazýčkom ho zbalíš k okraju, pravý klik na jazýček = vľavo / vpravo
-- alebo vypnúť. Ťahaním jazýčka ho posunieš hore / dole. Vypína sa aj v Settings.
---------------------------------------------------------------------------
local function BarEnabled() return not (GuildSRDB and GuildSRDB.ui and GuildSRDB.ui.leaderBar == false) end

function RC:Pull(sec)
    if not IsInGroup() then ns:Print("You are not in a group.", "important") return end
    if not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
        ns:Print("Only the group leader or an assistant can start a pull timer.", "important") return
    end
    if C_PartyInfo and C_PartyInfo.DoCountdown then C_PartyInfo.DoCountdown(sec)
    else ns:Print("Pull timer is not available here - type /countdown " .. sec .. ".", "important") end
end

function RC:RolePoll()
    if not IsInGroup() then ns:Print("You are not in a group.", "important") return end
    if not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
        ns:Print("Only the group leader or an assistant can start a role poll.", "important") return
    end
    local fn = InitiateRolePoll or (C_PartyInfo and C_PartyInfo.InitiateRolePoll)
    if fn then fn() else ns:Print("Role poll is not available in this game version.", "important") end
end

-- tlačidlá panelu: ikonka + tooltip (názov, popis); badge = číslo na ikonke
local BTN_W, BTN_H = 34, 34
function RC:BarButtons()
    return {
        { "Ready check", function() RC:Start() end, "Interface\\RaidFrame\\ReadyCheck-Ready", "Starts a ready check and shows the buffs and consumables of your group.", nil, true },
        { "Pull 10", function() RC:Pull(10) end, "Interface\\Icons\\Ability_Warrior_Charge", "10 second pull timer for the whole group (/countdown 10).", "10" },
        { "Pull 5", function() RC:Pull(5) end, "Interface\\Icons\\Ability_Warrior_Charge", "5 second pull timer for the whole group.", "5" },
        { "Stop pull", function() RC:Pull(0) end, "Interface\\RaidFrame\\ReadyCheck-NotReady", "Cancels the pull timer.", nil, true },
        { "Role poll", function() RC:RolePoll() end, "ROLES", "Asks everyone in the group to pick their role (tank / healer / damage)." },
        { "Raid cooldowns", function() if ns.Cooldowns then ns.Cooldowns:Toggle() end end, "Interface\\Icons\\Spell_Nature_Reincarnation", "Shows the battle res (Rebirth), Ankh, Soulstone and Divine Intervention cooldowns of the group. Players need GuildSR to report theirs." },
        { "Buff assignments", function() if ns.BuffAssign then ns.BuffAssign:Toggle() end end, "Interface\\Icons\\Spell_Magic_GreaterBlessingofKings", "Who gives which buff: paladin Blessings and auras, shaman totems, curses, sunder and Fortitude / Mark of the Wild / Intellect by groups. Auto fills it in, Announce posts it to raid chat." },
        { "Break", function() RC:AskBreak() end, "Interface\\Icons\\INV_Misc_PocketWatch_01", "Starts a break: you pick how many minutes and everyone with GuildSR sees a countdown bar. Click again to change or cancel it (0)." },
        { "GuildSR", function() if ns.UI then ns.UI:Toggle() end end, "Interface\\AddOns\\GuildSR\\Media\\GuildSR", "Opens the GuildSR window.", nil, true },
    }
end

local BarSide
local function IconButton(parent, d)
    local W = ns.UI.W
    local bt = CreateFrame("Button", nil, parent)
    bt:SetSize(BTN_W, BTN_H)
    W.Skin(bt, W.C.panel2, W.C.border2)
    bt.icon = bt:CreateTexture(nil, "ARTWORK")
    bt.icon:SetPoint("TOPLEFT", 3, -3)
    bt.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    if d[3] == "ROLES" then
        -- farebné ikonky rolí: štít (tank), kríž (healer), meč (damage)
        local coords = { TANK = { 0, 19/64, 22/64, 41/64 }, HEALER = { 20/64, 39/64, 1/64, 20/64 }, DAMAGER = { 20/64, 39/64, 22/64, 41/64 } }
        local atlas = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", DAMAGER = "roleicon-tiny-dps" }
        local function role(r, size, point, x, y)
            local t = bt:CreateTexture(nil, "ARTWORK")
            t:SetSize(size, size)
            t:SetPoint(point, x, y)
            local ok = t.SetAtlas and type(C_Texture) == "table" and type(C_Texture.GetAtlasInfo) == "function" and C_Texture.GetAtlasInfo(atlas[r])
            if ok then t:SetAtlas(atlas[r]) else
                t:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-ROLES")
                t:SetTexCoord(unpack(coords[r]))
            end
            return t
        end
        bt.roles = { role("TANK", 16, "TOPLEFT", 3, -3), role("HEALER", 13, "BOTTOMLEFT", 4, 4), role("DAMAGER", 16, "RIGHT", -3, -2) }
        bt.icon:Hide()
    else
        bt.icon:SetTexture(d[3])
    end
    if not d[6] then bt.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    local hl = bt:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    if d[5] then
        bt.badge = bt:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        bt.badge:SetPoint("BOTTOMRIGHT", -2, 2)
        bt.badge:SetText(d[5])
    end
    bt:SetScript("OnClick", d[2])
    bt:SetScript("OnEnter", function(self)
        local sd = BarSide()
        GameTooltip:SetOwner(self, sd == "LEFT" and "ANCHOR_RIGHT" or sd == "TOP" and "ANCHOR_BOTTOM" or sd == "BOTTOM" and "ANCHOR_TOP" or "ANCHOR_LEFT")
        GameTooltip:SetText(d[1])
        GameTooltip:AddLine(ns.L(d[4]), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bt:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return bt
end

-- strana: LEFT / RIGHT (ikonky pod sebou) alebo TOP / BOTTOM (ikonky vedľa seba)
BarSide = function()
    local sd = ns.UI:LayoutPos().leaderBarSide
    return (sd == "LEFT" or sd == "TOP" or sd == "BOTTOM") and sd or "RIGHT"
end
local OPP = { LEFT = "RIGHT", RIGHT = "LEFT", TOP = "BOTTOM", BOTTOM = "TOP" }

function RC:PlaceBar()
    local b = self.bar
    -- panel obsahuje zabezpečené tlačidlá (značky na zemi): v boji sa nesmie presúvať
    if InCombatLockdown() then self.placePending = true return end
    self.placePending = nil
    local ui = GuildSRDB.ui
    local lp = ns.UI:LayoutPos()
    local side = BarSide()
    local horiz = side == "TOP" or side == "BOTTOM"
    local dist = tonumber(lp.leaderBarX) or 0 -- odstup od okraja
    local along = tonumber(horiz and lp.leaderBarAlong or lp.leaderBarY) or 0 -- posun pozdĺž okraja
    local collapsed = ui.leaderBarCollapsed and not RC.editMode
    local n = #b.btns
    local tabW, tabH = horiz and 70 or 22, horiz and 22 or 70
    b.tab:SetSize(tabW, tabH)
    b.tab.lbl:SetText(horiz and "GSR" or "G\nS\nR")
    b.tab.lbl:ClearAllPoints()
    b.tab.txt:ClearAllPoints()
    if horiz then
        b.tab.lbl:SetPoint("LEFT", b.tab, "LEFT", 10, 0)
        b.tab.txt:SetPoint("RIGHT", b.tab, "RIGHT", -10, 0)
    else
        b.tab.lbl:SetPoint("BOTTOM", b.tab, "BOTTOM", 0, 6)
        b.tab.txt:SetPoint("TOP", b.tab, "TOP", 0, -8)
    end
    -- položky v paneli (tlačidlá, nadpisy sekcií, značky)
    local secOpen = GuildSRDB.ui.rcSections or {}
    local len, thick
    if not horiz then
        -- bočný okraj: stĺpce (tlačidlá; nadpis sekcie; značky sekcie) smerom od okraja
        local cols, cur = {}, nil
        for _, it in ipairs(b.items) do
            if it.hdr then
                cols[#cols + 1] = { hdr = it, w = 18 }
                cur = nil
            else
                if not cur then cur = { items = {}, w = 0, sec = it.sec } cols[#cols + 1] = cur end
                table.insert(cur.items, it)
                cur.w = math.max(cur.w, it.size)
            end
        end
        local height = 0
        for _, c in ipairs(cols) do
            if not c.hdr and (not c.sec or secOpen[c.sec]) then
                local h = 6
                for _, it in ipairs(c.items) do h = h + it.size + 4 end
                c.h = h
                height = math.max(height, h)
            end
        end
        local fromEdge = side == "RIGHT" and "TOPRIGHT" or "TOPLEFT"
        local sign = side == "RIGHT" and -1 or 1
        local x = 6
        local secStart, bounds = {}, {}
        for _, c in ipairs(cols) do
            local open = not c.sec or secOpen[c.sec]
            if c.hdr then
                secStart[c.hdr.hdr] = x
                bounds[c.hdr.hdr] = x + 18
                local h = c.hdr.f
                h:ClearAllPoints()
                h:SetSize(18, math.max(60, height - 10))
                local isOpen = secOpen[c.hdr.hdr]
                -- šípka: smer, kam sa sekcia otvorí / zbalí
                h.arrow:SetText((side == "RIGHT") == (isOpen and true or false) and ">" or "<")
                h.arrow:ClearAllPoints()
                h.label:ClearAllPoints()
                h.label:SetText(h.vlabel)
                h.label:SetPoint("CENTER", h, "CENTER", 0, -6)
                h.arrow:SetPoint("BOTTOM", h.label, "TOP", 0, 6)
                h.label:Show()
                h:SetPoint(fromEdge, b.panel, fromEdge, sign * x, -5)
                h:Show()
                x = x + 18 + 4
            else
                local y = 6 + math.floor(((height - (c.h or height))) / 2)
                for _, it in ipairs(c.items) do
                    it.f:ClearAllPoints()
                    if open then
                        it.f:SetPoint(fromEdge, b.panel, fromEdge, sign * (x + (c.w - it.size) / 2), -y)
                        it.f:Show()
                        y = y + it.size + 4
                    else
                        it.f:Hide()
                    end
                end
                if open then x = x + c.w + 4 end
                if c.sec and bounds[c.sec] and open then bounds[c.sec] = x - 4 end
            end
        end
        len, thick = height + 2, x + 2
        b.panel:SetSize(thick, len)
        for key, box in pairs(b.boxes or {}) do
            box:ClearAllPoints()
            if secStart[key] then
                box:SetPoint(fromEdge, b.panel, fromEdge, sign * (secStart[key] - 3), -3)
                box:SetSize(bounds[key] - secStart[key] + 6, height - 4)
                box:Show()
            else
                box:Hide()
            end
        end
    else
        -- horný / dolný okraj: riadky (tlačidlá; nadpis sekcie; značky sekcie) smerom od okraja
        local rows, cur = {}, nil
        for _, it in ipairs(b.items) do
            if it.hdr then
                rows[#rows + 1] = { hdr = it, h = 18 }
                cur = nil
            else
                if not cur then cur = { items = {}, h = 0, sec = it.sec } rows[#rows + 1] = cur end
                table.insert(cur.items, it)
                cur.h = math.max(cur.h, it.size)
            end
        end
        -- šírka každého riadku -> riadky vycentrované v paneli
        local width = 0
        for _, r in ipairs(rows) do
            if not r.hdr and (not r.sec or secOpen[r.sec]) then
                local w = 6
                for _, it in ipairs(r.items) do w = w + it.size + 4 end
                r.w = w
                width = math.max(width, w)
            end
        end
        local y = 6
        local secStart, bounds = {}, {}
        for _, r in ipairs(rows) do
            local open = not r.sec or secOpen[r.sec]
            if r.hdr then
                secStart[r.hdr.hdr] = y
                bounds[r.hdr.hdr] = y + 18
                local h = r.hdr.f
                h:ClearAllPoints()
                h:SetSize(120, 18)
                h.arrow:SetText(secOpen[r.hdr.hdr] and "v" or ">")
                h.label:SetText(h.htitle)
                -- šípka a text spolu v strede riadku
                h.label:ClearAllPoints()
                h.label:SetPoint("CENTER", h, "CENTER", 7, 0)
                h.arrow:ClearAllPoints()
                h.arrow:SetPoint("RIGHT", h.label, "LEFT", -6, 0)
                h.label:Show()
                if side == "TOP" then h:SetPoint("TOPLEFT", b.panel, "TOPLEFT", 6, -y) else h:SetPoint("BOTTOMLEFT", b.panel, "BOTTOMLEFT", 6, y) end
                h:Show()
                y = y + 18 + 4
            else
                local x = 6 + math.floor(((width - (r.w or width))) / 2)
                for _, it in ipairs(r.items) do
                    it.f:ClearAllPoints()
                    if open then
                        if side == "TOP" then it.f:SetPoint("TOPLEFT", b.panel, "TOPLEFT", x, -y) else it.f:SetPoint("BOTTOMLEFT", b.panel, "BOTTOMLEFT", x, y) end
                        it.f:Show()
                        x = x + it.size + 4
                    else
                        it.f:Hide()
                    end
                end
                if open then y = y + r.h + 4 end
                if r.sec and bounds[r.sec] and open then bounds[r.sec] = y - 4 end
            end
        end
        len, thick = width + 2, y + 2
        b.panel:SetSize(len, thick)
        -- nadpisy sekcií cez celú šírku panela (klikateľné všade)
        for _, r in ipairs(rows) do if r.hdr then r.hdr.f:SetWidth(math.max(60, width - 10)) end end
        local anchor = side == "TOP" and "TOPLEFT" or "BOTTOMLEFT"
        local sy = side == "TOP" and -1 or 1
        for key, box in pairs(b.boxes or {}) do
            box:ClearAllPoints()
            if secStart[key] then
                box:SetPoint(anchor, b.panel, anchor, 3, sy * (secStart[key] - 3))
                box:SetSize(width - 4, bounds[key] - secStart[key] + 6)
                box:Show()
            else
                box:Hide()
            end
        end
    end
    b:ClearAllPoints()
    b.tab:ClearAllPoints()
    b.panel:ClearAllPoints()
    if collapsed then
        b.panel:Hide()
        b:SetSize(tabW, tabH)
    else
        b.panel:Show()
        if horiz then b:SetSize(math.max(len, tabW), thick + tabH) else b:SetSize(thick + tabW, math.max(len, tabH)) end
    end
    local ox, oy = 0, 0
    if side == "LEFT" then ox, oy = dist, along
    elseif side == "RIGHT" then ox, oy = -dist, along
    elseif side == "TOP" then ox, oy = along, -dist
    else ox, oy = along, dist end
    b:SetPoint(side, UIParent, side, ox, oy)
    b.tab:SetPoint(side, b, side, 0, 0)
    b.panel:SetPoint(side, b.tab, OPP[side], 0, 0)
    -- šípka na jazýčku: smer, kam sa panel otvorí / zbalí
    local open = not collapsed
    local arrows = { RIGHT = { "<", ">" }, LEFT = { ">", "<" }, TOP = { "v", "^" }, BOTTOM = { "^", "v" } }
    b.tab.txt:SetText(arrows[side][open and 2 or 1])
end

function RC:CreateBar()
    local W = ns.UI.W
    local b = CreateFrame("Frame", "GuildSRLeaderBar", UIParent)
    b:SetFrameStrata("HIGH") -- nad akčnými lištami pri okraji obrazovky
    b:SetClampedToScreen(true)
    -- jazýček pri okraji
    local tab = CreateFrame("Button", nil, b)
    tab:SetSize(22, 70)
    W.Skin(tab, W.C.bg, W.C.border)
    tab.txt = tab:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tab.txt:SetPoint("TOP", tab, "TOP", 0, -8)
    tab.lbl = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    tab.lbl:SetPoint("BOTTOM", tab, "BOTTOM", 0, 6)
    tab.lbl:SetText("G\nS\nR")
    tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    tab:RegisterForDrag("LeftButton")
    tab:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            local items = { { text = W.HEX.muted .. "Raid control|r" } }
            if RC.editMode then
                for _, sd in ipairs({ "LEFT", "RIGHT", "TOP", "BOTTOM" }) do
                    items[#items + 1] = { text = "Dock " .. sd:lower(), checked = BarSide() == sd,
                        fn = function() ns.UI:LayoutPos().leaderBarSide = sd RC:PlaceBar() end }
                end
            else
                items[#items + 1] = { text = W.HEX.muted .. "Move it in the game's Edit Mode|r" }
            end
            items[#items + 1] = { text = "Turn off (Settings to turn it on)", fn = function() GuildSRDB.ui.leaderBar = false RC:UpdateBar() end }
            ns.UI:ShowMenu(tab, items)
            return
        end
        if InCombatLockdown() then ns:Print("Can't change the panel in combat.", "important") return end
        GuildSRDB.ui.leaderBarCollapsed = not GuildSRDB.ui.leaderBarCollapsed or nil
        RC:PlaceBar()
    end)
    -- ťahanie jazýčka: iba hore / dole pozdĺž okraja
    tab:SetScript("OnDragStart", function()
        if not RC.editMode then return end
        tab.dragging = true
        tab:SetScript("OnUpdate", function()
            local cx, cy = GetCursorPosition()
            local scale = b:GetEffectiveScale()
            local us = UIParent:GetEffectiveScale()
            local side = BarSide()
            if side == "TOP" or side == "BOTTOM" then
                local half = UIParent:GetWidth() * us / scale / 2
                ns.UI:LayoutPos().leaderBarAlong = math.floor(math.max(-half + 40, math.min(half - 40, cx / scale - half)))
            else
                local half = UIParent:GetHeight() * us / scale / 2
                ns.UI:LayoutPos().leaderBarY = math.floor(math.max(-half + 40, math.min(half - 40, cy / scale - half)))
            end
            RC:PlaceBar()
        end)
    end)
    tab:SetScript("OnDragStop", function() tab.dragging = nil tab:SetScript("OnUpdate", nil) end)
    tab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("GuildSR raid control")
        GameTooltip:AddLine(ns.L("Click: open / hide.  Right-click: turn off.  To move it open the game's Edit Mode: drag it to any edge (at the top or bottom the icons are side by side). Each Edit Mode layout keeps its own position."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b.tab = tab
    -- panel s tlačidlami
    local panel = CreateFrame("Frame", nil, b)
    W.Skin(panel, W.C.bg, W.C.border)
    b.btns, b.items, b.boxes = {}, {}, {}
    for i, d in ipairs(self:BarButtons()) do
        local bt = IconButton(panel, d)
        b.btns[i] = bt
        b.items[#b.items + 1] = { f = bt, size = BTN_W }
    end
    self:AddMarkSections(b, panel)
    b.panel = panel
    -- Edit Mode z hry: modrý rámček cez panel, dá sa ťahať kamkoľvek
    local ov = CreateFrame("Button", nil, b)
    ov:SetAllPoints(b)
    ov:SetFrameLevel((b:GetFrameLevel() or 1) + 20)
    ov.tex = ov:CreateTexture(nil, "OVERLAY")
    ov.tex:SetAllPoints()
    ov.tex:SetColorTexture(0.25, 0.55, 1, 0.35)
    ov.lbl = ov:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ov.lbl:SetPoint("CENTER")
    ov.lbl:SetText("GuildSR\nRaid control")
    ov:RegisterForDrag("LeftButton")
    ov:SetScript("OnDragStart", function() b:SetMovable(true) b:StartMoving() end)
    ov:SetScript("OnDragStop", function()
        b:StopMovingOrSizing()
        RC:SaveBarPos()
        RC:PlaceBar()
    end)
    ov:Hide()
    b.overlay = ov
    b:SetScale(ns.UI:Scale())
    self.bar = b
    self:PlaceBar()
end

-- poloha po presune v Edit Mode: bližší okraj (vľavo / vpravo), odstup od neho a výška
function RC:SaveBarPos()
    local b = self.bar
    local bs, us = b:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local sw, sh = UIParent:GetWidth() * us / bs, UIParent:GetHeight() * us / bs
    local l, r, t, bo = b:GetLeft() or 0, b:GetRight() or 0, b:GetTop() or sh, b:GetBottom() or 0
    local cx, cy = (l + r) / 2, (t + bo) / 2
    -- najbližší okraj obrazovky
    local d = { LEFT = l, RIGHT = sw - r, TOP = sh - t, BOTTOM = bo }
    local side, best = "RIGHT", math.huge
    for k, v in pairs(d) do if v < best then side, best = k, v end end
    local ui = ns.UI:LayoutPos()
    ui.leaderBarSide = side
    ui.leaderBarX = math.max(0, math.floor(best))
    if side == "TOP" or side == "BOTTOM" then ui.leaderBarAlong = math.floor(cx - sw / 2)
    else ui.leaderBarY = math.floor(cy - sh / 2) end
end

function RC:PlaceBreakBar()
    local f = self.breakBar
    if not f then return end
    f:ClearAllPoints()
    local pos = ns.UI:LayoutPos().breakBarPos
    if type(pos) == "table" and pos[1] then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else f:SetPoint("TOP", UIParent, "TOP", 0, -180) end
end

function RC:SetEditMode(on)
    self.editMode = on and true or nil
    if on and not self.bar then pcall(self.CreateBar, self) end
    if self.bar then
        self.bar.overlay:SetShown(on and true or false)
        self:PlaceBar()
    end
    pcall(self.UpdateBar, self)
    pcall(self.UpdateBreakBar, self)
end

---------------------------------------------------------------------------
-- Prestávka: leader / asistent zadá minúty, všetci s GuildSR v skupine vidia odpočet.
-- Lištu presunieš iba v Edit Mode (modrý rámček); poloha sa pamätá podľa layoutu.
---------------------------------------------------------------------------
function RC:AskBreak()
    if not IsInGroup() then ns:Print("You are not in a group.", "important") return end
    if not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
        ns:Print("Only the group leader or an assistant can start a break.", "important") return
    end
    local W = ns.UI.W
    local running = self.breakEnd and self.breakEnd > GetTime()
    W.Ask(running and "Break - new length in minutes (0 = cancel the break):" or "Break - how many minutes?", running and "0" or "5", function(txt)
        local m = tonumber(txt)
        if not m or m < 0 or m > 60 then ns:Print("Enter 0 - 60 minutes.", "important") return end
        RC:SendBreak(math.floor(m * 60))
    end)
end

function RC:SendBreak(sec)
    local ch = ns.Comm:GroupChannel()
    if ch then ns.Comm:Send("BREAK", { s = sec }, ch) end
    self:StartBreak(sec, ns.PlayerName())
    local chat = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if ch and chat then
        local msg = sec > 0 and string.format("[GuildSR] Break %d min - back at %s.", math.floor(sec / 60 + 0.5), date("%H:%M", time() + sec)) or "[GuildSR] Break cancelled."
        pcall(chat, msg, ch == "RAID" and (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) and "RAID_WARNING" or ch)
    end
end

function RC:OnBreak(d, sender)
    if type(d) ~= "table" or not tonumber(d.s) then return end
    -- iba od leadra / asistenta skupiny
    local unit
    for _, e in ipairs(Units()) do
        local u = e[1]
        local raw = (e[2] and GetRaidRosterInfo(e[2])) or (GetUnitName and GetUnitName(u, true)) or UnitName(u)
        if raw and ns.SameName(raw, sender) then unit = u break end
    end
    if not unit or not (UnitIsGroupLeader(unit) or UnitIsGroupAssistant(unit)) then return end
    self:StartBreak(math.max(0, math.min(3600, math.floor(tonumber(d.s)))), sender)
end

function RC:CreateBreakBar()
    local W = ns.UI.W
    local f = CreateFrame("Frame", "GuildSRBreakBar", UIParent)
    f:SetSize(260, 26)
    W.Skin(f, W.C.bg, W.C.border)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    self.breakBar = f
    self:PlaceBreakBar()
    f.bar = CreateFrame("StatusBar", nil, f)
    f.bar:SetPoint("TOPLEFT", 3, -3)
    f.bar:SetPoint("BOTTOMRIGHT", -3, 3)
    f.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    local a = ns.UI:Accent()
    f.bar:SetStatusBarColor(a[1], a[2], a[3])
    f.txt = f.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.txt:SetPoint("CENTER")
    local function save()
        f:StopMovingOrSizing()
        local p, _, rp, x, y = f:GetPoint()
        ns.UI:LayoutPos().breakBarPos = { p, rp, x, y }
    end
    -- presun iba v Edit Mode
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function() if RC.editMode then f:StartMoving() end end)
    f:SetScript("OnDragStop", save)
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Break" .. (RC.breakBy and (" - " .. RC.breakBy) or ""))
        GameTooltip:AddLine(ns.L("Move it in the game's Edit Mode. The leader can change or cancel it with the Break button."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Edit Mode: modrý rámček
    local ov = CreateFrame("Button", nil, f)
    ov:SetAllPoints(f)
    ov:SetFrameLevel((f:GetFrameLevel() or 1) + 10)
    ov.tex = ov:CreateTexture(nil, "OVERLAY")
    ov.tex:SetAllPoints()
    ov.tex:SetColorTexture(0.25, 0.55, 1, 0.35)
    ov.lbl = ov:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ov.lbl:SetPoint("CENTER")
    ov.lbl:SetText("GuildSR break timer")
    ov:RegisterForDrag("LeftButton")
    ov:SetScript("OnDragStart", function() f:StartMoving() end)
    ov:SetScript("OnDragStop", save)
    ov:Hide()
    f.overlay = ov
    f:SetScript("OnUpdate", function(self, el)
        self.acc = (self.acc or 0) + el
        if self.acc < 0.2 then return end
        self.acc = 0
        RC:UpdateBreakBar()
    end)
    f:SetScale(ns.UI:Scale())
    f:Hide()
    self.breakBar = f
end

function RC:StartBreak(sec, by)
    if not self.breakBar then self:CreateBreakBar() end
    if sec <= 0 then
        self.breakEnd, self.breakLen, self.breakBy = nil, nil, nil
        ns:Print("Break cancelled" .. (by and (" by " .. by) or "") .. ".")
    else
        self.breakEnd, self.breakLen, self.breakBy = GetTime() + sec, sec, by
        ns:Print(string.format("Break %d min (%s).", math.floor(sec / 60 + 0.5), by or "?"))
    end
    self:UpdateBreakBar()
end

function RC:UpdateBreakBar()
    local f = self.breakBar
    if not f then
        if self.editMode then self:CreateBreakBar() f = self.breakBar else return end
    end
    f.overlay:SetShown(self.editMode and true or false)
    local left = self.breakEnd and (self.breakEnd - GetTime()) or 0
    if left <= 0 and self.breakEnd then
        self.breakEnd = nil
        if PlaySound and SOUNDKIT and SOUNDKIT.READY_CHECK then pcall(PlaySound, SOUNDKIT.READY_CHECK) end
        ns:Print("Break is over!", "important")
    end
    if self.breakEnd then
        f.bar:SetMinMaxValues(0, self.breakLen or 1)
        f.bar:SetValue(left)
        f.txt:SetText(string.format("Break  %d:%02d", math.floor(left / 60), math.floor(left % 60)))
        f:Show()
    elseif self.editMode then
        f.bar:SetMinMaxValues(0, 1) f.bar:SetValue(0.6)
        f.txt:SetText("Break  5:00")
        f:Show()
    else
        f:Hide()
    end
end

---------------------------------------------------------------------------
-- Náhrada Blizzard raid lišty (CompactRaidFrameManager vľavo): skryť ju, ak to hráč chce
---------------------------------------------------------------------------
local function HideBlizzRaidBar() return GuildSRDB and GuildSRDB.ui and GuildSRDB.ui.hideBlizzRaidBar == true end
function RC:ApplyBlizzRaidBar()
    local m = CompactRaidFrameManager
    if type(m) ~= "table" or not m.Hide then return end
    if not m.gsrHooked then
        m.gsrHooked = true
        m:HookScript("OnShow", function(self)
            if HideBlizzRaidBar() and not InCombatLockdown() then self:Hide() end
        end)
    end
    if InCombatLockdown() then return end
    -- ukázať späť iba vtedy, keď sme ho skryli my (iné addony ho môžu skrývať samé)
    if HideBlizzRaidBar() then
        if m:IsShown() then m:Hide() end
        RC.hidBlizz = true
    elseif RC.hidBlizz then
        RC.hidBlizz = nil
        if IsInGroup() and not m:IsShown() then m:Show() end
    end
end

-- Značky: na cieľ (raid target icons) a na zem (world markers, ak ich hra má)
local MARK_SIZE = 28
local GROUND_ICON = { 6, 4, 3, 7, 1, 2, 5, 8 } -- poradie farieb značiek na zemi (modrá, zelená, fialová, ...)
local function MarkIcon(i) return "Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i end

function RC:AddMarkSections(b, panel)
    local W = ns.UI.W
    local function header(key, title, tip, boxBg)
        local h = CreateFrame("Button", nil, panel)
        h:SetSize(BTN_W, 18)
        h.arrow = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h.arrow:SetPoint("LEFT", h, "LEFT", 4, 0)
        h.label = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h.label:SetPoint("LEFT", h.arrow, "RIGHT", 6, 0)
        h.label:SetText(title)
        h.htitle = title
        -- zvislý nápis pre bočný okraj (písmená pod sebou)
        h.vlabel = (title:match("^(%S+)") or title):upper():gsub(".", "%0\n"):sub(1, -2)
        h.label:Hide()
        local hl = h:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.1)
        h:SetScript("OnClick", function()
            if InCombatLockdown() then ns:Print("Can't change the panel in combat.", "important") return end
            GuildSRDB.ui.rcSections = GuildSRDB.ui.rcSections or {}
            GuildSRDB.ui.rcSections[key] = not GuildSRDB.ui.rcSections[key] or nil
            RC:PlaceBar()
        end)
        h:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(title)
            GameTooltip:AddLine(ns.L(tip), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        h:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b.items[#b.items + 1] = { f = h, size = 18, hdr = key }
        -- rámček okolo sekcie (nadpis + značky), aby bolo jasné, čo k čomu patrí
        local box = CreateFrame("Frame", nil, panel)
        box:SetFrameLevel(panel:GetFrameLevel() or 1)
        W.Skin(box, boxBg or { 0.10, 0.12, 0.16, 0.9 }, W.C.border2)
        b.boxes = b.boxes or {}
        b.boxes[key] = box
    end
    local function tipped(bt, title, tip)
        bt:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(title)
            if tip then GameTooltip:AddLine(ns.L(tip), 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        bt:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local function markBtn(tex, secure, crop)
        local bt = CreateFrame("Button", nil, panel, secure and "SecureActionButtonTemplate" or nil)
        bt:SetSize(MARK_SIZE, MARK_SIZE)
        W.Skin(bt, W.C.panel2, W.C.border2)
        bt.icon = bt:CreateTexture(nil, "ARTWORK")
        bt.icon:SetPoint("TOPLEFT", 3, -3)
        bt.icon:SetPoint("BOTTOMRIGHT", -3, 3)
        bt.icon:SetTexture(tex)
        local hl = bt:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.15)
        return bt
    end
    local NAMES = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
    -- značky na cieľ
    header("unit", "Unit marks", "Click to show / hide marks for your target.")
    -- zabezpečené tlačidlá z hry (type "raidtarget"): fungujú, aj keď hra značky addonom nedovolí priamo
    for i = 8, 1, -1 do
        local bt = markBtn(MarkIcon(i), true)
        bt:RegisterForClicks("AnyUp", "AnyDown")
        bt:SetAttribute("type", "raidtarget")
        bt:SetAttribute("unit", "target")
        bt:SetAttribute("marker", i)
        bt:SetAttribute("action", "set")
        tipped(bt, NAMES[i], "Puts this mark on your target.")
        b.items[#b.items + 1] = { f = bt, size = MARK_SIZE, sec = "unit" }
    end
    local clr = markBtn("Interface\\RaidFrame\\ReadyCheck-NotReady", true)
    clr:RegisterForClicks("AnyUp", "AnyDown")
    clr:SetAttribute("type", "raidtarget")
    clr:SetAttribute("unit", "target")
    clr:SetAttribute("action", "clear")
    tipped(clr, "Clear mark", "Removes the mark from your target.")
    b.items[#b.items + 1] = { f = clr, size = MARK_SIZE, sec = "unit" }
    -- značky na zem (zabezpečené tlačidlá z hry)
    if type(PlaceRaidMarker) ~= "function" then return end
    header("ground", "Ground marks", "Click to show / hide marks you place on the ground.", { 0.10, 0.17, 0.12, 0.9 })
    -- vzhľad odlišný od značiek na cieľ: podfarbené pozadie a rám vo farbe značky na zemi + šípka "na zem"
    local GCOLOR = { { 0.24, 0.55, 1 }, { 0.28, 0.82, 0.29 }, { 0.76, 0.36, 0.95 }, { 1, 0.29, 0.29 },
        { 1, 0.88, 0.29 }, { 1, 0.60, 0.18 }, { 0.81, 0.84, 0.88 }, { 0.95, 0.95, 0.95 } }
    local function groundLook(bt, c)
        W.Fill(bt.bgTex, { c[1] * 0.25, c[2] * 0.25, c[3] * 0.25, 0.95 })
        W.SetBorderColor(bt, { c[1], c[2], c[3], 1 })
        bt.arrow = bt:CreateTexture(nil, "OVERLAY")
        bt.arrow:SetSize(11, 11)
        bt.arrow:SetPoint("BOTTOMRIGHT", bt, "BOTTOMRIGHT", 1, -1)
        bt.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    end
    local GNAMES = { "Blue (square)", "Green (triangle)", "Purple (diamond)", "Red (cross)", "Yellow (star)", "Orange (circle)", "Silver (moon)", "White (skull)" }
    -- rovnaké poradie ako značky na cieľ: lebka, kríž, štvorec, mesiac, trojuholník, diamant, kruh, hviezda
    for _, i in ipairs({ 8, 4, 1, 7, 2, 3, 6, 5 }) do
        local bt = markBtn(MarkIcon(GROUND_ICON[i]), true)
        groundLook(bt, GCOLOR[i])
        bt:RegisterForClicks("AnyUp", "AnyDown")
        bt:SetAttribute("type", "worldmarker")
        bt:SetAttribute("marker", i)
        bt:SetAttribute("action", "set")
        tipped(bt, GNAMES[i] .. " ground mark", "Click, then click on the ground to place it.")
        b.items[#b.items + 1] = { f = bt, size = MARK_SIZE, sec = "ground" }
    end
    -- zmazať všetky: osem farebných bodiek prečiarknutých (nie červený krížik, ten sa pletie so značkou Cross)
    local gclr = markBtn(nil, true)
    for k = 1, 8 do
        local dot = gclr:CreateTexture(nil, "ARTWORK")
        dot:SetSize(4, 4)
        dot:SetPoint("TOPLEFT", gclr, "TOPLEFT", 5 + ((k - 1) % 4) * 5, -9 - math.floor((k - 1) / 4) * 6)
        local c = GCOLOR[k]
        dot:SetColorTexture(c[1], c[2], c[3], 1)
    end
    local slash = gclr:CreateTexture(nil, "OVERLAY")
    slash:SetSize(2, MARK_SIZE + 4)
    slash:SetPoint("CENTER")
    slash:SetColorTexture(1, 0.35, 0.35, 1)
    if slash.SetRotation then slash:SetRotation(math.rad(-45)) end
    gclr:RegisterForClicks("AnyUp", "AnyDown")
    gclr:SetAttribute("type", "worldmarker")
    gclr:SetAttribute("action", "clear")
    tipped(gclr, "Clear ground marks", "Removes all ground marks.")
    b.items[#b.items + 1] = { f = gclr, size = MARK_SIZE, sec = "ground" }
end

function RC:UpdateBar()
    if not ns.UI or not ns.UI.W or not GuildSRDB then return end
    local lead = IsInGroup() and (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player"))
    local show = (self.forceBar or self.editMode or (BarEnabled() and lead)) and true or false
    if InCombatLockdown() then self.placePending = true return end
    if show and not self.bar then self:CreateBar() end
    if self.bar then self.bar:SetShown(show) end
end

-- /gsr panel: ukáže / skryje panel aj mimo skupiny (napr. na nastavenie polohy)
function RC:ToggleBarCommand()
    self.forceBar = not (self.bar and self.bar:IsShown()) or nil
    if self.forceBar and GuildSRDB.ui.leaderBar == false then GuildSRDB.ui.leaderBar = true end
    local ok, err = pcall(self.UpdateBar, self)
    if not ok then ns:Print("Raid control panel error: " .. tostring(err), "important") return end
    local b = self.bar
    if b and b:IsShown() then
        local x, y = b:GetCenter()
        ns:Print(string.format("Raid control panel shown at the %s edge (center %d, %d; screen %d x %d).",
            BarSide():lower(), math.floor(x or -1), math.floor(y or -1),
            math.floor(UIParent:GetWidth()), math.floor(UIParent:GetHeight())), "important")
    else
        ns:Print("Raid control panel hidden.", "important")
    end
end

local barPending = false
local function BarSoon()
    if barPending then return end
    barPending = true
    C_Timer.After(0.5, function()
        barPending = false
        pcall(RC.ApplyBlizzRaidBar, RC)
        local ok, err = pcall(RC.UpdateBar, RC)
        if not ok and not RC.barErr then RC.barErr = true ns:Print("Raid control panel error: " .. tostring(err), "important") end
    end)
end
ns:On("PLAYER_REGEN_ENABLED", function()
    if RC.placePending then RC.placePending = nil if RC.bar then RC:PlaceBar() end BarSoon() end
    if RC.scalePending then RC.scalePending = nil pcall(ns.UI.ApplyScale, ns.UI) end
    -- tlačidlá závislé od boja (napr. Apply to raid) sa po boji odomknú
    if ns.UI and ns.UI.frame and ns.UI.frame:IsShown() then pcall(ns.UI.Refresh, ns.UI) end
end)
ns:On("GROUP_ROSTER_UPDATE", BarSoon)
ns:On("PARTY_LEADER_CHANGED", BarSoon)
ns:On("PLAYER_ENTERING_WORLD", BarSoon)
ns:On("GSR_READY", function()
    C_Timer.After(2, BarSoon)
    -- Edit Mode z hry (ak ho tento klient má)
    if type(EventRegistry) == "table" and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("EditMode.Enter", function() RC:SetEditMode(true) end, RC)
        EventRegistry:RegisterCallback("EditMode.Exit", function() RC:SetEditMode(false) end, RC)
    elseif type(EditModeManagerFrame) == "table" then
        EditModeManagerFrame:HookScript("OnShow", function() RC:SetEditMode(true) end)
        EditModeManagerFrame:HookScript("OnHide", function() RC:SetEditMode(false) end)
    end
end)
