-- Hydre, module Progression : « Familier » du chasseur, onglet Maître (3.2d). Maquette validée :
-- docs/maquette-progression-dressage.png. Le familier (famille, niveau, loyauté), les plans de familier (rang visé par
-- technique), les points du plan, les techniques en pastilles (appris / à enseigner / à acheter / à apprivoiser) et
-- « À faire pour ce plan » (avec « Voir dans Forever Bestiary » si cet addon est installé).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local date = _G.date

local P = Hydre.Progression
local Beast = P.Beast
local Trainer = P.Trainer

local UI = {}
P.BeastUI = UI

-- mise en page (maquette / 2, depuis le haut à gauche de la rubrique)
local TOP = 80
local POINTS_X = 590
local LIST_Y, ROW0, ROW_H = 166, 190, 33
local NAME_W, PILL_W, PILL_H, PILL_GAP = 150, 96, 17, 5
local RX = 570

local view, module, root
local POPUP_CLEAR, POPUP_RENAME, POPUP_DELETE = "HYDRE_PROG_PETCLEAR", "HYDRE_PROG_PETRENAME", "HYDRE_PROG_PETDELETE"
local PLAN_ROW, PLAN_ROWS = 21, 3

local function popups()
	local dialogs = _G.StaticPopupDialogs
	if not (dialogs and _G.StaticPopup_Show) then return false end
	if dialogs[POPUP_CLEAR] then return true end
	local function box(self) return (self.GetEditBox and self:GetEditBox()) or self.editBox or self.EditBox end
	dialogs[POPUP_CLEAR] = {
		text = L.PROG_CLEAR_CONFIRM, button1 = _G.YES or "Oui", button2 = _G.NO or "Non",
		OnAccept = function(_, data)
			data.plan.ranks = {}
			P.RefreshAll()
		end,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}
	dialogs[POPUP_RENAME] = {
		text = L.PROG_RENAME_PROMPT, button1 = _G.OKAY or "OK", button2 = _G.CANCEL or "Annuler",
		hasEditBox = true, maxLetters = 32,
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
			P.RefreshAll()
		end,
		EditBoxOnEnterPressed = function(self)
			local parent = self:GetParent()
			local text = _G.strtrim(self:GetText() or "")
			if text ~= "" and parent.data then parent.data.plan.name = text end
			parent:Hide()
			P.RefreshAll()
		end,
		EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}
	dialogs[POPUP_DELETE] = {
		text = L.PROG_DELETE_CONFIRM, button1 = _G.YES or "Oui", button2 = _G.NO or "Non",
		OnAccept = function(_, data)
			local plans = data.plans
			for k, p in ipairs(plans.list) do
				if p == data.plan then
					table.remove(plans.list, k)
					if (plans.active or 1) > k then plans.active = plans.active - 1 end
					break
				end
			end
			plans.active = math.max(1, math.min(plans.active or 1, #plans.list))
			P.RefreshAll()
		end,
		timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
	}
	return true
end

-- couleur du liseré selon l'état d'un rang
local STATE = {
	pet = { border = nil, text = "text", pts = "gold" },       -- nil : couleur de classe
	teach = { border = "white", text = "text", pts = "text" },
	buy = { border = "gold", text = "text", pts = "gold" },
	tame = { border = "label", text = "text2", pts = "text2" },
	off = { border = "line2", text = "text3", pts = "text3" },
}

-- Capsule (bouts arrondis, milieu étiré), comme les pastilles des sorts du maître.
local function capsule(f, layer, sub, inset)
	local parts = {}
	local h = PILL_H - inset * 2
	for i, tc in ipairs({ { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }) do
		local t = f:CreateTexture(nil, layer, nil, sub)
		t:SetTexture(T.tex.pill)
		t:SetTexCoord(tc[1], tc[2], 0, 1)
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

local function pill(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(PILL_W, PILL_H)
	local edge = capsule(b, "BACKGROUND", 0, 0)
	local fill = capsule(b, "BACKGROUND", 1, 1)
	for _, t in ipairs(fill) do t:SetVertexColor(T:RGB("tile")) end
	function b:SetBorderColor(name)
		for _, t in ipairs(edge) do t:SetVertexColor(T:RGB(name)) end
	end
	b.rank = Widgets:Text(b, "small", "text")
	b.rank:SetPoint("LEFT", 9, 0)
	b.pts = Widgets:Text(b, "small", "text2")
	b.pts:SetPoint("RIGHT", -9, 0)
	b.dash = b:CreateTexture(nil, "OVERLAY") -- à apprivoiser : trait sous le rang
	b.dash:SetHeight(1)
	b.dash:SetPoint("TOPLEFT", b.rank, "BOTTOMLEFT", 0, -1)
	b.dash:SetPoint("TOPRIGHT", b.rank, "BOTTOMRIGHT", 0, -1)
	b.dash:SetColorTexture(T:RGB("text2"))
	b:SetScript("OnClick", function(self)
		local plans = Beast:Plans(module.db, self.key)
		if #plans.list == 0 then
			plans.list[1] = { name = L.PROG_PLAN_DEFAULT:format(1), ranks = {} }
			plans.active = 1
		end
		Beast:SetTarget(plans.list[plans.active or 1], self.name, self.r)
		P.RefreshAll()
	end)
	b:SetScript("OnEnter", function(self)
		local lines = { { L["PROG_BEAST_STATE_" .. self.state:upper()], "text2" } }
		if self.level and self.level > 0 then lines[#lines + 1] = { L.PROG_BEAST_LEVEL:format(self.level), "text2" } end
		lines[#lines + 1] = { L.PROG_BEAST_HELP, "text3" }
		if not Widgets:ShowGameTip(self, "lines", self.tip, { "TOPLEFT", self, "BOTTOMLEFT", 0, -4 }, lines) then
			local text = {}
			for i, l in ipairs(lines) do text[i] = l[1] end
			Widgets:ShowTooltip(self, ("%s %d"):format(self.name, self.r), table.concat(text, "\n"))
		end
	end)
	b:SetScript("OnLeave", function(self)
		Widgets:HideGameTip(self)
		Widgets:HideTooltip(self)
	end)
	return b
end

local function textButton(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b.text = Widgets:Text(b, "text", "text2")
	b.text:SetPoint("LEFT")
	b.line = Widgets:Line(b, "text", "ARTWORK")
	b.line:SetPoint("BOTTOMLEFT", 0, -1)
	b.line:SetPoint("BOTTOMRIGHT", 0, -1)
	b:SetScript("OnClick", onClick)
	function b:SetLabel(text, on)
		self.text:SetText(text)
		self.text:SetTextColor(T:RGB(on and "white" or "text2"))
		self.line:SetShown(on)
		self:SetSize(math.ceil(self.text:GetStringWidth()) + 2, 18)
	end
	return b
end

local function planRow(i)
	local r = view.planRows[i]
	if r then return r end
	r = CreateFrame("Button", nil, view)
	r:SetHeight(PLAN_ROW)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -6, 0)
	r.hover:SetPoint("BOTTOMRIGHT", 6, 0)
	r.hover:SetColorTexture(T:RGB("tile"))
	r.hover:SetAlpha(0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 0, 0)
	r.dot = r:CreateTexture(nil, "ARTWORK")
	r.dot:SetTexture(T.tex.dot)
	r.dot:SetSize(4, 4)
	r.dot:SetVertexColor(T:RGB("accent"))
	r.dot:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
	r.sub = Widgets:Text(r, "small", "text2")
	r.sub:SetPoint("LEFT", 150, 0)
	r.sub:SetPoint("RIGHT", -150, 0)
	r.sub:SetJustifyH("LEFT")
	r.sub:SetWordWrap(false)
	r.delete = textButton(r, function(self)
		local row = self:GetParent()
		if popups() then _G.StaticPopup_Show(POPUP_DELETE, row.plan.name, nil, { plan = row.plan, plans = row.plans }) end
	end)
	r.delete:SetLabel(L.PROG_DELETE, false)
	r.delete:SetPoint("RIGHT", 0, 0)
	r.rename = textButton(r, function(self)
		local row = self:GetParent()
		if popups() then _G.StaticPopup_Show(POPUP_RENAME, nil, nil, { plan = row.plan }) end
	end)
	r.rename:SetLabel(L.PROG_RENAME, false)
	r.rename:SetPoint("RIGHT", r.delete, "LEFT", -14, 0)
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	r:SetScript("OnClick", function(self)
		self.plans.active = self.index
		P.RefreshAll()
	end)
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
	view.planRows[i] = r
	return r
end

function UI:Build(parent, mod)
	module, root = mod, parent
	-- couvre la liste du maître (fond opaque) quand « Familier » est choisi
	view = CreateFrame("Frame", nil, parent)
	view:SetPoint("TOPLEFT", 0, -(TOP - 8))
	view:SetPoint("BOTTOMRIGHT")
	view:SetFrameLevel(parent:GetFrameLevel() + 30)
	view:EnableMouse(true)
	local bg = view:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	view:Hide()
	local y0 = 8 -- haut du contenu dans view

	-- le familier
	view.icon = Widgets:ClassIcon(view, 32)
	view.icon:SetPoint("TOPLEFT", 0, -y0)
	view.petName = Widgets:Text(view, "name", "text")
	view.petName:SetPoint("TOPLEFT", 42, -y0)
	view.petSub = Widgets:Text(view, "small", "text2")
	view.petSub:SetPoint("TOPLEFT", view.petName, "BOTTOMLEFT", 0, -3)
	view.petFood = Widgets:Text(view, "small", "text2") -- régime alimentaire
	view.petFood:SetPoint("TOPLEFT", view.petSub, "BOTTOMLEFT", 0, -2)

	-- plans du familier : liste en bas de la colonne des techniques (comme les plans de talents)
	view.plansLabel = Widgets:Label(view, L.PROG_BEAST_PLANS)
	view.plansLine = Widgets:Line(view, "line")
	view.newPlan = textButton(view, function()
		local plans = Beast:Plans(module.db, view.key)
		plans.list[#plans.list + 1] = { name = L.PROG_PLAN_DEFAULT:format(#plans.list + 1), ranks = {} }
		plans.active = #plans.list
		view.planOffset = #plans.list -- le nouveau plan visible (ramené dans les bornes à l'affichage)
		P.RefreshAll()
	end)
	view.newPlan:SetLabel(L.PROG_NEW, false)
	-- vider le plan suivi (après confirmation) ; le familier et ses techniques ne changent pas
	view.clear = Widgets:IconButton(view, T.tex.reload, 12, "text2")
	Widgets:SetTooltip(view.clear, L.PROG_CLEAR, L.PROG_BEAST_CLEAR_TIP)
	view.clear:SetScript("OnClick", function()
		local plans = Beast:Plans(module.db, view.key)
		local plan = plans.list[plans.active or 1]
		if plan and next(plan.ranks) and popups() then
			_G.StaticPopup_Show(POPUP_CLEAR, plan.name, nil, { plan = plan })
		end
	end)
	view.planRows = {}
	-- molette sur la liste des plans (plus de 3 plans : défilement, comme les plans de talents)
	view.planWheel = CreateFrame("Frame", nil, view)
	view.planWheel:EnableMouseWheel(true)
	view.planWheel:SetScript("OnMouseWheel", function(_, delta)
		view.planOffset = (view.planOffset or 0) - delta
		P.RefreshAll()
	end)
	view.noPlan = Widgets:Text(view, "small", "text3", L.PROG_NO_PLAN_SUB)

	-- points du plan
	local ptl = Widgets:Label(view, L.PROG_BEAST_POINTS)
	ptl:SetPoint("TOPLEFT", POINTS_X, -y0)
	view.points = Widgets:Text(view, "big", "text")
	view.points:SetPoint("TOPLEFT", POINTS_X, -(y0 + 14))
	view.pointsSub = Widgets:Text(view, "small", "text2")
	view.pointsSub:SetPoint("BOTTOMLEFT", view.points, "BOTTOMRIGHT", 6, 4)
	view.track = view:CreateTexture(nil, "BACKGROUND", nil, 1)
	view.track:SetColorTexture(T:RGB("line2"))
	view.track:SetPoint("TOPLEFT", POINTS_X, -(y0 + 46))
	view.track:SetPoint("TOPRIGHT", 0, -(y0 + 46))
	view.track:SetHeight(3)
	view.fill = view:CreateTexture(nil, "ARTWORK")
	view.fill:SetPoint("TOPLEFT", view.track, "TOPLEFT")
	view.fill:SetHeight(3)

	-- techniques
	local tl = Widgets:Label(view, L.PROG_BEAST_TECHS)
	tl:SetPoint("TOPLEFT", 0, -(LIST_Y - TOP + 8))
	local line = Widgets:Line(view, "line")
	line:SetPoint("TOPLEFT", 0, -(LIST_Y - TOP + 18))
	line:SetWidth(RX - 30)
	view.rows, view.pills = {}, {}
	view.offset = 0
	view:EnableMouseWheel(true)
	view:SetScript("OnMouseWheel", function(_, delta)
		view.offset = math.max(0, (view.offset or 0) - delta)
		P.RefreshAll()
	end)
	view.empty = Widgets:Text(view, "text", "text3", L.PROG_BEAST_NOT_SEEN)
	view.empty:SetPoint("TOPLEFT", 0, -(ROW0 - TOP + 8))
	view.empty:SetWidth(RX - 40)
	view.empty:SetJustifyH("LEFT")

	-- à faire
	local dl = Widgets:Label(view, L.PROG_BEAST_TODO)
	dl:SetPoint("TOPLEFT", RX, -(LIST_Y - TOP + 8))
	local dline = Widgets:Line(view, "line")
	dline:SetPoint("TOPLEFT", RX, -(LIST_Y - TOP + 18))
	dline:SetPoint("TOPRIGHT", 0, -(LIST_Y - TOP + 18))
	view.todo = {}
	for i = 1, 3 do
		local t = {}
		t.box = view:CreateTexture(nil, "ARTWORK")
		t.box:SetSize(8, 8)
		t.title = Widgets:Text(view, "text", "text")
		t.text = Widgets:Text(view, "small", "text2")
		t.text:SetWidth(300)
		t.text:SetJustifyH("LEFT")
		view.todo[i] = t
	end
	view.bestiary = Widgets:Button(view, L.PROG_BEAST_BESTIARY, false, function()
		local src = Beast:Source()
		if src then pcall(src.open) end
	end)
	view.todoNone = Widgets:Text(view, "small", "text3", L.PROG_BEAST_TODO_NONE)
end

local function petKey(key) return key end

function UI:Refresh(key, c)
	if not view then return end
	view.key = petKey(key)
	local db = module.db
	local e = db.beast[key]
	-- rangs connus du familier : son grimoire, et les lignes « déjà appris » de la fenêtre du dressage
	local known = {}
	for k in pairs(db.demonKnown[key] or {}) do known[k] = true end
	for k, sk in pairs(e and e.skills or {}) do
		if sk.category == "used" then known[k] = true end
	end
	local catalog = Trainer:Catalog(db, "HUNTER_PET")
	local techs = Beast:Techniques(e, catalog, known)
	local plans = Beast:Plans(db, key)
	local plan = plans.list[plans.active or 1]

	-- familier
	local pet = e and e.pet
	view.icon:SetClass(c.class)
	view.petName:SetText(pet and pet.family or L.PROG_BEAST_NO_PET)
	local sub = {}
	if pet and pet.level then sub[#sub + 1] = L.PROG_LEVEL:format(pet.level) end
	if pet and pet.loyalty then sub[#sub + 1] = (pet.loyalty:gsub("^%b() *", "")) end
	view.petSub:SetText(table.concat(sub, " · "))
	view.petFood:SetText(pet and pet.foods and L.PROG_BEAST_FOOD:format(table.concat(pet.foods, ", ")) or "")

	-- points
	-- points encore à dépenser pour le plan, face aux points libres du familier
	local points, actives, unknown = Beast:PlanCost(plan, techs, known, db)
	local free = e and e.tp and e.tp.total and (e.tp.total - (e.tp.spent or 0))
	-- en grand : les points qu'il reste au familier (ceux du jeu) ; dessous, ce que le plan demande encore
	view.points:SetText(free or "?")
	view.points:SetTextColor(T:RGB("text"))
	-- dessous : le solde une fois tous les rangs du plan appris (« - ? » si un coût n'est pas encore connu)
	local after = free and (free - points)
	local solde = after and (unknown and L.PROG_BEAST_AFTER_UNKNOWN:format(after) or tostring(after)) or "?"
	view.pointsSub:SetText(L.PROG_BEAST_POINTS_SUB:format(solde, actives, Beast.MAX_ACTIVE))
	view.pointsSub:SetTextColor(T:RGB((after and after < 0) and "gold" or "text2"))
	local W = (view:GetWidth() or 870) - POINTS_X
	local frac = free and free > 0 and math.min(1, points / free) or 0
	view.fill:SetColorTexture(T:RGB(c.class or "text"))
	view.fill:SetWidth(math.max(0.5, W * frac))

	-- techniques
	for _, r in ipairs(view.rows) do
		r.name:Hide()
		r.line:Hide()
	end
	for _, b in ipairs(view.pills) do b:Hide() end
	view.empty:SetShown(#techs == 0)
	local y, np = ROW0 - TOP + 8, 0
	local H = view:GetHeight() or 400
	local plansY = H - (PLAN_ROWS * PLAN_ROW + 34) -- haut de la liste des plans
	local bottom = plansY - 10
	view.offset = math.max(0, math.min(view.offset or 0, #techs - 1))
	local shownRows = 0
	for i = view.offset + 1, #techs do
		local t = techs[i]
		-- hauteur de la ligne (pastilles qui reviennent à la ligne) : on s'arrête avant le bas
		local perLine = math.max(1, math.floor((RX - 30 - NAME_W) / (PILL_W + PILL_GAP)))
		local count = 0
		for rnk = 1, t.max do if t.ranks[rnk] then count = count + 1 end end
		local h = math.ceil(math.max(1, count) / perLine) * (PILL_H + 4) + ROW_H - 8 - (PILL_H + 4)
		if y + h > bottom then break end
		shownRows = shownRows + 1
		local r = view.rows[shownRows]
		if not r then
			r = { name = Widgets:Text(view, "text", "text"), line = Widgets:Line(view, "line") }
			view.rows[shownRows] = r
		end
		r.name:SetText(t.name)
		r.name:ClearAllPoints()
		r.name:SetPoint("TOPLEFT", 0, -(y + 1))
		r.name:Show()
		local target = plan and plan.ranks[t.name] or 0
		local x = NAME_W
		for rnk = 1, t.max do
			local rk = t.ranks[rnk]
			if rk then
				np = np + 1
				local b = view.pills[np]
				if not b then
					b = pill(view)
					view.pills[np] = b
				end
				local state = Beast:State(t, rnk, target, known)
				local st = STATE[state]
				b.key, b.name, b.r, b.state, b.tip = key, t.name, rnk, state, rk.tip
				b.level = rk.level or (rk.buy and rk.buy.level)
				b.rank:SetText(L.PROG_BEAST_RANK:format(rnk))
				b.rank:SetTextColor(T:RGB(st.text))
				-- coût complet du rang (liste d'Hydre), sinon celui que montre le dressage
				local full = Beast:FullCost(db, t.name, rnk)
				local shown = full or (rk.hunter and rk.cost) or nil
				b.pts:SetText(shown and L.PROG_BEAST_PT:format(shown) or "?")
				b.pts:SetTextColor(T:RGB(st.pts))
				b:SetBorderColor(st.border or c.class or "text")
				b.dash:SetShown(state == "tame")
				if x + PILL_W > RX - 30 then
					x = NAME_W
					y = y + PILL_H + 4
				end
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", x, -y)
				b:Show()
				x = x + PILL_W + PILL_GAP
			end
		end
		y = y + ROW_H - 8
		r.line:ClearAllPoints()
		r.line:SetPoint("TOPLEFT", 0, -(y - 6))
		r.line:SetWidth(RX - 30)
		r.line:Show()
	end

	-- plans du familier (liste en bas)
	view.plansLabel:ClearAllPoints()
	view.plansLabel:SetPoint("TOPLEFT", 0, -plansY)
	view.newPlan:ClearAllPoints()
	view.newPlan:SetPoint("TOPRIGHT", view, "TOPLEFT", RX - 30, -(plansY - 4))
	view.clear:ClearAllPoints()
	view.clear:SetPoint("RIGHT", view.newPlan, "LEFT", -10, 0)
	view.clear:SetShown(plan ~= nil)
	view.plansLine:ClearAllPoints()
	view.plansLine:SetPoint("TOPLEFT", 0, -(plansY + 12))
	view.plansLine:SetWidth(RX - 30)
	for _, r in ipairs(view.planRows) do r:Hide() end
	view.planOffset = math.max(0, math.min(view.planOffset or 0, #plans.list - PLAN_ROWS))
	view.planWheel:ClearAllPoints()
	view.planWheel:SetPoint("TOPLEFT", 0, -(plansY + 14))
	view.planWheel:SetSize(RX - 30, PLAN_ROWS * PLAN_ROW)
	view.planWheel:SetFrameLevel(view:GetFrameLevel())
	for k = 1, math.min(PLAN_ROWS, #plans.list) do
		local index = view.planOffset + k
		local p = plans.list[index]
		local r = planRow(k)
		r.plan, r.plans, r.index = p, plans, index
		local on = index == (plans.active or 1)
		r.name:SetText(p.name)
		r.name:SetTextColor(T:RGB(on and "white" or "text"))
		r.dot:SetShown(on)
		local pts, act = Beast:PlanCost(p, techs, known, db)
		local n = 0
		for _ in pairs(p.ranks) do n = n + 1 end
		r.sub:SetText(L.PROG_BEAST_PLAN_SUB:format(n, pts, act))
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -(plansY + 14 + (k - 1) * PLAN_ROW))
		r:SetWidth(RX - 30)
		r:Show()
	end
	view.noPlan:SetShown(#plans.list == 0)
	view.noPlan:ClearAllPoints()
	view.noPlan:SetPoint("TOPLEFT", 0, -(plansY + 20))

	-- à faire pour ce plan
	local todo = Beast:Todo(plan, techs, known)
	local items = {}
	if #todo.tame > 0 then
		local parts = {}
		for i, it in ipairs(todo.tame) do parts[i] = ("%s %d"):format(it.name, it.rank) end
		items[#items + 1] = { "label", L.PROG_BEAST_DO_TAME, L.PROG_BEAST_DO_TAME_TEXT:format(table.concat(parts, ", ")), true }
	end
	if #todo.teach > 0 then
		local parts = {}
		for i, it in ipairs(todo.teach) do parts[i] = ("%s %d"):format(it.name, it.rank) end
		items[#items + 1] = { "white", L.PROG_BEAST_DO_TEACH,
			L.PROG_BEAST_DO_TEACH_TEXT:format(table.concat(parts, ", "), todo.teachCost) }
	end
	if #todo.buy > 0 then
		local parts = {}
		for i, it in ipairs(todo.buy) do
			parts[i] = ("%s %d · %s · %s"):format(it.name, it.rank, L.PROG_LEVEL:format(it.level or 0),
				Hydre:FormatMoney(it.cost or 0))
		end
		items[#items + 1] = { "gold", L.PROG_BEAST_DO_BUY, L.PROG_BEAST_DO_BUY_TEXT:format(table.concat(parts, ", ")) }
	end
	local ty = ROW0 - TOP + 8
	view.bestiary:Hide()
	for i, t in ipairs(view.todo) do
		local it = items[i]
		t.box:SetShown(it ~= nil)
		t.title:SetShown(it ~= nil)
		t.text:SetShown(it ~= nil)
		if it then
			t.box:SetColorTexture(T:RGB(it[1]))
			t.box:ClearAllPoints()
			t.box:SetPoint("TOPLEFT", RX, -(ty + 4))
			t.title:SetText(it[2])
			t.title:ClearAllPoints()
			t.title:SetPoint("TOPLEFT", RX + 16, -ty)
			t.text:SetText(it[3])
			t.text:SetWidth((view:GetWidth() or 870) - RX - 16)
			t.text:ClearAllPoints()
			t.text:SetPoint("TOPLEFT", RX + 16, -(ty + 16))
			ty = ty + 22 + t.text:GetStringHeight()
			if it[4] and Beast:Source() then -- apprivoiser : ouvrir Forever Bestiary s'il est là
				view.bestiary:ClearAllPoints()
				view.bestiary:SetPoint("TOPLEFT", RX + 16, -(ty + 2))
				view.bestiary:Show()
				ty = ty + 34
			end
			ty = ty + 14
		end
	end
	view.todoNone:SetShown(#items == 0)
	view.todoNone:ClearAllPoints()
	view.todoNone:SetPoint("TOPLEFT", RX, -(ROW0 - TOP + 8))
	view.todoNone:SetPoint("TOPRIGHT", 0, -(ROW0 - TOP + 8)) -- reste dans la fenêtre : revient à la ligne
	view.todoNone:SetJustifyH("LEFT")
	view.todoNone:SetWordWrap(true)
	if root and root.subNote then
		root.subNote:SetText(e and e.at and L.PROG_BEAST_NOTE:format(date(L.DATE_SHORT, e.at)) or "")
	end
end

function UI:Show(shown)
	if view then view:SetShown(shown) end
end

-- Module coupé : ses fenêtres de confirmation sont rendues au jeu (comme celles des talents).
function UI:OnDisable()
	local dialogs = _G.StaticPopupDialogs
	if dialogs then
		dialogs[POPUP_CLEAR] = nil
		dialogs[POPUP_RENAME] = nil
		dialogs[POPUP_DELETE] = nil
	end
end
