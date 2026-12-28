-- Core: constants, saved settings and the small helpers every module uses.

local ADDON, ns = ...

ns.ADDON = ADDON
ns.ICON = "Interface\\Icons\\Spell_Holy_PrayerOfHealing" -- same as the .toc IconTexture

-- Party changes, in the order their sounds play when several happen at once.
ns.EVENTS = { "leave", "join", "offline", "online", "leader", "loot" }

ns.LABELS = {
	join = "Someone joins (or you join a party)",
	leave = "Someone leaves (or your party ends)",
	offline = "A member goes offline",
	online = "A member comes back online",
	leader = "The party leader changes",
	loot = "Loot method or threshold changes",
}

ns.defaults = {
	master = true, -- play on the Master channel, heard even with sound effects off
	debug = false, -- print each detected change to chat
	muted = false, -- silence every party sound at once (minimap right-click)
	lootWarning = true, -- raid-warning message on screen when the loot method changes
	minimap = { hide = false, angle = 200 },
	window = {}, -- where the settings window is (LibFrameBroker fills it)
	on = { join = true, leave = true, offline = true, online = true, leader = true, loot = true },
	sound = {
		join = "IG_PLAYER_INVITE",
		leave = "IG_PLAYER_INVITE_DECLINE",
		offline = "RAID_WARNING",
		online = "MAP_PING",
		leader = "TUTORIAL_POPUP",
		loot = "LFG_REWARDS",
	},
}

-- Fill missing keys of t from defaults (new settings after an update), keep the rest.
local function Merge(t, defaults)
	for k, v in pairs(defaults) do
		if type(v) == "table" then
			if type(t[k]) ~= "table" then t[k] = {} end
			Merge(t[k], v)
		elseif t[k] == nil then
			t[k] = v
		end
	end
	return t
end
ns.Merge = Merge

-- Modules register setup that needs ns.db; it runs once the saved variables load.
local inits = {}
function ns.OnInit(f) inits[#inits + 1] = f end

-- Modules that show settings register a refresh; whoever changes a setting calls ns.Changed().
local listeners = {}
function ns.OnChange(f) listeners[#listeners + 1] = f end
function ns.Changed()
	for _, f in ipairs(listeners) do f() end
end

function ns.Print(msg)
	print("|cff66ccffPartyAlert|r: " .. msg)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
	if name ~= ADDON then return end
	self:UnregisterEvent("ADDON_LOADED")
	PartyAlertDB = Merge(type(PartyAlertDB) == "table" and PartyAlertDB or {}, ns.defaults)
	ns.db = PartyAlertDB
	for _, f in ipairs(inits) do f() end
end)
