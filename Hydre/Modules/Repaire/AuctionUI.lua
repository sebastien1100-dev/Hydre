-- Hydre, module Repaire : panneau « à vendre » du perso HV (0.7.26), collé à DROITE de l'hôtel des ventes (fenêtre du
-- jeu jamais modifiée ; se ferme avec elle). Maquette validée : docs/maquette-rangement-hv.png.
-- « Dans mes sacs » : ce que le perso HV a à vendre (désigné dans l'Inventaire, équipement, surplus ; règles :
-- Stash.lua) ; « En route » : ce qui est encore chez un autre perso (ou dans sa banque).
-- Clic gauche : l'objet est posé dans la case de vente du jeu (AuctionHouseFrame:SetPostItem, comme un clic droit du
-- joueur dans ses sacs) ; le jeu cherche l'objet, puis Hydre met le prix à 1 pc sous la vente la moins chère qui
-- n'est pas à soi (1 pa si l'hôtel des ventes ne prend pas le cuivre), la quantité retenue pour cet objet et la durée
-- choisie (celle du menu du jeu, même réglage). La mise en vente reste au joueur : bouton du jeu.
-- Hôtel des ventes de Forever : celui d'aujourd'hui (C_AuctionHouse), sans piles : une quantité par vente ; durées
-- 1 à 3 (textes du jeu AUCTION_DURATION_ONE...).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local R = Hydre.Repaire
local Stash = R.Stash

local UI = {}
R.AuctionUI = UI

local W, ROW, SEL_H = 380, 40, 112
local module, panel
local open, closed, hooked = false, false, false
-- objet choisi : id, prix trouvé (price), vente la moins chère (best), état de la recherche
local pick = {}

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

local function ahFrame()
	local f = _G.AuctionHouseFrame
	if f and f.IsShown and f:IsShown() then return f end
end

-- Perso connecté = perso HV ?
local function isHv()
	local key = Data:Key()
	return module and key and module.db.hvChar == key
end

-- Sacs : quantité de chaque objet et une place où le prendre (la plus grosse pile).
local function readBags()
	local C = _G.C_Container
	local count, at = {}, {}
	for _, bag in ipairs(Hydre.Inventory:BagContainers()) do
		local okS, slots = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okS and safe(slots) or 0) do
			local okI, raw = call(C.GetContainerItemInfo, bag, slot)
			local info = okI and type(raw) == "table" and raw or {} --[[@as table]]
			local id, n = safe(info.itemID), safe(info.stackCount) or 1
			if id then
				count[id] = (count[id] or 0) + n
				if not at[id] or n > at[id].n then at[id] = { bag = bag, slot = slot, n = n } end
			end
		end
	end
	return count, at
end

-- Cadre de vente du jeu qui tient cet objet (marchandises ou objets), sinon nil.
local function sellFrame(id)
	local ah = ahFrame()
	if not ah then return end
	for _, f in ipairs({ ah.CommoditiesSellFrame, ah.ItemSellFrame }) do
		if f and f.IsShown and f:IsShown() then
			local ok, loc = call(f.GetItem, f)
			loc = ok and loc
			if loc and loc.IsValid and loc:IsValid() then
				local okI, lid = call(_G.C_Item and _G.C_Item.GetItemID, loc)
				if okI and lid == id then return f end
			end
		end
	end
end

-- Le cadre du jeu recalcule total, dépôt et bouton après un changement fait par Hydre.
local function update(f)
	for _, fn in ipairs({ "UpdateTotalPrice", "UpdateDeposit", "UpdatePostState" }) do call(f[fn], f) end
end

local function applyQuantity(id)
	local f = sellFrame(id)
	local q = module.db.sellQty and module.db.sellQty[id]
	if not (f and q and f.QuantityInput) then return end
	local okM, max = call(f.GetMaxQuantity, f)
	if okM and type(max) == "number" and max > 0 then q = math.min(q, max) end
	call(f.QuantityInput.SetQuantity, f.QuantityInput, q)
	update(f)
end

local function applyPrice(id)
	local f = sellFrame(id)
	if not (f and pick.price and f.PriceInput) then return end
	call(f.PriceInput.SetAmount, f.PriceInput, pick.price)
	update(f)
end

-- Durée de vente : celle du menu du jeu (même réglage, gardé par le jeu pour toutes les ventes).
local function duration()
	local ah = _G.AuctionHouseFrame
	for _, f in ipairs({ ah and ah.CommoditiesSellFrame, ah and ah.ItemSellFrame }) do
		if f and f.Duration then
			local ok, d = call(f.Duration.GetDuration, f.Duration)
			if ok and type(d) == "number" then return d end
		end
	end
	local ok, v = call(_G.GetCVar, "auctionHouseDurationDropdown")
	return ok and tonumber(v) or 1
end

local function setDuration(index)
	local ah = _G.AuctionHouseFrame
	for _, f in ipairs({ ah and ah.CommoditiesSellFrame, ah and ah.ItemSellFrame }) do
		if f and f.Duration then call(f.Duration.SetDuration, f.Duration, index) end
	end
end

---------------------------------------------------------------------------
-- Lignes
---------------------------------------------------------------------------
local function line(i)
	local r = panel.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, panel.list)
	r:SetHeight(ROW)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -7, 2)
	r.hover:SetPoint("BOTTOMRIGHT", 7, -2)
	r.hover:SetColorTexture(T:RGB("tile"))
	r.label = Widgets:Label(r, "")
	r.label:SetPoint("BOTTOMLEFT", 0, 10)
	r.right = Widgets:Text(r, "small", "text3")
	r.right:SetPoint("BOTTOMRIGHT", 0, 10)
	r.sep = Widgets:Line(r, "line")
	r.sep:SetPoint("BOTTOMLEFT", 0, 4)
	r.sep:SetPoint("BOTTOMRIGHT", 0, 4)
	r.icon = Widgets:ClassIcon(r, 18)
	r.icon:SetPoint("TOPLEFT", 0, -3)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 26, -2)
	r.name:SetPoint("RIGHT", r, "RIGHT", -50, 0)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.dot = r:CreateTexture(nil, "OVERLAY")
	r.dot:SetTexture(T.tex.dot)
	r.dot:SetSize(4, 4)
	r.dot:SetVertexColor(T:RGB("accent"))
	r.n = Widgets:Text(r, "small", "text")
	r.n:SetPoint("TOPRIGHT", 0, -3)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 26, -20)
	r.sub:SetPoint("RIGHT", r, "RIGHT", 0, 0)
	r.sub:SetJustifyH("LEFT")
	r.sub:SetWordWrap(false)
	r:SetScript("OnClick", function(self, button)
		if not self.id then return end
		Widgets:HideGameTip(self)
		if button == "RightButton" then
			-- pas à vendre : désigné » comme d'habitude ; équipement ou surplus » gardé sur soi
			Hydre:SetItemDest(self.id, Hydre:ItemDest(self.id) ~= "hv" and "keep" or nil)
		elseif self.kind == "bag" then
			UI:Pick(self.id)
		end
	end)
	r:SetScript("OnEnter", function(self)
		if self.id then
			local tip = self.kind == "bag" and L.REP_AH_ITEM_TIP or L.REP_AH_ROUTE_TIP
			Widgets:ShowGameTip(self, "item", self.id, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 }, { { tip, "text2" } })
		end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	panel.rows[i] = r
	return r
end

-- Partie sous l'objet choisi : prix, quantité, durée.
local function buildSel()
	local s = CreateFrame("Frame", nil, panel.list)
	s:SetHeight(SEL_H)
	s.low = Widgets:Text(s, "small", "text3", L.REP_AH_LOWEST)
	s.low:SetPoint("TOPLEFT", 26, -4)
	s.lowCoins = Widgets:Coins(s, "small")
	s.set = Widgets:Text(s, "small", "text3", L.REP_AH_SET)
	s.setCoins = Widgets:Coins(s, "small")
	s.state = Widgets:Text(s, "small", "text3")
	s.state:SetPoint("TOPLEFT", 26, -4)
	local q = Widgets:Text(s, "text", "text2", L.REP_AH_QTY)
	q:SetPoint("TOPLEFT", 26, -36)
	s.qtyLabel = q
	s.qty = Widgets:Slider(s, { min = 1, max = 2, step = 1, width = 170, onChange = function(value, final)
		if not pick.id then return end
		module.db.sellQty = module.db.sellQty or {}
		module.db.sellQty[pick.id] = value
		if final then applyQuantity(pick.id) end
	end })
	s.qty:SetPoint("TOPRIGHT", 0, -32)
	local d = Widgets:Text(s, "text", "text2", L.REP_AH_DURATION)
	d:SetPoint("TOPLEFT", 26, -78)
	s.durs = {}
	local x = 110
	for i, name in ipairs({ _G.AUCTION_DURATION_ONE or "1", _G.AUCTION_DURATION_TWO or "2", _G.AUCTION_DURATION_THREE or "3" }) do
		local b = CreateFrame("Button", nil, s)
		b.text = Widgets:Text(b, "small", "text2", name)
		b.text:SetPoint("CENTER")
		b:SetSize(math.ceil(b.text:GetStringWidth()) + 20, 22)
		Widgets:Border(b, "line2")
		local bg = b:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(T:RGB("tile"))
		b:SetPoint("TOPLEFT", x, -74)
		x = x + b:GetWidth() + 8
		b.index = i
		b:SetScript("OnClick", function(self)
			setDuration(self.index)
			UI:Refresh()
		end)
		s.durs[i] = b
	end
	panel.sel = s
end

local function build()
	panel = CreateFrame("Frame", "HydreAuctionPanel", _G.UIParent)
	panel:SetSize(W, 600)
	panel:SetFrameStrata("HIGH")
	panel:SetClampedToScreen(true)
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(panel, "edge")
	local logo = panel:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(T.tex.logo32)
	logo:SetSize(20, 20)
	logo:SetPoint("TOPLEFT", 14, -13)
	local title = Widgets:Label(panel, L.REP_AH_TITLE)
	title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
	-- croix : fermer le panneau (il revient à la prochaine ouverture de l'hôtel des ventes)
	local close = Widgets:IconButton(panel, T.tex.close, 14, "accent")
	close:SetPoint("TOPRIGHT", -12, -16)
	close:SetScript("OnClick", function()
		closed = true
		UI:Hide()
	end)
	Widgets:SetTooltip(close, L.REP_AH_CLOSE, L.REP_AH_CLOSE_TIP)
	panel.who = Widgets:Text(panel, "text", "text")
	panel.who:SetPoint("TOPLEFT", 14, -50)
	panel.role = Widgets:Text(panel, "small", "text3", L.REP_STASH_AHCHAR)
	panel.role:SetPoint("LEFT", panel.who, "RIGHT", 8, 0)
	panel.count = Widgets:Text(panel, "small", "text")
	panel.count:SetPoint("TOPRIGHT", -14, -51)
	panel.list = CreateFrame("Frame", nil, panel)
	panel.list:SetPoint("TOPLEFT", 14, -70)
	panel.list:SetPoint("BOTTOMRIGHT", -14, 50)
	panel.list:EnableMouseWheel(true)
	panel.list:SetScript("OnMouseWheel", function(_, delta)
		panel.offset = math.max(0, (panel.offset or 0) - delta)
		UI:Refresh()
	end)
	panel.rows, panel.offset = {}, 0
	buildSel()
	local al = Widgets:Text(panel, "small", "text2", L.REP_AH_AUTO)
	al:SetPoint("BOTTOMLEFT", 14, 18)
	panel.auto = Widgets:Switch(panel, function(checked) module.db.hvAuto = checked end)
	panel.auto:SetPoint("BOTTOMRIGHT", -14, 14)
	Widgets:SetTooltip(panel.auto, L.REP_AH_AUTO, L.REP_AH_AUTO_TIP)
end

---------------------------------------------------------------------------
-- Contenu
---------------------------------------------------------------------------
local WHY = { dest = "REP_HV_WHY_DEST", gear = "REP_HV_WHY_GEAR" }

local function entries()
	local db = module.db
	local me = Data:Key()
	local moves, _, _, places, forSale = R.Allocation()
	local count = readBags()
	local list, bags, route = {}, {}, {}
	for id, fs in pairs(forSale or {}) do
		local n = count[id] or 0
		if n > 0 then
			if fs.n then n = math.min(n, fs.n) end
			local sub = fs.why == "surplus" and L.REP_HV_WHY_SURPLUS:format(db.hvSurplus or 0) or L[WHY[fs.why] or "REP_HV_WHY_DEST"]
			bags[#bags + 1] = { id = id, n = n, sub = sub, kind = "bag" }
		end
		-- dans ma banque : à sortir
		local pl = places and places[me] and places[me][id]
		if pl and pl.bank then route[#route + 1] = { id = id, n = pl.bank, from = me, where = L.REP_PLACE_BANK } end
	end
	for _, m in ipairs(moves) do
		if m.to == me and m.role == "hv" then
			local pl = places[m.from] and places[m.from][m.id] or {}
			local where = {}
			for _, place in ipairs({ "bags", "bank", "mail" }) do
				if pl[place] then where[#where + 1] = L["REP_PLACE_" .. place:upper()] end
			end
			route[#route + 1] = { id = m.id, n = m.n, from = m.from, where = table.concat(where, ", ") }
		end
	end
	table.sort(bags, function(a, b) return itemName(a.id) < itemName(b.id) end)
	table.sort(route, function(a, b) return itemName(a.id) < itemName(b.id) end)
	list[#list + 1] = { label = L.REP_AH_BAGS }
	for _, e in ipairs(bags) do list[#list + 1] = e end
	if #bags == 0 then list[#list + 1] = { text = L.REP_AH_NONE } end
	if #route > 0 then
		list[#list + 1] = { label = L.REP_AH_ROUTE, right = L.REP_AH_COUNT:format(#route) }
		for _, e in ipairs(route) do
			local c = Hydre.db.chars[e.from]
			e.sub = (c and T:Wrap(Data:DisplayName(c), c.class or "text") or "?") .. " · " .. e.where
			e.kind = "route"
			list[#list + 1] = e
		end
	end
	return list, #bags, count
end

local function showSel(y, count)
	local s = panel.sel
	s:ClearAllPoints()
	s:SetPoint("TOPLEFT", 0, -y)
	s:SetPoint("TOPRIGHT", 0, -y)
	s:Show()
	-- prix
	local priced = pick.best ~= nil
	s.low:SetShown(priced)
	s.lowCoins:SetShown(priced)
	s.set:SetShown(priced and pick.price ~= nil)
	s.setCoins:SetShown(priced and pick.price ~= nil)
	s.state:SetShown(not priced or pick.mine)
	if priced then
		s.lowCoins:SetAmount(pick.best)
		s.lowCoins:ClearAllPoints()
		s.lowCoins:SetPoint("LEFT", s.low, "RIGHT", 8, 0)
		s.setCoins:SetAmount(pick.price or 0, false, "accent")
		s.setCoins:ClearAllPoints()
		s.setCoins:SetPoint("TOPRIGHT", s, "TOPRIGHT", 0, -4)
		s.set:ClearAllPoints()
		s.set:SetPoint("RIGHT", s.setCoins, "LEFT", -8, 0)
		if pick.mine then
			s.low:Hide()
			s.lowCoins:Hide()
			s.state:SetText(L.REP_AH_MINE)
		end
	else
		s.state:SetText(pick.searching and L.REP_AH_SEARCHING or L.REP_AH_NO_OFFER)
	end
	-- quantité : de 1 à ce qu'il a (cachée pour un objet seul)
	local have = count[pick.id] or 1
	s.qtyLabel:SetShown(have > 1)
	s.qty:SetShown(have > 1)
	if have > 1 then
		s.qty:SetRange(1, have)
		s.qty:SetValue(module.db.sellQty and module.db.sellQty[pick.id] or have)
	end
	-- durée
	local d = duration()
	for i, b in ipairs(s.durs) do
		b.text:SetTextColor(T:RGB(i == d and "white" or "text2"))
		b:SetBorderColor(i == d and "accent" or "line2")
	end
end

function UI:Refresh()
	if not (panel and panel:IsShown()) then return end
	local c = Data:Current()
	if not c then return end
	panel.who:SetText(Data:DisplayName(c))
	panel.who:SetTextColor(T:RGB(c.class or "text"))
	local list, nBags, count = entries()
	panel.count:SetText(L.REP_AH_COUNT:format(nBags))
	panel.auto:SetChecked(module.db.hvAuto)
	for _, r in ipairs(panel.rows) do r:Hide() end
	panel.sel:Hide()
	local height = panel.list:GetHeight() or 400
	panel.offset = math.max(0, math.min(panel.offset or 0, #list - 1))
	local y, i = 0, 0
	for k = panel.offset + 1, #list do
		local e = list[k]
		local extra = (e.kind == "bag" and e.id == pick.id) and SEL_H or 0
		if y + ROW + extra > height then break end
		i = i + 1
		local r = line(i)
		r.id, r.kind = e.id, e.kind
		for _, w in ipairs({ r.label, r.right, r.sep, r.icon, r.name, r.n, r.sub, r.dot, r.hover }) do w:Hide() end
		r:SetHeight(ROW + extra)
		if e.label then
			r:SetHeight(ROW)
			r.label:SetText(T:SmallCaps(e.label))
			r.right:SetText(e.right or "")
			r.label:Show()
			r.right:Show()
			r.sep:Show()
		elseif e.id then
			local okI, icon = call(_G.C_Item and _G.C_Item.GetItemIconByID, e.id)
			local okQ, q = call(_G.C_Item and _G.C_Item.GetItemQualityByID, e.id)
			local qc = "q" .. tostring(okQ and safe(q) or 1)
			r.icon:SetItem(okI and safe(icon) or nil, qc)
			r.name:SetText(itemName(e.id))
			r.name:SetTextColor(T:RGB(qc))
			r.n:SetText("×" .. e.n)
			r.n:SetTextColor(T:RGB(e.kind == "route" and "text2" or "text"))
			r.sub:SetText(e.sub or "")
			for _, w in ipairs({ r.icon, r.name, r.n, r.sub }) do w:Show() end
			if extra > 0 then
				r.hover:Show()
				r.dot:ClearAllPoints()
				r.dot:SetPoint("LEFT", r.name, "LEFT", math.min(math.ceil(r.name:GetStringWidth()), 260) + 6, 0)
				r.dot:Show()
				showSel(y + ROW, count)
			end
		else
			r.name:SetText(e.text or "")
			r.name:SetTextColor(T:RGB("text3"))
			r.name:Show()
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r:Show()
		y = y + ROW + extra
	end
	Hydre:After(0, function() if panel:IsShown() then Widgets:Redraw(panel.list) end end)
end

---------------------------------------------------------------------------
-- Mise en vente
---------------------------------------------------------------------------
-- Clic gauche : l'objet dans la case de vente du jeu ; le jeu le cherche, le prix suit (Results).
function UI:Pick(id)
	local ah = ahFrame()
	if not ah then return end
	local _, at = readBags()
	local p = at[id]
	local IL = _G.ItemLocation
	if not (p and IL and IL.CreateFromBagAndSlot) then return end
	local okL, loc = call(IL.CreateFromBagAndSlot, IL, p.bag, p.slot)
	if not okL then return end
	pick = { id = id, searching = true }
	call(ah.SetPostItem, ah, loc)
	-- le cadre de vente du jeu se remplit d'abord avec ses valeurs : la quantité retenue ensuite
	Hydre:After(0.2, function() applyQuantity(id) end)
	self:Refresh()
end

-- Résultats de la recherche du jeu (marchandise : n° d'objet ; objet : sa clé).
function UI:Results(id, itemKey)
	if not (pick.id and pick.id == id) then return end
	local AH = _G.C_AuctionHouse
	if not AH then return end
	local offers = {}
	if itemKey then
		local okN, n = call(AH.GetNumItemSearchResults, itemKey)
		for i = 1, (okN and safe(n) or 0) do
			local ok, r = call(AH.GetItemSearchResultInfo, itemKey, i)
			if ok and type(r) == "table" and safe(r.buyoutAmount) then
				offers[#offers + 1] = { price = r.buyoutAmount, mine = safe(r.containsOwnerItem) and true or false }
			end
		end
	else
		local okN, n = call(AH.GetNumCommoditySearchResults, id)
		for i = 1, (okN and safe(n) or 0) do
			local ok, r = call(AH.GetCommoditySearchResultInfo, id, i)
			if ok and type(r) == "table" and safe(r.unitPrice) then
				local own, qty = safe(r.numOwnerItems) or 0, safe(r.quantity) or 0
				offers[#offers + 1] = { price = r.unitPrice, mine = own > 0 and own >= qty }
			end
		end
	end
	local okC, copper = call(AH.SupportsCopperValues)
	local step = (okC and copper == false) and 100 or 1
	local price, best = Stash:Undercut(offers, step)
	pick.searching = false
	pick.price, pick.best, pick.mine = price, best, price ~= nil and price == best
	-- après le jeu (qui met la moins chère d'abord)
	Hydre:After(0.2, function()
		applyPrice(id)
		applyQuantity(id)
	end)
	self:Refresh()
end

---------------------------------------------------------------------------
-- Ouverture, fermeture (branchées par Repaire.lua)
---------------------------------------------------------------------------
function UI:Show()
	local f = ahFrame()
	if not (module and f and isHv()) then return end
	if not panel then build() end
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", f, "TOPRIGHT", 8, 0)
	panel:Show()
	Widgets:Follow(panel, ahFrame, function() UI:Hide() end)
	self:Refresh()
	Hydre:After(0.3, function() if panel then Widgets:Redraw(panel) end end)
end

function UI:Hide()
	if panel then panel:Hide() end
end

function UI:Opened()
	open, closed, pick = true, false, {}
	-- le cadre du jeu s'affiche un instant après l'évènement
	Hydre:After(0.3, function()
		if not open then return end
		-- objet posé dans la case de vente par le joueur (clic droit dans ses sacs) : le panneau s'ouvre, même
		-- quand il ne s'ouvre pas tout seul ; et il suit l'objet
		local ah = _G.AuctionHouseFrame
		if not hooked and ah and ah.SetPostItem then
			hooked = true
			_G.hooksecurefunc(ah, "SetPostItem", function(_, loc)
				if not (open and module and module.running and isHv()) then return end
				local ok, id = call(_G.C_Item and _G.C_Item.GetItemID, loc)
				if ok and id and id ~= pick.id then pick = { id = id, searching = true } end
				if not (panel and panel:IsShown()) and not closed then UI:Show() else UI:Refresh() end
			end)
		end
		if module.db.hvAuto then UI:Show() end
	end)
end

function UI:Closed()
	open, pick = false, {}
	self:Hide()
end

function UI:Stop()
	open, pick = false, {}
	self:Hide()
end

function UI:Changed()
	if panel and panel:IsShown() then self:Refresh() end
end
