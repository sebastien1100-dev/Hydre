-- Hydre : fenêtre principale, menu de gauche, bandeau du haut (vide : rempli par le module Personnages),
-- coin haut droit (recharger, fermer). Référence : docs/maquette-reference.png (échelle 2x).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local UISpecialFrames = _G.UISpecialFrames
local InCombatLockdown = _G.InCombatLockdown
local GetCursorPosition = _G.GetCursorPosition
local wipe = _G.wipe

local W = {}
Hydre.Window = W

-- Dimensions (unités de l'interface, échelle 1)
local WIDTH, HEIGHT = 1100, 640 -- HEIGHT : hauteur de départ, la plus petite (on peut l'allonger, 0.7.190)
local SIDE_W = 168      -- menu de gauche
local SIDE_PAD = 19     -- marge gauche du menu
local PAD = 31          -- marges gauche et droite du contenu
local HEADER_H = 93     -- bandeau du haut
local MENU_TOP = 91     -- centre de la première rubrique
local MENU_STEP = 26    -- hauteur d'une rubrique
local GROUP_GAP = 26    -- espace d'un groupe à l'autre (trait estompé au milieu)

W.pages = {}            -- [clé] = { key, label, tooltip, group, order, build, onShow }
W.current = nil

---------------------------------------------------------------------------
-- Pages (rubriques du menu)
---------------------------------------------------------------------------
-- W:AddPage({ key = "modules", label = "Modules", tooltip = "…", group = 100, order = 1,
--             build = function(frame, page) end, onShow = function(frame, page) end })
-- onResize(frame, page), facultatif : redessine la page quand la fenêtre change de hauteur (sinon onShow).
-- icon = texture : la rubrique n'est pas dans la liste, mais en icône en bas du menu, à droite du nombre de persos
-- (Modules, Réglages ; maquette docs/maquette-menu-icones.png).
function W:AddPage(def)
	assert(def.key and def.label and def.build, "Hydre.Window:AddPage : key, label, build")
	self.pages[def.key] = def
	if self.frame then self:BuildMenu() end
end

function W:RemovePage(key)
	local page = self.pages[key]
	if not page then return end
	if page.frame then page.frame:Hide() end
	self.pages[key] = nil
	if self.current == key then
		self.current = nil
		if self.frame and self.frame:IsShown() then self:Select(self:FirstPage()) end
	end
	if self.frame then self:BuildMenu() end
end

local function sortedPages()
	local list = {}
	for _, p in pairs(W.pages) do list[#list + 1] = p end
	table.sort(list, function(a, b)
		local ga, gb = a.group or 50, b.group or 50
		if ga ~= gb then return ga < gb end
		local oa, ob = a.order or 50, b.order or 50
		if oa ~= ob then return oa < ob end
		return a.key < b.key
	end)
	return list
end

-- Rubriques dans l'ordre du menu (/hydre captures).
function W:PageList()
	return sortedPages()
end

function W:FirstPage()
	local list = sortedPages()
	return list[1] and list[1].key
end

function W:Select(key)
	local page = key and self.pages[key]
	if not page then return end
	if self.current and self.current ~= key then
		local old = self.pages[self.current]
		if old and old.frame then old.frame:Hide() end
	end
	if not page.frame then
		page.frame = CreateFrame("Frame", nil, self.pageHost)
		page.frame:SetAllPoints()
		page.build(page.frame, page)
	end
	page.frame:Show()
	self.current = key
	if page.onShow then page.onShow(page.frame, page) end
	self:RefreshMenu()
end

---------------------------------------------------------------------------
-- Menu de gauche
---------------------------------------------------------------------------
local itemPool, linePool, iconPool = {}, {}, {}

-- Icône en bas du menu, comme recharger et fermer (coin haut droit) : turquoise, blanche au survol ; rubrique ouverte :
-- blanche avec le point turquoise dessous (comme une rubrique active du menu).
local function menuIcon(i)
	local b = iconPool[i]
	if b then return b end
	b = Widgets:IconButton(W.frame, T.tex.gear, 16, "pclass")
	b.hoverColor = "white"
	b.dot = b:CreateTexture(nil, "OVERLAY")
	b.dot:SetTexture(T.tex.dot)
	b.dot:SetSize(4, 4)
	b.dot:SetPoint("TOP", b, "BOTTOM", 0, 2)
	b.dot:SetVertexColor(T:RGB("pclass"))
	b:SetScript("OnClick", function(self) W:Select(self.key) end)
	b:HookScript("OnEnter", function(self)
		local p = W.pages[self.key]
		if p then Widgets:ShowTooltip(self, p.label, p.tooltip) end
	end)
	b:HookScript("OnLeave", function(self)
		W:RefreshMenu()
		Widgets:HideTooltip(self)
	end)
	iconPool[i] = b
	return b
end

local function menuItem(i)
	local item = itemPool[i]
	if item then return item end
	item = CreateFrame("Button", nil, W.frame)
	item:SetHeight(MENU_STEP)
	item.text = Widgets:Text(item, "menu", "text2")
	item.text:SetPoint("LEFT")
	item.dot = item:CreateTexture(nil, "OVERLAY")
	item.dot:SetTexture(T.tex.dot)
	item.dot:SetSize(4, 4)
	item.dot:SetPoint("LEFT", item.text, "RIGHT", 8, 0)
	item.dot:SetVertexColor(T:RGB("pclass"))
	item:SetScript("OnClick", function(self) W:Select(self.key) end)
	item:SetScript("OnEnter", function(self)
		if self.key ~= W.current then self.text:SetTextColor(T:RGB("pclass")) end -- survol : couleur de classe
		local p = W.pages[self.key]
		if p and p.tooltip then Widgets:ShowTooltip(self, p.label, p.tooltip) end
	end)
	item:SetScript("OnLeave", function(self)
		W:RefreshMenu()
		Widgets:HideTooltip(self)
	end)
	itemPool[i] = item
	return item
end

local function groupLine(i)
	local line = linePool[i]
	if not line then
		line = Widgets:FadedLine(W.frame, "line2")
		line:SetWidth(SIDE_W - SIDE_PAD * 2 - 4)
		linePool[i] = line
	end
	return line
end

function W:BuildMenu()
	for _, it in ipairs(itemPool) do it:Hide() end
	for _, ln in ipairs(linePool) do ln:Hide() end
	for _, b in ipairs(iconPool) do b:Hide() end
	local y, n, nLines, lastGroup = MENU_TOP, 0, 0, nil
	local icons = {}
	for _, page in ipairs(sortedPages()) do
		if page.icon then icons[#icons + 1] = page end
	end
	-- icônes en bas à droite du menu, de droite à gauche (la dernière rubrique tout à droite)
	local x = -(8)
	for i = #icons, 1, -1 do
		local b = menuIcon(i)
		b.key = icons[i].key
		b.icon:SetTexture(icons[i].icon)
		b:ClearAllPoints()
		b:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMLEFT", SIDE_W + x, 17)
		b:Show()
		x = x - (b:GetWidth() + 4)
	end
	for _, page in ipairs(sortedPages()) do
		if page.icon then break end -- les rubriques en icône sont rangées en dernier (groupe 100)
		local group = page.group or 50
		if lastGroup and group ~= lastGroup then
			nLines = nLines + 1
			local line = groupLine(nLines)
			line:ClearAllPoints()
			line:SetPoint("LEFT", self.frame, "TOPLEFT", SIDE_PAD, -(y - MENU_STEP / 2 + GROUP_GAP / 2))
			line:Show()
			y = y + GROUP_GAP
		end
		lastGroup = group
		n = n + 1
		local item = menuItem(n)
		item.key = page.key
		item.text:SetText(page.label)
		item:ClearAllPoints()
		item:SetPoint("LEFT", self.frame, "TOPLEFT", SIDE_PAD, -y)
		item:SetWidth(SIDE_W - SIDE_PAD - 8)
		item:Show()
		y = y + MENU_STEP
	end
	self:RefreshMenu()
end

function W:RefreshMenu()
	for _, item in ipairs(itemPool) do
		if item:IsShown() then
			local active = item.key == self.current
			item.text:SetTextColor(T:RGB(active and "white" or "text2"))
			item.dot:SetShown(active)
		end
	end
	for _, b in ipairs(iconPool) do
		if b:IsShown() then
			local active = b.key == self.current
			b:SetColor(active and "white" or "pclass", "white")
			b.dot:SetShown(active)
		end
	end
end

---------------------------------------------------------------------------
-- Bouton /reload protégé
-- Le jeu interdit ReloadUI() aux addons : un bouton protégé (macro /reload) est posé par-dessus l'icône.
-- Il n'est PAS accroché à la fenêtre (sinon la fenêtre ne pourrait plus s'ouvrir ni se fermer en combat) :
-- il est placé sur l'écran aux coordonnées de l'icône, hors combat, et caché pendant tout combat.
---------------------------------------------------------------------------
local overlay

local function createOverlay()
	if overlay or InCombatLockdown() then return end
	overlay = CreateFrame("Button", "HydreReloadButton", UIParent, "SecureActionButtonTemplate")
	overlay:SetFrameStrata("DIALOG")
	overlay:RegisterForClicks("AnyUp", "AnyDown")
	overlay:SetAttribute("type", "macro")
	overlay:SetAttribute("macrotext", "/reload")
	overlay:SetScript("OnEnter", function(self)
		W.reloadBtn:Refresh(true)
		Widgets:ShowTooltip(self, L.RELOAD_TITLE, W.reloadPending and L.RELOAD_PENDING or L.RELOAD_TEXT, "ANCHOR_BOTTOMLEFT")
	end)
	overlay:SetScript("OnLeave", function(self)
		W.reloadBtn:Refresh(false)
		Widgets:HideTooltip(self)
	end)
	overlay:Hide()
end

function W:HideReloadOverlay()
	if overlay and not InCombatLockdown() then overlay:Hide() end
end

function W:SyncReloadOverlay()
	if InCombatLockdown() then return end
	createOverlay()
	if not overlay then return end
	local btn = self.reloadBtn
	if not (self.frame and self.frame:IsShown() and btn and btn:IsVisible()) then
		overlay:Hide()
		return
	end
	local x, y = btn:GetCenter()
	if not x then overlay:Hide() return end
	local s = btn:GetEffectiveScale() / UIParent:GetEffectiveScale()
	overlay:ClearAllPoints()
	overlay:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * s, y * s)
	overlay:SetSize(btn:GetWidth() * s, btn:GetHeight() * s)
	overlay:Show()
end

-- Icône recharger : turquoise (blanche au survol), grisée en combat ; un point turquoise s'y ajoute quand un
-- changement attend un /reload.
-- inCombat : forcé à true pendant PLAYER_REGEN_DISABLED, où InCombatLockdown() répond encore false.
function W:RefreshReloadIcon(inCombat)
	if not self.reloadBtn then return end
	local combat = inCombat or InCombatLockdown()
	if combat then
		self.reloadBtn:SetColor("label", "label")
	else
		self.reloadBtn:SetColor("pclass", "white")
	end
	self.reloadBadge:SetShown(self.reloadPending and not combat)
end

function W:SetReloadPending(pending)
	self.reloadPending = pending and true or false
	self:RefreshReloadIcon()
end

Hydre:On("PLAYER_REGEN_DISABLED", "Hydre.Window", function()
	-- encore permis ici : le verrouillage du combat commence juste après cet évènement
	W:StopResize() -- avant de cacher le bouton : la fin du glissé le remet en place
	if overlay then overlay:Hide() end
	W:RefreshReloadIcon(true)
end)

Hydre:On("PLAYER_REGEN_ENABLED", "Hydre.Window", function()
	W:RefreshReloadIcon()
	W:SyncReloadOverlay()
end)

Hydre:On("UI_SCALE_CHANGED", "Hydre.Window", function() W:ApplyScale() end)
Hydre:On("DISPLAY_SIZE_CHANGED", "Hydre.Window", function() W:ApplyScale() end)

---------------------------------------------------------------------------
-- Position et échelle
---------------------------------------------------------------------------
function W:SavePosition()
	local point, _, relPoint, x, y = self.frame:GetPoint(1)
	local pos = Hydre.db.window
	pos.point, pos.relPoint, pos.x, pos.y = point, relPoint, x, y
end

function W:RestorePosition()
	local f, pos = self.frame, Hydre.db.window
	f:ClearAllPoints()
	if pos.point then
		f:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
	else
		f:SetPoint("CENTER")
	end
end

function W:ResetPosition()
	wipe(Hydre.db.window)
	if self.frame then
		self:RestorePosition()
		self:SyncReloadOverlay()
	end
end

-- Échelle réelle : le réglage « 100 % » vaut 115 % (à 100 %, les traits fins tombaient entre deux pixels et
-- les liserés des icônes paraissaient rognés ; demande du joueur, 0.7.49).
W.SCALE_BASE = 1.15
W.SCALE_MIN, W.SCALE_MAX, W.SCALE_STEP = 60, 140, 5 -- en %
W.HEIGHT_MIN = HEIGHT
W.height = HEIGHT -- hauteur appliquée (le réglage, ramené à ce que l'écran permet)

function W:Scale()
	return (Hydre.db.settings.scale or 1) * W.SCALE_BASE
end

-- Hauteur voulue » hauteur permise : en unités entières, jamais sous la hauteur de départ ni plus haute que l'écran.
function W:FitHeight(height, scale, screenH)
	local max = math.max(W.HEIGHT_MIN, math.floor(screenH / scale))
	local h = math.floor((height or W.HEIGHT_MIN) + 0.5)
	return math.max(W.HEIGHT_MIN, math.min(max, h))
end

-- Échelle pendant le glissé du coin : from = échelle au départ (1 = 100 %), d0 et d = distance de la souris au coin
-- haut gauche de la fenêtre (largeur + hauteur), au départ et maintenant ; room (facultatif) : l'échelle où la
-- fenêtre touche le bord de l'écran (au-delà, le jeu la repousserait et le coin haut gauche bougerait) ;
-- step : pas en % (5 par défaut ; tout petit pendant le glissé, pour suivre la souris sans à-coups).
function W:DragScale(from, d0, d, room, step)
	if not d0 or d0 <= 0 then return from end
	step = step or W.SCALE_STEP
	local max = W.SCALE_MAX
	if room then max = math.min(max, math.max(from * 100, math.floor(room * 100 / step) * step)) end
	local p = math.floor(from * 100 * d / d0 / step + 0.5) * step
	return math.max(W.SCALE_MIN, math.min(max, p)) / 100
end

-- Lignes de plus que dans la fenêtre à sa hauteur de départ (listes au nombre de lignes fixe).
function W:ExtraRows(rowH)
	return math.max(0, math.floor((self.height - HEIGHT) / rowH))
end

local drag -- glissé en cours : { kind, left, top (pixels), x, y (souris au départ), d0 (sa distance au coin haut
-- gauche), moved, s, scale, height, below (place sous le haut), room, wait (avant le prochain redessin), dirty }

-- Zone des pages à la hauteur de la fenêtre. Pendant un glissé, seulement à chaque redessin : la fenêtre suit la souris
-- à chaque image, son contenu (souvent lourd) se met à jour moins souvent.
local function fitHost()
	W.pageHost:SetHeight(W.height - HEADER_H)
end

-- room : hauteur libre (unités de l'écran), tout l'écran sinon.
local function applySize(room)
	local scale = W:Scale()
	W.height = W:FitHeight(Hydre.db.settings.height, scale, room or UIParent:GetHeight())
	W.frame:SetScale(scale)
	W.frame:SetHeight(W.height)
	if not drag then fitHost() end
end

-- Page ouverte redessinée à sa nouvelle hauteur (les listes calculent leurs lignes d'après la page).
-- page.onResize : à la place de onShow, quand celui-ci fait plus que redessiner.
local function redrawPage()
	fitHost()
	local page = W.current and W.pages[W.current]
	local fn = page and (page.onResize or page.onShow)
	if fn and page.frame and W.frame:IsShown() then fn(page.frame, page) end
end

function W:ApplyScale()
	if not self.frame then return end
	local before = self.height
	applySize()
	self:SyncReloadOverlay()
	if self.height ~= before then redrawPage() end
end

---------------------------------------------------------------------------
-- Taille à la souris (0.7.190) : le coin bas droit change l'échelle de tout, le bord du bas allonge la fenêtre (plus
-- de lignes dans les listes). Double-clic : taille de départ. Le coin haut gauche ne bouge pas pendant le glissé.
---------------------------------------------------------------------------
local function pin(d)
	local s = W.frame:GetEffectiveScale()
	W.frame:ClearAllPoints()
	W.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", d.left / s, d.top / s)
end

local function startDrag(kind)
	local f = W.frame
	local left, top = f:GetLeft(), f:GetTop()
	if drag or not left then return end
	if InCombatLockdown() and f:IsProtected() then return end
	local s = f:GetEffectiveScale()
	local x, y = GetCursorPosition()
	W:HideReloadOverlay()
	drag = { kind = kind, left = left * s, top = top * s, x = x, y = y, s = s,
		scale = Hydre.db.settings.scale or 1, height = W.height, wait = 0,
		d0 = (x - left * s) + (top * s - y) }
	-- place jusqu'aux bords droit et bas de l'écran : la fenêtre ne grandit pas au-delà
	local us = UIParent:GetEffectiveScale()
	drag.below = drag.top / us + 0.5 -- demi-unité de marge : arrondis, fenêtre aussi haute que l'écran
	drag.room = math.min((UIParent:GetWidth() - drag.left / us) / WIDTH, drag.below / W.height) / W.SCALE_BASE
	pin(drag)
end

local function setSize(d, scale, height)
	local st = Hydre.db.settings
	if scale == (st.scale or 1) and height == (st.height or HEIGHT) then return end
	st.scale, st.height = scale, height
	d.changed = true
	local before = W.height
	applySize(d.below)
	pin(d)
	if W.height ~= before then d.dirty = true end
end

-- Taille d'après la souris ; rien tant qu'elle n'a pas bougé (simple clic : la hauteur voulue peut être plus grande que
-- celle que l'écran permet, elle est gardée). step : pas de l'échelle.
local function follow(d, step)
	local x, y = GetCursorPosition()
	d.moved = d.moved or x ~= d.x or y ~= d.y
	if not d.moved then return end
	if d.kind == "scale" then
		setSize(d, W:DragScale(d.scale, d.d0, (x - d.left) + (d.top - y), d.room, step),
			Hydre.db.settings.height or HEIGHT)
	else
		local h = W:FitHeight(d.height + (d.y - y) / d.s, W:Scale(), d.below)
		if h ~= W.height then setSize(d, d.scale, h) end
	end
end

-- Fin du glissé : place notée par le centre, pour que le curseur « Échelle » des Réglages la garde au mieux.
function W:StopResize()
	local d, f = drag, self.frame
	if not d then return end
	follow(d, W.SCALE_STEP) -- échelle arrondie aux 5 % du réglage, une fois la souris relâchée
	drag = nil
	local s = f:GetEffectiveScale()
	local cx, cy = f:GetCenter()
	local ux, uy = UIParent:GetCenter()
	local us = UIParent:GetEffectiveScale()
	if cx and ux then
		f:ClearAllPoints()
		f:SetPoint("CENTER", UIParent, "CENTER", cx - ux * us / s, cy - uy * us / s)
		self:SavePosition()
	end
	self:SyncReloadOverlay()
	-- même sans changement de hauteur (le curseur « Échelle » des Réglages suit) ; une erreur de la page est signalée sans
	-- couper la suite (entrée en combat : le bouton recharger doit être caché)
	if d.changed then xpcall(redrawPage, _G.geterrorhandler()) end
end

local function onDragUpdate(d, elapsed)
	if not _G.IsMouseButtonDown("LeftButton") then W:StopResize() return end
	follow(d, 0.25)
	-- contenu redessiné pendant le glissé : 20 fois par seconde au plus, moins souvent si la page est longue à dessiner
	d.wait = d.wait - elapsed
	if d.dirty and d.wait <= 0 then
		local clock = _G.debugprofilestop
		local t0 = clock and clock() or 0
		d.dirty, d.wait = nil, 0.5 -- délai gardé si la page a une erreur
		redrawPage()
		local cost = clock and (clock() - t0) / 1000 or 0
		d.wait = math.max(0.05, math.min(0.5, cost * 10))
	end
end

local function makeGrip(f, kind, title, text)
	local g = CreateFrame("Button", nil, f)
	g:SetFrameLevel(f:GetFrameLevel() + 20) -- au-dessus de la page
	g.marks = {}
	function g:Tint(hover)
		for _, t in ipairs(self.marks) do
			t:SetVertexColor(T:RGB(hover and "white" or "text3"))
			t:SetAlpha(hover and 1 or 0.7)
		end
	end
	g:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then
			Widgets:HideTooltip(g)
			startDrag(kind)
		end
	end)
	g:SetScript("OnMouseUp", function() W:StopResize() end)
	g:SetScript("OnUpdate", function(_, elapsed)
		if drag and drag.kind == kind then onDragUpdate(drag, elapsed) end
	end)
	g:SetScript("OnDoubleClick", function()
		W:StopResize()
		startDrag(kind)
		if not drag then return end
		local st = Hydre.db.settings
		setSize(drag, kind == "scale" and 1 or (st.scale or 1), kind == "height" and HEIGHT or (st.height or HEIGHT))
		W:StopResize()
	end)
	g:SetScript("OnEnter", function(self)
		self:Tint(true)
		if not drag then Widgets:ShowTooltip(self, title, text, "ANCHOR_TOPLEFT") end
	end)
	g:SetScript("OnLeave", function(self)
		self:Tint(false)
		Widgets:HideTooltip(self)
	end)
	return g
end

local function createGrips(f)
	-- coin : six petits points en triangle
	local corner = makeGrip(f, "scale", L.GRIP_SCALE, L.GRIP_SCALE_TIP)
	corner:SetSize(20, 20)
	corner:SetPoint("BOTTOMRIGHT", -2, 2)
	for row = 0, 2 do
		for col = 0, 2 - row do
			local t = corner:CreateTexture(nil, "OVERLAY")
			t:SetTexture(T.tex.dot)
			t:SetSize(3, 3)
			t:SetPoint("BOTTOMRIGHT", -4 - col * 5, 4 + row * 5)
			corner.marks[#corner.marks + 1] = t
		end
	end
	corner:Tint(false)
	-- bord du bas : petit trait au milieu, zone de prise sur toute la largeur du contenu
	local edge = makeGrip(f, "height", L.GRIP_HEIGHT, L.GRIP_HEIGHT_TIP)
	edge:SetHeight(9)
	edge:SetPoint("BOTTOMLEFT", SIDE_W, -4)
	edge:SetPoint("BOTTOMRIGHT", -24, -4)
	local bar = edge:CreateTexture(nil, "OVERLAY")
	bar:SetTexture("Interface\\Buttons\\WHITE8X8")
	bar:SetSize(40, 2)
	bar:SetPoint("CENTER", 0, 1)
	edge.marks[1] = bar
	edge:Tint(false)
	W.grips = { corner, edge }
	W:RefreshGrips()
end

-- Fenêtre verrouillée (Réglages) : pas de poignées.
function W:RefreshGrips()
	for _, g in ipairs(self.grips or {}) do g:SetShown(not Hydre.db.settings.locked) end
end

---------------------------------------------------------------------------
-- Pied du menu : « 4 persos » (la version est sous le titre, en haut du menu)
---------------------------------------------------------------------------
function W:RefreshFooter()
	if not self.footer then return end
	local n = 0
	for _ in pairs(Hydre.db.chars or {}) do n = n + 1 end
	local text = n > 0 and (n == 1 and L.FOOTER_CHAR or L.FOOTER_CHARS):format(n) or ""
	self.footer:SetText(text)
end

Hydre:On("HYDRE_DATA_CHANGED", "Hydre.Window", function(_, part)
	if part == "forget" or part == "basics" then W:RefreshFooter() end
end)

-- Le bandeau du haut est fourni vide : un module le remplit (Personnages). Il est créé avec la fenêtre.
function W:GetHeader()
	self:Create()
	return self.header
end

---------------------------------------------------------------------------
-- Construction (au premier affichage)
---------------------------------------------------------------------------
function W:Create()
	if self.frame then return end
	local f = CreateFrame("Frame", "HydreWindow", UIParent)
	self.frame = f
	f:Hide()
	f:SetSize(WIDTH, HEIGHT)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	if f.SetDontSavePosition then f:SetDontSavePosition(true) end
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(frame)
		if Hydre.db.settings.locked then return end
		W:HideReloadOverlay()
		frame:StartMoving()
	end)
	f:SetScript("OnDragStop", function(frame)
		frame:StopMovingOrSizing()
		W:SavePosition()
		W:SyncReloadOverlay()
	end)
	f:SetScript("OnShow", function()
		W:RefreshReloadIcon()
		W:SyncReloadOverlay()
		W:RefreshFooter()
		Hydre:Fire("HYDRE_WINDOW_SHOWN") -- les modules remettent à jour le bandeau et leurs écrans
	end)
	f:SetScript("OnHide", function()
		W:StopResize()
		W:HideReloadOverlay()
	end)
	UISpecialFrames[#UISpecialFrames + 1] = "HydreWindow" -- Échap ferme

	Widgets:Parchment(f) -- vieux parchemin foncé, couleur de classe (0.7.121, docs/maquette-fenetre-principale-parchemin.png)

	-- menu de gauche : logo, nom, rubriques, pied de page
	local side = Widgets:VLine(f, "line2")
	side:SetPoint("TOPLEFT", SIDE_W, 0)
	side:SetPoint("BOTTOMLEFT", SIDE_W, 0)

	local logo = f:CreateTexture(nil, "ARTWORK")
	T:SetLogo(logo, "logo64", "pclass")
	logo:SetSize(26, 26)
	logo:SetPoint("TOPLEFT", SIDE_PAD, -23)
	local brand = Widgets:Text(f, "menu", "pclass", T:SmallCaps("Hydre"))
	brand:SetPoint("LEFT", logo, "RIGHT", 10, 0)
	local version = Widgets:Text(f, "label", "text3", T:Spaced("v" .. Hydre.version))
	version:SetPoint("TOPLEFT", brand, "BOTTOMLEFT", 0, -4)

	local footer = Widgets:Text(f, "small", "text2")
	footer:SetPoint("BOTTOMLEFT", SIDE_PAD, 24)
	self.footer = footer
	self:RefreshFooter()

	-- contenu : bandeau du haut puis la page choisie
	local main = CreateFrame("Frame", nil, f)
	main:SetPoint("TOPLEFT", SIDE_W + PAD, 0)
	main:SetPoint("BOTTOMRIGHT", -PAD, 0)

	local header = CreateFrame("Frame", "HydreHeader", main)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	header:SetHeight(HEADER_H)
	local headerLine = Widgets:Line(header, "line")
	headerLine:SetPoint("BOTTOMLEFT")
	headerLine:SetPoint("BOTTOMRIGHT")
	self.header = header -- rempli par le module Personnages

	local host = CreateFrame("Frame", nil, main)
	host:SetPoint("TOPLEFT", 0, -HEADER_H)
	host:SetPoint("TOPRIGHT", 0, -HEADER_H)
	host:SetHeight(HEIGHT - HEADER_H) -- suit la fenêtre (fitHost)
	self.pageHost = host

	-- coin haut droit : recharger, fermer
	local close = Widgets:IconButton(f, T.tex.close, 13, "pclass")
	close.hoverColor = "white"
	close:SetPoint("TOPRIGHT", -16, -7) -- loin du bord usé du parchemin (0.7.124)
	close:SetScript("OnClick", function() f:Hide() end)
	Widgets:SetTooltip(close, L.CLOSE, nil, "ANCHOR_BOTTOMLEFT")

	local reload = Widgets:IconButton(f, T.tex.reload, 13, "pclass")
	reload.hoverColor = "white"
	reload:SetPoint("RIGHT", close, "LEFT", -4, 0)
	local badge = reload:CreateTexture(nil, "OVERLAY")
	badge:SetTexture(T.tex.dot)
	badge:SetSize(5, 5)
	badge:SetPoint("CENTER", reload.icon, "TOPRIGHT", 1, -1)
	badge:SetVertexColor(T:RGB("pclass"))
	badge:Hide()
	self.reloadBadge = badge
	-- Hors combat, le bouton protégé posé dessus reçoit la souris et les clics ; en combat il est caché,
	-- l'icône (grisée) explique alors pourquoi elle ne répond pas.
	reload:HookScript("OnEnter", function(btn)
		Widgets:ShowTooltip(btn, L.RELOAD_TITLE, InCombatLockdown() and L.RELOAD_COMBAT or L.RELOAD_TEXT,
			"ANCHOR_BOTTOMLEFT")
	end)
	reload:HookScript("OnLeave", function(btn) Widgets:HideTooltip(btn) end)
	self.reloadBtn = reload

	-- mode édition (0.7.28) : à gauche de recharger
	local edit = Widgets:IconButton(f, T.tex.move, 13, "pclass")
	edit.hoverColor = "white"
	edit:SetPoint("RIGHT", reload, "LEFT", -4, 0)
	edit:SetScript("OnClick", function() Hydre.Edit:Enter() end)
	Widgets:SetTooltip(edit, L.SET_EDIT, L.SET_EDIT_DESC, "ANCHOR_BOTTOMLEFT")

	createGrips(f)
	self:ApplyScale()
	self:RestorePosition()
	self:BuildMenu()
end

function W:Toggle()
	self:Create()
	local f = self.frame
	if f:IsShown() then
		f:Hide()
		return
	end
	f:Show()
	-- à chaque ouverture (lancement du jeu, /reload, fenêtre fermée puis rouverte) : toujours la première rubrique
	-- (Personnages), jamais le dernier écran d'avant (demande du joueur, 0.7.15)
	self:Select(self:FirstPage())
end

function Hydre:ToggleWindow()
	W:Toggle()
end

-- Ouvre la fenêtre sur une rubrique (raccourci du micro-menu, 0.7.52) ; déjà ouverte sur elle : la ferme.
function Hydre:OpenPage(key)
	W:Create()
	local f = W.frame
	if f:IsShown() and W.current == key then
		f:Hide()
		return
	end
	if not W.pages[key] then return end
	f:Show()
	W:Select(key)
end
