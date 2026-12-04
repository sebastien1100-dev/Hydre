-- Hydre, module Interface (0.7.45) : cercle autour du curseur, pour ne plus perdre la souris (maquette validée :
-- docs/maquette-curseur.png). Rubrique « Curseur » sous « Micro-menu » : style (anneau, anneau et point, halo doux),
-- affichage (toujours ou en combat, grossir quand on secoue la souris, caché pendant qu'on tourne la caméra) et
-- apparence (couleur, taille, épaisseur, opacité). Le cercle est un simple cadre non protégé, au-dessus de tout,
-- qui ne prend jamais la souris. Couleur d'Hydre (turquoise) proposée à la demande du joueur.
-- Traînée (0.7.46, docs/maquette-curseur-trainee.png) : aucune, ronds, trait, étincelles, comète ; positions passées
-- de la souris (Calc.lua : TrailPush, TrailPoints), dessinées par un petit lot de textures réutilisées.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local GetCursorPosition = _G.GetCursorPosition
local GetTime = _G.GetTime

local C = Hydre.Interface.Calc
local CU = {}
Hydre.Interface.Cursor = CU

local module, driver, ring, dotTex, trailFrame
local active = false
local shake, shakeUntil, grow = {}, 0, 1
local lastX, lastY, lastSize
local hist, trailPool = {}, { tex = {}, lines = {} }

local STYLES = { "ring", "dot", "halo" }
local STYLE_NAME = { ring = "CUR_RING", dot = "CUR_DOT", halo = "CUR_HALO" }
local TRAIL_NAME = { none = "CUR_T_NONE", dots = "CUR_T_DOTS", line = "CUR_T_LINE", sparks = "CUR_T_SPARKS",
	comet = "CUR_T_COMET" }
local COLOR_NAME = { class = "CUR_C_CLASS", accent = "CUR_C_HYDRE", white = "CUR_C_WHITE", gold = "CUR_C_GOLD",
	gain = "CUR_C_GREEN", loss = "CUR_C_RED", WARLOCK = "CUR_C_VIOLET" }

local function db() return module.db end

local function colorKey(c)
	if c == "class" then
		local ok, _, cls = pcall(_G.UnitClass, "player")
		return ok and type(cls) == "string" and T.classColors[cls] and cls or "white"
	end
	if c == "accent" then return "hydre" end -- vrai turquoise, même si Hydre prend la couleur de classe
	return c or "white"
end

local function ringTexture(style, size, thick)
	if style == "halo" then return T.tex.glow end
	return T.tex["cursorRing" .. C:RingIndex(size, thick)]
end

-- Habille une paire de textures (anneau ou halo, point) : style, couleur, taille, épaisseur, opacité.
local function dress(main, center, style, color, size, thick, alpha)
	main:SetTexture(ringTexture(style, size, thick))
	local r, g, b = T:RGB(colorKey(color))
	main:SetVertexColor(r, g, b, alpha)
	main:SetSize(size, size)
	center:SetShown(style == "dot")
	center:SetVertexColor(r, g, b, alpha)
	local d = math.max(3, math.floor(thick * 2.6 + 0.5))
	center:SetSize(d, d)
end

---------------------------------------------------------------------------
-- Traînée : un lot de textures (pool) posées aux points rendus par C:TrailPoints
---------------------------------------------------------------------------
-- Aspect d'un point : texture, taille, opacité, blanc, lumineux (mélange additif). Plus marqué depuis la demande du
-- joueur (« trop diffus, peu de différence ») : ronds nets, étincelles en étoiles, comète lumineuse.
local function pointLook(kind, p, d)
	local A = (d.cursorAlpha or 80) / 100
	local size, thick = d.cursorSize or 48, d.cursorThick or 4
	if kind == "dots" then
		return T.tex.dot, math.max(5, (size * 0.2 + thick) * (1 - 0.55 * p.t)), A * (1 - p.t) ^ 0.6, false, false
	elseif kind == "sparks" then
		local s = (9 + (p.i * 37 % 10)) * (1.1 - 0.6 * p.t)
		return T.tex.spark, s, math.min(1, A * 1.25) * (1 - p.t) ^ 0.7, p.i % 3 == 0, true
	end
	return T.tex.glow, size * 1.1 * (1 - 0.55 * p.t), math.min(1, A * 1.1) * (1 - p.t) ^ 0.9, false, true
end

-- Pose la traînée ; anchor : région de référence (coin bas gauche), parent : cadre qui porte textures et traits ;
-- cx, cy : le curseur (départ du trait).
local function paint(pool, parent, anchor, pts, kind, d, cx, cy)
	local r, g, b = T:RGB(colorKey(d.cursorColor))
	local nTex, nLine = 0, 0
	if kind == "line" then -- trait continu : segments de plus en plus fins
		local A = (d.cursorAlpha or 80) / 100
		local thick = d.cursorThick or 4
		local px, py = cx, cy
		for _, p in ipairs(pts) do
			nLine = nLine + 1
			local ln = pool.lines[nLine]
			if not ln then
				ln = parent:CreateLine(nil, "ARTWORK")
				pool.lines[nLine] = ln
			end
			ln:SetColorTexture(r, g, b, A * (1 - p.t) ^ 0.8)
			ln:SetThickness(math.max(1.5, (thick * 1.6 + 2) * (1 - 0.8 * p.t)))
			ln:SetStartPoint("BOTTOMLEFT", anchor, px, py)
			ln:SetEndPoint("BOTTOMLEFT", anchor, p.x, p.y)
			ln:Show()
			px, py = p.x, p.y
		end
	else
		for _, p in ipairs(pts) do
			nTex = nTex + 1
			local tex = pool.tex[nTex]
			if not tex then
				tex = parent:CreateTexture(nil, "ARTWORK")
				pool.tex[nTex] = tex
			end
			local file, sz, alpha, white, glow = pointLook(kind, p, d)
			tex:SetTexture(file)
			tex:SetBlendMode(glow and "ADD" or "BLEND")
			tex:SetSize(sz, sz)
			if white then tex:SetVertexColor(1, 1, 1, alpha) else tex:SetVertexColor(r, g, b, alpha) end
			tex:ClearAllPoints()
			tex:SetPoint("CENTER", anchor, "BOTTOMLEFT", p.x, p.y)
			tex:Show()
		end
	end
	for i = nTex + 1, #pool.tex do pool.tex[i]:Hide() end
	for i = nLine + 1, #pool.lines do pool.lines[i]:Hide() end
end

---------------------------------------------------------------------------
-- Le cercle
---------------------------------------------------------------------------
local function build()
	driver = CreateFrame("Frame", nil, _G.UIParent) -- toujours montré : fait vivre OnUpdate même cercle caché
	ring = CreateFrame("Frame", "HydreCursorRing", _G.UIParent)
	ring:SetFrameStrata("TOOLTIP")
	ring:SetFrameLevel(9000)
	ring:SetSize(48, 48)
	ring:EnableMouse(false)
	ring.tex = ring:CreateTexture(nil, "OVERLAY")
	ring.tex:SetPoint("CENTER")
	dotTex = ring:CreateTexture(nil, "OVERLAY", nil, 1)
	dotTex:SetTexture(T.tex.dot)
	dotTex:SetPoint("CENTER")
	ring.dot = dotTex
	trailFrame = CreateFrame("Frame", nil, _G.UIParent) -- juste sous le cercle
	trailFrame:SetFrameStrata("TOOLTIP")
	trailFrame:SetFrameLevel(8990)
	trailFrame:SetAllPoints(_G.UIParent)
	trailFrame:EnableMouse(false)
end

local function hideTrail()
	for _, tex in ipairs(trailPool.tex) do tex:Hide() end
	for _, ln in ipairs(trailPool.lines) do ln:Hide() end
end

local function wanted()
	local d = db()
	if not d.cursorShow then return false end
	if d.cursorLook and _G.IsMouselooking and _G.IsMouselooking() then return false end
	if d.cursorCombat then
		local ok, fight = pcall(_G.UnitAffectingCombat, "player")
		return ok and fight == true
	end
	return true
end

local function onUpdate(_, elapsed)
	if not active then return end
	local d = db()
	local s = _G.UIParent:GetEffectiveScale()
	local x, y = GetCursorPosition()
	x, y = x / s, y / s
	local now = GetTime()
	if d.cursorShow and d.cursorShake and C:Shake(shake, x, y, now) then shakeUntil = now + 0.7 end
	local target = now < shakeUntil and 2.5 or 1
	grow = grow + (target - grow) * math.min(1, elapsed * 12)
	if math.abs(grow - target) < 0.01 then grow = target end
	-- secouer la souris la montre aussi quand le cercle n'est prévu qu'en combat
	local show = wanted() or (d.cursorShow and grow > 1.05 and not (_G.IsMouselooking and _G.IsMouselooking()))
	ring:SetShown(show)
	local kind = d.cursorTrail or "none"
	local len = d.cursorTrailLen or 10
	if kind ~= "none" then C:TrailPush(hist, x, y, now, C:TrailLife(len)) end
	if not show then return hideTrail() end
	if kind == "none" then
		hideTrail()
	else
		paint(trailPool, trailFrame, _G.UIParent, C:TrailPoints(hist, now, kind, len, x, y), kind, d, x, y)
	end
	if x ~= lastX or y ~= lastY then
		ring:ClearAllPoints()
		ring:SetPoint("CENTER", _G.UIParent, "BOTTOMLEFT", x, y)
		lastX, lastY = x, y
	end
	local size = math.floor((d.cursorSize or 48) * grow + 0.5)
	if size ~= lastSize then
		ring:SetSize(size, size)
		ring.tex:SetSize(size, size)
		lastSize = size
	end
end

-- Réglages changés : textures et couleurs reposées.
function CU:Apply()
	if not (active and ring) then return end
	local d = db()
	dress(ring.tex, ring.dot, d.cursorStyle, d.cursorColor, d.cursorSize or 48, d.cursorThick or 4,
		(d.cursorAlpha or 80) / 100)
	lastSize = nil
end

function CU:Start(mod)
	module, active = mod, true
	if not ring then build() end
	driver:SetScript("OnUpdate", onUpdate)
	self:Apply()
end

function CU:Stop()
	active = false
	if driver then driver:SetScript("OnUpdate", nil) end
	if ring then ring:Hide() end
	hideTrail()
	hist = {}
end

---------------------------------------------------------------------------
-- Rubrique « Curseur »
---------------------------------------------------------------------------
local COL_Y, LEFT_W, RX, ROW, SROW = 272, 380, 470, 44, 42
local BOX_Y, BOX_H = 70, 70     -- bande des styles du cercle
local TRAIL_Y, TRAIL_H = 182, 70 -- bande des traînées

-- Traînée d'exemple dans une case de l'aperçu : la souris vient de la gauche, en courbe (coordonnées de la case).
local function previewTrail(t, kind, d)
	local cx, cy = t:GetWidth() / 2 + 40, TRAIL_H / 2 + 6
	local len = d.cursorTrailLen or 10
	local life = C:TrailLife(len)
	local h = {}
	for k = 20, 0, -1 do
		local a = k / 20
		h[#h + 1] = { x = cx - 120 * a, y = cy - 12 * math.sin(a * 3.1) - 3 * a, t = 1 - life * a }
	end
	paint(t.pool, t, t, C:TrailPoints(h, 1, kind, len, cx, cy), kind, d, cx, cy)
	t.ring:ClearAllPoints()
	t.ring:SetPoint("CENTER", t, "BOTTOMLEFT", cx, cy)
	t.ringDot:ClearAllPoints()
	t.ringDot:SetPoint("CENTER", t.ring, "CENTER")
	t.arrow:ClearAllPoints()
	t.arrow:SetPoint("TOPLEFT", t.ring, "CENTER", 0, 0)
end

local function refreshPage(frame)
	if not (frame and frame.tiles and frame.trailLen) then return end
	local d = db()
	for _, t in ipairs(frame.tiles) do
		local on = t.style == (d.cursorStyle or "ring")
		t:SetBorderColor(on and "text" or "outer")
		t.name:SetTextColor(T:RGB(on and "white" or "text2"))
		dress(t.tex, t.dot, t.style, d.cursorColor, 44, d.cursorThick or 4, (d.cursorAlpha or 80) / 100)
	end
	for _, t in ipairs(frame.trails) do
		local on = t.kind == (d.cursorTrail or "none")
		t:SetBorderColor(on and "text" or "outer")
		t.name:SetTextColor(T:RGB(on and "white" or "text2"))
		dress(t.ring, t.ringDot, d.cursorStyle, d.cursorColor, 26, math.min(3, d.cursorThick or 4),
			(d.cursorAlpha or 80) / 100)
		previewTrail(t, t.kind, d)
	end
	for _, sw in ipairs(frame.swatches) do
		local on = sw.key == (d.cursorColor or "class")
		sw.sel:SetShown(on)
		sw.name:SetTextColor(T:RGB(on and "text" or "text3"))
		sw.dot:SetVertexColor(T:RGB(colorKey(sw.key)))
	end
	for key, s in pairs(frame.switches) do s:SetChecked(d[key]) end
	frame.size:SetValue(d.cursorSize or 48)
	frame.thick:SetValue(d.cursorThick or 4)
	frame.alpha:SetValue(d.cursorAlpha or 80)
	frame.trailLen:SetValue(d.cursorTrailLen or 10)
end

local function changed(frame)
	CU:Apply()
	refreshPage(frame)
end

function CU:BuildPage(frame)
	local title = Widgets:Text(frame, "name", "text", L.PAGE_CURSOR)
	title:SetPoint("TOPLEFT", 0, -17)
	local sub = Widgets:Text(frame, "small", "text2", L.CUR_SUB)
	sub:SetPoint("LEFT", title, "RIGHT", 8, 0)
	-- bande d'aperçu : titre à gauche, note à droite, trait, fond sombre ; les cases s'y répartissent
	local function strip(y, h, title, note, tiles)
		local pl = Widgets:Label(frame, title)
		pl:SetPoint("TOPLEFT", 0, -(y - 22))
		local pr = Widgets:Label(frame, note)
		pr:SetPoint("TOPRIGHT", 0, -(y - 22))
		local pline = Widgets:Line(frame, "line")
		pline:SetPoint("TOPLEFT", 0, -(y - 8))
		pline:SetPoint("TOPRIGHT", 0, -(y - 8))
		local box = CreateFrame("Frame", nil, frame)
		box:SetPoint("TOPLEFT", 0, -y)
		box:SetPoint("TOPRIGHT", 0, -y)
		box:SetHeight(h)
		local bg = box:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(T:RGB("outer"))
		box:SetScript("OnSizeChanged", function(self, w)
			w = w or self:GetWidth()
			for i, t in ipairs(tiles) do
				t:ClearAllPoints()
				t:SetPoint("CENTER", self, "LEFT", w / #tiles * (i - 0.5), 0)
			end
			refreshPage(frame)
		end)
		return box
	end
	local function arrowOf(t, size)
		local arrow = t:CreateTexture(nil, "OVERLAY")
		arrow:SetTexture("Interface\\CURSOR\\Point")
		arrow:SetSize(size, size)
		return arrow
	end
	-- cercle : trois styles côte à côte, clic pour choisir
	frame.tiles, frame.trails = {}, {}
	local box = strip(BOX_Y, BOX_H, L.CUR_CIRCLE, L.CUR_PREVIEW_R, frame.tiles)
	for i, style in ipairs(STYLES) do
		local t = CreateFrame("Button", nil, box)
		t:SetSize(150, BOX_H - 8)
		t.style = style
		Widgets:Border(t, "outer")
		t.tex = t:CreateTexture(nil, "ARTWORK")
		t.tex:SetPoint("CENTER", 0, 9)
		t.dot = t:CreateTexture(nil, "ARTWORK", nil, 1)
		t.dot:SetTexture(T.tex.dot)
		t.dot:SetPoint("CENTER", 0, 9)
		arrowOf(t, 18):SetPoint("TOPLEFT", t, "CENTER", 0, 9)
		t.name = Widgets:Text(t, "small", "text2", L[STYLE_NAME[style]])
		t.name:SetPoint("BOTTOM", 0, 4)
		t:SetScript("OnClick", function(self)
			db().cursorStyle = self.style
			changed(frame)
		end)
		frame.tiles[i] = t
	end
	-- traînée : cinq choix, montrés avec le cercle choisi
	local tbox = strip(TRAIL_Y, TRAIL_H, L.CUR_TRAIL, L.CUR_TRAIL_R, frame.trails)
	for i, kind in ipairs(C.TRAIL_KINDS) do
		local t = CreateFrame("Button", nil, tbox)
		t:SetSize(160, TRAIL_H - 8)
		t.kind = kind
		t.pool = { tex = {}, lines = {} }
		Widgets:Border(t, "outer")
		t.ring = t:CreateTexture(nil, "ARTWORK", nil, 2)
		t.ringDot = t:CreateTexture(nil, "ARTWORK", nil, 3)
		t.ringDot:SetTexture(T.tex.dot)
		t.arrow = arrowOf(t, 14)
		t.name = Widgets:Text(t, "small", "text2", L[TRAIL_NAME[kind]])
		t.name:SetPoint("BOTTOM", 0, 4)
		t:SetScript("OnClick", function(self)
			db().cursorTrail = self.kind
			hist = {}
			changed(frame)
		end)
		frame.trails[i] = t
	end
	-- affichage
	frame.switches = {}
	local function head(x, text)
		local l = Widgets:Label(frame, text)
		l:SetPoint("TOPLEFT", x, -COL_Y)
		local line = Widgets:Line(frame, "line")
		line:SetPoint("TOPLEFT", x, -(COL_Y + 14))
		if x == 0 then line:SetWidth(LEFT_W) else line:SetPoint("TOPRIGHT", 0, -(COL_Y + 14)) end
	end
	local function rowLine(x, y)
		local ln = Widgets:Line(frame, "line")
		ln:SetPoint("TOPLEFT", x, -y)
		if x == 0 then ln:SetWidth(LEFT_W) else ln:SetPoint("TOPRIGHT", 0, -y) end
	end
	local function rowText(x, y, name, desc)
		local t = Widgets:Text(frame, "text", "text", name)
		if desc then
			t:SetPoint("TOPLEFT", x, -(y + 9))
			local d = Widgets:Text(frame, "small", "text2", desc)
			d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3)
		else
			t:SetPoint("LEFT", frame, "TOPLEFT", x, -(y + ROW / 2))
		end
	end
	head(0, L.CUR_DISPLAY)
	local y = COL_Y + 15
	for _, r in ipairs({
		{ "cursorShow", L.CUR_SHOW },
		{ "cursorCombat", L.CUR_COMBAT, L.CUR_COMBAT_SUB },
		{ "cursorShake", L.CUR_SHAKE, L.CUR_SHAKE_SUB },
		{ "cursorLook", L.CUR_LOOK, L.CUR_LOOK_SUB },
	}) do
		rowText(0, y, r[2], r[3])
		local key = r[1]
		local sw = Widgets:Switch(frame, function(checked)
			db()[key] = checked
			changed(frame)
		end)
		sw:SetPoint("RIGHT", frame, "TOPLEFT", LEFT_W, -(y + ROW / 2))
		frame.switches[key] = sw
		rowLine(0, y + ROW)
		y = y + ROW
	end
	-- apparence
	head(RX, L.CUR_LOOKS)
	y = COL_Y + 15
	rowText(RX, y - 2, L.CUR_COLOR)
	frame.swatches = {}
	local n = #C.CURSOR_COLORS
	for i, key in ipairs(C.CURSOR_COLORS) do
		local b = CreateFrame("Button", nil, frame)
		b:SetSize(36, 46)
		b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -(n - i) * 41, -(y + 4))
		b.key = key
		b.dot = b:CreateTexture(nil, "ARTWORK")
		b.dot:SetTexture(T.tex.dot)
		b.dot:SetSize(20, 20)
		b.dot:SetPoint("TOP", 0, -4)
		b.sel = b:CreateTexture(nil, "OVERLAY")
		b.sel:SetTexture(T.tex.ring)
		b.sel:SetSize(28, 28)
		b.sel:SetPoint("CENTER", b.dot, "CENTER")
		b.sel:SetVertexColor(T:RGB("white"))
		b.name = Widgets:Text(b, "small", "text3", L[COLOR_NAME[key]])
		b.name:SetPoint("TOP", b.dot, "BOTTOM", 0, -6)
		b:SetScript("OnClick", function(self)
			db().cursorColor = self.key
			changed(frame)
		end)
		frame.swatches[i] = b
	end
	y = y + 62
	rowLine(RX, y)
	local function slider(label, range, key, fmt)
		local t = Widgets:Text(frame, "text", "text", label)
		t:SetPoint("LEFT", frame, "TOPLEFT", RX, -(y + SROW / 2))
		local s = Widgets:Slider(frame, {
			min = range.min, max = range.max, step = range.step, width = 170,
			value = db()[key],
			format = function(v) return fmt:format(v) end,
			onChange = function(v)
				db()[key] = v
				changed(frame)
			end,
		})
		s:SetPoint("RIGHT", frame, "TOPRIGHT", 0, -(y + SROW / 2))
		rowLine(RX, y + SROW)
		y = y + SROW
		return s
	end
	frame.size = slider(L.CUR_SIZE, C.CURSOR_SIZE, "cursorSize", L.MM_PX)
	frame.thick = slider(L.CUR_THICK, C.CURSOR_THICK, "cursorThick", L.MM_PX)
	frame.alpha = slider(L.CUR_ALPHA, C.CURSOR_ALPHA, "cursorAlpha", L.CUR_PCT)
	frame.trailLen = slider(L.CUR_TRAIL_LEN, C.TRAIL_LEN, "cursorTrailLen", L.CUR_TRAIL_N)
end

function CU:ShowPage(frame)
	refreshPage(frame)
end
