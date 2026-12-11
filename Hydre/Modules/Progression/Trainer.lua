-- Hydre, module Progression : maître de classe (3.2), sans interface. Testé hors du jeu (tools/tests/run.lua).
-- Relevé chez le maître (la liste du jeu donne tous les sorts de la classe jusqu'au niveau 60, avec rang, niveau et
-- vrai prix ; les sorts déjà appris n'y sont plus), sorts sautés par classe, coût et économie, ordre d'achat.
--
-- Rangé dans module.db :
--   trainer[CLASSE] = { spells = { [clé] = { name, rank, level, cost, icon } }, at }   -- clé : « nom#rang »
--   trainerChars[clé du perso] = { missing = { [clé] = true }, level, at }  -- sorts listés (pas appris) à la visite
--   skips[CLASSE] = { [clé] = true }                                          -- sorts sautés par le joueur
local Hydre = _G.Hydre
local L = Hydre.L

local P = Hydre.Progression
local Trainer = {}
P.Trainer = Trainer

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

---------------------------------------------------------------------------
-- Calculs (sans le jeu)
---------------------------------------------------------------------------
-- Sorts connus d'une classe : relevé du joueur chez le maître, sinon ceux fournis avec l'addon (TrainerData.lua).
local shipped = {}
function Trainer:Catalog(db, class)
	if db.trainer[class] then return self:Dedupe(db.trainer[class]) end
	if shipped[class] then return shipped[class] end
	local data = P.TrainerData and P.TrainerData[class]
	if not data then return nil end
	local cat = { spells = {}, at = data.at, shipped = true }
	for _, s in ipairs(data.spells or {}) do
		cat.spells[self:Key(s[1], s[2])] = { name = s[1], rank = s[2], level = s[3], cost = s[4], icon = s[5], tip = s[6] }
	end
	shipped[class] = self:Dedupe(cat) -- les données livrées ont les mêmes rangs devinés en double
	return cat
end

-- Deux rangs d'un même sort ne s'apprennent jamais au même niveau : un tel doublon vient d'un rang deviné par
-- FixRanks (maître sans rang, rang précédent déjà appris donc pas listé), puis relu pour de vrai à une autre visite.
-- On garde le plus haut (0.7.37 : « Totem de Peau de pierre » rang 1 et 2 au niveau 14 ; vu aussi chez le prêtre, le
-- druide, le mage, le chasseur et au maître des familiers, relevés du joueur et données livrées).
function Trainer:Dedupe(cat)
	local top = {}
	for _, s in pairs(cat.spells) do
		if s.rank > 0 then
			local id = s.name .. "@" .. (s.level or 0)
			top[id] = math.max(top[id] or 0, s.rank)
		end
	end
	for k, s in pairs(cat.spells) do
		if s.rank > 0 and s.rank < top[s.name .. "@" .. (s.level or 0)] then cat.spells[k] = nil end
	end
	return cat
end

-- « Rang 3 » / « Rank 2 » (le serveur mélange parfois les langues) » 3 ; sort sans rang » 0.
function Trainer:Rank(text)
	return tonumber(type(text) == "string" and text:match("%d+") or nil) or 0
end

function Trainer:Key(name, rank)
	return (name or "?") .. "#" .. (rank or 0)
end

-- Rangs manquants : le maître de Forever ne donne pas toujours le rang (démoniste : « Trait de l'ombre » au niveau 60
-- sans « Rang 8 »). Un sort à plusieurs rangs sans rang lu prend le rang suivant celui du niveau d'avant (rangs déjà
-- connus du relevé compris : les sorts appris ne sont plus listés). Le rang lu reste dans raw (vérifié à l'achat).
function Trainer:FixRanks(services, spells)
	local byName = {}
	for _, s in ipairs(services) do
		s.raw = s.raw or s.rank
		byName[s.name] = byName[s.name] or {}
		table.insert(byName[s.name], s)
	end
	for name, list in pairs(byName) do
		local known = {}
		for _, k in pairs(spells or {}) do
			if k.name == name and k.rank > 0 then known[#known + 1] = k end
		end
		if #list + #known > 1 then
			table.sort(list, function(a, b) return a.level < b.level end)
			for _, s in ipairs(list) do
				if s.raw == 0 then
					local prev = 0
					for _, o in ipairs(list) do
						if o ~= s and o.level < s.level and o.rank > prev then prev = o.rank end
					end
					for _, k in ipairs(known) do
						if k.level < s.level and k.rank > prev then prev = k.rank end
					end
					s.rank = prev + 1
				end
			end
		end
	end
	return services
end

-- Enregistre un relevé : services = { { index, name, rank, category, level, cost, icon } }.
function Trainer:Record(db, class, charKey, services, level, now)
	db.trainer[class] = db.trainer[class] or { spells = {} }
	local cat = db.trainer[class]
	-- anciens relevés : sorts à plusieurs rangs gardés sans rang (avant 0.3.25) retirés
	local ranked = {}
	for _, s in pairs(cat.spells) do
		if s.rank > 0 then ranked[s.name] = true end
	end
	for k, s in pairs(cat.spells) do
		if s.rank == 0 and ranked[s.name] then cat.spells[k] = nil end
	end
	local missing = {}
	for _, s in ipairs(services) do
		local key = self:Key(s.name, s.rank)
		local old = cat.spells[key]
		cat.spells[key] = { name = s.name, rank = s.rank, level = s.level or 0, cost = s.cost or 0, icon = s.icon,
			tip = s.tip or (old and old.tip) }
		if s.category ~= "used" then missing[key] = true end
	end
	cat.at = now
	db.trainerChars[charKey] = { missing = missing, level = level, at = now }
end

-- Sort appris par le perso ? Après une visite : appris s'il n'était plus listé (et de son niveau à ce moment-là).
-- Sans visite : supposé appris s'il est sous le niveau du perso.
function Trainer:Learned(visit, key, spell, charLevel)
	if visit then
		if visit.missing[key] then return false end
		return spell.level <= (visit.level or 0)
	end
	return spell.level < (charLevel or 0)
end

-- Sauter / reprendre un sort. Sans single : sauter prend aussi les rangs suivants du même sort, reprendre aussi les
-- rangs précédents (on n'achète pas le rang 4 sans le 3). single : ce rang seul.
function Trainer:ToggleSkip(skips, spells, key, single)
	local spell = spells[key]
	if not spell then return end
	local on = not skips[key]
	if single then
		skips[key] = on or nil
		return
	end
	for k, s in pairs(spells) do
		if s.name == spell.name and ((on and s.rank >= spell.rank) or (not on and s.rank <= spell.rank)) then
			skips[k] = on or nil
		end
	end
end

-- État de chaque sort pas encore appris pour un perso, rangé par niveau :
--   { levels = { { level, spells = { { key, name, rank, cost, icon, state } }, cost } }, now = { cost, n },
--     total = { cost, n }, saved = { cost, n } }
-- state : "buy" (choisi), "skip" (sauté), "talent" (sort d'un talent ni appris ni prévu : pas compté).
-- talents = { [nom du talent] = true si appris ou prévu, false sinon }.
-- opts (grimoires des démons) : known = { [clé] = true } (appris : ce rang et ceux d'avant), group = function(sort)
-- » clé du groupe, libellé, ordre (lignes par démon au lieu de par niveau).
function Trainer:Summary(db, class, charKey, charLevel, talents, opts)
	local cat = self:Catalog(db, class)
	local out = { levels = {}, now = { cost = 0, n = 0 }, total = { cost = 0, n = 0 }, saved = { cost = 0, n = 0 } }
	if not cat then return out end
	local visit = db.trainerChars[charKey]
	local skips = db.skips[class] or {}
	local byLevel = {}
	local knownRank = {}
	for k in pairs(opts and opts.known or {}) do
		local s = cat.spells[k]
		if s then knownRank[s.name] = math.max(knownRank[s.name] or 0, s.rank) end
	end
	for key, s in pairs(cat.spells) do
		local learned
		if opts and opts.known then
			learned = (knownRank[s.name] or 0) >= math.max(1, s.rank)
		else
			learned = self:Learned(visit, key, s, charLevel)
		end
		if not learned then
			local state = "buy"
			if talents and talents[s.name] == false then
				state = "talent"
			elseif skips[key] then
				state = "skip"
			end
			local gk, glabel, gorder = s.level, nil, s.level
			if opts and opts.group then gk, glabel, gorder = opts.group(s) end
			local row = byLevel[gk]
			if not row then
				row = { level = s.level, label = glabel, order = gorder, spells = {}, cost = 0 }
				byLevel[gk] = row
				out.levels[#out.levels + 1] = row
			end
			row.spells[#row.spells + 1] = { key = key, name = s.name, rank = s.rank, cost = s.cost, icon = s.icon, state = state,
				tip = s.tip, level = s.level, item = s.item }
			if state == "buy" then
				row.cost = row.cost + s.cost
				out.total.cost, out.total.n = out.total.cost + s.cost, out.total.n + 1
				if s.level <= (charLevel or 0) then out.now.cost, out.now.n = out.now.cost + s.cost, out.now.n + 1 end
			elseif state == "skip" then
				out.saved.cost, out.saved.n = out.saved.cost + s.cost, out.saved.n + 1
			end
		end
	end
	table.sort(out.levels, function(a, b)
		if a.order ~= b.order then return a.order < b.order end
		return (a.label or "") < (b.label or "")
	end)
	for _, row in ipairs(out.levels) do
		table.sort(row.spells, function(a, b)
			if opts and opts.group and a.level ~= b.level then return a.level < b.level end
			if a.name ~= b.name then return a.name < b.name end
			return a.rank < b.rank
		end)
	end
	return out
end

-- Besoins d'or d'un perso (0.7.35, centraliser l'or de Rangement) : sorts à acheter dès maintenant (niveau atteint)
-- et ceux des paliers suivants jusqu'au niveau upTo. summary : Trainer:Summary. Rend now = { cost, spells } et
-- ahead = { from, to, cost, spells } (ou nil) ; spells : { { name, rank, cost, level } } par niveau puis par nom.
function Trainer:GoldNeed(summary, charLevel, upTo)
	charLevel = charLevel or 0
	local now, ahead = { cost = 0, spells = {} }, nil
	local all = {}
	for _, row in ipairs(summary and summary.levels or {}) do
		for _, s in ipairs(row.spells) do
			if s.state == "buy" and (s.cost or 0) > 0 then all[#all + 1] = s end
		end
	end
	table.sort(all, function(a, b)
		if a.level ~= b.level then return a.level < b.level end
		if a.name ~= b.name then return a.name < b.name end
		return (a.rank or 0) < (b.rank or 0)
	end)
	for _, s in ipairs(all) do
		local into
		if s.level <= charLevel then
			into = now
		elseif upTo and s.level <= upTo then
			ahead = ahead or { from = s.level, cost = 0, spells = {} }
			ahead.to = s.level
			into = ahead
		end
		if into then
			into.cost = into.cost + s.cost
			into.spells[#into.spells + 1] = { name = s.name, rank = s.rank, cost = s.cost, level = s.level }
		end
	end
	return now, ahead
end

---------------------------------------------------------------------------
-- Maître des familiers (chasseur) et grimoires des démons (démoniste) : 3.2b
---------------------------------------------------------------------------
-- Maître des familiers : ses sorts sont tous des techniques de familier (Grondement, Armure naturelle...).
function Trainer:IsPetTrainer(services)
	local pet = {}
	for w in (L.PROG_PET_SKILLS or ""):gmatch("[^,]+") do pet[Hydre.Inventory.Plain(w)] = true end
	if #services == 0 then return false end
	for _, s in ipairs(services) do
		if not pet[Hydre.Inventory.Plain(s.name)] then return false end
	end
	return true
end

-- Relevés d'avant 0.3.36 : les techniques du familier (maître des familiers) rangées avec les sorts du chasseur.
-- Elles passent dans le catalogue « HUNTER_PET ».
function Trainer:SplitPetSkills(db)
	local cat = db.trainer.HUNTER
	if not cat then return 0 end
	local pet = {}
	for w in (L.PROG_PET_SKILLS or ""):gmatch("[^,]+") do pet[Hydre.Inventory.Plain(w)] = true end
	local moved = 0
	for key, s in pairs(cat.spells) do
		if pet[Hydre.Inventory.Plain(s.name)] then
			db.trainer.HUNTER_PET = db.trainer.HUNTER_PET or { spells = {}, at = cat.at }
			db.trainer.HUNTER_PET.spells[key] = s
			cat.spells[key] = nil
			moved = moved + 1
		end
	end
	return moved
end

-- « Grimoire d'Eclair de feu (rang 2) » » « Eclair de feu », 2 (nil si ce n'est pas un grimoire).
function Trainer:ParseGrimoire(itemName)
	if type(itemName) ~= "string" then return nil end
	for pattern in (L.PROG_GRIMOIRE_PATTERNS or ""):gmatch("[^|]+") do
		local name, rank = itemName:match(pattern)
		if name then return name, tonumber(rank) or 0 end
	end
end

-- Démon qui apprend ce sort : clé (IMP, VOIDWALKER, SUCCUBUS, FELHUNTER) et ordre, d'après les listes des textes.
local DEMONS = { "IMP", "VOIDWALKER", "SUCCUBUS", "FELHUNTER" }
function Trainer:DemonOf(spellName)
	local plain = Hydre.Inventory.Plain(spellName or "")
	for i, demon in ipairs(DEMONS) do
		for w in (L["PROG_DEMON_" .. demon .. "_SPELLS"] or ""):gmatch("[^,]+") do
			if Hydre.Inventory.Plain(w) == plain then return demon, i end
		end
	end
	return "OTHER", #DEMONS + 1
end

-- Grimoires du marchand ouvert : { { index, name, rank, level, cost, icon, item, demon } }.
function Trainer:ReadMerchant()
	local MF = _G.C_MerchantFrame
	local okN, n = call(_G.GetMerchantNumItems)
	n = okN and safe(n) or 0
	local out = {}
	for i = 1, n do
		local info
		if MF and MF.GetItemInfo then
			local ok, v = call(MF.GetItemInfo, i)
			info = ok and type(v) == "table" and v or nil
		end
		local itemName = info and safe(info.name)
		local name, rank = self:ParseGrimoire(itemName)
		if name then
			local okI, id = call(_G.GetMerchantItemID, i)
			id = okI and safe(id) or nil
			-- niveau requis : nil tant que le jeu n'a pas chargé l'objet (0.7.102 : avant, 0, et le grimoire passait pour
			-- utilisable tout de suite) ; le chargement est demandé, le marchand est relu un peu plus tard
			local level
			local CI = _G.C_Item
			if id and CI and CI.GetItemInfo then
				local ok, _, _, _, _, ml = call(CI.GetItemInfo, id)
				level = ok and type(safe(ml)) == "number" and ml or nil
				if level == nil then call(CI.RequestLoadItemDataByID, id) end
			end
			out[#out + 1] = { index = i, name = name, rank = rank, level = level, cost = info and safe(info.price) or 0,
				icon = info and safe(info.texture), item = id, demon = (self:DemonOf(name)) }
		end
	end
	return out
end

-- Enregistre les grimoires relevés (catalogue « CLASSE_DEMON »).
function Trainer:RecordGrimoires(db, catKey, grimoires, now)
	db.trainer[catKey] = db.trainer[catKey] or { spells = {} }
	local cat = db.trainer[catKey]
	for _, g in ipairs(grimoires) do
		local key = self:Key(g.name, g.rank)
		local old = cat.spells[key]
		-- niveau inconnu (objet pas encore chargé) ou 0 : celui d'un relevé d'avant, s'il y en a un
		local level = (g.level and g.level > 0) and g.level or (old and old.level) or g.level or 0
		cat.spells[key] = { name = g.name, rank = g.rank, level = level,
			cost = g.cost, icon = g.icon, item = g.item, demon = g.demon, tip = old and old.tip }
	end
	cat.at = now
end

-- Sorts à acheter maintenant (services « available » choisis), du moins cher au plus cher, sans dépasser l'or.
-- Rend la liste et ce qui reste hors de portée.
function Trainer:BuyList(services, skips, talents, money)
	local list = {}
	for _, s in ipairs(services) do
		local key = self:Key(s.name, s.rank)
		if s.category == "available" and not (skips or {})[key] and not (talents and talents[s.name] == false) then
			list[#list + 1] = s
		end
	end
	table.sort(list, function(a, b)
		if a.cost ~= b.cost then return a.cost < b.cost end
		if a.name ~= b.name then return a.name < b.name end
		return a.rank < b.rank
	end)
	local out, left, spent = {}, {}, 0
	for _, s in ipairs(list) do
		if spent + s.cost <= (money or 0) then
			out[#out + 1] = s
			spent = spent + s.cost
		else
			left[#left + 1] = s
		end
	end
	return out, left, spent
end

-- Talents de la classe : { [nom] = true si appris par le perso ou prévu dans le plan suivi, false sinon }.
function Trainer:TalentNames(tree, ranks, planned)
	local out = {}
	for _, n in ipairs(tree and tree.nodes or {}) do
		out[n.name] = ((ranks or {})[n.node] or 0) > 0 or ((planned or {})[n.node] or 0) > 0
	end
	return out
end

---------------------------------------------------------------------------
-- Lecture dans le jeu (fenêtre du maître ouverte)
---------------------------------------------------------------------------
-- Description d'un sort du maître (lignes de son infobulle), lue fenêtre ouverte : par C_TooltipInfo, sinon par une
-- infobulle cachée à nous. Rend { { leftText, leftColor = { r, g, b }, rightText, rightColor } } ou nil.
local scan

local function color(c)
	if type(c) ~= "table" then return nil end
	local r, g, b = safe(c.r), safe(c.g), safe(c.b)
	if type(r) == "number" and type(g) == "number" and type(b) == "number" then return { r = r, g = g, b = b } end
end

local function line(left, lc, right, rc)
	left, right = safe(left), safe(right)
	if type(left) ~= "string" or left == "" then return nil end
	return { leftText = left, leftColor = lc, rightText = type(right) == "string" and right ~= "" and right or nil,
		rightColor = rc }
end

function Trainer:Tip(index)
	local out = {}
	local C = _G.C_TooltipInfo
	if C and C.GetTrainerService then
		local ok, data = call(C.GetTrainerService, index)
		if ok and type(data) == "table" and type(data.lines) == "table" then
			for _, l in ipairs(data.lines) do
				out[#out + 1] = line(l.leftText, color(l.leftColor), l.rightText, color(l.rightColor))
			end
			if out[1] then return out end
		end
	end
	if not scan then
		local ok, tip = call(_G.CreateFrame, "GameTooltip", "HydreScanTooltip", _G.UIParent, "GameTooltipTemplate")
		if not (ok and tip) then return nil end
		scan = tip
	end
	scan:SetOwner(_G.UIParent, "ANCHOR_NONE")
	if not call(scan.SetTrainerService, scan, index) then return nil end
	for n = 1, scan:NumLines() do
		local lf, rf = _G["HydreScanTooltipTextLeft" .. n], _G["HydreScanTooltipTextRight" .. n]
		local lc, rc
		if lf then
			local r, g, b = lf:GetTextColor()
			lc = color({ r = r, g = g, b = b })
		end
		if rf and rf:IsShown() then
			local r, g, b = rf:GetTextColor()
			rc = color({ r = r, g = g, b = b })
		end
		out[#out + 1] = line(lf and lf:GetText(), lc, rf and rf:IsShown() and rf:GetText() or nil, rc)
	end
	scan:Hide()
	return out[1] and out or nil
end

-- Fenêtre « Dressage des bêtes » ouverte ? Même fenêtre que le maître de classe, avec les points d'apprentissage
-- affichés. Chasseur seulement, et type de fenêtre 3 quand le jeu le donne : le libellé des points seul ne suffit
-- pas, il peut rester affiché chez un maître de classe (vu chez le maître des mages, 0.4.14).
function Trainer:IsBeastTraining()
	local okC, _, class = call(_G.UnitClass, "player")
	if not (okC and safe(class) == "HUNTER") then return false end
	local tp = _G.ClassTrainerFrameTrainingPointsLabel
	if not (tp ~= nil and tp.IsShown ~= nil and tp:IsShown() == true) then return false end
	local CT = _G.C_Trainer
	local okT, ty = call(CT and CT.GetTrainerType)
	ty = okT and safe(ty)
	return type(ty) ~= "number" or ty == 3
end

-- Maître de classe ouvert ? (pas un maître de métier ; les maîtres d'armes ou de monte ont très peu de sorts)
-- Forever ne montre que les sorts proches du niveau du perso (3 chez le maître des prêtres au niveau 4, 0.5.2) :
-- une liste courte suffit si un de ses sorts porte un rang (« Rang 2 ») ; les maîtres d'armes et de monte n'en ont pas.
function Trainer:IsClassTrainer()
	if self:IsBeastTraining() then return false end
	local okS, skill = call(_G.IsTradeskillTrainer)
	if okS and safe(skill) then return false end
	local okN, n = call(_G.GetNumTrainerServices)
	n = okN and safe(n)
	if type(n) ~= "number" or n < 1 then return false end
	if n >= 10 then return true end
	for i = 1, n do
		local ok, _, category, _, _, rankText = call(_G.GetTrainerServiceInfo, i)
		if ok and safe(category) ~= "header" and self:Rank(safe(rankText)) > 0 then return true end
	end
	return false
end

-- Sorts listés par le maître : { { index, name, rank, category, level, cost, icon } }.
function Trainer:Read(spells)
	local okN, n = call(_G.GetNumTrainerServices)
	n = okN and safe(n) or 0
	local out = {}
	for i = 1, n do
		local ok, name, category, icon, _, rankText = call(_G.GetTrainerServiceInfo, i)
		name, category = ok and safe(name), ok and safe(category)
		if type(name) == "string" and name ~= "" and category ~= "header" then
			local okC, cost = call(_G.GetTrainerServiceCost, i)
			local okL, lvl = call(_G.GetTrainerServiceLevelReq, i)
			out[#out + 1] = {
				index = i, name = name, rank = self:Rank(safe(rankText)), category = category,
				level = okL and safe(lvl) or 0, cost = okC and safe(cost) or 0, icon = safe(icon),
				tip = self:Tip(i),
			}
		end
	end
	return self:FixRanks(out, spells)
end

-- Achète un sort, en vérifiant d'abord que l'emplacement correspond toujours (la liste bouge après chaque achat).
function Trainer:Buy(s)
	local ok, name, _, _, _, rankText = call(_G.GetTrainerServiceInfo, s.index)
	if not ok or safe(name) ~= s.name or self:Rank(safe(rankText)) ~= (s.raw or s.rank) then return false end
	return (call(_G.BuyTrainerService, s.index))
end

---------------------------------------------------------------------------
-- Barres d'action (3.2c) : sorts posés à un rang plus bas que le meilleur connu, remplacés hors combat.
-- Maquette validée : docs/maquette-progression-barres.png. Forever ne le fait pas tout seul (vérifié en 0.4.15).
---------------------------------------------------------------------------
local NUM_ACTION_SLOTS = 120

-- Garde les cases dont le sort a un meilleur rang connu (rangs lus « Rang N » ; raciales et sorts sans rang : non).
-- slots : { { slot, id, name, rank (texte), best, bestRank (texte) } } » { { slot, id, best, name, old, new } }
function Trainer:FindOldRanks(slots)
	local out = {}
	for _, a in ipairs(slots) do
		local old, new = self:Rank(a.rank), self:Rank(a.bestRank)
		if a.best and a.best ~= a.id and old > 0 and new > old then
			out[#out + 1] = { slot = a.slot, id = a.id, best = a.best, name = a.name, old = old, new = new }
		end
	end
	table.sort(out, function(a, b) return a.slot < b.slot end)
	return out
end

-- Lecture des barres dans le jeu.
function Trainer:OldRanks()
	local S = _G.C_Spell
	if not (S and S.GetSpellInfo) then return {} end
	local function rankOf(id)
		local ok, sub = call(S.GetSpellSubtext, id)
		return ok and safe(sub) or nil
	end
	local slots = {}
	for slot = 1, NUM_ACTION_SLOTS do
		local ok, kind, id = call(_G.GetActionInfo, slot)
		kind, id = ok and safe(kind), ok and safe(id)
		if kind == "spell" and type(id) == "number" then
			local okN, name = call(S.GetSpellName, id)
			name = okN and safe(name)
			if type(name) == "string" then
				local okB, info = call(S.GetSpellInfo, name)
				local best = okB and type(info) == "table" and safe(info.spellID) or nil
				if best and best ~= id then
					slots[#slots + 1] = { slot = slot, id = id, name = name, rank = rankOf(id), best = best,
						bestRank = rankOf(best) }
				end
			end
		end
	end
	return self:FindOldRanks(slots)
end

-- Barre et case d'un emplacement (1 à 120 : 12 cases par barre).
function Trainer:SlotPlace(slot)
	return math.floor((slot - 1) / 12) + 1, (slot - 1) % 12 + 1
end

-- Pose le meilleur rang à la place de l'ancien, case par case (jamais en combat). Rend le nombre de cases changées.
function Trainer:ReplaceOldRanks()
	if _G.InCombatLockdown and _G.InCombatLockdown() then return 0 end
	local S = _G.C_Spell
	local pickup = S and S.PickupSpell or _G.PickupSpell
	local done = 0
	for _, a in ipairs(self:OldRanks()) do
		local ok, kind, id = call(_G.GetActionInfo, a.slot)
		if ok and kind == "spell" and id == a.id then -- la case n'a pas changé depuis la lecture
			call(_G.ClearCursor)
			if call(pickup, a.best) then
				call(_G.PlaceAction, a.slot)
				done = done + 1
			end
			call(_G.ClearCursor) -- l'ancien rang revient dans la main : on le lâche
		end
	end
	return done
end
