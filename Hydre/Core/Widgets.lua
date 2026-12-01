-- Hydre : pièces d'interface communes, aux couleurs du thème.
-- Chaque pièce arrive avec le premier écran qui s'en sert :
--   0.4 : texte, étiquette, trait, trait estompé, icône cliquable, infobulle
--   0.5 : interrupteur ; 0.6 : curseur, bouton
--   2.1 : icône de classe habillée, barre fine, montant en pièces, infobulle détaillée
--   2.2 : vraie pièce (texture Coin64), montant complet (or, argent, cuivre)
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
	return self:Text(parent, "label", color or "text2", T:SmallCaps(text))
end

-- Panneau collé à une fenêtre du jeu : il se ferme dès qu'elle n'est plus affichée, quelle que soit la façon de la
-- fermer (règle du joueur, 01/12/2026). getTarget() » la fenêtre si elle est affichée, sinon nil ; onLost() : fermer.
-- Widgets:Follow(panel, function() return _G.MailFrame:IsShown() and _G.MailFrame end, function() UI:Hide() end)
function Widgets:Follow(panel, getTarget, onLost)
	panel.followGet, panel.followLost = getTarget, onLost
	if panel.followHooked then return end
	panel.followHooked = true
	panel:HookScript("OnUpdate", function(self, elapsed)
		self.followT = (self.followT or 0) + elapsed
		if self.followT < 0.25 then return end
		self.followT = 0
		local get = self.followGet
		local ok, target = pcall(get or function() return true end)
		if get and not (ok and target) then
			local lost = self.followLost
			self.followGet = nil
			if lost then lost() else self:Hide() end
		end
	end)
end

-- Repose tous les textes d'un cadre et de ses enfants (vides puis remis) : sur Forever, un texte posé sur un cadre
-- tout juste créé ou montré ne s'affiche parfois pas (vu sur plusieurs panneaux) ; à appeler un instant après
-- l'affichage. Widgets:Redraw(panel)
function Widgets:Redraw(frame)
	if not frame then return end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region.GetObjectType and region:GetObjectType() == "FontString" and region:IsShown() then
			local t = region:GetText()
			if t and t ~= "" then
				region:SetText("")
				region:SetText(t)
			end
		end
	end
	for _, child in ipairs({ frame:GetChildren() }) do
		if child:IsShown() then self:Redraw(child) end
	end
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
	edge:SetColorTexture(T:RGB("label")) -- liseré visible sur le fond de l'infobulle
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

	b.state = Widgets:Text(b, "label", "text2") -- « Activé / Désactivé » en petit (demande du joueur, 0.3.30)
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
-- Menu déroulant : case encadrée (fond d'icône), texte du choix et petite flèche ; clic : la liste dessous.
-- local d = Widgets:Dropdown(parent, 180, function() return { { value, text, color, right } } end, function(value) end)
-- d:SetValue(value, text, color, right) ; right : petit texte aligné à droite (niveau, icône...)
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
	d.text:SetPoint("LEFT", 8, 0)
	d.text:SetWidth(width - 30)
	d.arrow = Widgets:Text(d, "small", "text2", "v")
	d.arrow:SetPoint("RIGHT", -8, 0)
	d.right = Widgets:Text(d, "small", "text3")
	d.right:SetPoint("RIGHT", d.arrow, "LEFT", -8, 0)
	d.right:SetJustifyH("RIGHT")
	function d:SetValue(_, text, color, right)
		self.text:SetText(text or "")
		self.text:SetTextColor(T:RGB(color or "text"))
		self.right:SetText(right or "")
	end
	d:SetScript("OnEnter", function(self) self:SetBorderColor("accent") end)
	d:SetScript("OnLeave", function(self) self:SetBorderColor("line2") end)
	d:SetScript("OnClick", function(self)
		if openList and openList:IsShown() and openList.owner == self then
			openList:Hide()
			return
		end
		if not openList then
			openList = CreateFrame("Frame", "HydreDropdownList", UIParent)
			openList:SetFrameStrata("TOOLTIP")
			openList:SetClampedToScreen(true)
			local lbg = openList:CreateTexture(nil, "BACKGROUND")
			lbg:SetAllPoints()
			lbg:SetColorTexture(T:RGB("tile"))
			Widgets:Border(openList, "label")
			openList.rows = {}
			openList:EnableMouse(true)
		end
		local list = items()
		openList.owner = self
		openList:SetScale(self:GetEffectiveScale() / UIParent:GetEffectiveScale())
		openList:SetWidth(self:GetWidth())
		for _, r in ipairs(openList.rows) do r:Hide() end
		for i, it in ipairs(list) do
			local r = openList.rows[i]
			if not r then
				r = CreateFrame("Button", nil, openList)
				r:SetHeight(22)
				r.hover = r:CreateTexture(nil, "BACKGROUND")
				r.hover:SetAllPoints()
				r.hover:SetColorTexture(T:RGB("line2"))
				r.hover:Hide()
				r.text = Widgets:Text(r, "text", "text")
				r.text:SetPoint("LEFT", 8, 0)
				r.right = Widgets:Text(r, "small", "text3")
				r.right:SetPoint("RIGHT", -8, 0)
				r.right:SetJustifyH("RIGHT")
				-- survol : fond discret, nom en blanc
				r:SetScript("OnEnter", function(row)
					row.hover:Show()
					row.text:SetTextColor(T:RGB("white"))
				end)
				r:SetScript("OnLeave", function(row)
					row.hover:Hide()
					row.text:SetTextColor(T:RGB(row.color or "text"))
				end)
				openList.rows[i] = r
			end
			r.text:SetText(it[2])
			r.color = it[3]
			r.text:SetTextColor(T:RGB(it[3] or "text"))
			r.right:SetText(it[4] or "")
			r:SetScript("OnClick", function()
				openList:Hide()
				self:SetValue(it[1], it[2], it[3], it[4])
				if onSelect then onSelect(it[1]) end
			end)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 1, -(1 + (i - 1) * 22))
			r:SetPoint("TOPRIGHT", -1, -(1 + (i - 1) * 22))
			r:Show()
		end
		openList:SetHeight(#list * 22 + 2)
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

---------------------------------------------------------------------------
-- Icône de classe habillée : icône officielle du jeu (lue dans le client), coins arrondis, légère désaturation,
-- voile pastel, fin liseré de la couleur de classe adoucie ; lueur douce facultative (bandeau du haut).
-- local icon = Widgets:ClassIcon(parent, 30, true) ; icon:SetClass("ROGUE")
---------------------------------------------------------------------------
function Widgets:ClassIcon(parent, size, withGlow)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)

	local glow
	if withGlow then
		glow = f:CreateTexture(nil, "BACKGROUND")
		glow:SetTexture(T.tex.glow)
		glow:SetPoint("CENTER")
		glow:SetSize(size * 2.2, size * 2.2)
	end

	local mask = f:CreateMaskTexture()
	mask:SetTexture(T.tex.roundMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints()

	local back = f:CreateTexture(nil, "BORDER")
	back:SetAllPoints()
	back:SetColorTexture(T:RGB("tile"))
	back:AddMaskTexture(mask)

	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:AddMaskTexture(mask)
	if icon.SetDesaturation then icon:SetDesaturation(0.3) end

	local veil = f:CreateTexture(nil, "ARTWORK", nil, 1)
	veil:SetAllPoints()
	veil:AddMaskTexture(mask)

	local border = f:CreateTexture(nil, "OVERLAY")
	border:SetAllPoints()
	border:SetTexture(T.tex.roundBorder)

	function f:SetClass(classFile)
		local c = T:Color(classFile or "text")
		if classFile then
			icon:SetTexture("Interface\\Icons\\ClassIcon_" .. classFile)
			icon:Show()
		else
			icon:Hide()
		end
		veil:SetColorTexture(c.r, c.g, c.b, 0.12)
		border:SetVertexColor(c.r, c.g, c.b)
		if glow then glow:SetVertexColor(c.r, c.g, c.b, 0.35) end
	end
	-- même habillage pour une icône d'objet : icône du jeu (numéro de fichier ou chemin), liseré de sa qualité
	function f:SetItem(texture, colorName)
		local c = T:Color(colorName or "q1")
		icon:SetTexture(texture)
		icon:SetShown(texture ~= nil)
		veil:SetColorTexture(c.r, c.g, c.b, 0.06)
		border:SetVertexColor(c.r, c.g, c.b)
	end
	f:SetClass(nil)
	return f
end

---------------------------------------------------------------------------
-- Barre fine : piste grise, partie remplie colorée. bar:SetValue(0.69, "ROGUE")
---------------------------------------------------------------------------
function Widgets:Bar(parent, width, height)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(width, height or 2)
	local track = f:CreateTexture(nil, "BORDER")
	track:SetAllPoints()
	track:SetColorTexture(T:RGB("line2"))
	local fill = f:CreateTexture(nil, "ARTWORK")
	fill:SetPoint("TOPLEFT")
	fill:SetPoint("BOTTOMLEFT")
	-- part en plus, juste après la partie remplie (ex. XP du repos) : bar:SetExtra(0.2, "accent")
	local extra = f:CreateTexture(nil, "ARTWORK", nil, 1)
	extra:SetPoint("TOPLEFT", fill, "TOPRIGHT")
	extra:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT")
	extra:Hide()
	function f:SetValue(frac, color)
		frac = math.max(0, math.min(1, frac or 0))
		self.frac = frac
		fill:SetColorTexture(T:RGB(color or "accent"))
		fill:SetWidth(math.max(1, self:GetWidth() * frac))
		fill:SetShown(frac > 0)
	end
	function f:SetExtra(frac, color)
		frac = math.max(0, math.min(1 - (self.frac or 0), frac or 0))
		extra:SetColorTexture(T:RGB(color or "accent"))
		extra:SetWidth(math.max(1, self:GetWidth() * frac))
		extra:SetShown(frac > 0)
	end
	f:SetValue(0)
	return f
end

---------------------------------------------------------------------------
-- Montant en pièces : la plus grosse pièce seulement (« 18 » + pièce d'or, « 22 » + pièce d'argent),
-- aligné à droite de son ancre. local m = Widgets:Money(parent, "text") ; m:SetAmount(187037)
---------------------------------------------------------------------------
function Widgets:Money(parent, role)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(60, 16)
	f.text = Widgets:Text(f, role or "text", "text")
	f.coin = f:CreateTexture(nil, "OVERLAY")
	f.coin:SetTexture(T.tex.coin)
	f.coin:SetPoint("RIGHT", 0, 1)
	f.text:SetPoint("RIGHT", f.coin, "LEFT", -5, -1)
	f.text:SetJustifyH("RIGHT")
	function f:SetAmount(copper)
		copper = math.max(0, math.floor(copper or 0))
		local value, kind
		if copper >= 10000 then
			value, kind = math.floor(copper / 10000), "gold"
		elseif copper >= 100 then
			value, kind = math.floor(copper / 100), "silver"
		else
			value, kind = copper, "copper"
		end
		self.text:SetText(Hydre:FormatNumber(value))
		local cs = math.floor(T:Size(role or "text") * 0.62 + 0.5) -- pièce à la taille du texte
		self.coin:SetSize(cs, cs)
		self.coin:SetVertexColor(T:RGB(kind))
	end
	return f
end

---------------------------------------------------------------------------
-- Montant complet : « 21 (or) 51 (argent) 69 (cuivre) », chaque nombre suivi de sa pièce ; les pièces à zéro
-- sont omises (sauf si tout est à zéro). local m = Widgets:Coins(parent, "big") ; m:SetAmount(215169, true, "gain")
-- sign = true : « +8 » ou « -8 » devant ; color : couleur des nombres. Le cadre prend la largeur du montant.
---------------------------------------------------------------------------
function Widgets:Coins(parent, role)
	role = role or "text"
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(1, 1)
	f.parts = {}
	for i, kind in ipairs({ "gold", "silver", "copper" }) do
		local text = Widgets:Text(f, role, "text")
		local coin = f:CreateTexture(nil, "OVERLAY")
		coin:SetTexture(T.tex.coin)
		coin:SetVertexColor(T:RGB(kind))
		f.parts[i] = { text = text, coin = coin }
	end
	function f:SetAmount(copper, sign, color)
		copper = math.floor(copper or 0)
		local negative = copper < 0
		copper = math.abs(copper)
		local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
		local shown = { g > 0, s > 0 or (g > 0 and c > 0), c > 0 or (g == 0 and s == 0) }
		local values = { Hydre:FormatNumber(g), tostring(s), tostring(c) }
		local size = T:Size(role)
		local cs = math.floor(size * 0.5 + 0.5)
		local x, first = 0, true
		for i, p in ipairs(self.parts) do
			p.text:ClearAllPoints()
			p.coin:ClearAllPoints()
			if shown[i] then
				local value = values[i]
				if first and sign then value = (negative and "-" or "+") .. value end
				first = false
				p.text:SetText(value)
				p.text:SetTextColor(T:RGB(color or "text"))
				p.text:SetPoint("LEFT", self, "LEFT", x, 0)
				x = x + p.text:GetStringWidth() + math.floor(size * 0.25 + 0.5)
				p.coin:SetSize(cs, cs)
				p.coin:SetPoint("LEFT", self, "LEFT", x, math.floor(size * 0.06 + 0.5))
				x = x + cs + math.floor(size * 0.6 + 0.5)
				p.text:Show()
				p.coin:Show()
			else
				p.text:Hide()
				p.coin:Hide()
			end
		end
		self:SetSize(math.max(1, x), size)
	end
	return f
end

---------------------------------------------------------------------------
-- Infobulle détaillée : titre coloré, sous-titre, lignes « ÉTIQUETTE  valeur », pied de page.
-- Widgets:ShowDetail(owner, { title, titleColor, subtitle, rows = { { label, value, color } }, footer })
-- Une ligne sans étiquette prolonge la précédente (liste des métiers). label = false : trait de séparation.
---------------------------------------------------------------------------
local DET_PAD, DET_LABEL_W, DET_ROW = 14, 78, 17
local detail

local function getDetail()
	if detail then return detail end
	detail = CreateFrame("Frame", "HydreDetailTooltip", UIParent)
	detail:SetFrameStrata("TOOLTIP")
	detail:SetClampedToScreen(true)
	detail:Hide()
	detail:SetScript("OnUpdate", function(self)
		if not (self.owner and self.owner:IsVisible() and self.owner:IsMouseOver()) then
			self:Hide()
			self.owner = nil
		end
	end)
	local edge = detail:CreateTexture(nil, "BACKGROUND", nil, -8)
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(T:RGB("label"))
	local bg = detail:CreateTexture(nil, "BACKGROUND", nil, -7)
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	detail.title = Widgets:Text(detail, "name", "text")
	detail.title:SetPoint("TOPLEFT", DET_PAD, -DET_PAD)
	detail.subtitle = Widgets:Text(detail, "small", "text2")
	detail.subtitle:SetPoint("TOPLEFT", detail.title, "BOTTOMLEFT", 0, -4)
	detail.footer = Widgets:Text(detail, "small", "text3")
	detail.labels, detail.values, detail.lines = {}, {}, {}
	return detail
end

function Widgets:ShowDetail(owner, d)
	local t = getDetail()
	t.owner = owner
	t:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
	for _, fs in ipairs(t.labels) do fs:Hide() end
	for _, fs in ipairs(t.values) do fs:Hide() end
	for _, ln in ipairs(t.lines) do ln:Hide() end

	t.title:SetText(d.title or "")
	t.title:SetTextColor(T:RGB(d.titleColor or "text"))
	t.subtitle:SetText(d.subtitle or "")
	local width = math.max(textWidth(t.title), textWidth(t.subtitle))
	local y = DET_PAD + t.title:GetStringHeight() + 4 + t.subtitle:GetStringHeight() + 12
	local nLabel, nValue, nLine = 0, 0, 0
	for _, r in ipairs(d.rows or {}) do
		if r[1] == false then
			nLine = nLine + 1
			local ln = t.lines[nLine] or Widgets:Line(t, "line2", "ARTWORK")
			t.lines[nLine] = ln
			ln:ClearAllPoints()
			ln:SetPoint("TOPLEFT", DET_PAD, -(y + 3))
			ln:SetPoint("TOPRIGHT", -DET_PAD, -(y + 3))
			ln:Show()
			y = y + 9
		else
			if r[1] then
				nLabel = nLabel + 1
				local lab = t.labels[nLabel] or Widgets:Text(t, "label", "text2")
				t.labels[nLabel] = lab
				lab:SetText(T:SmallCaps(r[1]))
				lab:ClearAllPoints()
				lab:SetPoint("LEFT", t, "TOPLEFT", DET_PAD, -(y + DET_ROW / 2))
				lab:Show()
			end
			nValue = nValue + 1
			local val = t.values[nValue] or Widgets:Text(t, "small", "text")
			t.values[nValue] = val
			val:SetText(r[2] or "")
			val:SetTextColor(T:RGB(r[3] or "text"))
			val:ClearAllPoints()
			val:SetPoint("LEFT", t, "TOPLEFT", DET_PAD + DET_LABEL_W, -(y + DET_ROW / 2))
			val:Show()
			width = math.max(width, DET_LABEL_W + textWidth(val))
			y = y + DET_ROW
		end
	end
	if d.footer then
		t.footer:SetText(d.footer)
		t.footer:ClearAllPoints()
		t.footer:SetPoint("TOPLEFT", DET_PAD, -(y + 10))
		t.footer:Show()
		width = math.max(width, textWidth(t.footer))
		y = y + 10 + t.footer:GetStringHeight()
	else
		t.footer:Hide()
	end
	t:SetSize(math.ceil(width) + DET_PAD * 2, math.ceil(y) + DET_PAD)
	t:ClearAllPoints()
	if d.after then -- à droite d'un autre cadre (Inventaire : après l'infobulle de l'objet)
		t:SetPoint("TOPLEFT", d.after, "TOPRIGHT", 6, 0)
	elseif d.anchor == "BELOW" then
		t:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", d.x or 0, -4)
	else
		t:SetPoint("TOPLEFT", owner, "TOPRIGHT", 8, 0)
	end
	t:Show()
	return t -- pour y accrocher une autre infobulle (Inventaire : l'objet à droite du détail)
end

function Widgets:HideDetail(owner)
	if detail and detail.owner == owner then
		detail:Hide()
		detail.owner = nil
	end
end

---------------------------------------------------------------------------
-- Infobulle d'objet ou de sort dessinée par Hydre : les lignes viennent du jeu (C_TooltipInfo, comme sa propre
-- infobulle), mais le cadre est à nous. Une extension d'infobulles qui déplace celles du jeu (même les copies du
-- modèle GameTooltip) ne peut pas la déplacer.
-- Widgets:ShowGameTip(owner, "item" | "spell" | "lines", id, { point, relativeTo, relativePoint, x, y }, extra)
--   "lines" : id = lignes déjà lues et gardées ({ leftText, leftColor = { r, g, b }, rightText, rightColor }).
--   extra = { { texte, couleur } } : lignes ajoutées en dessous (après un trait). Rend le cadre, ou nil si le jeu
--   ne donne rien. Widgets:HideGameTip(owner).
---------------------------------------------------------------------------
local GT_PAD, GT_W, GT_GAP = 10, 270, 3
local gameTip

local function readable(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function lineColor(c)
	if type(c) ~= "table" then return nil end
	local r, g, b = readable(c.r), readable(c.g), readable(c.b)
	if r and g and b then return r, g, b end
end

local function getGameTip()
	if gameTip then return gameTip end
	gameTip = CreateFrame("Frame", "HydreGameTip", UIParent)
	gameTip:SetFrameStrata("TOOLTIP")
	gameTip:SetClampedToScreen(true)
	gameTip:Hide()
	gameTip:SetScript("OnUpdate", function(self)
		if not (self.owner and self.owner:IsVisible() and self.owner:IsMouseOver()) then
			self:Hide()
			self.owner = nil
		end
	end)
	local edge = gameTip:CreateTexture(nil, "BACKGROUND", nil, -8)
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(T:RGB("label"))
	local bg = gameTip:CreateTexture(nil, "BACKGROUND", nil, -7)
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	gameTip.lefts, gameTip.rights = {}, {}
	gameTip.sep = Widgets:Line(gameTip, "line2", "ARTWORK")
	return gameTip
end

local function gameLines(kind, id)
	if kind == "lines" then return type(id) == "table" and id[1] and id or nil end -- lignes gardées (relevé)
	local C = _G.C_TooltipInfo
	local fn = C and (kind == "item" and C.GetItemByID or kind == "spell" and C.GetSpellByID)
	if not fn then return nil end
	local ok, data = pcall(fn, id)
	if not (ok and type(data) == "table" and type(data.lines) == "table" and data.lines[1]) then return nil end
	return data.lines
end

-- Au premier survol, le jeu n'a pas toujours chargé la description (sort ou objet jamais vu) : il ne donne que le
-- nom. On lui demande de la charger, puis on réaffiche l'infobulle un instant plus tard si la souris est toujours là.
local function requestData(kind, id)
	if kind == "spell" and _G.C_Spell and _G.C_Spell.RequestLoadSpellData then
		pcall(_G.C_Spell.RequestLoadSpellData, id)
	elseif kind == "item" and _G.C_Item and _G.C_Item.RequestLoadItemDataByID then
		pcall(_G.C_Item.RequestLoadItemDataByID, id)
	end
end

function Widgets:ShowGameTip(owner, kind, id, anchor, extra, retry)
	local lines = id and gameLines(kind, id)
	if not lines then return nil end
	if #lines <= 2 and (kind == "spell" or kind == "item") and (retry or 0) < 3 then
		requestData(kind, id)
		_G.C_Timer.After(0.25, function()
			if owner:IsVisible() and owner:IsMouseOver() and gameTip and gameTip.owner == owner then
				Widgets:ShowGameTip(owner, kind, id, anchor, extra, (retry or 0) + 1)
			end
		end)
	end
	local t = getGameTip()
	t.owner = owner
	t:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
	for _, fs in ipairs(t.lefts) do fs:Hide() end
	for _, fs in ipairs(t.rights) do fs:Hide() end
	t.sep:Hide()
	local rows = {}
	for _, l in ipairs(lines) do
		local left = readable(l.leftText)
		if type(left) == "string" then
			local r, g, b = lineColor(l.leftColor)
			local rr, rg, rb = lineColor(l.rightColor)
			rows[#rows + 1] = { left = left, right = readable(l.rightText), r = r, g = g, b = b, rr = rr, rg = rg, rb = rb }
		end
	end
	local firstExtra = #rows + 1
	for _, e in ipairs(extra or {}) do
		local r, g, b = T:RGB(e[2] or "text2")
		rows[#rows + 1] = { left = e[1], r = r, g = g, b = b, extra = true }
	end
	local y = GT_PAD
	for i, row in ipairs(rows) do
		if i == firstExtra and row.extra then
			y = y + 4
			t.sep:ClearAllPoints()
			t.sep:SetPoint("TOPLEFT", GT_PAD, -y)
			t.sep:SetPoint("TOPRIGHT", -GT_PAD, -y)
			t.sep:Show()
			y = y + 6
		end
		local rfs = t.rights[i] or Widgets:Text(t, "small", "text")
		t.rights[i] = rfs
		local rightW = 0
		if type(row.right) == "string" and row.right ~= "" then
			rfs:SetText(row.right)
			rfs:SetTextColor(T:RGB("text"))
			if row.rr then rfs:SetTextColor(row.rr, row.rg, row.rb) end
			rfs:ClearAllPoints()
			rfs:SetPoint("TOPRIGHT", -GT_PAD, -y)
			rfs:Show()
			rightW = textWidth(rfs) + 12
		else
			rfs:Hide()
		end
		local fs = t.lefts[i] or Widgets:Text(t, "small", "text")
		t.lefts[i] = fs
		T:Apply(fs, i == 1 and "name" or "small", "text")
		fs:SetWordWrap(true)
		fs:SetJustifyH("LEFT")
		fs:SetWidth(GT_W - rightW)
		fs:SetText(row.left)
		if row.r then fs:SetTextColor(row.r, row.g, row.b) end
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", GT_PAD, -y)
		fs:Show()
		y = y + fs:GetStringHeight() + GT_GAP
	end
	t:SetSize(GT_W + GT_PAD * 2, math.ceil(y + GT_PAD - GT_GAP))
	t:ClearAllPoints()
	t:SetPoint(anchor[1], anchor[2], anchor[3], anchor[4] or 0, anchor[5] or 0)
	t:Show()
	return t
end

function Widgets:HideGameTip(owner)
	if gameTip and gameTip.owner == owner then
		gameTip:Hide()
		gameTip.owner = nil
	end
end
