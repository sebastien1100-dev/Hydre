-- Hydre : données du compte, courrier (sous-étape 1.3).
-- La boîte aux lettres ne se lit que lorsqu'elle est ouverte : relue à l'ouverture et à chaque changement tant qu'elle
-- l'est ; le reste du temps, le dernier relevé reste.
-- Un courrier envoyé à un autre perso du compte lui est ajouté tout de suite (sinon il resterait invisible jusqu'à ce
-- que ce perso ouvre sa boîte) ; il est remplacé par le vrai relevé quand ce perso ouvre sa boîte.
--
-- Dans la fiche du perso (Core/Data.lua) :
--   inv.mail = { [itemID] = quantité }   (lu aussi par la recherche d'objets, Core/DataInventory.lua)
--   mail = { letters = n, money = cuivre, expires = time() de la lettre qui expire le plus tôt (nil : aucune),
--            hidden = n lettres pas encore affichées par le jeu (boîte pleine), at = time() du relevé }
-- Messages : HYDRE_DATA_CHANGED (clé du perso, "mail") ; HYDRE_DATA_CHANGED (clé du perso, "mailLog") : journal.
--
-- Journal des courriers (0.7.94, docs/maquette-rangement-journal.png), pour tout le compte, 60 jours :
--   Hydre.db.mailLog = { { t, dir = "out" | "in", from, fromName, to, toName, items = { { id, n } }, money, hydre } }
--   from / to : clé d'un perso du compte, nil hors du compte (son nom : fromName / toName). hydre : envoyée ou prise
--   par Hydre (Mail:ByHydre), sinon à la main. Envoi : noté à MAIL_SEND_SUCCESS. Réception : la lettre est relue
--   1,5 s après chaque prise (TakeInboxItem, TakeInboxMoney, AutoLootMailItem, fonctions du jeu jamais remplacées) ;
--   seul ce qui a quitté la lettre est noté (sacs pleins : rien).
local Hydre = _G.Hydre
local L = Hydre.L
local Data = Hydre.Data
local Inv = Hydre.Inventory

local time = _G.time

local OWNER = "Hydre.DataMail"
local DAY = 86400
local SENT_DAYS = 30 -- durée de vie d'un courrier envoyé entre persos
local MAX_ATTACH_IN = _G.ATTACHMENTS_MAX_RECEIVE or 16
local MAX_ATTACH_OUT = _G.ATTACHMENTS_MAX_SEND or 12

local Mail = {}
Hydre.Mail = Mail
Mail.open = false

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function changed(key)
	Hydre:Fire("HYDRE_DATA_CHANGED", key, "mail")
end

local function add(counts, id, n)
	if id and n and n > 0 then counts[id] = (counts[id] or 0) + n end
end

local readLetter -- journal des courriers, plus bas
local seen = {}  -- [i] = lettre au dernier relevé de la boîte (journal)

---------------------------------------------------------------------------
-- Relevé de la boîte du perso connecté
---------------------------------------------------------------------------
function Mail:Scan()
	if not self.open then return end
	local c = Data:Current()
	if not c then return end
	local shown, total = _G.GetInboxNumItems()
	shown, total = safe(shown) or 0, safe(total) or 0
	local counts, money, soonest = {}, 0, nil
	local now = time()
	seen = {}
	for i = 1, shown do
		seen[i] = readLetter(i)
		local ok, _, _, _, _, gold, _, daysLeft, itemCount = pcall(_G.GetInboxHeaderInfo, i)
		if ok then
			money = money + (safe(gold) or 0)
			local left = safe(daysLeft)
			if left then
				local at = now + math.floor(left * DAY)
				if not soonest or at < soonest then soonest = at end
			end
			if (safe(itemCount) or 0) > 0 then
				for a = 1, MAX_ATTACH_IN do
					local okItem, _, rawId, _, count = pcall(_G.GetInboxItem, i, a)
					local id = okItem and safe(rawId) or nil
					if id then
						add(counts, id, safe(count) or 1)
						local okLink, link = pcall(_G.GetInboxItemLink, i, a)
						Inv:RememberName(id, okLink and safe(link) or nil)
					end
				end
			end
		end
	end
	c.inv = c.inv or {}
	c.inv.mail = counts
	c.mail = {
		letters = math.max(shown, total),
		money = money,
		expires = soonest,
		hidden = total > shown and (total - shown) or nil,
		at = now,
	}
	changed(Data.key)
end

local queued = false
local function request()
	if queued then return end
	queued = true
	Hydre:After(0.2, function()
		queued = false
		Mail:Scan()
	end)
end

---------------------------------------------------------------------------
-- Courrier envoyé à un autre perso du compte
---------------------------------------------------------------------------
-- « Arsène Lupink », « arsène lupink-Royaume » » la fiche de ce perso (jamais le perso connecté)
local function findChar(recipient)
	if type(recipient) ~= "string" then return nil end
	local wanted = recipient:match("^%s*(.-)%s*$"):gsub("%-.*$", ""):lower()
	if wanted == "" then return nil end
	for key, c in pairs(Hydre.db.chars) do
		if key ~= Data.key then
			local full = c.fullName and c.fullName:lower()
			local short = c.name and c.name:lower()
			if wanted == full or (wanted == short and not c.fullName) then return c, key end
		end
	end
end

local outgoing -- { key, items = { [id] = n }, money } en attente de MAIL_SEND_SUCCESS
local logOut   -- ligne du journal en attente de MAIL_SEND_SUCCESS

-- { [id] = n } » { { id, n } }, triée par objet
local function itemList(map)
	local out = {}
	for id, n in pairs(map) do out[#out + 1] = { id = id, n = n } end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

local function myName()
	local c = Data:Current()
	return c and (c.fullName or c.name) or "?"
end

local function onSendMail(recipient)
	outgoing, logOut = nil, nil
	recipient = safe(recipient)
	local c, key = findChar(recipient)
	local items = {}
	for a = 1, MAX_ATTACH_OUT do
		local ok, _, rawId, _, count = pcall(_G.GetSendMailItem, a)
		local id = ok and safe(rawId) or nil
		if id then
			add(items, id, safe(count) or 1)
			local okLink, link = pcall(_G.GetSendMailItemLink, a)
			Inv:RememberName(id, okLink and safe(link) or nil)
		end
	end
	local okM, money = pcall(_G.GetSendMailMoney)
	money = okM and safe(money) or 0
	logOut = { dir = "out", from = Data.key, fromName = myName(), to = key,
		toName = c and (c.fullName or c.name) or (type(recipient) == "string" and recipient or "?"),
		items = itemList(items), money = money, hydre = Mail.byHydre or nil }
	if c then outgoing = { key = key, items = items, money = money } end
end

-- après l'appel du jeu (hooksecurefunc : la fonction du jeu n'est pas remplacée)
if _G.SendMail then
	_G.hooksecurefunc("SendMail", onSendMail)
elseif _G.C_Mail and _G.C_Mail.SendMail then
	_G.hooksecurefunc(_G.C_Mail, "SendMail", onSendMail)
end

local function sent()
	if logOut then Mail:AddLog(logOut) end
	logOut = nil
	local o = outgoing
	outgoing = nil
	local c = o and Hydre.db.chars[o.key]
	if not c then return end
	c.inv = c.inv or {}
	c.inv.mail = c.inv.mail or {}
	for id, n in pairs(o.items) do add(c.inv.mail, id, n) end
	local m = c.mail or {}
	c.mail = m
	m.letters = (m.letters or 0) + 1
	m.money = (m.money or 0) + o.money
	local at = time() + SENT_DAYS * DAY
	if not m.expires or at < m.expires then m.expires = at end
	changed(o.key)
end

---------------------------------------------------------------------------
-- Journal des courriers (0.7.94)
---------------------------------------------------------------------------
local LOG_DAYS, LOG_MAX = 60, 3000
Mail.byHydre = false

-- Appel d'une fonction du jeu (SendMail, TakeInboxItem...) par Hydre : la ligne du journal le dira.
function Mail:ByHydre(fn, ...)
	if type(fn) ~= "function" then return false end
	self.byHydre = true
	local ok, a, b = pcall(fn, ...)
	self.byHydre = false
	return ok, a, b
end

-- Ajoute une ligne (t : maintenant si absent) ; les lignes de plus de 60 jours partent (3000 lignes au plus).
function Mail:AddLog(e, now)
	now = now or time()
	e.t = e.t or now
	local log = Hydre.db.mailLog or {}
	log[#log + 1] = e
	local keep = {}
	for i = math.max(1, #log - LOG_MAX + 1), #log do
		local l = log[i]
		if (l.t or 0) >= now - LOG_DAYS * DAY then keep[#keep + 1] = l end
	end
	Hydre.db.mailLog = keep
	Hydre:Fire("HYDRE_DATA_CHANGED", Data.key, "mailLog")
end

-- Lignes du journal, la plus récente d'abord. dir : "out", "in" ou nil (toutes) ; query : texte cherché dans les noms
-- des persos et des objets (sans majuscules ni accents).
function Mail:FindLog(query, dir)
	local plain = Inv.Plain
	local trimmed = type(query) == "string" and query:match("^%s*(.-)%s*$") or ""
	local q = trimmed ~= "" and plain(trimmed) or nil
	local names = Hydre.db.itemNames or {}
	local out = {}
	local log = Hydre.db.mailLog or {}
	for i = #log, 1, -1 do
		local e = log[i]
		local ok = not dir or e.dir == dir
		if ok and q then
			ok = plain(e.fromName or ""):find(q, 1, true) ~= nil or plain(e.toName or ""):find(q, 1, true) ~= nil
			for _, it in ipairs(e.items or {}) do
				if not ok and type(names[it.id]) == "string" then ok = plain(names[it.id]):find(q, 1, true) ~= nil end
			end
		end
		if ok then out[#out + 1] = e end
	end
	return out
end

-- Lettre n° i de la boîte : { sender, subject, money, items = { [id] = n } }, nil si illisible.
readLetter = function(i)
	local ok, _, _, sender, subject, money, _, _, itemCount = pcall(_G.GetInboxHeaderInfo, i)
	if not ok then return nil end
	local lt = { sender = safe(sender), subject = safe(subject), money = safe(money) or 0, items = {} }
	if (safe(itemCount) or 0) > 0 then
		for a = 1, MAX_ATTACH_IN do
			local okItem, _, rawId, _, count = pcall(_G.GetInboxItem, i, a)
			local id = okItem and safe(rawId) or nil
			if id then add(lt.items, id, safe(count) or 1) end
		end
	end
	return lt
end

local function sameLetter(a, b) return a and b and a.sender == b.sender and a.subject == b.subject end

local taking = {} -- [i] = { lt, hydre, tok } : lettre dont on prend le contenu, relue 1,5 s après

-- Ce qui a quitté la lettre i depuis la première prise : noté au journal.
local function settle(i)
	local p = taking[i]
	taking[i] = nil
	if not p then return end
	local now = Mail.open and readLetter(i) or nil
	local still = sameLetter(now, p.lt) and now or nil
	seen[i] = now -- ce qui est pris ne doit plus revenir par l'ancien relevé
	local got = {}
	for id, n in pairs(p.lt.items) do
		local left = still and (still.items[id] or 0) or 0
		if n > left then got[id] = n - left end
	end
	local money = math.max(0, p.lt.money - (still and still.money or 0))
	if next(got) == nil and money <= 0 then return end
	local c, key = findChar(p.lt.sender)
	Mail:AddLog({ dir = "in", from = key, fromName = c and (c.fullName or c.name) or p.lt.sender or "?",
		to = Data.key, toName = myName(), items = itemList(got), money = money, hydre = p.hydre })
end

-- Prise dans la lettre i (après l'appel du jeu : la lettre n'a pas encore changé). Le relevé de la boîte complète
-- ce que le jeu aurait déjà retiré.
local function onTake(i)
	i = tonumber(safe(i))
	if not i then return end
	local lt = readLetter(i)
	if not lt then return end
	local before = seen[i]
	if sameLetter(before, lt) then
		lt.money = math.max(lt.money, before.money)
		for id, n in pairs(before.items) do
			if n > (lt.items[id] or 0) then lt.items[id] = n end
		end
	end
	local p = taking[i]
	if p and not sameLetter(p.lt, lt) then
		settle(i) -- une autre lettre a pris cette place : la précédente est vidée
		p = nil
	end
	if not p then
		p = { lt = lt, hydre = Mail.byHydre or nil }
		taking[i] = p
	end
	local tok = {}
	p.tok = tok
	Hydre:After(1.5, function()
		if taking[i] and taking[i].tok == tok then settle(i) end
	end)
end

for _, name in ipairs({ "TakeInboxItem", "TakeInboxMoney", "AutoLootMailItem" }) do
	if type(_G[name]) == "function" then _G.hooksecurefunc(name, onTake) end
end

---------------------------------------------------------------------------
-- Évènements
---------------------------------------------------------------------------
local function on(event, fn)
	local util = _G.C_EventUtils
	if util and util.IsEventValid and not util.IsEventValid(event) then return end
	local ok, err = pcall(Hydre.On, Hydre, event, OWNER, fn)
	if not ok and Hydre.db and Hydre.db.dev then Hydre:Print(tostring(err)) end
end

local function opened()
	Mail.open = true
	request()
end

local function closed()
	if Mail.open then Mail:Scan() end -- dernier état, encore lisible à cet instant
	Mail.open = false
	-- prises en attente : notées telles quelles (la boîte ne se relit plus)
	for i in pairs(taking) do settle(i) end
end

local MAILBOX = _G.Enum and _G.Enum.PlayerInteractionType and _G.Enum.PlayerInteractionType.MailInfo

Hydre:On("HYDRE_READY", OWNER, function()
	on("MAIL_SHOW", opened)
	on("MAIL_CLOSED", closed)
	on("MAIL_INBOX_UPDATE", function() if Mail.open then request() end end)
	on("MAIL_SEND_SUCCESS", sent)
	on("MAIL_FAILED", function() outgoing, logOut = nil, nil end)
	if MAILBOX then
		on("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind) if kind == MAILBOX then opened() end end)
		on("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(kind) if kind == MAILBOX then closed() end end)
	end
end)

---------------------------------------------------------------------------
-- Résumé pour /hydre donnees : « courrier 3 lettres · 12 po · expire dans 4 j »
---------------------------------------------------------------------------
function Mail:SummaryText(c)
	local m = c and c.mail
	if not (m and m.letters and m.letters > 0) then return nil end
	local text = L.MAIL_LETTERS:format(m.letters)
	if m.money and m.money > 0 then text = text .. " · " .. Hydre:FormatMoney(m.money) end
	if m.expires then
		local left = m.expires - time()
		text = text .. " · " .. (left > 0 and L.MAIL_EXPIRES:format(Hydre:FormatDuration(left)) or L.MAIL_EXPIRED)
	end
	return text
end
