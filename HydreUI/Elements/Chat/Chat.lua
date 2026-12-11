-- HydreUI · Discussion (docs/maquette-ui-discussion.png, validée le 11/12/2026). Étape 1 : les fenêtres de
-- discussion du jeu (ChatFrame1..N) habillées : fond sombre à l'opacité réglée sous les messages, liseré fin ; onglets
-- en petites capitales, l'ouvert en blanc souligné de turquoise, point turquoise sur un onglet qui reçoit un message ;
-- saisie collée sous la fenêtre, de sa largeur (au repos : le fond de la discussion ; en tapant : une case pleine) ;
-- boutons du jeu (amis, canaux, menu, défilement, voix) retirés ; deux icônes au-dessus : copier la discussion,
-- revenir en bas. Place et taille : mode édition (« Discussion ») ou réglages.
-- Étape 2 (plus tard) : canaux raccourcis, heure [21:05] en gris, noms en couleur de classe, liens web, effacement.
-- Idées reprises de CœurUI (module Discussion, projet du joueur), simplifiées ; ses pièges évités :
-- * le jeu garde tout (canaux, onglets, saisie, historique, clics sur les noms et les objets) : rien n'est remplacé,
--   ses fonctions ne sont jamais réécrites (hooksecurefunc seulement) ;
-- * textes « secrets » (le jeu en cache certains en combat) : jamais lus ni modifiés (titre des onglets, copie) ;
-- * le jeu replace sa discussion (mode édition du jeu, glisser...) et sa saisie : on les remet aussitôt sur nos
--   cadres (crochet sur leur SetPoint) ; il garde sa discussion loin du bord de l'écran : marges retirées ;
-- * le jeu rend les onglets à moitié transparents quand la souris n'est pas dessus : ils restent nets ;
-- * boutons du jeu rangés dans un cadre caché (jamais détruits) ; décor du jeu sans image (il change son opacité
--   au survol : sans image, il reste invisible) ;
-- * fenêtres ouvertes plus tard (onglet de murmures, fenêtre détachée) : habillées au passage.
-- Couper l'élément demande un /reload.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local hooksecurefunc = _G.hooksecurefunc

local el
local function S() return el:Settings() end

local issecret = _G.issecretvalue or function() return false end
local function known(v) return v ~= nil and not issecret(v) end

local INSET = 6          -- marge du fond autour des messages
local EDIT_GAP = 8       -- entre le fond et la saisie
local EDIT_H = 26
local TAB_SIZE = 10      -- taille du texte des onglets
local DEFAULT_POS = { "BOTTOMLEFT", 24, 70, "BOTTOMLEFT" }

local built = false
local holder, tools, hiddenParent
local placing, placingEdit = false, false
local frames = {}        -- fenêtre de discussion habillée » { back, edge, eb, ebBack, ebEdge }
local tabs = {}          -- onglet habillé » { line, dot, fs }
local editOwner = {}     -- saisie habillée » sa fenêtre de discussion

---------------------------------------------------------------------------
-- Outils
---------------------------------------------------------------------------
local function hidden()
	if not hiddenParent then
		hiddenParent = CreateFrame("Frame")
		hiddenParent:Hide()
	end
	return hiddenParent
end

-- Range un cadre du jeu dans le cadre invisible (il peut se montrer, on ne le voit plus).
local function stash(frame)
	if frame and frame.SetParent and not (frame.IsForbidden and frame:IsForbidden()) then
		frame:SetParent(hidden())
	end
end

-- Texture du jeu rendue invisible pour de bon.
local function clear(t)
	if t and t.SetTexture and not (t.IsForbidden and t:IsForbidden()) then
		t:SetTexture(nil)
		t:SetAlpha(0)
	end
end

local function eachChatFrame(fn)
	for i = 1, (_G.NUM_CHAT_WINDOWS or 10) do
		local cf = _G["ChatFrame" .. i]
		if cf then fn(cf, i) end
	end
end

local function tabOf(cf)
	return cf and _G[cf:GetName() .. "Tab"]
end

local function tabText(tab)
	return rawget(tab, "Text") or _G[tab:GetName() .. "Text"]
end

local function editOf(cf)
	return rawget(cf, "editBox") or _G[cf:GetName() .. "EditBox"]
end

-- Fenêtre ouverte dans l'ensemble des onglets (ou la discussion par défaut).
local function selectedFrame()
	local dock = _G.GENERAL_CHAT_DOCK
	local get = _G.FCFDock_GetSelectedWindow
	if dock and type(get) == "function" then
		local ok, cf = pcall(get, dock)
		if ok and cf then return cf end
	end
	return _G.SELECTED_CHAT_FRAME or _G.DEFAULT_CHAT_FRAME or _G.ChatFrame1
end

local function alpha() return (S().alpha or 75) / 100 end

---------------------------------------------------------------------------
-- Place et taille
---------------------------------------------------------------------------
local function place()
	local cf = _G.ChatFrame1
	if not (cf and holder) then return end
	placing = true
	holder:SetSize(S().width, S().height)
	-- le jeu tient sa discussion à distance du bord de l'écran : sans ces marges, elle est exactement sur notre cadre
	if cf.SetClampRectInsets then cf:SetClampRectInsets(0, 0, 0, 0) end
	cf:ClearAllPoints()
	cf:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
	cf:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, 0)
	placing = false
end

local function placeHolder()
	if not holder then return end
	local p = S().pos or DEFAULT_POS
	holder:ClearAllPoints()
	holder:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
	place()
end

---------------------------------------------------------------------------
-- Fond et saisie
---------------------------------------------------------------------------
local function paintFrame(cf)
	local f = frames[cf]
	if not f then return end
	local a = alpha()
	f.back:SetColorTexture(T:Color("bg").r, T:Color("bg").g, T:Color("bg").b, a)
	f.back:SetShown(a > 0)
	f.edge:SetBorderShown(a > 0)
end

-- Saisie : au repos, le fond de la discussion ; en tapant, une case pleine au liseré plus clair.
local function paintEdit(eb)
	local cf = eb and editOwner[eb]
	local f = cf and frames[cf]
	if not (f and f.ebBack) then return end
	local typing = eb:HasFocus()
	local a = typing and 1 or alpha()
	local c = T:Color(typing and "tile" or "bg")
	f.ebBack:SetColorTexture(c.r, c.g, c.b, a)
	f.ebBack:SetShown(a > 0)
	f.ebEdge:SetBorderShown(a > 0)
	f.ebEdge:SetBorderColor(typing and "label" or "line2")
end

local function paintAll()
	for cf in pairs(frames) do
		paintFrame(cf)
		local f = frames[cf]
		if f.eb then paintEdit(f.eb) end
	end
end

local function placeEditBox(eb)
	local cf = editOwner[eb]
	if not cf then return end
	-- fenêtres de l'ensemble des onglets : sous la discussion principale ; fenêtre détachée : sous elle-même
	local anchor = (rawget(cf, "isDocked") and _G.ChatFrame1) or cf
	placingEdit = true
	eb:ClearAllPoints()
	eb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", -INSET, -INSET - EDIT_GAP)
	eb:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", INSET, -INSET - EDIT_GAP)
	eb:SetHeight(EDIT_H)
	placingEdit = false
end

local EDIT_TEXTURES = { "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight", "focusLeft", "focusMid",
	"focusRight" }

local function clearEdit(eb, own)
	for _, region in ipairs({ eb:GetRegions() }) do
		if not own[region] and region.GetObjectType and region:GetObjectType() == "Texture" then clear(region) end
	end
	local nine = rawget(eb, "NineSlice")
	if nine and nine.SetAlpha then nine:SetAlpha(0) end
end

local function applyFont(cf)
	local size = S().fontSize
	local _, _, flags = cf:GetFont()
	T:SetFontSize(cf, "text", size, nil, flags)
	local eb = editOf(cf)
	if eb then
		T:SetFontSize(eb, "text", size)
		local header = rawget(eb, "header") or _G[eb:GetName() .. "Header"]
		if header then T:SetFontSize(header, "text", size) end
	end
end

local function skinEdit(cf, f)
	local eb = editOf(cf)
	if not eb or editOwner[eb] then return end
	editOwner[eb] = cf
	f.eb = eb
	local name = eb:GetName()
	for _, key in ipairs(EDIT_TEXTURES) do
		if name then clear(_G[name .. key]) end
		clear(rawget(eb, key))
	end
	-- notre fond : un cadre derrière la saisie (ses textures du jeu, remises par le jeu, sont retirées au passage)
	local box = CreateFrame("Frame", nil, eb)
	box:SetAllPoints()
	box:SetFrameLevel(math.max(0, eb:GetFrameLevel() - 1))
	f.ebBack = box:CreateTexture(nil, "BACKGROUND", nil, -8)
	f.ebBack:SetAllPoints()
	Widgets:Border(box, "line2")
	f.ebEdge = box
	local own = {}
	clearEdit(eb, own)
	eb:HookScript("OnEditFocusGained", function(self) clearEdit(self, own) paintEdit(self) end)
	eb:HookScript("OnEditFocusLost", paintEdit)
	eb:HookScript("OnShow", function(self) clearEdit(self, own) paintEdit(self) end)
	placeEditBox(eb)
	hooksecurefunc(eb, "SetPoint", function(self)
		if not placingEdit and el.on then placeEditBox(self) end
	end)
	paintEdit(eb)
end

---------------------------------------------------------------------------
-- Onglets
---------------------------------------------------------------------------
local function paintTab(tab, selected)
	local t = tabs[tab]
	if not t then return end
	if t.fs then t.fs:SetTextColor(T:RGB(selected and "white" or "text2")) end
	t.line:SetShown(selected and true or false)
end

local function isSelected(cf)
	if not rawget(cf, "isDocked") then return true end -- fenêtre détachée : son onglet est le sien
	return cf == selectedFrame()
end

local function paintTabs()
	eachChatFrame(function(cf)
		local tab = tabOf(cf)
		if tab then paintTab(tab, isSelected(cf)) end
	end)
end

local function skinTab(tab)
	if not tab or tabs[tab] then return end
	local t = {}
	tabs[tab] = t
	for _, region in ipairs({ tab:GetRegions() }) do
		if region.GetObjectType and region:GetObjectType() == "Texture" then clear(region) end
	end
	for _, key in ipairs({ "glow", "Glow", "conversationIcon" }) do clear(rawget(tab, key)) end
	local fs = tabText(tab)
	t.fs = fs
	if fs then
		T:SetFontSize(fs, "label", TAB_SIZE)
		fs:SetShadowOffset(1, -1)
		fs:SetShadowColor(0, 0, 0, 0.9)
		-- petites capitales : le texte remis par le jeu passe en majuscules (accents compris), jamais un texte secret
		local busy = false
		local function toUpper(self, text)
			if busy or not el.on or type(text) ~= "string" or issecret(text) then return end
			local up = T:Upper(text)
			if up == text then return end
			busy = true
			self:SetText(up)
			busy = false
		end
		hooksecurefunc(fs, "SetText", toUpper)
		toUpper(fs, fs:GetText())
	end
	-- onglet ouvert : trait turquoise dessous
	t.line = tab:CreateTexture(nil, "OVERLAY")
	t.line:SetColorTexture(T:RGB("accent"))
	t.line:SetHeight(1)
	if fs then
		t.line:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
		t.line:SetPoint("TOPRIGHT", fs, "BOTTOMRIGHT", 0, -3)
	end
	t.line:Hide()
	-- point : un message est arrivé dans cet onglet
	t.dot = tab:CreateTexture(nil, "OVERLAY")
	t.dot:SetTexture(T.tex.dot)
	t.dot:SetVertexColor(T:RGB("accent"))
	t.dot:SetSize(5, 5)
	if fs then t.dot:SetPoint("BOTTOMLEFT", fs, "TOPRIGHT", 1, -3) end
	t.dot:Hide()
	-- le jeu rend les onglets à moitié transparents quand la souris n'est pas sur la discussion : ils restent nets
	local settingAlpha = false
	hooksecurefunc(tab, "SetAlpha", function(self, a)
		if settingAlpha or not el.on or a == 1 or not self:IsShown() then return end
		settingAlpha = true
		self:SetAlpha(1)
		settingAlpha = false
	end)
	tab:SetAlpha(1)
end

---------------------------------------------------------------------------
-- Fenêtres
---------------------------------------------------------------------------
local FRAME_TEXTURES = { "Background", "TopLeftTexture", "BottomLeftTexture", "TopRightTexture", "BottomRightTexture",
	"LeftTexture", "RightTexture", "BottomTexture", "TopTexture" }

local function skinFrame(cf)
	if frames[cf] or (cf.IsForbidden and cf:IsForbidden()) then return end
	local f = {}
	frames[cf] = f
	-- fond dessiné sur la fenêtre elle-même, tout au fond : toujours sous les messages ; chaque fenêtre a le sien
	f.back = cf:CreateTexture(nil, "BACKGROUND", nil, -8)
	f.back:SetPoint("TOPLEFT", -INSET, INSET)
	f.back:SetPoint("BOTTOMRIGHT", INSET, -INSET)
	local edge = CreateFrame("Frame", nil, cf)
	edge:SetPoint("TOPLEFT", -INSET, INSET)
	edge:SetPoint("BOTTOMRIGHT", INSET, -INSET)
	edge:SetFrameLevel(math.max(0, cf:GetFrameLevel() - 1))
	Widgets:Border(edge, "line2")
	f.edge = edge
	local name = cf:GetName()
	for _, key in ipairs(_G.CHAT_FRAME_TEXTURES or FRAME_TEXTURES) do clear(_G[name .. key]) end
	clear(rawget(cf, "Background"))
	-- boutons du jeu sur le côté (haut, bas, défilement, coin de taille) : retirés (nos icônes les remplacent)
	stash(_G[name .. "ButtonFrame"])
	stash(rawget(cf, "buttonFrame"))
	stash(rawget(cf, "ScrollBar"))
	stash(rawget(cf, "ScrollToBottomButton"))
	stash(rawget(cf, "ResizeButton"))
	stash(_G[name .. "ResizeButton"])
	skinEdit(cf, f)
	skinTab(tabOf(cf))
	applyFont(cf)
	paintFrame(cf)
end

-- Barre de filtres du Journal de combat (« Mes actions »...) : son fond noir du jeu devient invisible.
local function skinCombatBar()
	local bar = _G.CombatLogQuickButtonFrame_Custom
	if not bar or tabs[bar] or (bar.IsForbidden and bar:IsForbidden()) then return end
	tabs[bar] = false
	for _, region in ipairs({ bar:GetRegions() }) do
		if region.GetObjectType and region:GetObjectType() == "Texture" then region:SetAlpha(0) end
	end
	local tex = _G.CombatLogQuickButtonFrame_CustomTexture
	if tex and tex.SetAlpha then tex:SetAlpha(0) end
end

-- Boutons du jeu hors des fenêtres (amis, canaux, voix, menu, lecture du texte) : retirés.
local GAME_BUTTONS = { "ChatFrameMenuButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton",
	"ChatFrameToggleVoiceMuteButton", "QuickJoinToastButton", "TextToSpeechButtonFrame", "FriendsMicroButton" }

local function skinAll()
	if not el.on then return end
	eachChatFrame(skinFrame)
	skinCombatBar()
	if not _G.InCombatLockdown() then
		for _, key in ipairs(GAME_BUTTONS) do stash(_G[key]) end
	end
	paintTabs()
end

---------------------------------------------------------------------------
-- Copier la discussion : une fenêtre avec les derniers messages en texte, tout sélectionné
---------------------------------------------------------------------------
local copyWin

local function plain(text)
	text = text:gsub("|T.-|t", "")
	text = text:gsub("|A.-|a", "")
	text = text:gsub("|H.-|h(.-)|h", "%1")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
	text = text:gsub("|r", "")
	return text
end

local function buildCopy()
	if copyWin then return copyWin end
	local w = CreateFrame("Frame", "HydreUIChatCopy", UIParent)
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
	_G.tinsert(_G.UISpecialFrames, "HydreUIChatCopy") -- Échap la ferme
	w.title = Widgets:Label(w, "")
	w.title:SetPoint("LEFT", w, "TOPLEFT", 14, -17)
	local close = Widgets:IconButton(w, T.tex.close, 14, "accent")
	close:SetColor("accent", "white")
	close:SetPoint("RIGHT", w, "TOPRIGHT", -6, -17)
	close:SetScript("OnClick", function() w:Hide() end)
	local line = Widgets:Line(w, "line2")
	line:SetPoint("TOPLEFT", 1, -34)
	line:SetPoint("TOPRIGHT", -1, -34)
	local hint = Widgets:Text(w, "small", "text3", L.CH_COPY_HINT)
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

local function copyChat()
	local cf = selectedFrame()
	if not (cf and cf.GetNumMessages and cf.GetMessageInfo) then return end
	local lines = {}
	local n = cf:GetNumMessages()
	for i = math.max(1, n - 199), n do
		local text = cf:GetMessageInfo(i)
		if known(text) and type(text) == "string" then lines[#lines + 1] = plain(text) end
	end
	if #lines == 0 then lines[1] = L.CH_COPY_EMPTY end
	local w = buildCopy()
	local tab = tabOf(cf)
	local fs = tab and tabText(tab)
	local title = fs and fs:GetText()
	w.title:SetText(T:SmallCaps(L.CH_COPY_TITLE:format(known(title) and title or "")))
	w.text = table.concat(lines, "\n")
	w.edit:SetText(w.text)
	w:Show()
	w.edit:SetFocus()
	w.edit:HighlightText()
	-- la fin visible (après la mise en page du texte)
	_G.C_Timer.After(0, function() w.scroll:SetVerticalScroll(w.scroll:GetVerticalScrollRange()) end)
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------
local function toolButton(texture, title, text, onClick)
	local b = Widgets:IconButton(tools, texture, 14, "accent")
	b:SetColor("accent", "white")
	b:SetScript("OnClick", onClick)
	Widgets:SetTooltip(b, title, text, "ANCHOR_BOTTOM")
	return b
end

local function build()
	if built or not _G.ChatFrame1 then return end
	built = true
	holder = CreateFrame("Frame", "HydreUIChat", UIParent)
	holder:SetSize(S().width, S().height)
	-- icônes au-dessus de la discussion, à droite des onglets : copier, revenir en bas
	tools = CreateFrame("Frame", nil, holder)
	tools:SetSize(48, 22)
	tools:SetPoint("BOTTOMRIGHT", holder, "TOPRIGHT", INSET + 2, INSET)
	tools:SetFrameStrata("MEDIUM")
	local bottom = toolButton(T.tex.bottom, L.CH_BOTTOM, nil, function()
		local cf = selectedFrame()
		if cf and cf.ScrollToBottom then cf:ScrollToBottom() end
	end)
	bottom:SetPoint("RIGHT")
	local copy = toolButton(T.tex.copy, L.CH_COPY, L.CH_COPY_DESC, copyChat)
	copy:SetPoint("RIGHT", bottom, "LEFT", 0, 0)

	-- le jeu replace sa discussion (son mode édition, glisser...) : on la remet sur notre cadre
	hooksecurefunc(_G.ChatFrame1, "SetPoint", function()
		if not placing and el.on then place() end
	end)
	if type(_G.FCFTab_UpdateColors) == "function" then
		hooksecurefunc("FCFTab_UpdateColors", function(tab, selected)
			if el.on and tabs[tab] then paintTab(tab, selected) end
		end)
	end
	if type(_G.FCF_StartAlertFlash) == "function" then
		hooksecurefunc("FCF_StartAlertFlash", function(cf)
			local t = tabs[tabOf(cf)]
			if el.on and S().dot and t then t.dot:Show() end
		end)
	end
	if type(_G.FCF_StopAlertFlash) == "function" then
		hooksecurefunc("FCF_StopAlertFlash", function(cf)
			local t = tabs[tabOf(cf)]
			if t then t.dot:Hide() end
		end)
	end
	if type(_G.FCF_SetChatWindowFontSize) == "function" then
		hooksecurefunc("FCF_SetChatWindowFontSize", function()
			if el.on then for cf in pairs(frames) do applyFont(cf) end end
		end)
	end
	placeHolder()
	skinAll()
end

local function registerEdit()
	local E = UI.Edit
	if not E then return end
	E:Register({
		key = "chat.window", name = L.CH_NAME, owner = L.CH_NAME, point = "BOTTOMLEFT",
		get = function() return holder end,
		getPos = function()
			local p = S().pos or DEFAULT_POS
			return p[1], p[2], p[3], p[4] or p[1]
		end,
		setPos = function(point, x, y)
			S().pos = point and { point, x, y, "CENTER" } or nil
			placeHolder()
		end,
		resize = { label = L.CH_SIZE, minW = 300, maxW = 900, minH = 120, maxH = 600,
			get = function() return S().width, S().height end,
			apply = function(w, h)
				S().width = math.floor(w + 0.5)
				S().height = math.floor(h + 0.5)
				place()
			end },
		settings = function() UI.Window:Open("el:discussion") end,
	})
end

---------------------------------------------------------------------------
-- Rubrique de réglages
---------------------------------------------------------------------------
local COL_W, ROW_H, GAP_ROWS, SLIDER_W = 420, 44, 22, 140

local function buildPage(frame)
	local c = {}
	local rows = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
	local function slider(key, min, max, step, fmt, after)
		c[key] = Widgets:Slider(frame, { min = min, max = max, step = step, width = SLIDER_W, value = S()[key],
			format = fmt, onChange = function(v)
				S()[key] = v
				if built then after() end
			end })
		return c[key]
	end
	rows:Section(L.CH_SEC_WINDOW)
	rows:Row(L.CH_ALPHA, nil, slider("alpha", 0, 100, 5, function(v) return ("%d %%"):format(v) end, paintAll))
	rows:Row(L.CH_FONT, nil, slider("fontSize", 9, 20, 1, nil, function()
		for cf in pairs(frames) do applyFont(cf) end
	end))
	rows:Row(L.CH_WIDTH, L.CH_WIDTH_DESC, slider("width", 300, 900, 10, nil, place))
	rows:Row(L.CH_HEIGHT, nil, slider("height", 120, 600, 10, nil, place))
	rows:Gap()
	rows:Section(L.CH_SEC_TABS)
	c.dot = Widgets:Switch(frame, function(value)
		S().dot = value
		if not value then
			for _, t in pairs(tabs) do
				if t then t.dot:Hide() end
			end
		end
	end)
	rows:Row(L.CH_DOT, L.CH_DOT_DESC, c.dot)
	frame.controls = c
end

local function showPage(frame)
	local c = frame.controls
	for _, key in ipairs({ "alpha", "fontSize", "width", "height" }) do c[key]:SetValue(S()[key]) end
	c.dot:SetChecked(S().dot and true or false)
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
local ticker

el = UI.Elements:Register({
	key = "discussion",
	name = L.CH_NAME,
	desc = L.CH_DESC,
	order = 45,
	default = false,
	reload = true, -- la discussion du jeu ne revient telle quelle qu'après un /reload
	settings = { alpha = 75, fontSize = 13, width = 430, height = 190, dot = true },
		-- et pos = { point, x, y, relPoint }
	page = { build = buildPage, onShow = showPage },
	Enable = function()
		build()
		skinAll()
		-- fenêtres ouvertes plus tard (onglet de murmures, fenêtre détachée) : habillées au passage
		for _, event in ipairs({ "UPDATE_CHAT_WINDOWS", "UPDATE_FLOATING_CHAT_WINDOWS" }) do
			pcall(UI.On, UI, event, el, skinAll)
		end
		UI:On("PLAYER_REGEN_ENABLED", el, skinAll)
		if not ticker then ticker = _G.C_Timer.NewTicker(2, skinAll) end
		registerEdit()
	end,
	Disable = function()
		UI:OffAll(el)
		if ticker then
			ticker:Cancel()
			ticker = nil
		end
		if UI.Edit then UI.Edit:Unregister("chat.window") end
	end,
})
