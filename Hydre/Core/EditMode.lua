-- Hydre : mode édition (docs/maquette-mode-edition.png, 0.7.28 ; icône du coin de la fenêtre ou /hydre edit). Les éléments déplaçables d'Hydre (fenêtres libres,
-- barre d'XP, plus tard le micro-menu...) se placent tous au même endroit : grille (taille de 2 en 2), magnétisme
-- (grille, centre et bords de l'écran, autres éléments), position et taille tapées dans un petit panneau.
-- Une fenêtre ancrée sur une autre (panneaux collés aux fenêtres du jeu, Désenchanter près des sacs) n'y est jamais.
--
-- Un élément se déclare (dans son module, à l'activation) :
--   Hydre.Edit:Register({
--     key = "tidy",                    -- clé de sa place dans HydreDB.layout
--     name = "Trajet du rangement",    -- nom sur son cadre
--     owner = "module Rangement",      -- d'où il vient (panneau)
--     point = "TOP",                   -- point de l'élément accroché au centre de l'écran (TOP : il grandit vers le bas)
--     x = 600, y = 260,                -- place par défaut : décalage de ce point depuis le centre de l'écran
--                                      (ou fonctions qui le rendent : la taille de l'écran n'est connue qu'en jeu)
--     w = 440, h = 300,                -- taille montrée quand l'élément est caché (unités de l'écran)
--     get = function() return frame end,      -- son cadre (nil s'il n'est pas encore construit)
--     hidden = "pendant un rangement", -- quand on le voit (cadre pâle s'il est caché)
--     resize = { minW, maxW, minH, maxH, apply = function(w, h) end }, -- facultatif : taille réglable
--     settings = function() end,       -- facultatif : ouvre ses réglages
--     test = function(on) end,         -- facultatif : mode test (0.7.141), montrer (on) ou retirer un exemple
--   })
-- Mode test (0.7.141, docs/maquette-mode-edition-test.png, comme celui d'HydreUI) : tête « Mode test » de la barre ;
-- allumé, chaque élément montre un exemple, comme en vrai (son cadre se fait transparent, son nom passe au-dessus) ;
-- rien n'est lancé ni changé (les clics restent au mode édition). Coupé à la fin du mode édition.
-- Puis, pour placer son cadre : Hydre.Edit:Place("tidy") ; après l'avoir glissé lui-même : Hydre.Edit:Save("tidy").
-- Sa place est rangée dans HydreDB.layout[clé] = { x, y, w, h } (unités de l'écran, depuis son centre).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local InCombatLockdown = _G.InCombatLockdown
local GetCursorPosition = _G.GetCursorPosition
local IsShiftKeyDown = _G.IsShiftKeyDown

local E = {}
Hydre.Edit = E

local defs, order = {}, {}
local active, wasOpen = false, false
local overlay, bar, panel
local movers, gridLines = {}, {}
local selected
local testing = false

local SNAP = 8          -- distance (unités de l'écran) en dessous de laquelle un bord s'accroche
local GRID_MIN, GRID_MAX = 2, 64

---------------------------------------------------------------------------
-- Calculs (testés hors du jeu)
---------------------------------------------------------------------------
-- Décalage du point « point » d'un rectangle (gauche, bas, largeur, hauteur), depuis le centre de l'écran (sw, sh).
function E.AnchorOf(point, l, b, w, h, sw, sh)
	local x, y = l + w / 2, b + h / 2
	if point:find("LEFT") then x = l elseif point:find("RIGHT") then x = l + w end
	if point:find("TOP") then y = b + h elseif point:find("BOTTOM") then y = b end
	return x - sw / 2, y - sh / 2
end

-- Rectangle (gauche, bas) depuis le décalage du point : l'inverse d'AnchorOf.
function E.RectOf(point, x, y, w, h, sw, sh)
	local ax, ay = x + sw / 2, y + sh / 2
	local l, b = ax - w / 2, ay - h / 2
	if point:find("LEFT") then l = ax elseif point:find("RIGHT") then l = ax - w end
	if point:find("TOP") then b = ay - h elseif point:find("BOTTOM") then b = ay end
	return l, b
end

-- Une coordonnée (bords et milieu d'un élément : edges = { gauche, milieu, droite }) accrochée à la cible la plus proche
-- (targets) à moins de snap ; sinon le premier bord sur la grille (pas de grid, depuis le centre, 0 = sans grille).
-- Rend le déplacement à faire et la cible atteinte (nil : grille ou rien).
function E.Snap(edges, targets, snap, grid, center)
	local best, hit
	for _, e in ipairs(edges) do
		for _, t in ipairs(targets) do
			local d = t - e
			if math.abs(d) <= snap and (not best or math.abs(d) < math.abs(best)) then best, hit = d, t end
		end
	end
	if best then return best, hit end
	if grid and grid > 0 then
		local e = edges[1] - (center or 0)
		return math.floor(e / grid + 0.5) * grid - e, nil
	end
	return 0, nil
end

-- Où est l'élément, en mots : « au centre, en bas de l'écran ».
function E.Where(cx, cy, sw, sh)
	local h = cx < -sw / 6 and L.EDIT_LEFT or (cx > sw / 6 and L.EDIT_RIGHT or L.EDIT_CENTER)
	local v = cy < -sh / 6 and L.EDIT_BOTTOM or (cy > sh / 6 and L.EDIT_TOP or L.EDIT_MIDDLE)
	return L.EDIT_WHERE:format(h, v)
end

---------------------------------------------------------------------------
-- Places
---------------------------------------------------------------------------
local function layout() return Hydre.db.layout end
local function screen() return _G.UIParent:GetWidth(), _G.UIParent:GetHeight() end

-- Rapport entre l'échelle du cadre et celle de l'écran.
local function ratio(frame)
	local p = _G.UIParent:GetEffectiveScale()
	return frame and p > 0 and frame:GetEffectiveScale() / p or 1
end

-- Place rangée (ou par défaut) : x, y, w, h (unités de l'écran).
local function placeOf(def)
	local p = layout()[def.key] or {}
	local frame = def.get and def.get()
	local r = ratio(frame)
	local w = p.w or (frame and frame:GetWidth() * r) or def.w or 200
	local h = p.h or (frame and frame:GetHeight() * r) or def.h or 100
	if def.resize then
		w, h = p.w or def.w or w, p.h or def.h or h
	end
	local dx, dy = def.x, def.y
	if type(dx) == "function" then dx = dx() end
	if type(dy) == "function" then dy = dy() end
	return p.x or dx or 0, p.y or dy or 0, w, h
end

function E:Register(def)
	assert(def.key and def.name and def.point, "Hydre.Edit:Register({ key, name, point, ... })")
	if not defs[def.key] then order[#order + 1] = def.key end
	defs[def.key] = def
end

function E:Unregister(key)
	local def = defs[key]
	if testing and def and def.test then pcall(def.test, false) end
	defs[key] = nil
	for i, k in ipairs(order) do
		if k == key then table.remove(order, i) break end
	end
	if active then self:Exit() end
end

-- Une place rangée existe-t-elle ? (pour reprendre une ancienne place d'avant le mode édition)
function E:Has(key) return layout()[key] ~= nil end

-- Pose le cadre de l'élément à sa place (et à sa taille, si elle se règle).
function E:Place(key)
	local def = defs[key]
	local frame = def and def.get and def.get()
	if not frame then return end
	local x, y, w, h = placeOf(def)
	local r = ratio(frame)
	if def.resize and def.resize.apply then def.resize.apply(w / r, h / r) end
	frame:ClearAllPoints()
	frame:SetPoint(def.point, _G.UIParent, "CENTER", x / r, y / r)
end

-- Range la place du cadre là où il est (après l'avoir glissé lui-même).
function E:Save(key)
	local def = defs[key]
	local frame = def and def.get and def.get()
	if not (frame and frame:GetLeft()) then return end
	local r = ratio(frame)
	local sw, sh = screen()
	local w, h = frame:GetWidth() * r, frame:GetHeight() * r
	local x, y = E.AnchorOf(def.point, frame:GetLeft() * r, frame:GetBottom() * r, w, h, sw, sh)
	local p = layout()[key] or {}
	p.x, p.y = math.floor(x + 0.5), math.floor(y + 0.5)
	layout()[key] = p
end

---------------------------------------------------------------------------
-- Grille
---------------------------------------------------------------------------
local function settings() return Hydre.db.settings end

local function gridLine(i)
	local t = gridLines[i]
	if not t then
		t = overlay:CreateTexture(nil, "BACKGROUND", nil, 1)
		t:SetColorTexture(T:RGB("line2"))
		gridLines[i] = t
	end
	return t
end

local function drawGrid()
	for _, t in ipairs(gridLines) do t:Hide() end
	local s = settings()
	overlay.axisV:SetShown(s.editGrid)
	overlay.axisH:SetShown(s.editGrid)
	if not s.editGrid then return end
	local size = s.editGridSize or 16
	local sw, sh = screen()
	-- de petites cases (2, 4...) se dessinent une ligne sur plusieurs, pour rester lisibles ; l'accroche suit la taille
	local step = size
	while step < 8 do step = step + size end
	local n = 0
	local function add(vertical, off)
		n = n + 1
		local t = gridLine(n)
		t:ClearAllPoints()
		if vertical then
			t:SetSize(1, sh)
			t:SetPoint("CENTER", overlay, "CENTER", off, 0)
		else
			t:SetSize(sw, 1)
			t:SetPoint("CENTER", overlay, "CENTER", 0, off)
		end
		t:SetAlpha(0.5)
		t:Show()
	end
	for off = step, sw / 2, step do
		add(true, off)
		add(true, -off)
	end
	for off = step, sh / 2, step do
		add(false, off)
		add(false, -off)
	end
end

---------------------------------------------------------------------------
-- Champ de nombre (position, taille) : texte posé par-dessus, le champ ne sert que pendant la frappe
---------------------------------------------------------------------------
local function numBox(parent, onSet)
	local box = CreateFrame("EditBox", nil, parent)
	box:SetSize(54, 20)
	box:SetAutoFocus(false)
	box:SetJustifyH("RIGHT")
	box:SetTextInsets(6, 8, 0, 0)
	box:SetMaxLetters(6)
	T:Apply(box, "text", "text")
	local bg = box:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:Hollow())
	Widgets:Border(box, "line2")
	local shown = Widgets:Text(box, "text", "text")
	shown:SetPoint("RIGHT", -8, 0)
	function box:SetNumber(v)
		self.value = v
		shown:SetText(tostring(v))
	end
	box:SetScript("OnEditFocusGained", function(self)
		shown:Hide()
		self:SetText(tostring(self.value or ""))
		self:HighlightText()
		self:SetBorderColor("accent")
	end)
	box:SetScript("OnEditFocusLost", function(self)
		self:SetText("")
		shown:Show()
		self:SetBorderColor("line2")
	end)
	box:SetScript("OnEnterPressed", function(self)
		local n = tonumber((self:GetText() or ""):match("%-?%d+"))
		self:ClearFocus()
		if n then onSet(n) end
	end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	return box
end

---------------------------------------------------------------------------
-- Cadres des éléments
---------------------------------------------------------------------------
local refreshPanel

-- Pose le cadre d'un élément à (x, y), taille (w, h).
local function setMover(m, x, y, w, h)
	m.x, m.y, m.w, m.h = x, y, w, h
	m:ClearAllPoints()
	m:SetSize(w, h)
	m:SetPoint(m.def.point, overlay, "CENTER", x, y)
	-- élément très fin (barre d'XP) : il s'attrape quand même sur 20 de haut
	local pad = math.max(0, (20 - h) / 2)
	m:SetHitRectInsets(0, 0, -pad, -pad)
end

-- Bords d'un cadre (gauche, bas, largeur, hauteur), en unités de l'écran, depuis le bas à gauche.
local function rect(m)
	local sw, sh = screen()
	local l, b = E.RectOf(m.def.point, m.x, m.y, m.w, m.h, sw, sh)
	return l, b, m.w, m.h
end

-- Cibles d'accroche : bords et milieux de l'écran et des autres éléments (unités depuis le bas à gauche).
local function targets(skip)
	local sw, sh = screen()
	local tx, ty = { 0, sw / 2, sw }, { 0, sh / 2, sh }
	for _, m in pairs(movers) do
		if m ~= skip and m:IsShown() then
			local l, b, w, h = rect(m)
			tx[#tx + 1], tx[#tx + 2], tx[#tx + 3] = l, l + w / 2, l + w
			ty[#ty + 1], ty[#ty + 2], ty[#ty + 3] = b, b + h / 2, b + h
		end
	end
	return tx, ty
end

-- Fin trait turquoise : l'élément s'est accroché au milieu de l'écran ou à un autre élément.
local function guides(gx, gy)
	overlay.guideV:SetShown(gx ~= nil)
	overlay.guideH:SetShown(gy ~= nil)
	if gx then
		overlay.guideV:ClearAllPoints()
		overlay.guideV:SetPoint("BOTTOM", overlay, "BOTTOMLEFT", gx, 0)
	end
	if gy then
		overlay.guideH:ClearAllPoints()
		overlay.guideH:SetPoint("LEFT", overlay, "BOTTOMLEFT", 0, gy)
	end
end

local function cursor()
	local x, y = GetCursorPosition()
	local s = overlay:GetEffectiveScale()
	return x / s, y / s
end

-- Glisser un cadre : il suit la souris, accroché si le magnétisme est en marche.
local function dragUpdate(m)
	local cx, cy = cursor()
	local sw, sh = screen()
	local x, y = m.start.x + cx - m.start.cx, m.start.y + cy - m.start.cy
	m.x, m.y = x, y
	local gx, gy
	local s = settings()
	if s.editSnap then
		local l, b, w, h = rect(m)
		local tx, ty = targets(m)
		local grid = s.editGrid and s.editGridSize or 0
		local dx, hx = E.Snap({ l, l + w / 2, l + w }, tx, SNAP, grid, sw / 2)
		local dy, hy = E.Snap({ b, b + h / 2, b + h }, ty, SNAP, grid, sh / 2)
		x, y = x + dx, y + dy
		gx, gy = hx, hy
	end
	setMover(m, math.floor(x + 0.5), math.floor(y + 0.5), m.w, m.h)
	guides(gx, gy)
	refreshPanel()
end

-- Garde la place du cadre et y pose l'élément.
local function commit(m)
	local p = layout()[m.def.key] or {}
	p.x, p.y = m.x, m.y
	if m.def.resize then p.w, p.h = m.w, m.h end
	layout()[m.def.key] = p
	E:Place(m.def.key)
end

-- Coin d'un cadre : glisser change la taille (le coin opposé ne bouge pas).
local CORNERS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }

local function resizeUpdate(m, corner)
	local cx, cy = cursor()
	local sw, sh = screen()
	local s = settings()
	local rz = m.def.resize
	local l, b, w, h = m.start.l, m.start.b, m.start.w, m.start.h
	local fx = corner:find("LEFT") and l + w or l -- bord qui ne bouge pas
	local fy = corner:find("BOTTOM") and b + h or b
	if s.editSnap and s.editGrid then
		local g = s.editGridSize or 16
		cx = math.floor((cx - sw / 2) / g + 0.5) * g + sw / 2
		cy = math.floor((cy - sh / 2) / g + 0.5) * g + sh / 2
	end
	local nw = math.max(rz.minW or 20, math.min(rz.maxW or sw, math.abs(cx - fx)))
	local nh = math.max(rz.minH or 4, math.min(rz.maxH or sh, math.abs(cy - fy)))
	local nl = corner:find("LEFT") and fx - nw or fx
	local nb = corner:find("BOTTOM") and fy - nh or fy
	local x, y = E.AnchorOf(m.def.point, nl, nb, nw, nh, sw, sh)
	setMover(m, math.floor(x + 0.5), math.floor(y + 0.5), math.floor(nw + 0.5), math.floor(nh + 0.5))
	refreshPanel()
end

-- Déplacer au pixel (0.7.39, docs/maquette-mode-edition-pixel.png, proposition C) : quatre petites flèches au milieu
-- des bords de l'élément choisi ; clic = 1 pixel, Maj-clic = 10 ; les flèches du clavier font pareil.
local nudgers = {}
local NUDGE = { -- direction, rotation de la flèche (pointe vers le haut), point du cadre, décalage
	{ dx = 0, dy = 1, rot = 0, at = "TOP", ox = 0, oy = 14 },
	{ dx = 0, dy = -1, rot = math.pi, at = "BOTTOM", ox = 0, oy = -14 },
	{ dx = -1, dy = 0, rot = math.pi / 2, at = "LEFT", ox = -14, oy = 0 },
	{ dx = 1, dy = 0, rot = -math.pi / 2, at = "RIGHT", ox = 14, oy = 0 },
}
local KEYS = { UP = NUDGE[1], DOWN = NUDGE[2], LEFT = NUDGE[3], RIGHT = NUDGE[4] }

local function nudge(n)
	local m = selected
	if not (m and m:IsShown()) then return end
	local step = IsShiftKeyDown() and 10 or 1
	setMover(m, m.x + n.dx * step, m.y + n.dy * step, m.w, m.h)
	commit(m)
	refreshPanel()
end

local function nudger(n)
	local b = CreateFrame("Button", nil, overlay)
	b:SetSize(20, 20)
	b:SetClampedToScreen(true) -- élément collé à un bord : la flèche reste à l'écran (elle passe sur le cadre)
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(b, "line2")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexture(T.tex.nudge)
	b.icon:SetSize(14, 14)
	b.icon:SetPoint("CENTER")
	b.icon:SetRotation(n.rot)
	b.icon:SetVertexColor(T:RGB("accent"))
	b:SetScript("OnClick", function() nudge(n) end)
	b:SetScript("OnEnter", function(self)
		self.icon:SetVertexColor(T:RGB("white"))
		Widgets:ShowTooltip(self, L.EDIT_NUDGE, L.EDIT_NUDGE_TIP)
	end)
	b:SetScript("OnLeave", function(self)
		self.icon:SetVertexColor(T:RGB("accent"))
		Widgets:HideTooltip(self)
	end)
	b:Hide()
	return b
end

local function placeNudgers(m)
	for i, n in ipairs(NUDGE) do
		nudgers[i] = nudgers[i] or nudger(n)
		local b = nudgers[i]
		if m then
			b:ClearAllPoints()
			b:SetPoint("CENTER", m, n.at, n.ox, n.oy)
			b:SetFrameLevel(m:GetFrameLevel() + 4)
		end
		b:SetShown(m ~= nil)
	end
end

-- Fond, nom et texte du cadre d'un élément : pâle s'il est caché ; en mode test, transparent, nom au-dessus.
local function paintMover(m)
	local frame = m.def.get and m.def.get()
	m.ghost = not testing and not (frame and frame:IsShown())
	m.bg:SetShown(not testing)
	m.bg:SetAlpha(m.ghost and 0.55 or 0.75)
	m.name:SetTextColor(T:RGB(m.ghost and "text2" or "accent"))
	m.name:ClearAllPoints()
	if testing then
		m.name:SetPoint("BOTTOMLEFT", m, "TOPLEFT", 2, 5)
	else
		m.name:SetPoint("TOPLEFT", 10, -9)
	end
	m.hint:SetText((m.ghost and m.def.hidden) and L.EDIT_SHOWN_WHEN:format(m.def.hidden) or "")
end

local function choose(m)
	selected = m
	placeNudgers(m)
	for _, o in pairs(movers) do
		o:SetBorderColor(o == m and "white" or (o.ghost and "text2" or "accent"))
		for _, c in ipairs(o.corners) do c:SetShown(o == m and o.def.resize ~= nil) end
	end
	refreshPanel()
end

local function mover(def)
	local m = movers[def.key]
	if not m then
		m = CreateFrame("Button", nil, overlay)
		m:SetFrameLevel(overlay:GetFrameLevel() + 5)
		m.bg = Widgets:Parchment(m, "small") -- parchemin, liseré de la couleur de classe (0.7.138)
		Widgets:Border(m, "accent")
		m.name = Widgets:Label(m, def.name, "accent")
		m.hint = Widgets:Text(m, "small", "text3")
		m.hint:SetPoint("CENTER")
		m:RegisterForClicks("LeftButtonUp")
		m:SetScript("OnMouseDown", function(self, button)
			if button ~= "LeftButton" then return end
			choose(self)
			local cx, cy = cursor()
			self.start = { x = self.x, y = self.y, cx = cx, cy = cy }
			self:SetScript("OnUpdate", dragUpdate)
		end)
		m:SetScript("OnMouseUp", function(self)
			if not self:GetScript("OnUpdate") then return end
			self:SetScript("OnUpdate", nil)
			guides(nil, nil)
			commit(self)
			refreshPanel()
		end)
		m.corners = {}
		for _, corner in ipairs(CORNERS) do
			local c = CreateFrame("Button", nil, m)
			c:SetSize(12, 12)
			c:SetPoint("CENTER", m, corner)
			c:SetFrameLevel(m:GetFrameLevel() + 2)
			local dot = c:CreateTexture(nil, "OVERLAY")
			dot:SetTexture(T.tex.dot)
			dot:SetAllPoints()
			dot:SetVertexColor(T:RGB("white"))
			c:SetScript("OnMouseDown", function()
				local l, b, w, h = rect(m)
				m.start = { l = l, b = b, w = w, h = h }
				c:SetScript("OnUpdate", function() resizeUpdate(m, corner) end)
			end)
			c:SetScript("OnMouseUp", function()
				c:SetScript("OnUpdate", nil)
				commit(m)
				refreshPanel()
			end)
			c:Hide()
			m.corners[#m.corners + 1] = c
		end
		movers[def.key] = m
	end
	m.def = def
	paintMover(m)
	setMover(m, placeOf(def))
	m:Show()
	return m
end

---------------------------------------------------------------------------
-- Barre du haut et panneau : déplaçables à la souris, place gardée (settings.editBarPos / editPanelPos)
---------------------------------------------------------------------------
local function draggable(f, key, onMoved)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local x, y = self:GetLeft(), self:GetTop()
		if x and y then settings()[key] = { x = math.floor(x + 0.5), y = math.floor(y + 0.5) } end
		if onMoved then onMoved() end
	end)
end

-- Pose f à sa place gardée ; rend false s'il n'en a pas.
local function placeSaved(f, key)
	local pos = settings()[key]
	if not pos then return false end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", overlay, "BOTTOMLEFT", pos.x, pos.y)
	return true
end

---------------------------------------------------------------------------
-- Panneau de l'élément choisi
---------------------------------------------------------------------------
local PW = 188 -- panneau compact (demande du joueur, 03/12/2026)

local function buildPanel()
	panel = CreateFrame("Frame", nil, overlay)
	panel:SetSize(PW, 250)
	panel:SetFrameLevel(overlay:GetFrameLevel() + 20)
	panel:EnableMouse(true)
	draggable(panel, "editPanelPos")
	Widgets:Parchment(panel, "small") -- vieux parchemin foncé (0.7.138)
	panel.name = Widgets:Text(panel, "text", "text")
	panel.name:SetPoint("TOPLEFT", 12, -11)
	panel.owner = Widgets:Text(panel, "small", "text2")
	panel.owner:SetPoint("TOPLEFT", panel.name, "BOTTOMLEFT", 0, -3)
	local l1 = Widgets:Line(panel, "line")
	l1:SetPoint("TOPLEFT", 12, -42)
	l1:SetPoint("TOPRIGHT", -12, -42)

	local function apply(x, y, w, h)
		local m = selected
		if not m then return end
		setMover(m, x or m.x, y or m.y, w or m.w, h or m.h)
		commit(m)
		refreshPanel()
	end
	local function pair(y, title, a, b, onA, onB)
		local lab = Widgets:Label(panel, title)
		lab:SetPoint("TOPLEFT", 12, -y)
		local ta = Widgets:Text(panel, "small", "text2", a)
		ta:SetPoint("TOPLEFT", 12, -(y + 19))
		local ba = numBox(panel, onA)
		ba:SetPoint("LEFT", ta, "LEFT", 14, 0)
		local tb = Widgets:Text(panel, "small", "text2", b)
		tb:SetPoint("LEFT", ba, "RIGHT", 12, 0)
		local bb = numBox(panel, onB)
		bb:SetPoint("LEFT", tb, "LEFT", 14, 0)
		return lab, ba, bb, ta, tb
	end
	panel.posLabel, panel.x, panel.y = pair(52, L.EDIT_POSITION, "X", "Y",
		function(v) apply(v) end, function(v) apply(nil, v) end)
	panel.where = Widgets:Text(panel, "small", "text3")
	panel.where:SetPoint("TOPLEFT", 12, -96)
	panel.sizeLabel, panel.w, panel.h, panel.wName, panel.hName = pair(118, L.EDIT_SIZE, "L", "H",
		function(v)
			local rz = selected and selected.def.resize
			if rz then apply(nil, nil, math.max(rz.minW or 20, math.min(rz.maxW or 4000, v))) end
		end,
		function(v)
			local rz = selected and selected.def.resize
			if rz then apply(nil, nil, nil, math.max(rz.minH or 4, math.min(rz.maxH or 4000, v))) end
		end)
	panel.sizeHint = Widgets:Text(panel, "small", "text3", L.EDIT_SIZE_HINT)
	panel.sizeHint:SetPoint("TOPLEFT", 12, -162)
	panel.sep = Widgets:Line(panel, "line")
	panel.reset = Widgets:Button(panel, L.EDIT_RESET, false, function()
		local m = selected
		if not m then return end
		layout()[m.def.key] = nil
		E:Place(m.def.key)
		setMover(m, placeOf(m.def))
		refreshPanel()
	end)
	panel.settings = Widgets:Button(panel, L.EDIT_SETTINGS, true, function()
		local m = selected
		if m and m.def.settings then
			E:Exit()
			m.def.settings()
		end
	end)
	panel:Hide()
end

function refreshPanel()
	if not panel then return end
	local m = selected
	if not (m and m:IsShown()) then return panel:Hide() end
	local def = m.def
	panel.name:SetText(def.name)
	panel.owner:SetText(def.owner or "")
	panel.x:SetNumber(m.x)
	panel.y:SetNumber(m.y)
	local sw, sh = screen()
	local l, b, w, h = rect(m)
	panel.where:SetText(E.Where(l + w / 2 - sw / 2, b + h / 2 - sh / 2, sw, sh))
	local rz = def.resize ~= nil
	for _, f in ipairs({ panel.sizeLabel, panel.w, panel.h, panel.wName, panel.hName, panel.sizeHint }) do
		f:SetShown(rz)
	end
	panel.w:SetNumber(m.w)
	panel.h:SetNumber(m.h)
	local y = rz and 182 or 116
	panel.sep:ClearAllPoints()
	panel.sep:SetPoint("TOPLEFT", 12, -y)
	panel.sep:SetPoint("TOPRIGHT", -12, -y)
	panel.reset:ClearAllPoints()
	panel.reset:SetPoint("TOPLEFT", 12, -(y + 10))
	panel.settings:SetShown(def.settings ~= nil)
	panel.settings:ClearAllPoints()
	panel.settings:SetPoint("TOPLEFT", panel.reset, "BOTTOMLEFT", 0, -6)
	panel:SetHeight(y + 10 + 26 + (def.settings and 32 or 0) + 10)
	-- à la place où le joueur l'a glissé ; sinon à côté de l'élément : à droite s'il y a la place, sinon à gauche,
	-- au-dessus d'un élément tout en bas
	panel:Show()
	if placeSaved(panel, "editPanelPos") then return end
	panel:ClearAllPoints()
	if l + w + 12 + PW < sw then
		panel:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", l + w + 12, math.max(b, 8))
	elseif l - 12 - PW > 0 then
		panel:SetPoint("BOTTOMRIGHT", overlay, "BOTTOMLEFT", l - 12, math.max(b, 8))
	else
		panel:SetPoint("BOTTOM", overlay, "BOTTOMLEFT", l + w / 2, math.min(b + h + 12, sh - panel:GetHeight() - 60))
	end
end

---------------------------------------------------------------------------
-- Barre « Hydre » (maquette validée le 03/12/2026) : le logo au centre, quatre têtes au bout de leur cou
-- (Grille : clic montrer / cacher, molette taille de 2 en 2 ; Aimant : magnétisme ; Mode test, 0.7.141 ; Tout remettre), cou turquoise =
-- activé, gris = coupé ; « Terminer » dessous ; se glisse par le logo. Un quatrième cou relie le logo au panneau de
-- l'élément choisi.
---------------------------------------------------------------------------
local HUB_W, HUB_H = 400, 190 -- assez large pour garder les noms des têtes à l'écran
local NECK, HEAD_R, LOGO = 62, 16, 44
local heads = {}

local function setGridLabel()
	heads.grid.label:SetText(L.EDIT_GRID_N:format(settings().editGridSize or 16))
end

local function paintHeads()
	local s = settings()
	for key, on in pairs({ grid = s.editGrid, snap = s.editSnap, test = testing, reset = false }) do
		local h = heads[key]
		local c = on and "accent" or "label"
		h.neck:SetVertexColor(T:RGB(c))
		h.ring:SetVertexColor(T:RGB(h:IsMouseOver() and "white" or c))
		h.icon:SetVertexColor(T:RGB(h:IsMouseOver() and "white" or (on and "accent" or "text2")))
	end
	setGridLabel()
end

-- Mode test allumé ou coupé : chaque élément montre ou retire son exemple, puis les cadres suivent (taille, fond).
local function setTest(on)
	if testing == on then return end
	testing = on
	for _, key in ipairs(order) do
		local def = defs[key]
		if def and def.test then
			local ok, err = pcall(def.test, on) -- une erreur d'un élément : signalée, les autres continuent
			if not ok then _G.geterrorhandler()(err) end
		end
	end
	if overlay then overlay.shade:SetShown(not on) end -- voile sombre enlevé : les couleurs comme en jeu
	if active then
		for _, key in ipairs(order) do
			local m = movers[key]
			if m and m:IsShown() and defs[key] then
				setMover(m, placeOf(defs[key]))
				paintMover(m)
			end
		end
		choose(selected)
	end
	if heads.test then paintHeads() end
end

local function resetAll()
	-- la barre et le panneau reviennent aussi à leur place
	local st = settings()
	st.editBarPos, st.editPanelPos = nil, nil
	bar:ClearAllPoints()
	bar:SetPoint("TOP", overlay, "TOP", 0, -10)
	for _, key in ipairs(order) do
		layout()[key] = nil
		E:Place(key)
		if movers[key] and defs[key] then setMover(movers[key], placeOf(defs[key])) end
	end
	refreshPanel()
end

local function head(key, angle, texture, title, tip, onClick)
	local t = math.rad(angle)
	local dx, dy = math.cos(t), math.sin(t)
	local h = CreateFrame("Button", nil, bar)
	h:SetSize(HEAD_R * 2, HEAD_R * 2)
	h:SetPoint("CENTER", bar.logo, "CENTER", dx * NECK, dy * NECK)
	h.neck = bar:CreateLine(nil, "BACKGROUND")
	h.neck:SetTexture(T.tex.neck)
	h.neck:SetThickness(3)
	h.neck:SetStartPoint("CENTER", bar.logo, dx * (LOGO / 2), dy * (LOGO / 2))
	h.neck:SetEndPoint("CENTER", bar.logo, dx * (NECK - HEAD_R), dy * (NECK - HEAD_R))
	local fill = h:CreateTexture(nil, "BACKGROUND")
	fill:SetTexture(T.tex.dot)
	fill:SetAllPoints()
	fill:SetVertexColor(T:RGB("bg"))
	h.ring = h:CreateTexture(nil, "BORDER")
	h.ring:SetTexture(T.tex.ring)
	h.ring:SetAllPoints()
	h.icon = h:CreateTexture(nil, "ARTWORK")
	h.icon:SetTexture(texture)
	h.icon:SetSize(14, 14)
	h.icon:SetPoint("CENTER")
	h.label = Widgets:Text(bar, "small", "text2", title)
	if dx < -0.1 then
		h.label:SetPoint("RIGHT", h, "LEFT", -8, 0)
	else
		h.label:SetPoint("LEFT", h, "RIGHT", 8, 0)
	end
	h:SetScript("OnClick", function()
		onClick()
		paintHeads()
	end)
	h:SetScript("OnEnter", function(self)
		paintHeads()
		Widgets:ShowTooltip(self, title == "" and L.EDIT_GRID or title, tip)
	end)
	h:SetScript("OnLeave", function(self)
		paintHeads()
		Widgets:HideTooltip(self)
	end)
	heads[key] = h
	return h
end

local function buildBar()
	bar = CreateFrame("Frame", nil, overlay)
	bar:SetSize(HUB_W, HUB_H)
	bar:SetFrameLevel(overlay:GetFrameLevel() + 20)
	bar:SetMovable(true)
	bar:SetClampedToScreen(true)
	-- le logo : on glisse la barre en le prenant
	local logo = CreateFrame("Button", nil, bar)
	logo:SetSize(LOGO, LOGO)
	logo:SetPoint("CENTER", bar, "BOTTOM", 0, 82)
	-- contour plein turquoise de 1,5 autour du logo : il ne fait qu'un avec le cou vers le panneau
	local tile = logo:CreateTexture(nil, "ARTWORK")
	tile:SetTexture(T.tex.roundMask)
	tile:SetVertexColor(T:RGB("accent"))
	tile:SetAllPoints()
	local tex = logo:CreateTexture(nil, "ARTWORK", nil, 1)
	T:SetLogo(tex, "logo64")
	tex:SetPoint("TOPLEFT", 1.5, -1.5)
	tex:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
	logo:RegisterForDrag("LeftButton")
	logo:SetScript("OnDragStart", function() bar:StartMoving() end)
	logo:SetScript("OnDragStop", function()
		bar:StopMovingOrSizing()
		local x, y = bar:GetLeft(), bar:GetTop()
		if x and y then settings().editBarPos = { x = math.floor(x + 0.5), y = math.floor(y + 0.5) } end
	end)
	-- clic droit : la barre et le panneau de l'élément reviennent à leur place
	logo:RegisterForClicks("RightButtonUp")
	logo:SetScript("OnClick", function()
		local st = settings()
		st.editBarPos, st.editPanelPos = nil, nil
		bar:ClearAllPoints()
		bar:SetPoint("TOP", overlay, "TOP", 0, -10)
		refreshPanel()
	end)
	Widgets:SetTooltip(logo, L.EDIT_TITLE, L.EDIT_LOGO_TIP)
	bar.logo = logo
	-- les quatre têtes (angles comptés depuis la droite, vers le haut)
	local s = settings()
	head("grid", 162, T.tex.grid, "", L.EDIT_GRID_TIP, function()
		s.editGrid = not s.editGrid
		drawGrid()
	end)
	heads.grid:EnableMouseWheel(true)
	heads.grid:SetScript("OnMouseWheel", function(_, delta)
		s.editGridSize = math.max(GRID_MIN, math.min(GRID_MAX, (s.editGridSize or 16) + (delta > 0 and 2 or -2)))
		drawGrid()
		paintHeads()
	end)
	head("snap", 114, T.tex.magnet, L.EDIT_SNAP, L.EDIT_SNAP_TIP, function() s.editSnap = not s.editSnap end)
	head("test", 66, T.tex.play, L.EDIT_TEST, L.EDIT_TEST_TIP, function() setTest(not testing) end)
	-- tout remettre : demandé d'abord, dans une petite bulle sous la tête (Oui / Non)
	local ask = CreateFrame("Frame", nil, bar)
	ask:SetFrameLevel(bar:GetFrameLevel() + 10)
	ask:EnableMouse(true)
	Widgets:Parchment(ask, "small") -- vieux parchemin foncé (0.7.138)
	local askText = Widgets:Text(ask, "small", "text", L.EDIT_RESET_ASK)
	askText:SetPoint("TOPLEFT", 10, -9)
	local yes = Widgets:Button(ask, L.EDIT_YES, true, function()
		ask:Hide()
		resetAll()
	end)
	yes:SetPoint("TOPLEFT", askText, "BOTTOMLEFT", 0, -8)
	local no = Widgets:Button(ask, L.EDIT_NO, false, function() ask:Hide() end)
	no:SetPoint("LEFT", yes, "RIGHT", 8, 0)
	ask:SetSize(math.max(askText:GetStringWidth(), yes:GetWidth() + no:GetWidth() + 8) + 20, 26 + 9 + 8 + 12 + 14)
	ask:Hide()
	head("reset", 18, T.tex.reload, L.EDIT_RESET_ALL, L.EDIT_RESET_ALL_TIP, function()
		ask:ClearAllPoints()
		ask:SetPoint("TOPLEFT", heads.reset, "BOTTOMLEFT", 0, -8)
		ask:SetShown(not ask:IsShown())
	end)
	bar.ask = ask
	-- « Terminer » : une pilule au trait turquoise sous le logo
	local done = CreateFrame("Button", nil, bar)
	done:SetSize(96, 24)
	done:SetPoint("TOP", logo, "BOTTOM", 0, -12)
	local edge = done:CreateTexture(nil, "BACKGROUND")
	edge:SetTexture(T.tex.pill)
	edge:SetAllPoints()
	edge:SetVertexColor(T:RGB("accent"))
	local inner = done:CreateTexture(nil, "BORDER")
	inner:SetTexture(T.tex.pill)
	inner:SetPoint("TOPLEFT", 1.5, -1.5)
	inner:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
	inner:SetVertexColor(T:RGB("bg"))
	local word = Widgets:Text(done, "text", "accent", L.EDIT_DONE)
	word:SetPoint("CENTER", 0, 0)
	done:SetScript("OnClick", function() E:Exit() end)
	done:SetScript("OnEnter", function() word:SetTextColor(T:RGB("white")) end)
	done:SetScript("OnLeave", function() word:SetTextColor(T:RGB("accent")) end)
	paintHeads()
end

-- Quatrième cou (maquette validée le 03/12/2026) : il sort du contour turquoise de la tuile par une base évasée
-- (texture), s'affine, puis s'épaissit doucement en arc jusqu'à une tête d'hydre (texture tournée selon la courbe)
-- dont la pointe touche le cadre de l'élément choisi (demande du joueur, 03/12/2026 : sur la fenêtre, pas sur le
-- panneau). Refait seulement quand la barre ou l'élément bougent.
local SEG = 36
local BASE_W, BASE_H = 38, 22 -- base évasée (unités de l'écran)
local HEAD = 26               -- taille de la tête
local neckLines, neckKey = {}, nil
local neckBase, neckHead

local function hideNeck()
	for _, l in ipairs(neckLines) do l:Hide() end
	if neckBase then neckBase:Hide() end
	if neckHead then neckHead:Hide() end
	neckKey = nil
end

local function drawNeck()
	local m = selected
	if not (m and m:IsShown() and bar and bar:IsShown()) then return hideNeck() end
	local lx, ly = bar.logo:GetCenter()
	local pl, pt, pr, pb = m:GetLeft(), m:GetTop(), m:GetRight(), m:GetBottom()
	if not (lx and pl) then return end
	local key = ("%d:%d:%d:%d:%d"):format(math.floor(lx), math.floor(ly), math.floor(pl), math.floor(pt),
		math.floor(pr))
	if key == neckKey then return end
	neckKey = key
	if not neckBase then
		neckBase = overlay:CreateTexture(nil, "ARTWORK")
		neckBase:SetTexture(T.tex.neckBase)
		neckBase:SetVertexColor(T:RGB("accent"))
		neckBase:SetSize(BASE_W, BASE_H)
		neckHead = overlay:CreateTexture(nil, "ARTWORK", nil, 1)
		neckHead:SetTexture(T.tex.head)
		neckHead:SetVertexColor(T:RGB("accent"))
		neckHead:SetSize(HEAD, HEAD)
	end
	-- côté du logo tourné vers l'élément ; la base est retournée si l'élément est à gauche
	local right = pl + (pr - pl) / 2 > lx
	local side = right and 1 or -1
	local edge = lx + side * (LOGO / 2 - 1) -- 1 sous le contour : pas de fente
	neckBase:ClearAllPoints()
	neckBase:SetPoint(right and "LEFT" or "RIGHT", overlay, "BOTTOMLEFT", edge, ly)
	neckBase:SetTexCoord(right and 0 or 1, right and 1 or 0, 0, 1)
	neckBase:Show()
	-- arrivée : la pointe de la tête sur le haut (ou le bas) du cadre, près de son bord proche (au bout de son nom)
	local x0, y0 = edge + side * (BASE_W - 1), ly
	local inset = math.min(120, (pr - pl) / 2)
	local tipX = right and pl + inset or pr - inset
	local tipY = pt < ly and pt or pb
	local dir = tipY < y0 and -1 or 1 -- la courbe finit verticale : vers le bas (-1) ou le haut
	local x3, y3 = tipX, tipY - dir * HEAD * 0.62 -- bout du cou, dans le crâne
	-- courbe douce (cubique) : part à l'horizontale, finit à la verticale
	local reach = math.sqrt((x3 - x0) ^ 2 + (y3 - y0) ^ 2) * 0.45
	local ax, ay = x0 + side * reach, y0
	local bx, by = x3, y3 - (y3 - y0) * 0.45
	local px, py = x0, y0
	for k = 1, SEG do
		local u = k / SEG
		local v = 1 - u
		local nx = v * v * v * x0 + 3 * v * v * u * ax + 3 * v * u * u * bx + u * u * u * x3
		local ny = v * v * v * y0 + 3 * v * v * u * ay + 3 * v * u * u * by + u * u * u * y3
		local l = neckLines[k]
		if not l then
			l = overlay:CreateLine(nil, "ARTWORK")
			l:SetTexture(T.tex.neck)
			l:SetVertexColor(T:RGB("accent"))
			neckLines[k] = l
		end
		l:SetThickness(3 + 2.5 * u) -- fin à la base, plus épais vers la tête
		l:SetStartPoint("BOTTOMLEFT", overlay, px, py)
		l:SetEndPoint("BOTTOMLEFT", overlay, nx, ny)
		l:Show()
		px, py = nx, ny
	end
	-- tête : la texture pointe vers la droite ; tournée vers le bas ou le haut, centrée un peu avant la pointe
	neckHead:ClearAllPoints()
	neckHead:SetPoint("CENTER", overlay, "BOTTOMLEFT", tipX, tipY - dir * HEAD * 0.47)
	neckHead:SetRotation(dir * math.pi / 2)
	neckHead:Show()
end

---------------------------------------------------------------------------
-- Ouvrir, fermer
---------------------------------------------------------------------------
local function build()
	overlay = CreateFrame("Frame", "HydreEditMode", _G.UIParent)
	overlay:SetAllPoints(_G.UIParent)
	overlay:SetFrameStrata("DIALOG")
	overlay:EnableMouse(true)
	overlay:EnableKeyboard(true)
	local shade = overlay:CreateTexture(nil, "BACKGROUND")
	shade:SetAllPoints()
	shade:SetColorTexture(0, 0, 0, 0.45)
	overlay.shade = shade
	overlay.axisV = overlay:CreateTexture(nil, "BACKGROUND", nil, 2)
	overlay.axisV:SetColorTexture(T:RGB("label"))
	overlay.axisV:SetWidth(1)
	overlay.axisV:SetPoint("TOP")
	overlay.axisV:SetPoint("BOTTOM")
	overlay.axisH = overlay:CreateTexture(nil, "BACKGROUND", nil, 2)
	overlay.axisH:SetColorTexture(T:RGB("label"))
	overlay.axisH:SetHeight(1)
	overlay.axisH:SetPoint("LEFT")
	overlay.axisH:SetPoint("RIGHT")
	overlay.guideV = overlay:CreateTexture(nil, "OVERLAY")
	overlay.guideV:SetColorTexture(T:RGB("accent"))
	overlay.guideV:SetSize(1, 4000)
	overlay.guideV:Hide()
	overlay.guideH = overlay:CreateTexture(nil, "OVERLAY")
	overlay.guideH:SetColorTexture(T:RGB("accent"))
	overlay.guideH:SetSize(4000, 1)
	overlay.guideH:Hide()
	-- clic dans le vide : plus rien de choisi ; Échap : sortie (les autres touches passent au jeu)
	overlay:SetScript("OnMouseDown", function() choose(nil) end)
	overlay:SetScript("OnUpdate", drawNeck) -- le cou suit la barre et le panneau (rien à refaire s'ils n'ont pas bougé)
	overlay:SetScript("OnKeyDown", function(self, key)
		if key == "ESCAPE" then
			self:SetPropagateKeyboardInput(false)
			E:Exit()
		elseif KEYS[key] and selected and selected:IsShown() then
			-- flèches du clavier : l'élément choisi bouge (1 pixel, Maj : 10) ; sans élément choisi, elles vont au jeu
			self:SetPropagateKeyboardInput(false)
			nudge(KEYS[key])
		else
			self:SetPropagateKeyboardInput(true)
		end
	end)
	buildBar()
	buildPanel()
	overlay:Hide()
end

function E:IsActive() return active end
function E:IsTesting() return testing end

function E:Enter()
	if active then return end
	if InCombatLockdown() then
		Hydre:Print(L.EDIT_COMBAT)
		return
	end
	if #order == 0 then
		Hydre:Print(L.EDIT_NOTHING)
		return
	end
	if not overlay then build() end
	active = true
	local W = Hydre.Window
	wasOpen = W and W.frame and W.frame:IsShown() or false
	if wasOpen then W.frame:Hide() end
	for _, m in pairs(movers) do m:Hide() end
	for _, key in ipairs(order) do mover(defs[key]) end
	selected = nil
	choose(nil)
	overlay:Show()
	if not placeSaved(bar, "editBarPos") then
		bar:ClearAllPoints()
		bar:SetPoint("TOP", overlay, "TOP", 0, -10)
	end
	paintHeads()
	drawGrid()
	Hydre:On("PLAYER_REGEN_DISABLED", E, function() E:Exit() end)
end

function E:Exit()
	if not active then return end
	setTest(false) -- les exemples partent avant que les éléments reprennent leur place
	active = false
	Hydre:Off("PLAYER_REGEN_DISABLED", E)
	selected = nil
	if bar and bar.ask then bar.ask:Hide() end
	if overlay then overlay:Hide() end
	for _, key in ipairs(order) do self:Place(key) end
	if wasOpen and Hydre.Window.frame then Hydre.Window.frame:Show() end
	wasOpen = false
end

function E:Toggle()
	if active then self:Exit() else self:Enter() end
end
