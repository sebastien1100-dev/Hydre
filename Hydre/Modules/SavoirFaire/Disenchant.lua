-- Hydre, module Savoir-faire : désenchantement (4.6), sans interface. Testé hors du jeu (tools/tests/run.lua).
-- Maquette validée : docs/maquette-desenchanter.png. Table des résultats écrite pour Hydre à partir des règles du
-- jeu classique (niveau d'objet et qualité » poussière, essence, éclat), pas copiée d'un site ; corrigée par ce que
-- les persos obtiennent vraiment (relevé : db.deSeen).
--
-- Vendre ou désenchanter : DE:Best, avec les prix d'Auctionator (docs/maquette-desenchanter-valeur.png, A, 0.7.172).
local Hydre = _G.Hydre

local P = Hydre.SavoirFaire or {}
Hydre.SavoirFaire = P

local DE = {}
P.Disenchant = DE

DE.SPELL = 13262 -- Désenchanter

-- Objets : poussières, essences (inférieure, supérieure), éclats (petit, grand), cristal du Néant.
local DUST = { 10940, 11083, 11137, 11176, 16204 }               -- étrange, d'âme, de vision, de rêve, d'illusion
local ESS = { { 10938, 10939 }, { 10998, 11082 }, { 11134, 11135 }, { 11174, 11175 }, { 16202, 16203 } }
local SHARD = { { 10978, 11084 }, { 11138, 11139 }, { 11177, 11178 }, { 14343, 14344 } }
DE.NEXUS = 20725

-- Tranche de niveau d'objet : 1 (jusqu'à 15), 2 (16-20), 3 (21-25), ... 11 (61-65), 12 (66 et plus).
function DE:Tier(ilvl)
	if ilvl <= 15 then return 1 end
	return math.min(12, math.floor((ilvl - 16) / 5) + 2)
end

-- Niveau d'Enchantement requis selon le niveau d'objet (1 jusqu'à 20, puis + 25 par tranche de 5 niveaux).
function DE:Required(ilvl)
	if ilvl <= 20 then return 1 end
	return math.floor((ilvl - 21) / 5) * 25 + 25
end

-- Résultat principal probable : { id, min, max }, et le résultat secondaire { id, min, max } (moins fréquent).
-- quality : 2 vert, 3 bleu, 4 violet ; weapon : arme (les armes donnent plutôt des essences).
function DE:Result(ilvl, quality, weapon)
	local t = self:Tier(ilvl)
	if quality == 4 then
		if ilvl >= 56 then return { id = self.NEXUS, min = 1, max = 2 } end
		if ilvl >= 46 then return { id = SHARD[3][2], min = 2, max = 4 } end
		return { id = SHARD[3][1], min = 2, max = 4 }
	end
	-- éclats : petit / grand de chaque paire, à partir des objets de niveau 11
	local si = math.max(1, math.min(8, t - 2))
	local shard = SHARD[math.floor((si + 1) / 2)][(si % 2 == 1) and 1 or 2]
	if quality == 3 then return { id = shard, min = 1, max = 1 } end
	-- vert : poussière (armures) ou essence (armes) ; une tranche sur deux, la poussière double
	local di = math.min(5, math.floor((math.max(t, 2) - 2) / 2) + 1)
	local dust = { id = DUST[di], min = (t % 2 == 1) and 2 or 1, max = (t % 2 == 1) and 5 or 2 }
	if t == 3 then dust.min, dust.max = 4, 6 end
	if t <= 2 then dust.min, dust.max = (t == 2) and 2 or 1, (t == 2) and 3 or 2 end
	local ei = math.min(5, math.floor((t - 1) / 2) + 1)
	local ess = { id = ESS[ei][(t % 2 == 0) and 2 or 1], min = 1, max = 2 }
	if weapon then return ess, dust end
	return dust, ess
end

-- Moyenne d'un résultat (pour les totaux).
function DE:Avg(r)
	return (r.min + r.max) / 2
end

-- Liste à montrer : items = { { bag, slot, id, link, quality, ilvl, weapon, price } } (lus dans les sacs).
-- skill : niveau d'Enchantement (nil : pas enchanteur) ; keep[id] : à garder ; rare : proposer bleu et violet.
-- Rend les objets triés (faisables d'abord, du plus haut au plus bas), avec req, res, ok ; les objets gardés à la fin
-- (kept = true) ; et le total probable { [id] = quantité } des objets faisables.
function DE:List(items, skill, keep, rare)
	local out, kept, total = {}, {}, {}
	for _, it in ipairs(items) do
		if it.quality == 2 or (rare and (it.quality == 3 or it.quality == 4)) then
			it.req = self:Required(it.ilvl)
			it.res = self:Result(it.ilvl, it.quality, it.weapon)
			it.ok = skill ~= nil and skill >= it.req
			if keep[it.id] then
				it.kept = true
				kept[#kept + 1] = it
			else
				out[#out + 1] = it
				if it.ok or skill == nil then total[it.res.id] = (total[it.res.id] or 0) + self:Avg(it.res) end
			end
		end
	end
	table.sort(out, function(a, b)
		if a.ok ~= b.ok then return a.ok end
		if a.ilvl ~= b.ilvl then return a.ilvl > b.ilvl end
		return a.slot + a.bag * 100 < b.slot + b.bag * 100
	end)
	for _, it in ipairs(kept) do out[#out + 1] = it end
	return out, total
end

-- Ce qui rapporte le plus : "hv" (hôtel des ventes), "de" (désenchanté) ou "vendor" (marchand), et ce que l'hôtel des
-- ventes laisse une fois sa commission prise (5 %). Vendre doit rapporter nettement plus (10 %), sinon on
-- désenchante. Un objet lié ne va pas à l'hôtel des ventes. Prix inconnu : nil, rien n'est conseillé.
DE.AH_CUT, DE.MARGIN = 0.05, 1.1
function DE:Best(ah, value, vendor, bound)
	local net = not bound and ah and math.floor(ah * (1 - self.AH_CUT) + 0.5) or nil
	if not value or not (bound or net) then return nil, net end
	local best, top = "de", value * self.MARGIN
	if net and net > top then best, top = "hv", net end
	if vendor and vendor > top then best = "vendor" end
	return best, net
end

-- Les objets à vendre plutôt (it.best == "hv") après les autres, ceux « à garder » toujours à la fin ; l'ordre ne
-- change pas à l'intérieur. Rend la liste et le nombre d'objets à vendre plutôt.
function DE:SellLast(list)
	local out, n = {}, 0
	local function rank(it) return it.kept and 3 or (it.best == "hv" and 2 or 1) end
	for r = 1, 3 do
		for _, it in ipairs(list) do
			if rank(it) == r then
				out[#out + 1] = it
				if r == 2 then n = n + 1 end
			end
		end
	end
	return out, n
end

-- Relevé : ce qu'un désenchantement a vraiment donné, par tranche, qualité et sorte d'objet.
function DE:Record(db, ilvl, quality, weapon, loot)
	db.deSeen = db.deSeen or {}
	local key = ("%d:%d:%s"):format(self:Tier(ilvl), quality, weapon and "w" or "a")
	local seen = db.deSeen[key] or { n = 0, items = {} }
	db.deSeen[key] = seen
	seen.n = seen.n + 1
	for id, n in pairs(loot) do seen.items[id] = (seen.items[id] or 0) + n end
	return key
end

-- Meilleur enchanteur du compte (hors un perso) : { key, c, rank } ou nil. name : nom du métier Enchantement.
function DE:BestEnchanter(chars, name, except)
	local best
	for key, c in pairs(chars) do
		local p = key ~= except and c.professions and c.professions[name]
		if p and p.rank and (not best or p.rank > best.rank) then best = { key = key, c = c, rank = p.rank } end
	end
	return best
end
