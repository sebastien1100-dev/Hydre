-- Hydre, module Progression (étape 3) : la montée en niveau. 3.1 : talents (journal automatique, plans par classe, rappel
-- et placement automatique des points). 3.2 : maître de classe (relevé des sorts et des prix, sorts sautés par classe,
-- « Apprendre la sélection », achat automatique, rappel au passage de niveau). 3.3 : XP (gains par jour, part des
-- quêtes, passages de niveau, séance ; XP par heure, temps avant le niveau suivant).
-- Ne dépend que du noyau (fiches des persos : Core/Data.lua).
local Hydre = _G.Hydre
local L = Hydre.L
local Data = Hydre.Data

local time = _G.time
local UnitLevel = _G.UnitLevel

local P = Hydre.Progression
local Talents = P.Talents
local Trainer = P.Trainer
local UI = P.TalentsUI
local TrainerUI = P.TrainerUI
local XP = P.XP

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

---------------------------------------------------------------------------
-- Maître de classe
---------------------------------------------------------------------------
function P.RefreshAll()
	UI:Refresh()
	TrainerUI:RefreshPanel()
end

local trainerOpen, buying = false, false

-- Relevé de la liste du maître (sorts, rangs, niveaux, prix) pour la classe et le perso connectés.
local function readTrainer()
	local key, c = Data:Key(), Data:Current()
	if not (key and c and c.class and Trainer:IsClassTrainer()) then return false end
	local cat = Trainer:Catalog(module.db, c.class)
	Trainer:Record(module.db, c.class, key, Trainer:Read(cat and cat.spells), UnitLevel("player") or c.level or 0, time())
	return true
end

-- Achète les sorts choisis disponibles, du moins cher au plus cher, sans dépasser l'or ; un par un (la liste du
-- maître change après chaque achat : chaque sort est retrouvé par son nom et son rang avant d'être acheté).
function P.BuySelection(manual)
	if buying or not trainerOpen then return end
	local key, c = Data:Key(), Data:Current()
	if not (key and c and c.class) then return end
	local db = module.db
	local talents = Trainer:TalentNames(db.trees[c.class], db.chars[key] and db.chars[key].ranks,
		Talents:Planned(Talents:ActivePlan(db, c.class)))
	local cat = Trainer:Catalog(db, c.class)
	local spells = cat and cat.spells
	local list, left, total = Trainer:BuyList(Trainer:Read(spells), db.skips[c.class], talents,
		_G.GetMoney and _G.GetMoney() or 0)
	if #list == 0 then
		if manual and #left > 0 then Hydre:Print(L.PROG_TRAIN_NO_GOLD, #left) end
		return
	end
	buying = true
	local bought = 0
	local function step(i)
		if i > #list or not trainerOpen then
			buying = false
			Hydre:Print(L.PROG_TRAIN_BOUGHT, bought, Hydre:FormatMoneyText(total))
			if #left > 0 then Hydre:Print(L.PROG_TRAIN_NO_GOLD, #left) end
			readTrainer()
			P.RefreshAll()
			return
		end
		local want = list[i]
		for _, s in ipairs(Trainer:Read(spells)) do
			if s.name == want.name and s.rank == want.rank and s.category == "available" then
				if Trainer:Buy(s) then bought = bought + 1 end
				break
			end
		end
		Hydre:After(0.4, function() step(i + 1) end)
	end
	step(1)
end

local function trainerShown()
	trainerOpen = true
	Hydre:After(0.2, function()
		if not (trainerOpen and readTrainer()) then return end
		TrainerUI:ShowPanel()
		P.RefreshAll()
		if module.db.trainerAuto then P.BuySelection(false) end
	end)
end

local function trainerUpdated()
	if not trainerOpen or buying then return end
	if readTrainer() then P.RefreshAll() end
end

local function trainerClosed()
	trainerOpen = false
	TrainerUI:HidePanel()
end

-- Rappel au passage de niveau : les sorts choisis à apprendre maintenant chez le maître.
local function trainerRemind(level)
	local key, c = Data:Key(), Data:Current()
	if not (module.db.trainerRemind and key and c and c.class and Trainer:Catalog(module.db, c.class)) then return end
	local db = module.db
	local talents = Trainer:TalentNames(db.trees[c.class], db.chars[key] and db.chars[key].ranks,
		Talents:Planned(Talents:ActivePlan(db, c.class)))
	local sum = Trainer:Summary(db, c.class, key, level, talents)
	if sum.now.n > 0 then
		Hydre:Print(L.PROG_TRAIN_REMIND, level, sum.now.n, Hydre:FormatMoneyText(sum.now.cost))
	end
end

---------------------------------------------------------------------------
-- XP : chaque gain, les quêtes rendues, les passages de niveau
---------------------------------------------------------------------------
local function sessionStart(c)
	local s = c.sessions and c.sessions[#c.sessions]
	return s and s.s or 0
end

local function readXP()
	local key, c = Data:Key(), Data:Current()
	if not (key and c) then return end
	local level, xp, max = UnitLevel("player"), _G.UnitXP and _G.UnitXP("player"), _G.UnitXPMax and _G.UnitXPMax("player")
	if _G.issecretvalue and (_G.issecretvalue(xp) or _G.issecretvalue(max)) then return end
	if not (level and xp and max) then return end
	XP:Record(XP:Entry(module.db, key), level, xp, max, time(), sessionStart(c))
end

local function questXP(_, amount)
	local key = Data:Key()
	if not key or (_G.issecretvalue and _G.issecretvalue(amount)) then return end
	XP:Quest(XP:Entry(module.db, key), tonumber(amount), time())
end

local function levelXP(level)
	local key, c = Data:Key(), Data:Current()
	if not (key and c) then return end
	XP:LevelUp(XP:Entry(module.db, key), tonumber(level) or UnitLevel("player") or 0, time(),
		Talents:PlayedNow(c, time()), c.playedLevel)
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
		trainer = {},       -- [CLASSE] = sorts du maître relevés (Modules/Progression/Trainer.lua)
		trainerChars = {},  -- [clé du perso] = sorts pas encore appris à sa dernière visite
		skips = {},         -- [CLASSE] = sorts sautés par le joueur
		trainerAuto = false,   -- acheter tout seul les sorts choisis à l'ouverture du maître
		trainerRemind = true,  -- rappel des sorts à apprendre au passage de niveau
		xp = {},               -- [clé du perso] = XP par jour, passages de niveau, séance (Modules/Progression/XP.lua)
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
		TrainerUI:SetModule(self)
		for _, event in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "PLAYER_TALENT_UPDATE",
			"CHARACTER_POINTS_CHANGED", "PLAYER_REGEN_ENABLED" }) do
			on(self, event, function() request(false) end)
		end
		on(self, "PLAYER_LEVEL_UP", function(level)
			levelXP(level)
			request(true)
			Hydre:After(1, function() trainerRemind(tonumber(level) or UnitLevel("player") or 0) end)
		end)
		on(self, "PLAYER_XP_UPDATE", function()
			readXP()
			UI:Refresh()
		end)
		on(self, "QUEST_TURNED_IN", questXP)
		Hydre:After(2, readXP) -- premier relevé (point de départ des gains)
		on(self, "TRAINER_SHOW", trainerShown)
		on(self, "TRAINER_UPDATE", trainerUpdated)
		on(self, "TRAINER_CLOSED", trainerClosed)
		self:On("HYDRE_WINDOW_SHOWN", function() UI:Refresh() end)
		self:On("HYDRE_DATA_CHANGED", function() UI:Refresh() end)
		-- à l'entrée dans le monde, les talents ne sont pas tout de suite prêts
		Hydre:After(3, function() request(false) end)
	end,
	OnDisable = function()
		UI:OnDisable()
		trainerClosed()
	end,
})
