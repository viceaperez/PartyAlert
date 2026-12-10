-- Minimap: draggable button on the minimap edge.
-- Left-click: settings window. Right-click: mute/unmute every party sound. Drag: move it.

local _, ns = ...

local Minimap_ = {}
ns.Minimap = Minimap_

local atan2 = math.atan2 or math.atan

local button = CreateFrame("Button", "PartyAlertMinimapButton", Minimap)
button:SetSize(31, 31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
button:RegisterForDrag("LeftButton")
button:SetHighlightTexture(136477) -- Interface\Minimap\UI-Minimap-ZoomButton-Highlight
button:Hide()
Minimap_.button = button

local icon
do
	local overlay = button:CreateTexture(nil, "OVERLAY")
	overlay:SetSize(53, 53)
	overlay:SetTexture(136430) -- Interface\Minimap\MiniMap-TrackingBorder
	overlay:SetPoint("TOPLEFT")
	local bg = button:CreateTexture(nil, "BACKGROUND")
	bg:SetSize(20, 20)
	bg:SetTexture(136467) -- Interface\Minimap\UI-Minimap-Background
	bg:SetPoint("TOPLEFT", 7, -5)
	icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(17, 17)
	icon:SetTexture(ns.ICON)
	icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
	icon:SetPoint("TOPLEFT", 7, -6)
	Minimap_.icon = icon
end

local function Position()
	local a = math.rad(ns.db.minimap.angle or ns.defaults.minimap.angle)
	local r = (Minimap:GetWidth() / 2) + 5
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function Apply()
	if not ns.db then return end
	Position()
	icon:SetDesaturated(ns.db.muted)
	button:SetShown(not ns.db.minimap.hide)
end
Minimap_.Apply = Apply

function Minimap_.ToggleMute()
	ns.db.muted = not ns.db.muted
	ns.Print(ns.db.muted and "party sounds muted." or "party sounds on.")
	ns.Changed()
end

-- While dragging, the angle goes straight to the saved settings; nothing else listens.
local function DragUpdate()
	local mx, my = Minimap:GetCenter()
	local px, py = GetCursorPosition()
	local s = Minimap:GetEffectiveScale()
	ns.db.minimap.angle = math.deg(atan2(py / s - my, px / s - mx)) % 360
	Position()
end

button:SetScript("OnDragStart", function(self)
	self:SetScript("OnUpdate", DragUpdate)
	ns.Tooltip.Hide()
end)
button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
button:SetScript("OnClick", function(_, mouse)
	if mouse == "RightButton" then
		Minimap_.ToggleMute()
		-- redraw the hint so its on/muted line follows the click
		if ns.Tooltip.frame:IsShown() and ns.Tooltip.frame:GetOwner() == button then
			button:GetScript("OnEnter")(button)
		end
	else
		ns.Options.Toggle()
	end
end)

ns.Tooltip.Attach(button, function(tip)
	tip:AddLine("PartyAlert")
	if ns.db.muted then
		tip:AddLine("Party sounds: muted", 1, 0.3, 0.3)
	else
		tip:AddLine("Party sounds: on", 0.3, 1, 0.3)
	end
	tip:AddLine("|cffeda55fLeft-click|r: settings   |cffeda55fRight-click|r: mute/unmute", 1, 1, 1)
	tip:AddLine("|cffeda55fDrag|r: move button", 1, 1, 1)
end, "ANCHOR_LEFT")

ns.OnInit(Apply)
ns.OnChange(Apply)

-- The minimap has its final size at login: place the button again then.
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", Apply)
