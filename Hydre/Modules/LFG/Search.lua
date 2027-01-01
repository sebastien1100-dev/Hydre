-- Hydre, module LFG (0.7.47) : lecture de la recherche de groupe du jeu (C_LFGList) et actions (demander à un chef,
-- inviter un joueur seul), demandes en cours, joueurs croisés en groupe. Aucune interface ici (LFG.lua).
-- Pièges : C_LFGList.Search seulement dans un clic du joueur (jamais différée) ; valeurs « secrètes » lues avec
-- prudence (une valeur illisible ne cache jamais un groupe).
local Hydre = _G.Hydre
local L = Hydre.L
local Data = Hydre.Data

local M = Hydre.LFG.Calc
local S = { results = {}, searching = false, failed = false, last = nil }
Hydre.LFG.Search = S

local module

function S:SetModule(m) module = m end

local function readable(v, default)
	if v == nil then return default end
	if _G.issecretvalue and _G.issecretvalue(v) then return default end
	if _G.canaccessvalue and not _G.canaccessvalue(v) then return default end -- plus strict : valeur qu'on ne peut toucher
	return v
end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function api() return _G.C_LFGList end

function S:Available()
	local A = api()
	return A ~= nil and type(A.Search) == "function"
end

-- Page redessinée une seule fois pour une rafale de changements (0,2 s) : le jeu envoie une mise à jour par groupe,
-- des centaines avec plusieurs langues (0.7.51 : le jeu coupait Hydre, « script trop long »).
local pending = false
local function changed()
	if pending then return end
	pending = true
	Hydre:After(0.2, function()
		pending = false
		if Hydre.LFG.Refresh then Hydre.LFG.Refresh() end
		if Hydre.LFG.InboxRefresh then Hydre.LFG.InboxRefresh() end -- fenêtre des messages reçus (même page fermée)
	end)
end

---------------------------------------------------------------------------
-- Catalogue : catégories (donjons, raids...) et activités (un donjon, une aile)
---------------------------------------------------------------------------
-- Gardés en mémoire, sauf une liste vide (le jeu ne l'a peut-être pas encore envoyée) ; tout relu quand le jeu dit que
-- la liste a changé (LFG_LIST_AVAILABILITY_UPDATE, aussi à chaque niveau gagné).
local cats, acts, actById = nil, {}, {}

function S:Categories()
	if cats then return cats end
	local A = api()
	local ok, ids = call(A and A.GetAvailableCategories)
	if not (ok and type(ids) == "table") then return {} end
	local out = {}
	for _, id in ipairs(ids) do
		local okI, info = call(A.GetLfgCategoryInfo, id)
		local name = okI and type(info) == "table" and readable(info.name)
		-- une catégorie sans donjon pour l'instant n'est pas proposée (sa recherche ne trouverait rien)
		if type(name) == "string" and name ~= "" and #self:Activities(id) > 0 then
			out[#out + 1] = { id = id, name = name }
		end
	end
	if #out > 0 then cats = out end
	return out
end

function S:ResetCatalog()
	cats, acts = nil, {}
	changed()
end

function S:CategoryName(id)
	for _, c in ipairs(self:Categories()) do
		if c.id == id then return c.name end
	end
	return nil
end

function S:Activities(cat)
	if not cat then return {} end
	if acts[cat] then return acts[cat] end
	local A = api()
	local ok, ids = call(A and A.GetAvailableActivities, cat)
	if not (ok and type(ids) == "table") then return {} end
	local out = {}
	for _, id in ipairs(ids) do
		local okI, a = call(A.GetActivityInfoTable, id)
		if okI and type(a) == "table" then
			local name = readable(a.fullName) or readable(a.shortName)
			if type(name) == "string" and name ~= "" then
				local e = {
					id = id,
					name = M:Short(name),
					full = name,
					min = tonumber(readable(a.minLevelSuggestion) or readable(a.minLevel)) or 0,
					max = tonumber(readable(a.maxLevelSuggestion) or readable(a.maxLevel)) or 0,
				}
				out[#out + 1] = e
				actById[id] = e
			end
		end
	end
	if #out > 0 then acts[cat] = out end
	return out
end

-- Activité d'un numéro (lue au besoin).
function S:Activity(id)
	if not id then return nil end
	if actById[id] then return actById[id] end
	local A = api()
	local ok, a = call(A and A.GetActivityInfoTable, id)
	if ok and type(a) == "table" then
		local name = readable(a.fullName) or readable(a.shortName)
		if type(name) == "string" then
			actById[id] = { id = id, name = M:Short(name), full = name, min = 0, max = 0 }
			return actById[id]
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Recherche : seulement dans le clic du joueur
---------------------------------------------------------------------------
-- Langues que la recherche du jeu propose (codes « frFR », « enUS »...).
function S:Languages()
	local A = api()
	local ok, list = call(A and A.GetAvailableLanguageSearchFilter)
	local out = {}
	if ok and type(list) == "table" then
		for _, code in ipairs(list) do
			if type(code) == "string" then out[#out + 1] = code end
		end
	end
	return out
end

-- Filtre de langues du jeu (celui de sa propre recherche de groupe) : { [code] = true }.
local function languages()
	local A = api()
	local ok, f = call(A and A.GetLanguageSearchFilter)
	if ok and type(f) == "table" then return f end
	ok, f = call(A and A.GetDefaultLanguageSearchFilter)
	if ok and type(f) == "table" then return f end
	return nil
end

function S:GameLanguages() return languages() or {} end

-- Lance la recherche (appelée dans le OnClick d'« Actualiser », jamais plus tard). langs : { [code] = true } choisi
-- dans Hydre (vide : toutes les langues ; nil : le filtre du jeu).
function S:Search(cat, ids, langs)
	if not (self:Available() and cat) then return false end
	if not ids or #ids == 0 then
		ids = {}
		for _, a in ipairs(self:Activities(cat)) do ids[#ids + 1] = a.id end
	end
	local filter = langs
	if filter and not next(filter) then
		filter = {}
		for _, code in ipairs(self:Languages()) do filter[code] = true end
	end
	filter = filter or languages()
	local ok = pcall(api().Search, cat, 0, 0, filter, false, nil, ids)
	self.failed = not ok
	if not ok then
		changed()
		return false
	end
	if self.category ~= cat then
		self.results = {}
		self.seen = nil -- autre catégorie : rien n'y est « nouveau » à la première recherche
	end
	self.category = cat
	self.searching = true
	local token = {}
	self.token = token
	-- pas de réponse du jeu au bout de 10 s : la recherche n'est plus montrée « en cours »
	Hydre:After(10, function()
		if S.token == token and S.searching then
			S.searching = false
			changed()
		end
	end)
	changed()
	return true
end

-- Un résultat lu dans le jeu (voir Calc.lua). Rend nil, true quand l'annonce est cachée : pendant un combat de boss
-- (verrou du chat), le jeu rend toute l'annonce secrète d'un coup, nombre de membres compris ; rien n'en est lu.
local function readResult(id)
	local A = api()
	local ok, info = call(A.GetSearchResultInfo, id)
	if not (ok and type(info) == "table") then return nil end
	if readable(info.numMembers) == nil then return nil, true end
	local r = {
		id = id,
		leader = readable(info.leaderName),
		-- nom « secret » (le jeu le cache aux addons) : seulement montré, passé tel quel au texte (le jeu l'accepte),
		-- jamais lu ni comparé ; pas d'invitation possible
		party = readable(info.partyGUID), -- repère d'un groupe d'une recherche à l'autre (nouveaux groupes)
		leaderSecret = info.leaderName ~= nil and readable(info.leaderName) == nil and info.leaderName or nil,
		comment = readable(info.comment, ""),
		members = tonumber(readable(info.numMembers)),
		delisted = readable(info.isDelisted, false) == true,
		self = readable(info.hasSelf, false) == true,
		age = tonumber(readable(info.age)),
	}
	local list = readable(info.activityIDs)
	-- tous les donjons de l'annonce (0.7.71 : seul le premier était compté)
	if type(list) == "table" then
		r.activities = {}
		for _, a in ipairs(list) do
			a = readable(a)
			if a then r.activities[#r.activities + 1] = a end
		end
		if #r.activities == 0 then r.activities = nil end
	end
	r.activity = r.activities and r.activities[1] or readable(info.activityID)
	local okC, c = call(A.GetSearchResultMemberCounts, id)
	c = okC and readable(c)
	if type(c) == "table" then
		local t, h, d = readable(c.TANK), readable(c.HEALER), readable(c.DAMAGER)
		if type(t) == "number" and type(h) == "number" and type(d) == "number" then
			r.counts = { tank = t, heal = h, dps = d }
		end
	end
	r.solo = r.members ~= nil and r.members <= 1
	r.list = {}
	for i = 1, math.min(r.members or 0, 5) do
		local okP, p = call(A.GetSearchResultPlayerInfo, id, i)
		if okP and type(p) == "table" then
			local name = readable(p.name)
			local role = readable(p.assignedRole)
			local m = {
				name = type(name) == "string" and name ~= "" and name or nil,
				class = readable(p.classFilename),
				level = tonumber(readable(p.level)),
				role = type(role) == "string" and M.ROLE_OF[role] or nil,
				leader = readable(p.isLeader) == true,
			}
			if not m.leader and m.name and r.leader then m.leader = M:SameName(m.name, r.leader) end
			if m.leader then r.leaderClass = m.class end
			r.list[#r.list + 1] = m
			if r.solo then
				r.class, r.level = m.class, m.level
				local roles = readable(p.lfgRoles)
				if type(roles) == "table" then
					r.roles = { tank = readable(roles.tank) == true, heal = readable(roles.healer) == true,
						dps = readable(roles.dps) == true }
				end
			end
		end
	end
	-- joueur seul sans nom de chef (le jeu le donne parfois plus tard) : son nom de membre, s'il est lisible
	if type(r.leader) ~= "string" or r.leader == "" then r.leader = nil end
	if not r.leader and r.solo and r.list[1] and r.list[1].name then
		r.leader, r.leaderSecret = r.list[1].name, nil
	end
	if not r.leaderClass then
		local okL, li = call(A.GetSearchResultLeaderInfo, id)
		if okL and type(li) == "table" then r.leaderClass = readable(li.classFilename) end
	end
	return r
end

-- Résultats lus par paquets de 30, une image après l'autre (jamais tout d'un coup : trop long pour le jeu).
local READ_STEP = 30
function S:Read()
	local A = api()
	if not A then return end
	local ok, _, ids = call(A.GetFilteredSearchResults)
	if not (ok and type(ids) == "table") then ok, _, ids = call(A.GetSearchResults) end
	ids = ok and type(ids) == "table" and ids or {}
	local list, token, hidden = {}, {}, 0
	self.readToken = token
	local i = 1
	local function step()
		if S.readToken ~= token then return end -- une recherche plus récente a pris la main
		local last = math.min(#ids, i + READ_STEP - 1)
		for k = i, last do
			local r, isHidden = readResult(ids[k])
			if r then list[#list + 1] = r end
			if isHidden then hidden = hidden + 1 end
		end
		i = last + 1
		if i <= #ids then
			Hydre:After(0, step)
			return
		end
		-- nouveaux : groupes absents de la recherche précédente (rien à la toute première recherche)
		local prev, seen, fresh = S.seen, {}, 0
		for _, r in ipairs(list) do
			local key = r.party or r.leader
			if key and not r.delisted and not r.self then
				seen[key] = true
				if prev and not prev[key] then
					r.new = true
					fresh = fresh + 1
				end
			end
		end
		S.seen, S.newCount = seen, fresh
		S.results = list
		S.hidden = hidden > 0 -- annonces cachées par le jeu (combat de boss) : dit à la place de « rien trouvé »
		S.searching, S.failed = false, false
		S.last = _G.time()
		changed()
	end
	step()
end

-- Un résultat mis à jour (annonce retirée, membre en plus) : relu seul. Devenu illisible (combat de boss) :
-- la version déjà lue est gardée.
function S:Update(id)
	for i, r in ipairs(self.results) do
		if r.id == id then
			local fresh = readResult(id)
			if fresh then fresh.new, fresh.flashed = r.new, r.flashed end -- reste « nouveau » jusqu'à la recherche suivante
			self.results[i] = fresh or r
			changed()
			return
		end
	end
end

function S:Failed()
	self.searching, self.failed = false, true
	changed()
end

---------------------------------------------------------------------------
-- Mes demandes (par perso, gardées 3 h, vidées quand on entre dans un groupe)
---------------------------------------------------------------------------
function S:Requests()
	local key = Data:Key()
	if not (module and key) then return {} end
	module.db.requests[key] = module.db.requests[key] or {}
	local req = module.db.requests[key]
	M:Prune(req, _G.time())
	return req
end

function S:ClearRequests()
	local key = Data:Key()
	if module and key then module.db.requests[key] = {} end
	changed()
end

-- Chuchotement : rend true seulement s'il est parti (nom lisible, pas de verrou du chat en combat de boss, message
-- coupé à 255 octets, aucune erreur du jeu).
local function whisper(name, msg)
	local CI = _G.C_ChatInfo
	if not (CI and type(CI.SendChatMessage) == "function") then return false end
	if type(readable(name)) ~= "string" or type(msg) ~= "string" or msg == "" then return false end
	local okL, locked = call(CI.InChatMessagingLockdown)
	if okL and readable(locked) == true then return false end
	return (pcall(CI.SendChatMessage, M:Fit(msg), "WHISPER", nil, name))
end

-- Rien n'est parti : la fenêtre de chuchotement du jeu s'ouvre vers le chef, le joueur écrit lui-même.
-- Le nom entier est donné comme destinataire (comme le jeu le fait pour un ami Battle.net) : « /w Prénom Nom », écrit par
-- SendTell, serait coupé au prénom pour un joueur inconnu, et le message partirait à quelqu'un d'autre (0.7.192).
local function openTell(name)
	local CFU = _G.ChatFrameUtil
	local done = CFU and pcall(function()
		local box = CFU.ChooseBoxForSend()
		local active = box == CFU.GetActiveWindow()
		if active then box:SetText("") end -- un texte commencé pour quelqu'un d'autre ne part pas à ce joueur
		box:SetTellTarget(name)
		box:SetChatType("WHISPER")
		-- fenêtre donnée : sinon la saisie d'une communauté ouverte pourrait prendre la place
		if active then box:UpdateHeader() else CFU.OpenChat("", box.chatFrame or box:GetParent()) end
	end)
	if done then return end
	if name:find(" ", 1, true) then
		Hydre:Print(L.LFG_TELL_FAILED:format(name))
		return
	end
	if not (CFU and call(CFU.SendTell, name)) then call(_G.ChatFrame_SendTell, name) end
end

-- Clic droit sur un joueur du LFG (0.7.192) : message privé ouvert vers lui, rien n'est envoyé.
function S:Tell(name)
	name = readable(name)
	if type(name) == "string" and name ~= "" then openTell(name) end
end

-- Message préparé pour ce donjon (perso en jeu, rôle choisi) ; fr : en français (son propre modèle).
function S:Message(activity, role, fr)
	local c = Data:Get(Data:Key()) or {}
	local a = self:Activity(activity)
	local template = module and (fr and module.db.messageFr or module.db.message)
	return M:Message(template, c.class, c.level, role, a and a.full, fr)
end

-- Mes rôles cochés dans la recherche de groupe du jeu (dans un clic du joueur), « chef » gardé tel quel : à
-- l'invitation, le jeu donne le rôle coché chez lui (druide : tank, quand Hydre le voyait en dégâts, 0.7.185).
-- roles = { tank = true, heal = true, dps = true }.
function S:SetMyLFGRoles(roles)
	if type(_G.SetLFGRoles) ~= "function" or not (roles and (roles.tank or roles.heal or roles.dps)) then return end
	local okL, leader = call(_G.GetLFGRoles)
	call(_G.SetLFGRoles, okL and readable(leader) == true, roles.tank == true, roles.heal == true, roles.dps == true)
end

-- Demander à rejoindre : chuchotement préparé au chef (dans le clic du joueur).
function S:Ask(r, role, fr)
	if not r.leader or self:Requests()[r.leader] then return end -- déjà demandé (double clic)
	if role then self:SetMyLFGRoles({ [role] = true }) end -- le rôle demandé, donné par le jeu à l'invitation
	if not whisper(r.leader, self:Message(r.activity, role, fr)) then
		Hydre:Print(L.LFG_ASK_FAILED)
		openTell(r.leader)
		return
	end
	self:Requests()[r.leader] = { t = _G.time(), activity = r.activity, class = r.leaderClass, state = "sent" }
	changed()
end

-- Invitation dans un clic du joueur ; false (et la raison dite dans le chat) quand on ne peut pas inviter.
local function inviteName(name)
	local function is(fn, ...) local ok, v = call(fn, ...) return ok and readable(v) == true end
	local inGroup, inRaid = is(_G.IsInGroup), is(_G.IsInRaid)
	local okN, n = call(_G.GetNumGroupMembers)
	local can, why = M:CanInvite(inGroup, inRaid, is(_G.UnitIsGroupLeader, "player"),
		is(_G.UnitIsGroupAssistant, "player"), okN and tonumber(readable(n)) or 0)
	if not can then
		Hydre:Print(why == "full" and L.LFG_INV_FULL or L.LFG_INV_NOT_LEADER)
		return false
	end
	local PI = _G.C_PartyInfo
	if not call(PI and PI.InviteUnit, name) then call(_G.InviteUnit, name) end
	return true
end

-- Inviter un joueur seul.
function S:Invite(r)
	if not r.leader or self:Requests()[r.leader] then return end -- déjà invité (double clic)
	if not inviteName(r.leader) then return end
	self:Requests()[r.leader] = { t = _G.time(), activity = r.activity, class = r.class, state = "invited" }
	changed()
end

function S:OnWhisper(text, sender)
	text, sender = readable(text), readable(sender)
	if type(text) ~= "string" or type(sender) ~= "string" then return end
	if M:Reply(self:Requests(), sender, text, _G.time()) then changed() end
	self:InboxReceive(text, sender)
end

---------------------------------------------------------------------------
-- Messages reçus pendant que mon annonce est en ligne (0.7.75, docs/maquette-lfg-messages.png). Gardés en mémoire
-- seulement ; vidés quand l'annonce n'est plus en ligne.
---------------------------------------------------------------------------
S.inbox = {}

function S:Listed()
	local A = api()
	local ok, has = call(A and A.HasActiveEntryInfo)
	return ok and readable(has) == true
end

function S:InboxReceive(text, sender)
	if not self:Listed() then return end
	local okM, mine = call(_G.GetUnitName, "player", true)
	if okM and M:SameName(readable(mine), sender) then return end
	for _, e in ipairs(self:PartyMembers() or {}) do
		if M:SameName(e.name, sender) then return end -- déjà dans le groupe
	end
	M:InboxAdd(self.inbox, sender, text, _G.time())
	changed()
end

-- Lignes à montrer (les plus récentes d'abord) ; vide quand l'annonce n'est plus en ligne.
function S:Inbox()
	if not self:Listed() then
		if #self.inbox > 0 then self.inbox = {} end
		return {}
	end
	-- entré dans le groupe depuis : plus montré
	local inParty = {}
	for _, e in ipairs(self:PartyMembers() or {}) do inParty[#inParty + 1] = e.name end
	local keep = {}
	for _, e in ipairs(self.inbox) do
		local joined = false
		for _, n in ipairs(inParty) do
			if M:SameName(n, e.name) then joined = true end
		end
		if not joined then keep[#keep + 1] = e end
	end
	self.inbox = keep
	return M:InboxSorted(keep)
end

-- Classe et niveau d'un joueur : vu dans la dernière recherche (chef ou membre d'un groupe, joueur seul), sinon parmi
-- les joueurs croisés ; nil s'il est inconnu.
function S:WhoIs(name)
	for _, r in ipairs(self.results or {}) do
		if M:SameName(r.leader, name) then
			local class = r.leaderClass or r.class
			local level = r.solo and r.level or nil
			for _, m in ipairs(r.list or {}) do
				if M:SameName(m.name, name) then class, level = m.class or class, m.level or level end
			end
			if class then return class, level end
		end
		for _, m in ipairs(r.list or {}) do
			if M:SameName(m.name, name) and m.class then return m.class, m.level end
		end
	end
	for n, e in pairs(module and module.db.met or {}) do
		if M:SameName(n, name) and e.class then return e.class, e.level end
	end
	return nil
end

function S:InboxInvite(e)
	if e.state == "invited" then return end -- double clic
	if not inviteName(e.name) then return end
	e.state, e.new = "invited", false
	changed()
end

function S:InboxReply(e)
	e.new = false
	openTell(e.name)
	changed()
end

function S:InboxIgnore(e)
	for i, x in ipairs(self.inbox) do
		if x == e then table.remove(self.inbox, i) end
	end
	changed()
end

---------------------------------------------------------------------------
-- Joueurs croisés : relevé du groupe à chaque changement (et à chaque changement de zone, pour le donjon)
---------------------------------------------------------------------------
local seen, grouped

local function here()
	local ok, name, kind = call(_G.GetInstanceInfo)
	if ok and (kind == "party" or kind == "raid") and type(readable(name)) == "string" then return name end
	local okZ, zone = call(_G.GetRealZoneText)
	return okZ and readable(zone) or nil
end

function S:Roster()
	if not module then return end
	local inGroup = (call(_G.IsInGroup) and _G.IsInGroup()) and true or false
	-- on vient d'entrer dans un groupe : les demandes n'ont plus lieu d'être
	if grouped == false and inGroup then self:ClearRequests() end
	grouped = inGroup
	local now = _G.time()
	local raid = _G.IsInRaid and _G.IsInRaid()
	local prefix, n = raid and "raid" or "party", raid and 40 or 4
	local first = seen == nil
	local current = {}
	local where = here()
	for i = 1, n do
		local unit = prefix .. i
		if _G.UnitExists(unit) and not _G.UnitIsUnit(unit, "player") then
			local ok, name = call(_G.GetUnitName, unit, true)
			name = ok and readable(name)
			if type(name) == "string" and name ~= "" and name ~= _G.UNKNOWNOBJECT then
				local _, class = _G.UnitClass(unit)
				local level = _G.UnitLevel(unit)
				current[name] = true
				local fresh = not first and not seen[name]
				if M:Meet(module.db.met, name, readable(class), tonumber(readable(level)), where, now, fresh) then
					Hydre:Print(L.LFG_WARN_ONE_STAR, Hydre.Theme:Wrap(name, readable(class) or "text"))
				end
			end
		end
	end
	seen = current
	M:Trim(module.db.met)
	changed()
end

---------------------------------------------------------------------------
-- Mon annonce dans la recherche du jeu (0.7.65) : inscrire et retirer seulement dans un clic du joueur (relevé
-- /hydre lfgliste, 0.7.62 : bloqués par une minuterie).
---------------------------------------------------------------------------
-- { active, activity, since } ; since : heure de l'inscription vue par Hydre (nil sinon).
function S:Listing()
	local A = api()
	local okH, has = call(A and A.HasActiveEntryInfo)
	if not (okH and readable(has) == true) then
		self.listedAt = nil
		return { active = false }
	end
	local out = { active = true, since = self.listedAt }
	local okE, e = call(A.GetActiveEntryInfo)
	if okE and type(e) == "table" then
		local ids = readable(e.activityIDs)
		out.activity = readable(e.activityID) or (type(ids) == "table" and readable(ids[1])) or nil
	end
	return out
end

-- Dans le OnClick du bouton « Inscrire », jamais plus tard. true si le jeu a accepté.
function S:List(activity)
	local A = api()
	if not (A and type(A.CreateListing) == "function" and activity) then return false end
	local ok, res = pcall(A.CreateListing, { activityIDs = { activity } })
	if ok and readable(res) ~= false then
		self.listedAt = _G.time()
		changed()
		return true
	end
	return false
end

-- Dans le OnClick du bouton « Retirer ».
function S:Unlist()
	local A = api()
	if A then call(A.RemoveListing) end
	changed()
end

-- Mon groupe (pas en raid) : { { name, class, level, role, me, leader } }, nil si seul. Rôle : celui corrigé par le
-- joueur dans Hydre (fixed[nom]), sinon celui donné par le jeu, sinon nil (deviné par M:Party).
function S:PartyMembers(fixed)
	local function is(fn, ...) local ok, v = call(fn, ...) return ok and readable(v) == true end
	if not is(_G.IsInGroup) or is(_G.IsInRaid) then return nil end
	local out = {}
	for i = 0, 4 do
		local unit = i == 0 and "player" or ("party" .. i)
		if is(_G.UnitExists, unit) then
			local okN, name = call(_G.GetUnitName, unit, true)
			name = okN and readable(name) or nil
			if type(name) ~= "string" or name == "" then name = nil end
			local okC, _, class = call(_G.UnitClass, unit)
			local okL, level = call(_G.UnitLevel, unit)
			local okR, given = call(_G.UnitGroupRolesAssigned, unit)
			local role = name and fixed and fixed[name] or (okR and M.ROLE_OF[readable(given) or ""]) or nil
			out[#out + 1] = { name = name, class = okC and readable(class) or nil, level = okL and tonumber(readable(level)) or nil,
				role = role, me = i == 0, leader = is(_G.UnitIsGroupLeader, unit), unit = unit }
		end
	end
	return #out > 1 and out or nil
end

-- Rôles choisis dans Hydre donnés au jeu (0.7.70 : sinon l'annonce montre ceux du jeu, « dégâts » par défaut) :
-- rôle dans le groupe (UnitSetRole : le chef peut régler celui des autres) et, pour moi, les rôles cochés de la
-- recherche du jeu. Dans un clic du joueur. entries : lignes de M:Party (role, unit, me), une seule ou toutes.
local GAME_ROLE = { tank = "TANK", heal = "HEALER", dps = "DAMAGER" }
function S:GiveRoles(entries, leader)
	for _, e in ipairs(entries or {}) do
		local game = e.role and GAME_ROLE[e.role]
		if game and e.unit then
			local okR, given = call(_G.UnitGroupRolesAssigned, e.unit)
			if not (okR and readable(given) == game) then call(_G.UnitSetRole, e.unit, game) end
			if e.me then
				call(_G.SetLFGRoles, leader == true, e.role == "tank", e.role == "heal", e.role == "dps")
			end
		end
	end
end

function S:Rate(name, stars)
	local e = module and module.db.met[name]
	if not e then return end
	e.stars = (e.stars == stars) and nil or stars
	changed()
end
