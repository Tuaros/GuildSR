-- GuildSR - tlačidlo pri minimape (+ addon compartment v modernom klientovi)
local ADDON, ns = ...

local MM = {}
ns.Minimap = MM

-- Tvar minimapy: addony so štvorcovou minimapou (ElvUI, SexyMap, ...) definujú GetMinimapShape().
-- Každý štvrťkruh je buď zaoblený (true) alebo hranatý (false) - rovnako ako LibDBIcon.
local SHAPES = {
    ["ROUND"] = { true, true, true, true },
    ["SQUARE"] = { false, false, false, false },
    ["CORNER-TOPLEFT"] = { false, false, false, true },
    ["CORNER-TOPRIGHT"] = { false, false, true, false },
    ["CORNER-BOTTOMLEFT"] = { false, true, false, false },
    ["CORNER-BOTTOMRIGHT"] = { true, false, false, false },
    ["SIDE-LEFT"] = { false, true, false, true },
    ["SIDE-RIGHT"] = { true, false, true, false },
    ["SIDE-TOP"] = { false, false, true, true },
    ["SIDE-BOTTOM"] = { true, true, false, false },
    ["TRICORNER-TOPLEFT"] = { false, true, true, true },
    ["TRICORNER-TOPRIGHT"] = { true, false, true, true },
    ["TRICORNER-BOTTOMLEFT"] = { true, true, false, true },
    ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
}

local function UpdatePosition(btn)
    local angle = math.rad(GuildSRDB.ui.minimapAngle or 215)
    local x, y = math.cos(angle), math.sin(angle)
    local q = 1
    if x < 0 then q = q + 1 end
    if y > 0 then q = q + 2 end
    local shape = (GetMinimapShape and GetMinimapShape()) or "ROUND"
    local quad = SHAPES[shape] or SHAPES.ROUND
    local w = (Minimap:GetWidth() / 2) + 5
    local h = (Minimap:GetHeight() / 2) + 5
    if quad[q] then
        x, y = x * w, y * h
    else
        -- hranatý roh: posúvať po okraji štvorca
        local dw = math.sqrt(2 * w * w) - 10
        local dh = math.sqrt(2 * h * h) - 10
        x = math.max(-w, math.min(x * dw, w))
        y = math.max(-h, math.min(y * dh, h))
    end
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function OnDragUpdate(btn)
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    px, py = px / scale, py / scale
    GuildSRDB.ui.minimapAngle = math.deg(math.atan2(py - my, px - mx))
    UpdatePosition(btn)
end

function MM:Create()
    if self.button or not Minimap then return end
    local b = CreateFrame("Button", "GuildSRMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetTexture("Interface\\AddOns\\GuildSR\\Media\\GuildSR")
    icon:SetPoint("TOPLEFT", 7, -6)

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            ns.UI:Create()
            ns.UI.page = "raid"
            if not ns.UI.frame:IsShown() then ns.UI.frame:Show() end
            ns.UI:Refresh()
        else
            ns.UI:Toggle()
        end
    end)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", OnDragUpdate)
    end)
    b:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("GuildSR")
        GameTooltip:AddLine(ns.L("Left-click: open / close"), 1, 1, 1)
        GameTooltip:AddLine(ns.L("Right-click: Raid tab"), 1, 1, 1)
        GameTooltip:AddLine(ns.L("Drag: move around the minimap"), 0.7, 0.7, 0.7)
        GameTooltip:AddLine(ns.L("/gsr minimap: hide / show"), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)

    self.button = b
    UpdatePosition(b)
    b:SetShown(not GuildSRDB.ui.minimapHidden)
end

function MM:Toggle()
    GuildSRDB.ui.minimapHidden = not GuildSRDB.ui.minimapHidden
    self:Create()
    if self.button then self.button:SetShown(not GuildSRDB.ui.minimapHidden) end
    ns:Print(GuildSRDB.ui.minimapHidden and "Minimap button hidden (/gsr minimap to show)." or "Minimap button shown.", "important")
end

ns:On("GSR_READY", function()
    MM:Create()
    -- addony s vlastnou minimapou ju často menia až po načítaní
    C_Timer.After(3, function() if MM.button then UpdatePosition(MM.button) end end)
end)

-- Addon compartment (tlačidlo s addonmi pri minimape v modernom klientovi)
function GuildSR_OnAddonCompartmentClick()
    ns.UI:Toggle()
end
