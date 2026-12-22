-- GuildSR - používateľské rozhranie
local ADDON, ns = ...

local UI = {}
ns.UI = UI
UI.sel = {}           -- rozpracovaný výber SR: [raidId] = { itemID, ... }
UI.page = "sr"
UI.pointsInst = nil
UI.showHistory = false

local ROW_H = 22

---------------------------------------------------------------------------
-- Pomocné widgety
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- Témy (každý hráč si vyberie svoju, uloží sa lokálne)
---------------------------------------------------------------------------
UI.THEME_ORDER = { "classic", "royal", "midnight", "crimson", "emerald" }
UI.THEMES = {
    classic  = { name = "Classic",    overlay = nil,
                 header = { 0.35, 0.30, 0.05, 0.35 }, group = { 0.45, 0.38, 0.20, 0.18 }, alt = { 1, 1, 1, 0.03 }, btn = nil },
    royal    = { name = "Royal Blue", overlay = { 0.03, 0.06, 0.16, 0.80 },
                 header = { 0.55, 0.42, 0.08, 0.45 }, group = { 0.18, 0.30, 0.60, 0.45 }, alt = { 0.4, 0.55, 1, 0.05 }, btn = { 0.45, 0.6, 1.0 } },
    midnight = { name = "Midnight",   overlay = { 0.02, 0.02, 0.03, 0.88 },
                 header = { 0.28, 0.28, 0.33, 0.65 }, group = { 0.20, 0.20, 0.24, 0.60 }, alt = { 1, 1, 1, 0.025 }, btn = { 0.7, 0.7, 0.75 } },
    crimson  = { name = "Crimson",    overlay = { 0.14, 0.02, 0.02, 0.75 },
                 header = { 0.50, 0.30, 0.05, 0.45 }, group = { 0.45, 0.08, 0.08, 0.40 }, alt = { 1, 0.6, 0.6, 0.03 }, btn = nil },
    emerald  = { name = "Emerald",    overlay = { 0.01, 0.10, 0.07, 0.80 },
                 header = { 0.45, 0.40, 0.10, 0.40 }, group = { 0.08, 0.38, 0.25, 0.40 }, alt = { 0.6, 1, 0.8, 0.03 }, btn = { 0.35, 0.95, 0.55 } },
}
UI.buttons = {}
UI.overlays = {}

function UI:Theme()
    local key = GuildSRDB and GuildSRDB.ui and GuildSRDB.ui.theme
    return self.THEMES[key or "royal"] or self.THEMES.royal
end

local function TintButton(b)
    local th = UI:Theme()
    local c = th.btn
    local regions = {}
    for _, key in ipairs({ "Left", "Middle", "Right" }) do
        if b[key] then table.insert(regions, b[key]) end
    end
    if #regions == 0 then
        for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture" }) do
            local t = b[getter] and b[getter](b)
            if t then table.insert(regions, t) end
        end
    end
    for _, t in ipairs(regions) do
        if t.SetDesaturated then t:SetDesaturated(c ~= nil) end
        if c then t:SetVertexColor(c[1], c[2], c[3]) else t:SetVertexColor(1, 1, 1) end
    end
end
UI.TintButton = TintButton

-- Farebný podklad okna podľa témy (pod tlačidlami a zoznamami)
function UI:AddThemeOverlay(f, l, t, r, b)
    local o = CreateFrame("Frame", nil, f)
    o:SetPoint("TOPLEFT", f, "TOPLEFT", l or 6, t or -24)
    o:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", r or -4, b or 4)
    o:EnableMouse(false)
    local base = f:GetFrameLevel()
    o:SetFrameLevel(base + 1)
    for _, child in ipairs({ f:GetChildren() }) do
        if child ~= o and child ~= f.Inset and child:GetFrameLevel() <= base + 1 then
            child:SetFrameLevel(base + 2)
        end
    end
    o.tex = o:CreateTexture(nil, "BACKGROUND")
    o.tex:SetAllPoints()
    -- texty priamo na okne (nadpis, názov raidu) presunúť nad farebný podklad
    local holder = CreateFrame("Frame", nil, f)
    holder:SetAllPoints(f)
    holder:SetFrameLevel(base + 3)
    holder:EnableMouse(false)
    for _, region in ipairs({ f:GetRegions() }) do
        if region:GetObjectType() == "FontString" then region:SetParent(holder) end
    end
    table.insert(self.overlays, o)
    self:PaintOverlay(o)
    return o
end

function UI:PaintOverlay(o)
    local c = self:Theme().overlay
    if c then
        o.tex:SetColorTexture(c[1], c[2], c[3], c[4])
        o.tex:Show()
    else
        o.tex:Hide()
    end
end

function UI:ApplyTheme()
    for _, o in ipairs(self.overlays) do self:PaintOverlay(o) end
    if self.RefreshSettings then self:RefreshSettings() end
    for _, b in ipairs(self.buttons) do TintButton(b) end
    self:Refresh()
    if ns.Roll.current then self:RefreshRoll() end
end

function UI:SetTheme(key)
    if not self.THEMES[key] then return end
    GuildSRDB.ui.theme = key
    self:ApplyTheme()
    ns:Print("Theme: " .. self.THEMES[key].name, "important")
end

function UI:ThemeMenu(anchor)
    local cur = GuildSRDB.ui.theme or "royal"
    local entries = {}
    for _, key in ipairs(self.THEME_ORDER) do
        table.insert(entries, { text = self.THEMES[key].name, checked = key == cur, fn = function() UI:SetTheme(key) end })
    end
    self:ShowMenu(anchor, entries)
end

local function Btn(parent, text, w, fn)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 120, 22)
    b:SetText(text)
    if fn then b:SetScript("OnClick", fn) end
    table.insert(UI.buttons, b)
    TintButton(b)
    return b
end

local function Label(parent, text, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
    fs:SetText(text or "")
    fs:SetJustifyH("LEFT")
    return fs
end

local function EditBox(parent, w)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(w or 60, 20)
    e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed", e.ClearFocus)
    e:SetScript("OnEnterPressed", e.ClearFocus)
    return e
end

-- Okno, na ktoré klikneš (alebo ktoré sa otvorí), ide navrch nad ostatné okná addonu
local function MakeTopLevel(f)
    f:SetToplevel(true)
    f:HookScript("OnShow", function(self) self:Raise() end)
    f:HookScript("OnMouseDown", function(self) self:Raise() end)
end

local function SetBtn(b, spec)
    if not spec then b:Hide() return end
    b:SetText(spec.text)
    b:SetWidth(spec.w or 90)
    b:SetEnabled(spec.enabled ~= false)
    b:SetScript("OnClick", spec.fn)
    b:Show()
end

local function CreateRow(list, i)
    local row = CreateFrame("Button", nil, list.content)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", list.content, "TOPLEFT", 0, -(i - 1) * ROW_H)
    row:SetPoint("RIGHT", list.content, "RIGHT", 0, 0)

    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)

    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(22, 22)
    row.check:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.check:SetScript("OnClick", function(self)
        local r = self:GetParent()
        if r.onCheck then r.onCheck(self:GetChecked() and true or false) end
    end)

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", row, "LEFT", 24, 0)

    row.cols = {}
    local x = list.startX or 46
    for c, col in ipairs(list.columns) do
        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", row, "LEFT", x, 0)
        fs:SetWidth(col.w)
        fs:SetJustifyH(col.align or "LEFT")
        fs:SetWordWrap(false)
        row.cols[c] = fs
        x = x + col.w + 6
    end

    row.btn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.btn:SetSize(90, 20)
    row.btn:SetPoint("RIGHT", row, "RIGHT", -2, 0)
    row.btn2 = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.btn2:SetSize(90, 20)
    row.btn2:SetPoint("RIGHT", row.btn, "LEFT", -4, 0)
    table.insert(UI.buttons, row.btn)
    table.insert(UI.buttons, row.btn2)
    TintButton(row.btn)
    TintButton(row.btn2)

    row:SetScript("OnEnter", function(self)
        if self.tip then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        elseif self.itemID then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnClick", function(self)
        if self.itemID and IsModifiedClick("CHATLINK") then
            local _, link = ns.ItemInfo(self.itemID)
            if link then ChatEdit_InsertLink(link) end
        end
    end)
    return row
end

local function ListSetData(list, data)
    for i, d in ipairs(data) do
        local row = list.rows[i]
        if not row then
            row = CreateRow(list, i)
            list.rows[i] = row
        end
        row.itemID = d.itemID
        row.tip = d.tip
        row.onCheck = d.onCheck
        if d.check ~= nil then
            row.check:Show()
            row.check:SetChecked(d.check)
            row.check:SetEnabled(not d.checkDisabled)
        else
            row.check:Hide()
        end
        if d.icon then row.icon:SetTexture(d.icon) row.icon:Show() else row.icon:Hide() end
        for c, fs in ipairs(row.cols) do fs:SetText(d.cols and d.cols[c] or "") end
        local th = UI:Theme()
        if d.header then
            row.bg:SetColorTexture(unpack(th.header))
        elseif d.group then
            row.bg:SetColorTexture(unpack(th.group))
        elseif i % 2 == 0 then
            row.bg:SetColorTexture(unpack(th.alt))
        else
            row.bg:SetColorTexture(0, 0, 0, 0)
        end
        SetBtn(row.btn, d.btn)
        SetBtn(row.btn2, d.btn2)
        row:Show()
    end
    for i = #data + 1, #list.rows do list.rows[i]:Hide() end
    list.content:SetHeight(math.max(1, #data * ROW_H))
end

local function CreateList(parent, columns, startX)
    local sf = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(10, 10)
    sf:SetScrollChild(content)
    sf:SetScript("OnSizeChanged", function(_, w) content:SetWidth(w) end)
    return { sf = sf, content = content, rows = {}, columns = columns, startX = startX, SetData = ListSetData }
end

---------------------------------------------------------------------------
-- Potvrdzovacie okná
---------------------------------------------------------------------------
StaticPopupDialogs["GUILDSR_CONFIRM"] = {
    text = "%s",
    button1 = YES, button2 = NO,
    OnAccept = function(self, data) if data and data.fn then data.fn() end end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs["GUILDSR_INPUT"] = {
    text = "%s",
    button1 = OKAY, button2 = CANCEL,
    hasEditBox = true,
    OnShow = function(self, data)
        local eb = self.GetEditBox and self:GetEditBox() or self.editBox
        if eb and data then eb:SetText(data.default or "") eb:HighlightText() end
    end,
    OnAccept = function(self, data)
        local eb = self.GetEditBox and self:GetEditBox() or self.editBox
        if data and data.fn and eb then data.fn(eb:GetText()) end
    end,
    EditBoxOnEnterPressed = function(self)
        local parent = self:GetParent()
        local data = parent.data
        if data and data.fn then data.fn(self:GetText()) end
        parent:Hide()
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

---------------------------------------------------------------------------
-- Jednoduché rozbaľovacie menu (vlastné, nezávislé od Blizzard dropdown API)
---------------------------------------------------------------------------
function UI:ShowMenu(anchor, entries)
    local m = self.menu
    if not m then
        local catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("FULLSCREEN")
        catcher:RegisterForClicks("AnyUp")
        catcher:SetScript("OnClick", function() UI:HideMenu() end)
        catcher:Hide()

        m = CreateFrame("Frame", "GuildSRMenu", UIParent)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetClampedToScreen(true)
        m:EnableMouse(true)
        local border = m:CreateTexture(nil, "BACKGROUND", nil, -1)
        border:SetPoint("TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", 1, -1)
        border:SetColorTexture(0.6, 0.5, 0.2, 1)
        local bg = m:CreateTexture(nil, "BACKGROUND", nil, 0)
        bg:SetAllPoints()
        bg:SetColorTexture(0.06, 0.06, 0.06, 0.97)
        m:SetScript("OnHide", function() catcher:Hide() end)
        m.catcher = catcher
        m.buttons = {}
        tinsert(UISpecialFrames, "GuildSRMenu")
        self.menu = m
    end

    local width = math.max(anchor:GetWidth(), 120)
    for i, e in ipairs(entries) do
        local b = m.buttons[i]
        if not b then
            b = CreateFrame("Button", nil, m)
            b:SetHeight(20)
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 0.82, 0, 0.18)
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            b.text:SetPoint("LEFT", b, "LEFT", 10, 0)
            b.text:SetJustifyH("LEFT")
            m.buttons[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", m, "TOPLEFT", 0, -4 - (i - 1) * 20)
        b:SetPoint("RIGHT", m, "RIGHT", 0, 0)
        b.text:SetText((e.checked and "|cffffd100> |r" or "   ") .. e.text)
        b:SetScript("OnClick", function()
            UI:HideMenu()
            if e.fn then e.fn() end
        end)
        width = math.max(width, b.text:GetStringWidth() + 24)
        b:Show()
    end
    for i = #entries + 1, #m.buttons do m.buttons[i]:Hide() end
    m:SetSize(width, #entries * 20 + 8)
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    m.catcher:Show()
    m:Show()
end

function UI:HideMenu()
    if self.menu then self.menu:Hide() end
end

-- Menu na výber inštancie
function UI:InstanceMenu(anchor, current, onPick)
    local entries = {}
    for _, key in ipairs(ns.Loot:Instances()) do
        local d = ns.LootData[key]
        table.insert(entries, {
            text = string.format("%s  |cff888888(%d)|r", d.name, d.size or 0),
            checked = key == current,
            fn = function() onPick(key) end,
        })
    end
    self:ShowMenu(anchor, entries)
end

local function Confirm(text, fn)
    StaticPopup_Show("GUILDSR_CONFIRM", text, nil, { fn = fn })
end

local function Ask(text, default, fn)
    StaticPopup_Show("GUILDSR_INPUT", text, nil, { default = default, fn = fn })
end

---------------------------------------------------------------------------
-- Výber raidu
---------------------------------------------------------------------------
function UI:EnsureSelectedRaid()
    local id = self.selectedRaid or (GuildSRDB.ui and GuildSRDB.ui.selectedRaid)
    if id and ns:GetRaid(id) then self.selectedRaid = id return end
    local open = ns:OpenRaids()
    local pick = open[#open] or ns:AllRaids()[1]
    self.selectedRaid = pick and pick.id or nil
    GuildSRDB.ui.selectedRaid = self.selectedRaid
end

-- Pri viacerých otvorených raidoch vyber ten, ktorý patrí k inštancii, kde práve som
function UI:RaidForLoot()
    self:EnsureSelectedRaid()
    local sel = ns:GetRaid(self.selectedRaid)
    local here = ns.Loot:CurrentInstance()
    if here and not (sel and sel.status ~= "closed" and sel.instance == here) then
        local open = ns:OpenRaids()
        for i = #open, 1, -1 do
            if open[i].instance == here then
                self.selectedRaid = open[i].id
                GuildSRDB.ui.selectedRaid = open[i].id
                ns:Print("Using raid: " .. ns:RaidLabel(open[i]))
                self:Refresh()
                return open[i]
            end
        end
    end
    return sel
end

function UI:RaidMenu(anchor)
    local entries = {}
    local list = {}
    for _, r in ipairs(ns:AllRaids()) do if r.status ~= "closed" then table.insert(list, r) end end
    for _, r in ipairs(ns:AllRaids()) do if r.status == "closed" then table.insert(list, r) end end
    for i, r in ipairs(list) do
        if i > 25 then break end
        local id = r.id
        table.insert(entries, { text = ns:RaidLabel(r), checked = id == self.selectedRaid, fn = function()
            UI.selectedRaid = id
            GuildSRDB.ui.selectedRaid = id
            UI:Refresh()
        end })
    end
    if #entries == 0 then
        table.insert(entries, { text = "|cff888888No raids yet|r" })
    end
    self:ShowMenu(anchor, entries)
end

function UI:CycleRaid(dir)
    local all = ns:AllRaids()
    if #all == 0 then return end
    local idx = 1
    for i, r in ipairs(all) do if r.id == self.selectedRaid then idx = i end end
    idx = idx - dir -- AllRaids je od najnovšieho
    if idx < 1 then idx = #all elseif idx > #all then idx = 1 end
    self.selectedRaid = all[idx].id
    GuildSRDB.ui.selectedRaid = self.selectedRaid
    self:Refresh()
end

---------------------------------------------------------------------------
-- Hlavné okno
---------------------------------------------------------------------------
function UI:Create()
    if self.frame then return end
    local f = CreateFrame("Frame", "GuildSRMainFrame", UIParent, "BasicFrameTemplateWithInset")
    MakeTopLevel(f)
    f:SetSize(760, 524)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    f:SetFrameStrata("HIGH")
    f:Hide()
    tinsert(UISpecialFrames, "GuildSRMainFrame")
    self.frame = f

    local title = Label(f, "GuildSR  |cff888888v" .. ns.VERSION .. "|r", "GameFontHighlight")
    title:SetPoint("TOP", f, "TOP", 0, -6)
    self.title = title

    -- výber raidu
    local prev = Btn(f, "<", 26, function() UI:CycleRaid(-1) end)
    prev:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -30)
    local nextB = Btn(f, ">", 26, function() UI:CycleRaid(1) end)
    nextB:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -30)
    self.raidLabel = Label(f, "", "GameFontNormalLarge")
    self.raidLabel:SetPoint("TOP", f, "TOP", 0, -33)
    local labelBtn = CreateFrame("Button", nil, f)
    labelBtn:SetPoint("TOPLEFT", prev, "TOPRIGHT", 40, 0)
    labelBtn:SetPoint("BOTTOMRIGHT", nextB, "BOTTOMLEFT", -40, 0)
    labelBtn:SetScript("OnClick", function(btn) UI:RaidMenu(btn) end)
    labelBtn:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Click to pick a raid")
        GameTooltip:Show()
    end)
    labelBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- záložky
    self.tabs = {}
    local tabs = { { "sr", "My SR" }, { "raid", "Raid" }, { "loot", "Loot" }, { "points", "Points" }, { "officer", "Officer" } }
    for i, t in ipairs(tabs) do
        local b = Btn(f, t[2], 140, function() UI.page = t[1] UI:Refresh() end)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", 14 + (i - 1) * 147, -58)
        self.tabs[t[1]] = b
    end

    self.pages = {}
    for _, t in ipairs(tabs) do
        local p = CreateFrame("Frame", nil, f)
        p:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -86)
        p:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 36)
        p:Hide()
        self.pages[t[1]] = p
    end

    self:BuildSRPage(self.pages.sr)
    self:BuildRaidPage(self.pages.raid)
    self:BuildPointsPage(self.pages.points)
    self:BuildOfficerPage(self.pages.officer)
    self:BuildLootPage(self.pages.loot)

    -- spodná lišta
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 32)
    line:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 32)
    self.logToggle = Btn(f, "Log", 90, function() UI:ToggleLogPanel() end)
    self.logToggle:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 12, 7)
    self.footer = Label(f, "", "GameFontDisableSmall")
    self.footer:SetPoint("LEFT", self.logToggle, "RIGHT", 12, 0)
    self.settingsBtn = Btn(f, "Settings", 110, function() UI:ToggleSettings() end)
    self.settingsBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 7)
    self:AddThemeOverlay(f)
    self:CreateLogPanel(f)
    self:ApplyScale()
end

function UI:Toggle()
    self:Create()
    if self.frame:IsShown() then self.frame:Hide() self:HideMenu() else self.frame:Show() self:Refresh() end
end

function UI:Refresh()
    if not self.frame or not self.frame:IsShown() then return end
    self:EnsureSelectedRaid()
    self.raidLabel:SetText(ns:RaidLabel(ns:GetRaid(self.selectedRaid)))
    local r0 = ns:GetRaid(self.selectedRaid)
    self.footer:SetText(string.format("%s   |   %s%s", ns:IsOfficer() and "Officer" or "Raider",
        (r0 and r0.manager) and ("Raid manager: " .. r0.manager .. "   |   ") or "",
        "github.com/Tuaros/GuildSR"))
    self.title:SetText("GuildSR  |cff888888v" .. ns.VERSION .. "|r" ..
        (ns.outdated and ("  |cffff4040OUTDATED - update to v" .. ns.outdated .. "|r") or ""))
    if self.logPanel and self.logPanel:IsShown() then
        ns.unreadLog = 0
        self:RefreshLog()
    end
    local unread = ns.unreadLog or 0
    self.logToggle:SetText(unread > 0 and ("Log (" .. math.min(unread, 99) .. ")") or "Log")
    for key, p in pairs(self.pages) do
        p:SetShown(key == self.page)
        self.tabs[key]:SetEnabled(key ~= self.page)
    end
    if self.page == "sr" then self:RefreshSR()
    elseif self.page == "raid" then self:RefreshRaid()
    elseif self.page == "points" then self:RefreshPoints()
    elseif self.page == "loot" then self:RefreshLoot()
    elseif self.page == "officer" then self:RefreshOfficer() end
end

---------------------------------------------------------------------------
-- Záložka: Moje SR
---------------------------------------------------------------------------
function UI:BuildSRPage(p)
    self.srSearch = EditBox(p, 200)
    self.srSearch:SetPoint("TOPRIGHT", p, "TOPRIGHT", -6, 0)
    self.srSearch:SetScript("OnTextChanged", function(eb, userInput)
        UI.srFilter = strtrim(eb:GetText() or ""):lower()
        if UI.srSearchHint then UI.srSearchHint:SetShown(UI.srFilter == "" and not eb:HasFocus()) end
        UI:RefreshSR()
    end)
    self.srSearch:SetScript("OnEditFocusGained", function() UI.srSearchHint:Hide() end)
    self.srSearch:SetScript("OnEditFocusLost", function(eb) UI.srSearchHint:SetShown((eb:GetText() or "") == "") end)
    self.srSearchHint = Label(p, "Search item / boss...", "GameFontDisableSmall")
    self.srSearchHint:SetPoint("LEFT", self.srSearch, "LEFT", 2, 0)
    self.srSearchHint:EnableMouse(false)
    self.srClear = Btn(p, "x", 22, function()
        UI.srSearch:SetText("")
        UI.srSearch:ClearFocus()
    end)
    self.srClear:SetPoint("RIGHT", self.srSearch, "LEFT", -6, 0)

    self.srInfo = Label(p, "", "GameFontHighlight")
    self.srInfo:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -2)
    self.srInfo:SetPoint("RIGHT", self.srClear, "LEFT", -8, 0)

    self.srList = CreateList(p, { { w = 340 }, { w = 120, align = "RIGHT" } })
    self.srList.sf:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -26)
    self.srList.sf:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -26, 34)

    self.srCount = Label(p, "", "GameFontNormal")
    self.srCount:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 180, 10)

    self.srSubmit = Btn(p, "Submit SR", 140, function() UI:SubmitSR() end)
    self.srSubmit:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 4)
    self.srReset = Btn(p, "Revert", 120, function()
        local r = ns:GetRaid(UI.selectedRaid)
        if r then UI.sel[UI:SelKey(r)] = nil end
        UI:Refresh()
    end)
    self.srFor = Btn(p, "SR for: -", 170, function(btn) UI:TargetMenu(btn) end)
    self.srFor:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 4)
    self.srReset:SetPoint("RIGHT", self.srSubmit, "LEFT", -6, 0)
end

-- Komu upravujem SR (officer môže upravovať SR iným hráčom)
function UI:SRTarget()
    local me = ns.PlayerName()
    if not self.srTarget or not ns:IsOfficer() then return me end
    return self.srTarget
end

function UI:SelKey(raid)
    return raid.id .. ":" .. self:SRTarget()
end

function UI:GetSel(raid)
    local key = self:SelKey(raid)
    if not self.sel[key] then
        local cur = raid.sr[self:SRTarget()] or {}
        self.sel[key] = ns.DeepCopy(cur)
    end
    return self.sel[key]
end

function UI:ToggleSel(raid, id, on)
    local sel = self:GetSel(raid)
    for i = #sel, 1, -1 do if sel[i] == id then table.remove(sel, i) end end
    if on then
        if #sel >= raid.srCount then
            ns:Print("At most " .. raid.srCount .. " SR on this raid.", "important")
        else
            table.insert(sel, id)
        end
    end
    self:Refresh()
end

-- Officer: menu s hráčmi, ktorým môže nastaviť SR
function UI:TargetMenu(anchor)
    local me = ns.PlayerName()
    local raid = ns:GetRaid(self.selectedRaid)
    local names, seen = {}, { [me] = true }
    local function add(n)
        n = ns.Short(n)
        if n and not ns.IsSecret(n) and not seen[n] then seen[n] = true table.insert(names, n) end
    end
    if IsInGroup() then
        for i = 1, GetNumGroupMembers() do
            if IsInRaid() then add((GetRaidRosterInfo(i)))
            elseif i < GetNumGroupMembers() then add(UnitName("party" .. i)) end
        end
    end
    if raid then
        for n in pairs(raid.sr) do add(n) end
        for n in pairs(raid.attendance) do add(n) end
    end
    table.sort(names)
    local cur = self:SRTarget()
    local entries = { { text = "Me (" .. me .. ")", checked = cur == me, fn = function() UI.srTarget = nil UI:Refresh() end } }
    for i, n in ipairs(names) do
        if i > 40 then break end
        local has = raid and raid.sr[n] and #raid.sr[n] > 0
        table.insert(entries, { text = ns:ClassColorName(n) .. (has and "  |cff40ff40(SR)|r" or ""), checked = cur == n,
            fn = function() UI.srTarget = n UI:Refresh() end })
    end
    table.insert(entries, { text = "|cffffd100Other player...|r", fn = function()
        Ask("Player name:", "", function(txt)
            local n = ns.Short(strtrim(txt or ""))
            if n then
                n = n:sub(1, 1):upper() .. n:sub(2):lower()
                UI.srTarget = n
                UI:Refresh()
            end
        end)
    end })
    self:ShowMenu(anchor, entries)
end

function UI:RefreshSR()
    local raid = ns:GetRaid(self.selectedRaid)
    local st = ns:S()
    local me = ns.PlayerName()
    local officer = ns:IsOfficer()
    local target = self:SRTarget()
    local forOther = target ~= me

    self.srFor:SetShown(officer)
    self.srFor:SetText("SR for: " .. target)
    self.srCount:ClearAllPoints()
    self.srCount:SetPoint("BOTTOMLEFT", self.pages.sr, "BOTTOMLEFT", officer and 180 or 4, 10)
    if not raid then
        self.srInfo:SetText("No raid created yet. An officer creates one in the Officer tab.")
        self.srList:SetData({})
        self.srCount:SetText("")
        self.srSubmit:Disable()
        self.srReset:Disable()
        return
    end
    local closed = raid.status == "closed"
    -- officer môže meniť aj zamknuté SR
    local locked = closed or (raid.status ~= "open" and not officer)
    local sel = self:GetSel(raid)
    local selSet = {}
    for _, id in ipairs(sel) do selSet[id] = true end

    local nOpen = #ns:OpenRaids()
    local multi = nOpen > 1 and string.format("  |cff66ccff(%d open raids - click the raid name above to switch)|r", nOpen) or ""
    if closed then
        self.srInfo:SetText("Raid is closed - SRs can no longer be changed.")
    elseif forOther then
        self.srInfo:SetText("|cffff8040Officer: editing SR of " .. target .. "|r" .. (raid.status ~= "open" and " (SRs locked)" or "") .. multi)
    elseif raid.status ~= "open" then
        self.srInfo:SetText((officer and "SRs are locked (officers can still edit)." or "SRs are locked by the raid lead / loot master.") .. multi)
    else
        self.srInfo:SetText("Pick " .. raid.srCount .. " SR. Green = accumulated roll bonus." .. multi)
    end

    local data, lastBoss = {}, nil
    local filter = self.srFilter or ""
    for _, e in ipairs(ns.Loot:GetItems(raid.instance)) do
        local show = true
        if filter ~= "" and not selSet[e.id] then
            local nm = (ns.Loot:ItemName(e.id) or ""):lower()
            show = nm:find(filter, 1, true) ~= nil or e.boss:lower():find(filter, 1, true) ~= nil
        end
        if show then
            if e.boss ~= lastBoss then
                table.insert(data, { header = true, cols = { "|cffffd100" .. e.boss .. "|r", "" } })
                lastBoss = e.boss
            end
            local b = ns.Points.Get(st, target, raid.instance, e.id)
            local id = e.id
            table.insert(data, {
                itemID = id, icon = ns.ItemIcon(id),
                cols = { ns.ItemColored(id), b > 0 and ("|cff40ff40+" .. b .. "|r") or "" },
                check = selSet[id] and true or false,
                checkDisabled = locked,
                onCheck = function(v) UI:ToggleSel(raid, id, v) end,
            })
        end
    end
    if #data == 0 then
        if filter ~= "" then
            table.insert(data, { cols = { "|cff888888No item matches \"" .. filter .. "\".|r" } })
        else
            table.insert(data, { cols = { "|cff888888No items in the database for this instance yet.|r" } })
        end
    end
    self.srList:SetData(data)

    local saved = raid.sr[target] or {}
    local changed = #saved ~= #sel
    if not changed then
        for i = 1, #sel do if saved[i] ~= sel[i] then changed = true end end
    end
    self.srCount:SetText(string.format("%sSelected: %d / %d%s", forOther and (target .. " - ") or "", #sel, raid.srCount,
        changed and "  |cffffd100(unsaved changes)|r" or (#saved > 0 and self:AckText(raid, forOther) or "")))
    self.srSubmit:SetText(forOther and "Save SR for player" or "Submit SR")
    self.srSubmit:SetEnabled(not locked and changed)
    self.srReset:SetEnabled(changed)
end

function UI:AckText(raid, forOther)
    if forOther or ns:IsOfficer() then return "  |cff40ff40(saved)|r" end
    local ack = ns:CharDB().ackSR
    local by = ack and ack[raid.id]
    if by then return "  |cff40ff40(confirmed by " .. by .. ")|r" end
    if ns.Comm.awaitAck[raid.id] then return "  |cffffd100(sent - waiting for officer)|r" end
    return "  |cffff8040(sent - not confirmed by an officer yet)|r"
end

function UI:SubmitSR()
    local raid = ns:GetRaid(self.selectedRaid)
    if not raid then return end
    local target = self:SRTarget()
    local items = ns.DeepCopy(self:GetSel(raid))
    local ok = ns:DoOp({ op = "sr", id = raid.id, name = target, items = items })
    if ok then
        if target == ns.PlayerName() then
            ns:CharDB().pendingSR[raid.id] = items
            if ns:IsOfficer() then
                ns:Print("SR saved (" .. #items .. ").", "important")
            else
                ns:Print("SR submitted (" .. #items .. "). Waiting for an officer to confirm...", "important")
                ns.Comm:ExpectAck(raid.id)
            end
        else
            ns:Print("SR for " .. target .. " saved (" .. #items .. ").", "important")
        end
        self.sel[self:SelKey(raid)] = nil
    end
    self:Refresh()
end

---------------------------------------------------------------------------
-- Záložka: Raid (prehľad SR + dochádzka)
---------------------------------------------------------------------------
function UI:CreateRaid(inst, count)
    inst = inst or ns.Loot:CurrentInstance() or ns.Loot:Instances()[1]
    count = count or ns:S().config.srPerRaid
    local now = ns.Now()
    local id = inst .. "-" .. date("%Y%m%d-%H%M", now) .. "-" .. ns.PlayerName()
    if ns:DoOp({ op = "create", id = id, inst = inst, srCount = count, created = now }) then
        UI.selectedRaid = id
        GuildSRDB.ui.selectedRaid = id
        ns:Print("Raid created: " .. ns.Loot:InstanceName(inst) .. ". Players can now submit their SRs.", "important")
        UI:Refresh()
    end
end

function UI:BuildRaidPage(p)
    self.rCreate = Btn(p, "Create raid", 140, function() UI:CreateRaid(UI.createInst) end)
    self.rCreate:SetPoint("TOPLEFT", p, "TOPLEFT", 230, -60)
    self.rCreateInst = Btn(p, "", 220, function(btn)
        UI:InstanceMenu(btn, UI.createInst, function(key) UI.createInst = key UI:Refresh() end)
    end)
    self.rCreateInst:SetPoint("RIGHT", self.rCreate, "LEFT", -8, 0)

    self.rLoad = Btn(p, "Load present", 150, function() UI:LoadPresent() end)
    self.rLoad:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    self.rLock = Btn(p, "Lock SR", 120, function()
        local r = ns:GetRaid(UI.selectedRaid)
        if r then ns:DoOp({ op = "status", id = r.id, status = r.status == "open" and "locked" or "open" }) end
    end)
    self.rLock:SetPoint("LEFT", self.rLoad, "RIGHT", 6, 0)
    self.rClose = Btn(p, "Close raid (points)", 160, function() UI:CloseRaid() end)
    self.rClose:SetPoint("LEFT", self.rLock, "RIGHT", 6, 0)
    self.rAdd = Btn(p, "Add player", 110, function()
        Ask("Player name (added as Present):", "", function(txt)
            local name = ns.Short(strtrim(txt or ""))
            local r = ns:GetRaid(UI.selectedRaid)
            if name and r then ns:DoOp({ op = "attend", id = r.id, name = name, status = "present" }) end
        end)
    end)
    self.rAdd:SetPoint("LEFT", self.rClose, "RIGHT", 6, 0)
    self.rAnnounce = Btn(p, "Announce SR (/rw)", 140, function()
        ns.Whisper:Announce(ns:GetRaid(UI.selectedRaid))
    end)
    self.rAnnounce:SetPoint("LEFT", self.rAdd, "RIGHT", 6, 0)
    self.rAnnounce:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Announce SR")
        GameTooltip:AddLine("Posts to /rw (needs lead or assist) how to add an SR by whisper.", 1, 1, 1, true)
        GameTooltip:AddLine("Not in a group: posts to guild chat.", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    self.rAnnounce:SetScript("OnLeave", function() GameTooltip:Hide() end)

    self.rInfo = Label(p, "", "GameFontHighlightSmall")
    self.rInfo:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -30)
    self.rInfo:SetPoint("RIGHT", p, "RIGHT", -4, 0)
    self.rManager = Btn(p, "Raid manager: none", 210, function(btn) UI:ManagerMenu(btn) end)
    self.rManager:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Raid manager")
        GameTooltip:AddLine("After the SRs are locked, pick one officer who runs this raid. While a manager is set, only the manager (or the GM) can change attendance, roll, award loot and close the raid. Other officers can only watch.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    self.rManager:SetScript("OnLeave", function() GameTooltip:Hide() end)

    self.rList = CreateList(p, { { w = 140 }, { w = 290 }, { w = 130 }, { w = 10 } })
    self.rList.sf:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -60)
    self.rList.sf:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -26, 4)
end

local STATUS_SORT = { present = 1, late = 2, bench = 3, excused = 4, noshow = 5 }

function UI:ManagerMenu(anchor)
    local raid = ns:GetRaid(self.selectedRaid)
    if not raid then return end
    if raid.status ~= "locked" and not raid.manager then
        ns:Print("Lock the SRs first, then pick a raid manager.", "important")
        return
    end
    local entries = {}
    local names = {}
    for _, m in ipairs(ns.LootMaster:GroupMembers()) do
        if ns:IsOfficer(m.name) then table.insert(names, m.name) end
    end
    local me = ns.PlayerName()
    local hasMe = false
    for _, n in ipairs(names) do if n == me then hasMe = true end end
    if not hasMe and ns:IsOfficer() then table.insert(names, me) end
    table.sort(names)
    for _, n in ipairs(names) do
        table.insert(entries, { text = ns:ClassColorName(n) .. (n == me and "  |cff888888(me)|r" or ""), checked = raid.manager == n,
            fn = function() ns:DoOp({ op = "manager", id = raid.id, name = n }) end })
    end
    table.insert(entries, { text = "|cff888888None - every officer can manage|r", checked = raid.manager == nil,
        fn = function() ns:DoOp({ op = "manager", id = raid.id }) end })
    self:ShowMenu(anchor, entries)
end

function UI:RefreshRaid()
    local raid = ns:GetRaid(self.selectedRaid)
    local isOfficer = ns:IsOfficer()
    local officer = isOfficer and ns:CanManage(raid)   -- smie tento raid meniť
    local closed = raid and raid.status == "closed"
    local officerBtns = { self.rLoad, self.rLock, self.rClose, self.rAdd, self.rAnnounce }
    for _, b in ipairs(officerBtns) do
        b:SetShown(isOfficer and raid ~= nil and not closed)
        b:SetEnabled(officer)
    end
    self.rManager:SetShown(isOfficer and raid ~= nil and not closed and (raid.status == "locked" or raid.manager ~= nil))
    if raid then
        self.rManager:SetText("Raid manager: " .. (raid.manager or "none"))
        self.rManager:SetEnabled(officer)
    end
    self.rCreate:SetShown(officer and raid == nil)
    self.rCreateInst:SetShown(officer and raid == nil)
    if not raid then
        if officer then
            self.createInst = self.createInst or ns.Loot:CurrentInstance() or ns.Loot:Instances()[1]
            self.rCreate:SetText("Create raid")
            self.rCreateInst:SetText(ns.Loot:InstanceName(self.createInst))
            self.rInfo:SetText("No raid in GuildSR yet. Create one first (button below, or in the Officer tab),\nthen use Load present to add everyone in your group.")
        else
            self.rInfo:SetText("No raid yet. An officer has to create one.")
        end
        self.rList:SetData({})
        return
    end
    self.rLock:SetText(raid.status == "locked" and "Unlock SR" or "Lock SR")
    -- bez officer tlačidiel posunúť prehľad hore
    local top = (isOfficer and not closed) and -30 or -2
    self.rInfo:ClearAllPoints()
    self.rInfo:SetPoint("TOPLEFT", self.pages.raid, "TOPLEFT", 4, top)
    self.rInfo:SetPoint("RIGHT", self.pages.raid, "RIGHT", self.rManager:IsShown() and -220 or -4, 0)
    self.rManager:ClearAllPoints()
    self.rManager:SetPoint("TOPRIGHT", self.pages.raid, "TOPRIGHT", -4, top + 2)
    self.rList.sf:ClearAllPoints()
    self.rList.sf:SetPoint("TOPLEFT", self.pages.raid, "TOPLEFT", 0, top - 30)
    self.rList.sf:SetPoint("BOTTOMRIGHT", self.pages.raid, "BOTTOMRIGHT", -26, 4)

    local st = ns:S()
    -- pri uzavretom raide ukázať zmenu bodov z histórie (pred -> po)
    local change = {}
    if closed then
        for _, e in ipairs(st.log or {}) do
            if e.raid == raid.id and e.name and e.item then
                local k = e.name .. ":" .. e.item
                if not change[k] then change[k] = { old = e.old } end
                change[k].new = e.new
                change[k].reason = e.reason
            end
        end
    end

    local names = {}
    for n in pairs(raid.sr) do names[n] = true end
    for n in pairs(raid.attendance) do names[n] = true end
    local players = {}
    for n in pairs(names) do
        local status = raid.attendance[n]
        if closed and raid.result then status = raid.result[n] or status end
        local items = raid.sr[n] or {}
        table.insert(players, { name = n, status = status, items = items })
    end
    table.sort(players, function(a, b)
        local ha, hb = #a.items > 0, #b.items > 0
        if ha ~= hb then return ha end
        local sa, sb = STATUS_SORT[a.status or ""] or 9, STATUS_SORT[b.status or ""] or 9
        if sa ~= sb then return sa < sb end
        return a.name < b.name
    end)

    local counts = { present = 0, late = 0, bench = 0, excused = 0, noshow = 0, none = 0 }
    local srPlayers = 0
    local data = {}
    table.insert(data, { header = true, cols = { "|cffffd100Player|r", "|cffffd100Status  /  reserved items|r",
        closed and "|cffffd100Bonus before -> after|r" or "|cffffd100Roll bonus|r", "" } })

    for _, p in ipairs(players) do
        local name, status, items = p.name, p.status, p.items
        local key = (status and counts[status]) and status or "none"
        counts[key] = counts[key] + 1
        if #items > 0 then srPlayers = srPlayers + 1 end
        local label = status and (ns.ATT_LABEL[status] or ("|cff888888" .. status .. "|r")) or "|cffff8040no status|r"
        local srText = #items > 0 and string.format("   |cffaaaaaa(%d SR)|r", #items) or "   |cff666666(no SR)|r"

        local btn, btn2
        if officer and not closed then
            local raidId = raid.id
            btn = { text = "Status...", w = 80, fn = function(anchor)
                local r = ns:GetRaid(raidId)
                if not r then return end
                local cur = r.attendance[name]
                local entries = {}
                for _, s in ipairs(ns.ATT_ORDER) do
                    table.insert(entries, { text = ns.ATT_LABEL[s], checked = cur == s, fn = function()
                        ns:DoOp({ op = "attend", id = raidId, name = name, status = s })
                    end })
                end
                table.insert(entries, { text = "|cff888888(clear)|r", checked = cur == nil, fn = function()
                    ns:DoOp({ op = "attend", id = raidId, name = name })
                end })
                UI:ShowMenu(anchor, entries)
            end }
            btn2 = { text = "Edit SR", w = 70, fn = function()
                UI.srTarget = (name ~= ns.PlayerName()) and name or nil
                UI.page = "sr"
                UI:Refresh()
            end }
        end
        table.insert(data, { group = true, cols = { ns:ClassColorName(name), label .. srText, "", "" }, btn = btn, btn2 = btn2 })

        for _, id in ipairs(items) do
            local won = raid.awarded[name .. ":" .. id]
            local bonusText
            local ch = change[name .. ":" .. id]
            if ch then
                local function fmt(v) return v and ("+" .. v) or "-" end
                local col = (ch.new or 0) > (ch.old or 0) and "|cff40ff40" or ((ch.new or 0) < (ch.old or 0) and "|cffff6060" or "|cffaaaaaa")
                bonusText = col .. fmt(ch.old) .. " -> " .. fmt(ch.new) .. "|r"
            else
                local b = ns.Points.Get(st, name, raid.instance, id)
                bonusText = b > 0 and ("|cff40ff40+" .. b .. "|r") or "|cffaaaaaa+0|r"
            end
            table.insert(data, {
                itemID = id, icon = ns.ItemIcon(id),
                cols = { "", ns.ItemColored(id) .. (won and "  |cff40ff40(won)|r" or ""), bonusText, "" },
            })
        end
    end

    if #raid.awards > 0 then
        table.insert(data, { header = true, cols = { "|cffffd100Awarded items|r", "", "", "" } })
        for _, a in ipairs(raid.awards) do
            local how
            if a.sr and a.roll then
                how = string.format("SR roll %d + %d = %d", a.roll, a.bonus or 0, a.roll + (a.bonus or 0))
            elseif a.roll then
                how = "roll " .. a.roll
            else
                how = "awarded by " .. tostring(a.by or "officer")
            end
            table.insert(data, { itemID = a.item, icon = ns.ItemIcon(a.item),
                cols = { ns:ClassColorName(a.name), ns.ItemColored(a.item), "|cffaaaaaa" .. how .. "|r", "" } })
        end
    end
    self.rList:SetData(data)

    local summary = string.format("%s %d   %s %d   %s %d   %s %d   %s %d",
        ns.ATT_LABEL.present, counts.present, ns.ATT_LABEL.late, counts.late, ns.ATT_LABEL.bench, counts.bench,
        ns.ATT_LABEL.excused, counts.excused, ns.ATT_LABEL.noshow, counts.noshow)
    if counts.none > 0 and not closed then
        summary = summary .. string.format("   |cffff8040No status %d (= No-show on close)|r", counts.none)
    end
    local second
    if closed then
        second = string.format("|cff888888Closed %s - points applied.  Players with SR: %d  |  %d SR each|r",
            date("%d.%m. %H:%M", raid.closedAt or 0), srPlayers, raid.srCount)
    else
        second = string.format("Players with SR: %d  |  %d SR each  |  SRs %s", srPlayers, raid.srCount,
            raid.status == "locked" and "|cffffd100locked|r" or "|cff40ff40open|r")
        if raid.manager and not officer and isOfficer then
            second = second .. "  |  |cffff8040managed by " .. raid.manager .. " - view only|r"
        end
    end
    self.rInfo:SetText(summary .. "\n" .. second)
end

function UI:LoadPresent()
    local raid = ns:GetRaid(self.selectedRaid)
    if not raid then ns:Print("Create a raid first (Raid or Officer tab).", "important") return end
    if raid.status == "closed" then ns:Print("This raid is already closed.", "important") return end
    if not IsInGroup() then ns:Print("You are not in a group.", "important") return end
    local map = {}
    for i = 1, GetNumGroupMembers() do
        local name, online
        if IsInRaid() then
            local n, _, _, _, _, _, _, isOnline = GetRaidRosterInfo(i)
            name, online = n, isOnline
        else
            local unit = (i == GetNumGroupMembers()) and "player" or ("party" .. i)
            name, online = UnitName(unit), UnitIsConnected(unit)
        end
        name = ns.Short(name)
        if name and not ns.IsSecret(name) and online and not raid.attendance[name] then
            map[name] = "present"
        end
    end
    ns:DoOp({ op = "attendBulk", id = raid.id, map = map })
end

function UI:CloseRaid()
    local raid = ns:GetRaid(self.selectedRaid)
    if not raid then return end
    local unmarked = {}
    for n, items in pairs(raid.sr) do
        if #items > 0 and not raid.attendance[n] then table.insert(unmarked, n) end
    end
    local text = "Close the raid and recalculate points?\n\nThis cannot be undone."
    if #unmarked > 0 then
        text = text .. "\n\n|cffff8040No status (will get No-show -" .. ns:S().config.noShowPenalty .. "):|r\n" .. table.concat(unmarked, ", ")
    end
    Confirm(text, function()
        if ns:DoOp({ op = "close", id = raid.id }) then
            ns:Print("Raid closed, points recalculated. Sending data to the guild...")
            ns.Comm:BroadcastFull(true)
        end
    end)
end

---------------------------------------------------------------------------
-- Záložka: Body
---------------------------------------------------------------------------
function UI:BuildPointsPage(p)
    self.pInst = Btn(p, "", 220, function(btn)
        UI:InstanceMenu(btn, UI.pointsInst, function(key) UI.pointsInst = key UI:Refresh() end)
    end)
    self.pInst:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    self.pHist = Btn(p, "Change history", 140, function()
        UI.showHistory = not UI.showHistory
        UI:Refresh()
    end)
    self.pHist:SetPoint("LEFT", self.pInst, "RIGHT", 6, 0)
    self.pInfo = Label(p, "", "GameFontHighlightSmall")
    self.pInfo:SetPoint("LEFT", self.pHist, "RIGHT", 10, 0)

    self.pList = CreateList(p, { { w = 110 }, { w = 270 }, { w = 60, align = "RIGHT" }, { w = 110 } })
    self.pList.sf:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -30)
    self.pList.sf:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -26, 4)
end

function UI:RefreshPoints()
    local st = ns:S()
    local officer = ns:IsOfficer()
    if not self.pointsInst then
        local r = ns:GetRaid(self.selectedRaid)
        self.pointsInst = r and r.instance or ns.Loot:Instances()[1]
    end
    local inst = self.pointsInst
    self.pInst:SetText(ns.Loot:InstanceName(inst))
    self.pHist:SetText(self.showHistory and "Back to points" or "Change history")

    local data = {}
    if self.showHistory then
        self.pInfo:SetText("Recent point changes (newest first)")
        for i = #st.log, math.max(1, #st.log - 300), -1 do
            local e = st.log[i]
            if e.inst == inst then
                local change = string.format("%s -> %s", e.old and tostring(e.old) or "-", e.new and tostring(e.new) or "-")
                table.insert(data, { itemID = e.item, icon = e.item and ns.ItemIcon(e.item),
                    cols = { ns:ClassColorName(e.name or "?"), e.item and ns.ItemColored(e.item) or "", change,
                        date("%d.%m. ", e.t or 0) .. tostring(e.reason or "") } })
            end
        end
    else
        local rows = {}
        for name, p in pairs(st.players) do
            local b = p.bonus and p.bonus[inst]
            if b then
                for id, pts in pairs(b) do
                    table.insert(rows, { name = name, id = id, pts = pts, miss = p.miss and p.miss[inst] or 0 })
                end
            end
        end
        table.sort(rows, function(a, b)
            if a.pts ~= b.pts then return a.pts > b.pts end
            return a.name < b.name
        end)
        self.pInfo:SetText(string.format("%d entries. Absences = raids missed in a row.", #rows))
        for _, r in ipairs(rows) do
            local btn
            if officer then
                btn = { text = "Edit", w = 70, fn = function()
                    Ask(string.format("New points for %s (empty = delete):", r.name), tostring(r.pts), function(txt)
                        local v = tonumber(txt)
                        ns:DoOp({ op = "adjust", name = r.name, inst = inst, item = r.id, value = v })
                    end)
                end }
            end
            table.insert(data, { itemID = r.id, icon = ns.ItemIcon(r.id),
                cols = { ns:ClassColorName(r.name), ns.ItemColored(r.id), "|cff40ff40+" .. r.pts .. "|r",
                    r.miss > 0 and ("|cffff8040absences: " .. r.miss .. "|r") or "" },
                btn = btn })
        end
    end
    self.pList:SetData(data)
end

---------------------------------------------------------------------------
-- Záložka: Officer
---------------------------------------------------------------------------
---------------------------------------------------------------------------
-- Záložka: Loot (čo padlo, komu to ide, odovzdanie)
---------------------------------------------------------------------------
function UI:BuildLootPage(p)
    self.lCollector = Btn(p, "Collector: none", 200, function(btn) UI:CollectorMenu(btn) end)
    self.lCollector:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    self.lCollector:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Loot collector")
        GameTooltip:AddLine("The player who collects all loot (epic+ by default). Raiders with GuildSR auto-pass on group loot rolls in this raid, the collector rolls need/greed.", 1, 1, 1, true)
        GameTooltip:AddLine("Awarded items are handed over by trade - GuildSR puts them into the trade window.", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    self.lCollector:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.lInfo = Label(p, "", "GameFontHighlightSmall")
    self.lInfo:SetPoint("LEFT", self.lCollector, "RIGHT", 10, 0)
    self.lInfo:SetPoint("RIGHT", p, "RIGHT", -4, 0)

    self.lList = CreateList(p, { { w = 190 }, { w = 100 }, { w = 50, align = "RIGHT" }, { w = 150 } })
    self.lList.sf:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -30)
    self.lList.sf:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -26, 22)

    self.lHint = Label(p, "", "GameFontDisableSmall")
    self.lHint:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 4, 4)
    self.lHint:SetText("Alt+click an item (bags, loot window, chat) to roll it.  Trade the winner and GuildSR fills the trade window.")
end

function UI:CollectorMenu(anchor)
    local raid = ns:GetRaid(self.selectedRaid)
    if not raid then return end
    local entries = {
        { text = "|cff888888None (normal loot)|r", checked = raid.collector == nil, fn = function()
            ns:DoOp({ op = "collector", id = raid.id })
        end },
    }
    local names = {}
    for _, m in ipairs(ns.LootMaster:GroupMembers()) do table.insert(names, m.name) end
    table.sort(names)
    for _, n in ipairs(names) do
        table.insert(entries, { text = ns:ClassColorName(n), checked = raid.collector == n, fn = function()
            ns:DoOp({ op = "collector", id = raid.id, name = n })
        end })
    end
    self:ShowMenu(anchor, entries)
end

function UI:AwardMenu(anchor, raid, drop)
    local st = ns:S()
    local entries, seen = {}, {}
    local holders = ns.Points.Holders(st, raid, drop.item)
    local srList = {}
    for n, b in pairs(holders) do table.insert(srList, { n = n, b = b }) end
    table.sort(srList, function(a, b) return a.b > b.b end)
    local function award(name)
        if ns:DoOp({ op = "award", id = raid.id, name = name, item = drop.item, key = drop.key }) then
            if ns.LootMaster:TryMasterLoot(drop.item, name) then
                ns:Print(ns.ItemColored(drop.item) .. " given to " .. name .. " (master loot).")
            else
                ns:Print(ns.ItemColored(drop.item) .. " awarded to " .. name .. ". Trade it to them.")
            end
        end
    end
    for _, e in ipairs(srList) do
        seen[e.n] = true
        table.insert(entries, { text = ns:ClassColorName(e.n) .. "  |cff40ff40SR +" .. e.b .. "|r", checked = drop.winner == e.n,
            fn = function() award(e.n) end })
    end
    local names = {}
    for _, m in ipairs(ns.LootMaster:GroupMembers()) do
        if not seen[m.name] then table.insert(names, m.name) end
    end
    table.sort(names)
    for _, n in ipairs(names) do
        table.insert(entries, { text = ns:ClassColorName(n), checked = drop.winner == n, fn = function() award(n) end })
    end
    table.insert(entries, { text = "|cffa335eeDisenchant|r", checked = drop.status == "de", fn = function()
        ns:DoOp({ op = "dropset", id = raid.id, key = drop.key, status = "de", winner = "" })
    end })
    table.insert(entries, { text = "|cffffd100Guild bank|r", checked = drop.status == "bank", fn = function()
        ns:DoOp({ op = "dropset", id = raid.id, key = drop.key, status = "bank", winner = "" })
    end })
    table.insert(entries, { text = "|cffffffffMark as handed over|r", fn = function()
        ns:DoOp({ op = "dropset", id = raid.id, key = drop.key, status = "done", holder = drop.winner or "" })
    end })
    table.insert(entries, { text = "|cff888888Reset to pending|r", fn = function()
        ns:DoOp({ op = "dropset", id = raid.id, key = drop.key, status = "pending", winner = "" })
    end })
    table.insert(entries, { text = "|cffff4040Remove from list|r", fn = function()
        ns:DoOp({ op = "dropdel", id = raid.id, key = drop.key })
    end })
    self:ShowMenu(anchor, entries)
end

local function DropStatusText(d, me)
    if d.status == "done" then
        return "|cff40ff40" .. (d.winner or d.holder or "?") .. " (done)|r"
    elseif d.status == "awarded" then
        local extra = ""
        if d.holder == me or d.holder == nil then
            extra = " |cffff8040(trade)|r"
        elseif d.holder ~= d.winner then
            extra = " |cffff8040(" .. d.holder .. " has it)|r"
        end
        return "-> " .. ns:ClassColorName(d.winner or "?") .. extra
    elseif d.status == "de" then
        return "|cffa335eeDisenchant|r"
    elseif d.status == "bank" then
        return "|cffffd100Guild bank|r"
    end
    return "|cffffd100pending|r" .. (d.holder and (" |cff888888(" .. d.holder .. ")|r") or "")
end

function UI:RefreshLoot()
    local raid = ns:GetRaid(self.selectedRaid)
    local officer = ns:IsOfficer() and ns:CanManage(raid)
    local me = ns.PlayerName()
    self.lCollector:SetShown(officer)
    if not raid then
        self.lInfo:SetText("No raid.")
        self.lList:SetData({})
        return
    end
    self.lCollector:SetText("Collector: " .. (raid.collector or "none"))
    self.lCollector:SetEnabled(raid.status ~= "closed")

    local st = ns:S()
    local drops = raid.drops or {}
    local data, pending, toTrade = {}, 0, 0
    for i = #drops, 1, -1 do
        local d = drops[i]
        if d.status == "pending" then pending = pending + 1 end
        if d.status == "awarded" and (d.holder == me or d.holder == nil) then toTrade = toTrade + 1 end
        local n = 0
        for _ in pairs(ns.Points.Holders(st, raid, d.item)) do n = n + 1 end
        local btn, btn2
        if officer then
            if d.status == "pending" then
                btn = { text = "Roll", w = 60, fn = function() ns.Roll:Start(d.item, nil, nil, d.key) end }
            elseif d.status == "awarded" and d.winner and (d.holder == me or d.holder == nil) then
                local winner = d.winner
                btn = { text = "Trade", w = 60, fn = function() ns.LootMaster:StartTrade(winner) end }
            end
            btn2 = { text = "Award...", w = 80, fn = function(anchor)
                local r = ns:GetRaid(raid.id)
                local cur = r and ns.FindDrop(r, d.key)
                if cur then UI:AwardMenu(anchor, r, cur) end
            end }
        end
        table.insert(data, {
            itemID = d.item, icon = ns.ItemIcon(d.item),
            cols = { ns.ItemColored(d.item), d.boss ~= "" and d.boss or date("%H:%M", d.t or 0),
                n > 0 and ("|cff40ff40" .. n .. " SR|r") or "", DropStatusText(d, me) },
            btn = btn, btn2 = btn2,
        })
    end
    if #data == 0 then
        table.insert(data, { cols = { "|cff888888Nothing looted yet. Drops appear here when an officer opens a boss loot window or loot is received.|r" } })
    end
    self.lList:SetData(data)
    self.lInfo:SetText(string.format("Drops: %d   Pending: %d   To trade by you: %d", #drops, pending, toTrade))
end

---------------------------------------------------------------------------
-- Log: bočný panel naľavo od hlavného okna (zapína/vypína tlačidlo Log vľavo dole)
---------------------------------------------------------------------------
function UI:CreateLogPanel(main)
    local f = CreateFrame("Frame", "GuildSRLogPanel", main, "BasicFrameTemplateWithInset")
    f:SetWidth(380)
    f:SetPoint("TOPRIGHT", main, "TOPLEFT", -2, 0)
    f:SetPoint("BOTTOMRIGHT", main, "BOTTOMLEFT", -2, 0)
    f:EnableMouse(true)
    local t = Label(f, "GuildSR - Log", "GameFontHighlight")
    t:SetPoint("TOP", f, "TOP", 0, -6)
    self.gClear = Btn(f, "Clear", 70, function()
        GuildSRDB.msgLog = {}
        ns.unreadLog = 0
        UI:Refresh()
    end)
    self.gClear:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -30)
    self.gInfo = Label(f, "Newest first. Hover a line to read all of it.", "GameFontDisableSmall")
    self.gInfo:SetPoint("LEFT", self.gClear, "RIGHT", 8, 0)
    self.gList = CreateList(f, { { w = 56 }, { w = 270 } }, 4)
    self.gList.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -58)
    self.gList.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -30, 12)
    if f.CloseButton then
        f.CloseButton:SetScript("OnClick", function() UI:ToggleLogPanel(false) end)
    end
    self:AddThemeOverlay(f)
    self.logPanel = f
    f:SetShown(GuildSRDB.ui.logPanel ~= false)
end

function UI:ToggleLogPanel(show)
    if not self.logPanel then return end
    if show == nil then show = not self.logPanel:IsShown() end
    GuildSRDB.ui.logPanel = show
    self.logPanel:SetShown(show)
    self:Refresh()
end

function UI:RefreshLog()
    local data = {}
    local log = GuildSRDB.msgLog or {}
    for i = #log, 1, -1 do
        local e = log[i]
        local color = e.l == "important" and "|cffffd100" or "|cffaaaaaa"
        table.insert(data, { cols = { color .. date("%H:%M", e.t or 0) .. "|r", e.m }, tip = date("%H:%M:%S  ", e.t or 0) .. e.m })
    end
    if #data == 0 then
        table.insert(data, { cols = { "", "|cff888888No messages.|r" } })
    end
    self.gList:SetData(data)
end

---------------------------------------------------------------------------
-- Okno Settings (osobné nastavenia každého hráča)
---------------------------------------------------------------------------
UI.SETTINGS = {
    { key = "chatOutput",   label = "Show addon messages in chat",            default = false },
    { key = "minimapShown", label = "Show minimap button",                    default = true,
      get = function() return not GuildSRDB.ui.minimapHidden end,
      set = function(v)
          GuildSRDB.ui.minimapHidden = not v
          ns.Minimap:Create()
          if ns.Minimap.button then ns.Minimap.button:SetShown(v) end
      end },
    { key = "notifySR",     label = "Notify me when someone sets an SR (officers)", default = true },
    { key = "whisperSR",    label = "Accept !sr whispers (officers)",         default = true },
    { key = "hideWhispers", label = "Hide !sr whispers and replies in chat",  default = false },
    { key = "autoTrade",    label = "Put awarded items into the trade window", default = true },
    { key = "autoPass",     label = "Auto-pass on loot when a collector is set", default = true },
    { key = "altClickRoll", label = "Alt+click an item to roll it (officers)", default = true },
}

local function SettingValue(def)
    if def.get then return def.get() end
    local v = GuildSRDB.ui[def.key]
    if v == nil then return def.default end
    return v
end

-- Veľkosť okien addonu (Settings -> Window size)
function UI:Scale()
    return tonumber(GuildSRDB.ui.scale) or 1
end

function UI:ApplyScale()
    local sc = self:Scale()
    for _, f in ipairs({ self.frame, self.rollFrame, self.lootPanel, self.settingsFrame, self.exportFrame }) do
        if f then f:SetScale(sc) end
    end
end

function UI:ChangeScale(delta)
    local sc = math.floor((self:Scale() + delta) * 100 + 0.5) / 100
    sc = math.max(0.7, math.min(1.5, sc))
    GuildSRDB.ui.scale = sc
    self:ApplyScale()
    self:RefreshSettings()
end

function UI:ToggleSettings()
    if not self.settingsFrame then self:CreateSettings() end
    local f = self.settingsFrame
    if f:IsShown() then f:Hide() else self:RefreshSettings() f:Show() end
end

function UI:CreateSettings()
    local f = CreateFrame("Frame", "GuildSRSettingsFrame", UIParent, "BasicFrameTemplateWithInset")
    MakeTopLevel(f)
    f:SetSize(380, 154 + #self.SETTINGS * 26)
    f:SetPoint("BOTTOMRIGHT", self.frame or UIParent, "BOTTOMRIGHT", 0, 0)
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    tinsert(UISpecialFrames, "GuildSRSettingsFrame")
    local t = Label(f, "GuildSR - Settings", "GameFontHighlight")
    t:SetPoint("TOP", f, "TOP", 0, -6)

    local lt = Label(f, "Theme", "GameFontNormal")
    lt:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -38)
    f.theme = Btn(f, "", 200, function(btn) UI:ThemeMenu(btn) end)
    f.theme:SetPoint("LEFT", lt, "LEFT", 140, 0)

    local ls = Label(f, "Window size", "GameFontNormal")
    ls:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -70)
    f.scaleMinus = Btn(f, "-", 30, function() UI:ChangeScale(-0.05) end)
    f.scaleMinus:SetPoint("LEFT", ls, "LEFT", 140, 0)
    f.scaleText = Label(f, "100%", "GameFontHighlight")
    f.scaleText:SetPoint("LEFT", f.scaleMinus, "RIGHT", 10, 0)
    f.scaleText:SetWidth(50)
    f.scaleText:SetJustifyH("CENTER")
    f.scalePlus = Btn(f, "+", 30, function() UI:ChangeScale(0.05) end)
    f.scalePlus:SetPoint("LEFT", f.scaleText, "RIGHT", 10, 0)
    f.scaleReset = Btn(f, "Reset", 60, function() GuildSRDB.ui.scale = 1 UI:ApplyScale() UI:RefreshSettings() end)
    f.scaleReset:SetPoint("LEFT", f.scalePlus, "RIGHT", 8, 0)

    local lo = Label(f, "Options", "GameFontNormal")
    lo:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -104)
    f.checks = {}
    for i, def in ipairs(self.SETTINGS) do
        local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -120 - (i - 1) * 26)
        local lbl = Label(f, def.label, "GameFontHighlight")
        lbl:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        cb:SetScript("OnClick", function(self)
            local v = self:GetChecked() and true or false
            if def.set then def.set(v) else GuildSRDB.ui[def.key] = v end
            UI:Refresh()
        end)
        f.checks[i] = cb
    end
    local hint = Label(f, "Settings are saved for you only.", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 14)
    UI:AddThemeOverlay(f)
    self.settingsFrame = f
    f:SetScale(self:Scale())
end

function UI:RefreshSettings()
    local f = self.settingsFrame
    if not f then return end
    f.theme:SetText(self:Theme().name)
    f.scaleText:SetText(math.floor(self:Scale() * 100 + 0.5) .. "%")
    for i, def in ipairs(self.SETTINGS) do f.checks[i]:SetChecked(SettingValue(def)) end
end

local CONFIG_FIELDS = {
    { "srPerRaid", "SR per raid" },
    { "bonusPerRaid", "Bonus per raid" },
    { "benchBonus", "Bench bonus" },
    { "latePenalty", "Late penalty" },
    { "noShowPenalty", "No-show penalty" },
    { "resetAfterMisses", "Reset after X absences" },
    { "rollTime", "Roll time (s)" },
    { "minQuality", "Min. quality in loot window" },
    { "officerMaxRank", "Officer rank (0=GM) - GM only" },
}

function UI:BuildOfficerPage(p)
    self.oNotice = Label(p, "", "GameFontHighlight")
    self.oNotice:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -4)

    self.oBox = CreateFrame("Frame", nil, p)
    self.oBox:SetAllPoints()
    local b = self.oBox

    -- Nový raid
    local h1 = Label(b, "New raid")
    h1:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -4)
    self.newInst = ns.Loot:CurrentInstance() or ns.Loot:Instances()[1]
    self.oInst = Btn(b, "", 220, function(btn)
        UI:InstanceMenu(btn, UI.newInst, function(key) UI.newInst = key UI:Refresh() end)
    end)
    self.oInst:SetPoint("TOPLEFT", h1, "BOTTOMLEFT", 0, -6)
    local l = Label(b, "SR:", "GameFontHighlightSmall")
    l:SetPoint("LEFT", self.oInst, "RIGHT", 10, 0)
    self.oSR = EditBox(b, 30)
    self.oSR:SetPoint("LEFT", l, "RIGHT", 8, 0)
    self.oCreate = Btn(b, "Create raid", 130, function()
        UI:CreateRaid(UI.newInst, tonumber(UI.oSR:GetText()))
    end)
    self.oCreate:SetPoint("LEFT", self.oSR, "RIGHT", 10, 0)
    self.oDelete = Btn(b, "Delete selected raid", 160, function()
        local r = ns:GetRaid(UI.selectedRaid)
        if not r then return end
        Confirm("Really delete raid " .. ns:RaidLabel(r) .. "?\nSRs and attendance will be lost (points stay).", function()
            ns:DoOp({ op = "delete", id = r.id })
            UI.selectedRaid = nil
        end)
    end)
    self.oDelete:SetPoint("LEFT", self.oCreate, "RIGHT", 10, 0)

    -- Nastavenia
    local h2 = Label(b, "Point rules")
    h2:SetPoint("TOPLEFT", self.oInst, "BOTTOMLEFT", 0, -16)
    self.oFields = {}
    for i, f in ipairs(CONFIG_FIELDS) do
        local col = (i - 1) % 3
        local rowN = math.floor((i - 1) / 3)
        local lab = Label(b, f[2], "GameFontHighlightSmall")
        lab:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", col * 240, -10 - rowN * 28)
        lab:SetWidth(160)
        local e = EditBox(b, 50)
        e:SetPoint("LEFT", lab, "RIGHT", 8, 0)
        self.oFields[f[1]] = e
    end
    self.oSave = Btn(b, "Save rules", 140, function() UI:SaveConfig() end)
    self.oSave:SetPoint("TOPLEFT", h2, "BOTTOMLEFT", 0, -100)

    -- Pridať item
    local h3 = Label(b, "Add item to instance (ItemID or shift-click an item)")
    h3:SetPoint("TOPLEFT", self.oSave, "BOTTOMLEFT", 0, -16)
    self.oItem = EditBox(b, 220)
    self.oItem:SetPoint("TOPLEFT", h3, "BOTTOMLEFT", 6, -6)
    UI.itemEdit = self.oItem
    local lb = Label(b, "Boss:", "GameFontHighlightSmall")
    lb:SetPoint("LEFT", self.oItem, "RIGHT", 10, 0)
    self.oBoss = EditBox(b, 150)
    self.oBoss:SetPoint("LEFT", lb, "RIGHT", 8, 0)
    self.oAddItem = Btn(b, "Add", 90, function()
        local id = ns.ItemIDFromLink(UI.oItem:GetText())
        if not id then ns:Print("Enter an ItemID or paste an item link.", "important") return end
        if ns:DoOp({ op = "additem", inst = UI.newInst, item = id, boss = strtrim(UI.oBoss:GetText() or "") }) then
            ns:Print("Added: " .. ns.ItemColored(id) .. " -> " .. ns.Loot:InstanceName(UI.newInst))
            UI.oItem:SetText("")
        end
    end)
    self.oAddItem:SetPoint("LEFT", self.oBoss, "RIGHT", 10, 0)
    local hint = Label(b, "Items are added to the instance selected under New raid. Items from boss loot windows are added automatically.", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", self.oItem, "BOTTOMLEFT", -6, -6)

    -- Sync / export
    local h4 = Label(b, "Data")
    h4:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -16)
    self.oSync = Btn(b, "Send data to guild", 160, function() ns.Comm:BroadcastFull(true) end)
    self.oSync:SetPoint("TOPLEFT", h4, "BOTTOMLEFT", 0, -6)
    self.oExport = Btn(b, "Export (JSON)", 140, function() UI:ShowExport() end)
    self.oExport:SetPoint("LEFT", self.oSync, "RIGHT", 10, 0)
    self.oReq = Btn(b, "Request SRs", 120, function() ns.Comm:RequestSR() end)
    self.oReq:SetPoint("LEFT", self.oExport, "RIGHT", 10, 0)
    self.oVer = Btn(b, "Versions", 90, function() ns.Comm:PrintVersions() end)
    self.oVer:SetPoint("LEFT", self.oReq, "RIGHT", 10, 0)
    self.oRev = Label(b, "", "GameFontHighlightSmall")
    self.oRev:SetPoint("TOPLEFT", self.oSync, "BOTTOMLEFT", 0, -8)

    if ChatEdit_InsertLink then
        hooksecurefunc("ChatEdit_InsertLink", function(link)
            if UI.itemEdit and UI.itemEdit:HasFocus() and type(link) == "string" then
                UI.itemEdit:SetText(link)
            end
        end)
    end
end

function UI:RefreshOfficer()
    local officer = ns:IsOfficer()
    self.oBox:SetShown(officer)
    self.oNotice:SetShown(not officer)
    if not officer then
        self.oNotice:SetText("Officers only (guild rank <= " .. ns:S().config.officerMaxRank .. ").")
        return
    end
    local st = ns:S()
    self.oInst:SetText(ns.Loot:InstanceName(self.newInst))
    if not self.oSR:HasFocus() then self.oSR:SetText(tostring(st.config.srPerRaid)) end
    for key, e in pairs(self.oFields) do
        if not e:HasFocus() then e:SetText(tostring(st.config[key])) end
    end
    local rankBox = self.oFields.officerMaxRank
    if ns:IsGM() then rankBox:Enable() else rankBox:Disable() end
    self.oDelete:SetEnabled(ns:GetRaid(self.selectedRaid) ~= nil)
    self.oRev:SetText(string.format("rev %d, last change by: %s", st.rev, st.updatedBy or "-"))
end

function UI:SaveConfig()
    local st = ns:S()
    local changed = 0
    for key, e in pairs(self.oFields) do
        local v = tonumber(e:GetText())
        if v and v ~= st.config[key] then
            if ns:DoOp({ op = "config", key = key, value = v }) then changed = changed + 1 end
        end
    end
    ns:Print(changed > 0 and ("Saved changes: " .. changed) or "No changes.")
end

---------------------------------------------------------------------------
-- Export okno
---------------------------------------------------------------------------
function UI:ShowExport()
    if not self.exportFrame then
        local f = CreateFrame("Frame", "GuildSRExportFrame", UIParent, "BasicFrameTemplateWithInset")
    MakeTopLevel(f)
        f:SetSize(600, 420)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        tinsert(UISpecialFrames, "GuildSRExportFrame")
        local t = Label(f, "Export - Ctrl+C to copy", "GameFontHighlight")
        t:SetPoint("TOP", f, "TOP", 0, -6)
        local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -32)
        sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -32, 14)
        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true)
        eb:SetFontObject(ChatFontNormal)
        eb:SetWidth(540)
        eb:SetAutoFocus(false)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        sf:SetScrollChild(eb)
        f.eb = eb
        UI:AddThemeOverlay(f)
        self.exportFrame = f
        f:SetScale(self:Scale())
    end
    local st = ns:S()
    local out = {
        format = "GuildSR-export", version = 1, addon = ns.VERSION,
        guild = ns:GuildKey(), exportedAt = ns.Now(), exportedBy = ns.PlayerName(),
        rev = st.rev, config = st.config, players = st.players, raids = st.raids,
        raidOrder = st.raidOrder, customItems = st.customItems,
    }
    self.exportFrame.eb:SetText(ns.Ser.ToJSON(out))
    self.exportFrame:Show()
    self.exportFrame.eb:SetFocus()
    self.exportFrame.eb:HighlightText()
end

---------------------------------------------------------------------------
-- Roll okno
---------------------------------------------------------------------------
function UI:CreateRollFrame()
    local f = CreateFrame("Frame", "GuildSRRollFrame", UIParent, "BasicFrameTemplateWithInset")
    MakeTopLevel(f)
    f:SetSize(340, 330)
    f:SetPoint("RIGHT", UIParent, "RIGHT", -240, 60)
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    f:Hide()

    local t = Label(f, "GuildSR roll", "GameFontHighlight")
    t:SetPoint("TOP", f, "TOP", 0, -6)

    f.itemBtn = CreateFrame("Button", nil, f)
    f.itemBtn:SetSize(36, 36)
    f.itemBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -34)
    f.itemBtn.icon = f.itemBtn:CreateTexture(nil, "ARTWORK")
    f.itemBtn.icon:SetAllPoints()
    f.itemBtn:SetScript("OnEnter", function(self)
        if ns.Roll.current then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetItemByID(ns.Roll.current.item)
            GameTooltip:Show()
        end
    end)
    f.itemBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    f.itemName = Label(f, "", "GameFontNormalLarge")
    f.itemName:SetPoint("TOPLEFT", f.itemBtn, "TOPRIGHT", 8, -2)
    f.itemName:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    f.timer = Label(f, "", "GameFontHighlightSmall")
    f.timer:SetPoint("TOPLEFT", f.itemName, "BOTTOMLEFT", 0, -4)

    f.holders = Label(f, "", "GameFontHighlightSmall")
    f.holders:SetPoint("TOPLEFT", f.itemBtn, "BOTTOMLEFT", 0, -10)
    f.holders:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    f.holders:SetJustifyV("TOP")

    f.results = Label(f, "", "GameFontHighlight")
    f.results:SetPoint("TOPLEFT", f.holders, "BOTTOMLEFT", 0, -10)
    f.results:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    f.results:SetJustifyV("TOP")

    f.roll = Btn(f, "Roll (1-100)", 120, function()
        if RandomRoll then RandomRoll(1, 100) else SlashCmdList.RANDOM("1 100") end
    end)
    f.roll:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 44)
    f.finish = Btn(f, "End roll", 120, function() ns.Roll:Finish() end)
    f.finish:SetPoint("LEFT", f.roll, "RIGHT", 8, 0)
    f.award = Btn(f, "Award", 150, function()
        local c = ns.Roll.current
        if c and c.winner then ns.Roll:Award(c.winner.name) end
    end)
    f.award:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 14)
    f.reroll = Btn(f, "Reroll tie", 110, function() ns.Roll:RerollTie() end)
    f.reroll:SetPoint("LEFT", f.award, "RIGHT", 8, 0)
    f.cancel = Btn(f, "Cancel", 70, function() ns.Roll:Cancel() end)
    f.cancel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 14)
    if f.CloseButton then
        f.CloseButton:HookScript("OnClick", function()
            local c = ns.Roll.current
            if c and c.remote then ns.Roll.current = nil end
        end)
    end

    UI:AddThemeOverlay(f)
    f:SetScript("OnUpdate", function(self, elapsed)
        self.acc = (self.acc or 0) + elapsed
        if self.acc < 0.2 then return end
        self.acc = 0
        local c = ns.Roll.current
        if c and not c.finished then
            self.timer:SetText(string.format("Time left: %ds", math.max(0, math.ceil(c.endsAt - GetTime()))))
        end
    end)
    self.rollFrame = f
    f:SetScale(self:Scale())
end

function UI:RefreshRoll()
    local c = ns.Roll.current
    if not c then
        if self.rollFrame then self.rollFrame:Hide() end
        return
    end
    if not self.rollFrame then self:CreateRollFrame() end
    local f = self.rollFrame
    local master = not c.remote
    f.itemBtn.icon:SetTexture(ns.ItemIcon(c.item))
    f.itemName:SetText(ns.ItemColored(c.item))

    local hs = {}
    for name, b in pairs(c.holders or {}) do table.insert(hs, { name = name, b = b }) end
    table.sort(hs, function(a, b) return a.b > b.b end)
    if #hs > 0 then
        local parts = {}
        for _, e in ipairs(hs) do table.insert(parts, ns:ClassColorName(e.name) .. " |cff40ff40+" .. e.b .. "|r") end
        f.holders:SetText("SR: " .. table.concat(parts, ", "))
    else
        f.holders:SetText("Nobody has SR - free roll.")
    end

    local lines = {}
    for i, e in ipairs(ns.Roll:Evaluate() or {}) do
        if i > 10 then break end
        local col = e.eligible and "|cffffffff" or "|cff777777"
        local txt = e.sr and string.format("%d + %d = |cffffd100%d|r", e.roll, e.bonus, e.total) or tostring(e.roll)
        table.insert(lines, string.format("%s%s|r  %s%s", col, e.name, txt, e.eligible and "" or " (no SR)"))
    end
    f.results:SetText(#lines > 0 and table.concat(lines, "\n") or "|cff888888Waiting for rolls...|r")

    local me = ns.PlayerName()
    f.roll:SetEnabled(not c.finished and not (c.rolls and c.rolls[me]))
    f.finish:SetShown(master)
    f.award:SetShown(master)
    f.reroll:SetShown(master)
    f.cancel:SetShown(master)
    if master then
        f.finish:SetEnabled(not c.finished)
        f.award:SetEnabled(c.finished and c.winner ~= nil)
        f.award:SetText(c.winner and ("Award: " .. c.winner.name) or "Award")
        f.reroll:SetEnabled(c.finished and c.tied ~= nil)
    end
    if f.lastRoll ~= c then
        f.lastRoll = c
        f:Raise()
    end
    if c.finished then
        if master then
            f.timer:SetText(c.winner and "Done - confirm the award." or (c.tied and "Tie." or "Nobody rolled."))
        else
            f.timer:SetText(c.winnerName and ("Winner: " .. c.winnerName) or (c.tied and "Tie - reroll" or "Finished"))
        end
    end
    f:Show()
end

---------------------------------------------------------------------------
-- Panel pri loot okne (officer)
---------------------------------------------------------------------------
function UI:ShowLootPanel(items)
    if not self.lootPanel then
        local f = CreateFrame("Frame", "GuildSRLootPanel", UIParent, "BasicFrameTemplateWithInset")
    MakeTopLevel(f)
        f:SetSize(380, 230)
        f:SetFrameStrata("HIGH")
        local t = Label(f, "GuildSR - loot", "GameFontHighlight")
        t:SetPoint("TOP", f, "TOP", 0, -6)
        f.list = CreateList(f, { { w = 200 }, { w = 30 } })
        f.list.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -30)
        f.list.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -32, 10)
        UI:AddThemeOverlay(f)
        self.lootPanel = f
        f:SetScale(self:Scale())
    end
    local f = self.lootPanel
    f:ClearAllPoints()
    if LootFrame and LootFrame:IsShown() then
        f:SetPoint("TOPLEFT", LootFrame, "TOPRIGHT", 8, 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 250, 0)
    end
    local raid = ns:GetRaid(self.selectedRaid)
    local st = ns:S()
    local data = {}
    for _, it in ipairs(items) do
        local holders = raid and ns.Points.Holders(st, raid, it.id) or {}
        local n = 0
        for _ in pairs(holders) do n = n + 1 end
        table.insert(data, {
            itemID = it.id, icon = ns.ItemIcon(it.id),
            cols = { it.link, n > 0 and ("|cff40ff40" .. n .. " SR|r") or "" },
            btn = { text = "Roll", w = 60, fn = function() ns.Roll:Start(it.id, it.link, nil, it.key) end },
        })
    end
    f.list:SetData(data)
    f:Show()
end

function UI:HideLootPanel()
    if self.lootPanel then self.lootPanel:Hide() end
end

---------------------------------------------------------------------------
-- Prepojenie na udalosti
---------------------------------------------------------------------------
ns:On("GSR_STATE_CHANGED", function() UI:Refresh() end)
ns:On("GSR_ROSTER", function() UI:Refresh() end)
local logRefresh = false
ns:On("GSR_LOG", function()
    if logRefresh then return end
    logRefresh = true
    C_Timer.After(0.2, function()
        logRefresh = false
        UI:Refresh()
    end)
end)
ns:On("GSR_ROLL_UPDATE", function() UI:RefreshRoll() end)

local itemRefresh = false
ns:On("GET_ITEM_INFO_RECEIVED", function()
    if itemRefresh then return end
    itemRefresh = true
    C_Timer.After(0.3, function()
        itemRefresh = false
        UI:Refresh()
        if ns.Roll.current then UI:RefreshRoll() end
    end)
end)
