-- Hydre, module Repaire (Rangement) : barre des consommables (docs/maquette-consommables.png, A, validée le
-- 29/12/2026 ; 0.7.183). Les consommables des sacs (potions, nourriture, boissons, bandages, élixirs, pierres...) s'y
-- ajoutent tout seuls, au bout de la ligne ; clic : l'utiliser (bouton protégé de type « objet », aussi en combat) ;
-- clic droit : le retirer de la barre (liste des retirés dans l'onglet « Consommables » de Rangement, pour annuler).
-- Mode édition : la barre se place, et ses consommables se glissent pour changer l'ordre. En combat, la barre ne
-- change pas (nombres et recharges seulement) : elle suit à la fin du combat.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local InCombatLockdown = _G.InCombatLockdown

local R = Hydre.Repaire
local UI = {}
R.ConsoUI = UI

local S, GAP, PAD = 38, 6, 10
local CONSUMABLE = 0 -- classe d'objet « Consommable »
local EXAMPLES = { 118, 4540, 159, 1251 } -- mode test : potion de soins mineure, pain dur, eau, bandage en lin

local module, bar, reo, v
local buttons, handles = {}, {}
local shown = {}          -- n° des objets affichés, dans l'ordre de la barre
local counts = {}         -- [n°] = nombre dans les sacs
local testing, dirty = false, false
local pendingRemove = {}  -- clics droits faits en combat, appliqués après

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function safe(v_)
	if _G.issecretvalue and _G.issecretvalue(v_) then return nil end
	return v_
end

function UI:SetModule(m)
	module = m
end

local function db() return module.db end

local function on()
	return module and module.running and db().consoShow ~= false
end

local function indexOf(list, id)
	for i, x in ipairs(list) do
		if x == id then return i end
	end
end

---------------------------------------------------------------------------
-- Calculs (testés hors du jeu)
---------------------------------------------------------------------------
-- Consommables des sacs : { [n°] = nombre } (classe « Consommable », avec un effet à l'usage, pas « à ouvrir »).
function UI:ReadBags()
	local C, CI = _G.C_Container, _G.C_Item
	local out = {}
	for bag = 0, (_G.NUM_BAG_SLOTS or 4) do
		local okN, n = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okN and safe(n) or 0) do
			local okI, raw = call(C.GetContainerItemInfo, bag, slot)
			local info = okI and type(raw) == "table" and raw or {} --[[@as table]]
			local id = safe(info.itemID)
			if id and not safe(info.hasLoot) then
				if out[id] then
					out[id] = out[id] + (safe(info.stackCount) or 1)
				else
					local okT, _, _, _, _, _, classID = call(CI and CI.GetItemInfoInstant, id)
					local okS, spell = call(CI and CI.GetItemSpell, id)
					if okT and classID == CONSUMABLE and okS and safe(spell) then
						out[id] = safe(info.stackCount) or 1
					end
				end
			end
		end
	end
	return out
end

-- Ordre de la barre tenu à jour : un consommable jamais vu s'ajoute au bout (ou aux retirés, sans ajout
-- automatique). Rend les n° à afficher (dans les sacs, pas retirés), dans l'ordre.
function UI:Sync(d, have)
	d.consoOrder = d.consoOrder or {}
	d.consoRemoved = d.consoRemoved or {}
	local ids = {}
	for id in pairs(have) do ids[#ids + 1] = id end
	table.sort(ids)
	for _, id in ipairs(ids) do
		if not indexOf(d.consoOrder, id) and not indexOf(d.consoRemoved, id) then
			if d.consoAuto ~= false then
				d.consoOrder[#d.consoOrder + 1] = id
			else
				d.consoRemoved[#d.consoRemoved + 1] = id
			end
		end
	end
	local out = {}
	for _, id in ipairs(d.consoOrder) do
		-- un objet glissé sur la barre (épinglé) y reste, grisé, même sans plus rien dans les sacs
		local pinned = d.consoPinned and d.consoPinned[id]
		if ((have[id] or 0) > 0 or pinned) and not indexOf(d.consoRemoved, id) then out[#out + 1] = id end
	end
	return out
end

-- Retirer, remettre (à sa place d'avant), annuler le dernier retrait, tout remettre.
function UI:Remove(d, id)
	if d.consoPinned then d.consoPinned[id] = nil end
	d.consoRemoved = d.consoRemoved or {}
	if not indexOf(d.consoRemoved, id) then d.consoRemoved[#d.consoRemoved + 1] = id end
end

function UI:Restore(d, id)
	local i = indexOf(d.consoRemoved or {}, id)
	if i then table.remove(d.consoRemoved, i) end
	d.consoOrder = d.consoOrder or {}
	if not indexOf(d.consoOrder, id) then d.consoOrder[#d.consoOrder + 1] = id end
end

function UI:Undo(d)
	local list = d.consoRemoved or {}
	if #list > 0 then self:Restore(d, list[#list]) end
end

function UI:RestoreAll(d)
	while #(d.consoRemoved or {}) > 0 do self:Restore(d, d.consoRemoved[1]) end
end

-- Objet glissé sur la barre (des sacs ou de la banque) : ajouté, épinglé, posé devant « before » (nil : au bout).
function UI:Add(d, id, before)
	self:Restore(d, id)
	d.consoPinned = d.consoPinned or {}
	d.consoPinned[id] = true
	if before and before ~= id then self:Move(d, id, before) end
end

-- Glisser : l'objet « id » prend la place de l'objet affiché « before » (nil : au bout).
function UI:Move(d, id, before)
	local order = d.consoOrder
	local from = indexOf(order, id)
	if not from or id == before then return end
	table.remove(order, from)
	local to = before and indexOf(order, before) or (#order + 1)
	table.insert(order, to, id)
end

---------------------------------------------------------------------------
-- Barre
---------------------------------------------------------------------------
local function itemName(id)
	local ok, n = call(_G.C_Item and _G.C_Item.GetItemNameByID, id)
	return ok and safe(n) or "?"
end

local function itemIcon(id)
	local ok, i = call(_G.C_Item and _G.C_Item.GetItemIconByID, id)
	return ok and safe(i) or nil
end

local function itemKind(id)
	local ok, _, _, sub = call(_G.C_Item and _G.C_Item.GetItemInfoInstant, id)
	return ok and safe(sub) or nil
end

local function itemQuality(id)
	local ok, q = call(_G.C_Item and _G.C_Item.GetItemQualityByID, id)
	return ok and safe(q) or 1
end

local function showTip(self)
	local id = self.id
	if not id then return end
	local kind = itemKind(id)
	local n = counts[id] or 0
	Widgets:ShowDetail(self, {
		title = itemName(id), titleColor = "q" .. itemQuality(id),
		subtitle = (kind and (kind .. " · ") or "") .. L.REP_CONSO_IN_BAGS:format(n),
		rows = {
			{ L.REP_OPEN_CLICK, L.REP_CONSO_CLICK_DO },
			{ L.REP_OPEN_RCLICK, L.REP_CONSO_RCLICK_DO },
			{ L.REP_CONSO_EDIT, L.REP_CONSO_EDIT_DO },
			{ L.REP_CONSO_DROP, L.REP_CONSO_DROP_DO },
		},
		anchor = { "BOTTOMLEFT", self, "TOPLEFT", 0, 6 },
	})
end

local function paintCount(b)
	local n = b.id and counts[b.id] or 0
	b.count:SetText(n)
	b.icon:SetAlpha(n > 0 and 1 or 0.35)
end

local function paintCooldown(b)
	if not b.id then return end
	local ok, start, dur = call(_G.C_Container and _G.C_Container.GetItemCooldown, b.id)
	start, dur = ok and safe(start), ok and safe(dur)
	if type(start) == "number" and type(dur) == "number" and dur > 1.5 then
		pcall(b.cd.SetCooldown, b.cd, start, dur)
	else
		b.cd:Clear()
	end
end

local function button(i)
	local b = buttons[i]
	if b then return b end
	b = CreateFrame("Button", "HydreConsoButton" .. i, bar, "SecureActionButtonTemplate")
	b:SetSize(S, S)
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("type", "item")
	b:SetAttribute("type2", "") -- clic droit : le retirer de la barre (PostClick)
	b.icon = Widgets:GrungeIcon(b, S)
	b.icon:SetAllPoints()
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.cd:SetAllPoints(b.icon)
	-- nombre au-dessus de l'icône et de la recharge (cadres à part, qui passeraient par-dessus)
	b.top = CreateFrame("Frame", nil, b)
	b.top:SetAllPoints()
	b.top:SetFrameLevel(b.cd:GetFrameLevel() + 2)
	b.count = b.top:CreateFontString(nil, "OVERLAY")
	local fs = math.floor(S * 0.36 + 0.5) -- gras, contour noir épais : lisible sur toutes les icônes
	if not b.count:SetFont(T.fonts.medium, fs, "THICKOUTLINE") then
		b.count:SetFont(_G.STANDARD_TEXT_FONT, fs, "THICKOUTLINE")
	end
	b.count:SetTextColor(1, 1, 1)
	b.count:SetShadowColor(0, 0, 0, 1)
	b.count:SetShadowOffset(1, -1)
	b.count:SetPoint("BOTTOMRIGHT", -1, 2)
	b:SetScript("OnReceiveDrag", function() UI:Drop() end)
	b.hover = b:CreateTexture(nil, "OVERLAY")
	b.hover:SetAllPoints()
	b.hover:SetColorTexture(1, 1, 1)
	b.hover:SetAlpha(0)
	b:SetScript("OnEnter", function(self)
		self.hover:SetAlpha(0.08)
		showTip(self)
	end)
	b:SetScript("OnLeave", function(self)
		self.hover:SetAlpha(0)
		Widgets:HideDetail(self)
	end)
	b:HookScript("PostClick", function(self, mouse)
		if testing or mouse ~= "RightButton" or not self.id then return end
		Widgets:HideDetail(self)
		if InCombatLockdown() then
			pendingRemove[#pendingRemove + 1] = self.id
			dirty = true
			return
		end
		UI:Remove(db(), self.id)
		UI:Update()
		if R.Refresh then R.Refresh() end
	end)
	buttons[i] = b
	return b
end

-- Pose les boutons (hors combat) : n° des objets, puis la taille de la barre.
local function layout(ids)
	for i, id in ipairs(ids) do
		local b = button(i)
		b.id = id
		b:SetAttribute("type", testing and "" or "item")
		b:SetAttribute("item", (not testing) and ("item:" .. id) or nil)
		b.icon:SetItem(itemIcon(id))
		b:ClearAllPoints()
		b:SetPoint("LEFT", bar, "LEFT", PAD + (i - 1) * (S + GAP), 0)
		paintCount(b)
		paintCooldown(b)
		b:Show()
	end
	for i = #ids + 1, #buttons do
		local b = buttons[i]
		b.id = nil
		b:SetAttribute("item", nil)
		b:Hide()
	end
	bar:SetSize(math.max(1, #ids) * (S + GAP) - GAP + PAD * 2, S + PAD * 2)
end

-- Glisser en mode édition : une rangée d'icônes au-dessus du cadre du mode édition (le bord de la barre reste
-- à lui pour la déplacer entière).
local function slotAt(x)
	local left = bar:GetLeft()
	if not left then return nil end
	local i = math.floor((x - left - PAD + GAP / 2) / (S + GAP)) + 1
	return math.max(1, math.min(#shown, i))
end

local function cursorX()
	local x = _G.GetCursorPosition()
	return x / bar:GetEffectiveScale()
end

-- Objet lâché sur la barre (sacs ou banque) : ajouté là où il est lâché ; jamais en combat (la barre ne change pas).
function UI:Drop()
	local ok, kind, id = call(_G.GetCursorInfo)
	id = ok and kind == "item" and safe(id) or nil
	if type(id) ~= "number" or InCombatLockdown() or testing then return end
	local to = #shown > 0 and slotAt(cursorX()) or nil
	local before = to and shown[to]
	if to and shown[to] then
		local left = bar:GetLeft() or 0
		local mid = left + PAD + (to - 1) * (S + GAP) + S / 2
		if cursorX() > mid then before = shown[to + 1] end -- lâché sur la moitié droite : après
	end
	UI:Add(db(), id, before)
	call(_G.ClearCursor)
	UI:Update()
	if R.Refresh then R.Refresh() end
end

local function handle(i)
	local h = handles[i]
	if h then return h end
	h = CreateFrame("Button", nil, reo)
	h:SetSize(S, S)
	h.icon = Widgets:GrungeIcon(h, S)
	h.icon:SetAllPoints()
	h:RegisterForDrag("LeftButton")
	h:SetScript("OnDragStart", function(self)
		self.dragging = true
		self:SetFrameLevel(reo:GetFrameLevel() + 5)
		self:SetScript("OnUpdate", function(me)
			local left = bar:GetLeft() or 0
			me:ClearAllPoints()
			me:SetPoint("CENTER", bar, "LEFT", cursorX() - left, 0)
		end)
	end)
	h:SetScript("OnDragStop", function(self)
		self:SetScript("OnUpdate", nil)
		self.dragging = false
		self:SetFrameLevel(reo:GetFrameLevel() + 1)
		local to = slotAt(cursorX())
		local id = self.id
		if id and to and not testing then
			local fromI = indexOf(shown, id)
			local before = (fromI and to > fromI) and shown[to + 1] or shown[to]
			if before ~= id then UI:Move(db(), id, before) end
		end
		UI:Update()
	end)
	h:SetScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, itemName(self.id), L.REP_CONSO_EDIT_DO)
	end)
	h:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	handles[i] = h
	return h
end

local function paintHandles()
	local active = Hydre.Edit:IsActive() and not testing and bar and bar:IsShown() and #shown > 1
	reo:SetShown(active and true or false)
	if not active then return end
	reo:ClearAllPoints()
	reo:SetAllPoints(bar)
	for i, id in ipairs(shown) do
		local h = handle(i)
		h.id = id
		h.icon:SetItem(itemIcon(id))
		if not h.dragging then
			h:ClearAllPoints()
			h:SetPoint("LEFT", bar, "LEFT", PAD + (i - 1) * (S + GAP), 0)
		end
		h:Show()
	end
	for i = #shown + 1, #handles do handles[i]:Hide() end
end

local function build()
	bar = CreateFrame("Frame", "HydreConsoBar", _G.UIParent)
	bar:SetFrameStrata("MEDIUM")
	bar:SetClampedToScreen(true)
	bar:SetSize(S + PAD * 2, S + PAD * 2)
	bar.bg = Widgets:Parchment(bar, "bar") -- bords rongés, comme le micro-menu
	bar:EnableMouse(true)
	bar:SetScript("OnReceiveDrag", function() UI:Drop() end)
	bar:SetScript("OnMouseUp", function() UI:Drop() end) -- objet tenu puis cliqué sur la barre
	bar:Hide()
	reo = CreateFrame("Frame", nil, _G.UIParent)
	reo:SetFrameStrata("FULLSCREEN")
	reo:Hide()
	local t = 0
	reo.ticker = CreateFrame("Frame", nil, _G.UIParent)
	reo.ticker:SetScript("OnUpdate", function(_, elapsed)
		t = t + elapsed
		if t < 0.2 then return end
		t = 0
		if reo:IsShown() or Hydre.Edit:IsActive() then paintHandles() end
	end)
	Hydre.Edit:Register({
		key = "conso", name = L.REP_CONSO_TITLE, owner = L.REP_EDIT_OWNER, hidden = L.REP_CONSO_WHEN,
		point = "LEFT", w = 4 * (S + GAP) - GAP + PAD * 2, h = S + PAD * 2, x = -200, y = -260,
		get = function() return bar end,
		settings = function()
			local W = Hydre.Window
			W:Create()
			W.frame:Show()
			if v then v.parent.tab = "conso" end
			W:Select("repaire")
		end,
		test = function(on_) UI:Test(on_) end,
	})
	Hydre.Edit:Place("conso")
end

-- Relit les sacs ; hors combat, pose la barre ; en combat, seulement les nombres et les recharges.
function UI:Update()
	if not module then return end
	counts = self:ReadBags()
	if testing then return end
	if InCombatLockdown() then
		dirty = true
		for _, b in ipairs(buttons) do
			if b:IsShown() then paintCount(b) end
		end
		return
	end
	dirty = false
	for _, id in ipairs(pendingRemove) do self:Remove(db(), id) end
	pendingRemove = {}
	if not on() then
		shown = {}
		if bar then
			layout({})
			bar:Hide()
		end
		return
	end
	shown = self:Sync(db(), counts)
	if #shown == 0 then
		if bar then
			layout({})
			bar:Hide()
		end
		return
	end
	if not bar then build() end
	layout(shown)
	bar:Show()
end

function UI:Cooldowns()
	for _, b in ipairs(buttons) do
		if b:IsShown() then paintCooldown(b) end
	end
end

-- Juste avant le combat : cachée si le réglage le demande (le jeu permet encore de toucher aux boutons).
function UI:CombatStart()
	if bar and not InCombatLockdown() and module and db().consoCombatHide then
		bar:Hide()
		dirty = true
	end
end

function UI:CombatEnd()
	self:Update()
end

-- Mode test du mode édition : la barre montre des exemples, rien ne s'utilise.
function UI:Test(on_)
	if InCombatLockdown() then return end
	if not bar then build() end
	testing = on_ and true or false
	if testing then
		layout(EXAMPLES)
		bar:Show()
	else
		self:Update()
	end
end

function UI:Stop()
	shown, testing = {}, false
	if bar and not InCombatLockdown() then
		layout({})
		bar:Hide()
	end
	if reo then reo:Hide() end
end

---------------------------------------------------------------------------
-- Onglet « Consommables » de Rangement : réglages, retirés de la barre
---------------------------------------------------------------------------
local ROWS, ROW_H, RX = 10, 32, 380 -- RX : début de la colonne des retirés

local function check(parent, y, label, tip, key, default)
	local c = Widgets:Check(parent, function(checked)
		db()[key] = checked
		UI:Update()
	end)
	c:SetPoint("TOPLEFT", 0, y)
	c.key, c.default = key, default
	c.text = Widgets:Text(parent, "text", "text", label)
	c.text:SetPoint("LEFT", c, "RIGHT", 8, 0)
	c:HookScript("OnEnter", function(self) Widgets:ShowTooltip(self, label, tip) end)
	c:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	return c
end

local function link(parent, text, fn)
	local b = CreateFrame("Button", nil, parent)
	b.text = Widgets:Text(b, "text", "accent", text)
	b.text:SetPoint("LEFT")
	b:SetSize(math.max(1, math.ceil(b.text:GetStringWidth())), 18)
	b:SetScript("OnClick", fn)
	b:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("white")) end)
	b:SetScript("OnLeave", function(self) self.text:SetTextColor(T:RGB("accent")) end)
	return b
end

-- Ligne i des retirés, créée au besoin (plus de lignes quand la fenêtre est allongée, 0.7.190).
local function removedRow(i)
	if v.rows[i] then return v.rows[i] end
	local r = CreateFrame("Frame", nil, v)
	r:SetHeight(ROW_H)
	r:SetPoint("TOPLEFT", RX, -40 - (i - 1) * ROW_H)
	r:SetPoint("RIGHT", v, "RIGHT", 0, 0)
	r.icon = Widgets:GrungeIcon(r, 22)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 32, 0)
	r.back = link(r, L.REP_CONSO_RESTORE, function(self)
		local id = self:GetParent().id
		if id then
			UI:Restore(db(), id)
			UI:Update()
			UI:Refresh()
		end
	end)
	r.back:SetPoint("RIGHT", 0, 0)
	v.rows[i] = r
	return r
end

function UI:Build(root)
	v = CreateFrame("Frame", nil, root)
	v:SetPoint("TOPLEFT", 0, -30)
	v:SetPoint("BOTTOMRIGHT")
	v.parent = root
	root.conso = v
	v.offset = 0
	v.checks = {
		check(v, -20, L.REP_CONSO_SHOW, L.REP_CONSO_SHOW_TIP, "consoShow", true),
		check(v, -52, L.REP_CONSO_AUTO, L.REP_CONSO_AUTO_TIP, "consoAuto", true),
		check(v, -84, L.REP_CONSO_HIDE, L.REP_CONSO_HIDE_TIP, "consoCombatHide", false),
	}
	v.head = Widgets:Label(v, "")
	v.head:SetPoint("TOPLEFT", RX, -14)
	local line = Widgets:Line(v, "line")
	line:SetPoint("TOPLEFT", RX, -32)
	line:SetPoint("TOPRIGHT", 0, -32)
	v.rows = {}
	v.empty = Widgets:Text(v, "text", "text3", L.REP_CONSO_NONE)
	v.empty:SetPoint("TOPLEFT", RX, -48)
	v.undo = link(v, L.REP_CONSO_UNDO, function()
		UI:Undo(db())
		UI:Update()
		UI:Refresh()
	end)
	v.all = link(v, L.REP_CONSO_ALL, function()
		UI:RestoreAll(db())
		UI:Update()
		UI:Refresh()
	end)
	v:EnableMouseWheel(true)
	v:SetScript("OnMouseWheel", function(_, delta)
		v.offset = math.max(0, v.offset - delta)
		UI:Refresh()
	end)
end

function UI:Refresh()
	if not (v and v:IsVisible() and module) then return end
	local d = db()
	for _, c in ipairs(v.checks) do
		local val = d[c.key]
		if val == nil then val = c.default end
		c:SetChecked(val and true or false)
	end
	local list = d.consoRemoved or {}
	v.head:SetText(L.REP_CONSO_REMOVED:format(#list))
	local rows = ROWS + Hydre.Window:ExtraRows(ROW_H)
	v.undo:SetPoint("TOPLEFT", RX, -48 - rows * ROW_H)
	v.all:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, -48 - rows * ROW_H)
	v.offset = math.max(0, math.min(v.offset, #list - rows))
	for i = 1, math.max(rows, #v.rows) do
		local r = removedRow(i)
		local id = i <= rows and list[#list - v.offset - i + 1] or nil -- le dernier retiré en haut
		r.id = id
		if id then
			r.icon:SetItem(itemIcon(id))
			r.name:SetText(itemName(id))
			r.name:SetTextColor(T:RGB("q" .. itemQuality(id)))
			r:Show()
		else
			r:Hide()
		end
	end
	v.empty:SetShown(#list == 0)
	v.undo:SetShown(#list > 0)
	v.all:SetShown(#list > 1)
end
