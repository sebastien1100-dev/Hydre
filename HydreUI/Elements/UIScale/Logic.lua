-- HydreUI · Échelle de l'interface : calculs sans cadre (testés hors du jeu, tools/tests/run_ui.lua).
-- L'interface du jeu fait 768 unités de haut à l'échelle 1 : à l'échelle 768 / hauteur de l'écran en pixels, une
-- unité vaut un pixel (« pixel parfait » : traits nets, rien entre deux pixels). 1080p » 0,71 ; 1200p » 0,64 ;
-- 1440p » 0,53 ; 4K » 0,36.
local UI = _G.HydreUI
local L = UI.L

local Logic = {}
UI.UIScaleLogic = Logic

Logic.MIN, Logic.MAX = 0.30, 1.15 -- le réglage du jeu s'arrête à 0,64 ; un addon peut descendre plus bas
Logic.PRESETS = { 0.53, 0.63, 0.64, 0.71 } -- valeurs courantes (0,53 et 0,63 : demande du joueur, 09/12/2026)

local function round2(v)
	return math.floor(v * 100 + 0.5) / 100
end
Logic.Round = round2

-- Échelle « pixel parfait » pour un écran de cette hauteur (en pixels), bornée ; écran inconnu : nil (on ne touche
-- alors à rien : avant 0.4.2, 1 par défaut agrandissait l'interface et sortait la barre d'XP de l'écran).
function Logic.PixelPerfect(screenHeight)
	if type(screenHeight) ~= "number" or screenHeight <= 0 then return nil end
	return math.max(Logic.MIN, math.min(Logic.MAX, round2(768 / screenHeight)))
end

-- Taille « 2560x1440 » lue dans une CVar de résolution (« auto » ou rien : nil).
function Logic.ParseResolution(text)
	if type(text) ~= "string" then return nil end
	local w, h = text:match("^(%d+)%s*x%s*(%d+)$")
	w, h = tonumber(w), tonumber(h)
	if w and h and w > 0 and h > 0 then return w, h end
end

-- « 0,53 » (virgule en français, point en anglais).
function Logic.Format(v)
	return (("%.2f"):format(v):gsub("%.", L.DECIMAL_SEP))
end
