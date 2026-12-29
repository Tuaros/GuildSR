-- GuildSR - záložka Groups: group builder (8 skupín po 5), ťahanie hráčov, návrhy, použitie v raide
local ADDON, ns = ...
local UI = ns.UI
local W = UI.W
local C = W.C
local H = W.HEX
local G = ns.Groups

local POOL_W, BOX_W, BOX_H, ROW = 220, 191, 232, 22
local BUFF_SIZE, PER_ROW, MAX_BUFFS = 22, 7, 14
local ROLE_ORDER = { TANK = 1, HEAL = 2, MDPS = 3, RDPS = 4 }
local ROLE_TAG = { TANK = "|cff60a5faT|r", HEAL = "|cff4ade80H|r", MDPS = "|cfff87171M|r", RDPS = "|cfffacc15R|r" }
local ROLE_NAME = { TANK = "Tank", HEAL = "Healer", MDPS = "Melee", RDPS = "Ranged" }

---------------------------------------------------------------------------
-- tlačidlo hráča (v zozname aj v skupine)
---------------------------------------------------------------------------
local function PlayerButton(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(ROW - 2)
    W.Skin(b, C.panel2, C.border2)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.07)
    b.cls = W.ClassIcon(b, 14)
    b.cls:SetPoint("LEFT", 4, 0)
    b.name = W.Label(b, "", "GameFontHighlightSmall")
    b.name:SetPoint("LEFT", b.cls, "RIGHT", 5, 0)
    b.name:SetPoint("RIGHT", b, "RIGHT", -22, 0)
    b.name:SetWordWrap(false)
    b.role = W.Label(b, "", "GameFontHighlightSmall")
    b.role:SetPoint("RIGHT", -6, 0)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function(self, btn)
        if not UI:GBCanEdit() then return end
        if btn == "RightButton" then
            local d = UI:GBDraft()
            if self.info and self.info.placeholder and d and not d.map[self.player] then UI:GBRemovePlaceholder(self.player) return end
            UI:GBAssign(self.player, nil)
            return
        end
        UI.gbSel = UI.gbSel ~= self.player and self.player or nil
        UI:RefreshGroups()
    end)
    b:SetScript("OnDragStart", function(self) if UI:GBCanEdit() then UI:GBDragStart(self.player) end end)
    b:SetScript("OnDragStop", function() UI:GBDrop() end)
    b:SetScript("OnEnter", function(self)
        local p = self.info
        if not p then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.player, 1, 1, 1)
        GameTooltip:AddLine(ns.L((ROLE_NAME[p.role] or "?") .. (p.spec and (" - " .. p.spec) or "")), 0.8, 0.8, 0.8)
        local st = p.placeholder and "Spec without a player (planning slot)" or p.status == "signed" and "Signed up" or p.status == "tentative" and "Tentative" or p.status == "bench" and "Bench OK"
            or p.status == "raid" and "In the raid (no signup)" or nil
        if st then GameTooltip:AddLine(ns.L(st), 0.6, 0.6, 0.6) end
        if p.inRaid then GameTooltip:AddLine(ns.L("In the raid now: group " .. tostring(p.sub)), 0.4, 0.8, 1) end
        if UI:GBCanEdit() then GameTooltip:AddLine(ns.L("Drag to a group, or click and then click a group. Right-click: back to the list."), 0.6, 0.6, 0.6, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

local function SetPlayer(b, name, info)
    b.player, b.info = name, info
    -- ikonka speku (talentov), keď ho poznáme zo signupu; inak ikonka povolania
    local si = info and info.spec and ns.Signups:SpecInfo(info.class or W.ClassOf(name), info.spec)
    if si then
        b.cls:SetTexture(si.icon)
        b.cls:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.cls:SetVertexColor(1, 1, 1)
    else
        W.SetClassIcon(b.cls, name)
    end
    if info and info.placeholder then
        local cc = type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[info.class or ""]
        local hex = cc and string.format("|cff%02x%02x%02x", math.floor(cc.r * 255), math.floor(cc.g * 255), math.floor(cc.b * 255)) or ""
        b.name:SetText(hex .. name .. "|r" .. H.muted .. " (slot)|r")
        b.role:SetText(ROLE_TAG[info.role or ""] or "")
        W.SetBorderColor(b, UI.gbSel == name and UI:Accent() or { 0.35, 0.35, 0.45, 1 })
        b:Show()
        return
    end
    b.name:SetText(ns:ClassColorName(name) .. ((info and info.status == "bench") and (H.muted .. " (bench)|r")
        or (info and info.status == "tentative") and (H.muted .. " (tent.)|r") or ""))
    b.role:SetText(ROLE_TAG[info and info.role or ""] or "")
    if UI.gbSel == name then
        local a = UI:Accent()
        W.SetBorderColor(b, a)
    else
        W.SetBorderColor(b, C.border2)
    end
    b:Show()
end

---------------------------------------------------------------------------
-- stránka
---------------------------------------------------------------------------
function UI:BuildGroupsPage(p)
    self.gbh = self:PageHeader(p, true)
    self.gbh.crumb:SetText("Groups")
    self.gbh.title:SetText("Raid groups")
    self.gbh.sub:SetText("Plan the groups, share them and move everyone with one click")

    -- vľavo: hráči bez skupiny
    local pool = W.Panel(p)
    pool:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -96)
    pool:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 16, 64)
    pool:SetWidth(POOL_W)
    self.gbPool = pool
    pool.cap = W.Caption(pool, "PLAYERS")
    pool.cap:SetPoint("TOPLEFT", 10, -8)
    local sf = W.Scroll(pool)
    sf:SetPoint("TOPLEFT", pool, "TOPLEFT", 6, -26)
    sf:SetPoint("BOTTOMRIGHT", pool, "BOTTOMRIGHT", -6, 6)
    pool.sf, pool.btns = sf, {}
    pool.empty = W.Label(sf.content, "", "GameFontHighlightSmall", C.muted)
    pool.empty:SetPoint("TOPLEFT", 4, -4)
    pool.empty:SetWidth(POOL_W - 24)
    pool.empty:SetJustifyH("LEFT")
    pool:EnableMouse(true)

    -- skupiny 2 x 4
    self.gbBoxes = {}
    for g = 1, G.MAX do
        local col, row = (g - 1) % 4, math.floor((g - 1) / 4)
        local box = CreateFrame("Button", nil, p)
        box:SetSize(BOX_W, BOX_H)
        box:SetPoint("TOPLEFT", p, "TOPLEFT", 16 + POOL_W + 16 + col * (BOX_W + 8), -96 - row * (BOX_H + 8))
        W.Skin(box, C.panel, C.border2)
        box.title = W.Label(box, "Group " .. g, "GameFontNormal")
        box.title:SetPoint("TOPLEFT", 8, -6)
        box.count = W.Label(box, "", "GameFontHighlightSmall", C.muted)
        box.count:SetPoint("TOPRIGHT", -8, -8)
        box.btns = {}
        for i = 1, G.SIZE do
            local b = PlayerButton(box)
            b:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -24 - (i - 1) * ROW)
            b:SetPoint("RIGHT", box, "RIGHT", -6, 0)
            box.btns[i] = b
        end
        -- bunka s buffmi (ikonky s tooltipom)
        local top = -24 - G.SIZE * ROW - 2
        box.buffCell = CreateFrame("Frame", nil, box)
        box.buffCell:SetPoint("TOPLEFT", box, "TOPLEFT", 6, top)
        box.buffCell:SetPoint("RIGHT", box, "RIGHT", -6, 0)
        box.buffCell:SetHeight(2 * (BUFF_SIZE + 3) + 4)
        W.Skin(box.buffCell, C.panel2, C.border2)
        box.buffCell.none = W.Label(box.buffCell, "no buffs", "GameFontDisableSmall")
        box.buffCell.none:SetPoint("LEFT", 6, 0)
        box.buffs = {}
        for k = 1, MAX_BUFFS do
            local bf = CreateFrame("Frame", nil, box.buffCell)
            bf:SetSize(BUFF_SIZE, BUFF_SIZE)
            -- 7 v riadku, potom ďalší riadok
            local col, rowN = (k - 1) % PER_ROW, math.floor((k - 1) / PER_ROW)
            bf:SetPoint("TOPLEFT", box.buffCell, "TOPLEFT", 3 + col * (BUFF_SIZE + 3), -3 - rowN * (BUFF_SIZE + 3))
            W.Skin(bf, C.panel2, C.border2)
            bf.tex = bf:CreateTexture(nil, "ARTWORK")
            bf.tex:SetPoint("TOPLEFT", 1, -1)
            bf.tex:SetPoint("BOTTOMRIGHT", -1, 1)
            bf.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            bf.count = W.Label(bf, "", "NumberFontNormalSmall")
            bf.count:SetPoint("BOTTOMRIGHT", 2, -1)
            bf:EnableMouse(true)
            bf:SetScript("OnEnter", function(self)
                if not self.hint then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.hint.name, 1, 1, 1)
                local h = self.hint
                if h.debuff then GameTooltip:AddLine(ns.L("Debuff on the boss"), 1, 0.45, 0.45)
                elseif h.raid then GameTooltip:AddLine(ns.L("Whole raid"), 0.4, 0.8, 1)
                else GameTooltip:AddLine(ns.L("This group only"), 1, 0.82, 0) end
                GameTooltip:AddLine(ns.L(h.desc), 0.8, 0.8, 0.8, true)
                if h.who then GameTooltip:AddLine(ns.L("From: " .. h.who), 1, 1, 1, true) end
                if self.more then GameTooltip:AddLine(ns.L("Also: " .. self.more), 0.6, 0.6, 0.6, true) end
                GameTooltip:Show()
            end)
            bf:SetScript("OnLeave", function() GameTooltip:Hide() end)
            box.buffs[k] = bf
        end
        -- bunka s poznámkou (čo chýba)
        box.noteCell = CreateFrame("Frame", nil, box)
        box.noteCell:SetPoint("TOPLEFT", box.buffCell, "BOTTOMLEFT", 0, -3)
        box.noteCell:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -6, 6)
        W.Skin(box.noteCell, C.panel2, C.border2)
        box.note = W.Label(box.noteCell, "", "GameFontHighlightSmall")
        box.note:SetPoint("TOPLEFT", 6, -4)
        box.note:SetPoint("BOTTOMRIGHT", -6, 4)
        box.note:SetJustifyH("LEFT")
        box.note:SetJustifyV("TOP")
        box.g = g
        box:SetScript("OnClick", function() if UI.gbSel and UI:GBCanEdit() then UI:GBAssign(UI.gbSel, g) end end)
        self.gbBoxes[g] = box
    end

    -- popis / stav pod skupinami
    self.gbInfo = W.Label(p, "", "GameFontHighlightSmall", C.text)
    self.gbInfo:SetPoint("TOPLEFT", p, "TOPLEFT", 16 + POOL_W + 16, -96 - 2 * (BOX_H + 8) - 2)
    self.gbInfo:SetPoint("RIGHT", p, "RIGHT", -16, 0)
    self.gbInfo:SetJustifyH("LEFT")
    self.gbInfo:SetJustifyV("TOP")
    self.gbInfo:SetSpacing(3)

    -- tlačidlá dole
    local x = 16
    local function add(text, w, fn, style, tipTitle, tip)
        local b = W.Btn(p, text, w, fn, style, 30)
        b:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", x, 22)
        x = x + w + 8
        if tip then W.Tip(b, tipTitle or text, tip) end
        return b
    end
    self.gbAuto = add("Auto", 70, function() UI:GBUsePreset("smart") end, nil, "Auto",
        "Splits everyone automatically by the buffs that reach only the party: tanks and melee with a paladin (Devotion / Retribution), casters with a shaman (Mana Spring) and the shadow priest, healers together with a shaman and a paladin. Bench and Tentative go last.")
    self.gbIdeas = add("Ideas...", 90, function(btn) UI:GBIdeasMenu(btn) end, nil, "Ideas",
        "Ready-made ways to build the groups, with a short explanation of each.")
    self.gbFromRaid = add("From raid", 96, function() UI:GBFromRaid() end, nil, "From raid",
        "Takes the groups everyone is in right now in the game raid.")
    self.gbClear = add("Clear", 70, function() UI:GBClear() end, nil, "Clear", "Moves everyone back to the list.")
    self.gbSave = add("Save & share", 120, function() UI:GBSave() end, "primary", "Save & share",
        "Saves the plan for this raid and sends it to the guild. Every player sees their group in this tab and gets a message.")
    self.gbRevert = add("Revert", 70, function() UI:GBRevert() end, nil, "Revert", "Throws away your unsaved changes.")
    -- ikonky spekov: potiahni do skupiny = slot bez hráča (plán, kým nie sú všetci prihlásení)
    local pal = CreateFrame("Frame", nil, p)
    pal:SetHeight(52)
    pal:SetPoint("TOPRIGHT", p, "TOPRIGHT", -40, -41)
    self.gbAddSpec = pal
    -- dva riadky po povolaniach (24 px ikonky, medzera medzi povolaniami)
    local rows = { { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST" }, { "SHAMAN", "MAGE", "WARLOCK", "DRUID" } }
    local ICON, STEP, GAP = 24, 26, 8
    local rowW = {}
    for r, list in ipairs(rows) do
        local w = 0
        for ci, cls in ipairs(list) do w = w + (ci > 1 and GAP or 0) + #(ns.Signups.SPECS[cls] or {}) * STEP end
        rowW[r] = w
    end
    local width = math.max(rowW[1], rowW[2])
    for r, list in ipairs(rows) do
    local px = width - rowW[r] -- zarovnať doprava
    for ci, cls in ipairs(list) do
        if ci > 1 then px = px + GAP end
        for _, sp in ipairs(ns.Signups.SPECS[cls] or {}) do
            local spec, role, icon = sp[1], sp[2], sp[3]
            local ib = CreateFrame("Button", nil, pal)
            ib:SetSize(ICON, ICON)
            ib:SetPoint("TOPLEFT", pal, "TOPLEFT", px, -(r - 1) * (ICON + 4))
            px = px + STEP
            W.Skin(ib, C.panel2, C.border2)
            local cc = type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[cls]
            if cc then W.SetBorderColor(ib, { cc.r, cc.g, cc.b, 1 }) end
            ib.tex = ib:CreateTexture(nil, "ARTWORK")
            ib.tex:SetPoint("TOPLEFT", 1, -1)
            ib.tex:SetPoint("BOTTOMRIGHT", -1, 1)
            ib.tex:SetTexture("Interface\\Icons\\" .. icon)
            ib.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            local hl = ib:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.15)
            ib:RegisterForDrag("LeftButton")
            ib:SetScript("OnDragStart", function()
                if UI:GBCanEdit() then UI:GBDragStart(nil, { class = cls, spec = spec, role = role, icon = icon }) end
            end)
            ib:SetScript("OnDragStop", function() UI:GBDrop() end)
            ib:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            ib:SetScript("OnClick", function(_, btn)
                if not UI:GBCanEdit() then return end
                if btn == "RightButton" then UI:GBRemoveAllPlaceholders() else UI:GBAddPlaceholder(cls, spec, role) end
            end)
            ib:SetScript("OnEnter", function(self)
                local cname = (type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE[cls]) or cls
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                GameTooltip:SetText(spec .. " " .. cname, cc and cc.r or 1, cc and cc.g or 1, cc and cc.b or 1)
                GameTooltip:AddLine(ns.L(ROLE_NAME[role] or role), 0.8, 0.8, 0.8)
                GameTooltip:AddLine(ns.L("Drag into a group to plan a slot for this spec before everyone signs up (click: add it to the list). Right-click a slot in the list to remove it, right-click here to remove all slots."), 0.6, 0.6, 0.6, true)
                GameTooltip:Show()
            end)
            ib:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
    end
    end
    pal:SetWidth(width)
    self.gbAutoGroups = W.Btn(p, "Auto groups", 120, function()
        GuildSRDB.ui.autoGroups = not GuildSRDB.ui.autoGroups or nil
        UI:RefreshGroups()
    end, nil, 30)
    self.gbAutoGroups:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -16 - 130 - 8, 22)
    W.Tip(self.gbAutoGroups, "Auto groups", "On (lit): everyone who joins the raid - for example after Invite signups - goes straight into their planned group - the plan you see here (saved or not), otherwise the saved plan of the nearest open raid. Players already in the raid are not moved; if the group is full or the player isn't in the plan, chat says so. During combat it waits until the fight ends.\n\nOff: players join the group the game puts them in; use Apply to raid to move everyone.")
    self.gbBuffs = W.Btn(p, "Buffs", 80, function() if ns.BuffAssign then ns.BuffAssign:Toggle() end end, nil, 30)
    self.gbBuffs:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -16 - 130 - 8 - 120 - 8, 22)
    W.Tip(self.gbBuffs, "Buffs", "Who gives which buff in this raid: paladin Blessing, aura and judgement, shaman totems, curses, sunder and Fortitude / Mark of the Wild / Intellect by groups. The raid lead fills it in, everyone can look.")
    self.gbApply = W.Btn(p, "Apply to raid", 130, function() UI:GBApply() end, "success", 30)
    self.gbApply:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -16, 22)
    W.Tip(self.gbApply, "Apply to raid", "Moves the players in your game raid into their planned groups (raid leader or assistant, not in combat). Players who are not in the raid are skipped.")
end

---------------------------------------------------------------------------
-- stav: rozpracovaný plán (draft) pre vybraný raid
---------------------------------------------------------------------------
function UI:GBRaid()
    local r = self.selectedRaid and ns:GetRaid(self.selectedRaid)
    if r and r.status ~= "closed" then return r end
    return r
end

function UI:GBCanEdit()
    local r = self:GBRaid()
    return r and r.status ~= "closed" and ns:CanManage(r) or false
end

function UI:GBDraft()
    local r = self:GBRaid()
    if not r then self.gbDraft = nil return nil end
    local d = self.gbDraft
    if not d or d.raidId ~= r.id or (not d.dirty and d.t ~= r.groupsT) then
        d = { raidId = r.id, map = ns.DeepCopy(r.groups or {}), ph = ns.DeepCopy(r.groupsPh or {}), t = r.groupsT, dirty = false }
        self.gbDraft = d
    end
    return d
end

local function GroupSize(map, g)
    local n = 0
    for _, v in pairs(map) do if v == g then n = n + 1 end end
    return n
end

function UI:GBAssign(name, g)
    local d = self:GBDraft()
    if not d or not name then return end
    if g and d.map[name] ~= g and GroupSize(d.map, g) >= G.SIZE then
        ns:Print("Group " .. g .. " is full (5 players). Move someone out first.", "important")
        return
    end
    d.map[name] = g
    d.dirty = true
    self.gbSel = nil
    self:RefreshGroups()
end

-- hráči + náhradníci (spek bez hráča)
function UI:GBPlayers(r, d)
    local list = r and G:Players(r) or {}
    for name, e in pairs(d and d.ph or {}) do
        list[#list + 1] = { name = name, class = e.class, spec = e.spec, role = e.role or "MDPS", status = "signed", placeholder = true }
    end
    return list
end

function UI:GBUsePreset(key)
    local d, r = self:GBDraft(), self:GBRaid()
    local preset = G:Preset(key)
    if not d or not preset then return end
    d.map = preset.run(self:GBPlayers(r, d))
    d.dirty = true
    -- krátko (celý popis by prebehol cez tlačidlá); celý popis je v tooltipe Ideas...
    self.gbNote = H.yellow .. preset.name .. ":|r " .. ((ns.L(preset.desc or "")):match("^(.-%.)%s") or ns.L(preset.desc or ""))
    self:RefreshGroups()
end

function UI:GBIdeasMenu(anchor)
    local entries = { { text = H.muted .. "Ideas for the groups (hover the result for buff hints)|r" } }
    for _, preset in ipairs(G.PRESETS) do
        entries[#entries + 1] = { text = preset.name, fn = function() UI:GBUsePreset(preset.key) end }
    end
    self:ShowMenu(anchor, entries)
end

function UI:GBFromRaid()
    local d, r = self:GBDraft(), self:GBRaid()
    if not d then return end
    if not IsInRaid() then ns:Print("You are not in a raid group.", "important") return end
    d.map = G:FromRaid(G:Players(r))
    for name in pairs(d.ph or {}) do d.map[name] = nil end
    d.dirty = true
    self.gbNote = "Groups taken from the game raid."
    self:RefreshGroups()
end

function UI:GBClear()
    local d = self:GBDraft()
    if not d then return end
    d.map, d.dirty = {}, true
    self.gbNote = nil
    self:RefreshGroups()
end

function UI:GBRevert()
    self.gbDraft, self.gbNote, self.gbSel = nil, nil, nil
    self:RefreshGroups()
end

function UI:GBSave()
    local d, r = self:GBDraft(), self:GBRaid()
    if not d or not r then return end
    if ns:DoOp({ op = "groups", id = r.id, map = d.map, ph = d.ph }) then
        d.dirty, d.t = false, r.groupsT
        ns:Print("Raid groups saved and shared.", "important")
    end
    self:RefreshGroups()
end

function UI:GBApply()
    local d = self:GBDraft()
    if not d then return end
    if not next(d.map) then ns:Print("The plan is empty - put players into groups first.", "important") return end
    G:Apply(d.map)
end

-- náhradník: spek bez hráča (napr. "Holy Paladin"), aby sa dal plánovať aj kým nie sú všetci prihlásení
function UI:GBAddPlaceholder(class, spec, role, g)
    local d = self:GBDraft()
    if not d then return end
    if g and GroupSize(d.map, g) >= G.SIZE then
        ns:Print("Group " .. g .. " is full (5 players). Move someone out first.", "important")
        return
    end
    d.ph = d.ph or {}
    local cname = (type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE[class]) or (class:sub(1, 1) .. class:sub(2):lower())
    local base = spec .. " " .. cname
    local name, i = base, 1
    while d.ph[name] or ns.roster[name] do i = i + 1 name = base .. " " .. i end
    d.ph[name] = { class = class, spec = spec, role = role }
    d.map[name] = g
    d.dirty = true
    self:RefreshGroups()
end

function UI:GBRemovePlaceholder(name)
    local d = self:GBDraft()
    if not d or not d.ph or not d.ph[name] then return end
    d.ph[name], d.map[name] = nil, nil
    d.dirty = true
    self:RefreshGroups()
end

function UI:GBRemoveAllPlaceholders()
    local d = self:GBDraft()
    if not d or not d.ph or not next(d.ph) then return end
    for name in pairs(d.ph) do d.map[name] = nil end
    d.ph, d.dirty = {}, true
    self:RefreshGroups()
end

---------------------------------------------------------------------------
-- ťahanie
---------------------------------------------------------------------------
function UI:GBDragStart(name, spec)
    local f = self.gbDragFrame
    if not f then
        f = CreateFrame("Frame", nil, UIParent)
        f:SetFrameStrata("TOOLTIP")
        f:SetSize(150, 20)
        W.Skin(f, C.panel2, UI:Accent())
        f.text = W.Label(f, "", "GameFontHighlightSmall")
        f.text:SetPoint("CENTER")
        f:SetScript("OnUpdate", function(self)
            local x, y = GetCursorPosition()
            local s = UIParent:GetEffectiveScale()
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s + 60, y / s - 12)
        end)
        self.gbDragFrame = f
    end
    if spec then
        f.text:SetText("|TInterface\\Icons\\" .. spec.icon .. ":14:14|t " .. spec.spec)
    else
        f.text:SetText(ns:ClassColorName(name))
    end
    f:Show()
    self.gbDragging, self.gbDragSpec = name, spec
end

function UI:GBDrop()
    local name, spec = self.gbDragging, self.gbDragSpec
    self.gbDragging, self.gbDragSpec = nil, nil
    if self.gbDragFrame then self.gbDragFrame:Hide() end
    if spec then
        for g, box in ipairs(self.gbBoxes) do
            if box:IsMouseOver() then self:GBAddPlaceholder(spec.class, spec.spec, spec.role, g) return end
        end
        if self.gbPool:IsMouseOver() then self:GBAddPlaceholder(spec.class, spec.spec, spec.role) end
        return
    end
    if not name then return end
    for g, box in ipairs(self.gbBoxes) do
        if box:IsMouseOver() then self:GBAssign(name, g) return end
    end
    if self.gbPool:IsMouseOver() then self:GBAssign(name, nil) end
end

---------------------------------------------------------------------------
-- obnovenie
---------------------------------------------------------------------------
function UI:RefreshGroups()
    if not self.gbBoxes then return end
    local r = self:GBRaid()
    self.gbh.chip:SetText(self:RaidChipText(r))
    local d = self:GBDraft()
    local edit = self:GBCanEdit()
    local players = self:GBPlayers(r, d)
    local info = {}
    for _, p in ipairs(players) do info[p.name] = p end
    local map = d and d.map or {}
    -- mená v pláne bez signupu a mimo raidu (odišli): ukázať aj tak
    for name in pairs(map) do
        if not info[name] then
            local cls = W.ClassOf(name)
            info[name] = { name = name, class = cls, role = ns.Signups:DefaultRole(cls), status = "gone" }
        end
    end
    local function sortByRole(a, b)
        local ra, rb = ROLE_ORDER[info[a].role] or 5, ROLE_ORDER[info[b].role] or 5
        if ra ~= rb then return ra < rb end
        return a < b
    end
    -- zoznam bez skupiny
    local pool, poolNames = self.gbPool, {}
    for _, p in ipairs(players) do if not map[p.name] then poolNames[#poolNames + 1] = p.name end end
    table.sort(poolNames, sortByRole)
    for i, name in ipairs(poolNames) do
        local b = pool.btns[i]
        if not b then
            b = PlayerButton(pool.sf.content)
            b:SetPoint("TOPLEFT", pool.sf.content, "TOPLEFT", 0, -(i - 1) * ROW)
            b:SetWidth(POOL_W - 16)
            pool.btns[i] = b
        end
        SetPlayer(b, name, info[name])
    end
    for i = #poolNames + 1, #pool.btns do pool.btns[i]:Hide() end
    pool.cap:SetText(string.format("PLAYERS WITHOUT A GROUP (%d)", #poolNames))
    pool.empty:SetText(not r and "Pick a raid at the top right." or (#players == 0 and "Nobody signed up yet and you are not in a raid.") or "")
    pool.empty:SetShown(#poolNames == 0)
    pool.sf:SetContentHeight(math.max(10, #poolNames * ROW))
    -- skupiny
    local me = ns.PlayerName()
    local myGroup
    for n, g in pairs(map) do if ns.SameName(n, me) then myGroup = g end end
    local ctx = {}
    for n in pairs(map) do
        local c = info[n] and info[n].class
        if c == "PALADIN" then ctx.paladins = true elseif c == "SHAMAN" and info[n].role ~= "MDPS" then ctx.shamans = true end
    end
    for g, box in ipairs(self.gbBoxes) do
        local names = {}
        for n, v in pairs(map) do if v == g then names[#names + 1] = n end end
        table.sort(names, sortByRole)
        local members = {}
        for i = 1, G.SIZE do
            local b = box.btns[i]
            if names[i] then SetPlayer(b, names[i], info[names[i]]) members[#members + 1] = info[names[i]] else b:Hide() end
        end
        box.count:SetText(#names .. " / " .. G.SIZE)
        local buffs, notes = G:Hints(members, ctx)
        -- viac buffov ako miesta: zvyšok v tooltipe poslednej ikonky
        local more
        if #buffs > MAX_BUFFS then
            local t = {}
            for k = MAX_BUFFS + 1, #buffs do t[#t + 1] = buffs[k].name end
            more = table.concat(t, ", ")
        end
        for k, bf in ipairs(box.buffs) do
            local h = buffs[k]
            bf.more = (k == MAX_BUFFS) and more or nil
            if h then
                bf.hint = h
                bf.tex:SetTexture("Interface\\Icons\\" .. h.icon)
                -- okraj: zlatý = iba skupina, modrý = celý raid
                W.SetBorderColor(bf, h.debuff and { 0.95, 0.3, 0.3, 1 } or h.raid and { 0.3, 0.6, 1, 1 } or { 0.95, 0.75, 0.2, 1 })
                bf.count:SetText(h.count and h.count > 1 and h.count or "")
                bf:Show()
            else
                bf.hint = nil
                bf:Hide()
            end
        end
        box.buffCell.none:SetShown(#buffs == 0 and #names > 0)
        if #names == 0 then box.note:SetText(H.muted .. "empty|r")
        elseif #notes > 0 then box.note:SetText(H.red .. table.concat(notes, "\n") .. "|r")
        else box.note:SetText(H.green .. "OK|r") end
        local a = self:Accent()
        if myGroup == g then W.SetBorderColor(box, a) box.title:SetText(H.yellow .. "Group " .. g .. " (you)|r")
        else W.SetBorderColor(box, (self.gbSel and edit) and { 0.35, 0.45, 0.6, 1 } or C.border2) box.title:SetText("Group " .. g) end
    end
    -- popis
    local lines = {}
    if not r then lines[#lines + 1] = H.muted .. "No raid selected.|r"
    elseif d and d.dirty then lines[#lines + 1] = H.yellow .. "Unsaved changes - press Save & share so everyone sees the plan.|r"
    elseif r.groupsT then lines[#lines + 1] = H.green .. "Plan saved and shared.|r" .. (myGroup and ("  You are in group " .. myGroup .. ".") or "")
    else lines[#lines + 1] = H.muted .. "No plan for this raid yet." .. (edit and " Use Auto or Ideas..., or drag players into the groups." or "") .. "|r" end
    if self.gbNote and edit then lines[#lines + 1] = self.gbNote end
    if not edit and r then lines[#lines + 1] = H.muted .. "Only the data owner (or the officer running this raid) can change the plan.|r" end
    local myBuffs = r and ns.BuffAssign and ns.BuffAssign:Summary(type(r.assign) == "table" and r.assign[ns.PlayerName()] or nil) or ""
    if myBuffs ~= "" then lines[#lines + 1] = H.yellow .. "Your buffs: " .. myBuffs .. "|r  " .. H.muted .. "(Buffs button)|r" end
    lines[#lines + 1] = H.muted .. "Buff frames: |cfff2bf33gold|r" .. H.muted .. " = only this group, |cff4d99ffblue|r" .. H.muted .. " = whole raid, |cfff24d4dred|r" .. H.muted .. " = debuff on the boss. Hover an icon to see who gives it.|r"
    -- preložený popis presetu môže mať č, ľ, š... (písmo hry ich nemá)
    ns.SetFitText(self.gbInfo, table.concat(lines, "\n"))
    self.gbInfo:SetTextColor(C.text[1], C.text[2], C.text[3])
    -- tlačidlá
    for _, b in ipairs({ self.gbAuto, self.gbIdeas, self.gbFromRaid, self.gbClear, self.gbSave, self.gbRevert, self.gbAddSpec }) do b:SetShown(edit) end
    self.gbSave:SetEnabled(edit and d and d.dirty or false)
    self.gbRevert:SetEnabled(edit and d and d.dirty or false)
    self.gbFromRaid:SetEnabled(IsInRaid())
    self.gbApply:SetEnabled(next(map) ~= nil and G:CanApply() or false)
    local auto = GuildSRDB.ui.autoGroups and true or false
    W.SetActive(self.gbAutoGroups, auto)
    self.gbAutoGroups:SetText(auto and "Auto groups: ON" or "Auto groups: OFF")
end
