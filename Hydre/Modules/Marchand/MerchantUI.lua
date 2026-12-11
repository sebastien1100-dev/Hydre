-- Hydre, module Marchand : panneau « Hydre · chez ce marchand » (maquette validée : docs/maquette-marchand-panneau.png),
-- collé à droite de la fenêtre du marchand (jamais dedans) et fermé avec elle. Ouvert seulement s'il y a quelque chose
-- à vendre, ou si ce marchand vend au moins un objet qui manque au perso en jeu.
-- « À vendre » (étape 3, 0.7.44) : objets gris et liste « à vendre » de l'onglet Vente, moins « jamais vendre ».
-- « À acheter » (étape 2, 0.7.43) : ce qui manque (onglet Réassort), vendu ici ou ailleurs (et par qui, si Hydre l'a
-- vu), jamais plus que le plafond par passage. Bilan (vente, achat, place dans les sacs), boutons « Vendre » et
-- « Acheter » ; tout seul à l'ouverture si les réglages le demandent (vendre d'abord, puis acheter).
-- Relève aussi les prix et les marchands (prix de l'onglet Réassort).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local M = Hydre.Marchand.Calc
local UI = {}
Hydre.Marchand.MerchantUI = UI

local W = 380
local module, panel
local open, busy = false, false
local spent = 0 -- dépensé pendant ce passage chez le marchand (plafond)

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
	local ok, n = call(_G.C_Item and _G.C_Item.GetItemNameByID, id)
	n = ok and safe(n)
	if type(n) == "string" and n ~= "" then return n end
	return Hydre.db.itemNames[id] or ("#" .. id)
end

local function itemLook(id)
	local I = _G.C_Item
	local okI, icon = call(I and I.GetItemIconByID, id)
	local okQ, q = call(I and I.GetItemQualityByID, id)
	return okI and safe(icon) or nil, "q" .. tostring(okQ and safe(q) or 1)
end

local function maxStack(id)
	local ok, n = call(_G.C_Item and _G.C_Item.GetItemMaxStackCountByID, id)
	n = ok and safe(n)
	return type(n) == "number" and n > 0 and n or 20
end

-- Dans les sacs du perso en jeu (tout de suite, sans attendre le relevé d'Hydre).
local function inBags(id)
	local ok, n = call(_G.C_Item and _G.C_Item.GetItemCount, id)
	n = ok and safe(n)
	return type(n) == "number" and n or 0
end

local function money()
	local ok, m = call(_G.GetMoney)
	m = ok and safe(m)
	return type(m) == "number" and m or 0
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

local function capCopper() return math.floor((module.db.maxSpend or 5) * 10000) end

---------------------------------------------------------------------------
-- Marchand : lecture et relevé des prix
---------------------------------------------------------------------------
-- { [itemID] = { index, lot (prix d'un lot), stack } } : objets en vente sans limite, payés en or.
local function readMerchant()
	local MF = _G.C_MerchantFrame
	local okN, n = call(_G.GetMerchantNumItems)
	n = okN and safe(n) or 0
	local out = {}
	for i = 1, type(n) == "number" and n or 0 do
		local ok, info = call(MF and MF.GetItemInfo, i)
		info = ok and type(info) == "table" and info or nil
		local okI, id = call(_G.GetMerchantItemID, i)
		id = okI and safe(id) or nil
		local price = info and safe(info.price)
		local stack = info and safe(info.stackCount) or 1
		local avail = info and safe(info.numAvailable)
		local ext = info and (safe(info.hasExtendedCost) or safe(info.extendedCost))
		if type(id) == "number" and type(price) == "number" and price > 0 and not ext and (avail == nil or avail < 0) then
			stack = math.max(1, type(stack) == "number" and stack or 1)
			out[id] = { index = i, lot = price, stack = stack }
		end
	end
	return out
end

local function record(offers)
	local db = module.db
	db.vendors = db.vendors or {}
	local okW, who = call(_G.UnitName, "npc")
	who = okW and safe(who) or nil
	local okZ, zone = call(_G.GetZoneText)
	zone = okZ and safe(zone) or nil
	for id, o in pairs(offers) do
		db.prices[id] = o.lot / o.stack
		if type(who) == "string" then
			db.vendors[id] = { who = who, zone = type(zone) == "string" and zone ~= "" and zone or nil }
		end
	end
end

-- Ce qu'on achète ici, pour le perso en jeu.
local function content()
	local key = Data:Key()
	local list = key and module.db.restock[key]
	if not (list and next(list)) then return nil end
	local rows = M:Plan(list, inBags, module.db.prices, itemName)
	local m, cap = money(), math.max(0, capCopper() - spent)
	return M:BuyPlan(rows, readMerchant(), math.min(m, cap), m < cap, maxStack)
end

---------------------------------------------------------------------------
-- Vente : cases des sacs du perso en jeu
---------------------------------------------------------------------------
local function sellPrice(id)
	local I = _G.C_Item
	local ok, _, _, _, _, _, _, _, _, _, _, price = call(I and I.GetItemInfo, id)
	price = ok and safe(price)
	if type(price) ~= "number" then
		call(I and I.RequestLoadItemDataByID, id)
		return 0
	end
	return price
end

local function slotInfo(bag, slot)
	local C = _G.C_Container
	local ok, info = call(C and C.GetContainerItemInfo, bag, slot)
	if not (ok and type(info) == "table") then return nil end
	local id = safe(info.itemID)
	if type(id) ~= "number" then return nil end
	return {
		bag = bag, slot = slot, id = id, quality = safe(info.quality), count = safe(info.stackCount) or 1,
		noValue = safe(info.hasNoValue), locked = safe(info.isLocked), price = sellPrice(id),
	}
end

local function readBags()
	local out = {}
	for bag = 0, 4 do
		local ok, n = call(_G.C_Container and _G.C_Container.GetContainerNumSlots, bag)
		n = ok and safe(n)
		for slot = 1, type(n) == "number" and n or 0 do
			local s = slotInfo(bag, slot)
			if s then out[#out + 1] = s end
		end
	end
	return out
end

local function sellContent()
	local d = module.db
	return M:SellPlan(readBags(), { grey = d.sellGrey, marked = d.sellMarked, sell = Hydre.db.sellList, keep = d.keep })
end

---------------------------------------------------------------------------
-- Panneau
---------------------------------------------------------------------------
local function row(list, i)
	local r = list[i]
	if r then return r end
	r = CreateFrame("Frame", nil, panel)
	r:SetHeight(38)
	r.icon = Widgets:ClassIcon(r, 18)
	r.icon:SetPoint("TOPLEFT", 0, -2)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 28, -1)
	r.name:SetWidth(220)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
	r.sub:SetWidth(W - 28 - 28)
	r.n = Widgets:Text(r, "text", "text2")
	r.n:SetPoint("TOPRIGHT", r, "TOPLEFT", 268, -1)
	r.n:SetJustifyH("RIGHT")
	r.price = Widgets:Coins(r, "text")
	r.price:SetPoint("TOPRIGHT", 0, -1)
	r.bar = r:CreateTexture(nil, "ARTWORK")
	r.bar:SetColorTexture(T:RGB("accent"))
	r.bar:SetPoint("TOPLEFT", -9, 0)
	r.bar:SetPoint("BOTTOMLEFT", -9, 4)
	r.bar:SetWidth(2)
	r.bar:Hide()
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.id then Widgets:ShowGameTip(self, "item", self.id, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	list[i] = r
	return r
end

-- Titre de section : étiquette à gauche, note à droite, trait dessous.
local function heading(text)
	local h = {}
	h.label = Widgets:Label(panel, text)
	h.note = Widgets:Text(panel, "small", "text3")
	h.line = Widgets:Line(panel, "line")
	return h
end

local function putHeading(h, y, note)
	h.label:ClearAllPoints()
	h.label:SetPoint("TOPLEFT", 14, -y)
	h.note:ClearAllPoints()
	h.note:SetPoint("TOPRIGHT", -14, -y)
	h.note:SetText(note)
	h.line:ClearAllPoints()
	h.line:SetPoint("TOPLEFT", 14, -(y + 16))
	h.line:SetPoint("TOPRIGHT", -14, -(y + 16))
	for _, k in ipairs({ "label", "note", "line" }) do h[k]:Show() end
	return y + 28
end

local function hideHeading(h)
	for _, k in ipairs({ "label", "note", "line" }) do h[k]:Hide() end
end

local function tipButton(text, onClick, tip)
	local b = Widgets:Button(panel, text, true, onClick)
	b:HookScript("OnEnter", function(self) Widgets:ShowTooltip(self, text, self.why or tip()) end)
	b:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	return b
end

local function build()
	panel = CreateFrame("Frame", "HydreMerchantPanel", _G.UIParent)
	panel:SetSize(W, 300)
	panel:SetFrameStrata("HIGH")
	panel:SetClampedToScreen(true)
	panel.rows, panel.sellRows = {}, {}
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(panel, "line2")
	local logo = panel:CreateTexture(nil, "ARTWORK")
	T:SetLogo(logo, "logo32")
	logo:SetSize(20, 20)
	logo:SetPoint("TOPLEFT", 14, -13)
	local title = Widgets:Label(panel, L.MAR_P_TITLE)
	title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
	panel.who = Widgets:Text(panel, "text", "text")
	panel.who:SetPoint("TOPLEFT", 14, -46)
	panel.npc = Widgets:Text(panel, "small", "text2")
	panel.npc:SetPoint("TOPRIGHT", -14, -48)
	panel.npc:SetJustifyH("RIGHT")
	local l1 = Widgets:Line(panel, "line")
	l1:SetPoint("TOPLEFT", 14, -66)
	l1:SetPoint("TOPRIGHT", -14, -66)
	panel.sellHead = heading(L.MAR_SELL)
	panel.buyHead = heading(L.MAR_P_BUY)
	panel.sellMore = Widgets:Text(panel, "small", "text3")
	panel.sep = Widgets:Line(panel, "line")
	panel.gainLabel = Widgets:Label(panel, L.MAR_P_GAIN)
	panel.gain = Widgets:Coins(panel, "text")
	panel.costLabel = Widgets:Label(panel, L.MAR_P_COST)
	panel.cost = Widgets:Coins(panel, "text")
	panel.costNone = Widgets:Text(panel, "text", "text3", "-")
	panel.spaceLabel = Widgets:Label(panel, L.MAR_P_SPACE)
	panel.space = Widgets:Text(panel, "text", "text2")
	panel.buy = tipButton(L.MAR_P_BUYBTN, function() UI:BuyAll() end,
		function() return L.MAR_P_BUY_TIP:format(Hydre:FormatMoneyText(capCopper())) end)
	panel.sell = tipButton(L.MAR_P_SELLBTN, function() UI:SellAll() end, function() return L.MAR_P_SELL_TIP end)
end

local function place()
	panel:ClearAllPoints()
	local f = _G.MerchantFrame
	-- liste d'achat du module Métiers déjà collée au marchand : on se met à côté (sans dépendre de ce module)
	local other = _G.HydreShopPanel
	if other and other:IsShown() then
		panel:SetPoint("TOPLEFT", other, "TOPRIGHT", 8, 0)
	elseif f and f:IsShown() then
		panel:SetPoint("TOPLEFT", f, "TOPRIGHT", 8, 0)
	else
		panel:SetPoint("RIGHT", _G.UIParent, "RIGHT", -60, 0)
	end
end

local function setEnabled(b, why)
	b.why = why
	b:SetEnabled(not why and not busy)
	b:SetAlpha((why or busy) and 0.4 or 1)
end

local function bilan(label, value, y)
	label:ClearAllPoints()
	label:SetPoint("TOPLEFT", 14, -(y + 2))
	label:Show()
	value:ClearAllPoints()
	value:Show()
	-- texte trop long pour tenir à droite de l'étiquette (« Place dans les sacs », 0.7.78) : sur la ligne dessous
	if value.GetStringWidth then
		value:SetWidth(0)
		local room = W - 28 - math.ceil(label:GetStringWidth()) - 12
		if math.ceil(value:GetStringWidth()) > room then
			value:SetPoint("TOPRIGHT", -14, -(y + 18))
			return y + 42
		end
	end
	value:SetPoint("TOPRIGHT", -14, -y)
	return y + 24
end

function UI:Refresh()
	if not (open and module) then return self:Hide() end
	local data = content() or { here = {}, other = {}, cost = 0, slots = 0 }
	local sale = sellContent()
	-- seulement chez un marchand qui vend au moins un objet qui manque (demande du joueur, 0.7.43), ou s'il y a
	-- quelque chose à vendre (étape 3)
	local showBuy = #data.here > 0
	local showSell = sale.n > 0
	if not (showBuy or showSell) then return self:Hide() end
	if not panel then build() end
	local c = Data:Get(Data:Key())
	panel.who:SetText(Data:DisplayName(c))
	panel.who:SetTextColor(T:RGB(c and c.class or "text"))
	local okW, npc = call(_G.UnitName, "npc")
	npc = okW and safe(npc)
	panel.npc:SetText(type(npc) == "string" and npc or "")
	for _, r in ipairs(panel.rows) do r:Hide() end
	for _, r in ipairs(panel.sellRows) do r:Hide() end
	local y = 84
	local function put(list, n, it, look)
		local r = row(list, n)
		r.id = it.id
		local icon, q = itemLook(it.id)
		r.icon:SetItem(icon, look.dim and "line2" or q)
		r.icon:SetAlpha(look.dim and 0.5 or 1)
		r.name:SetText(itemName(it.id))
		r.name:SetTextColor(T:RGB(look.color or "text"))
		r.sub:SetText(look.sub or "")
		r.bar:SetShown(look.bar == true)
		r.n:SetText("×" .. Hydre:FormatNumber(look.qty))
		r.n:SetTextColor(T:RGB(look.dim and "text3" or "text2"))
		if look.price and look.price > 0 then
			r.price:SetAmount(look.price, false, look.priceColor)
			r.price:Show()
		else
			r.price:Hide()
		end
		r:SetHeight((look.sub or "") ~= "" and 38 or 24)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 14, -y)
		r:SetPoint("TOPRIGHT", -14, -y)
		r:Show()
		y = y + r:GetHeight() + 4
	end
	-- à vendre
	panel.sellMore:Hide()
	if showSell then
		y = putHeading(panel.sellHead, y, L.MAR_N_OBJ:format(#sale.items))
		for i, it in ipairs(sale.items) do
			if i > 8 then
				panel.sellMore:SetText(L.MAR_MORE:format(#sale.items - 8))
				panel.sellMore:ClearAllPoints()
				panel.sellMore:SetPoint("TOPLEFT", 42, -y)
				panel.sellMore:Show()
				y = y + 20
				break
			end
			local q = it.quality or 1
			-- d'où vient l'objet « à vendre » (liste du noyau, 0.7.77) ; trait turquoise : tout juste ajouté
			local mark = q ~= 0 and Hydre.db.sellList[it.id] or nil
			put(panel.sellRows, i, it, {
				qty = it.count, price = it.value, priceColor = "gain", color = q >= 2 and ("q" .. q) or (q == 0 and "q0" or "text"),
				sub = mark and (mark.from == "de" and L.MAR_P_MARKED_DE or (mark.from == "notde" and L.MAR_P_MARKED_NOTDE)
					or L.MAR_P_MARKED) or nil,
				bar = mark and mark.new == true,
			})
		end
		y = y + 8
	else
		hideHeading(panel.sellHead)
	end
	-- à acheter
	if showBuy then
		y = putHeading(panel.buyHead, y, L.MAR_P_RESTOCK)
		local n = 0
		for _, it in ipairs(data.here) do
			n = n + 1
			if n > 10 then break end
			local sub = L.MAR_P_HAVE:format(it.have or 0, it.keep or 0)
			if it.cut then sub = sub .. (it.cut == "money" and L.MAR_P_CUT_GOLD or L.MAR_P_CUT_CAP) end
			put(panel.rows, n, it, { qty = it.qty, price = it.cost, sub = sub })
		end
		for _, it in ipairs(data.other) do
			n = n + 1
			if n > 10 then break end
			local v = module.db.vendors and module.db.vendors[it.id]
			put(panel.rows, n, it, { qty = it.buy, dim = true, color = "text3",
				sub = v and v.who and L.MAR_P_SOLD_BY:format(v.who, v.zone or "?") or L.MAR_P_NOT_HERE })
		end
		y = y + 8
	else
		hideHeading(panel.buyHead)
	end
	-- bilan
	panel.sep:ClearAllPoints()
	panel.sep:SetPoint("TOPLEFT", 14, -y)
	panel.sep:SetPoint("TOPRIGHT", -14, -y)
	y = y + 16
	for _, k in ipairs({ "gainLabel", "gain", "costLabel", "cost", "costNone" }) do panel[k]:Hide() end
	if showSell then
		panel.gain:SetAmount(sale.total, false, "gain")
		y = bilan(panel.gainLabel, panel.gain, y)
	end
	local free = freeSlots()
	local need = showBuy and data.slots or 0
	if showBuy then
		if data.cost > 0 then
			panel.cost:SetAmount(data.cost, false, "loss")
			y = bilan(panel.costLabel, panel.cost, y)
		else
			y = bilan(panel.costLabel, panel.costNone, y)
		end
	end
	if showSell then
		panel.space:SetText(L.MAR_P_SLOTS_SELL:format(sale.n, need))
		panel.space:SetTextColor(T:RGB("text2"))
	else
		panel.space:SetText(L.MAR_P_SLOTS:format(free, need))
		panel.space:SetTextColor(T:RGB(free < need and "loss" or "text2"))
	end
	y = bilan(panel.spaceLabel, panel.space, y)
	-- boutons : « Vendre » à gauche, « Acheter » à droite ; un seul : toute la largeur
	panel.buy:SetShown(showBuy)
	panel.sell:SetShown(showSell)
	if showBuy then
		local why
		if data.cost <= 0 then
			why = data.cut == "money" and L.MAR_P_NO_GOLD or data.cut == "cap" and L.MAR_P_CAP_DONE or L.MAR_P_NOTHING
		elseif free < data.slots then
			why = L.MAR_P_NO_SPACE:format(data.slots - free)
		end
		setEnabled(panel.buy, why)
	end
	if showSell then setEnabled(panel.sell, nil) end
	local half = math.floor((W - 28 - 12) / 2)
	panel.buy:ClearAllPoints()
	panel.sell:ClearAllPoints()
	if showBuy and showSell then
		panel.sell:SetPoint("TOPLEFT", 14, -(y + 10))
		panel.sell:SetWidth(half)
		panel.buy:SetPoint("TOPRIGHT", -14, -(y + 10))
		panel.buy:SetWidth(half)
	else
		local b = showBuy and panel.buy or panel.sell
		b:SetPoint("TOPLEFT", 14, -(y + 10))
		b:SetPoint("TOPRIGHT", -14, -(y + 10))
	end
	panel:SetHeight(y + 52)
	place()
	panel:Show()
	Widgets:Follow(panel, function()
		local m = _G.MerchantFrame
		return m and m:IsShown() and m
	end, function() UI:Hide() end)
end

function UI:Hide()
	if panel then panel:Hide() end
end

-- Achète ce qui manque, un appel à la fois (la fenêtre du marchand change après chaque achat) ; s'arrête si le
-- marchand est fermé ; le plafond compte ce qui a vraiment été payé. done() : appelé à la fin.
function UI:BuyAll(auto, done)
	done = done or function() end
	if busy or not open then return done() end
	local data = content()
	if not data or data.cost <= 0 then return done() end
	if freeSlots() < data.slots then
		if auto then Hydre:Print(L.MAR_P_NO_SPACE:format(data.slots - freeSlots())) end
		return done()
	end
	local calls = {}
	for _, it in ipairs(data.here) do
		for _, q in ipairs(it.calls) do calls[#calls + 1] = { id = it.id, q = q } end
	end
	if #calls == 0 then return done() end
	busy = true
	local before = money()
	local function finish()
		busy = false
		local paid = before - money()
		if paid > 0 then Hydre:Print(L.MAR_BOUGHT, Hydre:FormatMoneyText(paid)) end
		UI:Refresh()
		done()
	end
	local function step(i)
		if i > #calls or not open then return finish() end
		local cl = calls[i]
		local here = readMerchant()[cl.id]
		local m = money()
		-- jamais au-delà du plafond ni de l'or (prix relu : la fenêtre a pu changer)
		if not here or here.lot * (here.stack > 1 and 1 or cl.q) > math.min(m, capCopper() - spent) then
			return step(i + 1)
		end
		call(_G.BuyMerchantItem, here.index, cl.q)
		Hydre:After(0.35, function()
			spent = spent + math.max(0, m - money())
			step(i + 1)
		end)
	end
	step(1)
end

-- Vend les cases prévues, une à la fois (case relue juste avant : l'objet a pu bouger) ; jamais en combat. Le gain
-- est noté pour l'onglet Vente (30 jours). done() : appelé à la fin.
function UI:SellAll(done)
	done = done or function() end
	if busy or not open or (_G.InCombatLockdown and _G.InCombatLockdown()) then return done() end
	local plan = sellContent()
	if plan.n == 0 then return done() end
	busy = true
	local before, sold = money(), 0
	local function finish()
		busy = false
		local got = money() - before
		if got > 0 then
			table.insert(module.db.sales, { t = _G.time(), key = Data:Key(), copper = got, n = sold })
			Hydre:Print(L.MAR_SOLD, sold, Hydre:FormatMoneyText(got))
		end
		UI:Refresh()
		if Hydre.Marchand.SaleUI then Hydre.Marchand.SaleUI:Refresh() end
		done()
	end
	local function step(i)
		if i > #plan.slots or not open then return finish() end
		local s = plan.slots[i]
		local now = slotInfo(s.bag, s.slot)
		if not (now and now.id == s.id and not now.locked) then return step(i + 1) end
		call(_G.C_Container and _G.C_Container.UseContainerItem, s.bag, s.slot)
		sold = sold + (now.count or 1)
		Hydre:After(0.2, function() step(i + 1) end)
	end
	step(1)
end

---------------------------------------------------------------------------
-- Évènements (branchés par Marchand.lua)
---------------------------------------------------------------------------
function UI:MerchantShown()
	open, spent = true, 0
	Hydre:After(0.3, function()
		if not open then return end
		record(readMerchant())
		UI:Refresh()
		-- d'abord vendre (place libérée, or gagné), puis acheter
		local function buy()
			if open and module.db.autoBuy then UI:BuyAll(true) end
		end
		if module.db.autoSell then UI:SellAll(buy) else buy() end
	end)
end

function UI:MerchantUpdated()
	if not open then return end
	record(readMerchant())
	if not busy then self:Refresh() end
end

function UI:BagsChanged()
	if open and not busy then self:Refresh() end
end

function UI:MerchantClosed()
	-- objets « à vendre » vus chez ce marchand : plus « tout juste ajoutés »
	if open then
		for _, e in pairs(Hydre.db.sellList) do e.new = nil end
	end
	open, busy = false, false
	self:Hide()
end

-- Textes reposés à l'image suivante (Widgets:Redraw : sur Forever, un texte tout juste posé ne s'affiche parfois pas).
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
