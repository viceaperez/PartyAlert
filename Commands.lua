-- Commands: /palert (or /partyalert).

local _, ns = ...

local HELP = {
	"/palert - open or close the settings window",
	"/palert test - play every enabled sound, one after another",
	"/palert mute - mute or unmute every party sound",
	"/palert minimap - show or hide the minimap button",
	"/palert debug - print each detected party change to chat (on/off)",
}

SLASH_PARTYALERT1 = "/palert"
SLASH_PARTYALERT2 = "/partyalert"
SlashCmdList.PARTYALERT = function(msg)
	local cmd = (msg or ""):lower():match("^%s*(%S*)")
	if cmd == "" then
		ns.Options.Toggle()
	elseif cmd == "test" then
		ns.Sounds.TestAll()
	elseif cmd == "debug" then
		ns.db.debug = not ns.db.debug
		ns.Print("debug " .. (ns.db.debug and "on" or "off"))
		ns.Changed()
	elseif cmd == "mute" then
		ns.Minimap.ToggleMute()
	elseif cmd == "minimap" then
		ns.db.minimap.hide = not ns.db.minimap.hide
		ns.Print("minimap button " .. (ns.db.minimap.hide and "hidden" or "shown"))
		ns.Changed()
	else
		for _, line in ipairs(HELP) do ns.Print(line) end
	end
end
