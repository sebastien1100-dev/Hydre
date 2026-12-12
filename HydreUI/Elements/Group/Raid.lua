-- HydreUI · Cadres de groupe, étape 2 : le raid (docs/maquette-ui-groupe.png, partie 2, validée le 11/12/2026).
-- Rangé dans « Cadres d'unité », sous-rubrique « Raid ». Des tuiles : vie en fond (couleur de classe assombrie),
-- nom au milieu en couleur de classe, vie manquante dessous (ou %, ou rien), tank et soigneur en petite icône en
-- haut à gauche, marque de raid en haut à droite ; une colonne par groupe (ou une ligne) ; affaiblissement à dissiper
-- bien visible (comme le groupe) ; ta cible : contour blanc ; hors de portée : estompé ; mort, déconnecté : gris.
-- Huit en-têtes de groupe du jeu (SecureGroupHeaderTemplate, un par groupe du raid) : le jeu montre et range les
-- tuiles, même en combat ; leurs réglages ne changent que hors combat. Cadres de raid du jeu : invisibles et sans
-- souris, jamais déplacés (son gestionnaire de raid, sur le côté, reste). Couper : /reload.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local GL = UI.GroupLogic
local GK = UI.GroupKit

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local hooksecurefunc = _G.hooksecurefunc
local InCombatLockdown = _G.InCombatLockdown
local call, known, yes, issecret = GK.call, GK.known, GK.yes, GK.issecret

local el
local function S() return el:Settings() end

local DEFAULT_POS = { "TOPLEFT", 24, -420, "TOPLEFT" }
local GAP, EDGE, GROUPS = 6, 2, 8

local built = false
local holder
local headers = {}
local fakes = {}
local testing = false
local tiles = {} -- tuiles habillées (celles du jeu et les fausses)

local function W() return S().width or 110 end
local function H() return S().height or 46 end
local function rows() return S().layout == "rows" end

---------------------------------------------------------------------------
-- Habillage d'une tuile
---------------------------------------------------------------------------
local dispelBox

local function style(f)
	if f.hydre then return end
	f.hydre = true
	tiles[#tiles + 1] = f
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	Widgets:Border(f, "line2")
	f.hp = CreateFrame("StatusBar", nil, f)
	f.hp:SetPoint("TOPLEFT", EDGE, -EDGE)
	f.hp:SetPoint("BOTTOMRIGHT", -EDGE, EDGE)
	f.hp:SetStatusBarTexture(T.tex.plain)
	f.hp:SetMinMaxValues(0, 1)
	f.hp:SetValue(1)
	-- soins prévisionnels : barre vert pâle au bout de la vie, longueur calculée par le jeu (soins en route sur la
	-- vie maximale, secrets en combat) ; ce qui dépasse la barre de vie est coupé
	f.heal = CreateFrame("StatusBar", nil, f.hp)
	f.heal:SetStatusBarTexture(T.tex.plain)
	f.heal:GetStatusBarTexture():SetVertexColor(T:RGB("gain"))
	f.heal:GetStatusBarTexture():SetAlpha(0.6)
	f.heal:SetPoint("TOPLEFT", f.hp:GetStatusBarTexture(), "TOPRIGHT")
	f.heal:SetPoint("BOTTOMLEFT", f.hp:GetStatusBarTexture(), "BOTTOMRIGHT")
	f.heal:SetMinMaxValues(0, 1)
	f.heal:SetValue(0)
	if f.hp.SetClipsChildren then f.hp:SetClipsChildren(true) end
	f.hp:SetScript("OnSizeChanged", function(_, w) f.heal:SetWidth(math.max(1, w)) end)
	local over = CreateFrame("Frame", nil, f)
	over:SetAllPoints()
	over:SetFrameLevel(f.hp:GetFrameLevel() + 2)
	f.over = over
	f.role = over:CreateTexture(nil, "OVERLAY")
	f.role:SetSize(10, 10)
	f.role:SetPoint("TOPLEFT", 4, -4)
	f.mark = over:CreateTexture(nil, "OVERLAY")
	f.mark:SetSize(12, 12)
	f.mark:SetTexture(T.tex.raidMarks)
	f.mark:SetPoint("TOPRIGHT", -4, -4)
	f.name = Widgets:Text(over, "text", "text")
	f.name:SetWordWrap(false)
	f.name:SetJustifyH("CENTER")
	f.sub = Widgets:Text(over, "small", "text3")
	f.sub:SetWordWrap(false)
	f.sub:SetJustifyH("CENTER")
	if f.HookScript and not f.fake then
		f:HookScript("OnAttributeChanged", function(self, name, value)
			if name == "unit" then
				self.unit = value
				if dispelBox then dispelBox(self) end
				if self.Refresh then self:Refresh() end
			end
		end)
		f:HookScript("OnShow", function(self) if self.Refresh then self:Refresh() end end)
		f:HookScript("OnEnter", function(self)
			if self.unit and _G.GameTooltip_SetDefaultAnchor then
				_G.GameTooltip_SetDefaultAnchor(_G.GameTooltip, self)
				pcall(_G.GameTooltip.SetUnit, _G.GameTooltip, self.unit)
				_G.GameTooltip:Show()
			end
		end)
		f:HookScript("OnLeave", function() _G.GameTooltip:Hide() end)
	end
end

-- Réglages des débuffs d'une tuile (en bas à droite)
local function debuffOpts()
	local s = S()
	local size = math.max(8, math.min(s.debuffSize or 16, math.floor(H() / 2)))
	return { want = s.debuffs ~= false, mode = s.debuffMode or "important", max = s.debuffMax or 2, size = size,
		dur = s.debuffDur == true, count = s.debuffCount ~= false, point = "BOTTOMRIGHT", x = -3, y = 3,
		growX = "Left", growY = "Up" }
end

-- Soins sur la durée en bas à gauche, défensif en haut à gauche, par-dessus le rôle (docs/maquette-ui-groupe-soins.png)
local function hotSize() return math.max(8, math.min(S().hotSize or 12, math.floor(H() / 2))) end
local function hotOpts()
	local s = S()
	return { want = s.hots ~= false, others = s.hotOthers == true, max = s.hotMax or 2, size = hotSize(),
		dur = s.hotDur == true, count = false, point = "BOTTOMLEFT", x = 3, y = 3, growX = "Right", growY = "Up",
		edge = "label", fakeSpell = 139 }
end

local function defOpts()
	local s = S()
	return { want = s.defensives ~= false, max = 1, size = math.min(hotSize() + 4, math.floor(H() / 2)),
		dur = s.hotDur == true, count = false, point = "TOPLEFT", x = 3, y = -3, growX = "Right", growY = "Down",
		edge = "gold", fakeSpell = 642 }
end

dispelBox = function(f)
	GK.dispelBoxFor(f, S().dispel ~= false, W(), H())
	GK.debuffBoxFor(f, debuffOpts())
	GK.buffBoxFor(f, "hots", hotOpts())
	GK.buffBoxFor(f, "def", defOpts())
end

---------------------------------------------------------------------------
-- Ce que montre une tuile
---------------------------------------------------------------------------
-- Texte sous le nom caché quand la vie est pleine : le jeu le calcule (vie secrète en combat), courbe en escalier
-- sur le pourcentage de vie : visible sous 100 %, transparent à 100 %
local fullCurve
local function hideWhenFull(fs, unit)
	if fullCurve == nil then
		local CU, CreateColor, E = _G.C_CurveUtil, _G.CreateColor, _G.Enum
		local ok, c = pcall(function()
			local curve = CU.CreateColorCurve()
			if curve.SetType and E and E.LuaCurveType and E.LuaCurveType.Step then curve:SetType(E.LuaCurveType.Step) end
			local r, g, b = T:RGB("text2")
			curve:AddPoint(0, CreateColor(r, g, b, 1))
			curve:AddPoint(1, CreateColor(r, g, b, 0))
			return curve
		end)
		fullCurve = ok and c or false
	end
	if not fullCurve then return end
	local ok, col = pcall(_G.UnitHealthPercent, unit, true, fullCurve)
	if ok and col then
		local ok2, r, g, b, a = pcall(col.GetRGBA, col)
		if ok2 then pcall(fs.SetTextColor, fs, r, g, b, a) end
	end
end

local function fontSizes(f)
	local h = H()
	T:SetFontSize(f.name, "text", math.max(9, math.min(15, math.floor(h * 0.28 + 0.5))))
	T:SetFontSize(f.sub, "text", math.max(8, math.min(12, math.floor(h * 0.21 + 0.5))))
end

-- d : fausses données (mode test) ; sinon, l'unité de la tuile
local function refresh(f, d)
	if not f.hydre then return end
	local r, g, b = T:RGB("bg")
	f.bg:SetColorTexture(r, g, b, (S().alpha or 90) / 100)
	fontSizes(f)
	local unit = f.unit
	local class, name, dead, off, role
	if d then
		class, name, dead, off, role = d.class, d.name, d.dead, d.off, d.role
	elseif unit then
		local _, c = call(_G.UnitClass, unit)
		class = known(c) and c or nil
		name = call(_G.UnitName, unit)
		dead = yes(_G.UnitIsDeadOrGhost, unit)
		local conn = call(_G.UnitIsConnected, unit)
		off = known(conn) and conn == false
		local rr = call(_G.UnitGroupRolesAssigned, unit)
		role = known(rr) and rr or nil
	else
		return
	end
	local gone = dead or off
	-- vie
	local cr, cg, cb = T:RGB(class or "text")
	f.hp:GetStatusBarTexture():SetVertexColor(GL.Dark(cr, cg, cb))
	f.hp:SetShown(not gone)
	if d then
		f.hp:SetMinMaxValues(0, 100)
		f.hp:SetValue(d.hp)
	else
		local hpMax = call(_G.UnitHealthMax, unit)
		if hpMax ~= nil then pcall(f.hp.SetMinMaxValues, f.hp, 0, hpMax) end
		local hp = call(_G.UnitHealth, unit)
		if hp ~= nil then pcall(f.hp.SetValue, f.hp, hp) end
	end
	-- soins prévisionnels
	local healOn = S().heals ~= false and not gone
	f.heal:SetShown(healOn)
	if healOn then
		if d then
			f.heal:SetMinMaxValues(0, 100)
			f.heal:SetValue(d.inc or 0)
		else
			local hm = call(_G.UnitHealthMax, unit)
			if hm ~= nil then pcall(f.heal.SetMinMaxValues, f.heal, 0, hm) end
			local inc = call(_G.UnitGetIncomingHeals, unit)
			if not pcall(f.heal.SetValue, f.heal, inc or 0) then f.heal:SetValue(0) end
		end
	end
	-- nom (au milieu ; un peu plus haut quand il y a un texte dessous)
	local mode = S().text or "missing"
	local below = gone or mode ~= "none"
	f.name:ClearAllPoints()
	f.name:SetPoint("LEFT", 4, 0)
	f.name:SetPoint("RIGHT", -4, 0)
	f.name:SetPoint("CENTER", 0, below and 5 or 0)
	f.name:SetText(name or "")
	f.name:SetTextColor(T:RGB(gone and "text3" or (class or "text")))
	f.sub:ClearAllPoints()
	f.sub:SetPoint("TOP", f.name, "BOTTOM", 0, -2)
	f.sub:SetPoint("LEFT", 4, 0)
	f.sub:SetPoint("RIGHT", -4, 0)
	if gone then
		f.sub:SetText(dead and L.RF_DEAD or L.RF_OFFLINE)
		f.sub:SetTextColor(T:RGB(dead and "loss" or "text3"))
	elseif mode == "none" then
		f.sub:SetText("")
	elseif d then
		f.sub:SetTextColor(T:RGB("text2"))
		if mode == "pct" then
			f.sub:SetText(d.hp < 100 and ("%d %%"):format(d.hp) or "")
		else
			f.sub:SetText(GL.MissingText((100 - d.hp) * (d.max or 3000) / 100))
		end
	else
		f.sub:SetTextColor(T:RGB("text2"))
		local missing = mode == "missing" and call(_G.UnitHealthMissing, unit) or nil
		if missing ~= nil and not issecret(missing) then
			f.sub:SetText(GL.MissingText(missing))
		elseif missing ~= nil then
			if not pcall(f.sub.SetFormattedText, f.sub, "-%d", missing) then f.sub:SetText("") end
			hideWhenFull(f.sub, unit)
		else
			local CC = _G.CurveConstants
			local p = CC and CC.ScaleTo100 and call(_G.UnitHealthPercent, unit, true, CC.ScaleTo100)
			if p ~= nil and pcall(f.sub.SetFormattedText, f.sub, "%d %%", p) then
				hideWhenFull(f.sub, unit)
			else
				f.sub:SetText("")
			end
		end
	end
	-- rôle : tank et soigneur seulement
	local tex = (role == "TANK" or role == "HEALER") and GL.RoleTexture(role) or nil
	f.role:SetShown(tex ~= nil)
	if tex then
		f.role:SetTexture(T.tex[tex])
		f.role:SetVertexColor(T:RGB("text"))
	end
	-- marque de raid (secrète : posée par le jeu dans la texture)
	local shown = false
	if d then
		if d.mark then shown = pcall(f.mark.SetSpriteSheetCell, f.mark, d.mark, 4, 4) end
	else
		local okM, mi = pcall(function() return _G.GetRaidTargetIndex(unit) end)
		if okM and mi ~= nil then shown = pcall(f.mark.SetSpriteSheetCell, f.mark, mi, 4, 4) end
	end
	f.mark:SetShown(shown)
	-- ta cible : contour blanc
	local target = d and d.target
	if not d then
		local t = call(_G.UnitIsUnit, unit, "target")
		target = known(t) and t or false
	end
	f:SetBorderColor(target and "white" or "line2")
	if d then f:SetAlpha(d.far and S().fade ~= false and 0.45 or 1) end
end

local function rangeTick()
	if not built or S().fade == false then return end
	for _, f in ipairs(tiles) do
		if not f.fake and f.unit and f:IsVisible() then
			local ok, inRange, checked = pcall(_G.UnitInRange, f.unit)
			if ok then
				if issecret(inRange) or issecret(checked) then
					if f.SetAlphaFromBoolean then pcall(f.SetAlphaFromBoolean, f, inRange, 1, 0.45) end
				else
					f:SetAlpha((checked and not inRange) and 0.45 or 1)
				end
			end
		end
	end
end

local function refreshUnit(unit)
	for _, f in ipairs(tiles) do
		if not f.fake and f.unit and (unit == nil or f.unit == unit) and f:IsVisible() then refresh(f) end
	end
end

local function refreshAll() refreshUnit(nil) end

---------------------------------------------------------------------------
-- Cadres de raid du jeu : invisibles et sans souris (hors combat), jamais déplacés
---------------------------------------------------------------------------
local muted = {}

local function mute(f)
	if not f or (f.IsForbidden and f:IsForbidden()) then return end
	if not muted[f] then
		muted[f] = true
		hooksecurefunc(f, "SetAlpha", function(self, a)
			if el.on and not issecret(a) and a ~= 0 then self:SetAlpha(0) end
		end)
		if f.HookScript then
			f:HookScript("OnShow", function(self)
				if el.on then
					self:SetAlpha(0)
					UI:AfterCombat(function() GK.noMouse(self, 0) end)
				end
			end)
		end
	end
	f:SetAlpha(0)
	GK.noMouse(f, 0)
end

local function muteGame()
	if InCombatLockdown() then return UI:AfterCombat(muteGame) end
	mute(_G.CompactRaidFrameContainer)
end

---------------------------------------------------------------------------
-- En-têtes du jeu, place, réglages (hors combat)
---------------------------------------------------------------------------
-- Code protégé du jeu (chaque nouvelle tuile) : taille et clics ; RegisterForClicks fait dans initButton
local function configString()
	return ([[
		self:SetWidth(%d)
		self:SetHeight(%d)
		self:SetAttribute("*type1", "target")
		self:SetAttribute("*type2", "togglemenu")
		self:GetParent():CallMethod("initButton", self:GetName())
	]]):format(W(), H())
end

local function holderSize()
	holder:SetSize(GL.RaidSize(GROUPS, W(), H(), GAP, rows()))
end

local function place()
	if not holder then return end
	local p = S().pos or DEFAULT_POS
	holder:ClearAllPoints()
	holder:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
end

local function layoutFakes()
	local w, h = W(), H()
	for i, f in ipairs(fakes) do
		local g, n = math.floor((i - 1) / 5) + 1, (i - 1) % 5
		local gx, gy = GL.RaidGroupOffset(g, w, h, GAP, rows())
		f:SetSize(w, h)
		f:ClearAllPoints()
		if rows() then
			f:SetPoint("TOPLEFT", holder, "TOPLEFT", gx + n * (w + GAP), gy)
		else
			f:SetPoint("TOPLEFT", holder, "TOPLEFT", gx, gy - n * (h + GAP))
		end
		refresh(f, f.data)
		GK.fakeDebuffs(f, f.data.debuffs, debuffOpts())
		GK.fakeIcons(f, "hots", f.data.hots, hotOpts())
		GK.fakeIcons(f, "def", f.data.def, defOpts())
	end
end

local function apply()
	if not built then return end
	if InCombatLockdown() then return UI:AfterCombat(apply) end
	holderSize()
	local point, x, y = GL.Flow(rows(), GAP) -- une colonne par groupe : tuiles l'une sous l'autre
	for i, h in ipairs(headers) do
		h:SetAttribute("initialConfigFunction", configString())
		h:SetAttribute("point", point)
		h:SetAttribute("xOffset", x)
		h:SetAttribute("yOffset", y)
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", holder, "TOPLEFT", GL.RaidGroupOffset(i, W(), H(), GAP, rows()))
	end
	for _, f in ipairs(tiles) do
		if not f.fake then
			f:SetSize(W(), H())
			dispelBox(f)
		end
	end
	layoutFakes()
	refreshAll()
end

local function build()
	if built then return end
	built = true
	holder = CreateFrame("Frame", "HydreUIRaidHolder", UIParent)
	holder:SetFrameStrata("LOW")
	place()
	local function initButton(_, name)
		local f = _G[name]
		if not f then return end
		style(f)
		f.Refresh = refresh
		f.unit = f:GetAttribute("unit")
		UI:AfterCombat(function() f:RegisterForClicks("AnyUp") end)
		dispelBox(f)
		refresh(f)
	end
	for i = 1, GROUPS do
		local h = CreateFrame("Frame", "HydreUIRaidGroup" .. i, UIParent, "SecureGroupHeaderTemplate")
		h:SetFrameStrata("LOW")
		h.initButton = initButton
		h:SetAttribute("template", "SecureUnitButtonTemplate")
		h:SetAttribute("showRaid", true)
		h:SetAttribute("showParty", false)
		h:SetAttribute("showSolo", false)
		h:SetAttribute("groupFilter", tostring(i))
		h:SetAttribute("sortMethod", "INDEX")
		headers[i] = h
	end
	apply()
	for _, h in ipairs(headers) do h:Show() end
	muteGame()
	_G.C_Timer.NewTicker(0.2, rangeTick)
end

---------------------------------------------------------------------------
-- Mode test : les quatre groupes de la maquette, plus quatre (un raid de 40), animés
---------------------------------------------------------------------------
local FAKE = {
	{ class = "PALADIN", name = "Nestor", hp = 100, role = "TANK", debuffs = { { nil, "12", "3" } },
		hots = { { nil, "12" }, { nil, "8" } }, def = { { nil, "6" } } },
	{ class = "PRIEST", name = "Prêt A.", hp = 84, role = "HEALER" },
	{ class = "MAGE", name = "Brindille", hp = 52, target = true, mark = 1, hots = { { nil, "9" } } },
	{ class = "ROGUE", name = "Arsène", hp = 27, inc = 18, debuffs = { { "poison", "9", "2" }, { "disease", "1m" } },
		hots = { { nil, "4" } } },
	{ class = "WARRIOR", name = "Morne", hp = 95 },
	{ class = "HUNTER", name = "Gros Sous", hp = 84 },
	{ class = "DRUID", name = "Ronce", hp = 52, role = "HEALER" },
	{ class = "SHAMAN", name = "Céleste", hp = 27, inc = 10, hots = { { nil, "7" }, { nil, "11" } } },
	{ class = "HUNTER", name = "Pic-Vert", hp = 0, dead = true },
	{ class = "PALADIN", name = "Lame", hp = 100, def = { { nil, "9" } } },
	{ class = "PRIEST", name = "Ombre", hp = 52, inc = 25, debuffs = { { nil, "20" }, { "curse" } } },
	{ class = "SHAMAN", name = "Valérien", hp = 27, role = "HEALER", hots = { { nil, "14" } } },
	{ class = "ROGUE", name = "Tisane", hp = 95, far = true },
	{ class = "WARRIOR", name = "Écorce", hp = 100 },
	{ class = "HUNTER", name = "Givre", hp = 84, debuffs = { { nil, "3" } } },
	{ class = "DRUID", name = "Fendoir", hp = 27 },
	{ class = "SHAMAN", name = "Lys", hp = 95, role = "HEALER" },
	{ class = "WARLOCK", name = "Braise", hp = 100, mark = 2 },
	{ class = "PALADIN", name = "Plume", hp = 84 },
	{ class = "WARRIOR", name = "Silex", hp = 100, off = true },
	-- groupes 5 à 8 : un raid de 40
	{ class = "WARRIOR", name = "Butor", hp = 100, role = "TANK" },
	{ class = "PRIEST", name = "Aubépine", hp = 95, role = "HEALER" },
	{ class = "MAGE", name = "Frimas", hp = 84 },
	{ class = "WARLOCK", name = "Suie", hp = 52 },
	{ class = "ROGUE", name = "Dague", hp = 100 },
	{ class = "DRUID", name = "Mousse", hp = 84, role = "HEALER" },
	{ class = "HUNTER", name = "Lynx", hp = 27 },
	{ class = "MAGE", name = "Cendre", hp = 95 },
	{ class = "WARRIOR", name = "Enclume", hp = 52 },
	{ class = "SHAMAN", name = "Grêle", hp = 100, role = "HEALER" },
	{ class = "PALADIN", name = "Vigile", hp = 84, role = "HEALER" },
	{ class = "ROGUE", name = "Faufil", hp = 100 },
	{ class = "WARLOCK", name = "Nielle", hp = 27 },
	{ class = "PRIEST", name = "Ondine", hp = 95 },
	{ class = "HUNTER", name = "Ronchon", hp = 0, dead = true },
	{ class = "DRUID", name = "Ortie", hp = 52 },
	{ class = "MAGE", name = "Gel", hp = 100 },
	{ class = "WARRIOR", name = "Taillis", hp = 84 },
	{ class = "SHAMAN", name = "Embrun", hp = 95 },
	{ class = "WARLOCK", name = "Ébène", hp = 52, mark = 8 },
}
local FAKE_DISPEL = 7 -- Ronce

local anim
local function animTick()
	if not testing then return end
	local t = _G.GetTime()
	for i, f in ipairs(fakes) do
		local d = f.data
		if not (d.dead or d.off) then
			d.hpBase = d.hpBase or d.hp
			d.hp = GK.wave(math.min(d.hpBase, 80), 20, 0.6 + (i % 7) * 0.11, i * 1.3, t)
			if d.far ~= nil then d.far = math.floor(t / 4) % 2 == 0 end
		end
		if f:IsShown() then refresh(f, d) end
	end
	local f = fakes[FAKE_DISPEL]
	if f and f.fakeDispel then f.fakeDispel:SetShown(S().dispel ~= false and math.floor(t / 3) % 2 == 0) end
end

local function fakeMode(on)
	testing = on
	if anim then
		anim:Cancel()
		anim = nil
	end
	if on then anim = _G.C_Timer.NewTicker(0.05, animTick) end
	if on and #fakes == 0 then
		for i, data in ipairs(FAKE) do
			local f = CreateFrame("Frame", nil, holder)
			f.fake = true
			f.data = data
			style(f)
			fakes[i] = f
		end
		local f = fakes[FAKE_DISPEL]
		f.fakeDispel = CreateFrame("Frame", nil, f.over)
		f.fakeDispel:SetAllPoints(f)
		for _, tex in ipairs(GK.dispelLook(f.fakeDispel)) do tex:SetVertexColor(0.2, 0.6, 1) end -- magie
	end
	for _, f in ipairs(fakes) do f:SetShown(on) end
	for _, h in ipairs(headers) do h:SetAlpha(on and 0 or 1) end
	if on then layoutFakes() end
end

---------------------------------------------------------------------------
-- Mode édition
---------------------------------------------------------------------------
local function registerEdit()
	local E = UI.Edit
	if not E then return end
	E:Register({
		key = "group.raid", name = L.RF_NAME, owner = L.RF_NAME, point = "TOPLEFT",
		get = function() return holder end,
		getPos = function()
			local p = S().pos or DEFAULT_POS
			return p[1], p[2], p[3], p[4] or p[1]
		end,
		setPos = function(point, x, y)
			S().pos = point and { point, x, y, "CENTER" } or nil
			place()
		end,
		settings = function() UI.Window:Open("el:cadres:raid") end,
	})
	E:OnTest("group.raid", function(on) if built then fakeMode(on) end end)
end

---------------------------------------------------------------------------
-- Réglages
---------------------------------------------------------------------------
local COL_W, COL_GAP, ROW_H, GAP_ROWS, SLIDER_W = 350, 40, 44, 22, 120

local function buildPage(frame)
	local c = {}
	local page = frame
	-- rangé sous « Cadres d'unité » : l'élément s'allume ici
	local top = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
	c.on = Widgets:Switch(frame, function(v)
		if UI.Elements:Set("raid", v) then UI:Print(L.RELOAD_NEEDED) end
	end)
	top:Row(L.UF_SHOW, L.RF_SHOW_DESC, c.on)
	local body = CreateFrame("Frame", nil, frame)
	body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(ROW_H + GAP_ROWS))
	body:SetSize(COL_W * 2 + COL_GAP, 10)
	frame = body
	local rows1 = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
	local right = CreateFrame("Frame", nil, frame)
	right:SetPoint("TOPLEFT", frame, "TOPLEFT", COL_W + COL_GAP, 0)
	right:SetSize(COL_W, 10)
	local rows2 = Widgets:Rows(right, COL_W, ROW_H, GAP_ROWS)
	local function set(key)
		return function(v)
			S()[key] = v
			apply()
		end
	end
	local function slider(key, min, max, step, fmt)
		c[key] = Widgets:Slider(frame, { min = min, max = max, step = step, width = SLIDER_W, value = S()[key],
			format = fmt, onChange = set(key) })
		return c[key]
	end
	local function switch(key)
		c[key] = Widgets:Switch(frame, set(key))
		return c[key]
	end
	rows1:Section(L.RF_SEC)
	rows1:Row(L.GF_WIDTH, L.GF_WIDTH_DESC, slider("width", 60, 200, 2))
	rows1:Row(L.GF_HEIGHT, nil, slider("height", 24, 80, 1))
	c.text = Widgets:Choice(frame, { { "missing", L.RF_TEXT_MISSING }, { "pct", "%" }, { "none", L.GF_TEXT_NONE } },
		set("text"))
	rows1:Row(L.RF_TEXT, nil, c.text)
	c.layout = Widgets:Choice(frame, { { "columns", L.RF_COLUMNS }, { "rows", L.RF_ROWS } }, set("layout"))
	rows1:Row(L.GF_LAYOUT, L.RF_LAYOUT_DESC, c.layout)
	rows2:Section(L.GF_SEC_SHOW)
	rows2:Row(L.UF_HEALS, L.UF_HEALS_DESC, switch("heals"))
	rows2:Row(L.GF_DISPEL, L.GF_DISPEL_DESC, switch("dispel"))
	rows2:Row(L.GF_FADE, nil, switch("fade"))
	rows2:Row(L.GF_ALPHA, nil, slider("alpha", 30, 100, 5, function(v) return ("%d %%"):format(v) end))
	page.controls = c
end

local function showPage(frame)
	local c = frame.controls
	c.on:SetChecked(UI.db.elements.raid == true)
	for _, key in ipairs({ "width", "height", "alpha" }) do c[key]:SetValue(S()[key]) end
	for _, key in ipairs({ "heals", "dispel", "fade" }) do c[key]:SetChecked(S()[key] ~= false) end
	c.text:SetValue(S().text)
	c.layout:SetValue(S().layout)
end

-- Sous-rubrique « Débuffs » (docs/maquette-ui-groupe-debuffs.png) : à gauche le groupe, à droite le raid
local function buildDebuffs(frame)
	local c = {}
	local function column(x, title, settings, applyFn, maxMax, sizeMax)
		local host = CreateFrame("Frame", nil, frame)
		host:SetPoint("TOPLEFT", frame, "TOPLEFT", x, 0)
		host:SetSize(COL_W, 10)
		local rows = Widgets:Rows(host, COL_W, ROW_H, GAP_ROWS)
		local k = {}
		local function set(key)
			return function(v)
				settings()[key] = v
				applyFn()
			end
		end
		local function slider(key, min, max)
			k[key] = Widgets:Slider(frame, { min = min, max = max, step = 1, width = SLIDER_W, value = settings()[key],
				onChange = set(key) })
			return k[key]
		end
		local function switch(key)
			k[key] = Widgets:Switch(frame, set(key))
			return k[key]
		end
		rows:Section(title)
		rows:Row(L.DB_SHOW, nil, switch("debuffs"))
		k.debuffMode = Widgets:Choice(frame, { { "important", L.DB_IMPORTANT }, { "all", L.DB_ALL } }, set("debuffMode"))
		rows:Row(L.DB_MODE, L.DB_MODE_DESC, k.debuffMode)
		rows:Row(L.DB_MAX, nil, slider("debuffMax", 1, maxMax))
		rows:Row(L.DB_SIZE, L.DB_SIZE_DESC, slider("debuffSize", 8, sizeMax))
		rows:Row(L.DB_DUR, L.DB_DUR_DESC, switch("debuffDur"))
		rows:Row(L.DB_COUNT, L.DB_COUNT_DESC, switch("debuffCount"))
		k.settings = settings
		return k
	end
	c.group = column(0, L.GF_SUB, GK.groupSettings, GK.applyGroup, 5, 40)
	c.raid = column(COL_W + COL_GAP, L.RF_SUB, S, apply, 4, 30)
	frame.controls = c
end

local function showDebuffs(frame)
	for _, k in pairs(frame.controls) do
		local s = k.settings()
		k.debuffs:SetChecked(s.debuffs ~= false)
		k.debuffMode:SetValue(s.debuffMode or "important")
		k.debuffMax:SetValue(s.debuffMax)
		k.debuffSize:SetValue(s.debuffSize)
		k.debuffDur:SetChecked(s.debuffDur and true or false)
		k.debuffCount:SetChecked(s.debuffCount ~= false)
	end
end

-- Sous-rubrique « Soins » (docs/maquette-ui-groupe-soins.png) : à gauche le groupe, à droite le raid
local function buildHots(frame)
	local c = {}
	local function column(x, title, settings, applyFn, maxMax, sizeMax)
		local host = CreateFrame("Frame", nil, frame)
		host:SetPoint("TOPLEFT", frame, "TOPLEFT", x, 0)
		host:SetSize(COL_W, 10)
		local rows = Widgets:Rows(host, COL_W, ROW_H, GAP_ROWS)
		local k = {}
		local function set(key)
			return function(v)
				settings()[key] = v
				applyFn()
			end
		end
		local function slider(key, min, max)
			k[key] = Widgets:Slider(frame, { min = min, max = max, step = 1, width = SLIDER_W, value = settings()[key],
				onChange = set(key) })
			return k[key]
		end
		local function switch(key)
			k[key] = Widgets:Switch(frame, set(key))
			return k[key]
		end
		rows:Section(title)
		rows:Row(L.HT_SHOW, L.HT_SHOW_DESC, switch("hots"))
		rows:Row(L.HT_OTHERS, nil, switch("hotOthers"))
		rows:Row(L.DB_MAX, nil, slider("hotMax", 1, maxMax))
		rows:Row(L.HT_DEF, L.HT_DEF_DESC, switch("defensives"))
		rows:Row(L.DB_SIZE, L.HT_SIZE_DESC, slider("hotSize", 8, sizeMax))
		rows:Row(L.DB_DUR, L.DB_DUR_DESC, switch("hotDur"))
		k.settings = settings
		return k
	end
	c.group = column(0, L.GF_SUB, GK.groupSettings, GK.applyGroup, 5, 40)
	c.raid = column(COL_W + COL_GAP, L.RF_SUB, S, apply, 4, 30)
	frame.controls = c
end

local function showHots(frame)
	for _, k in pairs(frame.controls) do
		local s = k.settings()
		k.hots:SetChecked(s.hots ~= false)
		k.hotOthers:SetChecked(s.hotOthers == true)
		k.hotMax:SetValue(s.hotMax)
		k.hotSize:SetValue(s.hotSize)
		k.defensives:SetChecked(s.defensives ~= false)
		k.hotDur:SetChecked(s.hotDur and true or false)
	end
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
local UNIT_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_NAME_UPDATE", "UNIT_CONNECTION", "UNIT_FLAGS",
	"UNIT_HEAL_PREDICTION" }
local ALL_EVENTS = { "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "RAID_TARGET_UPDATE", "PLAYER_TARGET_CHANGED" }

el = UI.Elements:Register({
	key = "raid",
	name = L.RF_NAME,
	desc = L.RF_DESC,
	parent = "cadres", -- sous-rubrique « Raid » des cadres d'unité
	subLabel = L.RF_SUB,
	order = 23,
	default = false,
	reload = true, -- cadres de raid du jeu rendus après un /reload
	settings = { width = 110, height = 46, text = "missing", layout = "columns", dispel = true, fade = true,
		alpha = 90, heals = true, debuffs = true, debuffMode = "important", debuffMax = 2, debuffSize = 16,
		debuffDur = false, debuffCount = true, hots = true, hotOthers = false, hotMax = 2, hotSize = 12, hotDur = false,
		defensives = true }, -- et pos = { point, x, y, relPoint }
	page = { build = buildPage, onShow = showPage },
	extraPages = { { key = "debuffs", label = L.DB_SUB, desc = L.DB_DESC, build = buildDebuffs, onShow = showDebuffs },
		{ key = "hots", label = L.HT_SUB, desc = L.HT_DESC, build = buildHots, onShow = showHots } },
	Enable = function()
		UI:AfterCombat(build)
		for _, event in ipairs(UNIT_EVENTS) do
			pcall(UI.On, UI, event, el, function(unit) if built and not testing then refreshUnit(unit) end end)
		end
		for _, event in ipairs(ALL_EVENTS) do
			pcall(UI.On, UI, event, el, function() if built then refreshAll() end end)
		end
		UI:On("PLAYER_ENTERING_WORLD", el, function() if built then muteGame() end end)
		registerEdit()
	end,
	Disable = function()
		UI:OffAll(el)
		if UI.Edit then
			UI.Edit:OffTest("group.raid")
			UI.Edit:Unregister("group.raid")
		end
	end,
})
