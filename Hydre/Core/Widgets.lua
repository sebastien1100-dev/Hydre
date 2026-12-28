-- Hydre : pièces d'interface communes, aux couleurs du thème.
-- Chaque pièce arrive avec le premier écran qui s'en sert :
--   0.4 : texte, étiquette, trait, trait estompé, icône cliquable, infobulle
--   0.5 : interrupteur ; 0.6 : curseur, bouton
--   2.1 : icône de classe habillée, barre fine, montant en pièces, infobulle détaillée
--   2.2 : vraie pièce (texture Coin64), montant complet (or, argent, cuivre)
local Hydre = _G.Hydre
local T = Hydre.Theme
local L = Hydre.L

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

-- Titre de section sur parchemin (docs/maquette-fenetre-principale-parchemin.png, 0.7.135) : point, titre en petites
-- capitales et trait fin jusqu'au bord droit, dans la couleur de classe. Un cadre de 14 px de haut, posé là où étaient
-- l'étiquette et le trait d'avant (TOPLEFT, puis TOPRIGHT ou SetWidth) ; s:SetText(texte), s.title (le texte) ;
-- note : petite étiquette grise à droite, le trait s'arrête avant (s:SetNote(texte), s.note).
function Widgets:Section(parent, text, note)
	local s = CreateFrame("Frame", nil, parent)
	s:SetHeight(14)
	s.dot = s:CreateTexture(nil, "ARTWORK")
	s.dot:SetTexture(T.tex.dot)
	s.dot:SetVertexColor(T:RGB("pclass"))
	s.dot:SetSize(5, 5)
	s.dot:SetPoint("LEFT", 0, 0)
	s.title = self:Text(s, "label", "pclass")
	s.title:SetPoint("LEFT", s.dot, "RIGHT", 6, 0)
	s.line = s:CreateTexture(nil, "ARTWORK")
	s.line:SetHeight(1)
	s.line:SetColorTexture(T:RGB("pclass"))
	s.line:SetAlpha(0.45)
	s.note = self:Label(s, "")
	s.note:SetPoint("RIGHT", 0, 0)
	function s:SetText(t) self.title:SetText(T:SmallCaps(t or "")) end
	function s:SetNote(t)
		self.note:SetText(T:SmallCaps(t or ""))
		self.line:ClearAllPoints()
		self.line:SetPoint("LEFT", self.title, "RIGHT", 8, 0)
		if t and t ~= "" then self.line:SetPoint("RIGHT", self.note, "LEFT", -8, 0) else self.line:SetPoint("RIGHT", 0, 0) end
	end
	-- trait arrêté avant un texte posé à droite par la page (sa propre note)
	function s:LineTo(region)
		self.line:ClearAllPoints()
		self.line:SetPoint("LEFT", self.title, "RIGHT", 8, 0)
		self.line:SetPoint("RIGHT", region, "LEFT", -8, 0)
	end
	s:SetText(text)
	s:SetNote(note)
	return s
end

-- Fenêtre de Baganator affichée (addon de sacs du joueur, 0.7.116), kind : "Backpack" (sacs) ou "Bank" (banque).
-- Ses fenêtres s'appellent « Baganator_SingleViewBackpackViewFrame » ou « Baganator_CategoryView... » suivi du nom
-- de son thème : relevées dans _G (de nouveau, si aucune n'est affichée, au plus toutes les 5 s tant qu'aucune n'est
-- connue, puis toutes les 60 s : nouveau thème choisi).
local baga = { list = {}, scanned = {} }
local function bagaScan(kind, force)
	local CA = _G.C_AddOns
	if not (CA and CA.IsAddOnLoaded and CA.IsAddOnLoaded("Baganator")) then return {} end
	local now = _G.GetTime()
	local wait = #(baga.list[kind] or {}) > 0 and 60 or 5
	if force or not (baga.scanned[kind] and now - baga.scanned[kind] < wait) then
		baga.scanned[kind] = now
		local list, pattern = {}, "^Baganator_%a+View" .. kind .. "ViewFrame"
		for name, v in pairs(_G) do
			-- la fenêtre elle-même : un cadre posé sur l'écran (ses éléments intérieurs portent aussi son nom au
			-- début, « ...ViewFrameellesmereuiIconQuestTexture » : relevé en jeu, 0.7.117)
			if type(name) == "string" and type(v) == "table" and name:find(pattern) and v.GetParent and v.IsObjectType then
				local ok, top = pcall(function()
					return not (v.IsForbidden and v:IsForbidden()) and v:IsObjectType("Frame") and v:GetParent() == _G.UIParent
				end)
				if ok and top then list[#list + 1] = v end
			end
		end
		baga.list[kind] = list
	end
	return baga.list[kind]
end
local function bagaShown(kind)
	for _, f in ipairs(baga.list[kind] or {}) do
		if f.IsShown and not (f.IsForbidden and f:IsForbidden()) and f:IsShown() then return f end
	end
end
function Widgets:BaganatorFrame(kind)
	local f = bagaShown(kind)
	if f then return f end
	bagaScan(kind)
	return bagaShown(kind)
end
-- Toutes ses fenêtres connues (affichées ou non), pour suivre leur ouverture (OnShow) : Baganator remplace la
-- fonction d'ouverture des sacs du jeu (ToggleAllBags), qu'on ne peut donc pas suivre (0.7.117).
function Widgets:BaganatorFrames(kind)
	-- aucune connue : relevé sans attendre (appelé rarement : activation, changement dans les sacs)
	return bagaScan(kind, #(baga.list[kind] or {}) == 0)
end

-- Fenêtres de NaowhForever (sacs et banque, addon NaowhForever_Bags, 0.7.178), kind : "Backpack" ou "Bank".
-- Rend la fenêtre (affichée ou non ; nil tant qu'il ne l'a pas créée, à sa première ouverture) et si l'addon a pris
-- la main sur les sacs du jeu (il les garde alors ouverts en transparence, à ne pas suivre).
-- Sacs : donnés par l'addon (NaowhForever.Bags.Window.Frame). Banque : pas de nom ni de fonction ; repérée parmi les
-- cadres posés sur l'écran par la clé de place qu'il lui donne (positionKey « bagsBankWindow »), puis gardée.
local naowh = {}
function Widgets:NaowhFrame(kind)
	local ns = _G.NaowhForever
	local B = type(ns) == "table" and ns.Bags
	if type(B) ~= "table" then return nil, false end
	local function call(fn, ...)
		if type(fn) ~= "function" then return false end
		return pcall(fn, ...)
	end
	local okA, active = call(type(B.Takeover) == "table" and B.Takeover.Active)
	active = okA and active == true
	if kind == "Backpack" then
		local ok, f = call(type(B.Window) == "table" and B.Window.Frame)
		return ok and type(f) == "table" and f.IsShown and f or nil, active
	end
	if not naowh.bank then
		local now = _G.GetTime()
		if naowh.at and now - naowh.at < 0.2 then return nil, active end -- recherche au plus 5 fois par seconde
		naowh.at = now
		local ok, list = pcall(function() return { _G.UIParent:GetChildren() } end)
		for _, f in ipairs(ok and list or {}) do
			local okK, key = pcall(function() return not (f.IsForbidden and f:IsForbidden()) and rawget(f, "positionKey") end)
			if okK and key == "bagsBankWindow" then
				naowh.bank = f
				break
			end
		end
	end
	return naowh.bank, active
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
	Widgets:Parchment(tip, "small") -- vieux parchemin foncé, comme les fenêtres (0.7.133)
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

-- Bouton protégé posé par-dessus un de nos boutons (Désenchanter, Fabriquer, Enseigner) : le jeu le cache lui-même à
-- l'entrée en combat (pilote d'état protégé, permis en combat ; 0.7.89), pour qu'il ne reste jamais à l'écran, avec
-- une macro périmée, quand notre panneau se ferme en combat. Il n'est jamais remontré par le jeu : le module le
-- replace à la fin du combat. Le bouton doit être créé avec SECURE_TEMPLATE.
Widgets.SECURE_TEMPLATE = "SecureActionButtonTemplate,SecureHandlerStateTemplate"

function Widgets:HideInCombat(btn)
	if not _G.RegisterStateDriver then return end
	btn:SetAttribute("_onstate-hydrecombat", [[ if newstate == "on" then self:Hide() end ]])
	_G.RegisterStateDriver(btn, "hydrecombat", "[combat] on; off")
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
-- En-tête des fenêtres et panneaux d'Hydre (docs/maquette-fenetres-style.png, B, comme les sacs d'HydreUI) :
-- petit logo, titre en petites capitales, boutons-icônes turquoise à droite, trait sur toute la largeur.
-- local h = Widgets:Header(frame, "Désenchanter") ; h:SetTitle(texte) ; h:AddButton(T.tex.close, 12, fn, titre, aide)
-- h.right : point d'accroche à gauche des boutons (pour un petit texte) ; Widgets.HEADER_H : hauteur.
---------------------------------------------------------------------------
Widgets.HEADER_H = 38

-- look = "parchment" (fenêtres en parchemin, docs/maquette-fenetres-parchemin.png, B, 0.7.119) : logo, point et titre
-- en couleur de classe, titre en capitales, trait fin de la couleur de classe après le titre (h.line, à finir par
-- h.line:SetPoint("RIGHT", ...) ; jusqu'aux boutons sinon), pas de trait sous l'en-tête.
function Widgets:Header(frame, title, look)
	if look == "parchment" then return self:ParchmentHeader(frame, title) end
	local h = { buttons = {} }
	h.logo = frame:CreateTexture(nil, "ARTWORK")
	h.logo:SetTexture(T.tex.microHydre)
	h.logo:SetVertexColor(T:RGB("accent"))
	h.logo:SetSize(16, 16)
	h.logo:SetPoint("LEFT", frame, "TOPLEFT", 12, -self.HEADER_H / 2)
	h.title = self:Label(frame, title or "")
	h.title:SetPoint("LEFT", h.logo, "RIGHT", 8, 0)
	h.line = self:Line(frame, "line2")
	h.line:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -self.HEADER_H)
	h.line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -self.HEADER_H)
	-- accroche des boutons, de droite à gauche
	h.right = CreateFrame("Frame", nil, frame)
	h.right:SetSize(1, 1)
	h.right:SetPoint("RIGHT", frame, "TOPRIGHT", -6, -self.HEADER_H / 2)
	function h:SetTitle(text) self.title:SetText(T:SmallCaps(text or "")) end
	function h:AddButton(texture, size, onClick, tipTitle, tip)
		local b = Widgets:IconButton(frame, texture, size or 12, "accent")
		b.hoverColor = "white"
		b:SetPoint("RIGHT", self.right, "LEFT", 0, 0)
		b:SetScript("OnClick", onClick)
		if tipTitle then Widgets:SetTooltip(b, tipTitle, tip) end
		self.buttons[#self.buttons + 1] = b
		self:Layout()
		return b
	end
	-- boutons cachés : les autres se resserrent vers la droite
	function h:Layout()
		local prev
		for _, b in ipairs(self.buttons) do
			if b:IsShown() then
				b:ClearAllPoints()
				if prev then b:SetPoint("RIGHT", prev, "LEFT", -2, 0) else b:SetPoint("RIGHT", frame, "TOPRIGHT", -6, -Widgets.HEADER_H / 2) end
				prev = b
			end
		end
		self.right:ClearAllPoints()
		if prev then self.right:SetPoint("RIGHT", prev, "LEFT", -4, 0)
		else self.right:SetPoint("RIGHT", frame, "TOPRIGHT", -12, -Widgets.HEADER_H / 2) end
	end
	return h
end

---------------------------------------------------------------------------
-- Fenêtres en « vieux parchemin foncé » (docs/maquette-fenetres-parchemin.png, B, validée le 14/12/2026 ; idée vue
-- dans AishUI, rien repris : la texture est dessinée par tools/make_textures.py). Couleur : celle de la classe du
-- perso en jeu (« pclass »), logo compris ; or pour les liens « à vendre » et les cases cochées.
---------------------------------------------------------------------------
-- Fond : la texture, un peu plus grande que le cadre (son contour usé dépasse à peine).
-- size : petits cadres (0.7.130), une texture dessinée à leur forme pour que le grain et le bord usé restent
-- visibles : « strip » (barres du micro-menu, 512 x 64), « small » (infobulles, 256 x 256). Sans : grande fenêtre.
function Widgets:Parchment(frame, size)
	local t = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	local tex, e = T.tex.parchment, 5
	if size == "strip" then
		tex, e = T.tex.parchmentStrip, 2
	elseif size == "small" then
		tex, e = T.tex.parchmentSmall, 3
	elseif size == "bar" then -- bords rongés (micro-menu d'un seul bloc, 0.7.131)
		tex, e = T.tex.parchmentBar, 5
	end
	t:SetTexture(tex)
	t:SetPoint("TOPLEFT", -e, e)
	t:SetPoint("BOTTOMRIGHT", e, -e)
	return t
end

-- Parchemin plein, sans contour usé (0.7.138) : volet posé par-dessus une page de la fenêtre (le grain continue).
function Widgets:ParchmentFill(frame)
	local t = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	t:SetTexture(T.tex.parchment)
	t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	t:SetAllPoints()
	return t
end

function Widgets:ParchmentHeader(frame, title)
	local h = { buttons = {} }
	h.logo = frame:CreateTexture(nil, "ARTWORK")
	h.logo:SetTexture(T.tex.microHydre)
	h.logo:SetVertexColor(T:RGB("pclass"))
	h.logo:SetSize(16, 16)
	h.logo:SetPoint("LEFT", frame, "TOPLEFT", 12, -self.HEADER_H / 2)
	h.dot = frame:CreateTexture(nil, "ARTWORK")
	h.dot:SetTexture(T.tex.dot)
	h.dot:SetVertexColor(T:RGB("pclass"))
	h.dot:SetSize(6, 6)
	h.dot:SetPoint("LEFT", h.logo, "RIGHT", 8, 0)
	h.title = self:Text(frame, "text", "pclass")
	h.title:SetPoint("LEFT", h.dot, "RIGHT", 7, 0)
	h.right = CreateFrame("Frame", nil, frame)
	h.right:SetSize(1, 1)
	h.right:SetPoint("RIGHT", frame, "TOPRIGHT", -6, -self.HEADER_H / 2)
	h.line = frame:CreateTexture(nil, "ARTWORK")
	h.line:SetHeight(1)
	h.line:SetColorTexture(T:RGB("pclass"))
	h.line:SetAlpha(0.6)
	h.line:SetPoint("LEFT", h.title, "RIGHT", 10, 0)
	h.line:SetPoint("RIGHT", h.right, "LEFT", -10, 0)
	function h:SetTitle(text) self.title:SetText(T:Upper(text or "")) end
	function h:AddButton(texture, size, onClick, tipTitle, tip)
		local b = Widgets:IconButton(frame, texture, size or 12, "pclass")
		b.hoverColor = "white"
		b:SetScript("OnClick", onClick)
		if tipTitle then Widgets:SetTooltip(b, tipTitle, tip) end
		self.buttons[#self.buttons + 1] = b
		self:Layout()
		return b
	end
	function h:Layout()
		local prev
		for _, b in ipairs(self.buttons) do
			if b:IsShown() then
				b:ClearAllPoints()
				if prev then b:SetPoint("RIGHT", prev, "LEFT", -2, 0) else b:SetPoint("RIGHT", frame, "TOPRIGHT", -6, -Widgets.HEADER_H / 2) end
				prev = b
			end
		end
		self.right:ClearAllPoints()
		if prev then self.right:SetPoint("RIGHT", prev, "LEFT", -4, 0)
		else self.right:SetPoint("RIGHT", frame, "TOPRIGHT", -12, -Widgets.HEADER_H / 2) end
	end
	h:SetTitle(title)
	return h
end

-- Bouton sur parchemin : fond sombre, liseré fin de la couleur de classe, texte clair (le bouton reste celui de
-- Widgets:Button : b:SetEnabled, b.label...).
function Widgets:ParchmentButton(parent, text, onClick)
	local b = self:Button(parent, text, true, onClick)
	local fill = b:CreateTexture(nil, "BACKGROUND", nil, -1)
	fill:SetAllPoints()
	fill:SetColorTexture(0.06, 0.055, 0.047, 0.9)
	b:SetBorderColor("pclass")
	b.label:SetTextColor(T:RGB("text"))
	b.hover:SetColorTexture(T:RGB("pclass"))
	return b
end

-- Case à cocher dorée (sur parchemin, à la place de l'interrupteur) : même usage que Widgets:Switch
-- (SetChecked, GetChecked, onChange(checked)).
function Widgets:Check(parent, onChange)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(16, 16)
	b.onChange = onChange
	b.box = b:CreateTexture(nil, "ARTWORK")
	b.box:SetAllPoints()
	b.mark = b:CreateTexture(nil, "OVERLAY")
	b.mark:SetTexture(T.tex.check)
	b.mark:SetPoint("CENTER")
	b.mark:SetSize(11, 11)
	b.mark:SetVertexColor(0.08, 0.07, 0.06)
	Widgets:Border(b, "gold")
	function b:SetChecked(checked)
		self.checked = checked and true or false
		if self.checked then
			self.box:SetColorTexture(T:RGB("gold"))
		else
			self.box:SetColorTexture(0.06, 0.055, 0.047, 0.9)
		end
		self.mark:SetShown(self.checked)
	end
	function b:GetChecked() return self.checked end
	b:SetScript("OnClick", function(self)
		self:SetChecked(not self.checked)
		local PlaySound, SOUNDKIT = _G.PlaySound, _G.SOUNDKIT
		if PlaySound and SOUNDKIT then
			pcall(PlaySound, self.checked and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
				or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
		end
		if self.onChange then self.onChange(self.checked) end
	end)
	b:SetChecked(false)
	return b
end

-- Icône aux bords rongés sur une ombre noire rongée un peu plus grande (bouton des buffs, 0.7.115 ; cases des fenêtres
-- en parchemin, 0.7.119). icon:SetItem(texture, couleur) : la couleur (qualité...) va au petit trait sous l'icône
-- quand icon.under existe ; icon.key : texte en haut à droite (touche), en bleu.
local KEY_RGB = { 0.435, 0.659, 1 } -- #6fa8ff
function Widgets:GrungeIcon(parent, s, withUnderline)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(s, s)
	local shadow = f:CreateTexture(nil, "BACKGROUND", nil, 1)
	shadow:SetTexture(T.tex.grungeShadow)
	shadow:SetVertexColor(0, 0, 0, 0.85)
	local mask = f:CreateMaskTexture()
	mask:SetTexture(T.tex.grungeMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints()
	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexCoord(0.06, 0.94, 0.06, 0.94) -- bord du dessin du jeu rogné
	icon:AddMaskTexture(mask)
	if withUnderline then
		f.under = f:CreateTexture(nil, "ARTWORK")
		f.under:SetHeight(2)
		f.under:SetPoint("TOPLEFT", f, "BOTTOMLEFT", math.floor(s * 0.1), -4)
		f.under:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", -math.floor(s * 0.1), -4)
	end
	local key = f:CreateFontString(nil, "OVERLAY")
	key:SetJustifyH("RIGHT")
	key:SetWordWrap(false)
	f.key = key
	local function fit(w)
		w = math.max(8, w or s)
		local e = math.floor(w * 0.10 + 0.5)
		shadow:ClearAllPoints()
		shadow:SetPoint("TOPLEFT", -e, e)
		shadow:SetPoint("BOTTOMRIGHT", e, -e)
		local fs = math.max(10, math.floor(w * 0.24 + 0.5))
		if not key:SetFont(T.fonts.medium, fs, "OUTLINE") then key:SetFont(_G.STANDARD_TEXT_FONT, fs, "OUTLINE") end
		key:SetTextColor(KEY_RGB[1], KEY_RGB[2], KEY_RGB[3])
		key:ClearAllPoints()
		key:SetPoint("TOPRIGHT", f, "TOPRIGHT", -math.floor(w * 0.06 + 0.5), -math.floor(w * 0.05 + 0.5))
	end
	f:SetScript("OnSizeChanged", function(_, w) fit(w) end)
	fit(s)
	function f:SetItem(texture, colorName)
		icon:SetTexture(texture)
		icon:SetShown(texture ~= nil)
		if self.under then
			self.under:SetColorTexture(T:RGB(colorName or "q1"))
			self.under:SetShown(texture ~= nil)
		end
	end
	return f
end

---------------------------------------------------------------------------
-- Interrupteur : depuis 0.7.123, une case à cocher dorée (Widgets:Check, docs/maquette-fenetre-principale-parchemin.png),
-- partout. Même usage qu'avant : local sw = Widgets:Switch(parent, function(checked) … end) ; sw:SetChecked(true).
-- sw.state : gardé (toujours caché) pour les écrans qui le cachaient déjà.
---------------------------------------------------------------------------
function Widgets:Switch(parent, onChange)
	local b = self:Check(parent, onChange)
	b.state = self:Text(b, "label", "text2")
	b.state:Hide()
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
	bg:SetColorTexture(0, 0, 0, 0.25) -- léger creux : le parchemin se voit dessous (0.7.136)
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
			Widgets:Parchment(openList, "small") -- vieux parchemin foncé, comme les infobulles (0.7.136)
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
-- Petit menu (clic droit, docs/maquette-inventaire-destination.png) : un titre en petites capitales, puis des choix
-- { value, text, sub, on = true } ; le choix actuel (ou chaque choix marqué on) a un point d'accent. Se ferme au choix, à un nouveau clic droit, ou quand la
-- souris s'en éloigne. Widgets:Menu(owner, title, items, current, onSelect).
---------------------------------------------------------------------------
local menu
local MENU_W, MENU_ROW = 300, 24
function Widgets:Menu(owner, title, items, current, onSelect)
	if not menu then
		menu = CreateFrame("Frame", "HydreMenu", UIParent)
		menu:SetFrameStrata("TOOLTIP")
		menu:SetClampedToScreen(true)
		menu:EnableMouse(true)
		Widgets:Parchment(menu, "small") -- vieux parchemin foncé, comme les infobulles (0.7.136)
		menu.title = Widgets:Label(menu, "", "pclass")
		menu.title:SetPoint("TOPLEFT", 12, -10)
		local line = Widgets:Line(menu, "line")
		line:SetPoint("TOPLEFT", 12, -26)
		line:SetPoint("TOPRIGHT", -12, -26)
		menu.rows = {}
		-- loin de la souris un moment : fermé
		menu:SetScript("OnUpdate", function(self, elapsed)
			if self:IsMouseOver(8, -8, -8, 8) or (self.owner and self.owner:IsMouseOver()) then
				self.away = 0
			else
				self.away = (self.away or 0) + elapsed
				if self.away > 0.6 then self:Hide() end
			end
		end)
	end
	if menu:IsShown() and menu.owner == owner then
		menu:Hide()
		return
	end
	menu.owner, menu.away = owner, 0
	menu:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
	-- items.width, items.row : menu plus étroit et plus serré ; items.actions = { { valeur, texte } } : petits liens
	-- sur la ligne du titre (« tout · aucun », 0.7.51)
	local rowH = items.row or MENU_ROW
	menu:SetWidth(items.width or MENU_W)
	menu.title:SetText(T:SmallCaps(title))
	menu.acts = menu.acts or {}
	for _, a in ipairs(menu.acts) do a:Hide() end
	local prev
	for k = #(items.actions or {}), 1, -1 do
		local act = items.actions[k]
		local a = menu.acts[k]
		if not a then
			a = CreateFrame("Button", nil, menu)
			a.text = Widgets:Text(a, "small", "text2")
			a.text:SetPoint("CENTER")
			a:SetScript("OnEnter", function(b) b.text:SetTextColor(T:RGB("white")) end)
			a:SetScript("OnLeave", function(b) b.text:SetTextColor(T:RGB("text2")) end)
			menu.acts[k] = a
		end
		a.text:SetText(act[2])
		a:SetSize(math.ceil(a.text:GetStringWidth()) + 8, 16)
		a:ClearAllPoints()
		if prev then a:SetPoint("RIGHT", prev, "LEFT", -2, 0) else a:SetPoint("TOPRIGHT", -8, -6) end
		a:SetScript("OnClick", function()
			menu:Hide()
			if onSelect then onSelect(act[1]) end
		end)
		a:Show()
		prev = a
	end
	for _, r in ipairs(menu.rows) do r:Hide() end
	for i, it in ipairs(items) do
		local r = menu.rows[i]
		if not r then
			r = CreateFrame("Button", nil, menu)
			r:SetHeight(MENU_ROW)
			r.hover = r:CreateTexture(nil, "BACKGROUND")
			r.hover:SetAllPoints()
			r.hover:SetColorTexture(T:Hollow())
			r.hover:Hide()
			r.dot = r:CreateTexture(nil, "ARTWORK")
			r.dot:SetTexture(T.tex.dot)
			r.dot:SetSize(5, 5)
			r.dot:SetPoint("LEFT", 6, 0)
			r.dot:SetVertexColor(T:RGB("accent"))
			-- case à cocher (it.check = true / false : choix multiples ; 0.7.51, demande du joueur)
			r.box = CreateFrame("Frame", nil, r)
			r.box:SetSize(14, 14)
			r.box:SetPoint("LEFT", 4, 0)
			r.box.bg = r.box:CreateTexture(nil, "BACKGROUND")
			r.box.bg:SetAllPoints()
			Widgets:Border(r.box, "line2")
			r.box.mark = r.box:CreateTexture(nil, "ARTWORK")
			r.box.mark:SetTexture(T.tex.check)
			r.box.mark:SetSize(11, 11)
			r.box.mark:SetPoint("CENTER")
			r.box.mark:SetVertexColor(T:RGB("bg"))
			r.text = Widgets:Text(r, "text", "text")
			r.sub = Widgets:Text(r, "small", "text3")
			r.sub:SetPoint("RIGHT", -6, 0)
			r.sub:SetJustifyH("RIGHT")
			r:SetScript("OnEnter", function(row) row.hover:Show() end)
			r:SetScript("OnLeave", function(row) row.hover:Hide() end)
			menu.rows[i] = r
		end
		local on = it[1] == current or it.on == true -- it.on : choix multiples (module LFG, « Affiner »)
		r.text:SetText(it[2])
		r.text:SetTextColor(T:RGB(on and "white" or (it.disabled and "text3" or "text")))
		r.sub:SetText(it[3] or "")
		local box = it.check ~= nil
		r.dot:SetShown(on and not box)
		r.box:SetShown(box)
		if box then
			r.box.mark:SetShown(it.check == true)
			r.box.bg:SetColorTexture(T:RGB(it.check and "accent" or "tile"))
			r.box:SetBorderColor(it.check and "accent" or "line2")
			r.text:SetTextColor(T:RGB(it.check and "white" or "text"))
		end
		r.text:ClearAllPoints()
		r.text:SetPoint("LEFT", box and 26 or 18, 0)
		r:SetEnabled(not it.disabled)
		r:SetScript("OnClick", function()
			menu:Hide()
			if onSelect then onSelect(it[1]) end
		end)
		r:ClearAllPoints()
		r:SetHeight(rowH)
		r:SetPoint("TOPLEFT", 6, -(32 + (i - 1) * rowH))
		r:SetPoint("TOPRIGHT", -6, -(32 + (i - 1) * rowH))
		r:Show()
	end
	menu:SetHeight(32 + #items * rowH + 8)
	menu:ClearAllPoints()
	local x, y = _G.GetCursorPosition()
	local sc = menu:GetEffectiveScale()
	menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / sc - 10, y / sc + 10)
	menu:Show()
end

function Widgets:HideMenu()
	if menu then menu:Hide() end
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
	function frame:SetBorderShown(shown)
		for _, t in ipairs(edges) do t:SetShown(shown) end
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
	boxBg:SetColorTexture(T:Hollow())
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

	-- bornes changées après coup (quantité à vendre : de 1 à ce qu'on a)
	function holder:SetRange(lo, hi)
		opts.min, opts.max = lo, math.max(lo, hi)
		s:SetMinMaxValues(opts.min, opts.max)
		self:SetValue(self.value or lo)
	end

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
-- Icône de classe habillée : icône officielle du jeu (lue dans le client), légère désaturation, voile pastel ; lueur
-- douce facultative (bandeau du haut). Depuis 0.7.143 (docs/maquette-icones-rongees.png, C) : bords rongés sur une
-- ombre noire rongée, comme le bouton des buffs ; plus de liseré, la couleur (classe, qualité) reste sur le nom.
-- local icon = Widgets:ClassIcon(parent, 30, true) ; icon:SetClass("ROGUE") ; icon:SetItem(texture, "q3")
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

	-- ombre noire rongée, un peu plus grande que l'icône
	local e = math.max(1, math.floor(size * 0.10 + 0.5))
	local shadow = f:CreateTexture(nil, "BACKGROUND", nil, 1)
	shadow:SetTexture(T.tex.grungeShadow)
	shadow:SetVertexColor(0, 0, 0, 0.85)
	shadow:SetPoint("TOPLEFT", -e, e)
	shadow:SetPoint("BOTTOMRIGHT", e, -e)

	local mask = f:CreateMaskTexture()
	mask:SetTexture(T.tex.grungeMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints()

	-- case vide (classe inconnue) : léger creux sombre aux mêmes bords
	local back = f:CreateTexture(nil, "BORDER")
	back:SetAllPoints()
	back:SetColorTexture(T:Hollow(0.45))
	back:AddMaskTexture(mask)

	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	icon:SetTexCoord(0.06, 0.94, 0.06, 0.94) -- bord du dessin du jeu rogné
	icon:AddMaskTexture(mask)
	if icon.SetDesaturation then icon:SetDesaturation(0.3) end

	local veil = f:CreateTexture(nil, "ARTWORK", nil, 1)
	veil:SetAllPoints()
	veil:AddMaskTexture(mask)

	function f:SetClass(classFile)
		local c = T:Color(classFile or "text")
		if classFile then
			icon:SetTexture("Interface\\Icons\\ClassIcon_" .. classFile)
			icon:Show()
		else
			icon:Hide()
		end
		veil:SetColorTexture(c.r, c.g, c.b, 0.12)
		if glow then glow:SetVertexColor(c.r, c.g, c.b, 0.35) end
	end
	-- même habillage pour une icône d'objet : icône du jeu (numéro de fichier ou chemin) ; la qualité teinte à peine
	function f:SetItem(texture, colorName)
		local c = T:Color(colorName or "q1")
		icon:SetTexture(texture)
		icon:SetShown(texture ~= nil)
		veil:SetColorTexture(c.r, c.g, c.b, 0.06)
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
	-- part en plus, juste après la partie remplie (ex. XP du repos) : bar:SetExtra(0.2, "accent") ; hachurée :
	-- bar:SetExtra(0.2, "rested", true), rayures sur un fond pâle de la même couleur (0.7.163)
	local extra = f:CreateTexture(nil, "ARTWORK", nil, 1)
	extra:SetPoint("TOPLEFT", fill, "TOPRIGHT")
	extra:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT")
	extra:Hide()
	local hatch = f:CreateTexture(nil, "ARTWORK", nil, 2)
	hatch:SetTexture(T.tex.stripes, "REPEAT", "REPEAT")
	hatch:SetHorizTile(true)
	hatch:SetVertTile(true)
	hatch:SetAllPoints(extra)
	hatch:Hide()
	function f:SetValue(frac, color)
		frac = math.max(0, math.min(1, frac or 0))
		self.frac = frac
		fill:SetColorTexture(T:RGB(color or "accent"))
		fill:SetWidth(math.max(1, self:GetWidth() * frac))
		fill:SetShown(frac > 0)
	end
	function f:SetExtra(frac, color, hatched)
		frac = math.max(0, math.min(1 - (self.frac or 0), frac or 0))
		local r, g, b = T:RGB(color or "accent")
		if hatched then
			extra:SetColorTexture(r, g, b, 0.3)
			hatch:SetVertexColor(r, g, b, 1)
		else
			extra:SetColorTexture(r, g, b)
		end
		extra:SetWidth(math.max(1, self:GetWidth() * frac))
		extra:SetShown(frac > 0)
		hatch:SetShown(hatched and frac > 0 or false)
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
-- Facultatif : labelW (largeur de la colonne des étiquettes, élargie si une étiquette est plus longue),
-- anchor = "ABOVE" (au-dessus du cadre, à droite), "BELOW", "LEFT" (à gauche du cadre), "ABOVE_CENTER" / "BELOW_CENTER" (centrée sur le cadre),
-- center = true (titre et sous-titre centrés), titleRole (rôle du titre, "name" par défaut), valuesRight = true
-- (valeurs alignées à droite), preW (colonne étroite avant la valeur, texte aligné à droite : r.pre, couleur r.preColor ;
-- listes de persos : le niveau). Par ligne : r.right (texte au bord droit, couleur r.rightColor) ; avec d.rightCol, ces textes forment une colonne
-- alignée à gauche, juste après la plus longue valeur (listes de persos : zone ou état).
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
	-- vieux parchemin foncé, comme les fenêtres (micro-menu en 0.7.125, toutes les infobulles en 0.7.133) ;
	-- d.parchment (micro-menu) : titre à la couleur de classe
	Widgets:Parchment(detail, "small")
	detail.title = Widgets:Text(detail, "name", "text")
	detail.title:SetPoint("TOPLEFT", DET_PAD, -DET_PAD)
	detail.subtitle = Widgets:Text(detail, "small", "text2")
	detail.measure = Widgets:Text(detail, "label", "text2")
	detail.measure:Hide()
	detail.footer = Widgets:Text(detail, "small", "text3")
	detail.labels, detail.values, detail.lines, detail.pres, detail.rights = {}, {}, {}, {}, {}
	return detail
end

function Widgets:ShowDetail(owner, d)
	local t = getDetail()
	t.owner = owner
	t:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
	for _, fs in ipairs(t.labels) do fs:Hide() end
	for _, fs in ipairs(t.values) do fs:Hide() end
	for _, ln in ipairs(t.lines) do ln:Hide() end
	for _, fs in ipairs(t.pres) do fs:Hide() end
	for _, fs in ipairs(t.rights) do fs:Hide() end
	local preW, nPre, nRight = d.preW or 0, 0, 0
	local colRights, maxVal = {}, 0 -- d.rightCol : textes posés après la boucle, une fois la plus longue valeur connue
	T:Apply(t.title, d.titleRole or "name")
	t.title:SetText(d.title or "")
	t.title:SetTextColor(T:RGB(d.titleColor or (d.parchment and "pclass") or "text"))
	t.subtitle:SetText(d.subtitle or "")
	t.title:ClearAllPoints()
	t.subtitle:ClearAllPoints()
	if d.center then
		t.title:SetPoint("TOP", 0, -DET_PAD)
		t.subtitle:SetPoint("TOP", t.title, "BOTTOM", 0, -4)
	else
		t.title:SetPoint("TOPLEFT", DET_PAD, -DET_PAD)
		t.subtitle:SetPoint("TOPLEFT", t.title, "BOTTOMLEFT", 0, -4)
	end
	local width = math.max(textWidth(t.title), textWidth(t.subtitle))
	local y = DET_PAD + t.title:GetStringHeight() + 4 + t.subtitle:GetStringHeight() + 12
	local nLabel, nValue, nLine = 0, 0, 0
	local labelW = d.labelW or DET_LABEL_W
	for _, r in ipairs(d.rows or {}) do -- une étiquette plus longue que la colonne : colonne élargie
		if r[1] then
			t.measure:SetText(T:SmallCaps(r[1]))
			labelW = math.max(labelW, math.ceil(textWidth(t.measure)) + 16)
		end
	end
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
			local rowW = labelW + preW + textWidth(val)
			maxVal = math.max(maxVal, textWidth(val))
			if r.pre then
				nPre = nPre + 1
				local pre = t.pres[nPre] or Widgets:Text(t, "small", "text2")
				t.pres[nPre] = pre
				pre:SetText(r.pre)
				pre:SetTextColor(T:RGB(r.preColor or "text2"))
				pre:SetJustifyH("RIGHT")
				pre:ClearAllPoints()
				pre:SetPoint("RIGHT", t, "TOPLEFT", DET_PAD + labelW + preW - 8, -(y + DET_ROW / 2))
				pre:Show()
			end
			if r.right then
				nRight = nRight + 1
				local rt = t.rights[nRight] or Widgets:Text(t, "small", "text3")
				t.rights[nRight] = rt
				rt:SetText(r.right)
				rt:SetTextColor(T:RGB(r.rightColor or "text3"))
				rt:ClearAllPoints()
				if d.rightCol then
					colRights[#colRights + 1] = { rt, y }
				else
					rt:SetPoint("RIGHT", t, "TOPRIGHT", -DET_PAD, -(y + DET_ROW / 2))
					rowW = rowW + 24 + textWidth(rt)
				end
				rt:Show()
			end
			if d.valuesRight then
				val:SetPoint("RIGHT", t, "TOPRIGHT", -DET_PAD, -(y + DET_ROW / 2))
			else
				val:SetPoint("LEFT", t, "TOPLEFT", DET_PAD + labelW + preW, -(y + DET_ROW / 2))
			end
			val:Show()
			width = math.max(width, rowW)
			y = y + DET_ROW
		end
	end
	local rightX = labelW + preW + math.ceil(maxVal) + 16
	for _, c in ipairs(colRights) do
		c[1]:SetPoint("LEFT", t, "TOPLEFT", DET_PAD + rightX, -(c[2] + DET_ROW / 2))
		width = math.max(width, rightX + textWidth(c[1]))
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
	elseif d.anchor == "ABOVE" then
		t:SetPoint("BOTTOMRIGHT", owner, "TOPRIGHT", 0, d.y or 8)
	elseif d.anchor == "ABOVE_CENTER" then
		t:SetPoint("BOTTOM", owner, "TOP", 0, d.y or 8)
	elseif d.anchor == "BELOW_CENTER" then
		t:SetPoint("TOP", owner, "BOTTOM", 0, -(d.y or 6))
	elseif d.anchor == "BELOW" then
		t:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", d.x or 0, -4)
	elseif d.anchor == "LEFT" then
		t:SetPoint("TOPRIGHT", owner, "TOPLEFT", -8, 0)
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
-- Infobulle d'objet ou de sort dessinée par Hydre, en une seule carte (docs/maquette-infobulles.png) : en tête
-- l'icône habillée, le nom (couleur de qualité pour un objet) et un sous-titre court ; puis les lignes du jeu
-- (C_TooltipInfo, comme sa propre infobulle) aux couleurs adoucies de la palette, le prix de vente en pièces ; enfin
-- les lignes d'Hydre sous un trait. Cadre à nous : une extension d'infobulles (modèle GameTooltip) ne peut pas la
-- déplacer.
-- Widgets:ShowGameTip(owner, "item" | "spell" | "lines", id, { point, relativeTo, relativePoint, x, y }, extra)
--   "lines" : id = lignes déjà lues et gardées ({ leftText, leftColor = { r, g, b }, rightText, rightColor }).
--   extra = lignes d'Hydre : { texte, couleur, right = texte à droite, rightColor = couleur }, { false } (trait),
--   { label = "Chez qui" } (étiquette en petites capitales). extra.head = { subtitle, pips = { appris, prévus, max },
--   icon, iconColor } : tête de la carte (sinon déduite de l'objet). Rend le cadre, ou nil si le jeu ne donne rien.
--   Widgets:HideGameTip(owner).
---------------------------------------------------------------------------
local GT_PAD, GT_W, GT_GAP, GT_ICON, GT_PIP = 14, 292, 3, 30, 7
local gameTip

local function readable(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function lineColor(c)
	if type(c) ~= "table" then return nil end
	local r, g, b = readable(c.r), readable(c.g), readable(c.b)
	if type(r) == "number" and type(g) == "number" and type(b) == "number" then return r, g, b end
end

-- Couleurs du jeu ramenées à la palette : blanc » texte, gris » secondaire, vert » gains, jaune » or, rouge » pertes ;
-- les autres (qualités, ensembles) gardent la leur.
local function soften(r, g, b)
	if not (r and g and b) then return nil end
	if r > 0.95 and g > 0.95 and b > 0.95 then return T:RGB("text") end
	if r < 0.8 and math.abs(r - g) < 0.08 and math.abs(g - b) < 0.08 then return T:RGB("text2") end
	if g > 0.8 and r < 0.4 and b < 0.4 then return T:RGB("gain") end
	if r > 0.9 and g > 0.6 and b < 0.3 then return T:RGB("gold") end
	if r > 0.9 and g < 0.35 and b < 0.35 then return T:RGB("loss") end
	return r, g, b
end
Widgets.SoftenColor = soften -- pour les tests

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
	Widgets:Parchment(gameTip, "small") -- vieux parchemin foncé, comme les autres infobulles (0.7.135)
	gameTip.icon = Widgets:ClassIcon(gameTip, GT_ICON)
	gameTip.icon:SetPoint("TOPLEFT", GT_PAD, -GT_PAD)
	gameTip.name = Widgets:Text(gameTip, "name", "text")
	gameTip.name:SetJustifyH("LEFT")
	gameTip.name:SetWordWrap(true)
	gameTip.sub = Widgets:Text(gameTip, "small", "text2")
	gameTip.sub:SetJustifyH("LEFT")
	gameTip.pips = {}
	gameTip.lefts, gameTip.rights, gameTip.seps, gameTip.coins = {}, {}, {}, {}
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

-- Description pas encore chargée ? Un talent passif pas encore vu ne donne que « nom, Passive » au premier survol
-- (0.7.170) : on demande au jeu si le sort est en mémoire et si sa description est là, pas seulement le nombre de lignes.
local function incomplete(kind, id, lines)
	if #lines <= 2 then return true end
	if kind == "spell" then
		local S = _G.C_Spell
		if S and S.IsSpellDataCached then
			local ok, cached = pcall(S.IsSpellDataCached, id)
			if ok and readable(cached) == false then return true end
		end
		if S and S.GetSpellDescription then
			local ok, desc = pcall(S.GetSpellDescription, id)
			local text = ok and readable(desc)
			if text == "" then return true end
		end
	elseif kind == "item" then
		local CI = _G.C_Item
		if CI and CI.IsItemDataCachedByID then
			local ok, cached = pcall(CI.IsItemDataCachedByID, id)
			if ok and readable(cached) == false then return true end
		end
	end
	return false
end

-- Tête d'un objet : icône, couleur de qualité, sous-titre (« Cuir · Pieds · niveau 21 », « Artisanat · Cuir »), et
-- la ligne du jeu qui redit l'emplacement et le type (« Pieds    Cuir »), à ne pas répéter.
local function itemHead(id)
	local CI = _G.C_Item
	if not CI then return {} end
	local head = {}
	if CI.GetItemIconByID then
		local ok, icon = pcall(CI.GetItemIconByID, id)
		head.icon = ok and readable(icon) or nil
	end
	if CI.GetItemQualityByID then
		local ok, quality = pcall(CI.GetItemQualityByID, id)
		local q = ok and readable(quality)
		head.color = type(q) == "number" and q >= 0 and q <= 7 and ("q" .. q) or "q1"
	end
	if CI.GetItemInfoInstant then
		local ok, _, rawType, rawSub, rawLoc = pcall(CI.GetItemInfoInstant, id)
		local itemType, subType, equipLoc = readable(rawType), readable(rawSub), readable(rawLoc)
		local slot = ok and type(equipLoc) == "string" and equipLoc ~= "" and _G[equipLoc] or nil
		if type(slot) ~= "string" or slot == "" then slot = nil end
		local parts = {}
		if slot then
			if type(subType) == "string" and subType ~= "" then parts[#parts + 1] = subType end
			parts[#parts + 1] = slot
			if CI.GetDetailedItemLevelInfo then
				local okL, rawLevel = pcall(CI.GetDetailedItemLevelInfo, id)
				local level = okL and readable(rawLevel)
				if type(level) == "number" and level > 1 then parts[#parts + 1] = L.TIP_ITEM_LEVEL:format(level) end
			end
		elseif ok then
			if type(itemType) == "string" and itemType ~= "" then parts[#parts + 1] = itemType end
			if type(subType) == "string" and subType ~= "" and subType ~= itemType then parts[#parts + 1] = subType end
		end
		head.subtitle = #parts > 0 and table.concat(parts, " · ") or nil
		head.slot, head.subType = slot, subType
	end
	return head
end

local function spellIcon(id)
	local CS = _G.C_Spell
	if not (CS and CS.GetSpellTexture) then return nil end
	local ok, icon = pcall(CS.GetSpellTexture, id)
	return ok and readable(icon) or nil
end

-- Lignes du corps (sans la première, le nom, montrée en tête) : { left, right, r, g, b, rr, rg, rb } ou
-- { price = cuivre, left = libellé }.
local function bodyRows(lines, head)
	local rows = {}
	for i = 2, #lines do
		local l = lines[i]
		local left, right = readable(l.leftText), readable(l.rightText)
		local price = readable(l.price)
		if type(left) ~= "string" then left = nil end
		if type(right) ~= "string" or right == "" then right = nil end
		if type(price) == "number" and price > 0 then
			local text = left and left:gsub("%s*:%s*$", "") or ""
			rows[#rows + 1] = { price = price, left = text ~= "" and text or L.TIP_SELL_PRICE }
		elseif left and not (head.slot and left == head.slot and (right == nil or right == head.subType)) then
			local r, g, b = soften(lineColor(l.leftColor))
			local rr, rg, rb = soften(lineColor(l.rightColor))
			rows[#rows + 1] = { left = left, right = right, r = r, g = g, b = b, rr = rr, rg = rg, rb = rb }
		end
	end
	return rows
end

local function pool(t, list, i, make)
	local o = t[list][i]
	if not o then
		o = make()
		t[list][i] = o
	end
	return o
end

local function headName(lines)
	local first = lines[1]
	local name = first and readable(first.leftText)
	if not first then return type(name) == "string" and name or "" end
	-- « first and lineColor(...) » ne garderait que la première des trois valeurs (rouge seul)
	local r, g, b = lineColor(first.leftColor)
	return type(name) == "string" and name or "", r, g, b
end

function Widgets:ShowGameTip(owner, kind, id, anchor, extra, retry)
	local lines = id and gameLines(kind, id)
	if not lines then return nil end
	if (kind == "spell" or kind == "item") and (retry or 0) < 8 and incomplete(kind, id, lines) then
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
	for _, list in ipairs({ t.lefts, t.rights, t.seps, t.coins, t.pips }) do
		for _, o in ipairs(list) do o:Hide() end
	end

	-- tête : icône habillée, nom, sous-titre, rangs (talent)
	local given = extra and extra.head or {}
	local head = kind == "item" and itemHead(id) or {}
	local icon = given.icon or head.icon or (kind == "spell" and spellIcon(id)) or nil
	local name, nr, ng, nb = headName(lines)
	local subtitle = given.subtitle or head.subtitle
	local pips = given.pips
	local x = GT_PAD
	if icon then
		t.icon:SetItem(icon, given.iconColor or head.color or "text2")
		t.icon:Show()
		x = GT_PAD + GT_ICON + 10
	else
		t.icon:Hide()
	end
	local pipW = pips and (pips[3] * (GT_PIP + 4)) or 0
	if pips then
		for i = 1, pips[3] do
			local dot = pool(t, "pips", i * 2 - 1, function()
				local d = t:CreateTexture(nil, "ARTWORK")
				d:SetTexture(T.tex.dot)
				return d
			end)
			local hole = pool(t, "pips", i * 2, function()
				local d = t:CreateTexture(nil, "ARTWORK", nil, 1)
				d:SetTexture(T.tex.dot)
				d:SetVertexColor(T:RGB("tile"))
				return d
			end)
			dot:SetSize(GT_PIP, GT_PIP)
			dot:ClearAllPoints()
			dot:SetPoint("TOPRIGHT", -(GT_PAD + (pips[3] - i) * (GT_PIP + 4)), -(GT_PAD + 4))
			dot:SetVertexColor(T:RGB(i <= (pips[2] or 0) and "text" or "line2"))
			dot:Show()
			-- prévu au plan mais pas encore appris : point cerclé
			hole:SetSize(GT_PIP - 4, GT_PIP - 4)
			hole:ClearAllPoints()
			hole:SetPoint("CENTER", dot, "CENTER")
			hole:SetShown(i > (pips[1] or 0) and i <= (pips[2] or 0))
		end
	end
	t.name:SetWidth(GT_PAD + GT_W - x - (pipW > 0 and pipW + 6 or 0))
	t.name:SetText(name)
	-- qualité d'un objet : couleur du nom et liseré de l'icône (le contour gris est parti avec le parchemin, 0.7.135)
	if kind == "item" and head.color then
		t.name:SetTextColor(T:RGB(head.color))
	elseif nr then
		t.name:SetTextColor(soften(nr, ng, nb))
	else
		t.name:SetTextColor(T:RGB("text"))
	end
	t.sub:SetWidth(GT_PAD + GT_W - x)
	t.sub:SetText(subtitle or "")
	t.sub:SetShown(subtitle ~= nil)
	local blockH = t.name:GetStringHeight() + (subtitle and (3 + t.sub:GetStringHeight()) or 0)
	local headH = icon and math.max(GT_ICON, blockH) or blockH
	local top = GT_PAD + (icon and math.max(0, (GT_ICON - blockH) / 2) or 0)
	t.name:ClearAllPoints()
	t.name:SetPoint("TOPLEFT", x, -top)
	t.sub:ClearAllPoints()
	t.sub:SetPoint("TOPLEFT", t.name, "BOTTOMLEFT", 0, -3)
	local y = GT_PAD + headH

	local nSep, nRow, nCoin = 0, 0, 0
	local function sep(gapAbove)
		y = y + gapAbove
		nSep = nSep + 1
		local ln = pool(t, "seps", nSep, function() return Widgets:Line(t, "line2", "ARTWORK") end)
		ln:ClearAllPoints()
		ln:SetPoint("TOPLEFT", GT_PAD, -y)
		ln:SetPoint("TOPRIGHT", -GT_PAD, -y)
		ln:Show()
		y = y + 8
	end
	local function row(left, role, r, g, b, right, rr, rg, rb)
		nRow = nRow + 1
		local rfs = pool(t, "rights", nRow, function() return Widgets:Text(t, "small", "text") end)
		local rightW = 0
		if right then
			rfs:SetText(right)
			if rr then rfs:SetTextColor(rr, rg, rb) else rfs:SetTextColor(T:RGB("text")) end
			rfs:ClearAllPoints()
			rfs:SetPoint("TOPRIGHT", -GT_PAD, -y)
			rfs:Show()
			rightW = textWidth(rfs) + 12
		end
		local fs = pool(t, "lefts", nRow, function() return Widgets:Text(t, "small", "text") end)
		T:Apply(fs, role, "text")
		fs:SetWordWrap(true)
		fs:SetJustifyH("LEFT")
		fs:SetWidth(GT_W - rightW)
		fs:SetText(left)
		if r then fs:SetTextColor(r, g, b) end
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", GT_PAD, -y)
		fs:Show()
		y = y + fs:GetStringHeight() + GT_GAP
		return fs
	end

	local body = bodyRows(lines, head)
	local any = #body > 0 or (extra and extra[1])
	if any then sep(8) end
	for _, b in ipairs(body) do
		if b.price then
			local fs = row(b.left, "small", T:RGB("text2"))
			nCoin = nCoin + 1
			local m = pool(t, "coins", nCoin, function() return Widgets:Coins(t, "small") end)
			m:SetAmount(b.price)
			m:ClearAllPoints()
			m:SetPoint("RIGHT", t, "TOPRIGHT", -GT_PAD, -(y - GT_GAP - fs:GetStringHeight() / 2))
			m:Show()
		else
			row(b.left, "small", b.r, b.g, b.b, b.right, b.rr, b.rg, b.rb)
		end
	end
	if extra and extra[1] then
		if #body > 0 then sep(6 - GT_GAP) end
		for _, e in ipairs(extra) do
			if e[1] == false then
				sep(4 - GT_GAP)
			elseif e.label then
				y = y + 2
				local fs = row(T:SmallCaps(e.label), "label", T:RGB("text2"))
				fs:SetWordWrap(false)
				y = y + 2
			else
				local rr, rg, rb
				if e.right then rr, rg, rb = T:RGB(e.rightColor or "text2") end
				local r, g, b = T:RGB(e[2] or "text2")
				row(e[1], "small", r, g, b, e.right, rr, rg, rb)
			end
		end
	end
	t:SetSize(GT_W + GT_PAD * 2, math.ceil(y + GT_PAD - (any and GT_GAP or 0)))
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
