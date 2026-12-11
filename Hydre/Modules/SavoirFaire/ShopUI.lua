-- Hydre, module Savoir-faire : liste d'achat (4.3b). Maquette validée : docs/maquette-metiers-achats.png.
-- La liste se crée dans le panneau « monter le métier » (onglet Composants, icône panier). Chez un marchand qui vend
-- au moins un objet de la liste, un panneau d'Hydre se colle à droite de la fenêtre du marchand (jamais dedans) :
-- ce que ce marchand vend, ce qu'il ne vend pas (et qui le vend, si Hydre l'a vu), total, or, place dans les sacs,
-- « Tout acheter » (seulement si l'or et la place suffisent).
-- Hydre relève aussi les prix des marchands (objets en vente sans limite, payés en or) : db.vendor, utilisés par le
-- plan pour choisir les recettes les moins chères.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local P = Hydre.SavoirFaire
local UI = {}
P.ShopUI = UI

local W = 380
local module, panel
local open, buying = false, false

function UI:SetModule(m) module = m end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function itemName(id)
	local name = Hydre.db.itemNames and Hydre.db.itemNames[id]
	if name then return name end
	local ok, n = call(_G.C_Item and _G.C_Item.GetItemNameByID, id)
	n = ok and safe(n)
	return type(n) == "string" and n or "?"
end

local function itemIcon(id)
	local ok, icon = call(_G.C_Item and _G.C_Item.GetItemIconByID, id)
	return ok and safe(icon) or nil
end

local function maxStack(id)
	local ok, n = call(_G.C_Item and _G.C_Item.GetItemMaxStackCountByID, id)
	n = ok and safe(n)
	return type(n) == "number" and n > 0 and n or 20
end

---------------------------------------------------------------------------
-- Marchand : lecture et relevé des prix
---------------------------------------------------------------------------
-- { [itemID] = { index, price (à l'unité), stack (vendu par lot de), icon } } pour la fenêtre ouverte.
local function readMerchant()
	local MF = _G.C_MerchantFrame
	local okN, n = call(_G.GetMerchantNumItems)
	n = okN and safe(n) or 0
	local out = {}
	for i = 1, n do
		local ok, info = call(MF and MF.GetItemInfo, i)
		info = ok and type(info) == "table" and info or nil
		local okI, id = call(_G.GetMerchantItemID, i)
		id = okI and safe(id) or nil
		local price = info and safe(info.price)
		local stack = info and safe(info.stackCount) or 1
		local avail = info and safe(info.numAvailable)
		local ext = info and (safe(info.hasExtendedCost) or safe(info.extendedCost))
		if type(id) == "number" and type(price) == "number" and price > 0 and not ext and (avail == nil or avail < 0) then
			out[id] = { index = i, price = price / math.max(1, stack), stack = math.max(1, stack), icon = info and safe(info.texture) }
		end
	end
	return out
end

local function record(items)
	local db = module.db
	db.vendor = db.vendor or {}
	local okW, who = call(_G.UnitName, "npc")
	who = okW and safe(who) or nil
	local okZ, zone = call(_G.GetZoneText)
	zone = okZ and safe(zone) or nil
	for id, it in pairs(items) do
		db.vendor[id] = { price = it.price, who = type(who) == "string" and who or nil,
			zone = type(zone) == "string" and zone ~= "" and zone or nil }
	end
end

---------------------------------------------------------------------------
-- Liste d'achat
---------------------------------------------------------------------------
-- buy : { { id, n } } (onglet Composants) ; key, prof : pour qui.
function UI:MakeList(key, prof, buy)
	local items, n = {}, 0
	for _, b in ipairs(buy) do
		if b.n > 0 then
			items[b.id] = b.n
			n = n + 1
		end
	end
	module.db.shop = n > 0 and { key = key, prof = prof, items = items } or nil
	if n > 0 then
		Hydre:Print(L.SF_SHOP_MADE, n)
	else
		Hydre:Print(L.SF_SHOP_EMPTY)
	end
	self:Refresh()
end

-- Besoin d'or de la liste d'achat (0.7.35, centraliser l'or de Rangement) : ce qu'elle coûte chez les marchands
-- relevés, pour le perso à qui elle est. Rend une entrée de Hydre:GoldNeeds ou nil.
function UI:GoldNeed(key)
	local shop = module and module.db.shop
	if not (shop and shop.items and shop.key == key) then return nil end
	local list, cost = {}, 0
	for id, n in pairs(shop.items) do
		local v = P.Plan:Vendor(module.db, id)
		if v and v.price then
			local price = math.ceil(v.price * n - 1e-6)
			list[#list + 1] = { L.SF_GOLD_ITEM:format(itemName(id), n), price, name = itemName(id) }
			cost = cost + price
		end
	end
	if cost <= 0 then return nil end
	table.sort(list, function(a, b) return a.name < b.name end)
	local names = {}
	for i = 1, math.min(2, #list) do names[i] = list[i].name end
	local title = (shop.prof or "?") .. " : " .. table.concat(names, ", ")
	if #list > 2 then title = title .. " " .. L.SF_GOLD_MORE:format(#list - 2) end
	return { source = L.SF_GOLD_SOURCE, title = title, n = cost, tipTitle = L.SF_GOLD_TIP:format(shop.prof or "?"),
		tipNote = L.SF_GOLD_NOTE, detail = list }
end

local function freeSlots()
	local free = 0
	for bag = 0, 4 do
		local ok, n = call(_G.C_Container and _G.C_Container.GetContainerNumFreeSlots, bag)
		n = ok and safe(n)
		if type(n) == "number" then free = free + n end
	end
	return free
end

---------------------------------------------------------------------------
-- Panneau
---------------------------------------------------------------------------
local function row(list, i, parent)
	local r = list[i]
	if r then return r end
	r = CreateFrame("Frame", nil, parent)
	r:SetHeight(22)
	r.icon = Widgets:ClassIcon(r, 15)
	r.icon:SetPoint("TOPLEFT", 0, -2)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 23, -2)
	r.name:SetWidth(170)
	r.n = Widgets:Text(r, "text", "text2")
	r.n:SetPoint("TOPRIGHT", r, "TOPLEFT", 236, -2)
	r.price = Widgets:Text(r, "text", "text")
	r.price:SetPoint("TOPRIGHT", 0, -2)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 23, -20)
	r.sub:SetWidth(W - 28 - 23)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.id then Widgets:ShowGameTip(self, "item", self.id, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	list[i] = r
	return r
end

local function build()
	panel = CreateFrame("Frame", "HydreShopPanel", _G.UIParent)
	panel:SetSize(W, 300)
	panel:SetFrameStrata("HIGH")
	panel:SetClampedToScreen(true)
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(panel, "line2")
	local logo = panel:CreateTexture(nil, "ARTWORK")
	T:SetLogo(logo, "logo32")
	logo:SetSize(20, 20)
	logo:SetPoint("TOPLEFT", 14, -13)
	local title = Widgets:Label(panel, L.SF_SHOP_TITLE)
	title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
	panel.who = Widgets:Text(panel, "text", "text")
	panel.who:SetPoint("TOPLEFT", 14, -46)
	panel.clear = CreateFrame("Button", nil, panel)
	panel.clear.text = Widgets:Text(panel.clear, "small", "text3", L.SF_SHOP_CLEAR)
	panel.clear.text:SetPoint("RIGHT")
	panel.clear:SetSize(math.ceil(panel.clear.text:GetStringWidth()) + 4, 16)
	panel.clear:SetPoint("TOPRIGHT", -14, -46)
	panel.clear:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("white")) end)
	panel.clear:SetScript("OnLeave", function(self) self.text:SetTextColor(T:RGB("text3")) end)
	panel.clear:SetScript("OnClick", function()
		module.db.shop = nil
		UI:Refresh()
	end)
	local l1 = Widgets:Line(panel, "line")
	l1:SetPoint("TOPLEFT", 14, -66)
	l1:SetPoint("TOPRIGHT", -14, -66)
	panel.hereLabel = Widgets:Label(panel, L.SF_SHOP_HERE)
	panel.hereLine = Widgets:Line(panel, "line")
	panel.elseLabel = Widgets:Label(panel, L.SF_SHOP_ELSEWHERE)
	panel.elseLine = Widgets:Line(panel, "line")
	panel.here, panel.other = {}, {}
	panel.sep = Widgets:Line(panel, "line")
	panel.totalLabel = Widgets:Label(panel, L.SF_SHOP_TOTAL)
	panel.total = Widgets:Text(panel, "text", "text")
	panel.goldLabel = Widgets:Label(panel, L.PROG_PANEL_GOLD)
	panel.gold = Widgets:Text(panel, "text", "text2")
	panel.spaceLabel = Widgets:Label(panel, L.SF_SHOP_SPACE)
	panel.space = Widgets:Text(panel, "text", "text2")
	panel.buy = Widgets:Button(panel, L.SF_SHOP_BUY, true, function() UI:BuyAll() end)
	panel.buy:HookScript("OnEnter", function(self)
		if self.why then Widgets:ShowTooltip(self, L.SF_SHOP_BUY, self.why) end
	end)
	panel.buy:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
end

-- Ce que montre le panneau : { here = { { id, n, index, price, stack, cost } }, other = { { id, n } }, cost, slots }
local function content()
	local shop = module.db.shop
	if not (shop and shop.items) then return nil end
	-- la liste est à un perso (celui dont on monte le métier) : rien chez le marchand pour un autre (0.7.64)
	if shop.key and shop.key ~= Data:Key() then return nil end
	local sold = readMerchant()
	local out = { here = {}, other = {}, cost = 0, slots = 0 }
	for id, n in pairs(shop.items) do
		local s = sold[id]
		if s then
			-- vendu par lot : des lots entiers, qui coûtent et prennent de la place (0.7.100)
			local got, cost = P.Plan:LotBuy(s.price, s.stack, n)
			out.here[#out.here + 1] = { id = id, n = n, index = s.index, price = s.price, stack = s.stack, cost = cost }
			out.cost = out.cost + cost
			out.slots = out.slots + math.ceil(got / maxStack(id))
		else
			out.other[#out.other + 1] = { id = id, n = n }
		end
	end
	local byName = function(a, b) return itemName(a.id) < itemName(b.id) end
	table.sort(out.here, byName)
	table.sort(out.other, byName)
	return out
end

function UI:Refresh()
	if not open then return self:Hide() end
	local data = content()
	if not (data and #data.here > 0) then return self:Hide() end
	if not panel then build() end
	local shop = module.db.shop or {}
	local c = Hydre.db.chars[shop.key or ""]
	panel.who:SetText((shop.prof or "?") .. " · " .. Data:DisplayName(c))
	local y = 84
	local function section(label, line, list, rows, here)
		for _, r in ipairs(rows) do r:Hide() end
		label:SetShown(#list > 0)
		line:SetShown(#list > 0)
		if #list == 0 then return end
		label:ClearAllPoints()
		label:SetPoint("TOPLEFT", 14, -y)
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", 14, -(y + 14))
		line:SetPoint("TOPRIGHT", -14, -(y + 14))
		y = y + 24
		for i, it in ipairs(list) do
			if i > 10 then break end
			local r = row(rows, i, panel)
			local v = P.Plan:Vendor(module.db, it.id)
			r.id = it.id
			r.icon:SetItem(itemIcon(it.id), here and "text2" or "line2")
			r.name:SetText(itemName(it.id))
			r.name:SetTextColor(T:RGB(here and "text" or "text3"))
			r.n:SetText("×" .. it.n)
			r.n:SetTextColor(T:RGB(here and "text2" or "text3"))
			r.price:SetText(here and Hydre:FormatMoney(it.cost) or "")
			local sub = not here and v and v.who and L.SF_SHOP_SOLD_BY:format(v.who, v.zone or "?") or ""
			r.sub:SetText(sub)
			r:SetHeight(sub ~= "" and 38 or 22)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 14, -y)
			r:SetPoint("TOPRIGHT", -14, -y)
			r:Show()
			y = y + r:GetHeight() + 4
		end
		y = y + 12
	end
	section(panel.hereLabel, panel.hereLine, data.here, panel.here, true)
	section(panel.elseLabel, panel.elseLine, data.other, panel.other, false)
	panel.sep:ClearAllPoints()
	panel.sep:SetPoint("TOPLEFT", 14, -y)
	panel.sep:SetPoint("TOPRIGHT", -14, -y)
	local gold = _G.GetMoney and _G.GetMoney() or 0
	local free = freeSlots()
	local lines = {
		{ panel.totalLabel, panel.total, Hydre:FormatMoney(data.cost) },
		{ panel.goldLabel, panel.gold, Hydre:FormatMoney(gold) },
		{ panel.spaceLabel, panel.space, L.SF_SHOP_SLOTS:format(data.slots, free) },
	}
	y = y + 14
	for _, l in ipairs(lines) do
		l[1]:ClearAllPoints()
		l[1]:SetPoint("TOPLEFT", 14, -(y + 2))
		l[2]:ClearAllPoints()
		l[2]:SetPoint("TOPRIGHT", -14, -y)
		l[2]:SetText(l[3])
		-- valeur coupée avant l'étiquette, jamais par-dessus (0.7.64)
		l[2]:SetWidth(0)
		local room = W - 28 - math.ceil(l[1]:GetStringWidth()) - 12
		if l[2]:GetStringWidth() > room then
			l[2]:SetWidth(room)
			l[2]:SetWordWrap(false)
			l[2]:SetJustifyH("RIGHT")
		end
		y = y + 22
	end
	local why
	if gold < data.cost then
		why = L.SF_SHOP_NO_GOLD
	elseif free < data.slots then
		why = L.SF_SHOP_NO_SPACE:format(data.slots - free)
	end
	panel.gold:SetTextColor(T:RGB(gold < data.cost and "gold" or "text2"))
	panel.space:SetTextColor(T:RGB(free < data.slots and "gold" or "text2"))
	panel.buy.why = why
	panel.buy:SetEnabled(not why and not buying)
	panel.buy:SetAlpha((why or buying) and 0.4 or 1)
	panel.buy:ClearAllPoints()
	panel.buy:SetPoint("TOPLEFT", 14, -(y + 10))
	panel.buy:SetPoint("TOPRIGHT", -14, -(y + 10))
	panel:SetHeight(y + 56)
	panel:ClearAllPoints()
	local f = _G.MerchantFrame
	if f and f:IsShown() then
		panel:SetPoint("TOPLEFT", f, "TOPRIGHT", 8, 0)
	else
		panel:SetPoint("RIGHT", _G.UIParent, "RIGHT", -60, 0)
	end
	panel:Show()
	Widgets:Follow(panel, function()
		local m = _G.MerchantFrame
		return m and m:IsShown() and m
	end, function() UI:Hide() end)
end

function UI:Hide()
	if panel then panel:Hide() end
end

-- Achète tout ce que ce marchand vend dans la liste, par piles, un achat à la fois (la fenêtre change après chaque achat).
function UI:BuyAll()
	if buying or not open then return end
	local data = content()
	if not data or #data.here == 0 then return end
	if (_G.GetMoney and _G.GetMoney() or 0) < data.cost or freeSlots() < data.slots then return end
	local calls = {}
	for _, it in ipairs(data.here) do
		local left = it.n
		local chunk = it.stack > 1 and it.stack or maxStack(it.id)
		while left > 0 do
			local q = math.min(left, chunk)
			if it.stack > 1 then q = it.stack end
			calls[#calls + 1] = { id = it.id, q = q }
			left = left - q
		end
	end
	buying = true
	local bought = 0
	local function step(i)
		if i > #calls or not open then
			buying = false
			Hydre:Print(L.SF_SHOP_BOUGHT, bought)
			UI:Refresh()
			return
		end
		local cl = calls[i]
		local here = readMerchant()[cl.id]
		-- la liste ne baisse que de ce qui est vraiment arrivé dans les sacs (achat refusé : rien ne change)
		local function count()
			local ok, n = call(_G.C_Item and _G.C_Item.GetItemCount, cl.id)
			return ok and type(n) == "number" and n or 0
		end
		local before = count()
		if here then
			local quantity = here.stack > 1 and 1 or cl.q -- objet vendu par lot : un lot par achat
			call(_G.BuyMerchantItem, here.index, quantity)
		end
		Hydre:After(0.4, function()
			local got = count() - before
			local shop = module.db.shop
			if got > 0 then
				bought = bought + 1
				if shop and shop.items[cl.id] then
					shop.items[cl.id] = shop.items[cl.id] - got
					if shop.items[cl.id] <= 0 then shop.items[cl.id] = nil end
					if not next(shop.items) then module.db.shop = nil end
				end
			end
			step(i + 1)
		end)
	end
	step(1)
end

---------------------------------------------------------------------------
-- Évènements (branchés par SavoirFaire.lua)
---------------------------------------------------------------------------
function UI:MerchantShown()
	open = true
	Hydre:After(0.2, function()
		if not open then return end
		record(readMerchant())
		UI:Refresh()
	end)
end

function UI:MerchantUpdated()
	if not open then return end
	record(readMerchant())
	if not buying then self:Refresh() end
end

function UI:MerchantClosed()
	open, buying = false, false
	self:Hide()
end

-- Textes reposés à l'image suivante après chaque mise à jour (Widgets:Redraw : sur Forever, un texte tout juste posé
-- ne s'affiche parfois pas).
do
	local refresh = UI.Refresh
	---@diagnostic disable-next-line: duplicate-set-field
	UI.Refresh = function(self, ...)
		refresh(self, ...)
		_G.C_Timer.After(0, function()
			if panel and panel:IsShown() then Widgets:Redraw(panel) end
		end)
	end
end
