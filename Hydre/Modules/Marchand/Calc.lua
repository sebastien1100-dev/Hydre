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

-- Étape 2 (0.7.43, docs/maquette-marchand-panneau.png) : ce qu'on achète chez le marchand ouvert.
-- rows : M:Plan du perso en jeu ; offers[id] = { index, lot (prix d'un lot, en cuivre), stack (vendu par lot de) } ;
-- budget : ce qu'on peut encore dépenser (plafond du passage, or du perso : le plus petit) ; capByMoney : true si
-- c'est l'or du perso qui limite (sinon le plafond) ; maxStack(id) : taille d'une pile dans les sacs.
-- Rend { here = { { id, index, stack, lot, want, qty, cost, have, keep, cut, calls } }, other = { { id, buy, have,
-- keep } }, cost, slots, cut } ; calls = quantités à passer à BuyMerchantItem, un appel chacune (objet vendu par lot :
-- un lot par appel ; sinon une pile au plus) ; cut = « plafond » ou « or » si tout ne peut pas être acheté.
function M:BuyPlan(rows, offers, budget, capByMoney, maxStack)
	local out = { here = {}, other = {}, cost = 0, slots = 0 }
	local left = math.max(0, math.floor(budget or 0))
	for _, r in ipairs(rows or {}) do
		if r.buy > 0 then
			local o = offers and offers[r.id]
			if o then
				local stack = math.max(1, o.stack or 1)
				local lots = math.ceil(r.buy / stack)
				local lot = math.max(1, o.lot or 1)
				local can = math.floor(left / lot)
				local it = { id = r.id, index = o.index, stack = stack, lot = lot, want = r.buy, have = r.have,
					keep = r.keep, calls = {} }
				if can < lots then
					lots = can
					it.cut = capByMoney and "money" or "cap"
					out.cut = out.cut or it.cut
				end
				it.qty = lots * stack
				it.cost = lots * lot
				left = left - it.cost
				out.cost = out.cost + it.cost
				local ms = math.max(1, (maxStack and maxStack(r.id)) or 20)
				local have = r.have or 0
				out.slots = out.slots + math.ceil((have + it.qty) / ms) - math.ceil(have / ms)
				if stack > 1 then
					for _ = 1, lots do it.calls[#it.calls + 1] = 1 end
				else
					local q = it.qty
					while q > 0 do
						local n = math.min(q, ms)
						it.calls[#it.calls + 1] = n
						q = q - n
					end
				end
				out.here[#out.here + 1] = it
			else
				out.other[#out.other + 1] = { id = r.id, buy = r.buy, have = r.have, keep = r.keep }
			end
		end
	end
	return out
end

-- Étape 3 (0.7.44, docs/maquette-marchand-vente.png) : ce qu'on vend chez le marchand ouvert.
-- slots : cases des sacs { bag, slot, id, quality, count, price (prix de vente à l'unité), noValue, locked } ;
-- opts : { grey = vendre les gris, marked = vendre la liste « à vendre », sell = { [id] = true }, keep = { [id] = true } }.
-- « Jamais vendre » l'emporte toujours. Rend { slots = { cases à vendre }, items = { { id, count, value, quality } }
-- (une ligne par objet, la plus chère d'abord), total, n (cases) }.
function M:SellPlan(slots, opts)
	opts = opts or {}
	local out = { slots = {}, items = {}, total = 0, n = 0 }
	local byId = {}
	for _, s in ipairs(slots or {}) do
		local price = s.price or 0
		local want = (opts.grey and s.quality == 0) or (opts.marked and opts.sell and opts.sell[s.id])
		if want and not (opts.keep and opts.keep[s.id]) and not s.noValue and not s.locked and price > 0 then
			local value = price * (s.count or 1)
			out.slots[#out.slots + 1] = s
			out.total = out.total + value
			out.n = out.n + 1
			local it = byId[s.id]
			if not it then
				it = { id = s.id, count = 0, value = 0, quality = s.quality }
				byId[s.id] = it
				out.items[#out.items + 1] = it
			end
			it.count = it.count + (s.count or 1)
			it.value = it.value + value
		end
	end
	table.sort(out.items, function(a, b)
		if a.value ~= b.value then return a.value > b.value end
		return a.id < b.id
	end)
	return out
end

-- Ventes des derniers jours : log = { { t, key, copper, n } } ; rend le total, le nombre d'objets et
-- { { key, copper } } par perso (le plus gros d'abord). Les ventes plus vieilles sont retirées du log.
function M:Earned(log, now, days)
	local since = now - days * 86400
	local total, n, by = 0, 0, {}
	for i = #(log or {}), 1, -1 do
		local e = log[i]
		if (e.t or 0) < since then
			table.remove(log, i)
		else
			total = total + (e.copper or 0)
			n = n + (e.n or 0)
			by[e.key] = (by[e.key] or 0) + (e.copper or 0)
		end
	end
	local list = {}
	for key, c in pairs(by) do list[#list + 1] = { key = key, copper = c } end
	table.sort(list, function(a, b)
		if a.copper ~= b.copper then return a.copper > b.copper end
		return a.key < b.key
	end)
	return total, n, list
end
