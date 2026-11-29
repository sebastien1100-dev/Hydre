-- Hydre, module Personnages : rubrique « Inventaire » (2.3). Maquette validée : docs/maquette-inventaire.png.
-- Recherche d'un objet sur tout le compte (majuscules et accents ignorés ; sans texte : tous les objets), filtre par
-- endroit (sacs, banque, porté, courrier), chez quel perso et combien ; au survol : le détail par perso et par endroit,
-- puis l'infobulle du jeu (caractéristiques). Ne lit que les relevés du noyau (Core/DataInventory.lua, DataMail.lua).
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
local SEARCH_W, SEARCH_H, SEARCH_Y = 410, 30, 14
local LIST_LABEL, LIST_TOP, ROW_H = 84, 97, 46
local COL_NAME, COL_WHO, COL_WHERE, ICON = 36, 240, 501, 24
local PILL_H, PILL_GAP = 17, 6
local DETAIL_X = 300 -- l'infobulle s'ouvre sous la ligne, à cette distance du bord gauche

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

-- Infobulle du jeu à nous (même modèle que celle du jeu) : une extension d'infobulles qui replace GameTooltip
-- à sa place habituelle (en haut à droite de l'écran...) ne la déplace pas.
---@type GameTooltip|nil
local itemTip

local function showGameTooltip(owner, detail, id)
	if not itemTip then
		local ok, tip = pcall(CreateFrame, "GameTooltip", "HydreItemTooltip", _G.UIParent, "GameTooltipTemplate")
		if not (ok and tip and tip.SetItemByID) then return end
		tip:SetFrameStrata("TOOLTIP")
		itemTip = tip --[[@as GameTooltip]]
	end
	local tip = itemTip --[[@as GameTooltip]]
	tip:SetOwner(owner, "ANCHOR_NONE")
	tip:ClearAllPoints()
	tip:SetPoint("TOPLEFT", detail, "TOPRIGHT", 6, 0)
	if pcall(function() tip:SetItemByID(id) end) then
		tip:Show()
	else
		tip:Hide()
	end
end

local function hideGameTooltip(owner)
	if itemTip and itemTip:IsOwned(owner) then itemTip:Hide() end
end

---------------------------------------------------------------------------
-- Lignes (liste virtuelle : autant de lignes que de place, remplies selon le défilement)
---------------------------------------------------------------------------
-- Pastille : capsule sombre à fin liseré, nom de l'endroit en gris (la quantité est dans l'infobulle).
-- Dessinée en trois morceaux (bouts arrondis, milieu étiré) pour garder des bouts bien ronds à toute largeur.
local function capsule(f, layer, inset, color)
	local h = PILL_H - inset * 2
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

local function makeRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r:SetHeight(ROW_H)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -9, 0)
	r.hover:SetPoint("BOTTOMRIGHT", 9, 1)
	r.hover:SetColorTexture(T:RGB("tile"))
	r.hover:SetAlpha(0)
	r.icon = Widgets:ClassIcon(r, ICON)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "name", "text")
	r.name:SetPoint("LEFT", COL_NAME, 0)
	r.name:SetWidth(COL_WHO - COL_NAME - 16)
	r.name:SetWordWrap(false)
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
			local t = Widgets:ShowDetail(self, detailFor(self.item, time()))
			showGameTooltip(self, t, self.item.id)
		end
	end)
	r:SetScript("OnLeave", function(self)
		self.hover:SetAlpha(0)
		Widgets:HideDetail(self)
		hideGameTooltip(self)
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
local function searchBox(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetPoint("TOPLEFT", 0, -SEARCH_Y)
	f:SetSize(SEARCH_W, SEARCH_H)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(f, "line2")

	local glass = f:CreateTexture(nil, "ARTWORK")
	glass:SetTexture(T.tex.search)
	glass:SetSize(16, 16)
	glass:SetPoint("LEFT", 9, 0)
	glass:SetVertexColor(T:RGB("text2"))

	local box = CreateFrame("EditBox", nil, f)
	box:SetPoint("TOPLEFT", 32, 0)
	box:SetPoint("BOTTOMRIGHT", -28, 0)
	box:SetAutoFocus(false)
	box:SetMaxLetters(60)
	T:Apply(box, "text", "text")

	local hint = Widgets:Text(f, "text", "text3", L.INV_SEARCH_HINT)
	hint:SetPoint("LEFT", box, "LEFT", 0, 0)

	local clear = Widgets:IconButton(f, T.tex.close, 14, "text2")
	clear:SetPoint("RIGHT", -8, 0)
	clear:SetScript("OnClick", function()
		box:SetText("")
		box:ClearFocus()
	end)

	local function look()
		local text = box:GetText() or ""
		hint:SetShown(text == "" and not box:HasFocus())
		clear:SetShown(text ~= "")
	end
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
	-- un clic dans le cadre (loupe comprise) place le curseur dans le champ
	f:EnableMouse(true)
	f:SetScript("OnMouseDown", function() box:SetFocus() end)
	f.box = box
	look()
	return f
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
	frame.search = searchBox(frame)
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
	local items = Calc:Inventory(Hydre.db.chars, Hydre.db.itemNames, text, module.db.place or "all")
	page.items = items
	self:RefreshPicker()

	local count = #items == 1 and L.INV_COUNT_ONE or L.INV_COUNT:format(Hydre:FormatNumber(#items))
	if text ~= "" then count = L.INV_FOUND:format(count, text) end
	page.count:SetText(T:SmallCaps(count))
	if #items == 0 then
		page.empty:SetText(text ~= "" and L.INV_NONE:format(text) or L.INV_EMPTY)
		page.empty:Show()
	else
		page.empty:Hide()
	end
	drawRows()
end
