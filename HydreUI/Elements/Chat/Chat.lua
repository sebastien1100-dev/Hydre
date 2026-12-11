-- HydreUI · Discussion (docs/maquette-ui-discussion.png, validée le 11/12/2026). Étape 1 : les fenêtres de
-- discussion du jeu (ChatFrame1..N) habillées : fond sombre à l'opacité réglée sous les messages, liseré fin ; onglets
-- en petites capitales, l'ouvert en blanc souligné de turquoise, point turquoise sur un onglet qui reçoit un message ;
-- saisie collée sous la fenêtre, de sa largeur (au repos : le fond de la discussion ; en tapant : une case pleine) ;
-- boutons du jeu (amis, canaux, menu, défilement, voix) retirés ; deux icônes dans une colonne à droite : copier la discussion,
-- revenir en bas. Place et taille : mode édition (« Discussion ») ou réglages.
-- Étape 2 : canaux raccourcis ([G], [Gr], [R], [1. Général] sans la zone), heure « [21:05] » à la couleur du canal, noms en couleur
-- de classe, liens web cliquables (petite fenêtre, l'adresse prête à copier), vieux messages effacés puis revenus
-- au survol. Messages changés seulement par les filtres de messages du jeu ; clic sur un lien : EventRegistry
-- « SetItemRef » (et crochet sur SetItemRef), jamais en remplaçant une fonction du jeu.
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
-- Étape 3 : bulles de discussion au style de nos infobulles (taille du texte, opacité, couleur du canal).
-- Étape 4 : historique gardé par perso, repris en gris sous un trait daté après un /reload ou une reconnexion.
-- Étape 5 : mots surveillés (et ton prénom) : le mot en or, la ligne surlignée d'or, un son au choix.
-- Étape 6 : spam masqué (même joueur, même message dans le délai : pas affiché).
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
local TAB_BAND = 24      -- bande des onglets, au-dessus des messages, sur le même fond
local TOOL_COL = 26      -- colonne des icônes (copier, revenir en bas), à droite des messages (demande du joueur)
local TOOL_SIZE = 18     -- taille des icônes
local EDIT_GAP = 8       -- entre le fond et la saisie
local EDIT_H = 26
local TAB_SIZE = 12      -- taille du texte des onglets (12 : plus grands, demande du joueur)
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

-- Toutes les fenêtres de discussion : les dix du jeu, puis celles ouvertes plus tard (murmures, fenêtres créées par
-- d'autres addons : ChatFrame11 et plus, listées par le jeu dans CHAT_FRAMES).
local function eachChatFrame(fn)
	local seen = {}
	for i = 1, (_G.NUM_CHAT_WINDOWS or 10) do
		local cf = _G["ChatFrame" .. i]
		if cf then
			seen[cf] = true
			fn(cf)
		end
	end
	local list = _G.CHAT_FRAMES
	if type(list) == "table" then
		for _, name in ipairs(list) do
			local cf = type(name) == "string" and _G[name]
			if cf and not seen[cf] and type(cf) == "table" and cf.GetObjectType then
				seen[cf] = true
				fn(cf)
			end
		end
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
	cf:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -TOOL_COL, 0) -- la colonne des icônes à droite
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
-- Fond : un cadre à part, dans la couche la plus basse de l'écran (BACKGROUND) : sous les messages ET sous les
-- onglets (posé sur la fenêtre elle-même, il passait par-dessus le texte des onglets). Il monte sous les onglets
-- (bande à part, un trait fin la sépare des messages). Celui des fenêtres de l'ensemble des onglets est sur notre
-- cadre (toujours montré : il restait sur Général, caché quand on ouvre un autre onglet) ; une fenêtre détachée a
-- le sien.
local function makeBack(parent)
	local box = CreateFrame("Frame", nil, parent)
	box:SetFrameStrata("BACKGROUND")
	box:SetFrameLevel(0)
	box:SetPoint("TOPLEFT", -INSET, INSET + TAB_BAND)
	box:SetPoint("BOTTOMRIGHT", INSET, -INSET)
	box.fill = box:CreateTexture(nil, "BACKGROUND", nil, -8)
	box.fill:SetAllPoints()
	Widgets:Border(box, "line2")
	box.sep = Widgets:Line(box, "line2")
	box.sep:SetPoint("TOPLEFT", 1, -TAB_BAND)
	box.sep:SetPoint("TOPRIGHT", -1, -TAB_BAND)
	return box
end

local dockBack

local function paintBack(box, shown)
	local a = alpha()
	local c = T:Color("bg")
	box.fill:SetColorTexture(c.r, c.g, c.b, a)
	box:SetShown(shown and a > 0)
end

local function paintFrame(cf)
	local f = frames[cf]
	if not f then return end
	-- dans l'ensemble des onglets : le fond commun suffit
	paintBack(f.box, not rawget(cf, "isDocked") and cf ~= _G.ChatFrame1)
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
	if dockBack then paintBack(dockBack, true) end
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
	-- (notre cadre : toute la largeur du fond, colonne des icônes comprise)
	local anchor = (rawget(cf, "isDocked") and holder) or cf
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

-- Vieux messages (étape 2) : effacés au bout du temps réglé ; de retour une seule fois, quand la souris arrive sur la
-- discussion (les faire revenir sans cesse redessinait les lignes : un clic sur un nom n'aboutissait plus).
local function applyFade(cf)
	if cf.SetFading then cf:SetFading(S().fade and true or false) end
	if cf.SetTimeVisible then cf:SetTimeVisible(S().fadeAfter) end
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
		-- onglet assez large pour son texte en majuscules (le jeu le mesure avec son texte à lui)
		local function fit()
			local need = math.ceil(fs:GetStringWidth()) + 24
			if tab:GetWidth() < need then tab:SetWidth(need) end
		end
		local busy = false
		local function toUpper(self, text)
			if busy or not el.on or type(text) ~= "string" or issecret(text) then return end
			local up = T:Upper(text)
			if up ~= text then
				busy = true
				self:SetText(up)
				busy = false
			end
			fit()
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
	f.box = makeBack(cf) -- fond d'une fenêtre détachée (montré seulement quand elle l'est)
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
	applyFade(cf)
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

-- Boutons posés par d'autres addons dans la rangée des onglets (ce ne sont pas des fenêtres de discussion) : décor
-- retiré (leurs petites icônes carrées gardées), texte en petites capitales grises comme nos onglets. Hors combat.
local function isIcon(region)
	local w, h = region:GetSize()
	return w and h and w > 0 and w <= 24 and math.abs(w - h) < 2
end

local function skinForeign(btn)
	if tabs[btn] ~= nil or (btn.IsForbidden and btn:IsForbidden()) then return end
	if not (btn.GetObjectType and btn:GetObjectType() == "Button") then return end
	local name = btn:GetName()
	if name and name:find("Overflow", 1, true) then return end
	local fs = btn.GetFontString and btn:GetFontString()
	if not fs then
		for _, region in ipairs({ btn:GetRegions() }) do
			if region.GetObjectType and region:GetObjectType() == "FontString" then
				fs = region
				break
			end
		end
	end
	if not fs then return end
	tabs[btn] = false
	for _, region in ipairs({ btn:GetRegions() }) do
		if region.GetObjectType and region:GetObjectType() == "Texture" and not isIcon(region) then clear(region) end
	end
	for _, key in ipairs({ "NineSlice", "Border" }) do
		local part = rawget(btn, key)
		if part and part.SetAlpha then part:SetAlpha(0) end
	end
	T:SetFontSize(fs, "label", TAB_SIZE)
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.9)
	local busy = false
	local function paint(self, text)
		if busy or not el.on then return end
		busy = true
		self:SetTextColor(T:RGB("text2"))
		if type(text) == "string" and not issecret(text) then
			local up = T:Upper(text)
			if up ~= text then self:SetText(up) end
		end
		busy = false
	end
	hooksecurefunc(fs, "SetText", paint)
	hooksecurefunc(fs, "SetTextColor", function(self) paint(self) end)
	paint(fs, fs:GetText())
end

local function skinDockButtons()
	if _G.InCombatLockdown() then return end
	local dock = _G.GENERAL_CHAT_DOCK
	local scroll = dock and rawget(dock, "scrollFrame")
	local child = (scroll and rawget(scroll, "child")) or _G.GeneralDockManagerScrollFrameChild
	for _, parent in ipairs({ child, dock }) do
		if parent and parent.GetChildren then
			for _, btn in ipairs({ parent:GetChildren() }) do pcall(skinForeign, btn) end
		end
	end
end

local function skinAll()
	if not el.on then return end
	eachChatFrame(skinFrame)
	skinDockButtons()
	skinCombatBar()
	if not _G.InCombatLockdown() then
		for _, key in ipairs(GAME_BUTTONS) do stash(_G[key]) end
	end
	paintTabs()
	paintAll() -- une fenêtre détachée ou remise avec les autres : son fond suit
end

---------------------------------------------------------------------------
-- Copier la discussion : une fenêtre avec les derniers messages en texte, tout sélectionné
---------------------------------------------------------------------------
local function plain(text)
	text = text:gsub("|T.-|t", "")
	text = text:gsub("|A.-|a", "")
	text = text:gsub("|H.-|h(.-)|h", "%1")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
	text = text:gsub("|r", "")
	return text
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
	local tab = tabOf(cf)
	local fs = tab and tabText(tab)
	local title = fs and fs:GetText()
	Widgets:ShowCopy(L.CH_COPY_TITLE:format(known(title) and title or ""), table.concat(lines, "\n"), true)
end

---------------------------------------------------------------------------
-- Étape 2 : les messages
---------------------------------------------------------------------------
-- Canaux raccourcis : les textes du jeu « [Guilde] %s : » gardent tout, le nom entre crochets devient le court ;
-- rendus tels quels quand le réglage est coupé.
local SHORT = {
	CHAT_GUILD_GET = "CH_C_GUILD", CHAT_OFFICER_GET = "CH_C_OFFICER",
	CHAT_PARTY_GET = "CH_C_PARTY", CHAT_PARTY_LEADER_GET = "CH_C_PARTY", CHAT_PARTY_GUIDE_GET = "CH_C_PARTY",
	CHAT_RAID_GET = "CH_C_RAID", CHAT_RAID_LEADER_GET = "CH_C_RAID", CHAT_RAID_WARNING_GET = "CH_C_WARNING",
	CHAT_INSTANCE_CHAT_GET = "CH_C_INSTANCE", CHAT_INSTANCE_CHAT_LEADER_GET = "CH_C_INSTANCE",
}
local originals = {}

local function applyShortNames()
	for global, key in pairs(SHORT) do
		local current = _G[global]
		if type(current) == "string" and not issecret(current) then
			if originals[global] == nil then originals[global] = current end
			if el.on and S().short then
				_G[global] = (originals[global]:gsub("%[.-%]", "[" .. L[key] .. "]", 1))
			else
				_G[global] = originals[global]
			end
		end
	end
end

-- Heure : « [21:05] » devant chaque message, à la couleur de son canal (demande du joueur : lecture plus facile qu'en
-- gris). Forever relit le réglage du jeu « showTimestamps » à chaque message : le format y est écrit, et rendu
-- quand l'élément est coupé. Le jeu réécrit son format (changement de zone, réglage...) : on repasse derrière lui.
local FORMATS = { hm = "[%H:%M]", hms = "[%H:%M:%S]" }

local function wantedFormat()
	local fmt = FORMATS[S().time]
	return fmt and (fmt .. " ") or nil
end

local function getCVar(name)
	local C = _G.C_CVar
	local ok, v = pcall(C and C.GetCVar or _G.GetCVar, name)
	if ok then return v end
end

local function setTimestampFormat()
	_G.CHAT_TIMESTAMP_FORMAT = wantedFormat()
end

local function applyTimestamps()
	el:SetCVar("showTimestamps", wantedFormat() or "none")
	setTimestampFormat()
	_G.C_Timer.After(0.5, function() if el.on then setTimestampFormat() end end)
end

-- Remet l'heure si le jeu l'a changée (hors combat).
local function checkTimestamps()
	local wanted = wantedFormat()
	if wanted and _G.CHAT_TIMESTAMP_FORMAT ~= wanted then setTimestampFormat() end
	if (wanted or "none") ~= getCVar("showTimestamps") and not _G.InCombatLockdown() then applyTimestamps() end
end

-- Une CVar rendue à sa valeur d'avant HydreUI (réglage coupé).
local function restoreCVar(name)
	local saved = UI.db.cvars[el.key]
	if saved and saved[name] ~= nil then
		if saved[name] ~= false then pcall(_G.C_CVar.SetCVar, name, saved[name]) end
		saved[name] = nil
	end
end

local function applyClassColors()
	if getCVar("chatClassColorOverride") == nil then return end
	if S().classColors then
		el:SetCVar("chatClassColorOverride", "0")
	else
		restoreCVar("chatClassColorOverride")
	end
end

-- Liens web : soulignés en bleu clair ; un clic ouvre une petite fenêtre, l'adresse prête à copier.
local urls, nextUrl = {}, 0
local MAX_URLS = 300

local function keepUrl(url)
	nextUrl = nextUrl % MAX_URLS + 1
	urls[nextUrl] = url
	return "|cff" .. T:Color("q3").hex .. "|Haddon:HydreUI:url:" .. nextUrl .. "|h" .. url .. "|h|r"
end

local PATTERNS = {
	"https?://[%w%-%._~:/%?#%[%]@!%$&'%(%)%*%+,;=%%]+",
	"www%.[%w%-]+%.[%w%-%./%?=&_~#%%]+",
}

local function linkify(msg)
	if msg:find("|Haddon:HydreUI", 1, true) then return msg end
	for _, pattern in ipairs(PATTERNS) do
		if msg:find(pattern) then return (msg:gsub(pattern, keepUrl)) end
	end
	return msg
end

local lastClick = 0
local function onLinkClicked(link)
	if type(link) ~= "string" or issecret(link) then return end
	local index = link:match("^addon:HydreUI:url:(%d+)")
	if not index then return end
	local now = _G.GetTime()
	if now - lastClick < 0.2 then return end -- crochet et évènement pour le même clic
	lastClick = now
	local url = urls[tonumber(index)]
	if url then Widgets:ShowCopy(L.CH_LINK_TITLE, url, false) end
end

-- Mots surveillés (étape 5) : le mot en or ; la ligne marquée (couleur vide, invisible) pour son surlignage ;
-- un son, au plus toutes les 3 s (le filtre passe une fois par fenêtre). Tes propres messages : jamais.
local CL = UI.ChatLogic
local MARK = "|cfff3d98a|r"
local SOUNDS = { bell = { "READY_CHECK", 8960 }, alert = { "RAID_WARNING", 8959 }, ping = { "MAP_PING", 3175 } }
local lastSound = 0
local watchCache, watchKey

local function playWatch(force)
	local snd = SOUNDS[S().watchSound]
	if not snd then return end
	local now = _G.GetTime()
	if not force and now - lastSound < 3 then return end
	lastSound = now
	local kit = _G.SOUNDKIT
	pcall(_G.PlaySound, (kit and kit[snd[1]]) or snd[2], "Master")
end

local function watchWords()
	local raw = S().watchName and _G.UnitName("player") or nil
	local name = (known(raw) and type(raw) == "string") and raw or nil
	local key = (S().watchWords or "") .. "\1" .. (name or "")
	if key ~= watchKey then
		watchKey = key
		watchCache = CL.Words(S().watchWords)
		if type(name) == "string" and name ~= "" then watchCache[#watchCache + 1] = name:lower() end
	end
	return watchCache
end

local function isMe(author)
	if not (known(author) and type(author) == "string") then return false end
	local short = author:match("^(.-)%-[^%-]*$") or author
	local full = _G.GetUnitName("player", true)
	local first = _G.UnitName("player")
	return (known(full) and (author == full or short == full)) or (known(first) and (author == first or short == first))
end

local function watch(event, msg, author)
	if type(msg) ~= "string" or type(event) ~= "string" or event:find("_INFORM$") or isMe(author) then return msg end
	local words = watchWords()
	if #words == 0 then return msg end
	local new = CL.Highlight(msg, words, T:Color("gold").hex)
	if not new then return msg end
	playWatch()
	return MARK .. new
end

-- Spam masqué (étape 6) : même joueur, même message dans le délai » pas affiché du tout ; canaux publics
-- (Général, Commerce...) seulement, ou aussi dire, crier, groupe, guilde... Tes messages et tes murmures : jamais.
local spamState = {}
local function isSpam(event, msg, author, lineID)
	if not S().spam or type(event) ~= "string" or event:find("_INFORM$") or event:find("WHISPER") then return false end
	if S().spamPublic and event ~= "CHAT_MSG_CHANNEL" then return false end
	if not (known(msg) and known(author)) or isMe(author) then return false end
	if not known(lineID) then lineID = nil end
	return CL.IsSpam(spamState, CL.SpamKey(author, msg), lineID, _G.GetTime(), S().spamWindow or 60)
end

-- Filtres de messages (fonction du jeu prévue pour) : spam masqué ; liens web ; mots surveillés ; canaux sans
-- leur zone (« 1. Général - Forêt d'Elwynn » » « 1. Général »). Messages secrets : passés tels quels.
local function messageFilter(_, event, msg, author, ...)
	if not (el.on and known(msg) and type(msg) == "string") then return false end
	if isSpam(event, msg, author, (select(9, ...))) then return true end
	local new = S().links and linkify(msg) or msg
	new = watch(event, new, author)
	if new == msg then return false end
	return false, new, author, ...
end

local function channelFilter(_, event, msg, author, language, channel, ...)
	if not el.on then return false end
	if isSpam(event, msg, author, (select(7, ...))) then return true end
	local changed = false
	if known(msg) and type(msg) == "string" then
		local new = S().links and linkify(msg) or msg
		new = watch(event, new, author)
		if new ~= msg then msg, changed = new, true end
	end
	if S().short and known(channel) and type(channel) == "string" then
		-- le jeu veut la forme « numéro. nom » (il la découpe) : seule la zone est retirée ; communautés intouchées
		local number, base = channel:match("^(%d+)%. (.-) %- ")
		if number and base ~= "" and not channel:find("Community:", 1, true) then
			channel, changed = number .. ". " .. base, true
		end
	end
	if not changed then return false end
	return false, msg, author, language, channel, ...
end

-- Surlignage des lignes marquées : fond or léger et liseré or à gauche, posés derrière les lignes que le jeu
-- affiche (visibleLines) ; suit leur effacement. Sans ces lignes (autre version du jeu) : le mot en or seulement.
local marks = {}  -- fenêtre » { frame, pool }
local function markLines(cf)
	local m = marks[cf]
	if not m then
		local f = CreateFrame("Frame", nil, cf)
		f:SetAllPoints()
		f:SetFrameLevel(cf:GetFrameLevel())
		m = { frame = f, pool = {} }
		marks[cf] = m
	end
	local used = 0
	local lines = rawget(cf, "visibleLines")
	if type(lines) == "table" then
		for _, fs in ipairs(lines) do
			local info = type(fs) == "table" and rawget(fs, "messageInfo")
			local text = type(info) == "table" and info.message
			if fs.IsShown and fs:IsShown() and type(text) == "string" and not issecret(text)
				and text:find(MARK, 1, true) then
				used = used + 1
				local hl = m.pool[used]
				if not hl then
					hl = { bg = m.frame:CreateTexture(nil, "BACKGROUND"), bar = m.frame:CreateTexture(nil, "BORDER") }
					local g = T:Color("gold")
					hl.bg:SetColorTexture(g.r, g.g, g.b, 0.12)
					hl.bar:SetColorTexture(g.r, g.g, g.b, 1)
					hl.bar:SetWidth(2)
					m.pool[used] = hl
				end
				hl.bg:ClearAllPoints()
				hl.bg:SetPoint("TOPLEFT", fs, "TOPLEFT", -3, 1)
				hl.bg:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 2, -1)
				hl.bar:ClearAllPoints()
				hl.bar:SetPoint("TOPLEFT", hl.bg, "TOPLEFT")
				hl.bar:SetPoint("BOTTOMLEFT", hl.bg, "BOTTOMLEFT")
				local a = fs:GetAlpha()
				if issecret(a) then a = 1 end
				hl.bg:SetAlpha(a)
				hl.bar:SetAlpha(a)
				hl.bg:Show()
				hl.bar:Show()
			end
		end
	end
	for n = used + 1, #m.pool do
		m.pool[n].bg:Hide()
		m.pool[n].bar:Hide()
	end
end

local function markAll()
	if not el.on then return end
	for cf in pairs(frames) do
		if cf:IsVisible() or marks[cf] then pcall(markLines, cf) end
	end
end

local LINK_EVENTS = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
	"CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
	"CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
	"CHAT_MSG_RAID_WARNING", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" }

local function addFilters()
	local add = _G.ChatFrame_AddMessageEventFilter
		or (_G.ChatFrameUtil and _G.ChatFrameUtil.AddMessageEventFilter)
	if type(add) ~= "function" then return end
	for _, event in ipairs(LINK_EVENTS) do add(event, messageFilter) end
	add("CHAT_MSG_CHANNEL", channelFilter)
end

local function hookLinks()
	if _G.EventRegistry and _G.EventRegistry.RegisterCallback then
		_G.EventRegistry:RegisterCallback("SetItemRef", function(_, link) onLinkClicked(link) end, el)
	end
	if type(_G.SetItemRef) == "function" then
		hooksecurefunc("SetItemRef", function(link) onLinkClicked(link) end)
	end
end

-- Vieux messages revenus au survol (effacement : applyFade, plus haut).
local wasOver = false
local function onHoverTick()
	if not (holder and el.on) then return end
	local over = holder:IsMouseOver(34, 0, 0, 0) -- la fenêtre et la bande des onglets au-dessus
	local entering = over and not wasOver
	wasOver = over
	if entering and S().fade then
		eachChatFrame(function(cf)
			if cf:IsVisible() and cf.ResetAllFadeTimes then cf:ResetAllFadeTimes() end
		end)
	end
end

local function applyMessages()
	applyShortNames()
	applyTimestamps()
	applyClassColors()
	for cf in pairs(frames) do applyFade(cf) end
end


---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------
local function toolButton(texture, title, text, onClick)
	local b = Widgets:IconButton(tools, texture, TOOL_SIZE, "accent")
	b:SetColor("accent", "white")
	b:SetScript("OnClick", onClick)
	Widgets:SetTooltip(b, title, text)
	return b
end

---------------------------------------------------------------------------
-- Bulles de discussion (étape 3, docs/maquette-ui-discussion-suite.png) : les bulles du jeu au style de nos
-- infobulles (fond sombre, liseré gris fin, angles nets, pointe au même style). Le jeu ne prévient pas quand une
-- bulle apparaît : on les regarde juste après chaque message qui peut en faire une. En donjon et en raid, le jeu
-- les verrouille (cadres interdits) : elles restent les siennes. Idée reprise de CœurUI (module Bulles).
---------------------------------------------------------------------------
local BUBBLE_EVENTS = { "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL",
	"CHAT_MSG_MONSTER_PARTY", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER" }
local BUBBLE_INSET = 4
local skinned = setmetatable({}, { __mode = "k" }) -- bulle du jeu » notre dessin -- le cadre du jeu laisse beaucoup de marge au-dessus et en dessous du texte

local function bubbleText(frame)
	local s = rawget(frame, "String")
	if s then return s end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:GetObjectType() == "FontString" then return region end
	end
end

-- Une fois par bulle (le jeu les réutilise) : son dessin rendu invisible (sauf le texte), le nôtre dessous.
local function skinBubble(frame)
	if skinned[frame] then return end
	local b = { game = {}, ours = {} }
	for _, region in ipairs({ frame:GetRegions() }) do
		if region:GetObjectType() == "Texture" then b.game[#b.game + 1] = region end
	end
	for _, child in ipairs({ frame:GetChildren() }) do b.game[#b.game + 1] = child end
	b.fill = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	b.fill:SetPoint("TOPLEFT", 0, -BUBBLE_INSET)
	b.fill:SetPoint("BOTTOMRIGHT", 0, BUBBLE_INSET)
	b.edges = {}
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local t = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
		if side == "TOP" or side == "BOTTOM" then
			t:SetHeight(1)
			t:SetPoint(side .. "LEFT", b.fill, side .. "LEFT")
			t:SetPoint(side .. "RIGHT", b.fill, side .. "RIGHT")
		else
			t:SetWidth(1)
			t:SetPoint("TOP" .. side, b.fill, "TOP" .. side)
			t:SetPoint("BOTTOM" .. side, b.fill, "BOTTOM" .. side)
		end
		t:SetColorTexture(T:RGB("label"))
		b.edges[#b.edges + 1] = t
	end
	-- pointe : liseré en V, puis le fond par-dessus, un point plus haut (il coupe le liseré du bas à cet endroit)
	b.tailEdge = frame:CreateTexture(nil, "BACKGROUND", nil, -5)
	b.tailEdge:SetTexture(T.tex.tailEdge)
	b.tailEdge:SetSize(18, 18)
	b.tailEdge:SetPoint("TOP", b.fill, "BOTTOM", 0, 1)
	b.tailEdge:SetVertexColor(T:RGB("label"))
	b.tail = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
	b.tail:SetTexture(T.tex.tail)
	b.tail:SetSize(16, 16)
	b.tail:SetPoint("TOP", b.fill, "BOTTOM", 0, 1)
	b.ours = { b.fill, b.tailEdge, b.tail }
	for _, t in ipairs(b.edges) do b.ours[#b.ours + 1] = t end
	skinned[frame] = b
end

-- À chaque passage : le jeu remet sa police (et sa couleur) à chaque message.
-- Réglage coupé : le dessin du jeu revient (police du jeu au message suivant).
local function applyBubble(frame)
	local b, s = skinned[frame], S()
	for _, r in ipairs(b.game) do r:SetAlpha(s.bubbles and 0 or 1) end
	for _, r in ipairs(b.ours) do r:SetShown(s.bubbles) end
	if not s.bubbles then return end
	local c = T:Color("bg")
	local a = (s.bubbleAlpha or 90) / 100
	b.fill:SetColorTexture(c.r, c.g, c.b, a)
	b.tail:SetVertexColor(c.r, c.g, c.b, a)
	local text = bubbleText(frame)
	if text then
		T:SetFontSize(text, "text", s.bubbleSize)
		if not s.bubbleColors then text:SetTextColor(T:RGB("text")) end
	end
end

local function scanBubbles()
	local CB = _G.C_ChatBubbles
	if not (el.on and CB and CB.GetAllChatBubbles) then return end
	local ok, list = pcall(CB.GetAllChatBubbles, false)
	if not ok or type(list) ~= "table" then return end
	for _, bubble in pairs(list) do
		if not bubble:IsForbidden() then
			local frame = bubble:GetChildren()
			if frame and not frame:IsForbidden() and (S().bubbles or skinned[frame]) then
				skinBubble(frame)
				applyBubble(frame)
			end
		end
	end
end

-- Une bulle apparaît l'image suivant son message ; un deuxième regard un peu plus tard pour les lentes.
local function onBubbleMessage()
	_G.C_Timer.After(0, function() pcall(scanBubbles) end)
	_G.C_Timer.After(0.2, function() pcall(scanBubbles) end)
end

---------------------------------------------------------------------------
-- Historique gardé (étape 4) : chaque ligne des fenêtres de discussion (1 à 10, sauf le journal de combat) notée
-- par perso, reprise en gris au-dessus des nouvelles après un /reload ou une reconnexion, sous un trait daté
-- (BackFillMessage : en haut, sans toucher à l'ordre des nouvelles). Texte secret : jamais noté.
---------------------------------------------------------------------------
local histOld = {}       -- n° de fenêtre » lignes d'avant ce chargement (reprises une fois)
local histHooked = {}
local restored = false
local WHISPER_TYPES = { "WHISPER", "WHISPER_INFORM", "BN_WHISPER", "BN_WHISPER_INFORM" }

local function charKey()
	local ok, name = pcall(_G.GetUnitName, "player", true)
	if not ok or type(name) ~= "string" or issecret(name) or name == "" then return nil end
	return name
end

-- Historique de ce perso (nil : nom pas encore connu)
local function histStore()
	local key = charKey()
	if not key then return nil end
	UI.db.chatHistory = UI.db.chatHistory or {}
	local all = UI.db.chatHistory
	all[key] = all[key] or { frames = {} }
	return all[key]
end

local function isWhisper(id, r, g, b)
	local infos = _G.ChatTypeInfo
	if type(infos) ~= "table" then return false end
	for _, kind in ipairs(WHISPER_TYPES) do
		local info = infos[kind]
		if info then
			if known(id) and id == info.id then return true end
			if known(r) and known(g) and known(b) and type(r) == "number" and info.r
				and math.abs(r - info.r) < 0.01 and math.abs(g - info.g) < 0.01 and math.abs(b - info.b) < 0.01 then
				return true
			end
		end
	end
	return false
end

local function histFrames(fn)
	for i = 1, _G.NUM_CHAT_WINDOWS or 10 do
		local cf = _G["ChatFrame" .. i]
		if cf and cf ~= _G.COMBATLOG and cf.AddMessage then fn(i, cf) end
	end
end

local function record(i, text, r, g, b, id)
	if not (el.on and S().history) or type(text) ~= "string" or issecret(text) or text == "" then return end
	local store = histStore()
	if not store then return end
	store.frames[i] = store.frames[i] or {}
	local w = isWhisper(id, r, g, b)
	if w and not S().historyWhispers then return end
	CL.Push(store.frames[i], { t = text, w = w or nil }, S().historyMax or 200)
end

-- Au chargement : les lignes d'avant mises de côté, la nouvelle liste repart vide (remplie au fil des messages)
local histHook
local function histPrepare()
	local store = histStore()
	if not (store and S().history) then return end
	for i, buf in pairs(store.frames) do histOld[i] = buf end
	store.frames = {}
	histHook()
end

-- Chaque ligne ajoutée par le jeu notée au passage (crochet, jamais de remplacement)
histHook = function()
	histFrames(function(i, cf)
		if histHooked[cf] then return end
		histHooked[cf] = true
		hooksecurefunc(cf, "AddMessage", function(_, text, r, g, b, id) record(i, text, r, g, b, id) end)
	end)
end

-- Une fois, quand le jeu dit si c'est un /reload : lignes d'avant en gris, trait daté, puis les nouvelles
local function histRestore(reload)
	if restored then return end
	restored = true
	local store = histStore()
	if not (store and S().history) then return end
	local label = CL.Label(store.saved, _G.time(), reload)
	local gr, gg, gb = T:RGB("text3")
	local lr, lg, lb = T:RGB("label")
	histFrames(function(i, cf)
		local old = histOld[i]
		if not old or #old == 0 then return end
		local lines = CL.ToRestore(old, S().historyWhispers)
		if #lines > 0 then
			local fill = cf.BackFillMessage and function(...) cf:BackFillMessage(...) end
			if fill then
				fill("—— " .. label .. " ——", lr, lg, lb)
				for n = #lines, 1, -1 do
					local e = lines[n]
					if e.sep then fill("—— " .. e.sep .. " ——", lr, lg, lb) else fill(CL.Plain(e.t), gr, gg, gb) end
				end
			end
		end
		store.frames[i] = CL.Merge(lines, label, store.frames[i], S().historyMax or 200)
	end)
	histOld = {}
end

local function histSaveTime()
	local store = histStore()
	if store then store.saved = _G.time() end
end

local function histApply()
	local max = S().historyMax or 200
	if not S().history then
		local key = charKey()
		if key and UI.db.chatHistory then UI.db.chatHistory[key] = nil end
		return
	end
	if built then histHook() end -- rallumé en cours de jeu : noté dès maintenant
	local store = histStore()
	if store then
		for _, buf in pairs(store.frames) do CL.Trim(buf, max) end
	end
end

local function build()
	if built or not _G.ChatFrame1 then return end
	built = true
	holder = CreateFrame("Frame", "HydreUIChat", UIParent)
	holder:SetSize(S().width, S().height)
	dockBack = makeBack(holder) -- fond commun des fenêtres de l'ensemble des onglets
	-- icônes : copier, revenir en bas
	tools = CreateFrame("Frame", nil, holder)
	-- colonne à droite des messages, en bas : copier, puis revenir en bas tout en bas
	tools:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 2, 0)
	tools:SetPoint("BOTTOMLEFT", holder, "BOTTOMRIGHT", -TOOL_COL + 2, 0)
	tools:SetFrameStrata("MEDIUM")
	local bottom = toolButton(T.tex.bottom, L.CH_BOTTOM, nil, function()
		local cf = selectedFrame()
		if cf and cf.ScrollToBottom then cf:ScrollToBottom() end
	end)
	bottom:SetPoint("BOTTOM")
	local copy = toolButton(T.tex.copy, L.CH_COPY, L.CH_COPY_DESC, copyChat)
	copy:SetPoint("BOTTOM", bottom, "TOP", 0, 0)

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
	-- fenêtre de murmures ou d'un addon ouverte : habillée tout de suite
	if type(_G.FCF_OpenTemporaryWindow) == "function" then
		hooksecurefunc("FCF_OpenTemporaryWindow", function() if el.on then skinAll() end end)
	end
	if type(_G.FCF_SetChatWindowFontSize) == "function" then
		hooksecurefunc("FCF_SetChatWindowFontSize", function()
			if el.on then for cf in pairs(frames) do applyFont(cf) end end
		end)
	end
	addFilters()
	hookLinks()
	histPrepare()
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
local COL_W, COL_GAP, ROW_H, GAP_ROWS, SLIDER_W = 350, 40, 44, 22, 120

-- Case de saisie des mots surveillés : enregistrés à Entrée ou en quittant la case
local function wordsBox(parent)
	local eb = CreateFrame("EditBox", nil, parent)
	eb:SetAutoFocus(false)
	eb:SetSize(200, 24)
	eb:SetTextInsets(8, 8, 0, 0)
	eb:SetMaxLetters(200)
	T:SetFontSize(eb, "text", 11)
	eb:SetTextColor(T:RGB("text"))
	local bg = eb:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(eb, "line2")
	local function save(self)
		S().watchWords = self:GetText()
	end
	eb:SetScript("OnEnterPressed", function(self) save(self) self:ClearFocus() end)
	eb:SetScript("OnEscapePressed", function(self)
		self:SetText(S().watchWords or "")
		self:ClearFocus()
	end)
	eb:SetScript("OnEditFocusLost", save)
	eb:SetScript("OnEditFocusGained", function(self) self:SetBorderColor("accent") end)
	eb:HookScript("OnEditFocusLost", function(self) self:SetBorderColor("line2") end)
	return eb
end

-- Trois sous-rubriques (la page entière dépassait de la fenêtre) : Fenêtre, Messages, Mots surveillés ; chacune
-- en deux colonnes.
local function newPage(frame)
	local p = { c = {} }
	local c = p.c
	p.rows = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
	local right = CreateFrame("Frame", nil, frame)
	right:SetPoint("TOPLEFT", frame, "TOPLEFT", COL_W + COL_GAP, 0)
	right:SetSize(COL_W, 10)
	p.rows2 = Widgets:Rows(right, COL_W, ROW_H, GAP_ROWS)
	function p.switch(key, after)
		c[key] = Widgets:Switch(frame, function(value)
			S()[key] = value
			if built then after() end
		end)
		return c[key]
	end
	function p.slider(key, min, max, step, fmt, after)
		c[key] = Widgets:Slider(frame, { min = min, max = max, step = step, width = SLIDER_W, value = S()[key],
			format = fmt, onChange = function(v)
				S()[key] = v
				if built then after() end
			end })
		return c[key]
	end
	frame.controls = c
	return p
end

local function percent(v) return ("%d %%"):format(v) end

local function windowPage(frame)
	local p = newPage(frame)
	local rows, rows2, c, switch, slider = p.rows, p.rows2, p.c, p.switch, p.slider
	rows:Section(L.CH_SEC_WINDOW)
	rows:Row(L.CH_ALPHA, nil, slider("alpha", 0, 100, 5, percent, paintAll))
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
	rows2:Section(L.CH_SEC_BUBBLES)
	rows2:Row(L.CH_BUBBLES, L.CH_BUBBLES_DESC, switch("bubbles", function() pcall(scanBubbles) end))
	rows2:Row(L.CH_BUBBLE_SIZE, nil, slider("bubbleSize", 8, 20, 1, nil, function() pcall(scanBubbles) end))
	rows2:Row(L.CH_BUBBLE_ALPHA, nil, slider("bubbleAlpha", 30, 100, 5, percent, function() pcall(scanBubbles) end))
	rows2:Row(L.CH_BUBBLE_COLORS, L.CH_BUBBLE_COLORS_DESC, switch("bubbleColors", function() pcall(scanBubbles) end))
end

local function messagesPage(frame)
	local p = newPage(frame)
	local rows, rows2, c, switch, slider = p.rows, p.rows2, p.c, p.switch, p.slider
	rows:Section(L.CH_SEC_MESSAGES)
	rows:Row(L.CH_SHORT, L.CH_SHORT_DESC, switch("short", applyShortNames))
	c.time = Widgets:Choice(frame, { { "none", L.CH_TIME_NONE }, { "hm", "[21:05]" }, { "hms", "[21:05:30]" } },
		function(value)
			S().time = value
			if built then applyTimestamps() end
		end)
	rows:Row(L.CH_TIME, nil, c.time)
	rows:Row(L.CH_CLASS, nil, switch("classColors", applyClassColors))
	rows:Row(L.CH_LINKS, L.CH_LINKS_DESC, switch("links", function() end))
	rows:Row(L.CH_FADE, L.CH_FADE_DESC, switch("fade", function() for cf in pairs(frames) do applyFade(cf) end end))
	rows:Row(L.CH_FADE_AFTER, nil, slider("fadeAfter", 10, 600, 10, function(v) return ("%d s"):format(v) end,
		function() for cf in pairs(frames) do applyFade(cf) end end))
	rows2:Section(L.CH_SEC_HISTORY)
	rows2:Row(L.CH_HISTORY, L.CH_HISTORY_DESC, switch("history", histApply))
	rows2:Row(L.CH_HISTORY_MAX, L.CH_HISTORY_MAX_DESC, slider("historyMax", 50, 500, 50, nil, histApply))
	rows2:Row(L.CH_HISTORY_WHISPERS, nil, switch("historyWhispers", histApply))
end

local function watchPage(frame)
	local p = newPage(frame)
	local rows, c, switch = p.rows, p.c, p.switch
	rows:Section(L.CH_SEC_WATCH)
	c.watchWords = wordsBox(frame)
	rows:Row(L.CH_WATCH_WORDS, L.CH_WATCH_WORDS_DESC, c.watchWords)
	rows:Row(L.CH_WATCH_NAME, L.CH_WATCH_NAME_DESC, switch("watchName", function() end))
	c.watchSound = Widgets:Dropdown(frame, 150, { { "none", L.CH_SOUND_NONE }, { "bell", L.CH_SOUND_BELL },
		{ "alert", L.CH_SOUND_ALERT }, { "ping", L.CH_SOUND_PING } }, function(v)
		S().watchSound = v
		playWatch(true) -- on l'entend en le choisissant
	end)
	rows:Row(L.CH_WATCH_SOUND, nil, c.watchSound)
	local rows2, slider = p.rows2, p.slider
	rows2:Section(L.CH_SEC_SPAM)
	rows2:Row(L.CH_SPAM, L.CH_SPAM_DESC, switch("spam", function() end))
	rows2:Row(L.CH_SPAM_WINDOW, nil, slider("spamWindow", 10, 300, 10, function(v) return ("%d s"):format(v) end,
		function() end))
	rows2:Row(L.CH_SPAM_PUBLIC, L.CH_SPAM_PUBLIC_DESC, switch("spamPublic", function() end))
end

-- Remet chaque réglage de la sous-rubrique ouverte à sa valeur
local SLIDERS = { "alpha", "fontSize", "width", "height", "bubbleSize", "bubbleAlpha", "fadeAfter", "historyMax", "spamWindow" }
local SWITCHES = { "dot", "short", "classColors", "links", "fade", "bubbles", "bubbleColors", "history",
	"historyWhispers", "watchName", "spam", "spamPublic" }
local function showPage(frame)
	local c = frame.controls
	for _, key in ipairs(SLIDERS) do
		if c[key] then c[key]:SetValue(S()[key]) end
	end
	for _, key in ipairs(SWITCHES) do
		if c[key] then c[key]:SetChecked(S()[key] and true or false) end
	end
	if c.time then c.time:SetValue(S().time) end
	if c.watchWords then c.watchWords:SetText(S().watchWords or "") end
	if c.watchSound then c.watchSound:SetValue(S().watchSound) end
end

local PAGES = {
	{ key = "window", label = L.CH_SUB_WINDOW, desc = L.CH_SUB_WINDOW_DESC, build = windowPage, onShow = showPage },
	{ key = "messages", label = L.CH_SUB_MESSAGES, desc = L.CH_SUB_MESSAGES_DESC, build = messagesPage,
		onShow = showPage },
	{ key = "watch", label = L.CH_SUB_WATCH, desc = L.CH_SUB_WATCH_DESC, build = watchPage, onShow = showPage },
}

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
local ticker, hoverTicker, markTicker

el = UI.Elements:Register({
	key = "discussion",
	name = L.CH_NAME,
	desc = L.CH_DESC,
	order = 45,
	default = false,
	reload = true, -- la discussion du jeu ne revient telle quelle qu'après un /reload
	settings = { alpha = 75, fontSize = 13, width = 430, height = 190, dot = true,
		short = true, time = "hm", classColors = true, links = true, fade = true, fadeAfter = 120,
		bubbles = true, bubbleSize = 14, bubbleAlpha = 90, bubbleColors = true,
		history = true, historyMax = 200, historyWhispers = true,
		watchWords = "", watchName = true, watchSound = "bell", spam = true, spamWindow = 60, spamPublic = true },
		-- et pos = { point, x, y, relPoint }
	pages = PAGES,
	Enable = function()
		build()
		skinAll()
		-- fenêtres ouvertes plus tard (onglet de murmures, fenêtre détachée) : habillées au passage
		for _, event in ipairs({ "UPDATE_CHAT_WINDOWS", "UPDATE_FLOATING_CHAT_WINDOWS" }) do
			pcall(UI.On, UI, event, el, skinAll)
		end
		UI:On("PLAYER_REGEN_ENABLED", el, skinAll)
		applyMessages()
		for _, event in ipairs(BUBBLE_EVENTS) do pcall(UI.On, UI, event, el, onBubbleMessage) end
		-- le jeu réécrit le format de l'heure (changement de zone, réglage) : on repasse derrière lui
		UI:On("CVAR_UPDATE", el, function()
			_G.C_Timer.After(0, function() if el.on then setTimestampFormat() end end)
		end)
		UI:On("PLAYER_ENTERING_WORLD", el, function(_, isReload)
			_G.C_Timer.After(1, function() if el.on then checkTimestamps() end end)
			if not restored then histRestore(isReload and true or false) end
		end)
		UI:On("PLAYER_LOGOUT", el, histSaveTime) -- heure du trait daté (rien d'autre n'est lu à la déconnexion)
		if not ticker then
			ticker = _G.C_Timer.NewTicker(2, function()
				skinAll()
				if el.on then checkTimestamps() end
			end)
		end
		if not hoverTicker then hoverTicker = _G.C_Timer.NewTicker(0.2, onHoverTick) end
		if not markTicker then markTicker = _G.C_Timer.NewTicker(0.05, markAll) end
		registerEdit()
	end,
	Disable = function()
		UI:OffAll(el)
		if ticker then ticker:Cancel() end
		if hoverTicker then hoverTicker:Cancel() end
		if markTicker then markTicker:Cancel() end
		ticker, hoverTicker, markTicker = nil, nil, nil
		-- noms des canaux du jeu rendus ; ses réglages (heure, couleurs de classe) : rendus par le noyau
		for global, text in pairs(originals) do _G[global] = text end
		if UI.Edit then UI.Edit:Unregister("chat.window") end
	end,
})
