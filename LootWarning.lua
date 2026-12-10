-- LootWarning: a raid-warning style message in the middle of the screen when the
-- party's loot method or threshold changes, e.g. "Loot: Group Loot (Uncommon)".
-- Only shown on your own screen; nothing is sent to chat.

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

-- Shows the warning for a party snapshot (ns.Roster.Read). Returns true when shown.
function LootWarning.Show(snapshot)
	if not ns.db.lootWarning or not snapshot or snapshot.lootMethod == nil then return false end
	if not (RaidNotice_AddMessage and RaidWarningFrame) then return false end
	local color = ChatTypeInfo and ChatTypeInfo.RAID_WARNING or FALLBACK_COLOR
	RaidNotice_AddMessage(RaidWarningFrame, LootWarning.Text(snapshot.lootMethod, snapshot.lootThreshold), color)
	return true
end
