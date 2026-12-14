-- Hydre : données du compte, sacs, banque et objets portés (sous-étape 1.2).
-- Relevé en quantités par objet et par endroit, sans l'emplacement exact. Pas de banque de compte sur Forever.
--
-- Dans la fiche du perso (Core/Data.lua) :
--   inv   = { bags = { [itemID] = quantité }, bank = { ... }, worn = { ... }, mail = { ... } (Core/DataMail.lua) }
--          (worn : objets portés et sacs équipés ; les sacs posés en banque comptent dans bank)
--   slots = { bags = { free = n, total = n }, bank = { free = n, total = n } }
--   bankAt = time() du dernier relevé de la banque (nil : jamais ouverte avec Hydre)
-- Noms des objets, pour la recherche : HydreDB.itemNames[itemID] = nom (lu dans le lien de l'objet).
-- Messages : HYDRE_DATA_CHANGED (clé du perso, "bags" / "bank" / "worn")
--
-- Les sacs et l'équipement sont relus à la connexion et à chaque changement. La banque ne se lit que lorsqu'elle est
-- ouverte : relue à l'ouverture et à chaque changement tant qu'elle l'est ; le reste du temps, le dernier relevé reste.
local Hydre = _G.Hydre
local L = Hydre.L
local Data = Hydre.Data

local C_Container = _G.C_Container
local GetInventoryItemID = _G.GetInventoryItemID
local GetInventoryItemLink = _G.GetInventoryItemLink
local time = _G.time

local OWNER = "Hydre.DataInventory"

-- Numéros des conteneurs : ceux du jeu (Enum.BagIndex) quand il les donne, sinon les valeurs classiques.
local BagIndex = (_G.Enum and _G.Enum.BagIndex) or {}
local NUM_BAGS = _G.NUM_BAG_SLOTS or 4
local NUM_BANK_BAGS = _G.NUM_BANKBAGSLOTS or 6
local BACKPACK = BagIndex.Backpack or _G.BACKPACK_CONTAINER or 0
local BANK = BagIndex.Bank or _G.BANK_CONTAINER or -1
local FIRST_WORN = _G.INVSLOT_FIRST_EQUIPPED or 1
local LAST_WORN = _G.INVSLOT_LAST_EQUIPPED or 19

-- sacs portés : sac à dos, 4 sacs, sac de composants s'il existe
local BAGS = {}
for bag = BACKPACK, BACKPACK + NUM_BAGS do BAGS[#BAGS + 1] = bag end
if BagIndex.ReagentBag then BAGS[#BAGS + 1] = BagIndex.ReagentBag end

-- banque : les onglets de banque des clients récents (Forever : CharacterBankTab_1 = 6, 7, 8... ; le premier est la
-- banque de base), ou, sur un client sans onglets, les cases de base (-1) et les anciens sacs de banque. Le sac de composants (ReagentBag = 5 sur Forever) est
-- porté : jamais compté en banque (0.5.10 ; avant, il l'était, et les onglets étaient lus deux fois).
local BANK_TABS = {}
for i = 1, 8 do
	local tab = BagIndex["CharacterBankTab_" .. i]
	if tab then BANK_TABS[#BANK_TABS + 1] = tab end
end
local BANK_BAGS = {}
if #BANK_TABS == 0 then
	-- BankBag_1 : absent des clients récents (onglets de banque), d'où le repli
	---@diagnostic disable-next-line: undefined-field
	local firstBankBag = BagIndex.BankBag_1 or (BACKPACK + NUM_BAGS + 1)
	for i = 0, NUM_BANK_BAGS - 1 do
		local bag = firstBankBag + i
		if bag ~= BagIndex.ReagentBag then BANK_BAGS[#BANK_BAGS + 1] = bag end
	end
end

local Inv = {}
Hydre.Inventory = Inv
Inv.bankOpen = false

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function changed(part)
	Hydre:Fire("HYDRE_DATA_CHANGED", Data.key, part)
end

-- « |cff...|Hitem:...|h[Nom]|h|r » » « Nom »
local function nameFromLink(link)
	return type(link) == "string" and link:match("|h%[(.-)%]|h") or nil
end

local function rememberName(id, link)
	if not id then return end
	local names = Hydre.db.itemNames
	if names[id] then return end
	local name = nameFromLink(link)
	if not name and _G.C_Item and _G.C_Item.GetItemNameByID then
		name = safe(_G.C_Item.GetItemNameByID(id))
	end
	if name and name ~= "" then names[id] = name end
end

local function add(counts, id, n)
	if id and n and n > 0 then counts[id] = (counts[id] or 0) + n end
end

-- Contenu d'un conteneur ajouté à counts (et les objets liés à bound, s'il est donné) ; rend (places libres,
-- places en tout).
local function readContainer(bag, counts, bound)
	local total = safe(C_Container.GetContainerNumSlots(bag)) or 0
	local free = 0
	for slot = 1, total do
		local ok, result = pcall(C_Container.GetContainerItemInfo, bag, slot)
		local info = ok and type(result) == "table" and result or nil
		local id = info and safe(info.itemID)
		if info and id then
			add(counts, id, safe(info.stackCount) or 1)
			if bound and safe(info.isBound) then add(bound, id, safe(info.stackCount) or 1) end
			rememberName(id, safe(info.hyperlink))
		else
			free = free + 1
		end
	end
	return free, total
end

-- Le sac équipé dans l'emplacement d'un conteneur (1 à 4, banque 5 à 11) ajouté à counts.
local function readBagItem(bag, counts)
	if not C_Container.ContainerIDToInventoryID then return end
	local ok, invSlot = pcall(C_Container.ContainerIDToInventoryID, bag)
	if not (ok and invSlot) then return end
	local id = safe(GetInventoryItemID("player", invSlot))
	if id then
		add(counts, id, 1)
		rememberName(id, safe(GetInventoryItemLink("player", invSlot)))
	end
end

local function ensure(c)
	c.inv = c.inv or {}
	c.slots = c.slots or {}
end

---------------------------------------------------------------------------
-- Relevés
---------------------------------------------------------------------------
function Inv:ScanBags()
	local c = Data:Current()
	if not c then return end
	ensure(c)
	local counts, bound, free, total = {}, {}, 0, 0
	for _, bag in ipairs(BAGS) do
		local f, t = readContainer(bag, counts, bound)
		free, total = free + f, total + t
	end
	if total == 0 then return end -- sacs pas encore chargés : on garde l'ancien relevé
	c.inv.bags = counts
	-- objets liés (ne s'envoient pas) : bound = { bags = {[id] = n}, bank = {...} } (0.7.27)
	c.inv.bound = c.inv.bound or {}
	c.inv.bound.bags = bound
	c.slots.bags = { free = free, total = total }
	changed("bags")
end

function Inv:ScanWorn()
	local c = Data:Current()
	if not c then return end
	ensure(c)
	local counts = {}
	for slot = FIRST_WORN, LAST_WORN do
		local id = safe(GetInventoryItemID("player", slot))
		if id then
			add(counts, id, 1)
			rememberName(id, safe(GetInventoryItemLink("player", slot)))
		end
	end
	for bag = BACKPACK + 1, BACKPACK + NUM_BAGS do readBagItem(bag, counts) end
	-- sac de composants équipé, compté comme les autres sacs portés (0.7.114 : avant, il était oublié)
	local rb = BagIndex.ReagentBag
	if rb and (rb < BACKPACK + 1 or rb > BACKPACK + NUM_BAGS) then readBagItem(rb, counts) end
	c.inv.worn = counts
	changed("worn")
end

function Inv:ScanBank()
	if not self.bankOpen then return end
	local c = Data:Current()
	if not c then return end
	ensure(c)
	local counts, bound = {}, {}
	-- avec des onglets (Forever), la banque n'est faite que d'eux : le premier onglet est la banque de base ; le
	-- conteneur -1 (32 cases) que le jeu annonce encore n'existe plus (vérifié par le joueur, 0.5.20)
	local free, total = 0, 0
	if #BANK_TABS == 0 then free, total = readContainer(BANK, counts, bound) end
	for _, bag in ipairs(BANK_BAGS) do
		local f, t = readContainer(bag, counts, bound)
		free, total = free + f, total + t
		readBagItem(bag, counts)
	end
	for _, tab in ipairs(BANK_TABS) do
		local f, t = readContainer(tab, counts, bound)
		free, total = free + f, total + t
	end
	if total == 0 then return end -- banque pas lisible : on garde l'ancien relevé
	c.inv.bank = counts
	c.inv.bound = c.inv.bound or {}
	c.inv.bound.bank = bound
	c.slots.bank = { free = free, total = total }
	c.bankAt = time()
	changed("bank")
end

-- Regroupe les relevés demandés dans la même image (plusieurs évènements arrivent souvent ensemble).
local pending, queued = {}, false
local function request(what)
	pending[what] = true
	if queued then return end
	queued = true
	Hydre:After(0.2, function()
		queued = false
		local todo = pending
		pending = {}
		if todo.bags then Inv:ScanBags() end
		if todo.worn then Inv:ScanWorn() end
		if todo.bank then Inv:ScanBank() end
	end)
end

---------------------------------------------------------------------------
-- Évènements
---------------------------------------------------------------------------
-- Un évènement absent de ce client n'est pas inscrit (sinon erreur à l'inscription).
local function on(event, fn)
	local util = _G.C_EventUtils
	if util and util.IsEventValid and not util.IsEventValid(event) then return end
	local ok, err = pcall(Hydre.On, Hydre, event, OWNER, fn)
	if not ok and Hydre.db and Hydre.db.dev then Hydre:Print(tostring(err)) end
end

local function bankOpened()
	Inv.bankOpen = true
	request("bank")
	request("bags")
end

local function bankClosed()
	if Inv.bankOpen then Inv:ScanBank() end -- dernier état, encore lisible à cet instant
	Inv.bankOpen = false
end

local BANKER = _G.Enum and _G.Enum.PlayerInteractionType and _G.Enum.PlayerInteractionType.Banker

Hydre:On("HYDRE_READY", OWNER, function()
	request("bags")
	request("worn")
	-- au tout début, les sacs ne sont pas toujours prêts : second relevé un peu plus tard
	Hydre:After(3, function()
		request("bags")
		request("worn")
	end)

	on("BAG_UPDATE_DELAYED", function()
		request("bags")
		if Inv.bankOpen then request("bank") end
	end)
	on("PLAYER_EQUIPMENT_CHANGED", function() request("worn") end)
	on("PLAYERBANKSLOTS_CHANGED", function() request("bank") end)
	on("PLAYERBANKBAGSLOTS_CHANGED", function() request("bank") end)
	on("BANKFRAME_OPENED", bankOpened)
	on("BANKFRAME_CLOSED", bankClosed)
	if BANKER then
		on("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind) if kind == BANKER then bankOpened() end end)
		on("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(kind) if kind == BANKER then bankClosed() end end)
	end
end)

---------------------------------------------------------------------------
-- Lecture (pour les modules)
---------------------------------------------------------------------------
Inv.PLACES = { "bags", "bank", "worn", "mail" } -- mail : rempli par Core/DataMail.lua

-- Retient le nom d'un objet pour la recherche (lien de l'objet, sinon nom donné par le jeu).
-- Conteneurs de la banque : cases de base, puis onglets (ou anciens sacs de banque) ; et le sac de composants porté.
function Inv:BankContainers()
	local list = #BANK_TABS == 0 and { BANK } or {}
	for _, b in ipairs(BANK_TABS) do list[#list + 1] = b end
	for _, b in ipairs(BANK_BAGS) do list[#list + 1] = b end
	return list
end

function Inv:BagContainers()
	local list = {}
	for _, b in ipairs(BAGS) do list[#list + 1] = b end
	return list
end

function Inv:RememberName(id, link)
	rememberName(id, link)
end

-- Quantité d'un objet chez un perso : total, { bags = n, bank = n, worn = n }
function Inv:Count(c, id)
	local by, total = {}, 0
	local inv = c and c.inv
	if inv then
		for _, place in ipairs(self.PLACES) do
			local n = inv[place] and inv[place][id]
			if n then
				by[place] = n
				total = total + n
			end
		end
	end
	return total, by
end

-- Texte de comparaison : minuscules et sans accents (« Étoffe » et « etoffe » se trouvent l'un l'autre).
-- string.lower ne connaît pas les lettres accentuées (UTF-8) : elles sont ramenées à leur lettre de base.
local PLAIN = {}
for letters, base in pairs({
	["àâäáãå" .. "ÀÂÄÁÃÅ"] = "a", ["çÇ"] = "c", ["éèêë" .. "ÉÈÊË"] = "e", ["îïíì" .. "ÎÏÍÌ"] = "i",
	["ñÑ"] = "n", ["ôöóòõ" .. "ÔÖÓÒÕ"] = "o", ["ùûüú" .. "ÙÛÜÚ"] = "u", ["ÿýŸÝ"] = "y",
	["œŒ"] = "oe", ["æÆ"] = "ae",
}) do
	for ch in letters:gmatch("[\192-\223][\128-\191]") do PLAIN[ch] = base end
end

local function plain(text)
	return (text:gsub("[\192-\223][\128-\191]", PLAIN):lower())
end
Inv.Plain = plain

-- Objets dont le nom contient le texte (sans tenir compte des majuscules ni des accents), triés par nom.
function Inv:Find(text, limit)
	text = plain(text or "")
	local found = {}
	if text == "" then return found end
	for id, name in pairs(Hydre.db.itemNames) do
		if plain(name):find(text, 1, true) then found[#found + 1] = id end
	end
	local names = Hydre.db.itemNames
	table.sort(found, function(a, b) return names[a] < names[b] end)
	if limit and #found > limit then
		for i = #found, limit + 1, -1 do found[i] = nil end
	end
	return found
end

---------------------------------------------------------------------------
-- /hydre objet <nom> : combien, chez qui et où (pour vérifier le relevé)
---------------------------------------------------------------------------
local MAX_RESULTS = 10

function Inv:PrintSearch(text)
	text = (text or ""):match("^%s*(.-)%s*$")
	if text == "" then
		Hydre:Print(L.ITEM_USAGE)
		return
	end
	local ids
	-- objet glissé dans le chat (Maj-clic) : on cherche cet objet précis, par son numéro
	local linkId = tonumber(text:match("|Hitem:(%d+)"))
	if linkId then
		rememberName(linkId, text)
		ids = { linkId }
		if not Hydre.db.itemNames[linkId] then Hydre.db.itemNames[linkId] = nameFromLink(text) or tostring(linkId) end
	else
		ids = self:Find((text:gsub("[%[%]]", "")), MAX_RESULTS + 1)
	end
	if #ids == 0 then
		Hydre:Print(L.ITEM_NONE, text)
		return
	end
	local T = Hydre.Theme
	for i, id in ipairs(ids) do
		if i > MAX_RESULTS then
			Hydre:Print(L.ITEM_MORE, MAX_RESULTS)
			break
		end
		local parts, sum = {}, 0
		for _, c in ipairs(Data:Chars()) do
			local total, by = self:Count(c, id)
			if total > 0 then
				sum = sum + total
				local where = {}
				for _, place in ipairs(self.PLACES) do
					if by[place] then where[#where + 1] = L["PLACE_" .. place:upper()]:format(by[place]) end
				end
				parts[#parts + 1] = T:Wrap(Data:DisplayName(c), c.class or "text") .. " " .. table.concat(where, ", ")
			end
		end
		local name = Hydre.db.itemNames[id]
		if sum == 0 then
			Hydre:Print(L.ITEM_LINE_NONE, name)
		else
			Hydre:Print(L.ITEM_LINE, name, sum, table.concat(parts, " · "))
		end
	end
end

-- Places libres pour /hydre donnees : « sacs 12 / 80 libres · banque 20 / 28 » (banque seulement si relevée)
function Inv:SlotsText(c)
	local s = c and c.slots
	if not (s and s.bags) then return nil end
	local text = L.SLOTS_BAGS:format(s.bags.free, s.bags.total)
	if s.bank then text = text .. " · " .. L.SLOTS_BANK:format(s.bank.free, s.bank.total) end
	return text
end
