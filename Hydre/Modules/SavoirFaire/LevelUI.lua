-- Hydre, module Savoir-faire : panneau « monter le métier » (4.3a), collé à droite de la fenêtre du métier du jeu
-- (jamais dans la fenêtre du jeu). Maquette validée : docs/maquette-metiers-monter.png. Visible tant que le métier
-- n'est pas au maximum (300). Onglet Étapes (les onglets Fabrication et Composants viendront en 4.3b et 4.3c).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local P = Hydre.SavoirFaire
local Plan = P.Plan

local UI = {}
P.LevelUI = UI

local W, H = 380, 540
local LIST_Y, LIST_BOTTOM = 158, 40
local DIFF = { [0] = "diff0", [1] = "gold", [2] = "gain", [3] = "text3" }

local module, panel
local state = {} -- { key, c, prof, rank, max } : métier ouvert

function UI:SetModule(m) module = m end

---------------------------------------------------------------------------
-- Objets
---------------------------------------------------------------------------
local function itemName(id)
	local name = Hydre.db.itemNames and Hydre.db.itemNames[id]
	if name then return name end
	local C = _G.C_Item
	local ok, n = pcall(C and C.GetItemNameByID, id)
	if ok and type(n) == "string" and not (_G.issecretvalue and _G.issecretvalue(n)) then return n end
	return "?"
end

local function itemColor(id)
	local C = _G.C_Item
	local ok, q = pcall(C and C.GetItemQualityByID, id)
	q = ok and q or nil
	if _G.issecretvalue and _G.issecretvalue(q) then q = nil end
	return "q" .. tostring(q or 1)
end

-- Stock du compte : quantité de chaque composant des recettes du métier, tous persos et tous endroits confondus.
local function accountStock(prof)
	local stock = {}
	for _, e in pairs(module.db.catalog[prof] or {}) do
		for _, rg in ipairs(e.reag or {}) do
			if not stock[rg.id] then
				local n = 0
				for _, c in pairs(Hydre.db.chars) do n = n + (Hydre.Inventory:Count(c, rg.id)) end
				stock[rg.id] = n
			end
		end
	end
	return stock
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------
local function row(i)
	local r = panel.rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, panel.list)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -7, 4)
	r.hover:SetPoint("BOTTOMRIGHT", 7, 0)
	r.hover:SetColorTexture(T:RGB("tile"))
	r.range = Widgets:Text(r, "small", "text2")
	r.range:SetPoint("TOPLEFT", 0, -2)
	r.icon = Widgets:ClassIcon(r, 16)
	r.icon:SetPoint("TOPLEFT", 61, 0)
	r.dot = r:CreateTexture(nil, "ARTWORK")
	r.dot:SetTexture(T.tex.dot)
	r.dot:SetSize(6, 6)
	r.dot:SetPoint("TOPLEFT", 84, -5)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 94, -1)
	r.name:SetWidth(W - 28 - 94 - 64)
	r.n = Widgets:Text(r, "text", "text")
	r.n:SetPoint("TOPRIGHT", 0, -1)
	r.reag = Widgets:Text(r, "small", "text2")
	r.reag:SetPoint("TOPLEFT", 94, -19)
	r.reag:SetWidth(W - 28 - 94)
	r.right = Widgets:Text(r, "small", "text3")
	r.right:SetPoint("TOPRIGHT", 0, -34)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 94, -34)
	r.sub:SetWidth(W - 28 - 94)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.out then Widgets:ShowGameTip(self, "item", self.out, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	panel.rows[i] = r
	return r
end

-- Infobulle sur un texte : un cadre invisible posé dessus (un texte ne reçoit pas la souris).
local function hit(parent, fs, title, text)
	local f = CreateFrame("Frame", nil, parent)
	f:SetPoint("TOPLEFT", fs, "TOPLEFT", -2, 2)
	f:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 2, -2)
	Widgets:SetTooltip(f, title, text)
	f:EnableMouse(true)
	return f
end

local function build()
	panel = CreateFrame("Frame", "HydreLevelPanel", _G.UIParent)
	panel:SetSize(W, H)
	panel:SetFrameStrata("HIGH")
	panel:SetClampedToScreen(true)
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(panel, "edge")
	local logo = panel:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(T.tex.logo32)
	logo:SetSize(20, 20)
	logo:SetPoint("TOPLEFT", 14, -13)
	local title = Widgets:Label(panel, L.SF_LEVEL_TITLE)
	title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
	panel.who = Widgets:Text(panel, "text", "text")
	panel.who:SetPoint("TOPLEFT", 14, -46)
	panel.level = Widgets:Text(panel, "text", "text")
	panel.level:SetPoint("TOPRIGHT", -14, -46)
	panel.bar = Widgets:Bar(panel, W - 28, 3)
	panel.bar:SetPoint("TOPLEFT", 14, -66)
	panel.goal = Widgets:Text(panel, "small", "text2")
	panel.goal:SetPoint("TOPLEFT", 14, -80)
	panel.goal:SetWidth(W - 28 - 64)
	panel.total = Widgets:Text(panel, "small", "text2")
	panel.total:SetPoint("TOPRIGHT", -14, -80)
	hit(panel, panel.total, L.SF_LEVEL_TOTAL_TIP_TITLE, L.SF_LEVEL_TOTAL_TIP)
	panel.tab = Widgets:Text(panel, "text", "white", L.SF_LEVEL_STEPS)
	panel.tab:SetPoint("TOPLEFT", 14, -114)
	local tl = Widgets:Line(panel, "text", "ARTWORK")
	tl:SetPoint("TOPLEFT", panel.tab, "BOTTOMLEFT", 0, -4)
	tl:SetPoint("TOPRIGHT", panel.tab, "BOTTOMRIGHT", 0, -4)
	hit(panel, panel.tab, L.SF_LEVEL_STEPS, L.SF_LEVEL_STEPS_TIP)
	local line = Widgets:Line(panel, "line")
	line:SetPoint("TOPLEFT", 14, -136)
	line:SetPoint("TOPRIGHT", -14, -136)
	panel.list = CreateFrame("Frame", nil, panel)
	panel.list:SetPoint("TOPLEFT", 14, -LIST_Y)
	panel.list:SetPoint("BOTTOMRIGHT", -14, LIST_BOTTOM)
	panel.list:EnableMouseWheel(true)
	panel.list:SetScript("OnMouseWheel", function(_, delta)
		panel.offset = math.max(0, (panel.offset or 0) - delta)
		UI:Refresh()
	end)
	panel.rows = {}
	panel.after = Widgets:Text(panel, "small", "text3")
	panel.after:SetPoint("BOTTOMLEFT", 14, 16)
	panel.after:SetWidth(W - 28)
	panel.none = Widgets:Text(panel.list, "small", "text3")
	panel.none:SetPoint("TOPLEFT", 0, 0)
	panel.none:SetWidth(W - 28)
	panel.none:SetWordWrap(true)
	panel.offset = 0
end

---------------------------------------------------------------------------
-- Affichage
---------------------------------------------------------------------------
local function gameFrame()
	for _, name in ipairs({ "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }) do
		local f = _G[name]
		if f and f.IsShown and f:IsShown() then return f end
	end
end

-- data : relevé du métier ouvert (Recipes:Read) ; key, c : perso connecté.
function UI:Show(key, c, data)
	if not module then return end
	if not (data and data.rank and data.max and data.rank < 300) then return self:Hide() end
	if not panel then build() end
	if state.prof ~= data.prof then panel.offset = 0 end
	state.key, state.c, state.prof, state.rank, state.max = key, c, data.prof, data.rank, data.max
	panel:ClearAllPoints()
	local f = gameFrame()
	if f then
		panel:SetPoint("TOPLEFT", f, "TOPRIGHT", 8, 0)
	else
		panel:SetPoint("RIGHT", _G.UIParent, "RIGHT", -60, 0)
	end
	panel:Show()
	self:Refresh()
end

function UI:Hide()
	if panel then panel:Hide() end
	state.prof = nil
end

function UI:Refresh()
	if not (panel and panel:IsShown() and state.prof) then return end
	local db = module.db
	local c, rank, max = state.c, state.rank, state.max
	panel.who:SetText(Data:DisplayName(c))
	panel.who:SetTextColor(T:RGB(c.class or "text"))
	panel.level:SetText(("%d / %d"):format(rank, max))
	panel.bar:SetValue(max > 0 and rank / max or 0, c.class or "text")
	local target, kind = Plan:Target(rank, max)
	local tiers = {}
	for w in (L.SF_TIERS or ""):gmatch("[^,]+") do tiers[#tiers + 1] = w end
	local nextTier = tiers[P.Recipes:Tier(max) + 1] or ""
	for _, r in ipairs(panel.rows) do r:Hide() end
	panel.none:Hide()
	panel.after:SetText("")
	panel.total:SetText("")
	if kind == "buy" then
		panel.goal:SetText(L.SF_GOAL_BUY:format(nextTier))
		panel.goal:SetTextColor(T:RGB("accent"))
		return
	end
	panel.goal:SetTextColor(T:RGB("text2"))
	panel.goal:SetText(kind == "tier" and L.SF_GOAL_TIER:format(target, nextTier) or L.SF_GOAL_MAX:format(target))
	local plan = Plan:Build(db, state.key, state.prof, rank, target, { stock = accountStock(state.prof) })
	panel.total:SetText((plan.exact and "%d" or L.SF_ABOUT):format(plan.crafts))
	if #plan.steps == 0 then
		panel.none:SetText(L.SF_LEVEL_NONE)
		panel.none:Show()
		return
	end

	-- étapes (liste qui défile à la molette, une étape par cran)
	local avail = panel.list:GetHeight() or 300
	panel.offset = math.max(0, math.min(panel.offset or 0, #plan.steps - 1))
	local y, shown = 0, 0
	for i = panel.offset + 1, #plan.steps do
		local s = plan.steps[i]
		local r = row(shown + 1)
		local h
		r.out = s.e.out
		r.hover:SetShown(s.kind == "craft" and rank >= s.from and rank < s.to)
		r.icon:SetItem(s.e.icon, s.kind == "learn" and "line2" or itemColor(s.e.out))
		if s.kind == "learn" then
			r.range:SetText(s.at)
			r.dot:Hide()
			r.name:SetText(L.SF_LEARN:format(s.e.name or "?"))
			r.name:SetTextColor(T:RGB("text"))
			r.n:SetText(Hydre:FormatMoneyText(s.price))
			r.n:SetTextColor(T:RGB("text2"))
			r.reag:SetText(L.SF_LEARN_SUB:format(state.prof))
			r.reag:SetTextColor(T:RGB("text3"))
			r.right:SetText("")
			r.sub:SetText("")
			h = 40
		else
			local now = rank >= s.from and rank < s.to
			r.range:SetText(("%d » %d"):format(s.from, s.to))
			r.range:SetTextColor(T:RGB(now and "white" or "text2"))
			r.dot:SetVertexColor(T:RGB(DIFF[s.diff] or "text3"))
			r.dot:Show()
			r.name:SetText(s.e.name or "?")
			r.name:SetTextColor(T:RGB(itemColor(s.e.out)))
			r.n:SetText((s.exact and "×%d" or L.SF_ABOUT_TIMES):format(s.crafts))
			r.n:SetTextColor(T:RGB("text"))
			-- composants : « a / il faut » (blanc : sur le perso ou fabriqué avant ; or : sur le compte ; gris : il manque)
			local parts, missing, from = {}, 0, {}
			for _, rg in ipairs(s.reag) do
				local own = Hydre.Inventory:Count(c, rg.id)
				local color = "text3"
				if rg.fromStep then
					color = "text"
					from[#from + 1] = L.SF_FROM_STEP:format(itemName(rg.id), rg.fromStep)
				elseif rg.missing == 0 then
					color = own >= rg.need and "text" or "gold"
				end
				missing = missing + rg.missing
				local have = rg.fromStep and rg.need - rg.missing or rg.have
				parts[#parts + 1] = itemName(rg.id) .. " " .. T:Wrap(("%d / %d"):format(have, rg.need), color)
			end
			r.reag:SetText(table.concat(parts, "   "))
			r.reag:SetTextColor(T:RGB("text2"))
			r.right:SetText(missing == 0 and L.SF_ALL_ON_ACCOUNT or "")
			local subs = {}
			for _, k in ipairs(s.keep) do subs[#subs + 1] = T:Wrap(L.SF_KEEP:format(k.n, k.step), "gain") end
			for _, f in ipairs(from) do subs[#subs + 1] = f end
			r.sub:SetText(table.concat(subs, " · "))
			h = #subs > 0 and 54 or 40
		end
		if y + h > avail and shown > 0 then break end
		r:SetHeight(h)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r:Show()
		shown = shown + 1
		y = y + h + 8
	end
	if plan.stuck then
		panel.after:SetText(L.SF_STUCK:format(plan.stuck))
	elseif kind == "tier" then
		panel.after:SetText(L.SF_THEN_TIER:format(nextTier, target))
	end
end
