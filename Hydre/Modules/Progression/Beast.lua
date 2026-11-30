-- Hydre, module Progression : dressage du familier du chasseur (3.2d), sans interface. Testé hors du jeu.
-- Sur Forever, la fenêtre « Dressage des bêtes » est une fenêtre de maître (ligne « Points d'entraînement ») : elle liste
-- les techniques que le chasseur connaît, avec leur coût en points d'apprentissage. Les points et la loyauté du
-- familier viennent de C_PetInfo. Plans de familier : rang visé par technique, dans la limite des points.
--
-- Rangé dans module.db :
--   beast[clé du perso] = { at, pet = { name, family, level, loyalty }, tp = { total, spent },
--                           skills = { [« nom#rang »] = { name, rank, cost, level, icon, tip } } }  -- connues du chasseur
--   petPlans[clé du perso] = { list = { { name, ranks = { [technique] = rang visé } } }, active }
--   demonKnown[clé du perso] = sorts vus dans le grimoire du familier (démon ou bête) : « nom#rang »
local Hydre = _G.Hydre
local L = Hydre.L

local P = Hydre.Progression
local Beast = {}
P.Beast = Beast

local MAX_ACTIVE = 4 -- techniques actives au plus sur un familier (les passives ne comptent pas)

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function plainSet(list)
	local out = {}
	for w in (list or ""):gmatch("[^,]+") do out[Hydre.Inventory.Plain(w)] = true end
	return out
end

-- Technique passive (Endurance supérieure, Armure naturelle, résistances) : ne compte pas dans les 4 actives.
function Beast:IsPassive(name)
	return plainSet(L.PROG_PET_PASSIVES)[Hydre.Inventory.Plain(name or "")] == true
end

---------------------------------------------------------------------------
-- Lecture dans le jeu
---------------------------------------------------------------------------
-- Fenêtre « Dressage des bêtes » ouverte ? (même fenêtre que le maître, avec les points d'entraînement)
function Beast:IsOpen()
	local tp = _G.ClassTrainerFrameTrainingPointsLabel
	return tp ~= nil and tp.IsShown ~= nil and tp:IsShown()
end

-- Points d'apprentissage du familier : total, dépensés (nil si inconnus).
function Beast:Points()
	local PI = _G.C_PetInfo
	local ok, total, spent = call(PI and PI.GetPetTrainingPoints)
	total, spent = ok and safe(total), ok and safe(spent)
	if type(total) ~= "number" then return nil end
	return total, type(spent) == "number" and spent or 0
end

function Beast:PetInfo()
	local PI = _G.C_PetInfo
	local okL, loyalty = call(PI and PI.GetPetLoyalty)
	local okF, family = call(_G.UnitCreatureFamily, "pet")
	local okV, level = call(_G.UnitLevel, "pet")
	local okN, name = call(_G.UnitName, "pet")
	-- régime alimentaire : types de nourriture que le familier mange (Viande, Poisson...)
	local foods = {}
	local okD, a, b, c, d, e, f = call(PI and PI.GetPetFoodTypes)
	if okD then
		local list = type(a) == "table" and a or { a, b, c, d, e, f } -- une table, ou plusieurs valeurs
		for _, v in ipairs(list) do
			v = safe(v)
			if type(v) == "string" and v ~= "" then foods[#foods + 1] = v end
		end
	end
	return {
		foods = #foods > 0 and foods or nil,
		name = okN and safe(name) or nil,
		family = okF and safe(family) or nil,
		level = okV and safe(level) or nil,
		loyalty = okL and type(safe(loyalty)) == "string" and loyalty or nil,
	}
end

-- Enregistre la fenêtre du dressage : services = { { name, rank, cost, level, icon, tip, category } }.
function Beast:Record(db, key, services, pet, total, spent, now)
	local e = db.beast[key] or { skills = {} }
	db.beast[key] = e
	-- liste vide (filtres de la fenêtre, rien à apprendre) : on garde le relevé d'avant ; sinon on complète
	e.skills = e.skills or {}
	for _, s in ipairs(services) do
		e.skills[s.name .. "#" .. s.rank] = { name = s.name, rank = s.rank, cost = s.cost or 0, level = s.level or 0,
			icon = s.icon, tip = s.tip, category = s.category }
	end
	if pet and pet.family then e.pet = pet end
	if total then e.tp = { total = total, spent = spent or 0 } end
	e.at = now
	return e
end

---------------------------------------------------------------------------
-- Calculs (sans le jeu)
---------------------------------------------------------------------------
-- Rang le plus haut d'une technique que le familier connaît (grimoire du familier).
local function petRank(known, name)
	local best = 0
	for k in pairs(known or {}) do
		local n, r = k:match("^(.*)#(%d+)$")
		if n == name then best = math.max(best, tonumber(r) or 0) end
	end
	return best
end
Beast.PetRank = petRank

-- Techniques à montrer : celles que le chasseur connaît (dressage), celles du maître des familiers (or), et pour les
-- actives le rang suivant à apprivoiser. { { name, icon, passive, max, ranks = { [r] = { cost, level, hunter, buy } } } }
function Beast:Techniques(entry, catalog, known)
	local byName = {}
	local function tech(name, icon)
		local t = byName[name]
		if not t then
			t = { name = name, icon = icon, passive = self:IsPassive(name), ranks = {}, max = 0 }
			byName[name] = t
		end
		t.icon = t.icon or icon
		return t
	end
	for _, s in pairs(entry and entry.skills or {}) do
		local t = tech(s.name, s.icon)
		t.ranks[s.rank] = t.ranks[s.rank] or {}
		local r = t.ranks[s.rank]
		r.cost, r.level, r.hunter, r.tip = s.cost, s.level, true, s.tip
		t.max = math.max(t.max, s.rank)
	end
	for _, s in pairs(catalog and catalog.spells or {}) do
		local t = tech(s.name, s.icon)
		t.ranks[s.rank] = t.ranks[s.rank] or {}
		local r = t.ranks[s.rank]
		r.buy, r.level = { cost = s.cost, level = s.level }, r.level or s.level
		t.max = math.max(t.max, s.rank)
	end
	for _, t in pairs(byName) do
		-- rangs montrés : ceux que le chasseur ou le familier connaissent, puis le rang suivant seulement
		-- (à acheter chez le maître des familiers, ou à apprivoiser pour une active)
		local base = petRank(known, t.name)
		for r, rk in pairs(t.ranks) do
			if rk.hunter then base = math.max(base, r) end
		end
		for r in pairs(t.ranks) do
			if r > base + 1 then t.ranks[r] = nil end
		end
		if t.ranks[base + 1] == nil and not t.passive then
			t.ranks[base + 1] = { tame = true } -- active : coût et niveau inconnus tant que le chasseur ne l'a pas
		end
		t.max = t.ranks[base + 1] and base + 1 or base
	end
	local list = {}
	for _, t in pairs(byName) do list[#list + 1] = t end
	table.sort(list, function(a, b)
		if a.passive ~= b.passive then return not a.passive end
		return a.name < b.name
	end)
	return list
end

-- État d'un rang pour un plan : "pet" (appris par le familier), "teach" (le chasseur le connaît), "buy" (maître des
-- familiers), "tame" (à apprivoiser), "off" (hors du plan).
function Beast:State(t, r, target, known)
	if r > (target or 0) then return "off" end
	if petRank(known, t.name) >= r then return "pet" end
	local rk = t.ranks[r] or {}
	if rk.hunter then return "teach" end
	if rk.buy then return "buy" end
	return "tame"
end

---------------------------------------------------------------------------
-- Coûts complets des rangs (points d'apprentissage), construits par Hydre au fil des ouvertures du dressage :
-- pour une technique que le familier ne connaît pas, la fenêtre montre le coût complet ; pour une technique qu'il
-- connaît (rang p), elle montre le coût restant, et coût complet = restant + coût complet du rang p.
-- db.beastCosts[« nom#rang »] = coût complet (pour tout le compte). Livrés avec l'addon : P.BeastCosts (TrainerData).
---------------------------------------------------------------------------
function Beast:FullCost(db, name, rank)
	if rank <= 0 then return 0 end
	local k = name .. "#" .. rank
	local v = db.beastCosts and db.beastCosts[k]
	if v then return v end
	return P.BeastCosts and P.BeastCosts[k] or nil
end

function Beast:LearnCosts(db, services, known)
	db.beastCosts = db.beastCosts or {}
	local n = 0
	-- par rang croissant : un coût complet trouvé sert au rang suivant
	local list = {}
	for _, s in ipairs(services) do list[#list + 1] = s end
	table.sort(list, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		return a.rank < b.rank
	end)
	for _, s in ipairs(list) do
		local p = petRank(known, s.name)
		if s.category ~= "used" and s.rank > p and type(s.cost) == "number" then
			local base = self:FullCost(db, s.name, p)
			if base then
				local full = s.cost + base
				if db.beastCosts[s.name .. "#" .. s.rank] ~= full then n = n + 1 end
				db.beastCosts[s.name .. "#" .. s.rank] = full
			end
		end
	end
	return n
end

-- Points à mettre pour passer une technique du rang du familier au rang visé (nil si inconnu).
function Beast:CostTo(db, name, target, known)
	local p = petRank(known, name)
	if target <= p then return 0 end
	local full, base = self:FullCost(db, name, target), self:FullCost(db, name, p)
	if full and base then return math.max(0, full - base) end
end

-- Clic sur un rang : il devient le rang visé ; re-clic sur le rang visé : on vise le rang d'avant.
function Beast:SetTarget(plan, name, r)
	local cur = plan.ranks[name] or 0
	plan.ranks[name] = (cur == r) and (r - 1 > 0 and r - 1 or nil) or r
end

-- Points du plan (coût du rang visé de chaque technique ; les points d'un rang comptent pour les suivants) et
-- nombre de techniques actives.
-- Points encore à dépenser pour atteindre le plan : pour chaque technique dont le rang visé dépasse celui du familier,
-- le coût que la fenêtre du dressage montre pour ce rang (sur Forever, il est déjà diminué de ce que le familier a
-- mis dans les rangs d'avant ; un rang déjà appris y vaut 0). known : rangs connus du familier.
function Beast:PlanCost(plan, techs, known, db)
	local points, actives, unknown = 0, 0, false
	for _, t in ipairs(techs) do
		local target = plan and plan.ranks[t.name]
		if target and target > 0 then
			if target > petRank(known, t.name) then
				-- coûts complets connus d'abord ; sinon le coût montré par le dressage (déjà le coût restant)
				local cost = db and self:CostTo(db, t.name, target, known)
				local rk = t.ranks[target]
				if not cost and rk and rk.cost and rk.hunter then cost = rk.cost end
				if cost then points = points + cost else unknown = true end
			end
			if not t.passive then actives = actives + 1 end
		end
	end
	return points, actives, unknown
end
Beast.MAX_ACTIVE = MAX_ACTIVE

-- À faire pour ce plan : apprivoiser (rang visé inconnu du chasseur), enseigner (connu du chasseur), acheter (maître
-- des familiers). { tame = { { name, rank } }, teach = { { name, rank, cost } }, teachCost, buy = { { name, rank, cost, level } } }
function Beast:Todo(plan, techs, known)
	local out = { tame = {}, teach = {}, teachCost = 0, buy = {} }
	for _, t in ipairs(techs) do
		local target = plan and plan.ranks[t.name]
		if target and target > petRank(known, t.name) then
			local state = self:State(t, target, target, known)
			local rk = t.ranks[target] or {}
			if state == "teach" then
				out.teach[#out.teach + 1] = { name = t.name, rank = target, cost = rk.cost or 0 }
				out.teachCost = out.teachCost + (rk.cost or 0)
			elseif state == "buy" then
				out.buy[#out.buy + 1] = { name = t.name, rank = target, cost = rk.buy.cost, level = rk.buy.level }
			elseif state == "tame" then
				out.tame[#out.tame + 1] = { name = t.name, rank = target }
			end
		end
	end
	return out
end

function Beast:Plans(db, key)
	db.petPlans[key] = db.petPlans[key] or { list = {}, active = 1 }
	return db.petPlans[key]
end

---------------------------------------------------------------------------
-- Où apprivoiser : sources branchables (porte ouverte pour qu'Hydre devienne un jour autonome sur ce sujet)
---------------------------------------------------------------------------
-- Une source = { key, label, available = function() » vrai si utilisable, open = function(name, rank) }.
-- Aujourd'hui : Forever Bestiary (addon d'un autre auteur, s'il est installé : Hydre ouvre seulement sa fenêtre, sans
-- lire ni copier ses données). Demain : les relevés d'Hydre (voir Observe), une fois assez fournis.
Beast.sources = {}

function Beast:AddSource(src)
	self.sources[#self.sources + 1] = src
end

function Beast:Source()
	for _, src in ipairs(self.sources) do
		local ok, yes = pcall(src.available)
		if ok and yes then return src end
	end
end

Beast:AddSource({
	key = "foreverbestiary",
	label = "Forever Bestiary",
	available = function()
		local A = _G.C_AddOns
		local loaded = A and A.IsAddOnLoaded and A.IsAddOnLoaded("ForeverBestiaryPetHunter")
		return loaded and type(_G.FBPetHunter_Toggle) == "function"
	end,
	open = function() _G.FBPetHunter_Toggle() end,
})

-- Relevé d'Hydre, pour le jour où il saura dire seul où apprivoiser : chaque familier invoqué (famille, niveau, zone)
-- et les rangs de techniques qu'il connaît. db.beastSeen[famille][« nom#rang »] = { level = plus bas niveau vu, zone, at }
function Beast:Observe(db, family, level, zone, known, now)
	if not family then return end
	db.beastSeen[family] = db.beastSeen[family] or {}
	local seen = db.beastSeen[family]
	for k in pairs(known or {}) do
		local s = seen[k]
		if not s or (level and level < (s.level or 999)) then
			seen[k] = { level = level, zone = zone, at = now }
		end
	end
end
