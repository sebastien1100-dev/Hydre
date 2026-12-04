-- Hydre, module Interface (0.7.45) : cercle autour du curseur, pour ne plus perdre la souris (maquette validée :
-- docs/maquette-curseur.png). Rubrique « Curseur » sous « Micro-menu » : style (anneau, anneau et point, halo doux),
-- affichage (toujours ou en combat, grossir quand on secoue la souris, caché pendant qu'on tourne la caméra) et
-- apparence (couleur, taille, épaisseur, opacité). Le cercle est un simple cadre non protégé, au-dessus de tout,
-- qui ne prend jamais la souris. Couleur d'Hydre (turquoise) proposée à la demande du joueur.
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

local module, driver, ring, dotTex
local active = false
local shake, shakeUntil, grow = {}, 0, 1
local lastX, lastY, lastSize

local STYLES = { "ring", "dot", "halo" }
local STYLE_NAME = { ring = "CUR_RING", dot = "CUR_DOT", halo = "CUR_HALO" }
local COLOR_NAME = { class = "CUR_C_CLASS", accent = "CUR_C_HYDRE", white = "CUR_C_WHITE", gold = "CUR_C_GOLD",
	gain = "CUR_C_GREEN", loss = "CUR_C_RED", WARLOCK = "CUR_C_VIOLET" }

local function db() return module.db end

local function colorKey(c)
	if c == "class" then
		local ok, _, cls = pcall(_G.UnitClass, "player")
		return ok and type(cls) == "string" and T.classColors[cls] and cls or "white"
	end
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
	if not show then return end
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
end

---------------------------------------------------------------------------
-- Rubrique « Curseur »
---------------------------------------------------------------------------
local COL_Y, LEFT_W, RX, ROW = 228, 380, 470, 50
local BOX_Y, BOX_H = 78, 116

local function refreshPage(frame)
	if not (frame and frame.tiles) then return end
	local d = db()
	for _, t in ipairs(frame.tiles) do
		local on = t.style == (d.cursorStyle or "ring")
		t:SetBorderColor(on and "text" or "outer")
		t.name:SetTextColor(T:RGB(on and "white" or "text2"))
		dress(t.tex, t.dot, t.style, d.cursorColor, 44, d.cursorThick or 4, (d.cursorAlpha or 80) / 100)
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
	-- aperçu : trois styles côte à côte, clic pour choisir
	local pl = Widgets:Label(frame, L.CUR_PREVIEW)
	pl:SetPoint("TOPLEFT", 0, -(BOX_Y - 22))
	local pr = Widgets:Label(frame, L.CUR_PREVIEW_R)
	pr:SetPoint("TOPRIGHT", 0, -(BOX_Y - 22))
	local pline = Widgets:Line(frame, "line")
	pline:SetPoint("TOPLEFT", 0, -(BOX_Y - 8))
	pline:SetPoint("TOPRIGHT", 0, -(BOX_Y - 8))
	local box = CreateFrame("Frame", nil, frame)
	box:SetPoint("TOPLEFT", 0, -BOX_Y)
	box:SetPoint("TOPRIGHT", 0, -BOX_Y)
	box:SetHeight(BOX_H)
	local bg = box:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("outer"))
	frame.tiles = {}
	for i, style in ipairs(STYLES) do
		local t = CreateFrame("Button", nil, box)
		t:SetSize(150, BOX_H - 16)
		t.style = style
		Widgets:Border(t, "outer")
		t.tex = t:CreateTexture(nil, "ARTWORK")
		t.tex:SetPoint("CENTER", 0, 10)
		t.dot = t:CreateTexture(nil, "ARTWORK", nil, 1)
		t.dot:SetTexture(T.tex.dot)
		t.dot:SetPoint("CENTER", 0, 10)
		local arrow = t:CreateTexture(nil, "OVERLAY")
		arrow:SetTexture("Interface\\CURSOR\\Point")
		arrow:SetSize(20, 20)
		arrow:SetPoint("TOPLEFT", t, "CENTER", 0, 10)
		t.name = Widgets:Text(t, "small", "text2", L[STYLE_NAME[style]])
		t.name:SetPoint("BOTTOM", 0, 8)
		t:SetScript("OnClick", function(self)
			db().cursorStyle = self.style
			changed(frame)
		end)
		frame.tiles[i] = t
	end
	box:SetScript("OnSizeChanged", function(self, w)
		w = w or self:GetWidth()
		for i, t in ipairs(frame.tiles) do
			t:ClearAllPoints()
			t:SetPoint("CENTER", self, "LEFT", w / 3 * (i - 0.5), 0)
		end
	end)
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
	rowText(RX, y + 4, L.CUR_COLOR)
	frame.swatches = {}
	local n = #C.CURSOR_COLORS
	for i, key in ipairs(C.CURSOR_COLORS) do
		local b = CreateFrame("Button", nil, frame)
		b:SetSize(36, 46)
		b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -(n - i) * 41, -(y + 6))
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
	y = y + 72
	rowLine(RX, y)
	local function slider(label, range, key, fmt)
		rowText(RX, y, label)
		local s = Widgets:Slider(frame, {
			min = range.min, max = range.max, step = range.step, width = 170,
			value = db()[key],
			format = function(v) return fmt:format(v) end,
			onChange = function(v)
				db()[key] = v
				changed(frame)
			end,
		})
		s:SetPoint("RIGHT", frame, "TOPRIGHT", 0, -(y + ROW / 2))
		rowLine(RX, y + ROW)
		y = y + ROW
		return s
	end
	frame.size = slider(L.CUR_SIZE, C.CURSOR_SIZE, "cursorSize", L.MM_PX)
	frame.thick = slider(L.CUR_THICK, C.CURSOR_THICK, "cursorThick", L.MM_PX)
	frame.alpha = slider(L.CUR_ALPHA, C.CURSOR_ALPHA, "cursorAlpha", L.CUR_PCT)
end

function CU:ShowPage(frame)
	refreshPage(frame)
end
