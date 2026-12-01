-- Hydre, module Repaire (étape 5) : état des sacs et banques du compte, sans interface. Testé hors du jeu
-- (tools/tests/run.lua). Lit seulement les relevés du noyau (Core/DataInventory.lua : c.slots, c.bankAt).
local Hydre = _G.Hydre

local R = Hydre.Repaire or {}
Hydre.Repaire = R

local Stock = {}
R.Stock = Stock

Stock.FULL = 5               -- cases libres : « presque plein » à 5 ou moins
Stock.STALE = 30 * 24 * 3600 -- banque à revoir : pas ouverte depuis 30 jours

-- Résumé du compte : { free, total, fullest = { key, c, free, total }, stale = nombre de banques à revoir,
-- rows = { { key, c, bags = { free, total }, bank = { free, total } ou nil, bankAt } } } (le plus plein d'abord).
function Stock:Summary(chars, now)
	local out = { free = 0, total = 0, stale = 0, rows = {} }
	for key, c in pairs(chars) do
		local s = c.slots or {}
		local bags = s.bags and s.bags.total and s.bags.total > 0 and s.bags or nil
		if bags then
			out.free = out.free + (bags.free or 0)
			out.total = out.total + bags.total
			if not out.fullest or (bags.free or 0) < out.fullest.free then
				out.fullest = { key = key, c = c, free = bags.free or 0, total = bags.total }
			end
		end
		local bank = c.bankAt and s.bank and s.bank.total and s.bank.total > 0 and s.bank or nil
		if not c.bankAt or (now - c.bankAt) > self.STALE then out.stale = out.stale + 1 end
		out.rows[#out.rows + 1] = { key = key, c = c, bags = bags, bank = bank, bankAt = c.bankAt }
	end
	table.sort(out.rows, function(a, b)
		local fa = a.bags and a.bags.free or math.huge
		local fb = b.bags and b.bags.free or math.huge
		if fa ~= fb then return fa < fb end
		return a.key < b.key
	end)
	return out
end
