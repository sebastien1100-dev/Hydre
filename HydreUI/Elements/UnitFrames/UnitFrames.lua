-- HydreUI · Cadres d'unité (docs/maquette-ui-cadres.png) : joueur, cible, cible de la cible, familier, dans le style
-- d'Hydre ; ceux du jeu sont cachés (rangés dans un cadre invisible), puis rendus tels quels quand l'élément est coupé.
-- Texture plate, ressource « A collée » sous la vie, points de combo « A soudés » sous la ressource (les autres
-- places et textures : sous-étape 3). Réglages dans la rubrique « Cadres d'unité » (docs/maquette-ui-cadres-reglages.png).
-- Icône : celle de la classe pour un joueur, le portrait du jeu pour un monstre (choix du joueur, 08/12/2026).
-- En combat, vie et ressource sont secrètes (relevé /hui vie) : passées telles quelles aux barres et aux textes ;
-- vie basse, pourcentage : calculés par le jeu lui-même (courbes de C_CurveUtil).
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local Logic = UI.UnitFramesLogic

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local InCombatLockdown = _G.InCombatLockdown

-- Deux tailles : grande (joueur, cible), petite (cible de la cible, familier : nom et barres seulement).
local BIG = { icon = 34, gap = 10, barW = 280, nameH = 15, hpH = 11, nameRole = "unitName", full = true }
local SMALL = { icon = 24, gap = 8, barW = 150, nameH = 13, hpH = 7, nameRole = "unitValue", full = false }
local PW_H = 3          -- ressource, collée sous la vie (1 px d'écart)
local MANA_H = 2        -- mana du druide en forme, 1 px sous la ressource
local PIP_H = 3         -- points de combo, 2 px sous le reste
local PIP_N = 5
local PIP_GAP = 2
local VALUES_W = 90     -- place gardée pour « 2 480 / 2 900 » (le nom est raccourci s'il la prendrait)
local LOW = 0.25        -- vie basse : moins de 25 %
local RECENT_DELAY = 0.35 -- dégâts récents : la barre claire attend un instant puis glisse

local function width(d) return d.icon + d.gap + d.barW end
local function height(d) return d.nameH + 4 + d.hpH + 1 + PW_H + 1 + MANA_H + 2 + PIP_H + 1 end

local BIG_W, BIG_H, SMALL_W = width(BIG), height(BIG), width(SMALL)
local DEFAULT_POS = {
	player = { "TOPLEFT", 30, -30 },
	target = { "TOPLEFT", 30 + BIG_W + 40, -30 },
	targettarget = { "TOPLEFT", 30 + BIG_W + 40 + BIG_W - SMALL_W, -30 - BIG_H - 6 },
	pet = { "TOPLEFT", 30, -30 - BIG_H - 6 },
}

local el -- l'élément déclaré plus bas
local updateAllRef -- updateAll, défini plus bas
local frames = {} -- [unité] = cadre (ceux qui remplacent ceux du jeu)
local all = {}    -- tous les cadres, aperçu de la rubrique compris

local function S() return el:Settings() end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if ok then return a, b, c end
end

---------------------------------------------------------------------------
-- Calculs faits par le jeu (valeurs secrètes en combat)
---------------------------------------------------------------------------
-- Couleur de vie basse : courbe « en escalier » sur le pourcentage de vie ; une courbe par couleur de base.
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

local function readable(hp, hpMax)
	return not Logic.IsSecret(hp) and not Logic.IsSecret(hpMax) and type(hp) == "number" and type(hpMax) == "number"
		and hpMax > 0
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
	if readable(hp, hpMax) and hp / hpMax < LOW then return T:RGB("loss") end
	return T:RGB(baseName)
end

-- Pourcentage de vie (0 à 100, peut-être secret : seulement pour un texte « %d %% »).
local function healthPercent(unit, hp, hpMax)
	local CC = _G.CurveConstants
	if CC and CC.ScaleTo100 and _G.UnitHealthPercent then
		local ok, p = pcall(_G.UnitHealthPercent, unit, true, CC.ScaleTo100)
		if ok and p ~= nil then return p end
	end
	if readable(hp, hpMax) then return math.floor(hp / hpMax * 100 + 0.5) end
	return 0
end

---------------------------------------------------------------------------
-- Construction d'un cadre
-- mirror : cible (icône à droite, barres remplies depuis la droite) ; preview : aperçu de la rubrique (cadre simple,
-- ni clic ni déplacement)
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

local function makeIcon(f, d, mirror)
	local box = CreateFrame("Frame", nil, f)
	box:SetSize(d.icon, d.icon)
	box:SetPoint(mirror and "RIGHT" or "LEFT", 0, 0)

	local glow = box:CreateTexture(nil, "BACKGROUND")
	glow:SetTexture(T.tex.glow)
	glow:SetPoint("CENTER")
	glow:SetSize(d.icon * 2.2, d.icon * 2.2)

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

local function build(unit, mirror, globalName, d, parent)
	local preview = parent ~= nil
	local f
	if preview then
		f = CreateFrame("Frame", nil, parent)
	else
		f = CreateFrame("Button", globalName, UIParent, "SecureUnitButtonTemplate")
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
			S().pos[unit] = { point, x, y, relPoint }
		end)
	end
	f.unit, f.mirror, f.d, f.preview = unit, mirror, d, preview
	f:SetSize(width(d), height(d))
	f:HookScript("OnShow", function(self) updateAllRef(self) end) -- cible montrée par le jeu : tout à jour

	f.iconBox = makeIcon(f, d, mirror)

	-- bloc des barres : fond sombre, vie (et dégâts récents dessous), ressource, mana du druide, points de combo
	local side = mirror and "RIGHT" or "LEFT"
	local x = mirror and -(d.icon + d.gap) or (d.icon + d.gap)
	local block = CreateFrame("Frame", nil, f)
	block:SetWidth(d.barW)
	block:SetPoint("TOP" .. side, x, -(d.nameH + 4))
	f.track = block:CreateTexture(nil, "BACKGROUND")
	f.track:SetAllPoints()
	f.track:SetColorTexture(T:RGB("track"))
	f.block = block

	f.recent = makeBar(block, mirror)
	f.recent:SetPoint("TOPLEFT")
	f.recent:SetPoint("TOPRIGHT")
	f.recent:SetHeight(d.hpH)
	f.recent.tex:SetVertexColor(T:RGB("text"))
	f.recent.tex:SetAlpha(0.45)

	f.health = makeBar(block, mirror)
	f.health:SetFrameLevel(f.recent:GetFrameLevel() + 1)
	f.health:SetPoint("TOPLEFT")
	f.health:SetPoint("TOPRIGHT")
	f.health:SetHeight(d.hpH)

	-- seuil : trait fin sur la barre de la cible (mesuré depuis le bord où la vie se vide en dernier)
	f.threshold = f.health:CreateTexture(nil, "OVERLAY")
	f.threshold:SetWidth(1)
	f.threshold:SetColorTexture(T:RGB("white"))
	f.threshold:SetAlpha(0.7)
	f.threshold:Hide()

	f.power = makeBar(block, mirror)
	f.power:SetHeight(PW_H)
	f.mana = makeBar(block, mirror)
	f.mana:SetHeight(MANA_H)
	f.mana.tex:SetVertexColor(T:RGB("mana"))

	f.pips = {}
	local pipW = (d.barW - 4 - (PIP_N - 1) * PIP_GAP) / PIP_N
	for i = 1, PIP_N do
		local p = block:CreateTexture(nil, "ARTWORK")
		p:SetSize(pipW, PIP_H)
		f.pips[i] = p
	end
	f.pipW = pipW

	-- textes
	local anchor = mirror and "BOTTOMRIGHT" or "BOTTOMLEFT"
	f.name = Widgets:Text(f, d.nameRole, "text")
	f.name:SetPoint(anchor, f, "TOP" .. side, x, -d.nameH)
	f.name:SetJustifyH(mirror and "RIGHT" or "LEFT")
	f.info = Widgets:Text(f, "unitInfo", "text2")
	if mirror then
		f.info:SetPoint("BOTTOMRIGHT", f.name, "BOTTOMLEFT", -6, 1)
	else
		f.info:SetPoint("BOTTOMLEFT", f.name, "BOTTOMRIGHT", 6, 1)
	end
	f.info:SetShown(d.full)

	-- en combat : petit point rouge adouci ; au repos : « repos » (joueur seulement)
	f.combat = f:CreateTexture(nil, "OVERLAY")
	f.combat:SetTexture(T.tex.dot)
	f.combat:SetSize(5, 5)
	f.combat:SetVertexColor(T:RGB("loss"))
	f.combat:SetPoint("LEFT", f.info, "RIGHT", 7, 0)
	f.combat:Hide()
	f.rest = Widgets:Text(f, "unitInfo", "accent", L.UF_REST)
	f.rest:Hide()

	-- « 2 480 / 2 900 » : vie actuelle (rouge sous 25 %) puis « / maximum » (et le pourcentage)
	f.cur = Widgets:Text(f, "unitValue", "text")
	f.max = Widgets:Text(f, "unitValue", "text")
	local valueY = -d.nameH + 1
	if mirror then
		f.cur:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, valueY)
		f.max:SetPoint("BOTTOMLEFT", f.cur, "BOTTOMRIGHT", 0, 0)
	else
		f.max:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, valueY)
		f.cur:SetPoint("BOTTOMRIGHT", f.max, "BOTTOMLEFT", 0, 0)
	end
	f.cur:SetShown(d.full)
	f.max:SetShown(d.full)

	f.gen = 0 -- monté à chaque changement d'unité (dégâts récents d'avant oubliés)
	all[#all + 1] = f
	return f
end

local function place(f)
	local pos = S().pos[f.unit] or DEFAULT_POS[f.unit]
	f:ClearAllPoints()
	f:SetPoint(pos[1], UIParent, pos[4] or pos[1], pos[2], pos[3])
end

---------------------------------------------------------------------------
-- Ce qui est montré dans le bloc des barres, selon le perso et les réglages
---------------------------------------------------------------------------
local function playerCombo()
	local _, classFile = call(_G.UnitClass, "player")
	local pType = call(_G.UnitPowerType, "player")
	return Logic.HasCombo(classFile, pType)
end

local function showPips(f)
	if not f.d.full then return false end
	local where = S().combo
	if f.unit == "player" then return (where == "player" or where == "both") and playerCombo() end
	if f.unit == "target" then return (where == "target" or where == "both") and playerCombo() end
	return false
end

local function showMana(f)
	if f.unit ~= "player" or not f.d.full or not S().druidMana then return false end
	local _, classFile = call(_G.UnitClass, "player")
	return classFile == "DRUID" and call(_G.UnitPowerType, "player") ~= 0
end

-- Place les barres du bloc (la vie en haut, puis ce qui est montré) et le fond.
local function layout(f)
	local d, s = f.d, S()
	f.track:SetAlpha((s.trackAlpha or 78) / 100)
	local y = d.hpH + 1
	f.power:ClearAllPoints()
	f.power:SetPoint("TOPLEFT", 0, -y)
	f.power:SetPoint("TOPRIGHT", 0, -y)
	y = y + PW_H
	local mana = showMana(f)
	f.mana:SetShown(mana)
	if mana then
		f.mana:ClearAllPoints()
		f.mana:SetPoint("TOPLEFT", 0, -(y + 1))
		f.mana:SetPoint("TOPRIGHT", 0, -(y + 1))
		y = y + 1 + MANA_H
	end
	local pips = showPips(f)
	for i, p in ipairs(f.pips) do
		local k = f.mirror and (PIP_N - i) or (i - 1) -- sur la cible, le premier point à droite
		p:ClearAllPoints()
		p:SetPoint("TOPLEFT", 2 + k * (f.pipW + PIP_GAP), -(y + 2))
		p:SetShown(pips)
	end
	if pips then y = y + 2 + PIP_H + 1 end
	f.block:SetHeight(y)
	f.recent:SetShown(s.recent and true or false)

	local th = (f.unit == "target" and d.full and not f.preview) and (s.threshold or 0) or 0
	if f.preview then th = s.threshold or 0 end -- l'aperçu (ton cadre) montre le trait pour qu'on le voie
	f.threshold:ClearAllPoints()
	if th > 0 then
		local off = d.barW * th / 100
		if f.mirror then
			f.threshold:SetPoint("TOPRIGHT", -off, 0)
			f.threshold:SetPoint("BOTTOMRIGHT", -off, 0)
		else
			f.threshold:SetPoint("TOPLEFT", off, 0)
			f.threshold:SetPoint("BOTTOMLEFT", off, 0)
		end
	end
	f.threshold:SetShown(th > 0)
end

---------------------------------------------------------------------------
-- Mise à jour
---------------------------------------------------------------------------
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
	f.lastName = name
	f.name:SetText(name or "")
	f.name:SetTextColor(T:RGB(dead and "text3" or color))
	f.name:SetWidth(0)
	if f.d.full then
		f.info:SetText(Logic.Info(isPlayer, call(_G.UnitLevel, unit), className, call(_G.UnitClassification, unit),
			call(_G.UnitCreatureType, unit)))
		-- nom raccourci (« ... ») s'il pousserait la ligne d'infos sous les chiffres de la vie (0.3.1)
		local room = f.d.barW - VALUES_W - f.info:GetStringWidth() - 6 - (unit == "player" and 50 or 0)
		if f.name:GetStringWidth() > room then f.name:SetWidth(math.max(40, room)) end
	elseif f.name:GetStringWidth() > f.d.barW then
		f.name:SetWidth(f.d.barW)
	end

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

local function interp()
	local E = _G.Enum
	return E and E.StatusBarInterpolation and E.StatusBarInterpolation.ExponentialEaseOut
end

-- instant : nouvelle unité (pas de dégâts récents à montrer)
local function updateHealth(f, instant)
	local unit = f.unit
	if not _G.UnitExists(unit) then return end
	local hp, hpMax = call(_G.UnitHealth, unit), call(_G.UnitHealthMax, unit)
	if isDead(unit) then
		f.health:SetValue(0)
		f.recent:SetValue(0)
		f.cur:SetText(call(_G.UnitIsGhost, unit) == true and L.UF_GHOST or L.UF_DEAD)
		f.cur:SetTextColor(T:RGB("text3"))
		f.max:SetText("")
		return
	end
	if hpMax ~= nil then
		f.health:SetMinMaxValues(0, hpMax)
		f.recent:SetMinMaxValues(0, hpMax)
	end
	if hp ~= nil then
		f.health:SetValue(hp)
		-- dégâts récents : la barre claire, sous la vie, la rejoint un instant plus tard en glissant
		local mode = interp()
		if instant or not (S().recent and mode) then
			f.recent:SetValue(hp)
		else
			local gen = f.gen
			_G.C_Timer.After(RECENT_DELAY, function()
				if f.gen == gen then pcall(f.recent.SetValue, f.recent, hp, mode) end
			end)
		end
	end
	f.health.tex:SetVertexColor(healthRGB(unit, f.color or "text", hp, hpMax))
	if not f.d.full then return end

	local numbers = S().numbers
	if numbers == "percent" then
		f.cur:SetFormattedText("%d %%", healthPercent(unit, hp, hpMax))
		f.max:SetText("")
	elseif numbers == "both" then
		f.cur:SetText(Logic.Number(hp))
		f.max:SetFormattedText(" / %s  ·  %d %%", Logic.Number(hpMax), healthPercent(unit, hp, hpMax))
	else
		f.cur:SetText(Logic.Number(hp))
		f.max:SetFormattedText(" / %s", Logic.Number(hpMax))
	end
	pcall(f.cur.SetTextColor, f.cur, healthRGB(unit, "text", hp, hpMax)) -- chiffre en rouge adouci sous 25 %
end

local function updatePower(f)
	local unit = f.unit
	if not _G.UnitExists(unit) then return end
	local pType = call(_G.UnitPowerType, unit)
	local p, pMax = call(_G.UnitPower, unit), call(_G.UnitPowerMax, unit)
	if pMax ~= nil then f.power:SetMinMaxValues(0, pMax) end
	if p ~= nil then f.power:SetValue(p) end
	f.power.tex:SetVertexColor(T:RGB(Logic.PowerColor(pType)))
	if f.mana:IsShown() then
		local m, mMax = call(_G.UnitPower, unit, 0), call(_G.UnitPowerMax, unit, 0)
		if mMax ~= nil then f.mana:SetMinMaxValues(0, mMax) end
		if m ~= nil then f.mana:SetValue(m) end
	end
end

local function updateCombo(f)
	if not f.pips[1]:IsShown() then return end
	local n = call(_G.GetComboPoints, "player", "target") or 0
	if Logic.IsSecret(n) then n = 0 end
	for i, p in ipairs(f.pips) do
		p:SetColorTexture(T:RGB(i <= n and "combo" or "line"))
	end
end

-- Joueur : point « en combat », mot « repos ».
local function updateStatus(f)
	if f.unit ~= "player" or not f.d.full then return end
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
	f.gen = f.gen + 1
	updateIdentity(f)
	layout(f)
	updatePower(f)
	updateHealth(f, true)
	updateCombo(f)
	updateStatus(f)
end
updateAllRef = updateAll

-- Réglage changé : tous les cadres, aperçu compris.
local function refreshAll()
	for _, f in ipairs(all) do
		layout(f)
		updateAll(f)
	end
end

---------------------------------------------------------------------------
-- Cadres du jeu : rangés dans un cadre invisible, rendus tels quels.
---------------------------------------------------------------------------
local hidden
local GAME = { "PlayerFrame", "TargetFrame", "ComboFrame", "PetFrame", "TargetFrameToT" }
local saved = {} -- [nom] = parent d'avant

local function hideGame()
	hidden = hidden or CreateFrame("Frame")
	hidden:Hide()
	for _, name in ipairs(GAME) do
		local g = _G[name]
		if g and not saved[name] then
			saved[name] = g:GetParent() or UIParent
			g:SetParent(hidden)
		end
	end
end

local function showGame()
	for i = #GAME, 1, -1 do
		local name = GAME[i]
		local g = _G[name]
		if g and saved[name] then g:SetParent(saved[name]) end
		saved[name] = nil
	end
end

---------------------------------------------------------------------------
-- Évènements
---------------------------------------------------------------------------
-- (pas « f:IsShown() » : le cadre de la cible est montré par le jeu un instant après le changement de cible)
local function forUnit(unit, fn)
	if not (el.on and _G.UnitExists(unit)) then return end
	for _, f in ipairs(all) do
		if f.unit == unit then fn(f) end
	end
end

local UNIT_EVENTS = {
	UNIT_HEALTH = function(f) updateHealth(f) end,
	UNIT_MAXHEALTH = function(f) updateHealth(f) end,
	UNIT_POWER_FREQUENT = function(f)
		updatePower(f)
		updateCombo(f)
	end,
	UNIT_MAXPOWER = updatePower,
	UNIT_DISPLAYPOWER = updateAll, -- forme du druide : ressource, mana, points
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

-- Cible de la cible : le jeu ne prévient pas quand elle change ; relue 5 fois par seconde.
local poller
local function startPoll()
	poller = poller or CreateFrame("Frame")
	poller.t = 0
	poller:SetScript("OnUpdate", function(self, elapsed)
		self.t = self.t + elapsed
		if self.t < 0.2 then return end
		self.t = 0
		local f = frames.targettarget
		if not (f and _G.UnitExists("targettarget")) then return end
		local name = call(_G.GetUnitName, "targettarget", true) or call(_G.UnitName, "targettarget")
		if name ~= f.lastName then
			updateAll(f)
		else
			updatePower(f)
			updateHealth(f, true)
		end
	end)
end

local function register()
	for event, fn in pairs(UNIT_EVENTS) do
		on(event, function(unit)
			if unit == "player" or unit == "target" or unit == "pet" then forUnit(unit, fn) end
			if unit == "player" and (event == "UNIT_POWER_FREQUENT" or event == "UNIT_DISPLAYPOWER") then
				forUnit("target", updateCombo) -- points de combo posés sur la cible
			end
		end)
	end
	on("UNIT_PET", function(unit)
		if unit == "player" then forUnit("pet", updateAll) end
	end)
	on("PLAYER_TARGET_CHANGED", function()
		forUnit("target", updateAll)
		forUnit("player", updateCombo)
		forUnit("targettarget", updateAll)
	end)
	on("PLAYER_ENTERING_WORLD", refreshAll)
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
	startPoll()
end

---------------------------------------------------------------------------
-- Rubrique « Cadres d'unité » (docs/maquette-ui-cadres-reglages.png) : réglages à gauche, aperçu à droite (ton
-- propre cadre, en direct)
---------------------------------------------------------------------------
local LEFT_W = 450
local SLIDER_W = 150

local function buildPage(frame)
	local s = S()
	local controls = {}
	local rows = Widgets:Rows(frame, LEFT_W)
	local function set(key)
		return function(v)
			s[key] = v
			refreshAll()
		end
	end

	-- Barres
	rows:Section(L.UF_SEC_BARS)
	controls.trackAlpha = Widgets:Slider(frame, {
		min = 0, max = 100, step = 5, width = SLIDER_W, value = s.trackAlpha,
		format = function(v) return L.UF_PERCENT:format(v) end,
		onChange = set("trackAlpha"),
	})
	rows:Row(L.UF_TRACK, L.UF_TRACK_DESC, controls.trackAlpha)

	-- Points de combo
	rows:Gap()
	rows:Section(L.UF_SEC_COMBO)
	controls.combo = Widgets:Choice(frame, {
		{ "player", L.UF_COMBO_PLAYER }, { "target", L.UF_COMBO_TARGET }, { "both", L.UF_BOTH },
	}, set("combo"))
	rows:Row(L.UF_COMBO, nil, controls.combo)
	controls.druidMana = Widgets:Switch(frame, set("druidMana"))
	rows:Row(L.UF_DRUID_MANA, L.UF_DRUID_MANA_DESC, controls.druidMana)

	-- En plus
	rows:Gap()
	rows:Section(L.UF_SEC_MORE)
	controls.numbers = Widgets:Choice(frame, {
		{ "values", L.UF_NUMBERS_VALUES }, { "percent", L.UF_NUMBERS_PERCENT }, { "both", L.UF_BOTH },
	}, set("numbers"))
	rows:Row(L.UF_NUMBERS, nil, controls.numbers)
	controls.recent = Widgets:Switch(frame, set("recent"))
	rows:Row(L.UF_RECENT, L.UF_RECENT_DESC, controls.recent)
	controls.threshold = Widgets:Slider(frame, {
		min = 0, max = 50, step = 5, width = SLIDER_W, value = s.threshold,
		format = function(v) return L.UF_PERCENT:format(v) end,
		onChange = set("threshold"),
	})
	rows:Row(L.UF_THRESHOLD, L.UF_THRESHOLD_DESC, controls.threshold)

	-- Aperçu : ton propre cadre, à droite
	local px = LEFT_W + 30
	local label = Widgets:Label(frame, L.UF_PREVIEW)
	label:SetPoint("TOPLEFT", px, 0)
	local box = CreateFrame("Frame", nil, frame)
	box:SetPoint("TOPLEFT", px, -18)
	box:SetPoint("TOPRIGHT", 0, -18)
	box:SetHeight(84)
	local bg = box:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(box, "line2")
	local holder = CreateFrame("Frame", nil, box)
	holder:SetSize(BIG_W, BIG_H)
	holder:SetScale(0.8)
	holder:SetPoint("CENTER")
	local preview = build("player", false, nil, BIG, holder)
	preview:SetAllPoints()
	frame.preview, frame.controls = preview, controls
end

local function showPage(frame)
	local s, c = S(), frame.controls
	c.trackAlpha:SetValue(s.trackAlpha)
	c.combo:SetValue(s.combo)
	c.druidMana:SetChecked(s.druidMana)
	c.numbers:SetValue(s.numbers)
	c.recent:SetChecked(s.recent)
	c.threshold:SetValue(s.threshold)
	layout(frame.preview)
	updateAll(frame.preview)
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
	settings = {
		pos = {},
		trackAlpha = 78,  -- fond des barres, en %
		combo = "player", -- points de combo : player, target, both
		druidMana = true, -- mana du druide en forme, fine ligne sous l'énergie ou la rage
		numbers = "values", -- chiffres : values (2 480 / 2 900), percent (85 %), both
		recent = true,    -- dégâts récents
		threshold = 20,   -- seuil sur la barre de la cible, en % (0 : pas de trait)
	},
	page = { build = buildPage, onShow = showPage },
	Enable = function()
		if not frames.player then
			frames.player = build("player", false, "HydreUIPlayerFrame", BIG)
			frames.target = build("target", true, "HydreUITargetFrame", BIG)
			frames.targettarget = build("targettarget", true, "HydreUITargetTargetFrame", SMALL)
			frames.pet = build("pet", false, "HydreUIPetFrame", SMALL)
		end
		for _, f in pairs(frames) do place(f) end
		hideGame()
		frames.player:Show()
		_G.RegisterUnitWatch(frames.target) -- montrés par le jeu quand l'unité existe, même en combat
		_G.RegisterUnitWatch(frames.targettarget)
		_G.RegisterUnitWatch(frames.pet)
		register()
		refreshAll()
	end,
	Disable = function()
		for _, unit in ipairs({ "target", "targettarget", "pet" }) do
			local f = frames[unit]
			if f then
				_G.UnregisterUnitWatch(f)
				f:Hide()
			end
		end
		if frames.player then frames.player:Hide() end
		if poller then poller:SetScript("OnUpdate", nil) end
		showGame()
	end,
})
