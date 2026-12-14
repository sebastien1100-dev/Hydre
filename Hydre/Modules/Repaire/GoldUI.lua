-- Hydre, module Repaire : onglet « Or » de la rubrique Rangement (0.7.34, maquette validée :
-- docs/maquette-rangement-or.png). À gauche : le perso qui garde l'or, la réserve de chaque perso, la liste des persos
-- (or, réserve, ce qu'il envoie ou reçoit) ; à droite (0.7.35, docs/maquette-rangement-or-besoins.png) : les besoins
-- des persos (déclarés par Leveling et Métiers, détail au survol), puis les réglages (couvrir les besoins, prochain
-- palier du maître, envoi tout seul). Ce qui a été centralisé : dans le Trésor (module Personnages, par le noyau).
-- Calculs : Gold.lua ; envoi : MailUI.lua (ligne « Or » des lettres).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local R = Hydre.Repaire
local G = R.Gold

local UI = {}
R.GoldUI = UI

local LEFT_W, ROW, LIST_Y = 520, 30, 128
local X_MONEY, X_RES, X_LVL = 240, 320, 395 -- bords droits : or, réserve, jusqu'au niveau (0.7.35)
local RIGHT_X = LEFT_W + 50
local WHO_H, NEED_H, GROUP_GAP = 22, 20, 8 -- besoins : ligne du perso, ligne d'un besoin, écart entre deux persos
local NEEDS_Y, SET_H = 40, 41               -- besoins : haut de la liste ; hauteur d'un réglage

local module, v

function UI:SetModule(m) module = m end

local function po(copper) return L.REP_GOLD_PO:format(math.floor((copper or 0) / 10000)) end

-- Montant court pour les colonnes étroites (0.7.35) : sans le cuivre au-delà d'1 po, arrondi vers le haut (up : ce
-- qu'un perso reçoit, jamais montré en dessous) ou vers le bas (ce qu'il envoie).
local function money(copper, up)
	copper = copper or 0
	if copper >= 10000 then
		copper = (up and math.ceil(copper / 100) or math.floor(copper / 100)) * 100
	end
	return Hydre:FormatMoney(copper)
end

-- Sens du mouvement (0.7.35, demande du joueur) : petite flèche au lieu de « envoie » / « reçoit », de la couleur
-- du montant ; le mot reste dans l'infobulle de la ligne.
local function arrow(kind, color)
	local c = T:Color(color)
	return ("|T%s:12:12:0:0:32:32:0:32:0:32:%d:%d:%d|t"):format(T.tex[kind], math.floor(c.r * 255 + 0.5),
		math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
end
local function sends(copper) return arrow("send", "gain") .. " " .. money(copper) end
local function gets(copper) return arrow("receive", "gold") .. " " .. money(copper, true) end

-- Réglage propre à un perso (0.7.34 : la réserve ; 0.7.35 : jusqu'à quel niveau couvrir ses besoins, maquette
-- docs/maquette-rangement-or-niveau-b.png) : petite fenêtre sous sa case, avec un curseur et « Comme les autres » ;
-- se ferme quand la souris s'en éloigne.
local pops = {}
local POP_W = 300

local function changed()
	R.Refresh()
	if R.MailUI then R.MailUI:BagsChanged() end
end

local KINDS = {
	res = {
		name = "HydreGoldReserve", min = 0, max = 200, field = "goldReserveBy",
		format = function(n) return L.REP_GOLD_PO:format(n) end,
		store = function(n) return n * 10000 end,
		value = function(db, r) return math.floor(G:Reserve(db, r.key) / 10000) end,
		range = function() return 0, 200 end,
		title = function(r) return L.REP_GOLD_RES_MENU:format(Data:DisplayName(r.c)) end,
		all = function(db) return L.REP_GOLD_RES_ALL:format(po(db.goldReserve or G.RESERVE_DEFAULT)) end,
	},
	lvl = {
		name = "HydreGoldUpTo", min = 1, max = G.LEVEL_MAX, field = "goldUpTo",
		format = function(n) return L.REP_GOLD_LVL:format(n) end,
		store = function(n) return n end,
		value = function(db, r) return (G:UpTo(db, r.key, r.c.level)) end,
		range = function(r) return math.min(G.LEVEL_MAX, (r.c.level or 0) + 1), G.LEVEL_MAX end,
		title = function(r) return L.REP_GOLD_UPTO_MENU:format(Data:DisplayName(r.c)) end,
		all = function(db) return L.REP_GOLD_UPTO_ALL:format(L.REP_GOLD_AHEAD_V:format(G:Ahead(db))) end,
	},
}

local function buildPop(kind)
	local k = KINDS[kind]
	local pop = CreateFrame("Frame", k.name, _G.UIParent)
	pop:SetFrameStrata("TOOLTIP")
	pop:SetClampedToScreen(true)
	pop:EnableMouse(true)
	pop:SetSize(POP_W, 104)
	local bg = pop:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(pop, "label")
	pop.title = Widgets:Label(pop, "")
	pop.title:SetPoint("TOPLEFT", 12, -10)
	local line = Widgets:Line(pop, "line")
	line:SetPoint("TOPLEFT", 12, -26)
	line:SetPoint("TOPRIGHT", -12, -26)
	pop.slider = Widgets:Slider(pop, { min = k.min, max = k.max, step = 1, width = POP_W - 24 - 75,
		format = k.format,
		onChange = function(n, final)
			if not (pop.key and final) then return end
			module.db[k.field] = module.db[k.field] or {}
			module.db[k.field][pop.key] = k.store(n)
			changed()
		end })
	pop.slider:SetPoint("TOPLEFT", 12, -38)
	pop.reset = Widgets:Button(pop, "", false, function()
		if module.db[k.field] and pop.key then module.db[k.field][pop.key] = nil end
		pop:Hide()
		changed()
	end)
	pop.reset:SetPoint("BOTTOMLEFT", 12, 10)
	pop.reset:SetPoint("BOTTOMRIGHT", -12, 10)
	pop:SetScript("OnUpdate", function(self, elapsed)
		if self:IsMouseOver(8, -8, -8, 8) or (self.owner and self.owner:IsMouseOver())
			or (_G.IsMouseButtonDown and _G.IsMouseButtonDown("LeftButton")) then
			self.away = 0
		else
			self.away = (self.away or 0) + elapsed
			if self.away > 0.6 then self:Hide() end
		end
	end)
	pops[kind] = pop
	return pop
end

local function popMenu(kind, r, cell)
	for other, p in pairs(pops) do
		if other ~= kind then p:Hide() end
	end
	local k = KINDS[kind]
	local pop = pops[kind] or buildPop(kind)
	local db = module.db
	pop.key, pop.owner, pop.away = nil, cell, 0
	pop.title:SetText(T:SmallCaps(k.title(r)))
	pop.slider:SetRange(k.range(r))
	pop.slider:SetValue(k.value(db, r))
	pop.key = r.key
	pop.reset.label:SetText(k.all(db))
	pop:SetScale(cell:GetEffectiveScale() / _G.UIParent:GetEffectiveScale())
	pop:ClearAllPoints()
	pop:SetPoint("TOPRIGHT", cell, "BOTTOMRIGHT", 0, -2)
	pop:Show()
end

-- Case réglable d'une ligne (réserve, niveau) : clic, petite fenêtre ; petit point quand le réglage est le sien.
local function cell(r, kind, x, w, tip)
	local b = CreateFrame("Button", nil, r)
	b:SetSize(w, ROW - 4)
	b:SetPoint("RIGHT", r, "LEFT", x + 12, 0)
	b.text = Widgets:Text(b, "small", "text3")
	b.text:SetPoint("RIGHT", -12, 0)
	b.dot = b:CreateTexture(nil, "OVERLAY")
	b.dot:SetTexture(T.tex.dot)
	b.dot:SetSize(4, 4)
	b.dot:SetPoint("RIGHT", -2, 1)
	b.dot:SetVertexColor(T:RGB("text2"))
	b:SetScript("OnClick", function(self) if not r.central then popMenu(kind, r, self) end end)
	b:SetScript("OnEnter", function(self)
		if r.central then return end
		self.text:SetTextColor(T:RGB("white"))
		Widgets:ShowTooltip(self, KINDS[kind].title(r), tip)
	end)
	b:SetScript("OnLeave", function(self)
		self.text:SetTextColor(T:RGB(self.custom and "text" or "text3"))
		Widgets:HideTooltip(self)
	end)
	return b
end

local function row(i)
	local r = v.rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, v)
	r:SetSize(LEFT_W, ROW)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -7, 0)
	r.hover:SetPoint("BOTTOMRIGHT", 7, 0)
	r.hover:SetColorTexture(T:RGB("tile")) -- ligne du perso central
	r.icon = Widgets:ClassIcon(r, 18)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 26, 0)
	r.name:SetWidth(X_MONEY - 26 - 90)
	r.money = Widgets:Text(r, "small", "text")
	r.money:SetPoint("RIGHT", r, "LEFT", X_MONEY, 0)
	-- réserve, niveau jusqu'où couvrir les besoins : clic, réglage propre à ce perso
	r.res = cell(r, "res", X_RES, 72, L.REP_GOLD_RES_TIP)
	r.lvl = cell(r, "lvl", X_LVL, 62, L.REP_GOLD_UPTO_TIP)
	r.move = Widgets:Text(r, "small", "text")
	r.move:SetPoint("RIGHT", 0, 0)
	-- survol : le mouvement en toutes lettres (« envoie 4 po 80 pa 12 pc »)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		local text = (self.send and L.REP_GOLD_SENDS:format(Hydre:FormatMoney(self.send)))
			or (self.get and L.REP_GOLD_GETS:format(Hydre:FormatMoney(self.get)))
		if text then Widgets:ShowTooltip(self, Data:DisplayName(self.c), text) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	r.line = Widgets:Line(r, "line")
	r.line:SetPoint("BOTTOMLEFT")
	r.line:SetPoint("BOTTOMRIGHT")
	v.rows[i] = r
	return r
end

-- width : largeur du sous-titre (passe à la ligne au-delà), pour ne pas glisser sous le réglage à droite (0.7.117)
local function setting(parent, y, name, sub, width)
	local n = Widgets:Text(parent, "text", "text", name)
	n:SetPoint("TOPLEFT", 0, -y)
	local s = Widgets:Text(parent, "small", "text3", sub)
	s:SetPoint("TOPLEFT", n, "BOTTOMLEFT", 0, -3)
	if width then
		s:SetWidth(width)
		s:SetWordWrap(true)
	end
end

function UI:Build(root)
	v = CreateFrame("Frame", nil, root)
	v:SetPoint("TOPLEFT", 0, -30)
	v:SetPoint("BOTTOMRIGHT")
	v.rows, v.offset = {}, 0
	root.gold = v
	v:EnableMouseWheel(true)
	v:SetScript("OnMouseWheel", function(_, delta)
		v.offset = math.max(0, (v.offset or 0) - delta)
		UI:Refresh()
	end)

	-- perso qui garde l'or
	setting(v, 8, L.REP_GOLD_CHAR, L.REP_GOLD_CHAR_SUB)
	v.dd = Widgets:Dropdown(v, 240, function()
		local list = { { false, L.REP_GOLD_NONE, "text3" } }
		local keys = {}
		for key in pairs(Hydre.db.chars) do keys[#keys + 1] = key end
		table.sort(keys, function(a, b)
			return Data:DisplayName(Hydre.db.chars[a]) < Data:DisplayName(Hydre.db.chars[b])
		end)
		for _, key in ipairs(keys) do
			local c = Hydre.db.chars[key]
			list[#list + 1] = { key, Data:DisplayName(c), c.class, Hydre:FormatMoney(c.money or 0) }
		end
		return list
	end, function(value)
		module.db.goldChar = value or nil
		R.Refresh()
		if R.MailUI then R.MailUI:BagsChanged() end
	end)
	v.dd:SetPoint("TOPRIGHT", v, "TOPLEFT", LEFT_W, -10)
	-- réserve de chaque perso
	setting(v, 56, L.REP_GOLD_RESERVE, L.REP_GOLD_RESERVE_SUB, LEFT_W - 290)
	v.reserve = Widgets:Slider(v, { min = 0, max = 50, step = 1, width = 170,
		format = function(n) return L.REP_GOLD_PO:format(n) end,
		onChange = function(n, final)
			module.db.goldReserve = n * 10000
			if final then
				UI:Refresh()
				if R.MailUI then R.MailUI:BagsChanged() end
			end
		end })
	v.reserve:SetPoint("TOPRIGHT", v, "TOPLEFT", LEFT_W, -58)

	-- liste des persos
	local function head(text, x, right)
		local h = Widgets:Label(v, text)
		if right then h:SetPoint("TOPRIGHT", v, "TOPLEFT", x, -(LIST_Y - 20)) else h:SetPoint("TOPLEFT", x, -(LIST_Y - 20)) end
	end
	head(L.REP_GOLD_H_CHAR, 0)
	head(L.REP_GOLD_H_MONEY, X_MONEY, true)
	head(L.REP_GOLD_H_RES, X_RES, true)
	head(L.REP_GOLD_H_UPTO, X_LVL, true)
	head(L.REP_GOLD_H_MOVE, LEFT_W, true)
	local l1 = Widgets:Line(v, "line")
	l1:SetPoint("TOPLEFT", 0, -(LIST_Y - 6))
	l1:SetWidth(LEFT_W)
	v.totalLabel = Widgets:Label(v, L.REP_GOLD_TOTAL)
	v.total = Widgets:Text(v, "small", "gain")

	v.giveLabel = Widgets:Label(v, L.REP_GOLD_NEEDS_TOTAL)
	v.give = Widgets:Text(v, "small", "gold")

	-- à droite : besoins des persos, puis les réglages
	local right = CreateFrame("Frame", nil, v)
	right:SetPoint("TOPLEFT", RIGHT_X, 0)
	right:SetPoint("BOTTOMRIGHT")
	v.right = right
	local nl = Widgets:Label(right, L.REP_GOLD_NEEDS)
	nl:SetPoint("TOPLEFT", 0, -8)
	v.needSum = Widgets:Text(right, "small", "gold")
	v.needSum:SetPoint("TOPRIGHT", 0, -6)
	local l2 = Widgets:Line(right, "line")
	l2:SetPoint("TOPLEFT", 0, -22)
	l2:SetPoint("TOPRIGHT", 0, -22)
	v.needRows, v.needOffset = {}, 0
	right:EnableMouseWheel(true)
	right:SetScript("OnMouseWheel", function(_, delta)
		v.needOffset = math.max(0, (v.needOffset or 0) - delta)
		UI:Refresh()
	end)
	v.needNone = Widgets:Text(right, "small", "text3")
	v.needNone:SetPoint("TOPLEFT", 0, -NEEDS_Y)
	v.needNone:SetPoint("RIGHT", right, "RIGHT", 0, 0) -- passe à la ligne dans la colonne (0.7.117 : sortait de la fenêtre)
	v.needNone:SetWordWrap(true)
	v.setLine = Widgets:Line(right, "line")
	v.sets = CreateFrame("Frame", nil, right)
	v.sets:SetPoint("RIGHT")
	v.sets:SetHeight(SET_H * 3)
	local function sw(i, name, sub, get, set)
		local f = CreateFrame("Frame", nil, v.sets)
		f:SetPoint("TOPLEFT", 0, -(i - 1) * SET_H)
		f:SetPoint("TOPRIGHT", 0, -(i - 1) * SET_H)
		f:SetHeight(SET_H)
		f.name = Widgets:Text(f, "text", "text", name)
		f.name:SetPoint("TOPLEFT", 0, 0)
		f.sub = Widgets:Text(f, "small", "text3", sub)
		f.sub:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -3)
		f.sub:SetPoint("RIGHT", -60, 0) -- jamais sous l'interrupteur
		f.switch = Widgets:Switch(f, function(checked)
			set(checked)
			UI:Refresh()
			if R.MailUI then R.MailUI:BagsChanged() end
		end)
		f.switch:SetPoint("TOPRIGHT", 0, -2)
		f.switch.state:Hide()
		f.get = get
		return f
	end
	v.cover = sw(1, "", L.REP_GOLD_COVER_SUB, function() return module.db.goldCover ~= false end,
		function(on) module.db.goldCover = on end)
	-- couvrir d'avance : curseur (0 à 10 niveaux) à la place de l'interrupteur
	v.ahead = sw(2, L.REP_GOLD_AHEAD, L.REP_GOLD_AHEAD_SUB, function() return true end, function() end)
	v.ahead.switch:Hide()
	v.ahead.slider = Widgets:Slider(v.ahead, { min = 0, max = G.AHEAD_MAX, step = 1, width = 90,
		format = function(n) return L.REP_GOLD_AHEAD_V:format(n) end,
		onChange = function(n, final)
			module.db.goldAhead = n
			if final then
				UI:Refresh()
				if R.MailUI then R.MailUI:BagsChanged() end
			end
		end })
	v.ahead.slider:SetPoint("TOPRIGHT", 0, -2)
	v.ahead.sub:SetPoint("RIGHT", -175, 0) -- jamais sous le curseur
	v.auto = sw(3, L.REP_GOLD_AUTO, L.REP_GOLD_AUTO_SUB, function() return module.db.goldAuto end,
		function(on) module.db.goldAuto = on end)
end

-- Ligne de la colonne des besoins : un perso (icône, nom, ce qu'il reçoit) ou un de ses besoins (source, quoi,
-- combien ; détail au survol).
local function needRow(i)
	local r = v.needRows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, v.right)
	r:SetPoint("RIGHT")
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", 28, 0)
	r.hover:SetPoint("BOTTOMRIGHT", 5, 0)
	r.hover:SetColorTexture(T:RGB("tile"))
	r.hover:Hide()
	r.icon = Widgets:ClassIcon(r, 16)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 23, 0)
	r.state = Widgets:Text(r, "small", "text3")
	r.state:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
	r.source = Widgets:Label(r, "")
	r.source:SetPoint("LEFT", 23, 0)
	r.what = Widgets:Text(r, "small", "text")
	r.what:SetPoint("LEFT", 90, 0)
	r.what:SetPoint("RIGHT", -58, 0)
	r.what:SetJustifyH("LEFT")
	r.what:SetWordWrap(false)
	r.n = Widgets:Text(r, "small", "text2")
	r.n:SetPoint("RIGHT", 0, 0)
	r:SetScript("OnEnter", function(self)
		local e = self.need
		if not e then return end
		self.hover:Show()
		local rows = {}
		for _, d in ipairs(e.detail or {}) do rows[#rows + 1] = { nil, d[1], "text", right = Hydre:FormatMoney(d[2]),
			rightColor = "text2" } end
		Widgets:ShowDetail(self, { title = e.tipTitle or e.title, subtitle = self.who, rows = rows, labelW = 0,
			footer = e.tipNote, anchor = "LEFT" })
	end)
	r:SetScript("OnLeave", function(self)
		self.hover:Hide()
		Widgets:HideDetail(self)
	end)
	v.needRows[i] = r
	return r
end

local function refreshNeeds(rows, lists, central)
	local right = v.right
	for _, r in ipairs(v.needRows) do r:Hide() end
	-- lignes : persos qui ont des besoins (ceux qui reçoivent d'abord), puis leurs besoins
	local lines, sum = {}, 0
	local order = {}
	for _, it in ipairs(rows) do
		if lists[it.key] and not it.central then order[#order + 1] = it end
	end
	table.sort(order, function(a, b)
		if (a.get ~= nil) ~= (b.get ~= nil) then return a.get ~= nil end
		return Data:DisplayName(a.c) < Data:DisplayName(b.c)
	end)
	for _, it in ipairs(order) do
		lines[#lines + 1] = { who = it }
		for _, e in ipairs(lists[it.key]) do
			lines[#lines + 1] = { need = e, c = it.c }
			sum = sum + e.n
		end
	end
	v.needSum:SetText(sum > 0 and money(sum, true) or "")
	v.needNone:SetText(central and L.REP_GOLD_NEEDS_NONE or L.REP_GOLD_NEEDS_OFF)
	v.needNone:SetShown(#lines == 0)
	local room = math.max(NEED_H * 3, (right:GetHeight() or 400) - NEEDS_Y - SET_H * 3 - 40)
	-- défilement : par ligne, sans dépasser la place
	local function height(from)
		local h = 0
		for i = from, #lines do
			h = h + (lines[i].who and (WHO_H + (i > from and GROUP_GAP or 0)) or NEED_H)
		end
		return h
	end
	local off = math.max(0, math.min(v.needOffset or 0, #lines - 1))
	while off > 0 and height(off) < room - NEED_H do off = off - 1 end
	v.needOffset = off
	local y, n = NEEDS_Y - 6, 0
	for i = off + 1, #lines do
		local ln = lines[i]
		local h = ln.who and WHO_H or NEED_H
		if ln.who and i > off + 1 then y = y + GROUP_GAP end
		if y + h - NEEDS_Y > room then break end
		if ln.who and lines[i + 1] and not lines[i + 1].who and y + h + NEED_H - NEEDS_Y > room then break end
		n = n + 1
		local r = needRow(n)
		r:SetHeight(h)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("RIGHT")
		r.need = ln.need
		r.who = ln.c and Data:DisplayName(ln.c) or nil
		for _, w in ipairs({ r.icon, r.name, r.state, r.source, r.what, r.n }) do w:Hide() end
		if ln.who then
			local it = ln.who
			r.icon:SetClass(it.c.class)
			r.name:SetText(Data:DisplayName(it.c))
			r.name:SetTextColor(T:RGB(it.c.class or "text"))
			if it.get then
				r.state:SetText(gets(it.get))
				r.state:SetTextColor(T:RGB("gold"))
			else
				r.state:SetText(L.REP_GOLD_HAS)
				r.state:SetTextColor(T:RGB("text3"))
			end
			r.icon:Show()
			r.name:Show()
			r.state:Show()
		else
			r.source:SetText(T:SmallCaps(ln.need.source or ""))
			r.what:SetText(ln.need.title or "")
			r.n:SetText(money(ln.need.n, true))
			r.source:Show()
			r.what:Show()
			r.n:Show()
		end
		r:Show()
		y = y + h
	end
	if #lines == 0 then y = NEEDS_Y + math.max(20, math.ceil(v.needNone:GetStringHeight() or 0) + 6) end
	v.setLine:ClearAllPoints()
	v.setLine:SetPoint("TOPLEFT", 0, -(y + 18))
	v.setLine:SetPoint("TOPRIGHT", 0, -(y + 18))
	v.sets:ClearAllPoints()
	v.sets:SetPoint("TOPLEFT", 0, -(y + 34))
	v.sets:SetPoint("RIGHT")
end

function UI:Refresh()
	if not (v and v:IsVisible() and module) then return end
	local db = module.db
	local chars = Hydre.db.chars
	local central = db.goldChar and chars[db.goldChar] or nil
	if central then
		v.dd:SetValue(db.goldChar, Data:DisplayName(central), central.class) -- son or : dans la liste, pas ici (chevauchait)
	else
		v.dd:SetValue(false, L.REP_GOLD_NONE, "text3")
	end
	v.reserve:SetValue(math.floor((db.goldReserve or G.RESERVE_DEFAULT) / 10000))
	v.cover.name:SetText(L.REP_GOLD_COVER:format(central and Data:DisplayName(central) or "-"))
	for _, f in ipairs({ v.cover, v.auto }) do f.switch:SetChecked(f.get()) end
	v.ahead.slider:SetValue(G:Ahead(db))

	local needs, lists = G:Needs(chars, db)
	local rows, total, n, give, ng = G:Plan(chars, db, needs)
	for _, r in ipairs(v.rows) do r:Hide() end
	local fit = math.max(1, math.floor(((v:GetHeight() or 400) - LIST_Y - 50) / ROW))
	v.offset = math.max(0, math.min(v.offset or 0, #rows - fit))
	local y = LIST_Y
	for i = 1, math.min(fit, #rows - v.offset) do
		local it = rows[v.offset + i]
		local r = row(i)
		r.key, r.c, r.central, r.send, r.get = it.key, it.c, it.central, it.send, it.get
		r.res.custom = it.custom
		r.hover:SetShown(it.central)
		r.icon:SetClass(it.c.class)
		r.name:SetText(Data:DisplayName(it.c))
		r.name:SetTextColor(T:RGB(it.c.class or "text"))
		r.money:SetText(Hydre:FormatMoney(it.money))
		if it.central then
			r.res.text:SetText("-")
			r.res.text:SetTextColor(T:RGB("text3"))
			r.res.dot:Hide()
			r.lvl.text:SetText("-")
			r.lvl.text:SetTextColor(T:RGB("text3"))
			r.lvl.dot:Hide()
			r.move:SetText(L.REP_GOLD_KEEPS)
			r.move:SetTextColor(T:RGB("text2"))
		else
			r.res.text:SetText(Hydre:FormatMoney(it.reserve))
			r.res.text:SetTextColor(T:RGB(it.custom and "text" or "text3"))
			r.res.dot:SetShown(it.custom)
			local upTo, own = G:UpTo(db, it.key, it.c.level)
			r.lvl.custom = own
			r.lvl.text:SetText(L.REP_GOLD_LVL:format(upTo))
			r.lvl.text:SetTextColor(T:RGB(own and "text" or "text3"))
			r.lvl.dot:SetShown(own)
			if it.send then
				r.move:SetText(sends(it.send))
				r.move:SetTextColor(T:RGB("gain"))
			elseif it.get then
				r.move:SetText(gets(it.get))
				r.move:SetTextColor(T:RGB("gold"))
			else
				r.move:SetText("-")
				r.move:SetTextColor(T:RGB("text3"))
			end
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:Show()
		y = y + ROW
	end
	v.totalLabel:ClearAllPoints()
	v.totalLabel:SetPoint("TOPLEFT", 0, -(y + 18))
	v.total:ClearAllPoints()
	v.total:SetPoint("LEFT", v.totalLabel, "RIGHT", 14, 0)
	if central and n > 0 then
		v.total:SetText(L.REP_GOLD_TOTAL_V:format(Hydre:FormatMoney(total), n))
		v.total:SetTextColor(T:RGB("gain"))
	else
		v.total:SetText(central and L.REP_GOLD_TOTAL_NONE or "-")
		v.total:SetTextColor(T:RGB("text3"))
	end

	v.giveLabel:ClearAllPoints()
	v.give:ClearAllPoints()
	v.give:SetPoint("TOPRIGHT", v, "TOPLEFT", LEFT_W, -(y + 18))
	v.giveLabel:SetPoint("RIGHT", v.give, "LEFT", -14, 0)
	v.give:SetText(ng > 0 and money(give, true) or "")
	v.giveLabel:SetShown(ng > 0)

	refreshNeeds(rows, lists, central)
end
