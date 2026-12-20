-- Hydre : lien avec Auctionator (0.7.149), s'il est installé. Hydre n'en dépend jamais : sans lui, Available() est faux
-- et rien ne s'affiche. Seules ses fonctions publiques (Auctionator.API.v1) sont appelées, en jeu ; rien de copié.
-- Essai /hydre auctionator : prix lus (dernier relevé d'Auctionator), liste d'achat créée avec les quantités ;
-- CreateShoppingList sur un nom existant remplace la liste.
local Hydre = _G.Hydre
local L = Hydre.L

local AH = {}
Hydre.AH = AH

local ME = "Hydre" -- nom donné à Auctionator à chaque appel

local function api()
	local A = _G.Auctionator
	local v1 = type(A) == "table" and type(A.API) == "table" and A.API.v1
	return type(v1) == "table" and v1 or nil
end

function AH:Available()
	local a = api()
	return a ~= nil and type(a.GetAuctionPriceByItemID) == "function" and type(a.CreateShoppingList) == "function"
end

-- Prix d'un objet à l'hôtel des ventes (cuivre, dernier relevé d'Auctionator), ou nil.
function AH:Price(id)
	local a = api()
	if not (a and id) then return nil end
	local ok, p = pcall(a.GetAuctionPriceByItemID, ME, id)
	if ok and type(p) == "number" and not (_G.issecretvalue and _G.issecretvalue(p)) then return p end
	return nil
end

-- Par le lien de l'objet (un objet « de l'ours » a le même numéro que ses variantes), sinon par son numéro : prix à
-- l'hôtel des ventes, et valeur moyenne une fois désenchanté (Auctionator tient compte des chances de chaque
-- résultat ; relevé /hydre deprix, 0.7.171). nil si inconnu.
local function byLink(nameLink, nameId, link, id)
	local a = api()
	if not a then return nil end
	for _, q in ipairs({ { nameLink, link or false }, { nameId, id or false } }) do
		if q[2] and type(a[q[1]]) == "function" then
			local ok, p = pcall(a[q[1]], ME, q[2])
			if ok and type(p) == "number" and not (_G.issecretvalue and _G.issecretvalue(p)) and p > 0 then return p end
		end
	end
	return nil
end

function AH:LinkPrice(link, id)
	return byLink("GetAuctionPriceByItemLink", "GetAuctionPriceByItemID", link, id)
end

function AH:DisenchantPrice(link, id)
	return byLink("GetDisenchantPriceByItemLink", "GetDisenchantPriceByItemID", link, id)
end

-- Âge du prix d'un objet, en jours (dernier relevé d'Auctionator), ou nil.
function AH:Age(id)
	local a = api()
	if not (a and id and type(a.GetAuctionAgeByItemID) == "function") then return nil end
	local ok, d = pcall(a.GetAuctionAgeByItemID, ME, id)
	if ok and type(d) == "number" and not (_G.issecretvalue and _G.issecretvalue(d)) then return d end
	return nil
end

-- Recherches d'une liste : entries = { { id, name, n, exact } } ; nameOf(id) » nom connu ou nil.
-- Rend { { searchString, isExact, quantity } } (objets sans nom ni quantité laissés de côté) et le nombre d'objets
-- dont le nom manque encore.
function AH:Terms(entries, nameOf)
	local terms, missing = {}, 0
	for _, e in ipairs(entries) do
		local name = e.name or (e.id and nameOf(e.id))
		if (e.n or 0) > 0 then
			if type(name) == "string" and name ~= "" then
				terms[#terms + 1] = { searchString = name, isExact = e.exact ~= false, quantity = e.n }
			else
				missing = missing + 1
			end
		end
	end
	return terms, missing
end

local function itemName(id)
	local ok, n = pcall(_G.C_Item.GetItemNameByID, id)
	if ok and type(n) == "string" and not (_G.issecretvalue and _G.issecretvalue(n)) then return n end
	return Hydre.db.itemNames and Hydre.db.itemNames[id] or nil
end

-- Crée (ou remplace) la liste d'achat listName dans Auctionator. Les noms d'objets pas encore connus du jeu sont
-- demandés, puis la liste est faite un peu plus tard (une seule fois).
function AH:SetList(listName, entries, retried)
	local a = api()
	if not a then return false end
	local terms, missing = self:Terms(entries, itemName)
	if missing > 0 and not retried then
		for _, e in ipairs(entries) do
			if e.id and not e.name then pcall(_G.C_Item.RequestLoadItemDataByID, e.id) end
		end
		Hydre:After(1.5, function() AH:SetList(listName, entries, true) end)
		return true
	end
	local strings = {}
	for _, t in ipairs(terms) do
		local ok, s = pcall(a.ConvertToSearchString, ME, t)
		if ok and type(s) == "string" then strings[#strings + 1] = s end
	end
	local ok = pcall(a.CreateShoppingList, ME, listName, strings)
	if ok then
		Hydre:Print(L.AH_LIST_DONE, listName, #strings)
	else
		Hydre:Print(L.AH_LIST_FAILED)
	end
	return ok
end
