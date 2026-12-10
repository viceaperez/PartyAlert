-- Watcher: listens to group events and plays a sound for each kind of change.
-- Events that arrive together (a join fires several) are coalesced into one
-- roster read on the next frame, so each change plays once.

local _, ns = ...

local Watcher = {}
ns.Watcher = Watcher

local state   -- last snapshot; nil until the first read after login
local pending = false

local function Flush()
	pending = false
	local new = ns.Roster.Read()
	local changes = ns.Roster.Diff(state, new)
	state = new
	local played = {}
	for _, ev in ipairs(ns.EVENTS) do
		if changes[ev] then
			local on = ns.db.on[ev] and not ns.db.muted
			if on and ns.Sounds.Play(ns.db.sound[ev]) then played[#played + 1] = ev end
			if ns.db.debug then ns.Print(ev .. (on and "" or " (muted)")) end
		end
	end
	if changes.loot then ns.LootWarning.Show(new) end
	return played
end
Watcher.Flush = Flush

local function Schedule()
	if pending then return end
	pending = true
	C_Timer.After(0, Flush)
end

-- Forget the old roster: the next read becomes the baseline and plays nothing.
local function Rebaseline()
	state = nil
	Schedule()
end

local frame = CreateFrame("Frame")
local handlers = {
	PLAYER_ENTERING_WORLD = Rebaseline, -- login, reload, loading screens
	GROUP_ROSTER_UPDATE = Schedule,
	PARTY_LEADER_CHANGED = Schedule,
	PARTY_LOOT_METHOD_CHANGED = Schedule,
	UNIT_CONNECTION = Schedule,
}

ns.OnInit(function()
	for event in pairs(handlers) do frame:RegisterEvent(event) end
	frame:SetScript("OnEvent", function(_, event) handlers[event]() end)
end)
