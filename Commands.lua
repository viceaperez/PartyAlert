-- Commands: /pping (or /partyping).

local _, ns = ...

local HELP = {
	"/pping - open or close the settings window",
	"/pping test - play every enabled sound, one after another",
	"/pping mute - mute or unmute every party sound",
	"/pping minimap - show or hide the minimap button",
	"/pping debug - print each detected party change to chat (on/off)",
}

SLASH_PARTYPING1 = "/pping"
SLASH_PARTYPING2 = "/partyping"
SlashCmdList.PARTYPING = function(msg)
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
