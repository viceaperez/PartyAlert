-- Sounds: the sounds the player can pick, and playing them.
-- A sound key is one of:
--   "IG_PLAYER_INVITE"  a SOUNDKIT name (interface sounds; skipped if the client lacks it)
--   "kit:1372"          a sound kit ID (spell sounds, custom IDs)
--   "file:569526"       a sound file ID (custom IDs)
-- Saved settings store keys, so an unknown key plays nothing instead of raising an error.

local _, ns = ...

local Sounds = {}
ns.Sounds = Sounds

-- Every name here is used by other addons on the Forever client (checked 2026-12-08).
Sounds.INTERFACE = {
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

-- "kit", id | "file", id | nil for a key that names no sound.
function Sounds.Parse(key)
	if type(key) ~= "string" then return nil end
	local kind, n = key:match("^(%a+):(%d+)$")
	if kind == "kit" or kind == "file" then return kind, tonumber(n) end
	local id = SOUNDKIT and SOUNDKIT[key]
	if id then return "kit", id end
	return nil
end

function Sounds.CustomKey(kind, id)
	return kind .. ":" .. id
end

-- Picker groups: interface sounds this client has, then spell sounds by class. Built once.
local groups
function Sounds.Groups()
	if groups then return groups end
	local interface = {}
	for _, s in ipairs(Sounds.INTERFACE) do
		if SOUNDKIT and SOUNDKIT[s.key] then interface[#interface + 1] = s end
	end
	groups = { { name = "Interface", sounds = interface } }
	for _, g in ipairs(ns.SPELL_SOUNDS) do groups[#groups + 1] = g end
	return groups
end

-- Index of the group holding key, or nil (custom IDs, unknown keys).
function Sounds.GroupOf(key)
	for i, g in ipairs(Sounds.Groups()) do
		for _, s in ipairs(g.sounds) do
			if s.key == key then return i, s end
		end
	end
	return nil
end

function Sounds.Label(key)
	local _, s = Sounds.GroupOf(key)
	if s then return s.label end
	local kind, id = Sounds.Parse(key)
	if kind == "file" then return "Sound file " .. id end
	if kind == "kit" and type(key) == "string" and key:find("^kit:") then return "Sound kit " .. id end
	return tostring(key)
end

-- Plays key; true when the client accepted it. A bad ID returns false, never an error.
function Sounds.Play(key)
	local kind, id = Sounds.Parse(key)
	if not kind then return false end
	local channel = ns.db and ns.db.master and "Master" or "SFX"
	local ok, willPlay = pcall(kind == "file" and PlaySoundFile or PlaySound, id, channel)
	return ok and willPlay ~= false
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
