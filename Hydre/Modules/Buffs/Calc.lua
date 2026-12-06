-- Hydre, module Buffs (0.7.49) : calculs sans interface, testés hors du jeu (tools/tests/run.lua).
-- Buffs à la volée (maquettes validées : docs/maquette-buffs.png, docs/maquette-buffs-paladin.png) : le buff qui
-- manque ou qui finit bientôt, sur la cible, puis sur soi, puis sur le groupe ; le meilleur rang que la cible peut
-- recevoir. Table des sorts écrite pour Hydre (numéros des rangs et niveau où chacun s'apprend).
--
-- Une unité vue par le calcul : { unit, name, class, level, kind = "target" / "self" / "group" / "around", auras = {
--   [spellId] = secondes restantes (math.huge : sans fin) } }. « around » (0.7.53) : joueur croisé en monde ouvert, pris
--   sur sa barre de nom ; il reçoit les sorts cochés pour la cible, seulement s'il ne les a pas du tout (le buff d'un
--   autre joueur n'est jamais remplacé).
local Hydre = _G.Hydre

Hydre.Buffs = Hydre.Buffs or {}
local M = {}
Hydre.Buffs.Calc = M

M.RANK_GAP = 10    -- un rang appris au niveau N ne se lance que sur une cible de niveau N - 10 ou plus
M.KINDS = { "target", "self", "group" }

-- Sorts entretenus, par classe. ranks = { { n° du sort, niveau } } du plus bas au plus haut ; also = autres sorts
-- qui donnent le même effet (versions de groupe, autre armure...) ; can = où il peut aller ; on = cochés au départ.
M.SPELLS = {
	PRIEST = {
		{ key = "fort", ranks = { { 1243, 1 }, { 1244, 12 }, { 1245, 24 }, { 2791, 36 }, { 10937, 48 }, { 10938, 60 } },
			also = { 21562, 21564 }, can = { target = true, self = true, group = true },
			on = { target = true, self = true, group = true } },
		{ key = "spirit", ranks = { { 14752, 30 }, { 14818, 40 }, { 14819, 50 }, { 27841, 60 } }, also = { 27681 },
			can = { target = true, self = true, group = true }, on = { target = true, self = true, group = true } },
		{ key = "shadow", ranks = { { 976, 30 }, { 10957, 42 }, { 10958, 56 } }, also = { 27683 },
			can = { target = true, self = true, group = true }, on = {} },
		{ key = "innerfire", ranks = { { 588, 12 }, { 7128, 20 }, { 602, 30 }, { 1006, 40 }, { 10951, 50 }, { 10952, 60 } },
			can = { self = true }, on = { self = true } },
	},
	MAGE = {
		{ key = "int", ranks = { { 1459, 1 }, { 1460, 14 }, { 1461, 28 }, { 10156, 42 }, { 10157, 56 } }, also = { 23028 },
			can = { target = true, self = true, group = true }, on = { target = true, self = true, group = true } },
		{ key = "armor", ranks = { { 168, 1 }, { 7300, 10 }, { 7301, 20 }, { 7302, 30 }, { 7320, 40 }, { 10219, 50 },
			{ 10220, 60 } }, also = { 6117, 22782, 22783 }, can = { self = true }, on = { self = true } },
	},
	DRUID = {
		{ key = "motw", ranks = { { 1126, 1 }, { 5232, 10 }, { 6756, 20 }, { 5234, 30 }, { 8907, 40 }, { 9884, 50 },
			{ 9885, 60 } }, also = { 21849, 21850 }, can = { target = true, self = true, group = true },
			on = { target = true, self = true, group = true } },
		{ key = "thorns", ranks = { { 467, 6 }, { 782, 14 }, { 1075, 24 }, { 8914, 34 }, { 9756, 44 }, { 9910, 54 } },
			can = { target = true, self = true, group = true }, on = {} },
	},
	WARLOCK = {
		{ key = "demonarmor", ranks = { { 687, 1 }, { 696, 10 }, { 706, 20 }, { 1086, 30 }, { 11733, 40 }, { 11734, 50 },
			{ 11735, 60 } }, can = { self = true }, on = { self = true } },
	},
	SHAMAN = {
		{ key = "lshield", ranks = { { 324, 8 }, { 325, 16 }, { 905, 24 }, { 945, 32 }, { 8134, 40 }, { 10431, 48 },
			{ 10432, 56 } }, can = { self = true }, on = { self = true } },
		-- enchantements d'arme (0.7.55, docs/maquette-buffs-chaman.png) : sur l'arme en main droite, un seul à la
		-- fois, choisi par perso (M:Queue, ctx.imbue) ; lus sur l'arme (ctx.weapon), pas dans les effets
		{ key = "rockbiter", weapon = true, ranks = { { 8017, 1 }, { 8018, 8 }, { 8019, 16 }, { 10399, 24 }, { 16314, 34 },
			{ 16315, 44 }, { 16316, 54 } }, can = { self = true }, on = {} },
		{ key = "flametongue", weapon = true, ranks = { { 8024, 10 }, { 8027, 18 }, { 8030, 26 }, { 16339, 36 },
			{ 16341, 46 }, { 16342, 56 } }, can = { self = true }, on = {} },
		{ key = "frostbrand", weapon = true, ranks = { { 8033, 20 }, { 8038, 28 }, { 10456, 38 }, { 16355, 48 },
			{ 16356, 58 } }, can = { self = true }, on = {} },
		{ key = "windfury", weapon = true, ranks = { { 8232, 30 }, { 8235, 40 }, { 10486, 50 }, { 16362, 60 } },
			can = { self = true }, on = {} },
	},
	HUNTER = {
		{ key = "trueshot", ranks = { { 19506, 40 }, { 20905, 50 }, { 20906, 60 } }, can = { self = true },
			on = { self = true } },
	},
	WARRIOR = {
		{ key = "shout", ranks = { { 6673, 1 }, { 5242, 12 }, { 6192, 22 }, { 11549, 32 }, { 11550, 42 }, { 11551, 52 },
			{ 25289, 60 } }, can = { self = true }, on = { self = true } },
	},
}

-- Paladin : bénédictions (une par classe, d'après le plan). also : bénédictions supérieures (15 min, par classe),
-- comptées comme plus fortes que tous nos rangs.
M.BLESSINGS = {
	{ key = "might", ranks = { { 19740, 4 }, { 19834, 12 }, { 19835, 22 }, { 19836, 32 }, { 19837, 42 }, { 19838, 52 },
		{ 25291, 60 } }, also = { 25782, 25916 } },
	{ key = "wisdom", ranks = { { 19742, 14 }, { 19850, 24 }, { 19852, 34 }, { 19853, 44 }, { 19854, 54 }, { 25290, 60 } },
		also = { 25894, 25918 } },
	{ key = "kings", ranks = { { 20217, 20 } }, also = { 25898 } },
	{ key = "light", ranks = { { 19977, 40 }, { 19978, 50 }, { 19979, 60 } }, also = { 25890 } },
	{ key = "salvation", ranks = { { 1038, 26 } }, also = { 25895 } },
}
-- Auras de classe (une active sur soi ; rappelée quand il n'y en a aucune) : paladin (auras), chasseur (aspects).
-- noCycle : comptée comme active, jamais proposée (guépard et meute : le groupe est ralenti au premier coup).
M.CLASS_AURAS = {
	PALADIN = {
		{ key = "devotion", ranks = { { 465, 1 }, { 10290, 10 }, { 643, 20 }, { 10291, 30 }, { 1032, 40 }, { 10292, 50 },
			{ 10293, 60 } } },
		{ key = "retribution", ranks = { { 7294, 16 }, { 10298, 26 }, { 10299, 36 }, { 10300, 46 }, { 10301, 56 } } },
		{ key = "concentration", ranks = { { 19746, 22 } } },
		{ key = "shadowres", ranks = { { 19876, 28 }, { 19895, 40 }, { 19896, 52 } } },
		{ key = "frostres", ranks = { { 19888, 32 }, { 19897, 44 }, { 19898, 56 } } },
		{ key = "fireres", ranks = { { 19891, 36 }, { 19899, 48 }, { 19900, 60 } } },
	},
	HUNTER = {
		{ key = "hawk", ranks = { { 13165, 10 }, { 14318, 18 }, { 14319, 28 }, { 14320, 38 }, { 14321, 48 }, { 14322, 58 },
			{ 25296, 60 } } },
		{ key = "monkey", ranks = { { 13163, 4 } } },
		{ key = "wild", ranks = { { 20043, 46 }, { 20190, 56 } } },
		{ key = "beast", ranks = { { 13161, 30 } } },
		{ key = "cheetah", ranks = { { 5118, 20 } }, noCycle = true },
		{ key = "pack", ranks = { { 13159, 40 } }, noCycle = true },
	},
}
M.AURA_DEFAULT = { PALADIN = "devotion", HUNTER = "hawk" }

-- Classes du plan des bénédictions (PET : les familiers), et ce que chacune reçoit au départ.
M.IMBUE_DEFAULT = "rockbiter" -- enchantement d'arme du chaman tant qu'il n'en a pas choisi
M.PLAN_CLASSES = { "WARRIOR", "ROGUE", "HUNTER", "MAGE", "WARLOCK", "PRIEST", "DRUID", "PALADIN", "SHAMAN", "PET" }
M.PLAN_DEFAULT = { WARRIOR = "might", ROGUE = "might", HUNTER = "might", PET = "might" }

local function byKey(list, key)
	for _, s in ipairs(list) do
		if s.key == key then return s end
	end
	return nil
end
function M:Blessing(key) return byKey(self.BLESSINGS, key) end
function M:Auras(class) return self.CLASS_AURAS[class or ""] end
function M:Aura(key, class) return byKey(self.CLASS_AURAS[class or "PALADIN"] or {}, key) end

-- Sorts entretenus d'une classe (le paladin n'en a pas : bénédictions et aura à part).
function M:Spells(class) return self.SPELLS[class or ""] or {} end

-- Tous les numéros qui donnent cet effet.
function M:Family(spell)
	local out = {}
	for _, r in ipairs(spell.ranks) do out[#out + 1] = r[1] end
	for _, id in ipairs(spell.also or {}) do out[#out + 1] = id end
	return out
end

-- Meilleur rang connu ; targetLevel : rang que cette cible peut recevoir (nil : sur soi, pas de limite).
-- Rend le n° du sort et le numéro du rang, ou nil (rien de connu, ou cible trop basse).
function M:BestRank(spell, known, targetLevel)
	for i = #spell.ranks, 1, -1 do
		local id, lvl = spell.ranks[i][1], spell.ranks[i][2]
		if known(id) and (not targetLevel or lvl <= targetLevel + self.RANK_GAP) then return id, i end
	end
	return nil
end

function M:IsKnown(spell, known)
	for _, r in ipairs(spell.ranks) do
		if known(r[1]) then return true end
	end
	return false
end

-- Reste de l'effet sur l'unité (le plus long des sorts de la famille), ou nil s'il manque.
function M:Remaining(auras, spell)
	local best
	for _, id in ipairs(self:Family(spell)) do
		local r = auras and auras[id]
		if r and (not best or r > best) then best = r end
	end
	return best
end

-- Rang de l'effet déjà sur l'unité : numéro du plus haut rang présent, math.huge pour une autre version (also :
-- bénédiction supérieure, version de groupe...), nil s'il n'y est pas.
function M:RankOn(auras, spell)
	if not auras then return nil end
	for _, id in ipairs(spell.also or {}) do
		if auras[id] then return math.huge end
	end
	for i = #spell.ranks, 1, -1 do
		if auras[spell.ranks[i][1]] then return i end
	end
	return nil
end

-- Réglages de portée d'un sort : ceux du joueur, sinon ceux de départ.
function M:Scopes(saved, spell)
	local out = {}
	for _, k in ipairs(self.KINDS) do
		if spell.can[k] then
			if saved and saved[k] ~= nil then out[k] = saved[k] else out[k] = spell.on[k] == true end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- File : ce qu'il faut lancer, dans l'ordre. ctx = {
--   class, units = { ... } (dans l'ordre voulu, déjà sans doublons), known = function(id), warn = secondes,
--   scopes = { [clé] = { target, self, group } }, plan = { [classe] = clé de bénédiction }, aura = clé ou nil,
--   imbue = clé de l'enchantement d'arme choisi (chaman), weapon = { has, remaining } (arme en main droite, nil sans
--   arme) }. Une arme qui porte déjà un enchantement temporaire (même une pierre ou une huile) compte comme couverte.
-- Rend { { unit, name, class, kind, key, id, rank, remaining (nil : absent) } }.
---------------------------------------------------------------------------
function M:Queue(ctx)
	local out = {}
	local warn = ctx.warn or 0
	local function need(remaining, kind)
		if kind == "around" then return remaining == nil end
		return remaining == nil or (remaining ~= math.huge and remaining <= warn)
	end
	local function push(u, spell, id, rank, remaining)
		out[#out + 1] = { unit = u.unit, name = u.name, class = u.class, kind = u.kind, key = spell.key, id = id,
			rank = rank, remaining = remaining }
	end
	-- aura de classe (paladin, chasseur) : sur soi, si aucune
	local list = self:Auras(ctx.class)
	local aura = list and ctx.aura and self:Aura(ctx.aura, ctx.class)
	if aura then
		local any
		for _, a in ipairs(list) do any = any or self:Remaining(ctx.selfAuras or {}, a) end
		if not any then
			local id, rank = self:BestRank(aura, ctx.known)
			if id then
				push({ unit = "player", name = ctx.selfName, class = ctx.class, kind = "self" }, aura, id, rank, nil)
			end
		end
	end
	if ctx.class == "PALADIN" then
		for _, u in ipairs(ctx.units) do
			local b = self:Blessing((ctx.plan or {})[u.class or ""] or self.PLAN_DEFAULT[u.class or ""] or "wisdom")
			if b then
				local remaining = self:Remaining(u.auras, b)
				if need(remaining, u.kind) then
					local id, rank = self:BestRank(b, ctx.known, u.kind ~= "self" and u.level or nil)
					-- déjà une bénédiction plus forte que la nôtre (autre paladin, bénédiction supérieure) : on la laisse,
					-- même quand elle finit bientôt (le jeu refuserait de la remplacer par un rang plus faible)
					local on = remaining and self:RankOn(u.auras, b)
					if id and not (on and on > rank) then push(u, b, id, rank, remaining) end
				end
			end
		end
		return out
	end
	for _, u in ipairs(ctx.units) do
		for _, spell in ipairs(self:Spells(ctx.class)) do
			if spell.weapon then
				local w = ctx.weapon
				if u.kind == "self" and w and spell.key == ctx.imbue then
					local remaining = w.has and (w.remaining or math.huge) or nil
					if need(remaining, "self") then
						local id, rank = self:BestRank(spell, ctx.known)
						if id then
							push(u, spell, id, rank, remaining)
							out[#out].weapon = true
						end
					end
				end
			else
				local sc = self:Scopes((ctx.scopes or {})[spell.key], spell)
				if sc[u.kind == "around" and "target" or u.kind] then
					local remaining = self:Remaining(u.auras, spell)
					if need(remaining, u.kind) then
						local id, rank = self:BestRank(spell, ctx.known, u.kind ~= "self" and u.level or nil)
						-- déjà un rang plus fort que le nôtre (joueur de plus haut niveau, version de groupe) : on le laisse
						local on = remaining and self:RankOn(u.auras, spell)
						if id and not (on and on > rank) then push(u, spell, id, rank, remaining) end
					end
				end
			end
		end
	end
	return out
end

-- Nom d'une touche : court (sur l'icône : « S3 », « sF ») ou lisible (« Maj-Souris 3 »). L = textes d'Hydre.
local MOUSE_SHORT = { BUTTON3 = "BUF_KEY_M3_S", BUTTON4 = "BUF_KEY_M4_S", BUTTON5 = "BUF_KEY_M5_S",
	MOUSEWHEELUP = "BUF_KEY_WUP_S", MOUSEWHEELDOWN = "BUF_KEY_WDOWN_S" }
local MOUSE_LONG = { BUTTON3 = "BUF_KEY_M3", BUTTON4 = "BUF_KEY_M4", BUTTON5 = "BUF_KEY_M5",
	MOUSEWHEELUP = "BUF_KEY_WUP", MOUSEWHEELDOWN = "BUF_KEY_WDOWN" }
function M:KeyText(key, short, L)
	if type(key) ~= "string" or key == "" then return short and "" or "-" end
	local mods, base = "", key
	for _, m in ipairs({ { "ALT%-", "a", "BUF_KEY_ALT" }, { "CTRL%-", "c", "BUF_KEY_CTRL" }, { "SHIFT%-", "s", "BUF_KEY_SHIFT" } }) do
		if base:find("^" .. m[1]) then
			base = base:gsub("^" .. m[1], "")
			mods = mods .. (short and m[2] or (L[m[3]] .. "-"))
		end
	end
	if short then return mods .. (MOUSE_SHORT[base] and L[MOUSE_SHORT[base]] or base) end
	return mods .. (MOUSE_LONG[base] and L[MOUSE_LONG[base]] or base)
end

---------------------------------------------------------------------------
-- Plusieurs paladins (étape 2, docs/maquette-buffs-repartir.png). Un paladin vu par le calcul : { name, known =
-- { [clé] = true } (bénédictions), auras = { [clé] = true }, plan = { [classe] = clé }, aura = clé }.
---------------------------------------------------------------------------
-- Ce qui sert le plus à chaque classe, du plus utile au moins utile (Rois en tête : il vient d'un talent, rare).
M.SPLIT_PRIORITY = {
	WARRIOR = { "kings", "might", "light" },
	ROGUE = { "kings", "might", "salvation", "light" },
	HUNTER = { "kings", "might", "wisdom", "salvation", "light" },
	PET = { "kings", "might", "light" },
	MAGE = { "kings", "wisdom", "salvation", "light" },
	WARLOCK = { "kings", "wisdom", "salvation", "light" },
	PRIEST = { "kings", "wisdom", "salvation", "light" },
	DRUID = { "kings", "wisdom", "might", "salvation", "light" },
	PALADIN = { "kings", "wisdom", "might", "salvation", "light" },
	SHAMAN = { "kings", "wisdom", "might", "salvation", "light" },
}
M.AURA_PRIORITY = { "devotion", "concentration", "retribution", "shadowres", "fireres", "frostres" }

-- Meilleure attribution d'une liste de choix entre paladins, chacun un choix différent (ou rien) : tous les cas
-- sont essayés (4 paladins et 6 choix au plus) ; un choix plus haut dans la liste vaut plus que tous ceux d'en
-- dessous réunis. canFn(paladin, clé). Rend { [i du paladin] = clé ou nil }.
local function bestSplit(pals, prio, canFn)
	local n = #prio
	local weight = {}
	for i, k in ipairs(prio) do weight[k] = 2 ^ (n - i) end
	local best, bestScore, cur, used = {}, -1, {}, {}
	local function walk(i, score)
		if i > #pals then
			if score > bestScore then
				bestScore = score
				for j = 1, #pals do best[j] = cur[j] end
			end
			return
		end
		for _, k in ipairs(prio) do
			if not used[k] and canFn(pals[i], k) then
				used[k], cur[i] = true, k
				walk(i + 1, score + weight[k])
				used[k], cur[i] = nil, nil
			end
		end
		cur[i] = nil
		walk(i + 1, score)
	end
	walk(1, 0)
	return best
end

-- Répartition : pour chaque classe, une bénédiction différente par paladin, selon ce qu'il connaît ; une aura
-- différente chacun. pals : liste (dans un ordre stable). Rend { [nom] = { plan = { [classe] = clé }, aura = clé } }.
function M:Split(pals)
	local out = {}
	for _, p in ipairs(pals) do out[p.name] = { plan = {} } end
	for _, cls in ipairs(self.PLAN_CLASSES) do
		local pick = bestSplit(pals, self.SPLIT_PRIORITY[cls] or self.SPLIT_PRIORITY.MAGE,
			function(p, k) return p.known and p.known[k] end)
		for i, p in ipairs(pals) do
			-- rien d'utile de plus : sa première bénédiction connue (mieux qu'aucune)
			local k = pick[i]
			if not k then
				for _, b in ipairs(self.BLESSINGS) do
					if p.known and p.known[b.key] then k = b.key break end
				end
			end
			out[p.name].plan[cls] = k
		end
	end
	local auras = bestSplit(pals, self.AURA_PRIORITY, function(p, k) return p.auras and p.auras[k] end)
	for i, p in ipairs(pals) do out[p.name].aura = auras[i] end
	return out
end

-- Doublons : pour chaque classe, une bénédiction donnée par deux paladins ou plus. pals : ceux dont on connaît le
-- plan. Rend { { class, key, names = { ... } } } dans l'ordre des classes.
function M:Duplicates(pals)
	local out = {}
	for _, cls in ipairs(self.PLAN_CLASSES) do
		local seen = {}
		for _, p in ipairs(pals) do
			local k = p.plan and p.plan[cls]
			if k then
				seen[k] = seen[k] or {}
				table.insert(seen[k], p.name)
			end
		end
		for _, b in ipairs(self.BLESSINGS) do
			local names = seen[b.key]
			if names and #names > 1 then out[#out + 1] = { class = cls, key = b.key, names = names } end
		end
	end
	return out
end

-- Messages entre Hydre (préfixe « HydreBuf ») : une lettre par bénédiction et par aura.
M.LETTER = { might = "m", wisdom = "w", kings = "k", light = "l", salvation = "s",
	devotion = "d", retribution = "r", concentration = "c", shadowres = "o", frostres = "f", fireres = "i" }
local FROM_LETTER = {}
for k, v in pairs(M.LETTER) do FROM_LETTER[v] = k end

local function setLetters(set, list)
	local s = ""
	for _, e in ipairs(list) do
		if set and set[e.key] then s = s .. M.LETTER[e.key] end
	end
	return s ~= "" and s or "-"
end
local function lettersSet(s)
	local set = {}
	for ch in (s or ""):gmatch("%a") do
		if FROM_LETTER[ch] then set[FROM_LETTER[ch]] = true end
	end
	return set
end
local function planLetters(plan)
	local s = ""
	for _, cls in ipairs(M.PLAN_CLASSES) do s = s .. ((plan and M.LETTER[plan[cls] or ""]) or "-") end
	return s
end
local function lettersPlan(s)
	local plan = {}
	for i, cls in ipairs(M.PLAN_CLASSES) do
		local k = FROM_LETTER[(s or ""):sub(i, i)]
		if k and M:Blessing(k) then plan[cls] = k end
	end
	return plan
end

-- « ME:connues:auras connues:plan:aura » : ce que je connais et ce que je donne.
function M:EncodeMe(p)
	return "ME:" .. setLetters(p.known, self.BLESSINGS) .. ":" .. setLetters(p.auras, self.CLASS_AURAS.PALADIN) .. ":"
		.. planLetters(p.plan) .. ":" .. ((p.aura and self.LETTER[p.aura]) or "-")
end

-- « SET:nom=plan/aura;nom=plan/aura » : la répartition, envoyée par qui a cliqué « Répartir ».
function M:EncodeSet(split, order)
	local parts = {}
	for _, name in ipairs(order) do
		local e = split[name]
		if e then parts[#parts + 1] = name .. "=" .. planLetters(e.plan) .. "/" .. ((e.aura and self.LETTER[e.aura]) or "-") end
	end
	return "SET:" .. table.concat(parts, ";")
end

-- Lit un message : rend le type et son contenu (« ME » : { known, auras, plan, aura } ; « SET » : { [nom] = { plan,
-- aura } } ; « REQ » : rien), ou nil s'il n'est pas compris.
function M:Decode(msg)
	if type(msg) ~= "string" then return nil end
	if msg == "REQ" then return "REQ" end
	local known, auras, plan, aura = msg:match("^ME:([^:]*):([^:]*):([^:]*):([^:]*)$")
	if known then
		local a = FROM_LETTER[aura]
		return "ME", { known = lettersSet(known), auras = lettersSet(auras), plan = lettersPlan(plan),
			aura = a and self:Aura(a, "PALADIN") and a or nil }
	end
	local body = msg:match("^SET:(.*)$")
	if body then
		local out = {}
		for name, p, a in body:gmatch("([^;=]+)=([^/;]*)/([^;]*)") do
			local ak = FROM_LETTER[a]
			out[name] = { plan = lettersPlan(p), aura = ak and self:Aura(ak, "PALADIN") and ak or nil }
		end
		return "SET", out
	end
	return nil
end

---------------------------------------------------------------------------
-- Messages de PallyPower (préfixe « PLPWR », version Forever) : seulement leur format, pour se comprendre ; aucun
-- code repris. Classes 1 à 9 : guerrier, voleur, prêtre, druide, paladin, chasseur, mage, démoniste, chaman (pas de
-- familiers) ; bénédictions 1 à 6 : sagesse, puissance, rois, salut, lumière, sanctuaire ; auras 1 à 7 : dévotion,
-- vindicte, concentration, ombre, givre, feu, sainteté (0 : aucune).
---------------------------------------------------------------------------
M.PP_CLASSES = { "WARRIOR", "ROGUE", "PRIEST", "DRUID", "PALADIN", "HUNTER", "MAGE", "WARLOCK", "SHAMAN" }
M.PP_BLESSINGS = { "wisdom", "might", "kings", "salvation", "light", false }
M.PP_AURAS = { "devotion", "retribution", "concentration", "shadowres", "frostres", "fireres", false }

local function ppIndex(list, key)
	for i, k in ipairs(list) do
		if k == key then return i end
	end
	return nil
end

-- Une paire par sort : rang (un chiffre hexadécimal) et points de talent (0) ; « nn » : pas connu.
local function ppPairs(list, ranks)
	local s = ""
	for _, k in ipairs(list) do
		local r = k and ranks and ranks[k]
		s = s .. (r and r > 0 and string.format("%x0", math.min(r, 15)) or "nn")
	end
	return s
end
local function ppKnown(list, pairsText)
	local set = {}
	for i, k in ipairs(list) do
		local pair = (pairsText or ""):sub(i * 2 - 1, i * 2)
		local r = tonumber(pair:sub(1, 1), 16)
		if k and r and r > 0 then set[k] = true end
	end
	return set
end
local function ppPlan(chars)
	local plan = {}
	for i, cls in ipairs(M.PP_CLASSES) do
		local k = M.PP_BLESSINGS[tonumber((chars or ""):sub(i, i)) or 0]
		if k then plan[cls] = k end
	end
	return plan
end
local function ppChars(plan)
	local s = ""
	for _, cls in ipairs(M.PP_CLASSES) do
		s = s .. tostring(ppIndex(M.PP_BLESSINGS, plan and plan[cls]) or "n")
	end
	return s
end

-- p = { ranks = { [clé] = n° du rang }, auraRanks = { [clé] = n° }, plan, aura }
function M:PPEncodeSelf(p) return "SELF " .. ppPairs(self.PP_BLESSINGS, p.ranks) .. "@" .. ppChars(p.plan) end
function M:PPEncodeASelf(p)
	return "ASELF " .. ppPairs(self.PP_AURAS, p.auraRanks) .. "@" .. tostring(ppIndex(self.PP_AURAS, p.aura) or 0)
end
function M:PPEncodePAssign(name, plan) return "PASSIGN " .. name .. "@" .. ppChars(plan) end
function M:PPEncodeAAssign(name, aura) return "AASSIGN " .. name .. " " .. tostring(ppIndex(self.PP_AURAS, aura) or 0) end

-- Lit un message de PallyPower : type et contenu (SELF : { known, plan } ; ASELF : { auras, aura } ; ASSIGN,
-- MASSIGN, PASSIGN : { name, plan (classes touchées seulement) } ; AASSIGN : { name, aura }), ou nil.
function M:PPDecode(msg)
	if type(msg) ~= "string" then return nil end
	if msg == "REQ" then return "REQ" end
	local sk, asg = msg:match("^SELF ([0-9a-fn]*)@([0-9n]*)$")
	if sk then return "SELF", { known = ppKnown(self.PP_BLESSINGS, sk), plan = ppPlan(asg) } end
	local ak, a = msg:match("^ASELF ([0-9a-fn]*)@(%d+)$")
	if ak then return "ASELF", { auras = ppKnown(self.PP_AURAS, ak), aura = self.PP_AURAS[tonumber(a)] or nil } end
	local name, c, b = msg:match("^ASSIGN (.+) (%d+) (%d+)$")
	if name then
		local cls = self.PP_CLASSES[tonumber(c)]
		if not cls then return nil end
		return "ASSIGN", { name = name, plan = { [cls] = self.PP_BLESSINGS[tonumber(b)] or false } }
	end
	name, b = msg:match("^MASSIGN (.+) (%d+)$")
	if name then
		local plan = {}
		for _, cls in ipairs(self.PP_CLASSES) do plan[cls] = self.PP_BLESSINGS[tonumber(b)] or false end
		return "ASSIGN", { name = name, plan = plan }
	end
	local chars
	name, chars = msg:match("^PASSIGN (.+)@([0-9n]+)$")
	if name then
		local plan = ppPlan(chars)
		for _, cls in ipairs(self.PP_CLASSES) do plan[cls] = plan[cls] or false end
		return "ASSIGN", { name = name, plan = plan }
	end
	name, a = msg:match("^AASSIGN (.+) (%d+)$")
	if name then return "AASSIGN", { name = name, aura = self.PP_AURAS[tonumber(a)] or false } end
	return nil
end

-- Bénédiction suivante (clic sur une case du plan) parmi celles que je connais.
function M:NextBlessing(current, known)
	local list = {}
	for _, b in ipairs(self.BLESSINGS) do
		if self:IsKnown(b, known) then list[#list + 1] = b.key end
	end
	if #list == 0 then return current end
	for i, k in ipairs(list) do
		if k == current then return list[i % #list + 1] end
	end
	return list[1]
end

function M:NextAura(current, known, class)
	local list = {}
	for _, a in ipairs(self:Auras(class) or {}) do
		if not a.noCycle and self:IsKnown(a, known) then list[#list + 1] = a.key end
	end
	if #list == 0 then return current end
	for i, k in ipairs(list) do
		if k == current then return list[i % #list + 1] end
	end
	return list[1]
end

---------------------------------------------------------------------------
-- Étape 3 (0.7.52) : icônes au-dessus des alliés. Depuis la file (M:Queue, sans le filtre de portée) : par unité
-- (jamais soi : pas de barre de nom au-dessus de soi), les buffs qui lui manquent, un par sort, max au plus.
-- Rend { [unité] = { entrées de la file } } et la liste des unités dans l'ordre de la file.
---------------------------------------------------------------------------
function M:AllyIcons(queue, max)
	local by, order = {}, {}
	for _, e in ipairs(queue or {}) do
		if e.kind ~= "self" and e.unit and e.unit ~= "player" then
			local list = by[e.unit]
			if not list then
				list = {}
				by[e.unit] = list
				order[#order + 1] = e.unit
			end
			local dup = false
			for _, o in ipairs(list) do dup = dup or o.key == e.key end
			if not dup and #list < (max or 3) then list[#list + 1] = e end
		end
	end
	return by, order
end


-- Macro pour un joueur croisé (comme WarbandKeeper, essayé sur Forever) : le cibler par son nom complet, lancer le
-- sort par son nom sur la cible (le jeu prend le rang que la cible peut recevoir), rendre la cible d'avant.
function M:AroundMacro(name, spell, hadTarget)
	return "/targetexact " .. name .. "\n/cast [@target,help,nodead] " .. spell .. "\n"
		.. (hadTarget and "/targetlasttarget" or "/cleartarget")
end

-- Remercier qui te buffe (0.7.54) : émotes possibles, tirées au hasard ; une fois par joueur toutes les 2 min.
M.THANK_EMOTES = { "THANK", "BOW", "SALUTE", "CHEER" }
M.THANK_EVERY = 120
-- rand(n) rend un entier de 1 à n (math.random en jeu). Rend l'émote, ou nil si ce joueur a été remercié il y a peu.
function M:ThankEmote(thanked, name, now, rand)
	if thanked[name] and now - thanked[name] < self.THANK_EVERY then return nil end
	thanked[name] = now
	return self.THANK_EMOTES[rand(#self.THANK_EMOTES)]
end
