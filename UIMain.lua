-- GuildSR - hlavné okno (v0.3): ikonová lišta vľavo, stránky, Log panel, Settings, export
local ADDON, ns = ...
local UI = ns.UI
local W = UI.W
local C = W.C

local FRAME_W, FRAME_H, RAIL_W = 1120, 700, 64

-- Stránky: kľúč, popis, ikona, iba pre officerov
UI.PAGES = {
    { key = "sr",      label = "My SR",   icon = "Interface\\Icons\\INV_Misc_Note_01" },
    { key = "signups", label = "Signups", icon = "Interface\\Icons\\INV_Letter_15" },
    { key = "raid",    label = "Raid",    icon = "Interface\\Icons\\INV_Misc_GroupLooking" },
    { key = "groups",  label = "Groups",  icon = "Interface\\Icons\\Spell_Holy_PrayerOfFortitude" },
    { key = "loot",    label = "Loot",    icon = "Interface\\Icons\\INV_Misc_Bag_10" },
    { key = "points",  label = "Points",  icon = "Interface\\Icons\\INV_Misc_Coin_02" },
    { key = "pug",     label = "PUG",     icon = "Interface\\Icons\\INV_Misc_GroupNeedMore" },
    { key = "events",  label = "Events",  icon = "Interface\\Icons\\INV_Misc_Ticket_Darkmoon_01" },
    -- dole nad Help (bottom)
    { key = "officer", label = "Officer", icon = "Interface\\Icons\\INV_Misc_Gear_01", officer = true, bottom = true },
}

local function RailButton(parent, label, icon, fn)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(48, 48)
    W.Skin(b, C.rail, C.rail)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.06)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(24, 24)
    b.icon:SetPoint("TOP", 0, -6)
    b.icon:SetTexture(icon)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.label:SetPoint("BOTTOM", 0, 5)
    b.label:SetText(label)
    b.badge = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.badge:SetPoint("TOPRIGHT", -2, -2)
    b:SetScript("OnClick", fn)
    function b:SetActiveState(on)
        local a = UI:Accent()
        if on then
            b.bgTex:SetColorTexture(a[1] * 0.3, a[2] * 0.3, a[3] * 0.3, 1)
            W.SetBorderColor(b, a)
            b.label:SetTextColor(1, 1, 1)
            b.icon:SetDesaturated(false)
            b.icon:SetAlpha(1)
        else
            W.Fill(b.bgTex, C.rail)
            W.SetBorderColor(b, C.rail)
            b.label:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            b.icon:SetDesaturated(true)
            b.icon:SetAlpha(0.75)
        end
    end
    return b
end

---------------------------------------------------------------------------
-- Hlavička stránky: navigačná cesta + výber raidu vpravo
---------------------------------------------------------------------------
function UI:PageHeader(p, withRaidChip)
    local h = {}
    h.crumb = W.Label(p, "", "GameFontHighlight", C.muted)
    h.crumb:SetPoint("TOPLEFT", p, "TOPLEFT", 20, -18)
    if withRaidChip then
        h.chip = W.Btn(p, "", 260, function(btn) UI:RaidMenu(btn) end, nil, 26)
        h.chip:SetPoint("TOPRIGHT", p, "TOPRIGHT", -40, -12)
        h.chip:GetFontString():SetPoint("CENTER", 0, 0)
    end
    h.title = W.Label(p, "", "GameFontNormalHuge", { 0.953, 0.961, 0.973 })
    h.title:SetPoint("TOPLEFT", p, "TOPLEFT", 20, -46)
    h.sub = W.Label(p, "", "GameFontHighlightSmall", C.muted)
    h.sub:SetPoint("TOPLEFT", h.title, "BOTTOMLEFT", 0, -6)
    return h
end

function UI:RaidChipText(raid)
    if not raid then return W.HEX.muted .. "No raid selected|r" end
    local st = raid.status == "open" and (W.HEX.green .. "SR open|r")
        or raid.status == "locked" and (W.HEX.yellow .. "SR locked|r")
        or (W.HEX.muted .. "closed|r")
    return string.format("%s  %s  ·  %s", ns.Loot:InstanceName(raid.instance), date("%d.%m. %H:%M", ns.RaidDate(raid)), st)
end

---------------------------------------------------------------------------
-- Hlavné okno
---------------------------------------------------------------------------
function UI:Create()
    if self.frame then return end
    local f = W.Window("GuildSRMainFrame", FRAME_W, FRAME_H)
    f:SetPoint("CENTER")
    f:Hide()
    f.close:SetScript("OnClick", function() UI:Toggle() end)
    self.frame = f

    -- ikonová lišta
    local rail = CreateFrame("Frame", nil, f)
    rail:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    rail:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    rail:SetWidth(RAIL_W)
    W.Skin(rail, C.rail, false)
    local logo = rail:CreateTexture(nil, "ARTWORK")
    logo:SetSize(44, 44)
    logo:SetPoint("TOP", 0, -10)
    logo:SetTexture("Interface\\AddOns\\GuildSR\\Media\\GuildSR")
    self.railButtons = {}
    for i, pg in ipairs(self.PAGES) do
        local b = RailButton(rail, pg.label, pg.icon, function() if pg.key == "events" then UI.evView = "list" UI.evEditId = nil end UI.page = pg.key UI:Refresh() end)
        b:SetPoint("TOP", rail, "TOP", 0, -66 - (i - 1) * 56)
        self.railButtons[pg.key] = b
    end
    self.railHelp = RailButton(rail, "Help", "Interface\\Icons\\INV_Misc_QuestionMark", function() if ns.HowTo then ns.HowTo:Toggle() end end)
    self.railHelp:SetPoint("BOTTOM", rail, "BOTTOM", 0, 108)
    W.Tip(self.railHelp, "How to use GuildSR", "Opens a short guide for raiders, officers, rolls, PUG and the raid tools.")
    self.railLog = RailButton(rail, "Log", "Interface\\Icons\\INV_Misc_Book_09", function() UI:ToggleLogPanel() end)
    self.railLog:SetPoint("BOTTOM", rail, "BOTTOM", 0, 58)
    self.railSettings = RailButton(rail, "Settings", "Interface\\Icons\\Trade_Engineering", function() UI:ToggleSettings() end)
    self.railSettings:SetPoint("BOTTOM", rail, "BOTTOM", 0, 8)
    local sep = W.Line(f, true)
    sep:SetPoint("TOPLEFT", rail, "TOPRIGHT", 0, 0)
    sep:SetPoint("BOTTOMLEFT", rail, "BOTTOMRIGHT", 0, 0)

    -- verzia / upozornenie na starú verziu
    self.versionText = W.Label(f, "", "GameFontDisableSmall")
    self.versionText:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 6)

    -- stránky
    self.pages = {}
    for _, pg in ipairs(self.PAGES) do
        local p = CreateFrame("Frame", nil, f)
        p:SetPoint("TOPLEFT", f, "TOPLEFT", RAIL_W + 2, -1)
        p:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
        p:Hide()
        self.pages[pg.key] = p
    end
    self:BuildSRPage(self.pages.sr)
    self:BuildRaidPage(self.pages.raid)
    self:BuildLootPage(self.pages.loot)
    self:BuildPointsPage(self.pages.points)
    self:BuildOfficerPage(self.pages.officer)
    self:BuildPugPage(self.pages.pug)
    self:BuildSignupsPage(self.pages.signups)
    self:BuildGroupsPage(self.pages.groups)
    self:BuildEventsPage(self.pages.events)
    f.close:Raise()

    self:CreateLogPanel(f)
    self:ApplyScale()
end

function UI:Toggle()
    self:Create()
    if self.frame:IsShown() then
        self.frame:Hide()
        self:HideMenu()
    else
        self.frame:Show()
        self:Refresh()
    end
end

function UI:Refresh()
    if not self.frame or not self.frame:IsShown() then return end
    self:EnsureSelectedRaid()
    local officer = ns:IsOfficer()
    -- stránky iba pre officerov
    for _, pg in ipairs(self.PAGES) do
        if pg.key == self.page and pg.officer and not officer then self.page = "sr" end
    end
    for _, pg in ipairs(self.PAGES) do
        local b = self.railButtons[pg.key]
        b:SetShown(not pg.officer or officer)
        b:SetActiveState(pg.key == self.page)
        self.pages[pg.key]:SetShown(pg.key == self.page)
    end
    -- rozostupy lišty podľa viditeľných tlačidiel (Officer dole nad Help)
    local y = -62
    for _, pg in ipairs(self.PAGES) do
        local b = self.railButtons[pg.key]
        b:ClearAllPoints()
        if pg.bottom then
            b:SetPoint("BOTTOM", b:GetParent(), "BOTTOM", 0, 158)
        elseif b:IsShown() then
            b:SetPoint("TOP", b:GetParent(), "TOP", 0, y)
            y = y - 52
        end
    end
    -- Log panel
    if self.logPanel and self.logPanel:IsShown() then
        ns.unreadLog = 0
        self:RefreshLog()
    end
    local unread = ns.unreadLog or 0
    self.railLog:SetActiveState(self.logPanel and self.logPanel:IsShown())
    self.railLog.badge:SetText(unread > 0 and (W.HEX.yellow .. math.min(unread, 99) .. "|r") or "")
    self.railSettings:SetActiveState(self.settingsFrame and self.settingsFrame:IsShown())
    self.railHelp:SetActiveState(false)
    self.versionText:SetText(ns.outdated and (W.HEX.red .. "OUTDATED - update to v" .. ns.outdated .. "|r")
        or ("GuildSR v" .. ns.VERSION))

    local fn = ({ sr = self.RefreshSR, raid = self.RefreshRaid, loot = self.RefreshLoot,
        points = self.RefreshPoints, officer = self.RefreshOfficer, pug = self.RefreshPug, signups = self.RefreshSignups, groups = self.RefreshGroups,
        events = self.RefreshEvents })[self.page]
    if fn then
        local ok, err = pcall(fn, self)
        if not ok and err ~= self.lastUIError then
            self.lastUIError = err
            ns:Print("UI error (please send to Tuaros): " .. tostring(err), "important")
        end
    end
end

---------------------------------------------------------------------------
-- Log: panel naľavo od hlavného okna
---------------------------------------------------------------------------
function UI:CreateLogPanel(main)
    local f = W.Window(nil, 380, FRAME_H, "LOG", main)
    f:ClearAllPoints()
    f:SetPoint("TOPRIGHT", main, "TOPLEFT", -4, 0)
    f:SetPoint("BOTTOMRIGHT", main, "BOTTOMLEFT", -4, 0)
    f.close:SetScript("OnClick", function() UI:ToggleLogPanel(false) end)
    self.gClear = W.Btn(f, "Clear", 70, function()
        GuildSRDB.msgLog = {}
        ns.unreadLog = 0
        UI:Refresh()
    end, nil, 22)
    self.gClear:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -34)
    local info = W.Label(f, "Newest first. Hover a line to read all of it.", "GameFontDisableSmall")
    info:SetPoint("LEFT", self.gClear, "RIGHT", 10, 0)
    self.gList = W.CreateList(f, { { w = 46 }, { w = 290 } }, 8, 24)
    self.gList.sf:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -64)
    self.gList.sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 8)
    self.logPanel = f
    f:SetShown(GuildSRDB.ui.logPanel == true)
end

function UI:ToggleLogPanel(show)
    if not self.logPanel then return end
    if show == nil then show = not self.logPanel:IsShown() end
    GuildSRDB.ui.logPanel = show
    self.logPanel:SetShown(show)
    self:PlaceSettings()
    self:Refresh()
end

function UI:RefreshLog()
    local data = {}
    local log = GuildSRDB.msgLog or {}
    for i = #log, 1, -1 do
        local e = log[i]
        local col = e.l == "important" and W.HEX.yellow or W.HEX.muted
        table.insert(data, { cols = { col .. date("%H:%M", e.t or 0) .. "|r", e.m }, tip = date("%H:%M:%S  ", e.t or 0) .. e.m })
    end
    if #data == 0 then table.insert(data, { cols = { "", W.HEX.muted .. "No messages.|r" } }) end
    self.gList:SetData(data)
end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------
UI.SETTINGS = {
    { key = "chatOutput",   label = "Show addon messages in chat",               default = false },
    { key = "minimapShown", label = "Show minimap button",                       default = true,
      get = function() return not GuildSRDB.ui.minimapHidden end,
      set = function(v)
          GuildSRDB.ui.minimapHidden = not v
          ns.Minimap:Create()
          if ns.Minimap.button then ns.Minimap.button:SetShown(v) end
      end },
    { key = "notifySR",     label = "Notify me when someone sets an SR (officers)", default = true },
    { key = "whisperSR",    label = "Accept !sr whispers (officers)",            default = true },
    { key = "hideWhispers", label = "Hide !sr whispers and replies in chat",     default = false },
    { key = "autoTrade",    label = "Put awarded items into the trade window",   default = true },
    { key = "autoPass",     label = "Auto-pass on loot when a collector is set", default = true },
    { key = "altClickRoll", label = "Alt+click an item to roll it (officers)",   default = true },
    { key = "autoMasterLoot", label = "Master loot: give awarded items when I open loot", default = true },
    { key = "autoCloseRoll", label = "Close the roll window when the roll ends",  default = true },
    { key = "itemTooltip",  label = "Show SR info in item tooltips",             default = true },
    { key = "rcAutoOpen",   label = "Open the buff overview on a ready check (lead / assist)", default = true },
    { key = "leaderBar",    label = "Show the raid control panel (lead / assist)", default = true,
      set = function(v) GuildSRDB.ui.leaderBar = v if ns.RaidCheck then ns.RaidCheck:UpdateBar() end end },
    { key = "cdShown", label = "Show the raid cooldowns window", default = false,
      get = function() return GuildSRDB.ui.cdShown and true or false end,
      set = function(v) if ns.Cooldowns then ns.Cooldowns:SetEnabled(v) end end },
    { key = "hideBlizzRaidBar", label = "Hide the Blizzard raid manager (use GuildSR raid control)", default = false,
      set = function(v) GuildSRDB.ui.hideBlizzRaidBar = v if ns.RaidCheck then ns.RaidCheck:ApplyBlizzRaidBar() end end },
}

---------------------------------------------------------------------------
-- Klávesová skratka na otvorenie GuildSR (je aj v Esc -> Key Bindings -> AddOns)
---------------------------------------------------------------------------
BINDING_HEADER_GUILDSR = "GuildSR"
BINDING_NAME_GUILDSR_TOGGLE = "Open / close GuildSR"
function GuildSR_ToggleBinding() if ns.UI then ns.UI:Toggle() end end

local BIND = "GUILDSR_TOGGLE"
function UI:BindingText()
    local k = GetBindingKey and GetBindingKey(BIND)
    return k and (GetBindingText and GetBindingText(k) or k) or "not set"
end

local MODS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, UNKNOWN = true }
function UI:CaptureBinding()
    local f = self.settingsFrame
    if not f then return end
    if InCombatLockdown() then ns:Print("Key bindings can't be changed in combat.", "important") return end
    f.bindBtn:SetText("Press a key...  (Esc = cancel)")
    f.capturing = true
    f:EnableKeyboard(true)
    f:SetPropagateKeyboardInput(false)
    f:SetScript("OnKeyDown", function(self, key)
        if MODS[key] then return end
        self.capturing = nil
        self:EnableKeyboard(false)
        self:SetScript("OnKeyDown", nil)
        if key ~= "ESCAPE" then
            local combo = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
            local old = GetBindingAction(combo)
            for _, k in ipairs({ GetBindingKey(BIND) }) do SetBinding(k) end
            if SetBinding(combo, BIND) then
                SaveBindings(GetCurrentBindingSet())
                ns:Print("GuildSR opens with " .. (GetBindingText and GetBindingText(combo) or combo) .. "." ..
                    ((old and old ~= "" and old ~= BIND) and (" (It was used for " .. (_G["BINDING_NAME_" .. old] or old) .. " before.)") or ""), "important")
            else
                ns:Print("That key can't be used.", "important")
            end
        end
        UI:RefreshSettings()
    end)
end

function UI:ClearBinding()
    if InCombatLockdown() then ns:Print("Key bindings can't be changed in combat.", "important") return end
    for _, k in ipairs({ GetBindingKey(BIND) }) do SetBinding(k) end
    SaveBindings(GetCurrentBindingSet())
    self:RefreshSettings()
end

local function SettingValue(def)
    if def.get then return def.get() end
    local v = GuildSRDB.ui[def.key]
    if v == nil then return def.default end
    return v
end

function UI:ToggleSettings()
    if not self.settingsFrame then self:CreateSettings() end
    local f = self.settingsFrame
    if f:IsShown() then f:Hide() else self:PlaceSettings() self:RefreshSettings() f:Show() end
    self:Refresh()
end

-- Settings vľavo od Logu (ak je otvorený), inak vľavo od hlavného okna
function UI:PlaceSettings()
    local f = self.settingsFrame
    if not f then return end
    local ref = (self.logPanel and self.logPanel:IsShown()) and self.logPanel or self.frame or UIParent
    f:ClearAllPoints()
    if ref == UIParent then f:SetPoint("CENTER") else f:SetPoint("BOTTOMRIGHT", ref, "BOTTOMLEFT", -4, 0) end
end

function UI:CreateSettings()
    local f = W.Window("GuildSRSettingsFrame", 420, 258 + #self.SETTINGS * 30, "SETTINGS")
    f:HookScript("OnHide", function() UI:Refresh() end)
    -- klik kdekoľvek mimo Settings ich zavrie (okrem menu otvoreného zo Settings a tlačidla Settings)
    local watch = CreateFrame("Frame", nil, f)
    pcall(watch.RegisterEvent, watch, "GLOBAL_MOUSE_DOWN")
    watch:SetScript("OnEvent", function()
        if not f:IsShown() or f:IsMouseOver() or f.capturing then return end
        if UI.railSettings and UI.railSettings:IsMouseOver() then return end
        if UI.menu and UI.menu:IsShown() then return end
        if StaticPopup1 and StaticPopup1:IsShown() and StaticPopup1:IsMouseOver() then return end
        f:Hide()
    end)

    local lt = W.Label(f, "Theme", "GameFontHighlight")
    lt:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -46)
    f.theme = W.Btn(f, "", 200, function(btn) UI:ThemeMenu(btn) end)
    f.theme:SetPoint("LEFT", lt, "LEFT", 150, 0)

    local ls = W.Label(f, "Window size", "GameFontHighlight")
    ls:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -82)
    f.scaleMinus = W.Btn(f, "-", 30, function() UI:ChangeScale(-0.05) end)
    f.scaleMinus:SetPoint("LEFT", ls, "LEFT", 150, 0)
    f.scaleText = W.Label(f, "100%", "GameFontHighlight")
    f.scaleText:SetPoint("LEFT", f.scaleMinus, "RIGHT", 8, 0)
    f.scaleText:SetWidth(50)
    f.scaleText:SetJustifyH("CENTER")
    f.scalePlus = W.Btn(f, "+", 30, function() UI:ChangeScale(0.05) end)
    f.scalePlus:SetPoint("LEFT", f.scaleText, "RIGHT", 8, 0)
    f.scaleReset = W.Btn(f, "Reset", 60, function() GuildSRDB.ui.scale = 1 UI:ApplyScale() UI:RefreshSettings() end)
    f.scaleReset:SetPoint("LEFT", f.scalePlus, "RIGHT", 8, 0)

    local lk = W.Label(f, "Open GuildSR key", "GameFontHighlight")
    lk:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -118)
    f.bindBtn = W.Btn(f, "", 168, function() UI:CaptureBinding() end)
    f.bindBtn:SetPoint("LEFT", lk, "LEFT", 150, 0)
    W.Tip(f.bindBtn, "Key to open GuildSR", "Click, then press the key (with Shift / Ctrl / Alt if you like). Also in Esc -> Key Bindings -> AddOns -> GuildSR.")
    f.bindClear = W.Btn(f, "Clear", 60, function() UI:ClearBinding() end)
    f.bindClear:SetPoint("LEFT", f.bindBtn, "RIGHT", 8, 0)
    f:HookScript("OnHide", function(self) self.capturing = nil self:EnableKeyboard(false) self:SetScript("OnKeyDown", nil) end)

    local lo = W.Label(f, "Dungeon order", "GameFontHighlight")
    lo:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -154)
    f.sortBtn = W.Btn(f, "", 200, function(btn) UI:DungeonSortMenu(btn) end)
    f.sortBtn:SetPoint("LEFT", lo, "LEFT", 150, 0)

    -- jazyk tooltipov a Help (tlačidlá a pojmy ostávajú anglicky)
    local ll = W.Label(f, "Language", "GameFontHighlight")
    ll:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -190)
    f.langBtn = W.Btn(f, "", 200, function(btn)
        local items = { { text = W.HEX.muted .. "Tooltips and Help|r" } }
        for _, l in ipairs(ns.LANGS) do
            items[#items + 1] = { text = l.label, checked = ns.Lang() == l.key, fn = function() ns.SetLang(l.key) UI:RefreshSettings() end }
        end
        UI:ShowMenu(btn, items)
    end)
    f.langBtn:SetPoint("LEFT", ll, "LEFT", 150, 0)
    W.Tip(f.langBtn, "Language", "Language of the tooltips and the Help guide. Button names and words like SR, data owner or officer stay in English.")

    f.checks = {}
    for i, def in ipairs(self.SETTINGS) do
        local cb = W.Btn(f, "", 22, nil, nil, 22)
        cb:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -228 - (i - 1) * 30)
        local lbl = W.Label(f, def.label, "GameFontHighlight")
        lbl:SetPoint("LEFT", cb, "RIGHT", 10, 0)
        -- text nesmie prebehnúť mimo okna (do Logu vedľa)
        lbl:SetWidth(f:GetWidth() - 18 - 22 - 10 - 14)
        lbl:SetJustifyH("LEFT")
        lbl:SetWordWrap(false)
        cb:SetScript("OnClick", function()
            local v = not SettingValue(def)
            if def.set then def.set(v) else GuildSRDB.ui[def.key] = v end
            UI:RefreshSettings()
            UI:Refresh()
        end)
        f.checks[i] = cb
    end
    local hint = W.Label(f, "Settings are saved for you only.", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 12)
    self.settingsFrame = f
    f:SetScale(self:Scale())
end

function UI:RefreshSettings()
    local f = self.settingsFrame
    if not f then return end
    f.theme:SetText(self:Theme().name)
    f.scaleText:SetText(math.floor(self:Scale() * 100 + 0.5) .. "%")
    f.bindBtn:SetText(self:BindingText())
    ns.SetFitButton(f.langBtn, ns.LangLabel())
    for _, srt in ipairs(ns.Loot.SORTS) do if srt[1] == ns.Loot:DungeonSort() then f.sortBtn:SetText(srt[2]) end end
    for i, def in ipairs(self.SETTINGS) do
        local on = SettingValue(def)
        f.checks[i]:SetText(on and "x" or "")
        W.SetActive(f.checks[i], on)
    end
end

---------------------------------------------------------------------------
-- Export
---------------------------------------------------------------------------
function UI:ShowExport()
    if not self.exportFrame then
        local f = W.Window("GuildSRExportFrame", 620, 440, "EXPORT  -  Ctrl+C to copy")
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        local sf = W.Scroll(f)
        sf:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -40)
        sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 14)
        local eb = CreateFrame("EditBox", nil, sf.content)
        eb:SetMultiLine(true)
        eb:SetFontObject(ChatFontNormal)
        eb:SetWidth(570)
        eb:SetAutoFocus(false)
        eb:SetPoint("TOPLEFT")
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        eb:SetScript("OnTextChanged", function(self) sf:SetContentHeight(self:GetHeight()) end)
        f.eb = eb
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
-- Udalosti
---------------------------------------------------------------------------
-- veľa zmien naraz (synchronizácia) -> jedno prekreslenie
local statePending = false
ns:On("GSR_STATE_CHANGED", function()
    if statePending then return end
    statePending = true
    C_Timer.After(0.05, function()
        statePending = false
        UI:Refresh()
    end)
end)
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
