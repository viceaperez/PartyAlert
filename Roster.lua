-- Roster: reads the party into a snapshot, and compares two snapshots.
-- No events or sounds here: Read only queries the API, Diff is a pure function.
--
-- Snapshot:
--   kind     "solo" | "party" | "raid"
--   count    group size including the player (party only)
--   members  [guid] = true for every member whose GUID could be read
--   online   [guid] = true/false where the connection state could be read
--   leader   GUID of the leader, if readable
--   loot     "method:threshold", if readable (lootMethod, lootThreshold: the two parts)
--   partial  true when some member's GUID was missing or secret; joins and leaves
--            are then judged by count alone

local _, ns = ...

local Roster = {}
ns.Roster = Roster

-- Values the client hides from addons (secret values) can't be compared or used as keys.
local function Plain(v)
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

local PARTY_UNITS = { "party1", "party2", "party3", "party4" }

local function Kind()
	if IsInRaid() then return "raid" end
	if IsInGroup() then return "party" end
	return "solo"
end

local function ReadLoot(s)
	local getMethod = (C_PartyInfo and C_PartyInfo.GetLootMethod) or GetLootMethod
	local method = getMethod and Plain((getMethod()))
	local threshold = GetLootThreshold and Plain((GetLootThreshold()))
	if method == nil or threshold == nil then return end
	s.loot = tostring(method) .. ":" .. tostring(threshold)
	s.lootMethod, s.lootThreshold = method, threshold
end

local function AddUnit(s, unit)
	local guid = Plain(UnitGUID(unit))
	if not guid then
		s.partial = true
		return
	end
	s.members[guid] = true
	local connected = Plain(UnitIsConnected(unit))
	if connected ~= nil then s.online[guid] = connected and true or false end
	if Plain(UnitIsGroupLeader(unit)) then s.leader = guid end
end

function Roster.Read()
	local s = { kind = Kind(), count = 0, members = {}, online = {} }
	if s.kind ~= "party" then return s end
	local others = Plain(GetNumSubgroupMembers()) or 0
	s.count = others + 1
	AddUnit(s, "player")
	for i = 1, math.min(others, #PARTY_UNITS) do
		AddUnit(s, PARTY_UNITS[i])
	end
	ReadLoot(s)
	return s
end

-- Changes from old to new as a set: { join = true, leave = true, ... }.
-- Nothing is reported while either side is a raid (party only), or without an old snapshot.
function Roster.Diff(old, new)
	local changes = {}
	if not old or not new or old.kind == "raid" or new.kind == "raid" then return changes end
	if old.kind == "solo" then
		if new.kind == "party" then changes.join = true end
		return changes
	end
	if new.kind == "solo" then
		changes.leave = true
		return changes
	end

	if old.partial or new.partial then
		if new.count > old.count then changes.join = true end
		if new.count < old.count then changes.leave = true end
	else
		for guid in pairs(new.members) do
			if not old.members[guid] then changes.join = true break end
		end
		for guid in pairs(old.members) do
			if not new.members[guid] then changes.leave = true break end
		end
	end

	for guid, now in pairs(new.online) do
		local before = old.online[guid]
		if before == true and now == false then changes.offline = true end
		if before == false and now == true then changes.online = true end
	end

	if old.leader and new.leader and old.leader ~= new.leader then changes.leader = true end
	if old.loot and new.loot and old.loot ~= new.loot then changes.loot = true end
	return changes
end
