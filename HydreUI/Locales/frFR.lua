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
L.SLASH_HELP_WINDOW = "/hydreui » ouvre ou ferme la fenêtre de réglages (raccourci /hui)"
L.SLASH_HELP_LIST = "/hui liste » liste des éléments retouchés et leur état"
L.SLASH_HELP_CENTER = "/hui centrer » remet la fenêtre au milieu de l'écran"
L.SLASH_CENTERED = "fenêtre remise au milieu de l'écran."
L.PROBE_LIFE = "ce que le jeu laisse lire de la vie (toi, ta cible, sa cible) :"
L.PROBE_SAVED = "fin du relevé (aussi gardé dans la sauvegarde d'HydreUI)."

-- Cadres d'unité (Elements/UnitFrames)
L.UF_NAME = "Cadres d'unité"
L.UF_DESC = "toi et ta cible, dans le style d'Hydre (Maj + glisser pour les déplacer)"
L.UF_REST = "repos"
L.UF_DEAD = "mort"
L.UF_GHOST = "fantôme"
L.UF_ELITE = "Élite"
L.UF_RARE = "Rare"
L.UF_RAREELITE = "Rare élite"
L.UF_BOSS = "Boss"
L.UF_LEVEL_UNKNOWN = "??"
L.SLASH_HELP_ON = "/hui on <clé> » active un élément"
L.SLASH_HELP_OFF = "/hui off <clé> » coupe un élément (tout est rendu au jeu)"
L.SLASH_HELP_VERSION = "/hui version » version de l'addon"
L.SLASH_HELP_HELP = "/hui aide » cette liste"
L.SLASH_VERSION = "version %s"
L.SLASH_ELEMENTS = "éléments retouchés :"
L.SLASH_NO_ELEMENT = "aucun élément retouché pour l'instant."
L.SLASH_UNKNOWN_ELEMENT = "élément inconnu : « %s » (/hui liste pour la liste)."

-- Fenêtre
L.CLOSE = "Fermer"
L.RELOAD_TITLE = "Recharger l'interface (/reload)"
L.RELOAD_TEXT = "Recharge l'interface du jeu, comme la commande /reload."
L.RELOAD_PENDING = "Un élément coupé attend ce rechargement pour être tout à fait rendu au jeu."
L.RELOAD_COMBAT = "Impossible pendant un combat : attendez la fin du combat."

-- Rubrique « Éléments »
L.PAGE_ELEMENTS = "Éléments"
L.PAGE_ELEMENTS_TIP = "Activer ou couper chaque partie de l'interface du jeu retouchée par HydreUI. Coupée, elle est rendue au jeu telle qu'elle était."
L.PAGE_ELEMENTS_SUB = "les parties de l'interface du jeu retouchées par HydreUI"
L.ELEMENTS_COL_NAME = "Élément"
L.ELEMENTS_COL_STATE = "État"
L.ELEMENTS_EMPTY = "Aucun élément pour l'instant : ils arrivent avec les prochaines étapes."
L.RELOAD_TAG = "/reload"
L.RELOAD_TAG_TITLE = "Rechargement nécessaire"
L.RELOAD_TAG_TEXT = "Couper cet élément ne le rend tout à fait au jeu qu'après un rechargement de l'interface."
L.PENDING_OFF = "%s sera tout à fait rendu au jeu au prochain rechargement de l'interface."
