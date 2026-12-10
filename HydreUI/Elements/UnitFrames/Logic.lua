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

-- Rang d'un monstre : texte, couleur et icône (nil pour un monstre normal).
local RANK = {
	elite = { "UF_ELITE", "gold", "star" },
	rareelite = { "UF_RAREELITE", "silver", "star" },
	rare = { "UF_RARE", "silver", "diamond" },
	worldboss = { "UF_BOSS", "gold", "crown" },
}

-- Réglages d'une barre d'incantation (0.9.9, un par barre : player, target, focus) : montrée, hauteur, icône du
-- sort ; première lecture : reprend « Les tiennes » et « Cible et focalisation » de 0.9.8.
function Logic.CastSet(s, unit)
	s.casts = s.casts or {}
	local c = s.casts[unit]
	if not c then
		local show
		if unit == "player" then show = s.castPlayer ~= false else show = s.castUnits ~= false end
		c = { show = show, height = 8, icon = true }
		s.casts[unit] = c
	end
	return c
end

-- Temps restant d'une incantation (0.9.8) : « 1.4 s », virgule en français (« 1,4 s ») ; jamais négatif.
function Logic.CastTime(sec, comma)
	local s = string.format("%.1f s", math.max(0, sec or 0))
	return comma and (s:gsub("%.", ",")) or s
end

-- Pastille de rang sur le portrait (0.9.3, docs/maquette-ui-cible-rang.png, B) : icône (clé de T.tex), couleur,
-- mot de l'infobulle ; nil pour un monstre normal ou un joueur.
function Logic.Rank(classification)
	local r = RANK[classification or ""]
	if not r then return nil end
	return r[3], r[2], L[r[1]]
end

-- Ligne d'infos (0.8.9, demande du joueur) : joueur « Paladin lvl. 34 » ; monstre « Élite lvl. 35 » (rang en
-- couleur) ou « Bête lvl. 33 ».
-- level : -1 ou nil » « ?? ». noRank : sans le rang (réglage « Élite, rare, boss » coupé, 0.9.0).
function Logic.Info(isPlayer, level, className, classification, creatureType, noRank)
	local lvl = L.UF_LVL:format((type(level) == "number" and level > 0) and tostring(level) or L.UF_LEVEL_UNKNOWN)
	if isPlayer then
		return className and (className .. " " .. lvl) or lvl
	end
	local rank = not noRank and RANK[classification or ""]
	if rank then
		return T:Wrap(L[rank[1]], rank[2]) .. " " .. lvl
	end
	if type(creatureType) == "string" and creatureType ~= "" then
		return creatureType .. " " .. lvl
	end
	return lvl
end

-- Textes d'un cadre (0.8.7) : s.texts[unité], créé à la première lecture depuis les réglages communs d'avant
-- (0.8.2 à 0.8.6) ; petits cadres (sa cible, familier) : nom 2 points plus petit, 8 au moins.
function Logic.TextSet(s, unit)
	s.texts = s.texts or {}
	local t = s.texts[unit]
	if not t then
		local small = unit == "targettarget" or unit == "pet" or unit == "focus"
		local name = s.nameSize or 12
		t = {
			namePos = s.namePos or "above", nameSize = small and math.max(8, name - 2) or name,
			infoPos = s.infoPos or "after", infoSize = s.infoSize or 10,
			valuePos = s.valuePos or "above", valueSize = s.valueSize or 10,
		}
		s.texts[unit] = t
	end
	-- infos « après le nom » (avant 0.8.9) : à la même place que le nom, qu'elles suivent
	if t.infoPos == "after" then t.infoPos = t.namePos end
	t.font = t.font or "inter" -- police (0.8.11, T.fontChoices)
	-- texte de la ressource (0.11.0, docs/maquette-ui-ressource-texte.png) : montré sur toi et ta cible au départ
	if t.powerShow == nil then t.powerShow = unit == "player" or unit == "target" end
	t.powerFormat = t.powerFormat or "value" -- value (820), both (820 / 1 000), percent (82 %)
	t.powerPos = t.powerPos or "end"         -- inside (dans la barre), end (au bout), below (dessous)
	t.powerSize = t.powerSize or 10
	return t
end

-- Icônes de groupe (0.12.0, docs/maquette-ui-icones-groupe.png, A) : rôle du jeu » clé de T.tex et mot de
-- l'infobulle ; nil sans rôle (« NONE », hors groupe).
local ROLES = { TANK = { "roleTank", "UF_ROLE_TANK" }, HEALER = { "roleHeal", "UF_ROLE_HEAL" },
	DAMAGER = { "roleDps", "UF_ROLE_DPS" } }
function Logic.Role(role)
	local r = ROLES[role or ""]
	if not r then return nil end
	return r[1], L.UF_ROLE:format(L[r[2]])
end

-- Marque de raid n° 1 à 8 (étoile... crâne) : coordonnées dans la texture du jeu (grille 4 x 4 de quarts) et mot de
-- l'infobulle ; nil hors de 1 à 8.
function Logic.RaidMark(i)
	if type(i) ~= "number" or i < 1 or i > 8 or i ~= math.floor(i) then return nil end
	local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
	return col / 4, (col + 1) / 4, row / 4, (row + 1) / 4, L.UF_MARK:format(L["UF_MARK_" .. i])
end

-- Menace (0.13.0, docs/maquette-ui-menace.png, A) : niveau du jeu (0 à 3) » couleur et mot ; nil sous 1.
local THREAT = { { "gold", "UF_THREAT_1" }, { "threat", "UF_THREAT_2" }, { "loss", "UF_THREAT_3" } }
function Logic.Threat(level)
	local t = type(level) == "number" and THREAT[level]
	if not t then return nil end
	return t[1], L[t[2]]
end

-- Pourcentage de menace : « 87 % » (arrondi en dessous, entre 0 et 100).
function Logic.ThreatPercent(p)
	if type(p) ~= "number" then return nil end
	return L.UF_PERCENT:format(math.max(0, math.min(100, math.floor(p))))
end

-- Points de combo montrés sur le cadre du joueur : voleur, ou druide en forme de félin (ressource : énergie).
function Logic.HasCombo(classFile, powerType)
	return classFile == "ROGUE" or (classFile == "DRUID" and powerType == 3)
end
