-- Hydre, module Savoir-faire : métiers de récolte (4.5), sans interface. Testé hors du jeu (tools/tests/run.lua).
-- Maquette validée : docs/maquette-metiers-recolte.png. « Où monter » : zones conseillées pour le niveau d'un perso,
-- d'après la table de départ (GatherData.lua) et le relevé d'Hydre (ce que les persos du compte ont récolté, où).
--
-- Couleur d'une ressource pour un niveau de métier (comme le jeu) : en dessous du niveau requis, pas récoltable ;
-- orange jusqu'à requis + 25, jaune jusqu'à + 50, vert jusqu'à + 100, puis gris.
-- Dépeçage : niveau requis d'une bête selon son niveau (1 jusqu'au niveau 10, (niveau - 10) x 10 jusqu'au 20,
-- niveau x 5 au-delà). Pêche : niveau minimum estimé d'une zone (niveau max de la zone x 5 - 25), puis relevé.
--
-- Rangé dans module.db :
--   gathered[sorte][n° de carte] = { at, who, lo, hi, items = { [n° d'objet] = quantité } }
--   (sorte : "mining", "herb", "skin", "fish" ; lo, hi : niveaux de métier où l'on y a récolté)
local Hydre = _G.Hydre

local P = Hydre.SavoirFaire or {}
Hydre.SavoirFaire = P

local Gather = {}
P.Gather = Gather

Gather.KINDS = { "mining", "herb", "skin", "fish" }

-- Sorte d'un métier d'après son nom (liste L.SF_GATHER, dans l'ordre de KINDS), ou nil (métier de fabrication).
function Gather:Kind(prof, names)
	local i = 0
	for w in (names or ""):gmatch("[^,]+") do
		i = i + 1
		if w == prof then return self.KINDS[i] end
	end
end

function Gather:Diff(req, skill)
	if not req or not skill or skill < req then return nil end
	local d = skill - req
	if d < 25 then return 0 end
	if d < 50 then return 1 end
	if d < 100 then return 2 end
	return 3
end

function Gather:SkinReq(level)
	if level <= 10 then return 1 end
	if level <= 20 then return (level - 10) * 10 end
	return level * 5
end

function Gather:FishMin(zone)
	return math.max(1, zone[2] * 5 - 25)
end

local POINTS = { [0] = 3, [1] = 2, [2] = 1, [3] = 0 }

-- Zones conseillées pour un niveau : { { map, lvl = { min, max }, res = { { id, req, diff, seen } }, score,
-- confirmed, label } }, des plus utiles aux moins utiles ; et le prochain palier (ressource ou zone) : { id, req }.
-- data : P.GatherData ; gathered : db.gathered[sorte] (relevé) ou {}.
function Gather:Zones(kind, skill, data, gathered)
	gathered = gathered or {}
	local zones, out = {}, {}
	local function zone(map)
		local z = zones[map]
		if not z then
			z = { map = map, lvl = data.zones[map], res = {}, score = 0, confirmed = gathered[map] ~= nil }
			zones[map] = z
			out[#out + 1] = z
		end
		return z
	end
	local nextRes
	if kind == "mining" or kind == "herb" then
		local list = data[kind] or {}
		local reqOf = {}
		for _, r in ipairs(list) do
			local id, req = r[1], r[2]
			reqOf[id] = req
			if req > skill and (not nextRes or req < nextRes.req) then nextRes = { id = id, req = req } end
			for _, map in ipairs(r[3]) do
				local z = zone(map)
				local seen = gathered[map] and gathered[map].items and gathered[map].items[id]
				z.res[#z.res + 1] = { id = id, req = req, diff = self:Diff(req, skill), seen = seen ~= nil }
			end
		end
		-- relevé : ressources récoltées dans une zone que la table ne connaît pas
		for map, g in pairs(gathered) do
			for id in pairs(g.items or {}) do
				local z = zone(map)
				local known = false
				for _, r in ipairs(z.res) do
					if r.id == id then known = true end
				end
				if not known and reqOf[id] then
					z.res[#z.res + 1] = { id = id, req = reqOf[id], diff = self:Diff(reqOf[id], skill), seen = true }
				end
			end
		end
		for _, z in ipairs(out) do
			for _, r in ipairs(z.res) do
				if r.diff then z.score = z.score + POINTS[r.diff] end
			end
			table.sort(z.res, function(a, b) return a.req > b.req end)
		end
	elseif kind == "skin" then
		for map, lvl in pairs(data.zones) do
			local best
			for level = lvl[2], lvl[1], -1 do
				local d = self:Diff(self:SkinReq(level), skill)
				if d then
					best = { level = level, diff = d }
					break
				end
			end
			local reqLow = self:SkinReq(lvl[1])
			if reqLow > skill and (not nextRes or reqLow < nextRes.req) then nextRes = { req = reqLow, map = map } end
			if best then
				local z = zone(map)
				z.beasts = { lvl[1], best.level }
				z.res[1] = { req = self:SkinReq(best.level), diff = best.diff }
				z.score = POINTS[best.diff]
			end
		end
	elseif kind == "fish" then
		for map, lvl in pairs(data.zones) do
			local g = gathered[map]
			local min = g and g.lo and math.min(g.lo, self:FishMin(lvl)) or self:FishMin(lvl)
			if min <= skill then
				local z = zone(map)
				z.fish = min
				z.score = min -- la zone la plus difficile qu'on peut pêcher : meilleurs poissons
			elseif not nextRes or min < nextRes.req then
				nextRes = { req = min, map = map }
			end
		end
	end
	local keep = {}
	for _, z in ipairs(out) do
		if z.lvl and z.score > 0 then
			if z.confirmed then z.score = z.score + 0.5 end
			keep[#keep + 1] = z
		end
	end
	table.sort(keep, function(a, b)
		if a.score ~= b.score then return a.score > b.score end
		return a.lvl[1] < b.lvl[1]
	end)
	return keep, nextRes
end

-- Relevé d'une récolte : sorte, carte, objets ramassés, niveau du métier du perso, clé du perso, date.
function Gather:Record(db, kind, map, items, skill, key, now)
	if not (kind and map) then return end
	db.gathered = db.gathered or {}
	db.gathered[kind] = db.gathered[kind] or {}
	local g = db.gathered[kind][map] or { items = {} }
	db.gathered[kind][map] = g
	g.at, g.who = now, key
	if skill then
		g.lo = math.min(g.lo or skill, skill)
		g.hi = math.max(g.hi or skill, skill)
	end
	for id, n in pairs(items) do g.items[id] = (g.items[id] or 0) + n end
end

-- Sorte d'un butin d'après ses objets : minerai, herbe, cuir (table de départ) ; pêche : fishing = true.
function Gather:KindOfLoot(items, data, fishing)
	if fishing then return "fish" end
	local sets = {}
	for _, kind in ipairs({ "mining", "herb" }) do
		for _, r in ipairs(data[kind] or {}) do sets[r[1]] = kind end
	end
	for _, id in ipairs(data.leather or {}) do sets[id] = "skin" end
	for id in pairs(items) do
		if sets[id] then return sets[id] end
	end
end
