-- Headless test: stubs the WoW API, loads the addon in toc order, plays party scenarios.
-- Run from tests/: npm install && npm test

unpack = table.unpack
tinsert = table.insert

-- frames ---------------------------------------------------------------
local frames = {}
local Obj = {}
Obj.__index = function(_, k)
	local v = rawget(Obj, k); if v then return v end
	if k == "TitleText" or k == "Text" then return nil end
	return function() end -- any unknown method: no-op
end
function Obj:SetScript(n, f) self.scripts[n] = f end
function Obj:GetScript(n) return self.scripts[n] end
function Obj:RegisterEvent(e) self.events[e] = true end
function Obj:UnregisterEvent(e) self.events[e] = nil end
function Obj:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function Obj:Hide() self.shown = false end
function Obj:SetShown(v) if v then self:Show() else self:Hide() end end
function Obj:IsShown() return self.shown end
function Obj:SetText(t) self.text = t end
function Obj:GetText() return self.text end
function Obj:SetChecked(v) self.checked = v end
function Obj:GetChecked() return self.checked end
function Obj:CreateFontString() return New() end
function Obj:Click(button) if self.scripts.OnClick then self.scripts.OnClick(self, button or "LeftButton") end end
function New(name)
	local o = setmetatable({ scripts = {}, events = {}, shown = true, name = name }, Obj)
	frames[#frames + 1] = o
	if name then _G[name] = o end
	return o
end
function CreateFrame(_, name) return New(name) end
UIParent = New("UIParent")
UISpecialFrames = {}
SlashCmdList = {}
local registered
Settings = {
	RegisterCanvasLayoutCategory = function(_, n) return { name = n } end,
	RegisterAddOnCategory = function(c) registered = c end,
}

-- timers: run with flushTimers()
local timers = {}
C_Timer = { After = function(d, f) timers[#timers + 1] = { d = d, f = f } end }
local function flushTimers()
	local list = timers; timers = {}
	table.sort(list, function(a, b) return a.d < b.d end)
	for _, t in ipairs(list) do t.f() end
end

-- sounds
local played = {}
local channels = {}
SOUNDKIT = {
	IG_PLAYER_INVITE = 880, IG_PLAYER_INVITE_DECLINE = 882, READY_CHECK = 8960, RAID_WARNING = 8959,
	MAP_PING = 3175, TUTORIAL_POPUP = 7355, LFG_REWARDS = 17316, IG_QUEST_LIST_COMPLETE = 878,
	-- RAID_BOSS_EMOTE_WARNING, UI_RAID_BOSS_WHISPER_WARNING, UI_MAP_WAYPOINT_CHAT_SHARE and
	-- IG_MAINMENU_OPTION_CHECKBOX_ON left out: missing keys must be skipped
}
function PlaySound(id, channel) played[#played + 1] = id; channels[#channels + 1] = channel end
local printed = {}
function print(s) printed[#printed + 1] = s end

-- group state ----------------------------------------------------------
-- G.party: list of { guid, online, leader }, not counting the player.
local G = { kind = "solo", party = {}, playerLeader = false, loot = "freeforall", threshold = 2, secret = false }
local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
function issecretvalue(v) return v == SECRET end
function IsInRaid() return G.kind == "raid" end
function IsInGroup() return G.kind ~= "solo" end
function GetNumSubgroupMembers() return G.kind == "solo" and 0 or #G.party end
local function member(unit)
	if unit == "player" then return { guid = "Player-1", online = true, leader = G.playerLeader } end
	local i = tonumber(unit:match("^party(%d)$"))
	return i and G.party[i]
end
function UnitGUID(unit)
	local m = member(unit); if not m then return nil end
	if G.secret then return SECRET end
	return m.guid
end
function UnitIsConnected(unit) local m = member(unit); return m and m.online end
function UnitIsGroupLeader(unit) local m = member(unit); return m and m.leader or false end
C_PartyInfo = { GetLootMethod = function() return G.loot, nil, nil end }
function GetLootThreshold() return G.threshold end

-- load addon -----------------------------------------------------------
local ns = {}
for _, f in ipairs(FILES) do
	assert(load(f.src, f.name))("PartyPing", ns)
end
local function fire(ev, ...)
	for _, fr in ipairs(frames) do
		if fr.events[ev] and fr.scripts.OnEvent then fr.scripts.OnEvent(fr, ev, ...) end
	end
end

local failures = 0
local function check(name, got, want)
	local ok = got == want
	if not ok then failures = failures + 1 end
	io.write((ok and "PASS " or "FAIL ") .. name .. "  got=" .. tostring(got)
		.. (ok and "" or ("  want=" .. tostring(want))) .. "\n")
end
-- fire events, flush the next-frame timer, return the sounds played as "880,882"
local function step(...)
	played = {}
	for _, ev in ipairs({ ... }) do fire(ev) end
	flushTimers()
	return table.concat(played, ",")
end
local function P(guid, leader) return { guid = guid, online = true, leader = leader or false } end

-- saved variables: old file with one setting changed and keys missing
PartyPingDB = { on = { loot = false }, sound = { join = "READY_CHECK" } }
fire("ADDON_LOADED", "PartyPing")
check("saved setting kept", PartyPingDB.on.loot, false)
check("saved sound kept", PartyPingDB.sound.join, "READY_CHECK")
check("defaults merged", PartyPingDB.sound.leave, "IG_PLAYER_INVITE_DECLINE")
check("master default", PartyPingDB.master, true)
check("options category registered", registered and registered.name, "PartyPing")
PartyPingDB.on.loot = true
PartyPingDB.sound.join = "IG_PLAYER_INVITE"

check("login solo: silent", step("PLAYER_ENTERING_WORLD"), "")

-- someone invites us: solo -> party
G.kind = "party"; G.party = { P("A", true) }
check("you join a party: join", step("GROUP_ROSTER_UPDATE"), "880")
check("plays on Master", channels[#channels], "Master")

G.party[2] = P("B")
check("member joins: join (one sound for 3 events)", step("GROUP_ROSTER_UPDATE", "GROUP_ROSTER_UPDATE", "UNIT_CONNECTION"), "880")
check("nothing changed: silent", step("GROUP_ROSTER_UPDATE"), "")

table.remove(G.party, 2)
check("member leaves: leave", step("GROUP_ROSTER_UPDATE"), "882")

G.party[1] = P("C", true) -- A left, C joined in the same update, C leads
check("swap + new leader: leave, join, leader", step("GROUP_ROSTER_UPDATE"), "882,880,7355")

G.party[1].leader = false; G.playerLeader = true
check("leader passed to us: leader", step("PARTY_LEADER_CHANGED"), "7355")

G.party[1].online = false
check("member offline", step("UNIT_CONNECTION"), "8959")
G.party[1].online = true
check("member back online", step("UNIT_CONNECTION"), "3175")

G.loot = "group"
check("loot method change", step("PARTY_LOOT_METHOD_CHANGED"), "17316")
G.threshold = 3
check("loot threshold change", step("PARTY_LOOT_METHOD_CHANGED"), "17316")

-- muted event: nothing plays, debug prints it
PartyPingDB.on.leader = false; PartyPingDB.debug = true; printed = {}
G.party[1].leader = true; G.playerLeader = false
check("muted leader: silent", step("PARTY_LEADER_CHANGED"), "")
check("debug print names it", printed[1] and printed[1]:find("leader (muted)", 1, true) ~= nil, true)
PartyPingDB.on.leader = true; PartyPingDB.debug = false

-- raid: party only
G.kind = "raid"
check("converted to raid: silent", step("GROUP_ROSTER_UPDATE"), "")
G.party[2] = P("D")
check("raid join: silent", step("GROUP_ROSTER_UPDATE"), "")
G.kind = "party"; table.remove(G.party, 2)
check("back to party: silent", step("GROUP_ROSTER_UPDATE"), "")

-- loading screen: rebaseline, no sound even if the roster changed meanwhile
G.party[2] = P("E")
check("roster changed across a loading screen: silent", step("PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE"), "")

-- secret GUIDs: joins/leaves by count
G.secret = true
check("secret GUIDs, no change: silent", step("GROUP_ROSTER_UPDATE"), "")
G.party[3] = P("F")
check("secret GUIDs, join by count", step("GROUP_ROSTER_UPDATE"), "880")
G.secret = false
check("secret cleared, same roster: silent", step("GROUP_ROSTER_UPDATE"), "")

-- SFX channel
PartyPingDB.master = false
table.remove(G.party, 3)
check("leave on SFX", step("GROUP_ROSTER_UPDATE") .. "|" .. channels[#channels], "882|SFX")
PartyPingDB.master = true

-- party ends
G.kind = "solo"; G.party = {}
check("party disbanded: leave", step("GROUP_ROSTER_UPDATE"), "882")
check("still solo: silent", step("GROUP_ROSTER_UPDATE"), "")

-- a sound key the client lacks is skipped without error
PartyPingDB.sound.join = "NOT_A_SOUND"
G.kind = "party"; G.party = { P("G", true) }
check("missing sound key: silent, no error", step("GROUP_ROSTER_UPDATE"), "")
PartyPingDB.sound.join = "IG_PLAYER_INVITE"

-- settings window
SlashCmdList.PARTYPING("")
check("/pping opens window", PartyPingSettings:IsShown(), true)
local row = ns.Options.rows.join
check("sound button shows label", row.sound:GetText(), "Party invite")
played = {}
row.sound:Click("LeftButton")
check("left-click: next available sound", PartyPingDB.sound.join, "IG_PLAYER_INVITE_DECLINE")
check("left-click plays preview", played[1], 882)
row.sound:Click("RightButton"); row.sound:Click("RightButton")
check("right-click wraps to last available", PartyPingDB.sound.join, "IG_QUEST_LIST_COMPLETE")
check("label refreshed", row.sound:GetText(), "Quest complete")
row.check:SetChecked(false); row.check:Click()
check("checkbox turns join off", PartyPingDB.on.join, false)
ns.Options.master:SetChecked(false); ns.Options.master:Click()
check("master checkbox", PartyPingDB.master, false)
SlashCmdList.PARTYPING("")
check("/pping closes window", PartyPingSettings:IsShown(), false)

-- /pping test plays only enabled sounds, one per timer
PartyPingDB.on.join = true; PartyPingDB.on.loot = false
played = {}; SlashCmdList.PARTYPING("test"); flushTimers()
check("/pping test plays 5 enabled sounds", #played, 5)
SlashCmdList.PARTYPING("debug")
check("/pping debug toggles", PartyPingDB.debug, true)

io.write(failures == 0 and "ALL PASS\n" or (failures .. " FAILED\n"))
if failures > 0 then error(failures .. " test(s) failed") end
