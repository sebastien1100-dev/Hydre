-- HydreUI : pièces d'interface communes, aux couleurs du thème (les mêmes que celles d'Hydre, en copie : HydreUI
-- n'a jamais besoin d'Hydre). Chaque pièce arrive avec le premier écran qui s'en sert :
--   0.2 : texte, étiquette, traits, trait estompé, cadre de 1 px, infobulle, icône cliquable, interrupteur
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
	frame:SetBorderColor(color or "line2")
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
