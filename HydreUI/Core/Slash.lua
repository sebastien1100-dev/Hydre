-- HydreUI : commande /hydreui (raccourci /hui) : seule, ouvre ou ferme la fenêtre de réglages.
local UI = _G.HydreUI
local L = UI.L

local strtrim, strlower = _G.strtrim, _G.strlower

local function printList()
	local E = UI.Elements
	if #E.list == 0 then
		UI:Print(L.SLASH_NO_ELEMENT)
		return
	end
	UI:Print(L.SLASH_ELEMENTS)
	for _, el in ipairs(E.list) do
		UI:Print("%s (%s) : %s", el.name or el.key, el.key, E:StateText(el.key))
	end
end

local function printHelp()
	UI:Print(L.SLASH_HELP_TITLE)
	UI:Print(L.SLASH_HELP_WINDOW)
	UI:Print(L.SLASH_HELP_LIST)
	UI:Print(L.SLASH_HELP_CENTER)
	UI:Print(L.SLASH_HELP_ON)
	UI:Print(L.SLASH_HELP_OFF)
	UI:Print(L.SLASH_HELP_VERSION)
	UI:Print(L.SLASH_HELP_HELP)
end

local function switch(typed, on)
	local E = UI.Elements
	local key -- clé tapée sans tenir compte des majuscules
	for _, el in ipairs(E.list) do
		if strlower(el.key) == typed then key = el.key end
	end
	if not key then
		UI:Print(L.SLASH_UNKNOWN_ELEMENT, typed or "")
		return
	end
	local needReload = E:Set(key, on)
	UI:Print("%s : %s", E:Get(key).name or key, E:StateText(key))
	if needReload then UI:Print(L.RELOAD_NEEDED) end
end

local COMMANDS = {
	[""] = function() UI.Window:Toggle() end,
	liste = printList,
	list = printList,
	centrer = function()
		UI.Window:ResetPosition()
		UI:Print(L.SLASH_CENTERED)
	end,
	center = function()
		UI.Window:ResetPosition()
		UI:Print(L.SLASH_CENTERED)
	end,
	version = function() UI:Print(L.SLASH_VERSION, UI.version) end,
	help = printHelp,
	aide = printHelp,
	on = function(arg) switch(arg, true) end,
	off = function(arg) switch(arg, false) end,
}

_G.SLASH_HYDREUI1 = "/hydreui"
_G.SLASH_HYDREUI2 = "/hui"
_G.SlashCmdList.HYDREUI = function(text)
	text = strtrim(text or "")
	local cmd, arg = text:match("^(%S*)%s*(.-)$")
	cmd = strlower(cmd or "")
	local fn = COMMANDS[cmd]
	if fn then
		fn(strlower(arg or ""))
	else
		printHelp()
	end
end
