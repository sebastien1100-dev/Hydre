-- Hydre : données du compte. Une fiche par perso dans HydreDB.chars["Nom complet-Royaume"], lue par tous les modules.
-- Relevé à la connexion et à chaque changement (or, XP, zone...), jamais à la déconnexion (fausses valeurs) : un plantage du jeu ne fait
-- rien perdre. Toujours actif (c'est le noyau), ne crée aucun cadre visible.
--
-- Fiche d'un perso (1.1) :
--   name (prénom, UnitName), fullName (« Prénom Nom » si le jeu le donne), realm (vide sur Forever), class (WARRIOR...), race, sex (2 homme, 3 femme), faction, guid (si lisible)
--   level, maxLevel, xp, xpMax, rested (XP reposée), resting (dans une auberge / capitale)
--   money (cuivre), moneyLog = { ["AAAA-MM-JJ"] = cuivre en fin de journée }  (60 jours)
--   zone, subzone, lastLogin, lastSeen (time())
--   played, playedLevel (secondes), playedAt
--   sessions = { { s = début, e = fin }, ... }  (35 jours)
--   repair = { cost = cuivre, worst = %, worstName, avg = %, n, at = time() }  (objets portés, 0.7.144)
--   talentPoints = points de talent pas encore placés (0.7.177, rappels du bandeau)
-- Messages : HYDRE_DATA_CHANGED (clé du perso, partie changée : "basics", "money", "xp", "zone", "played", "repair",
-- "talents")
local Hydre = _G.Hydre
local L = Hydre.L

local time, date = _G.time, _G.date
local UnitName, UnitClass, UnitRace, UnitSex = _G.UnitName, _G.UnitClass, _G.UnitRace, _G.UnitSex
local UnitLevel, UnitXP, UnitXPMax = _G.UnitLevel, _G.UnitXP, _G.UnitXPMax
local UnitFactionGroup, UnitGUID = _G.UnitFactionGroup, _G.UnitGUID
local GetRealmName, GetMoney, GetXPExhaustion = _G.GetRealmName, _G.GetMoney, _G.GetXPExhaustion
local IsResting, GetRealZoneText, GetSubZoneText = _G.IsResting, _G.GetRealZoneText, _G.GetSubZoneText

local Data = {}
Hydre.Data = Data

local MONEY_DAYS = 60
local SESSION_DAYS = 35

-- Valeur « secrète » (WoW Forever) : jamais stockée.
local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function changed(part)
	Hydre:Fire("HYDRE_DATA_CHANGED", Data.key, part)
end

---------------------------------------------------------------------------
-- Accès
---------------------------------------------------------------------------
-- Clé du perso connecté (nom entier, jamais découpé sur les espaces).
function Data:Key()
	return self.key
end

function Data:Current()
	return self.key and Hydre.db.chars[self.key]
end

function Data:Get(key)
	return Hydre.db.chars[key]
end

-- Liste des fiches (ordre libre : chaque écran trie à sa façon).
function Data:Chars()
	local list = {}
	for _, c in pairs(Hydre.db.chars) do list[#list + 1] = c end
	return list
end

function Data:AccountMoney()
	local total = 0
	for _, c in pairs(Hydre.db.chars) do total = total + (c.money or 0) end
	return total
end

-- Oublie un perso (supprimé, renommé...). Jamais le perso connecté.
function Data:Forget(key)
	if key and key ~= self.key and Hydre.db.chars[key] then
		Hydre.db.chars[key] = nil
		Hydre:Fire("HYDRE_DATA_CHANGED", key, "forget")
		return true
	end
	return false
end

---------------------------------------------------------------------------
-- Relevés
---------------------------------------------------------------------------
local function today()
	return date("%Y-%m-%d")
end

local function pruneMoneyLog(log)
	local keys = {}
	for k in pairs(log) do keys[#keys + 1] = k end
	if #keys <= MONEY_DAYS then return end
	table.sort(keys)
	for i = 1, #keys - MONEY_DAYS do log[keys[i]] = nil end
end

local function pruneSessions(list)
	local limit = time() - SESSION_DAYS * 86400
	for i = #list, 1, -1 do
		if (list[i].e or list[i].s or 0) < limit then table.remove(list, i) end
	end
end

function Data:ScanBasics()
	local c = self:Current()
	if not c then return end
	local _, class = UnitClass("player")
	local _, race = UnitRace("player")
	c.class = safe(class) or c.class
	c.race = safe(race) or c.race
	c.sex = safe(UnitSex("player")) or c.sex
	c.faction = safe((UnitFactionGroup("player"))) or c.faction
	c.guid = safe(UnitGUID("player")) or c.guid
	c.maxLevel = (_G.GetMaxPlayerLevel and _G.GetMaxPlayerLevel()) or _G.MAX_PLAYER_LEVEL or c.maxLevel
	self:ScanXP()
	changed("basics")
end

function Data:ScanXP(level)
	local c = self:Current()
	if not c then return end
	c.level = level or safe(UnitLevel("player")) or c.level
	c.xp = safe(UnitXP("player")) or c.xp
	c.xpMax = safe(UnitXPMax("player")) or c.xpMax
	c.rested = safe(GetXPExhaustion()) or 0
	c.resting = IsResting() and true or false
	c.lastSeen = time()
	changed("xp")
end

function Data:ScanMoney()
	local c = self:Current()
	if not c then return end
	c.money = GetMoney()
	c.moneyLog = c.moneyLog or {}
	c.moneyLog[today()] = c.money
	pruneMoneyLog(c.moneyLog)
	c.lastSeen = time()
	changed("money")
end

function Data:ScanZone()
	local c = self:Current()
	if not c then return end
	c.zone = safe(GetRealZoneText()) or c.zone
	local sub = safe(GetSubZoneText())
	c.subzone = (sub and sub ~= "") and sub or nil
	c.lastSeen = time()
	changed("zone")
end

-- Réparations (0.7.144, relevé /hydre reparation) : durabilité de chaque objet porté (GetInventoryItemDurability) et
-- coût de sa réparation (champ repairCost de C_TooltipInfo.GetInventoryItem, en cuivre, lisible partout ; celui du jeu,
-- sans remise de réputation). items = { { cur =, max =, cost =, name = }, ... } »
-- { cost = cuivre, worst = % de l'objet le plus abîmé, worstName =, avg = % moyen, n = objets à durabilité }.
function Data:RepairSummary(items)
	local cost, sum, n, worst, worstName = 0, 0, 0, 100, nil
	for _, it in ipairs(items) do
		if type(it.cur) == "number" and type(it.max) == "number" and it.max > 0 then
			local pct = math.floor(it.cur / it.max * 100)
			sum, n = sum + it.cur / it.max, n + 1
			if pct < worst then worst, worstName = pct, it.name end
		end
		if type(it.cost) == "number" and it.cost > 0 then cost = cost + it.cost end
	end
	return { cost = cost, worst = worst, worstName = worstName, avg = n > 0 and math.floor(sum / n * 100 + 0.5) or 100,
		n = n }
end

function Data:ScanRepair()
	local c = self:Current()
	local durability = _G.GetInventoryItemDurability
	if not (c and durability) then return end
	local TI = _G.C_TooltipInfo
	local items = {}
	for slot = 1, 19 do
		local ok, rawCur, rawMax = pcall(durability, slot)
		local cur, max = ok and safe(rawCur), ok and safe(rawMax)
		if type(cur) == "number" and type(max) == "number" then
			local it = { cur = cur, max = max }
			if cur < max and TI and TI.GetInventoryItem then
				local okT, data = pcall(TI.GetInventoryItem, "player", slot)
				if okT and type(data) == "table" then it.cost = safe(data.repairCost) end
			end
			local link = safe(_G.GetInventoryItemLink("player", slot))
			it.name = type(link) == "string" and link:match("%[(.-)%]") or nil
			items[#items + 1] = it
		end
	end
	local r = self:RepairSummary(items)
	r.at = time()
	c.repair = r
	changed("repair")
end

-- Regroupé : plusieurs objets abîmés d'un coup (mort, combat) ne relisent qu'une fois.
local repairQueued = false
function Data:QueueRepair()
	if repairQueued then return end
	repairQueued = true
	Hydre:After(1, function()
		repairQueued = false
		Data:ScanRepair()
	end)
end

-- Points de talent pas encore placés : talents en « traits » (monnaie de l'arbre actif), sinon UnitCharacterPoints.
local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

function Data:ReadTalentPoints()
	local CT, TR = _G.C_ClassTalents, _G.C_Traits
	local ok, cfg = call(CT and CT.GetActiveConfigID)
	cfg = ok and safe(cfg)
	if type(cfg) == "number" and TR then
		local okI, info = call(TR.GetConfigInfo, cfg)
		local n = 0
		for _, tree in ipairs(okI and type(info) == "table" and info.treeIDs or {}) do
			local okC, cur = call(TR.GetTreeCurrencyInfo, cfg, tree, false)
			for _, c in ipairs(okC and type(cur) == "table" and cur or {}) do
				local q = safe(c.quantity)
				n = n + (type(q) == "number" and q or 0)
			end
		end
		return n
	end
	local okP, pts = call(_G.UnitCharacterPoints, "player")
	pts = okP and safe(pts)
	return type(pts) == "number" and pts or nil
end

-- Regroupé, et un peu après l'évènement : l'arbre n'est pas toujours prêt à la connexion ni au passage de niveau.
local talentsQueued = false
function Data:QueueTalents()
	if talentsQueued then return end
	talentsQueued = true
	Hydre:After(2, function()
		talentsQueued = false
		local c = Data:Current()
		local n = c and Data:ReadTalentPoints()
		if n and n ~= c.talentPoints then
			c.talentPoints = n
			changed("talents")
		end
	end)
end

function Data:ScanAll()
	self:ScanBasics()
	self:ScanMoney()
	self:ScanZone()
	self:QueueRepair()
	self:QueueTalents()
end

---------------------------------------------------------------------------
-- Séances de jeu (temps de jeu de la semaine). La séance en cours est prolongée chaque minute.
---------------------------------------------------------------------------
function Data:StartSession()
	local c = self:Current()
	c.sessions = c.sessions or {}
	pruneSessions(c.sessions)
	local now = time()
	self.session = { s = now, e = now }
	c.sessions[#c.sessions + 1] = self.session
	c.lastLogin = now
	Hydre:Ticker(60, function() Data:TouchSession() end)
end

-- /reload : PLAYER_LOGIN revient et une nouvelle séance a été ouverte ; c'est pourtant la même séance de jeu.
-- On reprend celle d'avant (son début, et l'heure de connexion) au lieu de repartir de zéro.
function Data:ResumeSession()
	local c = self:Current()
	local list = c and c.sessions
	if not (list and self.session and #list >= 2 and list[#list] == self.session) then return end
	local prev = list[#list - 1]
	if not prev.s or self.session.s - (prev.e or 0) > 300 then return end -- sécurité : séance d'avant trop ancienne
	self.session.s = prev.s
	table.remove(list, #list - 1)
	c.lastLogin = prev.s
end

Hydre:On("PLAYER_ENTERING_WORLD", "Hydre.Data", function(_, isReloadingUi)
	if isReloadingUi then Data:ResumeSession() end
end)

function Data:TouchSession()
	if self.session then self.session.e = time() end
	local c = self:Current()
	if c then c.lastSeen = time() end
end

---------------------------------------------------------------------------
-- Temps de jeu total : lu quand le joueur tape /played (Hydre ne le demande pas tout seul).
-- Couper l'écoute des fenêtres de chat pour cacher la réponse rendait /played muet sur Forever (0.1.4) :
-- ne plus toucher aux fenêtres de chat.
---------------------------------------------------------------------------
Hydre:On("TIME_PLAYED_MSG", "Hydre.Data", function(total, level)
	local c = Data:Current()
	if c then
		c.played = safe(total) or c.played
		c.playedLevel = safe(level) or c.playedLevel
		c.playedAt = time()
		changed("played")
	end
end)

---------------------------------------------------------------------------
-- Nom complet (« Prénom Nom » sur Forever) : UnitName peut ne rendre que le prénom. On essaie chaque source du jeu
-- et on garde la première qui contient un espace. La clé de la fiche reste celle de UnitName (stable).
---------------------------------------------------------------------------
local function frameText(fs)
	if not (fs and fs.GetText) then return nil end
	if fs.IsForbidden and fs:IsForbidden() then return nil end
	local ok, text = pcall(fs.GetText, fs)
	return ok and safe(text) or nil
end

-- Liste { { source, valeur } } : sert aussi au diagnostic /hydre nom.
function Data:NameSources()
	local list = {}
	local function add(label, v)
		list[#list + 1] = { label, safe(v) }
	end
	add("UnitName", (UnitName("player")))
	if _G.GetUnitName then add("GetUnitName", (_G.GetUnitName("player", true))) end
	if _G.UnitFullName then add("UnitFullName", (_G.UnitFullName("player"))) end
	if _G.UnitNameUnmodified then add("UnitNameUnmodified", (_G.UnitNameUnmodified("player"))) end
	local pf = _G.PlayerFrame
	add("PlayerName", frameText(_G.PlayerName or (pf and pf.name)))
	return list
end

function Data:DetectFullName()
	for _, s in ipairs(self:NameSources()) do
		local v = s[2]
		if type(v) == "string" and v:find("%S %S") then return v end
	end
end

---------------------------------------------------------------------------
-- Mode « captures » (/hydre demo, le temps de la séance) : chaque écran montre des persos inventés, même classe, à la
-- place de ceux du compte, pour les captures du site. Seul l'affichage change : fiches, courrier et envois gardent
-- les vrais noms.
---------------------------------------------------------------------------
local DEMO_NAMES = {
	WARRIOR = { { "Gaspard Rocroi", "Gaspard" }, { "Brune Taillefer", "Brune" }, { "Anselme Durfer", "Anselme" } },
	PALADIN = { { "Aube Lumière", "Aube" }, { "Théodore Clairval", "Théodore" }, { "Isaure Blanchet", "Isaure" } },
	HUNTER = { { "Sauge Vivace", "Sauge" }, { "Léon Tracebois", "Léon" }, { "Mila Ventfauve", "Mila" } },
	ROGUE = { { "Félix Ombrelame", "Félix" }, { "Nina Furtive", "Nina" }, { "Corentin Sansbruit", "Corentin" } },
	PRIEST = { { "Clémence Douce", "Clémence" }, { "Octave Pieux", "Octave" }, { "Lise Aurore", "Lise" } },
	SHAMAN = { { "Nuée Lointaine", "Nuée" }, { "Tobias Grondeterre", "Tobias" }, { "Elouan Pluie", "Elouan" } },
	MAGE = { { "Basile Givre", "Basile" }, { "Romane Arcane", "Romane" }, { "Hugo Flammèche", "Hugo" } },
	WARLOCK = { { "Morgane Cendrée", "Morgane" }, { "Silas Noirval", "Silas" }, { "Vesna Soufre", "Vesna" } },
	DRUID = { { "Ronce Sauvage", "Ronce" }, { "Ilda Pierrefeu", "Ilda" }, { "Hector Brasier", "Hector" } },
}
Data.DEMO_NAMES = DEMO_NAMES -- aussi pour les exemples du mode test (mode édition, 0.7.141)

-- Fiche » { nom, prénom } inventés, dans l'ordre des clés (toujours les mêmes noms d'une fois à l'autre).
local function demoTable()
	local keys = {}
	for key in pairs(Hydre.db.chars) do keys[#keys + 1] = key end
	table.sort(keys)
	local map, used, n = {}, {}, 0
	for _, key in ipairs(keys) do
		local c = Hydre.db.chars[key]
		local pool = DEMO_NAMES[c.class or ""] or {}
		used[c.class or ""] = (used[c.class or ""] or 0) + 1
		local pick = pool[used[c.class or ""]]
		if not pick then
			n = n + 1
			pick = { L.DEMO_CHAR:format(n), L.DEMO_CHAR:format(n) }
		end
		map[c] = pick
	end
	return map
end

function Data:Demo()
	return self.demo == true
end

function Data:SetDemo(on)
	self.demo = on and true or false
	self.demoMap = nil
	Hydre:Fire("HYDRE_DATA_CHANGED", self.key, "basics")
end

local function demoPick(c)
	local map = Data.demoMap
	if not (map and map[c]) then
		map = demoTable()
		Data.demoMap = map
	end
	return map[c]
end

-- Nom à afficher : nom complet si connu, sinon celui du jeu (inventé en mode « captures »).
function Data:DisplayName(c)
	if self.demo and c then
		local pick = demoPick(c)
		if pick then return pick[1] end
	end
	return c and (c.fullName or c.name) or "?"
end

-- Prénom à afficher (« Aube dans 2 j 3 h »), inventé en mode « captures ».
function Data:ShortName(c)
	if self.demo and c then
		local pick = demoPick(c)
		if pick then return pick[2] end
	end
	return c and c.name or self:DisplayName(c)
end

-- Nom de classe dans la langue du jeu, au féminin pour un perso féminin (« Voleuse »).
function Data:ClassName(c)
	local names = (c and c.sex == 3 and _G.LOCALIZED_CLASS_NAMES_FEMALE) or _G.LOCALIZED_CLASS_NAMES_MALE
	return names and c and names[c.class or ""] or (c and c.class) or "?"
end

-- /hydre nom : ce que le jeu renvoie pour le perso connecté (pour trouver le nom complet et le royaume).
function Data:PrintNames()
	Hydre:Print(L.NAME_TITLE)
	for _, s in ipairs(self:NameSources()) do
		Hydre:Print("  %s : « %s »", s[1], tostring(s[2]))
	end
	Hydre:Print("  GetRealmName : « %s »", tostring(safe(GetRealmName())))
	if _G.GetNormalizedRealmName then
		Hydre:Print("  GetNormalizedRealmName : « %s »", tostring(safe(_G.GetNormalizedRealmName())))
	end
end

---------------------------------------------------------------------------
-- Connexion, déconnexion, changements
---------------------------------------------------------------------------
-- Appelé par Core/Init.lua à PLAYER_LOGIN, avant HYDRE_READY : la fiche existe quand les modules démarrent.
function Data:Init()
	local name = safe(UnitName("player"))
	local realm = safe(GetRealmName())
	if not (name and realm) then return end -- ne devrait pas arriver : rien n'est relevé plutôt qu'une fausse fiche
	-- Sur Forever, UnitName ne rend que le prénom et le royaume est vide : deux persos de même prénom auraient la même
	-- clé. La clé prend donc le nom complet quand le jeu le donne (GetUnitName, cadre du perso).
	local fullName = Data:DetectFullName()
	Data.key = (fullName or name) .. "-" .. realm
	local chars = Hydre.db.chars
	-- fiche rangée sous le prénom seul (0.1.4 à 0.1.6) : reprise sous la nouvelle clé si c'est bien ce perso
	local oldKey = name .. "-" .. realm
	local old = oldKey ~= Data.key and chars[oldKey]
	if old and not chars[Data.key] then
		local guid = safe(UnitGUID("player"))
		if not (old.guid and guid) or old.guid == guid then
			chars[Data.key] = old
			chars[oldKey] = nil
		end
	end
	if not chars[Data.key] then chars[Data.key] = {} end
	local c = chars[Data.key]
	c.name, c.realm = name, realm
	c.fullName = fullName or c.fullName
	Data:ScanAll()
	Data:StartSession()
end

-- À la déconnexion, Forever rend de fausses valeurs (or, XP, repos à 0, niveau - 1) : rien n'est relu, seule la
-- séance est fermée. Chaque changement a déjà été relevé pendant le jeu.
Hydre:On("PLAYER_LOGOUT", "Hydre.Data", function()
	if not Data.key then return end
	Data:TouchSession()
end)

Hydre:On("PLAYER_MONEY", "Hydre.Data", function() Data:ScanMoney() end)
Hydre:On("PLAYER_XP_UPDATE", "Hydre.Data", function() Data:ScanXP() end)
Hydre:On("UPDATE_EXHAUSTION", "Hydre.Data", function() Data:ScanXP() end)
Hydre:On("PLAYER_UPDATE_RESTING", "Hydre.Data", function() Data:ScanXP() end)
Hydre:On("PLAYER_LEVEL_UP", "Hydre.Data", function(level)
	-- UnitLevel peut encore rendre l'ancien niveau à cet instant : celui de l'évènement fait foi
	Data:ScanXP(tonumber(safe(level)))
	Data:QueueTalents()
end)
Hydre:On("ZONE_CHANGED_NEW_AREA", "Hydre.Data", function() Data:ScanZone() end)
Hydre:On("ZONE_CHANGED", "Hydre.Data", function() Data:ScanZone() end)
Hydre:On("UPDATE_INVENTORY_DURABILITY", "Hydre.Data", function() Data:QueueRepair() end)
Hydre:On("PLAYER_EQUIPMENT_CHANGED", "Hydre.Data", function() Data:QueueRepair() end)
Hydre:On("ZONE_CHANGED_INDOORS", "Hydre.Data", function() Data:ScanZone() end)
for _, event in ipairs({ "CHARACTER_POINTS_CHANGED", "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE" }) do
	Hydre:On(event, "Hydre.Data", function() Data:QueueTalents() end)
end

---------------------------------------------------------------------------
-- Mise en forme commune (chat, écrans)
---------------------------------------------------------------------------
-- 1234567 » « 123 po 45 pa 67 pc » (texte simple ; le montant en pièces illustrées arrive avec l'étape 2)
function Hydre:FormatMoneyText(copper)
	copper = copper or 0
	local g = math.floor(copper / 10000)
	local s = math.floor(copper / 100) % 100
	local c = copper % 100
	return L.MONEY_TEXT:format(g, s, c)
end

-- Montant avec les pièces d'Hydre dans le texte (texture Coin64 teintée or, argent, cuivre, à la hauteur du texte) :
-- « 97 (argent) 20 (cuivre) ». Pièces à zéro omises, comme Widgets:Coins. Pour tout texte : écrans, infobulles, chat.
function Hydre:FormatMoney(copper)
	local T = Hydre.Theme
	if not (T and T.Color and T.tex) then return Hydre:FormatMoneyText(copper) end -- thème pas encore chargé
	copper = math.floor((copper or 0) + 0.5)
	local negative = copper < 0
	copper = math.abs(copper)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local shown = { g > 0, s > 0 or (g > 0 and c > 0), c > 0 or (g == 0 and s == 0) }
	local values = { Hydre:FormatNumber(g), tostring(s), tostring(c) }
	local parts = {}
	for i, kind in ipairs({ "gold", "silver", "copper" }) do
		if shown[i] then
			local col = T:Color(kind)
			local coin = ("|T%s:0:0:0:0:64:64:0:64:0:64:%d:%d:%d|t"):format(T.tex.coin,
				math.floor(col.r * 255 + 0.5), math.floor(col.g * 255 + 0.5), math.floor(col.b * 255 + 0.5))
			parts[#parts + 1] = values[i] .. " " .. coin
		end
	end
	return (negative and "-" or "") .. table.concat(parts, "  ")
end

-- 1284 » « 1 284 » (espace entre les milliers)
function Hydre:FormatNumber(n)
	local s = tostring(math.floor(n or 0))
	local sign, digits = s:match("^(%-?)(%d+)$")
	if not digits then return s end
	digits = digits:reverse():gsub("(%d%d%d)", "%1 "):reverse():gsub("^ ", "")
	return sign .. digits
end

-- 400 » « 6 min » ; 24000 » « 6 h 40 » ; 300000 » « 3 j 11 h »
function Hydre:FormatDuration(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	local d = math.floor(seconds / 86400)
	local h = math.floor(seconds / 3600) % 24
	local m = math.floor(seconds / 60) % 60
	if d > 0 then return L.DURATION_DH:format(d, h) end
	if h > 0 then return L.DURATION_HM:format(h, m) end
	return L.DURATION_M:format(m)
end

---------------------------------------------------------------------------
-- /hydre donnees : résumé des fiches dans le chat (pour vérifier le relevé)
---------------------------------------------------------------------------
function Data:PrintSummary()
	local list = self:Chars()
	table.sort(list, function(a, b) return (a.level or 0) > (b.level or 0) end)
	Hydre:Print(L.DATA_TITLE, #list, Hydre:FormatMoney(self:AccountMoney()))
	local T = Hydre.Theme
	for _, c in ipairs(list) do
		local className = self:ClassName(c)
		local line = L.DATA_LINE:format(
			T:Wrap(self:DisplayName(c), c.class or "text"),
			(c.realm and c.realm ~= "") and (" (" .. c.realm .. ")") or "", className, c.level or 0,
			Hydre:FormatMoney(c.money), c.zone or "?",
			c.played and Hydre:FormatDuration(c.played) or "?",
			c.xpMax and c.xpMax > 0 and math.floor((c.xp or 0) / c.xpMax * 100) or 0,
			c.xpMax and c.xpMax > 0 and math.floor((c.rested or 0) / c.xpMax * 100) or 0)
		local slots = Hydre.Inventory and Hydre.Inventory:SlotsText(c)
		if slots then line = line .. " · " .. slots end
		local mail = Hydre.Mail and Hydre.Mail:SummaryText(c)
		if mail then line = line .. " · " .. mail end
		local profs = Hydre.Professions and Hydre.Professions:SummaryText(c)
		if profs then line = line .. " · " .. profs end
		if c == self:Current() then
			line = line .. " · " .. T:Wrap(L.DATA_NOW, "accent")
		elseif c.lastSeen then
			line = line .. " · " .. L.DATA_SEEN:format(Hydre:FormatDuration(time() - c.lastSeen))
		end
		Hydre:Print(line)
	end
end

---------------------------------------------------------------------------
-- Composants des métiers : un module (Savoir-faire) dit quels métiers se servent d'un objet ; un autre (Repaire)
-- le demande au noyau, sans dépendre de lui. Hydre:SetReagentSource(propriétaire, function(n° d'objet)
-- » { [nom du métier] = true } ou nil) ; nil pour l'enlever (module coupé).
---------------------------------------------------------------------------
local reagentSource
function Hydre:SetReagentSource(owner, fn)
	if fn then
		reagentSource = { owner = owner, fn = fn }
	elseif reagentSource and reagentSource.owner == owner then
		reagentSource = nil
	end
end

-- Métiers qui se servent d'un objet : { [nom du métier] = true }, ou nil (inconnu, ou aucun module ne sait).
function Hydre:ReagentProfessions(id)
	if not reagentSource then return nil end
	local ok, set = pcall(reagentSource.fn, id)
	return ok and set or nil
end

function Hydre:HasReagentSource()
	return reagentSource ~= nil
end

-- Objet désenchantable qui n'est ni arme ni armure (comme l'« Effigie en cire rudimentaire » de Forever) : son
-- infobulle parle du désenchantement. Lu par Savoir-faire (panneau désenchanter) et Repaire (envoi à l'enchanteur).
-- Réponse gardée pour la séance, seulement une fois l'infobulle chargée. Connus d'avance (reconnus avant que
-- l'infobulle soit chargée) : 247883 Effigie en cire rudimentaire (niv. 10).
local otherDE = { [247883] = true }
local notDE = {}

-- Infobulle d'un objet (par son n°) : "no" si elle dit « Ne peut pas être désenchanté », "yes" si elle parle du
-- désenchantement autrement, false sinon ; nil tant qu'elle n'est pas chargée.
local function deTip(id)
	local TI = _G.C_TooltipInfo
	local ok, data = pcall(TI and TI.GetItemByID, id)
	local lines = ok and type(data) == "table" and data.lines
	if type(lines) ~= "table" or #lines < 2 then
		if _G.C_Item and _G.C_Item.RequestLoadItemDataByID then pcall(_G.C_Item.RequestLoadItemDataByID, id) end
		return nil
	end
	local no = _G.ITEM_DISENCHANT_NOT_DISENCHANTABLE
	no = (type(no) == "string" and no ~= "" and no or L.DE_NOT_WORD):lower()
	local word, found = L.DE_TIP_WORD, false
	for _, l in ipairs(lines) do
		local txt = l.leftText
		local secret = _G.issecretvalue and _G.issecretvalue(txt)
		if not secret and type(txt) == "string" then
			local low = txt:lower()
			if low:find(no, 1, true) then return "no" end
			if low:find(word, 1, true) then found = true end
		end
	end
	return found and "yes" or false
end

function Hydre:OtherDisenchantable(id)
	if otherDE[id] ~= nil then return otherDE[id] end
	local r = deTip(id)
	if r == nil then return false end
	otherDE[id] = r == "yes"
	notDE[id] = r == "no"
	return otherDE[id]
end

-- Objet que le jeu dit « Ne peut pas être désenchanté » (comme la Baguette magique supérieure fabriquée, 0.7.68) :
-- jamais proposé au désenchantement. Réponse gardée pour la séance, une fois l'infobulle chargée.
function Hydre:NotDisenchantable(id)
	if notDE[id] ~= nil then return notDE[id] end
	local r = deTip(id)
	if r == nil then return false end
	notDE[id] = r == "no"
	if otherDE[id] == nil then otherDE[id] = r == "yes" end
	return notDE[id]
end

-- Classes qui peuvent se servir d'un objet (ligne « Classes : Mage » de son infobulle, comme les parchemins de
-- Compréhension de Forever) : { [CLASSE] = true }, ou false si l'objet n'est pas réservé. Lu par Repaire (envoi au
-- perso de cette classe). Réponse gardée pour la séance, seulement une fois l'infobulle chargée.
local itemClasses = {}
local classPattern
function Hydre:ItemClasses(id)
	if itemClasses[id] ~= nil then return itemClasses[id] end
	local allowed = _G.ITEM_CLASSES_ALLOWED
	if type(allowed) ~= "string" then return false end
	if not classPattern then
		classPattern = "^" .. allowed:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
	end
	local TI = _G.C_TooltipInfo
	local ok, data = pcall(TI and TI.GetItemByID, id)
	local lines = ok and type(data) == "table" and data.lines
	if type(lines) ~= "table" or #lines < 2 then
		if _G.C_Item and _G.C_Item.RequestLoadItemDataByID then pcall(_G.C_Item.RequestLoadItemDataByID, id) end
		return false
	end
	-- nom de classe affiché » CLASSE (noms masculins et féminins du jeu)
	local byName = {}
	for _, t in ipairs({ _G.LOCALIZED_CLASS_NAMES_MALE or {}, _G.LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
		for file, name in pairs(t) do byName[name] = file end
	end
	local found = false ---@type table|false
	for _, l in ipairs(lines) do
		local txt = l.leftText
		local secret = _G.issecretvalue and _G.issecretvalue(txt)
		local list = not secret and type(txt) == "string" and txt:match(classPattern)
		if list then
			for name in list:gmatch("[^,]+") do
				local file = byName[name:match("^%s*(.-)%s*$")]
				if file then
					found = found or {}
					found[file] = true
				end
			end
		end
	end
	itemClasses[id] = found
	return found
end

-- Où doit aller un objet, choisi par le joueur pour tout le compte (0.7.25, docs/maquette-inventaire-destination.png) :
-- HydreDB.itemDest[n° d'objet] = "bank" (au perso Banque), "hv" (au perso HV), "keep" (gardé sur soi) ; nil : règles de
-- Rangement. Écrit par l'Inventaire (clic droit) et les panneaux de Rangement, lu par Rangement.
-- Message : HYDRE_ITEMDEST_CHANGED (n° d'objet).
function Hydre:ItemDest(id)
	local t = self.db.itemDest
	return t and t[id] or nil
end

function Hydre:SetItemDest(id, dest)
	self.db.itemDest = self.db.itemDest or {}
	self.db.itemDest[id] = dest or nil
	self:Fire("HYDRE_ITEMDEST_CHANGED", id)
end

-- Raccourcis offerts par un module au micro-menu (module Interface) sans qu'ils dépendent l'un de l'autre (0.7.34) :
-- Hydre:SetShortcut(clé, { run = function() end, tip = function() » texte ou nil }) ; nil pour l'enlever (module
-- coupé). Hydre:Shortcut(clé) rend la déclaration ou nil.
local shortcuts = {}
function Hydre:SetShortcut(key, def)
	shortcuts[key] = def
	self:Fire("HYDRE_SHORTCUTS_CHANGED", key)
end

function Hydre:Shortcut(key) return shortcuts[key] end

-- Persos qui tiennent un rôle du compte (Rangement) : Hydre:SetRoleSource(propriétaire, function() » { bank = clé,
-- hv = clé }) ; nil pour l'enlever (module coupé). Hydre:Roles() rend nil si personne ne les donne : l'Inventaire
-- ne propose alors pas de choisir où va un objet.
local roleSource
function Hydre:SetRoleSource(owner, fn)
	if fn then
		roleSource = { owner = owner, fn = fn }
	elseif roleSource and roleSource.owner == owner then
		roleSource = nil
	end
end

function Hydre:Roles()
	if not roleSource then return nil end
	local ok, roles = pcall(roleSource.fn)
	return ok and roles or nil
end

-- Métier de récolte d'où vient un objet (herbe : Herboristerie, minerai : Minage, cuir : Dépeçage), d'après la table
-- de récolte de Savoir-faire. Lu par Repaire : sans perso pour s'en servir, l'objet va au récolteur (0.7.22).
-- Hydre:SetGatherSource(propriétaire, function(n° d'objet) » nom du métier ou nil) ; nil pour l'enlever.
local gatherSource
function Hydre:SetGatherSource(owner, fn)
	if fn then
		gatherSource = { owner = owner, fn = fn }
	elseif gatherSource and gatherSource.owner == owner then
		gatherSource = nil
	end
end

function Hydre:GatherProfession(id)
	if not gatherSource then return nil end
	local ok, prof = pcall(gatherSource.fn, id)
	return ok and prof or nil
end

-- Outil de métier (bâtonnet runique, marteau de forgeron, pioche, silex et amadou...) : métier qui s'en sert, d'après
-- la liste de Savoir-faire. Lu par Repaire : un outil reste chez qui pratique le métier (0.7.25).
-- Hydre:SetToolSource(propriétaire, function(n° d'objet) » nom du métier ou nil) ; nil pour l'enlever.
local toolSource
function Hydre:SetToolSource(owner, fn)
	if fn then
		toolSource = { owner = owner, fn = fn }
	elseif toolSource and toolSource.owner == owner then
		toolSource = nil
	end
end

function Hydre:ToolProfession(id)
	if not toolSource then return nil end
	local ok, prof = pcall(toolSource.fn, id)
	return ok and prof or nil
end

-- Besoin d'un perso : combien d'un composant son plan de montée demande encore pour un métier (Savoir-faire).
-- Hydre:SetReagentNeed(propriétaire, function(clé, métier, n° d'objet) » quantité ou nil) ; nil pour l'enlever.
local needSource
function Hydre:SetReagentNeed(owner, fn)
	if fn then
		needSource = { owner = owner, fn = fn }
	elseif needSource and needSource.owner == owner then
		needSource = nil
	end
end

function Hydre:ReagentNeed(key, prof, id)
	if not needSource then return nil end
	local ok, n = pcall(needSource.fn, key, prof, id)
	return ok and n or nil
end

-- Besoins d'or d'un perso (0.7.35, centraliser l'or, Rangement) : chaque module dit ce que ses plans coûtent encore
-- (Leveling : maître de classe, grimoires ; Métiers : liste d'achat). Hydre:SetGoldNeedSource(propriétaire,
-- function(clé, opts) » { { source = "LEVELING", title = texte, n = cuivre, tipTitle = texte, tipNote = texte,
-- detail = { { nom, cuivre } } } }) ; nil pour l'enlever (module coupé). opts.upTo : niveau jusqu'où couvrir.
local goldNeedSources = {}
function Hydre:SetGoldNeedSource(owner, fn)
	goldNeedSources[owner] = fn
	self:Fire("HYDRE_GOLDNEEDS_CHANGED", owner)
end

-- Besoins d'un perso : liste (dans l'ordre des propriétaires) et total en cuivre.
function Hydre:GoldNeeds(key, opts)
	local owners = {}
	for owner in pairs(goldNeedSources) do owners[#owners + 1] = owner end
	table.sort(owners)
	local list, total = {}, 0
	for _, owner in ipairs(owners) do
		local ok, out = pcall(goldNeedSources[owner], key, opts or {})
		if ok and type(out) == "table" then
			for _, e in ipairs(out) do
				if (e.n or 0) > 0 then
					list[#list + 1] = e
					total = total + e.n
				end
			end
		end
	end
	return list, total
end

-- Or centralisé, pour le Trésor (module Personnages) : Hydre:SetGoldSummary(propriétaire, function(jours)
-- » { got = cuivre reçu, back = cuivre renvoyé aux persos, central = clé } ou nil) ; nil pour l'enlever.
local goldSummary
function Hydre:SetGoldSummary(owner, fn)
	if fn then
		goldSummary = { owner = owner, fn = fn }
	elseif goldSummary and goldSummary.owner == owner then
		goldSummary = nil
	end
end

function Hydre:GoldSummary(days)
	if not goldSummary then return nil end
	local ok, out = pcall(goldSummary.fn, days)
	return ok and out or nil
end
