-- Hydre, module Marchand, étape 3 (0.7.44) : onglet « Vente » de la rubrique Marchand (maquette validée :
-- docs/maquette-marchand-vente.png). À gauche les réglages (vendre les gris, la liste « à vendre », tout seul), ce
-- que les ventes ont rapporté sur 30 jours et par perso ; à droite la liste « À vendre » et la liste « Jamais vendre »
-- (communes au compte), chacune avec « Ajouter un objet ».
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local M = Hydre.Marchand.Calc
local UI = {}
Hydre.Marchand.SaleUI = UI

local module, page
local LW, RX, TOP = 380, 450, 40 -- largeur de la colonne de gauche ; début de celle de droite ; haut (sous les onglets)
local ROW_H, ICON = 32, 18
local MAX_SELL, MAX_KEEP, MAX_CHARS = 8, 5, 8

local function itemName(id)
	local ok, name = pcall(_G.C_Item and _G.C_Item.GetItemNameByID or function() end, id)
	if ok and type(name) == "string" and not (_G.issecretvalue and _G.issecretvalue(name)) and name ~= "" then
		return name
	end
	return Hydre.db.itemNames[id] or ("#" .. id)
end

local function itemLook(id)
	local I = _G.C_Item
	if not I then return nil, 1 end
	local okI, icon = pcall(I.GetItemIconByID or function() end, id)
	local okQ, q = pcall(I.GetItemQualityByID or function() end, id)
	if _G.issecretvalue and ((okI and _G.issecretvalue(icon)) or (okQ and _G.issecretvalue(q))) then return nil, 1 end
	return okI and icon or nil, okQ and type(q) == "number" and q or 1
end

function UI:SetModule(m) module = m end

---------------------------------------------------------------------------
-- Pièces
---------------------------------------------------------------------------
-- Ligne d'un objet d'une des deux listes (« retirer » à droite).
local function itemRow(list, i, parent, which)
	local r = list[i]
	if r then return r end
	r = CreateFrame("Frame", nil, parent)
	r:SetHeight(ROW_H)
	r.icon = Widgets:ClassIcon(r, ICON)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 28, 0)
	r.name:SetWidth(300)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	r.del = CreateFrame("Button", nil, r)
	r.del.text = Widgets:Text(r.del, "small", "text3", L.MAR_REMOVE)
	r.del.text:SetPoint("RIGHT")
	r.del:SetSize(math.ceil(r.del.text:GetStringWidth()) + 4, 16)
	r.del:SetPoint("RIGHT", 0, 0)
	r.del:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("white")) end)
	r.del:SetScript("OnLeave", function(self) self.text:SetTextColor(T:RGB("text3")) end)
	r.del:SetScript("OnClick", function(self)
		local id = self:GetParent().id
		if which == "sell" then Hydre:UnmarkSell(id) else module.db[which][id] = nil end -- « à vendre » : liste du noyau
		UI:Refresh()
	end)
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.id then Widgets:ShowGameTip(self, "item", self.id, { "TOPRIGHT", self, "TOPLEFT", -8, 0 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	list[i] = r
	return r
end

local function section(parent, title)
	local s = {}
	s.label = Widgets:Label(parent, title)
	s.count = Widgets:Text(parent, "small", "text3")
	s.count:SetJustifyH("RIGHT")
	s.line = Widgets:Line(parent, "line")
	s.more = Widgets:Text(parent, "small", "text3")
	s.rows = {}
	return s
end

-- Pose une section à partir de y (dans la colonne de droite) ; rend le y suivant.
local function layout(s, y, ids, which, max, subOf)
	s.label:ClearAllPoints()
	s.label:SetPoint("TOPLEFT", RX, -y)
	s.count:ClearAllPoints()
	s.count:SetPoint("TOPRIGHT", 0, -y)
	s.count:SetText(L.MAR_N_OBJ:format(#ids))
	s.line:ClearAllPoints()
	s.line:SetPoint("TOPLEFT", RX, -(y + 16))
	s.line:SetPoint("TOPRIGHT", 0, -(y + 16))
	y = y + 22
	for _, r in ipairs(s.rows) do r:Hide() end
	for i, id in ipairs(ids) do
		if i > max then break end
		local r = itemRow(s.rows, i, page, which)
		r.id = id
		local icon, q = itemLook(id)
		r.icon:SetItem(icon, "q" .. q)
		r.name:SetText(itemName(id))
		r.name:SetTextColor(T:RGB(q >= 2 and ("q" .. q) or "text"))
		local sub = subOf and subOf(id, q) or ""
		r.sub:SetText(sub)
		r.name:ClearAllPoints()
		r.name:SetPoint("LEFT", 28, sub ~= "" and 7 or 0)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", RX, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r:Show()
		y = y + ROW_H
	end
	s.more:SetShown(#ids > max)
	if #ids > max then
		s.more:SetText(L.MAR_MORE:format(#ids - max))
		s.more:ClearAllPoints()
		s.more:SetPoint("TOPLEFT", RX + 28, -(y + 4))
		y = y + 20
	end
	return y + 10
end

local function sortedIds(set)
	local ids = {}
	for id in pairs(set or {}) do ids[#ids + 1] = id end
	table.sort(ids, function(a, b)
		local na, nb = itemName(a), itemName(b)
		if na ~= nb then return na < nb end
		return a < b
	end)
	return ids
end

---------------------------------------------------------------------------
-- Écran
---------------------------------------------------------------------------
function UI:Build(root, m)
	module = m or module
	page = root
	-- réglages (un seul endroit : ici)
	local opts = {
		{ "sellGrey", L.MAR_S_GREY, L.MAR_S_GREY_SUB },
		{ "sellMarked", L.MAR_S_MARKED, L.MAR_S_MARKED_SUB },
		{ "autoSell", L.MAR_S_AUTO, L.MAR_S_AUTO_SUB },
	}
	root.switches = {}
	local y = TOP
	for _, o in ipairs(opts) do
		local t = Widgets:Text(root, "text", "text", o[2])
		t:SetPoint("TOPLEFT", 0, -(y + 4))
		local d = Widgets:Text(root, "small", "text3", o[3])
		d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -4)
		local sw = Widgets:Switch(root, function(checked)
			module.db[o[1]] = checked
			if Hydre.Marchand.MerchantUI then Hydre.Marchand.MerchantUI:Refresh() end
		end)
		sw:SetPoint("TOPRIGHT", root, "TOPLEFT", LW, -(y + 8))
		root.switches[o[1]] = sw
		local ln = Widgets:Line(root, "line")
		ln:SetPoint("TOPLEFT", 0, -(y + 46))
		ln:SetSize(LW, 1)
		y = y + 54
	end
	-- gagné sur 30 jours
	y = y + 30
	local gl = Widgets:Label(root, L.MAR_EARNED)
	gl:SetPoint("TOPLEFT", 0, -y)
	root.earned = Widgets:Coins(root, "big")
	root.earned:SetPoint("TOPLEFT", 0, -(y + 20))
	root.earnedNone = Widgets:Text(root, "big", "text3", "-")
	root.earnedNone:SetPoint("TOPLEFT", 0, -(y + 20))
	root.earnedSub = Widgets:Text(root, "small", "text2")
	root.earnedSub:SetPoint("TOPLEFT", 0, -(y + 64))
	y = y + 100
	local hc = Widgets:Label(root, L.MAR_H_CHAR)
	hc:SetPoint("TOPLEFT", 0, -y)
	local hd = Widgets:Label(root, L.MAR_30D)
	hd:SetPoint("TOPRIGHT", root, "TOPLEFT", LW, -y)
	local lc = Widgets:Line(root, "line")
	lc:SetPoint("TOPLEFT", 0, -(y + 16))
	lc:SetSize(LW, 1)
	root.charY = y + 26
	root.chars = {}
	-- listes
	root.sell = section(root, L.MAR_SELL)
	root.keep = section(root, L.MAR_KEEP)
	root.sellSearch = Hydre.Marchand.RestockUI.SearchBox(root, function(id)
		Hydre:MarkSell(id)
		module.db.keep[id] = nil
		UI:Refresh()
	end)
	root.keepSearch = Hydre.Marchand.RestockUI.SearchBox(root, function(id)
		module.db.keep[id] = true
		Hydre:UnmarkSell(id)
		UI:Refresh()
	end)
end

local function charRow(i)
	local r = page.chars[i]
	if r then return r end
	r = CreateFrame("Frame", nil, page)
	r:SetSize(LW, 28)
	r.icon = Widgets:ClassIcon(r, ICON)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 28, 0)
	r.coins = Widgets:Coins(r, "text")
	r.coins:SetPoint("RIGHT", 0, 0)
	page.chars[i] = r
	return r
end

function UI:Refresh()
	if not (page and page:IsVisible() and module) then return end
	local d = module.db
	for key, sw in pairs(page.switches) do sw:SetChecked(d[key]) end
	-- gagné
	local total, n, by = M:Earned(d.sales, _G.time(), 30)
	page.earned:SetShown(total > 0)
	page.earnedNone:SetShown(total <= 0)
	if total > 0 then page.earned:SetAmount(total, true, "gain") end
	page.earnedSub:SetText(L.MAR_EARNED_SUB:format(n))
	for _, r in ipairs(page.chars) do r:Hide() end
	local i = 0
	for _, e in ipairs(by) do
		local c = Hydre.db.chars[e.key]
		if c and i < MAX_CHARS then
			i = i + 1
			local r = charRow(i)
			r.icon:SetClass(c.class)
			r.name:SetText(Data:DisplayName(c))
			r.name:SetTextColor(T:RGB(c.class or "text"))
			r.coins:SetAmount(e.copper, false, "gain")
			r:SetPoint("TOPLEFT", 0, -(page.charY + (i - 1) * 32))
			r:Show()
		end
	end
	-- listes « À vendre » et « Jamais vendre »
	local y = TOP
	y = layout(page.sell, y, sortedIds(Hydre.db.sellList), "sell", MAX_SELL, function(id)
		local e = Hydre.db.sellList[id]
		return e and (e.from == "de" and L.MAR_FROM_DE or (e.from == "notde" and L.MAR_FROM_NOTDE)) or ""
	end)
	page.sellSearch:ClearAllPoints()
	page.sellSearch:SetPoint("TOPLEFT", RX, -y)
	y = y + 60
	y = layout(page.keep, y, sortedIds(d.keep), "keep", MAX_KEEP, function(_, q)
		return q == 0 and L.MAR_KEEP_GREY or ""
	end)
	page.keepSearch:ClearAllPoints()
	page.keepSearch:SetPoint("TOPLEFT", RX, -y)
end
