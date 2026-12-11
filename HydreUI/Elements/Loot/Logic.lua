-- HydreUI · Jets de butin : calculs sans interface (choix de chacun, comptes, ordre, barre du temps, historique),
-- testés hors du jeu (tools/tests/run_ui.lua).
local UI = _G.HydreUI

local LL = {}
UI.LootLogic = LL

-- Choix d'un jet (RollOnLoot) » genre ; 4 (transmogrification) n'existe pas sur Forever.
LL.KIND_OF_TYPE = { [0] = "pass", [1] = "need", [2] = "greed", [3] = "de" }
LL.TYPE_OF_KIND = { pass = 0, need = 1, greed = 2, de = 3 }

-- États de l'historique du jeu (Enum.EncounterLootDropRollState, lu par son nom) » genre ; pas encore choisi : « wait ».
local BY_NAME = { NeedMainSpec = "need", NeedOffSpec = "need", Greed = "greed", Disenchant = "de", Pass = "pass",
	NoRoll = "wait", Transmog = "greed" }
function LL.StateKinds(enum)
	local out = {}
	for name, value in pairs(enum or {}) do
		if BY_NAME[name] then out[value] = BY_NAME[name] end
	end
	return out
end

-- Combien ont choisi quoi : { need, greed, de, pass }
function LL.Counts(rollers)
	local c = { need = 0, greed = 0, de = 0, pass = 0 }
	for _, r in ipairs(rollers or {}) do
		if c[r.kind] then c[r.kind] = c[r.kind] + 1 end
	end
	return c
end

-- Ordre de l'infobulle : le gagnant, puis Besoin, Cupidité, Désenchanter, Passer, pas encore choisi ; le plus gros
-- dé d'abord, puis le nom.
local RANK = { need = 1, greed = 2, de = 3, pass = 4, wait = 5 }
function LL.Sort(rollers)
	table.sort(rollers, function(a, b)
		if (a.won and true or false) ~= (b.won and true or false) then return a.won and true or false end
		local ra, rb = RANK[a.kind] or 6, RANK[b.kind] or 6
		if ra ~= rb then return ra < rb end
		if (a.roll or 0) ~= (b.roll or 0) then return (a.roll or 0) > (b.roll or 0) end
		return (a.name or "") < (b.name or "")
	end)
	return rollers
end

-- Couleur de la barre du temps restant : turquoise, puis or sous la moitié, puis rouge sous le cinquième.
function LL.BarColor(frac)
	if not frac or frac > 0.5 then return "accent" end
	if frac > 0.2 then return "gold" end
	return "loss"
end

-- Ajoute un objet fini à l'historique (le plus récent en tête), au plus max.
function LL.Push(list, entry, max)
	table.insert(list, 1, entry)
	while #list > max do list[#list] = nil end
	return list
end

-- N° d'objet d'un lien (« |Hitem:1234:... »), pour relier un jet à sa ligne de l'historique du jeu.
function LL.ItemID(link)
	if type(link) ~= "string" then return nil end
	return tonumber(link:match("|Hitem:(%d+)"))
end
