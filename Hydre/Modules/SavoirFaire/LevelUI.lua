-- Hydre, module Savoir-faire : panneau « monter le métier » (4.3a), collé à droite de la fenêtre du métier du jeu
-- (jamais dans la fenêtre du jeu). Maquette validée : docs/maquette-metiers-monter.png. Visible tant que le métier
-- n'est pas au maximum (300). Onglets Étapes, Fabrication (4.3c) et Composants (4.3b).
-- Fabrication : le jeu bloque C_TradeSkillUI.CraftRecipe appelé par un addon (essai 0.4.23) ; un bouton protégé du jeu
-- (SecureActionButtonTemplate) qui lance la macro « /run C_TradeSkillUI.CraftRecipe(n°, nombre) » marche (0.4.24).
-- Ce bouton est posé sur UIParent, par-dessus notre bouton « Fabriquer la suite », jamais créé, déplacé, montré ou
-- caché en combat (à la sortie du combat sinon).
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
local TIER_ICON = "Interface\\Icons\\INV_Misc_Book_11" -- palier à acheter chez le maître (étapes jusqu'à 300)
local LIST_Y, LIST_BOTTOM = 158, 40
local DIFF = { [0] = "diff0", [1] = "gold", [2] = "gain", [3] = "text3" }

local module, panel
local dismissed = false -- fermé par la croix : plus montré avant la prochaine ouverture du métier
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
	r.hover:SetColorTexture(T:Hollow())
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
	r.reag:SetWordWrap(true)
	r.right = Widgets:Text(r, "small", "text3")
	r.right:SetPoint("TOPRIGHT", 0, -34)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 94, -34)
	r.sub:SetWidth(W - 28 - 94)
	r.sub:SetWordWrap(true)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.out then Widgets:ShowGameTip(self, "item", self.out, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	panel.rows[i] = r
	return r
end

-- Morceaux (composants, « garder pour... ») sur autant de lignes qu'il faut : un morceau va à la ligne quand il ne
-- tient plus, jamais coupé au milieu d'un nom (texte tronqué sinon, retour du joueur en 0.7.13).
local function pack(fs, parts, sep, width)
	local lines, cur = {}, nil
	for _, part in ipairs(parts) do
		local try = cur and (cur .. sep .. part) or part
		fs:SetText(try)
		local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
		if cur and w > width then
			lines[#lines + 1] = cur
			cur = part
		else
			cur = try
		end
	end
	if cur then lines[#lines + 1] = cur end
	fs:SetText(table.concat(lines, "\n"))
	return #lines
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
	Widgets:Parchment(panel) -- vieux parchemin foncé, couleur de classe (0.7.120)
	-- en-tête commun (docs/maquette-fenetres-style.png, B, 0.7.106)
	local head = Widgets:Header(panel, L.SF_LEVEL_TITLE, "parchment")
	-- croix : fermer le panneau jusqu'à la prochaine ouverture du métier (demande du joueur, 0.7.20)
	head:AddButton(T.tex.close, 12, function() UI:Dismiss() end, L.SF_LEVEL_CLOSE, L.SF_LEVEL_CLOSE_TIP)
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
	for _, t in ipairs({ { "steps", L.SF_LEVEL_STEPS, L.SF_LEVEL_STEPS_TIP }, { "craft", L.SF_LEVEL_CRAFT, L.SF_LEVEL_CRAFT_TIP },
		{ "comp", L.SF_LEVEL_COMP, L.SF_LEVEL_COMP_TIP } }) do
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
	-- onglet Fabrication : file et bouton « Fabriquer la suite »
	panel.craft = CreateFrame("Frame", nil, panel)
	panel.craft:SetPoint("TOPLEFT", 14, -LIST_Y)
	panel.craft:SetPoint("BOTTOMRIGHT", -14, 16)
	panel.craftInfo = Widgets:Text(panel.craft, "small", "text2", L.SF_QUEUE_INFO)
	panel.craftInfo:SetPoint("TOPLEFT", 0, 0)
	panel.craftSlots = Widgets:Text(panel.craft, "small", "text2")
	panel.craftSlots:SetPoint("TOPLEFT", 0, -16) -- sur sa propre ligne : à côté, les deux textes se chevauchaient
	panel.queueRows = {}
	panel.craftBtn = Widgets:Button(panel.craft, L.SF_CRAFT_NEXT, true)
	panel.craftBtn:SetHeight(28)
	panel.craftBtn:SetScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, L.SF_CRAFT_NEXT, self.why or L.SF_CRAFT_NEXT_TIP)
	end)
	panel.craftBtn:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	panel.cart = Widgets:IconButton(panel.comp, T.tex.cart, 16, "accent")
	panel.cart:SetScript("OnClick", function()
		if panel.buyList then P.ShopUI:MakeList(state.key, state.prof, panel.buyList) end
	end)
	Widgets:SetTooltip(panel.cart, L.SF_SHOP_CART, L.SF_SHOP_CART_TIP)
	-- récupérer les composants déjà sur le compte (docs/maquette-metiers-recuperer.png) : le noyau fait le trajet,
	-- Repaire le travail ; sans Repaire, pas d'icône
	panel.fetch = Widgets:IconButton(panel.comp, T.tex.fetch, 16, "accent")
	panel.fetch:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	panel.fetch:SetScript("OnClick", function(_, button)
		local F = Hydre.Fetch
		if button == "RightButton" then
			if F:Get() then
				F:Clear()
				Hydre:Print(L.FETCH_CLEARED)
			end
		elseif panel.fetchItems then
			-- le trajet s'affiche tout de suite dans sa fenêtre libre (Core/FetchWindow.lua, HYDRE_FETCH_CHANGED)
			local route = F:Set(state.key, state.prof, state.target, panel.fetchItems, panel.fetchExtra)
			Hydre:Print(route and L.FETCH_READY:format(state.prof, F:Names(route)) or L.FETCH_NOTHING)
		end
		UI:Refresh()
	end)
	Widgets:SetTooltip(panel.fetch, L.SF_FETCH, L.SF_FETCH_TIP)
	-- liste d'achat dans Auctionator (docs/maquette-metiers-hv.png, 0.7.149) : « À trouver », quantités qui manquent ;
	-- sans Auctionator, pas d'icône
	panel.ah = Widgets:IconButton(panel.comp, T.tex.gavel, 16, "accent")
	panel.ah:SetScript("OnClick", function()
		if panel.ahList then Hydre.AH:SetList(panel.ahList.name, panel.ahList.entries) end
	end)
	panel.ah:SetScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, L.SF_AH_LIST, L.SF_AH_LIST_TIP:format(panel.ahList and panel.ahList.name or ""))
	end)
	panel.ah:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	-- au-dessus des lignes de la liste (elles prennent la souris pour leurs infobulles et cachaient une partie des
	-- clics : il fallait cliquer plusieurs fois, 0.7.20)
	local top = panel.comp:GetFrameLevel() + 20
	panel.cart:SetFrameLevel(top)
	panel.fetch:SetFrameLevel(top)
	panel.ah:SetFrameLevel(top)
end

---------------------------------------------------------------------------
-- Fabrication : bouton protégé du jeu par-dessus « Fabriquer la suite »
---------------------------------------------------------------------------
local secure
local function inCombat() return _G.InCombatLockdown and _G.InCombatLockdown() end

local function placeSecure(macro)
	if inCombat() then return end -- replacé à la fin du combat (CombatEnded)
	if not macro then
		if secure then secure:Hide() end
		return
	end
	if not secure then
		secure = CreateFrame("Button", "HydreCraftButton", _G.UIParent, Widgets.SECURE_TEMPLATE)
		secure:SetFrameStrata("DIALOG")
		Widgets:HideInCombat(secure)
		secure:RegisterForClicks("AnyUp", "AnyDown")
		secure:SetAttribute("type", "macro")
		secure:SetScript("OnEnter", function()
			panel.craftBtn.hover:SetAlpha(0.08)
			Widgets:ShowTooltip(secure, L.SF_CRAFT_NEXT, L.SF_CRAFT_NEXT_TIP)
		end)
		secure:SetScript("OnLeave", function()
			panel.craftBtn.hover:SetAlpha(0)
			Widgets:HideTooltip(secure)
		end)
	end
	-- même place que notre bouton, en coordonnées de l'écran (jamais ancré à notre panneau, qu'on cache)
	local b = panel.craftBtn
	local l, bottom, w, h = b:GetRect()
	if not l then
		secure:Hide()
		return
	end
	local k = b:GetEffectiveScale() / _G.UIParent:GetEffectiveScale()
	secure:ClearAllPoints()
	secure:SetPoint("BOTTOMLEFT", _G.UIParent, "BOTTOMLEFT", l * k, bottom * k)
	secure:SetSize(w * k, h * k)
	secure:SetAttribute("macrotext", macro)
	secure:Show()
end

function UI:CombatEnded()
	-- panneau fermé en combat : le bouton protégé reste caché ; sinon, remis en place (le jeu l'a caché en combat)
	if panel and panel:IsShown() and state.prof then
		self:Refresh()
	else
		placeSecure(nil)
	end
end

function UI:CraftBegin(id)
	state.crafting = id
	self:Refresh()
end

-- Fin d'un sort : la fabrication en série continue tant que le jeu répète la recette. Le dernier arrêt arrive parfois
-- quand le jeu dit encore « répète » : on revérifie toutes les demi-secondes jusqu'à la vraie fin (sinon le bouton
-- restait bloqué sur « en cours »).
local function repeating()
	local TS = _G.C_TradeSkillUI
	local ok, rep = pcall(TS and TS.IsRecipeRepeating)
	return ok and rep and true or false
end

local watching = false
function UI:CraftStopped()
	if not state.crafting or watching then return end
	if not repeating() then
		state.crafting = nil
		Hydre:After(0.3, function() UI:Refresh() end)
		return
	end
	watching = true
	local function check()
		if not state.crafting then
			watching = false
		elseif repeating() then
			Hydre:After(0.5, check)
		else
			watching = false
			state.crafting = nil
			UI:Refresh()
		end
	end
	Hydre:After(0.5, check)
end

local function queueRow(i)
	local r = panel.queueRows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, panel.craft)
	r:SetHeight(36)
	r.num = Widgets:Text(r, "small", "text2")
	r.num:SetPoint("TOPLEFT", 0, -2)
	r.icon = Widgets:ClassIcon(r, 14)
	r.icon:SetPoint("TOPLEFT", 16, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 38, -1)
	r.name:SetWidth(W - 28 - 38 - 50)
	r.n = Widgets:Text(r, "text", "text")
	r.n:SetPoint("TOPRIGHT", 0, -1)
	r.state = Widgets:Text(r, "small", "text3")
	r.state:SetPoint("TOPLEFT", 38, -18)
	r.state:SetWidth(W - 28 - 38)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.out then Widgets:ShowGameTip(self, "item", self.out, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	panel.queueRows[i] = r
	return r
end

local function freeSlots()
	local free = 0
	for bag = 0, 4 do
		local ok, n = pcall(_G.C_Container and _G.C_Container.GetContainerNumFreeSlots, bag)
		if ok and type(n) == "number" then free = free + n end
	end
	return free
end

local function craftable(id)
	local TS = _G.C_TradeSkillUI
	local ok, n = pcall(TS and TS.GetCraftableCount, id)
	if ok and type(n) == "number" and not (_G.issecretvalue and _G.issecretvalue(n)) then return n end
	return 0
end

-- Onglet Fabrication : ce que les composants dans les sacs permettent, dans l'ordre des étapes.
local function showCraft(plan)
	local db = module.db
	local known = db.known[state.key] and db.known[state.key][state.prof] and db.known[state.key][state.prof].recipes or {}
	local queue, nextQ = Plan:Queue(plan, known, craftable, 6)
	for _, r in ipairs(panel.queueRows) do r:Hide() end
	local y = 42
	for i, q in ipairs(queue) do
		local r = queueRow(i)
		r.out = q.e.out
		r.num:SetText(i .. ".")
		r.icon:SetItem(q.e.icon or (q.e.out and itemIcon(q.e.out)), itemColor(q.e.out))
		r.name:SetText(recipeName(q.e))
		r.name:SetTextColor(T:RGB(q.n > 0 and itemColor(q.e.out) or "text3"))
		r.n:SetText("×" .. q.want)
		r.n:SetTextColor(T:RGB(q.n > 0 and "text" or "text3"))
		if state.crafting == q.id then
			r.state:SetText(L.SF_QUEUE_NOW)
			r.state:SetTextColor(T:RGB("accent"))
		elseif q.n < q.want then
			r.state:SetText(L.SF_QUEUE_PARTIAL:format(q.n, q.want))
			r.state:SetTextColor(T:RGB("text3"))
		else
			r.state:SetText(q == nextQ and L.SF_QUEUE_NEXT or "")
			r.state:SetTextColor(T:RGB("text2"))
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r:Show()
		y = y + 40
	end
	-- place pour ce qui sera fabriqué ensuite
	local need = 0
	if nextQ then
		local ok, st = pcall(_G.C_Item and _G.C_Item.GetItemMaxStackCountByID, nextQ.e.out)
		st = ok and type(st) == "number" and st > 0 and st or 20
		need = nextQ.e.out and math.ceil(nextQ.n / st) or 0
	end
	local free = freeSlots()
	panel.craftSlots:SetText(L.SF_SHOP_SLOTS:format(need, free))
	panel.craftSlots:SetTextColor(T:RGB(free < need and "gold" or "text2"))
	local why
	if #queue == 0 then
		why = L.SF_QUEUE_NONE
	elseif not nextQ then
		why = L.SF_QUEUE_NO_REAG
	elseif free < need then
		why = L.SF_SHOP_NO_SPACE:format(need - free)
	elseif state.crafting then
		why = L.SF_QUEUE_BUSY
	end
	panel.craftBtn.why = why
	panel.craftBtn.label:SetText(nextQ and L.SF_CRAFT_NEXT_N:format(recipeName(nextQ.e), nextQ.n) or L.SF_CRAFT_NEXT)
	panel.craftBtn:SetAlpha(why and 0.4 or 1)
	panel.craftBtn:ClearAllPoints()
	panel.craftBtn:SetPoint("TOPLEFT", 0, -(y + 10))
	panel.craftBtn:SetPoint("TOPRIGHT", 0, -(y + 10))
	if #queue == 0 then
		panel.craftInfo:SetText(L.SF_QUEUE_NONE)
	else
		panel.craftInfo:SetText(L.SF_QUEUE_INFO)
	end
	-- le bouton protégé se pose une fois la mise en page faite
	local macro = not why and ("/run C_TradeSkillUI.CraftRecipe(%d, %d)"):format(nextQ.id, nextQ.n) or nil
	Hydre:After(0, function() placeSecure(panel.craft:IsVisible() and macro or nil) end)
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
	local v = Plan:Vendor(module.db, id)
	return v and v.price or nil
end

-- Onglet Composants : à acheter (marchands, maître), par un autre perso, à trouver, déjà sur le compte.
-- Où est un composant « déjà sur le compte » : « 46 dans vos sacs · 41 en banque », puis, s'il en manque chez ce
-- perso, « chez Sauge Vivace (banque) » en or (le perso qui en a le plus).
local OWN_PLACES = { { "bags", "SF_WHERE_BAGS" }, { "bank", "SF_WHERE_BANK" }, { "mail", "SF_WHERE_MAIL" } }
local OTHER_PLACES = { { "bags", "SF_PLACE_BAGS" }, { "bank", "SF_PLACE_BANK" } }

local function wherePlaces(c, a)
	local Inv = Hydre.Inventory
	local _, by = Inv:Count(c, a.id)
	local parts, own = {}, 0
	for _, p in ipairs(OWN_PLACES) do
		local n = by[p[1]]
		if n and n > 0 then
			parts[#parts + 1] = L[p[2]]:format(n)
			own = own + n
		end
	end
	if own < a.n then
		local best, bestN, bestBy = nil, 0, nil
		for key, cc in pairs(Hydre.db.chars) do
			if key ~= state.key then
				local _, b = Inv:Count(cc, a.id)
				local n = (b.bags or 0) + (b.bank or 0)
				if n > bestN then best, bestN, bestBy = cc, n, b end
			end
		end
		if best and bestBy then
			local where = {}
			for _, p in ipairs(OTHER_PLACES) do
				if (bestBy[p[1]] or 0) > 0 then where[#where + 1] = L[p[2]] end
			end
			parts[#parts + 1] = T:Wrap(L.SF_WHERE_OTHER:format(Data:DisplayName(best), table.concat(where, ", ")), "gold")
		end
	end
	return #parts > 0 and table.concat(parts, " · ") or nil
end

local function showComponents(plan, stock)
	local comp = Plan:Components(plan, { price = vendorPrice, maker = makerOf, stock = stock })
	local c = state.c
	panel.buyList = comp.buy
	local entries = {}
	local function add(e) entries[#entries + 1] = e end
	-- « À acheter » : seulement ce que vendent les marchands ; les recettes ont leur section (0.7.148)
	local learnCost = 0
	for _, l in ipairs(comp.learn) do learnCost = learnCost + (l.price or 0) end
	if #comp.buy > 0 then
		add({ label = L.SF_COMP_BUY, money = comp.cost - learnCost, cart = true })
		for _, b in ipairs(comp.buy) do
			add({ id = b.id, color = "gain", right = "×" .. b.n })
		end
	end
	-- recettes du maître : section « Recettes » ; recettes à trouver (butin, marchand, HV) : dans « À trouver », avec les
	-- composants à trouver (liste de l'hôtel des ventes) (0.7.148)
	local recipes, findRecipes, toFind = {}, {}, {}
	for _, l in ipairs(comp.learn) do
		if l.find then
			toFind[#toFind + 1] = l
		else
			recipes[#recipes + 1] = { icon = l.e.icon, name = recipeName(l.e), color = "gain",
				right = l.price and Hydre:FormatMoney(l.price) or "", rightColor = "text2",
				sub = L.SF_LEARN_SUB:format(state.prof) }
		end
	end
	-- déjà sur le compte juste sous « À acheter » : la récupération se voit sans faire défiler (0.7.19)
	panel.fetchItems = #comp.account > 0 and comp.account or nil
	local buy = {}
	for _, b in ipairs(comp.buy) do buy[#buy + 1] = { id = b.id, n = b.n } end
	panel.fetchExtra = { buy = buy, find = comp.find }
	if #comp.account > 0 then
		local F = Hydre.Fetch:Get()
		local on = F and F.to == state.key and F.what == state.prof
		add({ label = L.SF_COMP_ACCOUNT, fetch = true, right = on and L.SF_FETCH_ON or nil })
		for _, a in ipairs(comp.account) do add({ id = a.id, right = "×" .. a.n, sub = wherePlaces(c, a) }) end
	end
	if #comp.other > 0 then
		add({ label = L.SF_COMP_OTHER })
		for _, o in ipairs(comp.other) do
			local m = o.maker
			add({ id = o.id, right = "×" .. o.n,
				sub = L.SF_COMP_MAKER:format(T:Wrap(Data:DisplayName(m.c), m.c.class or "text"), m.prof, m.rank) })
		end
	end
	if #recipes > 0 then
		add({ label = L.SF_COMP_RECIPES, money = learnCost > 0 and learnCost or nil })
		for _, e in ipairs(recipes) do add(e) end
	end
	-- prix d'Auctionator (dernier relevé) et liste d'achat pour lui
	local AH = Hydre.AH
	local withAH = AH and AH:Available()
	local ahEntries, ahTotal = {}, 0
	-- recettes à trouver : leur objet (« Recette : ... ») est retenu quand Hydre l'a vu en jeu (0.7.150) ; alors son
	-- prix et une recherche exacte, sinon une recherche large sur le nom de la recette
	if not P.recipeItemsScanned and P.ScanRecipeItems then
		P.recipeItemsScanned = true
		P.ScanRecipeItems()
	end
	local recipeItems = {}
	for k, l in ipairs(toFind) do
		local rid = P.Recipes:ItemFor(module.db, recipeName(l.e))
		recipeItems[k] = rid
		ahEntries[#ahEntries + 1] = rid and { id = rid, n = 1 } or { name = recipeName(l.e), n = 1, exact = false }
	end
	for _, f in ipairs(comp.find) do ahEntries[#ahEntries + 1] = { id = f.id, n = f.n } end
	panel.ahList = withAH and #ahEntries > 0 and {
		name = L.SF_AH_LIST_NAME:format(state.prof, Data:ShortName(c)), entries = ahEntries } or nil
	local function priced(id, n)
		local p = withAH and AH:Price(id)
		if p then
			ahTotal = ahTotal + p * n
			return "×" .. n .. "   " .. Hydre:FormatMoney(p * n)
		end
		return "×" .. n .. (withAH and ("   " .. L.SF_AH_NOPRICE) or "")
	end
	for k, l in ipairs(toFind) do
		local rid = recipeItems[k]
		findRecipes[#findRecipes + 1] = { icon = l.e.icon,
			name = rid and itemName(rid) or L.SF_COMP_RECIPE:format(recipeName(l.e)),
			color = "text3", right = rid and priced(rid, 1) or "×1", rightColor = "text3" }
	end
	local findRows = {}
	for _, f in ipairs(comp.find) do findRows[#findRows + 1] = priced(f.id, f.n) end
	if #comp.find + #findRecipes > 0 then
		add({ label = L.SF_COMP_FIND, money = ahTotal > 0 and ahTotal or nil, ah = panel.ahList ~= nil })
		for _, e in ipairs(findRecipes) do add(e) end
		local onAccount = {}
		for _, a in ipairs(comp.account) do onAccount[a.id] = a.n end
		for k, f in ipairs(comp.find) do
			local have = stock[f.id] or 0
			local sub
			if (onAccount[f.id] or 0) > 0 then
				-- une partie est sur le compte (comptée dans « Déjà sur le compte »), le reste à trouver
				sub = L.SF_COMP_HAVE_FETCH:format(f.n, onAccount[f.id])
			elseif have > 0 then
				sub = L.SF_COMP_HAVE:format(have)
			end
			add({ id = f.id, color = "text3", right = findRows[k], rightColor = "text3", sub = sub })
		end
	end
	if #entries == 0 then add({ label = L.SF_COMP_NONE }) end

	for _, r in ipairs(panel.compRows) do r:Hide() end
	panel.cart:Hide()
	panel.fetch:Hide()
	panel.ah:Hide()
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
			r.right:SetText(e.money and Hydre:FormatMoney(e.money) or e.right or "")
			r.right:SetTextColor(T:RGB(e.money and "text" or "text2"))
			r.right:ClearAllPoints()
			r.right:SetPoint("TOPRIGHT", 0, -6)
			r.right:Show()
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
			-- le nom s'arrête avant la quantité (et son prix d'Auctionator, plus large)
			r.name:SetWidth(W - 28 - 22 - math.max(110, math.ceil(r.right:GetStringWidth()) + 12))
			r.sub:SetText(e.sub or "")
			r.sub:SetShown(e.sub ~= nil)
			h = e.sub and 36 or 22
		end
		if y + h > avail and shown > 0 then break end
		-- icônes du titre (panier, récupérer) : seulement si sa ligne est montrée (sinon elles flottaient en bas)
		if e.cart then
			panel.cart:ClearAllPoints()
			panel.cart:SetPoint("LEFT", r.label, "RIGHT", 8, 0)
			panel.cart:Show()
		end
		if e.ah then
			panel.ah:ClearAllPoints()
			panel.ah:SetPoint("LEFT", r.label, "RIGHT", 8, 0)
			panel.ah:Show()
		end
		local repaire = Hydre.Modules and Hydre.Modules:Get("repaire")
		if e.fetch and repaire and repaire.running then
			panel.fetch:ClearAllPoints()
			panel.fetch:SetPoint("LEFT", r.label, "RIGHT", 8, 0)
			panel.fetch:Show()
		end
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
	if not module or dismissed then return end
	if not (data and data.rank and data.max and data.rank < 300) then return self:Hide() end
	if not panel then build() end
	if state.prof ~= data.prof then panel.offset = 0 end
	state.key, state.c, state.prof, state.rank, state.max = key, c, data.prof, data.rank, data.max
	panel:ClearAllPoints()
	local f = gameFrame()
	if f then
		panel:SetPoint("TOPRIGHT", f, "TOPLEFT", -8, 0) -- à gauche de la fenêtre du métier (0.7.176, demande du joueur)
	else
		panel:SetPoint("RIGHT", _G.UIParent, "RIGHT", -60, 0)
	end
	panel:Show()
	if f then
		Widgets:Follow(panel, gameFrame, function() UI:Hide() end)
	else
		panel.followGet = nil -- pas de fenêtre du jeu connue : pas de surveillance (ancienne surveillance oubliée)
	end
	self:Refresh()
	-- au premier affichage, le jeu n'affiche pas toujours les textes posés tout de suite (police chargée à la
	-- volée) : on les repose un instant après
	Hydre:After(0.3, function() if panel:IsShown() then Widgets:Redraw(panel) end end)
end

-- La croix : caché jusqu'à la prochaine ouverture du métier (UI:Hide, à la fermeture du métier, remet à zéro).
function UI:Dismiss()
	dismissed = true
	if panel then panel:Hide() end
	placeSecure(nil)
end

function UI:Hide()
	dismissed = false -- métier fermé : le panneau reviendra à la prochaine ouverture
	if panel then panel:Hide() end
	state.prof, state.crafting = nil, nil
	placeSecure(nil)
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
	state.target = target
	local tiers = {}
	for w in (L.SF_TIERS or ""):gmatch("[^,]+") do tiers[#tiers + 1] = w end
	local nextTier = tiers[P.Recipes:Tier(max) + 1] or ""
	for _, r in ipairs(panel.rows) do r:Hide() end
	panel.none:Hide()
	panel.after:SetText("")
	panel.total:SetText("")
	panel.comp:Hide()
	panel.craft:Hide()
	panel.list:Show()
	panel.after:Show()
	if kind == "buy" then
		placeSecure(nil)
		panel.goal:SetText(L.SF_GOAL_BUY:format(nextTier))
		panel.goal:SetTextColor(T:RGB("accent"))
	else
		panel.goal:SetTextColor(T:RGB("text2"))
		panel.goal:SetText(kind == "tier" and L.SF_GOAL_TIER:format(target, nextTier) or L.SF_GOAL_MAX:format(target))
	end
	-- au maximum du palier (« buy ») : rien à faire d'ici là, mais les étapes et composants jusqu'à 300 restent utiles
	local stock = accountStock(state.prof)
	local plan = Plan:Build(db, state.key, state.prof, rank, target, { stock = stock, price = vendorPrice })
	panel.total:SetText(kind == "buy" and "" or (plan.exact and "%d" or L.SF_ABOUT):format(plan.crafts))
	for _, b in ipairs(panel.tabs) do
		local on = b.key == panel.tabKey
		b.text:SetTextColor(T:RGB(on and "white" or "text2"))
		b.line:SetShown(on)
	end
	local comp, craft = panel.tabKey == "comp", panel.tabKey == "craft"
	panel.list:SetShown(not comp and not craft)
	panel.after:SetShown(not comp and not craft)
	panel.comp:SetShown(comp)
	panel.craft:SetShown(craft)
	if not craft then placeSecure(nil) end
	if craft then
		if kind == "buy" then return panel.craft:Hide() end -- rien à fabriquer avant d'acheter le palier
		return showCraft(plan)
	end
	-- Étapes et Composants : tout le chemin jusqu'à 300 quand le guide couvre le métier, paliers du maître compris
	-- (0.7.146, 0.7.147) ; Fabrication et le total restent sur le prochain but
	local full = rank < 300 and Plan:Build(db, state.key, state.prof, rank, 300,
		{ stock = stock, price = vendorPrice, max = max }) or nil
	if full and full.guide and #full.steps > 0 then
		plan = full
		kind = "full"
	elseif kind == "buy" then
		-- sans le guide, pas de chemin au-delà du palier : comme avant, le seul but affiché
		panel.list:Hide()
		panel.comp:Hide()
		return
	end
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
		if s.kind == "tier" then
			-- palier à acheter chez le maître, à son niveau dans le chemin
			r.out = nil
			r.hover:Hide()
			r.icon:SetItem(TIER_ICON, "accent")
			r.range:SetText(s.at)
			r.range:SetTextColor(T:RGB("text2"))
			r.dot:Hide()
			r.name:SetWidth(W - 28 - 94)
			r.name:SetText(L.SF_STEP_TIER:format(tiers[s.tier] or "", s.max))
			r.name:SetTextColor(T:RGB("accent"))
			r.n:SetText("")
			r.reag:SetText(L.SF_LEARN_SUB:format(state.prof))
			r.reag:SetTextColor(T:RGB("text3"))
			r.sub:SetText("")
			r.right:SetText("")
			h = 40
		else
		r.out = s.e.out
		r.hover:SetShown(s.kind == "craft" and rank >= s.from and rank < s.to)
		r.icon:SetItem(s.e.icon or (s.e.out and itemIcon(s.e.out)), s.kind == "learn" and "line2" or itemColor(s.e.out))
		if s.kind == "learn" then
			r.range:SetText(s.at)
			r.dot:Hide()
			r.name:SetText((s.find and L.SF_LEARN_FIND or L.SF_LEARN):format(recipeName(s.e)))
			r.name:SetTextColor(T:RGB("text"))
			r.n:SetText(s.price and Hydre:FormatMoney(s.price) or "")
			r.n:SetTextColor(T:RGB("text2"))
			r.name:SetWidth(W - 28 - 94 - math.ceil(r.n:GetStringWidth()) - 10)
			r.reag:SetText(s.find and L.SF_LEARN_FIND_SUB or L.SF_LEARN_SUB:format(state.prof))
			r.sub:ClearAllPoints()
			r.sub:SetPoint("TOPLEFT", 94, -34)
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
			pack(r.reag, parts, "   ", W - 28 - 94)
			r.reag:SetTextColor(T:RGB("text2"))
			r.right:SetText(missing == 0 and L.SF_ALL_ON_ACCOUNT or "")
			local subs = {}
			for _, k in ipairs(s.keep) do subs[#subs + 1] = T:Wrap(L.SF_KEEP:format(k.n, k.step), "gain") end
			for _, f in ipairs(from) do subs[#subs + 1] = f end
			pack(r.sub, subs, " · ", W - 28 - 94)
			-- la ligne « garder pour... » (et « tout sur le compte ») suit les composants, sur une ou plusieurs lignes
			local subY = 19 + math.ceil(r.reag:GetStringHeight()) + 2
			r.sub:ClearAllPoints()
			r.sub:SetPoint("TOPLEFT", 94, -subY)
			r.right:ClearAllPoints()
			r.right:SetPoint("TOPRIGHT", 0, -subY)
			h = math.max(#subs > 0 and 54 or 40, subY + (#subs > 0 and math.ceil(r.sub:GetStringHeight()) + 7 or 6))
		end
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

-- Textes reposés à l'image suivante après chaque mise à jour (Widgets:Redraw : sur Forever, un texte tout juste posé
-- ne s'affiche parfois pas).
do
	local refresh = UI.Refresh
	---@diagnostic disable-next-line: duplicate-set-field
	UI.Refresh = function(self, ...)
		refresh(self, ...)
		_G.C_Timer.After(0, function()
			if panel and panel:IsShown() then Widgets:Redraw(panel) end
		end)
	end
end
