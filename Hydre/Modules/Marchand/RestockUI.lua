-- Hydre, module Marchand : rubrique « Marchand », onglet « Réassort » (maquette validée :
-- docs/maquette-marchand-reassort.png). À gauche les persos (objets suivis, suggestions, ce qui manque) ; à droite la
-- liste du perso choisi (ce qu'il a dans ses sacs, quantité à garder, à acheter, prix s'il est connu), « Ajouter un
-- objet » (recherche, ou objet glissé sur la liste), puis la section « Suggéré » (composants de ses sorts). En bas,
-- les réglages de l'achat chez le marchand (étape 2, 0.7.43) : acheter tout seul, plafond par passage.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local M = Hydre.Marchand.Calc
local UI = {}
Hydre.Marchand.RestockUI = UI

local module, page
local LEFT_W, RX = 220, 265            -- colonne des persos ; début de la liste
local CHAR_H, ROW_H, TOP = 37, 40, 40  -- hauteurs ; haut des listes (sous les onglets)
local X_HAS, X_KEEP, X_BUY = 345, 440, 520 -- bords droits des colonnes, depuis RX
local ICON = 18
local SET_H = 110 -- réglages, en bas de la liste

local function db() return module.db end

local function itemName(id)
	local I = _G.C_Item
	local ok, name = pcall(I and I.GetItemNameByID or function() end, id)
	if ok and type(name) == "string" and not (_G.issecretvalue and _G.issecretvalue(name)) and name ~= "" then
		return name
	end
	return Hydre.db.itemNames[id] or ("#" .. id)
end

local function itemLook(id)
	local I = _G.C_Item
	if not I then return nil, "q1" end
	local okI, icon = pcall(I.GetItemIconByID or function() end, id)
	local okQ, q = pcall(I.GetItemQualityByID or function() end, id)
	if _G.issecretvalue and ((okI and _G.issecretvalue(icon)) or (okQ and _G.issecretvalue(q))) then return nil, "q1" end
	return okI and icon or nil, "q" .. tostring(okQ and q or 1)
end

local function bagCount(key, id)
	local c = Data:Get(key)
	local _, by = Hydre.Inventory:Count(c, id)
	return by.bags or 0
end

local function listOf(key)
	local d = db()
	d.restock[key] = d.restock[key] or {}
	return d.restock[key]
end

---------------------------------------------------------------------------
-- Pièces
---------------------------------------------------------------------------
local function header(parent, text, x, right)
	local l = Widgets:Label(parent, text)
	if right then
		l:SetPoint("TOPRIGHT", parent, "TOPLEFT", x, -TOP)
		l:SetJustifyH("RIGHT")
	else
		l:SetPoint("TOPLEFT", x, -TOP)
	end
	return l
end

-- Case de la quantité (on tape un nombre, Entrée) : comme celles du mode édition.
local function keepBox(parent, onSet)
	local box = CreateFrame("EditBox", nil, parent)
	box:SetSize(48, 20)
	box:SetAutoFocus(false)
	box:SetJustifyH("RIGHT")
	box:SetTextInsets(4, 7, 0, 0)
	box:SetMaxLetters(4)
	box:SetNumeric(true)
	T:Apply(box, "text", "text")
	local bg = box:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(box, "line2")
	box.shown = Widgets:Text(box, "text", "text")
	box.shown:SetPoint("RIGHT", -7, 0)
	function box:SetNumber(v, dim)
		self.value = v
		self.shown:SetText(tostring(v))
		self.shown:SetTextColor(T:RGB(dim and "text2" or "text"))
	end
	box:SetScript("OnEditFocusGained", function(self)
		self.shown:Hide()
		self:SetText(tostring(self.value or ""))
		self:HighlightText()
		self:SetBorderColor("accent")
	end)
	box:SetScript("OnEditFocusLost", function(self)
		self:SetText("")
		self.shown:Show()
		self:SetBorderColor("line2")
	end)
	box:SetScript("OnEnterPressed", function(self)
		local n = tonumber(self:GetText() or "")
		self:ClearFocus()
		if n then onSet(self, n) end
	end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnter", function(self) Widgets:ShowTooltip(self, L.MAR_KEEP_TIP_T, L.MAR_KEEP_TIP) end)
	box:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	return box
end

-- Ligne d'un perso (colonne de gauche).
local function charRow(i)
	local r = page.chars[i]
	if r then return r end
	r = CreateFrame("Button", nil, page)
	r:SetSize(LEFT_W, CHAR_H)
	r.sel = r:CreateTexture(nil, "BACKGROUND")
	r.sel:SetPoint("TOPLEFT", -7, 0)
	r.sel:SetPoint("BOTTOMRIGHT", 5, 1)
	r.sel:SetColorTexture(T:RGB("tile"))
	r.icon = Widgets:ClassIcon(r, ICON)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 26, -4)
	r.name:SetWidth(LEFT_W - 100)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	r.miss = Widgets:Text(r, "small", "gold")
	r.miss:SetPoint("RIGHT", 0, 0)
	r.miss:SetJustifyH("RIGHT")
	r.miss:SetWidth(90)
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	r:SetScript("OnClick", function(self)
		page.sel = self.key
		page.offset = 0
		UI:Refresh()
	end)
	page.chars[i] = r
	return r
end

-- Ligne d'un objet (suivi ou suggéré).
local function itemRow(i)
	local r = page.items[i]
	if r then return r end
	r = CreateFrame("Button", nil, page.right)
	r:SetHeight(ROW_H)
	r:SetPoint("LEFT", 0, 0)
	r:SetPoint("RIGHT", 0, 0)
	r:RegisterForClicks("RightButtonUp")
	r.icon = Widgets:ClassIcon(r, ICON)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 26, -5)
	r.name:SetWidth(X_HAS - 70)
	r.why = Widgets:Text(r, "small", "text3")
	r.why:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	r.why:SetWidth(X_HAS - 40)
	r.has = Widgets:Text(r, "text", "text2")
	r.has:SetPoint("RIGHT", r, "LEFT", X_HAS, 0)
	r.has:SetJustifyH("RIGHT")
	r.keep = keepBox(r, function(box, n)
		local row = box:GetParent()
		if row.suggested then
			row.suggested.keep = M:Keep(n) or row.suggested.keep
			box:SetNumber(row.suggested.keep, true)
			return
		end
		local list = listOf(page.sel)
		local k = M:Keep(n)
		if k then
			list[row.id] = list[row.id] or {}
			list[row.id].keep = k
		else
			list[row.id] = nil -- 0 : plus suivi
		end
		UI:Refresh()
	end)
	r.keep:SetPoint("RIGHT", r, "LEFT", X_KEEP, 0)
	r.buy = Widgets:Text(r, "text", "gold")
	r.buy:SetPoint("RIGHT", r, "LEFT", X_BUY, 0)
	r.buy:SetJustifyH("RIGHT")
	r.price = Widgets:Coins(r, "text")
	r.price:SetPoint("RIGHT", 0, 0)
	r.noPrice = Widgets:Text(r, "text", "text3", "-")
	r.noPrice:SetPoint("RIGHT", 0, 0)
	-- suggestion : « Ajouter » et « Non »
	r.no = Widgets:Button(r, L.MAR_NO, false, function(self)
		local row = self:GetParent()
		local d = db()
		d.refused[page.sel] = d.refused[page.sel] or {}
		d.refused[page.sel][row.id] = true
		UI:Refresh()
	end)
	r.no:SetPoint("RIGHT", 0, 0)
	r.yes = Widgets:Button(r, L.MAR_YES, true, function(self)
		local row = self:GetParent()
		local s = row.suggested
		listOf(page.sel)[row.id] = { keep = s.keep, why = s.why }
		UI:Refresh()
	end)
	r.yes:SetPoint("RIGHT", r.no, "LEFT", -8, 0)
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	r:SetScript("OnClick", function(self)
		if self.suggested or not self.id then return end
		listOf(page.sel)[self.id] = nil -- clic droit : plus suivi
		UI:Refresh()
	end)
	r:SetScript("OnEnter", function(self)
		if self.id then Widgets:ShowGameTip(self, "item", self.id, { "TOPLEFT", self, "BOTTOMLEFT", 26, -4 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	page.items[i] = r
	return r
end

-- Ajoute un objet à la liste du perso choisi.
local function add(id)
	if not (page and page.sel and id) then return end
	local list = listOf(page.sel)
	if not list[id] then list[id] = { keep = M.REAGENTS[id] or M.KEEP_DEFAULT } end
	UI:Refresh()
end

local function cursorItem()
	local ok, kind, id = pcall(_G.GetCursorInfo)
	if not ok or kind ~= "item" or type(id) ~= "number" then return nil end
	if _G.issecretvalue and _G.issecretvalue(id) then return nil end
	return id
end

local function dropped()
	local id = cursorItem()
	if id then
		_G.ClearCursor()
		add(id)
	end
end

-- « Ajouter un objet » : on tape un nom, les objets connus du compte qui le contiennent sont proposés.
local function searchBox(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(280, 22)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(f, "line2")
	local glass = f:CreateTexture(nil, "ARTWORK")
	glass:SetTexture(T.tex.search)
	glass:SetSize(12, 12)
	glass:SetPoint("LEFT", 8, 0)
	glass:SetVertexColor(T:RGB("text3"))
	local box = CreateFrame("EditBox", nil, f)
	box:SetPoint("TOPLEFT", 26, 0)
	box:SetPoint("BOTTOMRIGHT", -8, 0)
	box:SetAutoFocus(false)
	box:SetMaxLetters(60)
	T:Apply(box, "small", "text")
	local hint = Widgets:Text(f, "small", "text3", L.MAR_ADD)
	hint:SetPoint("LEFT", box, "LEFT", 0, 0)
	local function look() hint:SetShown((box:GetText() or "") == "" and not box:HasFocus()) end
	local function results()
		local text = box:GetText() or ""
		if #text < 2 then return end
		local items = {}
		for _, id in ipairs(Hydre.Inventory:Find(text, 8)) do
			items[#items + 1] = { id, itemName(id) }
		end
		Widgets:HideMenu() -- même cadre : un second appel le fermerait
		if #items == 0 then return end
		Widgets:Menu(f, L.MAR_ADD, items, nil, function(id)
			box:SetText("")
			box:ClearFocus()
			add(id)
		end)
	end
	box:SetScript("OnTextChanged", function(_, user)
		look()
		if user then results() end
	end)
	box:SetScript("OnEditFocusGained", function() f:SetBorderColor("accent") look() end)
	box:SetScript("OnEditFocusLost", function() f:SetBorderColor("line2") look() end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	box:SetScript("OnReceiveDrag", dropped)
	f:EnableMouse(true)
	f:SetScript("OnMouseDown", function() if cursorItem() then dropped() else box:SetFocus() end end)
	f:SetScript("OnReceiveDrag", dropped)
	f:SetScript("OnEnter", function(self) Widgets:ShowTooltip(self, L.MAR_ADD, L.MAR_ADD_TIP) end)
	f:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	look()
	return f
end

---------------------------------------------------------------------------
-- Écran
---------------------------------------------------------------------------
function UI:SetModule(m) module = m end

function UI:Build(root, m)
	module = m or module
	page = root
	root.chars, root.items, root.offset = {}, {}, 0
	-- onglet (un seul pour l'instant : la vente viendra à l'étape 3)
	local tab = Widgets:Text(root, "text", "white", L.MAR_TAB_RESTOCK)
	tab:SetPoint("TOPRIGHT", 0, 0)
	local tl = Widgets:Line(root, "text", "ARTWORK")
	tl:SetPoint("TOPLEFT", tab, "BOTTOMLEFT", 0, -3)
	tl:SetPoint("TOPRIGHT", tab, "BOTTOMRIGHT", 0, -3)
	-- persos
	header(root, L.MAR_H_CHAR, 0)
	header(root, L.MAR_H_MISSING, LEFT_W, true)
	local l1 = Widgets:Line(root, "line")
	l1:SetPoint("TOPLEFT", 0, -(TOP + 16))
	l1:SetSize(LEFT_W, 1)
	-- liste du perso choisi
	local right = CreateFrame("Frame", nil, root)
	right:SetPoint("TOPLEFT", RX, -(TOP + 22))
	right:SetPoint("BOTTOMRIGHT", 0, SET_H)
	right:EnableMouseWheel(true)
	right:SetScript("OnMouseWheel", function(_, delta)
		page.offset = math.max(0, (page.offset or 0) - delta)
		UI:Refresh()
	end)
	right:EnableMouse(true)
	right:SetScript("OnReceiveDrag", dropped)
	right:SetScript("OnMouseUp", function() if cursorItem() then dropped() end end)
	root.right = right
	root.who = Widgets:Text(root, "name", "text")
	root.who:SetPoint("TOPLEFT", RX, 0)
	root.whoSub = Widgets:Text(root, "small", "text2")
	root.whoSub:SetPoint("BOTTOMLEFT", root.who, "BOTTOMRIGHT", 8, 1)
	header(root, L.MAR_H_ITEM, RX)
	header(root, L.MAR_H_HAS, RX + X_HAS, true)
	header(root, L.MAR_H_KEEP, RX + X_KEEP, true)
	header(root, L.MAR_H_BUY, RX + X_BUY, true)
	local hp = Widgets:Label(root, L.MAR_H_PRICE)
	hp:SetPoint("TOPRIGHT", 0, -TOP)
	local l2 = Widgets:Line(root, "line")
	l2:SetPoint("TOPLEFT", RX, -(TOP + 16))
	l2:SetPoint("TOPRIGHT", 0, -(TOP + 16))
	root.search = searchBox(right)
	root.sugLabel = Widgets:Label(right, "")
	root.sugMore = CreateFrame("Button", nil, right)
	root.sugMore.text = Widgets:Text(root.sugMore, "small", "text3")
	root.sugMore.text:SetPoint("RIGHT")
	root.sugMore:SetSize(160, 16)
	root.sugMore:SetScript("OnClick", function()
		db().refused[page.sel] = nil -- revoir les suggestions refusées
		UI:Refresh()
	end)
	root.sugMore:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("accent")) end)
	root.sugMore:SetScript("OnLeave", function(self) self.text:SetTextColor(T:RGB("text3")) end)
	root.sugLine = Widgets:Line(right, "line")
	root.totalLabel = Widgets:Label(right, L.MAR_TOTAL)
	root.total = Widgets:Coins(right, "text")
	root.totalNone = Widgets:Text(right, "text", "text3", "-")
	-- réglages de l'achat (un seul endroit : ici)
	local sl = Widgets:Line(root, "line")
	sl:SetPoint("BOTTOMLEFT", RX, SET_H - 12)
	sl:SetPoint("BOTTOMRIGHT", 0, SET_H - 12)
	local function setting(y, title, sub)
		local t = Widgets:Text(root, "text", "text", title)
		t:SetPoint("BOTTOMLEFT", RX, y + 16)
		local d = Widgets:Text(root, "small", "text3", sub)
		d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -4)
	end
	setting(52, L.MAR_AUTO, L.MAR_AUTO_SUB)
	local sw = Widgets:Switch(root, function(checked) module.db.autoBuy = checked end)
	sw:SetPoint("BOTTOMRIGHT", 0, 64)
	root.autoSwitch = sw
	setting(6, L.MAR_CAP, L.MAR_CAP_SUB)
	local cap = Widgets:Slider(root, {
		min = 1, max = 100, step = 1, width = 170,
		format = function(v) return L.MAR_PO:format(v) end,
		onChange = function(v) module.db.maxSpend = v end,
	})
	cap:SetPoint("BOTTOMRIGHT", 0, 14)
	root.capSlider = cap
end

-- Persos : d'abord celui en jeu, puis ceux qui ont une liste ou des suggestions, puis les autres ; par nom.
local function charList()
	local d, me = db(), Data:Key()
	local list = {}
	for key, c in pairs(Hydre.db.chars) do
		local n = 0
		for _ in pairs(d.restock[key] or {}) do n = n + 1 end
		local sug = M:Suggestions(d.suggest[key], d.restock[key], d.refused[key])
		list[#list + 1] = { key = key, c = c, n = n, sug = #sug }
	end
	table.sort(list, function(a, b)
		if (a.key == me) ~= (b.key == me) then return a.key == me end
		local wa, wb = a.n + a.sug > 0, b.n + b.sug > 0
		if wa ~= wb then return wa end
		return Data:DisplayName(a.c) < Data:DisplayName(b.c)
	end)
	return list
end

local function fillItem(r, id, name, why, have, keep, dim)
	r.id = id
	local icon, q = itemLook(id)
	r.icon:SetItem(icon, q)
	r.name:SetText(name)
	r.name:SetTextColor(T:RGB(dim and "text2" or "text"))
	r.why:SetText(why or "")
	r.has:SetText(Hydre:FormatNumber(have))
	r.has:SetTextColor(T:RGB(dim and "text3" or "text2"))
	r.keep:SetNumber(keep, dim)
end

function UI:Refresh()
	if not (page and page:IsVisible() and module) then return end
	local d = db()
	page.autoSwitch:SetChecked(d.autoBuy)
	page.capSlider:SetValue(d.maxSpend or 5)
	local chars = charList()
	if not (page.sel and Hydre.db.chars[page.sel]) then page.sel = Data:Key() or (chars[1] and chars[1].key) end
	-- colonne des persos
	local h = page:GetHeight()
	if not h or h < 100 then h = 500 end -- tout premier affichage : taille pas encore calculée
	local maxChars = math.floor((h - TOP - 26) / CHAR_H)
	for i, r in ipairs(page.chars) do if i > #chars or i > maxChars then r:Hide() end end
	for i, it in ipairs(chars) do
		if i > maxChars then break end
		local r = charRow(i)
		r.key = it.key
		r:SetPoint("TOPLEFT", 0, -(TOP + 22 + (i - 1) * CHAR_H))
		r.icon:SetClass(it.c.class)
		r.name:SetText(Data:DisplayName(it.c))
		r.name:SetTextColor(T:RGB(it.c.class or "text"))
		local sub = it.n > 0 and L.MAR_N_ITEMS:format(it.n) or L.MAR_N_NONE
		if it.sug > 0 then sub = sub .. L.MAR_N_SUGG:format(it.sug) end
		r.sub:SetText(sub)
		-- ce qui manque : le premier objet qui manque (« 154 Flèches »), sinon « ok »
		local rows = M:Plan(d.restock[it.key], function(id) return bagCount(it.key, id) end, d.prices, itemName)
		local first, missing = nil, 0
		for _, row in ipairs(rows) do
			if row.buy > 0 then
				missing = missing + 1
				first = first or row
			end
		end
		if first then
			r.miss:SetText(L.MAR_MISS_V:format(first.buy, itemName(first.id)))
			r.miss:SetTextColor(T:RGB("gold"))
		else
			r.miss:SetText(it.n > 0 and L.MAR_OK or "")
			r.miss:SetTextColor(T:RGB("text3"))
		end
		r.sel:SetShown(it.key == page.sel)
		r:Show()
	end
	-- liste du perso choisi
	local key = page.sel
	local c = key and Hydre.db.chars[key]
	if not c then return end
	page.who:SetText(Data:DisplayName(c))
	page.who:SetTextColor(T:RGB(c.class or "text"))
	page.whoSub:SetText(L.MAR_WHO:format(Data:ClassName(c):lower(), c.level or 0))
	local rows, total = M:Plan(d.restock[key], function(id) return bagCount(key, id) end, d.prices, itemName)
	local sugs = M:Suggestions(d.suggest[key], d.restock[key], d.refused[key])
	local nRefused = 0
	for id in pairs(d.refused[key] or {}) do if (d.suggest[key] or {})[id] then nRefused = nRefused + 1 end end
	-- éléments à poser, de haut en bas : objets suivis, recherche, titre « Suggéré », suggestions, total
	local seq = {}
	for _, row in ipairs(rows) do seq[#seq + 1] = { kind = "item", row = row } end
	seq[#seq + 1] = { kind = "search" }
	if #sugs > 0 or nRefused > 0 then
		seq[#seq + 1] = { kind = "sugLabel" }
		for _, s in ipairs(sugs) do seq[#seq + 1] = { kind = "sug", s = s } end
	end
	seq[#seq + 1] = { kind = "total" }
	local HEIGHTS = { item = ROW_H, sug = ROW_H, search = 40, sugLabel = 34, total = 30 }
	local room = page.right:GetHeight()
	if not room or room < 60 then room = h - TOP - 22 - SET_H end
	local need = 0
	for _, e in ipairs(seq) do need = need + HEIGHTS[e.kind] end
	-- défilement : on saute les premiers éléments tant que la fin ne tient pas
	local skip = 0
	if need > room then
		local maxSkip = 0
		local acc = need
		while acc > room and maxSkip < #seq - 1 do
			maxSkip = maxSkip + 1
			acc = acc - HEIGHTS[seq[maxSkip].kind]
		end
		page.offset = math.min(page.offset or 0, maxSkip)
		skip = page.offset
	else
		page.offset = 0
	end
	for _, r in ipairs(page.items) do r:Hide() end
	page.search:Hide()
	page.sugLabel:Hide()
	page.sugMore:Hide()
	page.sugLine:Hide()
	page.totalLabel:Hide()
	page.total:Hide()
	page.totalNone:Hide()
	local y, n = 0, 0
	for i = skip + 1, #seq do
		local e = seq[i]
		local h = HEIGHTS[e.kind]
		if y + h > room then break end
		if e.kind == "item" or e.kind == "sug" then
			n = n + 1
			local r = itemRow(n)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -y)
			r:SetPoint("TOPRIGHT", 0, -y)
			if e.kind == "item" then
				local row = e.row
				r.suggested = nil
				fillItem(r, row.id, itemName(row.id), row.why, row.have, row.keep, false)
				r.buy:SetText(row.buy > 0 and Hydre:FormatNumber(row.buy) or "-")
				r.buy:SetTextColor(T:RGB(row.buy > 0 and "gold" or "text3"))
				r.buy:Show()
				if row.cost and row.buy > 0 then
					r.price:SetAmount(row.cost)
					r.price:Show()
					r.noPrice:Hide()
				else
					r.price:Hide()
					r.noPrice:Show()
				end
				r.yes:Hide()
				r.no:Hide()
			else
				local s = e.s
				r.suggested = s
				fillItem(r, s.id, itemName(s.id), L.MAR_SUG_WHY:format(s.why), bagCount(key, s.id), s.keep, true)
				r.buy:Hide()
				r.price:Hide()
				r.noPrice:Hide()
				r.yes:Show()
				r.no:Show()
			end
			r:Show()
		elseif e.kind == "search" then
			page.search:ClearAllPoints()
			page.search:SetPoint("TOPLEFT", 0, -(y + 9))
			page.search:Show()
		elseif e.kind == "sugLabel" then
			page.sugLabel:SetText(T:SmallCaps(L.MAR_SUGGEST:format(Data:ClassName(c):lower())))
			page.sugLabel:ClearAllPoints()
			page.sugLabel:SetPoint("TOPLEFT", 0, -(y + 12))
			page.sugLabel:Show()
			if nRefused > 0 then
				page.sugMore.text:SetText(L.MAR_REFUSED:format(nRefused))
				page.sugMore:ClearAllPoints()
				page.sugMore:SetPoint("TOPRIGHT", 0, -(y + 10))
				page.sugMore:Show()
			end
			page.sugLine:ClearAllPoints()
			page.sugLine:SetPoint("TOPLEFT", 0, -(y + 28))
			page.sugLine:SetPoint("TOPRIGHT", 0, -(y + 28))
			page.sugLine:Show()
		elseif e.kind == "total" then
			page.totalLabel:ClearAllPoints()
			page.totalLabel:SetPoint("TOPLEFT", 0, -(y + 14))
			page.totalLabel:Show()
			if total > 0 then
				page.total:SetAmount(total, false, "gold")
				page.total:ClearAllPoints()
				page.total:SetPoint("TOPRIGHT", 0, -(y + 12))
				page.total:Show()
			else
				page.totalNone:ClearAllPoints()
				page.totalNone:SetPoint("TOPRIGHT", 0, -(y + 12))
				page.totalNone:Show()
			end
		end
		y = y + h
	end
end
