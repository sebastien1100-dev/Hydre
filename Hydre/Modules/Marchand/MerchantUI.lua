-- Hydre, module Marchand, étape 2 (0.7.43) : panneau « Hydre · chez ce marchand » (maquette validée :
-- docs/maquette-marchand-panneau.png), collé à droite de la fenêtre du marchand (jamais dedans) et fermé avec elle.
-- Ouvert seulement si ce marchand vend au moins un objet qui manque. Section « À acheter » : ce qui manque au perso
-- en jeu (onglet Réassort), vendu ici ou ailleurs (et par qui, si Hydre l'a vu) ; bilan (achat, place dans les sacs) ; bouton « Acheter ». Achat tout seul à l'ouverture si le réglage est
-- activé ; jamais plus que le plafond par passage. Relève aussi les prix et les marchands (prix de l'onglet Réassort).
-- La section « À vendre » et le bouton « Vendre » viendront à l'étape 3.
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
local open, buying = false, false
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
-- Panneau
---------------------------------------------------------------------------
local function row(i)
	local r = panel.rows[i]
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
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.id then Widgets:ShowGameTip(self, "item", self.id, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	panel.rows[i] = r
	return r
end

local function build()
	panel = CreateFrame("Frame", "HydreMerchantPanel", _G.UIParent)
	panel:SetSize(W, 300)
	panel:SetFrameStrata("HIGH")
	panel:SetClampedToScreen(true)
	panel.rows = {}
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(panel, "edge")
	local logo = panel:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(T.tex.logo32)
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
	panel.buyLabel = Widgets:Label(panel, L.MAR_P_BUY)
	panel.buyLabel:SetPoint("TOPLEFT", 14, -84)
	panel.buyNote = Widgets:Text(panel, "small", "text3", L.MAR_P_RESTOCK)
	panel.buyNote:SetPoint("TOPRIGHT", -14, -84)
	local l2 = Widgets:Line(panel, "line")
	l2:SetPoint("TOPLEFT", 14, -100)
	l2:SetPoint("TOPRIGHT", -14, -100)
	panel.sep = Widgets:Line(panel, "line")
	panel.costLabel = Widgets:Label(panel, L.MAR_P_COST)
	panel.cost = Widgets:Coins(panel, "text")
	panel.costNone = Widgets:Text(panel, "text", "text3", "-")
	panel.spaceLabel = Widgets:Label(panel, L.MAR_P_SPACE)
	panel.space = Widgets:Text(panel, "text", "text2")
	panel.buy = Widgets:Button(panel, L.MAR_P_BUYBTN, true, function() UI:BuyAll() end)
	panel.buy:HookScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, L.MAR_P_BUYBTN, self.why or L.MAR_P_BUY_TIP:format(Hydre:FormatMoneyText(capCopper())))
	end)
	panel.buy:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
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

function UI:Refresh()
	if not (open and module) then return self:Hide() end
	local data = content()
	-- seulement chez un marchand qui vend au moins un objet qui manque (demande du joueur, 0.7.43)
	if not (data and #data.here > 0) then return self:Hide() end
	if not panel then build() end
	local c = Data:Get(Data:Key())
	panel.who:SetText(Data:DisplayName(c))
	panel.who:SetTextColor(T:RGB(c and c.class or "text"))
	local okW, npc = call(_G.UnitName, "npc")
	npc = okW and safe(npc)
	panel.npc:SetText(type(npc) == "string" and npc or "")
	for _, r in ipairs(panel.rows) do r:Hide() end
	local y, n = 112, 0
	local function put(it, here)
		n = n + 1
		if n > 12 then return end
		local r = row(n)
		r.id = it.id
		local icon, q = itemLook(it.id)
		r.icon:SetItem(icon, here and q or "line2")
		r.icon:SetAlpha(here and 1 or 0.5)
		r.name:SetText(itemName(it.id))
		r.name:SetTextColor(T:RGB(here and "text" or "text3"))
		local sub
		if here then
			sub = L.MAR_P_HAVE:format(it.have or 0, it.keep or 0)
			if it.cut then sub = sub .. (it.cut == "money" and L.MAR_P_CUT_GOLD or L.MAR_P_CUT_CAP) end
		else
			local v = module.db.vendors and module.db.vendors[it.id]
			sub = v and v.who and L.MAR_P_SOLD_BY:format(v.who, v.zone or "?") or L.MAR_P_NOT_HERE
		end
		r.sub:SetText(sub)
		local qty = here and it.qty or it.buy
		r.n:SetText("×" .. Hydre:FormatNumber(qty))
		r.n:SetTextColor(T:RGB(here and qty > 0 and "text2" or "text3"))
		if here and it.cost > 0 then
			r.price:SetAmount(it.cost)
			r.price:Show()
		else
			r.price:Hide()
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 14, -y)
		r:SetPoint("TOPRIGHT", -14, -y)
		r:Show()
		y = y + 42
	end
	for _, it in ipairs(data.here) do put(it, true) end
	for _, it in ipairs(data.other) do put(it, false) end
	y = y + 8
	panel.sep:ClearAllPoints()
	panel.sep:SetPoint("TOPLEFT", 14, -y)
	panel.sep:SetPoint("TOPRIGHT", -14, -y)
	y = y + 16
	panel.costLabel:ClearAllPoints()
	panel.costLabel:SetPoint("TOPLEFT", 14, -(y + 2))
	panel.cost:ClearAllPoints()
	panel.cost:SetPoint("TOPRIGHT", -14, -y)
	panel.costNone:ClearAllPoints()
	panel.costNone:SetPoint("TOPRIGHT", -14, -y)
	panel.cost:SetShown(data.cost > 0)
	panel.costNone:SetShown(data.cost <= 0)
	if data.cost > 0 then panel.cost:SetAmount(data.cost, false, "loss") end
	y = y + 24
	local free = freeSlots()
	panel.spaceLabel:ClearAllPoints()
	panel.spaceLabel:SetPoint("TOPLEFT", 14, -(y + 2))
	panel.space:ClearAllPoints()
	panel.space:SetPoint("TOPRIGHT", -14, -y)
	panel.space:SetText(L.MAR_P_SLOTS:format(free, data.slots))
	panel.space:SetTextColor(T:RGB(free < data.slots and "loss" or "text2"))
	y = y + 24
	local why
	if data.cost <= 0 then
		why = data.cut == "money" and L.MAR_P_NO_GOLD or data.cut == "cap" and L.MAR_P_CAP_DONE or L.MAR_P_NOTHING
	elseif free < data.slots then
		why = L.MAR_P_NO_SPACE:format(data.slots - free)
	end
	panel.buy.why = why
	panel.buy:SetEnabled(not why and not buying)
	panel.buy:SetAlpha((why or buying) and 0.4 or 1)
	panel.buy:ClearAllPoints()
	panel.buy:SetPoint("TOPLEFT", 14, -(y + 10))
	panel.buy:SetPoint("TOPRIGHT", -14, -(y + 10))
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
-- marchand est fermé ; le plafond compte ce qui a vraiment été payé.
function UI:BuyAll(auto)
	if buying or not open then return end
	local data = content()
	if not data or data.cost <= 0 then return end
	if freeSlots() < data.slots then
		if auto then Hydre:Print(L.MAR_P_NO_SPACE:format(data.slots - freeSlots())) end
		return
	end
	local calls = {}
	for _, it in ipairs(data.here) do
		for _, q in ipairs(it.calls) do calls[#calls + 1] = { id = it.id, q = q, lot = it.lot } end
	end
	if #calls == 0 then return end
	buying = true
	local before = money()
	local function finish()
		buying = false
		local paid = before - money()
		if paid > 0 then Hydre:Print(L.MAR_BOUGHT, Hydre:FormatMoneyText(paid)) end
		UI:Refresh()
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

---------------------------------------------------------------------------
-- Évènements (branchés par Marchand.lua)
---------------------------------------------------------------------------
function UI:MerchantShown()
	open, spent = true, 0
	Hydre:After(0.3, function()
		if not open then return end
		record(readMerchant())
		UI:Refresh()
		if module.db.autoBuy then UI:BuyAll(true) end
	end)
end

function UI:MerchantUpdated()
	if not open then return end
	record(readMerchant())
	if not buying then self:Refresh() end
end

function UI:BagsChanged()
	if open and not buying then self:Refresh() end
end

function UI:MerchantClosed()
	open, buying = false, false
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
