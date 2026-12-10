-- Options: the settings window and an entry under Options > AddOns that opens it.
--   one row per party change: on/off, sound drop-down (ns.Picker), speaker button to hear it
--   general: mute all, loot raid warning, Master channel, minimap button, debug messages
--   buttons: Test all, Reset to defaults

local _, ns = ...

local Options = {}
ns.Options = Options

local ROW = 30
local SPEAKER = "Interface\\Common\\VoiceChat-Speaker"
local ARROW = "Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up"

local win = CreateFrame("Frame", "PartyAlertSettings", UIParent, "BasicFrameTemplateWithInset")
win:SetSize(500, 286 + ROW * #ns.EVENTS)
win:SetPoint("CENTER")
win:SetFrameStrata("DIALOG")
win:SetClampedToScreen(true)
win:SetMovable(true)
win:EnableMouse(true)
win:RegisterForDrag("LeftButton")
win:SetScript("OnDragStart", win.StartMoving)
win:SetScript("OnDragStop", win.StopMovingOrSizing)
win:Hide()
tinsert(UISpecialFrames, "PartyAlertSettings") -- close with Escape
Options.window = win

do
	local title = win.TitleText or win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	if not win.TitleText then title:SetPoint("TOP", 0, -5) end
	title:SetText("PartyAlert")
end

local refreshers = {}

local function Refresh()
	if not ns.db or not win:IsShown() then return end
	for i = 1, #refreshers do refreshers[i]() end
end
Options.Refresh = Refresh

local function Text(y, font, s, x)
	local fs = win:CreateFontString(nil, "OVERLAY", font)
	fs:SetPoint("TOPLEFT", x or 16, y)
	fs:SetText(s)
	return fs
end

local function Check(y, label, get, set)
	local cb = CreateFrame("CheckButton", nil, win, "UICheckButtonTemplate")
	cb:SetPoint("TOPLEFT", 12, y)
	local text = cb.Text or cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	if not cb.Text then text:SetPoint("LEFT", cb, "RIGHT", 2, 0) end
	text:SetText(label)
	cb:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		ns.Changed()
	end)
	refreshers[#refreshers + 1] = function() cb:SetChecked(get()) end
	return cb
end

local function Speaker(parent, key)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(20, 20)
	b:SetNormalTexture(SPEAKER)
	b:SetHighlightTexture(SPEAKER, "ADD")
	b:SetScript("OnClick", function() ns.Sounds.Play(key()) end)
	ns.Tooltip.Attach(b, "Play this sound")
	return b
end

-- Sound drop-down for one change: shows the chosen sound, opens ns.Picker.
local function SoundButton(y, ev)
	local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
	b:SetSize(160, 22)
	b:SetPoint("TOPRIGHT", -40, y - 3)
	local arrow = b:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture(ARROW)
	arrow:SetSize(18, 18)
	arrow:SetPoint("RIGHT", -3, 0)
	b:SetScript("OnClick", function(self)
		ns.Picker.Open(self, ns.db.sound[ev], function(key)
			ns.db.sound[ev] = key
			ns.Changed()
		end)
	end)
	refreshers[#refreshers + 1] = function()
		b:SetText(ns.Sounds.Label(ns.db.sound[ev]))
		b:SetEnabled(ns.db.on[ev])
	end
	return b
end

local function Button(label, width, onClick)
	local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
	b:SetSize(width, 24)
	b:SetText(label)
	b:SetScript("OnClick", onClick)
	return b
end

local function ResetToDefaults()
	for k, v in pairs(ns.defaults.on) do ns.db.on[k] = v end
	for k, v in pairs(ns.defaults.sound) do ns.db.sound[k] = v end
	ns.db.master = ns.defaults.master
	ns.db.debug = ns.defaults.debug
	ns.db.muted = ns.defaults.muted
	ns.db.lootWarning = ns.defaults.lootWarning
	ns.db.minimap.hide = ns.defaults.minimap.hide -- the button keeps its place
	ns.Picker.Close()
	ns.Changed()
end
Options.ResetToDefaults = ResetToDefaults

local function Build()
	local y = -30
	Text(y, "GameFontNormal", "Play a sound when")
	Text(y, "GameFontNormal", "Sound", 320)
	y = y - 18
	Options.rows = {}
	for _, ev in ipairs(ns.EVENTS) do
		local row = {
			check = Check(y, ns.LABELS[ev], function() return ns.db.on[ev] end, function(v) ns.db.on[ev] = v end),
			sound = SoundButton(y, ev),
		}
		row.play = Speaker(win, function() return ns.db.sound[ev] end)
		row.play:SetPoint("LEFT", row.sound, "RIGHT", 6, 0)
		Options.rows[ev] = row
		y = y - ROW
	end

	y = y - 10
	Text(y, "GameFontNormal", "General")
	y = y - 18
	Options.mute = Check(y, "Mute all party sounds",
		function() return ns.db.muted end, function(v) ns.db.muted = v end)
	ns.Tooltip.Attach(Options.mute, "Silences every change at once and keeps your choices above. Right-click the minimap button does the same.")
	y = y - ROW
	Options.lootWarning = Check(y, "Raid warning on screen when the loot method changes",
		function() return ns.db.lootWarning end, function(v) ns.db.lootWarning = v end)
	ns.Tooltip.Attach(Options.lootWarning, "Shows the new loot method and threshold in the middle of your screen, like a raid warning, e.g. \"Loot: Group Loot (Uncommon)\".\n"
		.. "Only you see it; nothing is sent to chat. Shown even when party sounds are muted.")
	y = y - ROW
	Options.master = Check(y, "Play even with sound effects off (Master channel)",
		function() return ns.db.master end, function(v) ns.db.master = v end)
	ns.Tooltip.Attach(Options.master, "On: sounds use the Master channel, so they play even when Sound Effects are muted.\n"
		.. "Off: they follow your Sound Effects volume.")
	y = y - ROW
	Options.minimap = Check(y, "Show minimap button",
		function() return not ns.db.minimap.hide end, function(v) ns.db.minimap.hide = not v end)
	y = y - ROW
	Options.debug = Check(y, "Print each detected change in chat",
		function() return ns.db.debug end, function(v) ns.db.debug = v end)

	Options.test = Button("Test all sounds", 140, function() ns.Sounds.TestAll() end)
	Options.test:SetPoint("BOTTOMLEFT", 14, 14)
	ns.Tooltip.Attach(Options.test, "Plays every enabled change's sound, one after another, and names each in chat.")
	Options.reset = Button("Reset to defaults", 140, ResetToDefaults)
	Options.reset:SetPoint("BOTTOMRIGHT", -14, 14)
end

local function RegisterBlizzardOptions()
	if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
	local panel = CreateFrame("Frame")
	local t = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	t:SetPoint("TOPLEFT", 16, -16)
	t:SetText("PartyAlert")
	local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	b:SetSize(180, 24)
	b:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -12)
	b:SetText("Open settings window")
	b:SetScript("OnClick", function()
		if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
		win:Show()
	end)
	Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(panel, "PartyAlert"))
end

win:SetScript("OnShow", Refresh)
ns.OnChange(Refresh)
win:SetScript("OnHide", function() ns.Picker.Close() end)

function Options.Toggle()
	win:SetShown(not win:IsShown())
end

ns.OnInit(function()
	Build()
	RegisterBlizzardOptions()
end)
