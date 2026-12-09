-- HydreUI · Cadres d'unité : calculs sans cadre (testés hors du jeu, tools/tests/run_ui.lua) : couleur d'une unité,
-- couleur d'une ressource, ligne « 34 · Paladin », nombres « 2 480 ».
-- En combat, la vie et la ressource sont « secrètes » (relevé /hui vie, CLAUDE.md) : aucun calcul dessus, on les
-- passe telles quelles aux barres et aux textes.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme

local Logic = {}
UI.UnitFramesLogic = Logic

local function isSecret(v)
	return _G.issecretvalue and _G.issecretvalue(v) and true or false
end
Logic.IsSecret = isSecret

-- « 2480 » » « 2 480 ». Valeur secrète : mise en forme par le jeu (BreakUpLargeNumbers l'accepte, relevé 0.2.2).
function Logic.Number(v)
	if isSecret(v) then
		local B = _G.BreakUpLargeNumbers
		return B and B(v) or v
	end
	if type(v) ~= "number" then return "" end
	local s = tostring(math.floor(v + 0.5))
	local neg = s:sub(1, 1) == "-"
	if neg then s = s:sub(2) end
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	out = out:gsub("^ ", "")
	return (neg and "-" or "") .. out
end

-- Couleur d'une unité (nom, barre de vie, liseré de l'icône) : joueur » couleur de classe ; monstre déjà pris par
-- un autre » gris ; sinon selon son humeur : hostile (1 à 3) rouge adouci, neutre (4) or, amical (5+) vert.
function Logic.UnitColor(isPlayer, classFile, reaction, tapped)
	if isPlayer and classFile and T.classColors[classFile] then return classFile end
	if tapped then return "text3" end
	if type(reaction) ~= "number" then return "text" end
	if reaction <= 3 then return "loss" end
	if reaction == 4 then return "gold" end
	return "gain"
end

-- Couleur d'une ressource, par type du jeu (Enum.PowerType : 0 mana, 1 rage, 2 focalisation, 3 énergie).
local POWER = { [0] = "mana", [1] = "rage", [2] = "focus", [3] = "energy" }
function Logic.PowerColor(powerType)
	return POWER[powerType] or "mana"
end

-- Rang d'un monstre : texte et couleur (nil pour un monstre normal).
local RANK = {
	elite = { "UF_ELITE", "gold" },
	rareelite = { "UF_RAREELITE", "silver" },
	rare = { "UF_RARE", "silver" },
	worldboss = { "UF_BOSS", "gold" },
}

-- Ligne sous le nom : joueur « 34 · Paladin » ; monstre « Élite · 35 » (rang en couleur) ou « 33 · Bête ».
-- level : -1 ou nil » « ?? ».
function Logic.Info(isPlayer, level, className, classification, creatureType)
	local lvl = (type(level) == "number" and level > 0) and tostring(level) or L.UF_LEVEL_UNKNOWN
	if isPlayer then
		return className and (lvl .. " · " .. className) or lvl
	end
	local rank = RANK[classification or ""]
	if rank then
		return T:Wrap(L[rank[1]], rank[2]) .. " · " .. lvl
	end
	if type(creatureType) == "string" and creatureType ~= "" then
		return lvl .. " · " .. creatureType
	end
	return lvl
end

-- Points de combo montrés sur le cadre du joueur : voleur, ou druide en forme de félin (ressource : énergie).
function Logic.HasCombo(classFile, powerType)
	return classFile == "ROGUE" or (classFile == "DRUID" and powerType == 3)
end
