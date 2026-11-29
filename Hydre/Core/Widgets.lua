-- Hydre : pièces d'interface communes, aux couleurs du thème.
-- Chaque pièce arrive avec le premier écran qui s'en sert :
--   0.4 : texte, étiquette, trait, trait estompé, icône cliquable, infobulle
--   0.5 : interrupteur ; 0.6 : curseur, bouton
local Hydre = _G.Hydre
local T = Hydre.Theme

local CreateFrame = _G.CreateFrame
local CreateColor = _G.CreateColor
local UIParent = _G.UIParent

local Widgets = {}
Hydre.Widgets = Widgets

---------------------------------------------------------------------------
-- Textes
---------------------------------------------------------------------------
-- Widgets:Text(parent, "small", "text2", "Voleur · niveau 13")
function Widgets:Text(parent, role, color, text, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	T:Apply(fs, role, color)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(false)
	if text then fs:SetText(text) end
	return fs
end

-- Étiquette en petites capitales espacées : « T R É S O R »
function Widgets:Label(parent, text, color)
	return self:Text(parent, "label", color or "label", T:SmallCaps(text))
end

---------------------------------------------------------------------------
-- Traits
---------------------------------------------------------------------------
-- Trait horizontal de 1 px, à ancrer par l'appelant (gauche et droite).
function Widgets:Line(parent, color, layer)
	local t = parent:CreateTexture(nil, layer or "BORDER")
	t:SetColorTexture(T:RGB(color or "line"))
	t:SetHeight(1)
	return t
end

-- Trait vertical de 1 px.
function Widgets:VLine(parent, color, layer)
	local t = parent:CreateTexture(nil, layer or "BORDER")
	t:SetColorTexture(T:RGB(color or "line"))
	t:SetWidth(1)
	return t
end

-- Trait estompé sur les côtés (séparateur des groupes du menu). Renvoie un cadre à placer et dimensionner.
local function gradient(tex, c, fromA, toA)
	tex:SetColorTexture(1, 1, 1, 1)
	local ok = CreateColor and pcall(tex.SetGradient, tex, "HORIZONTAL",
		CreateColor(c.r, c.g, c.b, fromA), CreateColor(c.r, c.g, c.b, toA))
	if not ok then
		tex:SetColorTexture(c.r, c.g, c.b, 0.6) -- jeu sans dégradé : trait plein, adouci
	end
end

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

---------------------------------------------------------------------------
-- Infobulle Hydre : titre (en clair) et une explication facultative, en police Inter.
-- Cadre à nous : l'infobulle du jeu (GameTooltip) n'est jamais touchée.
-- anchor : "ANCHOR_RIGHT" (à droite, par défaut), "ANCHOR_BOTTOMLEFT" (dessous, bords droits alignés),
--          "ANCHOR_BOTTOM" (dessous, centrée).
---------------------------------------------------------------------------
local TIP_PAD, TIP_GAP, TIP_MAX_W = 10, 4, 260
local tip

local function getTip()
	if tip then return tip end
	tip = CreateFrame("Frame", "HydreTooltip", UIParent)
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
	edge:SetColorTexture(T:RGB("line2"))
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
	-- même échelle que le cadre survolé (la fenêtre Hydre a sa propre échelle)
	t:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())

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
-- Icône cliquable (coin de la fenêtre) : texture blanche teintée, plus claire au survol.
-- btn:SetColor("accent") change sa couleur de repos.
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
-- Interrupteur (docs/maquette-modules.png) : piste pleine ; activé = turquoise, bouton blanc à droite, coche ;
-- coupé = piste grise, bouton clair à gauche, petit trait. L'état est écrit à gauche (« Activé » / « Désactivé »).
-- local sw = Widgets:Switch(parent, function(checked) … end) ; sw:SetChecked(true)
---------------------------------------------------------------------------
local SW_W, SW_H, SW_PAD = 40, 21, 2

function Widgets:Switch(parent, onChange)
	local L = Hydre.L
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

	b.state = Widgets:Text(b, "small", "text2")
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
			self.state:SetText(L.SWITCH_ON)
			self.state:SetTextColor(T:RGB("text2"))
		else
			self.track:SetVertexColor(T:RGB("label"))
			self.knob:SetPoint("LEFT", SW_PAD, 0)
			self.knob:SetVertexColor(T:RGB("text"))
			self.mark:SetTexture(T.tex.dash)
			self.mark:SetPoint("RIGHT", -5, 0)
			self.mark:SetVertexColor(T:RGB("text"))
			self.state:SetText(L.SWITCH_OFF)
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
-- Cadre de 1 px (quatre traits) autour d'un cadre.
---------------------------------------------------------------------------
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
	frame:SetBorderColor(color or "line2")
end

---------------------------------------------------------------------------
-- Bouton texte. primary = turquoise (bouton principal) ; sinon discret, turquoise au survol.
-- local b = Widgets:Button(parent, "Recentrer", false, function() … end)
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
-- Curseur (docs/maquette-reglages.png) : piste fine grise, partie remplie turquoise, bouton rond blanc ;
-- valeur dans une case encadrée à droite, où l'on peut aussi la taper (remise dans les bornes).
-- Widgets:Slider(parent, { min, max, step, width, format = function(v) return v end,
--                          onChange = function(value, final) end })
-- final = true quand le joueur lâche le bouton ou valide la case (utile pour l'échelle de la fenêtre).
---------------------------------------------------------------------------
function Widgets:Slider(parent, opts)
	local holder = CreateFrame("Frame", nil, parent)
	local width = opts.width or 250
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

	-- case de la valeur
	local box = CreateFrame("EditBox", nil, holder)
	box:SetSize(59, 24)
	box:SetPoint("RIGHT")
	box:SetAutoFocus(false)
	box:SetJustifyH("RIGHT")
	box:SetTextInsets(6, 9, 0, 0)
	box:SetMaxLetters(4) -- on n'y tape qu'un nombre
	T:Apply(box, "text", "text")
	-- Valeur affichée par un texte posé sur le cadre du curseur, par-dessus la case (pas dans le champ de saisie,
	-- qui affiche mal un texte rempli par programme) ; le champ ne sert que pendant la frappe.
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

	holder.slider, holder.box = s, box
	holder:SetValue(opts.value or opts.min)
	return holder
end
