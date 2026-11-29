-- Hydre : tous les textes affichés, en français (langue de base, toujours chargée).
-- Chaque clé a sa traduction anglaise dans enUS.lua (vérifié par tools/check_texts.py).
-- Polices du jeu : Windows-1252 seulement (vérifié par tools/check_texts.py).
local Hydre = _G.Hydre

local L = setmetatable({}, {
	__index = function(_, key) return key end, -- texte manquant : on affiche la clé
})
Hydre.L = L

-- Commande /hydre
L.SLASH_HELP_TITLE = "commandes"
L.SLASH_HELP_TOGGLE = "/hydre » ouvre ou ferme la fenêtre (raccourci /hy)"
L.SLASH_HELP_VERSION = "/hydre version » version de l'addon"
L.SLASH_HELP_DEV = "/hydre dev » mode développeur (module Essai)"
L.SLASH_HELP_HELP = "/hydre aide » cette liste"
L.SLASH_UNKNOWN = "commande inconnue : « %s ». Tapez /hydre aide."
L.SLASH_VERSION = "version %s"
L.SLASH_HELP_DATA = "/hydre donnees » résumé des données du compte"

-- Données du compte
L.MONEY_TEXT = "%d po %d pa %d pc"
L.DURATION_DH = "%d j %d h"
L.DURATION_HM = "%d h %02d"
L.DURATION_M = "%d min"
L.DATA_TITLE = "%d personnage(s) · or du compte : %s"
L.DATA_LINE = "%s%s · %s niv. %d · %s · %s · joué %s · XP %d %% · repos %d %%"
L.DATA_NOW = "en jeu"
L.DATA_SEEN = "vu il y a %s"
L.NAME_TITLE = "noms du perso connecté, selon le jeu :"
L.SLASH_HELP_NAME = "/hydre nom » noms et royaume lus pour le perso connecté"
L.SLASH_HELP_ITEM = "/hydre objet <nom> » combien d'un objet, sur quels persos et où"
L.ITEM_USAGE = "tapez /hydre objet suivi d'une partie du nom, par exemple /hydre objet pierre de foyer."
L.ITEM_NONE = "aucun objet connu ne contient « %s »."
L.ITEM_MORE = "(seulement les %d premiers : précisez le nom)"
L.ITEM_LINE = "%s : %d · %s"
L.ITEM_LINE_NONE = "%s : plus aucun"
L.PLACE_BAGS = "%d en sacs"
L.PLACE_BANK = "%d en banque"
L.PLACE_WORN = "%d porté(s)"
L.PLACE_MAIL = "%d au courrier"
L.SLOTS_BAGS = "sacs %d / %d libres"
L.SLOTS_BANK = "banque %d / %d libres"
L.MAIL_LETTERS = "courrier %d lettre(s)"
L.MAIL_EXPIRES = "expire dans %s"
L.MAIL_EXPIRED = "expiré"
L.PROF_LEVEL = "%s %d / %d"
L.DEV_ON = "mode développeur activé."
L.DEV_OFF = "mode développeur coupé."
L.DEV_ONLY = "réservé au mode développeur (/hydre dev)."
L.SLASH_HELP_PREVIEW = "/hydre apercu » aperçu du thème (mode développeur)"

-- Fenêtre
L.CLOSE = "Fermer"
L.RELOAD_TITLE = "Recharger l'interface (/reload)"
L.RELOAD_TEXT = "Recharge l'interface du jeu, comme la commande /reload."
L.RELOAD_PENDING = "Un changement attend ce rechargement pour s'appliquer."
L.RELOAD_COMBAT = "Impossible pendant un combat : attendez la fin du combat."
L.PAGE_MODULES = "Modules"
L.PAGE_MODULES_TIP = "Activer ou couper les modules d'Hydre."
L.PAGE_SETTINGS = "Réglages"
L.PAGE_SETTINGS_TIP = "Réglages généraux d'Hydre : texte, fenêtre, minicarte."

-- Interrupteur
L.SWITCH_ON = "Activé"
L.SWITCH_OFF = "Désactivé"

-- Écran Modules
L.MODULES_COL_NAME = "Module"
L.MODULES_COL_STATE = "État"
L.MODULES_EMPTY = "Aucun module pour l'instant : ils arrivent avec les prochaines étapes."
L.MODULES_FOOTER = "Un module coupé ne charge rien et disparaît du menu. L'infobulle d'une rubrique donne toujours le mot clair."
L.MODULE_ERROR = "le module %s n'a pas pu démarrer : %s"
L.RELOAD_TAG = "/reload"
L.RELOAD_TAG_TITLE = "Rechargement nécessaire"
L.RELOAD_TAG_TEXT = "Activer ou couper ce module ne prend effet qu'après un rechargement de l'interface."
L.PENDING_ON = "%s sera activé au prochain rechargement de l'interface."
L.PENDING_OFF = "%s sera coupé au prochain rechargement de l'interface."
L.PENDING_HINT = "Pour recharger : la flèche marquée d'un point, en haut à droite (pas pendant un combat)."

-- Modules d'essai (mode développeur)
L.ESSAI_NAME = "Essai"
L.ESSAI_DESC = "Module de test : ajoute une rubrique et compte les changements de cible."
L.ESSAI_TIP = "Module d'essai (mode développeur)."
L.ESSAI_PAGE = "Le module d'essai est actif. Il sera retiré à l'étape 2."
L.ESSAI_COUNT = "Changements de cible depuis l'activation : %d"
L.ESSAI_RELOAD_NAME = "Essai /reload"
L.ESSAI_RELOAD_DESC = "Module de test qui ne s'applique qu'après un rechargement."
L.ESSAI_RELOAD_ON = "module « Essai /reload » chargé."

-- Écran Réglages
L.SET_DISPLAY = "Affichage"
L.SET_TEXT_SIZE = "Taille du texte"
L.SET_TEXT_SIZE_DESC = "Minimum 10, pour rester lisible quand l'interface du jeu est réduite."
L.SET_SCALE = "Échelle de la fenêtre"
L.SET_SCALE_DESC = "Taille de la fenêtre Hydre, indépendante de l'interface du jeu."
L.SET_WINDOW = "Fenêtre"
L.SET_LOCK = "Verrouiller la position"
L.SET_LOCK_DESC = "Empêche de déplacer la fenêtre par erreur."
L.SET_CENTER = "Remettre au centre"
L.SET_CENTER_DESC = "Si la fenêtre est sortie de l'écran."
L.SET_CENTER_BTN = "Recentrer"
L.SET_MINIMAP = "Minicarte"
L.SET_MINIMAP_BTN = "Bouton de minicarte"
L.SET_MINIMAP_DESC = "Clic : ouvrir ou fermer Hydre. Glisser : le déplacer autour de la minicarte."
L.SET_FOOTER = "Les réglages d'un module sont dans son propre écran, jamais ici."
L.PERCENT = "%d %%"

-- Bouton de minicarte
L.MINIMAP_TIP = "Clic : ouvrir ou fermer la fenêtre. Glisser : déplacer le bouton."

-- Thème
L.FONT_MISSING = "Police Inter introuvable : redémarrez complètement le jeu."

-- Aperçu du thème (mode développeur)
L.PREVIEW_TITLE = "Aperçu du thème"
L.PREVIEW_CLOSE = "Fermer"
L.PREVIEW_ICON_A = "A : icône du jeu"
L.PREVIEW_ICON_B = "B : planche des classes"
L.PREVIEW_INGAME = "En jeu"
L.PREVIEW_NAME = "Arsène Lupink"
L.PREVIEW_SECONDARY = "Voleur · niveau 13 · Forgefer · depuis 1 h 12"
L.PREVIEW_LABEL = "Trésor · 7 j"
L.PREVIEW_SAMPLE = "Texte : àâäçéèêëîïôöùûüÿ ÀÂÇÉÈÊÎÔÙÛ Œœ Ææ « guillemets » · • env. 12 min"
L.PREVIEW_STRONG = "Texte appuyé (Inter Medium)"
