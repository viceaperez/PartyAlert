-- Options: the settings window (one row per party change: on/off + sound),
-- and an entry under Options > AddOns that opens it.

local _, ns = ...

local Options = {}
ns.Options = Options

local ROW = 30
local win = CreateFrame("Frame", "PartyPingSettings", UIParent, "BasicFrameTemplateWithInset")
win:SetSize(430, 92 + ROW * #ns.EVENTS)
win:SetPoint("CENTER")
win:SetFrameStrata("DIALOG")
win:SetClampedToScreen(true)
win:SetMovable(true)
win:EnableMouse(true)
win:RegisterForDrag("LeftButton")
win:SetScript("OnDragStart", win.StartMoving)
win:SetScript("OnDragStop", win.StopMovingOrSizing)
win:Hide()
tinsert(UISpecialFrames, "PartyPingSettings") -- close with Escape
Options.window = win

do
	local title = win.TitleText or win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	if not win.TitleText then title:SetPoint("TOP", 0, -5) end
	title:SetText("PartyPing")
end

local refreshers = {}

local function Refresh()
	if not ns.db then return end
	for i = 1, #refreshers do refreshers[i]() end
end

local function Check(y, label, get, set)
	local cb = CreateFrame("CheckButton", nil, win, "UICheckButtonTemplate")
	cb:SetPoint("TOPLEFT", 12, y)
	local text = cb.Text or cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	if not cb.Text then text:SetPoint("LEFT", cb, "RIGHT", 2, 0) end
	text:SetText(label)
	cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
	refreshers[#refreshers + 1] = function() cb:SetChecked(get()) end
	return cb
end

-- Button showing an event's sound: left-click next, right-click previous; plays the new sound.
local function SoundButton(y, ev)
	local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
	b:SetSize(130, 22)
	b:SetPoint("TOPRIGHT", -14, y - 3)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(_, button)
		ns.db.sound[ev] = ns.Sounds.Cycle(ns.db.sound[ev], button == "RightButton" and -1 or 1)
		ns.Sounds.Play(ns.db.sound[ev])
		Refresh()
	end)
	refreshers[#refreshers + 1] = function() b:SetText(ns.Sounds.Label(ns.db.sound[ev])) end
	return b
end
Options.SoundButton = SoundButton

local function Build()
	local y = -30
	local hint = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	hint:SetPoint("TOPLEFT", 16, y)
	hint:SetText("Sound buttons: left-click next, right-click previous.")
	y = y - 18
	Options.rows = {}
	for _, ev in ipairs(ns.EVENTS) do
		Options.rows[ev] = {
			check = Check(y, ns.LABELS[ev], function() return ns.db.on[ev] end, function(v) ns.db.on[ev] = v end),
			sound = SoundButton(y, ev),
		}
		y = y - ROW
	end
	y = y - 6
	Options.master = Check(y, "Play even with sound effects off (Master channel)",
		function() return ns.db.master end, function(v) ns.db.master = v end)
end

local function RegisterBlizzardOptions()
	if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
	local panel = CreateFrame("Frame")
	local t = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	t:SetPoint("TOPLEFT", 16, -16)
	t:SetText("PartyPing")
	local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	b:SetSize(180, 24)
	b:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -12)
	b:SetText("Open settings window")
	b:SetScript("OnClick", function()
		if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
		win:Show()
	end)
	Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "PartyPing"))
end

win:SetScript("OnShow", Refresh)

function Options.Toggle()
	win:SetShown(not win:IsShown())
end

ns.OnInit(function()
	Build()
	RegisterBlizzardOptions()
end)
