-- HydreUI · Cadres d'unité (docs/maquette-ui-cadres.png) : joueur, cible, cible de la cible, familier, dans le style
-- d'Hydre ; ceux du jeu sont cachés (rangés dans un cadre invisible), puis rendus tels quels quand l'élément est coupé.
-- Ressource « A collée » sous la vie, « B incrustée » dans le bas de la vie ou « C languette » dessous ; points de
-- combo « A soudés » au bloc, « C à gauche » de la languette ou « D rangée » séparée ; 8 textures (HydreUI 0.6.0).
-- Réglages dans la rubrique « Cadres d'unité » (docs/maquette-ui-cadres-reglages.png).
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
local TAB_H = 5         -- ressource « C languette » : plus épaisse, sous la vie, côté extérieur
local TAB_FRAC = 0.58   -- longueur de la languette (part de la barre de vie)
local TAB_INSET = 8     -- rentrée de la languette depuis le bout de la vie
local ROW_GAP = 3       -- points « D rangée » : écart sous le bloc
-- place gardée pour les chiffres de la vie, selon leur forme (le nom est raccourci s'il la prendrait), à 10 points
local VALUES_W = { values = 90, percent = 34, both = 130 }
local REST_W = 40       -- place gardée pour « repos » (seulement quand tu te reposes), à 10 points
local CAST_H, CAST_ICON, CAST_GAP = 8, 18, 6 -- barres d'incantation : hauteur, icône (au moins), écart
local LOW = 0.25        -- vie basse : moins de 25 %
local RECENT_DELAY = 0.35 -- dégâts récents : la barre claire attend un instant puis glisse

-- place prise par l'icône (rien quand elle est cachée : réglage « Icône : aucune »)
local function inner(d) return d.noIcon and 0 or (d.icon + d.gap) end
local function width(d) return inner(d) + d.barW end
-- topH : place au-dessus des barres (nom ou chiffres au-dessus) ; belowH : place dessous (nom ou chiffres dessous)
local function height(d)
	return (d.topH or (d.nameH + 4)) + d.hpH + 1 + PW_H + 1 + MANA_H + 2 + PIP_H + 1 + (d.belowH or 0)
end

local BIG_W, BIG_H, SMALL_W = width(BIG), height(BIG), width(SMALL)
local PREVIEW_W = 290 -- largeur de la case d'aperçu des sous-rubriques

-- Dimensions de chaque cadre : celles de départ, puis les réglages de la sous-rubrique Joueur (largeur, hauteur de la
-- vie, icône du joueur ; largeur du familier). Les aperçus partagent celles de leur cadre.
local function copy(t)
	local c = {}
	for k, v in pairs(t) do c[k] = v end
	return c
end
local DIMS = { player = copy(BIG), target = copy(BIG), targettarget = copy(SMALL), pet = copy(SMALL),
	focus = copy(SMALL) }
local DEFAULT_POS = {
	player = { "TOPLEFT", 30, -30 },
	target = { "TOPLEFT", 30 + BIG_W + 40, -30 },
	targettarget = { "TOPLEFT", 30 + BIG_W + 40 + BIG_W - SMALL_W, -30 - BIG_H - 6 },
	pet = { "TOPLEFT", 30, -30 - BIG_H - 6 },
	focus = { "TOPLEFT", 30 + BIG_W + 40, -30 - BIG_H - 70 },
}

local el -- l'élément déclaré plus bas
local updateAllRef -- updateAll, défini plus bas
local frames = {} -- [unité] = cadre (ceux qui remplacent ceux du jeu)
local all = {}    -- tous les cadres, aperçu de la rubrique compris

local function S() return el:Settings() end

-- Textes d'un cadre (sous-rubrique Textes, un réglage par cadre depuis 0.8.7) : place et taille du nom, des infos et
-- des chiffres. Première lecture : reprend les réglages communs d'avant (0.8.2 à 0.8.6 ; petits cadres : nom 2 de moins).
local TEXT_UNITS = { "player", "target", "targettarget", "pet", "focus" }
local function textSet(unit) return UI.UnitFramesLogic.TextSet(S(), unit) end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c = pcall(fn, ...)
	if ok then return a, b, c end
end

-- Comme call, mais une valeur secrète devient nil (classe, humeur, niveau... d'une unité, en combat, selon l'unité :
-- rien ne peut être comparé ni servir de clé ; HydreUI 0.16.1)
local function secretFree(v)
	local sec = _G.issecretvalue
	if sec and sec(v) then return nil end
	return v
end

local function plain(fn, ...)
	local a, b, c = call(fn, ...)
	return secretFree(a), secretFree(b), secretFree(c)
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

-- Couleur (r, g, b) d'une vie : rouge adouci sous 25 % (réglage « Vie basse en rouge », Général, 0.9.13), sinon la
-- couleur de base.
local function healthRGB(unit, baseName, hp, hpMax)
	if S().lowRed == false then return T:RGB(baseName) end
	local curve = lowCurve(baseName)
	if curve and unit and _G.UnitHealthPercent then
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
	if unit and CC and CC.ScaleTo100 and _G.UnitHealthPercent then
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
-- Contour et ombre portée (0.9.12, demande du joueur : les cadres faisaient trop plats ;
-- docs/maquette-ui-contour.png, A + D) : trait noir d'1 px autour de region, ombre douce dessous. Posés sur owner
-- (sous region), ils suivent sa taille.
local function decorate(owner, region)
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local t = owner:CreateTexture(nil, "BACKGROUND", nil, 2)
		t:SetColorTexture(0, 0, 0, 0.85)
		if side == "TOP" then
			t:SetPoint("BOTTOMLEFT", region, "TOPLEFT", -1, 0)
			t:SetPoint("BOTTOMRIGHT", region, "TOPRIGHT", 1, 0)
			t:SetHeight(1)
		elseif side == "BOTTOM" then
			t:SetPoint("TOPLEFT", region, "BOTTOMLEFT", -1, 0)
			t:SetPoint("TOPRIGHT", region, "BOTTOMRIGHT", 1, 0)
			t:SetHeight(1)
		elseif side == "LEFT" then
			t:SetPoint("TOPRIGHT", region, "TOPLEFT", 0, 0)
			t:SetPoint("BOTTOMRIGHT", region, "BOTTOMLEFT", 0, 0)
			t:SetWidth(1)
		else
			t:SetPoint("TOPLEFT", region, "TOPRIGHT", 0, 0)
			t:SetPoint("BOTTOMLEFT", region, "BOTTOMRIGHT", 0, 0)
			t:SetWidth(1)
		end
	end
	local sh = owner:CreateTexture(nil, "BACKGROUND", nil, -8)
	sh:SetTexture(T.tex.shadow)
	sh:SetVertexColor(0, 0, 0, 0.7)
	-- découpée en 9 : les bords flous gardent leur taille quelle que soit la longueur de la barre
	if sh.SetTextureSliceMargins then
		pcall(sh.SetTextureSliceMargins, sh, 16, 16, 16, 16)
		local E = _G.Enum
		if sh.SetTextureSliceMode and E and E.UITextureSliceMode then
			pcall(sh.SetTextureSliceMode, sh, E.UITextureSliceMode.Stretched)
		end
	end
	sh:SetPoint("TOPLEFT", region, "TOPLEFT", -12, 9)
	sh:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", 12, -15)
	return sh
end

-- Même chose autour d'une icône aux coins arrondis : liseré noir arrondi, ombre douce dessous.
local function decorateIcon(box)
	local edge = box:CreateTexture(nil, "BACKGROUND", nil, 1)
	edge:SetTexture(T.tex.roundMask)
	edge:SetVertexColor(0, 0, 0, 0.85)
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	local sh = box:CreateTexture(nil, "BACKGROUND", nil, -8)
	sh:SetTexture(T.tex.shadow)
	sh:SetVertexColor(0, 0, 0, 0.7)
	sh:SetPoint("TOPLEFT", -12, 9)
	sh:SetPoint("BOTTOMRIGHT", 12, -15)
end

local function makeBar(parent, mirror)
	local bar = CreateFrame("StatusBar", nil, parent)
	bar:SetStatusBarTexture(T.tex.plain)
	if bar.SetReverseFill then bar:SetReverseFill(mirror) end
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	bar.tex = bar:GetStatusBarTexture()
	bar.mirror = mirror
	-- fond propre (ressource incrustée ou en languette : hors du fond du bloc)
	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetAllPoints()
	bar.bg:SetColorTexture(T:RGB("track"))
	bar.bg:Hide()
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
	decorateIcon(box)

	-- pastilles (rang 0.9.3, maquette B ; groupe 0.12.0, maquette A) : rond sombre cerclé, sur un coin du portrait ;
	-- infobulle : le mot. Marque de raid : l'icône du jeu seule, au-dessus du portrait.
	local function badge(ring)
		local b = CreateFrame("Frame", nil, box)
		b:SetFrameLevel(box:GetFrameLevel() + 3)
		if ring then
			b.ring = b:CreateTexture(nil, "ARTWORK")
			b.ring:SetTexture(T.tex.dot)
			b.ring:SetAllPoints()
			b.ring:SetVertexColor(T:RGB("line2"))
			b.disc = b:CreateTexture(nil, "ARTWORK", nil, 1)
			b.disc:SetTexture(T.tex.dot)
			b.disc:SetPoint("TOPLEFT", 1, -1)
			b.disc:SetPoint("BOTTOMRIGHT", -1, 1)
			b.disc:SetVertexColor(T:RGB("bg"))
		end
		b.icon = b:CreateTexture(nil, "ARTWORK", nil, 2)
		b:EnableMouse(true)
		if b.SetMouseClickEnabled then b:SetMouseClickEnabled(false) end -- le clic va au cadre (cibler, menu)
		b:SetScript("OnEnter", function(self)
			local word = self.wordFn and self.wordFn() or self.word
			if word then Widgets:ShowTooltip(self, word) end
		end)
		b:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
		b:Hide()
		return b
	end
	box.rank = badge(true)     -- coin haut extérieur
	box.leader = badge(true)   -- coin haut côté barre
	box.role = badge(true)     -- coin bas extérieur
	box.pvp = badge(true)      -- coin bas côté barre
	box.raid = badge(false)    -- au-dessus
	box.raid.icon:SetAllPoints()
	box.raid.icon:SetTexture(T.tex.raidMarks)
	box.state = badge(false)   -- au milieu : déconnecté, mort, fantôme (0.14.0)
	box.state:SetPoint("CENTER")
	box.state.icon:SetAllPoints()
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
			if unit == "targettarget" and (S().totPlace or "below") ~= "free" then return end -- collé à la cible
			self:StartMoving()
		end)
		f:SetScript("OnDragStop", function(self)
			self:StopMovingOrSizing()
			local point, _, relPoint, x, y = self:GetPoint(1)
			S().pos[unit] = { point, x, y, relPoint }
		end)
		-- survol : infobulle de l'unité, comme sur les cadres du jeu (0.20.1)
		f:SetScript("OnEnter", function(self)
			local tip = _G.GameTooltip
			if not tip or not _G.UnitExists(self.unit) then return end
			if _G.GameTooltip_SetDefaultAnchor then _G.GameTooltip_SetDefaultAnchor(tip, self) else tip:SetOwner(self, "ANCHOR_BOTTOMRIGHT") end
			tip:SetUnit(self.unit)
			tip:Show()
		end)
		f:SetScript("OnLeave", function(self)
			local tip = _G.GameTooltip
			if tip and tip:IsOwned(self) then tip:Hide() end
		end)
	end
	f.unit, f.mirror, f.d, f.preview = unit, mirror, d, preview
	f.followsTarget = d == DIMS.target -- cadre de la cible (ou aperçu à ses dimensions) : réglage « En miroir »
	f:SetSize(width(d), height(d))
	f:HookScript("OnShow", function(self) updateAllRef(self) end) -- cible montrée par le jeu : tout à jour

	f.iconBox = makeIcon(f, d, mirror)

	-- bloc des barres : fond sombre, vie (et dégâts récents dessous), ressource, mana du druide, points de combo
	local side = mirror and "RIGHT" or "LEFT"
	local x = mirror and -inner(d) or inner(d)
	local block = CreateFrame("Frame", nil, f)
	block:SetWidth(d.barW)
	block:SetPoint("TOP" .. side, x, -(d.nameH + 4))
	f.track = block:CreateTexture(nil, "BACKGROUND")
	f.track:SetAllPoints()
	f.track:SetColorTexture(T:RGB("track"))
	f.block = block
	decorate(f, block)

	f.recent = makeBar(block, mirror)
	f.recent:SetPoint("TOPLEFT")
	f.recent:SetPoint("TOPRIGHT")
	f.recent:SetHeight(d.hpH)
	f.recent.tex:SetVertexColor(T:RGB("text"))
	f.recent.tex:SetAlpha(0.45)

	f.health = makeBar(block, mirror)
	-- soins prévisionnels (0.7.1) : barre vert pâle qui part du bout de la vie ; sa longueur est calculée par le jeu
	-- (soins en route sur la vie maximale, valeurs secrètes en combat) ; ce qui dépasse la barre de vie est coupé
	f.heal = makeBar(f.health, mirror)
	f.heal.tex:SetVertexColor(T:RGB("gain"))
	f.heal.tex:SetAlpha(0.6)
	f.heal:SetWidth(d.barW)
	if f.health.SetClipsChildren then f.health:SetClipsChildren(true) end
	f.health:SetFrameLevel(f.recent:GetFrameLevel() + 1)
	f.health:SetPoint("TOPLEFT")
	f.health:SetPoint("TOPRIGHT")
	f.health:SetHeight(d.hpH)

	-- seuil : trait fin sur la barre de la cible (mesuré depuis le bord où la vie se vide en dernier)
	-- (0.9.1, plus visible : trait blanc de 2 px dans un liseré sombre, lisible sur une barre claire comme sur le vide)
	f.threshold = f.health:CreateTexture(nil, "OVERLAY", nil, 2)
	f.threshold:SetWidth(2)
	f.threshold:SetColorTexture(T:RGB("white"))
	f.threshold:Hide()
	f.thresholdBack = f.health:CreateTexture(nil, "OVERLAY", nil, 1)
	f.thresholdBack:SetWidth(4)
	f.thresholdBack:SetColorTexture(0, 0, 0, 0.75)
	f.thresholdBack:SetPoint("TOP", f.threshold, "TOP")
	f.thresholdBack:SetPoint("BOTTOM", f.threshold, "BOTTOM")
	f.thresholdBack:Hide()

	f.power = makeBar(block, mirror)
	f.power:SetFrameLevel(f.health:GetFrameLevel() + 1) -- incrustée : par-dessus la vie
	f.mana = makeBar(block, mirror)

	f.pips = {}
	for i = 1, PIP_N do
		local p = block:CreateTexture(nil, "ARTWORK")
		p:SetHeight(PIP_H)
		f.pips[i] = p
	end

	-- textes : sur un cadre posé au-dessus des barres (place « dans la barre », 0.8.4)
	f.texts = CreateFrame("Frame", nil, f)
	f.texts:SetAllPoints()
	f.texts:SetFrameLevel(block:GetFrameLevel() + 10)
	local anchor = mirror and "BOTTOMRIGHT" or "BOTTOMLEFT"
	f.name = Widgets:Text(f.texts, d.nameRole, "text")
	f.name:SetPoint(anchor, f, "TOP" .. side, x, -d.nameH)
	f.name:SetJustifyH(mirror and "RIGHT" or "LEFT")
	f.info = Widgets:Text(f.texts, "unitInfo", "text") -- clair : posé sur le monde du jeu (0.8.12)
	if mirror then
		f.info:SetPoint("BOTTOMRIGHT", f.name, "BOTTOMLEFT", -6, 1)
	else
		f.info:SetPoint("BOTTOMLEFT", f.name, "BOTTOMRIGHT", 6, 1)
	end
	f.info:SetShown(d.showInfo and true or false)

	-- en combat : deux épées croisées rouges sur la gauche de la barre de vie (0.8.3, demande du joueur ; avant :
	-- petit point après les infos), posées au-dessus des barres ; au repos : « repos » (joueur seulement)
	local over = CreateFrame("Frame", nil, f.block)
	over:SetAllPoints(f.health)
	over:SetFrameLevel(f.health:GetFrameLevel() + 5)
	f.combat = over:CreateTexture(nil, "OVERLAY")
	f.combat:SetTexture(T.tex.swords)
	f.combat:SetVertexColor(T:RGB("loss"))
	f.combat:Hide()
	f.rest = Widgets:Text(f.texts, "unitInfo", "accent", L.UF_REST)
	f.rest:Hide()
	-- menace (0.13.0) : ton pourcentage sur la cible, sous son portrait ; infobulle : le niveau
	local threat = CreateFrame("Frame", nil, f)
	threat:SetPoint("TOP", f.iconBox, "BOTTOM", 0, -8) -- sous les pastilles du bas (rôle, JcJ)
	threat:SetSize(1, 1)
	threat.text = Widgets:Text(threat, "unitInfo", "gold")
	threat.text:SetPoint("TOP")
	threat:EnableMouse(true)
	if threat.SetMouseClickEnabled then threat:SetMouseClickEnabled(false) end
	threat:SetScript("OnEnter", function(self) if self.word then Widgets:ShowTooltip(self, self.word) end end)
	threat:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	threat:Hide()
	f.threat = threat

	-- « 2 480 / 2 900 » : vie actuelle (rouge sous 25 %) puis « / maximum » (et le pourcentage)
	f.cur = Widgets:Text(f.texts, "unitValue", "text")
	f.max = Widgets:Text(f.texts, "unitValue", "text")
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

	-- texte de la ressource (0.11.0, docs/maquette-ui-ressource-texte.png) : réglé dans Textes, cadre par cadre
	f.ptext = Widgets:Text(f.texts, "unitValue", "text")
	f.ptext:Hide()
	-- coût du sort que tu lances : gris posé au bout de la partie remplie (ressource, mana du druide), coupé à la barre
	for _, bar in ipairs({ f.power, f.mana }) do
		if bar.SetClipsChildren then bar:SetClipsChildren(true) end
		local over = CreateFrame("Frame", nil, bar)
		over:SetAllPoints()
		over:SetFrameLevel(bar:GetFrameLevel() + 1)
		bar.cost = over:CreateTexture(nil, "ARTWORK")
		bar.cost:SetColorTexture(T:RGB("text2"))
		bar.cost:Hide()
	end

	f.gen = 0 -- monté à chaque changement d'unité (dégâts récents d'avant oubliés)
	all[#all + 1] = f
	return f
end

-- Dimensions réglées (sous-rubrique Joueur) : taille du cadre, bloc des barres, nom, icône. Cadre protégé : en combat,
-- attend la fin du combat. Aperçu : sa case (échelle réduite s'il est trop large pour elle).
-- Textes « dessous » : juste sous ce qui est montré (bas posé par layout : barres, languette, points en rangée).
local function placeBelow(f)
	local d = f.d
	local y = -((f.bottomY or (d.hpH + 5)) + 2)
	local near, far = f.mirror and "RIGHT" or "LEFT", f.mirror and "LEFT" or "RIGHT"
	if d.namePos == "below" then
		f.name:ClearAllPoints()
		f.name:SetPoint("TOP" .. near, f.block, "TOP" .. near, 0, y)
	end
	if d.valuePos == "below" then
		local lead = f.mirror and f.cur or f.max
		lead:ClearAllPoints()
		lead:SetPoint("TOP" .. far, f.block, "TOP" .. far, 0, y)
	end
	if d.infoPos == "below" and d.namePos ~= "below" then
		f.info:ClearAllPoints()
		f.info:SetPoint("TOP" .. near, f.block, "TOP" .. near, 0, y)
	end
end

local function resize(f)
	if not f.preview and InCombatLockdown() then
		UI:AfterCombat(function() resize(f) end)
		return
	end
	local d = f.d
	local side = f.mirror and "RIGHT" or "LEFT"
	local x = f.mirror and -inner(d) or inner(d)
	f:SetSize(width(d), height(d))
	if f.preview then
		local holder = f:GetParent()
		holder:SetSize(width(d), height(d))
		holder:SetScale(f.ghostScale or math.min(0.8, (PREVIEW_W - 24) / width(d))) -- aperçu du mode édition : 1
	end
	f.block:ClearAllPoints()
	f.block:SetWidth(d.barW)
	f.block:SetPoint("TOP" .. side, x, -(d.topH or (d.nameH + 4)))
	f.health:SetHeight(d.hpH)
	f.recent:SetHeight(d.hpH)
	f.heal:SetWidth(d.barW)
	f.iconBox:SetShown(not d.noIcon)
	-- portrait centré sur la barre de vie, quelle que soit la place des textes (0.8.6)
	f.iconBox:ClearAllPoints()
	f.iconBox:SetPoint(side, f.health, side, -x, 0)
	f.iconBox:SetSize(d.icon, d.icon)
	f.iconBox.glow:SetSize(d.icon * 2.2, d.icon * 2.2)
	-- pastille de rang : un peu plus d'un tiers du portrait, centrée sur son coin haut extérieur
	local rank, rs = f.iconBox.rank, math.max(14, math.floor(d.icon * 0.42 + 0.5))
	rank:SetSize(rs, rs)
	rank:ClearAllPoints()
	rank:SetPoint("CENTER", f.iconBox, "TOP" .. side, f.mirror and -2 or 2, -2)
	rank.icon:ClearAllPoints()
	rank.icon:SetPoint("CENTER")
	rank.icon:SetSize(rs * 0.6, rs * 0.6)
	-- icônes de groupe : chef au coin haut côté barre, rôle au coin bas extérieur, JcJ au coin bas côté barre
	local inSide = f.mirror and "LEFT" or "RIGHT"
	local dx = f.mirror and -2 or 2
	for key, at in pairs({ leader = { "TOP" .. inSide, -dx, -2 }, role = { "BOTTOM" .. side, dx, 2 },
		pvp = { "BOTTOM" .. inSide, -dx, 2 } }) do
		local b = f.iconBox[key]
		b:SetSize(rs, rs)
		b:ClearAllPoints()
		b:SetPoint("CENTER", f.iconBox, at[1], at[2], at[3])
		b.icon:ClearAllPoints()
		b.icon:SetPoint("CENTER")
		b.icon:SetSize(rs * 0.62, rs * 0.62)
	end
	f.iconBox.state:SetSize(math.floor(d.icon * 0.6 + 0.5), math.floor(d.icon * 0.6 + 0.5))
	local raid = f.iconBox.raid
	raid:SetSize(rs + 2, rs + 2)
	raid:ClearAllPoints()
	raid:SetPoint("BOTTOM", f.iconBox, "TOP", 0, 6) -- un vrai espace avec la pastille de rang (couronne d'un boss)
	-- épées du combat : un peu plus hautes que la barre de vie (lisibles sur une barre fine), à sa gauche
	local sw = math.max(12, math.min(22, d.hpH + 4))
	f.combat:SetSize(sw, sw)
	f.combat:ClearAllPoints()
	f.combat:SetPoint("LEFT", f.health, "LEFT", 2, 0)
	-- tailles des textes : nom, ligne d'infos (et « repos »), chiffres de la vie
	if d.nameSize then
		-- dans la barre : contour sombre (lisible sur une barre claire comme sur la partie vide, 0.8.12)
		local function flags(pos) return (pos == "inside" or pos == "center") and "OUTLINE" or "" end
		local restPos = d.infoPos == "hidden" and d.namePos or d.infoPos
		T:SetFontSize(f.name, d.nameRole, d.nameSize, d.font, flags(d.namePos))
		T:SetFontSize(f.info, "unitInfo", d.infoSize, d.font, flags(d.infoPos))
		T:SetFontSize(f.rest, "unitInfo", d.infoSize, d.font, flags(restPos))
		T:SetFontSize(f.threat.text, "unitInfo", d.infoSize, d.font, "")
		T:SetFontSize(f.cur, "unitValue", d.valueSize, d.font, flags(d.valuePos))
		T:SetFontSize(f.max, "unitValue", d.valueSize, d.font, flags(d.valuePos))
		-- même hauteur pour les deux morceaux des chiffres : vide (« 85 % » seul, « Mort »), le second n'a plus
		-- de hauteur nulle et le premier reste centré dans la barre (0.8.8)
		local vh = math.ceil(d.valueSize * 1.4)
		f.cur:SetHeight(vh)
		f.max:SetHeight(vh)
	end
	-- places des textes (sous-rubrique Textes, 0.8.4) : au-dessus des barres, dans la barre de vie, ou dessous ; sur
	-- la cible, en miroir (nom à droite, chiffres à gauche)
	local near, far = f.mirror and "RIGHT" or "LEFT", f.mirror and "LEFT" or "RIGHT"
	local dir = f.mirror and -1 or 1
	f.name:ClearAllPoints()
	if d.namePos == "inside" then
		-- après les épées du combat sur ton cadre
		local pad = (f.unit == "player" and not f.mirror) and (sw + 4) or 4
		f.name:SetPoint(near, f.health, near, dir * pad, 0)
	elseif d.namePos == "below" then
		placeBelow(f)
	else
		f.name:SetPoint("BOTTOM" .. near, f, "TOP" .. side, x, -d.nameH)
	end
	-- infos (0.8.9) : à la place du nom, elles le suivent ; ailleurs, au bord, côté nom
	f.info:SetShown(d.showInfo and d.infoPos ~= "hidden" and true or false)
	-- chiffres de la vie : cadres complets, et cible de la cible quand ils y sont choisis (0.9.5)
	local hasValues = d.full or d.numbers ~= nil
	f.cur:SetShown(hasValues)
	f.max:SetShown(hasValues)
	f.info:ClearAllPoints()
	if d.infoPos == d.namePos then
		if f.mirror then
			f.info:SetPoint("BOTTOMRIGHT", f.name, "BOTTOMLEFT", -6, 1)
		else
			f.info:SetPoint("BOTTOMLEFT", f.name, "BOTTOMRIGHT", 6, 1)
		end
	elseif d.infoPos == "inside" then
		local pad = (f.unit == "player" and not f.mirror) and (sw + 4) or 4
		f.info:SetPoint(near, f.health, near, dir * pad, 0)
	elseif d.infoPos == "below" then
		placeBelow(f)
	elseif d.infoPos == "above" then
		f.info:SetPoint("BOTTOM" .. near, f, "TOP" .. side, x, -d.nameH)
	end
	-- ombre sombre sur tous les textes (0.8.12) : ils sont posés sur le monde du jeu, clair ou sombre
	for _, fs in ipairs({ f.name, f.info, f.rest, f.cur, f.max }) do
		fs:SetShadowOffset(1, -1)
		fs:SetShadowColor(0, 0, 0, 0.9)
	end
	-- le chiffre posé au bord, l'autre le suit ; au centre, tout est écrit dans f.cur (updateHealth)
	local lead = f.mirror and f.cur or f.max
	f.cur:ClearAllPoints()
	f.max:ClearAllPoints()
	if f.mirror or d.valuePos == "center" then
		f.max:SetPoint("BOTTOMLEFT", f.cur, "BOTTOMRIGHT", 0, 0)
	else
		f.cur:SetPoint("BOTTOMRIGHT", f.max, "BOTTOMLEFT", 0, 0)
	end
	if d.valuePos == "center" then
		-- f.max (vide) suit f.cur : jamais l'inverse (ancrage en boucle refusé par le jeu)
		f.cur:SetPoint("CENTER", f.health, "CENTER", 0, 0)
	elseif d.valuePos == "inside" then
		lead:SetPoint(far, f.health, far, -dir * 4, 0)
	elseif d.valuePos == "below" then
		placeBelow(f)
	else
		lead:SetPoint("BOTTOM" .. far, f, "TOP" .. far, 0, -d.nameH + 1)
	end
end

-- Cible de la cible (0.9.4) : sous la cible, à côté, ou libre (Maj + glisser) ; collée seulement à notre cadre.
-- Écart entre la cible (tf) et sa cible collée dessous : sous la barre d'incantation de la cible
local function totBelow(tf)
	local cs = Logic.CastSet(S(), "target")
	if cs.show == false then return 4 end
	local below = cs.icon and math.max(CAST_ICON, cs.height + 10) or (cs.height + 14)
	-- centrée entre les barres de la cible et la cible de la cible (demande du joueur) : autant de place
	-- dessous que dessus (des barres au bas du cadre : textes « dessous », ligne d'infos)
	local gap = tf:GetHeight() - (tf.d.topH or 0) - (tf.block:GetHeight() or 0)
	return below + math.max(4, math.floor(gap + 0.5))
end

local function place(f)
	local s = S()
	local where = s.totPlace or "below"
	local tf = frames.target
	if f.unit == "targettarget" and where ~= "free" and tf and s.targetShow ~= false then
		f:ClearAllPoints()
		if where == "side" then
			f:SetPoint("TOPLEFT", tf, "TOPRIGHT", 12, 0)
		else
			-- sous la cible, alignée sur le bout droit de sa barre de vie (en miroir : pas sur le portrait)
			-- sous la barre d'incantation de la cible (place gardée même sans sort : cadre protégé, il ne bouge pas en
			-- combat ; 0.10.1, demande du joueur)
			f:SetPoint("TOPRIGHT", tf, "BOTTOMRIGHT", tf.mirror and -inner(tf.d) or 0, -totBelow(tf))
		end
		return
	end
	local pos = s.pos[f.unit] or DEFAULT_POS[f.unit]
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

-- Texture d'une barre (T.barTextures) ; « Bord liquide » : lueur posée sur toute la partie remplie.
local function setTexture(bar, key)
	local tx = T:BarTexture(key)
	if bar.texKey ~= tx.key then
		bar:SetStatusBarTexture(tx.file)
		bar.tex = bar:GetStatusBarTexture()
		bar.texKey = tx.key
		if tx.edge and not bar.edge then
			bar.edge = bar:CreateTexture(nil, "OVERLAY")
			bar.edge:SetTexture(T.tex.barEdge)
			if bar.mirror then bar.edge:SetTexCoord(1, 0, 0, 1) end
		end
		if bar.edge then
			bar.edge:ClearAllPoints()
			bar.edge:SetAllPoints(bar.tex)
		end
	end
	if bar.edge then bar.edge:SetShown(tx.edge and true or false) end
end

-- Barre posée dans le bloc : x depuis le bord intérieur (côté icône), y depuis le haut du bloc.
local function put(f, bar, x, y, w, h)
	bar:ClearAllPoints()
	if f.mirror then
		bar:SetPoint("TOPRIGHT", -x, -y)
	else
		bar:SetPoint("TOPLEFT", x, -y)
	end
	bar:SetSize(w, h)
end

-- Ressource détachée (0.9.10, demande du joueur) : la ressource de ton cadre, le mana du druide et les points de
-- combo dans une barre à part, de la taille choisie ; Maj + glisser pour la placer (aperçu : sous le cadre).
local function detached(f)
	-- (aperçus : seulement celui de ton cadre, pas ceux de la cible faits avec tes données)
	return f.unit == "player" and f.d == DIMS.player and S().resDetach == true
end

local function detFrame(f)
	if f.det then return f.det end
	local det
	if f.preview then
		det = CreateFrame("Frame", nil, f:GetParent())
	else
		det = CreateFrame("Frame", "HydreUIResourceFrame", UIParent)
		det:SetFrameStrata("LOW")
		det:SetMovable(true)
		det:SetClampedToScreen(true)
		det:EnableMouse(true)
		det:RegisterForDrag("LeftButton")
		det:SetScript("OnDragStart", function(self)
			if _G.IsShiftKeyDown() then self:StartMoving() end
		end)
		det:SetScript("OnDragStop", function(self)
			self:StopMovingOrSizing()
			local point, _, relPoint, x, y = self:GetPoint(1)
			S().pos.resource = { point, x, y, relPoint }
		end)
	end
	det.bg = det:CreateTexture(nil, "BACKGROUND")
	det.bg:SetColorTexture(T:RGB("track"))
	decorate(det, det.bg)
	f.det = det
	return det
end

-- Remet ressource, mana et points dans le bloc du cadre (détachement coupé).
local function attach(f)
	if not f.det then return end
	f.power:SetParent(f.block)
	f.mana:SetParent(f.block)
	for _, p in ipairs(f.pips) do
		p:SetParent(f.block)
		p:SetHeight(PIP_H)
	end
	f.det:Hide()
end

local function layoutDetached(f, alpha)
	local s, det = S(), detFrame(f)
	local W, H = s.resWidth or 200, s.resHeight or 6
	local pipH = math.max(PIP_H, math.floor(H * 0.6 + 0.5))
	f.power:SetParent(det)
	f.mana:SetParent(det)
	f.power:ClearAllPoints()
	f.power:SetPoint("TOPLEFT")
	f.power:SetSize(W, H)
	f.power.bg:Hide()
	local y = H
	local mana = showMana(f)
	f.mana:SetShown(mana)
	f.mana.bg:Hide()
	if mana then
		f.mana:ClearAllPoints()
		f.mana:SetPoint("TOPLEFT", 0, -(y + 1))
		f.mana:SetSize(W, MANA_H)
		y = y + 1 + MANA_H
	end
	det.bg:ClearAllPoints()
	det.bg:SetPoint("TOPLEFT")
	det.bg:SetSize(W, y)
	det.bg:SetAlpha(alpha)
	local pips = showPips(f)
	local pipW = (W - (PIP_N - 1) * PIP_GAP) / PIP_N
	for i, p in ipairs(f.pips) do
		p:SetParent(det)
		p:ClearAllPoints()
		p:SetPoint("TOPLEFT", (i - 1) * (pipW + PIP_GAP), -(y + 3))
		p:SetSize(pipW, pipH)
		p:SetShown(pips)
	end
	if pips then y = y + 3 + pipH end
	det:SetSize(W, y)
	det:ClearAllPoints()
	if f.preview then
		-- aperçu : à la largeur de la barre de vie au plus, et dans sa case (la case grandit d'autant)
		local sc = math.min(1, f.d.barW / W)
		det:SetScale(sc)
		det:SetPoint("TOPLEFT", f, "BOTTOMLEFT", inner(f.d) / sc, -6 / sc)
		f:GetParent():SetHeight(height(f.d) + 6 + y * sc)
	else
		local pos = s.pos.resource or { "CENTER", 0, -230, "CENTER" }
		det:SetPoint(pos[1], UIParent, pos[4] or pos[1], pos[2], pos[3])
	end
	det:SetShown(f.preview or s.playerShow ~= false)
end

-- Texte de la ressource (0.11.0) : dans la barre, au bout (côté vide) ou dessous ; suit la barre, même détachée.
local function placePowerText(f)
	local d, fs, bar = f.d, f.ptext, f.power
	local on = d.powerShow and bar:IsShown()
	fs:SetShown(on and true or false)
	if not on then return end
	local pos = d.powerPos or "end"
	T:SetFontSize(fs, "unitValue", d.powerSize or 10, d.font, pos == "inside" and "OUTLINE" or "")
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.9)
	fs:ClearAllPoints()
	if pos == "inside" then
		fs:SetPoint("CENTER", bar, "CENTER", 0, 0)
	elseif pos == "below" then
		if f.mirror then
			fs:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -2)
		else
			fs:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -2)
		end
	elseif f.mirror then
		fs:SetPoint("RIGHT", bar, "LEFT", -5, 0)
	else
		fs:SetPoint("LEFT", bar, "RIGHT", 5, 0)
	end
end

-- Place les barres du bloc (la vie en haut, puis ce qui est montré), le fond et les textures.
local function layout(f)
	local d, s = f.d, S()
	local W = d.barW
	local alpha = (s.trackAlpha or 78) / 100
	f.track:SetAlpha(alpha)
	local res = s.resource or "glued"
	local where = s.pips or "glued"
	if where == "left" and res ~= "tab" then where = "glued" end -- « à gauche » : seulement avec la languette

	setTexture(f.health, s.texture)
	local pTex = (s.powerTexture == nil or s.powerTexture == "same") and s.texture or s.powerTexture
	setTexture(f.power, pTex)
	setTexture(f.mana, pTex)
	f.mana.tex:SetVertexColor(T:RGB("mana"))

	-- ressource détachée (0.9.10) : ressource, mana et points dans leur propre barre, hors du cadre
	if detached(f) then
		layoutDetached(f, alpha)
		f.bottomY = d.hpH
		placeBelow(f)
		f.block:SetHeight(d.hpH)
	else
		attach(f)
		-- ressource ; y : bas de ce qui est soudé au bloc (sur son fond) ; « Ressource » coupée (cible de la cible) : rien
		local y, tabX, tabW
		f.power:SetShown(not d.noPower)
		if d.noPower then
			y = d.hpH
			if res == "tab" then res = "glued" end
		elseif res == "inset" then
			local ph = math.min(PW_H, d.hpH - 4)
			f.power:ClearAllPoints()
			f.power:SetPoint("BOTTOMLEFT", f.health, "BOTTOMLEFT", 2, 1)
			f.power:SetPoint("BOTTOMRIGHT", f.health, "BOTTOMRIGHT", -2, 1)
			f.power:SetHeight(ph)
			y = d.hpH
		elseif res == "tab" then
			tabW = math.floor(W * TAB_FRAC)
			tabX = W - TAB_INSET - tabW
			put(f, f.power, tabX, d.hpH, tabW, TAB_H)
			y = d.hpH
		else
			put(f, f.power, 0, d.hpH + 1, W, PW_H)
			y = d.hpH + 1 + PW_H
		end
		f.power.bg:SetShown(res ~= "glued")
		f.power.bg:SetAlpha(alpha)

		-- mana du druide en forme : sous la languette, ou sur toute la largeur
		local mana = showMana(f)
		f.mana:SetShown(mana)
		f.mana.bg:SetShown(mana and res == "tab")
		f.mana.bg:SetAlpha(alpha)
		if mana then
			if res == "tab" then
				put(f, f.mana, tabX, d.hpH + TAB_H + 1, tabW, MANA_H)
			else
				put(f, f.mana, 0, y + 1, W, MANA_H)
				y = y + 1 + MANA_H
			end
		end

		-- points de combo : soudés au bloc, à gauche de la languette, ou rangée séparée
		local pips = showPips(f)
		local x0, span, py = 2, W - 4, y + 2
		if where == "left" then
			span = tabX - 6
			x0 = 0
			py = d.hpH + 1 + math.floor((TAB_H - PIP_H) / 2)
		elseif where == "row" then
			x0, span, py = 0, W, y + ROW_GAP
		end
		local pipW = (span - (PIP_N - 1) * PIP_GAP) / PIP_N
		for i, p in ipairs(f.pips) do
			-- sur la cible (miroir), le premier point à droite et la place des points de l'autre côté
			local px
			if f.mirror then
				px = (W - x0 - span) + (PIP_N - i) * (pipW + PIP_GAP)
			else
				px = x0 + (i - 1) * (pipW + PIP_GAP)
			end
			p:ClearAllPoints()
			p:SetPoint("TOPLEFT", px, -py)
			p:SetWidth(pipW)
			p:SetShown(pips)
		end
		if pips and where == "glued" then y = y + 2 + PIP_H + 1 end
		-- bas de ce qui est montré (textes « dessous » juste en dessous) : languette et mana dessous, points en rangée
		local bottom = y
		if res == "tab" then bottom = math.max(bottom, d.hpH + TAB_H + (mana and (1 + MANA_H) or 0)) end
		if pips and where ~= "glued" then bottom = math.max(bottom, py + PIP_H) end
		f.bottomY = bottom
		placeBelow(f)
		f.block:SetHeight(y)
	end
	f.recent:SetShown(s.recent and true or false)

	local th = (f.unit == "target" and d.full and not f.preview) and (s.threshold or 0) or 0
	if f.preview and f.followsTarget then th = s.threshold or 0 end -- l'aperçu « cible » montre le trait pour qu'on le voie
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
	f.thresholdOn = th > 0 -- caché par updateHealth tant qu'un état est montré (déconnecté, mort...)
	f.threshold:SetShown(th > 0)
	f.thresholdBack:SetShown(th > 0)

	-- soins prévisionnels : accrochés au bout de la partie remplie de la vie (sa texture peut avoir changé)
	f.heal:ClearAllPoints()
	if f.mirror then
		f.heal:SetPoint("TOPRIGHT", f.health.tex, "TOPLEFT")
		f.heal:SetPoint("BOTTOMRIGHT", f.health.tex, "BOTTOMLEFT")
	else
		f.heal:SetPoint("TOPLEFT", f.health.tex, "TOPRIGHT")
		f.heal:SetPoint("BOTTOMLEFT", f.health.tex, "BOTTOMRIGHT")
	end
	f.heal:SetShown(s.heals and true or false)
	placePowerText(f)
end

---------------------------------------------------------------------------
-- Mise à jour
---------------------------------------------------------------------------
local function isDead(unit)
	local dead = call(_G.UnitIsDeadOrGhost, unit)
	return not Logic.IsSecret(dead) and dead == true -- (secret : rien de comparé)
end

-- État d'un joueur (0.14.0, docs/maquette-ui-etats.png, B) : « off » (déconnecté, relevé /hui etat : lisible),
-- « ghost », « dead » ; nil sinon.
local function unitState(unit)
	if plain(_G.UnitIsPlayer, unit) == true then
		local on = call(_G.UnitIsConnected, unit)
		if not Logic.IsSecret(on) and on == false then return "off" end
	end
	if isDead(unit) then return plain(_G.UnitIsGhost, unit) == true and "ghost" or "dead" end
end
local STATE = { off = { "plug", "UF_OFFLINE", "UF_OFFLINE_TIP" }, dead = { "skull", "UF_DEAD", "UF_DEAD_TIP" },
	ghost = { "ghost", "UF_GHOST", "UF_GHOST_TIP" } }

-- Vrai seulement pour un vrai « true » (valeur secrète, erreur : faux).
local function yes(fn, unit)
	local ok, v = pcall(function() return fn(unit) == true end)
	return ok and v
end

-- Icônes de groupe (0.12.0, docs/maquette-ui-icones-groupe.png, A) : chef, rôle, JcJ sur les coins du portrait,
-- marque de raid au-dessus ; ton cadre, la cible et la focalisation. Aperçus : un exemple.
local GROUP_UNITS = { player = true, target = true, focus = true }

-- Temps restant avant la fin du JcJ (ms), nil s'il est illisible.
local function pvpLeftMs()
	local ok, ms = pcall(_G.GetPVPTimer)
	if ok and type(ms) == "number" and not Logic.IsSecret(ms) and ms > 0 then return ms end
end

local function pvpLeftWord()
	local ms = pvpLeftMs()
	if not ms then return L.UF_PVP_ENDING end
	return L.UF_PVP_LEFT:format(math.max(1, math.ceil(ms / 60000)))
end

local updateGroup
function updateGroup(f)
	local box = f.iconBox
	local on = S().groupIcons ~= false and not f.d.noIcon and GROUP_UNITS[f.unit] and not (f.fake and f.fake.plain)
	local leader, role, roleWord, pvp, l, r, t, b, markWord, secretMark
	if on and f.preview then
		if f.followsTarget then
			role, roleWord = Logic.Role("TANK")
			pvp = true
			l, r, t, b, markWord = Logic.RaidMark(8)
		else
			leader = true
			role, roleWord = Logic.Role("HEALER")
			l, r, t, b, markWord = Logic.RaidMark(1)
		end
	elseif on then
		local unit = f.unit
		leader = yes(_G.UnitIsGroupLeader, unit)
		local okR, rr = pcall(function() return _G.UnitGroupRolesAssigned(unit) end)
		if okR and not Logic.IsSecret(rr) then role, roleWord = Logic.Role(rr) end
		pvp = yes(_G.UnitIsPVP, unit) or yes(_G.UnitIsPVPFreeForAll, unit)
		-- marque de raid : secrète, même hors combat (relevé /hui groupe, 0.12.0) ; le jeu la pose lui-même dans la
		-- texture (SetSpriteSheetCell accepte une valeur secrète), mais on ne sait pas laquelle (infobulle sans nom)
		local okM, mi = pcall(function() return _G.GetRaidTargetIndex(unit) end)
		if okM and Logic.IsSecret(mi) then
			secretMark = pcall(box.raid.icon.SetSpriteSheetCell, box.raid.icon, mi, 4, 4)
		elseif okM and mi then
			l, r, t, b, markWord = Logic.RaidMark(mi)
		end
	end
	if leader then
		box.leader.icon:SetTexture(T.tex.flag)
		box.leader.icon:SetVertexColor(T:RGB("gold"))
		box.leader.word = L.UF_LEADER
	end
	box.leader:SetShown(leader and true or false)
	if role then
		box.role.icon:SetTexture(T.tex[role])
		box.role.icon:SetVertexColor(T:RGB("text"))
		box.role.word = roleWord
	end
	box.role:SetShown(role ~= nil)
	-- JcJ coupé par /pvp : le jeu te garde JcJ 5 min ; blason estompé, temps restant dans l'infobulle, relu à la fin
	local ending = pvp and not f.preview and f.unit == "player" and yes(_G.IsPVPTimerRunning)
	if pvp then
		box.pvp.icon:SetTexture(T.tex.shield)
		box.pvp.icon:SetVertexColor(T:RGB("loss"))
		box.pvp:SetAlpha(ending and 0.4 or 1)
		box.pvp.word = L.UF_PVP
		box.pvp.wordFn = ending and pvpLeftWord or nil
	end
	if ending then
		local ms = pvpLeftMs()
		if ms and not f.pvpTimer then
			f.pvpTimer = true
			_G.C_Timer.After(ms / 1000 + 1, function()
				f.pvpTimer = nil
				updateGroup(f)
			end)
		end
	end
	box.pvp:SetShown(pvp and true or false)
	if l then
		box.raid.icon:SetTexCoord(l, r, t, b)
		box.raid.word = markWord
	end
	if secretMark then box.raid.word = L.UF_MARK_ANY end
	box.raid:SetShown(l ~= nil or secretMark == true)
end

local updateThreat

-- Nom, ligne d'infos, couleur, icône.
local function updateIdentity(f)
	local unit = f.unit
	if not _G.UnitExists(unit) then return end
	local fk = f.fake -- mode test : fausses données (aperçu du mode édition)
	-- (secrets en combat pour certaines unités : plain les écarte)
	local isPlayer = not fk and plain(_G.UnitIsPlayer, unit) == true
	local className, classFile
	if not fk then className, classFile = plain(_G.UnitClass, unit) end
	local reaction = fk and fk.reaction or plain(_G.UnitReaction, unit, "player")
	local tapped = not fk and plain(_G.UnitIsTapDenied, unit) == true
	local state = not fk and unitState(unit) or nil
	local dead = state ~= nil -- déconnecté, mort, fantôme : tout en gris
	local color = Logic.UnitColor(isPlayer, classFile, reaction, tapped)
	f.color = color

	local name = fk and fk.name or call(_G.GetUnitName, unit, true) or call(_G.UnitName, unit) -- nom complet
	f.lastName = name
	f.name:SetText(name or "")
	-- (dans la barre de vie, de sa couleur : en blanc)
	-- cible de la cible : « C'est toi » (0.9.4) : nom en turquoise quand la cible te regarde (aperçu : en exemple)
	local nameColor = color
	if unit == "targettarget" or (f.preview and f.d == DIMS.targettarget) then
		local me = f.preview
		if not me then
			local ok, v = pcall(function() return _G.UnitIsUnit("targettarget", "player") == true end)
			me = ok and v
		end
		if me and S().totYou ~= false then nameColor = "accent" end
	end
	f.name:SetTextColor(T:RGB(dead and "text3" or (f.d.namePos == "inside" and "white") or nameColor))
	f.name:SetWidth(0)
	if f.d.showInfo then
		if fk then
			f.info:SetText(Logic.Info(false, fk.level, nil, fk.class, fk.creature, true))
		else
			f.info:SetText(Logic.Info(isPlayer, plain(_G.UnitLevel, unit), className, plain(_G.UnitClassification, unit),
				plain(_G.UnitCreatureType, unit), true)) -- rang : pastille sur le portrait (0.9.3)
		end
		-- nom raccourci (« ... ») s'il pousserait la ligne d'infos sous les chiffres de la vie (0.3.1)
		-- (les chiffres ne comptent que s'ils sont à la même place que le nom)
		local vw = (VALUES_W[f.d.numbers or S().numbers] or VALUES_W.values) * (f.d.valueSize or 10) / 10
		local hasValues = f.d.full or f.d.numbers ~= nil
		local values = (hasValues and f.d.namePos == f.d.valuePos) and vw + 8 or 0
		if hasValues and f.d.namePos == "inside" and f.d.valuePos == "center" then values = f.d.barW / 2 + vw / 2 + 4 end
		local info = (f.info:IsShown() and f.d.infoPos == f.d.namePos) and f.info:GetStringWidth() + 6 or 0
		local resting = unit == "player" and S().playerStatus and call(_G.IsResting) == true
			and (f.d.infoPos == f.d.namePos or f.d.infoPos == "hidden")
		local room = f.d.barW - values - info - (resting and (REST_W * (f.d.infoSize or 10) / 10 + 7) or 0)
		-- nom secret (en combat, selon l'unité) : sa largeur l'est aussi ; la place est donnée telle quelle
		local nw = secretFree(f.name:GetStringWidth())
		if not nw or nw > room then f.name:SetWidth(math.max(40, room)) end
	else
		local nw = secretFree(f.name:GetStringWidth())
		if not nw or nw > f.d.barW then f.name:SetWidth(f.d.barW) end
	end

	-- pastille de rang (réglage « Élite, rare, boss », Cible) ; aperçu de la cible : un exemple (élite)
	local rk, rkColor, rkWord
	if S().targetRank ~= false and not f.d.noIcon then
		if f.preview then
			if f.followsTarget then rk, rkColor, rkWord = "star", "gold", L.UF_ELITE end
		elseif unit ~= "player" and not isPlayer then
			rk, rkColor, rkWord = Logic.Rank(plain(_G.UnitClassification, unit))
		end
	end
	local rank = f.iconBox.rank
	if rk then
		rank.icon:SetTexture(T.tex[rk])
		rank.icon:SetVertexColor(T:RGB(rkColor))
		rank.word = rkWord
	end
	rank:SetShown(rk ~= nil)
	updateGroup(f)

	local box, c = f.iconBox, T:Color(dead and "label" or color)
	box.border:SetVertexColor(c.r, c.g, c.b)
	box.glow:SetVertexColor(c.r, c.g, c.b, dead and 0 or 0.35)
	box.veil:SetColorTexture(c.r, c.g, c.b, 0.12)
	updateThreat(f, true)
	if fk then
		box.icon:SetTexture(fk.icon)
		box.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	elseif isPlayer and classFile and f.d.iconMode ~= "portrait" then
		box.icon:SetTexture("Interface\\Icons\\ClassIcon_" .. classFile)
		box.icon:SetTexCoord(0, 1, 0, 1)
	else
		call(_G.SetPortraitTexture, box.icon, unit) -- portrait du jeu (rond) : on garde le centre
		box.icon:SetTexCoord(0.15, 0.85, 0.15, 0.85)
	end
	if box.icon.SetDesaturation then box.icon:SetDesaturation(dead and 1 or 0.3) end
	-- pastille d'état au milieu du portrait, le portrait presque effacé dessous ; infobulle : l'état
	local st = state and STATE[state]
	box.icon:SetAlpha(st and 0.25 or 1)
	if st then
		box.state.icon:SetTexture(T.tex[st[1]])
		box.state.icon:SetVertexColor(T:RGB("text"))
		box.state.word = L[st[3]]
	end
	box.state:SetShown(st ~= nil)
end

-- Menace (0.13.0, docs/maquette-ui-menace.png, A) : ton portrait prend la couleur de ta menace (or : tu vas la
-- prendre, orange : de justesse, rouge : le monstre te tape) ; ton pourcentage sur la cible, sous son portrait.
-- Lisible même en combat (relevé /hui menace). Aperçus : un exemple (or, 87 %).
-- fromIdentity : appelé par updateIdentity, qui vient de repeindre le portrait.
local function threatShown()
	local s = S()
	if s.threat == false then return false end
	if s.threatGroup ~= false then return yes(_G.IsInGroup) end
	return true
end

function updateThreat(f, fromIdentity)
	local s, box = S(), f.iconBox
	if not f.followsTarget and f.unit == "player" then
		local level
		if s.threat ~= false and not f.d.noIcon then
			if f.preview then
				level = not (f.fake and f.fake.plain) and 1 or nil
			elseif threatShown() then
				local ok, v = pcall(_G.UnitThreatSituation, "player")
				if ok and not Logic.IsSecret(v) then level = v end
			end
		end
		local col = Logic.Threat(level)
		if col then
			local c = T:Color(col)
			box.border:SetVertexColor(c.r, c.g, c.b)
			box.glow:SetVertexColor(c.r, c.g, c.b, 0.6)
			box.veil:SetColorTexture(c.r, c.g, c.b, 0.12)
			f.threatCol = col
		elseif f.threatCol then
			f.threatCol = nil
			if not fromIdentity then updateIdentity(f) end -- couleurs d'avant
		end
	end
	if not f.followsTarget then return end
	local text, col, word
	if s.threat ~= false and not f.d.noIcon then
		if f.preview then
			col, word = Logic.Threat(1)
			text = Logic.ThreatPercent(87)
		elseif f.unit == "target" and threatShown() and yes(function() return _G.UnitCanAttack("player", "target") end) then
			local ok, _, level, pct = pcall(_G.UnitDetailedThreatSituation, "player", "target")
			if ok and not Logic.IsSecret(level) and not Logic.IsSecret(pct) then
				col, word = Logic.Threat(level)
				text = col and Logic.ThreatPercent(pct)
			end
		end
	end
	local th = f.threat
	if text then
		th.text:SetText(text)
		th.text:SetTextColor(T:RGB(col))
		th:SetSize(math.max(1, th.text:GetStringWidth()), math.max(1, th.text:GetStringHeight()))
		th.word = L.UF_THREAT_TIP:format(text, word)
	end
	th:SetShown(text ~= nil)
end

local function interp()
	local E = _G.Enum
	return E and E.StatusBarInterpolation and E.StatusBarInterpolation.ExponentialEaseOut
end

-- Couleur de base d'une barre de vie (réglage « Couleur de la vie », Général) : celle de la classe (ou de l'humeur
-- d'un monstre), sombre, ou la couleur d'Hydre (turquoise : choix du joueur, 09/12/2026). Rouge adouci sous 25 %.
local function healthBase(f)
	local mode = S().hpColor
	if mode == "dark" then return "barDark" end
	if mode == "hydre" then return "accent" end
	return f.color or "text"
end

-- instant : nouvelle unité (pas de dégâts récents à montrer)
local function updateHealth(f, instant)
	local unit = f.unit
	if not _G.UnitExists(unit) then return end
	local fk = f.fake
	local hp, hpMax
	if fk then
		hp, hpMax = fk.hp, fk.hpMax
		unit = nil -- (calculs sur ces chiffres, pas sur l'unité)
	else
		hp, hpMax = call(_G.UnitHealth, unit), call(_G.UnitHealthMax, unit)
	end
	local state = not fk and unitState(f.unit) or nil
	-- trait de seuil (cible) : caché tant qu'un état est montré (0.14.0)
	f.threshold:SetShown(f.thresholdOn and not state or false)
	f.thresholdBack:SetShown(f.thresholdOn and not state or false)
	if f.health.edge then f.health.edge:SetShown(f.health.texKey == "liquid" and not state) end
	if state then
		f.health:SetValue(0)
		f.recent:SetValue(0)
		f.heal:SetValue(0)
		f.cur:SetText(L[STATE[state][2]])
		f.cur:SetTextColor(T:RGB("text3"))
		f.max:SetText("")
		return
	end
	if hpMax ~= nil then
		f.health:SetMinMaxValues(0, hpMax)
		f.recent:SetMinMaxValues(0, hpMax)
		f.heal:SetMinMaxValues(0, hpMax)
	end
	if S().heals then f.heal:SetValue(not fk and call(_G.UnitGetIncomingHeals, unit) or 0) end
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
	f.health.tex:SetVertexColor(healthRGB(unit, healthBase(f), hp, hpMax))
	if not (f.d.full or f.d.numbers) then return end

	local numbers = f.d.numbers or S().numbers
	if f.d.valuePos == "center" then
		-- au centre : une seule ligne, centrée dans la barre
		if numbers == "percent" then
			f.cur:SetFormattedText("%d %%", healthPercent(unit, hp, hpMax))
		elseif numbers == "both" then
			f.cur:SetFormattedText("%s / %s  ·  %d %%", Logic.Number(hp), Logic.Number(hpMax),
				healthPercent(unit, hp, hpMax))
		else
			f.cur:SetFormattedText("%s / %s", Logic.Number(hp), Logic.Number(hpMax))
		end
		f.max:SetText("")
	elseif numbers == "percent" then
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

-- Pourcentage de la ressource : calculé hors combat ; en combat (valeur secrète), demandé au jeu s'il sait le faire.
local function powerPercent(unit, pType, p, pMax)
	if readable(p, pMax) then return math.floor(p / pMax * 100 + 0.5) end
	local CC = _G.CurveConstants
	if CC and CC.ScaleTo100 and _G.UnitPowerPercent then
		local ok, v = pcall(_G.UnitPowerPercent, unit, pType, false, CC.ScaleTo100)
		if ok and v ~= nil then return v end
	end
end

-- Coût du sort que tu lances (0.11.0) : n° du sort (nil : rien, ou un sort canalisé, déjà payé).
local costSpell

-- mx : ton maximum, lu auprès du jeu (relevé /hui cout, 0.11.0 : la barre qui a reçu une valeur secrète rend des
-- bornes secrètes, alors que UnitPowerMax reste lisible pour toi)
local function showCost(bar, cost, mx)
	if Logic.IsSecret(mx) or type(mx) ~= "number" or mx <= 0 then return "maximum illisible" end
	local c = bar.cost
	c:ClearAllPoints()
	if bar.mirror then
		c:SetPoint("TOPLEFT", bar.tex, "TOPLEFT")
		c:SetPoint("BOTTOMLEFT", bar.tex, "BOTTOMLEFT")
	else
		c:SetPoint("TOPRIGHT", bar.tex, "TOPRIGHT")
		c:SetPoint("BOTTOMRIGHT", bar.tex, "BOTTOMRIGHT")
	end
	local w = math.max(1, bar:GetWidth() * math.min(1, cost / mx))
	c:SetWidth(w)
	c:Show()
	return ("montré : %d sur %d, %d px"):format(cost, mx, w)
end

-- Coûts du sort (C_Spell, ou l'ancienne fonction) : liste de { type, cost, ... }.
local function spellCosts(id)
	local C = _G.C_Spell
	local fn = (C and C.GetSpellPowerCost) or _G.GetSpellPowerCost
	if not fn then return nil, "pas de GetSpellPowerCost" end
	local ok, costs = pcall(fn, id)
	if not ok then return nil, "GetSpellPowerCost refusé" end
	if type(costs) ~= "table" then return nil, "GetSpellPowerCost : " .. tostring(costs) end
	return costs
end

-- f.costWhy : ce qui s'est passé au dernier essai (relevé /hui cout).
local function updateCost(f)
	f.power.cost:Hide()
	f.mana.cost:Hide()
	if f.unit ~= "player" or f.preview then return end
	if S().powerCost == false then f.costWhy = "réglage coupé" return end
	if not costSpell then f.costWhy = "pas de sort en cours" return end
	local costs, why = spellCosts(costSpell)
	if not costs then f.costWhy = why return end
	local pType = call(_G.UnitPowerType, "player")
	if Logic.IsSecret(pType) then pType = nil end
	f.costWhy = ("sort %s : %d coût(s), ressource %s"):format(tostring(costSpell), #costs, tostring(pType))
	for _, c in ipairs(costs) do
		local cost, kind = c.cost, c.type
		if Logic.IsSecret(cost) or Logic.IsSecret(kind) then
			f.costWhy = f.costWhy .. " · coût secret"
		elseif type(cost) == "number" and cost > 0 then
			local res
			if kind == pType and f.power:IsShown() then
				res = showCost(f.power, cost, call(_G.UnitPowerMax, "player", pType))
			elseif kind == 0 and f.mana:IsShown() then
				res = showCost(f.mana, cost, call(_G.UnitPowerMax, "player", 0))
			else
				res = "pas de barre pour ce type"
			end
			f.costWhy = ("%s · type %s coût %s : %s"):format(f.costWhy, tostring(kind), tostring(cost), res or "?")
		else
			f.costWhy = ("%s · type %s coût %s (%s %%)"):format(f.costWhy, tostring(kind), tostring(cost),
				tostring(c.costPercent))
		end
	end
end

-- Ton sort en cours : relu à chaque évènement d'incantation (début, fin, interrompu...).
local function readCost()
	local ok, name, _, _, _, _, _, _, _, spellID = pcall(_G.UnitCastingInfo, "player")
	costSpell = (ok and name and not Logic.IsSecret(spellID)) and spellID or nil
	for _, f in ipairs(all) do
		if f.unit == "player" and not f.preview then updateCost(f) end
	end
end

local function updatePower(f)
	local unit = f.unit
	if not _G.UnitExists(unit) then return end
	local fk = f.fake
	local pType, p, pMax
	if fk then
		pType, p, pMax = fk.pType, fk.p, fk.pMax
	else
		pType = call(_G.UnitPowerType, unit)
		p, pMax = call(_G.UnitPower, unit), call(_G.UnitPowerMax, unit)
	end
	if pMax ~= nil then f.power:SetMinMaxValues(0, pMax) end
	if p ~= nil then f.power:SetValue(p) end
	f.power.tex:SetVertexColor(T:RGB(Logic.PowerColor(pType)))
	if f.mana:IsShown() then
		local m, mMax = call(_G.UnitPower, unit, 0), call(_G.UnitPowerMax, unit, 0)
		if mMax ~= nil then f.mana:SetMinMaxValues(0, mMax) end
		if m ~= nil then f.mana:SetValue(m) end
	end
	local fs = f.ptext
	if fs:IsShown() then
		local fmt = f.d.powerFormat or "value"
		local pc = fmt == "percent" and powerPercent(unit, pType, p, pMax) or nil
		if pc ~= nil then
			fs:SetFormattedText("%d %%", pc)
		elseif fmt == "both" then
			fs:SetFormattedText("%s / %s", Logic.Number(p), Logic.Number(pMax))
		else
			fs:SetText(Logic.Number(p)) -- (pourcentage que le jeu ne donne pas : la valeur)
		end
	end
	if costSpell then updateCost(f) end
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
	if f.unit ~= "player" or not f.d.full or f.mirror then return end
	if not S().playerStatus then
		f.combat:Hide()
		f.rest:Hide()
		return
	end
	local combat = InCombatLockdown() or call(_G.UnitAffectingCombat, "player") == true
	local resting = call(_G.IsResting) == true
	f.combat:SetShown(combat)
	f.rest:ClearAllPoints()
	f.rest:SetPoint("BOTTOMLEFT", f.info:IsShown() and f.info or f.name, "BOTTOMRIGHT", 7, 0)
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
-- Réglages de la sous-rubrique Joueur » dimensions des cadres.
local function applyDims()
	local s = S()
	local p = DIMS.player
	p.barW, p.hpH = s.playerWidth or BIG.barW, s.playerHeight or BIG.hpH
	p.noIcon = s.playerIcon == "none"
	p.iconMode = s.playerIcon
	DIMS.pet.barW = s.petWidth or SMALL.barW
	-- cible de la cible (0.9.4, demande du joueur : plus simple) : sans portrait, nom et « Mage lvl. 8 »
	local tt = DIMS.targettarget
	tt.noIcon, tt.showInfo = true, true
	tt.barW, tt.hpH = s.totWidth or SMALL.barW, s.totHeight or SMALL.hpH
	tt.noPower = s.totPower == false
	-- chiffres de la vie (0.9.5) : aucun, pourcentage ou montant (nil : pas de chiffres)
	tt.numbers = (s.totNumbers == "percent" or s.totNumbers == "values") and s.totNumbers or nil
	DIMS.player.showInfo, DIMS.target.showInfo = true, true
	-- focalisation (0.9.6) : comme la cible de la cible (sans portrait, nom et « Mage lvl. 8 »)
	local fo = DIMS.focus
	fo.noIcon, fo.showInfo = true, true
	fo.barW, fo.hpH = s.focusWidth or SMALL.barW, s.focusHeight or SMALL.hpH
	fo.noPower = s.focusPower == false
	fo.numbers = (s.focusNumbers == "percent" or s.focusNumbers == "values") and s.focusNumbers or nil
	-- sous-rubrique Cible (0.9.0) ; icône « auto » : classe pour un joueur, portrait pour un monstre
	local t = DIMS.target
	t.barW, t.hpH = s.targetWidth or BIG.barW, s.targetHeight or BIG.hpH
	t.noIcon = s.targetIcon == "none"
	t.iconMode = s.targetIcon == "portrait" and "portrait" or "class"
	-- textes, propres à chaque cadre (0.8.7) : le haut du cadre suit la taille du nom
	for unit, d in pairs(DIMS) do
		-- portrait : sa taille d'avant au moins, aussi haut que la barre de vie quand elle est plus haute (0.8.10)
		d.icon = math.max((d.full and BIG or SMALL).icon, d.hpH)
		local t = textSet(unit)
		local nameSize = t.nameSize
		d.nameSize, d.infoSize, d.valueSize = nameSize, t.infoSize, t.valueSize
		d.nameH = math.max((d.full and BIG or SMALL).nameH, nameSize + 3)
		-- places des textes : la place au-dessus ou dessous n'est gardée que si un texte y est
		d.namePos, d.infoPos, d.valuePos = t.namePos, t.infoPos, t.valuePos
		d.font = t.font
		d.powerShow, d.powerFormat, d.powerPos, d.powerSize = t.powerShow, t.powerFormat, t.powerPos, t.powerSize
		local valuePos = (d.full or d.numbers) and d.valuePos or nil -- petits cadres : chiffres seulement choisis
		local infoPos = d.showInfo and d.infoPos or nil
		local above = d.namePos == "above" or valuePos == "above" or infoPos == "above"
		local below = d.namePos == "below" or valuePos == "below" or infoPos == "below"
		d.topH = above and (d.nameH + 4) or 3
		d.belowH = below and (math.max(nameSize, d.valueSize, d.infoSize) + 4) or 0
	end
end

local applyShownRef -- applyShown, défini plus bas
local placeCastsRef -- placeCasts (barres d'incantation), défini plus bas

-- « En miroir » (sous-rubrique Cible, 0.9.0) : icône à droite, barres qui se vident vers la droite ; coupé, comme
-- ton cadre. Les places (icône, bloc, textes, points) suivent dans resize et layout.
local function setMirror(f, m)
	if f.mirror == m then return end
	f.mirror = m
	for _, bar in ipairs({ f.recent, f.health, f.heal, f.power, f.mana }) do
		if bar.SetReverseFill then bar:SetReverseFill(m) end
		bar.mirror = m
	end
	f.name:SetJustifyH(m and "RIGHT" or "LEFT")
end

-- Contour des affaiblissements que tu peux dissiper, sur ton cadre et celui de la cible (0.41.0, comme les cadres de
-- groupe : contour, voile léger, pulsation ; dessiné par le conteneur d'effets du jeu, aussi en combat)
local DISPEL_KEY = { player = "playerDispel", target = "targetDispel" }
local function dispelFrame(f)
	local key = DISPEL_KEY[f.unit]
	local GK = UI.GroupKit
	if f.preview or not key or not GK then return end
	if not f.dispelHost then
		f.dispelHost = CreateFrame("Frame", nil, f.block)
		f.dispelHost:SetAllPoints(f.block)
		f.dispelHost:SetFrameLevel(f.health:GetFrameLevel() + 6)
	end
	local w, h = f.block:GetWidth(), f.block:GetHeight()
	if not (w and h and w > 0 and h > 0) then return end
	GK.dispelBoxFor(f, S()[key] ~= false, math.floor(w + 0.5), math.floor(h + 0.5), f.block, f.dispelHost)
end

local function refreshAll()
	applyDims()
	for _, f in ipairs(all) do
		if f.followsTarget then setMirror(f, S().targetMirror ~= false) end
		resize(f)
		layout(f)
		updateAll(f)
		dispelFrame(f)
	end
	if applyShownRef then applyShownRef() end
	if placeCastsRef then placeCastsRef() end
end

---------------------------------------------------------------------------
-- Cadres du jeu : rangés dans un cadre invisible, rendus tels quels.
---------------------------------------------------------------------------
local hidden
local GAME = { "PlayerFrame", "TargetFrame", "ComboFrame", "PetFrame", "TargetFrameToT", "FocusFrame",
	"PlayerCastingBarFrame" }
local saved = {} -- [nom] = parent d'avant

-- names : ceux à cacher (tous si absent)
local function hideGame(names)
	hidden = hidden or CreateFrame("Frame")
	hidden:Hide()
	for _, name in ipairs(names or GAME) do
		local g = _G[name]
		if g and not saved[name] then
			saved[name] = g:GetParent() or UIParent
			g:SetParent(hidden)
		end
	end
end

-- names : ceux à rendre (tous si absent)
local function showGame(names)
	names = names or GAME
	for i = #names, 1, -1 do
		local name = names[i]
		local g = _G[name]
		if g and saved[name] then g:SetParent(saved[name]) end
		saved[name] = nil
	end
end

-- « Montrer » (sous-rubrique Joueur) : ton cadre et celui du familier, ou ceux du jeu rendus à leur place.
-- Cadres protégés : hors combat seulement.
local function applyShown()
	if not (el and el.on and frames.player) then return end
	UI:AfterCombat(function()
		if not el.on then return end
		local s = S()
		if s.playerShow then
			hideGame({ "PlayerFrame" })
			frames.player:Show()
		else
			frames.player:Hide()
			showGame({ "PlayerFrame" })
		end
		-- cible : coupé, le cadre du jeu revient (avec ses points de combo) ; sa cible reste la nôtre
		if s.targetShow ~= false then
			hideGame({ "TargetFrame", "ComboFrame" })
			_G.RegisterUnitWatch(frames.target)
		else
			_G.UnregisterUnitWatch(frames.target)
			frames.target:Hide()
			showGame({ "TargetFrame", "ComboFrame" })
		end
		-- cible de la cible : coupé, celle du jeu revient (visible avec le cadre de cible du jeu)
		if s.totShow ~= false then
			hideGame({ "TargetFrameToT" })
			_G.RegisterUnitWatch(frames.targettarget)
		else
			_G.UnregisterUnitWatch(frames.targettarget)
			frames.targettarget:Hide()
			showGame({ "TargetFrameToT" })
		end
		place(frames.targettarget)
		-- focalisation (0.9.6) : coupé, celle du jeu revient
		if s.focusShow ~= false then
			hideGame({ "FocusFrame" })
			_G.RegisterUnitWatch(frames.focus)
		else
			_G.UnregisterUnitWatch(frames.focus)
			frames.focus:Hide()
			showGame({ "FocusFrame" })
		end
		if s.petShow then
			hideGame({ "PetFrame" })
			_G.RegisterUnitWatch(frames.pet)
		else
			_G.UnregisterUnitWatch(frames.pet)
			frames.pet:Hide()
			showGame({ "PetFrame" })
		end
	end)
end
applyShownRef = applyShown

---------------------------------------------------------------------------
-- Barres d'incantation (0.9.8, docs/maquette-ui-cadres-sous-pages.png) : icône du sort, barre fine, nom du sort à
-- gauche, temps restant à droite. La tienne : couleur de ta classe, latence au bout ; cible et focalisation : or
-- (interruptible) ou gris (« non interruptible ») ; interrompue : rouge adouci un instant. Valeurs secrètes (sort
-- d'un monstre en combat) : bornes et position données au jeu, ni calcul ni comparaison ; temps caché.
---------------------------------------------------------------------------
local CAST_KEEP = 0.6 -- interrompue : la barre reste un instant
local casts = {}      -- [unité] = barre (player, target, focus)
local isSecret = Logic.IsSecret

local function makeCast(parent)
	local c = CreateFrame("Frame", nil, parent)
	c:SetHeight(CAST_ICON)
	-- icône habillée : liseré de la couleur de la barre, coins arrondis
	local box = CreateFrame("Frame", nil, c)
	box:SetSize(CAST_ICON, CAST_ICON)
	box:SetPoint("BOTTOMLEFT")
	c.box = box
	local outer = box:CreateMaskTexture()
	outer:SetTexture(T.tex.roundMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	outer:SetAllPoints()
	local mask = box:CreateMaskTexture()
	mask:SetTexture(T.tex.roundMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetPoint("TOPLEFT", 1, -1)
	mask:SetPoint("BOTTOMRIGHT", -1, 1)
	c.border = box:CreateTexture(nil, "BORDER")
	c.border:SetAllPoints()
	c.border:SetColorTexture(1, 1, 1)
	c.border:AddMaskTexture(outer)
	local back = box:CreateTexture(nil, "BORDER", nil, 1)
	back:SetPoint("TOPLEFT", 1, -1)
	back:SetPoint("BOTTOMRIGHT", -1, 1)
	back:SetColorTexture(T:RGB("tile"))
	back:AddMaskTexture(mask)
	c.icon = box:CreateTexture(nil, "ARTWORK")
	c.icon:SetAllPoints(back)
	c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	c.icon:AddMaskTexture(mask)

	c.bar = CreateFrame("StatusBar", nil, c)
	c.bar:SetStatusBarTexture(T.tex.plain)
	c.bar.tex = c.bar:GetStatusBarTexture()
	c.bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", CAST_GAP, 0)
	c.bar:SetPoint("BOTTOMRIGHT")
	c.bar:SetHeight(CAST_H)
	c.bar:SetMinMaxValues(0, 1)
	c.bg = c.bar:CreateTexture(nil, "BACKGROUND")
	c.bg:SetAllPoints()
	decorate(c, c.bar)
	decorateIcon(box)
	-- latence : fin de la barre en rouge sombre (tu peux déjà relancer)
	c.lat = c.bar:CreateTexture(nil, "OVERLAY")
	c.lat:SetColorTexture(T:RGB("loss"))
	c.lat:SetAlpha(0.35)
	c.lat:SetPoint("TOPRIGHT")
	c.lat:SetPoint("BOTTOMRIGHT")
	c.lat:Hide()

	c.name = Widgets:Text(c, "unitValue", "text")
	c.name:SetPoint("BOTTOMLEFT", c.bar, "TOPLEFT", 0, 3)
	c.shield = Widgets:Text(c, "unitInfo", "text3", L.UF_CAST_SHIELD)
	c.shield:SetPoint("BOTTOMLEFT", c.name, "BOTTOMRIGHT", 8, 0)
	c.time = Widgets:Text(c, "unitValue", "text2")
	c.time:SetPoint("BOTTOMRIGHT", c.bar, "TOPRIGHT", 0, 3)
	for _, fs in ipairs({ c.name, c.shield, c.time }) do
		fs:SetShadowOffset(1, -1)
		fs:SetShadowColor(0, 0, 0, 0.9)
	end
	c.gen = 0
	c:Hide()
	return c
end

-- Couleur et sens : incantation » la barre se remplit ; canalisation » elle se vide (fond coloré, partie passée
-- sombre, remplie depuis la droite : sans calcul, valeurs secrètes comprises).
local function paintCast(c, colorName, channel)
	local r, g, b = T:RGB(colorName)
	c.border:SetVertexColor(r, g, b)
	if c.bar.SetReverseFill then c.bar:SetReverseFill(channel and true or false) end
	if channel then
		c.bg:SetColorTexture(r, g, b)
		c.bar.tex:SetVertexColor(T:RGB("track"))
	else
		c.bg:SetColorTexture(T:RGB("track"))
		c.bar.tex:SetVertexColor(r, g, b)
	end
end

-- Aperçu : un état figé (part remplie frac, latence lat en part de la barre).
local function staticCast(c, name, time, frac, colorName, lat, shield, icon)
	paintCast(c, colorName, false)
	c.bar:SetMinMaxValues(0, 1)
	c.bar:SetValue(frac)
	c.name:SetText(name)
	c.time:SetText(time or "")
	c.shield:SetShown(shield and true or false)
	c.icon:SetTexture(icon)
	c.lat:SetShown(lat and lat > 0 or false)
	if lat and lat > 0 then c.lat:SetWidth(math.max(1, c.bar:GetWidth() * lat)) end
	c.live = false
	c:Show()
end

-- Hauteur de la barre et icône du sort (0.9.9) : l'icône couvre la barre et le texte au-dessus, 18 px au moins.
-- Rend la place prise par l'icône (0 sans icône).
local function sizeCast(c, h, icon)
	local is = math.max(CAST_ICON, h + 10)
	c:SetHeight(icon and is or (h + 14))
	c.box:SetShown(icon and true or false)
	c.box:SetSize(is, is)
	c.bar:ClearAllPoints()
	if icon then
		c.bar:SetPoint("BOTTOMLEFT", c.box, "BOTTOMRIGHT", CAST_GAP, 0)
	else
		c.bar:SetPoint("BOTTOMLEFT")
	end
	c.bar:SetPoint("BOTTOMRIGHT")
	c.bar:SetHeight(h)
	return icon and (is + CAST_GAP) or 0
end

local function castSet(unit) return Logic.CastSet(S(), unit) end

local function hideCast(c)
	c.live, c.fake = false, nil
	c.gen = c.gen + 1
	c:Hide()
end

local function castOn(unit) return castSet(unit).show ~= false end

-- Mode test : ta barre lance un faux sort, en boucle (2,5 s)
local FAKE_CAST_MS = 2500
local function fakeCast(c)
	local _, classFile = call(_G.UnitClass, "player")
	paintCast(c, classFile or "text", false)
	local now = _G.GetTime() * 1000
	c.bar:SetMinMaxValues(now, now + FAKE_CAST_MS)
	c.name:SetText(L.UF_CAST_EX_SPELL1)
	c.icon:SetTexture(135915)
	c.shield:Hide()
	c.lat:Hide()
	c.endMS = now + FAKE_CAST_MS
	c.live, c.fake = true, true
	c.gen = c.gen + 1
	c:Show()
end

local function castTick(c)
	if not c.live then return end
	local now = _G.GetTime() * 1000
	if c.fake and now >= c.endMS then return fakeCast(c) end
	c.bar:SetValue(now)
	if c.endMS and not isSecret(c.endMS) then
		c.time:SetText(Logic.CastTime((c.endMS - now) / 1000, _G.GetLocale and _G.GetLocale() == "frFR"))
	end
end

-- Ce que lance l'unité : nom, icône, début, fin (ms), non interruptible, canalisation ; nil si rien.
local function readCast(unit)
	local ok, name, _, texture, startMS, endMS, _, _, shield = pcall(_G.UnitCastingInfo, unit)
	if ok and (isSecret(name) or name ~= nil) then return name, texture, startMS, endMS, shield, false end
	local ok2, name2, _, texture2, start2, end2, _, shield2 = pcall(_G.UnitChannelInfo, unit)
	if ok2 and (isSecret(name2) or name2 ~= nil) then return name2, texture2, start2, end2, shield2, true end
	return nil
end

-- Relit ce que lance l'unité : incantation, sinon canalisation ; rien » barre cachée.
local function startCast(unit)
	local c = casts[unit]
	if not c then return end
	if not castOn(unit) or not _G.UnitExists(unit) then return hideCast(c) end
	local name, texture, startMS, endMS, shield, channel = readCast(unit)
	if not (isSecret(name) or name ~= nil) then return hideCast(c) end
	local color
	if unit == "player" then
		local _, classFile = call(_G.UnitClass, "player")
		color = classFile or "text"
		shield = false
	elseif isSecret(shield) then
		color, shield = "gold", false -- inconnu en combat : comme un sort interruptible
	else
		color = shield and "label" or "gold"
	end
	paintCast(c, color, channel)
	pcall(c.bar.SetMinMaxValues, c.bar, startMS, endMS)
	c.name:SetText(name)
	c.icon:SetTexture(texture)
	c.shield:SetShown(shield and true or false)
	c.endMS = endMS
	c.fake = nil
	c.time:SetText("")
	-- latence (la tienne, incantation) : part de la barre que prend l'aller-retour vers le serveur
	local lat = 0
	if unit == "player" and not channel and S().castLatency ~= false and not isSecret(startMS) and not isSecret(endMS)
		and endMS and startMS and endMS > startMS then
		local _, _, home, world = call(_G.GetNetStats)
		lat = math.min(1, math.max(home or 0, world or 0) / (endMS - startMS))
	end
	c.lat:SetShown(lat > 0)
	if lat > 0 then c.lat:SetWidth(math.max(1, c.bar:GetWidth() * lat)) end
	c.live = true
	c.gen = c.gen + 1
	c:Show()
	castTick(c)
end

local function stopCast(unit, interrupted)
	local c = casts[unit]
	if not (c and c:IsShown()) then return end
	if not interrupted then return hideCast(c) end
	c.live = false
	paintCast(c, "loss", false)
	c.bar:SetMinMaxValues(0, 1)
	c.bar:SetValue(1)
	c.name:SetText(L.UF_CAST_INTERRUPTED)
	c.time:SetText("")
	c.shield:Hide()
	c.lat:Hide()
	c.gen = c.gen + 1
	local gen = c.gen
	_G.C_Timer.After(CAST_KEEP, function()
		if c.gen == gen then hideCast(c) end
	end)
end

local CAST_POS = { "CENTER", 0, -180, "CENTER" } -- la tienne, au centre de l'écran : place par défaut

-- Places : la tienne sous ton cadre (s'il est montré) ou au centre de l'écran ; cible et focalisation sous leur
-- cadre, alignées sur la barre de vie. La barre du jeu (la tienne) : rendue invisible tant que la nôtre la remplace.
local function placeCasts()
	local s = S()
	local p = casts.player
	if p then
		local f = frames.player
		p:ClearAllPoints()
		local cs = castSet("player")
		sizeCast(p, cs.height, cs.icon)
		p:SetWidth(s.castWidth or 240)
		if s.castPlace == "frame" and s.playerShow ~= false and f then
			p:SetParent(f --[[@as Frame]])
			p:SetPoint("TOPLEFT", f, "BOTTOMLEFT", inner(f.d), -6)
		else
			p:SetParent(UIParent)
			local pos = s.pos.cast or CAST_POS -- place choisie dans le mode édition (0.10.0)
			p:SetPoint(pos[1], UIParent, pos[4] or pos[1], pos[2], pos[3])
		end
		p:SetFrameStrata("MEDIUM")
		if not castOn("player") then hideCast(p) end
		-- (rangée dans le cadre invisible : le jeu règle lui-même sa transparence quand elle apparaît)
		UI:AfterCombat(function()
			if not el.on then return end
			if castOn("player") then hideGame({ "PlayerCastingBarFrame" }) else showGame({ "PlayerCastingBarFrame" }) end
		end)
	end
	-- cible de la cible collée dessous : elle laisse la place à la barre de la cible (hauteur, icône, montrée)
	local tt = frames.targettarget
	if tt then UI:AfterCombat(function() place(tt) end) end
	for _, unit in ipairs({ "target", "focus" }) do
		local c, f = casts[unit], frames[unit]
		if c and f then
			c:ClearAllPoints()
			local cs = castSet(unit)
			sizeCast(c, cs.height, cs.icon)
			-- à la largeur de la barre de vie, icône comprise (0.10.1, demande du joueur), collée sous le cadre
			c:SetWidth(f.d.barW)
			local x = f.mirror and 0 or inner(f.d)
			c:SetPoint("TOPLEFT", f, "BOTTOMLEFT", x, 0) -- (la cible de la cible collée dessous passe sous elle)
			if not castOn(unit) then hideCast(c) end
		end
	end
end

local CAST_EVENTS = {
	UNIT_SPELLCAST_START = function(u) startCast(u) end,
	UNIT_SPELLCAST_CHANNEL_START = function(u) startCast(u) end,
	UNIT_SPELLCAST_DELAYED = function(u) startCast(u) end,
	UNIT_SPELLCAST_CHANNEL_UPDATE = function(u) startCast(u) end,
	UNIT_SPELLCAST_INTERRUPTIBLE = function(u) startCast(u) end,
	UNIT_SPELLCAST_NOT_INTERRUPTIBLE = function(u) startCast(u) end,
	UNIT_SPELLCAST_STOP = function(u) stopCast(u, false) end,
	UNIT_SPELLCAST_CHANNEL_STOP = function(u) stopCast(u, false) end,
	UNIT_SPELLCAST_FAILED = function(u) stopCast(u, false) end,
	UNIT_SPELLCAST_INTERRUPTED = function(u) stopCast(u, true) end,
}

placeCastsRef = function() placeCasts() end

local function makeCasts()
	if casts.player then return end
	casts.player = makeCast(UIParent)
	casts.target = makeCast(frames.target)
	casts.focus = makeCast(frames.focus)
	for _, c in pairs(casts) do c:SetScript("OnUpdate", castTick) end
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
	UNIT_HEAL_PREDICTION = function(f)
		if S().heals then f.heal:SetValue(call(_G.UnitGetIncomingHeals, f.unit) or 0) end
	end,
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
		local state = unitState("targettarget") or "" -- déconnecté, mort, fantôme (0.14.0)
		-- nom secret (en combat, selon la cible) : aucune comparaison possible, tout est relu
		local sec = _G.issecretvalue
		local hidden = sec and (sec(name) or sec(f.lastName))
		if hidden or name ~= f.lastName or state ~= f.lastState then
			f.lastState = state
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
			if unit == "player" or unit == "target" or unit == "pet" or unit == "focus" then forUnit(unit, fn) end
			if unit == "player" and (event == "UNIT_POWER_FREQUENT" or event == "UNIT_DISPLAYPOWER") then
				forUnit("target", updateCombo) -- points de combo posés sur la cible
			end
		end)
	end
	for event, fn in pairs(CAST_EVENTS) do
		on(event, function(unit)
			if unit == "player" or unit == "target" or unit == "focus" then fn(unit) end
			if unit == "player" then readCost() end
		end)
	end
	on("UNIT_PET", function(unit)
		if unit == "player" then forUnit("pet", updateAll) end
	end)
	on("PLAYER_TARGET_CHANGED", function()
		forUnit("target", updateAll)
		forUnit("target", dispelFrame)
		forUnit("player", updateCombo)
		forUnit("targettarget", updateAll)
		startCast("target")
	end)
	on("PLAYER_FOCUS_CHANGED", function()
		forUnit("focus", updateAll)
		startCast("focus")
	end)
	on("PLAYER_ENTERING_WORLD", refreshAll)
	local function status() forUnit("player", updateStatus) end
	on("PLAYER_REGEN_DISABLED", status)
	on("PLAYER_REGEN_ENABLED", status)
	on("PLAYER_UPDATE_RESTING", function()
		forUnit("player", updateIdentity) -- place du nom : « repos » apparaît ou disparaît
		status()
	end)
	local function life()
		forUnit("player", updateIdentity)
		forUnit("player", updateHealth)
	end
	-- icônes de groupe : chef, rôles, marques de raid, JcJ (UNIT_FACTION : déjà relu par updateIdentity)
	local function group()
		for unit in pairs(GROUP_UNITS) do forUnit(unit, updateGroup) end
		forUnit("player", updateThreat) -- « Seulement en groupe »
		forUnit("target", updateThreat)
	end
	on("GROUP_ROSTER_UPDATE", group)
	on("PARTY_LEADER_CHANGED", group)
	on("PLAYER_ROLES_ASSIGNED", group)
	on("RAID_TARGET_UPDATE", group)
	local function threat()
		forUnit("player", updateThreat)
		forUnit("target", updateThreat)
	end
	on("UNIT_THREAT_SITUATION_UPDATE", threat)
	on("UNIT_THREAT_LIST_UPDATE", threat)
	on("PLAYER_FLAGS_CHANGED", group)
	-- déconnexion, reconnexion (0.14.0) : le jeu prévient pour « party1 »..., pas pour « target » : tous les cadres
	on("UNIT_CONNECTION", function()
		for _, unit in ipairs({ "target", "focus", "targettarget" }) do
			forUnit(unit, updateIdentity)
			forUnit(unit, updateHealth)
		end
	end)
	on("PLAYER_DEAD", life)
	on("PLAYER_ALIVE", life)
	on("PLAYER_UNGHOST", life)
	startPoll()
end

---------------------------------------------------------------------------
-- Sous-rubriques de « Cadres d'unité » : réglages à gauche, aperçu à droite (ton propre cadre, en direct)
---------------------------------------------------------------------------
local LEFT_W = 450
local SLIDER_W = 150
local DROP_W = 170
local ROW_H, GAP = 40, 20 -- lignes plus serrées : une rubrique tient dans la fenêtre
local TEX_ROW = 24
local PREVIEW_X = LEFT_W + 30

local function texName(key) return L["UF_TEX_" .. key:upper()] end

-- Réglage changé : tous les cadres (aperçus compris), puis les réglages liés de la sous-rubrique.
local function setter(frame, key)
	return function(v)
		S()[key] = v
		refreshAll()
		if frame.sync then frame.sync() end
	end
end

local function percentSlider(frame, key, max)
	return Widgets:Slider(frame, {
		min = 0, max = max, step = 5, width = SLIDER_W, value = S()[key],
		format = function(v) return L.UF_PERCENT:format(v) end,
		onChange = setter(frame, key),
	})
end

local function numSlider(frame, key, min, max, step)
	return Widgets:Slider(frame, {
		min = min, max = max, step = step, width = SLIDER_W, value = S()[key],
		onChange = setter(frame, key),
	})
end

-- Aperçu à droite : ton propre cadre, en direct (en miroir : comme celui de la cible ; d : dimensions d'un autre cadre).
local function makePreview(frame, mirror, d)
	local label = Widgets:Label(frame, L.UF_PREVIEW)
	label:SetPoint("TOPLEFT", PREVIEW_X, 0)
	local box = CreateFrame("Frame", nil, frame)
	box:SetPoint("TOPLEFT", PREVIEW_X, -18)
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
	-- ton cadre (ou, en miroir, avec les dimensions de celui de la cible) ; resize() règle la case et l'échelle
	local preview = build("player", mirror, nil, d or (mirror and DIMS.target or DIMS.player), holder)
	preview:SetPoint("TOP") -- (la case grandit vers le bas : barre détachée)
	frame.preview = preview
	return box, label, preview
end

local function showPreview(frame)
	if frame.sync then frame.sync() end
	resize(frame.preview)
	layout(frame.preview)
	updateAll(frame.preview)
end

---------------------------------------------------------------------------
-- Général : réglages communs à tous les cadres
---------------------------------------------------------------------------
local function buildGeneral(frame)
	local c = {}
	local rows = Widgets:Rows(frame, LEFT_W, ROW_H, GAP)
	local texItems = {}
	for _, tx in ipairs(T.barTextures) do texItems[#texItems + 1] = { tx.key, texName(tx.key) } end

	rows:Section(L.UF_SEC_BARS)
	c.texture = Widgets:Dropdown(frame, DROP_W, texItems, setter(frame, "texture"))
	rows:Row(L.UF_TEX, L.UF_TEX_DESC, c.texture)
	c.trackAlpha = percentSlider(frame, "trackAlpha", 100)
	rows:Row(L.UF_TRACK, L.UF_TRACK_DESC, c.trackAlpha)
	c.hpColor = Widgets:Choice(frame, {
		{ "class", L.UF_HPCOLOR_CLASS }, { "dark", L.UF_HPCOLOR_DARK }, { "hydre", L.UF_HPCOLOR_HYDRE },
	}, setter(frame, "hpColor"))
	rows:Row(L.UF_HPCOLOR, L.UF_HPCOLOR_DESC, c.hpColor)
	c.heals = Widgets:Switch(frame, setter(frame, "heals"))
	rows:Row(L.UF_HEALS, L.UF_HEALS_DESC, c.heals)
	c.lowRed = Widgets:Switch(frame, setter(frame, "lowRed"))
	rows:Row(L.UF_LOWRED, L.UF_LOWRED_DESC, c.lowRed)
	c.groupIcons = Widgets:Switch(frame, setter(frame, "groupIcons"))
	rows:Row(L.UF_GROUP, L.UF_GROUP_DESC, c.groupIcons)
	c.threat = Widgets:Switch(frame, setter(frame, "threat"))
	rows:Row(L.UF_THREAT, L.UF_THREAT_DESC, c.threat)
	c.threatGroup = Widgets:Switch(frame, setter(frame, "threatGroup"))
	rows:Row(L.UF_THREAT_GROUP, L.UF_THREAT_GROUP_DESC, c.threatGroup)

	rows:Gap()
	rows:Section(L.UF_SEC_NUMBERS)
	c.numbers = Widgets:Choice(frame, {
		{ "values", L.UF_NUMBERS_VALUES }, { "percent", L.UF_NUMBERS_PERCENT }, { "both", L.UF_BOTH },
	}, setter(frame, "numbers"))
	rows:Row(L.UF_NUMBERS, nil, c.numbers)
	c.recent = Widgets:Switch(frame, setter(frame, "recent"))
	rows:Row(L.UF_RECENT, L.UF_RECENT_DESC, c.recent)

	local box = makePreview(frame, false)

	-- Textures : les 8, d'un coup d'œil, dans la couleur de ton perso ; un clic choisit celle de la vie
	local texLabel = Widgets:Label(frame, L.UF_TEXTURES)
	texLabel:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -22)
	local list = CreateFrame("Frame", nil, frame)
	list:SetPoint("TOPLEFT", texLabel, "BOTTOMLEFT", 0, -8)
	list:SetPoint("RIGHT", box, "RIGHT")
	list:SetHeight(#T.barTextures * TEX_ROW + 8)
	local lbg = list:CreateTexture(nil, "BACKGROUND")
	lbg:SetAllPoints()
	lbg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(list, "line2")
	local texRows = {}
	for i, tx in ipairs(T.barTextures) do
		local r = CreateFrame("Button", nil, list)
		r:SetPoint("TOPLEFT", 1, -(4 + (i - 1) * TEX_ROW))
		r:SetPoint("TOPRIGHT", -1, -(4 + (i - 1) * TEX_ROW))
		r:SetHeight(TEX_ROW)
		r.key = tx.key
		r.sel = r:CreateTexture(nil, "BACKGROUND")
		r.sel:SetAllPoints()
		r.sel:SetColorTexture(T:RGB("tile"))
		r.name = Widgets:Text(r, "text", "text2", texName(tx.key))
		r.name:SetPoint("LEFT", 12, 0)
		local track = r:CreateTexture(nil, "ARTWORK")
		track:SetPoint("LEFT", 96, 0)
		track:SetPoint("RIGHT", -12, 0)
		track:SetHeight(9)
		track:SetColorTexture(T:RGB("track"))
		r.bar = r:CreateTexture(nil, "ARTWORK", nil, 1)
		r.bar:SetTexture(tx.file)
		r.bar:SetPoint("TOPLEFT", track, "TOPLEFT")
		r.bar:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT")
		r.bar:SetWidth(110)
		-- même échelle que sur une barre de vie de 280 : seulement le début de la texture (0.7.3 : la texture entière
		-- tassée dans 110 points rendait les motifs illisibles)
		r.bar:SetTexCoord(0, 110 / BIG.barW, 0, 1)
		if tx.edge then
			local edge = r:CreateTexture(nil, "ARTWORK", nil, 2)
			edge:SetTexture(T.tex.barEdge)
			edge:SetAllPoints(r.bar)
		end
		r:SetScript("OnClick", function(self)
			c.texture:SetValue(self.key)
			setter(frame, "texture")(self.key)
		end)
		r:SetScript("OnEnter", function(self)
			if self.key ~= S().texture then self.name:SetTextColor(T:RGB("accent")) end
		end)
		r:SetScript("OnLeave", function() frame.sync() end)
		texRows[i] = r
	end

	function frame.sync()
		local _, classFile = call(_G.UnitClass, "player")
		for _, r in ipairs(texRows) do
			local on = r.key == S().texture
			r.sel:SetShown(on)
			r.name:SetTextColor(T:RGB(on and "white" or "text2"))
			local mode = S().hpColor
			r.bar:SetVertexColor(T:RGB(mode == "dark" and "barDark" or mode == "hydre" and "accent" or classFile or "text"))
		end
	end
	frame.controls = c
end

local function showGeneral(frame)
	local s, c = S(), frame.controls
	c.texture:SetValue(s.texture)
	c.trackAlpha:SetValue(s.trackAlpha)
	c.numbers:SetValue(s.numbers)
	c.recent:SetChecked(s.recent)
	c.heals:SetChecked(s.heals)
	c.hpColor:SetValue(s.hpColor)
	c.lowRed:SetChecked(s.lowRed)
	c.groupIcons:SetChecked(s.groupIcons)
	c.threat:SetChecked(s.threat)
	c.threatGroup:SetChecked(s.threatGroup)
	showPreview(frame)
end

---------------------------------------------------------------------------
-- Cible : cadre de la cible, en miroir du tien
---------------------------------------------------------------------------
local function buildTarget(frame)
	local c = {}
	local rows = Widgets:Rows(frame, LEFT_W, ROW_H, GAP)
	rows:Section(L.UF_SUB_TARGET)
	c.targetShow = Widgets:Switch(frame, setter(frame, "targetShow"))
	rows:Row(L.UF_SHOW, L.UF_SHOW_DESC, c.targetShow)
	c.targetWidth = numSlider(frame, "targetWidth", 180, 400, 10)
	rows:Row(L.UF_WIDTH, L.UF_WIDTH_DESC, c.targetWidth)
	c.targetHeight = numSlider(frame, "targetHeight", 6, 50, 1)
	rows:Row(L.UF_HP_HEIGHT, nil, c.targetHeight)
	c.targetIcon = Widgets:Choice(frame, {
		{ "auto", L.UF_ICON_AUTO }, { "portrait", L.UF_ICON_PORTRAIT }, { "none", L.UF_ICON_NONE },
	}, setter(frame, "targetIcon"))
	rows:Row(L.UF_ICON, nil, c.targetIcon)
	c.threshold = percentSlider(frame, "threshold", 50)
	rows:Row(L.UF_THRESHOLD, L.UF_THRESHOLD_DESC, c.threshold)
	c.targetRank = Widgets:Switch(frame, setter(frame, "targetRank"))
	rows:Row(L.UF_RANK, L.UF_RANK_DESC, c.targetRank)
	c.targetDispel = Widgets:Switch(frame, setter(frame, "targetDispel"))
	rows:Row(L.GF_DISPEL, L.GF_DISPEL_DESC, c.targetDispel)
	c.targetMirror = Widgets:Switch(frame, setter(frame, "targetMirror"))
	rows:Row(L.UF_MIRROR, L.UF_MIRROR_DESC, c.targetMirror)
	-- copier ton cadre (0.9.2) : largeur, hauteur, icône (classe » auto) et textes ; le reste de la cible ne bouge pas
	rows:Gap()
	local copyBtn = Widgets:Button(frame, L.UF_COPY, false, function()
		local s = S()
		s.targetWidth, s.targetHeight = s.playerWidth, s.playerHeight
		s.targetIcon = s.playerIcon == "class" and "auto" or s.playerIcon
		local src = UI.UnitFramesLogic.TextSet(s, "player")
		local dst = {}
		for k, v in pairs(src) do dst[k] = v end
		s.texts.target = dst
		refreshAll()
		frame.onShowTarget(frame)
	end)
	rows:Row(L.UF_COPY_PLAYER, L.UF_COPY_PLAYER_DESC, copyBtn)
	makePreview(frame, true)
	frame.controls = c
end

local function showTarget(frame)
	frame.onShowTarget = showTarget
	local s, c = S(), frame.controls
	c.targetShow:SetChecked(s.targetShow)
	c.targetWidth:SetValue(s.targetWidth)
	c.targetHeight:SetValue(s.targetHeight)
	c.targetIcon:SetValue(s.targetIcon)
	c.threshold:SetValue(s.threshold)
	c.targetRank:SetChecked(s.targetRank)
	c.targetDispel:SetChecked(s.targetDispel ~= false)
	c.targetMirror:SetChecked(s.targetMirror)
	showPreview(frame)
end

---------------------------------------------------------------------------
-- Ressources : mana, rage, énergie et points de combo
---------------------------------------------------------------------------
local function buildResources(frame)
	local c = {}
	local rows = Widgets:Rows(frame, LEFT_W, ROW_H, GAP)
	local powerItems = { { "same", L.UF_TEX_SAME } }
	for _, tx in ipairs(T.barTextures) do powerItems[#powerItems + 1] = { tx.key, texName(tx.key) } end

	rows:Section(L.UF_SEC_RESOURCE)
	c.resource = Widgets:Choice(frame, {
		{ "glued", L.UF_RES_GLUED }, { "inset", L.UF_RES_INSET }, { "tab", L.UF_RES_TAB },
	}, setter(frame, "resource"))
	rows:Row(L.UF_RES, nil, c.resource)
	c.powerTexture = Widgets:Dropdown(frame, DROP_W, powerItems, setter(frame, "powerTexture"))
	rows:Row(L.UF_TEX_POWER, nil, c.powerTexture)
	c.powerCost = Widgets:Switch(frame, setter(frame, "powerCost"))
	rows:Row(L.UF_POWER_COST, L.UF_POWER_COST_DESC, c.powerCost)

	rows:Gap()
	rows:Section(L.UF_SEC_COMBO)
	c.pips = Widgets:Choice(frame, {
		{ "glued", L.UF_PIPS_GLUED }, { "left", L.UF_PIPS_LEFT }, { "row", L.UF_PIPS_ROW },
	}, setter(frame, "pips"))
	rows:Row(L.UF_PIPS, nil, c.pips) -- « à gauche » grisé : l'infobulle dit pourquoi
	c.combo = Widgets:Choice(frame, {
		{ "player", L.UF_COMBO_PLAYER }, { "target", L.UF_COMBO_TARGET }, { "both", L.UF_BOTH },
	}, setter(frame, "combo"))
	rows:Row(L.UF_COMBO, nil, c.combo)
	c.druidMana = Widgets:Switch(frame, setter(frame, "druidMana"))
	rows:Row(L.UF_DRUID_MANA, L.UF_DRUID_MANA_DESC, c.druidMana)

	rows:Gap()
	rows:Section(L.UF_SEC_DETACH)
	c.resDetach = Widgets:Switch(frame, setter(frame, "resDetach"))
	rows:Row(L.UF_DETACH, L.UF_DETACH_DESC, c.resDetach)
	c.resWidth = numSlider(frame, "resWidth", 80, 400, 10)
	rows:Row(L.UF_WIDTH, nil, c.resWidth)
	c.resHeight = numSlider(frame, "resHeight", 2, 20, 1)
	rows:Row(L.UF_CAST_HEIGHT, nil, c.resHeight)

	makePreview(frame, false)
	-- « à gauche » seulement avec la languette
	function frame.sync()
		c.pips:SetEnabled("left", S().resource == "tab", L.UF_PIPS_LEFT_OFF, L.UF_PIPS_LEFT_OFF_DESC)
	end
	frame.controls = c
end

local function showResources(frame)
	local s, c = S(), frame.controls
	c.resource:SetValue(s.resource)
	c.powerTexture:SetValue(s.powerTexture)
	c.pips:SetValue(s.pips)
	c.combo:SetValue(s.combo)
	c.resDetach:SetChecked(s.resDetach)
	c.resWidth:SetValue(s.resWidth)
	c.resHeight:SetValue(s.resHeight)
	c.druidMana:SetChecked(s.druidMana)
	c.powerCost:SetChecked(s.powerCost ~= false)
	showPreview(frame)
end

---------------------------------------------------------------------------
-- Textes (0.8.4) : place et taille du nom, de la ligne d'infos et des chiffres de la vie ; un réglage par cadre,
-- choisi en haut (0.8.7). Sa cible et familier : nom seulement (petits cadres, sans infos ni chiffres).
---------------------------------------------------------------------------
local showTexts -- défini plus bas

local function textSetter(frame, key)
	return function(v)
		local t = textSet(frame.sel)
		if t[key] == v then return end
		t[key] = v
		refreshAll()
	end
end

local function textSlider(frame, parent, key, min, max)
	return Widgets:Slider(parent, {
		min = min, max = max, step = 1, width = SLIDER_W, value = textSet("player")[key],
		onChange = textSetter(frame, key),
	})
end

local function buildTexts(frame)
	local c = {}
	frame.sel = "player"
	local rows = Widgets:Rows(frame, LEFT_W, ROW_H, GAP)
	local places = { { "above", L.UF_POS_ABOVE }, { "inside", L.UF_POS_INSIDE }, { "below", L.UF_POS_BELOW } }

	c.unit = Widgets:Choice(frame, {
		{ "player", L.UF_SUB_PLAYER }, { "target", L.UF_SUB_TARGET }, { "targettarget", L.UF_FRAME_TOT },
		{ "pet", L.UF_SEC_PET }, { "focus", L.UF_FRAME_FOCUS },
	}, function(v)
		frame.sel = v
		showTexts(frame)
	end)
	rows:Row(L.UF_FRAME, nil, c.unit)
	local fontItems = {}
	for _, ft in ipairs(T.fontChoices) do fontItems[#fontItems + 1] = { ft.key, L["UF_FONT_" .. ft.key:upper()] } end
	c.font = Widgets:Dropdown(frame, DROP_W, fontItems, textSetter(frame, "font"))
	rows:Row(L.UF_FONT, nil, c.font)
	rows:Gap()

	rows:Section(L.UF_SEC_NAME)
	c.namePos = Widgets:Choice(frame, places, textSetter(frame, "namePos"))
	rows:Row(L.UF_PLACE, nil, c.namePos)
	c.nameSize = textSlider(frame, frame, "nameSize", 8, 20)
	rows:Row(L.UF_SIZE, nil, c.nameSize)
	rows:Gap()

	-- infos et chiffres : cachés pour les petits cadres
	local more = CreateFrame("Frame", nil, frame)
	more:SetPoint("TOPLEFT", 0, -rows.y)
	more:SetSize(LEFT_W, 300)
	frame.more = more
	local rows2 = Widgets:Rows(more, LEFT_W, ROW_H, GAP)
	rows2:Section(L.UF_SEC_INFO)
	c.infoPos = Widgets:Choice(more, { places[1], places[2], places[3], { "hidden", L.UF_POS_HIDDEN } },
		textSetter(frame, "infoPos"))
	rows2:Row(L.UF_PLACE, nil, c.infoPos)
	c.infoSize = textSlider(frame, more, "infoSize", 6, 16)
	rows2:Row(L.UF_SIZE, nil, c.infoSize)
	rows2:Gap()

	-- chiffres : cadres complets seulement (toi, ta cible)
	local vals = CreateFrame("Frame", nil, more)
	vals:SetPoint("TOPLEFT", 0, -rows2.y)
	vals:SetSize(LEFT_W, 150)
	frame.vals = vals
	local rows3 = Widgets:Rows(vals, LEFT_W, ROW_H, GAP)
	rows3:Section(L.UF_SEC_VALUES)
	c.valuePos = Widgets:Choice(vals, { places[1], places[2], { "center", L.UF_POS_CENTER }, places[3] },
		textSetter(frame, "valuePos"))
	rows3:Row(L.UF_PLACE, nil, c.valuePos)
	c.valueSize = textSlider(frame, vals, "valueSize", 6, 16)
	rows3:Row(L.UF_SIZE, nil, c.valueSize)

	-- ressource (0.11.0, docs/maquette-ui-ressource-texte.png) : à droite, sous l'aperçu (la colonne de gauche est pleine)
	local pw = CreateFrame("Frame", nil, frame)
	pw:SetPoint("TOPLEFT", PREVIEW_X, -(18 + 84 + GAP))
	pw:SetSize(LEFT_W - 160, 200)
	local rows4 = Widgets:Rows(pw, LEFT_W - 160, ROW_H, GAP)
	rows4:Section(L.UF_SEC_POWER_TEXT)
	c.powerShow = Widgets:Switch(pw, textSetter(frame, "powerShow"))
	rows4:Row(L.UF_SHOW, nil, c.powerShow)
	c.powerFormat = Widgets:Dropdown(pw, 130, {
		{ "value", L.UF_PFMT_VALUE }, { "both", L.UF_PFMT_BOTH }, { "percent", L.UF_PFMT_PERCENT },
	}, textSetter(frame, "powerFormat"))
	rows4:Row(L.UF_PFMT, nil, c.powerFormat)
	c.powerPos = Widgets:Dropdown(pw, 130, {
		{ "inside", L.UF_PPOS_INSIDE }, { "end", L.UF_PPOS_END }, { "below", L.UF_PPOS_BELOW },
	}, textSetter(frame, "powerPos"))
	rows4:Row(L.UF_PLACE, nil, c.powerPos)
	c.powerSize = Widgets:Slider(pw, {
		min = 6, max = 16, step = 1, width = 100, value = textSet("player").powerSize,
		onChange = textSetter(frame, "powerSize"),
	})
	rows4:Row(L.UF_SIZE, nil, c.powerSize)

	-- un aperçu par cadre, celui choisi seul montré
	frame.previews = {}
	for _, unit in ipairs(TEXT_UNITS) do
		local box, label, preview = makePreview(frame, unit == "target" or unit == "targettarget", DIMS[unit])
		frame.previews[unit] = { box = box, label = label, preview = preview }
	end
	frame.controls = c
end

function showTexts(frame)
	local c, sel = frame.controls, frame.sel
	local t = textSet(sel)
	c.unit:SetValue(sel)
	c.font:SetValue(t.font)
	c.namePos:SetValue(t.namePos)
	c.nameSize:SetValue(t.nameSize)
	c.infoPos:SetValue(t.infoPos)
	c.infoSize:SetValue(t.infoSize)
	c.valuePos:SetValue(t.valuePos)
	c.valueSize:SetValue(t.valueSize)
	c.powerShow:SetChecked(t.powerShow and true or false)
	c.powerFormat:SetValue(t.powerFormat)
	c.powerPos:SetValue(t.powerPos)
	c.powerSize:SetValue(t.powerSize)
	frame.more:SetShown(DIMS[sel].showInfo and true or false)
	frame.vals:SetShown(DIMS[sel].full or DIMS[sel].numbers ~= nil)
	for unit, p in pairs(frame.previews) do
		p.box:SetShown(unit == sel)
		p.label:SetShown(unit == sel)
	end
	frame.preview = frame.previews[sel].preview
	showPreview(frame)
end

---------------------------------------------------------------------------
-- Cible de la cible (0.9.4) : petit cadre sans portrait, nom et « Mage lvl. 8 »
---------------------------------------------------------------------------
local function buildToT(frame)
	local c = {}
	local rows = Widgets:Rows(frame, LEFT_W, ROW_H, GAP)
	rows:Section(L.UF_SUB_TOT)
	c.totShow = Widgets:Switch(frame, setter(frame, "totShow"))
	rows:Row(L.UF_SHOW, L.UF_SHOW_DESC, c.totShow)
	c.totPlace = Widgets:Choice(frame, {
		{ "below", L.UF_TOT_BELOW }, { "side", L.UF_TOT_SIDE }, { "free", L.UF_TOT_FREE },
	}, setter(frame, "totPlace"))
	rows:Row(L.UF_PLACE, nil, c.totPlace)
	c.totWidth = numSlider(frame, "totWidth", 100, 250, 10)
	rows:Row(L.UF_WIDTH, L.UF_WIDTH_DESC, c.totWidth)
	c.totHeight = numSlider(frame, "totHeight", 4, 30, 1)
	rows:Row(L.UF_HP_HEIGHT, nil, c.totHeight)
	c.totNumbers = Widgets:Choice(frame, {
		{ "none", L.UF_TOT_NUM_NONE }, { "percent", L.UF_TOT_NUM_PERCENT }, { "values", L.UF_TOT_NUM_VALUES },
	}, setter(frame, "totNumbers"))
	rows:Row(L.UF_TOT_NUM, nil, c.totNumbers)
	c.totPower = Widgets:Switch(frame, setter(frame, "totPower"))
	rows:Row(L.UF_TOT_POWER, L.UF_TOT_POWER_DESC, c.totPower)
	c.totYou = Widgets:Switch(frame, setter(frame, "totYou"))
	rows:Row(L.UF_TOT_YOU, L.UF_TOT_YOU_DESC, c.totYou)
	makePreview(frame, true, DIMS.targettarget)
	frame.controls = c
end

local function showToT(frame)
	local s, c = S(), frame.controls
	c.totShow:SetChecked(s.totShow)
	c.totPlace:SetValue(s.totPlace)
	c.totWidth:SetValue(s.totWidth)
	c.totHeight:SetValue(s.totHeight)
	c.totNumbers:SetValue(s.totNumbers)
	c.totPower:SetChecked(s.totPower)
	c.totYou:SetChecked(s.totYou)
	showPreview(frame)
end

---------------------------------------------------------------------------
-- Focalisation (0.9.6) : comme la cible de la cible ; place libre (Maj + glisser)
---------------------------------------------------------------------------
local function buildFocus(frame)
	local c = {}
	local rows = Widgets:Rows(frame, LEFT_W, ROW_H, GAP)
	rows:Section(L.UF_SUB_FOCUS)
	c.focusShow = Widgets:Switch(frame, setter(frame, "focusShow"))
	rows:Row(L.UF_SHOW, L.UF_SHOW_DESC, c.focusShow)
	c.focusWidth = numSlider(frame, "focusWidth", 100, 250, 10)
	rows:Row(L.UF_WIDTH, L.UF_WIDTH_DESC, c.focusWidth)
	c.focusHeight = numSlider(frame, "focusHeight", 4, 30, 1)
	rows:Row(L.UF_HP_HEIGHT, nil, c.focusHeight)
	c.focusNumbers = Widgets:Choice(frame, {
		{ "none", L.UF_TOT_NUM_NONE }, { "percent", L.UF_TOT_NUM_PERCENT }, { "values", L.UF_TOT_NUM_VALUES },
	}, setter(frame, "focusNumbers"))
	rows:Row(L.UF_TOT_NUM, nil, c.focusNumbers)
	c.focusPower = Widgets:Switch(frame, setter(frame, "focusPower"))
	rows:Row(L.UF_TOT_POWER, L.UF_TOT_POWER_DESC, c.focusPower)
	makePreview(frame, false, DIMS.focus)
	frame.controls = c
end

local function showFocus(frame)
	local s, c = S(), frame.controls
	c.focusShow:SetChecked(s.focusShow)
	c.focusWidth:SetValue(s.focusWidth)
	c.focusHeight:SetValue(s.focusHeight)
	c.focusNumbers:SetValue(s.focusNumbers)
	c.focusPower:SetChecked(s.focusPower)
	showPreview(frame)
end

---------------------------------------------------------------------------
-- Barre d'incantation (0.9.8) : réglages à gauche, quatre états en aperçu à droite
---------------------------------------------------------------------------
local showCast -- défini plus bas

-- Réglage de la barre choisie en haut (0.9.9)
local function castSetter(frame, key)
	return function(v)
		local cs = castSet(frame.sel)
		if cs[key] == v then return end
		cs[key] = v
		refreshAll()
		showCast(frame)
	end
end

local function buildCast(frame)
	local c = {}
	frame.sel = "player"
	local rows = Widgets:Rows(frame, LEFT_W, ROW_H, GAP)
	c.unit = Widgets:Choice(frame, {
		{ "player", L.UF_CAST_ME }, { "target", L.UF_SUB_TARGET }, { "focus", L.UF_FRAME_FOCUS },
	}, function(v)
		frame.sel = v
		showCast(frame)
	end)
	rows:Row(L.UF_CAST_BAR, nil, c.unit)
	rows:Gap()
	rows:Section(L.UF_SEC_CASTS)
	c.show = Widgets:Switch(frame, castSetter(frame, "show"))
	rows:Row(L.UF_SHOW, L.UF_CAST_SHOW_DESC, c.show)
	c.height = Widgets:Slider(frame, {
		min = 4, max = 20, step = 1, width = SLIDER_W, value = castSet("player").height,
		onChange = castSetter(frame, "height"),
	})
	rows:Row(L.UF_CAST_HEIGHT, nil, c.height)
	c.icon = Widgets:Switch(frame, castSetter(frame, "icon"))
	rows:Row(L.UF_CAST_ICON, nil, c.icon)
	rows:Gap()

	-- la tienne seulement : place, largeur, latence
	local mine = CreateFrame("Frame", nil, frame)
	mine:SetPoint("TOPLEFT", 0, -rows.y)
	mine:SetSize(LEFT_W, 250)
	frame.mine = mine
	local rows2 = Widgets:Rows(mine, LEFT_W, ROW_H, GAP)
	rows2:Section(L.UF_CAST_ME)
	c.castPlace = Widgets:Choice(mine, { { "frame", L.UF_CAST_UNDER }, { "center", L.UF_CAST_CENTER } },
		setter(frame, "castPlace"))
	rows2:Row(L.UF_CAST_PLACE, nil, c.castPlace)
	c.castWidth = numSlider(mine, "castWidth", 150, 400, 10)
	rows2:Row(L.UF_WIDTH, nil, c.castWidth)
	c.castLatency = Widgets:Switch(mine, setter(frame, "castLatency"))
	rows2:Row(L.UF_CAST_LATENCY, L.UF_CAST_LATENCY_DESC, c.castLatency)

	-- aperçu : quatre états
	local label = Widgets:Label(frame, L.UF_CAST_PREVIEW)
	label:SetPoint("TOPLEFT", PREVIEW_X, 0)
	frame.examples = {}
	local states = {
		{ L.UF_CAST_EX_ME, L.UF_CAST_EX_SPELL1, "1,4 s", 0.62, "me", 0.08, false, 135915 },
		{ L.UF_CAST_EX_GOLD, L.UF_CAST_EX_SPELL2, "0,9 s", 0.71, "gold", 0, false, 135812 },
		{ L.UF_CAST_EX_GREY, L.UF_CAST_EX_SPELL3, "2,0 s", 0.33, "label", 0, true, 136116 },
		{ L.UF_CAST_EX_STOP, L.UF_CAST_INTERRUPTED, "", 1, "loss", 0, false, 135812 },
	}
	for i, st in ipairs(states) do
		local y = -24 - (i - 1) * 64
		local cap = Widgets:Text(frame, "small", "text2", st[1])
		cap:SetPoint("TOPLEFT", PREVIEW_X, y)
		local bar = makeCast(frame)
		bar:SetPoint("TOPLEFT", PREVIEW_X, y - 22)
		bar:SetWidth(PREVIEW_W - 10)
		bar.state = st
		frame.examples[i] = bar
	end
	frame.controls = c
end

function showCast(frame)
	local s, c = S(), frame.controls
	local cs = castSet(frame.sel)
	c.unit:SetValue(frame.sel)
	c.show:SetChecked(cs.show)
	c.height:SetValue(cs.height)
	c.icon:SetChecked(cs.icon)
	frame.mine:SetShown(frame.sel == "player")
	c.castPlace:SetValue(s.castPlace)
	c.castWidth:SetValue(s.castWidth)
	c.castLatency:SetChecked(s.castLatency)
	local _, classFile = call(_G.UnitClass, "player")
	for _, bar in ipairs(frame.examples) do
		local st = bar.state
		local color = st[5] == "me" and (classFile or "text") or st[5]
		local lat = (st[6] > 0 and s.castLatency ~= false) and st[6] or 0
		sizeCast(bar, cs.height, cs.icon) -- l'aperçu suit la barre choisie
		staticCast(bar, st[2], st[3], st[4], color, lat, st[7], st[8])
	end
end

---------------------------------------------------------------------------
-- Joueur : ton cadre et celui de ton familier
---------------------------------------------------------------------------
local function buildPlayer(frame)
	local c = {}
	local rows = Widgets:Rows(frame, LEFT_W, ROW_H, GAP)
	rows:Section(L.UF_SUB_PLAYER)
	c.playerShow = Widgets:Switch(frame, setter(frame, "playerShow"))
	rows:Row(L.UF_SHOW, L.UF_SHOW_DESC, c.playerShow)
	c.playerWidth = numSlider(frame, "playerWidth", 180, 400, 10)
	rows:Row(L.UF_WIDTH, L.UF_WIDTH_DESC, c.playerWidth)
	c.playerHeight = numSlider(frame, "playerHeight", 6, 50, 1)
	rows:Row(L.UF_HP_HEIGHT, nil, c.playerHeight)
	c.playerIcon = Widgets:Choice(frame, {
		{ "class", L.UF_ICON_CLASS }, { "portrait", L.UF_ICON_PORTRAIT }, { "none", L.UF_ICON_NONE },
	}, setter(frame, "playerIcon"))
	rows:Row(L.UF_ICON, nil, c.playerIcon)
	c.playerStatus = Widgets:Switch(frame, setter(frame, "playerStatus"))
	rows:Row(L.UF_STATUS, L.UF_STATUS_DESC, c.playerStatus)
	c.playerDispel = Widgets:Switch(frame, setter(frame, "playerDispel"))
	rows:Row(L.GF_DISPEL, L.GF_DISPEL_DESC, c.playerDispel)

	rows:Gap()
	rows:Section(L.UF_SEC_PET)
	c.petShow = Widgets:Switch(frame, setter(frame, "petShow"))
	rows:Row(L.UF_SHOW, L.UF_SHOW_DESC, c.petShow)
	c.petWidth = numSlider(frame, "petWidth", 100, 250, 10)
	rows:Row(L.UF_WIDTH, L.UF_WIDTH_DESC, c.petWidth)

	makePreview(frame, false)
	frame.controls = c
end

local function showPlayer(frame)
	local s, c = S(), frame.controls
	c.playerShow:SetChecked(s.playerShow)
	c.playerWidth:SetValue(s.playerWidth)
	c.playerHeight:SetValue(s.playerHeight)
	c.playerIcon:SetValue(s.playerIcon)
	c.playerStatus:SetChecked(s.playerStatus)
	c.playerDispel:SetChecked(s.playerDispel ~= false)
	c.petShow:SetChecked(s.petShow)
	c.petWidth:SetValue(s.petWidth)
	showPreview(frame)
end

-- Sous-rubriques (docs/maquette-ui-cadres-sous-rubriques.png, B ; contenu : docs/maquette-ui-cadres-sous-pages.png).
-- Cible de la cible, Focalisation, Barre d'incantation : ajoutées avec leurs réglages.
---------------------------------------------------------------------------
-- Mode édition (0.10.0, docs/maquette-ui-mode-edition.png) : chaque cadre placé librement s'y déclare (Core/EditMode.lua) ;
-- un cadre collé à un autre (cible de la cible sous la cible, ressource attachée, barres de la cible) n'y est pas.
-- Un cadre caché (pas de cible, de familier...) y est montré en aperçu, à sa taille.
---------------------------------------------------------------------------
local RES_POS = { "CENTER", 0, -230, "CENTER" } -- ressource détachée : place par défaut
local ghosts = {} -- [clé] = aperçu montré dans sa case
local testing = false -- mode test du mode édition (docs/maquette-ui-mode-test.png)

-- Fausses unités du mode test (la cible de la cible : toi, comme l'aperçu)
local I = "Interface\\Icons\\"
local FAKE = {
	target = { name = L.UF_FAKE_TARGET, reaction = 2, level = 35, class = "elite", creature = L.UF_FAKE_HUMANOID,
		hp = 1020, hpMax = 3000, pType = 1, p = 40, pMax = 100, icon = I .. "Ability_Rogue_Ambush" },
	focus = { name = L.UF_FAKE_FOCUS, reaction = 4, level = 33, class = "normal", creature = L.UF_FAKE_BEAST,
		hp = 1490, hpMax = 2400, pType = 1, p = 0, pMax = 100, icon = I .. "Ability_Hunter_Pet_Bear", plain = true },
	pet = { name = L.UF_FAKE_PET, reaction = 5, level = 34, class = "normal", creature = L.UF_FAKE_BEAST,
		hp = 1800, hpMax = 1800, pType = 2, p = 80, pMax = 100, icon = I .. "Ability_Hunter_Pet_Wolf", plain = true },
}

-- Aperçu d'un cadre d'unité (tes données, aux dimensions du cadre), dans la case du mode édition.
local function unitGhost(key, mirror, d)
	return function(parent)
		local g = ghosts[key]
		if not g then
			g = CreateFrame("Frame", nil, parent)
			g.frame = build("player", mirror, nil, d, g)
			g.frame:SetPoint("CENTER")
			g.frame.ghostScale = 1
			ghosts[key] = g
		end
		g:SetParent(parent)
		g.frame.fake = testing and FAKE[key] or nil
		if g.frame.followsTarget then setMirror(g.frame, S().targetMirror ~= false) end
		resize(g.frame)
		layout(g.frame)
		updateAll(g.frame)
		-- mode test : sa cible (toi) collée dessous ou à côté, comme en jeu
		local s = S()
		local tot = key == "target" and testing and s.totShow ~= false and (s.totPlace or "below") ~= "free"
		if tot then
			if not g.tot then
				-- dans sa propre boîte : un aperçu règle la taille et l'échelle de son parent (sinon la cible
				-- rapetissait à 80 %, 0.15.1)
				g.totBox = CreateFrame("Frame", nil, g)
				g.tot = build("player", true, nil, DIMS.targettarget, g.totBox)
				g.tot.ghostScale = 1
			end
			resize(g.tot)
			layout(g.tot)
			updateAll(g.tot)
			g.tot:ClearAllPoints()
			if s.totPlace == "side" then
				g.tot:SetPoint("TOPLEFT", g.frame, "TOPRIGHT", 12, 0)
			else
				g.tot:SetPoint("TOPRIGHT", g.frame, "BOTTOMRIGHT", g.frame.mirror and -inner(g.frame.d) or 0,
					-totBelow(g.frame))
			end
		end
		if g.tot then g.tot:SetShown(tot and true or false) end
		return g
	end
end

-- Ta barre d'incantation, figée sur un sort, à sa taille.
local function castGhost(parent)
	local g = ghosts.cast
	if not g then
		g = makeCast(parent)
		ghosts.cast = g
	end
	g:SetParent(parent)
	local cs, s = castSet("player"), S()
	sizeCast(g, cs.height, cs.icon)
	g:SetWidth(s.castWidth or 240)
	local _, classFile = call(_G.UnitClass, "player")
	staticCast(g, L.UF_CAST_EX_SPELL1, "1,4 s", 0.62, classFile or "text", 0, false, 135915)
	return g
end

local function posOf(key, default)
	return function()
		local p = S().pos[key] or default
		return p[1], p[2], p[3], p[4] or p[1]
	end
end

local function setPosOf(key, after)
	return function(point, x, y)
		S().pos[key] = point and { point, math.floor(x + 0.5), math.floor(y + 0.5), "CENTER" } or nil
		UI:AfterCombat(after)
	end
end

-- Taille réglée par les coins de la case : largeur et hauteur de la barre (réglages wKey, hKey).
local function sizeOf(label, wKey, minW, maxW, hKey, minH, maxH)
	return {
		label = label, minW = minW, maxW = maxW, minH = hKey and minH, maxH = hKey and maxH,
		get = function()
			local s = S()
			return s[wKey], hKey and s[hKey] or nil
		end,
		apply = function(w, h)
			local s = S()
			s[wKey] = w
			if hKey and h then s[hKey] = h end
			refreshAll()
		end,
	}
end

local function openPage(sub)
	return function() UI.Window:Open("el:cadres:" .. sub) end
end

-- Mode test : ta barre d'incantation lance un faux sort en boucle (les aperçus suivent E:IsTesting, relus par le mode
-- édition juste après)
local function onTest(on)
	testing = on
	local c = casts.player
	if not c then return end
	if on and castOn("player") and not c.live then
		fakeCast(c)
	elseif not on and c.fake then
		hideCast(c)
		startCast("player")
	end
end

local function registerEdit()
	local E = UI.Edit
	if not E then return end
	E:OnTest("cadres", onTest)
	local owner = L.UF_NAME
	local function unit(key, unitName, name, sub, opts)
		E:Register({
			key = key, name = name, owner = owner, point = "TOPLEFT",
			get = function() return frames[unitName] end,
			offered = opts.offered,
			getPos = posOf(unitName, DEFAULT_POS[unitName]),
			setPos = setPosOf(unitName, function() if frames[unitName] then place(frames[unitName]) end end),
			hidden = opts.hidden,
			ghost = opts.ghost,
			resize = opts.resize,
			settings = openPage(sub),
		})
	end
	unit("uf.player", "player", L.UF_SUB_PLAYER, "player", {
		offered = function() return S().playerShow ~= false end,
		resize = sizeOf(L.UF_EDIT_HP, "playerWidth", 180, 400, "playerHeight", 6, 50),
	})
	unit("uf.target", "target", L.UF_SUB_TARGET, "target", {
		offered = function() return S().targetShow ~= false end,
		hidden = L.UF_EDIT_WHEN_TARGET, ghost = unitGhost("target", true, DIMS.target),
		resize = sizeOf(L.UF_EDIT_HP, "targetWidth", 180, 400, "targetHeight", 6, 50),
	})
	unit("uf.tot", "targettarget", L.UF_SUB_TOT, "tot", {
		-- seulement en place « libre » (ou sans notre cadre de cible) : sinon elle suit la cible
		offered = function()
			local s = S()
			return s.totShow ~= false and ((s.totPlace or "below") == "free" or s.targetShow == false)
		end,
		hidden = L.UF_EDIT_WHEN_TOT, ghost = unitGhost("tot", true, DIMS.targettarget),
		resize = sizeOf(L.UF_EDIT_HP, "totWidth", 100, 250, "totHeight", 4, 30),
	})
	unit("uf.pet", "pet", L.UF_EDIT_PET, "player", {
		offered = function() return S().petShow ~= false end,
		hidden = L.UF_EDIT_WHEN_PET, ghost = unitGhost("pet", false, DIMS.pet),
		resize = sizeOf(L.UF_EDIT_HP, "petWidth", 100, 250),
	})
	unit("uf.focus", "focus", L.UF_SUB_FOCUS, "focus", {
		offered = function() return S().focusShow ~= false end,
		hidden = L.UF_EDIT_WHEN_FOCUS, ghost = unitGhost("focus", false, DIMS.focus),
		resize = sizeOf(L.UF_EDIT_HP, "focusWidth", 100, 250, "focusHeight", 4, 30),
	})
	-- ressource détachée (0.9.10)
	E:Register({
		key = "uf.resource", name = L.UF_EDIT_RES, owner = owner, point = "CENTER",
		get = function() return frames.player and frames.player.det end,
		offered = function()
			local s = S()
			return s.resDetach == true and s.playerShow ~= false
		end,
		getPos = posOf("resource", RES_POS),
		setPos = setPosOf("resource", refreshAll),
		resize = sizeOf(L.UF_EDIT_RES, "resWidth", 80, 400, "resHeight", 2, 20),
		settings = openPage("resources"),
	})
	-- ta barre d'incantation, quand elle est au centre de l'écran (sous ton cadre : elle le suit)
	local castSize = sizeOf(L.UF_EDIT_CAST_BAR, "castWidth", 150, 400)
	castSize.minH, castSize.maxH = 4, 20
	castSize.get = function() return S().castWidth or 240, castSet("player").height end
	castSize.apply = function(w, h)
		S().castWidth = w
		if h then castSet("player").height = h end
		refreshAll()
	end
	E:Register({
		key = "uf.cast", name = L.UF_EDIT_CAST, owner = owner, point = "CENTER",
		get = function() return casts.player end,
		offered = function()
			local s = S()
			return castOn("player") and not (s.castPlace == "frame" and s.playerShow ~= false)
		end,
		getPos = posOf("cast", CAST_POS),
		setPos = setPosOf("cast", function() if placeCastsRef then placeCastsRef() end end),
		hidden = L.UF_EDIT_WHEN_CAST, ghost = castGhost,
		resize = castSize,
		settings = openPage("cast"),
	})
end

local function unregisterEdit()
	local E = UI.Edit
	if not E then return end
	for _, key in ipairs({ "uf.player", "uf.target", "uf.tot", "uf.pet", "uf.focus", "uf.resource", "uf.cast" }) do
		E:Unregister(key)
	end
	E:OffTest("cadres")
end

local PAGES = {
	{ key = "general", label = L.UF_SUB_GENERAL, desc = L.UF_SUB_GENERAL_DESC, build = buildGeneral, onShow = showGeneral },
	{ key = "texts", label = L.UF_SUB_TEXTS, desc = L.UF_SUB_TEXTS_DESC, build = buildTexts, onShow = showTexts },
	{ key = "player", label = L.UF_SUB_PLAYER, desc = L.UF_SUB_PLAYER_DESC, build = buildPlayer, onShow = showPlayer },
	{ key = "target", label = L.UF_SUB_TARGET, desc = L.UF_SUB_TARGET_DESC, build = buildTarget, onShow = showTarget },
	{ key = "tot", label = L.UF_SUB_TOT, desc = L.UF_SUB_TOT_DESC, build = buildToT, onShow = showToT },
	{ key = "focus", label = L.UF_SUB_FOCUS, desc = L.UF_SUB_FOCUS_DESC, build = buildFocus, onShow = showFocus },
	{ key = "cast", label = L.UF_SUB_CAST, desc = L.UF_SUB_CAST_DESC, build = buildCast, onShow = showCast },
	{ key = "resources", label = L.UF_SUB_RESOURCES, desc = L.UF_SUB_RESOURCES_DESC, build = buildResources,
		onShow = showResources },
}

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
		resource = "glued", -- place de la ressource : glued (A collée), inset (B incrustée), tab (C languette)
		texture = "flat",   -- texture de la vie et de la ressource (T.barTextures)
		powerTexture = "same", -- texture de la ressource : same (comme la vie) ou une de T.barTextures
		pips = "glued",   -- place des points : glued (A soudés), left (C à gauche, avec la languette), row (D rangée)
		combo = "player", -- points de combo : player, target, both
		druidMana = true, -- mana du druide en forme, fine ligne sous l'énergie ou la rage
		powerCost = true, -- en gris, ce que ton sort en cours va dépenser (0.11.0)
		resDetach = false, -- ressource, mana et points de ton cadre dans une barre à part (0.9.10)
		resWidth = 200,   -- sa largeur
		resHeight = 6,    -- hauteur de sa ressource (points : un peu plus fins)
		numbers = "values", -- chiffres : values (2 480 / 2 900), percent (85 %), both
		recent = true,    -- dégâts récents
		heals = true,     -- soins prévisionnels (soins en route, au bout de la vie)
		hpColor = "class", -- couleur des barres de vie : class, dark, hydre (0.8.1)
		lowRed = true,    -- vie basse en rouge : barre et chiffre en rouge adouci sous 25 % (0.9.13)
		groupIcons = true, -- chef, rôle, JcJ, marque de raid sur le portrait (0.12.0)
		threat = true,    -- menace : couleur de ton portrait, ton pourcentage sous le portrait de la cible (0.13.0)
		threatGroup = true, -- seulement en groupe (seul, tu as toujours toute la menace)
		-- textes, par cadre (0.8.7) : texts[unité] = { namePos, nameSize, infoPos, infoSize, valuePos, valueSize }
		-- namePos : above, inside (dans la barre de vie), below ; infoPos : after, hidden ;
		-- valuePos : above, inside, center, below ; tailles en points (voir textSet)
		texts = {},
		-- sous-rubrique Joueur (0.8.0)
		playerShow = true,   -- ton cadre (coupé : celui du jeu revient)
		playerWidth = 280,   -- largeur de ta barre de vie
		playerHeight = 11,   -- hauteur de ta barre de vie
		playerIcon = "class", -- icône : class, portrait, none
		playerStatus = true, -- « repos » et épées rouges en combat
		petShow = true,      -- cadre du familier (coupé : celui du jeu revient)
		petWidth = 150,      -- largeur de sa barre de vie
		threshold = 20,   -- seuil sur la barre de la cible, en % (0 : pas de trait)
		-- sous-rubrique Cible (0.9.0)
		targetShow = true,    -- cadre de la cible (coupé : celui du jeu revient)
		targetWidth = 280,    -- largeur de sa barre de vie
		targetHeight = 11,    -- hauteur de sa barre de vie
		targetIcon = "auto",  -- icône : auto (joueur : classe ; monstre : portrait), portrait, none
		targetRank = true,    -- « Élite », « Rare », « Boss » dans la ligne d'infos
		targetMirror = true,  -- en miroir du tien (icône à droite)
		-- sous-rubrique Cible de la cible (0.9.4)
		totShow = true,       -- cadre de la cible de la cible (coupé : celui du jeu revient)
		totPlace = "below",   -- below (sous la cible), side (à côté), free (Maj + glisser)
		totWidth = 150,       -- largeur de sa barre de vie
		totHeight = 7,        -- hauteur de sa barre de vie (0.9.5)
		totNumbers = "none",  -- chiffres de la vie : none, percent (85 %), values (2 480 / 2 900)
		totPower = true,      -- fine barre de ressource sous la vie
		totYou = true,        -- nom en turquoise quand la cible te regarde
		-- sous-rubrique Focalisation (0.9.6)
		focusShow = true,     -- cadre de la focalisation (coupé : celui du jeu revient)
		focusWidth = 150,
		focusHeight = 7,
		focusNumbers = "none", -- none, percent, values
		focusPower = true,
		-- sous-rubrique Barre d'incantation (0.9.8)
		-- par barre (0.9.9) : casts[player|target|focus] = { show, height, icon } (voir Logic.CastSet)
		casts = {},
		castPlace = "center", -- la tienne : frame (sous ton cadre) ou center (centre de l'écran)
		castWidth = 240,      -- largeur de la tienne
		castLatency = true,   -- fin de la barre en rouge : tu peux déjà relancer
		playerDispel = true,  -- contour des affaiblissements que tu peux dissiper (0.41.0)
		targetDispel = true,
	},
	pages = PAGES,
	Enable = function()
		applyDims()
		if not frames.player then
			frames.player = build("player", false, "HydreUIPlayerFrame", DIMS.player)
			frames.target = build("target", true, "HydreUITargetFrame", DIMS.target)
			frames.targettarget = build("targettarget", true, "HydreUITargetTargetFrame", DIMS.targettarget)
			frames.pet = build("pet", false, "HydreUIPetFrame", DIMS.pet)
			frames.focus = build("focus", false, "HydreUIFocusFrame", DIMS.focus)
		end
		makeCasts()
		for _, f in pairs(frames) do place(f) end
		hideGame()
		frames.player:Show()
		_G.RegisterUnitWatch(frames.target) -- montrés par le jeu quand l'unité existe, même en combat
		_G.RegisterUnitWatch(frames.targettarget)
		_G.RegisterUnitWatch(frames.pet)
		register()
		refreshAll() -- dimensions réglées, puis « Montrer » (ton cadre, celui du familier)
		registerEdit()
	end,
	Disable = function()
		unregisterEdit()
		for _, unit in ipairs({ "target", "targettarget", "pet", "focus" }) do
			local f = frames[unit]
			if f then
				_G.UnregisterUnitWatch(f)
				f:Hide()
			end
		end
		if frames.player then frames.player:Hide() end
		for _, c in pairs(casts) do hideCast(c) end
		if frames.player and frames.player.det then frames.player.det:Hide() end -- ressource détachée
		if poller then poller:SetScript("OnUpdate", nil) end
		showGame()
	end,
})
