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
-- Messages : HYDRE_DATA_CHANGED (clé du perso, "mail")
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
	for i = 1, shown do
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

local function onSendMail(recipient)
	outgoing = nil
	local c, key = findChar(safe(recipient))
	if not c then return end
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
	outgoing = { key = key, items = items, money = safe(_G.GetSendMailMoney()) or 0 }
end

-- après l'appel du jeu (hooksecurefunc : la fonction du jeu n'est pas remplacée)
if _G.SendMail then
	_G.hooksecurefunc("SendMail", onSendMail)
elseif _G.C_Mail and _G.C_Mail.SendMail then
	_G.hooksecurefunc(_G.C_Mail, "SendMail", onSendMail)
end

local function sent()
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
end

local MAILBOX = _G.Enum and _G.Enum.PlayerInteractionType and _G.Enum.PlayerInteractionType.MailInfo

Hydre:On("HYDRE_READY", OWNER, function()
	on("MAIL_SHOW", opened)
	on("MAIL_CLOSED", closed)
	on("MAIL_INBOX_UPDATE", function() if Mail.open then request() end end)
	on("MAIL_SEND_SUCCESS", sent)
	on("MAIL_FAILED", function() outgoing = nil end)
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
	if m.money and m.money > 0 then text = text .. " · " .. Hydre:FormatMoneyText(m.money) end
	if m.expires then
		local left = m.expires - time()
		text = text .. " · " .. (left > 0 and L.MAIL_EXPIRES:format(Hydre:FormatDuration(left)) or L.MAIL_EXPIRED)
	end
	return text
end
