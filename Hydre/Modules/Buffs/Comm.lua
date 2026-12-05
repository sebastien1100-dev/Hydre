-- Hydre, module Buffs, étape 2 (0.7.50) : plusieurs paladins dans le groupe (docs/maquette-buffs-repartir.png).
-- Chaque paladin annonce ce qu'il connaît et ce qu'il donne ; « Répartir » calcule une bénédiction différente par
-- classe pour chacun et l'envoie. Messages entre Hydre (préfixe « HydreBuf ») et, pour les paladins qui ont
-- PallyPower, ses messages à lui (préfixe « PLPWR ») : seulement leur format, aucun code repris.
-- Rien n'est envoyé hors d'un groupe ; rien n'est relu en combat qui ne puisse l'être (messages d'addon seulement).
local Hydre = _G.Hydre
local Data = Hydre.Data

local M = Hydre.Buffs.Calc
local C = { pals = {}, last = nil }
Hydre.Buffs.Comm = C

local PREFIX, PP = "HydreBuf", "PLPWR"
local module, B

function C:SetModule(m, b) module, B = m, b end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end
local function secret(v)
	local f = _G.issecretvalue
	return f and f(v) or false
end

function C:MyName()
	local ok, n = call(_G.GetUnitName, "player", true)
	if ok and type(n) == "string" and not secret(n) and n ~= "" then return n end
	return nil
end

function C:IsPaladin()
	local ok, _, cls = call(_G.UnitClass, "player")
	return ok and cls == "PALADIN"
end

-- Paladins du groupe, moi exclu : noms complets (« Prénom Nom »), dans l'ordre alphabétique.
function C:GroupPaladins()
	local out = {}
	if not (_G.IsInGroup and _G.IsInGroup()) then return out end
	local raid = _G.IsInRaid and _G.IsInRaid()
	local prefix, n = raid and "raid" or "party", raid and 40 or 4
	for i = 1, n do
		local u = prefix .. i
		if _G.UnitExists(u) and not _G.UnitIsUnit(u, "player") then
			local ok, _, cls = call(_G.UnitClass, u)
			local okn, name = call(_G.GetUnitName, u, true)
			if ok and cls == "PALADIN" and okn and type(name) == "string" and not secret(name) then out[#out + 1] = name end
		end
	end
	table.sort(out)
	return out
end

-- Nom de l'expéditeur, ramené au nom vu dans le groupe (sans royaume quand il y en a un).
local function senderName(raw, names)
	if type(raw) ~= "string" or secret(raw) then return nil end
	local ok, s = call(_G.Ambiguate, raw, "none")
	s = ok and type(s) == "string" and s or raw
	if names[s] then return s end
	local base = s:match("^(.-)%-[^%-]+$")
	if base and names[base] then return base end
	return s
end

local function channel()
	local inst = _G.LE_PARTY_CATEGORY_INSTANCE
	if inst and _G.IsInGroup and _G.IsInGroup(inst) then return "INSTANCE_CHAT" end
	if _G.IsInRaid and _G.IsInRaid() then return "RAID" end
	if _G.IsInGroup and _G.IsInGroup() then return "PARTY" end
	return nil
end

-- Envoi espacé (0,2 s entre deux messages) : le jeu limite le débit des messages d'addon.
local queue, sending = {}, false
local function pump()
	local m = table.remove(queue, 1)
	if not m then
		sending = false
		return
	end
	local ch = channel()
	local CI = _G.C_ChatInfo
	if ch and CI then call(CI.SendAddonMessage, m[1], m[2], ch) end
	Hydre:After(0.2, pump)
end
local function send(prefix, msg)
	if not channel() then return end
	queue[#queue + 1] = { prefix, msg }
	if not sending then
		sending = true
		pump()
	end
end

-- Ce que je connais et ce que je donne (forme des paladins du calcul).
function C:Mine()
	local key = Data:Key()
	local d = module.db
	local p = { name = self:MyName() or "?", me = true, known = {}, ranks = {}, auras = {}, auraRanks = {}, plan = {} }
	for _, b in ipairs(M.BLESSINGS) do
		local id, r = M:BestRank(b, B.Known)
		if id then p.known[b.key], p.ranks[b.key] = true, r end
	end
	for _, a in ipairs(M:Auras("PALADIN")) do
		local id, r = M:BestRank(a, B.Known)
		if id then p.auras[a.key], p.auraRanks[a.key] = true, r end
	end
	local saved = key and d.plan[key] or {}
	for _, cls in ipairs(M.PLAN_CLASSES) do p.plan[cls] = saved[cls] or M.PLAN_DEFAULT[cls] or "wisdom" end
	p.aura = key and d.aura[key] or M.AURA_DEFAULT.PALADIN
	return p
end

-- Fiche d'un autre paladin (créée au premier message).
function C:Pal(name)
	local p = self.pals[name]
	if not p then
		p = { name = name, plan = {} }
		self.pals[name] = p
	end
	return p
end

local function refresh()
	if B then B:Request() end
end

-- Annonce (une seconde après la dernière demande : un seul envoi pour plusieurs changements).
local announceToken
function C:AnnounceSoon()
	local token = {}
	announceToken = token
	Hydre:After(1, function()
		if announceToken ~= token or not (module and module.running) then return end
		C:Announce()
	end)
end

function C:Announce()
	if not (self:IsPaladin() and channel()) then return end
	local me = self:Mine()
	send(PREFIX, M:EncodeMe(me))
	send(PP, M:PPEncodeSelf(me))
	send(PP, M:PPEncodeASelf(me))
	send(PP, "FREEASSIGN " .. (module.db.follow and "YES" or "NO"))
end

-- Demande aux autres paladins de s'annoncer (au plus toutes les 10 s).
local lastReq = 0
function C:Request()
	if not (self:IsPaladin() and channel()) then return end
	local now = _G.GetTime and _G.GetTime() or 0
	if now - lastReq < 10 then return end
	lastReq = now
	send(PREFIX, "REQ")
	send(PP, "REQ")
end

-- Plan reçu pour moi : appliqué si « Suivre le plan reçu » est activé. plan : classes touchées (false : rien).
local function applyMine(from, plan, aura)
	local key = Data:Key()
	local d = module.db
	local follow = d.follow and key
	if follow then
		d.plan[key] = d.plan[key] or {}
		if plan then
			for cls, k in pairs(plan) do
				if k then d.plan[key][cls] = k end
			end
		end
		if aura then d.aura[key] = aura end
		C:AnnounceSoon()
	end
	C.last = { by = from, at = _G.time(), applied = follow and true or false }
end

local function setOther(name, plan, aura)
	local p = C.pals[name]
	if not p then return end
	if plan then
		for cls, k in pairs(plan) do p.plan[cls] = k or nil end
	end
	if aura ~= nil then p.aura = aura or nil end
end

function C:OnMessage(prefix, msg, _, from)
	if (prefix ~= PREFIX and prefix ~= PP) or type(msg) ~= "string" or secret(msg) then return end
	if not self:IsPaladin() then return end
	local myName = self:MyName()
	local names = { [myName or "?"] = true }
	for _, n in ipairs(self:GroupPaladins()) do names[n] = true end
	local who = senderName(from, names)
	if not who or who == myName then return end
	local pal = names[who] -- fiches seulement pour les paladins ; un plan peut venir de n'importe qui (chef)
	if prefix == PREFIX then
		local kind, data = M:Decode(msg)
		if kind == "REQ" then
			self:AnnounceSoon()
		elseif kind == "ME" and pal then
			local p = self:Pal(who)
			p.via, p.known, p.auras, p.plan, p.aura, p.at = "hydre", data.known, data.auras, data.plan, data.aura, _G.time()
		elseif kind == "SET" then
			for name, e in pairs(data) do
				if name == myName then applyMine(who, e.plan, e.aura) else setOther(name, e.plan, e.aura or false) end
			end
		end
		refresh()
		return
	end
	-- PallyPower : un paladin qui a Hydre envoie aussi ces messages ; on s'en tient alors aux siens
	local known = self.pals[who]
	if known and known.via == "hydre" then return end
	local kind, data = M:PPDecode(msg)
	if kind == "REQ" then
		self:AnnounceSoon()
	elseif kind == "SELF" and pal then
		local p = self:Pal(who)
		p.via, p.known, p.plan, p.at = "pp", data.known, data.plan, _G.time()
	elseif kind == "ASELF" and pal then
		local p = self:Pal(who)
		p.via, p.auras, p.aura, p.at = "pp", data.auras, data.aura, _G.time()
	elseif kind == "ASSIGN" then
		if data.name == myName then applyMine(who, data.plan, nil) else setOther(data.name, data.plan, nil) end
	elseif kind == "AASSIGN" then
		if data.name == myName then applyMine(who, nil, data.aura or nil) else setOther(data.name, nil, data.aura) end
	end
	refresh()
end

-- Colonnes de la page : moi, puis les paladins du groupe (ceux qui partagent leur plan d'abord), quatre au plus.
-- Rend la liste et le nombre de paladins du groupe (moi compris).
function C:Columns()
	local me = self:Mine()
	local share, silent = {}, {}
	for _, name in ipairs(self:GroupPaladins()) do
		local p = self.pals[name]
		if p and p.via then share[#share + 1] = p else silent[#silent + 1] = { name = name } end
	end
	local cols = { me }
	for _, p in ipairs(share) do cols[#cols + 1] = p end
	for _, p in ipairs(silent) do cols[#cols + 1] = p end
	local total = #cols
	while #cols > 4 do table.remove(cols) end
	return cols, total
end

-- Oublie les paladins partis du groupe ; en demande des nouvelles quand un nouveau arrive.
function C:Roster()
	local here, fresh = {}, false
	for _, n in ipairs(self:GroupPaladins()) do
		here[n] = true
		if not self.pals[n] then fresh = true end
	end
	for n in pairs(self.pals) do
		if not here[n] then self.pals[n] = nil end
	end
	if fresh then
		self:Request()
		self:AnnounceSoon()
	end
end

-- « Répartir » : moi et les paladins qui partagent leur plan ; plan envoyé à tous (Hydre et PallyPower).
function C:Split()
	if not self:IsPaladin() then return end
	local me = self:Mine()
	local list = { me }
	for _, name in ipairs(self:GroupPaladins()) do
		local p = self.pals[name]
		if p and p.via and p.known then list[#list + 1] = { name = name, known = p.known, auras = p.auras or {} } end
	end
	table.sort(list, function(a, b) return a.name < b.name end)
	local split = M:Split(list)
	local order = {}
	for _, p in ipairs(list) do order[#order + 1] = p.name end
	local key = Data:Key()
	local d = module.db
	local mine = split[me.name]
	if mine and key then
		d.plan[key] = d.plan[key] or {}
		for cls, k in pairs(mine.plan) do d.plan[key][cls] = k end
		if mine.aura then d.aura[key] = mine.aura end
	end
	for _, name in ipairs(order) do
		local e = split[name]
		if name ~= me.name and self.pals[name] then
			self.pals[name].plan = e.plan
			self.pals[name].aura = e.aura
		end
	end
	if #order > 1 then
		send(PREFIX, M:EncodeSet(split, order))
		for _, name in ipairs(order) do
			send(PP, M:PPEncodePAssign(name, split[name].plan))
			if split[name].aura then send(PP, M:PPEncodeAAssign(name, split[name].aura)) end
		end
	end
	self.last = { by = me.name, at = _G.time(), mine = true }
	self:AnnounceSoon()
	refresh()
end

function C:Start()
	local CI = _G.C_ChatInfo
	if CI then
		call(CI.RegisterAddonMessagePrefix, PREFIX)
		call(CI.RegisterAddonMessagePrefix, PP)
	end
	self:Roster()
	self:Request()
	self:AnnounceSoon()
end

function C:Stop()
	self.pals, self.last = {}, nil
	queue = {}
end
