-- Hydre, module LFG (0.7.47) : calculs sans interface, testés hors du jeu (tools/tests/run.lua).
-- Recherche de groupe du jeu (C_LFGList) vue depuis le perso en jeu (maquette validée : docs/maquette-lfg.png).
-- Idées reprises de WarbandKeeper (Modules/LFG.lua), jamais son code.
--
-- Un résultat lu dans le jeu (LFG.lua) : { id, leader, leaderClass, comment, members, delisted, self, age, activity,
--   counts = { tank, heal, dps } ou nil (illisible), list = { { name, class, level, role, leader } },
--   solo, class, level, roles = { tank, heal, dps } }.
-- Une valeur illisible (« secrète ») ne cache jamais un groupe : place supposée libre.
local Hydre = _G.Hydre

Hydre.LFG = Hydre.LFG or {}
local M = {}
Hydre.LFG.Calc = M

M.ROLES = { "tank", "heal", "dps" }
M.NEED = { tank = 1, heal = 1, dps = 3 } -- un groupe de cinq
M.ROLE_OF = { TANK = "tank", HEALER = "heal", DAMAGER = "dps" }
M.ORDER = { tank = 1, heal = 2, dps = 3 }
M.REQUEST_LIFE = 3 * 3600 -- une demande est gardée 3 h
M.MET_MAX = 40            -- joueurs croisés gardés

-- Rôles que chaque classe peut tenir.
M.CLASS_ROLES = {
	WARRIOR = { tank = true, dps = true },
	PALADIN = { tank = true, heal = true, dps = true },
	DRUID = { tank = true, heal = true, dps = true },
	PRIEST = { heal = true, dps = true },
	SHAMAN = { heal = true, dps = true },
	HUNTER = { dps = true },
	ROGUE = { dps = true },
	MAGE = { dps = true },
	WARLOCK = { dps = true },
}

function M:CanPlay(class, role)
	local r = self.CLASS_ROLES[class or ""]
	return r == nil or r[role] == true
end

-- Rôles choisis pour un perso : ceux enregistrés (seulement ceux que sa classe peut tenir), sinon dégâts.
function M:Roles(saved, class)
	local out, any = {}, false
	for _, role in ipairs(self.ROLES) do
		if saved and saved[role] and self:CanPlay(class, role) then
			out[role] = true
			any = true
		end
	end
	if not any then out[self:CanPlay(class, "dps") and "dps" or "heal"] = true end
	return out
end

---------------------------------------------------------------------------
-- Place dans un groupe
---------------------------------------------------------------------------
-- Rôles qui manquent (dans l'ordre tank, soins, dégâts, une entrée par place) ; comptes illisibles : on complète
-- d'après le nombre de membres (places de dégâts d'abord), sans rien supposer de plus.
function M:Missing(r)
	local out = {}
	local c = r.counts
	if c then
		for _, role in ipairs(self.ROLES) do
			for _ = (c[role] or 0) + 1, self.NEED[role] do out[#out + 1] = role end
		end
		return out
	end
	local free = 5 - (r.members or 1)
	for _ = 1, math.max(0, free) do out[#out + 1] = "any" end
	return out
end

-- Places d'un groupe dans l'ordre tank, soins, dégâts (demande du joueur) : { { member = m ou nil, role } }.
-- Chaque membre va à la place de son rôle ; rôle inconnu (souvent en donjon) : une place que sa classe peut tenir,
-- d'après les comptes du jeu. Les places vides gardent leur rôle.
function M:Layout(r)
	local pool = {}
	for _, m in ipairs(r.list or {}) do pool[#pool + 1] = m end
	local out = {}
	local function take(test)
		for i, m in ipairs(pool) do
			if test(m) then return table.remove(pool, i) end
		end
		return nil
	end
	local c = r.counts
	if c then
		for _, role in ipairs(self.ROLES) do
			local filled = c[role] or 0
			for _ = 1, filled do
				local m = take(function(x) return x.role == role end)
					or take(function(x) return x.role == nil and self:CanPlay(x.class, role) end)
					or take(function(x) return x.role == nil end)
				out[#out + 1] = { member = m, role = role }
			end
			for _ = filled + 1, self.NEED[role] do out[#out + 1] = { role = role, empty = true } end
		end
		for _, m in ipairs(pool) do out[#out + 1] = { member = m, role = m.role } end
		-- membres placés après coup (comptes plus petits que la liste) : rangés avant les places vides
		for i, p in ipairs(out) do p.i = i end
		table.sort(out, function(a, b)
			local ia, ib = self.ORDER[a.role or "dps"], self.ORDER[b.role or "dps"]
			if ia ~= ib then return ia < ib end
			local ea, eb = a.empty and 1 or 0, b.empty and 1 or 0
			if ea ~= eb then return ea < eb end
			return a.i < b.i
		end)
		return out
	end
	local at = {}
	for i, m in ipairs(pool) do at[m] = i end
	table.sort(pool, function(a, b)
		local ia, ib = self.ORDER[a.role or ""] or 4, self.ORDER[b.role or ""] or 4
		if ia ~= ib then return ia < ib end
		return at[a] < at[b]
	end)
	for _, m in ipairs(pool) do out[#out + 1] = { member = m, role = m.role } end
	for _ = #out + 1, math.max(#out, r.members or #out) do out[#out + 1] = { role = nil } end
	for _ = #out + 1, 5 do out[#out + 1] = { role = "any", empty = true } end
	return out
end

function M:Full(r)
	return (r.members or 0) >= 5 or (r.counts ~= nil and #self:Missing(r) == 0)
end

-- Rôle que je prendrais dans ce groupe (nil : pas de place pour mes rôles).
function M:FitRole(r, roles)
	if r.solo or r.delisted or r.self or self:Full(r) then return nil end
	local c = r.counts
	for _, role in ipairs(self.ROLES) do
		if roles[role] and (not c or (c[role] or 0) < self.NEED[role]) then return role end
	end
	return nil
end

-- Une annonce peut viser plusieurs donjons (r.activities, 0.7.71) : est-elle pour celui-ci ? Oui : r.activity devient
-- ce donjon (celui que le joueur regarde, nommé dans le message au chef). activity nil : tous.
function M:Match(r, activity)
	if not activity then return true end
	for _, a in ipairs(r.activities or { r.activity }) do
		if a == activity then
			r.activity = activity
			return true
		end
	end
	return false
end

-- Tri des résultats : { fit = groupes avec une place pour moi, other = les autres groupes, solo = joueurs seuls }.
-- activity : seulement ce donjon (nil : tous). Les plus récents d'abord.
function M:Split(results, roles, activity)
	local out = { fit = {}, other = {}, solo = {} }
	for _, r in ipairs(results or {}) do
		if not r.delisted and not r.self and self:Match(r, activity) then
			if r.solo then
				out.solo[#out.solo + 1] = r
			elseif self:FitRole(r, roles) then
				out.fit[#out.fit + 1] = r
			else
				out.other[#out.other + 1] = r
			end
		end
	end
	local function newer(a, b)
		if (a.age or 0) ~= (b.age or 0) then return (a.age or 0) < (b.age or 0) end
		return (a.id or 0) < (b.id or 0)
	end
	for _, list in pairs(out) do table.sort(list, newer) end
	return out
end

---------------------------------------------------------------------------
-- En groupe (0.7.61, maquette validée : docs/maquette-lfg-groupe.png) : mon groupe, les groupes qui peuvent nous
-- prendre tous, les joueurs seuls qui comblent un rôle manquant.
---------------------------------------------------------------------------
-- members : { { name, class, level, role (corrigé par le joueur ou donné par le jeu) ou nil, me, leader } } ;
-- mine : rôles choisis pour le perso en jeu (« Je joue »), pour deviner le sien. Rôle inconnu : une place qui manque
-- que la classe peut tenir (tank, puis soins), sinon dégâts.
-- Rend { list = { { name, class, level, role, guessed, me, leader } } (rangée tank, soins, dégâts), size,
--   have = { tank, heal, dps }, need = { rôle par place libre }, min, max (niveaux) }.
function M:Party(members, mine)
	local p = { list = {}, have = { tank = 0, heal = 0, dps = 0 }, need = {} }
	local pending = {}
	for i, m in ipairs(members or {}) do
		local e = { name = m.name, class = m.class, level = m.level, role = m.role, me = m.me, leader = m.leader, i = i,
			unit = m.unit }
		p.list[#p.list + 1] = e
		if e.role and p.have[e.role] then
			p.have[e.role] = p.have[e.role] + 1
		else
			e.role = nil
			pending[#pending + 1] = e
		end
		if e.level then
			p.min = math.min(p.min or e.level, e.level)
			p.max = math.max(p.max or e.level, e.level)
		end
	end
	for _, e in ipairs(pending) do
		local pick
		for _, role in ipairs(self.ROLES) do
			if not pick and (not e.me or not mine or mine[role]) and self:CanPlay(e.class, role)
				and p.have[role] < self.NEED[role] then
				pick = role
			end
		end
		if not pick and e.me and mine then
			for _, role in ipairs(self.ROLES) do
				if not pick and mine[role] then pick = role end
			end
		end
		pick = pick or (self:CanPlay(e.class, "dps") and "dps" or "heal")
		e.role, e.guessed = pick, true
		p.have[pick] = p.have[pick] + 1
	end
	table.sort(p.list, function(a, b)
		if a.role ~= b.role then return self.ORDER[a.role] < self.ORDER[b.role] end
		return a.i < b.i
	end)
	for _, role in ipairs(self.ROLES) do
		for _ = p.have[role] + 1, self.NEED[role] do p.need[#p.need + 1] = role end
	end
	p.size = #p.list
	return p
end

-- Rôles par nombre : { tank, heal, dps } » { { role, n } } dans l'ordre (« tank, 2 dégâts »).
function M:Count(roles)
	local n, out = {}, {}
	for _, role in ipairs(roles or {}) do n[role] = (n[role] or 0) + 1 end
	for _, role in ipairs(self.ROLES) do
		if n[role] then out[#out + 1] = { role = role, n = n[role] } end
	end
	return out
end

-- Ce groupe peut-il nous prendre tous ? true, sinon false et la raison : "full" (complet), "size" (places libres,
-- en 3e) ou le rôle qui n'a plus assez de place. Comptes illisibles : seules les places comptent.
function M:FitsParty(r, party)
	if r.solo or r.delisted or r.self then return false end
	local free = 5 - (r.members or 1)
	if free <= 0 then return false, "full" end
	if free < party.size then return false, "size", free end
	local c = r.counts
	if c then
		for _, role in ipairs(self.ROLES) do
			if (c[role] or 0) + party.have[role] > self.NEED[role] then return false, role end
		end
	end
	return true
end

-- Joueur seul vu depuis mon groupe : "low" (sous le niveau du donjon), "need" + rôle (il tient un rôle qui nous
-- manque), "have" + rôle (ses rôles sont déjà pris), nil (rôles inconnus).
function M:SoloFor(r, party, minLevel)
	if minLevel and minLevel > 0 and r.level and r.level < minLevel then return "low" end
	if type(r.roles) ~= "table" or next(r.roles) == nil then return nil end
	local first
	for _, role in ipairs(self.ROLES) do
		if r.roles[role] then
			first = first or role
			if party.have[role] < self.NEED[role] then return "need", role end
		end
	end
	if not first then return nil end
	return "have", first
end

-- Tri en groupe : { fit, other, solo } comme M:Split. Chaque résultat garde sa raison (r.why, r.whyN : groupes ;
-- r.forUs, r.forRole : joueurs seuls). minLevel(activity) : niveau conseillé d'un donjon. Joueurs seuls : ceux qui
-- comblent un manque d'abord, puis rôles inconnus, rôles déjà pris, trop bas.
function M:SplitParty(results, party, activity, minLevel)
	local out = { fit = {}, other = {}, solo = {} }
	for _, r in ipairs(results or {}) do
		if not r.delisted and not r.self and self:Match(r, activity) then
			if r.solo then
				r.forUs, r.forRole = self:SoloFor(r, party, minLevel and minLevel(r.activity))
				out.solo[#out.solo + 1] = r
			else
				local ok, why, n = self:FitsParty(r, party)
				r.why, r.whyN = why, n
				out[ok and "fit" or "other"][#out[ok and "fit" or "other"] + 1] = r
			end
		end
	end
	local function newer(a, b)
		if (a.age or 0) ~= (b.age or 0) then return (a.age or 0) < (b.age or 0) end
		return (a.id or 0) < (b.id or 0)
	end
	table.sort(out.fit, newer)
	table.sort(out.other, newer)
	local rank = { need = 1, have = 3, low = 4 }
	table.sort(out.solo, function(a, b)
		local ra, rb = rank[a.forUs or ""] or 2, rank[b.forUs or ""] or 2
		if ra ~= rb then return ra < rb end
		return newer(a, b)
	end)
	return out
end

-- Groupes trouvés par donjon (annonces encore en ligne ; une annonce compte pour chacun de ses donjons).
-- keep(r) : seulement ceux-là (0.7.73, demande du joueur : les groupes où l'on peut aller, sans les joueurs seuls).
function M:CountByActivity(results, keep)
	local out = {}
	for _, r in ipairs(results or {}) do
		if not r.delisted and not r.self and (not keep or keep(r)) then
			local seen = {}
			for _, a in ipairs(r.activities or { r.activity }) do
				if not seen[a] then
					seen[a] = true
					out[a] = (out[a] or 0) + 1
				end
			end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Échelle des donjons : « Pour toi » (mon niveau dans la fourchette conseillée), « Bientôt » (les quatre suivants),
-- « Trop faciles » (les trois derniers dépassés). acts : { { id, name, min, max } } ; sans niveaux : « Pour toi ».
---------------------------------------------------------------------------
-- top : en groupe, le plus haut niveau (level : le plus bas) ; « Pour vous » : tout le groupe dans la fourchette.
function M:Ladder(acts, level, top)
	top = top or level
	local out = { mine = {}, soon = {}, easy = {} }
	for _, a in ipairs(acts or {}) do
		local lo, hi = a.min or 0, a.max or 0
		if lo <= 0 and hi <= 0 then
			out.mine[#out.mine + 1] = a
		elseif lo > level then
			out.soon[#out.soon + 1] = a
		elseif hi > 0 and hi < top then
			out.easy[#out.easy + 1] = a
		else
			out.mine[#out.mine + 1] = a
		end
	end
	local function byMin(a, b)
		if (a.min or 0) ~= (b.min or 0) then return (a.min or 0) < (b.min or 0) end
		return (a.name or "") < (b.name or "")
	end
	table.sort(out.mine, byMin)
	table.sort(out.soon, byMin)
	table.sort(out.easy, function(a, b)
		if (a.max or 0) ~= (b.max or 0) then return (a.max or 0) > (b.max or 0) end
		return (a.name or "") < (b.name or "")
	end)
	for i = #out.soon, 5, -1 do out.soon[i] = nil end
	for i = #out.easy, 4, -1 do out.easy[i] = nil end
	return out
end

-- Nom court d'une activité : « Monastère écarlate - Cimetière » » « Monastère écarlate · Cimetière ».
function M:Short(name)
	if type(name) ~= "string" then return "?" end
	return (name:gsub("%s+%-%s+", " · "):gsub("%s*:%s+", " · "))
end

---------------------------------------------------------------------------
-- Buffs : ce que ma classe apporte à mon niveau, si personne de ma classe n'est déjà dans le groupe.
-- Niveaux d'apprentissage des sorts de groupe les plus courants (le jeu ne dit rien des talents des membres).
---------------------------------------------------------------------------
M.BUFFS = {
	WARRIOR = { { "SHOUT", 1 } },
	PRIEST = { { "FORT", 1 }, { "SHADOW", 30 } },
	MAGE = { { "INT", 1 } },
	DRUID = { { "MOTW", 1 }, { "THORNS", 6 } },
	PALADIN = { { "AURA", 1 }, { "MIGHT", 4 }, { "WISDOM", 14 } },
	SHAMAN = { { "EARTH", 10 }, { "WINDFURY", 32 } },
	WARLOCK = { { "PACT", 4 } },
	HUNTER = { { "WILD", 46 } },
}

-- Buffs que j'ajouterais au groupe : liste de clés (L.LFG_B_<clé>).
function M:BuffsBrought(myClass, myLevel, members)
	for _, m in ipairs(members or {}) do
		if m.class == myClass then return {} end
	end
	local out = {}
	for _, b in ipairs(self.BUFFS[myClass or ""] or {}) do
		if (myLevel or 0) >= b[2] then out[#out + 1] = b[1] end
	end
	return out
end

---------------------------------------------------------------------------
-- Message préparé, en anglais (la plupart des joueurs de Forever) : {class} {level} {role} {dungeon}
---------------------------------------------------------------------------
M.TEMPLATE = "Hi! {class} {level}, {role}, available for {dungeon}."
M.CLASS_EN = {
	WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
	SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid",
}
M.ROLE_EN = { tank = "tank", heal = "healer", dps = "dps" }

-- Message en français, quand seul le français est coché dans « Langues » (demande du joueur, 0.7.58).
M.TEMPLATE_FR = "Salut ! {class} {level}, {role}, dispo pour {dungeon}."
M.CLASS_FR = {
	WARRIOR = "Guerrier", PALADIN = "Paladin", HUNTER = "Chasseur", ROGUE = "Voleur", PRIEST = "Prêtre",
	SHAMAN = "Chaman", MAGE = "Mage", WARLOCK = "Démoniste", DRUID = "Druide",
}
M.ROLE_FR = { tank = "tank", heal = "soigneur", dps = "DPS" }

-- Seul le français est cherché : langs = { [code] = true } avec frFR pour seule langue cochée.
function M:FrenchOnly(langs)
	if type(langs) ~= "table" then return false end
	local any = false
	for code, on in pairs(langs) do
		if on then
			if code ~= "frFR" then return false end
			any = true
		end
	end
	return any
end

-- Langues cherchées : la langue du jeu (own) est toujours comprise, le jeu la renvoie quoi qu'on coche. Vide :
-- toutes les langues.
function M:WithOwnLanguage(langs, own)
	local out = {}
	for code, on in pairs(langs or {}) do
		if on then out[code] = true end
	end
	if own and next(out) then out[own] = true end
	return out
end

-- Peut-on inviter ? false + raison (« leader » : pas chef ni assistant, « full » : groupe de 5 plein).
function M:CanInvite(inGroup, inRaid, leader, assist, count)
	if not inGroup then return true end
	if not (leader or (inRaid and assist)) then return false, "leader" end
	if not inRaid and (count or 0) >= 5 then return false, "full" end
	return true
end

-- Noms anglais des donjons et raids (écrits pour Hydre) : motif cherché dans le nom français (en minuscules),
-- les ailes avant le donjon entier.
M.EN = {
	-- donjons propres à Forever (noms propres, avant « prison ») ; les Excavations passent par EN_PREFIX
	{ "alcaz", "Alcaz Prison" },
	{ "lordaeron", "Ruins of Lordaeron" },
	{ "dalaran", "City of Dalaran" },
	{ "krol'dok", "Krol'dok Stronghold" },
	{ "karazhan", "Karazhan Crypts" },
	{ "enclave", "Scarlet Enclave" },
	{ "cimeti", "Scarlet Monastery Graveyard" },
	{ "biblioth", "Scarlet Monastery Library" },
	{ "armurerie", "Scarlet Monastery Armory" },
	{ "cath..?drale", "Scarlet Monastery Cathedral" },
	{ "monast..?re", "Scarlet Monastery" },
	{ "ragefeu", "Ragefire Chasm" },
	{ "mortemines", "The Deadmines" },
	{ "lamentations", "Wailing Caverns" },
	{ "ombrecroc", "Shadowfang Keep" },
	{ "brassenoire", "Blackfathom Deeps" },
	{ "prison", "The Stockade" },
	{ "gnomeregan", "Gnomeregan" },
	{ "kraal", "Razorfen Kraul" },
	{ "souilles", "Razorfen Downs" },
	{ "uldaman", "Uldaman" },
	{ "zul'farrak", "Zul'Farrak" },
	{ "maraudon", "Maraudon" },
	{ "atal'hakkar", "Sunken Temple" },
	{ "temple englouti", "Sunken Temple" },
	{ "profondeurs de rochenoire", "Blackrock Depths" },
	{ "pic rochenoire sup", "Upper Blackrock Spire" },
	{ "pic rochenoire", "Lower Blackrock Spire" },
	{ "hache%-tripes", "Dire Maul" },
	{ "scholomance", "Scholomance" },
	{ "stratholme", "Stratholme" },
	{ "c.-ur du magma", "Molten Core" },
	{ "onyxia", "Onyxia's Lair" },
	{ "aile noire", "Blackwing Lair" },
	{ "zul'gurub", "Zul'Gurub" },
	{ "ruines d'ahn'qiraj", "Ruins of Ahn'Qiraj" },
	{ "ahn'qiraj", "Temple of Ahn'Qiraj" },
	{ "naxxramas", "Naxxramas" },
}

-- Noms anglais des zones et champs de bataille (écrits pour Hydre, 0.7.51) : motif cherché dans le nom français.
M.EN_ZONES = {
	{ "vall..?e d'alterac", "Alterac Valley" }, { "chanteguerre", "Warsong Gulch" }, { "bassin arathi", "Arathi Basin" },
	{ "paluns", "Wetlands" }, { "elwynn", "Elwynn Forest" }, { "marche de l'ouest", "Westfall" },
	{ "p..?nombre", "Duskwood" }, { "carmines", "Redridge Mountains" }, { "loch modan", "Loch Modan" },
	{ "dun morogh", "Dun Morogh" }, { "tirisfal", "Tirisfal Glades" }, { "pins%-argent", "Silverpine Forest" },
	{ "hautebrande", "Hillsbrad Foothills" }, { "alterac", "Alterac Mountains" }, { "arathi", "Arathi Highlands" },
	{ "hinterlands", "The Hinterlands" }, { "maleterres de l'ouest", "Western Plaguelands" },
	{ "maleterres de l'est", "Eastern Plaguelands" }, { "strangleronce", "Stranglethorn Vale" },
	{ "chagrins", "Swamp of Sorrows" }, { "foudroy", "Blasted Lands" }, { "deuillevent", "Deadwind Pass" },
	{ "steppes ardentes", "Burning Steppes" }, { "vents br..?lants", "Searing Gorge" }, { "terres ingrates", "Badlands" },
	{ "durotar", "Durotar" }, { "mulgore", "Mulgore" }, { "tarides", "The Barrens" }, { "teldrassil", "Teldrassil" },
	{ "sombrivage", "Darkshore" }, { "orneval", "Ashenvale" }, { "serres%-rocheuses", "Stonetalon Mountains" },
	{ "d..?solace", "Desolace" }, { "mille pointes", "Thousand Needles" }, { "..?prefange", "Dustwallow Marsh" },
	{ "f..?ralas", "Feralas" }, { "tanaris", "Tanaris" }, { "un'goro", "Un'Goro Crater" }, { "gangrebois", "Felwood" },
	{ "berceau%-de%-l'hiver", "Winterspring" }, { "silithus", "Silithus" }, { "azshara", "Azshara" },
	{ "reflet%-de%-lune", "Moonglade" },
}
-- Début d'une activité « Préfixe : zone » (les autres préfixes sont gardés tels quels).
M.EN_PREFIX = { ["qu..?tes?"] = "Questing", ["excavations?"] = "Excavation Site" }

local function findIn(list, low)
	for _, e in ipairs(list) do
		if low:find(e[1]) then return e[2] end
	end
	return nil
end

-- Nom anglais d'une activité (nom français du jeu) : donjon ou raid, sinon zone (« Excavations : les Paluns » »
-- « Excavations: Wetlands ») ; inconnu : le nom tel quel (déjà anglais sur un jeu anglais).
function M:English(name)
	if type(name) ~= "string" or name == "" then return "a group" end
	local low = name:lower()
	local dungeon = findIn(self.EN, low)
	if dungeon then return dungeon end
	local pre, rest = name:match("^(.-)%s*:%s*(.+)$")
	if pre and pre ~= "" then
		local zone = findIn(self.EN_ZONES, rest:lower())
		if zone then
			for pat, en in pairs(self.EN_PREFIX) do
				if pre:lower():find("^" .. pat .. "$") then pre = en end
			end
			return pre .. ": " .. zone
		end
	end
	return findIn(self.EN_ZONES, low) or name
end

-- fr : message en français (modèle et valeurs ; le nom du donjon est celui du jeu, déjà en français).
function M:Message(template, class, level, role, dungeon, fr)
	local t = (type(template) == "string" and template ~= "") and template or (fr and self.TEMPLATE_FR or self.TEMPLATE)
	local values = fr and {
		class = self.CLASS_FR[class or ""] or "Joueur",
		level = tostring(level or ""),
		role = self.ROLE_FR[role or ""] or "DPS",
		dungeon = (type(dungeon) == "string" and dungeon ~= "") and dungeon or "un groupe",
	} or {
		class = self.CLASS_EN[class or ""] or "Player",
		level = tostring(level or ""),
		role = self.ROLE_EN[role or ""] or "dps",
		dungeon = self:English(dungeon),
	}
	return (t:gsub("{(%a+)}", function(k) return values[k] end))
end

-- Un message de discussion fait au plus 255 octets (une lettre accentuée en compte 2) ; au-delà, le jeu n'envoie
-- rien. Coupé avant, sur un espace si possible, jamais au milieu d'une lettre.
M.CHAT_MAX = 255
function M:Fit(msg, max)
	max = max or self.CHAT_MAX
	if type(msg) ~= "string" or #msg <= max then return msg end
	local cut = max
	while cut > 0 and msg:byte(cut + 1) and msg:byte(cut + 1) >= 0x80 and msg:byte(cut + 1) < 0xC0 do cut = cut - 1 end
	local out = msg:sub(1, cut)
	local space = out:match("^.*()%s")
	if space and space > max / 2 then out = out:sub(1, space - 1) end
	return (out:gsub("%s+$", ""))
end

---------------------------------------------------------------------------
-- Noms : « Prénom Nom-Royaume » » comparés sans le royaume, sans découper sur les espaces.
---------------------------------------------------------------------------
function M:SameName(a, b)
	if type(a) ~= "string" or type(b) ~= "string" then return false end
	return a:gsub("%-[^%-]*$", ""):lower() == b:gsub("%-[^%-]*$", ""):lower()
end

---------------------------------------------------------------------------
-- Mes demandes : { [nom du chef] = { t, activity, class, state = "sent" / "replied", reply } }
---------------------------------------------------------------------------
function M:Prune(requests, now)
	for name, r in pairs(requests or {}) do
		if now - (r.t or 0) > self.REQUEST_LIFE then requests[name] = nil end
	end
end

-- Chuchotement reçu : true si c'est la réponse d'un chef à qui on a demandé.
function M:Reply(requests, sender, text, now)
	for name, r in pairs(requests or {}) do
		if self:SameName(name, sender) then
			r.state, r.reply, r.replyT = "replied", text, now
			return true
		end
	end
	return false
end

function M:SortedRequests(requests)
	local out = {}
	for name, r in pairs(requests or {}) do out[#out + 1] = { name = name, r = r } end
	table.sort(out, function(a, b)
		if (a.r.t or 0) ~= (b.r.t or 0) then return (a.r.t or 0) > (b.r.t or 0) end
		return a.name < b.name
	end)
	return out
end

---------------------------------------------------------------------------
-- Messages reçus pendant que mon annonce est en ligne (0.7.75, docs/maquette-lfg-messages.png) : sur Forever on ne
-- postule pas à un groupe, on chuchote au chef.
---------------------------------------------------------------------------
-- Mots d'un message qui disent le rôle (anglais et français, en minuscules ; mots entiers).
M.ROLE_WORDS = {
	tank = { "tank", "tanks", "tanker", "tanking", "mt" },
	heal = { "heal", "heals", "healer", "healz", "soin", "soins", "soigneur", "soigneuse", "hps" },
	dps = { "dps", "dd", "damage", "dmg", "degat", "degats", "dégât", "dégâts", "dégat", "dégats" },
}

-- Rôle deviné des mots du message (le premier dans l'ordre tank, soins, dégâts), nil si aucun.
function M:GuessRole(text)
	if type(text) ~= "string" then return nil end
	-- ponctuation » espaces ; les lettres accentuées (octets >= 0x80) restent
	local t = " " .. (text:lower():gsub("[%c%p]", " ")) .. " "
	for _, role in ipairs(self.ROLES) do
		for _, w in ipairs(self.ROLE_WORDS[role]) do
			if t:find(" " .. w .. " ", 1, true) then return role end
		end
	end
	return nil
end

-- Un chuchotement reçu : une ligne par joueur (le dernier message remplace l'ancien et redevient « nouveau »).
-- list : { { name, text, t, new, state } } ; state : nil ou "invited". Rend la ligne.
function M:InboxAdd(list, sender, text, now)
	for _, e in ipairs(list) do
		if self:SameName(e.name, sender) then
			e.text, e.t, e.new = text, now, true
			return e
		end
	end
	local e = { name = sender, text = text, t = now, new = true }
	list[#list + 1] = e
	return e
end

-- Les plus récents d'abord.
function M:InboxSorted(list)
	local out = {}
	for _, e in ipairs(list or {}) do out[#out + 1] = e end
	table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
	return out
end

-- Le rôle deviné vu depuis mon groupe : "need" (il manque), "have" (déjà pris), nil (rôle inconnu).
function M:InboxFit(role, party)
	if not (role and party and party.have and party.have[role]) then return nil end
	return party.have[role] < self.NEED[role] and "need" or "have"
end

---------------------------------------------------------------------------
-- Joueurs croisés : { [nom] = { class, level, t, where, stars } } ; les plus anciens oubliés au-delà de MET_MAX
-- (sauf ceux notés). Rend true si le joueur est nouveau dans le groupe et noté une étoile (à prévenir).
---------------------------------------------------------------------------
function M:Meet(met, name, class, level, where, now, fresh)
	local e = met[name]
	local warn = fresh and e ~= nil and e.stars == 1
	e = e or {}
	e.class, e.level, e.t = class or e.class, level or e.level, now
	if where and where ~= "" then e.where = where end
	met[name] = e
	return warn
end

function M:Trim(met)
	local list = self:SortedMet(met)
	local kept = 0
	for _, x in ipairs(list) do
		kept = kept + 1
		if kept > self.MET_MAX and not x.e.stars then met[x.name] = nil end
	end
end

function M:SortedMet(met)
	local out = {}
	for name, e in pairs(met or {}) do out[#out + 1] = { name = name, e = e } end
	table.sort(out, function(a, b)
		if (a.e.t or 0) ~= (b.e.t or 0) then return (a.e.t or 0) > (b.e.t or 0) end
		return a.name < b.name
	end)
	return out
end
