-- GuildSR - základ rozhrania (v0.3): farby, témy, ploché moderné prvky, menu, dialógy
local ADDON, ns = ...

local UI = {}
ns.UI = UI
UI.sel = {}          -- rozpracovaný výber SR: [raidId:hráč] = { itemID, ... }
UI.page = "sr"
UI.buttons = {}
UI.treeOpen = {}

local W = {}
UI.W = W

---------------------------------------------------------------------------
-- Farby
---------------------------------------------------------------------------
local C = {
    bg      = { 0.078, 0.098, 0.133, 0.97 },
    rail    = { 0.059, 0.075, 0.102, 1 },
    panel   = { 0.090, 0.110, 0.145, 1 },
    panel2  = { 0.106, 0.129, 0.173, 1 },
    border  = { 0.173, 0.204, 0.263, 1 },
    border2 = { 0.231, 0.275, 0.345, 1 },
    text    = { 0.835, 0.859, 0.898, 1 },
    muted   = { 0.482, 0.518, 0.580, 1 },
    green   = { 0.290, 0.871, 0.502, 1 },
    greenBg = { 0.078, 0.212, 0.122, 1 },
    yellow  = { 0.980, 0.800, 0.082, 1 },
    red     = { 0.973, 0.443, 0.443, 1 },
    redBg   = { 0.227, 0.071, 0.071, 1 },
}
W.C = C
W.HEX = {
    text = "|cffd5dbe5", muted = "|cff7b8494", green = "|cff4ade80", yellow = "|cfffacc15",
    red = "|cfff87171", white = "|cffffffff", blue = "|cff93c5fd",
}

---------------------------------------------------------------------------
-- Témy = farba zvýraznenia (každý hráč si vyberie sám)
---------------------------------------------------------------------------
UI.THEME_ORDER = { "royal", "emerald", "crimson", "gold", "violet", "midnight" }
UI.THEMES = {
    royal    = { name = "Royal Blue", accent = { 0.145, 0.388, 0.922 }, light = { 0.576, 0.773, 0.992 } },
    emerald  = { name = "Emerald",    accent = { 0.086, 0.639, 0.290 }, light = { 0.525, 0.937, 0.675 } },
    crimson  = { name = "Crimson",    accent = { 0.863, 0.149, 0.149 }, light = { 0.988, 0.647, 0.647 } },
    gold     = { name = "Gold",       accent = { 0.792, 0.541, 0.016 }, light = { 0.992, 0.878, 0.278 } },
    violet   = { name = "Violet",     accent = { 0.486, 0.227, 0.929 }, light = { 0.769, 0.710, 0.992 } },
    midnight = { name = "Midnight",   accent = { 0.392, 0.455, 0.545 }, light = { 0.796, 0.835, 0.882 } },
}

function UI:Theme()
    local key = GuildSRDB and GuildSRDB.ui and GuildSRDB.ui.theme
    return self.THEMES[key or "royal"] or self.THEMES.royal
end

function UI:Accent() return self:Theme().accent end
function UI:AccentLight() return self:Theme().light end

function UI:AccentHex()
    local c = self:AccentLight()
    return string.format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255)
end

function UI:SetTheme(key)
    if not self.THEMES[key] then return end
    GuildSRDB.ui.theme = key
    self:ApplyTheme()
    ns:Print("Theme: " .. self.THEMES[key].name, "important")
end

function UI:ApplyTheme()
    for _, b in ipairs(self.buttons) do W.PaintBtn(b) end
    if self.RefreshSettings then self:RefreshSettings() end
    self:Refresh()
    if ns.Roll.current then self:RefreshRoll() end
end

function UI:ThemeMenu(anchor)
    local cur = GuildSRDB.ui.theme or "royal"
    local entries = {}
    for _, key in ipairs(self.THEME_ORDER) do
        table.insert(entries, { text = self.THEMES[key].name, checked = key == cur, fn = function() UI:SetTheme(key) end })
    end
    self:ShowMenu(anchor, entries)
end

---------------------------------------------------------------------------
-- Základné ploché prvky
---------------------------------------------------------------------------
function W.Fill(tex, c, a)
    tex:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
end

-- 1px okraj zo štyroch textúr
function W.Border(f, c, layer)
    if not f.edges then
        f.edges = {}
        local function edge()
            local t = f:CreateTexture(nil, layer or "BORDER")
            table.insert(f.edges, t)
            return t
        end
        local top, bottom, left, right = edge(), edge(), edge(), edge()
        top:SetPoint("TOPLEFT") top:SetPoint("TOPRIGHT") top:SetHeight(1)
        bottom:SetPoint("BOTTOMLEFT") bottom:SetPoint("BOTTOMRIGHT") bottom:SetHeight(1)
        left:SetPoint("TOPLEFT") left:SetPoint("BOTTOMLEFT") left:SetWidth(1)
        right:SetPoint("TOPRIGHT") right:SetPoint("BOTTOMRIGHT") right:SetWidth(1)
    end
    W.SetBorderColor(f, c or C.border)
end

function W.SetBorderColor(f, c, a)
    for _, t in ipairs(f.edges or {}) do W.Fill(t, c, a) end
end

-- Pozadie + okraj
function W.Skin(f, bg, border)
    if not f.bgTex then
        f.bgTex = f:CreateTexture(nil, "BACKGROUND")
        f.bgTex:SetAllPoints()
    end
    W.Fill(f.bgTex, bg or C.panel)
    if border ~= false then W.Border(f, border or C.border) end
end

function W.Panel(parent)
    local p = CreateFrame("Frame", nil, parent)
    W.Skin(p, C.panel, C.border)
    return p
end

function W.Line(parent, vertical)
    local t = parent:CreateTexture(nil, "BORDER")
    W.Fill(t, C.border)
    if vertical then t:SetWidth(1) else t:SetHeight(1) end
    return t
end

function W.Label(parent, text, font, color)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    fs:SetText(text or "")
    fs:SetJustifyH("LEFT")
    if color then fs:SetTextColor(color[1], color[2], color[3]) end
    return fs
end

-- Malý nadpis sekcie (napr. "ITEM DETAIL")
function W.Caption(parent, text)
    local fs = W.Label(parent, text, "GameFontNormalSmall", C.muted)
    return fs
end

---------------------------------------------------------------------------
-- Tlačidlá: style = "ghost" (predvolené), "primary", "success", "danger"
---------------------------------------------------------------------------
function W.PaintBtn(b)
    local acc = UI:Accent()
    local enabled = b:IsEnabled()
    local fs = b:GetFontString()
    local style = b.style or "ghost"
    if style == "primary" or (style == "ghost" and b.active) then
        if style == "primary" then
            W.Fill(b.bgTex, acc)
            W.SetBorderColor(b, acc)
        else
            b.bgTex:SetColorTexture(acc[1] * 0.45, acc[2] * 0.45, acc[3] * 0.45, 1)
            W.SetBorderColor(b, acc)
        end
        if fs then fs:SetTextColor(1, 1, 1) end
    elseif style == "success" then
        b.bgTex:SetColorTexture(0.086, 0.639, 0.290, 1)
        W.SetBorderColor(b, { 0.086, 0.639, 0.290, 1 })
        if fs then fs:SetTextColor(1, 1, 1) end
    elseif style == "danger" then
        W.Fill(b.bgTex, C.panel2)
        W.SetBorderColor(b, C.border2)
        if fs then fs:SetTextColor(C.red[1], C.red[2], C.red[3]) end
    else
        W.Fill(b.bgTex, C.panel2)
        W.SetBorderColor(b, C.border2)
        if fs then fs:SetTextColor(C.text[1], C.text[2], C.text[3]) end
    end
    b:SetAlpha(enabled and 1 or 0.4)
end

function W.Btn(parent, text, w, fn, style, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 120, h or 24)
    W.Skin(b, C.panel2, C.border2)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("CENTER")
    b:SetFontString(fs)
    b.style = style
    b:SetText(text or "")
    if fn then b:SetScript("OnClick", fn) end
    b:HookScript("OnEnable", W.PaintBtn)
    b:HookScript("OnDisable", W.PaintBtn)
    table.insert(UI.buttons, b)
    W.PaintBtn(b)
    return b
end

function W.SetActive(b, on)
    b.active = on and true or false
    W.PaintBtn(b)
end

function W.SetStyle(b, style)
    b.style = style
    W.PaintBtn(b)
end

-- Neklikateľná "pilulka" (stav, počet SR, bonus)
function W.Pill(parent, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w or 60, h or 18)
    W.Skin(f, C.panel2, C.border)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.text:SetPoint("CENTER")
    return f
end

-- kind: "green", "yellow", "red", "blue", "muted", "accent"
function W.SetPill(p, text, kind)
    p.text:SetText(text or "")
    local acc = UI:Accent()
    if kind == "green" then
        W.Fill(p.bgTex, C.greenBg) W.SetBorderColor(p, C.greenBg) p.text:SetTextColor(C.green[1], C.green[2], C.green[3])
    elseif kind == "yellow" then
        p.bgTex:SetColorTexture(0.227, 0.184, 0.039, 1) W.SetBorderColor(p, { 0.227, 0.184, 0.039, 1 }) p.text:SetTextColor(C.yellow[1], C.yellow[2], C.yellow[3])
    elseif kind == "red" then
        W.Fill(p.bgTex, C.redBg) W.SetBorderColor(p, C.redBg) p.text:SetTextColor(C.red[1], C.red[2], C.red[3])
    elseif kind == "blue" or kind == "accent" then
        p.bgTex:SetColorTexture(acc[1] * 0.3, acc[2] * 0.3, acc[3] * 0.3, 1) W.SetBorderColor(p, { acc[1] * 0.5, acc[2] * 0.5, acc[3] * 0.5, 1 })
        local l = UI:AccentLight() p.text:SetTextColor(l[1], l[2], l[3])
    else
        W.Fill(p.bgTex, C.panel2) W.SetBorderColor(p, C.border) p.text:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    end
    local w = p.text:GetStringWidth() + 18
    p:SetWidth(math.max(p.minW or 0, w))
end

-- Lišta postupu
function W.Bar(parent, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(h or 8)
    f.bgTex = f:CreateTexture(nil, "BACKGROUND")
    f.bgTex:SetAllPoints()
    W.Fill(f.bgTex, C.panel2)
    f.fill = f:CreateTexture(nil, "ARTWORK")
    f.fill:SetPoint("TOPLEFT") f.fill:SetPoint("BOTTOMLEFT")
    f.fill2 = f:CreateTexture(nil, "ARTWORK")
    f.fill2:SetPoint("TOPLEFT", f.fill, "TOPRIGHT") f.fill2:SetPoint("BOTTOMLEFT", f.fill, "BOTTOMRIGHT")
    f.fill2:Hide()
    return f
end

-- value 0..1, color = {r,g,b}; voliteľne druhý úsek (napr. SR bonus za rollom)
function W.SetBar(bar, value, color, value2, color2)
    local w = bar:GetWidth()
    if not w or w <= 0 then w = bar.wantWidth or 100 end
    value = math.max(0, math.min(1, value or 0))
    local c = color or UI:Accent()
    bar.fill:SetColorTexture(c[1], c[2], c[3], 1)
    bar.fill:SetWidth(math.max(0.01, w * value))
    bar.fill:SetShown(value > 0)
    if value2 and value2 > 0 then
        local c2 = color2 or C.green
        bar.fill2:SetColorTexture(c2[1], c2[2], c2[3], 1)
        bar.fill2:SetWidth(math.max(0.01, w * math.min(1 - value, value2)))
        bar.fill2:Show()
    else
        bar.fill2:Hide()
    end
end

-- Ploché vstupné pole so zástupným textom
-- Shift-klik na item vloží link do práve aktívneho políčka GuildSR (funguje so starým aj novým API)
UI.linkTargets = {}
function UI:RegisterLinkTarget(eb) table.insert(self.linkTargets, eb) end
local function InsertIntoFocused(link)
    if type(link) ~= "string" or not link:find("item:") then return false end
    for _, eb in ipairs(UI.linkTargets) do
        if eb:IsVisible() and eb:HasFocus() then
            eb:SetText(link)
            return true
        end
    end
    return false
end
UI.InsertIntoFocused = InsertIntoFocused
if ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", InsertIntoFocused) end

-- vloženie linku do chatu (shift-klik) - funkcia sa v rôznych klientoch volá inak
function ns.InsertLink(link)
    if ChatEdit_InsertLink then return ChatEdit_InsertLink(link) end
    if ChatFrameUtil and ChatFrameUtil.InsertLink then return ChatFrameUtil.InsertLink(link) end
end
if ChatFrameUtil and ChatFrameUtil.InsertLink then hooksecurefunc(ChatFrameUtil, "InsertLink", InsertIntoFocused) end
if HandleModifiedItemClick then
    hooksecurefunc("HandleModifiedItemClick", function(link)
        if IsShiftKeyDown() then InsertIntoFocused(link) end
    end)
end

-- Item z políčka: link, ItemID, alebo meno itemu z loot tabuľky inštancie
function UI:ItemFromText(text, inst)
    local id = ns.ItemIDFromLink(text)
    if id then return id end
    local q = strtrim(text or ""):lower()
    if q == "" or not inst then return nil end
    local exact, partial = nil, {}
    for _, e in ipairs(ns.Loot:GetItems(inst)) do
        local nm = (ns.Loot:ItemName(e.id) or ""):lower()
        if nm == q then exact = e.id break end
        if nm:find(q, 1, true) then table.insert(partial, e.id) end
    end
    if exact then return exact end
    if #partial == 1 then return partial[1] end
    if #partial > 1 then ns:Print("More items match \"" .. text .. "\" - be more specific or shift-click the item.", "important") end
    return nil
end

-- Tooltip pre ľubovoľný prvok (tlačidlo, pole); pre text bez myši sa vytvorí neviditeľná plocha
function W.Tip(frame, title, text)
    if not frame then return end
    if not frame.HookScript then
        local hit = CreateFrame("Frame", nil, frame:GetParent())
        hit:SetAllPoints(frame)
        hit:EnableMouse(true)
        frame = hit
    end
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.L(title))
        if text then GameTooltip:AddLine(ns.L(text), 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return frame
end

function W.EditBox(parent, w, placeholder)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetSize(w or 60, 24)
    W.Skin(e, { 0.071, 0.086, 0.114, 1 }, C.border2)
    e:SetFontObject(ChatFontNormal)
    e:SetTextInsets(8, 8, 0, 0)
    e:SetAutoFocus(false)
    e:SetScript("OnEscapePressed", e.ClearFocus)
    e:SetScript("OnEnterPressed", e.ClearFocus)
    if placeholder then
        e.ph = e:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        e.ph:SetPoint("LEFT", 8, 0)
        e.ph:SetText(placeholder)
        local function upd() e.ph:SetShown((e:GetText() or "") == "" and not e:HasFocus()) end
        e:HookScript("OnTextChanged", upd)
        e:HookScript("OnEditFocusGained", upd)
        e:HookScript("OnEditFocusLost", upd)
    end
    e:HookScript("OnEditFocusGained", function() W.SetBorderColor(e, UI:Accent()) end)
    e:HookScript("OnEditFocusLost", function() W.SetBorderColor(e, C.border2) end)
    return e
end

-- Ikona itemu s rámčekom podľa kvality
function W.ItemIcon(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    W.Skin(f, C.panel2, C.border2)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetPoint("TOPLEFT", 1, -1)
    f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    return f
end

function W.SetItemIcon(f, itemID)
    f.tex:SetTexture(ns.ItemIcon(itemID))
    local _, _, q = ns.ItemInfo(itemID)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then W.SetBorderColor(f, { c.r, c.g, c.b, 1 }) else W.SetBorderColor(f, C.border2) end
end

-- Ikona triedy (alebo farebný štvorček)
local CLASS_TEX = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
function W.ClassIcon(parent, size)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    return t
end

function W.ClassOf(name)
    local r = ns.roster[name]
    if r and r.class then return r.class end
    local unit = ns.LootMaster and ns.LootMaster:UnitOf(name)
    if unit then
        local _, cls = UnitClass(unit)
        if cls and not ns.IsSecret(cls) then return cls end
    end
    return nil
end

function W.SetClassIcon(t, name)
    local cls = W.ClassOf(name)
    local coords = cls and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[cls]
    if coords then
        t:SetTexture(CLASS_TEX)
        t:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        t:SetVertexColor(1, 1, 1)
    else
        t:SetColorTexture(0.3, 0.33, 0.4, 1)
        t:SetTexCoord(0, 1, 0, 1)
    end
end

function W.ClassColor(name)
    local cls = W.ClassOf(name)
    local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if c then return { c.r, c.g, c.b } end
    return { C.text[1], C.text[2], C.text[3] }
end

function W.ClassName(name)
    local cls = W.ClassOf(name)
    if not cls then return "" end
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls]) or cls
end

-- Popis slotu itemu: "Two-Hand, Polearms"
function W.ItemSlotText(itemID)
    local _, _, subType, equipLoc, _, classID = ns.ItemInstant(itemID)
    local slot = equipLoc and equipLoc ~= "" and _G[equipLoc] or nil
    if slot and subType and subType ~= "" and classID ~= 15 then
        return slot .. ", " .. subType
    end
    return slot or subType or ""
end

---------------------------------------------------------------------------
-- Posuvný obsah s tenkým posuvníkom
---------------------------------------------------------------------------
function W.Scroll(parent)
    local sf = CreateFrame("ScrollFrame", nil, parent)
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(10, 10)
    sf:SetScrollChild(content)
    sf:EnableMouseWheel(true)

    local track = CreateFrame("Frame", nil, sf)
    track:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 0, 0)
    track:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 0, 0)
    track:SetWidth(4)
    local thumb = CreateFrame("Button", nil, track)
    thumb:SetWidth(4)
    thumb.tex = thumb:CreateTexture(nil, "ARTWORK")
    thumb.tex:SetAllPoints()
    W.Fill(thumb.tex, C.border2)
    sf.thumb, sf.track, sf.content = thumb, track, content

    local function maxScroll() return math.max(0, content:GetHeight() - sf:GetHeight()) end
    function sf:UpdateThumb()
        local m = maxScroll()
        local h = sf:GetHeight()
        if m <= 0 or h <= 0 then thumb:Hide() return end
        thumb:Show()
        local th = math.max(20, h * h / content:GetHeight())
        thumb:SetHeight(th)
        local pos = (sf:GetVerticalScroll() / m) * (h - th)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", track, "TOP", 0, -pos)
    end
    function sf:ScrollTo(v)
        sf:SetVerticalScroll(math.max(0, math.min(maxScroll(), v)))
        sf:UpdateThumb()
    end
    sf:SetScript("OnMouseWheel", function(self, delta) self:ScrollTo(self:GetVerticalScroll() - delta * 48) end)
    sf:SetScript("OnSizeChanged", function(self, w)
        content:SetWidth(w - 8)
        self:ScrollTo(self:GetVerticalScroll())
    end)
    thumb:SetScript("OnMouseDown", function()
        local _, cy = GetCursorPosition()
        local start = sf:GetVerticalScroll()
        local scale = thumb:GetEffectiveScale()
        thumb:SetScript("OnUpdate", function()
            local _, y = GetCursorPosition()
            local h = sf:GetHeight()
            local th = thumb:GetHeight()
            if h - th <= 0 then return end
            local dy = (cy - y) / scale
            sf:ScrollTo(start + dy * maxScroll() / (h - th))
        end)
    end)
    thumb:SetScript("OnMouseUp", function() thumb:SetScript("OnUpdate", nil) end)
    function sf:SetContentHeight(hh)
        local w = sf:GetWidth()
        if w and w > 20 then content:SetWidth(w - 8) end
        content:SetHeight(math.max(1, hh))
        self:ScrollTo(self:GetVerticalScroll())
    end
    return sf
end

---------------------------------------------------------------------------
-- Jednoduchý zoznam s riadkami (loot, log, história)
---------------------------------------------------------------------------
local function CreateRow(list, i)
    local rh = list.rowH
    local row = CreateFrame("Button", nil, list.content)
    row:SetHeight(rh - 2)
    row:SetPoint("TOPLEFT", list.content, "TOPLEFT", 0, -(i - 1) * rh)
    row:SetPoint("TOPRIGHT", list.content, "TOPRIGHT", 0, -(i - 1) * rh)
    row:SetHeight(rh - 2)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.05)

    row.icon = W.ItemIcon(row, rh - 8)
    row.icon:SetPoint("LEFT", row, "LEFT", 6, 0)

    row.cols = {}
    local x = list.startX or (rh + 6)
    for c, col in ipairs(list.columns) do
        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("LEFT", row, "LEFT", x, 0)
        fs:SetWidth(col.w)
        fs:SetJustifyH(col.align or "LEFT")
        fs:SetWordWrap(false)
        row.cols[c] = fs
        x = x + col.w + 6
    end
    row.btn = W.Btn(row, "", 90, nil, nil, rh - 10)
    row.btn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    row.btn2 = W.Btn(row, "", 90, nil, nil, rh - 10)
    row.btn2:SetPoint("RIGHT", row.btn, "LEFT", -6, 0)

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
    row.defaultClick = function(self)
        if self.itemID and IsModifiedClick("CHATLINK") then
            local _, link = ns.ItemInfo(self.itemID)
            if link then ns.InsertLink(link) end
        end
    end
    row:SetScript("OnClick", row.defaultClick)
    return row
end

local function SetRowBtn(b, spec)
    if not spec then b:Hide() return end
    b.tipTitle, b.tipText = spec.tipTitle or spec.text, spec.tip
    if not b.tipHooked then
        b.tipHooked = true
        b:HookScript("OnEnter", function(self)
            if not self.tipText then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.tipTitle or "")
            GameTooltip:AddLine(ns.L(self.tipText), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    b:SetText(spec.text)
    b:SetWidth(spec.w or 90)
    b.style = spec.style
    b:SetEnabled(spec.enabled ~= false)
    W.PaintBtn(b)
    b:SetScript("OnClick", spec.fn)
    b:Show()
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
        if d.itemID and not d.noIcon then
            W.SetItemIcon(row.icon, d.itemID)
            row.icon:Show()
        else
            row.icon:Hide()
        end
        for c, fs in ipairs(row.cols) do
            fs:SetText(d.cols and d.cols[c] or "")
            fs:SetWidth((c == 1 and d.wide) and 900 or list.columns[c].w)
        end
        if d.header then
            local a = UI:Accent()
            row.bg:SetColorTexture(a[1] * 0.25, a[2] * 0.25, a[3] * 0.25, 0.9)
        elseif i % 2 == 0 then
            row.bg:SetColorTexture(1, 1, 1, 0.025)
        else
            row.bg:SetColorTexture(0, 0, 0, 0)
        end
        SetRowBtn(row.btn, d.btn)
        SetRowBtn(row.btn2, d.btn2)
        -- klik na celý riadok (voliteľné)
        if d.onClick then
            row:SetScript("OnClick", function(self) d.onClick(self) end)
        else
            row:SetScript("OnClick", row.defaultClick)
        end
        row:Show()
    end
    for i = #data + 1, #list.rows do list.rows[i]:Hide() end
    list.sf:SetContentHeight(#data * list.rowH)
end

function W.CreateList(parent, columns, startX, rowH)
    local sf = W.Scroll(parent)
    return { sf = sf, content = sf.content, rows = {}, columns = columns, startX = startX,
        rowH = rowH or 26, SetData = ListSetData }
end

---------------------------------------------------------------------------
-- Okno addonu: tmavé pozadie, okraj, nadpis, zatváracie tlačidlo, presúvanie
---------------------------------------------------------------------------
function W.MakeTopLevel(f)
    f:SetToplevel(true)
    f:HookScript("OnShow", function(self) self:Raise() end)
    f:HookScript("OnMouseDown", function(self) self:Raise() end)
end

function W.Window(name, w, h, title, parent)
    local f = CreateFrame("Frame", name, parent or UIParent)
    f:SetSize(w, h)
    W.Skin(f, C.bg, C.border)
    W.MakeTopLevel(f)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    if not parent then
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
    end
    if title then
        f.title = W.Label(f, title, "GameFontNormalSmall", C.muted)
        f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -12)
    end
    f.close = CreateFrame("Button", nil, f)
    f.close:SetSize(24, 24)
    f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
    f.close.text = f.close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.close.text:SetPoint("CENTER")
    f.close.text:SetText("x")
    f.close.text:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
    local hl = f.close:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    f.close:SetScript("OnClick", function() f:Hide() end)
    if name then tinsert(UISpecialFrames, name) end
    return f
end

---------------------------------------------------------------------------
-- Potvrdzovacie a vstupné dialógy
---------------------------------------------------------------------------
StaticPopupDialogs["GUILDSR_CONFIRM"] = {
    text = "%s",
    button1 = YES, button2 = NO,
    -- fn až po zatvorení okna: ďalší dialóg otvorený z fn by hra hneď zavrela spolu s týmto
    OnAccept = function(self, data) if data and data.fn then C_Timer.After(0, data.fn) end end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

StaticPopupDialogs["GUILDSR_INPUT"] = {
    text = "%s",
    button1 = OKAY, button2 = CANCEL,
    hasEditBox = true,
    OnShow = function(self, data)
        local eb = self.GetEditBox and self:GetEditBox() or self.editBox
        if eb and data then
            if eb.SetPassword then eb:SetPassword(data.secret and true or false) end
            eb:SetText(data.default or "") eb:HighlightText()
        end
    end,
    OnHide = function(self)
        -- skrytie textu (heslo) vypnúť, aby neostalo v ďalšom okne, ktoré hra použije
        local eb = self.GetEditBox and self:GetEditBox() or self.editBox
        if eb and eb.SetPassword then eb:SetPassword(false) end
    end,
    OnAccept = function(self, data)
        local eb = self.GetEditBox and self:GetEditBox() or self.editBox
        if data and data.fn and eb then
            local txt = eb:GetText()
            C_Timer.After(0, function() data.fn(txt) end)
        end
    end,
    EditBoxOnEnterPressed = function(self)
        local parent = self:GetParent()
        local data = parent.data
        local txt = self:GetText()
        parent:Hide()
        if data and data.fn then C_Timer.After(0, function() data.fn(txt) end) end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

function W.Confirm(text, fn)
    StaticPopup_Show("GUILDSR_CONFIRM", text, nil, { fn = fn })
end

function W.Ask(text, default, fn, secret)
    StaticPopup_Show("GUILDSR_INPUT", text, nil, { default = default, fn = fn, secret = secret })
end

---------------------------------------------------------------------------
-- Rozbaľovacie menu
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
        W.Skin(m, { 0.071, 0.086, 0.114, 0.98 }, C.border2)
        m:SetScript("OnHide", function() catcher:Hide() end)
        m.catcher = catcher
        m.buttons = {}
        tinsert(UISpecialFrames, "GuildSRMenu")
        self.menu = m
    end
    m:SetScale(self:Scale())
    local width = math.max(anchor:GetWidth(), 140)
    -- dlhé menu (napr. všetky inštancie) v stĺpcoch po najviac 22 riadkov
    local perCol = #entries > 24 and math.ceil(#entries / math.ceil(#entries / 22)) or #entries
    for i, e in ipairs(entries) do
        local b = m.buttons[i]
        if not b then
            b = CreateFrame("Button", nil, m)
            b:SetHeight(22)
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.07)
            b.mark = b:CreateTexture(nil, "ARTWORK")
            b.mark:SetSize(3, 14)
            b.mark:SetPoint("LEFT", 4, 0)
            b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            b.text:SetPoint("LEFT", b, "LEFT", 14, 0)
            b.text:SetJustifyH("LEFT")
            m.buttons[i] = b
        end
        b:ClearAllPoints()
        if ns.SetFitText then ns.SetFitText(b.text, e.text) else b.text:SetText(e.text) end
        local a = UI:Accent()
        b.mark:SetColorTexture(a[1], a[2], a[3], 1)
        b.mark:SetShown(e.checked and true or false)
        b:SetScript("OnClick", function()
            UI:HideMenu()
            if e.fn then e.fn() end
        end)
        width = math.max(width, b.text:GetStringWidth() + 32)
        b:Show()
    end
    for i = #entries + 1, #m.buttons do m.buttons[i]:Hide() end
    local cols = math.max(1, math.ceil(#entries / math.max(1, perCol)))
    for i = 1, #entries do
        local b = m.buttons[i]
        local col, row = math.floor((i - 1) / perCol), (i - 1) % perCol
        b:SetPoint("TOPLEFT", m, "TOPLEFT", 1 + col * width, -4 - row * 22)
        b:SetWidth(width - 2)
    end
    m:SetSize(width * cols, math.min(#entries, perCol) * 22 + 8)
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    m.catcher:Show()
    m:Show()
end

function UI:HideMenu()
    if self.menu then self.menu:Hide() end
end

function UI:DungeonSortMenu(anchor)
    local entries = { { text = W.HEX.muted .. "Order of dungeons|r" } }
    for _, s in ipairs(ns.Loot.SORTS) do
        table.insert(entries, { text = s[2], checked = ns.Loot:DungeonSort() == s[1], fn = function()
            GuildSRDB.ui.dungeonSort = s[1]
            UI:Refresh()
            if UI.RefreshSettings then UI:RefreshSettings() end
        end })
    end
    self:ShowMenu(anchor, entries)
end

function UI:InstanceMenu(anchor, current, onPick, filter)
    local entries = {}
    local header
    for _, key in ipairs(ns.Loot:SortedInstances()) do
        local d = ns.LootData[key]
        local kind = (d.size or 0) >= 10 and "Raids" or "Dungeons"
        if (not filter or filter == kind) and kind ~= header then
            header = kind
            table.insert(entries, { text = W.HEX.muted .. kind:upper() .. "|r" })
        end
        if not filter or filter == kind then table.insert(entries, {
            text = (function()
                local lo, hi = ns.Loot:Levels(key)
                if (d.size or 0) < 10 and lo then return string.format("%s  %s%d-%d|r", d.name, W.HEX.muted, lo, hi) end
                return string.format("%s  %s(%d)|r", d.name, W.HEX.muted, d.size or 0)
            end)(),
            checked = key == current,
            fn = function() onPick(key) end,
        }) end
    end
    self:ShowMenu(anchor, entries)
end

---------------------------------------------------------------------------
-- Výber raidu a dátumy raidov
---------------------------------------------------------------------------
function ns.RaidDate(r)
    return r and (r.date or r.created) or 0
end

function UI:EnsureSelectedRaid()
    local id = self.selectedRaid or (GuildSRDB.ui and GuildSRDB.ui.selectedRaid)
    if id and ns:GetRaid(id) then self.selectedRaid = id return end
    local open = ns:OpenRaids()
    local pick = open[#open] or ns:AllRaids()[1]
    self.selectedRaid = pick and pick.id or nil
    GuildSRDB.ui.selectedRaid = self.selectedRaid
end

function UI:SelectRaid(id)
    self.selectedRaid = id
    GuildSRDB.ui.selectedRaid = id
    local r = ns:GetRaid(id)
    if r then
        if self.srInst ~= r.instance then self.srBoss = nil self.srItem = nil end
        self.srInst = r.instance
        self.treeOpen[r.instance] = true
    end
    self:Refresh()
end

-- Pri viacerých otvorených raidoch vyber ten, ktorý patrí k inštancii, kde práve som
function UI:RaidForLoot()
    self:EnsureSelectedRaid()
    local sel = ns:GetRaid(self.selectedRaid)
    if sel and sel.pug then sel = nil end
    local here = ns.Loot:CurrentInstance()
    if here and not (sel and sel.status ~= "closed" and ns.Loot:SameZone(sel.instance, here)) then
        local open = ns:OpenRaids()
        for i = #open, 1, -1 do
            if ns.Loot:SameZone(open[i].instance, here) then
                self.selectedRaid = open[i].id
                GuildSRDB.ui.selectedRaid = open[i].id
                ns:Print("Using raid: " .. ns:RaidLabel(open[i]))
                self:Refresh()
                return open[i]
            end
        end
    end
    if not sel or sel.status == "closed" then
        local open = ns:OpenRaids()
        local pick = open[#open]
        if pick then
            self.selectedRaid = pick.id
            GuildSRDB.ui.selectedRaid = pick.id
            ns:Print("Using raid: " .. ns:RaidLabel(pick))
            self:Refresh()
            return pick
        end
    end
    return sel
end

-- Raidy zoradené podľa dátumu (najnovšie hore), voliteľne iba jednej inštancie
function UI:RaidsByDate(inst)
    local out = {}
    for _, r in ipairs(ns:AllRaids()) do
        if not inst or r.instance == inst then table.insert(out, r) end
    end
    table.sort(out, function(a, b) return ns.RaidDate(a) > ns.RaidDate(b) end)
    -- PUG session (moja alebo vedúceho skupiny) - vždy navrchu
    local pug = ns.Pug:RemoteRaid()
    if pug and inst and pug.instance == inst then table.insert(out, 1, pug) end
    return out
end

function UI:RaidMenu(anchor)
    local entries = {}
    local list = {}
    for _, r in ipairs(self:RaidsByDate()) do if r.status ~= "closed" then table.insert(list, r) end end
    local nClosed = 0
    for _, r in ipairs(self:RaidsByDate()) do
        if r.status == "closed" then
            nClosed = nClosed + 1
            if GuildSRDB.ui.showClosed or r.id == self.selectedRaid then table.insert(list, r) end
        end
    end
    for i, r in ipairs(list) do
        if i > 25 then break end
        local id = r.id
        table.insert(entries, { text = ns:RaidLabel(r), checked = id == self.selectedRaid, fn = function() UI:SelectRaid(id) end })
    end
    if #entries == 0 then table.insert(entries, { text = W.HEX.muted .. "No open raids|r" }) end
    if nClosed > 0 then
        table.insert(entries, { text = W.HEX.muted .. (GuildSRDB.ui.showClosed and "Hide closed raids" or ("Show closed raids (" .. nClosed .. ")")) .. "|r",
            fn = function() GuildSRDB.ui.showClosed = not GuildSRDB.ui.showClosed UI:Refresh() end })
    end
    self:ShowMenu(anchor, entries)
end

-- "24.12." + "20:00" -> čas; rok sa doplní (ak by bol dátum hlboko v minulosti, berie sa budúci rok)
function UI:ParseRaidDate(dayText, timeText)
    local d, m = (dayText or ""):match("^%s*(%d%d?)%.(%d%d?)%.?%s*$")
    local h, mi = (timeText or ""):match("^%s*(%d%d?):(%d%d)%s*$")
    d, m, h, mi = tonumber(d), tonumber(m), tonumber(h), tonumber(mi)
    if not d or not m or not h or not mi or m < 1 or m > 12 or d < 1 or d > 31 or h > 23 or mi > 59 then return nil end
    local now = ns.Now()
    local year = tonumber(date("%Y", now))
    local t = time({ year = year, month = m, day = d, hour = h, min = mi, sec = 0 })
    if t < now - 30 * 86400 then
        t = time({ year = year + 1, month = m, day = d, hour = h, min = mi, sec = 0 })
    end
    return t
end

-- Rozdiel času servera (realm) oproti času tohto počítača v minútach (napr. UK hráč na serveri v CET: +60)
function ns.ServerOffset()
    if not GetGameTime then return nil end
    local ok, h, m = pcall(GetGameTime)
    if not ok or (ns.IsSecret and (ns.IsSecret(h) or ns.IsSecret(m))) or type(h) ~= "number" or type(m) ~= "number" then return nil end
    local t = date("*t")
    local diff = (h * 60 + m) - (t.hour * 60 + t.min)
    if diff > 720 then diff = diff - 1440 elseif diff < -720 then diff = diff + 1440 end
    return math.floor(diff / 15 + 0.5) * 15
end

-- čas raidu v čase servera (text), ak sa líši od času počítača
function ns.ServerTimeText(when)
    local off = ns.ServerOffset()
    if not off or off == 0 then return nil end
    return date("%H:%M", when + off * 60)
end

-- Termín z políčok Date / Time: prázdny dátum = dnes, prázdny čas = aktuálny čas
function UI:RaidDateFromInput(day, tm)
    local now = ns.Now()
    if day == "" then day = date("%d.%m.", now) end
    if tm == "" then tm = date("%H:%M", now) end
    return self:ParseRaidDate(day, tm)
end

-- Predvolený termín: dnes o 20:00 (ak je už po, tak teraz)
function UI:DefaultRaidDate()
    local now = ns.Now()
    local t = date("*t", now)
    local at = time({ year = t.year, month = t.month, day = t.day, hour = 20, min = 0, sec = 0 })
    if at < now then at = now end
    return at
end

function UI:CreateRaid(inst, count, when, plusOne)
    inst = inst or ns.Loot:CurrentInstance() or ns.Loot:Instances()[1]
    count = count or ns:S().config.srPerRaid
    when = when or self:DefaultRaidDate()
    local now = ns.Now()
    local id = inst .. "-" .. date("%Y%m%d-%H%M", when) .. "-" .. ns.PlayerName()
    if ns:DoOp({ op = "create", id = id, inst = inst, srCount = count, created = now, date = when, plusOne = plusOne }) then
        ns:Print("Raid planned: " .. ns.Loot:InstanceName(inst) .. " " .. date("%a %d.%m. %H:%M", when) .. ". Players can now submit their SRs.", "important")
        self:SelectRaid(id)
    end
end

---------------------------------------------------------------------------
-- Veľkosť okien
---------------------------------------------------------------------------
function UI:Scale()
    return tonumber(GuildSRDB and GuildSRDB.ui and GuildSRDB.ui.scale) or 1
end

function UI:ApplyScale()
    local sc = self:Scale()
    for _, f in ipairs({ self.frame, self.rollFrame, self.lootPanel, self.settingsFrame, self.exportFrame,
        ns.RaidCheck and ns.RaidCheck.frame, ns.Cooldowns and ns.Cooldowns.frame, ns.HowTo and ns.HowTo.frame, ns.BuffAssign and ns.BuffAssign.frame }) do
        if f then f:SetScale(sc) end
    end
    -- raid control panel a break bar: panel má zabezpečené tlačidlá, v boji počkať
    local RC = ns.RaidCheck
    if RC and (RC.bar or RC.breakBar) then
        if InCombatLockdown() then RC.scalePending = true
        else
            if RC.bar then RC.bar:SetScale(sc) RC:PlaceBar() end
            if RC.breakBar then RC.breakBar:SetScale(sc) end
        end
    end
end

function UI:ChangeScale(delta)
    local sc = math.floor((self:Scale() + delta) * 100 + 0.5) / 100
    sc = math.max(0.6, math.min(1.5, sc))
    GuildSRDB.ui.scale = sc
    self:ApplyScale()
    if self.RefreshSettings then self:RefreshSettings() end
end

-- Okno vedľa hlavného okna: vpravo, ak sa zmestí, inak vľavo, inak v strede obrazovky.
-- vertical = "TOP" (zarovnať hore) alebo "BOTTOM"
---------------------------------------------------------------------------
-- Polohy HUD prvkov (raid control, break bar, raid cooldowns) podľa layoutu Edit Mode.
-- Každý layout má svoje polohy; prvé otvorenie layoutu prevezme doterajšiu polohu.
---------------------------------------------------------------------------
local POS_KEYS = { "leaderBarSide", "leaderBarX", "leaderBarY", "leaderBarAlong", "breakBarPos", "cdPos" }

function UI:LayoutKey()
    -- kým Edit Mode nenačítal layouty (prihlásenie), kľúč nevieme -> nil
    local ok, info = pcall(function()
        local m = EditModeManagerFrame
        if type(m) == "table" and m.layoutInfo and m.GetActiveLayoutInfo then return m:GetActiveLayoutInfo() end
    end)
    if ok and type(info) == "table" and type(info.layoutName) == "string" then
        return tostring(info.layoutType or "") .. ":" .. info.layoutName
    end
    if type(EditModeManagerFrame) == "table" then return nil end
    ok, info = pcall(function() return C_EditMode and C_EditMode.GetLayouts and C_EditMode.GetLayouts() end)
    if ok and type(info) == "table" and info.activeLayout then
        local PRESET = { "Modern", "Classic" }
        if PRESET[info.activeLayout] then return "0:" .. PRESET[info.activeLayout] end
        local l = type(info.layouts) == "table" and info.layouts[info.activeLayout - #PRESET]
        if l and type(l.layoutName) == "string" then return tostring(l.layoutType or 1) .. ":" .. l.layoutName end
        return nil
    end
    return "default"
end

-- tabuľka polôh aktuálneho layoutu
function UI:LayoutPos()
    local ui = GuildSRDB.ui
    ui.layoutPos = type(ui.layoutPos) == "table" and ui.layoutPos or {}
    local key = self:LayoutKey()
    if not key then
        -- layout ešte nie je známy: posledný použitý (nič nové neukladať)
        local last = ui.layoutPos[ui.lastLayout or ""]
        if type(last) == "table" then return last end
        self.tmpPos = self.tmpPos or {}
        for _, k in ipairs(POS_KEYS) do if self.tmpPos[k] == nil then self.tmpPos[k] = ui[k] end end
        return self.tmpPos
    end
    local t = ui.layoutPos[key]
    if type(t) ~= "table" then
        t = {}
        -- nový layout: prevezme polohu z naposledy použitého layoutu (alebo starú spoločnú)
        local from = ui.layoutPos[ui.lastLayout or ""] or ui
        for _, k in ipairs(POS_KEYS) do
            local v = from[k]
            if type(v) == "table" then local c = {} for n, x in pairs(v) do c[n] = x end v = c end
            t[k] = v
        end
        ui.layoutPos[key] = t
    end
    ui.lastLayout = key
    return t
end

function UI:DockBeside(f, vertical)
    local main = self.frame
    f:ClearAllPoints()
    if not (main and main:IsShown() and main:GetRight() and main:GetLeft()) then
        f:SetPoint("CENTER", UIParent, "CENTER")
        return
    end
    local ms, fs, us = main:GetEffectiveScale(), f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local screenW = UIParent:GetRight() * us
    local fw = f:GetWidth() * fs
    local v = vertical == "BOTTOM" and "BOTTOM" or "TOP"
    if main:GetRight() * ms + 4 + fw <= screenW then
        f:SetPoint(v .. "LEFT", main, v .. "RIGHT", 4, 0)
    elseif main:GetLeft() * ms - 4 - fw >= 0 then
        f:SetPoint(v .. "RIGHT", main, v .. "LEFT", -4, 0)
    else
        f:SetPoint("CENTER", UIParent, "CENTER")
    end
end

-- zmena layoutu v Edit Mode: všetko na polohy nového layoutu
do
    local lf = CreateFrame("Frame")
    pcall(lf.RegisterEvent, lf, "EDIT_MODE_LAYOUTS_UPDATED")
    lf:SetScript("OnEvent", function()
        C_Timer.After(0.2, function()
            if not GuildSRDB or not GuildSRDB.ui then return end
            if ns.RaidCheck then
                if ns.RaidCheck.bar then pcall(ns.RaidCheck.PlaceBar, ns.RaidCheck) end
                if ns.RaidCheck.PlaceBreakBar then pcall(ns.RaidCheck.PlaceBreakBar, ns.RaidCheck) end
            end
            if ns.Cooldowns and ns.Cooldowns.Place then pcall(ns.Cooldowns.Place, ns.Cooldowns) end
        end)
    end)
end

-- menu nesmie v boji zachytávať kliknutia
ns:On("PLAYER_REGEN_DISABLED", function() if UI.menu and UI.menu:IsShown() then UI:HideMenu() end end)
