-- HydreUI · Infobulles : calculs sans cadre (testés hors du jeu, tools/tests/run_ui.lua) : couleur d'une unité, ligne
-- « Niveau 60 · Humain · Paladin », coin d'où l'infobulle grandit.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme

local TL = {}
UI.TooltipsLogic = TL

-- Couleur du nom : joueur » couleur de classe adoucie ; monstre déjà pris par un autre » gris ; sinon selon son
-- attitude : hostile rouge adouci, neutre or, amical vert.
function TL.Color(isPlayer, classFile, reaction, tapped)
	if isPlayer and classFile and T.classColors[classFile] then return classFile end
	if tapped then return "text3" end
	if type(reaction) ~= "number" then return "text" end
	if reaction <= 3 then return "loss" end
	if reaction == 4 then return "gold" end
	return "gain"
end

local RANK = { elite = "UF_ELITE", rareelite = "UF_RAREELITE", rare = "UF_RARE", worldboss = "UF_BOSS" }

-- Ligne d'infos : joueur « Niveau 60 · Humain · Paladin » ; monstre « Niveau 58 · Élite · Élémentaire ».
-- level : -1 ou nil » « ?? » ; les morceaux absents sont laissés de côté.
function TL.UnitLine(isPlayer, level, race, className, classification, creatureType)
	local parts = { L.TT_LEVEL:format((type(level) == "number" and level > 0) and tostring(level) or L.UF_LEVEL_UNKNOWN) }
	local function add(v)
		if type(v) == "string" and v ~= "" then parts[#parts + 1] = v end
	end
	if isPlayer then
		add(race)
		add(className)
	else
		add(RANK[classification or ""] and L[RANK[classification]])
		add(creatureType)
	end
	return table.concat(parts, " · ")
end

-- Coin de l'infobulle accroché à sa place : celui le plus près du bord de l'écran (elle grandit vers le milieu).
function TL.Corner(x, y, w, h)
	local v = (y and y > h / 2) and "TOP" or "BOTTOM"
	local hz = (x and x > w / 2) and "RIGHT" or "LEFT"
	return v .. hz
end
