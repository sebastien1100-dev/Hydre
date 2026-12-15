-- Hydre, module Interface (0.7.32) : nouvelle section du menu de gauche. Rubrique « Micro-menu » (maquette validée :
-- docs/maquette-micro-menu-reglages.png) : raccourcis rangés par glisser-déposer (la barre telle qu'à l'écran, la
-- ligne des raccourcis possibles dessous), affichage et repères. Rubrique « Curseur » (0.7.45, Cursor.lua,
-- docs/maquette-curseur.png) : cercle autour de la souris. Ne dépend que du noyau.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local GetCursorPosition = _G.GetCursorPosition
local date = _G.date

local MM = Hydre.Interface.MicroMenu
local CU = Hydre.Interface.Cursor
local C = Hydre.Interface.Calc

local module
local COL_Y, LEFT_W, RX, ROW = 300, 380, 470, 50

---------------------------------------------------------------------------
-- Raccourcis : glisser-déposer (de la ligne vers la barre : ajouter ; de la barre vers la ligne : retirer ; sur la
-- barre : changer de place, du même côté de l'heure ou de l'autre)
---------------------------------------------------------------------------
-- 0.7.129 : barre moins haute, et place pour deux rangées de raccourcis possibles (une seule débordait à droite)
local SC_Y, BOX_Y, BOX_H = 58, 80, 54
local POS_Y, POS_BOX_Y, POS_BOX_H = 150, 172, 118
local POS_ROW = 56
local STEP, ICON, H, CLOCK_W, GAP, PAD = 34, 20, 34, 70, 6, 5
local POS_STEP = 92

local ed -- éditeur : { box, clock, tiles, pos, buttons, marker, drag }

local function db() return C:Normalize(module.db) end

local function cursor(frame)
	local x, y = GetCursorPosition()
	local k = frame:GetEffectiveScale()
	return x / k - frame:GetLeft(), y / k - frame:GetBottom()
end

local function without(list, key)
	local out = {}
	for _, k in ipairs(list) do if k ~= key then out[#out + 1] = k end end
	return out
end

-- Où tomberait le raccourci (côté, place depuis l'heure) ; nil hors de la barre.
local function dropSpot(left, right)
	local box = ed.box
	local x, y = cursor(box)
	if y < 0 or y > BOX_H or x < 0 or x > box:GetWidth() then return nil end
	local mid = box:GetWidth() / 2
	local edge = CLOCK_W / 2 + GAP + PAD
	if x < mid then
		return "left", math.max(1, math.min(#left + 1, math.floor((mid - edge - x) / STEP + 0.5) + 1))
	end
	return "right", math.max(1, math.min(#right + 1, math.floor((x - mid - edge) / STEP + 0.5) + 1))
end

local function overPossible()
	local x, y = cursor(ed.pos)
	return x >= 0 and y >= 0 and x <= ed.pos:GetWidth() and y <= POS_BOX_H
end

local drawEditor

-- Lâché : sur la barre, le raccourci y prend place ; sur la ligne des possibles, il est retiré ; ailleurs, rien ne
-- change. L'icône elle-même suit la souris pendant le glisser (jamais cachée : sinon le jeu ne lui dit pas qu'on lâche).
local function finishDrag()
	local drag = ed.drag
	if not drag then return end
	ed.drag = nil
	ed.marker:Hide()
	local b = ed.buttons[drag.key]
	if b then
		b:SetScript("OnUpdate", nil)
		b:SetFrameLevel(ed.box:GetFrameLevel() + 5)
	end
	local d = module.db
	if ed.box:IsMouseOver(10, -10, 0, 0) then
		local side, at = dropSpot(drag.left, drag.right)
		if side then
			table.insert(drag[side], at or 1, drag.key)
			d.left, d.right = drag.left, drag.right
		end
	elseif ed.pos:IsMouseOver(10, -10, 0, 0) or overPossible() then
		d.left, d.right = drag.left, drag.right -- retiré de la barre
	end
	drawEditor()
	MM:Apply()
end

-- Pendant le glisser : l'icône sous la souris, le trait blanc à la place où elle tomberait.
local function dragUpdate(self)
	if not _G.IsMouseButtonDown("LeftButton") then finishDrag() return end
	local x, y = GetCursorPosition()
	local k = self:GetEffectiveScale()
	self:ClearAllPoints()
	self:SetPoint("CENTER", _G.UIParent, "BOTTOMLEFT", x / k, y / k)
	local drag = ed.drag
	if not drag then return end
	local side, at = nil, nil
	if ed.box:IsMouseOver(10, -10, 0, 0) then side, at = dropSpot(drag.left, drag.right) end
	if side then
		local mid = ed.box:GetWidth() / 2
		local off = CLOCK_W / 2 + GAP + PAD + (at - 1) * STEP
		ed.marker:ClearAllPoints()
		ed.marker:SetPoint("CENTER", ed.box, "LEFT", side == "left" and (mid - off) or (mid + off), 0)
		ed.marker:Show()
	else
		ed.marker:Hide()
	end
end

local function edButton(key)
	local b = ed.buttons[key]
	if b then return b end
	local s = MM.SHORTCUTS[key]
	b = CreateFrame("Button", nil, ed.frame)
	b.key = key
	b:SetSize(STEP, STEP)
	-- au-dessus des tuiles de la barre (sinon cachées dessous : 0.7.32)
	b:SetFrameLevel(ed.box:GetFrameLevel() + 5)
	-- survol : petit trait de la couleur de classe sous l'icône (0.7.125, docs/maquette-micro-menu-parchemin.png B)
	b.hover = b:CreateTexture(nil, "OVERLAY")
	b.hover:SetSize(10, 2)
	b.hover:SetPoint("TOP", b, "CENTER", 0, -(ICON / 2 + 3))
	b.hover:SetColorTexture(T:RGB("pclass"))
	b.hover:Hide()
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexture(s.icon)
	b.icon:SetSize(ICON, ICON)
	b.icon:SetPoint("CENTER")
	if s.color ~= false then b.icon:SetVertexColor(T:RGB("pclass")) end -- comme la barre (0.7.125)
	b.name = Widgets:Text(b, "label", "text2", s.name)
	b.name:SetPoint("TOP", b, "BOTTOM", 0, -2)
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnEnter", function(self)
		self.hover:Show()
		if MM.SHORTCUTS[self.key].color ~= false then self.icon:SetVertexColor(T:RGB("white")) end
		Widgets:ShowTooltip(self, MM.SHORTCUTS[self.key].name, self.onBar and L.MM_DRAG_TIP or L.MM_DRAG_TIP_ADD)
	end)
	b:SetScript("OnLeave", function(self)
		self.hover:Hide()
		if MM.SHORTCUTS[self.key].color ~= false then self.icon:SetVertexColor(T:RGB("pclass")) end
		Widgets:HideTooltip(self)
	end)
	b:SetScript("OnDragStart", function(self)
		Widgets:HideTooltip(self)
		local d = db()
		ed.drag = { key = self.key, left = without(d.left, self.key), right = without(d.right, self.key) }
		self.name:Hide()
		self:SetFrameLevel(ed.box:GetFrameLevel() + 30) -- au-dessus de tout le reste de la rubrique
		drawEditor()
		self:SetScript("OnUpdate", dragUpdate)
	end)
	b:SetScript("OnDragStop", function() finishDrag() end)
	ed.buttons[key] = b
	return b
end

-- Dessine la barre (raccourcis à leur place) et la ligne des raccourcis possibles.
drawEditor = function()
	if not ed then return end
	local d = db()
	local drag = ed.drag
	local left = drag and drag.left or d.left
	local right = drag and drag.right or d.right
	left, right = C:Shown(left, MM.Available), C:Shown(right, MM.Available)
	for key, b in pairs(ed.buttons) do
		if not (drag and drag.key == key) then b:Hide() end
	end
	local mid = ed.box:GetWidth() / 2
	ed.clock:SetPoint("CENTER", ed.box, "LEFT", mid, 0)
	for _, side in ipairs({ "left", "right" }) do
		local list = side == "left" and left or right
		local tile = ed.tiles[side]
		tile:SetWidth(#list * STEP + PAD * 2)
		tile:SetShown(#list > 0)
		ed[side .. "Shown"] = #list > 0
		for i, key in ipairs(list) do
			local b = edButton(key)
			b.onBar = true
			b.name:Hide()
			b:ClearAllPoints()
			local off = CLOCK_W / 2 + GAP + PAD + (i - 0.5) * STEP
			b:SetPoint("CENTER", ed.box, "LEFT", side == "left" and (mid - off) or (mid + off), 0)
			b:Show()
		end
	end
	local l = ed.leftShown and ed.tiles.left or ed.clock
	local r = ed.rightShown and ed.tiles.right or ed.clock
	ed.back:ClearAllPoints()
	ed.back:SetPoint("TOPLEFT", l, "TOPLEFT", -2, 0)
	ed.back:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 2, 0)
	local possible = C:Possible({ left = left, right = right }, MM.Available)
	local n = 0
	-- autant par rangée que la largeur le permet, puis à la ligne (0.7.129)
	local w = ed.pos:GetWidth() or 0
	if w < 200 then w = 870 end -- pas encore placée : largeur habituelle de la page
	local perRow = math.max(1, math.floor((w - 80) / POS_STEP) + 1)
	for _, key in ipairs(possible) do
		if not (drag and drag.key == key) then
			local b = edButton(key)
			b.onBar = false
			b.name:Show()
			b:ClearAllPoints()
			local col, rowN = n % perRow, math.floor(n / perRow)
			b:SetPoint("CENTER", ed.pos, "TOPLEFT", 40 + col * POS_STEP, -(26 + rowN * POS_ROW))
			b:Show()
			n = n + 1
		end
	end
	ed.none:SetShown(n == 0)
	ed.count:SetText(T:SmallCaps(L.MM_COUNT:format(#left + #right, #possible)))
	ed.clockText:SetText(date("%H:%M"))
end

local function buildEditor(frame)
	ed = { frame = frame, buttons = {}, tiles = {} }
	local l = Widgets:Label(frame, L.MM_SHORTCUTS)
	l:SetPoint("TOPLEFT", 0, -SC_Y)
	ed.count = Widgets:Label(frame, "")
	ed.count:SetPoint("TOPRIGHT", 0, -SC_Y)
	local line = Widgets:Line(frame, "line")
	line:SetPoint("TOPLEFT", 0, -(SC_Y + 14))
	line:SetPoint("TOPRIGHT", 0, -(SC_Y + 14))
	local box = CreateFrame("Frame", nil, frame)
	box:SetPoint("TOPLEFT", 0, -BOX_Y)
	box:SetPoint("TOPRIGHT", 0, -BOX_Y)
	box:SetHeight(BOX_H)
	local bg = box:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.22) -- léger creux : le parchemin se voit dessous (0.7.127)
	ed.box = box
	-- un seul bloc de parchemin aux bords rongés derrière la barre, comme en jeu (0.7.131)
	ed.back = CreateFrame("Frame", nil, box)
	Widgets:Parchment(ed.back, "bar")
	local function tile(w)
		local t = CreateFrame("Frame", nil, box)
		t:SetSize(w, H)
		return t
	end
	ed.clock = tile(CLOCK_W)
	ed.clockText = Widgets:Text(ed.clock, "strong", "text")
	ed.clockText:SetPoint("CENTER")
	ed.tiles.left = tile(10)
	ed.tiles.left:SetPoint("RIGHT", ed.clock, "LEFT", -GAP, 0)
	ed.tiles.right = tile(10)
	ed.tiles.right:SetPoint("LEFT", ed.clock, "RIGHT", GAP, 0)

	local pl = Widgets:Label(frame, L.MM_POSSIBLE)
	pl:SetPoint("TOPLEFT", 0, -POS_Y)
	local pline = Widgets:Line(frame, "line")
	pline:SetPoint("TOPLEFT", 0, -(POS_Y + 14))
	pline:SetPoint("TOPRIGHT", 0, -(POS_Y + 14))
	local pos = CreateFrame("Frame", nil, frame)
	pos:SetPoint("TOPLEFT", 0, -POS_BOX_Y)
	pos:SetPoint("TOPRIGHT", 0, -POS_BOX_Y)
	pos:SetHeight(POS_BOX_H)
	local pbg = pos:CreateTexture(nil, "BACKGROUND")
	pbg:SetAllPoints()
	pbg:SetColorTexture(0, 0, 0, 0.22) -- léger creux : le parchemin se voit dessous (0.7.127)
	ed.pos = pos
	ed.none = Widgets:Text(pos, "small", "text3", L.MM_POSSIBLE_NONE)
	ed.none:SetPoint("LEFT", 16, 0)

	-- trait blanc : où l'icône glissée tombera sur la barre
	local over = CreateFrame("Frame", nil, box) -- au-dessus des tuiles
	over:SetAllPoints()
	over:SetFrameLevel(box:GetFrameLevel() + 10)
	ed.marker = over:CreateTexture(nil, "OVERLAY")
	ed.marker:SetColorTexture(T:RGB("white"))
	ed.marker:SetSize(2, H + 6)
	ed.marker:Hide()
	box:SetScript("OnSizeChanged", function() drawEditor() end)
end

local function build(frame)
	buildEditor(frame)
	local title = Widgets:Text(frame, "name", "text", L.PAGE_MM)
	title:SetPoint("TOPLEFT", 0, -17)
	local sub = Widgets:Text(frame, "small", "text2", L.MM_SUB)
	sub:SetPoint("LEFT", title, "RIGHT", 8, 0)

	frame.switches = {}
	local function column(x, label, rows)
		local l = Widgets:Label(frame, label)
		l:SetPoint("TOPLEFT", x, -COL_Y)
		local line = Widgets:Line(frame, "line")
		line:SetPoint("TOPLEFT", x, -(COL_Y + 14))
		if x == 0 then line:SetWidth(LEFT_W) else line:SetPoint("TOPRIGHT", 0, -(COL_Y + 14)) end
		local y = COL_Y + 15
		for _, r in ipairs(rows) do
			local key, name, desc = r[1], r[2], r[3]
			local t = Widgets:Text(frame, "text", "text", name)
			if desc then
				t:SetPoint("TOPLEFT", x, -(y + 9))
				local d = Widgets:Text(frame, "small", "text2", desc)
				d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3)
			else
				t:SetPoint("LEFT", frame, "TOPLEFT", x, -(y + ROW / 2))
			end
			local sw
			if key == "size" then -- taille : curseur (appliqué tout de suite, la barre n'est pas sous la souris)
				sw = Widgets:Slider(frame, {
					min = C.SIZE_MIN, max = C.SIZE_MAX, step = C.SIZE_STEP, width = 170,
					value = C:Size(module.db.btn),
					format = function(v) return L.MM_PX:format(v) end,
					onChange = function(v)
						module.db.btn = C:Size(v)
						MM:Apply()
					end,
				})
				frame.size = sw
			else
				sw = Widgets:Switch(frame, function(checked)
					module.db[key] = checked
					MM:Apply()
				end)
				sw.state:Hide()
				frame.switches[key] = sw
			end
			if x == 0 then
				sw:SetPoint("RIGHT", frame, "TOPLEFT", LEFT_W, -(y + ROW / 2))
			else
				sw:SetPoint("RIGHT", frame, "TOPRIGHT", 0, -(y + ROW / 2))
			end
			local ln = Widgets:Line(frame, "line")
			ln:SetPoint("TOPLEFT", x, -(y + ROW))
			if x == 0 then ln:SetWidth(LEFT_W) else ln:SetPoint("TOPRIGHT", 0, -(y + ROW)) end
			y = y + ROW
		end
	end
	column(0, L.MM_DISPLAY, {
		{ "show", L.MM_SHOW },
		{ "open", L.MM_OPEN, L.MM_OPEN_SUB },
		{ "realm", L.MM_REALM, L.MM_REALM_SUB },
		{ "size", L.MM_SIZE },
	})
	column(RX, L.MM_MARKS_COL, {
		{ "marks", L.MM_MARKS, L.MM_MARKS_SUB },
		{ "perf", L.MM_PERF, L.MM_PERF_SUB },
		{ "lists", L.MM_LISTS, L.MM_LISTS_SUB },
	})
end

local function onShow(frame)
	for key, sw in pairs(frame.switches or {}) do sw:SetChecked(module.db[key]) end
	if frame.size then frame.size:SetValue(C:Size(module.db.btn)) end
	drawEditor()
end

module = Hydre:RegisterModule({
	key = "interface",
	name = L.MOD_UI,
	desc = L.MOD_UI_DESC,
	defaultOn = true,
	order = 60,
	defaults = {
		show = true,    -- afficher le micro-menu
		open = false,   -- raccourcis toujours ouverts (sinon au survol de l'heure)
		realm = false,  -- heure du royaume (sinon celle de l'ordinateur)
		marks = true,   -- points et nombres sur les icônes
		perf = true,    -- images par seconde et latence au survol de l'heure
		lists = true,   -- amis et guilde en ligne au survol de leur icône
		btn = 26,       -- taille des raccourcis, en pixels (20 à 50)
		-- cercle autour du curseur (Cursor.lua)
		cursorShow = true,     -- afficher le cercle
		cursorCombat = false,  -- seulement en combat
		cursorShake = true,    -- grossir quand on secoue la souris
		cursorLook = true,     -- caché pendant qu'on tourne la caméra (clic droit maintenu)
		cursorStyle = "ring",  -- ring, dot (anneau et point), halo
		cursorColor = "class", -- class, accent, white, gold, gain, loss, WARLOCK (violet)
		cursorSize = 48,       -- diamètre, en pixels
		cursorThick = 4,       -- épaisseur du trait
		cursorAlpha = 80,      -- opacité, en %
		cursorTrail = "none",  -- traînée : none, dots, line, sparks, comet (0.7.46)
		cursorTrailLen = 10,   -- longueur de la traînée (4 à 20)
		-- left, right : raccourcis de chaque côté de l'heure (créés à la première fois : Calc.lua)
	},
	pages = {
		{
			key = "micromenu",
			label = L.PAGE_MM,
			tooltip = L.PAGE_MM_TIP,
			group = 4,
			order = 1,
			build = build,
			onShow = onShow,
		},
		{
			key = "curseur",
			label = L.PAGE_CURSOR,
			tooltip = L.PAGE_CURSOR_TIP,
			group = 4,
			order = 2,
			build = function(frame) CU:BuildPage(frame) end,
			onShow = function(frame) CU:ShowPage(frame) end,
		},
	},
	OnEnable = function(self)
		MM:Start(self)
		CU:Start(self)
	end,
	OnDisable = function()
		MM:Stop()
		CU:Stop()
	end,
})
