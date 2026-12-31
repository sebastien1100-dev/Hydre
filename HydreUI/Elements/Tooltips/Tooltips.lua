-- HydreUI · Infobulles et menus (docs/maquette-ui-infobulles.png, validée le 10/12/2026). Toutes les infobulles (du
-- jeu et des addons) prennent le fond et le liseré d'HydreUI, angles nets, police d'HydreUI ; leur contenu reste celui
-- du jeu (couleurs de qualité comprises). Unités enrichies : nom en couleur de classe ou d'attitude, marque de raid,
-- guilde, « Niveau 60 · Humain · Paladin », sa cible ; pas de barre de vie. N° des sorts et objets en bas (réglage).
-- Place : celles que le jeu pose à sa place habituelle s'ouvrent à une place fixe, réglée au mode édition. Menus du
-- jeu habillés pareil. Idées reprises de CœurUI (module Infobulles et menus, projet du joueur), simplifiées.
-- Crochets seulement (hooksecurefunc, TooltipDataProcessor) ; couper l'élément demande un /reload.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local TL = UI.TooltipsLogic

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent

local el
local function S() return el:Settings() end

local issecret = _G.issecretvalue or function() return false end
-- Résultats d'une fonction du jeu, une valeur secrète devenant nil (jamais comparée ni utilisée comme clé)
local function plain(fn, ...)
	if type(fn) ~= "function" then return nil end
	local r = { pcall(fn, ...) }
	if not r[1] then return nil end
	for i = 2, #r do
		if issecret(r[i]) then r[i] = nil end
	end
	return (_G.unpack or table.unpack)(r, 2, table.maxn(r))
end
local function forbidden(f) return f.IsForbidden and f:IsForbidden() end

local DEFAULT_POS = { "BOTTOMRIGHT", -20, 150, "BOTTOMRIGHT" }
local built = false

---------------------------------------------------------------------------
-- Fond et liseré : textures à nous sous le contenu ; le cadre du jeu (NineSlice) devient invisible pour de bon
---------------------------------------------------------------------------
local function vanish(frame)
	if not frame then return end
	frame:SetAlpha(0)
	_G.hooksecurefunc(frame, "SetAlpha", function(self, a) if a ~= 0 and el.on then self:SetAlpha(0) end end)
end

local function addBox(frame)
	local bg = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local t = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
		if side == "TOP" or side == "BOTTOM" then
			t:SetHeight(1)
			t:SetPoint(side .. "LEFT")
			t:SetPoint(side .. "RIGHT")
		else
			t:SetWidth(1)
			t:SetPoint("TOP" .. side)
			t:SetPoint("BOTTOM" .. side)
		end
		t:SetColorTexture(T:RGB("label"))
	end
end

local skinned = setmetatable({}, { __mode = "k" })

local function skinTip(tip)
	if not tip or skinned[tip] or forbidden(tip) then return end
	skinned[tip] = true
	if tip.NineSlice then vanish(tip.NineSlice) end
	if tip.SetBackdrop then pcall(tip.SetBackdrop, tip, nil) end
	addBox(tip)
end

local KNOWN = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1",
	"ItemRefShoppingTooltip2", "FriendsTooltip", "EmbeddedItemTooltip" }

-- Police d'HydreUI sur les polices des infobulles du jeu ; taille : celle du jeu x le réglage
local FONTS = { { "GameTooltipHeaderText", "medium" }, { "GameTooltipText", "regular" },
	{ "GameTooltipTextSmall", "regular" } }
local baseSize = {}

local function applyFonts()
	local k = (S().scale or 100) / 100
	for _, f in ipairs(FONTS) do
		local font = _G[f[1]]
		if font and font.GetFont then
			local _, size, flags = font:GetFont()
			baseSize[f[1]] = baseSize[f[1]] or size
			if baseSize[f[1]] then font:SetFont(T.fonts[f[2]], math.floor(baseSize[f[1]] * k + 0.5), flags or "") end
		end
	end
end

---------------------------------------------------------------------------
-- Unités : couleur du nom, marque de raid, guilde, ligne d'infos, cible
---------------------------------------------------------------------------
local function line(tip, i)
	local name = tip:GetName()
	return name and _G[name .. "TextLeft" .. i]
end

local function markOf(tip)
	if tip.hydreMark then return tip.hydreMark end
	local first = line(tip, 1)
	if not first then return nil end
	local m = tip:CreateTexture(nil, "ARTWORK")
	m:SetSize(14, 14)
	m:SetPoint("LEFT", first, "RIGHT", 4, 0)
	m:SetTexture(T.tex.raidMarks)
	m:Hide()
	tip.hydreMark = m
	tip:HookScript("OnTooltipCleared", function(self) self.hydreMark:Hide() end)
	return m
end

local function unitColor(unit)
	return TL.Color(plain(_G.UnitIsPlayer, unit), select(2, plain(_G.UnitClass, unit)),
		plain(_G.UnitReaction, unit, "player"), plain(_G.UnitIsTapDenied, unit))
end

local function enrichUnit(tip)
	if not el.on or forbidden(tip) or not tip.GetUnit then return end
	local unit = select(2, plain(tip.GetUnit, tip))
	if type(unit) ~= "string" then return end
	local first = line(tip, 1)
	if first then first:SetTextColor(T:RGB(unitColor(unit))) end
	-- marque de raid : secrète même hors combat ; le jeu la pose lui-même (SetSpriteSheetCell l'accepte)
	local m = markOf(tip)
	if m then
		local ok, mi = pcall(_G.GetRaidTargetIndex, unit)
		local shown = ok and mi ~= nil and (issecret(mi) or type(mi) == "number")
		if shown then shown = pcall(m.SetSpriteSheetCell, m, mi, 4, 4) end
		m:SetShown(shown and true or false)
	end
	if not S().unit then return end
	local isPlayer = plain(_G.UnitIsPlayer, unit)
	local guild = isPlayer and plain(_G.GetGuildInfo, unit) or nil
	if type(guild) ~= "string" or guild == "" then guild = nil end
	local levelWord = _G.LEVEL
	local lvl = plain(_G.UnitLevel, unit)
	for i = 2, tip:NumLines() do
		local fs = line(tip, i)
		local text = fs and fs:GetText()
		if type(text) == "string" and not issecret(text) then
			if guild and text:find(guild, 1, true) == 1 then
				fs:SetText("<" .. guild .. ">")
				fs:SetTextColor(T:RGB("text2"))
				guild = nil
			elseif lvl and type(levelWord) == "string" and text:find(levelWord, 1, true) == 1 then
				local className = plain(_G.UnitClass, unit) -- nom de la classe, dans la langue du jeu
				-- le jeu écrit parfois la classe seule à la ligne suivante (0.20.2) : elle y reste, en couleur de
				-- classe, et n'est pas répétée ici
				local nextFs = line(tip, i + 1)
				local nextText = nextFs and nextFs:GetText()
				if isPlayer and type(className) == "string" and type(nextText) == "string" and not issecret(nextText)
					and nextText == className then
					className = nil
					nextFs:SetTextColor(T:RGB(unitColor(unit)))
				end
				fs:SetText(TL.UnitLine(isPlayer, lvl, plain(_G.UnitRace, unit), className,
					plain(_G.UnitClassification, unit), plain(_G.UnitCreatureType, unit)))
				fs:SetTextColor(T:RGB("text"))
				lvl = nil
			end
		end
	end
	-- sa cible
	local target = unit .. "target"
	if plain(_G.UnitExists, target) then
		if plain(_G.UnitIsUnit, target, "player") then
			tip:AddLine(L.TT_TARGET:format(L.TT_YOU), T:RGB("white"))
		else
			local name = plain(_G.UnitName, target)
			if type(name) == "string" then
				tip:AddLine(L.TT_TARGET:format(T:Wrap(name, unitColor(target))), T:RGB("text2"))
			end
		end
		if tip:IsShown() then tip:Show() end -- taille refaite
	end
end

---------------------------------------------------------------------------
-- Identifiants (réglage) : « n° sort 123 » en bas, en gris discret ; rien si le jeu cache la valeur
---------------------------------------------------------------------------
local function addId(tip, data, fmt)
	if not el.on or not S().ids or forbidden(tip) then return end
	local id = type(data) == "table" and data.id
	if type(id) ~= "number" or issecret(id) then return end
	tip:AddLine(fmt:format(id), T:RGB("text3"))
end

local function hookData()
	local P, types = _G.TooltipDataProcessor, _G.Enum and _G.Enum.TooltipDataType
	if not (P and P.AddTooltipPostCall and types) then return end
	local function safe(fn, ...)
		local ok, err = pcall(fn, ...)
		if not ok then _G.geterrorhandler()(err) end
	end
	if P.AllTypes then
		P.AddTooltipPostCall(P.AllTypes, function(tip) if el.on then safe(skinTip, tip) end end)
	end
	if types.Unit then P.AddTooltipPostCall(types.Unit, function(tip) safe(enrichUnit, tip) end) end
	for kind, key in pairs({ Spell = "TT_ID_SPELL", UnitAura = "TT_ID_SPELL", Item = "TT_ID_ITEM" }) do
		if types[kind] then
			P.AddTooltipPostCall(types[kind], function(tip, data) safe(addId, tip, data, L[key]) end)
		end
	end
end

---------------------------------------------------------------------------
-- Place : les infobulles posées à la place habituelle du jeu (monde, cadres) s'ouvrent sur notre repère
---------------------------------------------------------------------------
local anchor

local function placeAnchor()
	local p = S().pos or DEFAULT_POS
	anchor:ClearAllPoints()
	anchor:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
end

local function setupAnchor()
	anchor = CreateFrame("Frame", "HydreUITooltipAnchor", UIParent)
	anchor:SetSize(200, 80)
	placeAnchor()
	if type(_G.GameTooltip_SetDefaultAnchor) == "function" then
		_G.hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tip)
			if not el.on or not tip or forbidden(tip) then return end
			local x, y = anchor:GetCenter()
			local corner = TL.Corner(x, y, UIParent:GetWidth(), UIParent:GetHeight())
			tip:ClearAllPoints()
			tip:SetPoint(corner, anchor, corner, 0, 0)
		end)
	end
end

---------------------------------------------------------------------------
-- Menus du jeu : fond à nous (cadre à part, juste sous le menu : le jeu refuse qu'on crée des textures sur ses
-- menus), coins et bords du jeu invisibles, coches blanches, cases et flèches grises, ligne survolée plus claire.
-- Habillés à leur ouverture, puis à chaque image tant qu'un menu est ouvert (le jeu les repeint au survol).
---------------------------------------------------------------------------
local PIECES = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner", "TopEdge", "BottomEdge",
	"LeftEdge", "RightEdge", "Center" }
local menuBack = setmetatable({}, { __mode = "k" })
local hookedButtons = setmetatable({}, { __mode = "k" })
local walk

local function skinMenuTexture(tex)
	local atlas = tex.GetAtlas and tex:GetAtlas()
	if type(atlas) ~= "string" or issecret(atlas) then return end
	local a = atlas:lower()
	if not (a:find("dropdown") or a:find("menu") or a:find("arrow") or a:find("next") or a:find("expand")
			or a:find("highlight")) then
		return
	end
	if a:find("bg") or a:find("background") or a:find("border") then
		tex:SetAlpha(0)
	elseif a:find("checkmark") then
		tex:SetDesaturated(true)
		tex:SetVertexColor(T:RGB("white"))
	elseif a:find("highlight") or a:find("hover") then
		tex:SetDesaturated(true)
		tex:SetVertexColor(1, 1, 1, 0.06)
	else
		tex:SetDesaturated(true)
		tex:SetVertexColor(T:RGB("text2"))
	end
end

local function hookButton(b)
	if hookedButtons[b] then return end
	hookedButtons[b] = true
	local function again(self) if el.on then pcall(walk, self, 0) end end
	pcall(b.HookScript, b, "OnEnter", again)
	pcall(b.HookScript, b, "OnLeave", again)
end

walk = function(frame, depth)
	if depth > 6 or forbidden(frame) then return end
	for _, key in ipairs(PIECES) do
		local piece = frame[key]
		if type(piece) == "table" and piece.SetAlpha then piece:SetAlpha(0) end
	end
	if frame.GetObjectType and frame:GetObjectType() == "Button" then
		local hl = frame.GetHighlightTexture and frame:GetHighlightTexture()
		if hl then
			hl:SetDesaturated(true)
			hl:SetVertexColor(1, 1, 1, 0.06)
		end
		hookButton(frame)
	end
	for _, region in ipairs({ frame:GetRegions() }) do
		if region.GetObjectType and region:GetObjectType() == "Texture" then skinMenuTexture(region) end
	end
	for _, child in ipairs({ frame:GetChildren() }) do walk(child, depth + 1) end
end

local function skinMenu(menu)
	if not menu or forbidden(menu) then return end
	local back = menuBack[menu]
	if not back then
		if menu.NineSlice then vanish(menu.NineSlice) end
		back = CreateFrame("Frame", nil, UIParent)
		back:SetAllPoints(menu)
		addBox(back)
		menu:HookScript("OnHide", function() back:Hide() end)
		menuBack[menu] = back
	end
	back:SetFrameStrata(menu:GetFrameStrata())
	back:SetFrameLevel(math.max(0, menu:GetFrameLevel() - 1))
	back:Show()
	walk(menu, 0)
end

-- Menus connus (chaque cadre de menu du jeu porte la marque isMenuProxy) : cherchés seulement quand un menu est
-- ouvert, en reprenant après le dernier cadre vu (les nouveaux sont à la fin).
local menus, lastSeen = {}, nil
local function discover()
	local enumerate = _G.EnumerateFrames
	if not enumerate then return end
	local f, n = enumerate(lastSeen), 0
	while f and n < 4000 do
		lastSeen = f
		if rawget(f, "isMenuProxy") and not menuBack[f] then menus[#menus + 1] = f end
		n = n + 1
		f = enumerate(f)
	end
end

local function skinOpenMenus()
	local manager = _G.Menu and _G.Menu.GetManager and _G.Menu.GetManager()
	if not manager or not (manager.IsAnyMenuOpen and manager:IsAnyMenuOpen()) then return end
	discover()
	local root = (manager.GetOpenMenu and manager:GetOpenMenu()) or (type(manager) == "table" and rawget(manager, "openMenu")) or nil
	if root then skinMenu(root) end
	for _, menu in ipairs(menus) do
		if menu ~= root and not forbidden(menu) and menu:IsShown() then skinMenu(menu) end
	end
end

local function setupMenus()
	local driver = CreateFrame("Frame")
	driver:SetScript("OnUpdate", function()
		if el.on and S().menus then
			local ok, err = pcall(skinOpenMenus)
			if not ok then
				driver:SetScript("OnUpdate", nil) -- une erreur : on s'arrête (pas une par image)
				_G.geterrorhandler()(err)
			end
		end
	end)
end

---------------------------------------------------------------------------
local function build()
	if built then return end
	built = true
	for _, name in ipairs(KNOWN) do skinTip(_G[name]) end
	vanish(_G.GameTooltipStatusBar) -- pas de barre de vie sous l'infobulle d'une unité
	for _, fn in ipairs({ "SharedTooltip_SetBackdropStyle", "GameTooltip_SetBackdropStyle" }) do
		if type(_G[fn]) == "function" then
			_G.hooksecurefunc(fn, function(tip, _, embedded) if el.on and not embedded then skinTip(tip) end end)
		end
	end
	applyFonts()
	hookData()
	setupAnchor()
	setupMenus()
end

local function registerEdit()
	local E = UI.Edit
	if not E then return end
	E:Register({
		key = "tt.anchor", name = L.TT_PLACE, owner = L.TT_NAME, point = "BOTTOMRIGHT",
		get = function() return anchor end,
		getPos = function()
			local p = S().pos or DEFAULT_POS
			return p[1], p[2], p[3], p[4] or p[1]
		end,
		setPos = function(point, x, y)
			S().pos = point and { point, x, y, "CENTER" } or nil
			placeAnchor()
		end,
		settings = function() UI.Window:Open("el:infobulles") end,
	})
end

---------------------------------------------------------------------------
-- Rubrique de réglages
---------------------------------------------------------------------------
local ROW_W, ROW_H, GAP_ROWS = 600, 46, 24

local function buildPage(frame)
	local c = {}
	local rows = Widgets:Rows(frame, ROW_W, ROW_H, GAP_ROWS)
	local function set(key)
		return function(v)
			S()[key] = v
			if key == "scale" then applyFonts() end
		end
	end
	-- rangé sous « Habillage » : l'élément s'allume en tête de sa page
	c.on = Widgets:Switch(frame, function(v)
		if UI.Elements:Set("infobulles", v) then UI:Print(L.RELOAD_NEEDED) end
	end)
	rows:Row(L.UF_SHOW, nil, c.on)
	rows:Gap()
	rows:Section(L.TT_NAME)
	c.unit = Widgets:Switch(frame, set("unit"))
	rows:Row(L.TT_UNIT, L.TT_UNIT_DESC, c.unit)
	c.ids = Widgets:Switch(frame, set("ids"))
	rows:Row(L.TT_IDS, L.TT_IDS_DESC, c.ids)
	c.scale = Widgets:Slider(frame, { min = 70, max = 150, step = 5, width = 150, value = 100, onChange = set("scale"),
		format = function(v) return v .. " %" end })
	rows:Row(L.TT_SCALE, nil, c.scale)
	rows:Gap()
	rows:Section(L.TT_SEC_MENUS)
	c.menus = Widgets:Switch(frame, set("menus"))
	rows:Row(L.TT_MENUS, L.TT_MENUS_DESC, c.menus)
	frame.controls = c
end

local function showPage(frame)
	local s, c = S(), frame.controls
	c.on:SetChecked(UI.Elements:IsWanted("infobulles"))
	c.unit:SetChecked(s.unit and true or false)
	c.ids:SetChecked(s.ids and true or false)
	c.scale:SetValue(s.scale or 100)
	c.menus:SetChecked(s.menus and true or false)
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
el = UI.Elements:Register({
	key = "infobulles",
	name = L.TT_NAME,
	desc = L.TT_DESC,
	order = 35,
	parent = "habillage", -- rangées sous « Habillage » (0.48.0)
	default = false,
	reload = true, -- l'habillage du jeu ne revient qu'après un /reload
	settings = { unit = true, ids = false, scale = 100, menus = true }, -- et pos = { point, x, y }
	page = { build = buildPage, onShow = showPage },
	Enable = function()
		build()
		registerEdit()
	end,
	Disable = function()
		if UI.Edit then UI.Edit:Unregister("tt.anchor") end
	end,
})
