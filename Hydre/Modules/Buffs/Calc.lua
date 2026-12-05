-- Hydre, module Buffs (0.7.49) : calculs sans interface, testés hors du jeu (tools/tests/run.lua).
-- Buffs à la volée (maquettes validées : docs/maquette-buffs.png, docs/maquette-buffs-paladin.png) : le buff qui
-- manque ou qui finit bientôt, sur la cible, puis sur soi, puis sur le groupe ; le meilleur rang que la cible peut
-- recevoir. Table des sorts écrite pour Hydre (numéros des rangs et niveau où chacun s'apprend).
--
-- Une unité vue par le calcul : { unit, name, class, level, kind = "target" / "self" / "group", auras = { [spellId] =
--   secondes restantes (math.huge : sans fin) } }.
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

-- Paladin : bénédictions (une par classe, d'après le plan).
M.BLESSINGS = {
	{ key = "might", ranks = { { 19740, 4 }, { 19834, 12 }, { 19835, 22 }, { 19836, 32 }, { 19837, 42 }, { 19838, 52 },
		{ 25291, 60 } } },
	{ key = "wisdom", ranks = { { 19742, 14 }, { 19850, 24 }, { 19852, 34 }, { 19853, 44 }, { 19854, 54 }, { 25290, 60 } } },
	{ key = "kings", ranks = { { 20217, 20 } } },
	{ key = "light", ranks = { { 19977, 40 }, { 19978, 50 }, { 19979, 60 } } },
	{ key = "salvation", ranks = { { 1038, 26 } } },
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
--   scopes = { [clé] = { target, self, group } }, plan = { [classe] = clé de bénédiction }, aura = clé ou nil }
-- Rend { { unit, name, class, kind, key, id, rank, remaining (nil : absent) } }.
---------------------------------------------------------------------------
function M:Queue(ctx)
	local out = {}
	local warn = ctx.warn or 0
	local function need(remaining)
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
				if need(remaining) then
					local id, rank = self:BestRank(b, ctx.known, u.kind ~= "self" and u.level or nil)
					if id then push(u, b, id, rank, remaining) end
				end
			end
		end
		return out
	end
	for _, u in ipairs(ctx.units) do
		for _, spell in ipairs(self:Spells(ctx.class)) do
			local sc = self:Scopes((ctx.scopes or {})[spell.key], spell)
			if sc[u.kind] then
				local remaining = self:Remaining(u.auras, spell)
				if need(remaining) then
					local id, rank = self:BestRank(spell, ctx.known, u.kind ~= "self" and u.level or nil)
					if id then push(u, spell, id, rank, remaining) end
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
