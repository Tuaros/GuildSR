-- GuildSR - prehľad dôležitých cooldownov v raide (ako Raid Companion):
-- druid Rebirth (battle res), shaman Reincarnation (Ankh), warlock Soulstone, paladin Divine Intervention.
-- Zdroj: hráči s GuildSR posielajú presný stav iba pri zmene (správa CD) - aj po reloade a "nemá Soulstone / Ankh".
-- Combat log addony v tomto klientovi čítať nesmú (pozri nižšie).
local ADDON, ns = ...

local CD = {}
ns.Cooldowns = CD
CD.data = {}   -- [meno] = { [kľúč] = { r = zostáva sekúnd, t = GetTime() pri prijatí, no = nemá (napr. Soulstone v taške) } }

CD.LIST = {
    { key = "rebirth", class = "DRUID", name = "Rebirth", icon = "Interface\\Icons\\Spell_Nature_Reincarnation", spell = { 20484, 20739, 20742, 20747, 20748 } },
    { key = "ankh", class = "SHAMAN", name = "Reincarnation", icon = "Interface\\Icons\\INV_Jewelry_Talisman_06", spell = { 20608 }, reagent = { 17030 } },
    { key = "soulstone", class = "WARLOCK", name = "Soulstone", icon = "Interface\\Icons\\Spell_Shadow_SoulGem", items = { 5232, 16892, 16893, 16895, 16896 } },
    { key = "di", class = "PALADIN", name = "Divine Intervention", icon = "Interface\\Icons\\Spell_Nature_TimeStop", spell = { 19752 } },
}
-- Ankh: ikonka priamo z predmetu (17030), ak ju hra vie dať; inak Talisman_06
do
    local ok, ic = pcall(function()
        return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(17030)) or (GetItemIcon and GetItemIcon(17030))
    end)
    if ok and ic and (type(ic) == "number" or type(ic) == "string") then CD.LIST[2].icon = ic end
end

local GROUP_CH = { RAID = true, PARTY = true, INSTANCE_CHAT = true } -- správy o cooldownoch iba zo skupiny
local BY_CLASS = {}
for _, e in ipairs(CD.LIST) do BY_CLASS[e.class] = e end
-- dĺžka cooldownu podľa combat logu (presnú posiela GuildSR hráča)
local DUR = { rebirth = 1800, ankh = 3600, soulstone = 1800, di = 3600 }
local LOG = {
    ["Rebirth"] = { key = "rebirth", sub = "SPELL_CAST_SUCCESS" },
    ["Reincarnation"] = { key = "ankh", sub = "SPELL_CAST_SUCCESS", sub2 = "SPELL_RESURRECT" },
    ["Divine Intervention"] = { key = "di", sub = "SPELL_CAST_SUCCESS" },
    ["Soulstone Resurrection"] = { key = "soulstone", sub = "SPELL_AURA_APPLIED" },
}

---------------------------------------------------------------------------
-- môj stav
---------------------------------------------------------------------------
local function SpellCD(id)
    if C_Spell and C_Spell.GetSpellCooldown then
        local info = C_Spell.GetSpellCooldown(id)
        if type(info) == "table" then return info.startTime, info.duration end -- Remaining() ošetrí nil aj secret
    end
    if GetSpellCooldown then return GetSpellCooldown(id) end
    return 0, 0
end
local function Known(id)
    if IsPlayerSpell then return IsPlayerSpell(id) end
    if IsSpellKnown then return IsSpellKnown(id) end
    return false
end
local function ItemCount(id)
    if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(id) or 0 end
    if GetItemCount then return GetItemCount(id) or 0 end
    return 0
end
local function ItemCD(id)
    if C_Container and C_Container.GetItemCooldown then return C_Container.GetItemCooldown(id) end
    if GetItemCooldown then return GetItemCooldown(id) end
    return 0, 0
end
local function Remaining(start, dur)
    if ns.IsSecret and (ns.IsSecret(start) or ns.IsSecret(dur)) then return nil end
    start, dur = tonumber(start) or 0, tonumber(dur) or 0
    if start <= 0 or dur <= 1.5 then return 0 end -- globálny cooldown sa nepočíta
    return math.max(0, math.floor(start + dur - GetTime()))
end

-- { r = sekundy (0 = ready), no = "dôvod" } alebo nil (povolanie to nemá)
function CD:Mine()
    local _, cls = UnitClass("player")
    local e = BY_CLASS[cls or ""]
    if not e then return nil end
    if e.items then
        -- soulstone: kameň v taške a cooldown jeho použitia
        local best, hidden
        for _, id in ipairs(e.items) do
            local cnt = ItemCount(id)
            if ns.IsSecret and ns.IsSecret(cnt) then hidden = true
            elseif cnt > 0 then
                local r = Remaining(ItemCD(id))
                if r == nil then hidden = true elseif not best or r < best then best = r end
            end
        end
        -- hra hodnoty práve skrýva (napr. v boji): radšej nič neposlať než "no stone"
        if best == nil and hidden then return e, nil end
        if best == nil then
            local r
            for _, id in ipairs(e.items) do
                local x = Remaining(ItemCD(id))
                if x == nil then return e, nil end
                r = r or (x > 0 and x or nil)
            end
            if r and r > 0 then return e, { r = r } end
            return e, { no = "no stone" }
        end
        return e, { r = best }
    end
    for _, id in ipairs(e.spell) do
        if Known(id) then
            local r = Remaining(SpellCD(id))
            if r == nil then return e, nil end
            if e.reagent and r == 0 then
                local n = 0
                for _, rid in ipairs(e.reagent) do n = n + ItemCount(rid) end
                if n == 0 then return e, { no = "no Ankh" } end
            end
            return e, { r = r }
        end
    end
    -- iné ID kúzla vo Forever: skúsiť podľa mena
    local info = (C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(e.name)) or (GetSpellInfo and GetSpellInfo(e.name))
    if info then
        local r = Remaining(SpellCD(e.name))
        if r ~= nil then return e, { r = r } end
    end
    return e, { no = "not learned" }
end

function CD:Report(force)
    local ch = ns.Comm and ns.Comm:GroupChannel()
    if not ch then return end
    local e, st = self:Mine()
    if not e or not st then return end
    -- posielať iba pri zmene stavu (pripravené / beží / nemá) alebo keď sa čas pripravenosti posunie o viac
    -- ako 10 s; príjemcovia si odpočítavajú sami. Inak najviac raz za 5 minút.
    local kind = e.key .. ":" .. (st.no or ((st.r or 0) <= 0 and "ready" or "cd"))
    local ready = GetTime() + (st.r or 0)
    local changed = kind ~= self.lastKind or (st.r and st.r > 0 and math.abs(ready - (self.lastReady or 0)) > 10)
    if not force and not changed and GetTime() - (self.lastSent or 0) < 300 then return end
    self.lastKind, self.lastReady, self.lastSent = kind, ready, GetTime()
    ns.Comm:Send("CD", { k = e.key, r = st.r, no = st.no }, ch)
    self:OnInfo({ k = e.key, r = st.r, no = st.no }, ns.PlayerName())
end

-- sleduje sa daný cooldown? (okno zapnuté v Settings a typ zapnutý v malom menu okna)
function CD:Tracked(key)
    local ui = GuildSRDB.ui
    return ui.cdShown and not (type(ui.cdOff) == "table" and ui.cdOff[key]) and true or false
end

function CD:SetTracked(key, on)
    local ui = GuildSRDB.ui
    ui.cdOff = type(ui.cdOff) == "table" and ui.cdOff or {}
    ui.cdOff[key] = (not on) and true or nil
    if not on then for _, v in pairs(self.data) do v[key] = nil end end
    if on then self:SelfUpdate() self.lastReq = nil self:Request() end
    self:Refresh()
end

local NO_OK = { ["no stone"] = true, ["no Ankh"] = true, ["not learned"] = true }
function CD:OnInfo(d, sender, channel)
    if type(d) ~= "table" or type(d.k) ~= "string" then return end
    if channel and not GROUP_CH[channel] then return end
    local no = NO_OK[d.no] and d.no or nil
    local r = tonumber(d.r)
    if r and (r ~= r or r < 0) then r = nil end
    if not no and not r then return end
    if r then r = math.min(3600, math.floor(r)) end
    d = { k = d.k, r = r, no = no }
    -- vypnuté okno alebo vypnutý typ: správy ostatných ignorujeme
    if not self:Tracked(d.k) then return end
    local name = ns.Short(sender)
    if not name then return end
    self.data[name] = self.data[name] or {}
    self.data[name][d.k] = { r = d.r, no = d.no, t = GetTime() }
    self:Refresh()
end

-- combat log: niekto zo skupiny použil schopnosť
function CD:OnLog(sub, srcName, srcFlags, spellName)
    if not spellName or (ns.IsSecret and (ns.IsSecret(spellName) or ns.IsSecret(srcName))) then return end
    local l = LOG[spellName]
    if not l or (sub ~= l.sub and sub ~= l.sub2) or not srcName then return end
    local grp = (tonumber(COMBATLOG_OBJECT_AFFILIATION_MINE) or 1) + (tonumber(COMBATLOG_OBJECT_AFFILIATION_PARTY) or 2)
        + (tonumber(COMBATLOG_OBJECT_AFFILIATION_RAID) or 4)
    if tonumber(srcFlags) and type(bit) == "table" and bit.band(srcFlags, grp) == 0 then return end
    local name = ns.Short(srcName)
    if not name or not self:Tracked(l.key) then return end
    self.data[name] = self.data[name] or {}
    local cur = self.data[name][l.key]
    -- presné hlásenie od jeho GuildSR z posledných pár sekúnd má prednosť
    if cur and not cur.log and GetTime() - cur.t < 5 then return end
    self.data[name][l.key] = { r = DUR[l.key], t = GetTime(), log = true }
    self:Refresh()
end

function CD:Request()
    if not GuildSRDB.ui.cdShown then return end
    if GetTime() - (self.lastReq or -999) < 10 then return end
    self.lastReq = GetTime()
    local ch = ns.Comm and ns.Comm:GroupChannel()
    if ch then ns.Comm:Send("CDREQ", {}, ch) end
end

-- môj riadok v okne priamo z hry (bez posielania správy)
function CD:SelfUpdate()
    local e, st = self:Mine()
    if e and st then self:OnInfo({ k = e.key, r = st.r, no = st.no }, ns.PlayerName()) end
end

-- žiadosť iného hráča: odpovedať najviac raz za 10 s a viac žiadostí naraz zlúčiť do jednej odpovede
function CD:OnRequest(channel)
    if not GROUP_CH[channel or ""] then return end
    if self.replyPending then return end
    local wait = math.max(math.random() * 2, 10 - (GetTime() - (self.lastReply or -999)))
    self.replyPending = true
    C_Timer.After(wait, function()
        self.replyPending = nil
        self.lastReply = GetTime()
        self:Report(true)
    end)
end

---------------------------------------------------------------------------
-- okno
---------------------------------------------------------------------------
local ROW = 24
function CD:Create()
    if self.frame then return end
    local W, C = ns.UI.W, ns.UI.W.C
    local f = CreateFrame("Frame", "GuildSRCooldownFrame", UIParent)
    f:SetSize(220, 60)
    W.Skin(f, C.bg, C.border)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    -- presun iba v Edit Mode hry; poloha sa pamätá podľa layoutu Edit Mode
    f:SetScript("OnDragStart", function(self) if CD.editMode then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, rp, x, y = self:GetPoint()
        ns.UI:LayoutPos().cdPos = { p, rp, x, y }
    end)
    self.frame = f
    self:Place()
    f.title = W.Label(f, "RAID COOLDOWNS", "GameFontNormalSmall", C.muted)
    f.title:SetPoint("TOPLEFT", 8, -6)
    f.close = CreateFrame("Button", nil, f)
    f.close:SetSize(18, 18)
    f.close:SetPoint("TOPRIGHT", -3, -3)
    f.close.t = W.Label(f.close, "x", "GameFontHighlightSmall", C.muted)
    f.close.t:SetPoint("CENTER")
    f.close:SetScript("OnClick", function() CD:SetEnabled(false) end)
    W.Tip(f.close, "Hide", "Hides the raid cooldowns window. Turn it on again in Settings or with the button on the raid control panel.")
    -- malé nastavenia: ktoré cooldowny sledovať
    f.opt = CreateFrame("Button", nil, f)
    -- koliesko v tlmenej farbe ako "x" (bez zlatej), pri prejdení myšou svetlejšie
    f.opt:SetSize(18, 18)
    f.opt:SetPoint("RIGHT", f.close, "LEFT", 0, 0)
    f.opt.t = f.opt:CreateTexture(nil, "ARTWORK")
    f.opt.t:SetSize(11, 11)
    f.opt.t:SetPoint("CENTER", 0, 0)
    f.opt.t:SetTexture("Interface\\Buttons\\UI-OptionsButton")
    f.opt.t:SetDesaturated(true)
    local m = C.muted or { 0.6, 0.6, 0.6 }
    f.opt.t:SetVertexColor(m[1], m[2], m[3])
    f.opt:HookScript("OnEnter", function() f.opt.t:SetVertexColor(1, 1, 1) end)
    f.opt:HookScript("OnLeave", function() f.opt.t:SetVertexColor(m[1], m[2], m[3]) end)
    f.opt:SetScript("OnClick", function(btn)
        local items = { { text = W.HEX.muted .. "Track these cooldowns|r" } }
        for _, e in ipairs(CD.LIST) do
            local on = not (type(GuildSRDB.ui.cdOff) == "table" and GuildSRDB.ui.cdOff[e.key])
            items[#items + 1] = { text = "|T" .. tostring(e.icon) .. ":14:14|t " .. e.name, checked = on,
                fn = function() CD:SetTracked(e.key, not on) end }
        end
        ns.UI:ShowMenu(btn, items)
    end)
    W.Tip(f.opt, "Cooldowns to track", "Choose which cooldowns this window shows. Turned-off ones (and the whole window turned off in Settings) ignore the messages from the others.")
    f.rows = {}
    f.empty = W.Label(f, "Nobody in the group has a tracked cooldown.", "GameFontHighlightSmall", C.muted)
    f.empty:SetPoint("TOPLEFT", 8, -26)
    f.empty:SetWidth(204)
    f.empty:SetJustifyH("LEFT")
    f:SetScript("OnUpdate", function(self, el)
        self.acc = (self.acc or 0) + el
        if self.acc >= 1 then self.acc = 0 CD:Refresh() end
    end)
    f:Hide()
    self.frame = f
end

function CD:Place()
    local f = self.frame
    if not f then return end
    f:ClearAllPoints()
    local pos = ns.UI:LayoutPos().cdPos
    if type(pos) == "table" and pos[1] then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else f:SetPoint("LEFT", UIParent, "LEFT", 260, 80) end
end

-- nastavenie (Settings): okno sa ukazuje v skupine; v Edit Mode vždy (aby sa dalo presunúť)
function CD:SetEnabled(on)
    GuildSRDB.ui.cdShown = on and true or nil
    if not on then self.data = {} end
    self:UpdateShown()
    if ns.UI and ns.UI.RefreshSettings then pcall(ns.UI.RefreshSettings, ns.UI) end
end

function CD:Toggle(show)
    if show == nil then show = not GuildSRDB.ui.cdShown end
    self:SetEnabled(show)
end

function CD:UpdateShown()
    self:Create()
    local f = self.frame
    local show = (GuildSRDB.ui.cdShown and IsInGroup()) or self.editMode
    local was = f:IsShown()
    f:SetShown(show and true or false)
    local W, C = ns.UI.W, ns.UI.W.C
    W.SetBorderColor(f, self.editMode and { 0.3, 0.6, 1, 1 } or C.border)
    if show and not was and GuildSRDB.ui.cdShown then
        self:SelfUpdate()
        if IsInGroup() then self:Request() end
    end
    for _, r in ipairs(f.rows or {}) do r:EnableMouse(not self.editMode) end -- v Edit Mode ťahať aj za riadky
    if show then self:Refresh() end
end

function CD:SetEditMode(on)
    self.editMode = on and true or false
    self:UpdateShown()
end

local function Members()
    local out = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local raw, _, _, _, _, cls = GetRaidRosterInfo(i)
            local name = raw and ns.Short(raw)
            if name and not ns.IsSecret(name) and BY_CLASS[cls or ""] and CD:Tracked(BY_CLASS[cls].key) then out[#out + 1] = { name = name, class = cls } end
        end
    else
        for _, unit in ipairs({ "player", "party1", "party2", "party3", "party4" }) do
            if UnitExists(unit) then
                local raw = GetUnitName(unit, true)
                local _, cls = UnitClass(unit)
                local name = raw and ns.Short(raw)
                if name and not ns.IsSecret(name) and BY_CLASS[cls or ""] and CD:Tracked(BY_CLASS[cls].key) then out[#out + 1] = { name = name, class = cls } end
            end
        end
    end
    local order = { DRUID = 1, SHAMAN = 2, WARLOCK = 3, PALADIN = 4 }
    table.sort(out, function(a, b)
        if a.class ~= b.class then return order[a.class] < order[b.class] end
        return a.name < b.name
    end)
    return out
end

local function Fmt(s)
    s = math.floor(s)
    if s >= 3600 then return string.format("%d:%02d:%02d", math.floor(s / 3600), math.floor((s % 3600) / 60), s % 60) end
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

function CD:Refresh()
    local f = self.frame
    if not f or not f:IsShown() then return end
    local W, C = ns.UI.W, ns.UI.W.C
    local list = Members()
    for i, m in ipairs(list) do
        local r = f.rows[i]
        if not r then
            r = CreateFrame("Frame", nil, f)
            r:SetSize(208, ROW - 2)
            r:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -24 - (i - 1) * ROW)
            W.Skin(r, C.panel2, C.border2)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(18, 18)
            r.icon:SetPoint("LEFT", 2, 0)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.name = W.Label(r, "", "GameFontHighlight")
            r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
            r.name:SetWidth(110)
            r.name:SetWordWrap(false)
            r.state = W.Label(r, "", "GameFontHighlight")
            r.state:SetPoint("RIGHT", -6, 0)
            r:EnableMouse(true)
            r:SetScript("OnEnter", function(self)
                if not self.e then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.e.name, 1, 1, 1)
                GameTooltip:AddLine(ns.L(self.tip or ""), 0.8, 0.8, 0.8, true)
                GameTooltip:Show()
            end)
            r:SetScript("OnLeave", function() GameTooltip:Hide() end)
            f.rows[i] = r
        end
        local e = BY_CLASS[m.class]
        r.e = e
        r.icon:SetTexture(e.icon)
        local cc = type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[m.class]
        r.name:SetText(m.name)
        if cc then r.name:SetTextColor(cc.r, cc.g, cc.b) end
        local st
        for n, v in pairs(self.data) do if ns.SameName(n, m.name) then st = v[e.key] end end
        if not st then
            r.state:SetText("|cff7f7f7f?|r")
            r.tip = "No GuildSR on this player (or no report yet), so the cooldown can't be seen. The game doesn't let addons read the combat log."
        elseif st.no then
            r.state:SetText("|cffff7f40" .. st.no .. "|r")
            r.tip = st.no == "no stone" and "No Soulstone in the bags." or st.no == "no Ankh" and "No Ankh in the bags." or "The spell is not learned yet."
        else
            local left = math.max(0, (st.r or 0) - math.floor(GetTime() - st.t))
            r.state:SetText(left <= 0 and "|cff33ff33Ready|r" or ("|cffff5050" .. Fmt(left) .. "|r"))
            r.tip = (left <= 0 and "Ready." or ("Ready in " .. Fmt(left) .. ".")) .. (st.log and " (from the combat log)" or "")
        end
        r:Show()
    end
    for i = #list + 1, #f.rows do f.rows[i]:Hide() end
    f.empty:SetShown(#list == 0)
    f:SetHeight(math.max(56, 30 + math.max(1, #list) * ROW))
end

---------------------------------------------------------------------------
-- udalosti: po použití schopnosti / zmene skupiny poslať stav
---------------------------------------------------------------------------
-- Combat log: klient WoW Forever 1.60.x addonom zakazuje COMBAT_LOG_EVENT_UNFILTERED (už samotná registrácia
-- vyhodí okno "blocked from an action only available to the Blizzard UI"). Preto ho NEregistrujeme;
-- stav posiela GuildSR každého hráča. CD:OnLog zostáva pre prípad, že by sa combat log niekedy dal použiť.

local ev = CreateFrame("Frame")
ev:RegisterEvent("SPELL_UPDATE_COOLDOWN")
ev:RegisterEvent("BAG_UPDATE_COOLDOWN")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
local pending
ev:SetScript("OnEvent", function(_, event)
    if pending then return end
    pending = true
    C_Timer.After(event == "GROUP_ROSTER_UPDATE" and 3 or 1, function()
        pending = false
        CD:UpdateShown()
        local inGroup = IsInGroup()
        local joined = inGroup and not CD.wasInGroup
        CD.wasInGroup = inGroup
        if not inGroup then return end
        -- vynútiť iba keď som sa práve pridal do skupiny; inak len pri zmene stavu
        CD:Report(joined)
    end)
end)

ns:On("GSR_READY", function()
    GuildSRDB.ui = GuildSRDB.ui or {}
    C_Timer.After(3, function() CD:UpdateShown() end)
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("EditMode.Enter", function() CD:SetEditMode(true) end, CD)
        EventRegistry:RegisterCallback("EditMode.Exit", function() CD:SetEditMode(false) end, CD)
    end
end)
