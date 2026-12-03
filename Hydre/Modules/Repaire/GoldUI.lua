-- Hydre, module Repaire : onglet « Or » de la rubrique Rangement (0.7.34, maquette validée :
-- docs/maquette-rangement-or.png). À gauche : le perso qui garde l'or, la réserve de chaque perso, la liste des persos
-- (or, réserve, ce qu'il envoie) ; à droite : ce qui a été centralisé sur 30 jours, l'envoi tout seul au courrier.
-- Calculs : Gold.lua ; envoi : MailUI.lua (ligne « Or » de la lettre au perso central).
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
local X_MONEY, X_RES = 300, 400
local RIGHT_X = LEFT_W + 50

local module, v

function UI:SetModule(m) module = m end

local function po(copper) return L.REP_GOLD_PO:format(math.floor((copper or 0) / 10000)) end

-- Réserve d'un perso (0.7.34, demande du joueur) : petite fenêtre sous sa case, avec un curseur (0 à 200 po) et
-- « Comme les autres » ; se ferme quand la souris s'en éloigne.
local pop
local POP_W = 300

local function changed()
	R.Refresh()
	if R.MailUI then R.MailUI:BagsChanged() end
end

local function buildPop()
	pop = CreateFrame("Frame", "HydreGoldReserve", _G.UIParent)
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
	pop.slider = Widgets:Slider(pop, { min = 0, max = 200, step = 1, width = POP_W - 24 - 75,
		format = function(n) return L.REP_GOLD_PO:format(n) end,
		onChange = function(n, final)
			if not (pop.key and final) then return end
			module.db.goldReserveBy = module.db.goldReserveBy or {}
			module.db.goldReserveBy[pop.key] = n * 10000
			changed()
		end })
	pop.slider:SetPoint("TOPLEFT", 12, -38)
	pop.reset = Widgets:Button(pop, "", false, function()
		if module.db.goldReserveBy and pop.key then module.db.goldReserveBy[pop.key] = nil end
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
end

local function reserveMenu(r)
	if not pop then buildPop() end
	local db = module.db
	pop.key, pop.owner, pop.away = nil, r.res, 0
	pop.title:SetText(T:SmallCaps(L.REP_GOLD_RES_MENU:format(Data:DisplayName(r.c))))
	pop.slider:SetValue(math.floor(G:Reserve(db, r.key) / 10000))
	pop.key = r.key
	pop.reset.label:SetText(L.REP_GOLD_RES_ALL:format(po(db.goldReserve or G.RESERVE_DEFAULT)))
	pop:SetScale(r.res:GetEffectiveScale() / _G.UIParent:GetEffectiveScale())
	pop:ClearAllPoints()
	pop:SetPoint("TOPRIGHT", r.res, "BOTTOMRIGHT", 0, -2)
	pop:Show()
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
	-- réserve : clic, réserve plus haute pour ce perso (petit point quand elle est la sienne)
	r.res = CreateFrame("Button", nil, r)
	r.res:SetSize(80, ROW - 4)
	r.res:SetPoint("RIGHT", r, "LEFT", X_RES + 12, 0)
	r.res.text = Widgets:Text(r.res, "small", "text3")
	r.res.text:SetPoint("RIGHT", -12, 0)
	r.res.dot = r.res:CreateTexture(nil, "OVERLAY")
	r.res.dot:SetTexture(T.tex.dot)
	r.res.dot:SetSize(4, 4)
	r.res.dot:SetPoint("RIGHT", -2, 1)
	r.res.dot:SetVertexColor(T:RGB("text2"))
	r.res:SetScript("OnClick", function() if not r.central then reserveMenu(r) end end)
	r.res:SetScript("OnEnter", function(self)
		if r.central then return end
		self.text:SetTextColor(T:RGB("white"))
		Widgets:ShowTooltip(self, L.REP_GOLD_RES_MENU:format(Data:DisplayName(r.c)), L.REP_GOLD_RES_TIP)
	end)
	r.res:SetScript("OnLeave", function(self)
		self.text:SetTextColor(T:RGB(r.custom and "text" or "text3"))
		Widgets:HideTooltip(self)
	end)
	r.move = Widgets:Text(r, "small", "text")
	r.move:SetPoint("RIGHT", 0, 0)
	r.line = Widgets:Line(r, "line")
	r.line:SetPoint("BOTTOMLEFT")
	r.line:SetPoint("BOTTOMRIGHT")
	v.rows[i] = r
	return r
end

local function setting(parent, y, name, sub)
	local n = Widgets:Text(parent, "text", "text", name)
	n:SetPoint("TOPLEFT", 0, -y)
	local s = Widgets:Text(parent, "small", "text3", sub)
	s:SetPoint("TOPLEFT", n, "BOTTOMLEFT", 0, -3)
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
	setting(v, 56, L.REP_GOLD_RESERVE, L.REP_GOLD_RESERVE_SUB)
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
	head(L.REP_GOLD_H_MOVE, LEFT_W, true)
	local l1 = Widgets:Line(v, "line")
	l1:SetPoint("TOPLEFT", 0, -(LIST_Y - 6))
	l1:SetWidth(LEFT_W)
	v.totalLabel = Widgets:Label(v, L.REP_GOLD_TOTAL)
	v.total = Widgets:Text(v, "small", "gain")

	-- à droite : centralisé sur 30 jours, envoi tout seul
	local dl = Widgets:Label(v, L.REP_GOLD_DONE)
	dl:SetPoint("TOPLEFT", RIGHT_X, -8)
	local l2 = Widgets:Line(v, "line")
	l2:SetPoint("TOPLEFT", RIGHT_X, -22)
	l2:SetPoint("TOPRIGHT", 0, -22)
	v.done = Widgets:Text(v, "big", "gain")
	v.done:SetPoint("TOPLEFT", RIGHT_X, -36)
	v.doneSub = Widgets:Text(v, "small", "text2")
	v.doneSub:SetPoint("TOPLEFT", v.done, "BOTTOMLEFT", 0, -4)
	local l3 = Widgets:Line(v, "line")
	l3:SetPoint("TOPLEFT", RIGHT_X, -118)
	l3:SetPoint("TOPRIGHT", 0, -118)
	local auto = CreateFrame("Frame", nil, v)
	auto:SetPoint("TOPLEFT", RIGHT_X, -130)
	auto:SetPoint("TOPRIGHT", 0, -130)
	auto:SetHeight(40)
	setting(auto, 0, L.REP_GOLD_AUTO, L.REP_GOLD_AUTO_SUB)
	v.auto = Widgets:Switch(auto, function(checked) module.db.goldAuto = checked end)
	v.auto:SetPoint("TOPRIGHT", 0, -2)
	v.auto.state:Hide()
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
	v.auto:SetChecked(db.goldAuto)

	local rows, total, n = G:Plan(chars, db)
	for _, r in ipairs(v.rows) do r:Hide() end
	local fit = math.max(1, math.floor(((v:GetHeight() or 400) - LIST_Y - 50) / ROW))
	v.offset = math.max(0, math.min(v.offset or 0, #rows - fit))
	local y = LIST_Y
	for i = 1, math.min(fit, #rows - v.offset) do
		local it = rows[v.offset + i]
		local r = row(i)
		r.key, r.c, r.central, r.custom = it.key, it.c, it.central, it.custom
		r.hover:SetShown(it.central)
		r.icon:SetClass(it.c.class)
		r.name:SetText(Data:DisplayName(it.c))
		r.name:SetTextColor(T:RGB(it.c.class or "text"))
		r.money:SetText(Hydre:FormatMoney(it.money))
		if it.central then
			r.res.text:SetText("-")
			r.res.text:SetTextColor(T:RGB("text3"))
			r.res.dot:Hide()
			r.move:SetText(L.REP_GOLD_KEEPS)
			r.move:SetTextColor(T:RGB("text2"))
		else
			r.res.text:SetText(Hydre:FormatMoney(it.reserve))
			r.res.text:SetTextColor(T:RGB(it.custom and "text" or "text3"))
			r.res.dot:SetShown(it.custom)
			if it.send then
				r.move:SetText(L.REP_GOLD_SENDS:format(Hydre:FormatMoney(it.send)))
				r.move:SetTextColor(T:RGB("gain"))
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

	-- centralisé sur 30 jours
	local sum, letters = 0, 0
	if central then sum, letters = G:Received(db, db.goldChar, _G.time(), 30) end
	v.done:SetText(sum > 0 and ("+" .. Hydre:FormatMoney(sum)) or "-")
	v.doneSub:SetText(central and L.REP_GOLD_DONE_SUB:format(Data:DisplayName(central), letters) or "")
end
