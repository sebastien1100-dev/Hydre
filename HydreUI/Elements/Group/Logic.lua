-- HydreUI · Cadres de groupe : calculs sans interface (couleurs, rôle, place des barres), testés hors du jeu
-- (tools/tests/run_ui.lua).
local UI = _G.HydreUI

local GL = {}
UI.GroupLogic = GL

-- Couleur de la ressource (UnitPowerType) » nom de la palette ; inconnue : mana
local POWER = { [0] = "mana", [1] = "rage", [2] = "focus", [3] = "energy" }
function GL.PowerColor(pType)
	return POWER[pType] or "mana"
end

-- Rôle du jeu » texture du thème (rien pour « NONE »)
local ROLE = { TANK = "roleTank", HEALER = "roleHeal", DAMAGER = "roleDps" }
function GL.RoleTexture(role)
	return ROLE[role]
end

-- Vie en fond : couleur de classe assombrie
GL.DARK = 0.42
function GL.Dark(r, g, b)
	return r * GL.DARK, g * GL.DARK, b * GL.DARK
end

-- Taille du cadre qui porte n barres (pour le mode édition) : en colonne ou en ligne
function GL.Size(n, w, h, gap, row)
	n = math.max(1, n)
	if row then return n * w + (n - 1) * gap, h end
	return w, n * h + (n - 1) * gap
end

-- Bouts du réglage « Disposition » pour l'en-tête du jeu : point d'accroche et décalage entre deux barres
function GL.Flow(row, gap)
	if row then return "LEFT", gap, 0 end
	return "TOP", 0, -gap
end

-- Familier » unité de son maître (pour la couleur de classe) : pet » player, partypet2 » party2
function GL.Owner(unit)
	if unit == "pet" then return "player" end
	local kind, n = tostring(unit):match("^(%a+)pet(%d+)$")
	if kind then return kind .. n end
	return unit
end
