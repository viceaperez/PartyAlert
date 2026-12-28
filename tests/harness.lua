-- Headless test: stubs the WoW API, loads the addon in toc order, plays party scenarios.
-- Run from tests/: npm install && npm test

tinsert = table.insert

-- frames ---------------------------------------------------------------
local frames = {}
local Obj = {}
Obj.__index = function(_, k)
	local v = rawget(Obj, k); if v then return v end
	if k == "TitleText" or k == "Text" or k == "CloseButton" or k == "TitleContainer" then return nil end
	return function() end -- any unknown method: no-op
end
function Obj:SetScript(n, f) self.scripts[n] = f end
function Obj:GetScript(n) return self.scripts[n] end
function Obj:RegisterEvent(e) self.events[e] = true end
function Obj:UnregisterEvent(e) self.events[e] = nil end
function Obj:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function Obj:Hide() local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
function Obj:SetShown(v) if v then self:Show() else self:Hide() end end
function Obj:IsShown() return self.shown end
function Obj:SetText(t) self.text = t end
function Obj:GetText() return self.text end
function Obj:SetChecked(v) self.checked = v end
function Obj:GetChecked() return self.checked end
function Obj:CreateFontString() return New() end
function Obj:CreateTexture() return New() end
function Obj:GetParent() return self.parent end
function Obj:SetOwner(o) self.owner = o end
function Obj:SetDesaturated(v) self.desat = v and true or false end
function Obj:SetPoint(...) self.point = { ... } end
function Obj:GetWidth() return 140 end
function Obj:GetName() return self.name end
function Obj:GetHeight() return 100 end
function Obj:GetLeft() return self.left or 0 end
function Obj:GetBottom() return self.bottom or 0 end
function Obj:GetCenter() return 100, 100 end
function Obj:GetEffectiveScale() return 1 end
function Obj:SetEnabled(v) self.enabled = v and true or false end
function Obj:IsEnabled() return self.enabled ~= false end
function Obj:Click(button) if self:IsEnabled() and self.scripts.OnClick then self.scripts.OnClick(self, button or "LeftButton") end end
function New(name)
	local o = setmetatable({ scripts = {}, events = {}, shown = true, name = name }, Obj)
	frames[#frames + 1] = o
	if name then _G[name] = o end
	return o
end
function CreateFrame(_, name, parent) local o = New(name); o.parent = parent; return o end
UIParent = New("UIParent"); GameTooltip = New("GameTooltip"); Minimap = New("Minimap")
CURSOR = { 0, 0 }
function GetCursorPosition() return CURSOR[1], CURSOR[2] end
UISpecialFrames = {}
function InCombatLockdown() return false end
function geterrorhandler() return error end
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
-- 999999 is an ID the game does not have; 666 makes PlaySound raise an error
function PlaySound(id, channel)
	if id == 666 then error("bad sound") end
	played[#played + 1] = id; channels[#channels + 1] = channel
	return id ~= 999999
end
function PlaySoundFile(id, channel)
	played[#played + 1] = "f" .. id; channels[#channels + 1] = channel
	return id ~= 999999
end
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
-- The game's raid warning frame: an addon that calls or writes to it breaks real raid warnings.
local touched = {}
RaidWarningFrame = setmetatable({}, {
	__index = function(_, k) touched[#touched + 1] = k; return function() end end,
	__newindex = function(_, k) touched[#touched + 1] = k end,
})
function RaidNotice_AddMessage() touched[#touched + 1] = "RaidNotice_AddMessage" end
RaidWarningUtil = { AddMessage = function() touched[#touched + 1] = "RaidWarningUtil.AddMessage" end }
-- texts PartyAlert's own warning showed; its fade ends with finishFades()
local warnings = {}
local fades = {}
function Obj:CreateAnimation() return New() end
function Obj:CreateAnimationGroup()
	local g = New(); g.parent = self
	function g:Stop() self.playing = false end
	function g:Play()
		self.playing = true
		warnings[#warnings + 1] = self.parent.shown and self.parent.text:GetText() or "(hidden)"
	end
	fades[#fades + 1] = g
	return g
end
local function finishFades()
	for _, g in ipairs(fades) do
		if g.playing then g.playing = false; g.scripts.OnFinished(g) end
	end
end
ChatTypeInfo = { RAID_WARNING = { r = 1, g = 0.28, b = 0 } }
LOOT_GROUP_LOOT = "Group Loot"
ITEM_QUALITY2_DESC = "Uncommon"
ITEM_QUALITY_COLORS = { [3] = { hex = "|cff0070dd" } }

-- load addon -----------------------------------------------------------
local ns = {}
for _, f in ipairs(FILES) do
	assert(loadstring(f.src, "@" .. f.name))("PartyAlert", ns)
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
PartyAlertDB = { on = { loot = false }, sound = { join = "READY_CHECK" } }
fire("ADDON_LOADED", "PartyAlert")
check("saved setting kept", PartyAlertDB.on.loot, false)
check("saved sound kept", PartyAlertDB.sound.join, "READY_CHECK")
check("defaults merged", PartyAlertDB.sound.leave, "IG_PLAYER_INVITE_DECLINE")
check("master default", PartyAlertDB.master, true)
check("options category registered", registered and registered.name, "PartyAlert")
PartyAlertDB.on.loot = true
PartyAlertDB.sound.join = "IG_PLAYER_INVITE"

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

-- loot raid warning: Forever returns the method as a number (3 = group loot)
check("loot warning on by default", PartyAlertDB.lootWarning, true)
check("one warning per loot change so far", #warnings, 2)
check("warning names method and threshold (string method)", warnings[1], "Loot: Group Loot (Uncommon)")
check("threshold in its quality color", warnings[2], "Loot: Group Loot (|cff0070ddRare|r)")
warnings = {}; G.loot = 4
step("PARTY_LOOT_METHOD_CHANGED")
check("numeric method: English fallback name", warnings[1], "Loot: Need before Greed (|cff0070ddRare|r)")
warnings = {}; G.loot = 2; PartyAlertDB.muted = true
check("muted: no sound", step("PARTY_LOOT_METHOD_CHANGED"), "")
check("muted: warning still shown", warnings[1], "Loot: Master Looter (|cff0070ddRare|r)")
PartyAlertDB.muted = false
warnings = {}; G.loot = 3; PartyAlertDB.lootWarning = false
check("warning off: sound still plays", step("PARTY_LOOT_METHOD_CHANGED"), "17316")
check("warning off: nothing shown", #warnings, 0)
PartyAlertDB.lootWarning = true
warnings = {}
step("GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED")
check("no loot change: no warning", #warnings, 0)

-- the warning is PartyAlert's own frame, below the game's raid warnings
local warningFrame = ns.LootWarning.frame
check("warning anchored below raid warnings", warningFrame.point[2] == RaidWarningFrame and warningFrame.point[3], "BOTTOM")
check("warning on screen", warningFrame:IsShown(), true)
finishFades()
check("warning hides after its fade", warningFrame:IsShown(), false)
warnings = {}; G.loot = 4
step("PARTY_LOOT_METHOD_CHANGED")
check("warning shows again on the next change", warningFrame:IsShown() and #warnings, 1)
G.loot = 3
step("PARTY_LOOT_METHOD_CHANGED")
check("second change replaces the text", warningFrame.text:GetText(), "Loot: Group Loot (|cff0070ddRare|r)")
check("one frame for every warning", ns.LootWarning.frame == warningFrame and #fades, 1)
finishFades()
check("game's raid warning frame never touched", table.concat(touched, ","), "")

-- muted event: nothing plays, debug prints it
PartyAlertDB.on.leader = false; PartyAlertDB.debug = true; printed = {}
G.party[1].leader = true; G.playerLeader = false
check("muted leader: silent", step("PARTY_LEADER_CHANGED"), "")
check("debug print names it", printed[1] and printed[1]:find("leader (muted)", 1, true) ~= nil, true)
PartyAlertDB.on.leader = true; PartyAlertDB.debug = false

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
PartyAlertDB.master = false
table.remove(G.party, 3)
check("leave on SFX", step("GROUP_ROSTER_UPDATE") .. "|" .. channels[#channels], "882|SFX")
PartyAlertDB.master = true

-- party ends
G.kind = "solo"; G.party = {}
check("party disbanded: leave", step("GROUP_ROSTER_UPDATE"), "882")
check("still solo: silent", step("GROUP_ROSTER_UPDATE"), "")

-- a sound key the client lacks is skipped without error
PartyAlertDB.sound.join = "NOT_A_SOUND"
G.kind = "party"; G.party = { P("G", true) }
check("missing sound key: silent, no error", step("GROUP_ROSTER_UPDATE"), "")
PartyAlertDB.sound.join = "IG_PLAYER_INVITE"

-- settings window
SlashCmdList.PARTYALERT("")
check("/palert opens window", PartyAlertSettings:IsShown(), true)
local row = ns.Options.rows.join
check("sound button shows label", row.sound:GetText(), "Party invite")

played = {}
row.play:Click()
check("speaker plays the row's sound", played[1], 880)

row.sound:Click()
local Pk = ns.Picker
check("sound button opens picker", Pk.IsOpen(), true)
check("Interface tab lists only sounds the client has", #Pk.entries, 8)
local ticked
for _, e in ipairs(Pk.entries) do if e.mark:IsShown() then ticked = e.key end end
check("picker ticks the current sound", ticked, "IG_PLAYER_INVITE")

played = {}
Pk.entries[4].listen:Click()
check("picker speaker previews", played[1], SOUNDKIT[Pk.entries[4].key])
check("preview keeps selection", PartyAlertDB.sound.join, "IG_PLAYER_INVITE")
check("preview keeps picker open", Pk.IsOpen(), true)

played = {}
check("entry 3 is Ready check", Pk.entries[3].label:GetText(), "Ready check")
Pk.entries[3]:Click()
check("choosing an entry saves it", PartyAlertDB.sound.join, "READY_CHECK")
check("choosing plays it", played[1], 8960)
check("choosing closes picker", Pk.IsOpen(), false)
check("button label refreshed", row.sound:GetText(), "Ready check")

row.sound:Click(); row.sound:Click()
check("second click on the same button closes picker", Pk.IsOpen(), false)
row.sound:Click(); ns.Options.rows.leave.sound:Click()
check("other row's button moves the picker", Pk.IsOpen(), true)
PartyAlertSettings:Hide()
check("closing the window closes picker", Pk.IsOpen(), false)
PartyAlertSettings:Show()

-- spell sound groups
local groups = ns.Sounds.Groups()
check("first group is Interface", groups[1].name, "Interface")
check("10 groups (Interface + 9 spell groups)", #groups, 10)
row.sound:Click()
check("one tab per group", #Pk.groupButtons, 10)
check("opens on the current sound's group", Pk.ShownGroup(), 1)
Pk.groupButtons[3]:Click()
check("Mage tab shows Polymorph first", Pk.entries[1].label:GetText(), "Polymorph")
local shown = 0
for _, e in ipairs(Pk.entries) do if e:IsShown() then shown = shown + 1 end end
check("Mage tab shows its 7 sounds", shown, 7)
played = {}
Pk.entries[1]:Click()
check("choosing a spell sound saves its kit", PartyAlertDB.sound.join, "kit:1372")
check("spell sound plays by kit ID", played[1], 1372)
check("button shows the spell name", row.sound:GetText(), "Polymorph")
row.sound:Click()
check("reopens on the Mage tab", Pk.ShownGroup(), 3)
check("Polymorph ticked", Pk.entries[1].mark:IsShown(), true)
check("custom box empty for a listed sound", Pk.custom.box:GetText(), "")
Pk.Close()

-- the watcher plays spell sounds too
G.kind = "party"; G.party[#G.party + 1] = P("S")
check("join plays the spell sound", step("GROUP_ROSTER_UPDATE"), "1372")
table.remove(G.party); step("GROUP_ROSTER_UPDATE")

-- custom IDs
row.sound:Click()
Pk.custom.use:Click()
check("Use with an empty box asks for an ID", Pk.custom.status:GetText():find("Type an ID", 1, true) ~= nil, true)
Pk.custom.box:SetText("999999")
Pk.custom.use:Click()
check("unknown ID: message", Pk.custom.status:GetText():find("no sound with that ID", 1, true) ~= nil, true)
check("unknown ID: not saved", PartyAlertDB.sound.join, "kit:1372")
check("unknown ID: picker stays open", Pk.IsOpen(), true)
Pk.custom.box:SetText("12345")
Pk.custom.box.scripts.OnEnterPressed(Pk.custom.box)
check("Enter uses a custom kit ID", PartyAlertDB.sound.join, "kit:12345")
check("custom kit label", row.sound:GetText(), "Sound kit 12345")
row.sound:Click()
check("custom ID comes back in the box", Pk.custom.box:GetText(), "12345")
check("custom ID opens on the first tab", Pk.ShownGroup(), 1)
Pk.custom.kind:Click()
check("kind switches to file", Pk.custom.kind:GetText(), "Sound file ID")
Pk.custom.box:SetText("569526")
played = {}
Pk.custom.listen:Click()
check("custom speaker previews a file", played[1], "f569526")
check("preview does not choose", PartyAlertDB.sound.join, "kit:12345")
Pk.custom.use:Click()
check("Use saves a file ID", PartyAlertDB.sound.join, "file:569526")
check("custom file label", row.sound:GetText(), "Sound file 569526")
check("file sound on the chosen channel", channels[#channels], PartyAlertDB.master and "Master" or "SFX")
row.sound:Click()
check("file ID comes back with its kind", Pk.custom.kind:GetText(), "Sound file ID")
Pk.custom.kind:Click(); Pk.Close()
PartyAlertDB.sound.join = "IG_PLAYER_INVITE"
check("a PlaySound error is caught", ns.Sounds.Play("kit:666"), false)
ns.Changed()

row.check:SetChecked(false); row.check:Click()
check("checkbox turns join off", PartyAlertDB.on.join, false)
check("sound button disabled while off", row.sound:IsEnabled(), false)
row.check:SetChecked(true); row.check:Click()
check("sound button enabled again", row.sound:IsEnabled(), true)

ns.Options.master:SetChecked(false); ns.Options.master:Click()
check("master checkbox", PartyAlertDB.master, false)
ns.Options.debug:SetChecked(true); ns.Options.debug:Click()
check("debug checkbox", PartyAlertDB.debug, true)

-- hover hints use our own tooltip, never GameTooltip (taint)
ns.Options.master.scripts.OnEnter(ns.Options.master)
check("hint shown in PartyAlertTooltip", rawget(PartyAlertTooltip, "owner"), ns.Options.master)
check("GameTooltip untouched", rawget(GameTooltip, "owner"), nil)
ns.Options.master.scripts.OnLeave(ns.Options.master)
check("hint hidden on leave", PartyAlertTooltip:IsShown(), false)

-- loot warning checkbox
check("loot warning box ticked", ns.Options.lootWarning:GetChecked(), true)
ns.Options.lootWarning:SetChecked(false); ns.Options.lootWarning:Click()
check("unticking turns the warning off", PartyAlertDB.lootWarning, false)

-- Test all: only enabled sounds; a second click cancels the rest of the first run
PartyAlertDB.on.loot = false
played = {}; ns.Options.test:Click(); ns.Options.test:Click(); flushTimers()
check("Test all plays 5 enabled sounds once", #played, 5)

ns.Options.reset:Click()
check("reset: sound", PartyAlertDB.sound.join, "IG_PLAYER_INVITE")
check("reset: loot back on", PartyAlertDB.on.loot, true)
check("reset: master", PartyAlertDB.master, true)
check("reset: debug", PartyAlertDB.debug, false)
check("reset: loot warning", PartyAlertDB.lootWarning, true)
check("reset: label", row.sound:GetText(), "Party invite")

SlashCmdList.PARTYALERT("")
check("/palert closes window", PartyAlertSettings:IsShown(), false)

played = {}; SlashCmdList.PARTYALERT("test"); flushTimers()
check("/palert test plays 6 enabled sounds", #played, 6)
SlashCmdList.PARTYALERT("debug")
check("/palert debug toggles", PartyAlertDB.debug, true)

-- minimap button
local MB = PartyAlertMinimapButton
fire("PLAYER_LOGIN")
check("minimap button shown by default", MB:IsShown(), true)
check("minimap button placed on the edge", MB.point and MB.point[1], "CENTER")
local lines = {}
function PartyAlertTooltip:AddLine(s) lines[#lines + 1] = s end
function PartyAlertTooltip:GetOwner() return rawget(self, "owner") end

PartyAlertSettings:Hide()
MB:Click("LeftButton")
check("left-click opens settings", PartyAlertSettings:IsShown(), true)
MB:Click("LeftButton")
check("left-click again closes settings", PartyAlertSettings:IsShown(), false)

PartyAlertSettings:Show()
MB.scripts.OnEnter(MB)
check("minimap hint in own tooltip", rawget(PartyAlertTooltip, "owner"), MB)
check("hint says sounds on", lines[2], "Party sounds: on")
lines = {}
MB:Click("RightButton")
check("right-click mutes", PartyAlertDB.muted, true)
check("icon greyed while muted", rawget(ns.Minimap.icon, "desat"), true)
check("hint redrawn: muted", lines[2], "Party sounds: muted")
check("window mute box follows", ns.Options.mute:GetChecked(), true)
check("GameTooltip still untouched", rawget(GameTooltip, "owner"), nil)
MB.scripts.OnLeave(MB)

-- muted: changes are detected but play nothing
PartyAlertDB.debug = true; printed = {}
G.kind = "party"; G.party[#G.party + 1] = P("M")
check("muted: join plays nothing", step("GROUP_ROSTER_UPDATE"), "")
check("muted: debug still names it", printed[#printed] and printed[#printed]:find("join (muted)", 1, true) ~= nil, true)
PartyAlertDB.debug = false
check("test-all still plays while muted", (function() played = {}; ns.Sounds.TestAll(); flushTimers(); return #played end)(), 6)

SlashCmdList.PARTYALERT("mute")
check("/palert mute unmutes", PartyAlertDB.muted, false)
check("icon back in colour", rawget(ns.Minimap.icon, "desat"), false)
table.remove(G.party)
check("unmuted: leave plays", step("GROUP_ROSTER_UPDATE"), "882")

ns.Options.minimap:SetChecked(false); ns.Options.minimap:Click()
check("window box hides minimap button", MB:IsShown(), false)
SlashCmdList.PARTYALERT("minimap")
check("/palert minimap shows it again", MB:IsShown(), true)
check("window box follows /palert minimap", ns.Options.minimap:GetChecked(), true)

-- drag: cursor straight above the minimap centre -> 90 degrees
CURSOR = { 100, 150 }
MB.scripts.OnDragStart(MB)
MB.scripts.OnUpdate(MB, 0.02)
MB.scripts.OnDragStop(MB)
check("drag saves the angle", math.floor(PartyAlertDB.minimap.angle + 0.5), 90)
check("drag stops updating", MB.scripts.OnUpdate, nil)

PartyAlertDB.muted = true; PartyAlertDB.minimap.hide = true
ns.Options.reset:Click()
check("reset unmutes", PartyAlertDB.muted, false)
check("reset shows the minimap button", MB:IsShown(), true)
check("reset keeps the button's place", math.floor(PartyAlertDB.minimap.angle + 0.5), 90)
PartyAlertSettings:Hide()

-- the settings window keeps its spot (LibFrameBroker)
do
	local w = PartyAlertSettings
	check("window starts at the default", next(PartyAlertDB.window), nil)
	w.scripts.OnDragStart(w); w.left, w.bottom = 30, -40; w.scripts.OnDragStop(w)
	check("window spot saved x", PartyAlertDB.window.x, 30)
	check("window spot saved y", PartyAlertDB.window.y, -40)
	check("window placed there", w.point[4], 30)
	local esc = 0; for _, n in ipairs(UISpecialFrames) do if n == "PartyAlertSettings" then esc = esc + 1 end end
	check("Escape closes it, listed once", esc, 1)
end

io.write(failures == 0 and "ALL PASS\n" or (failures .. " FAILED\n"))
if failures > 0 then error(failures .. " test(s) failed") end
