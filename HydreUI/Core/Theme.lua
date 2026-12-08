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
}

local function toColor(hex)
	return {
		r = tonumber(hex:sub(1, 2), 16) / 255,
		g = tonumber(hex:sub(3, 4), 16) / 255,
		b = tonumber(hex:sub(5, 6), 16) / 255,
		hex = hex,
	}
end

T.colors = {}
for name, hex in pairs(PALETTE) do T.colors[name] = toColor(hex) end

function T:Color(name)
	return self.colors[name] or self.colors.text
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
	pill   = MEDIA .. "Textures\\Pill64",     -- 64 x 32 : piste d'interrupteur
	check  = MEDIA .. "Textures\\Check32",
	dash   = MEDIA .. "Textures\\Dash32",
	close  = MEDIA .. "Textures\\Close32",
	reload = MEDIA .. "Textures\\Reload32",
}

---------------------------------------------------------------------------
-- Polices (Inter, licence OFL : Media/Fonts/OFL.txt) et tailles : un rôle = une police, une part de la taille de
-- base, une couleur par défaut.
---------------------------------------------------------------------------
T.fonts = {
	light   = MEDIA .. "Fonts\\Inter-Light.ttf",
	regular = MEDIA .. "Fonts\\Inter-Regular.ttf",
	medium  = MEDIA .. "Fonts\\Inter-Medium.ttf",
}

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
}

function T:Size(role)
	local r = self.roles[role] or self.roles.text
	return max(SIZE_FLOOR, floor(self.BASE_SIZE * r.k + 0.5))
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
