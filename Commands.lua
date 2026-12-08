-- Commands: /pping (or /partyping).

local _, ns = ...

local HELP = {
	"/pping - open or close the settings window",
	"/pping test - play every enabled sound, one after another",
	"/pping debug - print each detected party change to chat (on/off)",
}

-- Play enabled sounds one by one, a short gap apart, so each can be heard.
local function Test()
	local delay = 0
	for _, ev in ipairs(ns.EVENTS) do
		if ns.db.on[ev] then
			C_Timer.After(delay, function()
				ns.Print(ns.LABELS[ev] .. ": " .. ns.Sounds.Label(ns.db.sound[ev]))
				ns.Sounds.Play(ns.db.sound[ev])
			end)
			delay = delay + 1.2
		end
	end
	if delay == 0 then ns.Print("every sound is turned off.") end
end

SLASH_PARTYPING1 = "/pping"
SLASH_PARTYPING2 = "/partyping"
SlashCmdList.PARTYPING = function(msg)
	local cmd = (msg or ""):lower():match("^%s*(%S*)")
	if cmd == "" then
		ns.Options.Toggle()
	elseif cmd == "test" then
		Test()
	elseif cmd == "debug" then
		ns.db.debug = not ns.db.debug
		ns.Print("debug " .. (ns.db.debug and "on" or "off"))
	else
		for _, line in ipairs(HELP) do ns.Print(line) end
	end
end
