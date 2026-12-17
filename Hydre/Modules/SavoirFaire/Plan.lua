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
-- Guide de wowtbc.gg (GuideData.lua, repris avec l'accord de l'auteur) : couleurs exactes des recettes, parcours.
-- gy[e] = entrée du guide pour une recette du catalogue (table faible : rien n'est ajouté à la sauvegarde).
Plan.gy = setmetatable({}, { __mode = "k" })

-- Entrée du guide pour une recette : { y, g, grey, learn, src, out, outN, reag = { { id, n } } }, et son métier.
local index
function Plan:Guide(id)
	local G = P.GuideData
	if not G then return nil end
	if not index then
		index = {}
		for pid, gp in pairs(G.profs) do
			for rid, t in pairs(gp.recipes) do index[rid] = { t = t, prof = pid } end
		end
	end
	local x = index[id]
	if not x then return nil end
	local t = x.t
	if not t.parsed then
		local reag = {}
		for i = 1, #t[8], 2 do reag[#reag + 1] = { id = t[8][i], n = t[8][i + 1] } end
		t.parsed = { y = t[1], g = t[2], grey = t[3], learn = t[4], src = t[5], out = t[6] ~= 0 and t[6] or nil,
			outN = t[7], reag = reag }
	end
	return t.parsed, x.prof
end

-- Parcours du guide pour un métier du jeu (reconnu à ses recettes) : liste { de, à, recette, fabrications, toutFaire }.
function Plan:GuidePath(cat)
	local G = P.GuideData
	if not G then return nil end
	for id in pairs(cat or {}) do
		local _, pid = self:Guide(id)
		if pid then return G.profs[pid].leveling, pid end
	end
end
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
	local gd = self.gy[e]
	if gd and gd.y and gd.y > 0 then return gd.y, true end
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
	local gd = self.gy[e]
	local green = gd and gd.g and gd.g > 0 and gd.g or math.floor((y + grey) / 2)
	if r < green then return 1 end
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
	for id, e in pairs(cat) do self.gy[e] = self:Guide(id) end
	-- le guide couvre ce métier : ses étapes
	local path = self:GuidePath(cat)
	if path and #path > 0 then return self:FromGuide(path, db, key, prof, rank, target, opts) end
	local cands = {}
	for id, e in pairs(cat) do
		if e.reag and e.trivial and e.trivial > rank then
			local gd = self.gy[e]
			if known[id] then
				cands[#cands + 1] = { id = id, e = e, learned = true }
			elseif train[e.name] and train[e.name].learn then
				local t = train[e.name]
				cands[#cands + 1] = { id = id, e = e, learn = t.learn, price = t.price or 0 }
			elseif gd and gd.src == "t" and gd.learn > 0 then
				cands[#cands + 1] = { id = id, e = e, learn = gd.learn, price = 0 }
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
		-- prochain niveau où une recette du maître devient disponible : la tranche s'y arrête, pour la comparer
		local unlock = target
		for _, c in ipairs(cands) do
			if c.learn and c.learn > r and c.learn < unlock then unlock = c.learn end
		end
		local best, bestScore, bestEnd
		for _, c in ipairs(cands) do
			if perPoint(c, r) then
				local y = self:Yellow(c.e, c.learn)
				local grey = c.e.trivial
				local edge = r < y and y or (r < math.floor((y + grey) / 2) and math.floor((y + grey) / 2) or grey)
				local stop = math.min(target, edge, r + 10, unlock)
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
					cur.reag[k] = { id = rg.id, n = rg.n, need = 0, have = stock[rg.id] or 0, missing = 0, made = 0, acct = 0 }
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
						rg.made = rg.made + take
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
					rg.acct = rg.acct + take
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
				rg.acct = math.ceil(rg.acct - 1e-6)
			end
			for step, n in pairs(s.keepFor or {}) do
				s.keep[#s.keep + 1] = { step = step, n = math.ceil(n - 1e-6) }
			end
			table.sort(s.keep, function(a, b) return a.step < b.step end)
		end
	end
	return { steps = steps, crafts = total, exact = exact, stuck = stuck }
end

-- Étapes du guide, du niveau du perso jusqu'au but. Une tranche commencée est raccourcie (fabrications au prorata).
-- Hydre y ajoute : recettes à apprendre (maître ou recette à trouver), stock du compte, objets à garder.
function Plan:FromGuide(path, db, key, prof, rank, target, opts)
	local cat = db.catalog[prof] or {}
	local known = db.known[key] and db.known[key][prof] and db.known[key][prof].recipes or {}
	local train = db.train or {}
	local stock = opts.stock or {}
	local pool = {}
	for id, n in pairs(stock) do pool[id] = n end
	local made = {}
	local steps, learned, total = {}, {}, 0
	local reached = rank
	-- opts.max : maximum du palier actuel ; les paliers à acheter chez le maître (50, 125, 200) s'intercalent dans
	-- les étapes, avant la première qui va plus loin (étapes jusqu'à 300, 0.7.146)
	local cap = opts.max
	for _, st in ipairs(path) do
		local a, b, rid, crafts, all = st[1], st[2], st[3], st[4], st[5]
		if b > rank and a < target then
			local from, to = math.max(a, rank), math.min(b, target)
			while cap and cap < 300 do
				local at = P.Recipes:NextTierAt(cap)
				if not (at and to > at) then break end
				cap = cap + 75
				steps[#steps + 1] = { kind = "tier", at = math.max(at, rank), tier = P.Recipes:Tier(cap), max = cap }
			end
			local n = math.max(1, math.ceil(crafts * (to - from) / math.max(1, b - a) - 1e-6))
			local gd = self:Guide(rid) or {}
			local e = cat[rid]
			if not e then
				e = { out = gd.out, reag = gd.reag, trivial = gd.grey }
			end
			self.gy[e] = self.gy[e] or self:Guide(rid)
			if not known[rid] and not learned[rid] then
				learned[rid] = true
				local t = e.name and train[e.name]
				steps[#steps + 1] = { kind = "learn", at = math.max(from, gd.learn or 0), id = rid, e = e,
					price = t and t.price or nil, find = gd.src == "r" }
			end
			local s = { kind = "craft", from = from, to = to, id = rid, e = e, crafts = n, exact = true, all = all,
				diff = self:Diff(e, from, gd.learn), reag = {}, keep = {} }
			steps[#steps + 1] = s
			for k, rg in ipairs(e.reag or gd.reag or {}) do
				local need = rg.n * n
				local x = { id = rg.id, n = rg.n, need = need, have = stock[rg.id] or 0, missing = 0, made = 0, acct = 0 }
				for _, m in ipairs(made[rg.id] or {}) do
					if need <= 0 then break end
					local take = math.min(need, m.n)
					if take > 0 then
						m.n, need = m.n - take, need - take
						x.made, x.fromStep = x.made + take, m.step
						local src = steps[m.step]
						src.keepFor = src.keepFor or {}
						src.keepFor[#steps] = (src.keepFor[#steps] or 0) + take
					end
				end
				local take = math.min(need, pool[rg.id] or 0)
				if take > 0 then
					pool[rg.id], need = pool[rg.id] - take, need - take
					x.acct = take
				end
				x.missing = need
				s.reag[k] = x
			end
			local out = e.out or gd.out
			if out then
				made[out] = made[out] or {}
				table.insert(made[out], { step = #steps, n = n * (gd.outN or 1) })
			end
			total = total + n
			reached = to
		end
	end
	for _, s in ipairs(steps) do
		for step, n in pairs(s.keepFor or {}) do s.keep[#s.keep + 1] = { step = step, n = n } end
		if s.keep then table.sort(s.keep, function(x, y) return x.step < y.step end) end
	end
	return { steps = steps, crafts = total, exact = true, stuck = reached < target and reached or nil, guide = true }
end

-- Objet vendu par un marchand : relevé du joueur (db.vendor), sinon celui fourni avec l'addon (VendorData.lua,
-- tools/export_vendor.py). Rend { price, who, zone } ou nil.
function Plan:Vendor(db, id)
	local v = db.vendor and db.vendor[id]
	if v then return v end
	local d = P.VendorData and P.VendorData[id]
	if d then return { price = d[1], who = d[2], zone = d[3], shipped = true } end
end

-- Achat chez le marchand de n objets : vendus par lot de stack (5 fioles pour un prix...), on achète des lots
-- entiers (0.7.100). unit : prix d'un objet (prix du lot / stack). Rend le nombre d'objets achetés et leur coût.
function Plan:LotBuy(unit, stack, n)
	stack = math.max(1, stack or 1)
	if stack == 1 then return n, math.ceil(unit * n - 1e-6) end
	local lots = math.ceil(n / stack)
	return lots * stack, lots * math.floor(unit * stack + 0.5)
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

---------------------------------------------------------------------------
-- Composants du plan (onglet Composants, 4.3b)
---------------------------------------------------------------------------
-- opts.price(id) » prix chez un marchand ; opts.maker(id) » { key, c, prof, rank, e } : un autre perso du compte qui
-- sait fabriquer l'objet (ou nil) ; opts.stock[id] = quantité sur le compte.
-- Rend { buy = { { id, n, price } }, learn = { { e, price } }, other = { { id, n, maker } }, find = { { id, n } },
--        account = { { id, n } }, cost = prix total chez les marchands et le maître }.
function Plan:Components(plan, opts)
	local price = opts.price or function(_) return nil end
	local maker = opts.maker or function(_) return nil end
	local stock = opts.stock or {}
	local missing, acct, order = {}, {}, {}
	local out = { buy = {}, learn = {}, other = {}, find = {}, account = {}, cost = 0 }
	for _, s in ipairs(plan.steps) do
		if s.kind == "learn" then
			out.learn[#out.learn + 1] = { e = s.e, price = s.price, find = s.find }
			out.cost = out.cost + (s.price or 0)
		elseif s.kind == "craft" then
			for _, rg in ipairs(s.reag) do
				if not missing[rg.id] then
					missing[rg.id], acct[rg.id] = 0, 0
					order[#order + 1] = rg.id
				end
				missing[rg.id] = missing[rg.id] + rg.missing
				acct[rg.id] = acct[rg.id] + rg.acct
			end
		end
	end
	local find, findOrder = {}, {}
	local function toFind(id, n)
		if n <= 0 then return end
		if not find[id] then findOrder[#findOrder + 1] = id end
		find[id] = (find[id] or 0) + n
	end
	local used = {} -- stock déjà compté pour les composants d'un autre perso
	for _, id in ipairs(order) do
		local n = missing[id]
		if acct[id] > 0 then out.account[#out.account + 1] = { id = id, n = acct[id] } end
		if n > 0 then
			local p = price(id)
			local m = not p and maker(id) or nil
			if p then
				out.buy[#out.buy + 1] = { id = id, n = n, price = p }
				out.cost = out.cost + p * n
			elseif m then
				out.other[#out.other + 1] = { id = id, n = n, maker = m }
				-- ses composants à lui : sur le compte (ce qui reste), sinon à trouver
				for _, rg in ipairs(m.e.reag or {}) do
					local need = rg.n * n
					local left = math.max(0, (stock[rg.id] or 0) - (acct[rg.id] or 0) - (used[rg.id] or 0))
					local take = math.min(need, left)
					used[rg.id] = (used[rg.id] or 0) + take
					toFind(rg.id, need - take)
				end
			else
				toFind(id, n)
			end
		end
	end
	for _, id in ipairs(findOrder) do out.find[#out.find + 1] = { id = id, n = find[id] } end
	out.cost = math.floor(out.cost + 0.5)
	return out
end

---------------------------------------------------------------------------
-- File de fabrication (onglet Fabrication, 4.3c)
---------------------------------------------------------------------------
-- Étapes du plan à faire maintenant, dans l'ordre, pour les recettes que le perso connaît : { { id, e, want, can, n } }
-- want : fabrications de l'étape ; can : possibles avec les composants dans les sacs (craftable(id)) ; n = min.
-- Deux étapes de la même recette sont regroupées. Rend aussi next : la première ligne qu'on peut lancer.
function Plan:Queue(plan, known, craftable, max)
	local out, byId = {}, {}
	for _, s in ipairs(plan.steps) do
		if s.kind == "craft" and known[s.id] then
			local q = byId[s.id]
			if q then
				q.want = q.want + s.crafts
			else
				q = { id = s.id, e = s.e, want = s.crafts }
				byId[s.id] = q
				out[#out + 1] = q
			end
		end
		if #out >= (max or 6) then break end
	end
	local nextQ
	for _, q in ipairs(out) do
		q.can = craftable(q.id) or 0
		q.n = math.min(q.want, q.can)
		if not nextQ and q.n > 0 then nextQ = q end
	end
	return out, nextQ
end
