-- Hydre, module Savoir-faire : panneau « monter le métier » (4.3a), collé à droite de la fenêtre du métier du jeu
-- (jamais dans la fenêtre du jeu). Maquette validée : docs/maquette-metiers-monter.png. Visible tant que le métier
-- n'est pas au maximum (300). Onglets Étapes et Composants (4.3b ; Fabrication viendra en 4.3c).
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

-- Prix court, sans les zéros : « 9 pa », « 1 po 20 pa », « 35 pc ».
local function money(copper)
	copper = math.floor((copper or 0) + 0.5)
	local g, sv, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = L.MONEY_SHORT_G:format(Hydre:FormatNumber(g)) end
	if sv > 0 then parts[#parts + 1] = L.MONEY_SHORT_S:format(sv) end
	if c > 0 or #parts == 0 then parts[#parts + 1] = L.MONEY_SHORT_C:format(c) end
	return table.concat(parts, " ")
end

-- Nom d'une recette : celui du catalogue (français), sinon celui de l'objet qu'elle fabrique.
local function recipeName(e)
	return e.name or (e.out and itemName(e.out)) or "?"
end

local function itemIcon(id)
	local C = _G.C_Item
	local ok, icon = pcall(C and C.GetItemIconByID, id)
	if ok and not (_G.issecretvalue and _G.issecretvalue(icon)) then return icon end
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
	panel.tabs = {}
	local x = 14
	for _, t in ipairs({ { "steps", L.SF_LEVEL_STEPS, L.SF_LEVEL_STEPS_TIP }, { "comp", L.SF_LEVEL_COMP, L.SF_LEVEL_COMP_TIP } }) do
		local b = CreateFrame("Button", nil, panel)
		b.text = Widgets:Text(b, "text", "text2", t[2])
		b.text:SetPoint("LEFT")
		b.line = Widgets:Line(b, "text", "ARTWORK")
		b.line:SetPoint("BOTTOMLEFT", 0, -3)
		b.line:SetPoint("BOTTOMRIGHT", 0, -3)
		b:SetSize(math.ceil(b.text:GetStringWidth()) + 2, 18)
		b:SetPoint("TOPLEFT", x, -110)
		b.key = t[1]
		b:SetScript("OnClick", function(self)
			panel.tabKey = self.key
			UI:Refresh()
		end)
		Widgets:SetTooltip(b, t[2], t[3])
		panel.tabs[#panel.tabs + 1] = b
		x = x + b:GetWidth() + 24
	end
	panel.tabKey = "steps"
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
	-- onglet Composants : liste qui défile à la molette
	panel.comp = CreateFrame("Frame", nil, panel)
	panel.comp:SetPoint("TOPLEFT", 14, -LIST_Y)
	panel.comp:SetPoint("BOTTOMRIGHT", -14, 16)
	panel.comp:EnableMouseWheel(true)
	panel.comp:SetScript("OnMouseWheel", function(_, delta)
		panel.compOffset = math.max(0, (panel.compOffset or 0) - delta * 2)
		UI:Refresh()
	end)
	panel.compRows = {}
	panel.compOffset = 0
	panel.cart = Widgets:IconButton(panel.comp, T.tex.cart, 16, "accent")
	panel.cart:SetScript("OnClick", function()
		if panel.buyList then P.ShopUI:MakeList(state.key, state.prof, panel.buyList) end
	end)
	Widgets:SetTooltip(panel.cart, L.SF_SHOP_CART, L.SF_SHOP_CART_TIP)
end

-- Ligne de l'onglet Composants : titre de partie (étiquette, trait, prix) ou objet (icône, nom, quantité, détail).
local function compRow(i)
	local r = panel.compRows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, panel.comp)
	r.label = Widgets:Label(r, "")
	r.label:SetPoint("TOPLEFT", 0, -8)
	r.line = Widgets:Line(r, "line")
	r.line:SetPoint("TOPLEFT", 0, -22)
	r.line:SetPoint("TOPRIGHT", 0, -22)
	r.icon = Widgets:ClassIcon(r, 14)
	r.icon:SetPoint("TOPLEFT", 0, -2)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 22, -2)
	r.name:SetWidth(W - 28 - 22 - 110)
	r.right = Widgets:Text(r, "text", "text")
	r.right:SetPoint("TOPRIGHT", 0, -2)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 22, -19)
	r.sub:SetWidth(W - 28 - 22)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.id then Widgets:ShowGameTip(self, "item", self.id, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	panel.compRows[i] = r
	return r
end

-- Autre perso du compte qui sait fabriquer un objet (dans un autre métier, ou un autre perso) : le plus haut niveau.
local function makerOf(id)
	local db, best = module.db, nil
	for key, profs in pairs(db.known) do
		local c = Hydre.db.chars[key]
		for prof, k in pairs(profs) do
			if c and not (key == state.key and prof == state.prof) then
				for rid in pairs(k.recipes or {}) do
					local e = db.catalog[prof] and db.catalog[prof][rid]
					if e and e.out == id and e.reag and (not best or (k.rank or 0) > (best.rank or 0)) then
						best = { key = key, c = c, prof = prof, rank = k.rank or 0, e = e }
					end
				end
			end
		end
	end
	return best
end

local function vendorPrice(id)
	local v = module.db.vendor and module.db.vendor[id]
	return v and v.price or nil
end

-- Onglet Composants : à acheter (marchands, maître), par un autre perso, à trouver, déjà sur le compte.
local function showComponents(plan, stock)
	local comp = Plan:Components(plan, { price = vendorPrice, maker = makerOf, stock = stock })
	local c = state.c
	panel.buyList = comp.buy
	local entries = {}
	local function add(e) entries[#entries + 1] = e end
	if #comp.buy + #comp.learn > 0 then
		add({ label = L.SF_COMP_BUY, money = comp.cost, cart = #comp.buy > 0 })
		for _, b in ipairs(comp.buy) do
			add({ id = b.id, color = "gain", right = "×" .. b.n })
		end
		for _, l in ipairs(comp.learn) do
			add({ icon = l.e.icon, name = L.SF_COMP_RECIPE:format(recipeName(l.e)), color = "gain",
				right = l.price and money(l.price) or "", rightColor = "text2",
				sub = l.find and L.SF_LEARN_FIND_SUB or L.SF_LEARN_SUB:format(state.prof) })
		end
	end
	if #comp.other > 0 then
		add({ label = L.SF_COMP_OTHER })
		for _, o in ipairs(comp.other) do
			local m = o.maker
			add({ id = o.id, right = "×" .. o.n,
				sub = L.SF_COMP_MAKER:format(T:Wrap(Data:DisplayName(m.c), m.c.class or "text"), m.prof, m.rank) })
		end
	end
	if #comp.find > 0 then
		add({ label = L.SF_COMP_FIND })
		for _, f in ipairs(comp.find) do
			local have = stock[f.id] or 0
			add({ id = f.id, color = "text3", right = "×" .. f.n, rightColor = "text3",
				sub = have > 0 and L.SF_COMP_HAVE:format(have) or nil })
		end
	end
	if #comp.account > 0 then
		add({ label = L.SF_COMP_ACCOUNT })
		for _, a in ipairs(comp.account) do
			local own = Hydre.Inventory:Count(c, a.id)
			local right, rc = "×" .. a.n, "text"
			if own < a.n then
				-- chez qui : le perso qui en a le plus, hors celui-ci
				local best, bestN = nil, 0
				for key, cc in pairs(Hydre.db.chars) do
					local n = key ~= state.key and Hydre.Inventory:Count(cc, a.id) or 0
					if n > bestN then best, bestN = cc, n end
				end
				if best then right, rc = L.SF_COMP_AT:format(a.n, Data:DisplayName(best)), "gold" end
			end
			add({ id = a.id, right = right, rightColor = rc })
		end
	end
	if #entries == 0 then add({ label = L.SF_COMP_NONE }) end

	for _, r in ipairs(panel.compRows) do r:Hide() end
	panel.cart:Hide()
	local avail = panel.comp:GetHeight() or 300
	panel.compOffset = math.max(0, math.min(panel.compOffset or 0, #entries - 1))
	local y, shown = 0, 0
	for i = panel.compOffset + 1, #entries do
		local e = entries[i]
		local r = compRow(shown + 1)
		local h
		r.id = e.id
		if e.label then
			r.label:SetText(T:SmallCaps(e.label))
			r.label:Show()
			r.line:Show()
			r.icon:Hide()
			r.name:Hide()
			r.sub:Hide()
			r.right:SetText(e.money and money(e.money) or "")
			r.right:SetTextColor(T:RGB("text"))
			r.right:ClearAllPoints()
			r.right:SetPoint("TOPRIGHT", 0, -6)
			r.right:Show()
			if e.cart then
				panel.cart:ClearAllPoints()
				panel.cart:SetPoint("LEFT", r.label, "RIGHT", 8, 0)
				panel.cart:Show()
			end
			h = 30
		else
			r.label:Hide()
			r.line:Hide()
			r.icon:SetItem(e.icon or (e.id and itemIcon(e.id)), e.id and itemColor(e.id) or "line2")
			r.icon:Show()
			r.name:SetText(e.name or itemName(e.id))
			r.name:SetTextColor(T:RGB(e.color or "text"))
			r.name:Show()
			r.right:SetText(e.right or "")
			r.right:SetTextColor(T:RGB(e.rightColor or "text"))
			r.right:ClearAllPoints()
			r.right:SetPoint("TOPRIGHT", 0, -2)
			r.right:Show()
			r.sub:SetText(e.sub or "")
			r.sub:SetShown(e.sub ~= nil)
			h = e.sub and 36 or 22
		end
		if y + h > avail and shown > 0 then break end
		r:SetHeight(h)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r:Show()
		shown = shown + 1
		y = y + h + 4
	end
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
	-- au premier affichage, le jeu n'affiche pas toujours les textes posés tout de suite (police chargée à la
	-- volée) : on les repose un instant après
	Hydre:After(0.3, function() UI:Refresh(true) end)
end

function UI:Hide()
	if panel then panel:Hide() end
	state.prof = nil
end

-- reset : vider les textes avant de les reposer (le jeu ne redessine pas un texte inchangé)
function UI:Refresh(reset)
	if not (panel and panel:IsShown() and state.prof) then return end
	if reset then
		for _, fs in ipairs({ panel.who, panel.level, panel.goal, panel.total, panel.after }) do fs:SetText("") end
		for _, r in ipairs(panel.rows) do
			for _, fs in ipairs({ r.range, r.name, r.n, r.reag, r.right, r.sub }) do fs:SetText("") end
		end
	end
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
	panel.comp:Hide()
	panel.list:Show()
	panel.after:Show()
	if kind == "buy" then
		panel.goal:SetText(L.SF_GOAL_BUY:format(nextTier))
		panel.goal:SetTextColor(T:RGB("accent"))
		return
	end
	panel.goal:SetTextColor(T:RGB("text2"))
	panel.goal:SetText(kind == "tier" and L.SF_GOAL_TIER:format(target, nextTier) or L.SF_GOAL_MAX:format(target))
	local stock = accountStock(state.prof)
	local plan = Plan:Build(db, state.key, state.prof, rank, target, { stock = stock, price = vendorPrice })
	panel.total:SetText((plan.exact and "%d" or L.SF_ABOUT):format(plan.crafts))
	for _, b in ipairs(panel.tabs) do
		local on = b.key == panel.tabKey
		b.text:SetTextColor(T:RGB(on and "white" or "text2"))
		b.line:SetShown(on)
	end
	local comp = panel.tabKey == "comp"
	panel.list:SetShown(not comp)
	panel.after:SetShown(not comp)
	panel.comp:SetShown(comp)
	if comp then return showComponents(plan, stock) end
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
		r.icon:SetItem(s.e.icon or (s.e.out and itemIcon(s.e.out)), s.kind == "learn" and "line2" or itemColor(s.e.out))
		if s.kind == "learn" then
			r.range:SetText(s.at)
			r.dot:Hide()
			r.name:SetText((s.find and L.SF_LEARN_FIND or L.SF_LEARN):format(recipeName(s.e)))
			r.name:SetTextColor(T:RGB("text"))
			r.n:SetText(s.price and money(s.price) or "")
			r.n:SetTextColor(T:RGB("text2"))
			r.name:SetWidth(W - 28 - 94 - math.ceil(r.n:GetStringWidth()) - 10)
			r.reag:SetText(s.find and L.SF_LEARN_FIND_SUB or L.SF_LEARN_SUB:format(state.prof))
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
			r.name:SetWidth(W - 28 - 94 - 64)
			r.name:SetText(recipeName(s.e))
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
