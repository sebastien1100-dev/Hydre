-- HydreUI · Cadres de groupe, étape 1 : le groupe (docs/maquette-ui-groupe.png, validée le 11/12/2026 ; le raid,
-- en tuiles, viendra ensuite). Une barre rectangulaire par membre : vie en fond (couleur de classe assombrie), nom
-- en couleur de classe, vie en % à droite, rôle au début, chef après le nom, marque de raid à droite, ressource en
-- trait fin dessous ; contour de la couleur d'un affaiblissement que tu peux dissiper ; ta cible : contour blanc ;
-- hors de portée : estompé ; mort, déconnecté : gris, écrit à droite. Clic : cibler ; clic droit : menu du jeu.
-- Les barres sont celles d'un en-tête de groupe du jeu (SecureGroupHeaderTemplate) : le jeu les montre et les range,
-- même en combat ; leurs réglages ne changent que hors combat. Vie, % et marque : valeurs peut-être secrètes, passées
-- telles quelles aux fonctions du jeu qui les acceptent (relevés /hui vie, /hui groupe). Affaiblissements : conteneur
-- d'effets du jeu (comme les débuffs de la cible), qui colore lui-même le contour, aussi en combat.
-- Cadres de groupe du jeu : invisibles et sans souris, jamais déplacés. Couper l'élément : /reload.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local GL = UI.GroupLogic

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local hooksecurefunc = _G.hooksecurefunc
local InCombatLockdown = _G.InCombatLockdown

local el
local function S() return el:Settings() end

local issecret = _G.issecretvalue or function() return false end
local function known(v) return v ~= nil and not issecret(v) end
local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b = pcall(fn, ...)
	if ok then return a, b end
end
local function yes(fn, ...)
	local v = call(fn, ...)
	return known(v) and v and true or false
end

local DEFAULT_POS = { "TOPLEFT", 24, -240, "TOPLEFT" }
local GAP, EDGE = 6, 2

local built = false
local holder, header, petHeader
local fakes = {}
local testing = false
local buttons = {} -- barres habillées (celles du jeu et les fausses)

local function alpha() return (S().alpha or 90) / 100 end
local function petHeight() return math.max(16, math.floor((S().height or 38) * 0.7 + 0.5)) end

---------------------------------------------------------------------------
-- Habillage d'une barre
---------------------------------------------------------------------------
local dispelBox

local function style(f)
	if f.hydre then return end
	f.hydre = true
	buttons[#buttons + 1] = f
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	Widgets:Border(f, "line2")
	f.hp = CreateFrame("StatusBar", nil, f)
	f.hp:SetPoint("TOPLEFT", EDGE + 1, -(EDGE + 1))
	f.hp:SetPoint("BOTTOMRIGHT", -(EDGE + 1), EDGE + 1)
	f.hp:SetStatusBarTexture(T.tex.plain)
	f.hp:SetMinMaxValues(0, 1)
	f.hp:SetValue(1)
	f.power = CreateFrame("StatusBar", nil, f)
	f.power:SetPoint("BOTTOMLEFT", f.hp, "BOTTOMLEFT")
	f.power:SetPoint("BOTTOMRIGHT", f.hp, "BOTTOMRIGHT")
	f.power:SetHeight(3)
	f.power:SetStatusBarTexture(T.tex.plain)
	f.power:SetFrameLevel(f.hp:GetFrameLevel() + 1)
	local over = CreateFrame("Frame", nil, f)
	over:SetAllPoints()
	over:SetFrameLevel(f.hp:GetFrameLevel() + 2)
	f.over = over
	f.role = over:CreateTexture(nil, "OVERLAY")
	f.role:SetSize(14, 14)
	f.role:SetPoint("LEFT", 8, 0)
	f.name = Widgets:Text(over, "text", "text")
	f.name:SetWordWrap(false)
	f.name:SetJustifyH("LEFT")
	f.leader = over:CreateTexture(nil, "OVERLAY")
	f.leader:SetSize(11, 11)
	f.leader:SetTexture(T.tex.flag)
	f.leader:SetVertexColor(T:RGB("gold"))
	f.leader:SetPoint("LEFT", f.name, "RIGHT", 6, 0)
	f.pct = Widgets:Text(over, "text", "text")
	f.pct:SetPoint("RIGHT", -8, 0)
	f.state = Widgets:Text(over, "text", "text3")
	f.state:SetPoint("RIGHT", -8, 0)
	f.mark = over:CreateTexture(nil, "OVERLAY")
	f.mark:SetSize(14, 14)
	f.mark:SetTexture(T.tex.raidMarks)
	f.mark:SetPoint("RIGHT", f.pct, "LEFT", -8, 0)
	f.name:SetPoint("RIGHT", f.mark, "LEFT", -6, 0)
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

-- Marque d'un affaiblissement à dissiper, bien visible : contour épais, voile léger de la même couleur sur toute
-- la barre, pulsation douce. Rend les textures à colorer (par le jeu, ou à la main en mode test).
local DISPEL_W, WASH = 2, 0.2
local function dispelLook(frame)
	local list = {}
	local wash = frame:CreateTexture(nil, "ARTWORK")
	wash:SetAllPoints()
	wash:SetColorTexture(1, 1, 1)
	wash:SetAlpha(WASH)
	list[1] = wash
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local t = frame:CreateTexture(nil, "OVERLAY")
		t:SetColorTexture(1, 1, 1)
		if side == "TOP" or side == "BOTTOM" then
			t:SetPoint(side .. "LEFT")
			t:SetPoint(side .. "RIGHT")
			t:SetHeight(DISPEL_W)
		else
			t:SetPoint("TOP" .. side)
			t:SetPoint("BOTTOM" .. side)
			t:SetWidth(DISPEL_W)
		end
		list[#list + 1] = t
	end
	local ag = frame:CreateAnimationGroup()
	ag:SetLooping("BOUNCE")
	local a = ag:CreateAnimation("Alpha")
	a:SetFromAlpha(1)
	a:SetToAlpha(0.45)
	a:SetDuration(0.6)
	a:SetSmoothing("IN_OUT")
	ag:Play()
	return list
end

-- Contour d'un affaiblissement à dissiper : conteneur d'effets du jeu, un seul effet, de la taille de la barre ;
-- son icône invisible, contour et voile colorés par le jeu selon le type (magie, malédiction...)
local function dispelInit(button)
	for _, t in ipairs(dispelLook(button)) do
		if button.AddDispelTypeTexture then pcall(button.AddDispelTypeTexture, button, t) end
	end
	local hidden = button:CreateTexture(nil, "ARTWORK")
	hidden:SetAlpha(0)
	hidden:SetSize(1, 1)
	pcall(button.SetIcon, button, hidden)
	if button.SetMouseClickEnabled then pcall(button.SetMouseClickEnabled, button, false) end
	if button.SetMouseMotionEnabled then pcall(button.SetMouseMotionEnabled, button, false) end
	pcall(button.EnableMouse, button, false)
end

-- Conteneur d'effets de la barre f (unité f.unit), de taille w × h ; refait si la taille a changé (hors combat).
-- Partagé avec les cadres de raid (UI.GroupKit).
local function dispelBoxFor(f, want, w, h)
	if f.fake or not f.unit then return end
	if f.dispel and (f.dispelW ~= w or f.dispelH ~= h) and not InCombatLockdown() then
		pcall(f.dispel.SetUnit, f.dispel, nil)
		f.dispel:Hide()
		f.dispel = nil
	end
	if not f.dispel and want then
		local C = _G.C_AddOns
		if C and not C.IsAddOnLoaded("Blizzard_AuraContainer") then pcall(C.LoadAddOn, "Blizzard_AuraContainer") end
		local ok, c = pcall(CreateFrame, "AuraContainer", nil, f.over, "CustomAuraContainerTemplate")
		if not ok or not c then return end
		c:SetPoint("TOPLEFT", f, "TOPLEFT")
		c:SetSize(1, 1)
		local filter = "HARMFUL"
		local F = _G.AuraUtil and _G.AuraUtil.AuraFilters
		if F and F.Dispellable then filter = filter .. "|" .. F.Dispellable else filter = filter .. "|RAID" end
		pcall(c.AddAuraGroup, c, "dispel", filter, { maxFrameCount = 1, initializeFrame = dispelInit,
			layout = { elementWidth = w, elementHeight = h, elementSpacing = 0, lineSpacing = 0 } })
		f.dispel, f.dispelW, f.dispelH = c, w, h
	end
	if f.dispel then
		f.dispel:SetShown(want)
		pcall(f.dispel.SetUnit, f.dispel, f.unit)
		pcall(f.dispel.UpdateAllAuras, f.dispel)
	end
end

dispelBox = function(f)
	dispelBoxFor(f, S().dispel ~= false, S().width or 260, f.pet and petHeight() or (S().height or 38))
end

---------------------------------------------------------------------------
-- Ce que montre une barre
---------------------------------------------------------------------------
local function paintBox(f)
	local r, g, b = T:RGB("bg")
	f.bg:SetColorTexture(r, g, b, alpha())
	f.power:SetShown(S().power ~= false)
	f.pct:SetShown(S().text ~= "none")
	T:SetFontSize(f.name, "text", math.max(10, math.min(16, math.floor((S().height or 38) * 0.36 + 0.5))))
	T:SetFontSize(f.pct, "text", math.max(9, math.min(15, math.floor((S().height or 38) * 0.34 + 0.5))))
	T:SetFontSize(f.state, "text", math.max(9, math.min(15, math.floor((S().height or 38) * 0.34 + 0.5))))
end

local function nameLeft(f, hasRole)
	f.name:ClearAllPoints()
	f.name:SetPoint("LEFT", hasRole and 28 or 10, 0)
	f.name:SetPoint("RIGHT", f.mark, "LEFT", -6, 0)
end

-- d : fausses données (mode test) ; sinon, l'unité de la barre
local function refresh(f, d)
	if not f.hydre then return end
	paintBox(f)
	local unit = f.unit
	local class, name, dead, off, role, leader
	if d then
		class, name, dead, off, role, leader = d.class, d.name, d.dead, d.off, d.role, d.leader
	elseif unit then
		local _, c = call(_G.UnitClass, f.pet and GL.Owner(unit) or unit)
		class = known(c) and c or nil
		name = call(_G.GetUnitName, unit, false) or call(_G.UnitName, unit)
		dead = yes(_G.UnitIsDeadOrGhost, unit)
		local conn = call(_G.UnitIsConnected, unit)
		off = known(conn) and conn == false
		if not f.pet then
			local rr = call(_G.UnitGroupRolesAssigned, unit)
			role = known(rr) and rr or nil
			leader = yes(_G.UnitIsGroupLeader, unit)
		end
	else
		return
	end
	-- vie, couleur de classe assombrie
	local cr, cg, cb = T:RGB(class or "text")
	f.hp:GetStatusBarTexture():SetVertexColor(GL.Dark(cr, cg, cb))
	local gone = dead or off
	f.hp:SetShown(not gone)
	if d then
		f.hp:SetMinMaxValues(0, 100)
		f.hp:SetValue(d.hp)
		f.pct:SetFormattedText("%d %%", d.hp)
	else
		local hpMax = call(_G.UnitHealthMax, unit)
		if hpMax ~= nil then pcall(f.hp.SetMinMaxValues, f.hp, 0, hpMax) end
		local hp = call(_G.UnitHealth, unit)
		if hp ~= nil then pcall(f.hp.SetValue, f.hp, hp) end
		local CC = _G.CurveConstants
		local p = CC and CC.ScaleTo100 and call(_G.UnitHealthPercent, unit, true, CC.ScaleTo100)
		if p ~= nil then pcall(f.pct.SetFormattedText, f.pct, "%d %%", p) else f.pct:SetText("") end
	end
	-- ressource
	if S().power ~= false and not gone then
		local pType = d and d.pType or call(_G.UnitPowerType, unit)
		f.power:GetStatusBarTexture():SetVertexColor(T:RGB(GL.PowerColor(known(pType) and pType or 0)))
		if d then
			f.power:SetMinMaxValues(0, 100)
			f.power:SetValue(d.pw or 0)
		else
			local pm = call(_G.UnitPowerMax, unit)
			if pm ~= nil then pcall(f.power.SetMinMaxValues, f.power, 0, pm) end
			local pv = call(_G.UnitPower, unit)
			if pv ~= nil then pcall(f.power.SetValue, f.power, pv) end
		end
		f.power:Show()
	else
		f.power:Hide()
	end
	-- textes
	f.name:SetText(name or "")
	f.name:SetTextColor(T:RGB(gone and "text3" or (class or "text")))
	f.state:SetText(dead and L.GF_DEAD or (off and L.GF_OFFLINE or ""))
	f.state:SetTextColor(T:RGB(dead and "loss" or "text3"))
	f.state:SetShown(gone)
	f.pct:SetShown(not gone and S().text ~= "none")
	local tex = role and GL.RoleTexture(role)
	f.role:SetShown(tex ~= nil)
	if tex then
		f.role:SetTexture(T.tex[tex])
		f.role:SetVertexColor(T:RGB("text"))
	end
	nameLeft(f, tex ~= nil)
	f.leader:SetShown(leader and true or false)
	-- marque de raid (secrète : posée par le jeu dans la texture)
	local shown = false
	if d then
		if d.mark then
			pcall(f.mark.SetSpriteSheetCell, f.mark, d.mark, 4, 4)
			shown = true
		end
	else
		local okM, mi = pcall(function() return _G.GetRaidTargetIndex(unit) end)
		if okM and mi ~= nil then shown = pcall(f.mark.SetSpriteSheetCell, f.mark, mi, 4, 4) end
	end
	f.mark:SetShown(shown)
	-- contour : ta cible en blanc
	local target = d and d.target
	if not d then
		local t = call(_G.UnitIsUnit, unit, "target")
		target = known(t) and t or false
	end
	f:SetBorderColor(target and "white" or "line2")
	-- portée
	if d then
		f:SetAlpha(d.far and S().fade ~= false and 0.45 or 1)
	end
end

local function rangeTick()
	if not built or S().fade == false then return end
	for _, f in ipairs(buttons) do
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
	for _, f in ipairs(buttons) do
		if not f.fake and f.unit and (unit == nil or f.unit == unit) and f:IsVisible() then refresh(f) end
	end
end

local function refreshAll() refreshUnit(nil) end

---------------------------------------------------------------------------
-- Cadres de groupe du jeu : invisibles et sans souris (hors combat), jamais déplacés
---------------------------------------------------------------------------
local muted = {}

local function noMouse(f, depth)
	if depth > 4 or not f or (f.IsForbidden and f:IsForbidden()) then return end
	if f.EnableMouse then pcall(f.EnableMouse, f, false) end
	for _, child in ipairs({ f:GetChildren() }) do noMouse(child, depth + 1) end
end

local function mute(f)
	if not f or (f.IsForbidden and f:IsForbidden()) then return end
	if not muted[f] then
		muted[f] = true
		-- le jeu peut passer une transparence secrète (portée) : ne jamais la comparer
		hooksecurefunc(f, "SetAlpha", function(self, a)
			if el.on and not issecret(a) and a ~= 0 then self:SetAlpha(0) end
		end)
		if f.HookScript then
			f:HookScript("OnShow", function(self)
				if el.on then
					self:SetAlpha(0)
					UI:AfterCombat(function() noMouse(self, 0) end)
				end
			end)
		end
	end
	f:SetAlpha(0)
	noMouse(f, 0)
end

local function muteGame()
	if InCombatLockdown() then return UI:AfterCombat(muteGame) end
	mute(_G.PartyFrame)
	mute(_G.CompactPartyFrame)
	local pool = _G.PartyFrame and _G.PartyFrame.PartyMemberFramePool
	if pool and pool.EnumerateActive then
		for mf in pool:EnumerateActive() do noMouse(mf, 0) end
	end
	-- barres des membres : enfants des conteneurs cachés ci-dessus (leur transparence suit) ; seulement la souris
	-- coupée, sans surveiller leur SetAlpha (le jeu y passe la portée, secrète)
	for i = 1, 5 do
		local f = _G["PartyMemberFrame" .. i]
		if f and f:GetParent() ~= _G.PartyFrame then mute(f) elseif f then noMouse(f, 0) end
		local c = _G["CompactPartyFrameMember" .. i]
		if c and not (c.IsForbidden and c:IsForbidden()) then noMouse(c, 0) end
	end
end

---------------------------------------------------------------------------
-- En-tête du jeu, place, réglages (hors combat)
---------------------------------------------------------------------------
-- Code protégé du jeu (chaque nouvelle barre) : taille et clics seulement ; RegisterForClicks n'y est pas permis
-- (fait dans initButton, hors combat).

local function configString(pet)
	return ([[
		self:SetWidth(%d)
		self:SetHeight(%d)
		self:SetAttribute("*type1", "target")
		self:SetAttribute("*type2", "togglemenu")
		self:GetParent():CallMethod("initButton", self:GetName())
	]]):format(S().width or 260, pet and petHeight() or (S().height or 38))
end

local function holderSize()
	local n = 5
	local w, h = GL.Size(n, S().width or 260, S().height or 38, GAP, S().layout == "row")
	if S().pets ~= false then h = h + GAP + petHeight() end -- un familier sous les joueurs, au mode édition
	holder:SetSize(w, h)
end

local function place()
	if not holder then return end
	local p = S().pos or DEFAULT_POS
	holder:ClearAllPoints()
	holder:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
end

local function layoutFakes()
	local row = S().layout == "row"
	local w, h = S().width or 260, S().height or 38
	local players = 0
	for _, f in ipairs(fakes) do
		if not f.pet then players = players + 1 end
	end
	for i, f in ipairs(fakes) do
		f:ClearAllPoints()
		if f.pet then
			-- familiers : sous tous les joueurs
			f:SetSize(w, petHeight())
			f:SetShown(testing and S().pets ~= false)
			local below = row and h or players * (h + GAP) - GAP
			f:SetPoint("TOPLEFT", holder, "TOPLEFT", (i - players - 1) * (w + GAP), -(below + GAP))
		elseif row then
			f:SetSize(w, h)
			f:SetPoint("TOPLEFT", holder, "TOPLEFT", (i - 1) * (w + GAP), 0)
		else
			f:SetSize(w, h)
			f:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -(i - 1) * (h + GAP))
		end
		refresh(f, f.data)
	end
end

local function apply()
	if not built then return end
	if InCombatLockdown() then return UI:AfterCombat(apply) end
	holderSize()
	local point, x, y = GL.Flow(S().layout == "row", GAP)
	header:SetAttribute("initialConfigFunction", configString())
	header:SetAttribute("point", point)
	header:SetAttribute("xOffset", x)
	header:SetAttribute("yOffset", y)
	header:SetAttribute("showPlayer", S().showMe ~= false)
	header:ClearAllPoints()
	header:SetPoint("TOPLEFT", holder, "TOPLEFT")
	-- familiers : sous tous les joueurs (l'en-tête du jeu prend la taille de ses barres)
	petHeader:SetAttribute("initialConfigFunction", configString(true))
	petHeader:SetAttribute("point", point)
	petHeader:SetAttribute("xOffset", x)
	petHeader:SetAttribute("yOffset", y)
	petHeader:SetAttribute("showPlayer", S().showMe ~= false)
	petHeader:ClearAllPoints()
	petHeader:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -GAP)
	petHeader:SetShown(S().pets ~= false)
	for _, f in ipairs(buttons) do
		if not f.fake then
			f:SetSize(S().width or 260, f.pet and petHeight() or (S().height or 38))
			dispelBox(f)
		end
	end
	layoutFakes()
	refreshAll()
end

local function build()
	if built then return end
	built = true
	holder = CreateFrame("Frame", "HydreUIPartyHolder", UIParent)
	holder:SetFrameStrata("LOW")
	place()
	local function initButton(self, name)
		local f = _G[name]
		if not f then return end
		f.pet = self == petHeader
		style(f)
		f.Refresh = refresh
		f.unit = f:GetAttribute("unit")
		UI:AfterCombat(function() f:RegisterForClicks("AnyUp") end)
		dispelBox(f)
		refresh(f)
	end
	local function newHeader(name, template)
		local h = CreateFrame("Frame", name, UIParent, template)
		h:SetFrameStrata("LOW")
		h.initButton = initButton
		h:SetAttribute("template", "SecureUnitButtonTemplate")
		h:SetAttribute("showParty", true)
		h:SetAttribute("showRaid", false)
		h:SetAttribute("showSolo", false)
		return h
	end
	header = newHeader("HydreUIParty", "SecureGroupHeaderTemplate")
	header:SetAttribute("groupBy", "ASSIGNEDROLE")
	header:SetAttribute("groupingOrder", "TANK,HEALER,DAMAGER,NONE")
	header:SetAttribute("sortMethod", "INDEX")
	petHeader = newHeader("HydreUIPartyPets", "SecureGroupPetHeaderTemplate")
	petHeader:SetAttribute("filterOnPet", true)
	apply()
	header:Show()
	if S().pets ~= false then petHeader:Show() end
	muteGame()
	_G.C_Timer.NewTicker(0.2, rangeTick)
end

---------------------------------------------------------------------------
-- Mode test : cinq faux membres (ceux de la maquette)
---------------------------------------------------------------------------
local FAKE = {
	{ class = "PALADIN", name = "Nestor", hp = 92, pw = 60, pType = 0, role = "TANK", leader = true },
	{ class = "PRIEST", name = "Prêt Asoigner", hp = 71, pw = 35, pType = 0, role = "HEALER" },
	{ class = "MAGE", name = "Brindille", hp = 38, pw = 80, pType = 0, role = "DAMAGER", mark = 1, target = true },
	{ class = "ROGUE", name = "Arsène Lupink", hp = 100, pw = 90, pType = 3, role = "DAMAGER", far = true },
	{ class = "WARRIOR", name = "Morne Plume", hp = 0, role = "DAMAGER", dead = true },
	{ class = "PALADIN", name = "Croc", hp = 84, pw = 70, pType = 2, pet = true },
}

-- Animation du mode test : la vie et la ressource montent et descendent, un membre s'éloigne et revient, un
-- affaiblissement à dissiper va et vient (le mort reste mort).
local anim
local function wave(base, amp, speed, phase, t)
	return math.max(1, math.min(100, math.floor(base + amp * math.sin(t * speed + phase) + 0.5)))
end

local function animTick()
	if not testing then return end
	local t = _G.GetTime()
	for i, f in ipairs(fakes) do
		local d = f.data
		if not d.dead then
			d.hpBase = d.hpBase or d.hp
			d.hp = wave(math.min(d.hpBase, 78), 22, 0.8 + i * 0.13, i * 1.7, t)
			if d.pw then
				d.pwBase = d.pwBase or d.pw
				d.pw = wave(math.min(d.pwBase, 75), 25, 0.5 + i * 0.07, i, t)
			end
			if d.far ~= nil or i == 4 then d.far = math.floor(t / 4) % 2 == 0 end
		end
		if f:IsShown() then refresh(f, d) end
	end
	if fakes[2] and fakes[2].fakeDispel then fakes[2].fakeDispel:SetShown(math.floor(t / 3) % 2 == 0) end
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
			f.pet = data.pet
			f.data = data
			style(f)
			fakes[i] = f
		end
	end
	for _, f in ipairs(fakes) do f:SetShown(on) end
	if header then header:SetAlpha(on and 0 or 1) end
	if petHeader then petHeader:SetAlpha(on and 0 or 1) end
	if on then
		layoutFakes()
		-- affaiblissement à dissiper sur le 2e, à la couleur de la magie
		local f = fakes[2]
		if not f.fakeDispel then
			f.fakeDispel = CreateFrame("Frame", nil, f.over)
			f.fakeDispel:SetAllPoints(f)
			for _, tex in ipairs(dispelLook(f.fakeDispel)) do tex:SetVertexColor(0.2, 0.6, 1) end
		end
		f.fakeDispel:Show()
	end
end

---------------------------------------------------------------------------
-- Mode édition
---------------------------------------------------------------------------
local function registerEdit()
	local E = UI.Edit
	if not E then return end
	E:Register({
		key = "group.party", name = L.GF_NAME, owner = L.GF_NAME, point = "TOPLEFT",
		get = function() return holder end,
		getPos = function()
			local p = S().pos or DEFAULT_POS
			return p[1], p[2], p[3], p[4] or p[1]
		end,
		setPos = function(point, x, y)
			S().pos = point and { point, x, y, "CENTER" } or nil
			place()
		end,
		settings = function() UI.Window:Open("el:cadres:groupe") end,
	})
	E:OnTest("group.party", function(on) if built then fakeMode(on) end end)
end

---------------------------------------------------------------------------
-- Réglages
---------------------------------------------------------------------------
local COL_W, COL_GAP, ROW_H, GAP_ROWS, SLIDER_W = 350, 40, 44, 22, 120

local function buildPage(frame)
	local c = {}
	-- rangé sous « Cadres d'unité » : l'élément s'allume ici
	local top = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
	c.on = Widgets:Switch(frame, function(v)
		if UI.Elements:Set("groupe", v) then UI:Print(L.RELOAD_NEEDED) end
	end)
	top:Row(L.UF_SHOW, L.GF_SHOW_DESC, c.on)
	local body = CreateFrame("Frame", nil, frame)
	body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(ROW_H + GAP_ROWS))
	body:SetSize(COL_W * 2 + COL_GAP, 10)
	local page = frame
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
	rows1:Section(L.GF_SEC_GROUP)
	rows1:Row(L.GF_WIDTH, L.GF_WIDTH_DESC, slider("width", 120, 400, 2))
	rows1:Row(L.GF_HEIGHT, nil, slider("height", 20, 60, 1))
	c.text = Widgets:Choice(frame, { { "none", L.GF_TEXT_NONE }, { "pct", "%" } }, set("text"))
	rows1:Row(L.GF_TEXT, nil, c.text)
	c.layout = Widgets:Choice(frame, { { "column", L.GF_COLUMN }, { "row", L.GF_ROW } }, set("layout"))
	rows1:Row(L.GF_LAYOUT, nil, c.layout)
	rows1:Row(L.GF_SHOW_ME, L.GF_SHOW_ME_DESC, switch("showMe"))
	rows1:Row(L.GF_PETS, L.GF_PETS_DESC, switch("pets"))
	rows2:Section(L.GF_SEC_SHOW)
	rows2:Row(L.GF_POWER, L.GF_POWER_DESC, switch("power"))
	rows2:Row(L.GF_DISPEL, L.GF_DISPEL_DESC, switch("dispel"))
	rows2:Row(L.GF_FADE, nil, switch("fade"))
	rows2:Row(L.GF_ALPHA, nil, slider("alpha", 30, 100, 5, function(v) return ("%d %%"):format(v) end))
	page.controls = c
end

local function showPage(frame)
	local c = frame.controls
	for _, key in ipairs({ "width", "height", "alpha" }) do c[key]:SetValue(S()[key]) end
	c.on:SetChecked(UI.db.elements.groupe == true)
	for _, key in ipairs({ "showMe", "pets", "power", "dispel", "fade" }) do c[key]:SetChecked(S()[key] ~= false) end
	c.text:SetValue(S().text)
	c.layout:SetValue(S().layout)
end

-- Pièces partagées avec les cadres de raid (Raid.lua, chargé après)
UI.GroupKit = {
	call = call, known = known, yes = yes, issecret = issecret,
	dispelLook = dispelLook, dispelBoxFor = dispelBoxFor, noMouse = noMouse, wave = wave,
}

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
local UNIT_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
	"UNIT_NAME_UPDATE", "UNIT_CONNECTION", "UNIT_FLAGS" }
local ALL_EVENTS = { "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED", "PARTY_LEADER_CHANGED", "RAID_TARGET_UPDATE",
	"PLAYER_TARGET_CHANGED" }

el = UI.Elements:Register({
	key = "groupe",
	name = L.GF_NAME,
	desc = L.GF_DESC,
	parent = "cadres", -- sous-rubrique « Groupe » des cadres d'unité (demande du joueur)
	subLabel = L.GF_SUB,
	order = 22,
	default = false,
	reload = true, -- cadres de groupe du jeu rendus après un /reload
	settings = { width = 260, height = 38, text = "pct", layout = "column", showMe = true, power = true,
		dispel = true, fade = true, alpha = 90, pets = true }, -- et pos = { point, x, y, relPoint }
	page = { build = buildPage, onShow = showPage },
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
			UI.Edit:OffTest("group.party")
			UI.Edit:Unregister("group.party")
		end
	end,
})
