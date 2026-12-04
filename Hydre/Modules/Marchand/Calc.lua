-- Hydre, module Marchand (0.7.42) : calculs sans interface, testés hors du jeu (tools/tests/run.lua).
-- Réassort (docs/maquette-marchand-reassort.png) : pour chaque perso, les objets à toujours avoir sur lui ; ce qui
-- manque est acheté chez un marchand qui les vend (étape 2). Section « Suggéré » : les composants des sorts que le
-- perso connaît, lus dans l'infobulle de chaque sort (ligne « Composants : », essai /hydre composants du 04/12/2026).
--
-- Rangé dans module.db :
--   restock[clé du perso] = { [itemID] = { keep = n, why = "nom du sort" } }   -- objets suivis
--   refused[clé du perso] = { [itemID] = true }                                 -- suggestions refusées
--   suggest[clé du perso] = { [itemID] = "nom du sort" }                        -- relu à chaque connexion du perso
--   prices[itemID] = prix d'achat à l'unité, en cuivre (relevé chez les marchands, étape 2)
local Hydre = _G.Hydre

Hydre.Marchand = Hydre.Marchand or {}
local M = {}
Hydre.Marchand.Calc = M

-- Composants qui s'achètent chez un marchand (numéros relus en jeu sur Forever, essai du 04/12/2026), avec une
-- quantité de départ proposée. Les noms viennent du jeu (C_Item.GetItemNameByID) : la ligne « Composants » d'un sort
-- est ramenée à un de ces numéros par son nom.
M.REAGENTS = {
	[17033] = 5,   -- Symbole de divinité (Intervention divine)
	[21177] = 100, -- Symbole des rois (bénédictions supérieures)
	[17028] = 20,  -- Bougie sanctifiée (prières, prêtre)
	[17029] = 20,  -- Bougie sacrée (prières, plus haut rang)
	[17056] = 20,  -- Plume légère (Lévitation, Chute lente)
	[17020] = 20,  -- Poudre des arcanes (Illumination des arcanes)
	[17031] = 10,  -- Rune de téléportation
	[17032] = 10,  -- Rune des portails
	[17021] = 20,  -- Baies sauvages (Don du fauve)
	[17026] = 20,  -- Ronceterre sauvage (Don du fauve, plus haut rang)
	[17034] = 5,   -- Graine d'érable (Renaissance, selon le rang)
	[17035] = 5,   -- Graine de strangleronce
	[17036] = 5,   -- Graine de frêne
	[17037] = 5,   -- Graine de charme
	[17038] = 5,   -- Graine de bois de fer
	[17030] = 5,   -- Ankh (Réincarnation)
	[5140] = 10,   -- Poudre éclipsante (Disparition)
	[5530] = 10,   -- Poudre aveuglante (Cécité)
	[5565] = 5,    -- Pierre infernale (Inferno)
	[16583] = 5,   -- Figurine démoniaque (Rituel de malédiction)
}
M.KEEP_DEFAULT = 10

-- « Composants : |n|cffff2020Symbole de divinité|r » » { "Symbole de divinité" } ; plusieurs composants séparés par
-- des virgules ; « (2) » ou « x2 » après un nom retirés.
function M:ReagentNames(text)
	if type(text) ~= "string" then return {} end
	local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", "\n")
	local body = plain:match(":%s*(.*)$")
	if not body then return {} end
	local out = {}
	for part in body:gmatch("[^,\n]+") do
		local name = part:gsub("%s*%(%d+%)%s*$", ""):gsub("%s*[xX]%d+%s*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
		if name ~= "" then out[#out + 1] = name end
	end
	return out
end

-- Suggestions d'un perso : composants trouvés (found = { [itemID] = sort }) moins ceux déjà suivis ou refusés.
-- Rend une liste { id, why, keep } triée par nom de sort.
function M:Suggestions(found, restock, refused)
	local out = {}
	for id, why in pairs(found or {}) do
		if not (restock and restock[id]) and not (refused and refused[id]) then
			out[#out + 1] = { id = id, why = why, keep = self.REAGENTS[id] or self.KEEP_DEFAULT }
		end
	end
	table.sort(out, function(a, b)
		if a.why ~= b.why then return tostring(a.why) < tostring(b.why) end
		return a.id < b.id
	end)
	return out
end

-- Ce qui manque à un perso : { { id, keep, have, buy, cost, why } } (ordre : nom donné par names, sinon numéro) et
-- le total en cuivre (prix connus seulement) ; have(id) = quantité dans ses sacs.
function M:Plan(list, have, prices, names)
	local rows, total, missing = {}, 0, 0
	for id, it in pairs(list or {}) do
		local n = have(id) or 0
		local buy = math.max(0, (it.keep or 0) - n)
		local unit = prices and prices[id]
		local cost = unit and buy * unit or nil
		if cost then total = total + cost end
		if buy > 0 then missing = missing + 1 end
		rows[#rows + 1] = { id = id, keep = it.keep or 0, have = n, buy = buy, cost = cost, why = it.why }
	end
	table.sort(rows, function(a, b)
		local na, nb = names and names(a.id) or "", names and names(b.id) or ""
		if na ~= nb then return na < nb end
		return a.id < b.id
	end)
	return rows, total, missing
end

-- Quantité tapée : entière, de 1 à 1000 (0 ou moins : rien).
function M:Keep(n)
	n = math.floor(tonumber(n) or 0)
	if n <= 0 then return nil end
	return math.min(1000, n)
end
