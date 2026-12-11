-- HydreUI · Sacs : calculs sans interface (catégorie d'un objet, ordre, argent), testés hors du jeu
-- (tools/tests/run_ui.lua).
local UI = _G.HydreUI

local BL = {}
UI.BagsLogic = BL

-- Catégories, dans l'ordre de la fenêtre (docs/maquette-ui-sacs.png)
BL.CATEGORIES = { "equip", "consum", "craft", "quest", "misc", "junk", "free" }

-- Classes d'objet du jeu (Enum.ItemClass) : 0 consommable, 2 arme, 3 gemme, 4 armure, 5 composant, 7 artisanat,
-- 8 amélioration, 9 recette, 12 quête.
local CLASS_CATEGORY = { [0] = "consum", [2] = "equip", [4] = "equip", [3] = "craft", [5] = "craft", [7] = "craft",
	[8] = "craft", [9] = "craft", [12] = "quest" }

-- item : nil (place libre) ou { quality, classID, equipLoc, isQuest }
function BL.Category(item)
	if not item then return "free" end
	if item.isQuest then return "quest" end
	if item.quality == 0 then return "junk" end
	local classID = item.classID
	-- armure qu'on ne porte pas (sacs à dos d'apparat, objets divers rangés en « armure ») : divers
	if classID == 4 and (item.equipLoc == nil or item.equipLoc == "" or item.equipLoc == "INVTYPE_NON_EQUIP_IGNORE") then
		return "misc"
	end
	return CLASS_CATEGORY[classID] or "misc"
end

-- Niveau d'objet montré : équipement porté seulement (pas les sacs), au-dessus de 1
function BL.ShowLevel(classID, equipLoc, level)
	if classID ~= 2 and classID ~= 4 then return nil end
	if type(equipLoc) ~= "string" or equipLoc == "" or equipLoc == "INVTYPE_BAG"
		or equipLoc == "INVTYPE_NON_EQUIP_IGNORE" then return nil end
	if type(level) ~= "number" or level <= 1 then return nil end
	return tostring(math.floor(level + 0.5))
end

-- Ordre dans une catégorie : meilleure qualité d'abord, puis même objet ensemble, puis l'ordre des sacs
-- a, b : { quality, itemID, bag, slot }
function BL.Before(a, b)
	local qa, qb = a.quality or -1, b.quality or -1
	if qa ~= qb then return qa > qb end
	local ia, ib = a.itemID or 0, b.itemID or 0
	if ia ~= ib then return ia < ib end
	if a.bag ~= b.bag then return a.bag < b.bag end
	return a.slot < b.slot
end

-- Cuivre » or, argent, cuivre ; parts : ce qu'on écrit (pièces à zéro omises, au moins une)
function BL.Money(copper)
	copper = math.max(0, math.floor(copper or 0))
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = { g, "gold" } end
	if s > 0 then parts[#parts + 1] = { s, "silver" } end
	if c > 0 or #parts == 0 then parts[#parts + 1] = { c, "copper" } end
	return parts
end

-- La recherche trouve-t-elle cet objet ? (nom, sans tenir compte des majuscules ; recherche vide : tout)
function BL.Match(name, query)
	if type(query) ~= "string" or query == "" then return true end
	if type(name) ~= "string" then return false end
	return name:lower():find(query:lower(), 1, true) ~= nil
end
