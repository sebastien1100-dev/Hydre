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
-- flt (filtre du joueur, 0.44.0) : { add = { [n°] = true }, del = { [n°] = true } } : les ajoutés d'abord (toujours
-- montrés), puis les autres groupes sans les ajoutés ni les retirés (excludeSpellIDs).
local function empty(set) return next(set or {}) == nil end

local function minus(a, b)
	local out = {}
	for id in pairs(a or {}) do
		if not (b and b[id]) then out[id] = true end
	end
	return out
end

local function union(a, b)
	local out = {}
	for id in pairs(a or {}) do out[id] = true end
	for id in pairs(b or {}) do out[id] = true end
	return out
end

function GL.DebuffGroups(mode, F, flt)
	F = F or {}
	flt = flt or {}
	local harm, cc = F.Harmful or "HARMFUL", F.CrowdControl
	local list = {}
	local added = minus(flt.add, flt.del)
	if not empty(added) then list[#list + 1] = { key = "added", filter = harm, cand = { includeSpellIDs = added } } end
	local out = union(flt.add, flt.del)
	local function cand(c)
		if empty(out) then return c end
		c = c or {}
		c.excludeSpellIDs = out
		return c
	end
	if mode == "all" then
		list[#list + 1] = { key = "all", filter = harm, cand = cand(nil) }
		return list
	end
	local notCC = ""
	if cc then
		list[#list + 1] = { key = "cc", filter = harm .. "|" .. cc, cand = cand(nil) }
		notCC = "|!" .. cc
	end
	list[#list + 1] = { key = "boss", filter = harm .. notCC, cand = cand({ isBossAura = true }) }
	list[#list + 1] = { key = "prio", filter = harm .. notCC, cand = cand({ isBossAura = false, isPriorityAura = true }) }
	return list
end

-- Soins sur la durée et défensifs (docs/maquette-ui-groupe-soins.png) : le jeu ne marque aucun défensif sur Forever
-- (relevé /hui defensifs, 0.41.2) ; notre propre liste de n° de sorts, tous rangs, passée au conteneur d'effets du
-- jeu (includeSpellIDs), qui la suit aussi en combat. N° vérifiés en jeu : bénédiction de protection 5599.
GL.HOTS = {
	139, 6074, 6075, 6076, 6077, 6078, 10927, 10928, 10929, 25315, 25221, 25222, -- rénovation
	17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901, 25217, 25218, -- mot de pouvoir : bouclier
	41635, -- prière de guérison
	774, 1058, 1430, 2090, 2091, 3627, 8910, 9839, 9840, 9841, 25299, 26981, 26982, -- récupération
	8936, 8938, 8939, 8940, 8941, 9750, 9856, 9857, 9858, 26980, -- rétablissement
	33763, -- fleur de vie
	974, 32593, 32594, -- bouclier de terre
}
GL.DEFENSIVES = {
	642, 1020, -- bouclier divin
	498, 5573, -- protection divine
	1022, 5599, 10278, -- bénédiction de protection
	871, -- mur protecteur
	12976, -- dernier rempart
	5277, 26669, -- évasion
	31224, -- cape d'ombre
	11958, 45438, -- bloc de glace
	22812, -- écorce
	19263, -- dissuasion
	33206, -- suppression de la douleur
}

-- Liste » ensemble { [n°] = true } (forme attendue par includeSpellIDs)
function GL.SpellSet(list)
	local set = {}
	for _, id in ipairs(list) do set[id] = true end
	return set
end

-- Groupe du conteneur : « hots » (tes soins ; ceux des autres soigneurs aussi si others), « def » (défensifs)
-- flt : filtre du joueur (voir DebuffGroups) : ses ajoutés en plus de la liste de base, ses retirés en moins
function GL.BuffGroups(kind, others, F, flt)
	F = F or {}
	flt = flt or {}
	local help = F.Helpful or "HELPFUL"
	local ids = minus(union(GL.SpellSet(kind == "def" and GL.DEFENSIVES or GL.HOTS), flt.add), flt.del)
	if kind == "def" then
		return { { key = "def", filter = help, cand = { includeSpellIDs = ids } } }
	end
	local filter = others and help or (help .. "|" .. (F.Player or "PLAYER"))
	return { { key = "hots", filter = filter, cand = { includeSpellIDs = ids } } }
end

-- Nom de sort tapé par le joueur » clé de comparaison : espaces du bout retirés, minuscules (majuscules accentuées
-- du français comprises : « Écorce » = « écorce »)
local ACCENT = { ["É"] = "é", ["È"] = "è", ["Ê"] = "ê", ["À"] = "à", ["Â"] = "â", ["Î"] = "î", ["Ô"] = "ô",
	["Û"] = "û", ["Ç"] = "ç", ["Ë"] = "ë", ["Ï"] = "ï" }
function GL.NormName(s)
	if type(s) ~= "string" then return "" end
	s = s:gsub("\194\160", " ") -- espace insécable (« Mot de pouvoir : Bouclier »)
	s = s:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " "):lower()
	for up, low in pairs(ACCENT) do s = s:gsub(up, low) end
	return s
end
