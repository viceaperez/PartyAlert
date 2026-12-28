-- LootWarning: a raid-warning style message in the middle of the screen when the
-- party's loot method or threshold changes, e.g. "Loot: Group Loot (Uncommon)".
-- Only shown on your own screen; nothing is sent to chat.
--
-- It has its own frame. Putting the text in the game's RaidWarningFrame taints that frame's
-- message list, and the next real raid warning with a hidden (secret) text then fails with an
-- error, without its sound, until a /reload.

local _, ns = ...

local LootWarning = {}
ns.LootWarning = LootWarning

-- C_PartyInfo.GetLootMethod returns a number on Forever; older clients' GetLootMethod a string.
local METHODS = {
	[0] = "freeforall", [1] = "roundrobin", [2] = "master",
	[3] = "group", [4] = "needbeforegreed", [5] = "personalloot",
}

-- The client's own (localized) name where it has one, else English.
local NAMES = {
	freeforall = { "LOOT_FREE_FOR_ALL", "Free for All" },
	roundrobin = { "LOOT_ROUND_ROBIN", "Round Robin" },
	master = { "LOOT_MASTER_LOOTER", "Master Looter" },
	group = { "LOOT_GROUP_LOOT", "Group Loot" },
	needbeforegreed = { "LOOT_NEED_BEFORE_GREED", "Need before Greed" },
	personalloot = { "LOOT_PERSONAL_LOOT", "Personal Loot" },
}

local QUALITIES = { [0] = "Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Artifact" }

local FALLBACK_COLOR = { r = 1, g = 0.28, b = 0 } -- raid warning orange

local function Global(name, fallback)
	local v = _G[name]
	if type(v) == "string" and v ~= "" then return v end
	return fallback
end

function LootWarning.MethodName(method)
	local n = NAMES[METHODS[method] or method]
	if n then return Global(n[1], n[2]) end
	return tostring(method)
end

-- Quality name in its item color, e.g. green "Uncommon".
function LootWarning.ThresholdName(threshold)
	local name = Global("ITEM_QUALITY" .. tostring(threshold) .. "_DESC", QUALITIES[threshold] or tostring(threshold))
	local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[threshold]
	if color and type(color.hex) == "string" then return color.hex .. name .. "|r" end
	return name
end

function LootWarning.Text(method, threshold)
	return "Loot: " .. LootWarning.MethodName(method) .. " (" .. LootWarning.ThresholdName(threshold) .. ")"
end

-- Timing of the game's own raid warnings, in seconds.
local FADE_IN, HOLD, FADE_OUT = 0.2, 10, 3

local frame

-- Only anchored to RaidWarningFrame, so it follows it in Edit Mode; nothing there is called or written.
local function GetFrame()
	if frame then return frame end
	frame = CreateFrame("Frame", nil, UIParent)
	frame:Hide()
	frame:SetSize(800, 30)
	frame:SetFrameStrata("HIGH")
	if RaidWarningFrame then
		frame:SetPoint("TOP", RaidWarningFrame, "BOTTOM")
	else
		frame:SetPoint("TOP", UIParent, "TOP", 0, -282)
	end
	frame.text = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
	frame.text:SetPoint("TOP")

	local fade = frame:CreateAnimationGroup()
	local fadeIn = fade:CreateAnimation("Alpha")
	fadeIn:SetOrder(1)
	fadeIn:SetFromAlpha(0)
	fadeIn:SetToAlpha(1)
	fadeIn:SetDuration(FADE_IN)
	local fadeOut = fade:CreateAnimation("Alpha")
	fadeOut:SetOrder(2)
	fadeOut:SetStartDelay(HOLD)
	fadeOut:SetFromAlpha(1)
	fadeOut:SetToAlpha(0)
	fadeOut:SetDuration(FADE_OUT)
	fade:SetScript("OnFinished", function() frame:Hide() end)
	frame.fade = fade
	LootWarning.frame = frame
	return frame
end

-- Shows the warning for a party snapshot (ns.Roster.Read). Returns true when shown.
function LootWarning.Show(snapshot)
	if not ns.db.lootWarning or not snapshot or snapshot.lootMethod == nil then return false end
	local f = GetFrame()
	local color = ChatTypeInfo and ChatTypeInfo.RAID_WARNING or FALLBACK_COLOR
	f.text:SetText(LootWarning.Text(snapshot.lootMethod, snapshot.lootThreshold))
	f.text:SetTextColor(color.r, color.g, color.b)
	f.fade:Stop() -- a second change restarts the time on screen
	f:Show()
	f.fade:Play()
	return true
end
