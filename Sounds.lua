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

function Sounds.Play(key)
	local id = Sounds.Id(key)
	if not id then return false end
	PlaySound(id, ns.db and ns.db.master and "Master" or "SFX")
	return true
end

-- Play every enabled change's sound, a short gap apart, naming each in chat.
-- Starting a new run cancels the rest of the previous one.
local run = 0
Sounds.TEST_GAP = 1.2
function Sounds.TestAll()
	run = run + 1
	local mine, delay = run, 0
	for _, ev in ipairs(ns.EVENTS) do
		if ns.db.on[ev] then
			C_Timer.After(delay, function()
				if run ~= mine then return end
				ns.Print(ns.LABELS[ev] .. ": " .. Sounds.Label(ns.db.sound[ev]))
				Sounds.Play(ns.db.sound[ev])
			end)
			delay = delay + Sounds.TEST_GAP
		end
	end
	if delay == 0 then ns.Print("every sound is turned off.") end
	return delay / Sounds.TEST_GAP
end
