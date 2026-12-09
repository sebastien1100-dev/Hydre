-- HydreUI · Cadres d'unité (docs/maquette-ui-cadres.png) : cadres du joueur et de la cible, dans le style d'Hydre ;
-- ceux du jeu sont cachés (rangés dans un cadre invisible), puis rendus tels quels quand l'élément est coupé.
-- Sous-étape 1 : texture plate, ressource « A collée » sous la vie, points de combo « A soudés » sous la ressource.
-- Icône : celle de la classe pour un joueur, le portrait du jeu pour un monstre (choix du joueur, 08/12/2026).
-- En combat, vie et ressource sont secrètes (relevé /hui vie) : passées telles quelles aux barres et aux textes ;
-- la couleur de vie basse (moins de 25 %) est choisie par le jeu lui-même (courbe de C_CurveUtil).
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local Logic = UI.UnitFramesLogic

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local InCombatLockdown = _G.InCombatLockdown

-- Dimensions (unités de l'interface)
local ICON = 34         -- carré de l'icône
local GAP = 10          -- entre l'icône et le reste
local BAR_W = 280       -- largeur des barres (proportions de la maquette : 8 fois l'icône)
local VALUES_W = 90     -- place gardée pour « 2 480 / 2 900 » (le nom est raccourci s'il la prendrait)
local NAME_H = 15       -- ligne du nom
local HP_H = 11         -- barre de vie
local PW_H = 3          -- ressource, collée sous la vie (1 px d'écart)
local PIP_H = 3         -- points de combo, 2 px sous la ressource
local PIP_N = 5
local PIP_GAP = 2
local WIDTH = ICON + GAP + BAR_W
local HEIGHT = NAME_H + 4 + HP_H + 1 + PW_H + 2 + PIP_H
local LOW = 0.25        -- vie basse : moins de 25 %
local TRACK_ALPHA = 0.78 -- fond des barres (réglage à venir, sous-étape 2)

local DEFAULT_POS = {
	player = { "TOPLEFT", 30, -30 },
	target = { "TOPLEFT", 30 + WIDTH + 40, -30 },
}

local el -- l'élément déclaré plus bas
local updateAllRef -- updateAll, défini plus bas
local frames = {} -- [unité] = cadre

---------------------------------------------------------------------------
-- Couleur de vie basse : le jeu évalue une courbe « en escalier » sur le pourcentage de vie (même secret) et rend
-- une couleur que la texture accepte (relevé 0.2.2). Une courbe par couleur de base, gardée.
---------------------------------------------------------------------------
local curves = {}
local function lowCurve(baseName)
	if curves[baseName] ~= nil then return curves[baseName] or nil end
	local CU, CreateColor, E = _G.C_CurveUtil, _G.CreateColor, _G.Enum
	local ok, c = pcall(function()
		local curve = CU.CreateColorCurve()
		if curve.SetType and E and E.LuaCurveType and E.LuaCurveType.Step then curve:SetType(E.LuaCurveType.Step) end
		local lr, lg, lb = T:RGB("loss")
		local br, bg, bb = T:RGB(baseName)
		curve:AddPoint(0, CreateColor(lr, lg, lb, 1))
		curve:AddPoint(LOW, CreateColor(br, bg, bb, 1))
		return curve
	end)
	curves[baseName] = ok and c or false
	return ok and c or nil
end

-- Couleur (r, g, b) d'une vie : rouge adouci sous 25 %, sinon la couleur de base.
local function healthRGB(unit, baseName, hp, hpMax)
	local curve = lowCurve(baseName)
	if curve and _G.UnitHealthPercent then
		local ok, col = pcall(_G.UnitHealthPercent, unit, true, curve)
		if ok and col then
			local ok2, r, g, b = pcall(col.GetRGB, col)
			if ok2 then return r, g, b end
		end
	end
	-- sans courbe : calcul nous-mêmes, seulement sur des valeurs lisibles
	if not Logic.IsSecret(hp) and not Logic.IsSecret(hpMax) and type(hp) == "number" and type(hpMax) == "number"
		and hpMax > 0 and hp / hpMax < LOW then
		return T:RGB("loss")
	end
	return T:RGB(baseName)
end

---------------------------------------------------------------------------
-- Construction d'un cadre (mirror : cible, icône à droite, barres remplies depuis la droite)
---------------------------------------------------------------------------
local function makeBar(parent, mirror)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetStatusBarTexture(T.tex.plain)
	if bar.SetReverseFill then bar:SetReverseFill(mirror) end
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	bar.tex = bar:GetStatusBarTexture()
	return bar
end

local function makeIcon(f, mirror)
	local box = CreateFrame("Frame", nil, f)
	box:SetSize(ICON, ICON)
	box:SetPoint(mirror and "RIGHT" or "LEFT", 0, 0)

	local glow = box:CreateTexture(nil, "BACKGROUND")
	glow:SetTexture(T.tex.glow)
	glow:SetPoint("CENTER")
	glow:SetSize(ICON * 2.2, ICON * 2.2)

	-- liseré : tuile pleine de la couleur, l'icône posée dessus, rentrée de 1 px (comme l'icône de classe d'Hydre)
	local outer = box:CreateMaskTexture()
	outer:SetTexture(T.tex.roundMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	outer:SetAllPoints()
	local mask = box:CreateMaskTexture()
	mask:SetTexture(T.tex.roundMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetPoint("TOPLEFT", 1, -1)
	mask:SetPoint("BOTTOMRIGHT", -1, 1)

	local border = box:CreateTexture(nil, "BORDER")
	border:SetAllPoints()
	border:SetColorTexture(1, 1, 1)
	border:AddMaskTexture(outer)

	local back = box:CreateTexture(nil, "BORDER", nil, 1)
	back:SetPoint("TOPLEFT", 1, -1)
	back:SetPoint("BOTTOMRIGHT", -1, 1)
	back:SetColorTexture(T:RGB("tile"))
	back:AddMaskTexture(mask)

	local icon = box:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(back)
	icon:AddMaskTexture(mask)

	local veil = box:CreateTexture(nil, "ARTWORK", nil, 1)
	veil:SetAllPoints(back)
	veil:AddMaskTexture(mask)

	box.glow, box.border, box.icon, box.veil = glow, border, icon, veil
	return box
end

local function build(unit, mirror, globalName)
	local f = CreateFrame("Button", globalName, UIParent, "SecureUnitButtonTemplate")
	f.unit, f.mirror = unit, mirror
	f:SetSize(WIDTH, HEIGHT)
	f:SetFrameStrata("LOW")
	f:SetAttribute("unit", unit)
	f:SetAttribute("*type1", "target")
	f:SetAttribute("*type2", "togglemenu")
	f:RegisterForClicks("AnyUp")

	-- Maj + glisser : déplacer (hors combat), place gardée
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self)
		if InCombatLockdown() or not _G.IsShiftKeyDown() then return end
		self:StartMoving()
	end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, relPoint, x, y = self:GetPoint(1)
		el:Settings().pos[unit] = { point, x, y, relPoint }
	end)

	f:HookScript("OnShow", function(self) updateAllRef(self) end) -- cible montrée par le jeu : tout à jour

	f.iconBox = makeIcon(f, mirror)

	-- bloc des barres : fond sombre, vie, ressource collée dessous, points de combo
	local side = mirror and "RIGHT" or "LEFT"
	local x = mirror and -(ICON + GAP) or (ICON + GAP)
	local block = CreateFrame("Frame", nil, f)
	block:SetSize(BAR_W, HP_H + 1 + PW_H)
	block:SetPoint("TOP" .. side, x, -(NAME_H + 4))
	local track = block:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints()
	track:SetColorTexture(T:RGB("track"))
	track:SetAlpha(TRACK_ALPHA)
	f.block = block

	f.health = makeBar(block, mirror)
	f.health:SetPoint("TOPLEFT")
	f.health:SetPoint("TOPRIGHT")
	f.health:SetHeight(HP_H)

	f.power = makeBar(block, mirror)
	f.power:SetPoint("TOPLEFT", 0, -(HP_H + 1))
	f.power:SetPoint("TOPRIGHT", 0, -(HP_H + 1))
	f.power:SetHeight(PW_H)

	f.pips = {}
	local pipW = (BAR_W - 4 - (PIP_N - 1) * PIP_GAP) / PIP_N
	for i = 1, PIP_N do
		local p = block:CreateTexture(nil, "ARTWORK")
		p:SetSize(pipW, PIP_H)
		local k = mirror and (PIP_N - i) or (i - 1) -- sur la cible, le premier point à droite
		p:SetPoint("TOPLEFT", 2 + k * (pipW + PIP_GAP), -(HP_H + 1 + PW_H + 2))
		f.pips[i] = p
	end

	-- textes
	local anchor = mirror and "BOTTOMRIGHT" or "BOTTOMLEFT"
	f.name = Widgets:Text(f, "unitName", "text")
	f.name:SetPoint(anchor, f, "TOP" .. side, x, -NAME_H)
	f.name:SetJustifyH(mirror and "RIGHT" or "LEFT")
	f.info = Widgets:Text(f, "unitInfo", "text2")
	if mirror then
		f.info:SetPoint("BOTTOMRIGHT", f.name, "BOTTOMLEFT", -6, 1)
	else
		f.info:SetPoint("BOTTOMLEFT", f.name, "BOTTOMRIGHT", 6, 1)
	end

	-- en combat : petit point rouge adouci ; au repos : « repos » (joueur seulement)
	f.combat = f:CreateTexture(nil, "OVERLAY")
	f.combat:SetTexture(T.tex.dot)
	f.combat:SetSize(5, 5)
	f.combat:SetVertexColor(T:RGB("loss"))
	f.combat:SetPoint("LEFT", f.info, "RIGHT", 7, 0)
	f.combat:Hide()
	f.rest = Widgets:Text(f, "unitInfo", "accent", L.UF_REST)
	f.rest:Hide()

	-- « 2 480 / 2 900 » : vie actuelle (rouge sous 25 %) puis « / maximum »
	f.cur = Widgets:Text(f, "unitValue", "text")
	f.max = Widgets:Text(f, "unitValue", "text")
	local valueY = -NAME_H + 1
	if mirror then
		f.cur:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, valueY)
		f.max:SetPoint("BOTTOMLEFT", f.cur, "BOTTOMRIGHT", 0, 0)
	else
		f.max:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, valueY)
		f.cur:SetPoint("BOTTOMRIGHT", f.max, "BOTTOMLEFT", 0, 0)
	end
	return f
end

local function place(f)
	local pos = el:Settings().pos[f.unit] or DEFAULT_POS[f.unit]
	f:ClearAllPoints()
	f:SetPoint(pos[1], UIParent, pos[4] or pos[1], pos[2], pos[3])
end

---------------------------------------------------------------------------
-- Mise à jour
---------------------------------------------------------------------------
local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if ok then return a, b, c end
end

local function isDead(unit)
	local dead = call(_G.UnitIsDeadOrGhost, unit)
	return dead == true and not Logic.IsSecret(dead)
end

-- Nom, ligne d'infos, couleur, icône.
local function updateIdentity(f)
	local unit = f.unit
	if not _G.UnitExists(unit) then return end
	local isPlayer = call(_G.UnitIsPlayer, unit) == true
	local className, classFile = call(_G.UnitClass, unit)
	local reaction = call(_G.UnitReaction, unit, "player")
	local tapped = call(_G.UnitIsTapDenied, unit) == true
	local dead = isDead(unit)
	local color = Logic.UnitColor(isPlayer, classFile, reaction, tapped)
	f.color = color

	local name = call(_G.GetUnitName, unit, true) or call(_G.UnitName, unit) -- nom complet (« Prénom Nom »)
	f.name:SetText(name or "")
	f.name:SetTextColor(T:RGB(dead and "text3" or color))
	f.info:SetText(Logic.Info(isPlayer, call(_G.UnitLevel, unit), className, call(_G.UnitClassification, unit),
		call(_G.UnitCreatureType, unit)))
	-- nom raccourci (« ... ») s'il pousserait la ligne d'infos sous les chiffres de la vie (capture du joueur, 0.3.1)
	f.name:SetWidth(0)
	local room = BAR_W - VALUES_W - f.info:GetStringWidth() - 6 - (f.unit == "player" and 50 or 0)
	if f.name:GetStringWidth() > room then f.name:SetWidth(math.max(40, room)) end

	local box, c = f.iconBox, T:Color(dead and "label" or color)
	box.border:SetVertexColor(c.r, c.g, c.b)
	box.glow:SetVertexColor(c.r, c.g, c.b, dead and 0 or 0.35)
	box.veil:SetColorTexture(c.r, c.g, c.b, 0.12)
	if isPlayer and classFile then
		box.icon:SetTexture("Interface\\Icons\\ClassIcon_" .. classFile)
		box.icon:SetTexCoord(0, 1, 0, 1)
	else
		call(_G.SetPortraitTexture, box.icon, unit) -- portrait du jeu (rond) : on garde le centre
		box.icon:SetTexCoord(0.15, 0.85, 0.15, 0.85)
	end
	if box.icon.SetDesaturation then box.icon:SetDesaturation(dead and 1 or 0.3) end
end

local function updateHealth(f)
	local unit = f.unit
	if not _G.UnitExists(unit) then return end
	local hp, hpMax = call(_G.UnitHealth, unit), call(_G.UnitHealthMax, unit)
	if isDead(unit) then
		f.health:SetValue(0)
		f.cur:SetText(call(_G.UnitIsGhost, unit) == true and L.UF_GHOST or L.UF_DEAD)
		f.cur:SetTextColor(T:RGB("text3"))
		f.max:SetText("")
		return
	end
	if hpMax ~= nil then f.health:SetMinMaxValues(0, hpMax) end
	if hp ~= nil then f.health:SetValue(hp) end
	f.health.tex:SetVertexColor(healthRGB(unit, f.color or "text", hp, hpMax))
	f.cur:SetText(Logic.Number(hp))
	pcall(f.cur.SetTextColor, f.cur, healthRGB(unit, "text", hp, hpMax)) -- chiffre en rouge adouci sous 25 %
	f.max:SetFormattedText(" / %s", Logic.Number(hpMax))
end

local function updatePower(f)
	local unit = f.unit
	if not _G.UnitExists(unit) then return end
	local pType = call(_G.UnitPowerType, unit)
	local p, pMax = call(_G.UnitPower, unit), call(_G.UnitPowerMax, unit)
	if pMax ~= nil then f.power:SetMinMaxValues(0, pMax) end
	if p ~= nil then f.power:SetValue(p) end
	f.power.tex:SetVertexColor(T:RGB(Logic.PowerColor(pType)))
	f.powerType = pType
end

-- Points de combo (voleur, druide en félin) : sous la ressource du joueur ; le bloc s'allonge pour eux.
local function updateCombo(f)
	if f.unit ~= "player" then
		for _, p in ipairs(f.pips) do p:Hide() end
		return
	end
	local _, classFile = call(_G.UnitClass, "player")
	local show = Logic.HasCombo(classFile, f.powerType)
	f.block:SetHeight(HP_H + 1 + PW_H + (show and (2 + PIP_H + 1) or 0))
	local n = show and (call(_G.GetComboPoints, "player", "target") or 0) or 0
	if Logic.IsSecret(n) then n = 0 end
	for i, p in ipairs(f.pips) do
		p:SetShown(show)
		p:SetColorTexture(T:RGB(i <= n and "combo" or "line"))
	end
end

-- Joueur : point « en combat », mot « repos ».
local function updateStatus(f)
	if f.unit ~= "player" then return end
	local combat = InCombatLockdown() or call(_G.UnitAffectingCombat, "player") == true
	local resting = call(_G.IsResting) == true
	f.combat:SetShown(combat)
	f.rest:ClearAllPoints()
	if combat then
		f.rest:SetPoint("LEFT", f.combat, "RIGHT", 5, 0)
	else
		f.rest:SetPoint("BOTTOMLEFT", f.info, "BOTTOMRIGHT", 7, 0)
	end
	f.rest:SetShown(resting)
end

local function updateAll(f)
	if not (f and _G.UnitExists(f.unit)) then return end
	updateIdentity(f)
	updatePower(f)
	updateHealth(f)
	updateCombo(f)
	updateStatus(f)
end
updateAllRef = updateAll

---------------------------------------------------------------------------
-- Cadres du jeu : rangés dans un cadre invisible, rendus tels quels. Le cadre du familier et celui de la cible de
-- la cible, enfants de ceux du jeu, restent visibles (ils seront refaits à la sous-étape 2).
---------------------------------------------------------------------------
local hidden
local GAME = { "PlayerFrame", "TargetFrame", "ComboFrame" }
local KEEP = { PetFrame = "PlayerFrame", TargetFrameToT = "TargetFrame" }
local saved = {} -- [nom] = parent d'avant

local function hideGame()
	hidden = hidden or CreateFrame("Frame")
	hidden:Hide()
	for child, parentName in pairs(KEEP) do
		local c, p = _G[child], _G[parentName]
		if c and p and c:GetParent() == p and not saved[child] then
			saved[child] = p
			c:SetParent(UIParent)
		end
	end
	for _, name in ipairs(GAME) do
		local g = _G[name]
		if g and not saved[name] then
			saved[name] = g:GetParent() or UIParent
			g:SetParent(hidden)
		end
	end
end

local function showGame()
	for _, name in ipairs(GAME) do
		local g = _G[name]
		if g and saved[name] then g:SetParent(saved[name]) end
		saved[name] = nil
	end
	for child in pairs(KEEP) do
		local c = _G[child]
		if c and saved[child] then c:SetParent(saved[child]) end
		saved[child] = nil
	end
end

---------------------------------------------------------------------------
-- Évènements
---------------------------------------------------------------------------
-- (pas « f:IsShown() » : le cadre de la cible est montré par le jeu un instant après le changement de cible)
local function forUnit(unit, fn)
	local f = frames[unit]
	if f and el.on and _G.UnitExists(unit) then fn(f) end
end

local UNIT_EVENTS = {
	UNIT_HEALTH = updateHealth,
	UNIT_MAXHEALTH = updateHealth,
	UNIT_POWER_FREQUENT = function(f)
		updatePower(f)
		if f.unit == "player" then updateCombo(f) end
	end,
	UNIT_MAXPOWER = updatePower,
	UNIT_DISPLAYPOWER = function(f)
		updatePower(f)
		updateCombo(f)
	end,
	UNIT_NAME_UPDATE = updateIdentity,
	UNIT_LEVEL = updateIdentity,
	UNIT_FACTION = updateIdentity,
	UNIT_CLASSIFICATION_CHANGED = updateIdentity,
	UNIT_PORTRAIT_UPDATE = updateIdentity,
	UNIT_FLAGS = function(f)
		updateIdentity(f)
		updateHealth(f)
	end,
}

local function on(event, fn)
	local ok, err = pcall(UI.On, UI, event, el, fn) -- évènement inconnu de ce client : ignoré
	if not ok and _G.CallErrorHandler and not tostring(err):find("unknown event", 1, true) then
		_G.CallErrorHandler(err)
	end
end

local function register()
	for event, fn in pairs(UNIT_EVENTS) do
		on(event, function(unit)
			if unit == "player" or unit == "target" then forUnit(unit, fn) end
		end)
	end
	on("PLAYER_TARGET_CHANGED", function()
		forUnit("target", updateAll)
		forUnit("player", updateCombo)
	end)
	on("PLAYER_ENTERING_WORLD", function()
		updateAll(frames.player)
		updateAll(frames.target)
	end)
	local function status() forUnit("player", updateStatus) end
	on("PLAYER_REGEN_DISABLED", status)
	on("PLAYER_REGEN_ENABLED", status)
	on("PLAYER_UPDATE_RESTING", status)
	local function life()
		forUnit("player", updateIdentity)
		forUnit("player", updateHealth)
	end
	on("PLAYER_DEAD", life)
	on("PLAYER_ALIVE", life)
	on("PLAYER_UNGHOST", life)
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
el = UI.Elements:Register({
	key = "cadres",
	name = L.UF_NAME,
	desc = L.UF_DESC,
	order = 10,
	default = false,
	settings = { pos = {} },
	Enable = function()
		if not frames.player then
			frames.player = build("player", false, "HydreUIPlayerFrame")
			frames.target = build("target", true, "HydreUITargetFrame")
		end
		place(frames.player)
		place(frames.target)
		hideGame()
		frames.player:Show()
		_G.RegisterUnitWatch(frames.target) -- montré par le jeu quand il y a une cible, même en combat
		register()
		updateAll(frames.player)
		updateAll(frames.target)
	end,
	Disable = function()
		if frames.target then
			_G.UnregisterUnitWatch(frames.target)
			frames.target:Hide()
		end
		if frames.player then frames.player:Hide() end
		showGame()
	end,
})
