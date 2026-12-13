-- HydreUI : fenêtre de réglages (docs/maquette-ui-cadres-reglages.png) : menu de gauche (logo, « HYDRE UI »,
-- « Éléments », puis une rubrique par élément allumé qui a des réglages), titre et sous-titre de la rubrique,
-- coin haut droit (recharger, fermer). Même style que la fenêtre d'Hydre, sans rien lui emprunter.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local UISpecialFrames = _G.UISpecialFrames
local InCombatLockdown = _G.InCombatLockdown
local wipe = _G.wipe

local W = {}
UI.Window = W

-- Dimensions (unités de l'interface, échelle 1)
local WIDTH, HEIGHT = 1000, 600 -- 600 (0.6.1) : la rubrique « Cadres d'unité » dépassait en bas
local SIDE_W = 168      -- menu de gauche
local SIDE_PAD = 19     -- marge gauche du menu
local PAD = 31          -- marges gauche et droite du contenu
local TITLE_Y = 30      -- titre de la rubrique (haut)
local HOST_TOP = 88     -- haut du contenu de la rubrique
local MENU_TOP = 91     -- centre de la première rubrique
local MENU_STEP = 26    -- hauteur d'une rubrique
local GROUP_GAP = 26    -- d'un groupe à l'autre (trait estompé au milieu)
local SUB_STEP = 21     -- hauteur d'une sous-rubrique (en retrait sous son élément)
local SUB_INDENT = 12   -- retrait d'une sous-rubrique
local SCALE = 1.15      -- comme Hydre : à 1, les traits fins tombaient entre deux pixels

W.pages = {}            -- [clé] = { key, label, tooltip, title, subtitle, group, build, onShow, frame }
                        -- élément à sous-rubriques : subs = { pages } ; sous-rubrique : parent = clé de l'élément
W.current = nil
W.lastSub = {}          -- [clé de l'élément] = dernière sous-rubrique ouverte
W.drawer = {}           -- [clé de l'élément] = true : tiroir ouvert (ses sous-rubriques montrées dans le menu)

---------------------------------------------------------------------------
-- Rubriques : celles du noyau (W:AddPage), puis une par élément allumé qui a des réglages (el.page)
---------------------------------------------------------------------------
-- W:AddPage({ key, label, tooltip, title, subtitle, build = function(frame, page) end, onShow = ... })
-- icon = texture : la rubrique n'est pas dans la liste, mais en icône en bas du menu (Éléments, Réglages : comme
-- Modules et Réglages dans Hydre, demande du joueur 09/12/2026).
function W:AddPage(def)
	assert(def.key and def.label and def.build, "HydreUI.Window:AddPage : key, label, build")
	def.group = def.group or 0
	self.pages[def.key] = def
end

-- Liste du menu, dans l'ordre : rubriques du noyau, puis éléments (ordre de l'écran « Éléments »).
local function menuPages()
	local list = {}
	for _, p in pairs(W.pages) do
		if p.group == 0 and not p.icon then list[#list + 1] = p end
	end
	table.sort(list, function(a, b) return (a.order or 50) < (b.order or 50) end)
	for _, el in ipairs(UI.Elements:MenuList()) do
		local key = "el:" .. el.key
		local p = W.pages[key]
		if not p and el.pages then
			-- élément à sous-rubriques : il ouvre sa première (ou la dernière ouverte) ; titre = la sous-rubrique,
			-- sous-titre = « Élément · ce qu'elle règle »
			p = { key = key, group = 1, el = el, label = el.name or el.key, tooltip = el.desc, subs = {} }
			for _, sub in ipairs(el.pages) do
				local sp = {
					key = key .. ":" .. sub.key, parent = key, group = 1, el = el,
					label = sub.label, tooltip = sub.desc, title = sub.label,
					subtitle = (el.name or el.key) .. (sub.desc and ("  ·  " .. sub.desc) or ""),
					build = function(frame) sub.build(frame, el) end,
					onShow = sub.onShow and function(frame) sub.onShow(frame, el) end,
				}
				W.pages[sp.key] = sp
				p.subs[#p.subs + 1] = sp
			end
			-- éléments rangés sous celui-ci (parent) : une sous-rubrique chacun, même coupés (interrupteur en tête)
			for _, ch in ipairs(UI.Elements:Children(el.key)) do
				if ch.page then
					local label = ch.subLabel or ch.name or ch.key
					local sp = {
						key = key .. ":" .. ch.key, parent = key, group = 1, el = ch,
						label = label, tooltip = ch.desc, title = label,
						subtitle = (el.name or el.key) .. (ch.desc and ("  ·  " .. ch.desc) or ""),
						build = function(frame) ch.page.build(frame, ch) end,
						onShow = ch.page.onShow and function(frame) ch.page.onShow(frame, ch) end,
					}
					W.pages[sp.key] = sp
					p.subs[#p.subs + 1] = sp
				end
				-- ses autres sous-rubriques (extraPages), juste après
				for _, sub in ipairs(ch.extraPages or {}) do
					local sp = {
						key = key .. ":" .. ch.key .. ":" .. sub.key, parent = key, group = 1, el = ch,
						label = sub.label, tooltip = sub.desc, title = sub.label,
						subtitle = (el.name or el.key) .. (sub.desc and ("  ·  " .. sub.desc) or ""),
						build = function(frame) sub.build(frame, ch) end,
						onShow = sub.onShow and function(frame) sub.onShow(frame, ch) end,
					}
					W.pages[sp.key] = sp
					p.subs[#p.subs + 1] = sp
				end
			end
			W.pages[key] = p
		elseif not p then
			p = {
				key = key, group = 1, el = el,
				label = el.name or el.key, tooltip = el.desc,
				title = el.name or el.key, subtitle = el.desc,
				build = function(frame) el.page.build(frame, el) end,
				onShow = el.page.onShow and function(frame) el.page.onShow(frame, el) end,
			}
			W.pages[key] = p
		end
		list[#list + 1] = p
	end
	return list
end

-- Rubriques en icône en bas du menu, dans l'ordre (la dernière tout à droite).
local function iconPages()
	local list = {}
	for _, p in pairs(W.pages) do
		if p.icon then list[#list + 1] = p end
	end
	table.sort(list, function(a, b) return (a.order or 50) < (b.order or 50) end)
	return list
end

local function inMenu(key)
	local p = W.pages[key]
	if p and p.icon then return true end
	if p and p.parent then key = p.parent end
	for _, p in ipairs(menuPages()) do
		if p.key == key then return true end
	end
	return false
end

-- Tiroir (0.9.7, demande du joueur) : clic sur un élément à sous-rubriques : l'ouvre (et sa dernière sous-rubrique,
-- si une autre rubrique est ouverte) ou le ferme (la rubrique ouverte reste).
function W:ToggleDrawer(key)
	if self.drawer[key] then
		self.drawer[key] = false
		self:BuildMenu()
		return
	end
	self.drawer[key] = true
	local cur = self.current and self.pages[self.current]
	if cur and cur.parent == key then
		self:BuildMenu()
	else
		self:Select(key)
	end
end

function W:Select(key)
	local page = key and self.pages[key]
	if not page then return end
	if page.subs then -- élément à sous-rubriques : la dernière ouverte, sinon la première
		local sub = self.lastSub[key] and self.pages[self.lastSub[key]] or page.subs[1]
		if sub then return self:Select(sub.key) end
		return
	end
	if page.parent then
		self.lastSub[page.parent] = key
		self.drawer[page.parent] = true -- sous-rubrique ouverte : son tiroir aussi
	end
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
	self.title:SetText(page.title or page.label)
	self.subtitle:SetText(page.subtitle or "")
	if page.onShow then page.onShow(page.frame, page) end
	self:BuildMenu() -- sous-rubriques montrées sous l'élément ouvert
end

---------------------------------------------------------------------------
-- Menu de gauche
---------------------------------------------------------------------------
local itemPool, linePool, iconPool = {}, {}, {}

-- Icône en bas du menu : turquoise, blanche au survol ; rubrique ouverte : blanche avec le point turquoise dessous.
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
	item.text = Widgets:Text(item, "menu", "text2")
	item.text:SetPoint("LEFT")
	item.dot = item:CreateTexture(nil, "OVERLAY")
	item.dot:SetTexture(T.tex.dot)
	item.dot:SetSize(4, 4)
	item.dot:SetPoint("LEFT", item.text, "RIGHT", 8, 0)
	item.dot:SetVertexColor(T:RGB("accent"))
	-- tiroir : « + » fermé, « – » ouvert, à droite de l'élément
	item.mark = Widgets:Text(item, "menu", "text3")
	item.mark:SetPoint("RIGHT", -4, 0)
	item:SetScript("OnClick", function(self)
		local p = W.pages[self.key]
		if p and p.subs then W:ToggleDrawer(self.key) else W:Select(self.key) end
	end)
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
	if not self.frame then return end
	for _, it in ipairs(itemPool) do it:Hide() end
	for _, ln in ipairs(linePool) do ln:Hide() end
	for _, b in ipairs(iconPool) do b:Hide() end
	-- icônes en bas à droite du menu, de droite à gauche (la dernière rubrique tout à droite)
	local icons, x = iconPages(), -8
	for i = #icons, 1, -1 do
		local b = menuIcon(i)
		b.key = icons[i].key
		b.icon:SetTexture(icons[i].icon)
		b:ClearAllPoints()
		b:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMLEFT", SIDE_W + x, 17)
		b:Show()
		x = x - (b:GetWidth() + 4)
	end
	local y, n, nLines, lastGroup = MENU_TOP, 0, 0, nil
	for _, page in ipairs(menuPages()) do
		if lastGroup and page.group ~= lastGroup then
			nLines = nLines + 1
			local line = groupLine(nLines)
			line:ClearAllPoints()
			line:SetPoint("LEFT", self.frame, "TOPLEFT", SIDE_PAD, -(y - MENU_STEP / 2 + GROUP_GAP / 2))
			line:Show()
			y = y + GROUP_GAP
		end
		lastGroup = page.group
		n = n + 1
		local item = menuItem(n)
		item.key = page.key
		T:Apply(item.text, "menu")
		item.text:SetText(page.label)
		item.mark:SetText(page.subs and (self.drawer[page.key] and "–" or "+") or "")
		item:ClearAllPoints()
		item:SetPoint("LEFT", self.frame, "TOPLEFT", SIDE_PAD, -y)
		item:SetSize(SIDE_W - SIDE_PAD - 8, MENU_STEP)
		item:Show()
		y = y + MENU_STEP
		-- sous-rubriques d'un tiroir ouvert : en retrait, plus petites
		if page.subs and self.drawer[page.key] then
			y = y - 4
			for _, sub in ipairs(page.subs) do
				n = n + 1
				local s = menuItem(n)
				s.key = sub.key
				T:Apply(s.text, "small")
				s.text:SetText(sub.label)
				s.mark:SetText("")
				s:ClearAllPoints()
				s:SetPoint("LEFT", self.frame, "TOPLEFT", SIDE_PAD + SUB_INDENT, -y)
				s:SetSize(SIDE_W - SIDE_PAD - SUB_INDENT - 8, SUB_STEP)
				s:Show()
				y = y + SUB_STEP
			end
			y = y + 8
		end
	end
	-- menu trop long (tiroir ouvert, beaucoup d'éléments) : la fenêtre s'allonge, les icônes du bas restent dessous
	-- (0.47.4 : « Suivi des quêtes » passait sur les icônes)
	self.frame:SetHeight(math.max(HEIGHT, y + 44))
	self:RefreshMenu()
end

function W:RefreshMenu()
	for _, item in ipairs(itemPool) do
		if item:IsShown() then
			-- rubrique ouverte : blanche avec le point ; élément dont une sous-rubrique est ouverte : texte normal ;
			-- autres sous-rubriques : gris plus discret
			local active = item.key == self.current
			local p = self.pages[item.key]
			local cur = self.current and self.pages[self.current]
			local color = "text2"
			if active then
				color = "white"
			elseif p and p.subs and cur and cur.parent == p.key then
				color = "text"
			elseif p and p.parent then
				color = "text3"
			end
			item.text:SetTextColor(T:RGB(color))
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

-- Un élément a été allumé ou coupé (Core/Elements.lua) : menu, rubrique ouverte, point « /reload ».
function W:ElementsChanged()
	if not self.frame then return end
	self:BuildMenu()
	self:RefreshReloadIcon()
	if self.current and not inMenu(self.current) and self.frame:IsShown() then
		self:Select("elements") -- la rubrique de l'élément coupé disparaît du menu
	else
		local p = self.current and self.pages[self.current]
		if p and p.onShow and p.frame and p.frame:IsShown() then p.onShow(p.frame, p) end
	end
end

---------------------------------------------------------------------------
-- Bouton /reload protégé : ReloadUI() est interdit aux addons ; un bouton protégé (macro /reload) est posé sur
-- l'écran aux coordonnées de l'icône, hors combat, et caché pendant tout combat (pas accroché à la fenêtre, qui
-- doit pouvoir s'ouvrir et se fermer en combat).
---------------------------------------------------------------------------
local overlay

local function createOverlay()
	if overlay or InCombatLockdown() then return end
	overlay = CreateFrame("Button", "HydreUIReloadButton", UIParent, "SecureActionButtonTemplate")
	overlay:SetFrameStrata("DIALOG")
	overlay:RegisterForClicks("AnyUp", "AnyDown")
	overlay:SetAttribute("type", "macro")
	overlay:SetAttribute("macrotext", "/reload")
	overlay:SetScript("OnEnter", function(self)
		W.reloadBtn:Refresh(true)
		Widgets:ShowTooltip(self, L.RELOAD_TITLE, UI.Elements:AnyPending() and L.RELOAD_PENDING or L.RELOAD_TEXT,
			"ANCHOR_BOTTOMLEFT")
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
	if not x then
		overlay:Hide()
		return
	end
	local s = btn:GetEffectiveScale() / UIParent:GetEffectiveScale()
	overlay:ClearAllPoints()
	overlay:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * s, y * s)
	overlay:SetSize(btn:GetWidth() * s, btn:GetHeight() * s)
	overlay:Show()
end

-- Icône recharger : turquoise (blanche au survol), grisée en combat ; un point turquoise quand un élément coupé
-- attend un /reload. inCombat : forcé pendant PLAYER_REGEN_DISABLED, où InCombatLockdown() répond encore false.
function W:RefreshReloadIcon(inCombat)
	if not self.reloadBtn then return end
	local combat = inCombat or InCombatLockdown()
	if combat then
		self.reloadBtn:SetColor("label", "label")
		if self.editBtn then self.editBtn:SetColor("label", "label") end
	else
		self.reloadBtn:SetColor("accent", "white")
		if self.editBtn then self.editBtn:SetColor("accent", "white") end
	end
	self.reloadBadge:SetShown(UI.Elements:AnyPending() and not combat)
end

UI:On("PLAYER_REGEN_DISABLED", "HydreUI.Window", function()
	if overlay then overlay:Hide() end -- encore permis ici : le verrouillage commence juste après
	W:RefreshReloadIcon(true)
end)

UI:On("PLAYER_REGEN_ENABLED", "HydreUI.Window", function()
	W:RefreshReloadIcon()
	W:SyncReloadOverlay()
end)

UI:On("UI_SCALE_CHANGED", "HydreUI.Window", function() W:SyncReloadOverlay() end)
UI:On("DISPLAY_SIZE_CHANGED", "HydreUI.Window", function() W:SyncReloadOverlay() end)

---------------------------------------------------------------------------
-- Position (gardée dans HydreUIDB.window)
---------------------------------------------------------------------------
function W:SavePosition()
	local point, _, relPoint, x, y = self.frame:GetPoint(1)
	local pos = UI.db.window
	pos.point, pos.relPoint, pos.x, pos.y = point, relPoint, x, y
end

function W:RestorePosition()
	local f, pos = self.frame, UI.db.window
	f:ClearAllPoints()
	if pos.point then
		f:SetPoint(pos.point, UIParent, pos.relPoint or pos.point, pos.x or 0, pos.y or 0)
	else
		f:SetPoint("CENTER")
	end
end

function W:ResetPosition()
	wipe(UI.db.window)
	if self.frame then
		self:RestorePosition()
		self:SyncReloadOverlay()
	end
end

---------------------------------------------------------------------------
-- Construction (au premier affichage)
---------------------------------------------------------------------------
function W:Create()
	if self.frame then return end
	local f = CreateFrame("Frame", "HydreUIWindow", UIParent)
	self.frame = f
	f:Hide()
	f:SetSize(WIDTH, HEIGHT)
	f:SetScale(SCALE)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	if f.SetDontSavePosition then f:SetDontSavePosition(true) end
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(frame)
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
	end)
	f:SetScript("OnHide", function() W:HideReloadOverlay() end)
	UISpecialFrames[#UISpecialFrames + 1] = "HydreUIWindow" -- Échap ferme

	-- fond et liseré
	local edge = f:CreateTexture(nil, "BACKGROUND", nil, -8)
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(T:RGB("line2"))
	local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7)
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))

	-- menu de gauche : logo, « HYDRE UI » (UI en gris), rubriques
	local side = Widgets:VLine(f, "line2")
	side:SetPoint("TOPLEFT", SIDE_W, 0)
	side:SetPoint("BOTTOMLEFT", SIDE_W, 0)

	local logo = f:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(T.tex.logo)
	logo:SetVertexColor(T:RGB("accent"))
	logo:SetSize(26, 26)
	logo:SetPoint("TOPLEFT", SIDE_PAD, -23)
	local brand = Widgets:Text(f, "menu", "text", T:SmallCaps("Hydre"))
	brand:SetPoint("LEFT", logo, "RIGHT", 10, 0)
	local brandUI = Widgets:Text(f, "menu", "text2", T:SmallCaps("UI"))
	brandUI:SetPoint("LEFT", brand, "RIGHT", 8, 0)

	-- contenu : titre et sous-titre de la rubrique, puis la rubrique
	local main = CreateFrame("Frame", nil, f)
	main:SetPoint("TOPLEFT", SIDE_W + PAD, 0)
	main:SetPoint("BOTTOMRIGHT", -PAD, 0)
	self.title = Widgets:Text(main, "title", "text")
	self.title:SetPoint("TOPLEFT", 0, -TITLE_Y)
	self.subtitle = Widgets:Text(main, "small", "text2")
	self.subtitle:SetPoint("TOPLEFT", self.title, "BOTTOMLEFT", 0, -6)

	local host = CreateFrame("Frame", nil, main)
	host:SetPoint("TOPLEFT", 0, -HOST_TOP)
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
	-- hors combat, le bouton protégé posé dessus reçoit la souris ; en combat, l'icône grisée dit pourquoi
	reload:HookScript("OnEnter", function(btn)
		Widgets:ShowTooltip(btn, L.RELOAD_TITLE, InCombatLockdown() and L.RELOAD_COMBAT or L.RELOAD_TEXT,
			"ANCHOR_BOTTOMLEFT")
	end)
	reload:HookScript("OnLeave", function(btn) Widgets:HideTooltip(btn) end)
	self.reloadBtn = reload

	-- mode édition (0.10.0, docs/maquette-ui-mode-edition.png) : quatre flèches, avant recharger ; grisée en combat
	local edit = Widgets:IconButton(f, UI.Edit.tex.move, 13, "accent")
	edit.hoverColor = "white"
	edit:SetPoint("RIGHT", reload, "LEFT", -4, 0)
	edit:SetScript("OnClick", function() UI.Edit:Enter() end)
	edit:HookScript("OnEnter", function(btn)
		Widgets:ShowTooltip(btn, L.EDIT_TITLE, InCombatLockdown() and L.EDIT_COMBAT or L.EDIT_OPEN_TIP,
			"ANCHOR_BOTTOMLEFT")
	end)
	edit:HookScript("OnLeave", function(btn) Widgets:HideTooltip(btn) end)
	self.editBtn = edit

	self:RestorePosition()
	self:BuildMenu()
end

-- Ouvre la fenêtre sur une rubrique (clé du menu : « el:cadres:player »...), depuis le mode édition.
function W:Open(key)
	self:Create()
	self.frame:Show()
	self:BuildMenu()
	self:Select(key)
end

-- Ouvre la fenêtre sur la première rubrique du menu (« Éléments » s'il n'y en a pas), ou la ferme.
function W:Toggle()
	self:Create()
	local f = self.frame
	if f:IsShown() then
		f:Hide()
		return
	end
	f:Show()
	self:BuildMenu()
	local first = menuPages()[1]
	self:Select(first and first.key or "elements")
end
