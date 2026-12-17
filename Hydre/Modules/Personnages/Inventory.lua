-- Hydre, module Personnages : rubrique « Inventaire » (2.3). Maquette validée : docs/maquette-inventaire.png.
-- Recherche d'un objet sur tout le compte (majuscules et accents ignorés ; sans texte : tous les objets), filtre par
-- endroit (sacs, banque, porté, courrier), chez quel perso et combien ; au survol : le détail par perso et par endroit,
-- puis l'infobulle du jeu (caractéristiques). Ne lit que les relevés du noyau (Core/DataInventory.lua, DataMail.lua).
-- Clic droit (0.7.25, docs/maquette-inventaire-destination.png) : où va l'objet (perso Banque, perso HV, gardé sur
-- moi), choix rangé dans le noyau (Hydre:SetItemDest) et appliqué par Rangement ; proposé seulement si Rangement
-- tourne (Hydre:Roles). Une pastille suit alors le nom de l'objet.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local time = _G.time

local P = Hydre.Personnages
local Calc = P.Calc

local Inventory = {}
P.Inventory = Inventory

local PLACES = { "all", "bags", "bank", "worn", "mail" }
local PLACE_LABEL = { all = "INV_ALL", bags = "INV_BAGS", bank = "INV_BANK", worn = "INV_WORN", mail = "INV_MAIL" }
local PLACE_IN = { bags = "INV_IN_BAGS", bank = "INV_IN_BANK", worn = "INV_IN_WORN", mail = "INV_IN_MAIL" }
local ORDER = { "bags", "bank", "worn", "mail" }
-- mise en page (maquette / 2, depuis le haut à gauche de la rubrique)
local SEARCH_W, SEARCH_H, SEARCH_Y = 530, 30, 14
local LIST_LABEL, LIST_TOP, ROW_H = 84, 97, 46
local COL_NAME, COL_WHO, COL_WHERE, ICON = 36, 240, 501, 24
local PILL_H, PILL_GAP = 17, 6
local DETAIL_X = 36 -- les infobulles s'ouvrent sous la ligne, à partir du nom de l'objet

local page, module

---------------------------------------------------------------------------
-- Objets : icône et qualité lues dans le client (demandées au jeu si pas encore connues)
---------------------------------------------------------------------------
local asked = {} -- objets déjà demandés au jeu (une seule fois : pas de boucle si l'objet n'existe plus)

local function itemLook(id)
	local C_Item = _G.C_Item
	if not C_Item then return nil, "q1" end
	local icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
	local quality = C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(id)
	if quality == nil and not asked[id] and C_Item.RequestLoadItemDataByID then
		asked[id] = true
		pcall(C_Item.RequestLoadItemDataByID, id) -- réponse : ITEM_DATA_LOAD_RESULT, la liste se redessine
	end
	if _G.issecretvalue and (_G.issecretvalue(icon) or _G.issecretvalue(quality)) then return nil, "q1" end
	return icon, "q" .. tostring(quality or 1)
end

-- « 46 (sacs 26 · courrier 20) » ou « 40 (banque) »
local function ownerText(o)
	local parts = {}
	for _, where in ipairs(ORDER) do
		local n = o.by[where]
		if n then parts[#parts + 1] = { L[PLACE_IN[where]], n } end
	end
	local detail
	if #parts == 1 then
		detail = parts[1][1]
	else
		local list = {}
		for i, p in ipairs(parts) do list[i] = p[1] .. " " .. Hydre:FormatNumber(p[2]) end
		detail = table.concat(list, " · ")
	end
	return Hydre:FormatNumber(o.total) .. " " .. T:Wrap("(" .. detail .. ")", "text3")
end

---------------------------------------------------------------------------
-- Infobulle : détail par perso et par endroit, total, âge du relevé de la banque ; infobulle du jeu à côté
---------------------------------------------------------------------------
local function detailFor(item, now)
	local rows = {}
	local ages = {}
	for i, o in ipairs(item.owners) do
		rows[#rows + 1] = {
			i == 1 and L.INV_COL_WHO or nil,
			T:Wrap(Data:DisplayName(o.c), o.c.class or "text") .. "  " .. ownerText(o),
		}
		if o.by.bank then
			local name = Data:DisplayName(o.c)
			if not o.c.bankAt then
				ages[#ages + 1] = L.INV_BANK_NEVER:format(name)
			elseif now - o.c.bankAt > 3600 then
				ages[#ages + 1] = L.INV_BANK_AGE:format(name, Hydre:FormatDuration(now - o.c.bankAt))
			end
		end
	end
	rows[#rows + 1] = { false }
	rows[#rows + 1] = { L.INV_COL_TOTAL, Hydre:FormatNumber(item.total), "white" }
	return {
		title = item.name,
		titleColor = item.color,
		rows = rows,
		footer = #ages > 0 and table.concat(ages, "\n") or nil,
		anchor = "BELOW",
		x = DETAIL_X,
	}
end

-- Carte de l'objet (docs/maquette-infobulles.png) : sous les lignes du jeu, « Chez qui » (perso, endroits), le
-- total du compte et l'âge du relevé de la banque.
local function placeText(o)
	local list = {}
	for _, where in ipairs(ORDER) do
		local n = o.by[where]
		if n then list[#list + 1] = L[PLACE_IN[where]] .. " " .. Hydre:FormatNumber(n) end
	end
	return table.concat(list, " · ")
end

local function cardFor(item, now)
	local extra = { { label = L.INV_COL_WHO } }
	for _, o in ipairs(item.owners) do
		extra[#extra + 1] = { Data:DisplayName(o.c), o.c.class or "text", right = placeText(o), rightColor = "text2" }
	end
	extra[#extra + 1] = { false }
	extra[#extra + 1] = { L.INV_COL_TOTAL, "text2", right = Hydre:FormatNumber(item.total), rightColor = "white" }
	-- prix de l'hôtel des ventes (dernier relevé d'Auctionator, s'il est installé) et ce que le stock du compte
	-- rapporterait à ce prix (0.7.157)
	if Hydre.AH and Hydre.AH:Available() then
		local price = Hydre.AH:Price(item.id)
		extra[#extra + 1] = { L.INV_AH_PRICE, "text2", right = price and Hydre:FormatMoney(price) or L.INV_AH_NOPRICE,
			rightColor = price and "white" or "text3" }
		if price and (item.total or 0) > 1 then
			extra[#extra + 1] = { L.INV_AH_VALUE, "text2", right = Hydre:FormatMoney(price * item.total), rightColor = "gold" }
		end
	end
	local footer = detailFor(item, now).footer
	if footer then extra[#extra + 1] = { footer, "text3" } end
	if Hydre:Roles() then extra[#extra + 1] = { L.INV_DEST_TIP, "text3" } end -- clic droit : où va l'objet
	return extra
end
Inventory.CardFor = cardFor -- pour les tests

---------------------------------------------------------------------------
-- Lignes (liste virtuelle : autant de lignes que de place, remplies selon le défilement)
---------------------------------------------------------------------------
-- Pastille : capsule sombre à fin liseré, nom de l'endroit en gris (la quantité est dans l'infobulle).
-- Dessinée en trois morceaux (bouts arrondis, milieu étiré) pour garder des bouts bien ronds à toute largeur.
local function capsule(f, layer, inset, color, height)
	local h = (height or PILL_H) - inset * 2
	local parts = {}
	for i, tc in ipairs({ { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }) do
		local t = f:CreateTexture(nil, layer)
		t:SetTexture(T.tex.pill)
		t:SetTexCoord(tc[1], tc[2], 0, 1)
		t:SetVertexColor(T:RGB(color))
		t:SetHeight(h)
		parts[i] = t
	end
	parts[1]:SetWidth(h / 2)
	parts[1]:SetPoint("LEFT", inset, 0)
	parts[3]:SetWidth(h / 2)
	parts[3]:SetPoint("RIGHT", -inset, 0)
	parts[2]:SetPoint("LEFT", parts[1], "RIGHT")
	parts[2]:SetPoint("RIGHT", parts[3], "LEFT")
	return parts
end

local function makePill(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(PILL_H)
	capsule(f, "BORDER", 0, "line2")
	capsule(f, "ARTWORK", 1, "tile")
	f.text = Widgets:Text(f, "small", "text2")
	f.text:SetPoint("CENTER", 0, 0)
	function f:SetPlace(text)
		self.text:SetText(text)
		self:SetWidth(math.ceil(self.text:GetStringWidth()) + 18)
	end
	return f
end

-- Où va l'objet : menu du clic droit (perso Banque, perso HV, gardé sur moi, ou comme d'habitude).
local DEST_PILL = { bank = "INV_PILL_BANK", hv = "INV_PILL_HV", keep = "INV_PILL_KEEP" }
local function destMenu(r)
	local roles = Hydre:Roles()
	if not (roles and r.item) then return end
	local chars = Hydre.db.chars
	local function who(key)
		local c = key and chars[key]
		return c and Data:DisplayName(c) or L.INV_DEST_NOBODY
	end
	local id = r.item.id
	Widgets:HideGameTip(r)
	Widgets:HideDetail(r)
	Widgets:Menu(r, L.INV_DEST_TITLE:format(r.item.name or "?"), {
		{ false, L.INV_DEST_NORMAL, L.INV_DEST_NORMAL_SUB },
		{ "bank", L.INV_DEST_BANK, who(roles.bank), disabled = not roles.bank },
		{ "hv", L.INV_DEST_HV, who(roles.hv), disabled = not roles.hv },
		{ "keep", L.INV_DEST_KEEP, L.INV_DEST_KEEP_SUB },
	}, Hydre:ItemDest(id) or false, function(value) Hydre:SetItemDest(id, value or nil) end)
end

local function makeRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r:SetHeight(ROW_H)
	r:RegisterForClicks("RightButtonUp")
	r:SetScript("OnClick", function(self) destMenu(self) end)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -9, 0)
	r.hover:SetPoint("BOTTOMRIGHT", 9, 1)
	r.hover:SetColorTexture(T:Hollow())
	r.hover:SetAlpha(0)
	r.icon = Widgets:ClassIcon(r, ICON)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "name", "text")
	r.name:SetPoint("LEFT", COL_NAME, 0)
	r.name:SetWidth(COL_WHO - COL_NAME - 16)
	r.name:SetWordWrap(false)
	r.dest = makePill(r) -- « banque », « HV », « gardé » : où le joueur a dit que l'objet va
	r.who = Widgets:Text(r, "text", "text")
	r.who:SetPoint("LEFT", COL_WHO, 0)
	r.who:SetPoint("RIGHT", r, "LEFT", COL_WHERE - 10, 0)
	r.who:SetJustifyH("LEFT")
	r.who:SetWordWrap(false)
	r.pills = {}
	for i = 1, #ORDER do r.pills[i] = makePill(r) end
	r.total = Widgets:Text(r, "name", "text")
	r.total:SetPoint("RIGHT", 0, 0)
	r.total:SetJustifyH("RIGHT")
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	r:SetScript("OnEnter", function(self)
		self.hover:SetAlpha(0.6)
		if self.item then
			-- une seule carte sous le nom : l'objet (lignes du jeu), puis le détail d'Hydre ; sans lignes du jeu, le
			-- détail seul
			local now = time()
			if not Widgets:ShowGameTip(self, "item", self.item.id, { "TOPLEFT", self, "BOTTOMLEFT", DETAIL_X, -4 },
				cardFor(self.item, now)) then
				Widgets:ShowDetail(self, detailFor(self.item, now))
			end
		end
	end)
	r:SetScript("OnLeave", function(self)
		self.hover:SetAlpha(0)
		Widgets:HideDetail(self)
		Widgets:HideGameTip(self)
	end)
	return r
end

local function fillRow(r, item)
	r.item = item
	local icon, color = itemLook(item.id)
	item.color = color
	r.icon:SetItem(icon, color)
	r.name:SetText(item.name)
	r.name:SetTextColor(T:RGB(color))
	local dest = Hydre:Roles() and Hydre:ItemDest(item.id)
	if dest and DEST_PILL[dest] then
		r.dest:SetPlace(L[DEST_PILL[dest]])
		local room = COL_WHO - COL_NAME - 16 - r.dest:GetWidth() - 8
		r.name:SetWidth(math.max(40, room))
		r.dest:ClearAllPoints()
		r.dest:SetPoint("LEFT", r.name, "LEFT", math.min(math.ceil(r.name:GetStringWidth()), room) + 8, 0)
		r.dest:Show()
	else
		r.name:SetWidth(COL_WHO - COL_NAME - 16)
		r.dest:Hide()
	end
	local parts, here = {}, {}
	for i, o in ipairs(item.owners) do
		parts[i] = T:Wrap(Data:DisplayName(o.c), o.c.class or "text") .. " " .. T:Wrap(Hydre:FormatNumber(o.total), "text2")
		for where in pairs(o.by) do here[where] = true end
	end
	-- autant de persos que la colonne en tient en entier, puis « +N » pour les autres (tous dans l'infobulle)
	local room = COL_WHERE - 10 - COL_WHO
	local measure = r.who.GetUnboundedStringWidth or r.who.GetStringWidth
	for k = #parts, 1, -1 do
		local text = table.concat(parts, "    ", 1, k)
		if k < #parts then text = text .. "    " .. T:Wrap("+" .. (#parts - k), "text2") end
		r.who:SetText(text)
		if measure(r.who) <= room then break end
	end
	-- pastilles à la suite les unes des autres (sacs, banque, porté, courrier), depuis le début de la colonne « Où »
	local n, prev = 0, nil
	for _, where in ipairs(ORDER) do
		if here[where] then
			n = n + 1
			local pill = r.pills[n]
			pill:SetPlace(L[PLACE_IN[where]])
			pill:ClearAllPoints()
			if prev then
				pill:SetPoint("LEFT", prev, "RIGHT", PILL_GAP, 0)
			else
				pill:SetPoint("LEFT", r, "LEFT", COL_WHERE, 0)
			end
			pill:Show()
			prev = pill
		end
	end
	for i = n + 1, #r.pills do r.pills[i]:Hide() end
	r.total:SetText(Hydre:FormatNumber(item.total))
end

local function visibleRows()
	local h = page.list:GetHeight() or 0
	return math.max(1, math.floor(h / ROW_H))
end

local function drawRows()
	local list = page.items or {}
	local n = visibleRows()
	page.offset = math.max(0, math.min(page.offset or 0, #list - n))
	for i = 1, math.max(n, #page.rows) do
		local r = page.rows[i]
		local item = i <= n and list[page.offset + i]
		if item then
			if not r then
				r = makeRow(page.list)
				r:SetPoint("TOPLEFT", 9, -(i - 1) * ROW_H)
				r:SetPoint("TOPRIGHT", -9, -(i - 1) * ROW_H)
				page.rows[i] = r
			end
			fillRow(r, item)
			r:Show()
			if r:IsMouseOver() then r:GetScript("OnEnter")(r) end -- infobulle ouverte : remise à jour
		elseif r then
			r.item = nil
			if r:IsMouseOver() then r:GetScript("OnLeave")(r) end
			r:Hide()
		end
	end
end

---------------------------------------------------------------------------
-- Champ de recherche et choix de l'endroit
---------------------------------------------------------------------------
-- Objet tenu par la souris (glissé depuis un sac, la banque, le perso) : son numéro et son nom, ou nil.
local function cursorItem()
	local ok, kind, id, link = pcall(_G.GetCursorInfo)
	if not ok or kind ~= "item" or type(id) ~= "number" then return nil end
	if _G.issecretvalue and (_G.issecretvalue(id) or _G.issecretvalue(link)) then return nil end
	local C_Item = _G.C_Item
	local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
	if _G.issecretvalue and _G.issecretvalue(name) then name = nil end
	if type(name) ~= "string" or name == "" then
		name = type(link) == "string" and link:match("%[(.-)%]") or (Hydre.db.itemNames or {})[id]
	end
	return id, name or ("#" .. id)
end

-- Objets glissés dans le champ (docs/maquette-inventaire-pastilles.png) : une pastille par objet (icône habillée,
-- nom à la couleur de qualité, petite croix pour le retirer), « +N » quand la place manque, puis le texte tapé.
local PICK_H, PICK_ICON, PICK_GAP, EDIT_MIN = 21, 13, 5, 60

local function pickPill(parent)
	local p = CreateFrame("Button", nil, parent)
	p:SetHeight(PICK_H)
	capsule(p, "BORDER", 0, "line2", PICK_H)
	p.fill = capsule(p, "ARTWORK", 1, "bg", PICK_H)
	p.icon = Widgets:ClassIcon(p, PICK_ICON)
	p.icon:SetPoint("LEFT", 5, 0)
	p.text = Widgets:Text(p, "small", "text")
	p.text:SetPoint("LEFT", p.icon, "RIGHT", 5, 0)
	p.text:SetWordWrap(false)
	p.close = Widgets:IconButton(p, T.tex.close, 8, "text3")
	p.close.hoverColor = "white"
	p.close:SetPoint("RIGHT", -2, 0)
	local function light(on)
		for _, t in ipairs(p.fill) do t:SetVertexColor(T:RGB(on and "tile" or "bg")) end
	end
	p.close:HookScript("OnEnter", function(self)
		light(true)
		Widgets:ShowTooltip(self, L.INV_PICK_REMOVE)
	end)
	p.close:HookScript("OnLeave", function(self)
		light(p:IsMouseOver())
		Widgets:HideTooltip(self)
	end)
	p:SetScript("OnEnter", function(self)
		light(true)
		if self.more then Widgets:ShowTooltip(self, L.INV_PICK_MORE, self.more) end
	end)
	p:SetScript("OnLeave", function(self)
		light(false)
		Widgets:HideTooltip(self)
	end)
	return p
end

local function searchBox(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetPoint("TOPLEFT", 0, -SEARCH_Y)
	f:SetSize(SEARCH_W, SEARCH_H)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:Hollow())
	Widgets:Border(f, "line2")

	local glass = f:CreateTexture(nil, "ARTWORK")
	glass:SetTexture(T.tex.search)
	glass:SetSize(16, 16)
	glass:SetPoint("LEFT", 9, 0)
	glass:SetVertexColor(T:RGB("text2"))

	local box = CreateFrame("EditBox", nil, f)
	box:SetPoint("TOP", 0, 0)
	box:SetPoint("BOTTOMRIGHT", -28, 0)
	box:SetAutoFocus(false)
	box:SetMaxLetters(60)
	T:Apply(box, "text", "text")

	local hint = Widgets:Text(f, "text", "text3", L.INV_SEARCH_HINT)
	hint:SetPoint("LEFT", box, "LEFT", 0, 0)

	local clear = Widgets:IconButton(f, T.tex.close, 14, "text2")
	clear:SetPoint("RIGHT", -8, 0)

	f.pills = {}
	local function look()
		local text = box:GetText() or ""
		hint:SetShown(text == "" and #page.picked == 0 and not box:HasFocus())
		clear:SetShown(text ~= "" or #page.picked > 0)
	end

	-- pastilles : autant qu'il en tient (le champ garde EDIT_MIN pour taper), « +N » pour les autres
	function f:Layout()
		local room = SEARCH_W - 32 - 28 - EDIT_MIN
		local picked, x, n = page.picked, 32, 0
		local function pill(i)
			local p = self.pills[i]
			if not p then
				p = pickPill(self)
				self.pills[i] = p
			end
			p:ClearAllPoints()
			p:SetPoint("LEFT", x, 0)
			return p
		end
		for i, id in ipairs(picked) do
			local p = pill(n + 1)
			local icon, color = itemLook(id)
			p.icon:SetItem(icon, color)
			p.icon:Show()
			p.text:SetText(Hydre.db.itemNames and Hydre.db.itemNames[id] or page.pickNames[id] or ("#" .. id))
			p.text:SetTextColor(T:RGB(color))
			p.close:Show()
			p.close:SetScript("OnClick", function() Inventory:Unpick(id) end)
			p.more = nil
			p.text:SetWidth(0)
			local tw = math.min(math.ceil(p.text:GetStringWidth()), 170) -- nom très long : coupé
			p.text:SetWidth(tw)
			local w = 5 + PICK_ICON + 5 + tw + 4 + 16 + 2
			local rest = #picked - i
			local need = w + (rest > 0 and (PICK_GAP + 34) or 0)
			if x - 32 + need > room and n > 0 then break end
			p:SetWidth(w)
			p:Show()
			n, x = n + 1, x + w + PICK_GAP
		end
		if n < #picked then -- « +N » : les autres objets dans l'infobulle
			local p = pill(n + 1)
			local names = {}
			for i = n + 1, #picked do
				local id = picked[i]
				names[#names + 1] = (Hydre.db.itemNames and Hydre.db.itemNames[id]) or page.pickNames[id] or ("#" .. id)
			end
			p.more = table.concat(names, "\n")
			p.icon:Hide()
			p.close:Hide()
			p.text:SetText("+" .. (#picked - n))
			p.text:SetTextColor(T:RGB("text2"))
			p.text:ClearAllPoints()
			p.text:SetPoint("CENTER")
			p.text:SetWidth(0)
			p:SetWidth(math.ceil(p.text:GetStringWidth()) + 16)
			p:Show()
			x = x + p:GetWidth() + PICK_GAP
			n = n + 1
		end
		for i = 1, #self.pills do
			local p = self.pills[i]
			if i > n then p:Hide() end
			if not p.more then -- remettre le texte après l'icône (une pastille « +N » a pu le centrer)
				p.text:ClearAllPoints()
				p.text:SetPoint("LEFT", p.icon, "RIGHT", 5, 0)
			end
		end
		box:SetPoint("LEFT", x + (n > 0 and 3 or 0), 0)
		look()
	end

	-- lâché ou cliqué sur le champ avec un objet en main : il devient une pastille, l'objet retourne à sa place
	local function drop()
		local id, name = cursorItem()
		if not id then return false end
		_G.ClearCursor()
		Inventory:Pick(id, name)
		box:ClearFocus()
		return true
	end

	clear:SetScript("OnClick", function()
		for i = #page.picked, 1, -1 do page.picked[i] = nil end
		box:SetText("")
		box:ClearFocus()
		f:Layout()
		Inventory:Refresh()
	end)
	box:SetScript("OnTextChanged", function(self)
		look()
		page.text = self:GetText() or ""
		page.offset = 0
		Inventory:Refresh()
	end)
	box:SetScript("OnEditFocusGained", function()
		f:SetBorderColor("accent")
		look()
	end)
	box:SetScript("OnEditFocusLost", function()
		f:SetBorderColor("line2")
		look()
	end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	-- en tapant sur un champ vide, la touche Retour arrière retire la dernière pastille
	box:SetScript("OnKeyDown", function(self, key)
		if key == "BACKSPACE" and (self:GetText() or "") == "" and #page.picked > 0 then
			Inventory:Unpick(page.picked[#page.picked])
		end
	end)
	-- un clic dans le cadre (loupe comprise) place le curseur dans le champ
	f:EnableMouse(true)
	f:SetScript("OnMouseDown", function()
		if not drop() then box:SetFocus() end
	end)
	f:SetScript("OnReceiveDrag", drop)
	box:SetScript("OnReceiveDrag", drop)
	box:HookScript("OnMouseDown", drop)
	local function tip() Widgets:ShowTooltip(f, L.INV_SEARCH_HINT, L.INV_SEARCH_TIP) end
	local function untip() Widgets:HideTooltip(f) end
	f:SetScript("OnEnter", tip)
	f:SetScript("OnLeave", untip)
	box:SetScript("OnEnter", tip)
	box:SetScript("OnLeave", untip)
	f.box = box
	return f
end

-- Ajoute un objet glissé à la recherche (une fois), retire une pastille ; la liste suit tout de suite.
function Inventory:Pick(id, name)
	for _, v in ipairs(page.picked) do
		if v == id then return end
	end
	page.picked[#page.picked + 1] = id
	page.pickNames[id] = name
	page.offset = 0
	page.search:Layout()
	self:Refresh()
end

function Inventory:Unpick(id)
	for i, v in ipairs(page.picked) do
		if v == id then
			table.remove(page.picked, i)
			break
		end
	end
	page.offset = 0
	page.search:Layout()
	self:Refresh()
end

local function placePicker(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetPoint("TOPRIGHT", 0, -SEARCH_Y)
	f:SetSize(400, SEARCH_H)
	f.buttons = {}
	local prev
	for i = #PLACES, 1, -1 do
		local place = PLACES[i]
		local b = CreateFrame("Button", nil, f)
		b.text = Widgets:Text(b, "text", "text2", L[PLACE_LABEL[place]])
		b.text:SetPoint("CENTER")
		b:SetSize(math.ceil(b.text:GetStringWidth()) + 4, 20)
		b.line = Widgets:Line(b, "text", "ARTWORK")
		b.line:SetPoint("BOTTOMLEFT", 2, 0)
		b.line:SetPoint("BOTTOMRIGHT", -2, 0)
		if prev then
			b:SetPoint("RIGHT", prev, "LEFT", -16, 0)
		else
			b:SetPoint("RIGHT", 0, 0)
		end
		b.place = place
		b:SetScript("OnClick", function(self)
			module.db.place = self.place
			page.offset = 0
			Inventory:Refresh()
		end)
		b:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("text")) end)
		b:SetScript("OnLeave", function() Inventory:RefreshPicker() end)
		f.buttons[#f.buttons + 1] = b
		prev = b
	end
	local label = Widgets:Label(f, L.INV_WHERE)
	label:SetPoint("RIGHT", prev, "LEFT", -14, 0)
	return f
end

function Inventory:RefreshPicker()
	if not page then return end
	for _, b in ipairs(page.picker.buttons) do
		local on = b.place == (module.db.place or "all")
		b.text:SetTextColor(T:RGB(on and "white" or "text2"))
		b.line:SetShown(on)
	end
end

---------------------------------------------------------------------------
-- Écran
---------------------------------------------------------------------------
function Inventory:Build(frame, mod)
	page, module = frame, mod
	frame.text, frame.offset, frame.rows = "", 0, {}
	frame.picked, frame.pickNames = {}, {} -- objets glissés dans le champ (numéros), le temps de la séance
	frame.search = searchBox(frame)
	frame.search:Layout()
	frame.picker = placePicker(frame)

	frame.count = Widgets:Label(frame, "")
	frame.count:SetPoint("TOPLEFT", 0, -LIST_LABEL)
	local who = Widgets:Label(frame, L.INV_COL_WHO)
	who:SetPoint("TOPLEFT", COL_WHO, -LIST_LABEL)
	local where = Widgets:Label(frame, L.INV_WHERE)
	where:SetPoint("TOPLEFT", COL_WHERE, -LIST_LABEL)
	local total = Widgets:Label(frame, L.INV_COL_TOTAL)
	total:SetPoint("TOPRIGHT", 0, -LIST_LABEL)
	local line = Widgets:Line(frame, "line")
	line:SetPoint("TOPLEFT", 0, -LIST_TOP)
	line:SetPoint("TOPRIGHT", 0, -LIST_TOP)

	local list = CreateFrame("Frame", nil, frame)
	list:SetPoint("TOPLEFT", -9, -(LIST_TOP + 1))
	list:SetPoint("BOTTOMRIGHT", 9, 16)
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, delta)
		page.offset = (page.offset or 0) - delta * 3
		drawRows()
	end)
	list:SetScript("OnSizeChanged", function() drawRows() end)
	frame.list = list

	frame.empty = Widgets:Text(frame, "text", "text3")
	frame.empty:SetPoint("TOPLEFT", 0, -(LIST_TOP + 20))

	frame:HookScript("OnHide", function() frame.search.box:ClearFocus() end)
end

function Inventory:Refresh()
	if not (page and page:IsVisible()) then return end
	local text = (page.text or ""):match("^%s*(.-)%s*$")
	local ids = {}
	for _, id in ipairs(page.picked) do ids[id] = true end
	local items = Calc:Inventory(Hydre.db.chars, Hydre.db.itemNames, text, module.db.place or "all", ids)
	page.items = items
	self:RefreshPicker()

	local count = #items == 1 and L.INV_COUNT_ONE or L.INV_COUNT:format(Hydre:FormatNumber(#items))
	if text ~= "" then count = L.INV_FOUND:format(count, text) end
	if #page.picked > 0 then count = L.INV_PICKED:format(count, #page.picked) end
	page.count:SetText(T:SmallCaps(count))
	if #items == 0 then
		page.empty:SetText(text ~= "" and L.INV_NONE:format(text) or (#page.picked > 0 and L.INV_NONE_PICKED)
			or L.INV_EMPTY)
		page.empty:Show()
	else
		page.empty:Hide()
	end
	drawRows()
end
