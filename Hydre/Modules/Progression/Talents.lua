-- Hydre, module Progression : talents (3.1), sans interface. Testé hors du jeu (tools/tests/run.lua).
-- Lecture des talents (système de « traits », le seul qui marche sur Forever : un seul arbre de nœuds, que la position
-- découpe en trois arbres), journal (chaque rang pris : niveau, date, temps de jeu), plans par classe.
--
-- Rangé dans HydreDB.moduleSettings.progression (module.db) :
--   chars[clé du perso] = { ranks = { [nœud] = rang }, spent, free, level, at,
--                           before = { spent, level, at },            -- points pris avant Hydre (premier relevé)
--                           journal = { { node, name, rank, max, level, at, played } | { reset = true, level, at } } }
--   trees[CLASSE] = { nodes = { { node, name, icon, tree, col, row, max, edges = { nœud, … } } }, at }
--   plans[CLASSE] = { list = { { name, steps = { nœud, … } } }, active = n° }   -- un point par niveau dès le 10
local Hydre = _G.Hydre

local P = Hydre.Progression or {}
Hydre.Progression = P -- espace des fichiers du module (Talents, TalentsUI, Progression)

local Talents = {}
P.Talents = Talents

local FIRST_LEVEL = 10 -- premier point de talent
local TREE_GAP = 1000  -- écart horizontal qui sépare deux arbres (relevé : plus de 2 000 entre arbres, 600 dedans)
local CELL = 600       -- pas d'une case à l'autre dans un arbre
Talents.FIRST_LEVEL = FIRST_LEVEL

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

---------------------------------------------------------------------------
-- Lecture dans le jeu
---------------------------------------------------------------------------
local function definition(TR, cfg, n)
	local entry = n.activeEntry and n.activeEntry.entryID or (n.entryIDs and n.entryIDs[1])
	local okE, e = call(TR.GetEntryInfo, cfg, entry)
	if not (okE and e and e.definitionID) then return nil end
	local okD, d = call(TR.GetDefinitionInfo, e.definitionID)
	if not (okD and d) then return nil end
	local name, icon = safe(d.overrideName), safe(d.overrideIcon)
	local spell = safe(d.spellID)
	local S = _G.C_Spell
	if (not name or name == "") and spell and S then
		local ok, v = call(S.GetSpellName, spell)
		name = ok and safe(v) or nil
	end
	if not icon and spell and S then
		local ok, v = call(S.GetSpellTexture, spell)
		icon = ok and safe(v) or nil
	end
	return name, icon, spell
end

-- Talents du perso connecté : { cfg, free, spent, nodes = { { node, name, icon, x, y, rank, max, edges } } },
-- ou nil si le jeu ne les donne pas (encore).
function Talents:Read()
	local CT, TR = _G.C_ClassTalents, _G.C_Traits
	if not (CT and TR) then return nil end
	local ok, cfg = call(CT.GetActiveConfigID)
	cfg = ok and safe(cfg)
	if not cfg then return nil end
	local okI, info = call(TR.GetConfigInfo, cfg)
	local trees = okI and info and info.treeIDs
	if not (trees and trees[1]) then return nil end
	local data = { cfg = cfg, free = 0, spent = 0, nodes = {} }
	for _, tree in ipairs(trees) do
		local okC, cur = call(TR.GetTreeCurrencyInfo, cfg, tree, false)
		if okC and type(cur) == "table" then
			for _, c in ipairs(cur) do
				data.free = data.free + (safe(c.quantity) or 0)
				data.spent = data.spent + (safe(c.spent) or 0)
			end
		end
		self:ReadNodes(TR, cfg, tree, data.nodes)
	end
	if #data.nodes == 0 then return nil end
	return data
end

-- Nœuds d'un arbre (ajoutés à out) : { node, name, icon, x, y, rank, max, edges }.
function Talents:ReadNodes(TR, cfg, tree, out)
	local okN, nodes = call(TR.GetTreeNodes, tree)
	for _, node in ipairs(okN and nodes or {}) do
		local okD, n = call(TR.GetNodeInfo, cfg, node)
		if okD and n and n.isVisible ~= false then
			local name, icon, spell = definition(TR, cfg, n)
			local edges = {}
			for _, ed in ipairs(n.visibleEdges or {}) do edges[#edges + 1] = safe(ed.targetNode) end
			out[#out + 1] = {
				node = node, name = name or "?", icon = icon, spell = spell,
				x = safe(n.posX) or 0, y = safe(n.posY) or 0,
				rank = safe(n.activeRank) or 0, max = safe(n.maxRanks) or 1, edges = edges,
			}
		end
	end
	return out
end

-- Numéro de l'arbre de talents de chaque classe sur Forever (relevé en jeu par /hydre arbres, 0.3.11) : le jeu donne
-- aussi les arbres des autres classes, ce qui permet de préparer un plan sans avoir connecté un perso de la classe.
Talents.CLASS_TREES = {
	WARRIOR = 1117, PALADIN = 1100, HUNTER = 1091, ROGUE = 1111, PRIEST = 1114,
	SHAMAN = 1082, MAGE = 1112, WARLOCK = 1116, DRUID = 1089,
}

-- Dispositions des arbres de toutes les classes : { [CLASSE] = disposition } (classes illisibles absentes).
function Talents:ReadAllClasses()
	local CT, TR = _G.C_ClassTalents, _G.C_Traits
	if not (CT and TR) then return {} end
	local ok, cfg = call(CT.GetActiveConfigID)
	cfg = ok and safe(cfg)
	if not cfg then return {} end
	local all = {}
	for class, tree in pairs(self.CLASS_TREES) do
		local nodes = self:ReadNodes(TR, cfg, tree, {})
		if #nodes > 0 then all[class] = (self:Layout(nodes)) end
	end
	return all
end

-- Place un point dans un nœud et valide (hors combat). Rend vrai si le jeu l'a accepté.
function Talents:Purchase(cfg, node)
	local TR = _G.C_Traits
	if not TR or (_G.InCombatLockdown and _G.InCombatLockdown()) then return false end
	local ok, done = call(TR.PurchaseRank, cfg, node)
	if not (ok and done) then return false end
	local okC = call(TR.CommitConfig, cfg)
	return okC
end

---------------------------------------------------------------------------
-- Calculs (sans le jeu)
---------------------------------------------------------------------------
-- Découpe le nœuds en arbres (écarts horizontaux) et en cases : rend { { node, name, icon, tree, col, row, max, edges } }
-- et le nombre d'arbres.
function Talents:Layout(nodes)
	local xs = {}
	local minY
	for _, n in ipairs(nodes) do
		xs[#xs + 1] = n.x
		minY = math.min(minY or n.y, n.y)
	end
	table.sort(xs)
	local bounds = {} -- bord gauche de chaque arbre
	local prev
	for _, x in ipairs(xs) do
		if not prev or x - prev > TREE_GAP then bounds[#bounds + 1] = x end
		prev = x
	end
	-- plus de 3 arbres (chasseur : un talent isolé, loin à droite) : on garde les 3 plus fournis, dans l'ordre
	local function treeOf(x)
		local tree = 1
		for i, b in ipairs(bounds) do
			if x >= b then tree = i end
		end
		return tree
	end
	if #bounds > 3 then
		local count = {}
		for _, n in ipairs(nodes) do
			local t = treeOf(n.x)
			count[t] = (count[t] or 0) + 1
		end
		local order = {}
		for i in ipairs(bounds) do order[i] = i end
		table.sort(order, function(a, b) return (count[a] or 0) > (count[b] or 0) end)
		local keep = { [order[1]] = true, [order[2]] = true, [order[3]] = true }
		local kept, newBounds = {}, {}
		for i, b in ipairs(bounds) do
			if keep[i] then newBounds[#newBounds + 1] = b end
		end
		for _, n in ipairs(nodes) do
			if keep[treeOf(n.x)] then kept[#kept + 1] = n end
		end
		nodes, bounds = kept, newBounds
	end
	local out = {}
	for _, n in ipairs(nodes) do
		local tree = treeOf(n.x)
		out[#out + 1] = {
			node = n.node, name = n.name, icon = n.icon, spell = n.spell, max = n.max, edges = n.edges,
			tree = tree,
			col = math.floor((n.x - bounds[tree]) / CELL + 0.5),
			row = math.floor((n.y - (minY or 0)) / CELL + 0.5),
		}
	end
	table.sort(out, function(a, b)
		if a.tree ~= b.tree then return a.tree < b.tree end
		if a.row ~= b.row then return a.row < b.row end
		return a.col < b.col
	end)
	return out, #bounds
end

-- Temps de jeu estimé maintenant : dernier /played relevé + séances jouées depuis. nil si jamais relevé.
function Talents:PlayedNow(c, now)
	if not (c and c.played and c.playedAt) then return nil end
	local extra = 0
	for _, s in ipairs(c.sessions or {}) do
		local a = math.max(s.s or 0, c.playedAt)
		local b = math.min(s.e or now, now)
		if b > a then extra = extra + (b - a) end
	end
	return c.played + extra
end

-- Met à jour la fiche Progression d'un perso avec un relevé. Rend la fiche et la liste des rangs nouvellement pris.
-- c = fiche du noyau (niveau, temps de jeu) ; info = { node = { name, max } } pour nommer les étapes.
function Talents:Record(m, data, level, now, c)
	local ranks = {}
	for _, n in ipairs(data.nodes) do ranks[n.node] = n.rank end
	local fresh = {}
	if not m.ranks then
		-- premier relevé : ce qui est déjà pris l'a été avant Hydre (date inconnue)
		m.before = { spent = data.spent, level = level, at = now }
		m.journal = {}
	elseif data.spent == 0 and (m.spent or 0) > 0 and data.free == 0 then
		return m, fresh -- relevé vide alors que des points étaient pris : le jeu n'est pas prêt, on n'y touche pas
	else
		m.journal = m.journal or {}
		if data.spent < (m.spent or 0) then
			m.journal[#m.journal + 1] = { reset = true, level = level, at = now }
		end
		local played = self:PlayedNow(c, now)
		for _, n in ipairs(data.nodes) do
			local old = (m.ranks[n.node] or 0)
			if data.spent < (m.spent or 0) then old = 0 end -- après une réinitialisation, tout repart de zéro
			for r = old + 1, n.rank do
				local step = { node = n.node, name = n.name, rank = r, max = n.max, level = level, at = now, played = played }
				m.journal[#m.journal + 1] = step
				fresh[#fresh + 1] = step
			end
		end
	end
	m.ranks, m.spent, m.free, m.level, m.at = ranks, data.spent, data.free, level, now
	return m, fresh
end

-- Plan : nombre de points prévus par nœud.
function Talents:Planned(plan)
	local count = {}
	for _, node in ipairs(plan and plan.steps or {}) do count[node] = (count[node] or 0) + 1 end
	return count
end

-- Plan tel qu'il est au niveau donné (curseur « Points dépensés », 0.7.59) : ses étapes jusqu'à ce niveau
-- (une par niveau dès le 10). Rend le plan lui-même si le niveau couvre tout.
function Talents:PlanAt(plan, level)
	local steps = plan and plan.steps or {}
	local n = math.max(0, (level or 0) - FIRST_LEVEL + 1)
	if n >= #steps then return plan end
	local out = {}
	for i = 1, n do out[i] = steps[i] end
	return { name = plan.name, steps = out }
end

-- Étapes du plan pas encore prises par le perso (ranks), dans l'ordre : { { index, node, rank, level } }.
-- Une étape est faite quand le perso a au moins ce rang dans ce nœud.
function Talents:Upcoming(plan, ranks, limit)
	local out, used = {}, {}
	for i, node in ipairs(plan and plan.steps or {}) do
		used[node] = (used[node] or 0) + 1
		if used[node] > ((ranks or {})[node] or 0) then
			out[#out + 1] = { index = i, node = node, rank = used[node], level = FIRST_LEVEL + i - 1 }
			if limit and #out >= limit then break end
		end
	end
	return out
end

-- Règles des arbres : une rangée s'ouvre tous les 5 points mis dans l'arbre ; un talent relié par un trait à un talent
-- au-dessus (prérequis) demande que celui-ci soit à son rang maximum.
local ROW_POINTS = 5
Talents.ROW_POINTS = ROW_POINTS
Talents.MAX_POINTS = 60 - FIRST_LEVEL + 1 -- 51 points de talent du niveau 10 au niveau 60

-- Peut-on ajouter un point à ce nœud dans le plan ? Rend vrai, ou faux et la raison :
--   { kind = "max" } | { kind = "row", need = points, tree = n° } | { kind = "prereq", node = nœud prérequis }
function Talents:CanAdd(nodes, plan, node)
	local planned = self:Planned(plan)
	local byNode, perTree, required = {}, {}, {}
	for _, n in ipairs(nodes or {}) do
		byNode[n.node] = n
		perTree[n.tree] = (perTree[n.tree] or 0) + (planned[n.node] or 0)
	end
	-- un trait relie deux talents ; certains arbres le donnent dans les deux sens : le prérequis est toujours celui
	-- du dessus (rangée plus haute), jamais celui du dessous (chasseur : Courroux bestial n'est pas requis pour
	-- Intimidation, c'est l'inverse)
	for _, n in ipairs(nodes or {}) do
		for _, target in ipairs(n.edges or {}) do
			local t = byNode[target]
			if t and (n.row or 0) < (t.row or 0) then
				required[target] = required[target] or {}
				table.insert(required[target], n.node)
			end
		end
	end
	local n = byNode[node]
	if not n then return false, { kind = "max" } end
	if (planned[node] or 0) >= (n.max or 1) then return false, { kind = "max" } end
	-- un point par niveau du 10 au 60 : 51 points au plus dans un plan
	if #(plan and plan.steps or {}) >= self.MAX_POINTS then return false, { kind = "full" } end
	local need = (n.row or 0) * ROW_POINTS
	if (perTree[n.tree] or 0) < need then return false, { kind = "row", need = need, tree = n.tree } end
	for _, src in ipairs(required[node] or {}) do
		local s = byNode[src]
		if s and (planned[src] or 0) < (s.max or 1) then return false, { kind = "prereq", node = src } end
	end
	return true
end

-- Ajoute un point au plan si les règles le permettent (nodes : disposition de l'arbre). Rend vrai, ou faux et la raison.
function Talents:AddStep(plan, node, nodes)
	local ok, why = self:CanAdd(nodes, plan, node)
	if not ok then return false, why end
	plan.steps[#plan.steps + 1] = node
	return true
end

-- Plans d'une classe (créés au besoin) et plan actif.
function Talents:Plans(db, class)
	db.plans[class] = db.plans[class] or { list = {}, active = 1 }
	return db.plans[class]
end

function Talents:ActivePlan(db, class)
	local p = db.plans[class]
	return p and p.list[p.active or 1] or nil
end
