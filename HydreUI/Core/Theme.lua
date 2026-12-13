-- HydreUI : thème (palette, polices, petites capitales, textures), le même que celui d'Hydre (CLAUDE.md, direction
-- artistique), en copie : HydreUI n'a jamais besoin d'Hydre. Textures : tools/make_textures.py (UI_SHARED).
local UI = _G.HydreUI

local floor, max = math.floor, math.max
local STANDARD_TEXT_FONT = _G.STANDARD_TEXT_FONT

local T = {}
UI.Theme = T

local MEDIA = "Interface\\AddOns\\HydreUI\\Media\\"

---------------------------------------------------------------------------
-- Palette (docs/maquette-ui-cadres-reglages.png). L'accent est réservé : logo, rubrique active, états « prêt »,
-- interrupteurs et curseurs, boutons principaux.
---------------------------------------------------------------------------
local PALETTE = {
	bg     = "1a1b1d", -- fond de la fenêtre
	line   = "242427", -- traits
	line2  = "292a2e",
	tile   = "252629", -- fond d'une case
	white  = "ffffff", -- rubrique active
	text   = "d9dbe0",
	text2  = "8e9097", -- texte secondaire, étiquettes
	text3  = "7a7c83",
	label  = "696b72", -- gris : liseré des infobulles, piste de l'interrupteur coupé
	accent = "8fdcd2", -- turquoise d'eau
	gold   = "f3d98b", -- élite, monstre neutre
	silver = "d5d9df", -- rare
	gain   = "a8e0b4", -- personnage ou monstre amical
	loss   = "f19a9a", -- monstre hostile, vie basse, en combat
	track  = "141517", -- fond des barres des cadres d'unité
	barDark = "4a4c53", -- barres de vie « sombre » (réglage Couleur de la vie, HydreUI 0.8.1)
	-- ressources des cadres d'unité (adoucies)
	mana   = "3d6fe0", -- bleu roi (0.9.11, choix du joueur) : plus foncé que toutes les classes, pastel ; avant 8fb8f0
	rage   = "f2a27e",
	energy = "f6e7a1",
	focus  = "ffc89a",
	combo  = "f2a46b", -- points de combo
	enchant = "c6b8f5", -- enchantement d'arme (liseré, Buffs et débuffs, 0.15.0)
	threat = "f2b27e", -- menace : tu l'as, de justesse (orange adouci ; or puis rouge adouci autour, 0.13.0)
	copper = "e6b596", -- pièce de cuivre (sacs, 0.24.0)
	-- qualités des objets, adoucies (les mêmes que dans Hydre : q0 médiocre, q1 commun, q2 inhabituel, q3 rare,
	-- q4 épique, q5 légendaire, q6 artefact, q7 héritage)
	q0 = "8e9097", q1 = "d9dbe0", q2 = "b9e4a0", q3 = "9cc8f5", q4 = "c6b8f5", q5 = "ffc89a", q6 = "e8cfae", q7 = "a6e3e9",
}

-- Couleurs de classe adoucies (les mêmes que dans Hydre), par nom de classe du jeu.
local CLASS = {
	WARRIOR = "e8cfae",
	PALADIN = "f6b8d1",
	HUNTER  = "c7e3a3",
	ROGUE   = "f4eca0",
	PRIEST  = "ece9e2",
	SHAMAN  = "9cc8f5",
	MAGE    = "a6e3e9",
	WARLOCK = "c6b8f5",
	DRUID   = "ffa95e",
}

local function toColor(hex)
	return {
		r = tonumber(hex:sub(1, 2), 16) / 255,
		g = tonumber(hex:sub(3, 4), 16) / 255,
		b = tonumber(hex:sub(5, 6), 16) / 255,
		hex = hex,
	}
end

T.colors, T.classColors = {}, {}
for name, hex in pairs(PALETTE) do T.colors[name] = toColor(hex) end
for class, hex in pairs(CLASS) do T.classColors[class] = toColor(hex) end

-- Couleur par nom de la palette ou nom de classe ; texte normal si inconnue.
function T:Color(name)
	return self.colors[name] or self.classColors[name] or self.colors.text
end

function T:RGB(name)
	local c = self:Color(name)
	return c.r, c.g, c.b
end

-- Texte coloré pour le chat : T:Wrap("HydreUI", "accent")
function T:Wrap(text, name)
	return "|cff" .. self:Color(name).hex .. tostring(text) .. "|r"
end

T.tex = {
	logo   = MEDIA .. "Textures\\LogoTint64", -- logo en blanc, teinté de l'accent
	dot    = MEDIA .. "Textures\\Dot32",
	swords = MEDIA .. "Textures\\Swords32",   -- épées croisées : en combat (cadre du joueur)
	pill   = MEDIA .. "Textures\\Pill64",     -- 64 x 32 : piste d'interrupteur
	check  = MEDIA .. "Textures\\Check32",
	dash   = MEDIA .. "Textures\\Dash32",
	close  = MEDIA .. "Textures\\Close32",
	reload = MEDIA .. "Textures\\Reload32",
	roundMask = MEDIA .. "Textures\\RoundMask64", -- coins arrondis (tuile du logo)
	iconMask = "Interface\\Buttons\\WHITE8X8", -- icônes : carrés nets partout (demande du joueur, HydreUI 0.45.1)
	glow   = MEDIA .. "Textures\\Glow128",      -- lueur douce autour d'une icône
	puzzle = MEDIA .. "Textures\\Puzzle32",     -- pièce de puzzle : Éléments (bas du menu)
	gear   = MEDIA .. "Textures\\Gear32",       -- roue dentée : Réglages (bas du menu)
	plain  = "Interface\\Buttons\\WHITE8X8",    -- texture « Plate » des barres (blanche, teintée)
	barEdge = MEDIA .. "Textures\\BarEdge",     -- « Bord liquide » : lueur au bout de la partie remplie
	star    = MEDIA .. "Textures\\Star32",      -- rang de la cible : élite, rare élite (0.9.3)
	diamond = MEDIA .. "Textures\\Diamond32",   -- rare
	crown   = MEDIA .. "Textures\\Crown32",     -- boss
	flag    = MEDIA .. "Textures\\Flag32",      -- chef du groupe (0.12.0)
	shield  = MEDIA .. "Textures\\Shield32",    -- JcJ activé
	roleTank = MEDIA .. "Textures\\RoleTank32", -- rôle : tank, soigneur, dégâts
	roleHeal = MEDIA .. "Textures\\RoleHeal32",
	roleDps  = MEDIA .. "Textures\\RoleDps32",
	plug    = MEDIA .. "Textures\\Plug32",      -- joueur déconnecté (0.14.0)
	skull   = MEDIA .. "Textures\\Skull32",     -- mort
	ghost   = MEDIA .. "Textures\\Ghost32",     -- fantôme
	mail    = MEDIA .. "Textures\\MicroMail32", -- minicarte : courrier, suivi, file d'attente, tiroir des addons
	track   = MEDIA .. "Textures\\Search32",
	eye     = MEDIA .. "Textures\\Eye32",
	drawer  = MEDIA .. "Textures\\Drawer32",
	raidMarks = "Interface\\TargetingFrame\\UI-RaidTargetingIcons", -- marques de raid du jeu (grille 4 x 4)
	coin    = MEDIA .. "Textures\\Coin64",      -- pièce (comme Hydre), teintée or, argent, cuivre (sacs, 0.24.0)
	grid    = MEDIA .. "Textures\\Grid32",      -- grille : sacs en vrac ou par catégories
	tidy    = MEDIA .. "Textures\\MicroTidy32", -- trier les sacs (comme le Rangement d'Hydre, 0.24.1)
	copy    = MEDIA .. "Textures\\Copy32",      -- discussion : copier, revenir en bas (0.26.0)
	bottom  = MEDIA .. "Textures\\Bottom32",
	ring    = MEDIA .. "Textures\\Ring64",      -- anneau : quête suivie sur la carte
	tail    = MEDIA .. "Textures\\Tail32",      -- bulles de discussion : pointe (fond) et son liseré (0.31.0)
	tailEdge = MEDIA .. "Textures\\TailEdge32",
	chevron = MEDIA .. "Textures\\Chevron32",   -- suivi des quêtes : zone repliée (pointe à droite) ou dépliée (0.28.0)
	shadow  = MEDIA .. "Textures\\Shadow64",    -- ombre portée des cadres d'unité (0.9.12, découpée en 9)
}

-- Textures des barres (docs/maquette-ui-cadres-reglages.png), dans l'ordre du menu ; blanches, teintées en jeu par
-- la couleur de la barre. « Bord liquide » : texture plate et lueur (T.tex.barEdge) au bout de la partie remplie.
T.barTextures = {
	{ key = "flat",     file = T.tex.plain },
	{ key = "gradient", file = MEDIA .. "Textures\\BarGradient" },
	{ key = "glass",    file = MEDIA .. "Textures\\BarGlass" },
	{ key = "satin",    file = MEDIA .. "Textures\\BarSatin" },
	{ key = "stripes",  file = MEDIA .. "Textures\\BarStripes" },
	{ key = "grain",    file = MEDIA .. "Textures\\BarGrain" },
	{ key = "scales",   file = MEDIA .. "Textures\\BarScales" },
	{ key = "liquid",   file = T.tex.plain, edge = true },
}

-- Texture d'une clé (« flat » si inconnue).
function T:BarTexture(key)
	for _, t in ipairs(self.barTextures) do
		if t.key == key then return t end
	end
	return self.barTextures[1]
end

---------------------------------------------------------------------------
-- Polices (Inter, licence OFL : Media/Fonts/OFL.txt) et tailles : un rôle = une police, une part de la taille de
-- base, une couleur par défaut.
---------------------------------------------------------------------------
T.fonts = {
	light   = MEDIA .. "Fonts\\Inter-Light.ttf",
	regular = MEDIA .. "Fonts\\Inter-Regular.ttf",
	medium  = MEDIA .. "Fonts\\Inter-Medium.ttf",
}

-- Polices au choix pour les textes des cadres d'unité (0.8.11) : Inter (fournie) et des polices du jeu, lues dans le
-- client (jamais copiées). Clé inconnue : Inter.
T.fontChoices = {
	{ key = "inter", file = T.fonts.regular },
	{ key = "interlight", file = T.fonts.light },
	{ key = "intermedium", file = T.fonts.medium },
	{ key = "friz", file = "Fonts\\FRIZQT__.TTF" },
	{ key = "arial", file = "Fonts\\ARIALN.TTF" },
	{ key = "skurri", file = "Fonts\\skurri.ttf" },
	{ key = "morpheus", file = "Fonts\\MORPHEUS.TTF" },
}

function T:FontFile(key)
	for _, f in ipairs(self.fontChoices) do
		if f.key == key then return f.file end
	end
	return nil
end

T.BASE_SIZE = 12
local SIZE_FLOOR = 8

T.roles = {
	label  = { font = "regular", k = 0.75, color = "text2" }, -- « B A R R E S »
	small  = { font = "regular", k = 0.9,  color = "text2" }, -- explication sous un réglage
	text   = { font = "regular", k = 1,    color = "text" },
	menu   = { font = "regular", k = 1.05, color = "text2" },
	name   = { font = "regular", k = 1.15, color = "text" },  -- titre d'un réglage
	title  = { font = "light",   k = 1.6,  color = "text" },  -- titre de la rubrique
	strong = { font = "medium",  k = 1,    color = "text" },
	unitName  = { font = "regular", k = 1.0,  color = "text" },  -- nom sur un cadre d'unité
	unitInfo  = { font = "regular", k = 0.8,  color = "text2" }, -- « 34 · Paladin »
	unitValue = { font = "regular", k = 0.85, color = "text" },  -- « 2 480 / 2 900 »
}

function T:Size(role)
	local r = self.roles[role] or self.roles.text
	return max(SIZE_FLOOR, floor(self.BASE_SIZE * r.k + 0.5))
end

-- Police d'un rôle à une taille donnée (en points), sans toucher à la couleur : tailles réglées par le joueur.
-- fontKey : une police de T.fontChoices à la place de celle du rôle.
-- flags : « OUTLINE » (contour sombre) ou rien.
function T:SetFontSize(fs, role, size, fontKey, flags)
	local r = self.roles[role] or self.roles.text
	local file = (fontKey and self:FontFile(fontKey)) or self.fonts[r.font]
	if not fs:SetFont(file, size, flags or "") then fs:SetFont(STANDARD_TEXT_FONT, size, flags or "") end
end

-- Habille un FontString : T:Apply(fs, "small") ou T:Apply(fs, "name", "accent")
function T:Apply(fs, role, colorName)
	local r = self.roles[role] or self.roles.text
	local size = self:Size(role)
	if not fs:SetFont(self.fonts[r.font], size, "") then
		fs:SetFont(STANDARD_TEXT_FONT, size, "") -- police absente (ajoutée sans redémarrer le jeu) : celle du jeu
	end
	fs:SetShadowOffset(0, 0) -- style plat
	fs:SetTextColor(self:RGB(colorName or r.color))
	return fs
end

---------------------------------------------------------------------------
-- Petites capitales espacées : « Barres » » « B A R R E S ». string.upper ne connaît pas les lettres accentuées.
---------------------------------------------------------------------------
local UPPER = {
	["à"] = "À", ["â"] = "Â", ["ä"] = "Ä", ["æ"] = "Æ", ["ç"] = "Ç",
	["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["ë"] = "Ë",
	["î"] = "Î", ["ï"] = "Ï", ["ô"] = "Ô", ["ö"] = "Ö", ["œ"] = "Œ",
	["ù"] = "Ù", ["û"] = "Û", ["ü"] = "Ü", ["ÿ"] = "Ÿ",
}

function T:Upper(text)
	return (text:gsub("[\192-\244][\128-\191]*", UPPER):upper())
end

function T:Spaced(text)
	local out, n = {}, 0
	for ch in text:gmatch("[%z\1-\127\192-\244][\128-\191]*") do
		n = n + 1
		out[n] = ch
	end
	return table.concat(out, " ")
end

function T:SmallCaps(text)
	return self:Spaced(self:Upper(text))
end
