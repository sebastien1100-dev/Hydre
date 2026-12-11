-- HydreUI · Plaques de nom (docs/maquette-ui-plaques.png, validée le 10/12/2026). Étape 1 : les ennemis. Barre de
-- vie fine dans une case sombre au liseré gris fin (la menace le colore), nom au-dessus avec le niveau en gris devant
-- et le rang (élite, rare, boss) en icône, pourcentage à droite, marque de raid après ; cible plus grande ; monstre de
-- ta quête : couleur de quête et avancement à gauche ; incantation dessous ; tes affaiblissements au-dessus du nom.
-- Idées reprises de CœurUI (module Plaques de nom, projet du joueur), simplifiées ; ses pièges évités :
-- * les plaques du jeu restent en place (le jeu les crée, les place, les rend cliquables) : la nôtre est posée
--   dessus, celle du jeu rendue invisible (et gardée invisible : le jeu remet son opacité) ;
-- * tes affaiblissements : en combat, aucun effet n'est lisible ; c'est donc le jeu qui les dessine, dans un
--   conteneur d'effets à nous (comme l'élément « Buffs et débuffs ») ;
-- * valeurs secrètes (vie, pourcentage, temps d'incantation en combat) : passées telles quelles aux barres et aux
--   textes, jamais calculées ; ce qui est caché est laissé de côté ;
-- * monstre de quête : lu dans l'infobulle du monstre, cachée en combat : on garde ce qu'on savait ;
-- * ta propre plaque et les plaques interdites aux addons (amies en donjon et en raid) : celles du jeu.
-- Étape 2 : les amis, le nom seul (couleur de classe ou vert adouci), barre très fine quand l'allié est blessé.
-- Étape 3 (docs/maquette-ui-plaques-3.png) : points de combo sous la cible, autres plaques estompées, rôle de menace
-- réglé, placement (réglages du jeu, changés seulement quand le joueur les règle ici), plaques des PNJ amis.
-- Couper l'élément demande un /reload.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local NL = UI.NameplatesLogic

local CreateFrame = _G.CreateFrame

local el
local function S() return el:Settings() end

local issecret = _G.issecretvalue or function() return false end
local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if ok then return a, b, c end
end
-- comme call, une valeur secrète devenant nil (jamais comparée ni utilisée comme clé)
local function plain(fn, ...)
	local a, b, c = call(fn, ...)
	if issecret(a) then a = nil end
	if issecret(b) then b = nil end
	if issecret(c) then c = nil end
	return a, b, c
end

local function getCVar(name)
	local C = _G.C_CVar
	local v = call(C and C.GetCVar or _G.GetCVar, name)
	if not issecret(v) then return v end
end

local CAST_KEEP = 0.6   -- interrompue : la barre reste un instant en rouge
local QUEST_COLORS = { "daily", "gain", "energy", "rage", "SHAMAN" }

local plates = {}       -- [jeton de l'unité, « nameplate3 »] = notre plaque
local hookedAlpha = {}  -- cadres du jeu dont l'opacité est tenue

---------------------------------------------------------------------------
-- Pièces
---------------------------------------------------------------------------
local function edges(frame)
	local list = {}
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local t = frame:CreateTexture(nil, "BORDER")
		if side == "TOP" or side == "BOTTOM" then
			t:SetHeight(1)
			t:SetPoint(side .. "LEFT", -1, side == "TOP" and 1 or -1)
			t:SetPoint(side .. "RIGHT", 1, side == "TOP" and 1 or -1)
		else
			t:SetWidth(1)
			t:SetPoint("TOP" .. side, side == "LEFT" and -1 or 1, 1)
			t:SetPoint("BOTTOM" .. side, side == "LEFT" and -1 or 1, -1)
		end
		t:SetColorTexture(1, 1, 1)
		list[#list + 1] = t
	end
	return list
end

local function paintEdges(list, colorName)
	local r, g, b = T:RGB(colorName)
	for _, t in ipairs(list) do t:SetVertexColor(r, g, b) end
end

-- Case sombre et barre dedans (1 px de retrait), liseré autour
local function makeBar(parent)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetStatusBarTexture(T.tex.plain)
	bar.tex = bar:GetStatusBarTexture()
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(1)
	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetAllPoints()
	bar.bg:SetColorTexture(T:RGB("track"))
	bar.edges = edges(bar)
	paintEdges(bar.edges, "line2")
	return bar
end

local function text(parent, color)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetWordWrap(false)
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.9)
	T:SetFontSize(fs, "text", 10)
	fs:SetTextColor(T:RGB(color or "text"))
	return fs
end

local function createPlate(base)
	local p = CreateFrame("Frame", nil, base)
	p:SetPoint("CENTER")
	p:EnableMouse(false)
	-- le jeu estompe les plaques (hors cible, au loin) : couleurs voilées, celle des quêtes surtout ; la nôtre reste
	-- pleine (demande du joueur)
	if p.SetIgnoreParentAlpha then p:SetIgnoreParentAlpha(true) end
	p.health = makeBar(p)
	p.health:SetAllPoints()
	p.name = text(p)
	p.name:SetPoint("BOTTOM", p, "TOP", 0, 4)
	p.level = text(p, "text2")
	p.level:SetPoint("RIGHT", p.name, "LEFT", -4, 0)
	p.rank = p:CreateTexture(nil, "OVERLAY")
	p.rank:SetPoint("RIGHT", p.level, "LEFT", -3, 0)
	p.rank:Hide()
	p.pct = text(p, "text2")
	p.pct:SetPoint("LEFT", p, "RIGHT", 5, 0)
	p.quest = text(p)
	p.quest:SetPoint("RIGHT", p, "LEFT", -5, 0)
	p.title = text(p, "text2") -- fonction d'un PNJ ami, sous son nom (et sa barre)
	p.title:SetPoint("TOP", p, "BOTTOM", 0, -2)
	p.title:Hide()
	p.raid = p:CreateTexture(nil, "OVERLAY")
	p.raid:SetTexture(T.tex.raidMarks)
	p.raid:Hide()
	-- incantation : barre sous la vie, nom du sort et temps dessous
	local c = CreateFrame("Frame", nil, p)
	c.bar = makeBar(c)
	c.bar:SetAllPoints()
	c.name = text(c, "text2")
	c.name:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -3)
	c.shield = text(c, "text3")
	c.shield:SetPoint("LEFT", c.name, "RIGHT", 6, 0)
	c.shield:SetText(L.UF_CAST_SHIELD)
	c.time = text(c, "text2")
	c.time:SetPoint("TOPRIGHT", c, "BOTTOMRIGHT", 0, -3)
	c.gen = 0
	c:Hide()
	p.cast = c
	-- points de combo (étape 3) : sous la vie de ta cible, l'incantation passe dessous
	p.pips = CreateFrame("Frame", nil, p)
	p.pips:SetPoint("TOPLEFT", p, "BOTTOMLEFT", 0, -3)
	p.pips:SetPoint("TOPRIGHT", p, "BOTTOMRIGHT", 0, -3)
	for i = 1, 5 do
		p.pips[i] = p.pips:CreateTexture(nil, "ARTWORK")
	end
	p.pips:Hide()
	return p
end

-- Taille et polices (réglages) ; la cible est plus grande
local function layoutPlate(p)
	local s = S()
	for _, t in ipairs(p.health.edges) do t:SetShown(not p.friend) end
	if p.friend then
		-- plaque amie (étape 2) : le nom seul ; barre très fine dessous quand l'allié est blessé
		p:SetSize(s.fWidth, s.fHeight)
		T:SetFontSize(p.name, "text", s.fNameSize, nil, "OUTLINE")
		T:SetFontSize(p.title, "text", math.max(7, s.fNameSize - 2), nil, "OUTLINE")
		local mark = s.fNameSize + 4
		p.raid:SetSize(mark, mark)
		p.raid:ClearAllPoints()
		p.raid:SetPoint("LEFT", p.name, "RIGHT", 4, 0)
		for _, r in ipairs({ p.level, p.rank, p.pct, p.quest, p.pips }) do r:Hide() end
		return
	end
	p.title:Hide()
	p.health.bg:SetColorTexture(T:RGB("track"))
	p.health.bg:SetVertexColor(1, 1, 1, 1)
	p.health:Show()
	p:SetSize(s.width, s.height)
	local ns = s.nameSize
	local small = math.max(7, ns - 2)
	T:SetFontSize(p.name, "text", ns, nil, "OUTLINE")
	T:SetFontSize(p.level, "text", small, nil, "OUTLINE")
	T:SetFontSize(p.pct, "text", small, nil, "OUTLINE")
	T:SetFontSize(p.quest, "text", small, nil, "OUTLINE")
	p.rank:SetSize(small + 2, small + 2)
	local mark = ns + 4
	p.raid:SetSize(mark, mark)
	p.raid:ClearAllPoints()
	p.raid:SetPoint("LEFT", p, "RIGHT", s.levelPct and (small * 3 + 8) or 5, 0)
	local pips = p.pips
	local ph = math.max(2, math.floor(s.height * 0.4 + 0.5))
	pips:SetHeight(ph)
	local gap = 2
	local pw = (s.width - gap * 4) / 5
	for i = 1, 5 do
		pips[i]:ClearAllPoints()
		pips[i]:SetPoint("LEFT", pips, "LEFT", (i - 1) * (pw + gap), 0)
		pips[i]:SetSize(pw, ph)
	end
	local c = p.cast
	c:SetHeight(math.max(3, math.floor(s.height * 0.6 + 0.5)))
	for _, fs in ipairs({ c.name, c.time }) do T:SetFontSize(fs, "text", small, nil, "OUTLINE") end
	T:SetFontSize(c.shield, "text", math.max(7, small - 1), nil, "OUTLINE")
end

---------------------------------------------------------------------------
-- Plaque du jeu invisible (elle reste en place, cliquable)
---------------------------------------------------------------------------
local function hideGame(base, hide)
	local uf = base.UnitFrame
	if not uf then return end
	uf.hydreHidden = hide
	if not hookedAlpha[uf] then
		hookedAlpha[uf] = true
		_G.hooksecurefunc(uf, "SetAlpha", function(self, a)
			if self.hydreHidden and a ~= 0 then self:SetAlpha(0) end
		end)
	end
	uf:SetAlpha(hide and 0 or 1)
end

---------------------------------------------------------------------------
-- Mise à jour
---------------------------------------------------------------------------
local function isTank()
	local role = S().role
	if role == "tank" then return true elseif role == "other" then return false end
	if plain(_G.UnitGroupRolesAssigned, "player") == "TANK" then return true end
	local spec = plain(_G.GetSpecialization)
	return spec ~= nil and plain(_G.GetSpecializationRole, spec) == "TANK"
end

local function colorOf(p)
	local unit = p.unit
	local _, classFile = plain(_G.UnitClass, unit)
	return NL.Color(plain(_G.UnitIsPlayer, unit), classFile, plain(_G.UnitReaction, unit, "player"),
		plain(_G.UnitIsTapDenied, unit), S().quest and p.isQuest, S().questColor)
end

-- Allié blessé : couleur pleine sous 100 % de vie, transparente à 100 % ; c'est le jeu qui calcule (vie secrète en
-- combat : aucune comparaison possible), par une courbe en escalier sur le pourcentage de vie
local woundCurves = {}
local function woundCurve(name)
	if woundCurves[name] ~= nil then return woundCurves[name] or nil end
	local CU, CreateColor, E = _G.C_CurveUtil, _G.CreateColor, _G.Enum
	local ok, c = pcall(function()
		local curve = CU.CreateColorCurve()
		if curve.SetType and E and E.LuaCurveType and E.LuaCurveType.Step then curve:SetType(E.LuaCurveType.Step) end
		local r, g, b = T:RGB(name)
		curve:AddPoint(0, CreateColor(r, g, b, 1))
		curve:AddPoint(1, CreateColor(r, g, b, 0))
		return curve
	end)
	woundCurves[name] = ok and c or false
	return ok and c or nil
end

-- Texture teintée de la couleur name, montrée seulement si l'allié est blessé ; false : rien de possible
local function paintWound(tex, name, unit, hp, mx)
	local curve = woundCurve(name)
	if curve then
		local ok, col = pcall(_G.UnitHealthPercent, unit, true, curve)
		if ok and col then
			local ok2, r, g, b, a = pcall(col.GetRGBA, col)
			if ok2 and pcall(tex.SetVertexColor, tex, r, g, b, a) then return true end
		end
	end
	if hp ~= nil and mx ~= nil and not issecret(hp) and not issecret(mx) then
		local r, g, b = T:RGB(name)
		tex:SetVertexColor(r, g, b, hp < mx and 1 or 0)
		return true
	end
	return false
end

local function friendColor(unit)
	local _, classFile = plain(_G.UnitClass, unit)
	if plain(_G.UnitIsPlayer, unit) and classFile and T.classColors[classFile] then return classFile end
	return "gain"
end

local function updateHealth(p)
	local unit = p.unit
	local mx = call(_G.UnitHealthMax, unit)
	if mx ~= nil then p.health:SetMinMaxValues(0, mx) end
	local hp = call(_G.UnitHealth, unit)
	if hp ~= nil then p.health:SetValue(hp) end
	if p.friend then
		local shown = S().fWounded and true or false
		if shown then
			p.health.bg:SetColorTexture(1, 1, 1)
			shown = paintWound(p.health.tex, friendColor(unit), unit, hp, mx)
				and paintWound(p.health.bg, "track", unit, hp, mx)
		end
		p.health:SetShown(shown)
		return
	end
	if S().levelPct then
		local CC = _G.CurveConstants
		local pct = CC and CC.ScaleTo100 and call(_G.UnitHealthPercent, unit, true, CC.ScaleTo100)
		if pct ~= nil then
			if not pcall(p.pct.SetFormattedText, p.pct, "%d %%", pct) then p.pct:SetText("") end
		else
			p.pct:SetText("")
		end
	end
	p.pct:SetShown(S().levelPct and true or false)
end

local function updateColor(p)
	if p.friend then return end
	-- opacité remise à 1 : une plaque amie réutilisée pour un ennemi garde sinon sa barre transparente (pleine vie)
	local r, g, b = T:RGB(colorOf(p))
	p.health.tex:SetVertexColor(r, g, b, 1)
	local q = S().quest and p.isQuest
	p.quest:SetShown(q and true or false)
	if q then
		p.quest:SetText(p.questRest or "")
		p.quest:SetTextColor(T:RGB(S().questColor or "daily"))
	end
end

local function updateThreat(p)
	if p.friend then return end
	local col
	if S().threat then
		local status = plain(_G.UnitThreatSituation, "player", p.unit)
		col = NL.Threat(status, isTank(), plain(_G.UnitAffectingCombat, p.unit))
	end
	paintEdges(p.health.edges, col or "line2")
end

local function updateRaid(p)
	local ok, mi = pcall(_G.GetRaidTargetIndex, p.unit)
	local shown = ok and mi ~= nil and (issecret(mi) or type(mi) == "number")
	if shown then shown = pcall(p.raid.SetSpriteSheetCell, p.raid, mi, 4, 4) end
	p.raid:SetShown(shown and true or false)
end

-- Points de combo sur la plaque de ta cible ennemie (voleur, druide en félin) ; l'incantation passe dessous
local function playerCombo()
	local _, classFile = plain(_G.UnitClass, "player")
	return UI.UnitFramesLogic.HasCombo(classFile, plain(_G.UnitPowerType, "player"))
end

local function updateCombo(p)
	local shown = not p.friend and S().combo and plain(_G.UnitIsUnit, p.unit, "target") and playerCombo()
	p.pips:SetShown(shown and true or false)
	local c = p.cast
	c:ClearAllPoints()
	local anchor = shown and p.pips or p
	c:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, shown and -3 or -4)
	c:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, shown and -3 or -4)
	if not shown then return end
	local n = plain(_G.GetComboPoints, "player", "target") or 0
	for i = 1, 5 do p.pips[i]:SetColorTexture(T:RGB(i <= n and "combo" or "line2")) end
end

local function updateTarget(p)
	local isTarget = not p.friend and plain(_G.UnitIsUnit, p.unit, "target")
	p:SetScale(isTarget and S().target / 100 or 1)
	p:SetFrameLevel(isTarget and 20 or 10)
	-- les autres plaques ennemies estompées quand tu as une cible
	local fade = not p.friend and not isTarget and S().fade and plain(_G.UnitExists, "target")
	p:SetAlpha(fade and S().fadeAlpha / 100 or 1)
	updateCombo(p)
end

-- Monstre de quête : l'infobulle du monstre (objectifs pas finis de tes quêtes) ; cachée (en combat) : on garde
local LINE_TYPES = _G.Enum and _G.Enum.TooltipDataLineType
local function updateQuest(p)
	if p.friend or not S().quest then
		p.isQuest = false
		return
	end
	local TI = _G.C_TooltipInfo
	if not (TI and TI.GetUnit and LINE_TYPES and LINE_TYPES.QuestObjective) then return end
	local ok, data = pcall(TI.GetUnit, p.unit)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return end
	for _, line in ipairs(data.lines) do
		if issecret(line.leftText) or issecret(rawget(line, "completed")) or issecret(line.type) then return end
	end
	p.isQuest, p.questRest = NL.Quest(data.lines, LINE_TYPES.QuestObjective, LINE_TYPES.QuestPlayer,
		plain(_G.UnitName, "player"))
end

local function updateName(p)
	local unit = p.unit
	local name, extra = call(_G.UnitName, unit)
	if name ~= nil and not issecret(name) and type(extra) == "string" and not issecret(extra) and extra ~= ""
		and not name:find(extra, 1, true) then
		name = name .. " " .. extra -- nom en deux parties (« Prénom Nom »)
	end
	p.name:SetText(name or "")
	if p.friend then -- nom seul, couleur de classe (joueur) ou vert adouci (PNJ)
		p.name:SetTextColor(T:RGB(friendColor(unit)))
		-- fonction du PNJ, lue dans son infobulle (cachée en combat : on garde ce qu'on savait)
		if not S().fTitle or plain(_G.UnitIsPlayer, unit) then
			p.title:Hide()
			return
		end
		local TI = _G.C_TooltipInfo
		local ok, data = pcall(TI and TI.GetUnit, unit)
		if ok and type(data) == "table" and type(data.lines) == "table" then
			local readable = true
			for i = 1, math.min(2, #data.lines) do
				if issecret(data.lines[i].leftText) then readable = false end
			end
			if readable then
				local title = NL.Title(data.lines)
				p.title:SetText(title and ("<" .. title .. ">") or "")
				p.title:SetShown(title ~= nil)
			end
		end
		return
	end
	p.name:SetTextColor(T:RGB("text"))
	local s = S()
	local lvl = s.levelPct and NL.Level(plain(_G.UnitLevel, unit)) or nil
	p.level:SetText(lvl or "")
	p.level:SetShown(lvl ~= nil)
	local key, color = UI.UnitFramesLogic.Rank(plain(_G.UnitClassification, unit))
	if key and T.tex[key] then
		p.rank:SetTexture(T.tex[key])
		p.rank:SetVertexColor(T:RGB(color))
		p.rank:ClearAllPoints()
		if lvl then p.rank:SetPoint("RIGHT", p.level, "LEFT", -3, 0) else p.rank:SetPoint("RIGHT", p.name, "LEFT", -4, 0) end
		p.rank:Show()
	else
		p.rank:Hide()
	end
end

---------------------------------------------------------------------------
-- Incantation (comme les cadres d'unité : bornes en ms, valeur de l'heure ; valeurs secrètes passées telles quelles)
---------------------------------------------------------------------------
local live = {}          -- barres d'incantation en cours (une seule minuterie pour toutes)
local ticker

local function hideCast(c)
	c.live = false
	c.gen = c.gen + 1
	live[c] = nil
	c:Hide()
end

local function paintCast(c, colorName, channel)
	local r, g, b = T:RGB(colorName)
	if c.bar.SetReverseFill then c.bar:SetReverseFill(channel and true or false) end
	if channel then -- canalisation : elle se vide (fond coloré, partie passée sombre)
		c.bar.bg:SetColorTexture(r, g, b)
		c.bar.tex:SetVertexColor(T:RGB("track"))
	else
		c.bar.bg:SetColorTexture(T:RGB("track"))
		c.bar.tex:SetVertexColor(r, g, b)
	end
end

local function castTick()
	local now = _G.GetTime() * 1000
	for c in pairs(live) do
		c.bar:SetValue(now)
		if c.endMS and not issecret(c.endMS) then
			local left = (c.endMS - now) / 1000
			if left < -1 then
				hideCast(c) -- sans évènement de fin (rare)
			else
				c.time:SetText(UI.UnitFramesLogic.CastTime(left, _G.GetLocale and _G.GetLocale() == "frFR"))
			end
		end
	end
	if not next(live) then ticker:Hide() end
end

local function readCast(unit)
	local ok, name, _, _, startMS, endMS, _, _, shield = pcall(_G.UnitCastingInfo, unit)
	if ok and (issecret(name) or name ~= nil) then return name, startMS, endMS, shield, false end
	local ok2, name2, _, _, start2, end2, _, shield2 = pcall(_G.UnitChannelInfo, unit)
	if ok2 and (issecret(name2) or name2 ~= nil) then return name2, start2, end2, shield2, true end
	return nil
end

local function startCast(p)
	local c = p.cast
	if p.friend or not S().cast then return hideCast(c) end
	local name, startMS, endMS, shield, channel = readCast(p.unit)
	if not (issecret(name) or name ~= nil) then return hideCast(c) end
	if issecret(shield) then shield = false end -- inconnu en combat : comme un sort interruptible
	paintCast(c, shield and "label" or "gold", channel)
	c.shield:SetShown(shield and true or false)
	c.name:SetText(name)
	c.time:SetText("")
	if startMS ~= nil and endMS ~= nil then
		c.bar:SetMinMaxValues(startMS, endMS)
		c.endMS = endMS
		c.live = true
		c.gen = c.gen + 1
		live[c] = true
		ticker:Show()
		castTick()
	else
		c.bar:SetMinMaxValues(0, 1)
		c.bar:SetValue(1)
	end
	c:Show()
end

local function stopCast(p, interrupted)
	local c = p.cast
	if not c:IsShown() then return end
	if not interrupted then return hideCast(c) end
	c.live = false
	live[c] = nil
	paintCast(c, "loss", false)
	c.bar:SetMinMaxValues(0, 1)
	c.bar:SetValue(1)
	c.name:SetText(L.UF_CAST_INTERRUPTED)
	c.time:SetText("")
	c.shield:Hide()
	c.gen = c.gen + 1
	local gen = c.gen
	_G.C_Timer.After(CAST_KEEP, function()
		if c.gen == gen then hideCast(c) end
	end)
end

---------------------------------------------------------------------------
-- Tes affaiblissements : un conteneur d'effets du jeu par plaque (comme l'élément « Buffs et débuffs » : le jeu y
-- dessine les effets, même en combat), au-dessus du nom ; carrés au liseré de leur type, durée au milieu de l'icône
-- (demande du joueur : dessous, elle tombait sur le niveau). Les icônes de la plaque du jeu restent invisibles avec
-- elle (leur taille ne se laissait pas régler).
---------------------------------------------------------------------------
local AURA_GAP = 3
local formatter
local function durationFormatter()
	if formatter ~= nil then return formatter or nil end
	formatter = false
	local SU, E = _G.C_StringUtil, _G.Enum
	if SU and SU.CreateNumericRuleFormatter and E and E.NumericRuleFormatRounding then
		local up = E.NumericRuleFormatRounding.Up
		local ok, f = pcall(SU.CreateNumericRuleFormatter)
		if ok and f and pcall(f.SetBreakpoints, f, {
			{ threshold = 0, format = "%d", step = 1, rounding = up },
			{ threshold = 60, format = UI.AurasLogic.MIN_SHORT, step = 60, rounding = up, components = { { div = 60 } } },
			{ threshold = 3600, format = UI.AurasLogic.HOUR_SHORT, step = 3600, rounding = up,
				components = { { div = 3600 } } },
		}) then
			formatter = f
		end
	end
	return formatter or nil
end

-- Un bouton, préparé à sa création (ensuite, plus rien n'est accepté en combat)
local function auraButton(size)
	return function(button)
		button:SetSize(size, size)
		local edge = button:CreateTexture(nil, "BACKGROUND")
		edge:SetAllPoints()
		edge:SetColorTexture(T:RGB("label"))
		local typed = button:CreateTexture(nil, "BORDER") -- couleur du type, posée par le jeu
		typed:SetAllPoints()
		typed:SetColorTexture(1, 1, 1)
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", 1, -1)
		icon:SetPoint("BOTTOMRIGHT", -1, 1)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		local veil = button:CreateTexture(nil, "ARTWORK", nil, 1) -- voile : la durée se lit mieux sur l'image
		veil:SetAllPoints(icon)
		veil:SetColorTexture(0, 0, 0, 0.4)
		local dur = button:CreateFontString(nil, "OVERLAY")
		T:SetFontSize(dur, "unitInfo", UI.AurasLogic.InsideSize(math.floor(size * 0.6), size), nil, "THICKOUTLINE")
		dur:SetTextColor(T:RGB("white"))
		-- toute la case de l'icône, texte centré dans les deux sens (bien au milieu, quelle que soit sa largeur)
		dur:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
		dur:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 0)
		dur:SetJustifyH("CENTER")
		dur:SetJustifyV("MIDDLE")
		dur:SetWordWrap(false)
		local count = button:CreateFontString(nil, "OVERLAY")
		T:SetFontSize(count, "unitValue", math.max(8, math.floor(size * 0.4 + 0.5)), nil, "OUTLINE")
		count:SetTextColor(T:RGB("white"))
		count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
		pcall(button.SetIcon, button, icon)
		pcall(button.SetApplicationCount, button, count, {})
		local opts = { textFormatter = durationFormatter() }
		if not pcall(button.SetDurationText, button, dur, opts) then pcall(button.SetDurationText, button, dur, {}) end
		if not (button.AddDispelTypeTexture and pcall(button.AddDispelTypeTexture, button, typed)) then typed:Hide() end
		if button.SetMouseClickEnabled then pcall(button.SetMouseClickEnabled, button, false) end -- le clic va à la plaque
	end
end

local function auraFilter()
	local F = _G.AuraUtil and _G.AuraUtil.AuraFilters
	return "HARMFUL|" .. ((F and F.Player) or "PLAYER")
end

-- Conteneur de la plaque, lié à son unité ; refait quand la taille, le nombre ou la largeur changent (hors combat)
local function setAuras(p)
	local s = S()
	local c = p.auras
	if p.friend or not s.auras then
		if c then c:Hide() end
		return
	end
	if c and (c.size ~= s.auraSize or c.max ~= s.auraMax or c.width ~= s.width) and not _G.InCombatLockdown() then
		pcall(c.SetUnit, c, nil)
		c:Hide()
		p.auras = nil
	end
	c = p.auras
	if not c then
		local C = _G.C_AddOns
		if C and C.IsAddOnLoaded and not C.IsAddOnLoaded("Blizzard_AuraContainer") then
			pcall(C.LoadAddOn, "Blizzard_AuraContainer")
		end
		local ok, made = pcall(CreateFrame, "AuraContainer", nil, p, "CustomAuraContainerTemplate")
		if not ok or not made then return end
		c = made
		c.size, c.max, c.width = s.auraSize, s.auraMax, s.width
		c:SetSize(1, 1)
		local function try(names, ...)
			for _, n in ipairs(names) do
				if c[n] then return pcall(c[n], c, ...) end
			end
		end
		local F = _G.AnchorUtil and _G.AnchorUtil.FlowDirection
		try({ "SetFlowLayoutAnchorPoint", "SetAuraLayoutAnchorPoint" }, "BOTTOMLEFT")
		try({ "SetFlowLayoutGrowthDirection", "SetAuraLayoutGrowthDirection" }, F and F.Right, F and F.Up)
		try({ "SetFlowLayoutMaximumLineSize", "SetAuraLayoutRowWidth" }, s.width)
		pcall(c.AddAuraGroup, c, "mine", auraFilter(), { maxFrameCount = s.auraMax,
			initializeFrame = auraButton(s.auraSize),
			layout = { elementWidth = s.auraSize, elementHeight = s.auraSize, elementSpacing = AURA_GAP,
				lineSpacing = AURA_GAP, groupSpacing = AURA_GAP, groupLineSpacing = AURA_GAP } })
		p.auras = c
	end
	c:ClearAllPoints()
	c:SetPoint("BOTTOMLEFT", p, "TOPLEFT", 0, s.nameSize + 10)
	c:Show()
	pcall(c.SetUnit, c, p.unit)
	pcall(c.UpdateAllAuras, c)
end

---------------------------------------------------------------------------
-- Plaques qui arrivent et qui partent
---------------------------------------------------------------------------
local function updateAll(p)
	updateQuest(p)
	updateName(p)
	updateColor(p)
	updateHealth(p)
	updateThreat(p)
	updateRaid(p)
	updateTarget(p)
end

local function giveBack(base)
	hideGame(base, false)
	if base.hydrePlate then base.hydrePlate:Hide() end
end

local function release(unit)
	local p = plates[unit]
	if not p then return end
	plates[unit] = nil
	hideCast(p.cast)
	if p.auras then pcall(p.auras.SetUnit, p.auras, nil) end
	p:Hide()
	p.unit = nil
end

-- Familier (ou gardien, totem) : plusieurs indices, l'un ou l'autre pouvant être caché par le jeu
local function isPet(unit)
	if plain(_G.UnitIsPlayer, unit) then return false end
	if plain(_G.UnitIsUnit, unit, "pet") or plain(_G.UnitIsOtherPlayersPet, unit)
		or plain(_G.UnitPlayerControlled, unit) or plain(_G.UnitCreatureType, unit) == "Totem"
		or plain(_G.UnitIsBattlePetCompanion, unit) then return true end -- mascotte qui suit un joueur
	local guid = plain(_G.UnitGUID, unit)
	return type(guid) == "string" and guid:find("^Pet%-") ~= nil
end

-- Plaques des familiers : la CVar du jeu est coupée quand le réglage l'est (rendue ensuite) ;
-- si elle n'existe pas sur Forever, la plaque est simplement cachée (voir attach)
-- Le nom écrit au-dessus d'un familier (« Karkol <Serviteur de ...> ») n'est pas une plaque : c'est le nom des
-- unités du jeu, réglé par ses propres CVars, coupées avec le réglage elles aussi
local PET_CVARS = {
	pets = { "nameplateShowFriendlyPets", "UnitNameFriendlyPetName", "UnitNameFriendlyGuardianName",
		"UnitNameFriendlyTotemName" },
	ePets = { "nameplateShowEnemyPets", "UnitNameEnemyPetName", "UnitNameEnemyGuardianName", "UnitNameEnemyTotemName" },
}
local function applyPetCVars()
	local s, saved = S(), UI.db.cvars[el.key]
	for key, list in pairs(PET_CVARS) do
		for _, cvar in ipairs(list) do
			if not s[key] then el:SetCVar(cvar, "0")
			elseif saved and saved[cvar] ~= nil then el:SetCVar(cvar, "1") end
		end
	end
end

-- Réglages du jeu tenus par l'élément (placement, PNJ amis) : changés seulement quand le joueur les règle ici
-- (sinon la valeur du jeu reste), rendus quand l'élément est coupé
local GAME_CVARS = { stack = "nameplateMotion", distance = "nameplateMaxDistance", showAll = "nameplateShowAll" }
local function cvarValue(key, v)
	if key == "stack" then return v == "stack" and "1" or "0" end
	if key == "showAll" then return v and "1" or "0" end
	return tostring(v)
end

local function applyGameCVars()
	local s = S()
	for key, cvar in pairs(GAME_CVARS) do
		if s[key] ~= nil and getCVar(cvar) ~= nil then el:SetCVar(cvar, cvarValue(key, s[key])) end
	end
	-- PNJ amis : leur plaque montrée (sinon le jeu écrit seulement leur nom au-dessus d'eux)
	local saved = UI.db.cvars[el.key]
	if s.friends and s.fNPC then el:SetCVar("nameplateShowFriendlyNPCs", "1")
	elseif saved and saved.nameplateShowFriendlyNPCs ~= nil then el:SetCVar("nameplateShowFriendlyNPCs", "0") end
end

local function attach(unit)
	release(unit)
	local NP = _G.C_NamePlate
	local base = NP and NP.GetNamePlateForUnit and call(NP.GetNamePlateForUnit, unit)
	if not base or (base.IsForbidden and base:IsForbidden()) then return end
	-- ta propre plaque reste celle du jeu ; les amies aussi si le réglage « Habiller » est coupé
	local enemy = plain(_G.UnitCanAttack, "player", unit) and true or false
	if plain(_G.UnitIsUnit, unit, "player") then return giveBack(base) end
	-- familier masqué : ni la plaque du jeu ni la nôtre
	if isPet(unit) and not S()[enemy and "ePets" or "pets"] then
		hideGame(base, true)
		if base.hydrePlate then base.hydrePlate:Hide() end
		return
	end
	if not enemy and not S().friends then return giveBack(base) end
	base.hydrePlate = base.hydrePlate or createPlate(base)
	local p = base.hydrePlate
	p.base, p.unit, p.friend = base, unit, not enemy
	p.isQuest, p.questRest = false, nil
	plates[unit] = p
	hideGame(base, true)
	layoutPlate(p)
	updateAll(p)
	p:Show()
	setAuras(p)
	startCast(p)
end

local function forEach(fn)
	for _, p in pairs(plates) do
		local ok, err = pcall(fn, p)
		if not ok then _G.CallErrorHandler(err) end
	end
end

local function rescan()
	local NP = _G.C_NamePlate
	if not (NP and NP.GetNamePlates) then return end
	for _, base in ipairs(call(NP.GetNamePlates) or {}) do
		local unit = base.namePlateUnitToken or (base.UnitFrame and base.UnitFrame.unit)
		if type(unit) == "string" and not issecret(unit) then attach(unit) end
	end
end

local function refreshAll()
	forEach(function(p)
		layoutPlate(p)
		updateAll(p)
		setAuras(p)
		startCast(p)
	end)
end

-- Journal de quêtes changé : les plaques relues un peu plus tard (une seule fois)
local questPending = false
local function refreshQuests()
	if questPending then return end
	questPending = true
	_G.C_Timer.After(0.3, function()
		questPending = false
		forEach(function(p)
			updateQuest(p)
			updateColor(p)
		end)
	end)
end

local function onUnit(fn)
	return function(unit)
		local p = unit and plates[unit]
		if p then
			local ok, err = pcall(fn, p)
			if not ok then _G.CallErrorHandler(err) end
		end
	end
end

local CAST_EVENTS = {
	UNIT_SPELLCAST_START = function(p) startCast(p) end,
	UNIT_SPELLCAST_DELAYED = function(p) startCast(p) end,
	UNIT_SPELLCAST_CHANNEL_START = function(p) startCast(p) end,
	UNIT_SPELLCAST_CHANNEL_UPDATE = function(p) startCast(p) end,
	UNIT_SPELLCAST_INTERRUPTIBLE = function(p) if p.cast.live then startCast(p) end end,
	UNIT_SPELLCAST_NOT_INTERRUPTIBLE = function(p) if p.cast.live then startCast(p) end end,
	UNIT_SPELLCAST_STOP = function(p) stopCast(p, false) end,
	UNIT_SPELLCAST_FAILED = function(p) stopCast(p, false) end,
	UNIT_SPELLCAST_CHANNEL_STOP = function(p) stopCast(p, false) end,
	UNIT_SPELLCAST_INTERRUPTED = function(p) stopCast(p, true) end,
}

-- Au démarrage, le jeu remet ses réglages de plaques après nous (PNJ amis coupés de nouveau, vu en jeu le
-- 11/12/2026) : réappliqués une fois le perso en jeu, et chaque fois que le jeu recoupe les PNJ amis
local function watchGameCVars()
	UI:On("PLAYER_ENTERING_WORLD", el, function()
		_G.C_Timer.After(1, applyGameCVars)
		_G.C_Timer.After(5, applyGameCVars)
	end)
	UI:On("CVAR_UPDATE", el, function(name, value)
		if name ~= "nameplateShowFriendlyNPCs" or issecret(value) then return end
		local s = S()
		if s.friends and s.fNPC and tostring(value) ~= "1" then _G.C_Timer.After(0, applyGameCVars) end
	end)
end

local function register()
	UI:On("NAME_PLATE_UNIT_ADDED", el, function(unit) attach(unit) end)
	UI:On("NAME_PLATE_UNIT_REMOVED", el, function(unit) release(unit) end)
	UI:On("PLAYER_TARGET_CHANGED", el, function() forEach(updateTarget) end)
	UI:On("RAID_TARGET_UPDATE", el, function() forEach(updateRaid) end)
	UI:On("UNIT_HEALTH", el, onUnit(updateHealth))
	UI:On("UNIT_MAXHEALTH", el, onUnit(updateHealth))
	UI:On("UNIT_NAME_UPDATE", el, onUnit(updateAll))
	UI:On("UNIT_FLAGS", el, onUnit(updateColor)) -- monstre pris ou relâché par un autre joueur
	UI:On("UNIT_FACTION", el, function(unit) if unit and plates[unit] then attach(unit) end end)
	UI:On("UNIT_THREAT_LIST_UPDATE", el, onUnit(updateThreat))
	UI:On("UNIT_THREAT_SITUATION_UPDATE", el, function() forEach(updateThreat) end)
	UI:On("PLAYER_REGEN_ENABLED", el, refreshQuests) -- infobulles de nouveau lisibles
	UI:On("QUEST_LOG_UPDATE", el, refreshQuests)
	UI:On("UNIT_QUEST_LOG_CHANGED", el, refreshQuests)
	for event, fn in pairs(CAST_EVENTS) do UI:On(event, el, onUnit(fn)) end
	local function combo(unit) if unit == "player" then forEach(updateCombo) end end
	UI:On("UNIT_POWER_FREQUENT", el, combo)
	UI:On("UNIT_DISPLAYPOWER", el, combo)
end

---------------------------------------------------------------------------
-- Rubrique de réglages : Ennemis (deux colonnes)
---------------------------------------------------------------------------
local COL_W, COL_GAP, ROW_H, GAP_ROWS, SLIDER_W = 350, 40, 44, 22, 120

local function buildEnemies(frame)
	local c = {}
	local rows = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
	local right = CreateFrame("Frame", nil, frame)
	right:SetPoint("TOPLEFT", frame, "TOPLEFT", COL_W + COL_GAP, 0)
	right:SetSize(COL_W, 10)
	local rows2 = Widgets:Rows(right, COL_W, ROW_H, GAP_ROWS)
	local function set(key)
		return function(v)
			S()[key] = v
			if key == "ePets" then
				applyPetCVars()
				rescan()
			else
				refreshAll()
			end
		end
	end
	local function slider(key, min, max, step, fmt)
		c[key] = Widgets:Slider(frame, { min = min, max = max, step = step, width = SLIDER_W, value = S()[key],
			onChange = set(key), format = fmt })
		return c[key]
	end
	local function switch(key)
		c[key] = Widgets:Switch(frame, set(key))
		return c[key]
	end
	rows:Section(L.NP_SEC_LAYOUT)
	rows:Row(L.NP_WIDTH, nil, slider("width", 60, 260, 2))
	rows:Row(L.NP_HEIGHT, nil, slider("height", 4, 24, 1))
	rows:Row(L.NP_TARGET, L.NP_TARGET_DESC, slider("target", 100, 160, 5, function(v) return v .. " %" end))
	rows:Row(L.NP_NAME_SIZE, nil, slider("nameSize", 8, 18, 1))
	rows:Gap()
	rows:Section(L.NP_SEC_AURAS)
	rows:Row(L.NP_AURAS, L.NP_AURAS_DESC, switch("auras"))
	rows:Row(L.NP_AURA_SIZE, nil, slider("auraSize", 12, 32, 1))
	rows:Row(L.NP_AURA_MAX, nil, slider("auraMax", 1, 10, 1))

	rows2:Section(L.NP_SEC_SHOW)
	rows2:Row(L.NP_LEVELPCT, L.NP_LEVELPCT_DESC, switch("levelPct"))
	rows2:Row(L.NP_CAST, L.NP_CAST_DESC, switch("cast"))
	rows2:Row(L.NP_COMBO, L.NP_COMBO_DESC, switch("combo"))
	rows2:Row(L.NP_THREAT, L.NP_THREAT_DESC, switch("threat"))
	rows2:Row(L.NP_PETS, L.NP_PETS_DESC, switch("ePets"))
	rows2:Gap()
	rows2:Section(L.NP_SEC_QUEST)
	rows2:Row(L.NP_QUEST, L.NP_QUEST_DESC, switch("quest"))
	local items = {}
	for _, key in ipairs(QUEST_COLORS) do items[#items + 1] = { key, T:Wrap(L["NP_QC_" .. key:upper()], key) } end
	c.questColor = Widgets:Dropdown(frame, 150, items, set("questColor"))
	rows2:Row(L.NP_QUEST_COLOR, nil, c.questColor)
	frame.controls = c
end

local function showEnemies(frame)
	local s, c = S(), frame.controls
	for _, key in ipairs({ "width", "height", "target", "nameSize", "auraSize", "auraMax" }) do c[key]:SetValue(s[key]) end
	for _, key in ipairs({ "auras", "levelPct", "cast", "combo", "threat", "ePets", "quest" }) do c[key]:SetChecked(s[key] and true or false) end
	c.questColor:SetValue(s.questColor)
end

-- Rubrique Général (étape 3) : placement (réglages du jeu, montrés s'ils existent), cible, menace
local function buildGeneral(frame)
	local c = {}
	local rows = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
	local right = CreateFrame("Frame", nil, frame)
	right:SetPoint("TOPLEFT", frame, "TOPLEFT", COL_W + COL_GAP, 0)
	right:SetSize(COL_W, 10)
	local rows2 = Widgets:Rows(right, COL_W, ROW_H, GAP_ROWS)
	local function set(key)
		return function(v)
			S()[key] = v
			if GAME_CVARS[key] then applyGameCVars() else forEach(updateTarget) forEach(updateThreat) end
		end
	end
	local has = {}
	for key, cvar in pairs(GAME_CVARS) do has[key] = getCVar(cvar) ~= nil end
	if has.stack or has.distance or has.showAll then
		rows:Section(L.NP_SEC_PLACE)
		if has.stack then
			c.stack = Widgets:Choice(frame, { { "stack", L.NP_STACK_ON }, { "overlap", L.NP_STACK_OFF } }, set("stack"))
			rows:Row(L.NP_STACK, nil, c.stack)
		end
		if has.distance then
			c.distance = Widgets:Slider(frame, { min = 10, max = 60, step = 1, width = SLIDER_W,
				value = 40, onChange = set("distance"), format = function(v) return v .. " m" end })
			rows:Row(L.NP_DISTANCE, nil, c.distance)
		end
		if has.showAll then
			c.showAll = Widgets:Switch(frame, set("showAll"))
			rows:Row(L.NP_SHOWALL, L.NP_SHOWALL_DESC, c.showAll)
		end
		rows:Gap()
	end
	rows:Section(L.NP_SEC_TARGET)
	c.fade = Widgets:Switch(frame, set("fade"))
	rows:Row(L.NP_FADE, L.NP_FADE_DESC, c.fade)
	c.fadeAlpha = Widgets:Slider(frame, { min = 10, max = 90, step = 5, width = SLIDER_W, value = S().fadeAlpha,
		onChange = set("fadeAlpha"), format = function(v) return v .. " %" end })
	rows:Row(L.NP_FADE_ALPHA, nil, c.fadeAlpha)
	rows2:Section(L.NP_SEC_THREAT)
	c.role = Widgets:Dropdown(frame, 190, { { "auto", L.NP_ROLE_AUTO }, { "tank", L.NP_ROLE_TANK },
		{ "other", L.NP_ROLE_OTHER } }, set("role"))
	rows2:Row(L.NP_ROLE, L.NP_ROLE_DESC, c.role)
	frame.controls = c
end

-- valeur montrée : celle réglée ici, sinon celle du jeu
local function showGeneral(frame)
	local s, c = S(), frame.controls
	if c.stack then
		local v = s.stack
		if v == nil then v = getCVar("nameplateMotion") == "1" and "stack" or "overlap" end
		c.stack:SetValue(v)
	end
	if c.distance then c.distance:SetValue(s.distance or tonumber(getCVar("nameplateMaxDistance")) or 40) end
	if c.showAll then
		local v = s.showAll
		if v == nil then v = getCVar("nameplateShowAll") == "1" end
		c.showAll:SetChecked(v and true or false)
	end
	c.fade:SetChecked(s.fade and true or false)
	c.fadeAlpha:SetValue(s.fadeAlpha)
	c.role:SetValue(s.role)
end

-- Rubrique Amis (étape 2)
local function buildFriends(frame)
	local c = {}
	local rows = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
	local function set(key)
		return function(v)
			S()[key] = v
			if key == "pets" then applyPetCVars() end
			if key == "friends" or key == "fNPC" then applyGameCVars() end
			if key == "friends" or key == "pets" then rescan() else refreshAll() end
		end
	end
	local function slider(key, min, max, step)
		c[key] = Widgets:Slider(frame, { min = min, max = max, step = step, width = SLIDER_W, value = S()[key],
			onChange = set(key) })
		return c[key]
	end
	local function switch(key)
		c[key] = Widgets:Switch(frame, set(key))
		return c[key]
	end
	rows:Section(L.NP_SEC_SHOW)
	rows:Row(L.NP_FRIENDS, L.NP_FRIENDS_DESC, switch("friends"))
	rows:Row(L.NP_FNPC, L.NP_FNPC_DESC, switch("fNPC"))
	rows:Row(L.NP_FTITLE, L.NP_FTITLE_DESC, switch("fTitle"))
	rows:Row(L.NP_WOUNDED, L.NP_WOUNDED_DESC, switch("fWounded"))
	rows:Row(L.NP_PETS, L.NP_PETS_DESC, switch("pets"))
	rows:Gap()
	rows:Section(L.NP_SEC_LAYOUT)
	rows:Row(L.NP_NAME_SIZE, nil, slider("fNameSize", 8, 18, 1))
	rows:Row(L.NP_WIDTH, nil, slider("fWidth", 40, 200, 2))
	rows:Row(L.NP_HEIGHT, nil, slider("fHeight", 2, 10, 1))
	frame.controls = c
end

local function showFriends(frame)
	local s, c = S(), frame.controls
	for _, key in ipairs({ "fNameSize", "fWidth", "fHeight" }) do c[key]:SetValue(s[key]) end
	for _, key in ipairs({ "friends", "fNPC", "fTitle", "fWounded", "pets" }) do c[key]:SetChecked(s[key] and true or false) end
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
el = UI.Elements:Register({
	key = "plaques",
	name = L.NP_NAME,
	desc = L.NP_DESC,
	order = 38,
	default = false,
	reload = true, -- les plaques du jeu ne reviennent entières qu'après un /reload
	settings = { width = 150, height = 10, target = 125, nameSize = 11, levelPct = true, cast = true, threat = true,
		auras = true, auraSize = 16, auraMax = 6, quest = true, questColor = "daily",
		friends = true, fWounded = true, fNameSize = 11, fWidth = 110, fHeight = 3,
		pets = true, ePets = true,
		combo = true, fade = true, fadeAlpha = 50, role = "auto", fNPC = true, fTitle = true }, -- stack, distance, showAll : nil = du jeu
	pages = {
		{ key = "general", label = L.NP_SUB_GENERAL, desc = L.NP_SUB_GENERAL_DESC, build = buildGeneral, onShow = showGeneral },
		{ key = "enemies", label = L.NP_SUB_ENEMIES, desc = L.NP_SUB_ENEMIES_DESC, build = buildEnemies, onShow = showEnemies },
		{ key = "friends", label = L.NP_SUB_FRIENDS, desc = L.NP_SUB_FRIENDS_DESC, build = buildFriends, onShow = showFriends },
	},
	Enable = function()
		if not ticker then
			ticker = CreateFrame("Frame")
			ticker:Hide()
			ticker:SetScript("OnUpdate", castTick)
		end
		register()
		applyPetCVars()
		applyGameCVars()
		watchGameCVars()
		rescan() -- plaques déjà là (élément allumé en jeu, /reload)
	end,
	Disable = function()
		UI:OffAll(el)
		for unit, p in pairs(plates) do
			release(unit)
			if p.base then giveBack(p.base) end
		end
	end,
})
