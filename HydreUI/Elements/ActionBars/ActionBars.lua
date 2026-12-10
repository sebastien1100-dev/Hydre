-- HydreUI · Barres d'action (docs/maquette-ui-barres-action.png, validée le 10/12/2026). En trois étapes : 1) barres
-- 1 à 8 (ce fichier) ; 2) familier, postures, boutons spéciaux ; 3) réputation (l'XP reste à Hydre, choix du joueur).
-- Les boutons sont ceux du jeu (ActionButton1, MultiBarBottomLeftButton1...), rangés dans des barres d'HydreUI et
-- habillés comme les icônes d'effets : c'est le jeu qui les tient à jour (sorts, recharges, raccourcis, procs).
-- La barre 1 change de page (formes, véhicule...) : HydreUI donne la page, les boutons du jeu suivent. Rien n'est
-- rangé ni caché en combat (cadres protégés) : un réglage changé en combat s'applique à la sortie. Idées reprises
-- de CœurUI (module Barres d'actions, projet du joueur), simplifiées. Couper l'élément demande un /reload.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local InCombatLockdown = _G.InCombatLockdown

local el
local function S() return el:Settings() end

local issecret = _G.issecretvalue or function() return false end
-- boutons carrés, angles nets (demande du joueur) : masque blanc plein du jeu
local SQUARE = "Interface\\Buttons\\WHITE8X8"

-- Barres du jeu : préfixe de leurs boutons ; place par défaut (point, x, y depuis le même point de l'écran)
local BARS = {
	{ key = "b1", prefix = "ActionButton", main = true, pos = { "BOTTOM", 0, 14 } },
	{ key = "b2", prefix = "MultiBarBottomLeftButton", pos = { "BOTTOM", 0, 58 } },
	{ key = "b3", prefix = "MultiBarBottomRightButton", pos = { "RIGHT", -12, 0 } },
	{ key = "b4", prefix = "MultiBarRightButton", pos = { "RIGHT", -52, 0 } },
	{ key = "b5", prefix = "MultiBarLeftButton", pos = { "BOTTOM", 0, 102 } },
	{ key = "b6", prefix = "MultiBar5Button", pos = { "BOTTOM", 0, 146 } },
	{ key = "b7", prefix = "MultiBar6Button", pos = { "BOTTOM", 0, 190 } },
	{ key = "b8", prefix = "MultiBar7Button", pos = { "BOTTOM", 0, 234 } },
}
local BAR = {}
for i, b in ipairs(BARS) do
	b.index = i
	BAR[b.key] = b
end

local function barDefaults(i)
	local side = i == 3 or i == 4
	return { show = i <= 4, count = 12, per = side and 1 or 12, size = side and 32 or 36, gap = 4, panel = true,
		vis = "always", alpha = 100, hotkey = true, macro = false, charges = true }
end

local BAR_DEFAULTS = {}
for i, b in ipairs(BARS) do BAR_DEFAULTS[b.key] = barDefaults(i) end

-- Réglages d'une barre : seulement ce que le joueur a changé est gardé, le reste vient des défauts
local function BS(key)
	local s = S()
	if type(s[key]) ~= "table" then s[key] = {} end
	return setmetatable(s[key], { __index = BAR_DEFAULTS[key] })
end

local built = false
local bars = {}   -- clé -> cadre de barre
local ours = {}   -- bouton du jeu -> définition de sa barre
local hiddenParent
local layingOut = false

---------------------------------------------------------------------------
-- Habillage d'un bouton du jeu : carré net, liseré gris fin, fond sombre (icône rognée)
---------------------------------------------------------------------------
local function font(fs, size)
	if fs then T:SetFontSize(fs, "unitValue", size, nil, "OUTLINE") end
end

local function paintEdge(b)
	local d = b.hydre
	local c = d.proc and "gold" or (d.down and "white") or (d.over and "text") or "label"
	d.edge:SetVertexColor(T:RGB(c))
end

local function texts(b)
	local s = BS(ours[b].key)
	if b.HotKey then b.HotKey:SetAlpha(s.hotkey and 1 or 0) end
	if b.Name then b.Name:SetAlpha(s.macro and 1 or 0) end
	if b.Count then b.Count:SetAlpha(s.charges and 1 or 0) end
end

local function fitTexts(b, size)
	font(b.HotKey, math.max(8, math.floor(size * 0.26 + 0.5)))
	font(b.Count, math.max(9, math.floor(size * 0.3 + 0.5)))
	font(b.Name, math.max(8, math.floor(size * 0.22 + 0.5)))
	local cd = b.cooldown
	local fs = cd and cd.GetCountdownFontString and cd:GetCountdownFontString()
	if fs then T:SetFontSize(fs, "unitValue", math.max(10, math.floor(size * 0.38 + 0.5)), nil, "OUTLINE") end
end

-- Hors de portée : voile rouge adouci par-dessus l'icône (le jeu, lui, ne teinte que le raccourci)
local function setRange(b, out)
	b.hydre.range:SetShown(out)
end

-- Icône carrée : le jeu masque l'icône de ses boutons (coins arrondis) et ce masque résiste (vu dans CœurUI, projet
-- du joueur). L'icône du jeu devient invisible ; une copie à nous, sans masque, rognée, prend sa place et suit tout
-- ce que le jeu en fait (image, grisé, teinte bleue « pas assez de mana », transparence, montrée ou cachée).
-- Une valeur secrète n'est jamais lue ni recopiée.
local function squareCopy(b, icon)
	local copy = b:CreateTexture(nil, "ARTWORK", nil, 1)
	copy:SetAllPoints(icon)
	local wanted = icon:GetAlpha()
	if type(wanted) ~= "number" or issecret(wanted) then wanted = 1 end
	local inside = false
	local function sync()
		if inside then return end
		inside = true
		local atlas = icon.GetAtlas and icon:GetAtlas()
		if type(atlas) == "string" and atlas ~= "" and not issecret(atlas) then
			copy:SetAtlas(atlas)
		else
			local tex = icon:GetTexture()
			if not issecret(tex) then copy:SetTexture(tex) end
			copy:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end
		if icon.IsDesaturated then
			local de = icon:IsDesaturated()
			if not issecret(de) then copy:SetDesaturated(de and true or false) end
		end
		local cr, cg, cb, ca = icon:GetVertexColor()
		if type(cr) == "number" and not (issecret(cr) or issecret(cg) or issecret(cb) or issecret(ca)) then
			copy:SetVertexColor(cr, cg, cb, ca or 1)
		end
		local shown = icon:IsShown()
		if issecret(shown) then copy:Show() else copy:SetShown(shown and true or false) end
		copy:SetAlpha(wanted)
		icon:SetAlpha(0)
		inside = false
	end
	_G.hooksecurefunc(icon, "SetAlpha", function(_, a)
		if inside then return end
		if type(a) == "number" and not issecret(a) then wanted = a end
		sync()
	end)
	for _, m in ipairs({ "SetTexture", "SetAtlas", "SetTexCoord", "SetDesaturated", "SetDesaturation", "SetVertexColor",
		"Show", "Hide", "SetShown" }) do
		if icon[m] then _G.hooksecurefunc(icon, m, sync) end
	end
	sync()
	return copy
end

local function skin(b)
	local d = {}
	b.hydre = d
	local icon = b.icon or b.Icon
	-- liseré, fond sombre, icône rognée (carrés)
	d.outer = b:CreateMaskTexture()
	d.outer:SetTexture(SQUARE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	d.outer:SetAllPoints()
	d.inner = b:CreateMaskTexture()
	d.inner:SetTexture(SQUARE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	d.inner:SetPoint("TOPLEFT", 1, -1)
	d.inner:SetPoint("BOTTOMRIGHT", -1, 1)
	d.edge = b:CreateTexture(nil, "BACKGROUND", nil, -7)
	d.edge:SetAllPoints()
	d.edge:SetColorTexture(1, 1, 1)
	d.edge:AddMaskTexture(d.outer)
	d.bg = b:CreateTexture(nil, "BACKGROUND", nil, -6)
	d.bg:SetAllPoints(d.inner)
	d.bg:SetColorTexture(T:RGB("bg")) -- fond d'un bouton (case vide) : celui de la fenêtre, comme la barre
	d.bg:AddMaskTexture(d.inner)
	if icon then
		icon:ClearAllPoints()
		icon:SetPoint("TOPLEFT", 1, -1)
		icon:SetPoint("BOTTOMRIGHT", -1, 1)
		d.icon = squareCopy(b, icon)
	end
	d.range = b:CreateTexture(nil, "ARTWORK", nil, 7)
	d.range:SetAllPoints(d.inner)
	d.range:SetColorTexture(T:Color("loss").r, T:Color("loss").g, T:Color("loss").b, 0.45)
	d.range:AddMaskTexture(d.inner)
	d.range:Hide()
	-- habit du jeu : invisible (cadre, fond d'emplacement, carré vert d'objet équipé...)
	local normal = b.GetNormalTexture and b:GetNormalTexture()
	if normal then normal:SetAlpha(0) end
	local name = b:GetName()
	for _, key in ipairs({ "SlotBackground", "SlotArt", "FlyoutBorderShadow", "IconBorder", "Border", "NormalTexture" }) do
		local t = b[key] or (name and _G[name .. key])
		if t and t.SetAlpha and t ~= icon then
			t:SetAlpha(0)
			_G.hooksecurefunc(t, "SetAlpha", function(self, a) if a ~= 0 and el.on then self:SetAlpha(0) end end)
		end
	end
	for _, key in ipairs({ "SpellCastAnimFrame", "InterruptDisplay", "TargetReticleAnimFrame" }) do
		local anim = b[key]
		if anim and anim.SetAlpha then anim:SetAlpha(0) end
	end
	-- survol, appui, coché : voiles doux
	local hl = b.GetHighlightTexture and b:GetHighlightTexture()
	if hl then
		hl:SetColorTexture(1, 1, 1, 0.08)
		hl:SetAllPoints(d.inner)
	end
	local pushed = b.GetPushedTexture and b:GetPushedTexture()
	if pushed then
		pushed:SetColorTexture(0, 0, 0, 0.3)
		pushed:SetAllPoints(d.inner)
	end
	local checked = b.GetCheckedTexture and b:GetCheckedTexture()
	if checked then
		checked:SetColorTexture(1, 1, 1, 0.15)
		checked:SetAllPoints(d.inner)
	end
	-- recharge : voile sombre, temps au milieu (écrit par le jeu, même en combat)
	local cd = b.cooldown
	if cd then
		cd:ClearAllPoints()
		cd:SetPoint("TOPLEFT", 1, -1)
		cd:SetPoint("BOTTOMRIGHT", -1, 1)
		if cd.SetSwipeTexture then pcall(cd.SetSwipeTexture, cd, SQUARE) end
		if cd.SetSwipeColor then cd:SetSwipeColor(0, 0, 0, 0.7) end
	end
	if b.HotKey then
		b.HotKey:ClearAllPoints()
		b.HotKey:SetPoint("TOPRIGHT", -3, -3)
		b.HotKey:SetJustifyH("RIGHT")
	end
	if b.Count then
		b.Count:ClearAllPoints()
		b.Count:SetPoint("BOTTOMRIGHT", -3, 3)
	end
	if b.Name then
		b.Name:ClearAllPoints()
		b.Name:SetPoint("BOTTOMLEFT", 2, 3)
		b.Name:SetPoint("BOTTOMRIGHT", -2, 3)
	end
	b:HookScript("OnEnter", function(self) self.hydre.over = true paintEdge(self) end)
	b:HookScript("OnLeave", function(self) self.hydre.over, self.hydre.down = false, false paintEdge(self) end)
	b:HookScript("OnMouseDown", function(self) self.hydre.down = true paintEdge(self) end)
	b:HookScript("OnMouseUp", function(self) self.hydre.down = false paintEdge(self) end)
	if b.UpdateHotkeys then _G.hooksecurefunc(b, "UpdateHotkeys", function(self) if ours[self] then texts(self) end end) end
	paintEdge(b)
end

---------------------------------------------------------------------------
-- Barres : cadres d'HydreUI (protégés : la barre 1 change de page, chaque barre se montre selon le réglage)
---------------------------------------------------------------------------
-- Page de la barre 1 : formes, véhicule, barre de remplacement, pages 2 à 6 (Maj-molette...)
local function pageCondition()
	local override = _G.GetOverrideBarIndex and _G.GetOverrideBarIndex() or 14
	local vehicle = _G.GetVehicleBarIndex and _G.GetVehicleBarIndex() or 12
	local temp = _G.GetTempShapeshiftBarIndex and _G.GetTempShapeshiftBarIndex() or 13
	return ("[overridebar] %d; [vehicleui][possessbar] %d; [shapeshift] %d; [bonusbar:5] 11; "
		.. "[bar:2] 2; [bar:3] 3; [bar:4] 4; [bar:5] 5; [bar:6] 6; "
		.. "[bonusbar:1] 7; [bonusbar:2] 8; [bonusbar:3] 9; [bonusbar:4] 10; 1"):format(override, vehicle, temp)
end

local layoutBar

local function createBar(def)
	local bar = CreateFrame("Frame", "HydreUIActionBar" .. def.index, UIParent, "SecureHandlerStateTemplate")
	bar:SetFrameStrata("LOW")
	bar:SetSize(36, 36)
	bar.panel = CreateFrame("Frame", nil, bar)
	-- fond de barre : exactement celui de la fenêtre d'HydreUI (#1a1b1d, plein), liseré fin, 4 points autour
	-- (demande du joueur : aucune différence avec l'interface)
	bar.panel:SetPoint("TOPLEFT", -4, 4)
	bar.panel:SetPoint("BOTTOMRIGHT", 4, -4)
	bar.panel:SetFrameLevel(math.max(0, bar:GetFrameLevel() - 1))
	local bg = bar.panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(bar.panel, "line2")
	bar.buttons = {}
	for i = 1, 12 do
		local b = _G[def.prefix .. i]
		if b and not (b.IsForbidden and b:IsForbidden()) then
			ours[b] = def
			local ok, err = pcall(skin, b)
			if not ok then _G.geterrorhandler()(err) end
			if def.main then b:SetAttribute("useparent-actionpage", true) end
			_G.hooksecurefunc(b, "SetPoint", function()
				if not layingOut and el.on then UI:AfterCombat(function() layoutBar(def) end) end
			end)
			bar.buttons[i] = b
		end
	end
	if def.main then
		bar:SetAttribute("_onstate-page", [[ self:SetAttribute("actionpage", newstate) ]])
		_G.RegisterStateDriver(bar, "page", pageCondition())
	end
	bars[def.key] = bar
end

local function visibility(s)
	if not s.show or s.vis == "never" then return "hide" end
	if s.vis == "combat" then return "[petbattle] hide; [combat] show; hide" end
	return "[petbattle] hide; show"
end

local function place(def)
	local bar = bars[def.key]
	local p = S().pos and S().pos[def.key]
	bar:ClearAllPoints()
	if p then
		bar:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
	else
		bar:SetPoint(def.pos[1], UIParent, def.pos[1], def.pos[2], def.pos[3])
	end
end

layoutBar = function(def)
	local bar = bars[def.key]
	if not bar or InCombatLockdown() then return end
	local s = BS(def.key)
	layingOut = true
	local n = math.max(1, math.min(12, s.count))
	local per = math.max(1, math.min(n, s.per))
	local rows = math.ceil(n / per)
	local size, gap = s.size, s.gap
	bar:SetSize(per * (size + gap) - gap, rows * (size + gap) - gap)
	bar.panel:SetShown(s.panel and true or false)
	for i = 1, 12 do
		local b = bar.buttons[i]
		if b then
			if i <= n then
				if b:GetParent() ~= bar then b:SetParent(bar) end
				b:ClearAllPoints()
				b:SetSize(size, size)
				b:SetPoint("TOPLEFT", bar, "TOPLEFT", ((i - 1) % per) * (size + gap), -math.floor((i - 1) / per) * (size + gap))
				fitTexts(b, size)
			elseif b:GetParent() ~= hiddenParent then
				b:SetParent(hiddenParent)
			end
			texts(b)
		end
	end
	layingOut = false
	place(def)
	_G.RegisterStateDriver(bar, "visibility", visibility(s))
end

local function layoutAll()
	if not built then return end
	for _, def in ipairs(BARS) do layoutBar(def) end
end

-- Opacité : au survol, pleine ; sinon celle du réglage (« au survol » : invisible). Pas protégée : aussi en combat.
local function updateAlpha()
	for _, def in ipairs(BARS) do
		local bar = bars[def.key]
		if bar and bar:IsShown() then
			local s = BS(def.key)
			local a = bar:IsMouseOver(4, -4, -4, 4) and 1 or (s.vis == "hover" and 0 or s.alpha / 100)
			if bar:GetAlpha() ~= a then bar:SetAlpha(a) end
		end
	end
end

-- Barres du jeu : rangées dans un cadre caché (leurs boutons sont dans les nôtres)
local GAME_BARS = { "MainMenuBar", "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
	"MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7" }

local function hideGameBars()
	for _, name in ipairs(GAME_BARS) do
		local f = _G[name]
		if f and not (f.IsForbidden and f:IsForbidden()) then
			f:SetParent(hiddenParent)
			_G.hooksecurefunc(f, "SetParent", function(self, parent)
				if parent ~= hiddenParent and el.on then UI:AfterCombat(function() self:SetParent(hiddenParent) end) end
			end)
		end
	end
end

local function build()
	if built then return end
	built = true
	hiddenParent = CreateFrame("Frame")
	hiddenParent:Hide()
	hideGameBars()
	for _, def in ipairs(BARS) do createBar(def) end
	-- hors de portée (seulement notre voile ; une valeur secrète : pas de voile)
	if type(_G.ActionButton_UpdateRangeIndicator) == "function" then
		_G.hooksecurefunc("ActionButton_UpdateRangeIndicator", function(self, checks, inRange)
			if not ours[self] then return end
			if issecret(checks) or issecret(inRange) then setRange(self, false)
			else setRange(self, (checks and inRange == false) and true or false) end
		end)
	end
	-- sort mis en avant par le jeu (proc) : liseré or, l'alerte du jeu cachée
	local alerts = _G.ActionButtonSpellAlertManager
	if alerts and alerts.ShowAlert and alerts.HideAlert then
		_G.hooksecurefunc(alerts, "ShowAlert", function(_, b)
			if not (ours[b] and b.hydre) then return end
			b.hydre.proc = true
			if b.SpellActivationAlert then b.SpellActivationAlert:SetAlpha(0) end
			paintEdge(b)
		end)
		_G.hooksecurefunc(alerts, "HideAlert", function(_, b)
			if not (ours[b] and b.hydre) then return end
			b.hydre.proc = false
			paintEdge(b)
		end)
	end
	layoutAll()
	_G.C_Timer.NewTicker(0.1, updateAlpha)
end

---------------------------------------------------------------------------
-- Mode édition : chaque barre se place
---------------------------------------------------------------------------
local function registerEdit()
	local E = UI.Edit
	if not E then return end
	for _, def in ipairs(BARS) do
		E:Register({
			key = "ab." .. def.key, name = L["AB_BAR" .. def.index], owner = L.AB_NAME, point = "CENTER",
			get = function() return bars[def.key] end,
			offered = function() return BS(def.key).show and BS(def.key).vis ~= "never" end,
			getPos = function()
				local p = S().pos and S().pos[def.key]
				if p then return p[1], p[2], p[3], p[4] or p[1] end
				return def.pos[1], def.pos[2], def.pos[3], def.pos[1]
			end,
			setPos = function(point, x, y)
				local s = S()
				s.pos = s.pos or {}
				s.pos[def.key] = point and { point, x, y, "CENTER" } or nil
				UI:AfterCombat(function() layoutBar(def) end)
			end,
			settings = function()
				S().pick = def.key
				UI.Window:Open("el:barres:bars")
			end,
		})
	end
end

---------------------------------------------------------------------------
-- Réglages : tiroir ; « Barres 1 à 8 » : un menu choisit la barre, ses réglages dessous
---------------------------------------------------------------------------
-- deux colonnes (la page dépassait en bas de la fenêtre) : barre et disposition ; visibilité et textes
local COL_W, COL_GAP, ROW_H, GAP_ROWS, SLIDER_W = 350, 40, 44, 22, 120

local function pickKey()
	local k = S().pick
	return BAR[k] and k or "b1"
end

local function barsPage(frame)
	local c = {}
	local rows = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
	local right = CreateFrame("Frame", nil, frame)
	right:SetPoint("TOPLEFT", frame, "TOPLEFT", COL_W + COL_GAP, 0)
	right:SetSize(COL_W, 10)
	local rows2 = Widgets:Rows(right, COL_W, ROW_H, GAP_ROWS)
	local items = {}
	for _, def in ipairs(BARS) do items[#items + 1] = { def.key, L["AB_BAR" .. def.index] } end
	local function apply()
		UI:AfterCombat(function() layoutBar(BAR[pickKey()]) end)
	end
	local function set(key)
		return function(v)
			local s = S()
			s[pickKey()] = s[pickKey()] or {}
			s[pickKey()][key] = v
			apply()
		end
	end
	c.pick = Widgets:Dropdown(frame, 180, items, function(v)
		S().pick = v
		frame.refresh(frame)
	end)
	rows:Row(L.AB_PICK, nil, c.pick)
	rows:Gap()
	rows:Section(L.AB_SEC_LAYOUT)
	c.show = Widgets:Switch(frame, set("show"))
	rows:Row(L.AB_SHOW, nil, c.show)
	c.count = Widgets:Slider(frame, { min = 1, max = 12, step = 1, width = SLIDER_W, value = 12, onChange = set("count") })
	rows:Row(L.AB_COUNT, nil, c.count)
	c.per = Widgets:Slider(frame, { min = 1, max = 12, step = 1, width = SLIDER_W, value = 12, onChange = set("per") })
	rows:Row(L.AB_PER, L.AB_PER_DESC, c.per)
	c.size = Widgets:Slider(frame, { min = 20, max = 64, step = 1, width = SLIDER_W, value = 36, onChange = set("size") })
	rows:Row(L.AB_SIZE, nil, c.size)
	c.gap = Widgets:Slider(frame, { min = 0, max = 16, step = 1, width = SLIDER_W, value = 4, onChange = set("gap") })
	rows:Row(L.AB_GAP, nil, c.gap)
	c.panel = Widgets:Switch(frame, set("panel"))
	rows:Row(L.AB_PANEL, L.AB_PANEL_DESC, c.panel)
	rows2:Section(L.AB_SEC_VIS)
	c.vis = Widgets:Dropdown(frame, 140, { { "always", L.AB_VIS_ALWAYS }, { "hover", L.AB_VIS_HOVER },
		{ "combat", L.AB_VIS_COMBAT }, { "never", L.AB_VIS_NEVER } }, set("vis"))
	rows2:Row(L.AB_VIS, nil, c.vis)
	c.alpha = Widgets:Slider(frame, { min = 0, max = 100, step = 5, width = SLIDER_W, value = 100, onChange = set("alpha") })
	rows2:Row(L.AB_ALPHA, L.AB_ALPHA_DESC, c.alpha)
	rows2:Gap()
	rows2:Section(L.AB_SEC_TEXT)
	c.hotkey = Widgets:Switch(frame, set("hotkey"))
	rows2:Row(L.AB_HOTKEY, nil, c.hotkey)
	c.macro = Widgets:Switch(frame, set("macro"))
	rows2:Row(L.AB_MACRO, nil, c.macro)
	c.charges = Widgets:Switch(frame, set("charges"))
	rows2:Row(L.AB_CHARGES, nil, c.charges)
	frame.controls = c
	frame.refresh = function(f)
		local s, k = BS(pickKey()), f.controls
		k.pick:SetValue(pickKey())
		k.show:SetChecked(s.show and true or false)
		k.count:SetValue(s.count)
		k.per:SetValue(s.per)
		k.size:SetValue(s.size)
		k.gap:SetValue(s.gap)
		k.panel:SetChecked(s.panel and true or false)
		k.vis:SetValue(s.vis)
		k.alpha:SetValue(s.alpha)
		k.hotkey:SetChecked(s.hotkey and true or false)
		k.macro:SetChecked(s.macro and true or false)
		k.charges:SetChecked(s.charges and true or false)
	end
end

local PAGES = {
	{ key = "bars", label = L.AB_SUB_BARS, desc = L.AB_SUB_BARS_DESC, build = barsPage,
		onShow = function(frame) frame.refresh(frame) end },
}

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
el = UI.Elements:Register({
	key = "barres",
	name = L.AB_NAME,
	desc = L.AB_DESC,
	order = 25,
	default = false,
	reload = true, -- les barres du jeu ne reviennent qu'après un /reload
	settings = { pick = "b1" }, -- et pos = { [barre] = { point, x, y } }, b1..b8 = réglages changés de chaque barre
	pages = PAGES,
	Enable = function()
		UI:AfterCombat(build) -- boutons protégés : jamais rangés en combat
		UI:On("PLAYER_ENTERING_WORLD", el, function() UI:AfterCombat(layoutAll) end)
		registerEdit()
	end,
	Disable = function()
		if UI.Edit then
			for _, def in ipairs(BARS) do UI.Edit:Unregister("ab." .. def.key) end
		end
		UI:OffAll(el)
	end,
})
