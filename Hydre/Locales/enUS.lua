-- Hydre : English texts. Every key of frFR.lua must exist here (checked by tools/check_texts.py).
-- Loaded on every client except French ones; a missing key falls back to French.
local Hydre = _G.Hydre
if _G.GetLocale() == "frFR" then return end

local L = Hydre.L

-- /hydre command
L.SLASH_HELP_TITLE = "commands"
L.SLASH_HELP_TOGGLE = "/hydre » open or close the window (shortcut /hy)"
L.SLASH_HELP_VERSION = "/hydre version » addon version"
L.SLASH_HELP_DEV = "/hydre dev » developer mode (Essai module)"
L.SLASH_HELP_HELP = "/hydre help » this list"
L.SLASH_UNKNOWN = "unknown command: \"%s\". Type /hydre help."
L.SLASH_VERSION = "version %s"
L.SLASH_HELP_DATA = "/hydre data » account data summary"

-- Account data
L.MONEY_TEXT = "%dg %ds %dc"
L.DURATION_DH = "%dd %dh"
L.DURATION_HM = "%dh %02d"
L.DURATION_M = "%d min"
L.DATA_TITLE = "%d character(s) · account gold: %s"
L.DATA_LINE = "%s%s · %s lvl %d · %s · %s · played %s · XP %d%% · rested %d%%"
L.DATA_NOW = "in game"
L.DATA_SEEN = "seen %s ago"
L.NAME_TITLE = "names of the current character, as read from the game:"
L.SLASH_HELP_NAME = "/hydre name » names and realm read for the current character"
L.SLASH_HELP_ITEM = "/hydre item <name> » how many of an item, on which characters and where"
L.ITEM_USAGE = "type /hydre item followed by part of the name, for example /hydre item hearthstone."
L.ITEM_NONE = "no known item contains \"%s\"."
L.ITEM_MORE = "(first %d only: be more specific)"
L.ITEM_LINE = "%s: %d · %s"
L.ITEM_LINE_NONE = "%s: none left"
L.PLACE_BAGS = "%d in bags"
L.PLACE_BANK = "%d in bank"
L.PLACE_WORN = "%d worn"
L.PLACE_MAIL = "%d in mail"
L.SLOTS_BAGS = "bags %d / %d free"
L.SLOTS_BANK = "bank %d / %d free"
L.MAIL_LETTERS = "mail %d letter(s)"
L.MAIL_EXPIRES = "expires in %s"
L.MAIL_EXPIRED = "expired"
L.PROF_LEVEL = "%s %d / %d"
L.DEV_ON = "developer mode on."
L.DEV_OFF = "developer mode off."
L.DEV_ONLY = "developer mode only (/hydre dev)."
L.SLASH_HELP_PREVIEW = "/hydre preview » theme preview (developer mode)"

-- Window
L.CLOSE = "Close"
L.RELOAD_TITLE = "Reload the interface (/reload)"
L.RELOAD_TEXT = "Reloads the game interface, like the /reload command."
L.RELOAD_PENDING = "A change is waiting for this reload to apply."
L.RELOAD_COMBAT = "Not possible in combat: wait until combat ends."
L.PAGE_MODULES = "Modules"
L.PAGE_MODULES_TIP = "Turn Hydre modules on or off."
L.PAGE_SETTINGS = "Settings"
L.PAGE_SETTINGS_TIP = "General Hydre settings: text, window, minimap."

-- Switch
L.SWITCH_ON = "On"
L.SWITCH_OFF = "Off"

-- Modules screen
L.MODULES_COL_NAME = "Module"
L.MODULES_COL_STATE = "State"
L.MODULES_EMPTY = "No modules yet: they arrive with the next steps."
L.MODULES_FOOTER = "A module turned off loads nothing and leaves the menu. A menu entry's tooltip always gives its plain name."
L.MODULE_ERROR = "module %s could not start: %s"
L.RELOAD_TAG = "/reload"
L.RELOAD_TAG_TITLE = "Reload needed"
L.RELOAD_TAG_TEXT = "Turning this module on or off only takes effect after reloading the interface."
L.PENDING_ON = "%s will be turned on at the next interface reload."
L.PENDING_OFF = "%s will be turned off at the next interface reload."
L.PENDING_HINT = "To reload: the arrow marked with a dot, at the top right (not during combat)."

-- Test modules (developer mode)
L.ESSAI_NAME = "Essai"
L.ESSAI_DESC = "Test module: adds a menu entry and counts target changes."
L.ESSAI_TIP = "Test module (developer mode)."
L.ESSAI_PAGE = "The test module is on. It will be removed in step 2."
L.ESSAI_COUNT = "Target changes since it was turned on: %d"
L.ESSAI_RELOAD_NAME = "Essai /reload"
L.ESSAI_RELOAD_DESC = "Test module that only applies after a reload."
L.ESSAI_RELOAD_ON = "\"Essai /reload\" module loaded."

-- Settings screen
L.SET_DISPLAY = "Display"
L.SET_TEXT_SIZE = "Text size"
L.SET_TEXT_SIZE_DESC = "Minimum 10, to stay readable when the game interface is scaled down."
L.SET_SCALE = "Window scale"
L.SET_SCALE_DESC = "Size of the Hydre window, independent of the game interface."
L.SET_WINDOW = "Window"
L.SET_LOCK = "Lock position"
L.SET_LOCK_DESC = "Prevents moving the window by mistake."
L.SET_CENTER = "Re-center"
L.SET_CENTER_DESC = "If the window went off screen."
L.SET_CENTER_BTN = "Re-center"
L.SET_MINIMAP = "Minimap"
L.SET_MINIMAP_BTN = "Minimap button"
L.SET_MINIMAP_DESC = "Click: open or close Hydre. Drag: move it around the minimap."
L.SET_FOOTER = "A module's settings are in its own screen, never here."
L.PERCENT = "%d%%"

-- Minimap button
L.MINIMAP_TIP = "Click: open or close the window. Drag: move the button."

-- Theme
L.FONT_MISSING = "Inter font not found: fully restart the game."

-- Theme preview (developer mode)
L.PREVIEW_TITLE = "Theme preview"
L.PREVIEW_CLOSE = "Close"
L.PREVIEW_ICON_A = "A: game icon"
L.PREVIEW_ICON_B = "B: class sheet"
L.PREVIEW_INGAME = "In game"
L.PREVIEW_NAME = "Arsène Lupink"
L.PREVIEW_SECONDARY = "Rogue · level 13 · Ironforge · for 1 h 12"
L.PREVIEW_LABEL = "Treasure · 7 d"
L.PREVIEW_SAMPLE = "Text: àâäçéèêëîïôöùûüÿ ÀÂÇÉÈÊÎÔÙÛ Œœ Ææ \"quotes\" · • approx. 12 min"
L.PREVIEW_STRONG = "Strong text (Inter Medium)"
