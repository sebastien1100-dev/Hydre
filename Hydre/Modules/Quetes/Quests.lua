-- Hydre, module Quêtes (étape 6) : calculs sans interface (testés hors du jeu, tools/tests/run.lua).
-- La base des quêtes vient de l'addon QuestieDB installé à côté (lu en jeu par Quetes.lua, rien n'est copié) :
-- Quests:Index la résume en une table simple { [n°] = { lvl, req, zone, races, classes } } ; le reste ne travaille
-- que sur cette table, sur les fiches des persos (Hydre.db.chars) et sur les quêtes faites / en cours relevées.
local Hydre = _G.Hydre

local Q = {}
Hydre.Quetes = Hydre.Quetes or {}
Hydre.Quetes.Quests = Q

local band = _G.bit and _G.bit.band

-- Bits des races et des classes dans les masques de la base (numéro du jeu - 1).
local RACE_BIT = { Human = 1, Orc = 2, Dwarf = 4, NightElf = 8, Scourge = 16, Tauren = 32, Gnome = 64, Troll = 128,
	Goblin = 256, BloodElf = 512, Draenei = 1024 }
local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, DEATHKNIGHT = 32, SHAMAN = 64,
	MAGE = 128, WARLOCK = 256, MONK = 512, DRUID = 1024 }
-- Catégories de classe (zone négative de la base) » classe
local CLASS_SORT = { [-61] = "WARLOCK", [-81] = "WARRIOR", [-82] = "SHAMAN", [-141] = "PALADIN", [-161] = "MAGE",
	[-162] = "ROGUE", [-261] = "HUNTER", [-262] = "PRIEST", [-263] = "DRUID" }
Q.CLASS_SORT = CLASS_SORT

-- Quête ouverte à toutes les races (masque 0) mais donnée par un PNJ d'un seul camp (les champs de bataille ont une
-- version Alliance et une version Horde) : masque des races de ce camp. side : « A », « H » (NpcDB.friendlyToFaction).
local SIDE_MASK = { A = 1 + 4 + 8 + 64, H = 2 + 16 + 32 + 128 }
function Q:SideRaces(races, side)
	if (races or 0) ~= 0 then return races end
	return SIDE_MASK[side or ""] or races or 0
end

-- Le perso peut-il prendre cette quête (race, classe) ? Race ou classe inconnue : oui.
function Q:Allowed(q, c)
	if not band then return true end
	local rb = c and RACE_BIT[c.race or ""]
	if rb and q.races and q.races ~= 0 and band(q.races, rb) == 0 then return false end
	local cb = c and CLASS_BIT[c.class or ""]
	if cb and q.classes and q.classes ~= 0 and band(q.classes, cb) == 0 then return false end
	return true
end

-- Niveau en dessous duquel une quête est grise (ne rapporte presque plus), comme le jeu Classic.
function Q:GrayLevel(lvl)
	if lvl <= 5 then return 0 end
	if lvl <= 39 then return lvl - 5 - math.floor(lvl / 10) end
	if lvl <= 59 then return lvl - 1 - math.floor(lvl / 5) end
	return lvl - 9
end

-- Couleur de difficulté d'une quête pour un perso : nom de couleur du thème (gris, vert, jaune, orange, rouge).
function Q:Difficulty(qlvl, lvl)
	local d = (qlvl or 0) - (lvl or 1)
	if d >= 5 then return "diff4" end
	if d >= 3 then return "diff0" end
	if d >= -2 then return "gold" end
	if (qlvl or 0) > self:GrayLevel(lvl or 1) then return "gain" end
	return "text3"
end

-- Clé de la zone d'une quête : n° de zone (> 0), « classe » (catégorie de classe), « autres » (le reste).
function Q:ZoneKey(q)
	local z = q.zone or 0
	if z > 0 then return z end
	if CLASS_SORT[z] then return "class" end
	return "other"
end

-- État d'une quête pour un perso : done (faite), prog (en cours), high (niveau requis pas atteint), todo.
-- done, log : { [n°] = true } (relevés de ce perso).
function Q:State(id, q, c, done, log)
	if done and done[id] then return "done" end
	if log and log[id] then return "prog" end
	if (q.req or 0) > (c and c.level or 1) then return "high" end
	return "todo"
end

-- Zones pour un perso : { { key, min, max, total, done } }, triées par niveau puis par clé. Seules les quêtes qu'il
-- peut prendre comptent. names(key) » nom affiché (pour trier à niveau égal).
function Q:Zones(index, c, done, names)
	local by = {}
	for id, q in pairs(index) do
		if self:Allowed(q, c) then
			local key = self:ZoneKey(q)
			local z = by[key]
			if not z then
				z = { key = key, total = 0, done = 0 }
				by[key] = z
			end
			z.total = z.total + 1
			if done and done[id] then z.done = z.done + 1 end
			local lvl = q.lvl or 0
			if lvl > 0 then
				z.min = math.min(z.min or lvl, lvl)
				z.max = math.max(z.max or lvl, lvl)
			end
		end
	end
	local list = {}
	for _, z in pairs(by) do list[#list + 1] = z end
	local function rank(z) return type(z.key) == "number" and 0 or (z.key == "class" and 1 or 2) end
	table.sort(list, function(a, b)
		if rank(a) ~= rank(b) then return rank(a) < rank(b) end
		if (a.min or 0) ~= (b.min or 0) then return (a.min or 0) < (b.min or 0) end
		local na, nb = names and names(a.key) or tostring(a.key), names and names(b.key) or tostring(b.key)
		return na < nb
	end)
	return list
end

-- Quêtes d'une zone pour un perso, triées par niveau puis par n° : { { id, q, state } }. notDone : sans les faites.
function Q:ZoneQuests(index, key, c, done, log, notDone)
	local list = {}
	for id, q in pairs(index) do
		if self:ZoneKey(q) == key and self:Allowed(q, c) then
			local st = self:State(id, q, c, done, log)
			if not (notDone and st == "done") then list[#list + 1] = { id = id, q = q, state = st } end
		end
	end
	table.sort(list, function(a, b)
		if (a.q.lvl or 0) ~= (b.q.lvl or 0) then return (a.q.lvl or 0) < (b.q.lvl or 0) end
		return a.id < b.id
	end)
	return list
end

-- Résumé d'un perso : faites, en cours, quêtes qu'il peut prendre.
function Q:Summary(index, c, done, log)
	local n, d, p = 0, 0, 0
	for id, q in pairs(index) do
		if self:Allowed(q, c) then
			n = n + 1
			if done and done[id] then d = d + 1 elseif log and log[id] then p = p + 1 end
		end
	end
	return d, p, n
end

-- Autres persos du compte qui ont fait une quête : liste de clés, triée. doneBy[clé] = { [n°] = true }.
function Q:DoneBy(id, doneBy, except)
	local out = {}
	for key, set in pairs(doneBy or {}) do
		if key ~= except and set[id] then out[#out + 1] = key end
	end
	table.sort(out)
	return out
end

-- Liste de n° (C_QuestLog.GetAllCompletedQuestIDs) » ensemble { [n°] = true }.
function Q:Set(list)
	local set = {}
	for _, id in ipairs(list or {}) do
		if type(id) == "number" then set[id] = true end
	end
	return set
end
