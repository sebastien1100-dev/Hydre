-- Hydre, module Progression (étape 3) : la montée en niveau. 3.1 : talents (journal automatique, plans par classe, rappel
-- et placement automatique des points). À venir : 3.2 maître de classe, 3.3 XP.
-- Ne dépend que du noyau (fiches des persos : Core/Data.lua).
local Hydre = _G.Hydre
local L = Hydre.L
local Data = Hydre.Data

local time = _G.time
local UnitLevel = _G.UnitLevel

local P = Hydre.Progression
local Talents = P.Talents
local UI = P.TalentsUI

local module
local failed = false -- placement automatique refusé par le jeu : pas de nouvel essai avant le prochain niveau
local allRead = false -- arbres des autres classes relus une fois par session

local function nodeInfo(class, node)
	local tree = module.db.trees[class]
	for _, n in ipairs(tree and tree.nodes or {}) do
		if n.node == node then return n end
	end
	return {}
end

-- Place le prochain point du plan pour le perso connecté. manual : clic du joueur (message même en cas d'échec).
function P.PlaceNext(manual)
	local data = Talents:Read()
	local c = Data:Current()
	if not (data and c and data.free > 0) then return false end
	local m = module.db.chars[Data:Key()]
	local plan = Talents:ActivePlan(module.db, c.class)
	local u = plan and Talents:Upcoming(plan, m and m.ranks, 1)[1]
	if not u then return false end
	local info = nodeInfo(c.class, u.node)
	if Talents:Purchase(data.cfg, u.node) then
		Hydre:Print(L.PROG_PLACED, info.name or "?", u.rank, info.max or 1)
		return true
	end
	if manual or not failed then Hydre:Print(L.PROG_PLACE_FAILED, info.name or "?") end
	failed = true
	return false
end

local function scan(levelUp)
	local key, c = Data:Key(), Data:Current()
	if not (key and c and c.class) then return end
	local data = Talents:Read()
	if not data then return end
	local now = time()
	local db = module.db
	if not allRead then
		-- arbres de toutes les classes (le jeu les donne) : plans possibles sans perso connecté de la classe
		allRead = true
		for class, nodes in pairs(Talents:ReadAllClasses()) do db.trees[class] = { nodes = nodes, at = now } end
	end
	db.trees[c.class] = { nodes = (Talents:Layout(data.nodes)), at = now }
	db.chars[key] = db.chars[key] or {}
	local m = Talents:Record(db.chars[key], data, UnitLevel("player") or c.level or 0, now, c)
	if levelUp then failed = false end
	if data.free > 0 then
		local plan = Talents:ActivePlan(db, c.class)
		local u = plan and Talents:Upcoming(plan, m.ranks, 1)[1]
		if u and db.auto and not failed then
			P.PlaceNext(false) -- la validation relance un relevé : point suivant au passage suivant
		elseif u and levelUp and db.remind then
			local info = nodeInfo(c.class, u.node)
			Hydre:Print(L.PROG_REMIND, info.name or "?", u.rank, info.max or 1)
		end
	end
	UI:Refresh()
end

-- Relevé regroupé (plusieurs évènements d'affilée = un seul relevé), jamais en combat.
local queued, pendingLevelUp = false, false
local function request(levelUp)
	if levelUp then pendingLevelUp = true end
	if queued then return end
	queued = true
	Hydre:After(0.5, function()
		queued = false
		if not (module and module.running) then return end
		if _G.InCombatLockdown and _G.InCombatLockdown() then return end -- repris à la sortie du combat
		local up = pendingLevelUp
		pendingLevelUp = false
		scan(up)
	end)
end
P.RequestScan = function() request(false) end

local function on(self, event, fn)
	local util = _G.C_EventUtils
	if util and util.IsEventValid and not util.IsEventValid(event) then return end
	pcall(self.On, self, event, fn)
end

module = Hydre:RegisterModule({
	key = "progression",
	name = L.MOD_PROG,
	desc = L.MOD_PROG_DESC,
	defaultOn = true,
	order = 20,
	defaults = {
		chars = {},     -- [clé du perso] = rangs, journal (Modules/Progression/Talents.lua)
		trees = {},     -- [CLASSE] = disposition de l'arbre relevée
		plans = {},     -- [CLASSE] = plans de talents
		auto = false,   -- placer les points du plan tout seul
		remind = true,  -- rappel du prochain talent au passage de niveau
	},
	pages = {
		{
			key = "progression",
			label = L.PAGE_PROG,
			tooltip = L.PAGE_PROG_TIP,
			group = 2,
			order = 1,
			build = function(frame) UI:Build(frame, module) end,
			onShow = function() UI:Refresh() end,
		},
	},
	OnEnable = function(self)
		for _, event in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "PLAYER_TALENT_UPDATE",
			"CHARACTER_POINTS_CHANGED", "PLAYER_REGEN_ENABLED" }) do
			on(self, event, function() request(false) end)
		end
		on(self, "PLAYER_LEVEL_UP", function() request(true) end)
		self:On("HYDRE_WINDOW_SHOWN", function() UI:Refresh() end)
		self:On("HYDRE_DATA_CHANGED", function() UI:Refresh() end)
		-- à l'entrée dans le monde, les talents ne sont pas tout de suite prêts
		Hydre:After(3, function() request(false) end)
	end,
	OnDisable = function()
		UI:OnDisable()
	end,
})
