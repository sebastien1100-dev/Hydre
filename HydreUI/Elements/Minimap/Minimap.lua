-- HydreUI · Minicarte (docs/maquette-ui-minicarte.png, A, validée le 10/12/2026) : carte carrée à la taille voulue,
-- nom de la zone au-dessus (sous-zone en petit), coordonnées en bas, boutons du jeu redessinés aux coins (suivi
-- toujours ; courrier et file d'attente seulement quand ils servent), boutons des addons rangés dans un tiroir qui
-- s'ouvre sous la carte, de sa largeur. Idées reprises de CœurUI (module Minicarte, projet du joueur), simplifiées.
-- Les boutons du jeu restent les leurs (clic, infobulle) : rendus invisibles, posés sous nos icônes.
-- Couper l'élément demande un /reload : la minicarte du jeu revient alors telle quelle.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent

local el
local function S() return el:Settings() end

local DEFAULT_POS = { "TOPRIGHT", -20, -46, "TOPRIGHT" } -- en haut à droite, le nom de la zone au-dessus
local BTN = 24        -- boutons des coins
local CELL, CGAP = 28, 6 -- tiroir : un bouton d'addon, l'écart
local PAD = 8         -- marge intérieure du tiroir

local issecret = _G.issecretvalue or function() return false end
local function known(v) return v ~= nil and not issecret(v) end

local built = false
local holder, zone, coords, drawerButton, drawer
local corners = {}    -- suivi, courrier, file : nos cases
local hiddenParent

---------------------------------------------------------------------------
-- Cadres du jeu : cachés, ou gardés accrochés à un de nos cadres (crochets seulement, rien de réécrit)
---------------------------------------------------------------------------
local function hide(obj)
	if not obj then return end
	if obj.GetObjectType and obj:GetObjectType() == "Texture" then
		obj:SetAlpha(0)
		return
	end
	hiddenParent = hiddenParent or CreateFrame("Frame")
	hiddenParent:Hide()
	obj:SetParent(hiddenParent)
	_G.hooksecurefunc(obj, "SetParent", function(self, parent)
		if parent ~= hiddenParent and el.on then self:SetParent(hiddenParent) end
	end)
end

-- Le jeu replace parfois ses cadres (mise en page de la minicarte) : on les remet sur les nôtres.
local function pin(frame, target, place)
	if not frame then return end
	local busy = false
	local function apply()
		if busy then return end
		busy = true
		if frame:GetParent() ~= target then frame:SetParent(target) end
		frame:ClearAllPoints()
		place(frame, target)
		frame:SetFrameLevel(target:GetFrameLevel() + 2)
		busy = false
	end
	_G.hooksecurefunc(frame, "SetPoint", function() if el.on and not busy then apply() end end)
	_G.hooksecurefunc(frame, "SetParent", function() if el.on and not busy then apply() end end)
	apply()
end

-- Bouton du jeu rendu invisible (il garde ses clics et son infobulle) : notre icône dessous le remplace.
local function ghost(frame)
	if not frame then return end
	frame:SetAlpha(0)
	_G.hooksecurefunc(frame, "SetAlpha", function(self, a)
		if a ~= 0 and el.on then self:SetAlpha(0) end
	end)
end

---------------------------------------------------------------------------
-- Une case de coin : fond sombre, liseré fin, icône fine (blanche au survol), pastille facultative
---------------------------------------------------------------------------
local function corner(key, texture, color)
	local f = CreateFrame("Frame", nil, holder)
	f:SetSize(BTN, BTN)
	f:SetFrameLevel(_G.Minimap:GetFrameLevel() + 10)
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	f.bg:SetColorTexture(0.067, 0.071, 0.078, 0.92)
	Widgets:Border(f, "line2")
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetTexture(texture)
	f.icon:SetSize(BTN - 10, BTN - 10)
	f.icon:SetPoint("CENTER")
	f.color = color or "text"
	f.icon:SetVertexColor(T:RGB(f.color))
	corners[key] = f
	return f
end

local function hover(f, on)
	f.icon:SetVertexColor(T:RGB(on and "white" or f.color))
	f:SetBorderColor(on and "label" or "line2")
end

-- La case suit le bouton du jeu : montrée seulement quand lui l'est
local function follow(f, frame)
	local function sync() f:SetShown(frame:IsShown()) end
	frame:HookScript("OnShow", sync)
	frame:HookScript("OnHide", sync)
	frame:HookScript("OnEnter", function() hover(f, true) end)
	frame:HookScript("OnLeave", function() hover(f, false) end)
	sync()
end

local function centerOn(frame, target) frame:SetPoint("CENTER", target, "CENTER") end

local function buildCorners()
	local cluster = _G.MinimapCluster
	-- suivi : toujours (clic : le menu de suivi du jeu)
	local track = corner("track", T.tex.track)
	local game = cluster and cluster.Tracking
	if game then
		pin(game, track, centerOn)
		ghost(game)
		local b = game.Button or game
		b:HookScript("OnEnter", function() hover(track, true) end)
		b:HookScript("OnLeave", function() hover(track, false) end)
	end
	-- courrier : seulement avec du courrier en attente (survol : les expéditeurs, infobulle du jeu) ; pastille
	local mail = corner("mail", T.tex.mail)
	mail.dot = mail:CreateTexture(nil, "OVERLAY")
	mail.dot:SetTexture(T.tex.dot)
	mail.dot:SetSize(7, 7)
	mail.dot:SetPoint("CENTER", mail, "TOPRIGHT", -2, -2)
	mail.dot:SetVertexColor(T:RGB("accent"))
	local indicator = cluster and cluster.IndicatorFrame
	local mailFrame = indicator and indicator.MailFrame
	if mailFrame then
		-- tout le cadre des indicateurs suit (le jeu le réarrange à chaque courrier)
		pin(indicator, mail, centerOn)
		ghost(indicator)
		follow(mail, mailFrame)
	else
		mail:Hide()
	end
	-- file d'attente : seulement en file (clic : l'état de la file, celui du jeu)
	local queue = corner("queue", T.tex.eye, "accent")
	local eye = _G.QueueStatusButton
	if eye then
		pin(eye, queue, function(f, t)
			f:SetScale(BTN / math.max(1, f:GetWidth()))
			f:SetPoint("CENTER", t, "CENTER")
		end)
		ghost(eye)
		follow(queue, eye)
	else
		queue:Hide()
	end
	-- difficulté de l'instance : petite bannière du jeu en haut de la carte (seulement en instance)
	pin(cluster and cluster.InstanceDifficulty, holder, function(f, t) f:SetPoint("TOP", t, "TOP", 0, -2) end)
end

---------------------------------------------------------------------------
-- Tiroir : les boutons des addons, dans une grille sous la carte, de sa largeur (demande du joueur)
---------------------------------------------------------------------------
local collected, origins = {}, {}

local IGNORE = {
	MinimapZoomIn = true, MinimapZoomOut = true, MiniMapTrackingButton = true, MinimapBackdrop = true,
	GameTimeFrame = true, TimeManagerClockButton = true, ExpansionLandingPageMinimapButton = true,
	QueueStatusButton = true, MinimapCluster = true,
}

-- Bouton d'addon posé sur la carte ? (LibDBIcon, ou bouton nommé « ...Minimap... » qui n'est pas au jeu)
local function isAddonButton(f)
	if f == drawer or f == drawerButton or f.hydreUI then return false end
	if f.IsForbidden and f:IsForbidden() then return false end
	local name = f.GetName and f:GetName()
	if not known(name) or not name or IGNORE[name] then return false end
	if name:find("^LibDBIcon10_") then return true end
	if name:find("^HydreUI") then return false end
	return f:GetObjectType() == "Button" and name:lower():find("minimap") ~= nil
end

-- Image d'un bouton d'addon : son champ icon, sinon sa texture normale, sinon sa plus grande image (ni anneau ni fond)
local DECOR = { [136430] = true, [136467] = true } -- MiniMap-TrackingBorder, UI-Minimap-Background
local function decorative(tex)
	if tex:GetDrawLayer() == "HIGHLIGHT" then return true end
	local file = tex:GetTexture()
	if file == nil then return true end
	if type(file) == "number" then return DECOR[file] or false end
	local s = tostring(file):lower()
	return s:find("border") ~= nil or s:find("background") ~= nil or s:find("highlight") ~= nil
end

local function findIcon(b)
	for _, key in ipairs({ "icon", "Icon" }) do
		local t = rawget(b, key)
		if type(t) == "table" and t.GetObjectType and t:GetObjectType() == "Texture" then return t end
	end
	local normal = b.GetNormalTexture and b:GetNormalTexture()
	if normal and not decorative(normal) then return normal end
	local best, score = nil, 0
	for _, r in ipairs({ b:GetRegions() }) do
		if r:GetObjectType() == "Texture" and not decorative(r) then
			local w, h = r:GetSize()
			local sc = w * h * (r:GetDrawLayer() == "ARTWORK" and 100 or 1)
			if sc > score then best, score = r, sc end
		end
	end
	return best
end

local function copyIcon(b)
	local tile, src = b.hydreTile, b.hydreSource
	if not tile or not src then return end
	local atlas = src.GetAtlas and src:GetAtlas()
	if type(atlas) == "string" and atlas ~= "" then
		tile.icon:SetAtlas(atlas)
	else
		tile.icon:SetTexture(src:GetTexture())
		tile.icon:SetTexCoord(src:GetTexCoord())
	end
	tile.icon:SetVertexColor(src:GetVertexColor())
end

-- Une case du tiroir : carré net, liseré gris (clair au survol), copie de l'image de l'addon ; le bouton de
-- l'addon, invisible, reste posé dessus (son clic, son infobulle).
local function tileFor(b)
	local tile = CreateFrame("Frame", nil, drawer)
	tile:SetSize(CELL, CELL)
	local mask = tile:CreateMaskTexture()
	mask:SetTexture(T.tex.iconMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints()
	tile.edge = tile:CreateTexture(nil, "BACKGROUND")
	tile.edge:SetAllPoints()
	tile.edge:SetColorTexture(T:RGB("line2"))
	tile.edge:AddMaskTexture(mask)
	local inner = tile:CreateMaskTexture()
	inner:SetTexture(T.tex.iconMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	inner:SetPoint("TOPLEFT", 1, -1)
	inner:SetPoint("BOTTOMRIGHT", -1, 1)
	local bg = tile:CreateTexture(nil, "BACKGROUND", nil, 1)
	bg:SetAllPoints(inner)
	bg:SetColorTexture(T:RGB("tile"))
	bg:AddMaskTexture(inner)
	tile.icon = tile:CreateTexture(nil, "ARTWORK")
	tile.icon:SetPoint("TOPLEFT", 3, -3)
	tile.icon:SetPoint("BOTTOMRIGHT", -3, 3)
	tile.icon:AddMaskTexture(inner)
	return tile
end

-- Collé sous la carte, à gauche de son bouton (à sa place sous la carte, à droite) : de la largeur de la carte,
-- moins celle du bouton ; bouton déplacé ailleurs : toute la largeur.
local function placeDrawer()
	local saved = S().parts and S().parts.drawer
	drawer:ClearAllPoints()
	if drawerButton:IsShown() and not saved then
		drawer:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -6)
		drawer:SetPoint("TOPRIGHT", drawerButton, "TOPLEFT", -4, 0)
	else
		drawer:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -6)
		drawer:SetPoint("TOPRIGHT", holder, "BOTTOMRIGHT", 0, -6)
	end
end

local function layoutDrawer()
	placeDrawer()
	local w = holder:GetWidth()
	if drawerButton:IsShown() and not (S().parts and S().parts.drawer) then w = w - BTN - 4 end
	local per = math.max(1, math.floor((w - 2 * PAD + CGAP) / (CELL + CGAP)))
	local shown = {}
	for _, b in ipairs(collected) do
		local on = b:IsShown()
		b.hydreTile:SetShown(on)
		if on then shown[#shown + 1] = b end
	end
	local n = #shown
	local rows = math.max(1, math.ceil(n / per))
	drawer:SetHeight(rows * (CELL + CGAP) - CGAP + 2 * PAD)
	local x0 = (w - (math.min(per, math.max(n, 1)) * (CELL + CGAP) - CGAP)) / 2 -- grille centrée
	for i, b in ipairs(shown) do
		local col, row = (i - 1) % per, math.floor((i - 1) / per)
		b.hydreTile:ClearAllPoints()
		b.hydreTile:SetPoint("TOPLEFT", drawer, "TOPLEFT", x0 + col * (CELL + CGAP), -PAD - row * (CELL + CGAP))
		b.hydreApply()
	end
	drawer.empty:SetShown(n == 0)
end

local function collect(b)
	if origins[b] then return end
	origins[b] = true
	collected[#collected + 1] = b
	if b.RegisterForDrag then b:RegisterForDrag() end -- il vit dans le tiroir : plus de glisser autour de la carte
	b.hydreTile = tileFor(b)
	b.hydreSource = findIcon(b)
	copyIcon(b)
	if b.hydreSource then -- l'addon change son image : la copie suit
		for _, m in ipairs({ "SetTexture", "SetAtlas", "SetTexCoord", "SetVertexColor" }) do
			_G.hooksecurefunc(b.hydreSource, m, function() copyIcon(b) end)
		end
	end
	ghost(b)
	b:HookScript("OnEnter", function() b.hydreTile.edge:SetColorTexture(T:RGB("label")) end)
	b:HookScript("OnLeave", function() b.hydreTile.edge:SetColorTexture(T:RGB("line2")) end)
	b:HookScript("OnShow", function() if drawer:IsShown() then layoutDrawer() end end)
	b:HookScript("OnHide", function() if drawer:IsShown() then layoutDrawer() end end)
	local busy = false
	b.hydreApply = function()
		if busy then return end
		busy = true
		if b:GetParent() ~= drawer then b:SetParent(drawer) end
		b:SetScale(1)
		b:SetSize(CELL, CELL) -- invisible, à la taille de la case : c'est lui qui reçoit la souris
		b:ClearAllPoints()
		b:SetPoint("CENTER", b.hydreTile, "CENTER")
		b:SetFrameLevel(drawer:GetFrameLevel() + 3)
		busy = false
	end
	_G.hooksecurefunc(b, "SetPoint", function() if el.on and not busy then b.hydreApply() end end)
	_G.hooksecurefunc(b, "SetParent", function() if el.on and not busy then b.hydreApply() end end)
	b.hydreApply()
end

local function scan()
	if not built or S().drawer == false then return end
	for _, parent in ipairs({ _G.Minimap, _G.MinimapBackdrop, _G.MinimapCluster }) do
		if parent then
			for _, child in ipairs({ parent:GetChildren() }) do
				if isAddonButton(child) then pcall(collect, child) end
			end
		end
	end
	if drawer:IsShown() then layoutDrawer() end
end

local function toggleDrawer(show)
	if show == nil then show = not drawer:IsShown() end
	if show then
		scan()
		layoutDrawer()
	end
	drawer:SetShown(show)
	drawerButton.color = show and "accent" or "text"
	hover(drawerButton, drawerButton:IsMouseOver())
end

local function buildDrawer()
	drawerButton = CreateFrame("Button", "HydreUIMinimapDrawer", holder)
	drawerButton.hydreUI = true
	drawerButton:SetSize(BTN, BTN)
	drawerButton.bg = drawerButton:CreateTexture(nil, "BACKGROUND")
	drawerButton.bg:SetAllPoints()
	drawerButton.bg:SetColorTexture(0.067, 0.071, 0.078, 0.92)
	Widgets:Border(drawerButton, "line2")
	drawerButton.icon = drawerButton:CreateTexture(nil, "ARTWORK")
	drawerButton.icon:SetTexture(T.tex.drawer)
	drawerButton.icon:SetSize(BTN - 10, BTN - 10)
	drawerButton.icon:SetPoint("CENTER")
	drawerButton.color = "text"
	drawerButton.icon:SetVertexColor(T:RGB("text"))
	drawerButton:RegisterForClicks("LeftButtonUp")
	drawerButton:SetScript("OnClick", function() toggleDrawer() end)
	drawerButton:SetScript("OnEnter", function(self) hover(self, true) end) -- sans infobulle (demande du joueur)
	drawerButton:SetScript("OnLeave", function(self) hover(self, false) end)

	drawer = CreateFrame("Frame", "HydreUIMinimapDrawerGrid", holder)
	drawer.hydreUI = true
	drawer:SetFrameStrata("MEDIUM")
	drawer:EnableMouse(true)
	local bg = drawer:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(drawer, "line2")
	drawer.empty = Widgets:Text(drawer, "small", "text2", L.MM_DRAWER_EMPTY)
	drawer.empty:SetPoint("CENTER")
	drawer:Hide()
end

---------------------------------------------------------------------------
-- Nom de la zone (couleur selon la zone, adoucie) et coordonnées
---------------------------------------------------------------------------
local ZONE_COLOR = { friendly = "gain", hostile = "loss", combat = "loss", arena = "loss", contested = "threat",
	sanctuary = "MAGE" }

local function updateZone()
	if not zone then return end
	local name = _G.GetZoneText and _G.GetZoneText()
	local sub = _G.GetSubZoneText and _G.GetSubZoneText()
	if not known(name) then name = "" end
	if not known(sub) or sub == name then sub = "" end
	local pvp = _G.C_PvP and _G.C_PvP.GetZonePVPInfo and _G.C_PvP.GetZonePVPInfo()
	zone.name:SetText(name)
	zone.name:SetTextColor(T:RGB(known(pvp) and ZONE_COLOR[pvp] or "text"))
	zone.sub:SetText(sub)
end

local function updateCoords()
	if not coords or not coords:IsShown() then return end
	local text
	local M = _G.C_Map
	local id = M and M.GetBestMapForUnit("player")
	if known(id) and id then
		local pos = M.GetPlayerMapPosition(id, "player")
		if pos then
			local x, y = pos:GetXY()
			if known(x) and known(y) and (x > 0 or y > 0) then text = ("%.1f · %.1f"):format(x * 100, y * 100) end
		end
	end
	coords.text:SetText(text or "")
	coords.veil:SetShown(text ~= nil) -- en donjon : rien
end

---------------------------------------------------------------------------
-- Construction et réglages
---------------------------------------------------------------------------
local function hideGamePieces()
	local cluster, map = _G.MinimapCluster, _G.Minimap
	if cluster then
		hide(cluster.BorderTop)
		hide(cluster.ZoneTextButton)
	end
	for _, k in ipairs({ "ZoomIn", "ZoomOut" }) do hide(map[k]) end -- boutons + et - du jeu
	hide(_G.MinimapZoomIn)
	hide(_G.MinimapZoomOut)
	hide(_G.MinimapCompassTexture)
	hide(_G.MinimapBorder)
	hide(_G.MinimapBorderTop)
	hide(_G.GameTimeFrame)          -- calendrier : pas voulu
	hide(_G.TimeManagerClockButton) -- heure : pas voulue
	hide(_G.ExpansionLandingPageMinimapButton)
	hide(_G.AddonCompartmentFrame)  -- menu des addons du jeu : leurs boutons sont dans le tiroir
end

-- Ce qui reste dans le cadre de la minicarte du jeu (à son ancienne place) : invisible et sans souris
local function cleanCluster()
	local cluster = _G.MinimapCluster
	if not cluster then return end
	for _, r in ipairs({ cluster:GetRegions() }) do r:SetAlpha(0) end
	for _, c in ipairs({ cluster:GetChildren() }) do
		if c ~= cluster.Selection and not (c.IsForbidden and c:IsForbidden()) then
			c:SetAlpha(0)
			if c.EnableMouse then c:EnableMouse(false) end
		end
	end
end

local function place()
	local p = S().pos or DEFAULT_POS
	holder:ClearAllPoints()
	holder:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
end

local function applySize()
	local map = _G.Minimap
	local s = S().size or 200
	holder:SetSize(s, s)
	map:SetSize(s, s)
	zone:SetWidth(s)
	map:SetMaskTexture(T.tex.plain) -- carré net, sans arrondi (demande du joueur)
	local hybrid = _G.HybridMinimap
	if hybrid and hybrid.CircleMask then pcall(hybrid.CircleMask.SetTexture, hybrid.CircleMask, T.tex.plain) end
	-- la carte du jeu se redessine en changeant de zoom
	local z = map:GetZoom()
	map:SetZoom(z > 0 and z - 1 or z + 1)
	map:SetZoom(z)
	if drawer and drawer:IsShown() then layoutDrawer() end
end

---------------------------------------------------------------------------
-- Éléments autour de la carte, chacun déplaçable au mode édition (demande du joueur) : son écart avec le coin bas
-- gauche de la carte est gardé (pos.parts[clé] = { x, y }) ; il suit la carte quand elle bouge. Sans écart : sa place
-- d'origine (point, point de la carte, x, y).
---------------------------------------------------------------------------
local PARTS = {
	{ key = "zone", name = "MM_ZONE", frame = function() return zone end, def = { "TOP", "TOP", 0, 0 } },
	{ key = "coords", name = "MM_COORDS", frame = function() return coords end, def = { "BOTTOM", "BOTTOM", 0, 6 } },
	{ key = "track", name = "MM_TRACK", frame = function() return corners.track end,
		def = { "TOPRIGHT", "TOPRIGHT", -4, -4 } },
	{ key = "mail", name = "MM_MAIL", frame = function() return corners.mail end, def = { "TOPLEFT", "TOPLEFT", 4, -4 },
		hidden = "MM_MAIL_WHEN" },
	{ key = "queue", name = "MM_QUEUE", frame = function() return corners.queue end,
		def = { "BOTTOMLEFT", "BOTTOMLEFT", 4, 4 }, hidden = "MM_QUEUE_WHEN" },
	{ key = "drawer", name = "MM_DRAWER", frame = function() return drawerButton end,
		def = { "TOPRIGHT", "BOTTOMRIGHT", 0, -6 } },
}

local function placeParts()
	local saved = S().parts or {}
	for _, p in ipairs(PARTS) do
		local f = p.frame()
		if f then
			f:ClearAllPoints()
			local off = saved[p.key]
			if off then
				f:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", off[1], off[2])
			else
				f:SetPoint(p.def[1], holder, p.def[2], p.def[3], p.def[4])
			end
		end
	end
end

local function applyAll()
	if not built then return end
	local s = S()
	place()
	placeParts()
	applySize()
	_G.Minimap:EnableMouseWheel(s.zoom ~= false)
	zone:SetShown(s.zone ~= false)
	updateZone()
	coords:SetShown(s.coords ~= false)
	updateCoords()
	drawerButton:SetShown(s.drawer ~= false)
	if s.drawer == false then toggleDrawer(false) else scan() end
end

local function build()
	if built then return end
	built = true
	local map = _G.Minimap
	holder = CreateFrame("Frame", "HydreUIMinimap", UIParent)
	holder:SetFrameStrata("LOW")
	holder:SetFrameLevel(2)
	-- liseré fin autour de la carte, à 1 point
	local frame = CreateFrame("Frame", nil, holder)
	frame:SetPoint("TOPLEFT", -1, 1)
	frame:SetPoint("BOTTOMRIGHT", 1, -1)
	Widgets:Border(frame, "line2")
	local bg = holder:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0.024, 0.024, 0.027) -- (avant que la carte du jeu soit dessinée)

	pin(map, holder, function(f, t)
		f:SetScale(1)
		f:SetPoint("CENTER", t, "CENTER")
	end)
	map:SetFrameLevel(holder:GetFrameLevel() + 1)
	hideGamePieces()
	-- forme lue par les addons qui posent leur bouton sur la carte
	if _G.GetMinimapShape == nil then
		_G.GetMinimapShape = function() return "SQUARE" end
	end
	-- zoom à la molette (le script est le nôtre seulement si le jeu n'en a pas)
	if not map:GetScript("OnMouseWheel") then
		map:SetScript("OnMouseWheel", function(self, delta)
			local z = self:GetZoom() + (delta > 0 and 1 or -1)
			self:SetZoom(math.max(0, math.min(self:GetZoomLevels() - 1, z)))
		end)
	end

	-- nom de la zone au-dessus, la sous-zone en petit au-dessus de lui
	-- nom de la zone : par défaut dans la carte, en haut (demande du joueur), sur un voile sombre qui s'estompe vers
	-- le bas ; contour noir et ombre pour le lire sur le terrain ; la sous-zone en petit dessous
	zone = CreateFrame("Frame", nil, holder)
	zone:SetSize(200, 40) -- largeur : celle de la carte (applySize)
	zone:SetFrameLevel(map:GetFrameLevel() + 5)
	zone.veil = zone:CreateTexture(nil, "BACKGROUND")
	zone.veil:SetAllPoints()
	zone.veil:SetColorTexture(1, 1, 1)
	local CC = _G.CreateColor
	if CC then zone.veil:SetGradient("VERTICAL", CC(0, 0, 0, 0), CC(0, 0, 0, 0.75)) end
	local function readable(fs, role)
		T:SetFontSize(fs, role, T:Size(role), nil, "OUTLINE")
		fs:SetShadowOffset(1, -1)
		fs:SetShadowColor(0, 0, 0, 1)
		fs:SetWordWrap(false)
		fs:SetJustifyH("CENTER")
	end
	zone.name = Widgets:Text(zone, "name", "text")
	zone.name:SetPoint("TOPLEFT", BTN + 8, -6) -- entre les boutons des coins
	zone.name:SetPoint("TOPRIGHT", -BTN - 8, -6)
	readable(zone.name, "name")
	zone.sub = Widgets:Text(zone, "small", "text")
	zone.sub:SetPoint("TOPLEFT", zone.name, "BOTTOMLEFT", 0, -2)
	zone.sub:SetPoint("TOPRIGHT", zone.name, "BOTTOMRIGHT", 0, -2)
	readable(zone.sub, "small")

	-- coordonnées centrées en bas, sur un petit voile
	coords = CreateFrame("Frame", nil, holder)
	coords:SetSize(90, 18)
	coords:SetFrameLevel(map:GetFrameLevel() + 10)
	coords.veil = coords:CreateTexture(nil, "BACKGROUND")
	coords.veil:SetColorTexture(0.024, 0.024, 0.027, 0.7)
	coords.text = Widgets:Text(coords, "small", "text")
	coords.text:SetPoint("CENTER")
	coords.veil:SetPoint("TOPLEFT", coords.text, "TOPLEFT", -7, 3)
	coords.veil:SetPoint("BOTTOMRIGHT", coords.text, "BOTTOMRIGHT", 7, -3)

	buildCorners()
	buildDrawer()
	cleanCluster() -- après : les pièces gardées ont déjà quitté ce cadre
	_G.C_Timer.NewTicker(0.2, updateCoords)
end

---------------------------------------------------------------------------
-- Mode édition : la carte se place et se règle (côté) ; nom, boutons et tiroir la suivent
---------------------------------------------------------------------------
local function registerEdit()
	local E = UI.Edit
	if not E then return end
	E:Register({
		key = "mm.map", name = L.MM_NAME, owner = L.MM_NAME, point = "TOPRIGHT",
		get = function() return holder end,
		getPos = function()
			local p = S().pos or DEFAULT_POS
			return p[1], p[2], p[3], p[4] or p[1]
		end,
		setPos = function(point, x, y)
			S().pos = point and { point, x, y, "CENTER" } or nil
			UI:AfterCombat(applyAll)
		end,
		resize = { label = L.MM_SIZE, minW = 120, maxW = 400,
			get = function() local s = S().size or 200 return s, s end,
			apply = function(w)
				S().size = math.floor(w + 0.5)
				UI:AfterCombat(applyAll)
			end },
		settings = function() UI.Window:Open("el:minicarte") end,
	})
	for _, p in ipairs(PARTS) do
		E:Register({
			key = "mm." .. p.key, name = L[p.name], owner = L.MM_NAME, point = "BOTTOMLEFT",
			hidden = p.hidden and L[p.hidden],
			get = p.frame,
			offered = function()
				local s = S()
				if p.key == "zone" then return s.zone ~= false end
				if p.key == "coords" then return s.coords ~= false end
				if p.key == "drawer" then return s.drawer ~= false end
				return true
			end,
			getPos = function()
				local f = p.frame()
				local l, b = f and f:GetLeft(), f and f:GetBottom()
				if not (l and b) then return "CENTER", 0, 0, "CENTER" end
				return "BOTTOMLEFT", l, b, "BOTTOMLEFT"
			end,
			setPos = function(point, x, y)
				local s = S()
				s.parts = s.parts or {}
				local f = p.frame()
				if not point then
					s.parts[p.key] = nil
				elseif f then
					local l, b = E.RectFromPoint(point, "CENTER", x, y, f:GetWidth(), f:GetHeight(), UIParent:GetWidth(),
						UIParent:GetHeight())
					local hl, hb = holder:GetLeft(), holder:GetBottom()
					if l and b and hl and hb then
						s.parts[p.key] = { math.floor(l - hl + 0.5), math.floor(b - hb + 0.5) }
					end
				end
				UI:AfterCombat(applyAll)
			end,
			settings = function() UI.Window:Open("el:minicarte") end,
		})
	end
end

---------------------------------------------------------------------------
-- Rubrique de réglages
---------------------------------------------------------------------------
local LEFT_W, ROW_H, GAP_ROWS, SLIDER_W = 600, 46, 24, 150

local function buildPage(frame)
	local c = {}
	local rows = Widgets:Rows(frame, LEFT_W, ROW_H, GAP_ROWS)
	local function set(key)
		return function(v)
			S()[key] = v
			UI:AfterCombat(applyAll)
		end
	end
	-- rangé sous « Habillage » : l'élément s'allume en tête de sa page
	c.on = Widgets:Switch(frame, function(v)
		if UI.Elements:Set("minicarte", v) then UI:Print(L.RELOAD_NEEDED) end
	end)
	rows:Row(L.UF_SHOW, nil, c.on)
	rows:Gap()
	rows:Section(L.MM_NAME)
	c.size = Widgets:Slider(frame, { min = 120, max = 400, step = 10, width = SLIDER_W, value = S().size or 200,
		onChange = set("size") })
	rows:Row(L.MM_SIZE, nil, c.size)
	c.zoom = Widgets:Switch(frame, set("zoom"))
	rows:Row(L.MM_ZOOM, nil, c.zoom)
	c.zone = Widgets:Switch(frame, set("zone"))
	rows:Row(L.MM_ZONE, L.MM_ZONE_DESC, c.zone)
	c.coords = Widgets:Switch(frame, set("coords"))
	rows:Row(L.MM_COORDS, nil, c.coords)
	c.drawer = Widgets:Switch(frame, set("drawer"))
	rows:Row(L.MM_DRAWER_SET, L.MM_DRAWER_SET_DESC, c.drawer)
	frame.controls = c
end

local function showPage(frame)
	local s, c = S(), frame.controls
	c.on:SetChecked(UI.Elements:IsWanted("minicarte"))
	c.size:SetValue(s.size or 200)
	c.zoom:SetChecked(s.zoom ~= false)
	c.zone:SetChecked(s.zone ~= false)
	c.coords:SetChecked(s.coords ~= false)
	c.drawer:SetChecked(s.drawer ~= false)
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
el = UI.Elements:Register({
	key = "minicarte",
	name = L.MM_NAME,
	desc = L.MM_DESC,
	order = 30,
	parent = "habillage", -- rangée sous « Habillage » (0.48.0)
	default = false,
	reload = true, -- la minicarte du jeu ne reprend sa forme qu'après un /reload
	settings = { size = 200, zoom = true, zone = true, coords = true, drawer = true },
	page = { build = buildPage, onShow = showPage },
	Enable = function()
		build()
		applyAll()
		for _, ev in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }) do
			UI:On(ev, el, updateZone)
		end
		UI:On("PLAYER_ENTERING_WORLD", el, function()
			updateZone()
			_G.C_Timer.After(2, scan) -- les addons font souvent leur bouton un peu après
		end)
		UI:On("ADDON_LOADED", el, function(name)
			if name == "Blizzard_HybridMinimap" then applySize() end
			if name == "Blizzard_TimeManager" then hide(_G.TimeManagerClockButton) end
			_G.C_Timer.After(1, scan)
		end)
		-- un clic ailleurs referme le tiroir
		UI:On("GLOBAL_MOUSE_DOWN", el, function()
			if drawer:IsShown() and not drawer:IsMouseOver() and not drawerButton:IsMouseOver() then toggleDrawer(false) end
		end)
		_G.C_Timer.After(3, scan)
		registerEdit()
	end,
	Disable = function()
		if UI.Edit then
			UI.Edit:Unregister("mm.map")
			for _, p in ipairs(PARTS) do UI.Edit:Unregister("mm." .. p.key) end
		end
		UI:OffAll(el)
		if drawer then toggleDrawer(false) end
	end,
})
