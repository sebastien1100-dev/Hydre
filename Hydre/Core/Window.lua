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
local wipe = _G.wipe

local W = {}
Hydre.Window = W

-- Dimensions (unités de l'interface, échelle 1)
local WIDTH, HEIGHT = 1100, 640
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
	b = Widgets:IconButton(W.frame, T.tex.gear, 16, "accent")
	b.hoverColor = "white"
	b.dot = b:CreateTexture(nil, "OVERLAY")
	b.dot:SetTexture(T.tex.dot)
	b.dot:SetSize(4, 4)
	b.dot:SetPoint("TOP", b, "BOTTOM", 0, 2)
	b.dot:SetVertexColor(T:RGB("accent"))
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
	item.dot:SetVertexColor(T:RGB("accent"))
	item:SetScript("OnClick", function(self) W:Select(self.key) end)
	item:SetScript("OnEnter", function(self)
		if self.key ~= W.current then self.text:SetTextColor(T:RGB("accent")) end -- survol : turquoise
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
			b:SetColor(active and "white" or "accent", "white")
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
		self.reloadBtn:SetColor("accent", "white")
	end
	self.reloadBadge:SetShown(self.reloadPending and not combat)
end

function W:SetReloadPending(pending)
	self.reloadPending = pending and true or false
	self:RefreshReloadIcon()
end

Hydre:On("PLAYER_REGEN_DISABLED", "Hydre.Window", function()
	-- encore permis ici : le verrouillage du combat commence juste après cet évènement
	if overlay then overlay:Hide() end
	W:RefreshReloadIcon(true)
end)

Hydre:On("PLAYER_REGEN_ENABLED", "Hydre.Window", function()
	W:RefreshReloadIcon()
	W:SyncReloadOverlay()
end)

Hydre:On("UI_SCALE_CHANGED", "Hydre.Window", function() W:SyncReloadOverlay() end)
Hydre:On("DISPLAY_SIZE_CHANGED", "Hydre.Window", function() W:SyncReloadOverlay() end)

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
function W:Scale()
	return (Hydre.db.settings.scale or 1) * W.SCALE_BASE
end

function W:ApplyScale()
	if not self.frame then return end
	self.frame:SetScale(self:Scale())
	self:SyncReloadOverlay()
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
		W:HideReloadOverlay()
	end)
	UISpecialFrames[#UISpecialFrames + 1] = "HydreWindow" -- Échap ferme

	-- fond et liseré
	local edge = f:CreateTexture(nil, "BACKGROUND", nil, -8)
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(T:RGB("line2"))
	local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))

	-- menu de gauche : logo, nom, rubriques, pied de page
	local side = Widgets:VLine(f, "line2")
	side:SetPoint("TOPLEFT", SIDE_W, 0)
	side:SetPoint("BOTTOMLEFT", SIDE_W, 0)

	local logo = f:CreateTexture(nil, "ARTWORK")
	T:SetLogo(logo, "logo64")
	logo:SetSize(26, 26)
	logo:SetPoint("TOPLEFT", SIDE_PAD, -23)
	local brand = Widgets:Text(f, "menu", "text", T:SmallCaps("Hydre"))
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
	host:SetPoint("BOTTOMRIGHT")
	self.pageHost = host

	-- coin haut droit : recharger, fermer
	local close = Widgets:IconButton(f, T.tex.close, 13, "accent")
	close.hoverColor = "white"
	close:SetPoint("TOPRIGHT", -5, -2)
	close:SetScript("OnClick", function() f:Hide() end)
	Widgets:SetTooltip(close, L.CLOSE, nil, "ANCHOR_BOTTOMLEFT")

	local reload = Widgets:IconButton(f, T.tex.reload, 13, "accent")
	reload.hoverColor = "white"
	reload:SetPoint("RIGHT", close, "LEFT", -4, 0)
	local badge = reload:CreateTexture(nil, "OVERLAY")
	badge:SetTexture(T.tex.dot)
	badge:SetSize(5, 5)
	badge:SetPoint("CENTER", reload.icon, "TOPRIGHT", 1, -1)
	badge:SetVertexColor(T:RGB("accent"))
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
	local edit = Widgets:IconButton(f, T.tex.move, 13, "accent")
	edit.hoverColor = "white"
	edit:SetPoint("RIGHT", reload, "LEFT", -4, 0)
	edit:SetScript("OnClick", function() Hydre.Edit:Enter() end)
	Widgets:SetTooltip(edit, L.SET_EDIT, L.SET_EDIT_DESC, "ANCHOR_BOTTOMLEFT")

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
