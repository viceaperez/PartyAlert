-- Picker: a drop-down list of the available sounds, shared by every row of the settings window.
-- Our own frame, not UIDropDownMenu, so it never touches Blizzard's menus.
-- Each entry: click the name to choose it (plays it, closes the list); click the speaker to only listen.

local _, ns = ...

local Picker = {}
ns.Picker = Picker

local ENTRY = 20
local WIDTH = 190
local SPEAKER = "Interface\\Common\\VoiceChat-Speaker"

local list -- built on first Open
local owner, onPick, current
local entries = {}

local function Close()
	if list then list:Hide() end
	owner, onPick = nil, nil
end
Picker.Close = Close

local function Refresh()
	for _, e in ipairs(entries) do
		e.mark:SetShown(e.key == current)
	end
end

local function Entry(i, s)
	local e = CreateFrame("Button", nil, list)
	e:SetSize(WIDTH - 12, ENTRY)
	e:SetPoint("TOPLEFT", 6, -6 - (i - 1) * ENTRY)
	e:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	e.key = s.key

	e.mark = e:CreateTexture(nil, "ARTWORK")
	e.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	e.mark:SetSize(16, 16)
	e.mark:SetPoint("LEFT", 2, 0)

	local text = e:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	text:SetPoint("LEFT", 20, 0)
	text:SetText(s.label)
	e.label = text

	e:SetScript("OnClick", function()
		local pick = onPick
		current = s.key
		ns.Sounds.Play(s.key)
		Close()
		if pick then pick(s.key) end
	end)

	local listen = CreateFrame("Button", nil, e)
	listen:SetSize(16, 16)
	listen:SetPoint("RIGHT", -2, 0)
	listen:SetNormalTexture(SPEAKER)
	listen:SetHighlightTexture(SPEAKER, "ADD")
	listen:SetScript("OnClick", function() ns.Sounds.Play(s.key) end)
	e.listen = listen
	return e
end

local function Build(parent)
	list = CreateFrame("Frame", "PartyPingSoundPicker", parent, "BackdropTemplate")
	if list.SetBackdrop then
		list:SetBackdrop({
			bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
			edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			tile = true, tileSize = 16, edgeSize = 16,
			insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
		list:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
	end
	list:SetFrameStrata("FULLSCREEN_DIALOG")
	list:SetClampedToScreen(true)
	list:EnableMouse(true)
	list:Hide()
	list:SetScript("OnHide", function() owner, onPick = nil, nil end)
	local avail = ns.Sounds.Available()
	for i, s in ipairs(avail) do entries[i] = Entry(i, s) end
	list:SetSize(WIDTH, 12 + #avail * ENTRY)
	Picker.frame, Picker.entries = list, entries
end

-- Open the list under anchor with key ticked; pick(key) is called with the chosen sound.
-- Opening it again from the same anchor closes it.
function Picker.Open(anchor, key, pick)
	if not list then Build(anchor:GetParent()) end
	if list:IsShown() and owner == anchor then
		Close()
		return
	end
	owner, onPick, current = anchor, pick, key
	list:ClearAllPoints()
	list:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
	Refresh()
	list:Show()
end

function Picker.IsOpen()
	return list ~= nil and list:IsShown()
end
