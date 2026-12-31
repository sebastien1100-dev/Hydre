-- Hydre : thème (palette, polices, tailles du texte, petites capitales, textures).
local Hydre = _G.Hydre

local floor, max, min = math.floor, math.max, math.min
local STANDARD_TEXT_FONT = _G.STANDARD_TEXT_FONT

local T = {}
Hydre.Theme = T

local MEDIA = "Interface\\AddOns\\Hydre\\Media\\"

---------------------------------------------------------------------------
-- Palette (docs/maquette-reference.png). L'accent est réservé : logo, rubrique active,
-- états « prêt / plein », boutons principaux.
---------------------------------------------------------------------------
local PALETTE = {
	bg      = "1a1b1d", -- fond de la fenêtre
	outer   = "060607", -- autour de la fenêtre
	line    = "242427", -- traits
	line2   = "292a2e",
	tile    = "252629", -- fond d'une icône vide
	white   = "ffffff", -- rubrique active
	text    = "d9dbe0",
	text2   = "8e9097", -- texte secondaire
	text3   = "7a7c83",
	label   = "696b72", -- étiquettes en petites capitales
	accent  = "8fdcd2", -- turquoise d'eau
	pclass  = "8fdcd2", -- remplacé par la couleur de classe du perso en jeu (T:ApplyAccent, 0.7.119)
	hydre   = "8fdcd2", -- le même, jamais remplacé par la couleur de classe (pastille « Hydre » du curseur)
	gold    = "f3d98b",
	silver  = "d5d9df",
	copper  = "e6b596",
	gain    = "a8e0b4",
	loss    = "f19a9a", -- or perdu (rouge adouci, comme les quêtes rouges)
	daily   = "c6b8f5",
	rested  = "8fbcf2", -- XP de repos : bleu, comme dans le jeu (0.7.161)
	-- qualités des objets, adoucies (q0 médiocre, q1 commun, q2 inhabituel, q3 rare, q4 épique, q5 légendaire,
	-- q6 artefact, q7 héritage)
	q0      = "8e9097",
	q1      = "d9dbe0",
	q2      = "b9e4a0",
	q3      = "9cc8f5",
	q4      = "c6b8f5",
	q5      = "ffc89a",
	q6      = "e8cfae",
	q7      = "a6e3e9",
	diff0   = "f2a46b", -- recette orange (fait monter à coup sûr) ; jaune = gold, vert = gain, gris = text3
	diff4   = "f19a9a", -- quête rouge (5 niveaux ou plus au-dessus du perso, module Quêtes)
}

-- Couleurs de classe adoucies, par nom de classe du jeu (classFile).
local CLASS = {
	WARRIOR = "e8cfae",
	PALADIN = "f6b8d1",
	HUNTER  = "c7e3a3",
	ROGUE   = "f4eca0",
	PRIEST  = "ece9e2",
	SHAMAN  = "9cc8f5",
	MAGE    = "a6e3e9",
	WARLOCK = "c6b8f5",
	DRUID   = "ffa95e", -- 0.6.4 : plus orange (avant ffc89a, on aurait dit du marron, demande du joueur)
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

-- Couleur d'Hydre : la couleur de classe du perso en jeu, pour tout le monde (0.7.132, demande du joueur ; avant, un
-- réglage, 0.7.46) ; turquoise si la classe n'est pas encore connue. Appliquée au chargement, avant que les cadres
-- soient créés. « pclass » : la même (fenêtres en parchemin, 0.7.119).
function T:ApplyAccent()
	local ok, _, cls = pcall(_G.UnitClass, "player")
	local own = ok and type(cls) == "string" and self.classColors[cls] or nil
	self.colors.accent = toColor(own and own.hex or PALETTE.accent)
	self.colors.pclass = self.colors.accent
end

-- Couleur par nom de la palette ou nom de classe ; texte normal si inconnue.
function T:Color(name)
	return self.colors[name] or self.classColors[name] or self.colors.text
end

function T:RGB(name)
	local c = self:Color(name)
	return c.r, c.g, c.b
end

-- Léger creux sur le parchemin (0.7.138) : noir à peine posé, le grain se voit dessous ; à la place des fonds gris
-- pleins (cases, aperçus, survol d'une ligne). bg:SetColorTexture(T:Hollow()) ; a : plus ou moins marqué.
function T:Hollow(a)
	return 0, 0, 0, a or 0.25
end

-- Logo à la couleur d'Hydre (turquoise, ou couleur de classe : demande du joueur, 0.7.49) :
-- T:SetLogo(texture, "logo64") ; noms : logo128, logo64, logo32, necks.
local LOGO_TINT = { logo128 = "logoTint128", logo64 = "logoTint64", logo32 = "logoTint32", necks = "necksTint" }
function T:SetLogo(tex, name, color)
	tex:SetTexture(self.tex[LOGO_TINT[name] or "logoTint64"])
	tex:SetVertexColor(self:RGB(color or "accent"))
end

-- Couleur de qualité d'un objet (« q0 » à « q7 », « q1 » si inconnue) : T:ItemColor(n°) (0.7.126)
function T:ItemColor(id)
	local CI = _G.C_Item
	if not (id and CI and CI.GetItemQualityByID) then return "q1" end
	local ok, q = pcall(CI.GetItemQualityByID, id)
	if ok and type(q) == "number" and not (_G.issecretvalue and _G.issecretvalue(q)) and q >= 0 and q <= 7 then
		return "q" .. q
	end
	return "q1"
end

-- Texte coloré pour le chat ou une chaîne : T:Wrap("Hydre", "accent")
function T:Wrap(text, name)
	return "|cff" .. self:Color(name).hex .. tostring(text) .. "|r"
end

---------------------------------------------------------------------------
-- Textures (générées par tools/make_textures.py, blanches = à teinter)
---------------------------------------------------------------------------
T.tex = {
	logo128     = MEDIA .. "Textures\\Logo128",
	logo64      = MEDIA .. "Textures\\Logo64",
	logo32      = MEDIA .. "Textures\\Logo32",
	necks       = MEDIA .. "Textures\\Necks64",
	-- mêmes logos en blanc, teintés par la couleur d'Hydre (couleur de classe possible, 0.7.49) : T:SetLogo
	logoTint128 = MEDIA .. "Textures\\LogoTint128",
	logoTint64  = MEDIA .. "Textures\\LogoTint64",
	logoTint32  = MEDIA .. "Textures\\LogoTint32",
	necksTint   = MEDIA .. "Textures\\NecksTint64",
	roundMask   = MEDIA .. "Textures\\RoundMask64",
	grungeMask  = MEDIA .. "Textures\\GrungeMask128", -- bouton des buffs : bords rongés (0.7.115)
	grungeShadow = MEDIA .. "Textures\\GrungeShadow128",
	parchment   = MEDIA .. "Textures\\Parchment512", -- fenêtres « vieux parchemin foncé » (0.7.119)
	parchmentStrip = MEDIA .. "Textures\\ParchmentStrip", -- barres (micro-menu, 0.7.130)
	parchmentSmall = MEDIA .. "Textures\\ParchmentSmall", -- infobulles (0.7.130)
	parchmentBar = MEDIA .. "Textures\\ParchmentBar", -- micro-menu d'un seul bloc, bords rongés (0.7.131)
	xpMask      = MEDIA .. "Textures\\XPBarMask", -- barre d'XP aux bords rongés (0.7.142)
	stripes     = MEDIA .. "Textures\\Stripes16", -- repos rayé de la barre d'XP (0.7.142)
	roundBorder = MEDIA .. "Textures\\RoundBorder64",
	dot         = MEDIA .. "Textures\\Dot32",
	coin        = MEDIA .. "Textures\\Coin64",  -- pièce en gris, teintée or / argent / cuivre
	glow        = MEDIA .. "Textures\\Glow128",
	close       = MEDIA .. "Textures\\Close32",
	reload      = MEDIA .. "Textures\\Reload32",
	cancel      = MEDIA .. "Textures\\Cancel32", -- cercle barré : annuler le rangement du compte
	move        = MEDIA .. "Textures\\Move32",   -- quatre flèches : mode édition (coin de la fenêtre)
	ring        = MEDIA .. "Textures\\Ring64",   -- cercle au trait : têtes de la barre du mode édition
	neck        = MEDIA .. "Textures\\Neck16",   -- trait aux bords adoucis : cous du mode édition
	neckBase    = MEDIA .. "Textures\\NeckBase64", -- base évasée du cou vers le panneau (mode édition)
	head        = MEDIA .. "Textures\\Head64",   -- tête d'hydre au bout de ce cou (mode édition)
	grid        = MEDIA .. "Textures\\Grid32",   -- grille (mode édition)
	magnet      = MEDIA .. "Textures\\Magnet32", -- aimant : magnétisme (mode édition)
	play        = MEDIA .. "Textures\\Play32",   -- mode test du mode édition (0.7.141)
	search      = MEDIA .. "Textures\\Search32", -- loupe du champ de recherche
	cart        = MEDIA .. "Textures\\Cart32",
	gavel       = MEDIA .. "Textures\\Gavel32", -- marteau d'enchères : liste d'achat dans Auctionator (0.7.149)
	fetch       = MEDIA .. "Textures\\Fetch32",  -- sac et flèche : récupérer des composants (Savoir-faire)   -- panier : liste d'achat (Savoir-faire)
	gear        = MEDIA .. "Textures\\Gear32",   -- roue dentée : Réglages (bas du menu)
	puzzle      = MEDIA .. "Textures\\Puzzle32",   -- pièce de puzzle : Modules (bas du menu)
	bell        = MEDIA .. "Textures\\Bell32",     -- cloche : rappels du compte (bandeau, 0.7.177)
	pill        = MEDIA .. "Textures\\Pill64",   -- 64 x 32 : piste d'interrupteur
	check       = MEDIA .. "Textures\\Check32",
	send        = MEDIA .. "Textures\\Send32",    -- or envoyé (Rangement, 0.7.35)
	receive     = MEDIA .. "Textures\\Receive32", -- or reçu
	dash        = MEDIA .. "Textures\\Dash32",
	nudge       = MEDIA .. "Textures\\Nudge32",
	roleTank    = MEDIA .. "Textures\\RoleTank32", -- rôles de la recherche de groupe (module LFG, 0.7.47)
	roleHeal    = MEDIA .. "Textures\\RoleHeal32",
	roleDps     = MEDIA .. "Textures\\RoleDps32",
	star        = MEDIA .. "Textures\\Star32",     -- étoile pleine / au trait : notes des joueurs croisés (LFG)
	starLine    = MEDIA .. "Textures\\StarLine32",
	spark       = MEDIA .. "Textures\\Spark64",  -- étincelle à quatre branches : traînée du curseur (0.7.46)  -- petite flèche pleine vers le haut : déplacer au pixel (mode édition)
}
-- anneaux du cercle autour du curseur (module Interface, 0.7.45) : T.tex.cursorRing1..10, trait de plus en plus épais
for i = 1, 10 do T.tex["cursorRing" .. i] = MEDIA .. "Textures\\CursorRing" .. i end
-- icônes au trait du micro-menu (module Interface) : T.tex.microChar, microBook...
for _, n in ipairs({ "Char", "Book", "Talents", "Quests", "Map", "Mail", "Hearth", "Social", "Guild", "Bags", "Menu",
	"Prof", "Help", "Tidy", "Hydre", "Lfg", "HydreUI", "Heritage", "Curator", "Fish" }) do
	T.tex["micro" .. n] = MEDIA .. "Textures\\Micro" .. n .. "32"
end

---------------------------------------------------------------------------
-- Polices et tailles
-- Chaque rôle = une police, une part de la taille de base, une couleur par défaut.
-- La taille de base vient de Réglages (HydreDB.settings.textSize), bornée.
---------------------------------------------------------------------------
T.fonts = {
	light   = MEDIA .. "Fonts\\Inter-Light.ttf",
	regular = MEDIA .. "Fonts\\Inter-Regular.ttf",
	medium  = MEDIA .. "Fonts\\Inter-Medium.ttf",
}

T.TEXT_MIN, T.TEXT_MAX, T.TEXT_DEFAULT = 10, 18, 12
local SIZE_FLOOR = 8 -- aucun texte en dessous, même les étiquettes

T.roles = {
	label  = { font = "regular", k = 0.75, color = "text2" }, -- « T R É S O R » (gris clair : voir CLAUDE.md, étiquettes)
	small  = { font = "regular", k = 0.9,  color = "text2" }, -- « Voleur · niveau 13 »
	text   = { font = "regular", k = 1,    color = "text" },
	menu   = { font = "regular", k = 1.05, color = "text2" },
	name   = { font = "regular", k = 1.15, color = "text" },  -- nom d'un perso
	hero   = { font = "regular", k = 1.35, color = "text" },  -- nom du perso en jeu (bandeau)
	title  = { font = "light",   k = 1.6,  color = "text" },
	big    = { font = "light",   k = 2.0,  color = "text" },  -- grands chiffres
	bigStrong = { font = "medium", k = 2.0, color = "text" }, -- grands chiffres en gras (bandeau)
	strong = { font = "medium",  k = 1,    color = "text" },
	badge  = { font = "medium",  k = 0.9,  color = "text2" }, -- petit nombre sur une icône (micro-menu : amis, guilde)
}

function T:BaseSize()
	local s = Hydre.db and Hydre.db.settings.textSize or self.TEXT_DEFAULT
	return min(self.TEXT_MAX, max(self.TEXT_MIN, s))
end

function T:Size(role)
	local r = self.roles[role] or self.roles.text
	return max(SIZE_FLOOR, floor(self:BaseSize() * r.k + 0.5))
end

-- Textes à remettre à jour quand la taille change (clés faibles : un texte détruit s'en va).
local registry = setmetatable({}, { __mode = "k" })
T.fontOK = true

local function applyFont(fs, role)
	local r = T.roles[role] or T.roles.text
	local size = T:Size(role)
	if not fs:SetFont(T.fonts[r.font], size, "") then
		-- police absente (ajoutée sans redémarrer le jeu ?) : police du jeu en secours
		T.fontOK = false
		fs:SetFont(STANDARD_TEXT_FONT, size, "")
	end
end

-- Habille un FontString : T:Apply(fs, "small") ou T:Apply(fs, "name", "ROGUE")
function T:Apply(fs, role, colorName)
	role = role or "text"
	registry[fs] = role
	applyFont(fs, role)
	fs:SetShadowOffset(0, 0) -- style plat
	fs:SetTextColor(self:RGB(colorName or (self.roles[role] or self.roles.text).color))
	return fs
end

function T:Refresh()
	for fs, role in pairs(registry) do
		applyFont(fs, role)
	end
	Hydre:Fire("HYDRE_THEME_CHANGED")
end

function T:SetTextSize(size)
	Hydre.db.settings.textSize = min(self.TEXT_MAX, max(self.TEXT_MIN, floor(size + 0.5)))
	self:Refresh()
end

---------------------------------------------------------------------------
-- Petites capitales espacées : « Trésor · 7 j » » « T R É S O R   ·   7   J »
-- WoW n'a pas d'espacement des lettres : on insère des espaces. string.upper ne connaît pas
-- les lettres accentuées : table de correspondance (UTF-8).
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

-- Lettres espacées sans changer la casse (pied de page « v 0 . 1 . 0 »).
function T:Spaced(text)
	local out, n = {}, 0
	for ch in text:gmatch("[%z\1-\127\192-\244][\128-\191]*") do
		n = n + 1
		out[n] = ch -- un espace entre lettres ; entre mots : séparateur + espace + séparateur = trois
	end
	return table.concat(out, " ")
end

function T:SmallCaps(text)
	return self:Spaced(self:Upper(text))
end
