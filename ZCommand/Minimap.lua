-- ZCommand: minimap button, and the hidden secure button behind the key binding.
-- The minimap button must not be secure: a secure child would lock the Minimap in combat,
-- and Carbonite moves it.
local ADDON, Z = ...

function Z:PlaceMinimapButton()
	local a = math.rad(self.db.angle)
	self.mini:ClearAllPoints()
	self.mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
end

function Z:CreateMinimapButton()
	local b = CreateFrame("Button", "ZCommandMinimapButton", Minimap)
	self.mini = b
	b:SetWidth(31)
	b:SetHeight(31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:RegisterForClicks("LeftButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	local icon = b:CreateTexture(nil, "BACKGROUND")
	icon:SetTexture("Interface\\Icons\\INV_Misc_GroupNeedMore")
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	icon:SetWidth(20)
	icon:SetHeight(20)
	icon:SetPoint("TOPLEFT", 7, -5)
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetWidth(53)
	border:SetHeight(53)
	border:SetPoint("TOPLEFT")

	b:SetScript("OnClick", function()
		Z:Toggle()
	end)

	local function Drag(f)
		local mx, my = Minimap:GetCenter()
		local s = Minimap:GetEffectiveScale()
		local x, y = GetCursorPosition()
		Z.db.angle = math.deg(math.atan2(y / s - my, x / s - mx))
		Z:PlaceMinimapButton()
	end
	b:SetScript("OnDragStart", function(f)
		f:SetScript("OnUpdate", Drag)
	end)
	b:SetScript("OnDragStop", function(f)
		f:SetScript("OnUpdate", nil)
	end)
	b:SetScript("OnEnter", function(f)
		GameTooltip:SetOwner(f, "ANCHOR_LEFT")
		GameTooltip:AddLine("ZCommand")
		GameTooltip:AddLine("Click: open / close", 1, 1, 1)
		GameTooltip:AddLine("Drag: move this button", 1, 1, 1)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	self:PlaceMinimapButton()

	-- key binding: works in combat too
	local key = CreateFrame("Button", "ZCommandToggle", UIParent, "SecureHandlerClickTemplate")
	SecureHandlerSetFrameRef(key, "win", self.win)
	key:SetAttribute("_onclick", [[
		local win = self:GetFrameRef("win")
		if win:IsShown() then
			win:Hide()
		else
			win:Show()
		end
	]])
end
