-- Hydre, module Personnages : rubrique « Trésor » (2.2). Maquette validée : docs/maquette-tresor.png.
-- Or du compte, écart sur la période (7, 30 ou 60 jours), or au courrier ; courbe de l'or du compte jour par jour
-- (survol : le jour, l'or, l'écart sur la veille) ; part de chaque perso. Ne lit que les fiches du noyau.
-- Or centralisé (0.7.35) : donné par le noyau (Hydre:GoldSummary, déclaré par Rangement), caché sans perso central.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local GetCursorPosition = _G.GetCursorPosition
local time, date = _G.time, _G.date

local P = Hydre.Personnages
local Calc = P.Calc

local Treasure = {}
P.Treasure = Treasure

local DAY = 86400
local PERIODS = { 7, 30, 60 }
-- mise en page (maquette / 2, depuis le haut à gauche de la rubrique)
local STAT_X = { 0, 235, 430, 595 } -- 4e : or centralisé (0.7.35, docs/maquette-tresor-centralise.png)
local CH_L, CH_T, CH_H = 55, 107, 160   -- courbe : bord gauche, haut, hauteur
local LIST_LABEL, LIST_TOP, ROW_H = 322, 333, 37
local COL_NAME, COL_SHARE, SHARE_W, COL_PCT, COL_DELTA = 33, 410, 140, 560, 760

local page, module

---------------------------------------------------------------------------
-- Repères du haut
---------------------------------------------------------------------------
local function stat(parent, x, label)
	local f = CreateFrame("Frame", nil, parent)
	f:SetPoint("TOPLEFT", x, -26)
	f:SetSize(220, 70)
	f.label = Widgets:Label(f, label)
	f.label:SetPoint("TOPLEFT")
	f.coins = Widgets:Coins(f, "big")
	f.coins:SetPoint("TOPLEFT", 0, -22)
	f.sub = Widgets:Text(f, "small", "text2")
	f.sub:SetPoint("TOPLEFT", 0, -56)
	return f
end

-- Choix de la période : « 7 j · 30 j · 60 j », la choisie en blanc et soulignée.
local function periodPicker(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetPoint("TOPRIGHT", 0, -40)
	f:SetSize(200, 20)
	f.buttons = {}
	local prev
	for i = #PERIODS, 1, -1 do
		local days = PERIODS[i]
		local b = CreateFrame("Button", nil, f)
		b.text = Widgets:Text(b, "text", "text2", L.TREASURE_DAYS:format(days))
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
		b.days = days
		b:SetScript("OnClick", function(self)
			module.db.period = self.days
			Treasure:Refresh()
		end)
		b:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("text")) end)
		b:SetScript("OnLeave", function() Treasure:RefreshPicker() end)
		f.buttons[#f.buttons + 1] = b
		prev = b
	end
	local label = Widgets:Label(f, L.TREASURE_PERIOD_LABEL)
	label:SetPoint("RIGHT", prev, "LEFT", -14, 0)
	return f
end

function Treasure:RefreshPicker()
	if not page then return end
	for _, b in ipairs(page.picker.buttons) do
		local on = b.days == module.db.period
		b.text:SetTextColor(T:RGB(on and "white" or "text2"))
		b.line:SetShown(on)
	end
end

---------------------------------------------------------------------------
-- Courbe
---------------------------------------------------------------------------
local function dayLabel(t, today)
	if today then return L.TREASURE_TODAY end
	return date(L.DATE_SHORT, t)
end

local function weekday(t)
	local names = {}
	for w in L.WEEKDAYS:gmatch("[^,]+") do names[#names + 1] = w end
	return names[(tonumber(date("%w", t)) or 0) + 1] or ""
end

local function buildChart(frame)
	local ch = CreateFrame("Frame", nil, frame)
	ch:SetPoint("TOPLEFT", CH_L, -CH_T)
	ch:SetPoint("TOPRIGHT", 0, -CH_T)
	ch:SetHeight(CH_H)
	ch.segs, ch.veils, ch.grid = {}, {}, {}
	for i = 1, 3 do
		local g = {}
		g.line = Widgets:Line(ch, "line", "BACKGROUND")
		g.label = Widgets:Text(frame, "small", "text2")
		g.label:SetJustifyH("RIGHT")
		g.coin = frame:CreateTexture(nil, "OVERLAY")
		g.coin:SetTexture(T.tex.coin)
		g.coin:SetSize(7, 7)
		g.coin:SetVertexColor(T:RGB("gold"))
		ch.grid[i] = g
	end
	ch.dates = {}
	for i = 1, 3 do ch.dates[i] = Widgets:Text(frame, "small", "text2") end
	ch.note = Widgets:Text(frame, "small", "text3")
	ch.note:SetPoint("TOPLEFT", ch, "BOTTOMLEFT", 0, -26)

	-- survol : trait vertical, point, infobulle (le jour, l'or, l'écart sur la veille)
	ch.cursor = Widgets:VLine(ch, "line2", "ARTWORK")
	ch.cursor:SetPoint("TOP", ch, "TOPLEFT", 0, 6)
	ch.cursor:SetPoint("BOTTOM", ch, "BOTTOMLEFT", 0, 0)
	ch.dot = ch:CreateTexture(nil, "OVERLAY")
	ch.dot:SetTexture(T.tex.dot)
	ch.dot:SetSize(7, 7)
	ch.dot:SetVertexColor(T:RGB("gain"))
	ch.anchor = CreateFrame("Frame", nil, ch)
	ch.anchor:SetSize(1, 1)
	ch:EnableMouse(true)
	ch:SetScript("OnUpdate", function(self)
		local over = self:IsMouseOver() and self.points and #self.points > 1
		self.cursor:SetShown(over)
		self.dot:SetShown(over)
		if not over then
			if self.hovered then
				Widgets:HideTooltip(self.anchor)
				self.hovered = nil
			end
			return
		end
		local x = GetCursorPosition() / self:GetEffectiveScale() - self:GetLeft()
		local n = #self.points
		local i = math.max(1, math.min(n, math.floor(x / self:GetWidth() * (n - 1) + 1.5)))
		local p = self.points[i]
		self.cursor:SetPoint("TOP", self, "TOPLEFT", p.x, 6)
		self.cursor:SetPoint("BOTTOM", self, "BOTTOMLEFT", p.x, 0)
		self.dot:SetPoint("CENTER", self, "BOTTOMLEFT", p.x, p.y)
		local down = i > 1 and p.value < self.points[i - 1].value -- point : couleur du jour (baisse ou non)
		self.dot:SetVertexColor(T:RGB(down and "loss" or "gain"))
		if self.hovered ~= i then
			self.hovered = i
			self.anchor:ClearAllPoints()
			self.anchor:SetPoint("CENTER", self, "BOTTOMLEFT", p.x, p.y)
			local text = Calc:MoneyShort(p.value)
			if i > 1 then
				local d = p.value - self.points[i - 1].value
				text = L.TREASURE_DAY_DELTA:format(text, d < 0 and "-" or "+", Calc:MoneyShort(d))
			end
			Widgets:ShowTooltip(self.anchor, weekday(p.t) .. " " .. date(L.DATE_SHORT, p.t), text)
		end
	end)
	return ch
end

local function drawChart(ch, series, now, days)
	local W, H = ch:GetWidth(), CH_H
	if not W or W <= 0 then return end
	local lo, hi = Calc:GoldRange(series)
	local n = #series
	ch.points = {}
	for i, v in ipairs(series) do
		ch.points[i] = {
			x = (i - 1) / (n - 1) * W,
			y = math.max(0, math.min(H, (v / 10000 - lo) / (hi - lo) * H)),
			value = v,
			t = now - (n - i) * DAY,
		}
	end
	-- repères horizontaux : bas, milieu, haut (en pièces d'or)
	local marks = { lo, (lo + hi) / 2, hi }
	for i, g in ipairs(ch.grid) do
		local y = (marks[i] - lo) / (hi - lo) * H
		g.line:ClearAllPoints()
		g.line:SetPoint("LEFT", ch, "BOTTOMLEFT", 0, y)
		g.line:SetPoint("RIGHT", ch, "BOTTOMRIGHT", 0, y)
		local v = marks[i]
		g.label:SetText(v == math.floor(v) and Hydre:FormatNumber(v) or ("%.1f"):format(v):gsub("%.", L.DECIMAL_SEP))
		g.coin:ClearAllPoints()
		g.coin:SetPoint("RIGHT", ch, "BOTTOMLEFT", -8, y)
		g.label:ClearAllPoints()
		g.label:SetPoint("RIGHT", g.coin, "LEFT", -4, 0)
	end
	-- dates : début, milieu, aujourd'hui
	local idx = { 1, math.floor((n + 1) / 2), n }
	local anchors = { "TOPLEFT", "TOP", "TOPRIGHT" }
	for i, d in ipairs(ch.dates) do
		local p = ch.points[idx[i]]
		d:SetText(dayLabel(p.t, idx[i] == n))
		d:ClearAllPoints()
		d:SetPoint(anchors[i], ch, "BOTTOMLEFT", i == 1 and 0 or (i == 3 and W or p.x), -8)
	end
	-- courbe (traits fins) et léger voile dessous (si le jeu sait déformer une texture)
	for _, s in ipairs(ch.segs) do s:Hide() end
	for _, v in ipairs(ch.veils) do v:Hide() end
	if not ch.CreateLine then return end
	-- chaque bout de courbe : rouge adouci quand l'or baisse ce jour-là, vert sinon (voile dessous de même)
	for i = 1, n - 1 do
		local a, b = ch.points[i], ch.points[i + 1]
		local gr, gg, gb = T:RGB(b.value < a.value and "loss" or "gain")
		local s = ch.segs[i]
		if not s then
			s = ch:CreateLine(nil, "ARTWORK")
			s:SetThickness(1.5)
			ch.segs[i] = s
		end
		s:SetColorTexture(gr, gg, gb)
		s:SetStartPoint("BOTTOMLEFT", ch, a.x, a.y)
		s:SetEndPoint("BOTTOMLEFT", ch, b.x, b.y)
		s:Show()
		local v = ch.veils[i]
		if not v then
			v = ch:CreateTexture(nil, "BORDER")
			ch.veils[i] = v
		end
		if v.SetVertexOffset then
			local top = math.max(a.y, b.y)
			v:SetColorTexture(gr, gg, gb, 0.10)
			v:ClearAllPoints()
			v:SetPoint("BOTTOMLEFT", ch, "BOTTOMLEFT", a.x, 0)
			v:SetSize(math.max(0.5, b.x - a.x), math.max(0.5, top))
			pcall(v.SetVertexOffset, v, 1, 0, -(top - a.y)) -- coin haut gauche
			pcall(v.SetVertexOffset, v, 3, 0, -(top - b.y)) -- coin haut droit
			v:SetShown(top > 0.5)
		end
	end
	-- historique plus court que la période : on le dit
	local first = Calc:FirstDay(Hydre.db.chars)
	local start = date("%Y-%m-%d", now - days * DAY)
	if first and first > start then
		local y, m, d = first:match("(%d+)-(%d+)-(%d+)")
		local t = time({ year = tonumber(y) or 2000, month = tonumber(m) or 1, day = tonumber(d) or 1, hour = 12 })
		ch.note:SetText(L.TREASURE_NOTE:format(date(L.DATE_SHORT, t)))
		ch.note:Show()
	else
		ch.note:Hide()
	end
end

---------------------------------------------------------------------------
-- Par perso
---------------------------------------------------------------------------
local function makeRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r:SetHeight(ROW_H)
	r.icon = Widgets:ClassIcon(r, 22)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "name", "text")
	r.name:SetPoint("LEFT", COL_NAME, 0)
	r.name:SetWidth(COL_SHARE - COL_NAME - 16)
	r.bar = Widgets:Bar(r, SHARE_W, 2)
	r.bar:SetPoint("LEFT", COL_SHARE, 0)
	r.pct = Widgets:Text(r, "small", "text2")
	r.pct:SetPoint("LEFT", COL_PCT, 0)
	r.delta = Widgets:Text(r, "text", "text2")
	r.delta:SetPoint("RIGHT", r, "LEFT", COL_DELTA, 0)
	r.delta:SetJustifyH("RIGHT")
	r.money = Widgets:Money(r, "name")
	r.money:SetPoint("RIGHT", 0, 0)
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	return r
end

local function fillRows(now, days, account)
	local list = Calc:ByMoney(Hydre.db.chars)
	page.child:SetWidth(page.scroll:GetWidth())
	for _, r in ipairs(page.rows) do r:Hide() end
	for i, item in ipairs(list) do
		local r = page.rows[i]
		if not r then
			r = makeRow(page.child)
			page.rows[i] = r
		end
		local c = item.c
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
		r:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW_H)
		r.icon:SetClass(c.class)
		r.name:SetText(Hydre.Data:DisplayName(c))
		r.name:SetTextColor(T:RGB(c.class or "text"))
		local share = account > 0 and (c.money or 0) / account or 0
		r.bar:SetValue(share, "gold")
		r.pct:SetText(L.PERCENT:format(math.floor(share * 100 + 0.5)))
		local d = Calc:CharDelta(c, now, days)
		if d > 0 then
			r.delta:SetText("+" .. Calc:MoneyShort(d))
			r.delta:SetTextColor(T:RGB("gain"))
		elseif d < 0 then
			r.delta:SetText("-" .. Calc:MoneyShort(d))
			r.delta:SetTextColor(T:RGB("loss"))
		else
			r.delta:SetText(L.STAT_SAME)
			r.delta:SetTextColor(T:RGB("text3"))
		end
		r.money:SetAmount(c.money)
		r:Show()
	end
	page.child:SetHeight(math.max(1, #list * ROW_H))
end

---------------------------------------------------------------------------
-- Écran
---------------------------------------------------------------------------
function Treasure:Build(frame, mod)
	page, module = frame, mod
	frame.total = stat(frame, STAT_X[1], L.TREASURE_TOTAL)
	frame.period = stat(frame, STAT_X[2], L.TREASURE_PERIOD:format(30))
	frame.mail = stat(frame, STAT_X[3], L.TREASURE_MAIL)
	frame.gold = stat(frame, STAT_X[4], L.TREASURE_GOLD)
	frame.picker = periodPicker(frame)
	frame.chart = buildChart(frame)

	local labels = {
		{ L.TREASURE_BY_CHAR, 0, "TOPLEFT" }, { L.TREASURE_SHARE, COL_SHARE, "TOPLEFT" },
	}
	for _, l in ipairs(labels) do
		local lab = Widgets:Label(frame, l[1])
		lab:SetPoint(l[3], l[2], -LIST_LABEL)
	end
	frame.deltaLabel = Widgets:Label(frame, "")
	frame.deltaLabel:SetPoint("TOPRIGHT", frame, "TOPLEFT", COL_DELTA, -LIST_LABEL)
	local gold = Widgets:Label(frame, L.CHARS_COL_GOLD)
	gold:SetPoint("TOPRIGHT", 0, -LIST_LABEL)
	local line = Widgets:Line(frame, "line")
	line:SetPoint("TOPLEFT", 0, -LIST_TOP)
	line:SetPoint("TOPRIGHT", 0, -LIST_TOP)

	local scroll = CreateFrame("ScrollFrame", nil, frame)
	scroll:SetPoint("TOPLEFT", 0, -(LIST_TOP + 1))
	scroll:SetPoint("TOPRIGHT", 0, -(LIST_TOP + 1))
	-- hauteur : un nombre entier de lignes (jamais un perso coupé en bas), la molette avance d'une ligne
	local function fit()
		local room = (frame:GetHeight() or 0) - (LIST_TOP + 1) - 16
		scroll:SetHeight(math.max(ROW_H, math.floor(room / ROW_H) * ROW_H))
	end
	frame:HookScript("OnSizeChanged", fit)
	fit()
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(1, 1)
	scroll:SetScrollChild(child)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = self:GetVerticalScrollRange()
		self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * ROW_H)))
	end)
	frame.scroll, frame.child, frame.rows = scroll, child, {}
	-- la courbe a besoin de sa largeur : redessinée quand la fenêtre a pris sa taille
	frame.chart:SetScript("OnSizeChanged", function() Treasure:Refresh() end)
end

function Treasure:Refresh()
	if not (page and page:IsVisible()) then return end
	local days = module.db.period or 30
	local now = time()
	local chars = Hydre.db.chars
	local account = Hydre.Data:AccountMoney()

	page.total.coins:SetAmount(account)
	page.total.sub:SetText("")

	local series, delta = Calc:MoneySeries(chars, now, days)
	page.period.label:SetText(T:SmallCaps(L.TREASURE_PERIOD:format(days)))
	if delta ~= 0 then
		page.period.coins:SetAmount(delta, true, delta > 0 and "gain" or "loss")
		page.period.sub:SetText("")
	else
		page.period.coins:SetAmount(0, false, "text2")
		page.period.sub:SetText(L.STAT_SAME)
	end

	local mail, n = Calc:MailMoney(chars)
	page.mail.coins:SetAmount(mail, false, mail > 0 and "text" or "text2")
	page.mail.sub:SetText(mail > 0 and L.TREASURE_MAIL_SUB:format(n) or L.TREASURE_MAIL_NONE)

	local sum = Hydre:GoldSummary(days)
	local central = sum and chars[sum.central]
	page.gold:SetShown(central ~= nil)
	if central then
		page.gold.coins:SetAmount(sum.got, sum.got > 0, sum.got > 0 and "gain" or "text2")
		local sub = L.TREASURE_GOLD_SUB:format(Hydre.Data:DisplayName(central))
		if sum.back > 0 then sub = sub .. " · " .. L.TREASURE_GOLD_BACK:format(Calc:MoneyShort(sum.back)) end
		page.gold.sub:SetText(sub)
	end

	self:RefreshPicker()
	page.deltaLabel:SetText(T:SmallCaps(L.TREASURE_COL_DELTA:format(days)))
	drawChart(page.chart, series, now, days)
	fillRows(now, days, account)
end
