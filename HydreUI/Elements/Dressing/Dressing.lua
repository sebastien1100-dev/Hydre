-- HydreUI · Habillage (demande du joueur, 13/12/2026) : un tiroir du menu de gauche qui range les petits éléments
-- qui habillent une fenêtre ou un dessin du jeu : Minimap, Durabilité, Infobulles, Fenêtre des marchands, Jets de
-- butin, Fenêtre de butin
-- (chacun déclare
-- parent = "habillage"). Il ne retouche rien lui-même : le couper coupe ceux qu'il range.
local UI = _G.HydreUI
local L = UI.L

UI.Elements:Register({
	key = "habillage",
	name = L.HB_NAME,
	desc = L.HB_DESC,
	order = 30,
	default = true,
	reload = false,
	pages = {}, -- ses sous-rubriques : celles des éléments rangés sous lui
	Enable = function() end,
	Disable = function() end,
})
