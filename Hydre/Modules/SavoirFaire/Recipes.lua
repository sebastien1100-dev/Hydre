-- Hydre, module Savoir-faire (étape 4) : recettes, sans interface. Testé hors du jeu (tools/tests/run.lua).
-- Sur Forever, la fenêtre d'un métier donne TOUTES les recettes du métier (C_TradeSkillUI.GetAllRecipeIDs), apprises
-- ou non, avec la difficulté (couleur) pour le perso et le niveau où la recette devient grise (maxTrivialLevel).
-- Pas de base de recettes venue d'un site : le catalogue se remplit à chaque ouverture d'un métier.
--
-- Rangé dans module.db :
--   catalog[métier] = { [n° de recette] = { name, icon, trivial, out, cat, reag } } -- toutes les recettes vues
--     reag = { { id = n° de l'objet, n = quantité } } : composants (relevés depuis 0.4.13)
--     ups = points gagnés quand elle est orange ; ob = couleurs vues (Modules/SavoirFaire/Plan.lua, depuis 0.4.16)
--   known[clé du perso][métier] = { at, rank, max, recipes = { [n°] = difficulté } } -- apprises par ce perso
--   cats[métier] = { [n° de catégorie] = { name, order } }  -- catégories du jeu, dans l'ordre de la fenêtre du métier
-- Difficulté : 0 orange, 1 jaune, 2 vert, 3 gris (comme le jeu).
local Hydre = _G.Hydre

local P = Hydre.SavoirFaire or {}
Hydre.SavoirFaire = P

local Recipes = {}
P.Recipes = Recipes

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

---------------------------------------------------------------------------
-- Lecture dans le jeu (fenêtre d'un métier ouverte)
---------------------------------------------------------------------------
-- { prof, rank, max, cats = { [n°] = { name, order } }, recipes = { { id, name, icon, learned, diff, trivial, cat } } },
-- ou nil (métier d'un autre joueur
-- ouvert par un lien, ou fenêtre pas prête).
function Recipes:Read()
	local TS = _G.C_TradeSkillUI
	if not TS then return nil end
	local okL, linked = call(TS.IsTradeSkillLinked)
	if okL and safe(linked) then return nil end
	local okG, guild = call(TS.IsTradeSkillGuild)
	if okG and safe(guild) then return nil end
	local okP, info = call(TS.GetBaseProfessionInfo)
	local prof = okP and type(info) == "table" and safe(info.professionName)
	if type(prof) ~= "string" or prof == "" then return nil end
	local okI, ids = call(TS.GetAllRecipeIDs)
	if not (okI and type(ids) == "table" and #ids > 0) then return nil end
	local pi = info --[[@as table]]
	local out = { prof = prof, rank = safe(pi.skillLevel), max = safe(pi.maxSkillLevel), recipes = {}, cats = {} }
	local nCats = 0
	for _, id in ipairs(ids) do
		local okR, r = call(TS.GetRecipeInfo, id)
		if okR and type(r) == "table" and safe(r.name) then
			local cat = safe(r.categoryID)
			if type(cat) == "number" and not out.cats[cat] then
				local okC, ci = call(TS.GetCategoryInfo, cat)
				local name = okC and type(ci) == "table" and safe(ci.name)
				if type(name) == "string" and name ~= "" then
					nCats = nCats + 1
					out.cats[cat] = { name = name, order = nCats }
				end
			end
			out.recipes[#out.recipes + 1] = {
				id = id, name = safe(r.name), icon = safe(r.icon), learned = safe(r.learned) == true,
				diff = safe(r.relativeDifficulty), trivial = safe(r.maxTrivialLevel),
				cat = out.cats[cat] and cat or nil, ups = safe(r.numSkillUps),
			}
		end
	end
	return out
end

-- Objet fabriqué par une recette et ses composants { { id, n } } (lus une fois, gardés dans le catalogue).
function Recipes:Output(id)
	local TS = _G.C_TradeSkillUI
	local ok, sch = call(TS and TS.GetRecipeSchematic, id, false)
	if not (ok and type(sch) == "table") then return nil, nil end
	local reag = {}
	for _, slot in ipairs(type(sch.reagentSlotSchematics) == "table" and sch.reagentSlotSchematics or {}) do
		local it = type(slot.reagents) == "table" and slot.reagents[1]
		local item, n = it and safe(it.itemID), safe(slot.quantityRequired)
		if type(item) == "number" and type(n) == "number" and n > 0 then reag[#reag + 1] = { id = item, n = n } end
	end
	return safe(sch.outputItemID), #reag > 0 and reag or nil
end

---------------------------------------------------------------------------
-- Calculs (sans le jeu)
---------------------------------------------------------------------------
-- Enregistre un relevé : catalogue du métier (toutes les recettes) et recettes apprises par le perso.
-- output : function(id) » objet fabriqué, composants (appelée pour les recettes dont les composants manquent).
function Recipes:Record(db, key, data, now, output)
	db.catalog[data.prof] = db.catalog[data.prof] or {}
	local cat = db.catalog[data.prof]
	db.known[key] = db.known[key] or {}
	if data.cats and next(data.cats) then
		db.cats = db.cats or {}
		db.cats[data.prof] = data.cats
	end
	local learned = {}
	for _, r in ipairs(data.recipes) do
		local e = cat[r.id]
		if not e then
			e = {}
			cat[r.id] = e
		end
		if output and not e.reag then
			local out, reag = output(r.id)
			e.out, e.reag = out or e.out, reag
		end
		e.name, e.icon, e.trivial, e.cat = r.name, r.icon or e.icon, r.trivial or e.trivial, r.cat or e.cat
		if type(r.ups) == "number" and r.ups > 0 then e.ups = r.ups end
		if r.learned then
			learned[r.id] = r.diff or 3
			if P.Plan then P.Plan:Observe(e, data.rank, r.diff) end -- couleur à ce niveau (apprise en jouant)
		end
	end
	db.known[key][data.prof] = { at = now, rank = data.rank, max = data.max, recipes = learned }
end

-- Recettes d'un métier à montrer : { { id, name, icon, trivial, out, who = { { key, c, diff } } } }.
-- filter : "all" (connues d'au moins un perso, rangées par catégorie du jeu, une ligne { header = nom } en tête de
-- chaque catégorie), "skillup" (font encore monter un perso : orange, jaune, vert ; de la plus haute à la plus basse),
-- "craft" (fabricables avec le stock du compte, voir Craft plus bas ; count : function(perso, n° d'objet) » quantité).
-- other : nom donné aux recettes sans catégorie connue (relevées avant 0.4.11), placées en dernier.
-- text : recherche dans le nom de la recette (majuscules et accents ignorés).
function Recipes:Rows(db, chars, prof, filter, text, other, count)
	local plain = Hydre.Inventory.Plain
	text = plain(text or "")
	local cat = db.catalog[prof] or {}
	local rows = {}
	for id, e in pairs(cat) do
		local who = {}
		for key, c in pairs(chars) do
			local k = db.known[key] and db.known[key][prof]
			local diff = k and k.recipes[id]
			if diff then who[#who + 1] = { key = key, c = c, diff = diff } end
		end
		local keep = #who > 0
		if keep and filter == "skillup" then
			keep = false
			for _, w in ipairs(who) do
				if w.diff < 3 then keep = true end
			end
		end
		if keep and text ~= "" then keep = plain(e.name or ""):find(text, 1, true) ~= nil end
		if keep then
			table.sort(who, function(a, b) return a.key < b.key end)
			rows[#rows + 1] = { id = id, name = e.name, icon = e.icon, trivial = e.trivial, out = e.out, who = who,
				cat = e.cat, reag = e.reag }
		end
	end
	local function byLevel(a, b)
		if (a.trivial or 0) ~= (b.trivial or 0) then return (a.trivial or 0) > (b.trivial or 0) end
		return (a.name or "") < (b.name or "")
	end
	if filter == "craft" then return self:Craft(rows, chars, count) end
	if filter ~= "all" then
		table.sort(rows, byLevel)
		return rows
	end
	local cats = db.cats and db.cats[prof] or {}
	local function order(r)
		local c = r.cat and cats[r.cat]
		return c and c.order or math.huge
	end
	table.sort(rows, function(a, b)
		local oa, ob = order(a), order(b)
		if oa ~= ob then return oa < ob end
		return byLevel(a, b)
	end)
	local out, last = {}, nil
	for _, r in ipairs(rows) do
		local c = r.cat and cats[r.cat]
		local name = c and c.name or other or "?"
		if name ~= last then
			out[#out + 1] = { header = name }
			last = name
		end
		out[#out + 1] = r
	end
	return out
end

-- Fabricables : pour chaque recette dont on connaît les composants, avec le stock de tout le compte.
-- Ajoute à chaque ligne : crafter (le perso qui la connaît et a le plus de composants sur lui), can (combien on peut
-- en faire), missing (composants qui manquent), reags = { { id, n, total, own, state, by = { [clé] = quantité } } }
-- state : "own" (assez chez crafter), "account" (assez sur le compte, chez d'autres persos), "missing".
-- Gardées : celles qu'on peut faire, puis celles où il manque au plus 2 composants ; triées dans cet ordre.
Recipes.CRAFT_MAX_MISSING = 2
function Recipes:Craft(rows, chars, count)
	local out = {}
	for _, row in ipairs(rows) do
		if row.reag then
			local reags, totals = {}, {}
			for k, rg in ipairs(row.reag) do
				local by, total = {}, 0
				for key, c in pairs(chars) do
					local n = count(c, rg.id) or 0
					if n > 0 then
						by[key] = n
						total = total + n
					end
				end
				reags[k], totals[k] = { id = rg.id, n = rg.n, total = total, by = by }, total
			end
			local best, bestOk
			for _, w in ipairs(row.who) do
				local ok = 0
				for _, rg in ipairs(reags) do
					if (rg.by[w.key] or 0) >= rg.n then ok = ok + 1 end
				end
				if not best or ok > bestOk then best, bestOk = w, ok end
			end
			local can, missing = math.huge, 0
			for _, rg in ipairs(reags) do
				rg.own = rg.by[best.key] or 0
				if rg.own >= rg.n then
					rg.state = "own"
				elseif rg.total >= rg.n then
					rg.state = "account"
				else
					rg.state, missing = "missing", missing + 1
				end
				can = math.min(can, math.floor(rg.total / rg.n))
			end
			row.crafter, row.reags, row.can, row.missing = best, reags, can == math.huge and 0 or can, missing
			if row.can > 0 or missing <= self.CRAFT_MAX_MISSING then out[#out + 1] = row end
		end
	end
	table.sort(out, function(a, b)
		if a.can ~= b.can then return a.can > b.can end
		if a.missing ~= b.missing then return a.missing < b.missing end
		if (a.trivial or 0) ~= (b.trivial or 0) then return (a.trivial or 0) > (b.trivial or 0) end
		return (a.name or "") < (b.name or "")
	end)
	return out
end

-- Le métier a-t-il au moins une recette dont on connaît les composants ?
function Recipes:HasReagents(db, prof)
	for _, e in pairs(db.catalog[prof] or {}) do
		if e.reag then return true end
	end
	return false
end

-- Index des composants : [n° d'objet] = { [métier] = nombre de recettes qui s'en servent }, d'après toutes les recettes
-- relevées de chaque métier et, pour les métiers du guide de wowtbc.gg (G : P.GuideData), ses recettes (métier reconnu
-- par une recette commune ; une recette n'est comptée qu'une fois).
-- names[n° de métier du guide] = nom du métier dans le jeu (L.SF_GUIDE_PROFS) : pour un métier jamais ouvert.
function Recipes:ReagentIndex(db, G, names)
	local idx, seen = {}, {}
	local function add(id, prof, rid)
		local k = id .. "|" .. prof .. "|" .. tostring(rid)
		if seen[k] then return end
		seen[k] = true
		idx[id] = idx[id] or {}
		idx[id][prof] = (idx[id][prof] or 0) + 1
	end
	for prof, cat in pairs(db.catalog or {}) do
		for rid, e in pairs(cat) do
			for _, rg in ipairs(e.reag or {}) do add(rg.id, prof, rid) end
		end
	end
	for pid, gp in pairs(G and G.profs or {}) do
		local name = names and names[pid]
		for prof, cat in pairs(db.catalog or {}) do
			if name then break end
			for rid in pairs(gp.recipes) do
				if cat[rid] then
					name = prof
					break
				end
			end
		end
		if name then
			for rid, t in pairs(gp.recipes) do
				local r = t[8] or {}
				for i = 1, #r, 2 do add(r[i], name, rid) end
			end
		end
	end
	return idx
end

-- Recettes du métier connues sur le compte (au moins un perso).
function Recipes:AccountCount(db, prof)
	local seen, n = {}, 0
	for _, profs in pairs(db.known) do
		for id in pairs(profs[prof] and profs[prof].recipes or {}) do
			if not seen[id] then
				seen[id], n = true, n + 1
			end
		end
	end
	return n
end

-- Palier d'un métier selon son maximum (75 apprenti, 150 compagnon, 225 expert, 300 artisan) : n° 1 à 4.
function Recipes:Tier(max)
	if not max or max <= 75 then return 1 end
	if max <= 150 then return 2 end
	if max <= 225 then return 3 end
	return 4
end

-- Niveau de métier à partir duquel le palier suivant s'achète chez le maître (50, 125, 200), nil au dernier palier.
function Recipes:NextTierAt(max)
	local t = self:Tier(max)
	if t >= 4 then return nil end
	return t * 75 - 25
end

-- Objets « recette » (« Recette : Sagerelle fumée », « Plans : ... ») retenus en jeu (0.7.150) : quand Hydre en voit
-- un (infobulle, sacs et banques du compte, marchands relevés), il note son n° sous le nom de la recette qu'il
-- apprend, pour son prix (Auctionator) et une recherche exacte. db.recipeItems[nom de la recette] = n° d'objet.
-- isRecipe : l'objet est de la classe « recette » du jeu (C_Item.GetItemInfoInstant, classe 9).
function Recipes:LearnItem(db, id, name, isRecipe)
	if not (isRecipe and type(id) == "number" and type(name) == "string") then return false end
	local short = name:match("^[^:]+:%s*(.+)$")
	if not short or short == "" then return false end
	db.recipeItems = db.recipeItems or {}
	if db.recipeItems[short] == id then return false end
	db.recipeItems[short] = id
	return true
end

-- N° de l'objet qui apprend la recette nommée recipeName, ou nil.
function Recipes:ItemFor(db, recipeName)
	return db.recipeItems and recipeName and db.recipeItems[recipeName] or nil
end

-- Qui se sert d'un composant (marteau dans les sacs, docs/maquette-sacs-artisanat.png, A, 0.7.180).
-- uses = { [métier] = nombre de recettes qui le demandent } (ReagentIndex) ; chars = fiches du compte.
-- Rend { { prof, n, key, c, mine } } : un perso par métier pratiqué sur le compte (le perso en jeu s'il l'a, sinon
-- le premier par clé), les métiers du perso en jeu d'abord, puis par nom. onlyMine : seulement ceux du perso en jeu.
function Recipes:CraftUsers(uses, chars, currentKey, onlyMine)
	local out = {}
	local cur = currentKey and chars[currentKey]
	for prof, n in pairs(uses or {}) do
		local key
		if cur and cur.professions and cur.professions[prof] then
			key = currentKey
		elseif not onlyMine then
			for k, c in pairs(chars) do
				if c.professions and c.professions[prof] and (not key or k < key) then key = k end
			end
		end
		if key then
			out[#out + 1] = { prof = prof, n = type(n) == "number" and n or 0, key = key, c = chars[key],
				mine = key == currentKey }
		end
	end
	table.sort(out, function(a, b)
		if a.mine ~= b.mine then return a.mine end
		return a.prof < b.prof
	end)
	return out
end
