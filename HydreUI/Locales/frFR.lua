-- HydreUI : tous les textes affichés, en français (langue de base, toujours chargée).
-- Chaque clé a sa traduction anglaise dans enUS.lua (vérifié par tools/check_texts.py).
-- Polices du jeu : Windows-1252 seulement (vérifié par tools/check_texts.py).
local UI = _G.HydreUI

local L = setmetatable({}, {
	__index = function(_, key) return key end, -- texte manquant : on affiche la clé
})
UI.L = L

-- États
L.STATE_ON = "Activé"
L.STATE_OFF = "Désactivé"
L.RELOAD_NEEDED = "tape /reload pour rendre tout à fait au jeu ce qui a été changé."

-- Commande /hydreui
L.SLASH_HELP_TITLE = "commandes"
L.SLASH_HELP_LIST = "/hydreui » liste des éléments retouchés et leur état (raccourci /hui)"
L.SLASH_HELP_ON = "/hui on <clé> » active un élément"
L.SLASH_HELP_OFF = "/hui off <clé> » coupe un élément (tout est rendu au jeu)"
L.SLASH_HELP_VERSION = "/hui version » version de l'addon"
L.SLASH_HELP_HELP = "/hui aide » cette liste"
L.SLASH_VERSION = "version %s"
L.SLASH_ELEMENTS = "éléments retouchés :"
L.SLASH_NO_ELEMENT = "aucun élément retouché pour l'instant."
L.SLASH_UNKNOWN_ELEMENT = "élément inconnu : « %s » (/hui pour la liste)."
