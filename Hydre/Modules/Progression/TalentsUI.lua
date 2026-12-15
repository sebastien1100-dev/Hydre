-- Hydre, module Progression : écran des talents (3.1). Maquette validée : docs/maquette-progression-talents.png.
-- Choix du perso (une icône par perso) ; les trois arbres en grand (pris / prévus / prochain) ; liste des plans de la
-- classe ; prochain talent ; journal (à venir, puis pris, deux lignes par étape) ; réglages : rappel, placement auto.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local date = _G.date

local P = Hydre.Progression
local Talents = P.Talents

local UI = {}
P.TalentsUI = UI

-- mise en page (maquette / 2, depuis le haut à gauche de la rubrique)
local CHIPS_Y, CHIP, CHIP_STEP = 17, 20, 26
local TITLE_Y, GRID_Y, STEP, IC = 70, 89, 46, 36
local TREE_GAP = 26
local TREE_W = 3 * STEP + IC
local TREES_W = 3 * TREE_W + 2 * TREE_GAP
local SPENT_Y = 423 -- curseur « Points dépensés » (0.7.59, docs/maquette-progression-talents-curseur.png)
local PLANS_Y, PLAN_ROW, PLAN_ROWS = 467, 21, 3
local RX = 601
local NEXT_Y, JOURNAL_Y, JROW0, JROW_H = 70, 140, 160, 33
local UPCOMING = 2
local POPUP_RENAME, POPUP_DELETE, POPUP_CLEAR = "HYDRE_PROG_RENAME", "HYDRE_PROG_DELETE", "HYDRE_PROG_CLEAR"

local page, module

---------------------------------------------------------------------------
-- Données affichées
---------------------------------------------------------------------------
local ACCOUNT = "*compte" -- icône « Tout le compte » (pas une clé de perso)

local function selected()
	if page.key == ACCOUNT then return ACCOUNT, nil end
	local key = page.key or Data:Key()
	local c = key and Hydre.db.chars[key]
	if not c then
		key = Data:Key()
		c = key and Hydre.db.chars[key]
	end
	page.key = key
	return key, c
end

local function treeNames(class, n)
	local names = {}
	for w in (L["PROG_TREES_" .. tostring(class)] or ""):gmatch("[^,]+") do names[#names + 1] = w end
	local out = {}
	for i = 1, n do out[i] = names[i] or L.PROG_TREE_N:format(i) end
	return out
end

local function nodeByID(tree, node)
	for _, n in ipairs(tree and tree.nodes or {}) do
		if n.node == node then return n end
	end
end

local function treeCount(tree)
	local n = 0
	for _, x in ipairs(tree and tree.nodes or {}) do n = math.max(n, x.tree) end
	return n
end

local function textButton(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b.text = Widgets:Text(b, "text", "text2")
	b.text:SetPoint("LEFT")
	b.line = Widgets:Line(b, "text", "ARTWORK")
	b.line:SetPoint("BOTTOMLEFT", 0, -1)
	b.line:SetPoint("BOTTOMRIGHT", 0, -1)
	b.line:Hide()
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("text")) end)
	b:SetScript("OnLeave", function(self) self.text:SetTextColor(T:RGB(self.on and "white" or self.color or "text2")) end)
	function b:SetLabel(text, on, color)
		self.on, self.color = on, color
		self.text:SetText(text)
		self.text:SetTextColor(T:RGB(on and "white" or color or "text2"))
		self.line:SetShown(on)
		self:SetSize(math.ceil(self.text:GetStringWidth()) + 2, 18)
	end
	return b
end

---------------------------------------------------------------------------
-- Choix du perso : une icône de classe par perso, le choisi souligné et nommé à côté
---------------------------------------------------------------------------
local function sortedChars()
	local current = Data:Key()
	local list = {}
	for key, c in pairs(Hydre.db.chars) do list[#list + 1] = { key = key, c = c } end
	table.sort(list, function(a, b)
		if (a.key == current) ~= (b.key == current) then return a.key == current end
		if (a.c.level or 0) ~= (b.c.level or 0) then return (a.c.level or 0) > (b.c.level or 0) end
		return a.key < b.key
	end)
	return list
end

local function refreshChips(c, m)
	local list = sortedChars()
	-- icône « Tout le compte » : seulement dans l'onglet XP (Talents et Maître sont propres à un perso)
	local withAccount = (page.tab or "talents") == "xp"
	page.account:SetShown(withAccount)
	page.accountSep:SetShown(withAccount)
	local shift = withAccount and (CHIP_STEP + 8) or 0
	for i, item in ipairs(list) do
		local b = page.chips[i]
		if not b then
			b = CreateFrame("Button", nil, page)
			b:SetSize(CHIP, CHIP)
			b.icon = Widgets:ClassIcon(b, CHIP)
			b.icon:SetAllPoints()
			b.line = Widgets:Line(b, "text", "ARTWORK")
			b.line:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 2, -5)
			b.line:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", -2, -5)
			b:SetScript("OnClick", function(self)
				page.key = self.key
				page.upto = nil -- autre perso : le curseur revient à tout le plan
				UI:Refresh()
			end)
			b:SetScript("OnEnter", function(self)
				local ch = Hydre.db.chars[self.key]
				if ch then
					Widgets:ShowTooltip(self, T:Wrap(Data:DisplayName(ch), ch.class or "text"),
						L.CHARS_SUB:format(ch.level or 0, ch.zone or "?"))
				end
			end)
			b:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
			page.chips[i] = b
		end
		b.key = item.key
		b.icon:SetClass(item.c.class)
		b.line:SetShown(item.key == page.key)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", shift + (i - 1) * CHIP_STEP, -CHIPS_Y)
		b:Show()
	end
	for i = #list + 1, #page.chips do page.chips[i]:Hide() end
	page.who:ClearAllPoints()
	page.who:SetPoint("LEFT", page, "TOPLEFT", shift + #list * CHIP_STEP + 10, -(CHIPS_Y + CHIP / 2))
	page.account.line:SetShown(page.key == ACCOUNT)
	if not c then -- « Tout le compte »
		page.who:SetText(L.PROG_ACCOUNT)
		page.who:SetTextColor(T:RGB("text"))
		page.whoSub:SetText(L.FOOTER_CHARS:format(#list))
		return
	end
	page.who:SetText(Data:DisplayName(c))
	page.who:SetTextColor(T:RGB(c.class or "text"))
	local sub = L.PROG_WHO_SUB:format(c.level or 0)
	if m and m.spent then sub = sub .. " · " .. L.PROG_POINTS:format(m.spent, m.free or 0) end
	if page.upto and page.preview then
		sub = L.PROG_PREVIEW_SUB:format(page.upto, page.preview.shown, page.preview.total)
	end
	page.whoSub:SetText(sub)
end

---------------------------------------------------------------------------
-- Arbres
---------------------------------------------------------------------------
local function editPlan(class, node, add)
	if page.upto then return end -- aperçu à un niveau passé : le plan ne se change pas
	local plans = Talents:Plans(module.db, class)
	if add then
		if #plans.list == 0 then
			plans.list[1] = { name = L.PROG_PLAN_DEFAULT:format(1), steps = {} }
			plans.active = 1
		end
		local plan = plans.list[plans.active or 1]
		local tree = module.db.trees[class]
		if not Talents:AddStep(plan, node, tree and tree.nodes) then return end
	else
		local plan = plans.list[plans.active or 1]
		if not (plan and #plan.steps > 0) then return end
		table.remove(plan.steps)
	end
	UI:Refresh()
	P.RequestScan() -- placement automatique : le plan vient peut-être de donner un point à placer
end

-- Infobulle d'un talent : une carte (docs/maquette-infobulles.png) avec en tête l'icône, l'arbre et le rang appris,
-- des points pour les rangs (appris, prévus, libres) ; la description du sort lue dans le jeu, puis le plan.
local function showNodeTip(b)
	local extra = { { label = L.PROG_TIP_PLAN }, { L.PROG_NODE_RANK:format(b.rank, b.max), "text" } }
	if b.planned > 0 then extra[#extra + 1] = { L.PROG_NODE_PLANNED:format(b.planned), "text2" } end
	if b.why then extra[#extra + 1] = { b.why, "text3" } end
	extra[#extra + 1] = { false }
	extra[#extra + 1] = { L.PROG_HELP, "text3" }
	extra.head = {
		subtitle = L.PROG_TIP_SUB:format(b.treeName or "", b.rank, b.max),
		pips = { b.rank, math.max(b.rank, b.planned), b.max },
		icon = b.iconTex,
		iconColor = b.class or "text",
	}
	return Widgets:ShowGameTip(b, "spell", b.spell, { "TOPLEFT", b, "TOPRIGHT", 8, 0 }, extra) ~= nil
end

local function hideNodeTip(b)
	Widgets:HideGameTip(b)
end

local function makeNode(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(IC, IC)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b.icon = Widgets:ClassIcon(b, IC)
	b.icon:SetAllPoints()
	-- le rang sur un cadre au-dessus de l'icône (l'icône est un cadre enfant : elle couvrirait un texte du bouton)
	local over = CreateFrame("Frame", nil, b)
	over:SetAllPoints()
	over:SetFrameLevel(b.icon:GetFrameLevel() + 3)
	b.tag = Widgets:Text(over, "text", "text") -- rang bien lisible (texte normal, pas petit)
	b.tag:SetDrawLayer("OVERLAY", 2)
	b.tag:SetPoint("BOTTOMRIGHT", 6, -5)
	-- étiquette : fond sombre et fin liseré autour du rang, sous le texte (cadre entre l'icône et le texte)
	local box = CreateFrame("Frame", nil, b)
	box:SetFrameLevel(b.icon:GetFrameLevel() + 2)
	box:SetPoint("TOPLEFT", b.tag, "TOPLEFT", -3, 2)
	box:SetPoint("BOTTOMRIGHT", b.tag, "BOTTOMRIGHT", 3, -2)
	b.tagBg = box
	local bg = box:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(box, "line2")
	b:SetScript("OnClick", function(self, button)
		editPlan(self.class, self.node, button ~= "RightButton")
		if self:IsMouseOver() then self:GetScript("OnEnter")(self) end -- infobulle à jour (raison d'un refus)
	end)
	b:SetScript("OnEnter", function(self)
		if showNodeTip(self) then return end
		local text = L.PROG_NODE_RANK:format(self.rank, self.max)
		if self.planned > 0 then text = text .. "\n" .. L.PROG_NODE_PLANNED:format(self.planned) end
		if self.why then text = text .. "\n" .. T:Wrap(self.why, "text3") end
		Widgets:ShowTooltip(self, self.name, text .. "\n" .. L.PROG_HELP)
	end)
	b:SetScript("OnLeave", function(self)
		hideNodeTip(self)
		Widgets:HideTooltip(self)
	end)
	return b
end

local function refreshTrees(c, m, tree, plan, nextNode)
	for _, b in ipairs(page.nodes) do b:Hide() end
	for _, t in ipairs(page.titles) do
		t.label:Hide()
		t.points:Hide()
	end
	page.empty:SetShown(not tree)
	if not tree then return end
	local ranks = m and m.ranks or {}
	local planned = Talents:Planned(plan)
	-- curseur « Points dépensés » : le plan tel qu'il est au niveau choisi (rang d'alors » rang du plan entier)
	local at = page.upto and Talents:Planned(Talents:PlanAt(plan, page.upto)) or planned
	local names = treeNames(c.class, treeCount(tree))
	local spent = {}
	local shownTotal, total = 0, 0
	for i, n in ipairs(tree.nodes) do
		local b = page.nodes[i]
		if not b then
			b = makeNode(page.view)
			page.nodes[i] = b
		end
		local rank = ranks[n.node] or 0
		local want = planned[n.node] or 0
		b.class, b.node, b.max, b.name, b.rank, b.planned = c.class, n.node, n.max, n.name, rank, want
		b.spell = n.spell
		b.treeName, b.iconTex = names[n.tree or 1], n.icon
		-- les arbres montrent le plan suivi (partant de zéro ; vides sans plan), jamais les talents déjà appris du
		-- perso : ceux-ci restent dans l'infobulle de chaque talent et dans le journal
		local shown = at[n.node] or 0
		spent[n.tree] = (spent[n.tree] or 0) + shown
		shownTotal, total = shownTotal + shown, total + want
		-- talent qu'on ne peut pas encore ajouter (rangée fermée, prérequis pas au maximum) : très estompé
		local ok, why = Talents:CanAdd(tree.nodes, plan, n.node)
		b.why = nil
		if not ok and why.kind == "row" then
			b.why = L.PROG_NEED_ROW:format(why.need, names[why.tree] or "")
		elseif not ok and why.kind == "prereq" then
			b.why = L.PROG_NEED_PREREQ:format((nodeByID(tree, why.node) or {}).name or "?")
		elseif not ok and why.kind == "full" and rank < n.max then
			b.why = L.PROG_PLAN_FULL:format(Talents.MAX_POINTS)
		end
		local color = (n.node == nextNode and not page.upto and "white") or (shown > 0 and (c.class or "text")) or "line2"
		local later = shown < want -- points du plan pris après le niveau choisi
		if later and shown == 0 then color = c.class or "text" end
		b.icon:SetItem(n.icon, color)
		b.icon:SetAlpha(shown > 0 and 1 or (later and 0.45 or (b.why and 0.3 or 0.7)))
		if later then
			b.tag:SetText(shown .. " » " .. want)
			b.tag:SetTextColor(T:RGB("text3"))
		elseif shown > 0 then
			b.tag:SetText(shown .. "/" .. n.max)
			b.tag:SetTextColor(T:RGB(shown >= n.max and "gold" or "white"))
		else
			b.tag:SetText("0/" .. n.max) -- rien encore : rang maximum en gris clair
			b.tag:SetTextColor(T:RGB("text2"))
		end
		b.tagBg:SetShown(b.tag:GetText() ~= "")
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", (n.tree - 1) * (TREE_W + TREE_GAP) + n.col * STEP, -(GRID_Y + n.row * STEP))
		b:Show()
	end
	page.preview = { shown = shownTotal, total = total }
	-- traits des prérequis (du talent requis vers celui qu'il ouvre), sous les icônes
	for _, ln in ipairs(page.links) do ln:Hide() end
	if page.view.CreateLine then
		local pos = {}
		for _, n in ipairs(tree.nodes) do
			pos[n.node] = {
				x = (n.tree - 1) * (TREE_W + TREE_GAP) + n.col * STEP + IC / 2,
				y = GRID_Y + n.row * STEP + IC / 2,
				planned = (at[n.node] or 0) > 0,
			}
		end
		local k = 0
		for _, n in ipairs(tree.nodes) do
			for _, target in ipairs(n.edges or {}) do
				local a, b = pos[n.node], pos[target]
				if a and b then
					k = k + 1
					local ln = page.links[k]
					if not ln then
						ln = page.view:CreateLine(nil, "BACKGROUND")
						ln:SetThickness(2)
						page.links[k] = ln
					end
					-- du bord de l'icône requise au bord de l'icône ouverte
					local dx, dy = b.x - a.x, b.y - a.y
					local len = math.max(1, math.sqrt(dx * dx + dy * dy))
					local ox, oy = dx / len * (IC / 2 + 1), dy / len * (IC / 2 + 1)
					ln:SetStartPoint("TOPLEFT", page, a.x + ox, -(a.y + oy))
					ln:SetEndPoint("TOPLEFT", page, b.x - ox, -(b.y - oy))
					ln:SetColorTexture(T:RGB(b.planned and (c.class or "text") or "label"))
					ln:Show()
				end
			end
		end
	end
	for i, name in ipairs(names) do
		local t = page.titles[i]
		if not t then
			t = { label = Widgets:Section(page.view, ""), points = Widgets:Text(page.view, "text", "text") }
			t.points:SetJustifyH("RIGHT")
			t.label:SetWidth(TREE_W)
			t.label:LineTo(t.points)
			page.titles[i] = t
		end
		local x = (i - 1) * (TREE_W + TREE_GAP)
		t.label:SetText(name)
		t.label:ClearAllPoints()
		t.label:SetPoint("TOPLEFT", x, -TITLE_Y)
		t.points:SetText(spent[i] or 0)
		t.points:SetTextColor(T:RGB((spent[i] or 0) > 0 and "text" or "text3"))
		t.points:ClearAllPoints()
		t.points:SetPoint("BOTTOMRIGHT", page, "TOPLEFT", x + TREE_W, -(TITLE_Y + 11))
		t.label:Show()
		t.points:Show()
	end
end

---------------------------------------------------------------------------
-- Plans de la classe : une liste ; le plan suivi en blanc avec un point ; survol : renommer, supprimer
---------------------------------------------------------------------------
local function popups()
	local dialogs = _G.StaticPopupDialogs
	if not dialogs then return false end
	if dialogs[POPUP_RENAME] then return true end
	local function box(self) return (self.GetEditBox and self:GetEditBox()) or self.editBox or self.EditBox end
	dialogs[POPUP_RENAME] = {
		text = L.PROG_RENAME_PROMPT,
		button1 = _G.OKAY or "OK",
		button2 = _G.CANCEL or "Annuler",
		hasEditBox = true,
		maxLetters = 32,
		OnShow = function(self, data)
			local b = box(self)
			if b then
				b:SetText(data.plan.name or "")
				b:HighlightText()
			end
		end,
		OnAccept = function(self, data)
			local b = box(self)
			local text = b and _G.strtrim(b:GetText() or "") or ""
			if text ~= "" then data.plan.name = text end
			UI:Refresh()
		end,
		EditBoxOnEnterPressed = function(self)
			local parent = self:GetParent()
			local text = _G.strtrim(self:GetText() or "")
			if text ~= "" and parent.data then parent.data.plan.name = text end
			parent:Hide()
			UI:Refresh()
		end,
		EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}
	dialogs[POPUP_CLEAR] = {
		text = L.PROG_CLEAR_CONFIRM,
		button1 = _G.YES or "Oui",
		button2 = _G.NO or "Non",
		OnAccept = function(_, data)
			data.plan.steps = {}
			UI:Refresh()
		end,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}
	dialogs[POPUP_DELETE] = {
		text = L.PROG_DELETE_CONFIRM,
		button1 = _G.YES or "Oui",
		button2 = _G.NO or "Non",
		OnAccept = function(_, data)
			local plans = data.plans
			for i, p in ipairs(plans.list) do
				if p == data.plan then
					table.remove(plans.list, i)
					if (plans.active or 1) > i then plans.active = plans.active - 1 end
					break
				end
			end
			plans.active = math.max(1, math.min(plans.active or 1, #plans.list))
			UI:Refresh()
		end,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}
	return true
end

local function planRow(i)
	local r = page.planRows[i]
	if r then return r end
	r = CreateFrame("Button", nil, page.view)
	r:SetHeight(PLAN_ROW)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -6, 0)
	r.hover:SetPoint("BOTTOMRIGHT", 6, 0)
	r.hover:SetColorTexture(T:Hollow())
	r.hover:SetAlpha(0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 0, 0)
	r.dot = r:CreateTexture(nil, "ARTWORK")
	r.dot:SetTexture(T.tex.dot)
	r.dot:SetSize(4, 4)
	r.dot:SetVertexColor(T:RGB("accent"))
	r.dot:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
	r.sub = Widgets:Text(r, "small", "text2")
	r.sub:SetPoint("LEFT", 165, 0)
	r.sub:SetPoint("RIGHT", -150, 0) -- place gardée à droite pour « renommer · supprimer » (au survol)
	r.sub:SetJustifyH("LEFT")
	r.sub:SetWordWrap(false)
	r.delete = textButton(r, function(self)
		local row = self:GetParent()
		if popups() then
			_G.StaticPopup_Show(POPUP_DELETE, row.plan.name, nil, { plan = row.plan, plans = row.plans })
		end
	end)
	r.delete:SetLabel(L.PROG_DELETE, false, "text2")
	r.delete:SetPoint("RIGHT", 0, 0)
	r.rename = textButton(r, function(self)
		local row = self:GetParent()
		if popups() then _G.StaticPopup_Show(POPUP_RENAME, nil, nil, { plan = row.plan }) end
	end)
	r.rename:SetLabel(L.PROG_RENAME, false, "text2")
	r.rename:SetPoint("RIGHT", r.delete, "LEFT", -14, 0)
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	r:SetScript("OnClick", function(self)
		self.plans.active = self.index
		page.upto = nil
		UI:Refresh()
		P.RequestScan()
	end)
	-- renommer / supprimer seulement au survol de la ligne (boutons compris)
	r:SetScript("OnUpdate", function(self)
		local over = self:IsMouseOver()
		if over ~= self.over then
			self.over = over
			self.hover:SetAlpha(over and 0.6 or 0)
			self.rename:SetShown(over)
			self.delete:SetShown(over)
		end
	end)
	r.rename:Hide()
	r.delete:Hide()
	page.planRows[i] = r
	return r
end

local function followers(class)
	local names = {}
	for _, item in ipairs(sortedChars()) do
		if item.c.class == class then names[#names + 1] = Data:DisplayName(item.c) end
	end
	return table.concat(names, ", ")
end

local function refreshPlans(c)
	local plans = Talents:Plans(module.db, c.class)
	page.plansLabel:SetText(L.PROG_PLANS_OF:format(Data:ClassName(c)))
	page.newPlan.plans = plans
	local count = #plans.list
	page.planOffset = math.max(0, math.min(page.planOffset or 0, count - PLAN_ROWS))
	for _, r in ipairs(page.planRows) do r:Hide() end
	for i = 1, math.min(PLAN_ROWS, count) do
		local index = page.planOffset + i
		local plan = plans.list[index]
		local r = planRow(i)
		r.plan, r.plans, r.index = plan, plans, index
		local on = index == (plans.active or 1)
		r.name:SetText(plan.name)
		r.name:SetTextColor(T:RGB(on and "white" or "text"))
		r.dot:SetShown(on)
		local n = #plan.steps
		local sub = n > 0 and L.PROG_PLAN_SUB:format(n, Talents.FIRST_LEVEL, Talents.FIRST_LEVEL + n - 1)
			or L.PROG_PLAN_EMPTY
		if on then sub = sub .. " · " .. L.PROG_FOLLOWED:format(followers(c.class)) end
		r.sub:SetText(sub)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -(PLANS_Y + 14 + (i - 1) * PLAN_ROW))
		r:SetWidth(TREES_W)
		r:Show()
	end
	page.noPlan:SetShown(count == 0)
end

---------------------------------------------------------------------------
-- Prochain talent et journal
---------------------------------------------------------------------------
local function whenText(step)
	local day = date(L.DATE_SHORT, step.at)
	if step.played then return L.PROG_WHEN:format(day, Hydre:FormatDuration(step.played)) end
	return day
end

-- Journal dessiné dans un « hôte » : l'onglet Talents (page) ou le panneau collé à la fenêtre des talents du jeu
-- (TalentsPanel.lua). host = { jrows, rowParent, sep, before, ahead, x, right, y0, room }.
local function journalRow(host, i)
	local r = host.jrows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, host.rowParent)
	r:SetHeight(JROW_H)
	r.icon = Widgets:ClassIcon(r, 18)
	r.icon:SetPoint("TOPLEFT", 0, -4)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 26, -2)
	r.rank = Widgets:Text(r, "small", "text2")
	r.rank:SetPoint("LEFT", r.name, "RIGHT", 5, 0)
	r.sub = Widgets:Text(r, "small", "text2")
	r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	host.jrows[i] = r
	return r
end

local function drawJournal(host, c, m, tree, upcoming)
	for _, r in ipairs(host.jrows) do r:Hide() end
	host.sep:Hide()
	local room = host.room
	local n = 0
	local y = host.y0
	local function place(r)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", host.x, -y)
		r:SetPoint("TOPRIGHT", -host.right, -y)
		r:Show()
		y = y + JROW_H
	end
	-- à venir (du plus lointain au prochain), puis ce qui a été pris (le plus récent en haut)
	for k = math.min(#upcoming, UPCOMING), 1, -1 do
		local u = upcoming[k]
		local info = nodeByID(tree, u.node) or {}
		n = n + 1
		local r = journalRow(host, n)
		r.icon:SetItem(info.icon, k == 1 and "white" or "line2")
		r.icon:Show()
		r.name:SetText(info.name or "?")
		r.name:SetTextColor(T:RGB(k == 1 and "white" or "text3"))
		r.rank:SetText(u.rank .. "/" .. (info.max or 1))
		r.rank:SetTextColor(T:RGB("text2"))
		r.sub:SetText(L.PROG_LEVEL:format(u.level) .. " · " .. (k == 1 and L.PROG_NEXT_TAG or L.PROG_PLANNED))
		r.sub:SetTextColor(T:RGB("text3"))
		place(r)
	end
	if n > 0 then
		host.sep:ClearAllPoints()
		host.sep:SetPoint("TOPLEFT", host.x, -(y - 2))
		host.sep:SetPoint("TOPRIGHT", -host.right, -(y - 2))
		host.sep:Show()
		y = y + 2
	end
	local journal = m and m.journal or {}
	local upto, marked = host.upto, false
	if host.mark then host.mark:Hide() end
	for k = #journal, 1, -1 do
		if n >= room then break end
		local step = journal[k]
		local after = upto and (step.level or 0) > upto
		if upto and not after and not marked and host.mark then
			marked = true
			host.mark:SetText(T:SmallCaps(L.PROG_AT_LEVEL:format(upto)))
			host.mark:ClearAllPoints()
			host.mark:SetPoint("TOPLEFT", host.x, -(y + 2))
			host.mark:Show()
			y = y + 16
		end
		n = n + 1
		local r = journalRow(host, n)
		if step.reset then
			r.icon:Hide()
			r.name:SetText(L.PROG_RESET)
			r.name:SetTextColor(T:RGB("text3"))
			r.rank:SetText("")
		else
			local info = nodeByID(tree, step.node) or {}
			r.icon:SetItem(info.icon, c.class)
			r.icon:Show()
			r.name:SetText(step.name or info.name or "?")
			r.name:SetTextColor(T:RGB(after and "text3" or "text"))
			r.rank:SetText(step.rank .. "/" .. (step.max or 1))
			r.rank:SetTextColor(T:RGB(after and "text3" or (step.rank >= (step.max or 1) and "gold" or "text2")))
			r.icon:SetAlpha(after and 0.45 or 1)
		end
		r.sub:SetText(L.PROG_LEVEL:format(step.level or 0) .. " · " .. whenText(step))
		r.sub:SetTextColor(T:RGB(after and "text3" or "text2"))
		place(r)
	end
	local before = m and m.before
	if before and (before.spent or 0) > 0 then
		host.before:SetText(L.PROG_BEFORE:format(before.spent, date(L.DATE_SHORT, before.at)))
		host.before:ClearAllPoints()
		host.before:SetPoint("TOPLEFT", host.x, -(y + 4))
		host.before:Show()
	else
		host.before:Hide()
	end
	local ahead = #upcoming -- déjà la liste complète (le panneau des talents n'a pas module ici : 0.7.31)
	host.ahead:SetText(ahead > 0 and T:SmallCaps(L.PROG_AHEAD:format(ahead)) or "")
	return y
end
UI.DrawJournal = function(_, host, c, m, tree, upcoming) return drawJournal(host, c, m, tree, upcoming) end

local function refreshJournal(c, m, tree, upcoming)
	page.jhost = page.jhost or { jrows = page.jrows, rowParent = page.view, sep = page.sep, before = page.before,
		ahead = page.ahead, x = RX, right = 0, y0 = JROW0 }
	page.jhost.room = math.max(3, math.floor(((page:GetHeight() or 500) - JROW0 - 100) / JROW_H))
	page.jhost.upto, page.jhost.mark = page.upto, page.jmark
	drawJournal(page.jhost, c, m, tree, upcoming)
end

-- Prochain talent du plan : icône, « Nom r/max », « niv. N · Arbre » (nil sans plan ou plan fini).
function UI:NextInfo(c, tree, u)
	if not u then return nil end
	local info = nodeByID(tree, u.node) or {}
	local names = treeNames(c.class, treeCount(tree))
	return info.icon, ("%s %d/%d"):format(info.name or "?", u.rank, info.max or 1),
		L.PROG_NEXT_SUB:format(u.level, names[info.tree or 1] or "")
end

local function refreshNext(c, m, tree, plan, upcoming)
	local u = upcoming[1]
	page.place:Hide()
	if not plan or not u then
		page.nextIcon:SetItem(nil, "line2")
		page.nextName:SetText(plan and L.PROG_PLAN_DONE or L.PROG_NO_PLAN)
		page.nextName:SetTextColor(T:RGB("text2"))
		page.nextSub:SetText(plan and L.PROG_PLAN_SUB_DONE:format(plan.name) or L.PROG_NO_PLAN_SUB)
		return
	end
	local info = nodeByID(tree, u.node) or {}
	local names = treeNames(c.class, treeCount(tree))
	page.nextIcon:SetItem(info.icon, "white")
	page.nextName:SetText(("%s %d/%d"):format(info.name or "?", u.rank, info.max or 1))
	page.nextName:SetTextColor(T:RGB("text"))
	page.nextSub:SetText(L.PROG_NEXT_SUB:format(u.level, names[info.tree or 1] or ""))
	if page.key == Data:Key() and m and (m.free or 0) > 0 then page.place:Show() end
end

---------------------------------------------------------------------------
-- Écran
---------------------------------------------------------------------------
function UI:Build(frame, mod)
	page, module = frame, mod
	frame.chips, frame.nodes, frame.titles, frame.planRows, frame.jrows, frame.links = {}, {}, {}, {}, {}, {}

	-- icône « Tout le compte » (les trois cous du logo), avant celles des persos, séparée par un petit trait
	local acc = CreateFrame("Button", nil, frame)
	acc:SetSize(CHIP, CHIP)
	acc:SetPoint("TOPLEFT", 0, -CHIPS_Y)
	local accBg = acc:CreateTexture(nil, "BACKGROUND")
	accBg:SetAllPoints()
	accBg:SetColorTexture(T:Hollow())
	Widgets:Border(acc, "accent")
	local necks = acc:CreateTexture(nil, "ARTWORK")
	T:SetLogo(necks, "necks")
	necks:SetPoint("CENTER")
	necks:SetSize(CHIP - 6, CHIP - 6)
	necks:SetVertexColor(T:RGB("accent"))
	acc.line = Widgets:Line(acc, "text", "ARTWORK")
	acc.line:SetPoint("TOPLEFT", acc, "BOTTOMLEFT", 2, -5)
	acc.line:SetPoint("TOPRIGHT", acc, "BOTTOMRIGHT", -2, -5)
	acc:SetScript("OnClick", function()
		page.key = ACCOUNT
		page.tab = "xp" -- seul l'onglet XP a un sens pour tout le compte
		UI:Refresh()
	end)
	Widgets:SetTooltip(acc, L.PROG_ACCOUNT, L.PROG_ACCOUNT_TIP)
	frame.account = acc
	local sep = frame:CreateTexture(nil, "ARTWORK")
	sep:SetColorTexture(T:RGB("line2"))
	sep:SetSize(1, CHIP - 6)
	sep:SetPoint("LEFT", acc, "RIGHT", 7, 0)
	frame.accountSep = sep

	frame.who = Widgets:Text(frame, "name", "text")
	frame.whoSub = Widgets:Text(frame, "small", "text2")
	frame.whoSub:SetPoint("LEFT", frame.who, "RIGHT", 6, 0)

	-- parties de Progression : Talents (3.1), Maître (3.2), XP (3.3), Barre d'XP (0.7.29)
	local prev
	frame.tabs = {}
	for _, tab in ipairs({ { "xp", L.PROG_TAB_XP }, { "bar", L.PROG_TAB_BAR }, { "trainer", L.PROG_TAB_TRAINER },
		{ "talents", L.PROG_TAB_TALENTS } }) do
		local b = textButton(frame, function(self)
			-- Talents et Maître depuis « Tout le compte » : on revient au perso en jeu
			if page.key == ACCOUNT and self.tab ~= "xp" then page.key = Data:Key() end
			page.tab = self.tab
			page.upto = nil
			UI:Refresh()
		end)
		b.tab = tab[1]
		b:SetLabel(tab[2], false, "text2")
		if prev then
			b:SetPoint("RIGHT", prev, "LEFT", -18, 0)
		else
			b:SetPoint("TOPRIGHT", 0, -(CHIPS_Y + 1))
		end
		frame.tabs[#frame.tabs + 1] = b
		prev = b
	end

	-- vue « Talents » (la vue « Maître » est construite par TrainerUI.lua sur la même rubrique)
	local v = CreateFrame("Frame", nil, frame)
	v:SetAllPoints()
	frame.view = v

	frame.empty = Widgets:Text(v, "text", "text3", L.PROG_NOT_SEEN)
	frame.empty:SetPoint("TOPLEFT", 0, -GRID_Y)
	frame.empty:SetWidth(TREES_W)
	frame.empty:SetJustifyH("LEFT")

	-- curseur « Points dépensés » : le plan suivi au niveau choisi (de 10 à sa dernière étape)
	frame.spentLabel = Widgets:Section(v, L.PROG_SPENT)
	frame.spentLabel:SetPoint("TOPLEFT", 0, -SPENT_Y)
	frame.spentLabel:SetWidth(TREES_W)
	frame.spentAll = textButton(v, function()
		page.upto = nil
		UI:Refresh()
	end)
	frame.spentAll:SetLabel(L.PROG_SPENT_ALL, false, "text2")
	frame.spentAll:SetPoint("RIGHT", frame, "TOPLEFT", TREES_W, -(SPENT_Y + 4))
	frame.spentLabel:LineTo(frame.spentAll)
	frame.spentRange = function() return Talents.FIRST_LEVEL, Talents.FIRST_LEVEL + 1 end
	frame.spent = Widgets:Slider(v, {
		min = Talents.FIRST_LEVEL, max = Talents.FIRST_LEVEL + 1, step = 1, width = TREES_W - 75,
		format = function(lvl) return L.PROG_LEVEL:format(lvl) end,
		onChange = function(lvl)
			local _, top = page.spentRange()
			page.upto = (lvl < top) and lvl or nil
			UI:Refresh()
		end,
	})
	frame.spent:SetPoint("TOPLEFT", 0, -(SPENT_Y + 16))
	Widgets:SetTooltip(frame.spent, L.PROG_SPENT, L.PROG_SPENT_TIP)
	frame.jmark = Widgets:Label(v, "")
	frame.jmark:SetTextColor(T:RGB("white"))
	frame.jmark:Hide()

	-- plans de la classe
	frame.plansLabel = Widgets:Section(v, "")
	frame.plansLabel:SetPoint("TOPLEFT", 0, -PLANS_Y)
	frame.plansLabel:SetWidth(TREES_W)
	frame.newPlan = textButton(v, function(self)
		local plans = self.plans
		plans.list[#plans.list + 1] = { name = L.PROG_PLAN_DEFAULT:format(#plans.list + 1), steps = {} }
		plans.active = #plans.list
		page.planOffset = #plans.list
		UI:Refresh()
	end)
	frame.newPlan:SetLabel(L.PROG_NEW, false, "text2")
	frame.newPlan:SetPoint("RIGHT", frame, "TOPLEFT", TREES_W, -(PLANS_Y + 4))
	-- vider le plan suivi (après confirmation) ; les vrais talents du perso ne bougent pas
	frame.clear = Widgets:IconButton(v, T.tex.reload, 12, "text2")
	frame.clear:SetPoint("RIGHT", frame.newPlan, "LEFT", -12, 0)
	Widgets:SetTooltip(frame.clear, L.PROG_CLEAR, L.PROG_CLEAR_TIP)
	frame.plansLabel:LineTo(frame.clear)
	frame.clear:SetScript("OnClick", function()
		local key, c = selected()
		local plan = key and c and Talents:ActivePlan(module.db, c.class)
		if plan and #plan.steps > 0 and popups() then
			_G.StaticPopup_Show(POPUP_CLEAR, plan.name, nil, { plan = plan })
		end
	end)
	frame.noPlan = Widgets:Text(v, "small", "text3", L.PROG_NO_PLAN_SUB)
	frame.noPlan:SetPoint("TOPLEFT", 0, -(PLANS_Y + 20))
	local wheel = CreateFrame("Frame", nil, v)
	wheel:SetPoint("TOPLEFT", 0, -(PLANS_Y + 14))
	wheel:SetSize(TREES_W, PLAN_ROWS * PLAN_ROW)
	wheel:EnableMouseWheel(true)
	wheel:SetScript("OnMouseWheel", function(_, delta)
		page.planOffset = (page.planOffset or 0) - delta
		UI:Refresh()
	end)
	wheel:SetFrameLevel(v:GetFrameLevel())

	-- prochain talent
	local nextLabel = Widgets:Section(v, L.PROG_NEXT)
	nextLabel:SetPoint("TOPLEFT", RX, -NEXT_Y)
	nextLabel:SetPoint("TOPRIGHT", 0, -NEXT_Y)
	frame.nextIcon = Widgets:ClassIcon(v, 28)
	frame.nextIcon:SetPoint("TOPLEFT", RX, -(NEXT_Y + 14))
	frame.nextName = Widgets:Text(v, "text", "text")
	frame.nextName:SetPoint("TOPLEFT", RX + 37, -(NEXT_Y + 15))
	frame.nextSub = Widgets:Text(v, "small", "text2")
	frame.nextSub:SetPoint("TOPLEFT", frame.nextName, "BOTTOMLEFT", 0, -3)
	frame.place = Widgets:Button(v, L.PROG_PLACE, true, function() P.PlaceNext(true) end)
	-- sous le nom du prochain talent (à droite, il passait par-dessus un nom long)
	frame.place:SetPoint("TOPLEFT", frame.nextSub, "BOTTOMLEFT", 0, -6)

	-- journal
	local journal = Widgets:Section(v, L.PROG_JOURNAL)
	journal:SetPoint("TOPLEFT", RX, -JOURNAL_Y)
	journal:SetPoint("TOPRIGHT", 0, -JOURNAL_Y)
	frame.ahead = Widgets:Label(v, "")
	frame.ahead:SetPoint("TOPRIGHT", 0, -JOURNAL_Y)
	journal:LineTo(frame.ahead)
	frame.sep = Widgets:Line(v, "line2")
	frame.before = Widgets:Text(v, "small", "text3")

	-- réglages du module (un seul endroit : ici)
	local function option(y, text, key)
		local sw = Widgets:Switch(v, function(checked) module.db[key] = checked end)
		sw:SetPoint("BOTTOMRIGHT", 0, y)
		sw:SetChecked(module.db[key])
		local label = Widgets:Text(v, "small", "text2", text)
		label:SetPoint("BOTTOMLEFT", RX, y + 4)
		return sw
	end
	frame.remindSwitch = option(52, L.PROG_REMIND_OPT, "remind")
	frame.autoSwitch = option(24, L.PROG_AUTO, "auto")


	frame:SetScript("OnSizeChanged", function() UI:Refresh() end)
	P.TrainerUI:Build(frame, mod)
	P.XPUI:Build(frame, mod)
	P.XPBarUI:Build(frame)
end

-- Onglet « Barre » : réglages de la barre d'XP, les mêmes pour tout le compte (pas d'icônes de persos).
local function refreshBarTab()
	for _, b in ipairs(page.chips) do b:Hide() end
	page.account:Hide()
	page.accountSep:Hide()
	page.who:ClearAllPoints()
	page.who:SetPoint("LEFT", page, "TOPLEFT", 0, -(CHIPS_Y + CHIP / 2))
	page.who:SetText(L.PROG_BAR_TITLE)
	page.who:SetTextColor(T:RGB("text"))
	page.whoSub:SetText(L.PROG_BAR_SUB)
	for _, b in ipairs(page.tabs) do
		b:SetLabel(b.text:GetText(), b.tab == "bar", "text2")
	end
	page.view:Hide()
	page.trainerView:Hide()
	page.xpView:Hide()
	page.barView:Show()
	P.XPBarUI:RefreshView()
end

function UI:Refresh()
	if not (page and page:IsVisible()) then return end
	if P.wantTab then -- réglages ouverts depuis le mode édition
		page.tab = P.wantTab
		P.wantTab = nil
	end
	if page.tab == "bar" then
		refreshBarTab()
		return
	end
	page.barView:Hide()
	local key, c = selected()
	if key == ACCOUNT then
		refreshChips(nil, nil)
		page.tab = "xp"
		for _, b in ipairs(page.tabs) do
			b:SetLabel(b.text:GetText(), b.tab == "xp", "text2")
		end
		page.view:Hide()
		page.trainerView:Hide()
		page.xpView:Show()
		P.XPUI:RefreshAccount()
		return
	end
	if not c then return end
	local m = module.db.chars[key]
	local tree = module.db.trees[c.class]
	local plan = Talents:ActivePlan(module.db, c.class)
	local upcoming = Talents:Upcoming(plan, m and m.ranks)
	refreshChips(c, m)
	local tab = page.tab or "talents"
	for _, b in ipairs(page.tabs) do
		b:SetLabel(b.text:GetText(), b.tab == tab, "text2")
	end
	page.view:SetShown(tab == "talents")
	page.trainerView:SetShown(tab == "trainer")
	page.xpView:SetShown(tab == "xp")
	if tab == "xp" then
		local pct = (c.xpMax and c.xpMax > 0) and math.floor((c.xp or 0) / c.xpMax * 100) or 0
		page.whoSub:SetText(L.PROG_WHO_SUB:format(c.level or 0) .. " · " .. L.PROG_XP_PCT:format(pct))
		P.XPUI:Refresh(key, c)
		return
	end
	if tab == "trainer" then
		page.whoSub:SetText(L.PROG_WHO_SUB:format(c.level or 0) .. " · " .. Hydre:FormatMoney(c.money or 0))
		P.TrainerUI:Refresh(key, c)
		return
	end
	-- curseur : de 10 à la dernière étape du plan (caché sans plan d'au moins deux étapes)
	local lo, hi = Talents.FIRST_LEVEL, Talents.FIRST_LEVEL + #(plan and plan.steps or {}) - 1
	page.spentRange = function() return lo, hi end
	if page.upto and page.upto >= hi then page.upto = nil end
	local hasRange = hi > lo
	page.spent:SetShown(hasRange)
	page.spentLabel:SetShown(hasRange)
	page.spentAll:SetShown(hasRange and page.upto ~= nil)
	if page.spentAll:IsShown() then page.spentLabel:LineTo(page.spentAll) else page.spentLabel:SetNote("") end
	if hasRange then
		page.spent:SetRange(lo, hi)
		page.spent:SetValue(page.upto or hi)
	else
		page.upto = nil
	end
	refreshTrees(c, m, tree, plan, upcoming[1] and upcoming[1].node)
	refreshChips(c, m) -- après les arbres : « aperçu au niv. N » sous le nom
	refreshPlans(c)
	refreshNext(c, m, tree, plan, upcoming)
	refreshJournal(c, m, tree, upcoming)
	page.autoSwitch:SetChecked(module.db.auto)
	page.remindSwitch:SetChecked(module.db.remind)
end

function UI:OnDisable()
	local dialogs = _G.StaticPopupDialogs
	if dialogs then
		dialogs[POPUP_RENAME] = nil
		dialogs[POPUP_DELETE] = nil
		dialogs[POPUP_CLEAR] = nil
	end
end
