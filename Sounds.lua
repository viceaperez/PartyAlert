-- Sounds: the built-in sounds the player can pick, and playing them.
-- Saved settings store SOUNDKIT key names, so a key the client lacks is skipped, never an error.

local _, ns = ...

local Sounds = {}
ns.Sounds = Sounds

-- Every key here is used by other addons on the Forever client (checked 2026-12-08).
Sounds.CATALOG = {
	{ key = "IG_PLAYER_INVITE", label = "Party invite" },
	{ key = "IG_PLAYER_INVITE_DECLINE", label = "Invite declined" },
	{ key = "READY_CHECK", label = "Ready check" },
	{ key = "RAID_WARNING", label = "Raid warning" },
	{ key = "RAID_BOSS_EMOTE_WARNING", label = "Boss emote" },
	{ key = "UI_RAID_BOSS_WHISPER_WARNING", label = "Boss whisper" },
	{ key = "MAP_PING", label = "Map ping" },
	{ key = "TUTORIAL_POPUP", label = "Tutorial popup" },
	{ key = "LFG_REWARDS", label = "Rewards" },
	{ key = "IG_QUEST_LIST_COMPLETE", label = "Quest complete" },
	{ key = "UI_MAP_WAYPOINT_CHAT_SHARE", label = "Waypoint shared" },
	{ key = "IG_MAINMENU_OPTION_CHECKBOX_ON", label = "Click" },
}

function Sounds.Id(key)
	return SOUNDKIT and SOUNDKIT[key]
end

function Sounds.Label(key)
	for _, s in ipairs(Sounds.CATALOG) do
		if s.key == key then return s.label end
	end
	return tostring(key)
end

-- The catalog entries this client has, in catalog order.
function Sounds.Available()
	local list = {}
	for _, s in ipairs(Sounds.CATALOG) do
		if Sounds.Id(s.key) then list[#list + 1] = s end
	end
	return list
end

-- The key step places after key in the available list (wraps around).
function Sounds.Cycle(key, step)
	local list = Sounds.Available()
	if #list == 0 then return key end
	local at = 0
	for i, s in ipairs(list) do
		if s.key == key then at = i break end
	end
	return list[(at - 1 + step) % #list + 1].key
end

function Sounds.Play(key)
	local id = Sounds.Id(key)
	if not id then return false end
	PlaySound(id, ns.db and ns.db.master and "Master" or "SFX")
	return true
end
