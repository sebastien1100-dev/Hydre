-- Hydre, module Progression : maître de classe (3.2). Maquettes validées : docs/maquette-progression-maitre.png
-- (onglet « Maître » de la rubrique) et docs/maquette-progression-maitre-panneau.png (panneau collé au maître).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local IsShiftKeyDown = _G.IsShiftKeyDown

local P = Hydre.Progression
local Trainer = P.Trainer
local Talents = P.Talents

local UI = {}
P.TrainerUI = UI

-- mise en page de l'onglet (maquette / 2, depuis le haut à gauche de la rubrique)
local STAT_Y, STAT_X = 74, { 0, 280, 560 }
local LIST_Y, LINE_Y, ROW0 = 160, 172, 180
local LEVEL_W, PILL_H, PILL_GAP, PILL_LINE = 75, 19, 6, 25
local COST_W = 110
local BOTTOM = 54 -- place gardée en bas (réglages)

local view, module
local panel

---------------------------------------------------------------------------
-- Données
---------------------------------------------------------------------------
-- Talents de la classe pour un perso : { [nom] = appris ou prévu }.
local function talentNames(class, key)
	local db = module.db
	local m = db.chars[key]
	return Trainer:TalentNames(db.trees[class], m and m.ranks, Talents:Planned(Talents:ActivePlan(db, class)))
end

function UI:Summary(key, c)
	return Trainer:Summary(module.db, c.class, key, c.level, talentNames(c.class, key))
end

---------------------------------------------------------------------------
-- Pastille d'un sort : capsule (bouts arrondis, milieu étiré), petite icône, nom, rang
---------------------------------------------------------------------------
local function capsule(f, layer, inset)
	local parts = {}
	for i, tc in ipairs({ { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }) do
		local t = f:CreateTexture(nil, layer)
		t:SetTexture(T.tex.pill)
		t:SetTexCoord(tc[1], tc[2], 0, 1)
		t:SetHeight(PILL_H - inset * 2)
		parts[i] = t
	end
	local h = PILL_H - inset * 2
	parts[1]:SetWidth(h / 2)
	parts[1]:SetPoint("LEFT", inset, 0)
	parts[3]:SetWidth(h / 2)
	parts[3]:SetPoint("RIGHT", -inset, 0)
	parts[2]:SetPoint("LEFT", parts[1], "RIGHT")
	parts[2]:SetPoint("RIGHT", parts[3], "LEFT")
	return parts
end

local function tint(parts, color)
	for _, t in ipairs(parts) do t:SetVertexColor(T:RGB(color)) end
end

local function makePill(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(PILL_H)
	b.border = capsule(b, "BORDER", 0)
	b.fill = capsule(b, "ARTWORK", 1)
	tint(b.fill, "tile")
	b.icon = Widgets:ClassIcon(b, 13)
	b.icon:SetPoint("LEFT", 4, 0)
	b.name = Widgets:Text(b, "small", "text")
	b.name:SetPoint("LEFT", 22, 0)
	b.rank = Widgets:Text(b, "small", "gold")
	b.rank:SetPoint("LEFT", b.name, "RIGHT", 3, 0)
	b.strike = b:CreateTexture(nil, "OVERLAY")
	b.strike:SetHeight(1)
	b.strike:SetPoint("LEFT", b.name, "LEFT", -1, 0)
	b.strike:SetPoint("RIGHT", b.rank, "RIGHT", 1, 0)
	b.strike:SetColorTexture(T:RGB("text3"))
	b:SetScript("OnClick", function(self)
		local db = module.db
		db.skips[self.class] = db.skips[self.class] or {}
		local cat = Trainer:Catalog(db, self.class)
		if cat then Trainer:ToggleSkip(db.skips[self.class], cat.spells, self.key, IsShiftKeyDown and IsShiftKeyDown()) end
		P.RefreshAll()
	end)
	b:SetScript("OnEnter", function(self)
		local text = L.PROG_TRAIN_COST:format(Hydre:FormatMoneyText(self.cost or 0))
		local help = self.state == "talent" and L.PROG_TRAIN_TALENT or
			(self.state == "skip" and L.PROG_TRAIN_SKIPPED or L.PROG_TRAIN_CHOSEN)
		-- description du sort (relevée chez le maître), puis les lignes d'Hydre
		local extra = { { text, "text2" }, { help, "text2" }, { L.PROG_TRAIN_HELP, "text3" } }
		if Widgets:ShowGameTip(self, "lines", self.tip, { "TOPLEFT", self, "BOTTOMLEFT", 0, -4 }, extra) then return end
		Widgets:ShowTooltip(self, self.title, text .. "\n" .. help .. "\n" .. L.PROG_TRAIN_HELP)
	end)
	b:SetScript("OnLeave", function(self)
		Widgets:HideGameTip(self)
		Widgets:HideTooltip(self)
	end)
	return b
end

local function fillPill(b, class, s)
	b.class, b.key, b.cost, b.state, b.tip = class, s.key, s.cost, s.state, s.tip
	b.title = s.name .. (s.rank > 0 and (" " .. s.rank) or "")
	local on = s.state == "buy"
	b.name:SetText(s.name)
	b.name:SetTextColor(T:RGB(on and "text" or "text3"))
	b.rank:SetText(s.rank > 0 and s.rank or "")
	b.rank:SetTextColor(T:RGB(on and "gold" or "text3"))
	b.icon:SetItem(s.icon, on and class or "line2")
	b.icon:SetAlpha(on and 1 or 0.45)
	tint(b.border, on and class or "line2")
	b.strike:SetShown(s.state == "skip")
	b:SetWidth(22 + math.ceil(b.name:GetStringWidth() + (s.rank > 0 and b.rank:GetStringWidth() + 3 or 0)) + 9)
end

---------------------------------------------------------------------------
-- Onglet « Maître »
---------------------------------------------------------------------------
local function stat(x, label)
	local f = {}
	f.label = Widgets:Label(view, label)
	f.label:SetPoint("TOPLEFT", x, -STAT_Y)
	f.coins = Widgets:Coins(view, "big")
	f.coins:SetPoint("TOPLEFT", x, -(STAT_Y + 16))
	f.sub = Widgets:Text(view, "small", "text2")
	f.sub:SetPoint("TOPLEFT", x, -(STAT_Y + 52))
	return f
end

-- Le module, connu dès son activation (le panneau du maître peut s'ouvrir avant que la rubrique ait été construite).
function UI:SetModule(mod)
	module = mod
end

function UI:Build(root, mod)
	module = mod
	view = CreateFrame("Frame", nil, root)
	view:SetAllPoints()
	view:Hide()
	root.trainerView = view
	view.rows, view.pills = {}, {}
	view.now = stat(STAT_X[1], "")
	view.total = stat(STAT_X[2], L.PROG_TRAIN_TOTAL)
	view.saved = stat(STAT_X[3], L.PROG_TRAIN_SAVED)

	local by = Widgets:Label(view, L.PROG_TRAIN_BY_LEVEL)
	by:SetPoint("TOPLEFT", 0, -LIST_Y)
	local cost = Widgets:Label(view, L.PROG_TRAIN_COL_COST)
	cost:SetPoint("TOPRIGHT", 0, -LIST_Y)
	local line = Widgets:Line(view, "line")
	line:SetPoint("TOPLEFT", 0, -LINE_Y)
	line:SetPoint("TOPRIGHT", 0, -LINE_Y)
	view.empty = Widgets:Text(view, "text", "text3", L.PROG_TRAIN_NOT_SEEN)
	view.empty:SetPoint("TOPLEFT", 0, -(ROW0 + 8))
	view.empty:SetWidth(600)
	view.empty:SetJustifyH("LEFT")

	view:EnableMouseWheel(true)
	view:SetScript("OnMouseWheel", function(_, delta)
		view.offset = math.max(0, (view.offset or 0) - delta)
		P.RefreshAll()
	end)

	-- réglages (un seul endroit : ici) et aide
	local labels = {}
	local function option(y, text, key)
		local label = Widgets:Text(view, "small", "text2", text)
		label:SetPoint("BOTTOMLEFT", 0, y)
		local sw = Widgets:Switch(view, function(checked) module.db[key] = checked end)
		sw:SetChecked(module.db[key])
		sw.y = y
		labels[#labels + 1] = label
		return sw
	end
	view.autoSwitch = option(28, L.PROG_TRAIN_AUTO, "trainerAuto")
	view.remindSwitch = option(4, L.PROG_TRAIN_REMIND_OPT, "trainerRemind")
	-- interrupteurs alignés l'un sous l'autre, après le plus long texte (place pour « Activé / Désactivé »)
	local function align()
		local w = 0
		for _, l in ipairs(labels) do w = math.max(w, l:GetStringWidth()) end
		for _, sw in ipairs({ view.autoSwitch, view.remindSwitch }) do
			sw:ClearAllPoints()
			sw:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", math.ceil(w) + 80, sw.y - 3)
		end
	end
	align()
	view:HookScript("OnShow", align)
end

local function rowFrame(i)
	local r = view.rows[i]
	if r then return r end
	r = {}
	r.level = Widgets:Text(view, "text", "text2")
	r.dot = view:CreateTexture(nil, "ARTWORK")
	r.dot:SetTexture(T.tex.dot)
	r.dot:SetSize(4, 4)
	r.dot:SetVertexColor(T:RGB("accent"))
	r.dot:SetPoint("LEFT", r.level, "RIGHT", 6, 0)
	r.hover = view:CreateTexture(nil, "BACKGROUND")
	r.hover:SetColorTexture(T:RGB("tile"))
	r.hover:SetAlpha(0.6)
	r.cost = Widgets:Coins(view, "text")
	r.line = Widgets:Line(view, "line")
	view.rows[i] = r
	return r
end

function UI:Refresh(key, c)
	if not (view and view:IsVisible()) then return end
	local sum = self:Summary(key, c)
	local level = c.level or 0
	view.now.label:SetText(T:SmallCaps(L.PROG_TRAIN_NOW:format(level)))
	view.now.coins:SetAmount(sum.now.cost, false, sum.now.cost > 0 and "text" or "text2")
	view.now.sub:SetText(sum.now.n > 0 and L.PROG_TRAIN_NOW_SUB:format(sum.now.n) or L.PROG_TRAIN_NOW_NONE)
	view.now.sub:SetTextColor(T:RGB(sum.now.n > 0 and "accent" or "text2"))
	view.total.coins:SetAmount(sum.total.cost, false, "text")
	view.total.sub:SetText(L.PROG_TRAIN_TOTAL_SUB:format(sum.total.n))
	view.saved.coins:SetAmount(sum.saved.cost, false, sum.saved.cost > 0 and "gain" or "text2")
	view.saved.sub:SetText(L.PROG_TRAIN_SAVED_SUB:format(sum.saved.n))

	for _, r in ipairs(view.rows) do
		r.level:Hide()
		r.dot:Hide()
		r.hover:Hide()
		r.cost:Hide()
		r.line:Hide()
	end
	for _, b in ipairs(view.pills) do b:Hide() end
	local hasCatalog = Trainer:Catalog(module.db, c.class) ~= nil
	view.empty:SetShown(not hasCatalog)
	if not hasCatalog then return end

	local width = view:GetWidth() or 870
	local limit = (view:GetHeight() or 500) - BOTTOM
	view.offset = math.max(0, math.min(view.offset or 0, #sum.levels - 1))
	local y, nPill = ROW0 + 6, 0
	for i = view.offset + 1, #sum.levels do
		local row = sum.levels[i]
		-- hauteur de la ligne : pastilles qui reviennent à la ligne
		local x, lines = LEVEL_W, 1
		local placed = {}
		for _, s in ipairs(row.spells) do
			nPill = nPill + 1
			local b = view.pills[nPill]
			if not b then
				b = makePill(view)
				view.pills[nPill] = b
			end
			fillPill(b, c.class, s)
			if x + b:GetWidth() > width - COST_W and x > LEVEL_W then
				x, lines = LEVEL_W, lines + 1
			end
			placed[#placed + 1] = { b = b, x = x, line = lines }
			x = x + b:GetWidth() + PILL_GAP
		end
		local h = lines * PILL_LINE + 8
		if y + h > limit then
			for k = nPill - #row.spells + 1, nPill do view.pills[k]:Hide() end
			break
		end
		for _, p in ipairs(placed) do
			p.b:ClearAllPoints()
			p.b:SetPoint("TOPLEFT", p.x, -(y + (p.line - 1) * PILL_LINE))
			p.b:Show()
		end
		local r = rowFrame(i - view.offset)
		local now = row.level <= level
		r.level:SetText(L.PROG_LEVEL:format(row.level))
		r.level:SetTextColor(T:RGB(now and "white" or "text2"))
		r.level:ClearAllPoints()
		r.level:SetPoint("TOPLEFT", 0, -(y + 3))
		r.level:Show()
		r.dot:SetShown(now)
		r.hover:ClearAllPoints()
		r.hover:SetPoint("TOPLEFT", -9, -(y - 4))
		r.hover:SetPoint("TOPRIGHT", 9, -(y - 4))
		r.hover:SetHeight(h)
		r.hover:SetShown(now)
		r.cost:SetAmount(row.cost, false, row.cost > 0 and "text" or "text3")
		r.cost:ClearAllPoints()
		r.cost:SetPoint("TOPRIGHT", 0, -(y + 3))
		r.cost:Show()
		r.line:ClearAllPoints()
		r.line:SetPoint("TOPLEFT", 0, -(y + h - 4))
		r.line:SetPoint("TOPRIGHT", 0, -(y + h - 4))
		r.line:Show()
		y = y + h
	end
	view.autoSwitch:SetChecked(module.db.trainerAuto)
	view.remindSwitch:SetChecked(module.db.trainerRemind)
end

---------------------------------------------------------------------------
-- Panneau collé à la fenêtre du maître : ce qu'on peut apprendre ici, cases à cocher, « Apprendre la sélection »
---------------------------------------------------------------------------
local PANEL_W, PANEL_ROW = 280, 26

local function makeCheck(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(15, 15)
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	Widgets:Border(b, "label")
	b.mark = b:CreateTexture(nil, "ARTWORK")
	b.mark:SetTexture(T.tex.check)
	b.mark:SetPoint("CENTER")
	b.mark:SetSize(12, 12)
	b.mark:SetVertexColor(T:RGB("bg"))
	function b:SetOn(on)
		self.bg:SetColorTexture(T:RGB(on and "accent" or "tile"))
		self.mark:SetShown(on)
		self:SetBorderColor(on and "accent" or "label")
	end
	return b
end

local function buildPanel()
	panel = CreateFrame("Frame", "HydreTrainerPanel", _G.UIParent)
	panel:SetSize(PANEL_W, 400)
	panel:SetFrameStrata("HIGH")
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(panel, "edge")
	local logo = panel:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(T.tex.logo32)
	logo:SetSize(20, 20)
	logo:SetPoint("TOPLEFT", 14, -13)
	local title = Widgets:Label(panel, L.PROG_PANEL_TITLE)
	title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
	panel.who = Widgets:Text(panel, "text", "text")
	panel.who:SetPoint("TOPLEFT", 14, -44)
	local l1 = Widgets:Line(panel, "line")
	l1:SetPoint("TOPLEFT", 14, -62)
	l1:SetPoint("TOPRIGHT", -14, -62)
	panel.rows = {}
	panel.selLabel = Widgets:Label(panel, L.PROG_PANEL_SELECTION)
	panel.sel = Widgets:Text(panel, "text", "text")
	panel.sel:SetPoint("RIGHT", panel, "LEFT", PANEL_W - 14, 0)
	panel.goldLabel = Widgets:Label(panel, L.PROG_PANEL_GOLD)
	panel.gold = Widgets:Text(panel, "text", "text2")
	panel.sep = Widgets:Line(panel, "line")
	panel.learn = Widgets:Button(panel, L.PROG_PANEL_LEARN, true, function() P.BuySelection(true) end)
	panel.later = Widgets:Text(panel, "small", "text3")
	panel.note = Widgets:Text(panel, "small", "text3", L.PROG_PANEL_NOTE)
	panel.none = Widgets:Text(panel, "small", "text3", L.PROG_PANEL_NONE)
	local autoLabel = Widgets:Text(panel, "small", "text2", L.PROG_PANEL_AUTO)
	autoLabel:SetPoint("BOTTOMLEFT", 14, 16)
	panel.auto = Widgets:Switch(panel, function(checked) module.db.trainerAuto = checked end)
	panel.auto:SetPoint("BOTTOMRIGHT", -14, 12)
end

function UI:ShowPanel()
	if not panel then buildPanel() end
	local frame = _G.ClassTrainerFrame
	panel:ClearAllPoints()
	if frame and frame:IsShown() then
		panel:SetPoint("TOPLEFT", frame, "TOPRIGHT", 8, 0)
	else
		panel:SetPoint("RIGHT", _G.UIParent, "RIGHT", -60, 0)
	end
	panel:Show()
	self:RefreshPanel()
end

function UI:HidePanel()
	if panel then panel:Hide() end
end

function UI:RefreshPanel()
	if not (panel and panel:IsShown()) then return end
	local key, c = Data:Key(), Data:Current()
	if not (key and c) then return end
	panel.who:SetText(Data:DisplayName(c) .. " · " .. L.PROG_LEVEL:format(c.level or 0))
	panel.who:SetTextColor(T:RGB(c.class or "text"))
	local cat = Trainer:Catalog(module.db, c.class)
	local services = Trainer:Read(cat and cat.spells)
	local skips = module.db.skips[c.class] or {}
	local talents = talentNames(c.class, key)
	local avail = {}
	for _, s in ipairs(services) do
		if s.category == "available" and not (talents[s.name] == false) then avail[#avail + 1] = s end
	end
	for _, r in ipairs(panel.rows) do r:Hide() end
	local y = 72
	local selCost, selN = 0, 0
	for i, s in ipairs(avail) do
		local r = panel.rows[i]
		if not r then
			r = CreateFrame("Frame", nil, panel)
			r:SetHeight(PANEL_ROW)
			r.check = makeCheck(r)
			r.check:SetPoint("LEFT", 0, 0)
			r.check:SetScript("OnClick", function(self)
				local db = module.db
				local cl = self:GetParent().class
				db.skips[cl] = db.skips[cl] or {}
				local cat = Trainer:Catalog(db, cl)
				if cat then Trainer:ToggleSkip(db.skips[cl], cat.spells, self:GetParent().key, true) end
				P.RefreshAll()
			end)
			r.icon = Widgets:ClassIcon(r, 15)
			r.icon:SetPoint("LEFT", 23, 0)
			r.name = Widgets:Text(r, "text", "text")
			r.name:SetPoint("LEFT", 46, 0)
			r.rank = Widgets:Text(r, "text", "gold")
			r.rank:SetPoint("LEFT", r.name, "RIGHT", 4, 0)
			r.cost = Widgets:Text(r, "small", "text2")
			r.cost:SetPoint("RIGHT", 0, 0)
			-- survol : description du sort, à droite du panneau
			r:EnableMouse(true)
			r:SetScript("OnEnter", function(self)
				Widgets:ShowGameTip(self, "lines", self.tip, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 })
			end)
			r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
			panel.rows[i] = r
		end
		local k = Trainer:Key(s.name, s.rank)
		local on = not skips[k]
		r.class, r.key, r.tip = c.class, k, s.tip
		r.check:SetOn(on)
		r.icon:SetItem(s.icon, on and c.class or "line2")
		r.name:SetText(s.name)
		r.name:SetTextColor(T:RGB(on and "text" or "text3"))
		r.rank:SetText(s.rank > 0 and s.rank or "")
		r.rank:SetTextColor(T:RGB(on and "gold" or "text3"))
		r.cost:SetText(Hydre:FormatMoneyText(s.cost))
		r.cost:SetTextColor(T:RGB(on and "text2" or "text3"))
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 14, -y)
		r:SetPoint("TOPRIGHT", -14, -y)
		r:Show()
		y = y + PANEL_ROW
		if on then selCost, selN = selCost + s.cost, selN + 1 end
	end
	panel.none:SetShown(#avail == 0)
	panel.none:ClearAllPoints()
	panel.none:SetPoint("TOPLEFT", 14, -(y + 4))
	if #avail == 0 then y = y + 22 end
	panel.sep:ClearAllPoints()
	panel.sep:SetPoint("TOPLEFT", 14, -(y + 4))
	panel.sep:SetPoint("TOPRIGHT", -14, -(y + 4))
	panel.selLabel:ClearAllPoints()
	panel.selLabel:SetPoint("TOPLEFT", 14, -(y + 16))
	panel.sel:ClearAllPoints()
	panel.sel:SetPoint("TOPRIGHT", -14, -(y + 14))
	panel.sel:SetText(L.PROG_PANEL_SEL:format(selN, Hydre:FormatMoneyText(selCost)))
	panel.goldLabel:ClearAllPoints()
	panel.goldLabel:SetPoint("TOPLEFT", 14, -(y + 38))
	panel.gold:ClearAllPoints()
	panel.gold:SetPoint("TOPRIGHT", -14, -(y + 36))
	panel.gold:SetText(Hydre:FormatMoneyText(_G.GetMoney and _G.GetMoney() or 0))
	panel.learn:ClearAllPoints()
	panel.learn:SetPoint("TOPLEFT", 14, -(y + 64))
	panel.learn:SetPoint("TOPRIGHT", -14, -(y + 64))
	panel.learn:SetShown(selN > 0)
	local sum = self:Summary(key, c)
	panel.later:SetText(L.PROG_PANEL_LATER:format(math.max(0, sum.total.n - sum.now.n)))
	panel.later:ClearAllPoints()
	panel.later:SetPoint("TOPLEFT", 14, -(y + 102))
	panel.note:ClearAllPoints()
	panel.note:SetPoint("TOPLEFT", 14, -(y + 120))
	panel.auto:SetChecked(module.db.trainerAuto)
	panel:SetHeight(y + 180)
end
