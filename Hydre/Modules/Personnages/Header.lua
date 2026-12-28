-- Hydre, module Personnages : bandeau du haut (fourni vide par le noyau). docs/maquette-personnages.png
-- À gauche le perso en jeu ; à droite les repères : trésor sur 7 jours, composants du compte au prix de l'hôtel des
-- ventes (avec Auctionator, 0.7.156), temps de jeu de la semaine, repos plein. Après le nom du perso, la cloche des
-- rappels du compte (0.7.177).
-- (Le quatrième, « Chaque jour », viendra avec le module des journalières.)
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local time = _G.time

local P = Hydre.Personnages
local Calc = P.Calc

local Header = {}
P.Header = Header

local STAT_X = { 431, 601, 751 } -- début de chaque repère dans le bandeau (maquette / 2)
local STAT_X4 = { 371, 521, 631, 771 } -- avec le repère « Composants » (docs/maquette-bandeau-composants.png, A)
local COMP_EVERY = 30 -- secondes entre deux calculs de la valeur des composants
local SPARK_W, SPARK_H = 54, 13

local box -- cadre du module, posé dans le bandeau du noyau

-- Repère : étiquette, grand chiffre, ligne du dessous, infobulle en clair.
local function stat(parent, x, label, tip)
	local f = CreateFrame("Frame", nil, parent)
	f:SetPoint("TOPLEFT", x, -24)
	f:SetSize(150, 60)
	f.label = Widgets:Label(f, label)
	f.label:SetPoint("TOPLEFT", 0, 0)
	f.big = Widgets:Text(f, "bigStrong", "text") -- grands chiffres du bandeau en gras (demande du joueur, 0.3.18)
	f.big:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -5)
	f.sub = Widgets:Text(f, "small", "text2")
	f.sub:SetPoint("TOPLEFT", f.big, "BOTTOMLEFT", 0, -3)
	f:EnableMouse(true)
	if tip then Widgets:SetTooltip(f, label, tip, "ANCHOR_BOTTOM") end
	return f
end

-- Petite courbe (traits fins) ; ignorée si le jeu ne sait pas tracer de traits.
local function sparkline(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(SPARK_W, SPARK_H)
	f.segs = {}
	function f:SetValues(values, color)
		for _, s in ipairs(self.segs) do s:Hide() end
		if not self.CreateLine or #values < 2 then return end
		local lo, hi = math.huge, -math.huge
		for _, v in ipairs(values) do lo, hi = math.min(lo, v), math.max(hi, v) end
		local span = (hi - lo > 0) and (hi - lo) or 1
		local function pt(i)
			local x = (i - 1) / (#values - 1) * SPARK_W
			local y = (hi - lo > 0) and ((values[i] - lo) / span * SPARK_H) or SPARK_H / 2
			return x, y
		end
		for i = 1, #values - 1 do
			local s = self.segs[i]
			if not s then
				s = self:CreateLine(nil, "ARTWORK")
				s:SetThickness(1)
				self.segs[i] = s
			end
			local x1, y1 = pt(i)
			local x2, y2 = pt(i + 1)
			s:SetStartPoint("BOTTOMLEFT", self, x1, y1)
			s:SetEndPoint("BOTTOMLEFT", self, x2, y2)
			s:SetColorTexture(T:RGB(color))
			s:Show()
		end
	end
	return f
end

local function place(f, x)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", x, -24)
end

-- Objet d'artisanat (classe « Artisanat » du jeu, n° 7) ; retenu, la classe d'un objet ne change pas.
local classOf = {}
local function isComp(id)
	local cls = classOf[id]
	if cls == nil then
		local CI = _G.C_Item
		local ok, _, _, _, _, _, classID = pcall(CI and CI.GetItemInfoInstant, id)
		cls = ok and type(classID) == "number" and classID or false
		if cls then classOf[id] = cls end
	end
	return cls == 7
end

local function components(now)
	if not box.comp.data or now - (box.comp.at or 0) >= COMP_EVERY then
		box.comp.data = Calc:Components(Hydre.db.chars, isComp, function(id) return Hydre.AH:Price(id) end)
		box.comp.at = now
	end
	return box.comp.data
end

-- Infobulle du repère : les plus chers, par perso, objets sans prix, âge du relevé.
local function compDetail(d)
	local rows = {}
	for i = 1, math.min(4, #d.top) do
		local it = d.top[i]
		rows[#rows + 1] = { i == 1 and L.STAT_COMP_TOP or nil, Hydre.db.itemNames[it.id] or ("#" .. it.id),
			T:ItemColor(it.id), right = L.STAT_COMP_QTY:format(Hydre:FormatNumber(it.n), Calc:MoneyShort(it.value)),
			rightColor = "text" }
	end
	if #d.chars > 0 then rows[#rows + 1] = { false } end
	for i = 1, math.min(5, #d.chars) do
		local c = Hydre.db.chars[d.chars[i].key] or {}
		rows[#rows + 1] = { i == 1 and L.STAT_COMP_CHARS or nil, Data:DisplayName(c), c.class or "text",
			right = Calc:MoneyShort(d.chars[i].value), rightColor = "text" }
	end
	local foot = {}
	if d.noPrice > 0 then foot[#foot + 1] = L.STAT_COMP_NOPRICE:format(d.noPrice) end
	local age = d.top[1] and Hydre.AH:Age(d.top[1].id)
	if age then foot[#foot + 1] = age < 1 and L.STAT_COMP_AGE0 or L.STAT_COMP_AGE:format(age) end
	return {
		title = L.STAT_COMP_TITLE,
		subtitle = L.STAT_COMP_SUBTITLE,
		rows = rows,
		labelW = 110,
		footer = #foot > 0 and table.concat(foot, " · ") or nil,
		anchor = "BELOW",
	}
end

local function build()
	local header = Hydre.Window:GetHeader()
	box = CreateFrame("Frame", nil, header)
	box:SetAllPoints()

	box.icon = Widgets:ClassIcon(box, 54, true)
	box.icon:SetPoint("LEFT", 0, -3)
	box.ingame = Widgets:Label(box, L.CHARS_INGAME)
	box.ingame:SetPoint("TOPLEFT", 66, -26)
	box.name = Widgets:Text(box, "hero", "text")
	box.name:SetPoint("TOPLEFT", box.ingame, "BOTTOMLEFT", 0, -5)
	box.sub = Widgets:Text(box, "small", "text2")
	box.sub:SetPoint("TOPLEFT", box.name, "BOTTOMLEFT", 0, -4)
	for _, t in ipairs({ box.name, box.sub }) do t:SetWordWrap(false) end -- coupés avant le premier repère

	box.gold = stat(box, STAT_X[1], L.STAT_GOLD, L.STAT_GOLD_TIP)
	box.gold.coin = box.gold:CreateTexture(nil, "OVERLAY")
	box.gold.coin:SetTexture(T.tex.coin)
	box.gold.coin:SetSize(12, 12) -- vraie pièce, centrée sur le chiffre
	box.gold.coin:SetPoint("LEFT", box.gold.big, "RIGHT", 7, 1)
	box.gold.coin:SetVertexColor(T:RGB("gold"))
	box.gold.spark = sparkline(box.gold)
	box.gold.spark:SetPoint("BOTTOMLEFT", box.gold.coin, "BOTTOMRIGHT", 12, -6)

	-- composants du compte au prix d'Auctionator (0.7.156)
	box.comp = stat(box, STAT_X4[2], L.STAT_COMP, nil)
	box.comp.coin = box.comp:CreateTexture(nil, "OVERLAY")
	box.comp.coin:SetTexture(T.tex.coin)
	box.comp.coin:SetSize(12, 12)
	box.comp.coin:SetPoint("LEFT", box.comp.big, "RIGHT", 7, 1)
	box.comp.coin:SetVertexColor(T:RGB("gold"))
	box.comp:SetScript("OnEnter", function(self)
		Widgets:ShowDetail(self, compDetail(components(time())))
	end)
	box.comp:SetScript("OnLeave", function(self) Widgets:HideDetail(self) end)

	box.week = stat(box, STAT_X[2], L.STAT_WEEK, L.STAT_WEEK_TIP)
	box.rest = stat(box, STAT_X[3], L.STAT_REST, L.STAT_REST_TIP)
	-- repos plein : chiffre centré sous son étiquette (demande du joueur, 0.3.17)
	box.rest.big:ClearAllPoints()
	box.rest.big:SetPoint("TOP", box.rest.label, "BOTTOM", 0, -5)
end

---------------------------------------------------------------------------
-- Rappels du compte : cloche à côté du perso en jeu, nombre dans une pastille (docs/maquette-bandeau-rappels.png,
-- B, 0.7.177). Survol : la liste ; clic : un panneau avec la liste cliquable (la rubrique qui va avec) et les réglages.
---------------------------------------------------------------------------
local REM_PAGE = { mail = "repaire", bags = "repaire", talents = "progression", rest = "personnages",
	prof = "savoirfaire" }
local REM_LABEL = { mail = "REM_MAIL", bags = "REM_BAGS", talents = "REM_TALENTS", rest = "REM_REST", prof = "REM_PROF" }
local PANEL_W, ROW_H, PAD = 380, 20, 16

local function settings()
	local m = Hydre.Modules:Get("personnages")
	return m and m.db or {}
end

local function reminders(now)
	local s = settings()
	return Calc:Reminders(Hydre.db.chars, now or time(), Data:Key(), {
		mail = s.remMail, bags = s.remBags, talents = s.remTalents, rest = s.remRest, prof = s.remProf,
		mailDays = s.remMailDays, bagSlots = s.remBagSlots, onlyCurrent = s.remOnly })
end

local function remColor(r)
	if r.urgent then return "loss" end
	return r.kind == "rest" and "accent" or "gold"
end

local function remDetail(r)
	if r.kind == "mail" then return L.REM_D_MAIL:format(r.letters or 0, Hydre:FormatDuration(r.left)) end
	if r.kind == "bags" then return L.REM_D_BAGS:format(r.free or 0) end
	if r.kind == "talents" then return L.REM_D_TALENTS:format(r.points or 0) end
	if r.kind == "rest" then return L.REM_D_REST end
	return L.REM_D_PROF:format(r.prof or "?", r.rank or 0, r.max or 0)
end

-- Phrase du chat pour un rappel (le plus urgent, à la connexion).
function Header:Sentence(r)
	local name = Data:DisplayName(r.c)
	if r.kind == "mail" then return L.REM_CHAT_MAIL:format(name, Hydre:FormatDuration(r.left)) end
	if r.kind == "bags" then return L.REM_CHAT_BAGS:format(name, r.free or 0) end
	if r.kind == "talents" then return L.REM_CHAT_TALENTS:format(name, r.points or 0) end
	if r.kind == "rest" then return L.REM_CHAT_REST:format(name) end
	return L.REM_CHAT_PROF:format(name, r.prof or "?", r.rank or 0, r.max or 0)
end

-- Rappels rangés par sorte (dans chaque sorte, l'ordre du calcul : le plus pressé d'abord).
local function byKind(list)
	local groups = {}
	for _, kind in ipairs(Calc.REMIND_KINDS) do
		local items = {}
		for _, r in ipairs(list) do
			if r.kind == kind then items[#items + 1] = r end
		end
		if #items > 0 then groups[#groups + 1] = { kind = kind, items = items } end
	end
	return groups
end

local function remTip(list)
	local rows = {}
	for g, group in ipairs(byKind(list)) do
		if g > 1 then rows[#rows + 1] = { false } end
		for i, r in ipairs(group.items) do
			rows[#rows + 1] = { i == 1 and L[REM_LABEL[group.kind]] or nil, Data:DisplayName(r.c), r.c.class or "text",
				right = remDetail(r), rightColor = remColor(r) }
		end
	end
	return {
		title = L.REM_TITLE,
		subtitle = L.REM_SUB:format(#list),
		rows = rows,
		footer = L.REM_FOOT,
		anchor = "BELOW",
	}
end

-- Le panneau ---------------------------------------------------------------
local panel

local function openPage(kind)
	local W = Hydre.Window
	local page = REM_PAGE[kind]
	if page and W.pages and W.pages[page] then W:Select(page) end
	panel:Hide()
end

local function panelRow(i)
	local r = panel.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, panel.list)
	r:SetHeight(ROW_H)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetAllPoints()
	r.hover:SetColorTexture(1, 1, 1, 0.06)
	r.hover:Hide()
	r.name = Widgets:Text(r, "small", "text")
	r.name:SetPoint("LEFT", PAD + 8, 0)
	r.detail = Widgets:Text(r, "small", "text")
	r.detail:SetPoint("RIGHT", -PAD, 0)
	r:SetScript("OnEnter", function(self) self.hover:Show() end)
	r:SetScript("OnLeave", function(self) self.hover:Hide() end)
	r:SetScript("OnClick", function(self) openPage(self.kind) end)
	panel.rows[i] = r
	return r
end

local function panelLabel(i)
	local l = panel.labels[i]
	if not l then
		l = Widgets:Label(panel.list, "")
		panel.labels[i] = l
	end
	return l
end

function Header:RefreshPanel()
	if not (panel and panel:IsShown()) then return end
	local list = reminders()
	for _, r in ipairs(panel.rows) do r:Hide() end
	for _, l in ipairs(panel.labels) do l:Hide() end
	local y, nRow, nLabel = 0, 0, 0
	for _, group in ipairs(byKind(list)) do
		nLabel = nLabel + 1
		local l = panelLabel(nLabel)
		l:SetText(T:SmallCaps(L[REM_LABEL[group.kind]]))
		l:ClearAllPoints()
		l:SetPoint("TOPLEFT", PAD, -(y + 6))
		l:Show()
		y = y + 24
		for _, item in ipairs(group.items) do
			nRow = nRow + 1
			local r = panelRow(nRow)
			r.kind = item.kind
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -y)
			r:SetPoint("TOPRIGHT", 0, -y)
			r.name:SetText(Data:DisplayName(item.c))
			r.name:SetTextColor(T:RGB(item.c.class or "text"))
			r.detail:SetText(remDetail(item))
			r.detail:SetTextColor(T:RGB(remColor(item)))
			r:Show()
			y = y + ROW_H
		end
		y = y + 6
	end
	panel.none:SetShown(#list == 0)
	if #list == 0 then y = 26 end
	panel.list:SetHeight(y)
	panel:SetHeight(58 + y + panel.set:GetHeight() + 8)
end

local function buildPanel(anchor)
	local s = settings()
	panel = CreateFrame("Frame", nil, box)
	panel:SetFrameStrata("DIALOG")
	panel:SetWidth(PANEL_W)
	panel:EnableMouse(true)
	panel:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -6, -6)
	Widgets:Parchment(panel, "small")
	panel.title = Widgets:Text(panel, "name", "pclass", L.REM_TITLE)
	panel.title:SetPoint("TOPLEFT", PAD, -14)
	panel.sub = Widgets:Text(panel, "small", "text2", L.REM_CLICK)
	panel.sub:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -4)
	panel.close = Widgets:IconButton(panel, T.tex.close, 10, "pclass")
	panel.close.hoverColor = "white"
	panel.close:SetPoint("TOPRIGHT", -6, -6)
	panel.close:SetScript("OnClick", function() panel:Hide() end)
	panel.rows, panel.labels = {}, {}
	panel.list = CreateFrame("Frame", nil, panel)
	panel.list:SetPoint("TOPLEFT", 0, -58)
	panel.list:SetPoint("TOPRIGHT", 0, -58)
	panel.none = Widgets:Text(panel.list, "small", "text3", L.REM_NONE)
	panel.none:SetPoint("TOPLEFT", PAD, -6)

	-- réglages
	local set = CreateFrame("Frame", nil, panel)
	set:SetPoint("TOPLEFT", panel.list, "BOTTOMLEFT", 0, 0)
	set:SetPoint("TOPRIGHT", panel.list, "BOTTOMRIGHT", 0, 0)
	panel.set = set
	local line = Widgets:Line(set, "line2")
	line:SetPoint("TOPLEFT", PAD, -4)
	line:SetPoint("TOPRIGHT", -PAD, -4)
	local head = Widgets:Label(set, L.REM_SETTINGS)
	head:SetPoint("TOPLEFT", PAD, -16)
	local y = 40
	local function changed()
		Header:Refresh()
	end
	local function check(key, text, tip)
		local c = Widgets:Check(set, function(on)
			s[key] = on
			changed()
		end)
		c:SetChecked(s[key])
		c:SetPoint("TOPLEFT", PAD, -y)
		local t = Widgets:Text(set, "small", "text", text)
		t:SetPoint("LEFT", c, "RIGHT", 8, 0)
		if tip then Widgets:SetTooltip(c, text, tip) end
		y = y + 26
		return c
	end
	local function slider(key, lo, hi, fmt)
		local sl = Widgets:Slider(set, {
			min = lo, max = hi, step = 1, width = 100, value = s[key],
			format = function(v) return fmt:format(v) end,
			onChange = function(v, final)
				s[key] = v
				if final then changed() end
			end,
		})
		sl:SetPoint("RIGHT", set, "TOPRIGHT", -PAD + 8, -(y - 26 + 8))
		local less = Widgets:Text(set, "small", "text2", L.REM_LESS)
		less:SetPoint("RIGHT", sl, "LEFT", -8, 0)
	end
	check("remMail", L.REM_MAIL)
	slider("remMailDays", 1, 7, L.REM_DAYS)
	check("remBags", L.REM_BAGS)
	slider("remBagSlots", 1, 10, L.REM_SLOTS)
	check("remTalents", L.REM_TALENTS)
	check("remRest", L.REM_REST)
	check("remProf", L.REM_PROF)
	y = y + 8
	check("remOnly", L.REM_ONLY, L.REM_ONLY_TIP)
	check("remChat", L.REM_CHAT, L.REM_CHAT_TIP)
	set:SetHeight(y + 4)
	panel:Hide()
end

local function buildBell()
	local bell = Widgets:IconButton(box, T.tex.bell, 14, "accent")
	bell.hoverColor = "white"
	bell.badge = CreateFrame("Frame", nil, bell)
	bell.badge:SetSize(14, 14)
	bell.badge:SetPoint("CENTER", bell, "TOPRIGHT", -3, -4)
	bell.badge.dot = bell.badge:CreateTexture(nil, "OVERLAY")
	bell.badge.dot:SetTexture(T.tex.dot)
	bell.badge.dot:SetAllPoints()
	bell.badge.text = Widgets:Text(bell.badge, "small", "text")
	bell.badge.text:SetPoint("CENTER", 0, 0)
	bell.badge.text:SetTextColor(0.1, 0.1, 0.11)
	bell:SetScript("OnEnter", function(self)
		self:Refresh(true)
		if not (panel and panel:IsShown()) then Widgets:ShowDetail(self, remTip(reminders())) end
	end)
	bell:SetScript("OnLeave", function(self)
		self:Refresh(false)
		Widgets:HideDetail(self)
	end)
	bell:SetScript("OnClick", function(self)
		Widgets:HideDetail(self)
		if not panel then buildPanel(self) end
		panel:SetShown(not panel:IsShown())
		Header:RefreshPanel()
	end)
	return bell
end

-- Cloche : montrée s'il y a des rappels (ou si son panneau est ouvert), posée juste après le nom du perso.
function Header:RefreshBell(nameW)
	box.bell = box.bell or buildBell()
	local list = reminders()
	local n = #list
	local open = panel and panel:IsShown()
	box.bell:SetShown(n > 0 or open)
	box.bell.badge:SetShown(n > 0)
	if n > 0 then
		box.bell.badge.text:SetText(n > 9 and "9+" or tostring(n))
		box.bell.badge.dot:SetVertexColor(T:RGB(list[1].urgent and "loss" or "gold"))
	end
	local w = math.min(box.name:GetStringWidth() or 0, nameW)
	box.bell:ClearAllPoints()
	box.bell:SetPoint("LEFT", box.name, "LEFT", w + 8, 0)
	self:RefreshPanel()
end

-- Une ligne dans le chat à l'arrivée en jeu : le nombre de rappels et le plus urgent (réglage « Le dire dans le chat »).
function Header:Announce()
	if not settings().remChat then return end
	local list = reminders()
	if #list == 0 then return end
	Hydre:Print(L.REM_CHAT_LINE:format(#list, self:Sentence(list[1])))
end

function Header:Refresh()
	if not box then
		if not Hydre.Window.frame then return end -- fenêtre jamais ouverte : construit à la première ouverture
		build()
	end
	box:Show()
	local now = time()
	local chars = Hydre.db.chars
	local key = Data:Key()
	local c = Data:Current()

	-- repères : un de plus avec Auctionator (composants du compte)
	local withComp = Hydre.AH and Hydre.AH:Available() or false
	local xs = withComp and STAT_X4 or { STAT_X[1], nil, STAT_X[2], STAT_X[3] }
	place(box.gold, xs[1])
	place(box.week, xs[3])
	place(box.rest, xs[4])
	box.comp:SetShown(withComp)
	if withComp then
		place(box.comp, xs[2])
		local d = components(now)
		box.comp.big:SetText(Hydre:FormatNumber(math.floor(d.total / 10000)))
		box.comp.sub:SetText(L.STAT_COMP_SUB:format(Hydre:FormatNumber(d.count)))
	end
	local nameW = xs[1] - 66 - 14 - 34 -- place de la cloche des rappels après le nom (0.7.177)
	box.name:SetWidth(nameW)
	box.sub:SetWidth(xs[1] - 66 - 14)

	-- perso en jeu
	if c then
		box.icon:SetClass(c.class)
		box.name:SetText(Data:DisplayName(c))
		box.name:SetTextColor(T:RGB(c.class or "text"))
		local sub = L.CHARS_SUB:format(c.level or 0, Calc:Zone(c))
		if c.lastLogin then sub = sub .. " · " .. L.CHARS_SINCE:format(Hydre:FormatDuration(now - c.lastLogin)) end
		box.sub:SetText(sub)
	end
	self:RefreshBell(nameW)

	-- trésor sur 7 jours
	local series, delta = Calc:MoneySeries(chars, now, 7)
	box.gold.big:SetText(Hydre:FormatNumber(math.floor(Data:AccountMoney() / 10000)))
	if delta > 0 then
		box.gold.sub:SetText("+" .. Calc:MoneyShort(delta))
		box.gold.sub:SetTextColor(T:RGB("gain"))
	elseif delta < 0 then
		box.gold.sub:SetText("-" .. Calc:MoneyShort(delta))
		box.gold.sub:SetTextColor(T:RGB("loss"))
	else
		box.gold.sub:SetText(L.STAT_SAME)
		box.gold.sub:SetTextColor(T:RGB("text3"))
	end
	box.gold.spark:SetValues(series, delta < 0 and "loss" or "gain")

	-- temps de jeu de la semaine
	local played, n = Calc:WeekPlayed(chars, now)
	box.week.big:SetText(Hydre:FormatDuration(played))
	box.week.sub:SetText(L.STAT_WEEK_SUB:format(n))

	-- repos plein
	local full, total, nextC, nextT = Calc:RestSummary(chars, now, key)
	box.rest:SetShown(total > 0)
	box.rest.big:SetText(("%d / %d"):format(full, total))
	-- la ligne du dessous reste alignée à gauche, sous le chiffre centré
	box.rest.sub:ClearAllPoints()
	box.rest.sub:SetPoint("TOPLEFT", box.rest.label, "BOTTOMLEFT", 0, -(8 + box.rest.big:GetStringHeight()))
	if nextC then
		box.rest.sub:SetText(L.STAT_REST_NEXT:format(Data:ShortName(nextC), Hydre:FormatDuration(nextT)))
	elseif full == total then
		box.rest.sub:SetText(L.STAT_REST_ALL)
	else
		box.rest.sub:SetText("")
	end
	box.rest.sub:SetTextColor(T:RGB("accent"))
end

function Header:Hide()
	if panel then panel:Hide() end
	if box then box:Hide() end
end
