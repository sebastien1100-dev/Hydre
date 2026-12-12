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

-- Raid : taille du bloc de n groupes de 5 tuiles (w × h) ; une colonne par groupe, ou une ligne par groupe
function GL.RaidSize(groups, w, h, gap, rows)
	groups = math.max(1, groups)
	local across, down = groups * w + (groups - 1) * gap, 5 * h + 4 * gap
	if rows then return 5 * w + 4 * gap, groups * h + (groups - 1) * gap end
	return across, down
end

-- Raid : place du groupe n° i (1 à 8) dans le bloc
function GL.RaidGroupOffset(i, w, h, gap, rows)
	if rows then return 0, -(i - 1) * (h + gap) end
	return (i - 1) * (w + gap), 0
end

-- Vie manquante écrite sous le nom : « -1440 » ; rien quand la vie est pleine
function GL.MissingText(missing)
	if type(missing) ~= "number" or missing <= 0 then return "" end
	return "-" .. math.floor(missing + 0.5)
end

-- Débuffs d'un membre : groupes du conteneur d'effets du jeu. « important » : contrôles, puis de boss, puis
-- prioritaires (ceux que le jeu met en avant sur ses cadres de raid ; idée vue dans EllesmereUI), chacun sans les
-- précédents (jamais deux fois le même) ; « all » : tous. F : AuraUtil.AuraFilters du jeu (mots des filtres).
function GL.DebuffGroups(mode, F)
	F = F or {}
	local harm, cc = F.Harmful or "HARMFUL", F.CrowdControl
	if mode == "all" then return { { key = "all", filter = harm } } end
	local list = {}
	local notCC = ""
	if cc then
		list[#list + 1] = { key = "cc", filter = harm .. "|" .. cc }
		notCC = "|!" .. cc
	end
	list[#list + 1] = { key = "boss", filter = harm .. notCC, cand = { isBossAura = true } }
	list[#list + 1] = { key = "prio", filter = harm .. notCC, cand = { isBossAura = false, isPriorityAura = true } }
	return list
end
