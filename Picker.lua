-- Picker: the sound chooser, shared by every row of the settings window.
-- Our own frame, not UIDropDownMenu, so it never touches Blizzard's menus.
--   left:   groups (Interface, then spell sounds by class)
--   right:  the group's sounds; click a name to choose it (plays, closes), its speaker to only listen
--   bottom: a custom sound kit or sound file ID: speaker to listen, Use to choose it

local _, ns = ...

local Picker = {}
ns.Picker = Picker

local ENTRY = 20
local GROUP_W = 100
local LIST_W = 200
local PAD = 6
local CUSTOM_H = 54
local SPEAKER = "Interface\\Common\\VoiceChat-Speaker"

local frame -- built on first Open
local owner, onPick, current
local groupButtons, entries = {}, {}
local shownGroup
local custom = {} -- edit box, kind button, status text
local customKind = "kit"

local function Close()
	if frame then frame:Hide() end
	owner, onPick = nil, nil
end
Picker.Close = Close

local function Choose(key)
	local pick = onPick
	current = key
	Close()
	if pick then pick(key) end
end

local function SpeakerButton(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(16, 16)
	b:SetNormalTexture(SPEAKER)
	b:SetHighlightTexture(SPEAKER, "ADD")
	b:SetScript("OnClick", onClick)
	return b
end

local function Entry(i)
	local e = CreateFrame("Button", nil, frame)
	e:SetSize(LIST_W, ENTRY)
	e:SetPoint("TOPLEFT", PAD + GROUP_W + PAD, -PAD - (i - 1) * ENTRY)
	e:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

	e.mark = e:CreateTexture(nil, "ARTWORK")
	e.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	e.mark:SetSize(16, 16)
	e.mark:SetPoint("LEFT", 2, 0)

	e.label = e:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	e.label:SetPoint("LEFT", 20, 0)

	e:SetScript("OnClick", function(self)
		ns.Sounds.Play(self.key)
		Choose(self.key)
	end)
	e.listen = SpeakerButton(e, function() ns.Sounds.Play(e.key) end)
	e.listen:SetPoint("RIGHT", -2, 0)
	return e
end

local function ShowGroup(index)
	local group = ns.Sounds.Groups()[index]
	shownGroup = index
	for i, b in ipairs(groupButtons) do
		if i == index then b:LockHighlight() else b:UnlockHighlight() end
	end
	for i, s in ipairs(group.sounds) do
		local e = entries[i] or Entry(i)
		entries[i] = e
		e.key = s.key
		e.label:SetText(s.label)
		e.mark:SetShown(s.key == current)
		e:Show()
	end
	for i = #group.sounds + 1, #entries do entries[i]:Hide() end
end
Picker.ShowGroup = ShowGroup

local function SetStatus(text)
	custom.status:SetText(text or "")
end

local function SetKind(kind)
	customKind = kind
	custom.kind:SetText(kind == "kit" and "Sound kit ID" or "Sound file ID")
end

-- The custom box's key, or nil (with a message) when it holds no number.
local function CustomKey()
	local id = tonumber(custom.box:GetText() or "")
	if not id or id <= 0 then
		SetStatus("|cffff5050Type an ID first.|r")
		return nil
	end
	return ns.Sounds.CustomKey(customKind, math.floor(id))
end

local function TryCustom(choose)
	local key = CustomKey()
	if not key then return end
	if not ns.Sounds.Play(key) then
		SetStatus("|cffff5050The game has no sound with that ID.|r")
		return
	end
	SetStatus(nil)
	if choose then Choose(key) end
end

local function BuildCustom(height)
	local y = -height + CUSTOM_H - PAD
	local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	title:SetPoint("TOPLEFT", PAD + 2, y)
	title:SetText("Custom:")

	custom.kind = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	custom.kind:SetSize(100, 20)
	custom.kind:SetPoint("TOPLEFT", PAD + 50, y + 4)
	custom.kind:SetScript("OnClick", function() SetKind(customKind == "kit" and "file" or "kit") end)
	ns.Tooltip.Attach(custom.kind, "Click to switch between a sound kit ID (what PlaySound takes) and a sound file ID.")

	custom.box = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
	custom.box:SetSize(80, 20)
	custom.box:SetPoint("LEFT", custom.kind, "RIGHT", 10, 0)
	custom.box:SetAutoFocus(false)
	custom.box:SetNumeric(true)
	custom.box:SetMaxLetters(10)
	custom.box:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
		TryCustom(true)
	end)
	custom.box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

	custom.listen = SpeakerButton(frame, function() TryCustom(false) end)
	custom.listen:SetPoint("LEFT", custom.box, "RIGHT", 6, 0)

	custom.use = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
	custom.use:SetSize(50, 20)
	custom.use:SetPoint("LEFT", custom.listen, "RIGHT", 6, 0)
	custom.use:SetText("Use")
	custom.use:SetScript("OnClick", function() TryCustom(true) end)

	custom.status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	custom.status:SetPoint("TOPLEFT", PAD + 2, y - 22)
	SetKind("kit")
end

local function Build(parent)
	frame = CreateFrame("Frame", "PartyAlertSoundPicker", parent, "BackdropTemplate")
	if frame.SetBackdrop then
		frame:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16,
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
		frame:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
	end
	frame:SetFrameStrata("FULLSCREEN_DIALOG")
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:Hide()
	frame:SetScript("OnHide", function() owner, onPick = nil, nil end)

	local groups = ns.Sounds.Groups()
	local rows = #groups
	for _, g in ipairs(groups) do rows = math.max(rows, #g.sounds) end
	for i, g in ipairs(groups) do
		local b = CreateFrame("Button", nil, frame)
		b:SetSize(GROUP_W, ENTRY)
		b:SetPoint("TOPLEFT", PAD, -PAD - (i - 1) * ENTRY)
		b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		local text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		text:SetPoint("LEFT", 6, 0)
		text:SetText(g.name)
		b.label = text
		b:SetScript("OnClick", function() ShowGroup(i) end)
		groupButtons[i] = b
	end
	local height = PAD * 2 + rows * ENTRY + CUSTOM_H
	frame:SetSize(PAD * 3 + GROUP_W + LIST_W, height)
	BuildCustom(height)
	Picker.frame, Picker.entries, Picker.groupButtons, Picker.custom = frame, entries, groupButtons, custom
end

-- Open the chooser under anchor with key ticked; pick(key) is called with the chosen sound.
-- Opening it again from the same anchor closes it.
function Picker.Open(anchor, key, pick)
	if not frame then Build(anchor:GetParent()) end
	if frame:IsShown() and owner == anchor then
		Close()
		return
	end
	owner, onPick, current = anchor, pick, key
	frame:ClearAllPoints()
	frame:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
	ShowGroup(ns.Sounds.GroupOf(key) or 1)
	-- a custom choice comes back filled in, ready to tweak
	local kind, id = ns.Sounds.Parse(key)
	if not ns.Sounds.GroupOf(key) and kind and key:find("^%a+:") then
		SetKind(kind)
		custom.box:SetText(tostring(id))
	else
		custom.box:SetText("")
	end
	SetStatus(nil)
	frame:Show()
end

function Picker.IsOpen()
	return frame ~= nil and frame:IsShown()
end

function Picker.ShownGroup()
	return shownGroup
end
