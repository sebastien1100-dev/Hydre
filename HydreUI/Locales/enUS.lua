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
L.UF_DESC = "player, target, target of target, pet (Shift + drag to move them)"
L.UF_REST = "rested"
L.UF_DEAD = "dead"
L.UF_GHOST = "ghost"
L.UF_ELITE = "Elite"
L.UF_RARE = "Rare"
L.UF_RAREELITE = "Rare elite"
L.UF_BOSS = "Boss"
L.UF_LEVEL_UNKNOWN = "??"
L.UF_SEC_BARS = "Bars"
L.UF_TRACK = "Bar background"
L.UF_TRACK_DESC = "opacity"
L.UF_PERCENT = "%d %%"
L.UF_SEC_COMBO = "Combo points"
L.UF_COMBO = "Show the points"
L.UF_COMBO_PLAYER = "player"
L.UF_COMBO_TARGET = "target"
L.UF_BOTH = "both"
L.UF_DRUID_MANA = "Mana in forms (druid)"
L.UF_DRUID_MANA_DESC = "thin line under energy or rage"
L.UF_SEC_MORE = "Extras"
L.UF_NUMBERS = "Numbers"
L.UF_NUMBERS_VALUES = "2,480 / 2,900"
L.UF_NUMBERS_PERCENT = "85%"
L.UF_RECENT = "Recent damage"
L.UF_RECENT_DESC = "the last hit stays a moment in a lighter shade"
L.UF_THRESHOLD = "Threshold"
L.UF_THRESHOLD_DESC = "line on the target's bar"
L.UF_PREVIEW = "Preview"

-- Interface scale (Elements/UIScale)
L.DECIMAL_SEP = "."
L.SCALE_NAME = "Interface scale"
L.SCALE_DESC = "size of the whole game interface, smaller than its own setting if needed"
L.SCALE_SEC = "Scale"
L.SCALE_SCREEN = "Your screen"
L.SCALE_SCREEN_DESC = "resolution read in the game"
L.SCALE_SCREEN_FMT = "%d × %d"
L.SCALE_PRESETS = "Common values"
L.SCALE_PRESETS_DESC = "pixel perfect: 768 / screen height, crisp lines"
L.SCALE_PIXEL = "pixel perfect · %s"
L.SCALE_VALUE = "Scale"
L.SCALE_VALUE_DESC = "from 0.30 to 1.15 (the game stops at 0.64)"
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
