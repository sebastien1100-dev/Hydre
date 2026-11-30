-- Hydre, module Savoir-faire (étape 4) : recettes, sans interface. Testé hors du jeu (tools/tests/run.lua).
-- Sur Forever, la fenêtre d'un métier donne TOUTES les recettes du métier (C_TradeSkillUI.GetAllRecipeIDs), apprises
-- ou non, avec la difficulté (couleur) pour le perso et le niveau où la recette devient grise (maxTrivialLevel).
-- Pas de base de recettes venue d'un site : le catalogue se remplit à chaque ouverture d'un métier.
--
-- Rangé dans module.db :
--   catalog[métier] = { [n° de recette] = { name, icon, trivial, out } }           -- toutes les recettes vues
--   known[clé du perso][métier] = { at, rank, max, recipes = { [n°] = difficulté } } -- apprises par ce perso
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
-- { prof, rank, max, recipes = { { id, name, icon, learned, diff, trivial } } }, ou nil (métier d'un autre joueur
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
	local out = { prof = prof, rank = safe(pi.skillLevel), max = safe(pi.maxSkillLevel), recipes = {} }
	for _, id in ipairs(ids) do
		local okR, r = call(TS.GetRecipeInfo, id)
		if okR and type(r) == "table" and safe(r.name) then
			out.recipes[#out.recipes + 1] = {
				id = id, name = safe(r.name), icon = safe(r.icon), learned = safe(r.learned) == true,
				diff = safe(r.relativeDifficulty), trivial = safe(r.maxTrivialLevel),
			}
		end
	end
	return out
end

-- Objet fabriqué par une recette (lu une fois, gardé dans le catalogue).
function Recipes:Output(id)
	local TS = _G.C_TradeSkillUI
	local ok, sch = call(TS and TS.GetRecipeSchematic, id, false)
	return ok and type(sch) == "table" and safe(sch.outputItemID) or nil
end

---------------------------------------------------------------------------
-- Calculs (sans le jeu)
---------------------------------------------------------------------------
-- Enregistre un relevé : catalogue du métier (toutes les recettes) et recettes apprises par le perso.
-- output : function(id) » objet fabriqué (appelée seulement pour les recettes pas encore au catalogue).
function Recipes:Record(db, key, data, now, output)
	db.catalog[data.prof] = db.catalog[data.prof] or {}
	local cat = db.catalog[data.prof]
	db.known[key] = db.known[key] or {}
	local learned = {}
	for _, r in ipairs(data.recipes) do
		local e = cat[r.id]
		if not e then
			e = { out = output and output(r.id) or nil }
			cat[r.id] = e
		end
		e.name, e.icon, e.trivial = r.name, r.icon or e.icon, r.trivial or e.trivial
		if r.learned then learned[r.id] = r.diff or 3 end
	end
	db.known[key][data.prof] = { at = now, rank = data.rank, max = data.max, recipes = learned }
end

-- Recettes d'un métier à montrer : { { id, name, icon, trivial, out, who = { { key, c, diff } } } }.
-- filter : "all" (connues d'au moins un perso), "skillup" (font encore monter un perso : orange, jaune, vert).
-- text : recherche dans le nom de la recette (majuscules et accents ignorés).
function Recipes:Rows(db, chars, prof, filter, text)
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
			rows[#rows + 1] = { id = id, name = e.name, icon = e.icon, trivial = e.trivial, out = e.out, who = who }
		end
	end
	table.sort(rows, function(a, b)
		if (a.trivial or 0) ~= (b.trivial or 0) then return (a.trivial or 0) > (b.trivial or 0) end
		return (a.name or "") < (b.name or "")
	end)
	return rows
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
