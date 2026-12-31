-- HydreUI · Carte du monde (docs/maquette-ui-carte.png, A, validée le 13/12/2026). La carte du jeu (WorldMapFrame,
-- addon Blizzard_WorldMap chargé à la demande) habillée : son cadre, son titre et sa barre de navigation rendus
-- invisibles (jamais modifiés autrement), un fond sombre à liseré fin, un en-tête (nom de la zone en petites capitales,
-- chemin cliquable vers les cartes parentes), ses boutons fermer / agrandir à nos icônes, une ligne en bas avec tes
-- coordonnées et celles de la souris. La carte, ses repères, ses quêtes et le clic droit restent ceux du jeu.
-- Réglages : taille (en fenêtre), coordonnées, plus transparente quand tu bouges. Couper : /reload.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local WM = UI.WorldMapLogic

local CreateFrame = _G.CreateFrame
local hooksecurefunc = _G.hooksecurefunc

local el
local function S() return el:Settings() end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local r = { pcall(fn, ...) }
	if r[1] then return unpack(r, 2) end
end

local issecret = _G.issecretvalue or function() return false end
local function plain(v)
	if v == nil or issecret(v) then return nil end
	return v
end

local FOOT, PAD, CRUMBS = 30, 14, 6

local map -- WorldMapFrame, une fois chargée
local skinned = false
local deco, top, title, footer, you, youV, mouse, mouseV, levels
local crumbs = {}
local lastMap
local skinQuestLog -- plus bas
local alpha = 1

local function maximized()
	return map and type(map.IsMaximized) == "function" and call(map.IsMaximized, map) and true or false
end

---------------------------------------------------------------------------
-- Ce qu'on rend invisible : textures et textes du cadre du jeu (jamais cachés ni retirés)
---------------------------------------------------------------------------
local hidden = {}

local function hide(r)
	if not r or hidden[r] or (r.IsForbidden and r:IsForbidden()) then return end
	hidden[r] = true
	r:SetAlpha(0)
	hooksecurefunc(r, "SetAlpha", function(self, a) if a ~= 0 then self:SetAlpha(0) end end)
end

-- Toutes les textures et tous les textes d'un cadre (pas ses enfants), sauf `keep`
local function hideRegions(f, keep)
	if not f or (f.IsForbidden and f:IsForbidden()) then return end
	-- une simple texture (InsetBorderTop...) : elle-même
	if type(f.GetRegions) ~= "function" then
		if type(f.SetAlpha) == "function" then hide(f) end
		return
	end
	for _, r in ipairs({ f:GetRegions() }) do
		if r ~= keep and r.GetObjectType and (r:GetObjectType() == "Texture" or r:GetObjectType() == "FontString") then
			hide(r)
		end
	end
end

local function noMouse(f, depth)
	if depth > 6 or not f or (f.IsForbidden and f:IsForbidden()) then return end
	if f.EnableMouse then pcall(f.EnableMouse, f, false) end
	if type(f.GetChildren) ~= "function" then return end
	for _, child in ipairs({ f:GetChildren() }) do noMouse(child, depth + 1) end
end

-- Bouton du jeu : ses images invisibles, notre icône (ou dessin) par-dessus, turquoise et blanche au survol
local function reskinButton(b, draw)
	if not b or (b.IsForbidden and b:IsForbidden()) then return end
	hideRegions(b)
	for _, g in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
		local t = type(b[g]) == "function" and b[g](b)
		if t then hide(t) end
	end
	local holder = CreateFrame("Frame", nil, b)
	holder:SetAllPoints()
	holder:SetFrameLevel(b:GetFrameLevel() + 2)
	local parts = draw(holder)
	local function paint(color)
		local r, g, bl = T:RGB(color)
		for _, p in ipairs(parts) do p:SetVertexColor(r, g, bl) end
	end
	paint("accent")
	b:HookScript("OnEnter", function() paint("white") end)
	b:HookScript("OnLeave", function() paint("accent") end)
end

local function drawIcon(tex, size)
	return function(h)
		local t = h:CreateTexture(nil, "OVERLAY")
		t:SetTexture(tex)
		t:SetSize(size, size)
		t:SetPoint("CENTER")
		return { t }
	end
end

-- Agrandir : un carré au trait fin
local function drawSquare(h)
	local out = {}
	local box = CreateFrame("Frame", nil, h)
	box:SetSize(10, 10)
	box:SetPoint("CENTER")
	for _, p in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
		{ "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
		local t = box:CreateTexture(nil, "OVERLAY")
		t:SetTexture(T.tex.plain)
		t:SetPoint(p[1], box, p[1])
		t:SetPoint(p[2], box, p[2])
		if p[3] then t:SetHeight(1) else t:SetWidth(1) end
		out[#out + 1] = t
	end
	return out
end

---------------------------------------------------------------------------
-- En-tête : nom de la zone, chemin vers les cartes parentes
---------------------------------------------------------------------------
local function mapInfo(id) return plain(call(_G.C_Map and _G.C_Map.GetMapInfo, id)) end

local function refreshHeader()
	local nav = map.navBar or map.NavBar
	if nav then noMouse(nav, 0) end
	local id = plain(call(map.GetMapID, map))
	lastMap = id
	local info = id and mapInfo(id)
	title:SetText(T:SmallCaps(info and info.name or ""))
	local chain = WM.Chain(mapInfo, id)
	local prev
	for i = 1, CRUMBS do
		local c = crumbs[i]
		local step = chain[i]
		if step then
			c.id = step.id
			c.text:SetText((i > 1 and "›  " or "") .. step.name)
			c:SetWidth(c.text:GetStringWidth() + 10)
			c:ClearAllPoints()
			if prev then c:SetPoint("LEFT", prev, "RIGHT", 0, 0) else c:SetPoint("LEFT", title, "RIGHT", 24, 0) end
			c:Show()
			prev = c
		else
			c:Hide()
		end
	end
	-- niveaux de la zone (Forever rend souvent 0 : rien d'écrit)
	local lo, hi = call(_G.C_Map and _G.C_Map.GetMapLevels, id)
	lo, hi = plain(lo), plain(hi)
	if type(lo) == "number" and type(hi) == "number" and lo > 0 and hi > 0 then
		levels:SetText(L.WM_LEVELS:format(lo, hi))
	else
		levels:SetText("")
	end
end

---------------------------------------------------------------------------
-- Coordonnées, transparence en mouvement (une fois par image tant que la carte est ouverte)
---------------------------------------------------------------------------
local tick = 0

local function playerCoords()
	local id = lastMap
	local pos = id and call(_G.C_Map and _G.C_Map.GetPlayerMapPosition, id, "player")
	local getXY = type(pos) == "table" and pos.GetXY
	if type(getXY) ~= "function" then return nil end
	local x, y = call(getXY, pos)
	return WM.Coords(plain(x), plain(y))
end

local function mouseCoords()
	local sc = map.ScrollContainer
	if not sc or not sc:IsMouseOver() or type(sc.GetNormalizedCursorPosition) ~= "function" then return nil end
	local x, y = call(sc.GetNormalizedCursorPosition, sc)
	return WM.Coords(plain(x), plain(y))
end

local function onUpdate(_, dt)
	-- transparence : en mouvement et souris hors de la carte
	local target = 1
	if S().fade and not map:IsMouseOver() and call(_G.IsPlayerMoving) then target = S().fadeAlpha / 100 end
	if alpha ~= target or map:GetAlpha() ~= alpha then
		alpha = WM.Step(alpha, target, dt, 3)
		map:SetAlpha(alpha)
	end
	tick = tick + dt
	if tick < 0.1 then return end
	tick = 0
	if plain(call(map.GetMapID, map)) ~= lastMap then refreshHeader() end
	if S().coords then
		youV:SetText(playerCoords() or "-")
		mouseV:SetText(mouseCoords() or "-")
	end
end

---------------------------------------------------------------------------
-- Mise en place (une fois, quand la carte du jeu est chargée)
---------------------------------------------------------------------------
local function layout()
	if not skinned then return end
	local maxi = maximized()
	if not (map.IsProtected and map:IsProtected() and _G.InCombatLockdown()) then
		map:SetScale(maxi and 1 or S().size / 100)
	end
	deco:ClearAllPoints()
	deco:SetPoint("TOPLEFT", map, "TOPLEFT")
	-- en plein écran, la ligne du bas passe dans la carte
	deco:SetPoint("BOTTOMRIGHT", map, "BOTTOMRIGHT", 0, (maxi or not S().coords) and 0 or -FOOT)
	footer:SetShown(S().coords)
	footer:ClearAllPoints()
	footer:SetPoint("BOTTOMLEFT", deco, "BOTTOMLEFT")
	footer:SetPoint("BOTTOMRIGHT", deco, "BOTTOMRIGHT")
	footer.bg:SetShown(maxi)
end

local function placeButtons()
	local bf = map.BorderFrame
	local sc = map.ScrollContainer
	if not bf or not sc then return end
	-- en-tête : la bande au-dessus de la carte seule (le journal des quêtes, à droite, monte presque en haut)
	local head = (map:GetTop() or 0) - (sc:GetTop() or 0)
	local y = head > 0 and -head / 2 or -16
	local up = head > 0 and head / 2 or 16
	local close = bf.CloseButton
	if close and not (close.IsForbidden and close:IsForbidden()) then
		close:ClearAllPoints()
		close:SetPoint("CENTER", sc, "TOPRIGHT", -18, up)
	end
	local mm = bf.MaximizeMinimizeFrame
	if mm and not (mm.IsForbidden and mm:IsForbidden()) then
		mm:ClearAllPoints()
		mm:SetPoint("CENTER", sc, "TOPRIGHT", -46, up)
	end
	local tracking = map.WorldMapTrackingOptionsButton
	if tracking and not (tracking.IsForbidden and tracking:IsForbidden()) then
		tracking:ClearAllPoints()
		tracking:SetPoint("CENTER", sc, "TOPRIGHT", -76, up)
		if tracking.ResetButton then
			tracking.ResetButton:ClearAllPoints()
			tracking.ResetButton:SetPoint("CENTER", tracking, "TOPRIGHT", -6, -6)
		end
	end
	title:ClearAllPoints()
	title:SetPoint("LEFT", map, "TOPLEFT", PAD, y)
end

---------------------------------------------------------------------------
-- Journal des quêtes collé à la carte (WorldMapFrame.QuestLog, relevé /hui carte) : parchemin, cadre doré, barres
-- dorées des zones et bordures de la recherche invisibles ; recherche et onglets à notre liseré fin. Le texte, les
-- cases et les repères restent ceux du jeu. La fiche d'une quête garde son parchemin (texte sombre du jeu dessus).
---------------------------------------------------------------------------
-- Images du jeu rendues invisibles dans le journal (relevé /hui carte) : parchemins, cadres dorés, filigranes,
-- bordures de recherche, fonds des onglets, barres dorées des zones
local GOLD = {
	["QuestLog-main-background"] = true, ["QuestLog-frame"] = true, ["QuestLog-frame-filigree"] = true,
	["QuestLog-Frame-Gradient-bottom"] = true, ["QuestLog-frame-devider"] = true,
	["common-search-border-left"] = true, ["common-search-border-right"] = true,
	["common-search-border-middle"] = true, ["common-sidetab"] = true, ["common-sidetab-selected"] = true,
	["common-sidetab-hover"] = true, ["common-button-list-collapseExpand"] = true,
}

-- Fond de la carte du jeu (case sombre à liseré) derrière un onglet ou une case de recherche
local function boxIn(f, l, t, r, b, color)
	if f.hydreBox then return end
	local box = CreateFrame("Frame", nil, f)
	box:SetPoint("TOPLEFT", l, t)
	box:SetPoint("BOTTOMRIGHT", r, b)
	box:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
	local bg = box:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB(color))
	Widgets:Border(box, "line2")
	f.hydreBox = box
end

-- Parcourt tout le journal (ses panneaux naissent au fil des clics) : images dorées invisibles ; une zone (barre
-- dorée) gagne un trait fin dessous ; un onglet (fond « sidetab ») ou une case de recherche, notre case à liseré.
local function sweep(f, depth)
	if depth > 9 or not f or (f.IsForbidden and f:IsForbidden()) or f.hydreBox == f then return end
	if type(f.GetRegions) ~= "function" then return end
	for _, r in ipairs({ f:GetRegions() }) do
		local atlas = r.GetAtlas and r:GetAtlas()
		if type(atlas) == "string" and GOLD[atlas] then
			hide(r)
			if atlas == "common-button-list-collapseExpand" and not f.hydreLine then
				f.hydreLine = Widgets:Line(f, "line2")
				f.hydreLine:SetPoint("BOTTOMLEFT", 4, 0)
				f.hydreLine:SetPoint("BOTTOMRIGHT", -4, 0)
			elseif atlas == "common-sidetab" then
				boxIn(f, 6, -6, -10, 6, "bg")
			elseif atlas == "common-search-border-middle" then
				boxIn(f, -6, 0, 0, 0, "tile")
			end
		end
	end
	for _, c in ipairs({ f:GetChildren() }) do
		if c ~= f.hydreBox then sweep(c, depth + 1) end
	end
end

local sweepQueued = false
local function sweepLater(ql)
	if sweepQueued then return end
	sweepQueued = true
	_G.C_Timer.After(0, function()
		sweepQueued = false
		sweep(ql, 0)
	end)
end

skinQuestLog = function()
	local ql = map.QuestLog or _G.QuestMapFrame
	if not ql or (ql.IsForbidden and ql:IsForbidden()) then return end
	hideRegions(ql)
	sweep(ql, 0)
	-- de nouveaux en-têtes, panneaux et onglets au fil du jeu : balayés de nouveau (une fois par image au plus)
	ql:HookScript("OnShow", function() sweepLater(ql) end)
	if type(_G.QuestLogQuests_Update) == "function" then
		hooksecurefunc("QuestLogQuests_Update", function() sweepLater(ql) end)
	end
	for _, c in ipairs({ ql:GetChildren() }) do
		if c.HookScript and c.GetObjectType and c:GetObjectType() == "Button" then
			c:HookScript("OnClick", function() sweepLater(ql) end)
		end
		if c.HookScript then c:HookScript("OnShow", function() sweepLater(ql) end) end
	end
end

local function skin()
	if skinned then return end
	map = _G.WorldMapFrame
	if not map or (map.IsForbidden and map:IsForbidden()) then return end
	skinned = true

	-- cadre du jeu invisible (titre, coins, portrait), barre de navigation invisible et sans souris
	hideRegions(map)
	local bf = map.BorderFrame
	if bf then
		hideRegions(bf)
		for _, k in ipairs({ "NineSlice", "PortraitContainer", "TitleContainer", "InsetBorderTop", "Inset" }) do
			local f = bf[k]
			if f then
				hideRegions(f)
				if type(f.GetChildren) == "function" then
					for _, child in ipairs({ f:GetChildren() }) do hideRegions(child) end
				end
			end
		end
		if _G.WorldMapFramePortrait then hide(_G.WorldMapFramePortrait) end
		if bf.CloseButton then reskinButton(bf.CloseButton, drawIcon(T.tex.close, 12)) end
		local mm = bf.MaximizeMinimizeFrame
		if mm then
			hideRegions(mm)
			if mm.MaximizeButton then reskinButton(mm.MaximizeButton, drawSquare) end
			if mm.MinimizeButton then reskinButton(mm.MinimizeButton, drawIcon(T.tex.dash, 12)) end
		end
	end
	-- barre de navigation du jeu (« navBar » sur Forever, relevé /hui carte) : invisible et sans souris ; ses boutons
	-- naissent en naviguant, repris à chaque changement de carte (refreshHeader)
	local nav = map.navBar or map.NavBar
	if nav and not (nav.IsForbidden and nav:IsForbidden()) then
		hide(nav)
		noMouse(nav, 0)
		nav:HookScript("OnShow", function(self) noMouse(self, 0) end)
	end
	-- coordonnées du jeu (Forever, en bas à gauche) : les nôtres les remplacent
	for _, c in ipairs({ map:GetChildren() }) do
		if c.PlayerCoords or c.CursorCoords then hide(c) end
	end
	-- filtres de la carte (accrochés à la barre de navigation) : dans l'en-tête, à notre icône
	local tracking = map.WorldMapTrackingOptionsButton
	if tracking and not (tracking.IsForbidden and tracking:IsForbidden()) then
		reskinButton(tracking, drawIcon(T.tex.eye, 13))
		if tracking.ResetButton then reskinButton(tracking.ResetButton, drawIcon(T.tex.close, 8)) end
	end
	skinQuestLog()

	-- fond sombre à liseré fin, sous la carte
	deco = CreateFrame("Frame", nil, map)
	deco:SetFrameLevel(math.max(0, map:GetFrameLevel() - 1))
	local bg = deco:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(deco, "line2")

	-- en-tête et ligne du bas, au-dessus du cadre du jeu
	top = CreateFrame("Frame", nil, map)
	top:SetAllPoints(deco)
	top:SetFrameLevel((bf and bf:GetFrameLevel() or map:GetFrameLevel()) + 5)
	local sc = map.ScrollContainer
	if sc then
		local hl = Widgets:Line(top, "line2")
		hl:SetPoint("BOTTOMLEFT", sc, "TOPLEFT", 0, 0)
		hl:SetPoint("BOTTOMRIGHT", sc, "TOPRIGHT", 0, 0)
	end
	title = Widgets:Label(top, "", "text")
	for i = 1, CRUMBS do
		local c = CreateFrame("Button", nil, top)
		c:SetHeight(20)
		c.text = Widgets:Text(c, "small", "text3")
		c.text:SetPoint("LEFT", 4, 0)
		c:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("text")) end)
		c:SetScript("OnLeave", function(self) self.text:SetTextColor(T:RGB("text3")) end)
		c:SetScript("OnClick", function(self) if self.id then call(map.SetMapID, map, self.id) end end)
		crumbs[i] = c
	end

	footer = CreateFrame("Frame", nil, top)
	footer:SetHeight(FOOT)
	footer.bg = footer:CreateTexture(nil, "BACKGROUND")
	footer.bg:SetAllPoints()
	footer.bg:SetColorTexture(T:RGB("bg"))
	local fl = Widgets:Line(footer, "line2")
	fl:SetPoint("TOPLEFT", 1, 0)
	fl:SetPoint("TOPRIGHT", -1, 0)
	you = Widgets:Label(footer, L.WM_YOU)
	you:SetPoint("LEFT", PAD, 0)
	youV = Widgets:Text(footer, "text", "text", "-")
	youV:SetPoint("LEFT", you, "RIGHT", 10, 0)
	mouse = Widgets:Label(footer, L.WM_MOUSE)
	mouse:SetPoint("LEFT", you, "LEFT", 150, 0)
	mouseV = Widgets:Text(footer, "text", "text", "-")
	mouseV:SetPoint("LEFT", mouse, "RIGHT", 10, 0)
	levels = Widgets:Text(top, "small", "text3")
	levels:SetPoint("RIGHT", footer, "RIGHT", -PAD, 0)

	top:SetScript("OnUpdate", onUpdate)
	map:HookScript("OnShow", function()
		alpha = 1
		map:SetAlpha(1)
		layout()
		placeButtons()
		refreshHeader()
	end)
	map:HookScript("OnHide", function() map:SetAlpha(1) end)
	for _, fn in ipairs({ "Maximize", "Minimize", "SetupMaximizedMode", "SetupMinimizedMode" }) do
		if type(map[fn]) == "function" then
			hooksecurefunc(map, fn, function()
				layout()
				placeButtons()
			end)
		end
	end
	layout()
	if map:IsShown() then
		placeButtons()
		refreshHeader()
	end
end

---------------------------------------------------------------------------
-- Page (sous « Habillage ») : l'élément s'allume en tête, puis deux colonnes
---------------------------------------------------------------------------
local COL_W, COL_GAP, ROW_H, GAP_ROWS, SLIDER_W = 350, 40, 44, 22, 120

local function buildPage(frame)
	local c = {}
	local head = Widgets:Rows(frame, COL_W * 2 + COL_GAP, ROW_H, GAP_ROWS)
	c.on = Widgets:Switch(frame, function(v)
		if UI.Elements:Set("cartemonde", v) then UI:Print(L.RELOAD_NEEDED) end
	end)
	head:Row(L.UF_SHOW, nil, c.on)

	local body = CreateFrame("Frame", nil, frame)
	body:SetPoint("TOPLEFT", 0, -(ROW_H + GAP_ROWS))
	body:SetPoint("BOTTOMRIGHT")
	local left = CreateFrame("Frame", nil, body)
	left:SetPoint("TOPLEFT")
	left:SetSize(COL_W, 300)
	local right = CreateFrame("Frame", nil, body)
	right:SetPoint("TOPLEFT", COL_W + COL_GAP, 0)
	right:SetSize(COL_W, 300)

	local r1 = Widgets:Rows(left, COL_W, ROW_H, GAP_ROWS)
	r1:Section(L.WM_NAME)
	c.size = Widgets:Slider(left, { min = 50, max = 150, step = 5, width = SLIDER_W, value = S().size,
		format = function(v) return ("%d %%"):format(v) end,
		onChange = function(v)
			S().size = v
			layout()
		end })
	r1:Row(L.WM_SIZE, L.WM_SIZE_DESC, c.size)
	c.coords = Widgets:Switch(left, function(v)
		S().coords = v
		layout()
	end)
	r1:Row(L.WM_COORDS, L.WM_COORDS_DESC, c.coords)

	local r2 = Widgets:Rows(right, COL_W, ROW_H, GAP_ROWS)
	r2:Section(L.WM_MOVING)
	c.fade = Widgets:Switch(right, function(v) S().fade = v end)
	r2:Row(L.WM_FADE, L.WM_FADE_DESC, c.fade)
	c.alpha = Widgets:Slider(right, { min = 10, max = 90, step = 5, width = SLIDER_W, value = S().fadeAlpha,
		format = function(v) return ("%d %%"):format(v) end,
		onChange = function(v) S().fadeAlpha = v end })
	r2:Row(L.WM_ALPHA, L.WM_ALPHA_DESC, c.alpha)
	frame.controls = c
end

local function showPage(frame)
	local c = frame.controls
	c.on:SetChecked(UI.Elements:IsWanted("cartemonde"))
	c.size:SetValue(S().size)
	c.coords:SetChecked(S().coords ~= false)
	c.fade:SetChecked(S().fade and true or false)
	c.alpha:SetValue(S().fadeAlpha)
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
el = UI.Elements:Register({
	key = "cartemonde",
	name = L.WM_NAME,
	desc = L.WM_DESC,
	order = 34,
	parent = "habillage",
	default = false,
	reload = true, -- cadre du jeu rendu après un /reload
	settings = { size = 80, coords = true, fade = true, fadeAlpha = 50 },
	page = { build = buildPage, onShow = showPage },
	Enable = function()
		-- notre transparence en mouvement remplace celle du jeu (rendue quand l'élément est coupé)
		el:SetCVar("mapFade", "0")
		local AD = _G.C_AddOns
		if AD and call(AD.IsAddOnLoaded, "Blizzard_WorldMap") then
			skin()
		else
			UI:On("ADDON_LOADED", el, function(name)
				if name == "Blizzard_WorldMap" then skin() end
			end)
		end
	end,
	Disable = function()
		UI:OffAll(el)
		if top then top:SetScript("OnUpdate", nil) end
		if map then map:SetAlpha(1) end
	end,
})
