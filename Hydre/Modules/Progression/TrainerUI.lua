-- Hydre, module Progression : maître de classe (3.2). Maquettes validées : docs/maquette-progression-maitre.png
-- (onglet « Maître » de la rubrique) et docs/maquette-progression-maitre-panneau.png (panneau collé au maître).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local date = _G.date
local IsShiftKeyDown = _G.IsShiftKeyDown

local P = Hydre.Progression
local Trainer = P.Trainer
local Talents = P.Talents

local UI = {}
P.TrainerUI = UI

-- mise en page de l'onglet (maquette / 2, depuis le haut à gauche de la rubrique)
local SUB_Y = 54 -- choix « Sorts de la classe / Démons (Familier) »
local STAT_Y, STAT_X = 80, { 0, 280, 560 }
local LIST_Y, LINE_Y, ROW0 = 166, 178, 186
local LEVEL_W, PILL_H, PILL_GAP, PILL_LINE = 75, 19, 6, 25
local GROUP_W = 150 -- grimoires : place du nom du démon
local COST_W = 110
local BOTTOM = 90 -- place gardée en bas (réglages)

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

-- Ce qu'on montre : « class » (sorts du maître de classe), « pet » (maître des familiers, chasseur),
-- « demons » (grimoires du maître des démons, démoniste). Rend la clé du catalogue, celle de la visite, les talents
-- (sorts de classe seulement) et les options du résumé (grimoires : appris, regroupés par démon).
function UI:Context(key, c, mode)
	if mode == "pet" then return c.class .. "_PET", key .. "#PET", nil, nil end
	if mode == "demons" then
		local known = module.db.demonKnown[key] or {}
		return c.class .. "_DEMON", key, nil, {
			known = known,
			group = function(s)
				local demon, order = Trainer:DemonOf(s.name)
				return demon, L["PROG_DEMON_" .. demon], order
			end,
		}
	end
	return c.class, key, talentNames(c.class, key), nil
end

-- Partie supplémentaire de la classe : démons (démoniste), familier (chasseur), sinon aucune.
function UI:ExtraMode(c)
	if c.class == "WARLOCK" then return "demons" end
	if c.class == "HUNTER" then return "pet" end
end

function UI:Summary(key, c, mode)
	local cat, visit, talents, opts = self:Context(key, c, mode or "class")
	return Trainer:Summary(module.db, cat, visit, c.level, talents, opts)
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
	b.lvl = Widgets:Text(b, "label", "text3") -- grimoires : niveau requis, à droite de la pastille
	b.lvl:SetPoint("LEFT", b.rank, "RIGHT", 8, 0)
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
		local text = L.PROG_TRAIN_COST:format(Hydre:FormatMoney(self.cost or 0))
		local help = self.state == "talent" and L.PROG_TRAIN_TALENT or
			(self.state == "skip" and L.PROG_TRAIN_SKIPPED or L.PROG_TRAIN_CHOSEN)
		-- description du sort (relevée chez le maître), puis les lignes d'Hydre
		local extra = { { text, "text2" }, { help, "text2" }, { L.PROG_TRAIN_HELP, "text3" } }
		if Widgets:ShowGameTip(self, "lines", self.tip, { "TOPLEFT", self, "BOTTOMLEFT", 0, -4 }, extra) then return end
		if self.item and Widgets:ShowGameTip(self, "item", self.item, { "TOPLEFT", self, "BOTTOMLEFT", 0, -4 }, extra) then
			return
		end
		Widgets:ShowTooltip(self, self.title, text .. "\n" .. help .. "\n" .. L.PROG_TRAIN_HELP)
	end)
	b:SetScript("OnLeave", function(self)
		Widgets:HideGameTip(self)
		Widgets:HideTooltip(self)
	end)
	return b
end

local function fillPill(b, catKey, class, s, showLevel)
	b.class, b.key, b.cost, b.state, b.tip, b.item = catKey, s.key, s.cost, s.state, s.tip, s.item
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
	b.lvl:SetText(showLevel and L.PROG_LEVEL:format(s.level or 0) or "")
	b.lvl:ClearAllPoints()
	if showLevel then
		b.lvl:SetPoint("RIGHT", -9, 0) -- grimoires : niveau calé à droite (pastilles de même largeur, alignées)
	else
		b.lvl:SetPoint("LEFT", b.rank, "RIGHT", 8, 0)
	end
	b:SetWidth(22 + math.ceil(b.name:GetStringWidth() + (s.rank > 0 and b.rank:GetStringWidth() + 3 or 0)
		+ (showLevel and b.lvl:GetStringWidth() + 8 or 0)) + 9)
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
	view.sub = "class"
	view.subs = {}
	for i, mode in ipairs({ "class", "extra" }) do
		local b = CreateFrame("Button", nil, view)
		b.text = Widgets:Text(b, "text", "text2")
		b.text:SetPoint("LEFT")
		b.line = Widgets:Line(b, "text", "ARTWORK")
		b.line:SetPoint("BOTTOMLEFT", 0, -1)
		b.line:SetPoint("BOTTOMRIGHT", 0, -1)
		b.mode = mode
		-- au-dessus du panneau Familier / Démons (son fond cachait le trait sous l'onglet, 0.7.46)
		b:SetFrameLevel(b:GetFrameLevel() + 40)
		b:SetScript("OnClick", function(self)
			view.sub = self.mode
			view.offset = 0
			P.RefreshAll()
		end)
		if i == 1 then
			b:SetPoint("TOPLEFT", 0, -SUB_Y)
		else
			b:SetPoint("LEFT", view.subs[1], "RIGHT", 22, 0)
		end
		view.subs[i] = b
	end
	view.subNote = Widgets:Text(view, "small", "text3")
	view.subNote:SetPoint("TOPRIGHT", 0, -(SUB_Y + 2))
	view.now = stat(STAT_X[1], "")
	view.total = stat(STAT_X[2], L.PROG_TRAIN_TOTAL)
	view.saved = stat(STAT_X[3], L.PROG_TRAIN_SAVED)

	view.by = Widgets:Label(view, L.PROG_TRAIN_BY_LEVEL)
	view.by:SetPoint("TOPLEFT", 0, -LIST_Y)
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
	view.autoSwitch = option(64, L.PROG_TRAIN_AUTO, "trainerAuto")
	view.remindSwitch = option(40, L.PROG_TRAIN_REMIND_OPT, "trainerRemind")
	view.barsSwitch = option(16, L.PROG_BARS_AUTO_OPT, "barsAuto")
	-- interrupteurs alignés l'un sous l'autre, après le plus long texte (place pour « Activé / Désactivé »)
	local function align()
		local w = 0
		for _, l in ipairs(labels) do w = math.max(w, l:GetStringWidth()) end
		for _, sw in ipairs({ view.autoSwitch, view.remindSwitch, view.barsSwitch }) do
			sw:ClearAllPoints()
			sw:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", math.ceil(w) + 80, sw.y - 3)
		end
	end
	align()
	view:HookScript("OnShow", align)
	P.BeastUI:Build(view, mod) -- « Familier » du chasseur : dressage et plans (3.2d)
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
	local extra = self:ExtraMode(c)
	if not extra then view.sub = "class" end
	local mode = view.sub == "extra" and extra or "class"
	view.subs[1].text:SetText(L.PROG_SUB_CLASS:format(Hydre.Data:ClassName(c):lower()))
	view.subs[2].text:SetText(extra == "demons" and L.PROG_SUB_DEMONS or L.PROG_SUB_PET)
	for _, b in ipairs(view.subs) do
		local on = (b.mode == "extra") == (mode ~= "class")
		b.text:SetTextColor(T:RGB(on and "white" or "text2"))
		b.line:SetShown(on)
		b:SetSize(math.ceil(b.text:GetStringWidth()) + 2, 18)
		b:SetShown(extra ~= nil)
	end
	P.BeastUI:Show(mode == "pet")
	if mode == "pet" then
		P.BeastUI:Refresh(key, c)
		return
	end
	local catKey = self:Context(key, c, mode)
	local cat = Trainer:Catalog(module.db, catKey)
	view.subNote:SetText((mode ~= "class" and cat and cat.at) and
		L[mode == "demons" and "PROG_DEMON_NOTE" or "PROG_PET_NOTE"]:format(date(L.DATE_SHORT, cat.at)) or "")
	view.by:SetText(T:SmallCaps(mode == "demons" and L.PROG_DEMON_BY or L.PROG_TRAIN_BY_LEVEL))
	local sum = self:Summary(key, c, mode)
	local grouped = mode == "demons"
	local level = c.level or 0
	view.now.label:SetText(T:SmallCaps(L.PROG_TRAIN_NOW:format(level)))
	view.now.coins:SetAmount(sum.now.cost, false, sum.now.cost > 0 and "text" or "text2")
	view.now.sub:SetText(sum.now.n > 0 and (grouped and L.PROG_DEMON_NOW_SUB or L.PROG_TRAIN_NOW_SUB):format(sum.now.n)
		or L.PROG_TRAIN_NOW_NONE)
	view.now.sub:SetTextColor(T:RGB(sum.now.n > 0 and "accent" or "text2"))
	view.total.coins:SetAmount(sum.total.cost, false, "text")
	view.total.sub:SetText((grouped and L.PROG_DEMON_TOTAL_SUB or L.PROG_TRAIN_TOTAL_SUB):format(sum.total.n))
	view.saved.coins:SetAmount(sum.saved.cost, false, sum.saved.cost > 0 and "gain" or "text2")
	view.saved.sub:SetText((grouped and L.PROG_DEMON_SAVED_SUB or L.PROG_TRAIN_SAVED_SUB):format(sum.saved.n))

	for _, r in ipairs(view.rows) do
		r.level:Hide()
		r.dot:Hide()
		r.hover:Hide()
		r.cost:Hide()
		r.line:Hide()
	end
	for _, b in ipairs(view.pills) do b:Hide() end
	local hasCatalog = cat ~= nil
	view.empty:SetText(mode == "demons" and L.PROG_DEMON_NOT_SEEN or (mode == "pet" and L.PROG_PET_NOT_SEEN
		or L.PROG_TRAIN_NOT_SEEN))
	view.empty:SetShown(not hasCatalog)
	if not hasCatalog then return end

	local width = view:GetWidth() or 870
	local limit = (view:GetHeight() or 500) - BOTTOM
	view.offset = math.max(0, math.min(view.offset or 0, #sum.levels - 1))
	local y, nPill = ROW0 + 6, 0
	local gridW
	for i = view.offset + 1, #sum.levels do
		local row = sum.levels[i]
		-- hauteur de la ligne : pastilles qui reviennent à la ligne
		local left = grouped and GROUP_W or LEVEL_W
		if grouped and not gridW then
			-- grimoires : toutes les pastilles à la largeur de la plus large, pour qu'elles s'alignent en colonnes
			gridW = 0
			local probe = view.pills[1] or makePill(view)
			view.pills[1] = probe
			for _, rw in ipairs(sum.levels) do
				for _, sp in ipairs(rw.spells) do
					fillPill(probe, catKey, c.class, sp, true)
					gridW = math.max(gridW, probe:GetWidth())
				end
			end
			probe:Hide()
		end
		local x, lines = left, 1
		local placed = {}
		for _, s in ipairs(row.spells) do
			nPill = nPill + 1
			local b = view.pills[nPill]
			if not b then
				b = makePill(view)
				view.pills[nPill] = b
			end
			fillPill(b, catKey, c.class, s, grouped)
			if grouped then b:SetWidth(gridW) end
			if x + b:GetWidth() > width - COST_W and x > left then
				x, lines = left, lines + 1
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
		local now = not grouped and row.level <= level
		r.level:SetText(row.label or L.PROG_LEVEL:format(row.level))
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
	view.barsSwitch:SetChecked(module.db.barsAuto)
end

---------------------------------------------------------------------------
-- Panneau collé à la fenêtre du maître : ce qu'on peut apprendre ici, cases à cocher, « Apprendre la sélection »
---------------------------------------------------------------------------
local CONFIRM_COST = 10000 -- 1 pièce d'or : au-delà, « Apprendre » demande une confirmation
local PANEL_W, PANEL_ROW = 320, 26 -- 320 : place pour « Remplacer les anciens rangs » et « Désactivé »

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
	Widgets:Border(panel, "line2")
	local logo = panel:CreateTexture(nil, "ARTWORK")
	T:SetLogo(logo, "logo32")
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
	panel.learn = Widgets:Button(panel, L.PROG_PANEL_LEARN, true, function()
		-- au-delà de CONFIRM_COST : un premier clic pour confirmer (le bouton dit « Confirmer : ... »)
		if panel.needConfirm and panel.confirmed ~= panel.selKey then
			panel.confirmed = panel.selKey
			UI:RefreshPanel()
			return
		end
		panel.confirmed = nil
		if panel.mode == "demons" then
			P.BuyGrimoires(true)
		elseif panel.mode == "beast" then
			return -- dressage : c'est le bouton protégé posé par-dessus qui enseigne (placeTeach)
		else
			P.BuySelection(true)
		end
	end)
	panel.later = Widgets:Text(panel, "small", "text3")
	panel.note = Widgets:Text(panel, "small", "text3", L.PROG_PANEL_NOTE)
	panel.none = Widgets:Text(panel, "small", "text3", L.PROG_PANEL_NONE)
	local autoLabel = Widgets:Text(panel, "small", "text2", L.PROG_PANEL_AUTO)
	autoLabel:SetPoint("BOTTOMLEFT", 14, 16)
	panel.autoLabel = autoLabel
	panel.auto = Widgets:Switch(panel, function(checked) module.db.trainerAuto = checked end)
	panel.auto:SetPoint("BOTTOMRIGHT", -14, 12)
	-- barres d'action (3.2c) : anciens rangs encore posés
	panel.barsLabel = Widgets:Label(panel, L.PROG_BARS)
	panel.barsCount = Widgets:Text(panel, "text", "gold")
	panel.barsLine = Widgets:Line(panel, "line")
	panel.barsRows = {}
	panel.barsBtn = Widgets:Button(panel, L.PROG_BARS_REPLACE, true, function() P.ReplaceBars() end)
	Widgets:SetTooltip(panel.barsBtn, L.PROG_BARS_REPLACE, L.PROG_BARS_TIP)
	local barsAutoLabel = Widgets:Text(panel, "small", "text2", L.PROG_BARS_AUTO)
	barsAutoLabel:SetPoint("BOTTOMLEFT", 14, 40)
	panel.barsAutoLabel = barsAutoLabel
	panel.barsAuto = Widgets:Switch(panel, function(checked)
		module.db.barsAuto = checked
		if checked then P.ReplaceBars() end
	end)
	panel.barsAuto:SetPoint("BOTTOMRIGHT", -14, 36)
end

-- Partie « Barres d'action » du panneau, à partir de y ; rend la hauteur prise (0 si rien à remplacer).
local function barsSection(y)
	local list = Trainer:OldRanks()
	for _, r in ipairs(panel.barsRows) do r:Hide() end
	local shown = #list > 0
	panel.barsLabel:SetShown(shown)
	panel.barsCount:SetShown(shown)
	panel.barsLine:SetShown(shown)
	panel.barsBtn:SetShown(shown)
	if not shown then return 0 end
	panel.barsLabel:ClearAllPoints()
	panel.barsLabel:SetPoint("TOPLEFT", 14, -(y + 2))
	panel.barsCount:ClearAllPoints()
	panel.barsCount:SetPoint("TOPRIGHT", -14, -y)
	panel.barsCount:SetText(L.PROG_BARS_COUNT:format(#list))
	panel.barsLine:ClearAllPoints()
	panel.barsLine:SetPoint("TOPLEFT", 14, -(y + 18))
	panel.barsLine:SetPoint("TOPRIGHT", -14, -(y + 18))
	local yy = y + 24
	local S = _G.C_Spell
	for i, a in ipairs(list) do
		local r = panel.barsRows[i]
		if not r then
			r = CreateFrame("Frame", nil, panel)
			r:SetHeight(PANEL_ROW)
			r.icon = Widgets:ClassIcon(r, 15)
			r.icon:SetPoint("LEFT", 0, 0)
			r.name = Widgets:Text(r, "text", "text")
			r.name:SetPoint("LEFT", 23, 0)
			r.ranks = Widgets:Text(r, "small", "text3")
			r.ranks:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
			r.where = Widgets:Text(r, "small", "text3")
			r.where:SetPoint("RIGHT", 0, 0)
			r:EnableMouse(true)
			r:SetScript("OnEnter", function(self)
				Widgets:ShowGameTip(self, "spell", self.best, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 })
			end)
			r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
			panel.barsRows[i] = r
		end
		local okI, icon = pcall(S and S.GetSpellTexture, a.best)
		r.best = a.best
		r.icon:SetItem(okI and icon or nil, "text2")
		r.name:SetText(a.name)
		r.ranks:SetText(L.PROG_BARS_RANKS:format(a.old, T:Wrap(L.PROG_BARS_RANK:format(a.new), "gold")))
		r.where:SetText(L.PROG_BARS_WHERE:format(Trainer:SlotPlace(a.slot)))
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 14, -yy)
		r:SetPoint("TOPRIGHT", -14, -yy)
		r:Show()
		yy = yy + PANEL_ROW
	end
	local combat = _G.InCombatLockdown and _G.InCombatLockdown()
	panel.barsBtn:ClearAllPoints()
	panel.barsBtn:SetPoint("TOPLEFT", 14, -(yy + 8))
	panel.barsBtn:SetPoint("TOPRIGHT", -14, -(yy + 8))
	if panel.barsBtn.SetEnabled then panel.barsBtn:SetEnabled(not combat) end
	panel.barsBtn:SetAlpha(combat and 0.4 or 1)
	return yy + 48 - y
end

function UI:ShowPanel(mode)
	if not panel then buildPanel() end
	panel.mode = mode or "class"
	panel.learn.label:SetText(panel.mode == "demons" and L.PROG_PANEL_BUY
		or (panel.mode == "beast" and L.PROG_PANEL_TEACH or L.PROG_PANEL_LEARN))
	panel.off = {} -- dressage : rangs décochés pour cette fois (le plan ne change pas)
	local frame = panel.mode == "demons" and _G.MerchantFrame or _G.ClassTrainerFrame
	panel:ClearAllPoints()
	if frame and frame:IsShown() then
		panel:SetPoint("TOPLEFT", frame, "TOPRIGHT", 8, 0)
	else
		panel:SetPoint("RIGHT", _G.UIParent, "RIGHT", -60, 0)
	end
	panel:Show()
	if frame and frame:IsShown() then
		Widgets:Follow(panel, function() return frame:IsShown() and frame end, function() UI:HidePanel() end)
	else
		panel.followGet = nil -- pas de fenêtre du jeu connue : pas de surveillance (ancienne surveillance oubliée)
	end
	self:RefreshPanel()
	-- au premier affichage, le jeu n'affiche pas toujours les textes posés tout de suite : on les repose
	Hydre:After(0.3, function() if panel:IsShown() then Widgets:Redraw(panel) end end)
end

---------------------------------------------------------------------------
-- Dressage des bêtes : le jeu bloque BuyTrainerService appelé par un addon, même dans un clic, et même par une macro
-- « /run » (0.7.52 : « ForceTaint »). On fait donc cliquer les boutons de la fenêtre du jeu, comme le joueur, par des
-- boutons protégés du jeu (SecureActionButtonTemplate) : « Enseigner la sélection » est couvert par HydreTeachButton,
-- dont la macro clique HydreTeachRow (type « click » : clique la ligne de la technique dans la liste du jeu, qui n'a
-- pas de nom) puis « Dresser » (ClassTrainerTrainButton). La ligne est cherchée juste avant chaque clic (PreClick, hors
-- combat), parmi celles visibles : sinon, faire défiler la liste du jeu. La fenêtre du jeu n'est pas modifiée.
-- Un rang par clic : la liste est relue à chaque réponse du jeu (TRAINER_UPDATE).
---------------------------------------------------------------------------
local TEACH_MACRO = "/click HydreTeachRow\n/click ClassTrainerTrainButton"
local teach, teachRow

-- N° du service montré par une ligne de la liste du jeu (données de la ligne, sinon son ID).
local function rowIndex(f)
	local ok, d = pcall(f.GetElementData, f)
	if ok then
		if type(d) == "number" then return d end
		if type(d) == "table" then
			for _, k in ipairs({ "skillIndex", "serviceIndex", "index", "id", "ID" }) do
				if type(d[k]) == "number" then return d[k] end
			end
		end
	end
	local okI, id = pcall(f.GetID, f)
	return okI and type(id) == "number" and id > 0 and id or nil
end

-- Textes d'une ligne (ses FontString et celles de ses enfants directs).
local function rowTexts(f)
	local out = {}
	local function scan(frame)
		for _, r in ipairs({ frame:GetRegions() }) do
			if r.GetText then
				local ok, t = pcall(r.GetText, r)
				if ok and type(t) == "string" and not (_G.issecretvalue and _G.issecretvalue(t)) then out[#out + 1] = t end
			end
		end
	end
	pcall(scan, f)
	for _, c in ipairs({ f:GetChildren() }) do pcall(scan, c) end
	return out
end

-- Ligne visible de la liste du jeu pour ce rang (par son n° ; à défaut, par son nom et son rang écrits).
local function findRow(s)
	local frame = _G.ClassTrainerFrame
	local box = frame and frame.ScrollBox
	if not box then return nil end
	local list = {}
	local ok, frames = pcall(box.GetFrames, box)
	if ok and type(frames) == "table" then
		list = frames
	elseif box.ScrollTarget then
		list = { box.ScrollTarget:GetChildren() }
	end
	local byText
	local rank = tostring(s.raw or s.rank)
	for _, f in ipairs(list) do
		local okV, visible = pcall(f.IsVisible, f)
		if okV and visible then
			if rowIndex(f) == s.index then return f end
			local hasName, hasRank = false, false
			for _, t in ipairs(rowTexts(f)) do
				if t == s.name then hasName = true end
				for n in t:gmatch("%d+") do
					if n == rank then hasRank = true end
				end
			end
			if hasName and hasRank then byText = byText or f end
		end
	end
	return byText
end

local function firstTeach()
	if not (panel and panel:IsShown() and panel.mode == "beast" and panel.learn:IsShown()) then return nil end
	local s = (panel.beastList or {})[1]
	return s and type(s.index) == "number" and s or nil
end

local function placeTeach(on)
	if _G.InCombatLockdown and _G.InCombatLockdown() then return end -- replacé à la fin du combat (CombatEnded)
	if not on then
		if teach then teach:Hide() end
		return
	end
	if not teach then
		teachRow = CreateFrame("Button", "HydreTeachRow", _G.UIParent, "SecureActionButtonTemplate")
		teachRow:SetSize(1, 1)
		teachRow:RegisterForClicks("AnyUp", "AnyDown")
		teachRow:SetAttribute("type", "click")
		teachRow:Hide()
		teach = CreateFrame("Button", "HydreTeachButton", _G.UIParent, Widgets.SECURE_TEMPLATE)
		teach:SetFrameStrata("DIALOG")
		Widgets:HideInCombat(teach)
		teach:RegisterForClicks("AnyUp", "AnyDown")
		teach:SetAttribute("type", "macro")
		teach:SetScript("PreClick", function(self, _, down)
			if _G.InCombatLockdown and _G.InCombatLockdown() then return end
			local s = firstTeach()
			local free = panel and panel.beastFree
			local short = s and free and (s.cost or 0) > free
			local row = s and not short and _G.ClassTrainerTrainButton and findRow(s)
			teachRow:SetAttribute("clickbutton", row)
			self:SetAttribute("macrotext", row and TEACH_MACRO or "")
			-- une seule fois par clic (le bouton reçoit l'appui et le relâchement)
			if down or not s then return end
			if short then
				Hydre:Print(L.PROG_BEAST_SHORT, s.name, s.rank, s.cost or 0, free)
			elseif not row then
				Hydre:Print(L.PROG_BEAST_SCROLL, s.name, s.rank)
			end
		end)
		teach:SetScript("OnEnter", function()
			local f = panel and panel.learn:GetScript("OnEnter")
			if f then f(panel.learn) end
		end)
		teach:SetScript("OnLeave", function()
			local f = panel and panel.learn:GetScript("OnLeave")
			if f then f(panel.learn) end
		end)
	end
	-- même place que notre bouton, en coordonnées de l'écran (jamais ancré à notre panneau, qu'on cache)
	local b = panel.learn
	local l, bottom, w, h = b:GetRect()
	if not l then
		teach:Hide()
		return
	end
	local k = b:GetEffectiveScale() / _G.UIParent:GetEffectiveScale()
	teach:ClearAllPoints()
	teach:SetPoint("BOTTOMLEFT", _G.UIParent, "BOTTOMLEFT", l * k, bottom * k)
	teach:SetSize(w * k, h * k)
	teach:Show()
end

function UI:HidePanel()
	if panel then panel:Hide() end
	placeTeach(false)
end

-- Fin du combat : le jeu a caché le bouton protégé à l'entrée en combat ; remis en place si le panneau est là.
function UI:CombatEnded()
	if panel and panel:IsShown() then
		self:RefreshPanel()
	else
		placeTeach(false)
	end
end

-- Mode du panneau affiché (« class », « demons », « beast »), nil s'il est fermé.
function UI:PanelMode()
	return panel and panel:IsShown() and panel.mode or nil
end

-- Case à cocher du maître de classe : sauter / reprendre un sort (choix gardé pour la classe).
local function classCheckClick(self)
	local db = module.db
	local cl = self:GetParent().class
	db.skips[cl] = db.skips[cl] or {}
	local cat = Trainer:Catalog(db, cl)
	if cat then Trainer:ToggleSkip(db.skips[cl], cat.spells, self:GetParent().key, true) end
	P.RefreshAll()
end

-- reset : vider les textes avant de les reposer (le jeu ne redessine pas un texte inchangé)
function UI:RefreshPanel(reset)
	if not (panel and panel:IsShown()) then return end
	if reset then
		for _, fs in ipairs({ panel.who, panel.sel, panel.gold, panel.later, panel.note, panel.none, panel.learn.label,
			panel.goldLabel, panel.selLabel, panel.autoLabel, panel.barsAutoLabel }) do
			if fs then
				local txt = fs:GetText()
				fs:SetText("")
				fs:SetText(txt)
			end
		end
	end
	local key, c = Data:Key(), Data:Current()
	if not (key and c) then return end
	panel.who:SetText(Data:DisplayName(c) .. " · " .. L.PROG_LEVEL:format(c.level or 0))
	panel.who:SetTextColor(T:RGB(c.class or "text"))
	local mode = panel.mode or "class"
	if mode == "beast" then return self:RefreshBeastPanel(key, c) end
	panel.auto:Show()
	panel.autoLabel:Show()
	panel.goldLabel:SetText(T:SmallCaps(L.PROG_PANEL_GOLD))
	panel.note:SetText(L.PROG_PANEL_NOTE)
	panel.none:SetText(L.PROG_PANEL_NONE)
	panel.sel:SetTextColor(T:RGB("text"))
	local catKey, _, talents, opts = self:Context(key, c, mode)
	local cat = Trainer:Catalog(module.db, catKey)
	local skips = module.db.skips[catKey] or {}
	local avail = {}
	if mode == "demons" then
		-- grimoires utilisables maintenant, pas encore appris par le démon, pas déjà dans les sacs
		for _, g in ipairs(Trainer:ReadMerchant()) do
			-- niveau pas encore connu (objet pas chargé) : celui du relevé, sinon pas montré cette fois (0.7.102)
			local old = cat and cat.spells and cat.spells[Trainer:Key(g.name, g.rank)]
			local level = g.level or (old and old.level and old.level > 0 and old.level) or nil
			if level and level <= (c.level or 0) and not P.GrimoireKnown(opts and opts.known, g) and not P.InBags(g.item) then
				avail[#avail + 1] = g
			end
		end
	else
		for _, s in ipairs(Trainer:Read(cat and cat.spells)) do
			if s.category == "available" and not (talents and talents[s.name] == false) then avail[#avail + 1] = s end
		end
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
				if not Widgets:ShowGameTip(self, "lines", self.tip, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 }) and self.item then
					Widgets:ShowGameTip(self, "item", self.item, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 })
				end
			end)
			r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
			panel.rows[i] = r
		end
		-- clic : sauter / reprendre (posé à chaque mise à jour : le panneau du dressage partage ces lignes)
		r.check:SetScript("OnClick", classCheckClick)
		local k = Trainer:Key(s.name, s.rank)
		local on = not skips[k]
		r.class, r.key, r.tip, r.item = catKey, k, s.tip, s.item
		r.check:SetOn(on)
		r.icon:SetItem(s.icon, on and c.class or "line2")
		r.name:SetText(s.name)
		r.name:SetTextColor(T:RGB(on and "text" or "text3"))
		r.rank:SetText(s.rank > 0 and s.rank or "")
		r.rank:SetTextColor(T:RGB(on and "gold" or "text3"))
		r.cost:SetText(Hydre:FormatMoney(s.cost))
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
	panel.sel:SetText(L.PROG_PANEL_SEL:format(selN, Hydre:FormatMoney(selCost)))
	panel.goldLabel:ClearAllPoints()
	panel.goldLabel:SetPoint("TOPLEFT", 14, -(y + 38))
	panel.gold:ClearAllPoints()
	panel.gold:SetPoint("TOPRIGHT", -14, -(y + 36))
	panel.gold:SetText(Hydre:FormatMoney(_G.GetMoney and _G.GetMoney() or 0))
	panel.learn:ClearAllPoints()
	panel.learn:SetPoint("TOPLEFT", 14, -(y + 64))
	panel.learn:SetPoint("TOPRIGHT", -14, -(y + 64))
	panel.learn:SetShown(selN > 0)
	-- bouton : ce qu'on achète et son prix ; au-delà de CONFIRM_COST, un clic pour confirmer d'abord
	panel.selKey = selN .. ":" .. selCost
	panel.needConfirm = selCost >= CONFIRM_COST
	local what = (mode == "demons" and L.PROG_PANEL_BUY_N or L.PROG_PANEL_LEARN_N):format(selN, Hydre:FormatMoney(selCost))
	panel.learn.label:SetText(panel.needConfirm and panel.confirmed == panel.selKey and L.PROG_PANEL_CONFIRM:format(what)
		or what)
	local sum = self:Summary(key, c, mode)
	panel.later:SetText((mode == "demons" and L.PROG_PANEL_LATER_DEMONS or L.PROG_PANEL_LATER)
		:format(math.max(0, sum.total.n - sum.now.n)))
	panel.later:ClearAllPoints()
	panel.later:SetPoint("TOPLEFT", 14, -(y + 102))
	panel.note:ClearAllPoints()
	panel.note:SetPoint("TOPLEFT", 14, -(y + 120))
	panel.auto:SetChecked(module.db.trainerAuto)
	panel.barsAuto:SetShown(mode == "class")
	panel.barsAutoLabel:SetShown(mode == "class")
	panel.barsAuto:SetChecked(module.db.barsAuto)
	local bars = 0
	if mode == "class" then
		bars = barsSection(y + 150)
	else
		for _, w in ipairs({ panel.barsLabel, panel.barsCount, panel.barsLine, panel.barsBtn }) do w:Hide() end
		for _, r in ipairs(panel.barsRows) do r:Hide() end
	end
	panel:SetHeight(y + 180 + (bars > 0 and bars + 10 or 0) + (mode == "class" and 24 or 0))
end

---------------------------------------------------------------------------
-- Panneau collé au Dressage des bêtes (chasseur) : rangs du plan du familier qu'on peut enseigner maintenant,
-- cases à cocher, « Enseigner la sélection » (même panneau que chez le maître).
---------------------------------------------------------------------------
function UI:RefreshBeastPanel(key, c)
	local db = module.db
	local Beast = P.Beast
	local services = Trainer:Read()
	local known = {}
	for k in pairs(db.demonKnown[key] or {}) do known[k] = true end
	for _, s in ipairs(services) do
		if s.category == "used" then known[s.name .. "#" .. s.rank] = true end
	end
	local plans = Beast:Plans(db, key)
	local plan = plans.list[plans.active or 1]
	-- par technique du plan : le plus haut rang disponible ici entre le rang du familier et le rang visé
	local best = {}
	for _, s in ipairs(services) do
		local target = plan and plan.ranks[s.name]
		-- la fenêtre du jeu sait mieux que nous ce que ce familier peut apprendre : on se fie à « disponible »
		if s.category == "available" and target and s.rank <= target then
			if not best[s.name] or s.rank > best[s.name].rank then best[s.name] = s end
		end
	end
	local avail = {}
	for _, s in pairs(best) do avail[#avail + 1] = s end
	table.sort(avail, function(a, b) return a.name < b.name end)
	local total, spent = Beast:Points()
	local free = total and (total - (spent or 0)) or nil
	panel.beastFree = free
	local pet = Beast:PetInfo()
	local petName = (not Hydre.Data:Demo() and pet.name) or pet.family or L.PROG_BEAST_NO_PET
	panel.who:SetText(petName .. ((pet.family and pet.family ~= petName) and (" · " .. pet.family) or ""))
	panel.who:SetTextColor(T:RGB(c.class or "text"))

	for _, r in ipairs(panel.rows) do r:Hide() end
	local y = 72
	local selCost, selN = 0, 0
	panel.beastList = {}
	for i, s in ipairs(avail) do
		local r = panel.rows[i]
		if not r then
			r = CreateFrame("Frame", nil, panel)
			r:SetHeight(PANEL_ROW)
			r.check = makeCheck(r)
			r.check:SetPoint("LEFT", 0, 0)
			r.icon = Widgets:ClassIcon(r, 15)
			r.icon:SetPoint("LEFT", 23, 0)
			r.name = Widgets:Text(r, "text", "text")
			r.name:SetPoint("LEFT", 46, 0)
			r.rank = Widgets:Text(r, "text", "gold")
			r.rank:SetPoint("LEFT", r.name, "RIGHT", 4, 0)
			r.cost = Widgets:Text(r, "small", "text2")
			r.cost:SetPoint("RIGHT", 0, 0)
			r:EnableMouse(true)
			r:SetScript("OnEnter", function(self)
				Widgets:ShowGameTip(self, "lines", self.tip, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 })
			end)
			r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
			panel.rows[i] = r
		end
		local k = s.name .. "#" .. s.rank
		local on = not panel.off[k]
		r.key, r.tip = k, s.tip
		r.check:SetScript("OnClick", function(self)
			local kk = self:GetParent().key
			panel.off[kk] = not panel.off[kk] or nil
			UI:RefreshPanel()
		end)
		r.check:SetOn(on)
		r.icon:SetItem(s.icon, on and c.class or "line2")
		r.name:SetText(s.name)
		r.name:SetTextColor(T:RGB(on and "text" or "text3"))
		r.rank:SetText(s.rank)
		r.rank:SetTextColor(T:RGB(on and "gold" or "text3"))
		r.cost:SetText(L.PROG_BEAST_PT:format(s.cost or 0))
		r.cost:SetTextColor(T:RGB(on and "text2" or "text3"))
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 14, -y)
		r:SetPoint("TOPRIGHT", -14, -y)
		r:Show()
		y = y + PANEL_ROW
		if on then
			selCost, selN = selCost + (s.cost or 0), selN + 1
			panel.beastList[#panel.beastList + 1] = s
		end
	end
	panel.none:SetText(plan and L.PROG_PANEL_BEAST_NONE or L.PROG_PANEL_BEAST_NOPLAN)
	panel.none:SetShown(#avail == 0)
	panel.none:ClearAllPoints()
	panel.none:SetPoint("TOPLEFT", 14, -(y + 4))
	panel.none:SetPoint("TOPRIGHT", -14, -(y + 4))
	panel.none:SetJustifyH("LEFT")
	panel.none:SetWordWrap(true)
	if #avail == 0 then y = y + 6 + panel.none:GetStringHeight() end
	panel.sep:ClearAllPoints()
	panel.sep:SetPoint("TOPLEFT", 14, -(y + 4))
	panel.sep:SetPoint("TOPRIGHT", -14, -(y + 4))
	panel.selLabel:ClearAllPoints()
	panel.selLabel:SetPoint("TOPLEFT", 14, -(y + 16))
	panel.sel:ClearAllPoints()
	panel.sel:SetPoint("TOPRIGHT", -14, -(y + 14))
	panel.sel:SetText(L.PROG_PANEL_SEL_PTS:format(selN, selCost))
	panel.sel:SetTextColor(T:RGB((free and selCost > free) and "gold" or "text"))
	panel.goldLabel:SetText(T:SmallCaps(L.PROG_PANEL_FREE))
	panel.goldLabel:ClearAllPoints()
	panel.goldLabel:SetPoint("TOPLEFT", 14, -(y + 38))
	panel.gold:ClearAllPoints()
	panel.gold:SetPoint("TOPRIGHT", -14, -(y + 36))
	panel.gold:SetText(free or "?")
	panel.learn:ClearAllPoints()
	panel.learn:SetPoint("TOPLEFT", 14, -(y + 64))
	panel.learn:SetPoint("TOPRIGHT", -14, -(y + 64))
	panel.learn:SetShown(selN > 0)
	panel.needConfirm = false -- dressage : des points, pas d'or
	panel.later:SetText(plan and L.PROG_PANEL_BEAST_PLAN:format(plan.name) or "")
	panel.later:ClearAllPoints()
	panel.later:SetPoint("TOPLEFT", 14, -(y + 102))
	panel.note:SetText(L.PROG_PANEL_BEAST_NOTE)
	panel.note:ClearAllPoints()
	panel.note:SetPoint("TOPLEFT", 14, -(y + 120))
	panel.note:SetPoint("TOPRIGHT", -14, -(y + 120))
	panel.note:SetJustifyH("LEFT")
	panel.note:SetWordWrap(true)
	panel.auto:Hide()
	panel.autoLabel:Hide()
	panel.barsAuto:Hide()
	panel.barsAutoLabel:Hide()
	for _, w in ipairs({ panel.barsLabel, panel.barsCount, panel.barsLine, panel.barsBtn }) do w:Hide() end
	for _, r in ipairs(panel.barsRows) do r:Hide() end
	panel:SetHeight(y + 140 + panel.note:GetStringHeight())
end

-- Textes reposés à l'image suivante après chaque mise à jour (Widgets:Redraw : sur Forever, un texte tout juste posé
-- ne s'affiche parfois pas).
do
	local refresh = UI.RefreshPanel
	---@diagnostic disable-next-line: duplicate-set-field
	UI.RefreshPanel = function(self, ...)
		refresh(self, ...)
		_G.C_Timer.After(0, function()
			if panel and panel:IsShown() then Widgets:Redraw(panel) end
			placeTeach(firstTeach() ~= nil)
		end)
	end
end
