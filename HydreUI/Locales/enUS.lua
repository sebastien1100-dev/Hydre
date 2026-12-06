-- HydreUI : English texts. Every key of frFR.lua must exist here (checked by tools/check_texts.py).
-- Loaded on every client except French ones; a missing key falls back to French.
local UI = _G.HydreUI
if _G.GetLocale() == "frFR" then return end

local L = UI.L

-- States
L.STATE_ON = "On"
L.STATE_OFF = "Off"
L.RELOAD_NEEDED = "type /reload to fully give back to the game what was changed."

-- /hydreui command
L.SLASH_HELP_TITLE = "commands"
L.SLASH_HELP_LIST = "/hydreui » reworked elements and their state (shortcut /hui)"
L.SLASH_HELP_ON = "/hui on <key> » turn an element on"
L.SLASH_HELP_OFF = "/hui off <key> » turn an element off (everything is given back to the game)"
L.SLASH_HELP_VERSION = "/hui version » addon version"
L.SLASH_HELP_HELP = "/hui help » this list"
L.SLASH_VERSION = "version %s"
L.SLASH_ELEMENTS = "reworked elements:"
L.SLASH_NO_ELEMENT = "no reworked element yet."
L.SLASH_UNKNOWN_ELEMENT = "unknown element: \"%s\" (/hui for the list)."
