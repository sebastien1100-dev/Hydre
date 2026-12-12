-- HydreUI : pièces d'interface communes, aux couleurs du thème (les mêmes que celles d'Hydre, en copie : HydreUI
-- n'a jamais besoin d'Hydre). Chaque pièce arrive avec le premier écran qui s'en sert :
--   0.2 : texte, étiquette, traits, trait estompé, cadre de 1 px, infobulle, icône cliquable, interrupteur
--   0.4 : curseur, boutons à choix
--   0.6 : choix qu'on peut griser, menu déroulant
local UI = _G.HydreUI
local T = UI.Theme
local L = UI.L

local CreateFrame = _G.CreateFrame
local CreateColor = _G.CreateColor
local UIParent = _G.UIParent

local Widgets = {}
UI.Widgets = Widgets

---------------------------------------------------------------------------
-- Textes
---------------------------------------------------------------------------
-- Widgets:Text(parent, "small", "text2", "texte")
function Widgets:Text(parent, role, color, text, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	T:Apply(fs, role, color)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(false)
	if text then fs:SetText(text) end
	return fs
end

-- Étiquette en petites capitales espacées, gris clair : « B A R R E S »
function Widgets:Label(parent, text, color)
	return self:Text(parent, "label", color or "text2", T:SmallCaps(text))
end

---------------------------------------------------------------------------
-- Traits
---------------------------------------------------------------------------
function Widgets:Line(parent, color, layer)
	local t = parent:CreateTexture(nil, layer or "BORDER")
	t:SetColorTexture(T:RGB(color or "line"))
	t:SetHeight(1)
	return t
end

function Widgets:VLine(parent, color, layer)
	local t = parent:CreateTexture(nil, layer or "BORDER")
	t:SetColorTexture(T:RGB(color or "line"))
	t:SetWidth(1)
	return t
end

local function gradient(tex, c, fromA, toA)
	tex:SetColorTexture(1, 1, 1, 1)
	local ok = CreateColor and pcall(tex.SetGradient, tex, "HORIZONTAL",
		CreateColor(c.r, c.g, c.b, fromA), CreateColor(c.r, c.g, c.b, toA))
	if not ok then tex:SetColorTexture(c.r, c.g, c.b, 0.6) end
end

-- Trait estompé sur les côtés (séparateur des groupes du menu) : cadre à placer et dimensionner.
function Widgets:FadedLine(parent, color)
	local c = T:Color(color or "line2")
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(1)
	local left = f:CreateTexture(nil, "BORDER")
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMRIGHT", f, "BOTTOM")
	gradient(left, c, 0, 1)
	local right = f:CreateTexture(nil, "BORDER")
	right:SetPoint("TOPLEFT", f, "TOP")
	right:SetPoint("BOTTOMRIGHT")
	gradient(right, c, 1, 0)
	return f
end

-- Cadre de 1 px (quatre traits) ; frame:SetBorderColor("accent") le recolore.
function Widgets:Border(frame, color)
	local edges = {}
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local t = frame:CreateTexture(nil, "BORDER")
		if side == "TOP" or side == "BOTTOM" then
			t:SetHeight(1)
			t:SetPoint(side .. "LEFT")
			t:SetPoint(side .. "RIGHT")
		else
			t:SetWidth(1)
			t:SetPoint("TOP" .. side)
			t:SetPoint("BOTTOM" .. side)
		end
		edges[#edges + 1] = t
	end
	function frame:SetBorderColor(name)
		for _, t in ipairs(edges) do t:SetColorTexture(T:RGB(name)) end
	end
	function frame:SetBorderShown(shown)
		for _, t in ipairs(edges) do t:SetShown(shown) end
	end
	frame:SetBorderColor(color or "line2")
end

---------------------------------------------------------------------------
-- Bouton texte (0.9.2, comme celui d'Hydre) : encadré ; principal : turquoise ; autre : gris, turquoise au survol.
-- Widgets:Button(parent, texte, principal, function(self) end)
---------------------------------------------------------------------------
function Widgets:Button(parent, text, primary, onClick)
	local b = CreateFrame("Button", nil, parent)
	b.label = Widgets:Text(b, "text", primary and "accent" or "text2", text)
	b.label:SetPoint("CENTER")
	b:SetSize(math.ceil(b.label:GetStringWidth()) + 28, 26)
	Widgets:Border(b, primary and "accent" or "line2")
	b.hover = b:CreateTexture(nil, "BACKGROUND")
	b.hover:SetAllPoints()
	b.hover:SetColorTexture(T:RGB("accent"))
	b.hover:SetAlpha(0)
	b:SetScript("OnEnter", function(self)
		self.hover:SetAlpha(0.08)
		if not primary then
			self.label:SetTextColor(T:RGB("accent"))
			self:SetBorderColor("accent")
		end
	end)
	b:SetScript("OnLeave", function(self)
		self.hover:SetAlpha(0)
		if not primary then
			self.label:SetTextColor(T:RGB("text2"))
			self:SetBorderColor("line2")
		end
	end)
	if onClick then b:SetScript("OnClick", onClick) end
	return b
end

---------------------------------------------------------------------------
-- Infobulle d'HydreUI : titre et explication facultative. Cadre à nous, l'infobulle du jeu n'est pas touchée.
-- anchor : "ANCHOR_RIGHT" (par défaut), "ANCHOR_BOTTOMLEFT" (dessous, bords droits alignés), "ANCHOR_BOTTOM".
---------------------------------------------------------------------------
local TIP_PAD, TIP_GAP, TIP_MAX_W = 10, 4, 260
local tip

local function getTip()
	if tip then return tip end
	tip = CreateFrame("Frame", "HydreUITooltip", UIParent)
	tip:SetFrameStrata("TOOLTIP")
	tip:SetClampedToScreen(true)
	tip:Hide()
	tip:SetScript("OnUpdate", function(self)
		if not (self.owner and self.owner:IsVisible()) then
			self:Hide()
			self.owner = nil
		end
	end)
	local edge = tip:CreateTexture(nil, "BACKGROUND", nil, -8)
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(T:RGB("label"))
	local bg = tip:CreateTexture(nil, "BACKGROUND", nil, -7)
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	tip.title = Widgets:Text(tip, "strong", "white")
	tip.title:SetPoint("TOPLEFT", TIP_PAD, -TIP_PAD)
	tip.body = Widgets:Text(tip, "small", "text")
	tip.body:SetPoint("TOPLEFT", tip.title, "BOTTOMLEFT", 0, -TIP_GAP)
	tip.body:SetWordWrap(true)
	tip.body:SetJustifyV("TOP")
	return tip
end

local function textWidth(fs)
	return fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
end

function Widgets:ShowTooltip(owner, title, text, anchor)
	local t = getTip()
	t.owner = owner
	t:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale()) -- même échelle que la fenêtre
	t.title:SetText(title)
	local w = textWidth(t.title)
	local h = t.title:GetStringHeight()
	if text and text ~= "" then
		t.body:SetWidth(TIP_MAX_W)
		t.body:SetText(text)
		local bw = math.min(TIP_MAX_W, textWidth(t.body))
		t.body:SetWidth(bw)
		w = math.max(w, bw)
		h = h + TIP_GAP + t.body:GetStringHeight()
		t.body:Show()
	else
		t.body:Hide()
	end
	t:SetSize(math.ceil(w) + TIP_PAD * 2, math.ceil(h) + TIP_PAD * 2)
	t:ClearAllPoints()
	if anchor == "ANCHOR_BOTTOMLEFT" then
		t:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -6)
	elseif anchor == "ANCHOR_BOTTOM" then
		t:SetPoint("TOP", owner, "BOTTOM", 0, -6)
	else
		t:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 0)
	end
	t:Show()
	return t
end

function Widgets:HideTooltip(owner)
	if tip and tip.owner == owner then
		tip:Hide()
		tip.owner = nil
	end
end

function Widgets:SetTooltip(frame, title, text, anchor)
	frame:HookScript("OnEnter", function(f) Widgets:ShowTooltip(f, title, text, anchor) end)
	frame:HookScript("OnLeave", function(f) Widgets:HideTooltip(f) end)
end

---------------------------------------------------------------------------
-- Icône cliquable (coin de la fenêtre) : texture blanche teintée ; btn:SetColor(repos, survol).
---------------------------------------------------------------------------
function Widgets:IconButton(parent, texture, size, color)
	local btn = CreateFrame("Button", nil, parent)
	btn:SetSize(size + 8, size + 8)
	local icon = btn:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(texture)
	icon:SetSize(size, size)
	icon:SetPoint("CENTER")
	btn.icon = icon
	btn.color = color or "text3"
	btn.hoverColor = "text"

	function btn:Refresh(hover)
		self.icon:SetVertexColor(T:RGB(hover and self.hoverColor or self.color))
	end

	function btn:SetColor(name, hoverName)
		self.color = name
		self.hoverColor = hoverName or "text"
		self:Refresh(self:IsMouseOver())
	end

	btn:SetScript("OnEnter", function(b) b:Refresh(true) end)
	btn:SetScript("OnLeave", function(b) b:Refresh(false) end)
	btn:Refresh(false)
	return btn
end

---------------------------------------------------------------------------
-- Interrupteur : piste pleine ; activé = turquoise, bouton blanc à droite, coche ; coupé = piste grise, bouton
-- clair à gauche, petit trait. L'état est écrit à gauche (« Activé » / « Désactivé »).
-- local sw = Widgets:Switch(parent, function(checked) end) ; sw:SetChecked(true)
---------------------------------------------------------------------------
local SW_W, SW_H, SW_PAD = 40, 21, 2

function Widgets:Switch(parent, onChange)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(SW_W, SW_H)
	b.onChange = onChange

	b.track = b:CreateTexture(nil, "ARTWORK")
	b.track:SetTexture(T.tex.pill)
	b.track:SetAllPoints()

	b.mark = b:CreateTexture(nil, "ARTWORK", nil, 1)
	b.mark:SetSize(11, 11)

	b.knob = b:CreateTexture(nil, "OVERLAY")
	b.knob:SetTexture(T.tex.dot)
	b.knob:SetSize(SW_H - SW_PAD * 2, SW_H - SW_PAD * 2)

	b.state = Widgets:Text(b, "label", "text2")
	b.state:SetPoint("RIGHT", b, "LEFT", -10, 0)
	b.state:SetJustifyH("RIGHT")

	function b:SetChecked(checked)
		self.checked = checked and true or false
		self.knob:ClearAllPoints()
		self.mark:ClearAllPoints()
		if self.checked then
			self.track:SetVertexColor(T:RGB("accent"))
			self.knob:SetPoint("RIGHT", -SW_PAD, 0)
			self.knob:SetVertexColor(T:RGB("white"))
			self.mark:SetTexture(T.tex.check)
			self.mark:SetPoint("LEFT", 5, 0)
			self.mark:SetVertexColor(T:RGB("bg"))
			self.state:SetText(L.STATE_ON)
			self.state:SetTextColor(T:RGB("text2"))
		else
			self.track:SetVertexColor(T:RGB("label"))
			self.knob:SetPoint("LEFT", SW_PAD, 0)
			self.knob:SetVertexColor(T:RGB("text"))
			self.mark:SetTexture(T.tex.dash)
			self.mark:SetPoint("RIGHT", -5, 0)
			self.mark:SetVertexColor(T:RGB("text"))
			self.state:SetText(L.STATE_OFF)
			self.state:SetTextColor(T:RGB("text3"))
		end
	end

	function b:GetChecked()
		return self.checked
	end

	b:SetScript("OnClick", function(self)
		self:SetChecked(not self.checked)
		local PlaySound, SOUNDKIT = _G.PlaySound, _G.SOUNDKIT
		if PlaySound and SOUNDKIT then
			pcall(PlaySound, self.checked and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
				or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		end
		if self.onChange then self.onChange(self.checked) end
	end)
	b:SetScript("OnEnter", function(self) self.track:SetAlpha(1) end)
	b:SetScript("OnLeave", function(self) self.track:SetAlpha(0.9) end)
	b.track:SetAlpha(0.9)
	b:SetChecked(false)
	return b
end

---------------------------------------------------------------------------
-- Curseur (0.4, comme celui d'Hydre) : piste fine grise, partie remplie turquoise, bouton rond blanc ; valeur dans
-- une case encadrée à droite, où l'on peut aussi la taper (remise dans les bornes).
-- Widgets:Slider(parent, { min, max, step, width, value, format = function(v) end, onChange = function(v, final) end })
---------------------------------------------------------------------------
function Widgets:Slider(parent, opts)
	local holder = CreateFrame("Frame", nil, parent)
	local width = opts.width or 200
	holder:SetSize(width + 16 + 59, 24)

	local s = CreateFrame("Slider", nil, holder)
	s:SetOrientation("HORIZONTAL")
	s:SetSize(width, 16)
	s:SetPoint("LEFT")
	s:SetMinMaxValues(opts.min, opts.max)
	s:SetValueStep(opts.step or 1)
	if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
	s:SetHitRectInsets(0, 0, -4, -4)

	local track = s:CreateTexture(nil, "BACKGROUND")
	track:SetHeight(3)
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetColorTexture(T:RGB("label"))

	local thumb = s:CreateTexture(nil, "OVERLAY")
	thumb:SetTexture(T.tex.dot)
	thumb:SetSize(13, 13)
	thumb:SetVertexColor(T:RGB("white"))
	s:SetThumbTexture(thumb)

	local fill = s:CreateTexture(nil, "ARTWORK")
	fill:SetHeight(3)
	fill:SetPoint("LEFT", track, "LEFT")
	fill:SetPoint("RIGHT", thumb, "CENTER")
	fill:SetColorTexture(T:RGB("accent"))

	local box = CreateFrame("EditBox", nil, holder)
	box:SetSize(59, 24)
	box:SetPoint("RIGHT")
	box:SetAutoFocus(false)
	box:SetJustifyH("RIGHT")
	box:SetTextInsets(6, 9, 0, 0)
	box:SetMaxLetters(4)
	T:Apply(box, "text", "text")
	-- valeur affichée par un texte posé sur la case (le champ de saisie ne sert que pendant la frappe)
	local shown = Widgets:Text(holder, "text", "text")
	shown:SetPoint("RIGHT", box, "RIGHT", -9, 0)
	shown:SetJustifyH("RIGHT")
	local boxBg = holder:CreateTexture(nil, "BACKGROUND")
	boxBg:SetAllPoints(box)
	boxBg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(box, "line2")

	local fmt = opts.format or tostring
	local step = opts.step or 1
	local function snap(v)
		v = math.floor((v - opts.min) / step + 0.5) * step + opts.min
		return math.max(opts.min, math.min(opts.max, v))
	end

	function holder:SetValue(v)
		v = snap(v)
		self.value = v
		s.updating = true
		s:SetValue(v)
		s.updating = false
		shown:SetText(fmt(v))
	end

	function holder:GetValue() return self.value end

	local function changed(final)
		if opts.onChange then opts.onChange(holder.value, final) end
	end

	s:SetScript("OnValueChanged", function(self, v)
		if self.updating then return end
		v = snap(v)
		if v == holder.value then return end
		holder.value = v
		shown:SetText(fmt(v))
		changed(false)
	end)
	s:SetScript("OnMouseUp", function() changed(true) end)
	s:SetScript("OnEnter", function() thumb:SetVertexColor(T:RGB("accent")) end)
	s:SetScript("OnLeave", function() thumb:SetVertexColor(T:RGB("white")) end)

	box:SetScript("OnEditFocusGained", function(self)
		shown:Hide()
		self:SetText(tostring(holder.value or ""))
		self:HighlightText()
		self:SetBorderColor("accent")
	end)
	box:SetScript("OnEditFocusLost", function(self)
		self:SetText("")
		shown:SetText(fmt(holder.value))
		shown:Show()
		self:SetBorderColor("line2")
	end)
	box:SetScript("OnEnterPressed", function(self)
		local n = tonumber((self:GetText() or ""):match("%-?%d+"))
		if n then
			holder:SetValue(n)
			changed(true)
		end
		self:ClearFocus()
	end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

	holder:SetValue(opts.value or opts.min)
	return holder
end

---------------------------------------------------------------------------
-- Boutons à choix (0.4, docs/maquette-ui-cadres-reglages.png : « joueur | cible | les deux ») : une case encadrée,
-- un choix par case séparé d'un trait fin ; le choix actif sur fond sombre, en blanc ; les autres en gris clair,
-- turquoise au survol. local c = Widgets:Choice(parent, { { value, text }, ... }, function(value) end)
-- c:SetValue(value)
---------------------------------------------------------------------------
local CHOICE_H, CHOICE_PAD = 24, 14

function Widgets:Choice(parent, items, onChange)
	local f = CreateFrame("Frame", nil, parent)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(f, "line2")
	f.buttons = {}
	local x = 1
	for i, it in ipairs(items) do
		local b = CreateFrame("Button", nil, f)
		b.value = it[1]
		b.sel = b:CreateTexture(nil, "BACKGROUND", nil, 1)
		b.sel:SetAllPoints()
		b.sel:SetColorTexture(T:RGB("bg"))
		b.text = Widgets:Text(b, "text", "text2", it[2])
		b.text:SetPoint("CENTER")
		local w = math.ceil(b.text:GetStringWidth()) + CHOICE_PAD * 2
		b:SetSize(w, CHOICE_H - 2)
		b:SetPoint("TOPLEFT", x, -1)
		x = x + w
		if i < #items then
			local sep = Widgets:VLine(f, "line2")
			sep:SetPoint("TOPLEFT", x, -1)
			sep:SetPoint("BOTTOMLEFT", x, 1)
			x = x + 1
		end
		b:SetScript("OnClick", function(self)
			if self.disabled then return end
			f:SetValue(self.value)
			if onChange then onChange(self.value) end
		end)
		b:SetScript("OnEnter", function(self)
			if self.value ~= f.value and not self.disabled then self.text:SetTextColor(T:RGB("accent")) end
			if self.tip then Widgets:ShowTooltip(self, self.tip[1], self.tip[2], "ANCHOR_BOTTOM") end
		end)
		b:SetScript("OnLeave", function(self)
			Widgets:HideTooltip(self) -- (0.7.2 : l'infobulle restait, son « HookScript » était remplacé ici)
			f:SetValue(f.value)
		end)
		f.buttons[i] = b
	end
	f:SetSize(x + 1, CHOICE_H)

	function f:SetValue(v)
		self.value = v
		for _, b in ipairs(self.buttons) do
			local on = b.value == v
			b.sel:SetShown(on)
			b.text:SetTextColor(T:RGB(on and "white" or "text2"))
			b.text:SetAlpha(b.disabled and 0.35 or 1)
		end
	end

	-- c:SetEnabled(value, false, titre, explication) : choix grisé, sans effet au clic ; infobulle qui dit pourquoi
	function f:SetEnabled(v, enabled, tipTitle, tipText)
		for _, b in ipairs(self.buttons) do
			if b.value == v then
				b.disabled = not enabled
				b.tip = (not enabled and tipTitle) and { tipTitle, tipText } or nil
			end
		end
		self:SetValue(self.value)
	end
	return f
end

---------------------------------------------------------------------------
-- Menu déroulant (0.6, comme celui d'Hydre) : case encadrée (fond d'icône), texte du choix et petite flèche ; clic :
-- la liste dessous. local d = Widgets:Dropdown(parent, 200, { { value, text }, ... }, function(value) end)
-- d:SetValue(value)
---------------------------------------------------------------------------
local openList
function Widgets:Dropdown(parent, width, items, onSelect)
	local d = CreateFrame("Button", nil, parent)
	d:SetSize(width, 24)
	local bg = d:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(d, "line2")
	d.text = Widgets:Text(d, "text", "text")
	d.text:SetPoint("LEFT", 10, 0)
	d.text:SetWidth(width - 34)
	d.arrow = Widgets:Text(d, "small", "text2", "v")
	d.arrow:SetPoint("RIGHT", -10, 0)

	function d:SetValue(v)
		self.value = v
		for _, it in ipairs(items) do
			if it[1] == v then self.text:SetText(it[2]) end
		end
	end

	d:SetScript("OnEnter", function(self) self:SetBorderColor("accent") end)
	d:SetScript("OnLeave", function(self) self:SetBorderColor("line2") end)
	d:SetScript("OnClick", function(self)
		if openList and openList:IsShown() and openList.owner == self then
			openList:Hide()
			return
		end
		if not openList then
			openList = CreateFrame("Frame", "HydreUIDropdownList", UIParent)
			openList:SetFrameStrata("TOOLTIP")
			openList:SetClampedToScreen(true)
			local lbg = openList:CreateTexture(nil, "BACKGROUND")
			lbg:SetAllPoints()
			lbg:SetColorTexture(T:RGB("tile"))
			Widgets:Border(openList, "label")
			openList.rows = {}
			openList:EnableMouse(true)
		end
		openList.owner = self
		openList:SetScale(self:GetEffectiveScale() / UIParent:GetEffectiveScale())
		openList:SetWidth(self:GetWidth())
		for _, r in ipairs(openList.rows) do r:Hide() end
		for i, it in ipairs(items) do
			local r = openList.rows[i]
			if not r then
				r = CreateFrame("Button", nil, openList)
				r:SetHeight(22)
				r.hover = r:CreateTexture(nil, "BACKGROUND")
				r.hover:SetAllPoints()
				r.hover:SetColorTexture(T:RGB("line2"))
				r.hover:Hide()
				r.text = Widgets:Text(r, "text", "text")
				r.text:SetPoint("LEFT", 10, 0)
				r:SetScript("OnEnter", function(row)
					row.hover:Show()
					row.text:SetTextColor(T:RGB("white"))
				end)
				r:SetScript("OnLeave", function(row)
					row.hover:Hide()
					row.text:SetTextColor(T:RGB(row.current and "white" or "text"))
				end)
				openList.rows[i] = r
			end
			r.text:SetText(it[2])
			r.current = it[1] == self.value
			r.text:SetTextColor(T:RGB(r.current and "white" or "text"))
			r:SetScript("OnClick", function()
				openList:Hide()
				self:SetValue(it[1])
				if onSelect then onSelect(it[1]) end
			end)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 1, -(1 + (i - 1) * 22))
			r:SetPoint("TOPRIGHT", -1, -(1 + (i - 1) * 22))
			r:Show()
		end
		openList:SetHeight(#items * 22 + 2)
		openList:ClearAllPoints()
		openList:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -2)
		openList:Show()
	end)
	d:HookScript("OnHide", function(self)
		if openList and openList.owner == self then openList:Hide() end
	end)
	return d
end

---------------------------------------------------------------------------
-- Lignes de réglages (0.4, docs/maquette-ui-cadres-reglages.png) : étiquette de section soulignée, puis des lignes
-- « titre (et explication dessous) à gauche, réglage à droite », séparées d'un trait fin.
-- local rows = Widgets:Rows(frame, 450) ; rows:Section("Barres") ; rows:Row("Fond des barres", "opacité", control)
-- rows:Gap() ; rows.y : hauteur déjà prise. rowH : hauteur d'une ligne (46 par défaut ; plus serré pour une longue
-- rubrique), gap : espace avant une section (24 par défaut).
---------------------------------------------------------------------------
local ROW_H, GAP = 46, 24

function Widgets:Rows(frame, rowWidth, rowH, gap)
	local rows = { y = 0 }
	rowH = rowH or ROW_H
	gap = gap or GAP

	function rows:Section(title)
		local label = Widgets:Label(frame, title)
		label:SetPoint("TOPLEFT", 0, -self.y)
		local line = Widgets:Line(frame, "line")
		line:SetPoint("TOPLEFT", 0, -(self.y + 14))
		line:SetWidth(rowWidth)
		self.y = self.y + 14
	end

	function rows:Row(title, desc, control)
		local r = CreateFrame("Frame", nil, frame)
		r:SetPoint("TOPLEFT", 0, -self.y)
		r:SetSize(rowWidth, rowH)
		local name = Widgets:Text(r, "name", "text", title)
		if desc then
			name:SetPoint("TOPLEFT", 0, -math.max(4, math.floor((rowH - 30) / 2))) -- titre et explication centrés
			local text = Widgets:Text(r, "small", "text2", desc)
			text:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
		else
			name:SetPoint("LEFT", 0, 0)
		end
		local line = Widgets:Line(r, "line")
		line:SetPoint("BOTTOMLEFT")
		line:SetPoint("BOTTOMRIGHT")
		control:SetParent(r)
		control:ClearAllPoints()
		control:SetPoint("RIGHT", 0, 0)
		self.y = self.y + rowH
		return r
	end

	function rows:Gap() self.y = self.y + gap end

	return rows
end

---------------------------------------------------------------------------
-- Onglets (0.43.0, docs/maquette-ui-groupes-onglets.png) : textes côte à côte, l'actif en blanc souligné de
-- turquoise, survol turquoise, trait fin dessous sur toute la largeur.
-- local t = Widgets:Tabs(parent, width, { { value, text }, ... }, function(value) end) ; t:SetValue(value)
---------------------------------------------------------------------------
local TAB_H, TAB_PAD = 30, 12

function Widgets:Tabs(parent, width, items, onSelect)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, TAB_H)
	local line = Widgets:Line(f, "line2")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	f.buttons = {}
	local x = 0
	for i, it in ipairs(items) do
		local b = CreateFrame("Button", nil, f)
		b.value = it[1]
		b.text = Widgets:Text(b, "menu", "text2", it[2])
		b.text:SetPoint("CENTER", 0, 1)
		local w = math.ceil(b.text:GetStringWidth()) + TAB_PAD * 2
		b:SetSize(w, TAB_H)
		b:SetPoint("BOTTOMLEFT", x, 0)
		b.bar = b:CreateTexture(nil, "OVERLAY")
		b.bar:SetColorTexture(T:RGB("accent"))
		b.bar:SetHeight(2)
		b.bar:SetPoint("BOTTOMLEFT", TAB_PAD - 4, 0)
		b.bar:SetPoint("BOTTOMRIGHT", -(TAB_PAD - 4), 0)
		x = x + w + 4
		b:SetScript("OnClick", function(self)
			f:SetValue(self.value)
			if onSelect then onSelect(self.value) end
		end)
		b:SetScript("OnEnter", function(self)
			if self.value ~= f.value then self.text:SetTextColor(T:RGB("accent")) end
		end)
		b:SetScript("OnLeave", function() f:SetValue(f.value) end)
		f.buttons[i] = b
	end

	function f:SetValue(v)
		self.value = v
		for _, b in ipairs(self.buttons) do
			local on = b.value == v
			b.bar:SetShown(on)
			b.text:SetTextColor(T:RGB(on and "white" or "text2"))
		end
	end
	return f
end

---------------------------------------------------------------------------
-- Zone qui défile à la molette (0.43.0) : pour une page plus haute que la fenêtre. Un fin trait gris à droite
-- montre où l'on est (seulement s'il y a à défiler). local s = Widgets:Scroll(parent) ; s.child : y construire,
-- puis s:SetContentHeight(h).
---------------------------------------------------------------------------
function Widgets:Scroll(parent)
	local s = CreateFrame("ScrollFrame", nil, parent)
	local child = CreateFrame("Frame", nil, s)
	s:SetScrollChild(child)
	s.child = child
	s:EnableMouseWheel(true)
	local track = s:CreateTexture(nil, "OVERLAY")
	track:SetColorTexture(T:RGB("line"))
	track:SetWidth(2)
	track:SetPoint("TOPRIGHT", 6, 0)
	track:SetPoint("BOTTOMRIGHT", 6, 0)
	local thumb = s:CreateTexture(nil, "OVERLAY", nil, 1)
	thumb:SetColorTexture(T:RGB("label"))
	thumb:SetWidth(2)
	local function sync()
		local range = s:GetVerticalScrollRange() or 0
		local h = s:GetHeight() or 1
		track:SetShown(range > 1)
		thumb:SetShown(range > 1)
		if range > 1 and h > 0 then
			local th = math.max(20, h * h / (h + range))
			thumb:SetHeight(th)
			thumb:ClearAllPoints()
			thumb:SetPoint("TOPRIGHT", 6, -(h - th) * (s:GetVerticalScroll() / range))
		end
	end
	s:SetScript("OnMouseWheel", function(self, delta)
		local v = self:GetVerticalScroll() - delta * 44
		self:SetVerticalScroll(math.max(0, math.min(v, self:GetVerticalScrollRange())))
		sync()
	end)
	s:SetScript("OnSizeChanged", function(self, w)
		child:SetWidth(w)
		sync()
	end)
	function s:SetContentHeight(h)
		child:SetHeight(h)
		self:SetVerticalScroll(math.max(0, math.min(self:GetVerticalScroll(), self:GetVerticalScrollRange())))
		sync()
	end
	s.Sync = sync
	return s
end

---------------------------------------------------------------------------
-- Fenêtre « à copier » (discussion 0.26.0, commune depuis 0.28.0) : un texte tout sélectionné, prêt pour Ctrl+C ;
-- big : grande (plusieurs lignes, la fin visible), sinon petite (une adresse). Lecture seule, Échap la ferme.
-- Widgets:ShowCopy(titre, texte, big)
---------------------------------------------------------------------------
local copyWin

local function buildCopy()
	if copyWin then return copyWin end
	local w = CreateFrame("Frame", "HydreUICopy", UIParent)
	copyWin = w
	w:SetSize(560, 380)
	w:SetPoint("CENTER")
	w:SetFrameStrata("DIALOG")
	w:SetToplevel(true)
	w:SetClampedToScreen(true)
	w:EnableMouse(true)
	w:SetMovable(true)
	w:RegisterForDrag("LeftButton")
	w:SetScript("OnDragStart", w.StartMoving)
	w:SetScript("OnDragStop", w.StopMovingOrSizing)
	w:Hide()
	local bg = w:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(w, "line2")
	_G.tinsert(_G.UISpecialFrames, "HydreUICopy") -- Échap la ferme
	w.title = Widgets:Label(w, "")
	w.title:SetPoint("LEFT", w, "TOPLEFT", 14, -17)
	local close = Widgets:IconButton(w, T.tex.close, 14, "accent")
	close:SetColor("accent", "white")
	close:SetPoint("RIGHT", w, "TOPRIGHT", -6, -17)
	close:SetScript("OnClick", function() w:Hide() end)
	local line = Widgets:Line(w, "line2")
	line:SetPoint("TOPLEFT", 1, -34)
	line:SetPoint("TOPRIGHT", -1, -34)
	local hint = Widgets:Text(w, "small", "text3", L.COPY_HINT)
	hint:SetPoint("BOTTOMLEFT", 14, 10)
	local scroll = CreateFrame("ScrollFrame", nil, w)
	scroll:SetPoint("TOPLEFT", 14, -44)
	scroll:SetPoint("BOTTOMRIGHT", -14, 30)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local v = self:GetVerticalScroll() - delta * 40
		self:SetVerticalScroll(math.max(0, math.min(v, self:GetVerticalScrollRange())))
	end)
	local edit = CreateFrame("EditBox", nil, scroll)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetWidth(560 - 28)
	T:Apply(edit, "text")
	edit:SetScript("OnEscapePressed", function() w:Hide() end)
	edit:SetScript("OnTextChanged", function(self, user)
		if user then self:SetText(w.text or "") self:HighlightText() end -- lecture seule
	end)
	scroll:SetScrollChild(edit)
	w.scroll, w.edit = scroll, edit
	return w
end

-- Fenêtre « à copier » : la discussion (grande) ou une adresse web (petite), tout sélectionné.
function Widgets:ShowCopy(title, text, big)
	local w = buildCopy()
	w:SetSize(big and 560 or 480, big and 380 or 120)
	w.edit:SetWidth((big and 560 or 480) - 28)
	w.title:SetText(T:SmallCaps(title))
	w.text = text
	w.edit:SetText(text)
	w:Show()
	w.edit:SetFocus()
	w.edit:HighlightText()
	-- la fin visible (après la mise en page du texte)
	_G.C_Timer.After(0, function() w.scroll:SetVerticalScroll(big and w.scroll:GetVerticalScrollRange() or 0) end)
end

