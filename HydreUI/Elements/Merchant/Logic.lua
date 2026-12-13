-- HydreUI · Fenêtre des marchands : calculs (testés hors du jeu, tools/tests/run_ui.lua).
local UI = _G.HydreUI

local ML = {}
UI.MerchantLogic = ML

-- Petit texte à côté du prix : vendu par lot (« x5 »), stock limité (« 3 en stock »), sinon rien.
-- stockFmt : « %d en stock » (traduit). Stock : -1 ou nil = sans limite.
function ML.Extra(stackCount, numAvailable, stockFmt)
	local parts = {}
	if type(stackCount) == "number" and stackCount > 1 then parts[#parts + 1] = "x" .. stackCount end
	if type(numAvailable) == "number" and numAvailable >= 0 then parts[#parts + 1] = stockFmt:format(numAvailable) end
	return table.concat(parts, "  ")
end

-- Trop cher pour l'or du perso ? (prix en cuivre ; 0 ou rien : payé autrement, jamais « trop cher »)
function ML.TooExpensive(price, money)
	return type(price) == "number" and price > 0 and type(money) == "number" and price > money
end

-- Rangée et colonne de la n-ième case (à partir de 1), cols colonnes
function ML.Cell(i, cols)
	return math.floor((i - 1) / cols), (i - 1) % cols
end
