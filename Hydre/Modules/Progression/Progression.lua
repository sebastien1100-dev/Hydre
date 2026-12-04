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
local Beast = P.Beast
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
	P.TalentsPanel:Refresh()
end

---------------------------------------------------------------------------
-- Maître de classe
---------------------------------------------------------------------------
function P.RefreshAll()
	UI:Refresh()
	P.TalentsPanel:Refresh()
	TrainerUI:RefreshPanel()
end

local trainerOpen, buying = false, false
local trainerMode = "class" -- maître ouvert : « class » (de classe) ou « pet » (des familiers, chasseur)

-- Relevé de la liste du maître (sorts, rangs, niveaux, prix) pour la classe et le perso connectés. Le maître des
-- familiers (ses sorts sont tous des techniques de familier) est rangé à part : catalogue « CLASSE_PET ».
local function readTrainer()
	local key, c = Data:Key(), Data:Current()
	if not (key and c and c.class and Trainer:IsClassTrainer()) then return false end
	local services = Trainer:Read()
	local pet = Trainer:IsPetTrainer(services)
	if pet and c.class ~= "HUNTER" then return false end
	trainerMode = pet and "pet" or "class"
	local catKey, visitKey = TrainerUI:Context(key, c, trainerMode)
	local cat = Trainer:Catalog(module.db, catKey)
	Trainer:Record(module.db, catKey, visitKey, Trainer:Read(cat and cat.spells), UnitLevel("player") or c.level or 0, time())
	return true
end

-- Achète les sorts choisis disponibles, du moins cher au plus cher, sans dépasser l'or ; un par un (la liste du
-- maître change après chaque achat : chaque sort est retrouvé par son nom et son rang avant d'être acheté).
function P.BuySelection(manual)
	if buying or not trainerOpen then return end
	local key, c = Data:Key(), Data:Current()
	if not (key and c and c.class) then return end
	local db = module.db
	local catKey, _, talents = TrainerUI:Context(key, c, trainerMode)
	local cat = Trainer:Catalog(db, catKey)
	local spells = cat and cat.spells
	local list, left, total = Trainer:BuyList(Trainer:Read(spells), db.skips[catKey], talents,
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
			Hydre:Print(L.PROG_TRAIN_BOUGHT, bought, Hydre:FormatMoney(total))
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
		-- une erreur dans une étape ne doit pas laisser l'achat « en cours » jusqu'au /reload
		Hydre:After(0.4, function()
			local ok, err = pcall(step, i + 1)
			if not ok then
				buying = false
				_G.geterrorhandler()(err)
			end
		end)
	end
	step(1)
end

-- Fenêtre « Dressage des bêtes » (chasseur) : techniques connues du chasseur, coûts en points, familier.
local function readBeast()
	local key, c = Data:Key(), Data:Current()
	if not (key and c and c.class == "HUNTER") then return end
	local total, spent = Beast:Points()
	local services = Trainer:Read()
	Beast:Record(module.db, key, services, Beast:PetInfo(), total, spent, time())
	-- coûts complets des rangs (liste construite par Hydre) : rangs connus du familier = grimoire + « déjà appris »
	local known = {}
	for k in pairs(module.db.demonKnown[key] or {}) do known[k] = true end
	for _, s in ipairs(services) do
		if s.category == "used" then known[s.name .. "#" .. s.rank] = true end
	end
	Beast:LearnCosts(module.db, services, known)
end

-- Enseigne au familier les rangs choisis (dressage ouvert), un par un, chacun retrouvé par son nom et son rang.
function P.TeachSelection(list)
	if buying or not Beast:IsOpen() or #list == 0 then return end
	buying = true
	local taught, spentPts = 0, 0
	local function step(i)
		if i > #list or not Beast:IsOpen() then
			buying = false
			Hydre:Print(L.PROG_BEAST_TAUGHT, taught, spentPts)
			readBeast()
			P.RefreshAll()
			return
		end
		local want = list[i]
		for _, s in ipairs(Trainer:Read()) do
			if s.name == want.name and s.rank == want.rank and s.category == "available" then
				if Trainer:Buy(s) then
					taught, spentPts = taught + 1, spentPts + (s.cost or 0)
				end
				break
			end
		end
		-- une erreur dans une étape ne doit pas laisser l'achat « en cours » jusqu'au /reload
		Hydre:After(0.4, function()
			local ok, err = pcall(step, i + 1)
			if not ok then
				buying = false
				_G.geterrorhandler()(err)
			end
		end)
	end
	step(1)
end

-- Barres d'action : après un sort appris (ou une case changée), panneau mis à jour ; remplacement tout seul si
-- le joueur l'a choisi (hors combat ; sinon à la sortie du combat). Regroupé : SPELLS_CHANGED arrive en rafales.
local barsQueued = false
local function barsChanged()
	if barsQueued then return end
	barsQueued = true
	Hydre:After(0.5, function()
		barsQueued = false
		if not (module and module.running) then return end
		if module.db.barsAuto and not (_G.InCombatLockdown and _G.InCombatLockdown()) then
			local n = Trainer:ReplaceOldRanks()
			if n > 0 then Hydre:Print(L.PROG_BARS_DONE, n) end
		end
		TrainerUI:RefreshPanel()
	end)
end

function P.ReplaceBars()
	if _G.InCombatLockdown and _G.InCombatLockdown() then return end
	local n = Trainer:ReplaceOldRanks()
	if n > 0 then Hydre:Print(L.PROG_BARS_DONE, n) end
	Hydre:After(0.3, function() TrainerUI:RefreshPanel() end)
end

local function trainerShown()
	if Beast:IsOpen() then
		readBeast()
		TrainerUI:ShowPanel("beast")
		P.RefreshAll()
		return
	end
	trainerOpen = true
	Hydre:After(0.2, function()
		if not (trainerOpen and readTrainer()) then return end
		TrainerUI:ShowPanel(trainerMode)
		P.RefreshAll()
		if module.db.trainerAuto then P.BuySelection(false) end
	end)
end

local function trainerUpdated()
	if Beast:IsOpen() then
		readBeast()
		P.RefreshAll()
		return
	end
	if not trainerOpen or buying then return end
	if readTrainer() then P.RefreshAll() end
end

local function trainerClosed()
	trainerOpen = false
	TrainerUI:HidePanel()
end

---------------------------------------------------------------------------
-- Grimoires des démons (démoniste) : fenêtre de marchand du maître des démons
---------------------------------------------------------------------------
local merchantOpen = false

-- Grimoire déjà appris par un démon du perso (ce rang ou un rang au-dessus du même sort).
function P.GrimoireKnown(known, g)
	for k in pairs(known or {}) do
		local name, rank = k:match("^(.*)#(%d+)$")
		if name == g.name and (tonumber(rank) or 0) >= g.rank then return true end
	end
	return false
end

function P.InBags(item)
	local CI = _G.C_Item
	if not (item and CI and CI.GetItemCount) then return false end
	local ok, n = pcall(CI.GetItemCount, item)
	return ok and type(n) == "number" and n > 0
end

local function readMerchant()
	local key, c = Data:Key(), Data:Current()
	if not (key and c and c.class == "WARLOCK") then return false end
	local list = Trainer:ReadMerchant()
	if #list == 0 then return false end
	Trainer:RecordGrimoires(module.db, c.class .. "_DEMON", list, time())
	return true
end

-- Achète les grimoires choisis utilisables maintenant (pas appris, pas déjà dans les sacs), du moins cher au plus
-- cher, sans dépasser l'or ; un par un, chaque grimoire retrouvé par son nom et son rang avant l'achat.
function P.BuyGrimoires(manual)
	if buying or not merchantOpen then return end
	local key, c = Data:Key(), Data:Current()
	if not (key and c) then return end
	local catKey, _, _, opts = TrainerUI:Context(key, c, "demons")
	local skips = module.db.skips[catKey] or {}
	local list, money, total, left = {}, _G.GetMoney and _G.GetMoney() or 0, 0, 0
	local all = Trainer:ReadMerchant()
	table.sort(all, function(a, b) return a.cost < b.cost end)
	for _, g in ipairs(all) do
		if g.level <= (c.level or 0) and not skips[Trainer:Key(g.name, g.rank)] and not P.GrimoireKnown(opts.known, g)
			and not P.InBags(g.item) then
			if total + g.cost <= money then
				list[#list + 1] = g
				total = total + g.cost
			else
				left = left + 1
			end
		end
	end
	if #list == 0 then
		if manual and left > 0 then Hydre:Print(L.PROG_TRAIN_NO_GOLD, left) end
		return
	end
	buying = true
	local bought = 0
	local function step(i)
		if i > #list or not merchantOpen then
			buying = false
			Hydre:Print(L.PROG_DEMON_BOUGHT, bought, Hydre:FormatMoney(total))
			if left > 0 then Hydre:Print(L.PROG_TRAIN_NO_GOLD, left) end
			P.RefreshAll()
			return
		end
		local want = list[i]
		for _, g in ipairs(Trainer:ReadMerchant()) do
			if g.name == want.name and g.rank == want.rank then
				if pcall(_G.BuyMerchantItem, g.index, 1) then bought = bought + 1 end
				break
			end
		end
		-- une erreur dans une étape ne doit pas laisser l'achat « en cours » jusqu'au /reload
		Hydre:After(0.4, function()
			local ok, err = pcall(step, i + 1)
			if not ok then
				buying = false
				_G.geterrorhandler()(err)
			end
		end)
	end
	step(1)
end

local function merchantShown()
	merchantOpen = true
	Hydre:After(0.3, function()
		if not (merchantOpen and readMerchant()) then return end
		TrainerUI:ShowPanel("demons")
		P.RefreshAll()
	end)
end

local function merchantClosed()
	merchantOpen = false
	-- seulement le panneau des grimoires : un marchand fermé ne doit pas fermer celui d'un maître
	if TrainerUI:PanelMode() == "demons" then TrainerUI:HidePanel() end
end

-- Sorts du familier invoqué (démon du démoniste, bête du chasseur) : notés comme appris pour ce perso. Chasseur :
-- la bête est aussi relevée pour Hydre (famille, niveau, zone, rangs connus : Beast:Observe).
local function readPetSpells()
	local key, c = Data:Key(), Data:Current()
	if not (key and c and (c.class == "WARLOCK" or c.class == "HUNTER")) then return end
	-- chasseur : autre familier qu'avant (nom ou famille) » ce qu'on savait de l'ancien ne vaut plus pour lui
	if c.class == "HUNTER" then
		local pet = Beast:PetInfo()
		local e = module.db.beast[key]
		local old = e and e.pet
		if pet.family and old and (old.name ~= pet.name or old.family ~= pet.family) then
			module.db.demonKnown[key] = {}
			for _, sk in pairs(e.skills or {}) do
				if sk.category == "used" then sk.category = nil end
			end
		end
		-- sa fiche (famille, niveau, loyauté, régime), même si le jeu ne donne pas son grimoire
		if pet.family then
			module.db.beast[key] = module.db.beast[key] or { skills = {} }
			module.db.beast[key].pet = pet
		end
	end
	local SB, S = _G.C_SpellBook, _G.C_Spell
	local bank = _G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Pet
	if not (SB and SB.HasPetSpells and SB.GetSpellBookItemInfo and bank) then return end
	local ok, n = pcall(SB.HasPetSpells)
	if not (ok and type(n) == "number" and n > 0) then return end
	-- chasseur : le grimoire du familier invoqué est relu en entier (un seul familier à la fois : rien d'un ancien ne
	-- doit rester) ; démoniste : on cumule (chaque démon a ses propres sorts)
	if c.class == "HUNTER" or not module.db.demonKnown[key] then module.db.demonKnown[key] = {} end
	local known = module.db.demonKnown[key]
	for i = 1, n do
		local okI, info = pcall(SB.GetSpellBookItemInfo, i, bank)
		if okI and type(info) == "table" and type(info.name) == "string" and info.spellID then
			local rank = 1
			if S and S.GetSpellSubtext then
				local okR, sub = pcall(S.GetSpellSubtext, info.spellID)
				if okR and type(sub) == "string" then rank = Trainer:Rank(sub) > 0 and Trainer:Rank(sub) or 1 end
			end
			known[Trainer:Key(info.name, rank)] = true
		end
	end
	if c.class == "HUNTER" then
		local pet = Beast:PetInfo()
		local here = {}
		for i = 1, n do
			local okI, info = pcall(SB.GetSpellBookItemInfo, i, bank)
			if okI and type(info) == "table" and type(info.name) == "string" and info.spellID then
				local rank = 1
				if S and S.GetSpellSubtext then
					local okR, sub = pcall(S.GetSpellSubtext, info.spellID)
					if okR and type(sub) == "string" and Trainer:Rank(sub) > 0 then rank = Trainer:Rank(sub) end
				end
				here[Trainer:Key(info.name, rank)] = true
			end
		end
		Beast:Observe(module.db, pet.family, pet.level, c.zone, here, time())
	end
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
		Hydre:Print(L.PROG_TRAIN_REMIND, level, sum.now.n, Hydre:FormatMoney(sum.now.cost))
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
		barsAuto = false,      -- remplacer tout seul les anciens rangs sur les barres d'action (3.2c)
		xp = {},               -- [clé du perso] = XP par jour, passages de niveau, séance (Modules/Progression/XP.lua)
		demonKnown = {},       -- [clé du perso] = { [« sort#rang »] = true } : sorts vus dans le grimoire du familier
		beast = {},            -- [clé du perso] = fenêtre Dressage des bêtes relevée (Modules/Progression/Beast.lua)
		petPlans = {},         -- [clé du perso] = plans de familier
		beastSeen = {},        -- [famille] = rangs de techniques vus sur des familiers (relevé d'Hydre)
		beastCosts = {},       -- [« technique#rang »] = coût complet en points (liste construite par Hydre)
		-- barre d'XP (0.7.29, Modules/Progression/XPBarUI.lua) : réglages du compte ; place et taille : mode édition
		bar = { show = true, hideMax = true, texts = "above", level = true, pct = true, left = true, rest = true,
			quests = true, rate = true, eta = true, session = false },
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
		-- 0.3.45 : la fenêtre Dressage des bêtes a été relevée comme maître du chasseur (coûts en points, pas en or),
		-- puis en partie rangée dans le familier (0.3.46). Ces deux relevés sont oubliés une fois : ceux livrés avec
		-- l'addon prennent le relais jusqu'aux prochaines visites.
		if not self.db.beastFix then
			self.db.beastFix = true
			self.db.trainer.HUNTER = nil
			self.db.trainer.HUNTER_PET = nil
		end
		Trainer:SplitPetSkills(self.db) -- anciens relevés du chasseur : techniques du familier rangées à part
		-- pour Rangement (centraliser l'or, 0.7.35) : ce que coûtent les sorts à acheter chez le maître, les grimoires
		Hydre:SetGoldNeedSource("progression", function(key, opts)
			local c = Hydre.db.chars[key]
			if not (c and c.class and c.level) then return nil end
			local out = {}
			local function spellName(s)
				return (s.rank or 0) > 0 and L.PROG_GOLD_SPELL:format(s.name, s.rank) or s.name
			end
			local function add(part, data, title, tipTitle)
				if not (data and data.cost > 0) then return end
				local detail = {}
				for _, s in ipairs(data.spells) do detail[#detail + 1] = { spellName(s), s.cost } end
				out[#out + 1] = { source = part == "demons" and L.PROG_GOLD_SOURCE_DEMON or L.PROG_GOLD_SOURCE, title = title, n = data.cost, tipTitle = tipTitle,
					tipNote = L.PROG_GOLD_NOTE, detail = detail, part = part }
			end
			local modes = { "class" }
			if c.class == "WARLOCK" and self.db.demonKnown and self.db.demonKnown[key] then modes[2] = "demons" end
			for _, mode in ipairs(modes) do
				local now, ahead = Trainer:GoldNeed(TrainerUI:Summary(key, c, mode), c.level, opts.upTo)
				local demons = mode == "demons"
				add(mode, now, (demons and L.PROG_GOLD_DEMON_NOW or L.PROG_GOLD_NOW):format(#now.spells),
					demons and L.PROG_GOLD_DEMON_TIP_NOW or L.PROG_GOLD_TIP_NOW)
				if ahead then
					local at = ahead.from == ahead.to and L.PROG_GOLD_AT:format(ahead.from)
						or L.PROG_GOLD_RANGE:format(ahead.from, ahead.to)
					add(mode, ahead, (demons and L.PROG_GOLD_DEMON_NEXT or L.PROG_GOLD_NEXT):format(at, #ahead.spells),
						(demons and L.PROG_GOLD_DEMON_TIP_NEXT or L.PROG_GOLD_TIP_NEXT):format(at))
				end
			end
			return out
		end)
		for _, event in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "PLAYER_TALENT_UPDATE",
			"CHARACTER_POINTS_CHANGED" }) do
			on(self, event, function() request(false) end)
		end
		on(self, "PLAYER_REGEN_ENABLED", function()
			request(false)
			barsChanged()
		end)
		on(self, "PLAYER_REGEN_DISABLED", function() TrainerUI:RefreshPanel() end)
		on(self, "ACTIONBAR_SLOT_CHANGED", barsChanged)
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
		on(self, "MERCHANT_SHOW", merchantShown)
		on(self, "MERCHANT_UPDATE", function()
			if merchantOpen and not buying and readMerchant() then P.RefreshAll() end
		end)
		on(self, "MERCHANT_CLOSED", merchantClosed)
		-- familier invoqué ou changé : relu tout de suite puis une seconde après (le jeu ne donne pas tout d'un coup)
		local petQueued = false
		local function petChanged()
			if petQueued then return end
			petQueued = true
			Hydre:After(0.3, function()
				readPetSpells()
				P.RefreshAll()
				Hydre:After(1, function()
					petQueued = false
					readPetSpells()
					P.RefreshAll()
				end)
			end)
		end
		for _, event in ipairs({ "UNIT_PET", "PET_BAR_UPDATE" }) do
			on(self, event, petChanged)
		end
		on(self, "SPELLS_CHANGED", function()
			petChanged()
			barsChanged()
		end)
		Hydre:After(4, readPetSpells)
		on(self, "TRAINER_SHOW", trainerShown)
		on(self, "TRAINER_UPDATE", trainerUpdated)
		on(self, "TRAINER_CLOSED", trainerClosed)
		P.XPBarUI:Start(self)
		P.TalentsPanel:Start(self)
		self:On("HYDRE_WINDOW_SHOWN", function() UI:Refresh() end)
		self:On("HYDRE_DATA_CHANGED", function() UI:Refresh() end)
		-- à l'entrée dans le monde, les talents ne sont pas tout de suite prêts
		Hydre:After(3, function() request(false) end)
	end,
	OnDisable = function()
		Hydre:SetGoldNeedSource("progression", nil)
		P.XPBarUI:Stop()
		P.TalentsPanel:Stop()
		UI:OnDisable()
		P.BeastUI:OnDisable()
		trainerClosed()
		merchantClosed()
		TrainerUI:HidePanel()
	end,
})
