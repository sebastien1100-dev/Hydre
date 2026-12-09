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
L.SLASH_HELP_WINDOW = "/hydreui » open or close the settings window (shortcut /hui)"
L.SLASH_HELP_LIST = "/hui list » reworked elements and their state"
L.SLASH_HELP_CENTER = "/hui center » put the window back in the middle of the screen"
L.SLASH_CENTERED = "window put back in the middle of the screen."
L.PROBE_LIFE = "what the game lets addons read of health (you, your target, its target):"
L.PROBE_SAVED = "end of the check (also kept in HydreUI's saved data)."

-- Unit frames (Elements/UnitFrames)
L.UF_NAME = "Unit frames"
L.UF_DESC = "you and your target, in Hydre's style (Shift + drag to move them)"
L.UF_REST = "rested"
L.UF_DEAD = "dead"
L.UF_GHOST = "ghost"
L.UF_ELITE = "Elite"
L.UF_RARE = "Rare"
L.UF_RAREELITE = "Rare elite"
L.UF_BOSS = "Boss"
L.UF_LEVEL_UNKNOWN = "??"
L.SLASH_HELP_ON = "/hui on <key> » turn an element on"
L.SLASH_HELP_OFF = "/hui off <key> » turn an element off (everything is given back to the game)"
L.SLASH_HELP_VERSION = "/hui version » addon version"
L.SLASH_HELP_HELP = "/hui help » this list"
L.SLASH_VERSION = "version %s"
L.SLASH_ELEMENTS = "reworked elements:"
L.SLASH_NO_ELEMENT = "no reworked element yet."
L.SLASH_UNKNOWN_ELEMENT = "unknown element: \"%s\" (/hui list for the list)."

-- Window
L.CLOSE = "Close"
L.RELOAD_TITLE = "Reload the interface (/reload)"
L.RELOAD_TEXT = "Reloads the game interface, like the /reload command."
L.RELOAD_PENDING = "An element turned off waits for this reload to be fully given back to the game."
L.RELOAD_COMBAT = "Not possible during combat: wait until combat ends."

-- "Elements" section
L.PAGE_ELEMENTS = "Elements"
L.PAGE_ELEMENTS_TIP = "Turn on or off each part of the game interface reworked by HydreUI. Turned off, it is given back to the game as it was."
L.PAGE_ELEMENTS_SUB = "the parts of the game interface reworked by HydreUI"
L.ELEMENTS_COL_NAME = "Element"
L.ELEMENTS_COL_STATE = "State"
L.ELEMENTS_EMPTY = "No element yet: they come with the next steps."
L.RELOAD_TAG = "/reload"
L.RELOAD_TAG_TITLE = "Reload needed"
L.RELOAD_TAG_TEXT = "Turning this element off only fully gives it back to the game after an interface reload."
L.PENDING_OFF = "%s will be fully given back to the game at the next interface reload."
