-- GuildSR - tlačidlo pri minimape (+ addon compartment v modernom klientovi)
local ADDON, ns = ...

local MM = {}
ns.Minimap = MM

local function UpdatePosition(btn)
    local angle = math.rad(GuildSRDB.ui.minimapAngle or 215)
    local radius = (Minimap:GetWidth() / 2) + 6
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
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
    icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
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
        GameTooltip:AddLine("Left-click: open / close", 1, 1, 1)
        GameTooltip:AddLine("Right-click: Raid tab", 1, 1, 1)
        GameTooltip:AddLine("Drag: move around the minimap", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("/gsr minimap: hide / show", 0.7, 0.7, 0.7)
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

ns:On("GSR_READY", function() MM:Create() end)

-- Addon compartment (tlačidlo s addonmi pri minimape v modernom klientovi)
function GuildSR_OnAddonCompartmentClick()
    ns.UI:Toggle()
end
