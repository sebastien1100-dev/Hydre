-- Hydre, module Savoir-faire : plan pour monter un métier (4.3), sans interface. Testé hors du jeu (tools/tests/run.lua).
-- Maquette validée : docs/maquette-metiers-monter.png. But du joueur : dépenser le moins possible, recettes simples.
--
-- Couleurs d'une recette (comme le jeu) : orange de son niveau d'apprentissage au niveau « jaune », puis jaune, vert,
-- gris au niveau « gris » (maxTrivialLevel, donné par le jeu). Le jeu ne donne pas le niveau jaune : Hydre l'apprend en
-- jouant (couleur notée à chaque ouverture du métier, e.ob), sinon il l'estime. Chance de gagner un point :
-- orange 1 ; jaune et vert (gris - niveau) / (gris - jaune) ; gris 0. Le vert commence au milieu de jaune et gris.
--
-- Choix de chaque point, parmi les recettes connues du perso et celles du maître de métier (niveau et prix relevés,
-- db.train) : le moins cher par point, où un composant coûte 0 s'il est sur le compte ou fabriqué par une étape
-- d'avant, son prix chez un marchand s'il est connu, sinon FIND (à trouver, cher exprès) ; une recette dont l'objet
-- sert de composant plus loin dans le plan gagne ce qu'elle évite d'acheter ou de chercher ; à égalité, la plus simple
-- (le moins de composants par fabrication).
local Hydre = _G.Hydre

local P = Hydre.SavoirFaire or {}
Hydre.SavoirFaire = P

local Plan = {}
P.Plan = Plan

Plan.FIND = 2000      -- coût d'un composant à trouver (en cuivre, pour comparer)
Plan.YELLOW_GAP = 40  -- estimation : le jaune commence 40 niveaux sous le gris (sans relevé)

---------------------------------------------------------------------------
-- Couleurs
---------------------------------------------------------------------------
-- Couleur vue pour une recette apprise, au niveau du perso (relevé à chaque ouverture du métier).
-- ob = { o = plus haut niveau vu orange, y = plus bas vu jaune, g = plus bas vu vert }
function Plan:Observe(e, rank, diff)
	if type(rank) ~= "number" or type(diff) ~= "number" then return end
	e.ob = e.ob or {}
	local ob = e.ob
	if diff == 0 then
		ob.o = math.max(ob.o or rank, rank)
	elseif diff == 1 then
		ob.y = math.min(ob.y or rank, rank)
	elseif diff == 2 then
		ob.g = math.min(ob.g or rank, rank)
	end
end

-- Niveau où la recette devient jaune, et s'il est exact (vu orange au niveau juste avant, ou vu jaune à son
-- niveau d'apprentissage).
function Plan:Yellow(e, learn)
	local grey = e.trivial
	if not grey then return nil, false end
	local ob = e.ob or {}
	local lo = math.max((ob.o or -1) + 1, learn or 0)
	local hi = ob.y or grey
	if ob.g then hi = math.min(hi, ob.g) end
	if lo >= hi then return hi, true end
	local est = math.min(math.max(grey - self.YELLOW_GAP, lo), hi)
	return est, false
end

-- Chance de gagner un point au niveau r (et points gagnés quand c'est sûr).
function Plan:Chance(e, r, learn)
	local grey = e.trivial
	if not grey or r >= grey or (learn and r < learn) then return 0 end
	local y = self:Yellow(e, learn)
	if r < y then return 1 end
	return (grey - r) / (grey - y)
end

-- Couleur au niveau r : 0 orange, 1 jaune, 2 vert, 3 gris.
function Plan:Diff(e, r, learn)
	local grey = e.trivial
	if not grey or r >= grey then return 3 end
	local y = self:Yellow(e, learn)
	if r < y then return 0 end
	if r < math.floor((y + grey) / 2) then return 1 end
	return 2
end

---------------------------------------------------------------------------
-- Plan
---------------------------------------------------------------------------
-- db : module.db (catalog, known, train) ; key : clé du perso ; prof : métier ; rank, target : niveaux.
-- opts.stock[itemID] = quantité sur le compte ; opts.price(itemID) » prix chez un marchand ou nil.
-- Rend { steps, crafts, exact, stuck } ; une étape :
--   { kind = "craft", from, to, id, e, crafts, exact, diff, reag = { { id, n, need, fromStep, have } }, keep = { { n, step } } }
--   { kind = "learn", at, id, e, price }
function Plan:Build(db, key, prof, rank, target, opts)
	opts = opts or {}
	local cat = db.catalog[prof] or {}
	local known = db.known[key] and db.known[key][prof] and db.known[key][prof].recipes or {}
	local train = db.train or {}
	local cands = {}
	for id, e in pairs(cat) do
		if e.reag and e.trivial and e.trivial > rank then
			if known[id] then
				cands[#cands + 1] = { id = id, e = e, learned = true }
			elseif train[e.name] and train[e.name].learn then
				local t = train[e.name]
				cands[#cands + 1] = { id = id, e = e, learn = t.learn, price = t.price or 0 }
			end
		end
	end
	table.sort(cands, function(a, b) return a.id < b.id end)
	local first = self:Run(cands, rank, target, opts, {})
	-- deuxième passage : une recette dont l'objet manque plus loin dans le plan gagne ce qu'elle évite de chercher
	local wanted = {}
	for _, s in ipairs(first.steps) do
		for _, rg in ipairs(s.reag or {}) do
			if rg.missing > 0 then wanted[rg.id] = true end
		end
	end
	if next(wanted) then return self:Run(cands, rank, target, opts, wanted) end
	return first
end

function Plan:Run(cands, rank, target, opts, wanted)
	local stock = opts.stock or {}
	local price = opts.price or function(_) return nil end
	local pool = {}               -- quantité restante sur le compte
	for id, n in pairs(stock) do pool[id] = n end
	local made = {}               -- [objet] = { { step = n° d'étape, n = restant } } fabriqué par une étape
	local learned = {}
	local function unit(id)
		return price(id) or self.FIND
	end
	local steps, cur = {}, nil
	local stuck
	-- coût d'une fabrication avec ce qui reste (sans rien prendre) ; crafts : fabrications pour un point
	local function cost(c, crafts)
		local score, units = 0, 0
		for _, rg in ipairs(c.e.reag) do
			local need = rg.n * crafts
			units = units + rg.n
			local have = (pool[rg.id] or 0)
			for _, m in ipairs(made[rg.id] or {}) do have = have + m.n end
			if need > have then score = score + (need - have) * unit(rg.id) end
		end
		if c.e.out and wanted[c.e.out] then score = score - crafts * unit(c.e.out) * 0.9 end
		return score + units * crafts * 0.01
	end
	local function perPoint(c, r)
		local ch = self:Chance(c.e, r, c.learn)
		if ch <= 0 then return nil end
		if ch >= 1 and (c.e.ups or 1) > 1 then return 1 / c.e.ups end
		return 1 / ch
	end
	-- choix par tranche (jusqu'au changement de couleur de la recette, 10 niveaux au plus) : évite de passer d'une
	-- recette à l'autre à chaque niveau
	local r = rank
	while r < target do
		local best, bestScore, bestEnd
		for _, c in ipairs(cands) do
			if perPoint(c, r) then
				local y = self:Yellow(c.e, c.learn)
				local grey = c.e.trivial
				local edge = r < y and y or (r < math.floor((y + grey) / 2) and math.floor((y + grey) / 2) or grey)
				local stop = math.min(target, edge, r + 10)
				if stop <= r then stop = r + 1 end
				local sum = 0
				for rr = r, stop - 1 do
					local k = perPoint(c, rr)
					sum = sum + (k and cost(c, k) or self.FIND * 10)
				end
				local score = sum / (stop - r)
				if not c.learned and not learned[c.id] then
					score = score + (c.price or 0) / math.max(1, grey - r)
				end
				if not best or score < bestScore - 1e-9 then best, bestScore, bestEnd = c, score, stop end
			end
		end
		if not best then
			stuck = r
			break
		end
		-- recette du maître : étape « apprendre » avant sa première utilisation
		if not best.learned and not learned[best.id] then
			learned[best.id] = true
			steps[#steps + 1] = { kind = "learn", at = r, id = best.id, e = best.e, price = best.price or 0 }
			cur = nil
		end
		for rr = r, bestEnd - 1 do
			local bestCrafts = perPoint(best, rr) or 1
			if not (cur and cur.id == best.id) then
				cur = { kind = "craft", from = rr, to = rr + 1, id = best.id, e = best.e, crafts = 0, exact = true,
					diff = self:Diff(best.e, rr, best.learn), reag = {}, keep = {} }
				for k, rg in ipairs(best.e.reag) do
					cur.reag[k] = { id = rg.id, n = rg.n, need = 0, have = stock[rg.id] or 0, missing = 0 }
				end
				steps[#steps + 1] = cur
			end
			cur.to = rr + 1
			cur.crafts = cur.crafts + bestCrafts
			local _, exact = self:Yellow(best.e, best.learn)
			if not exact then cur.exact = false end
			-- composants : d'abord ce qu'une étape d'avant a fabriqué, puis le compte, sinon il manque
			for _, rg in ipairs(cur.reag) do
				local need = rg.n * bestCrafts
				rg.need = rg.need + need
				for _, m in ipairs(made[rg.id] or {}) do
					if need <= 0 then break end
					local take = m.step ~= #steps and math.min(need, m.n) or 0
					if take > 0 then
						m.n = m.n - take
						need = need - take
						rg.fromStep = m.step
						local src = steps[m.step]
						src.keepFor = src.keepFor or {}
						src.keepFor[#steps] = (src.keepFor[#steps] or 0) + take
					end
				end
				local take = math.min(need, pool[rg.id] or 0)
				if take > 0 then
					pool[rg.id] = pool[rg.id] - take
					need = need - take
				end
				rg.missing = rg.missing + need
			end
			-- l'objet fabriqué rejoint ce qui peut servir plus loin
			if best.e.out then
				made[best.e.out] = made[best.e.out] or {}
				local list = made[best.e.out]
				local last = list[#list]
				if last and last.step == #steps then
					last.n = last.n + bestCrafts
				else
					list[#list + 1] = { step = #steps, n = bestCrafts }
				end
			end
		end
		r = bestEnd
	end
	-- arrondis pour l'affichage
	local total, exact = 0, true
	for _, s in ipairs(steps) do
		if s.kind == "craft" then
			s.crafts = math.ceil(s.crafts - 1e-6)
			total = total + s.crafts
			if not s.exact then exact = false end
			for _, rg in ipairs(s.reag) do
				rg.need = math.ceil(rg.need - 1e-6)
				rg.missing = math.ceil(rg.missing - 1e-6)
			end
			for step, n in pairs(s.keepFor or {}) do
				s.keep[#s.keep + 1] = { step = step, n = math.ceil(n - 1e-6) }
			end
			table.sort(s.keep, function(a, b) return a.step < b.step end)
		end
	end
	return { steps = steps, crafts = total, exact = exact, stuck = stuck }
end

-- But : le palier suivant à acheter chez le maître (50, 125, 200), sinon le maximum du palier actuel.
-- Rend target, "tier" (palier à acheter à ce niveau) ou "max" ; nil si plus rien à monter.
function Plan:Target(rank, max)
	if not rank or not max or rank >= 300 then return nil end
	local nextAt = P.Recipes:NextTierAt(max)
	if nextAt and rank < nextAt then return nextAt, "tier" end
	if rank < max then return max, "max" end
	return rank, "buy" -- au maximum du palier : acheter le palier suivant
end
