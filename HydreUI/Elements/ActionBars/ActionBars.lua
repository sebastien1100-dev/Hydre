-- HydreUI · Barres d'action (docs/maquette-ui-barres-action.png, validée le 10/12/2026). En trois étapes : 1) barres
-- 1 à 8 (0.17.0) ; 2) familier, postures, boutons spéciaux (0.18.0) ; 3) réputation (0.19.0 ; l'XP reste à Hydre).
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
-- Étape 2 : familier et postures (boutons du jeu, 10 au plus ; leur barre du jeu est rangée), au-dessus des barres
local GROUPS = {
	{ key = "pet", prefix = "PetActionButton", max = 10, pet = true, name = "AB_PET",
		game = { "PetActionBar", "PetActionBarFrame" }, pos = { "BOTTOM", -70, 102 } },
	{ key = "stance", prefix = "StanceButton", max = 10, stance = true, name = "AB_STANCE",
		game = { "StanceBar", "StanceBarFrame" }, pos = { "BOTTOM", 172, 102 } },
}
local ALL, BAR = {}, {}
for i, b in ipairs(BARS) do
	b.index, b.max, b.name = i, 12, "AB_BAR" .. i
	ALL[#ALL + 1] = b
end
for _, g in ipairs(GROUPS) do ALL[#ALL + 1] = g end
for _, b in ipairs(ALL) do BAR[b.key] = b end

local function barDefaults(i)
	local side = i == 3 or i == 4
	return { show = i <= 4, count = 12, per = side and 1 or 12, size = side and 32 or 36, gap = 4, panel = true,
		vis = "always", alpha = 100, hotkey = true, macro = false, charges = true, cd = true }
end

local BAR_DEFAULTS = {}
for i, b in ipairs(BARS) do BAR_DEFAULTS[b.key] = barDefaults(i) end
for _, g in ipairs(GROUPS) do
	BAR_DEFAULTS[g.key] = { show = true, count = 10, per = 10, size = 30, gap = 4, panel = true, vis = "always",
		alpha = 100, hotkey = true, macro = false, charges = false, cd = true }
end
-- Boutons spéciaux : taille seulement (le jeu les montre quand il en a besoin)
BAR_DEFAULTS.extra = { size = 52, hotkey = true, charges = true }
BAR_DEFAULTS.vehicle = { size = 32 }
-- Réputation (étape 3) : barre fine sous la barre 1 ; les barres d'XP et de réputation du jeu cachées (l'XP : Hydre)
BAR_DEFAULTS.rep = { show = true, width = 476, height = 4, text = true, hideGame = true }

local function numForms()
	local n = _G.GetNumShapeshiftForms and _G.GetNumShapeshiftForms() or 0
	return issecret(n) and 0 or n
end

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
	local c = d.proc and "gold" or ((d.down or d.active) and "white") or (d.over and "text") or "label"
	d.edge:SetVertexColor(T:RGB(c))
end

-- Temps de recharge en chiffres : écrits par le jeu lui-même (cachés aux addons en combat), seulement avec son
-- option « countdownForCooldowns » (mise en marche par l'élément, rendue quand on le coupe) ; une barre qui n'en veut
-- pas : chiffres recachés après chaque passage du jeu (crochet seulement)
local hookedCd = {}
local function countdown(b, s)
	local cd = b.cooldown
	if not (cd and cd.SetHideCountdownNumbers) then return end
	if not hookedCd[cd] then
		hookedCd[cd] = true
		_G.hooksecurefunc(cd, "SetHideCountdownNumbers", function(self, hide)
			if not hide and el.on and ours[b] and BS(ours[b].key).cd == false then self:SetHideCountdownNumbers(true) end
		end)
	end
	cd:SetHideCountdownNumbers(s.cd == false)
end

local function texts(b)
	local s = BS(ours[b].key)
	countdown(b, s)
	if b.HotKey then b.HotKey:SetAlpha(s.hotkey and 1 or 0) end
	if b.hydre and b.hydre.macro then b.hydre.macro:SetShown(s.macro and true or false) end
	if b.Count then b.Count:SetAlpha(s.charges and 1 or 0) end
end

local function fitTexts(b, size)
	font(b.HotKey, math.max(8, math.floor(size * 0.26 + 0.5)))
	font(b.Count, math.max(9, math.floor(size * 0.3 + 0.5)))
	font(b.hydre and b.hydre.macro, math.max(8, math.floor(size * 0.22 + 0.5)))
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
	-- nom de la macro : le jeu cache le sien sur ses barres (réglage du jeu) ; une copie à nous, en bas du bouton,
	-- reprend le texte qu'il y écrit (texte possiblement secret : recopié tel quel, jamais lu)
	if b.Name then
		local m = b:CreateFontString(nil, "OVERLAY")
		T:SetFontSize(m, "unitValue", 8, nil, "OUTLINE")
		m:SetPoint("BOTTOMLEFT", 2, 3)
		m:SetPoint("BOTTOMRIGHT", -2, 3)
		m:SetJustifyH("CENTER")
		m:SetWordWrap(false)
		m:SetTextColor(T:RGB("text"))
		d.macro = m
		m:SetText(b.Name:GetText())
		_G.hooksecurefunc(b.Name, "SetText", function(_, text) m:SetText(text) end)
		b.Name:SetAlpha(0)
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
	local bar = CreateFrame("Frame", "HydreUIActionBar" .. (def.index or def.key), UIParent, "SecureHandlerStateTemplate")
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
	for i = 1, def.max do
		local b = _G[def.prefix .. i]
		if b and not (b.IsForbidden and b:IsForbidden()) then
			ours[b] = def
			local ok, err = pcall(skin, b)
			if not ok then _G.geterrorhandler()(err) end
			if def.stance and b.SetChecked then -- posture active : liseré blanc
				_G.hooksecurefunc(b, "SetChecked", function(self, on)
					if self.hydre then
						self.hydre.active = on and true or false
						paintEdge(self)
					end
				end)
			end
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

local function visibility(def, s)
	if not s.show or s.vis == "never" then return "hide" end
	if def.stance and numForms() == 0 then return "hide" end
	local base = "[petbattle] hide; "
	if def.pet or def.stance then base = "[petbattle][overridebar][vehicleui][possessbar] hide; " end
	local cond = def.pet and "[pet" or "["
	if s.vis == "combat" then return base .. cond .. (def.pet and ",combat]" or "combat]") .. " show; hide" end
	if def.pet then return base .. "[pet] show; hide" end
	return base .. "show"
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
	local n = def.pet and 10 or def.stance and math.max(1, math.min(10, numForms())) or math.max(1, math.min(12, s.count))
	local per = math.max(1, math.min(n, s.per))
	local rows = math.ceil(n / per)
	local size, gap = s.size, s.gap
	bar:SetSize(per * (size + gap) - gap, rows * (size + gap) - gap)
	bar.panel:SetShown(s.panel and true or false)
	for i = 1, def.max do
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
	_G.RegisterStateDriver(bar, "visibility", visibility(def, s))
end

---------------------------------------------------------------------------
-- Boutons spéciaux (étape 2) : action en plus (cadre du jeu, à la taille voulue) et quitter le véhicule (bouton du
-- jeu, invisible, sous notre case carrée et sa flèche). Le jeu les montre quand il en a besoin.
---------------------------------------------------------------------------
local SPECIALS = {
	{ key = "extra", name = "AB_EXTRA", hidden = "AB_EXTRA_WHEN", pos = { "BOTTOM", 0, 250 } },
	{ key = "vehicle", name = "AB_VEHICLE", hidden = "AB_VEHICLE_WHEN", pos = { "BOTTOM", 290, 16 } },
}
-- la réputation se range et se place comme eux (pas dans leur page : elle a la sienne)
local REP = { key = "rep", name = "AB_REP", hidden = "AB_REP_WHEN", pos = { "BOTTOM", 0, 4 } }
local SPECIAL = {}
for _, sp in ipairs(SPECIALS) do SPECIAL[sp.key] = sp end
SPECIAL.rep = REP
local holders = {}

local function placeHolder(sp)
	local h = holders[sp.key]
	local p = S().pos and S().pos[sp.key]
	h:ClearAllPoints()
	if p then
		h:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
	else
		h:SetPoint(sp.pos[1], UIParent, sp.pos[1], sp.pos[2], sp.pos[3])
	end
end

local function layoutExtra()
	local h = holders.extra
	if not h or InCombatLockdown() then return end
	local size = BS("extra").size
	h:SetSize(size, size)
	placeHolder(SPECIAL.extra)
	local box = _G.ExtraAbilityContainer or _G.ExtraActionBarFrame
	if box then
		layingOut = true
		box:SetScale(size / 52)
		box:ClearAllPoints()
		box:SetPoint("CENTER", h, "CENTER", 0, 0)
		layingOut = false
	end
end

local function createExtra()
	local h = CreateFrame("Frame", "HydreUIExtraAction", UIParent)
	h:SetSize(52, 52)
	holders.extra = h
	local box = _G.ExtraAbilityContainer or _G.ExtraActionBarFrame
	if box then
		_G.hooksecurefunc(box, "SetPoint", function()
			if not layingOut and el.on then UI:AfterCombat(layoutExtra) end
		end)
	end
	local b = _G.ExtraActionButton1
	if b then
		if b.style then b.style:SetAlpha(0) end -- cadre décoré du jeu autour du bouton
		ours[b] = SPECIAL.extra
		local ok, err = pcall(skin, b)
		if not ok then _G.geterrorhandler()(err) end
	end
	local zone = _G.ZoneAbilityFrame
	if zone and zone.Style then zone.Style:SetAlpha(0) end
end

local function layoutVehicle()
	local h = holders.vehicle
	if not h or InCombatLockdown() then return end
	local size = BS("vehicle").size
	h:SetSize(size, size)
	h.icon:SetSize(size * 0.6, size * 0.6)
	placeHolder(SPECIAL.vehicle)
end

local function createVehicle()
	local h = CreateFrame("Frame", "HydreUIVehicleLeave", UIParent)
	h:SetSize(32, 32)
	h:SetFrameStrata("LOW")
	h.bg = h:CreateTexture(nil, "BACKGROUND")
	h.bg:SetAllPoints()
	h.bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(h, "label")
	h.icon = h:CreateTexture(nil, "ARTWORK")
	-- icône fine à nous : flèche qui descend sur un trait (descendre du véhicule, arrêter le vol ; celle du jeu,
	-- rouge sur bois, ne collait pas au style : demande du joueur, HydreUI 0.46.1)
	h.icon:SetTexture(T.tex.bottom)
	h.icon:SetPoint("CENTER")
	h.icon:SetVertexColor(T:RGB("text"))
	holders.vehicle = h
	local b = _G.MainMenuBarVehicleLeaveButton
	local function sync()
		local on = b ~= nil and b:IsShown()
		h.bg:SetShown(on)
		h.icon:SetShown(on)
		h:SetBorderShown(on)
	end
	if b then
		local busy = false
		local function pin()
			if busy or InCombatLockdown() then return end
			busy = true
			if b:GetParent() ~= h then b:SetParent(h) end
			b:ClearAllPoints()
			b:SetAllPoints(h)
			b:SetFrameLevel(h:GetFrameLevel() + 2)
			busy = false
		end
		_G.hooksecurefunc(b, "SetPoint", function() if el.on and not busy then UI:AfterCombat(pin) end end)
		_G.hooksecurefunc(b, "SetParent", function() if el.on and not busy then UI:AfterCombat(pin) end end)
		pin()
		b:SetAlpha(0)
		_G.hooksecurefunc(b, "SetAlpha", function(self, a) if a ~= 0 and el.on then self:SetAlpha(0) end end)
		b:HookScript("OnShow", sync)
		b:HookScript("OnHide", sync)
		b:HookScript("OnEnter", function()
			h.icon:SetVertexColor(T:RGB("white"))
			h:SetBorderColor("text")
		end)
		b:HookScript("OnLeave", function()
			h.icon:SetVertexColor(T:RGB("text"))
			h:SetBorderColor("label")
		end)
	end
	sync()
end

---------------------------------------------------------------------------
-- Réputation (étape 3) : la faction suivie (choisie dans la fenêtre de réputation du jeu), barre fine, texte à droite
-- (« Hurlevent 35 % »), le détail au survol. Cadre à nous, non protégé : il se montre et se cache même en combat.
---------------------------------------------------------------------------
local GAME_REP = { "StatusTrackingBarManager", "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }
local repTesting = false
local REP_INSIDE = 12 -- épaisseur à partir de laquelle le texte tient dans la barre

local function num(v)
	if type(v) ~= "number" or issecret(v) then return nil end
	return v
end

local function standingLabel(reaction)
	local ok, text = pcall(_G.GetText, "FACTION_STANDING_LABEL" .. reaction, _G.UnitSex("player"))
	if ok and type(text) == "string" and not issecret(text) then return text end
	local g = _G["FACTION_STANDING_LABEL" .. reaction]
	return type(g) == "string" and g or ""
end

-- Faction suivie : { name, rank, nextRank, value, max } (dans le rang) ou nil
local function watchedFaction()
	if repTesting then
		return { name = L.AB_REP_FAKE, rank = standingLabel(6), nextRank = standingLabel(7), value = 4200, max = 12000 }
	end
	local name, reaction, low, high, value
	local R = _G.C_Reputation
	if R and R.GetWatchedFactionData then
		local ok, d = pcall(R.GetWatchedFactionData)
		if not ok or type(d) ~= "table" or not num(d.factionID) or d.factionID == 0 then return nil end
		name, reaction, low, high, value = d.name, d.reaction, d.currentReactionThreshold, d.nextReactionThreshold,
			d.currentStanding
	elseif _G.GetWatchedFactionInfo then
		name, reaction, low, high, value = _G.GetWatchedFactionInfo()
	end
	if type(name) ~= "string" or issecret(name) or name == "" then return nil end
	reaction, low, high, value = num(reaction), num(low), num(high), num(value)
	if not (reaction and low and high and value) then return nil end
	return { name = name, rank = standingLabel(reaction), nextRank = reaction < 8 and standingLabel(reaction + 1) or nil,
		value = value - low, max = high - low }
end

local function repTip(h)
	local f = watchedFaction()
	if not f then return end
	local pct = f.max > 0 and math.floor(f.value / f.max * 100) or 100
	local body = L.AB_REP_TIP:format(f.rank, _G.BreakUpLargeNumbers(f.value), _G.BreakUpLargeNumbers(f.max), pct)
	if f.nextRank and f.nextRank ~= "" then body = body .. "\n" .. L.AB_REP_NEXT:format(f.nextRank) end
	Widgets:ShowTooltip(h, f.name, body, "ANCHOR_BOTTOM")
end

local function updateRep()
	local h = holders.rep
	if not h then return end
	local s = BS("rep")
	local f = s.show and watchedFaction()
	if not f then
		h:Hide()
		return
	end
	local frac = f.max > 0 and math.min(1, math.max(0, f.value / f.max)) or 1
	h.fill:SetWidth(math.max(0.01, h:GetWidth() * frac))
	h.text:SetText(L.AB_REP_LINE:format(f.name, math.floor(frac * 100)))
	h.text:SetShown(s.text and true or false)
	h:Show()
end

local function layoutRep()
	local h = holders.rep
	if not h then return end
	local s = BS("rep")
	h:SetSize(s.width, s.height)
	h:SetHitRectInsets(0, 0, -math.max(0, 8 - s.height), -math.max(0, 8 - s.height)) -- barre fine : survol plus large
	placeHolder(SPECIAL.rep)
	-- texte dans la barre quand elle est assez épaisse pour lui (demande du joueur), à sa droite sinon
	h.text:ClearAllPoints()
	if s.height >= REP_INSIDE then
		h.text:SetPoint("CENTER", h, "CENTER", 0, 0)
		h.text:SetTextColor(T:RGB("text")) -- plus clair, lisible sur le remplissage
	else
		h.text:SetPoint("LEFT", h, "RIGHT", 8, 0)
		h.text:SetTextColor(T:RGB("text2"))
	end
	updateRep()
end

-- Barres d'XP et de réputation du jeu cachées sans changer leur parent : ce sont des pièces du mode édition du jeu, qui
-- appelle des fonctions de leur parent (rangées dans notre cadre caché : erreur « attempt to call a nil value » en
-- quittant son mode édition, et la barre revenait, 0.27.1). Cachées (et cachées de nouveau dès que le jeu les montre),
-- transparentes, sans souris : la transparence seule ne suffisait pas, la barre restait visible. Leur gestionnaire
-- n'écoute plus les évènements du jeu (comme EllesmereUI).
local repHooked = {}

local function noMouse(f)
	if f.EnableMouse and not (f.IsForbidden and f:IsForbidden()) and not _G.InCombatLockdown() then
		pcall(f.EnableMouse, f, false)
	end
	for _, child in ipairs({ f:GetChildren() }) do noMouse(child) end
end

local function hideGameRep()
	if not BS("rep").hideGame then return end
	-- le gestionnaire des barres du jeu (idée vue dans EllesmereUI) : sans ses évènements, il ne remontre plus rien
	-- (XP gagnée, niveau, faction suivie) ; il ne revient qu'après un /reload
	local manager = _G.StatusTrackingBarManager
	if manager and not (manager.IsForbidden and manager:IsForbidden()) then
		pcall(manager.UnregisterAllEvents, manager)
	end
	for _, name in ipairs(GAME_REP) do
		local f = _G[name]
		if f and not (f.IsForbidden and f:IsForbidden()) then
			f:SetAlpha(0)
			f:Hide()
			noMouse(f)
			if not repHooked[f] then
				repHooked[f] = true
				_G.hooksecurefunc(f, "SetAlpha", function(self, a)
					if a ~= 0 and el.on and BS("rep").hideGame then self:SetAlpha(0) end
				end)
				f:HookScript("OnShow", function(self)
					if el.on and BS("rep").hideGame then
						self:SetAlpha(0)
						self:Hide()
						noMouse(self)
					end
				end)
			end
		end
	end
end

local function createRep()
	local h = CreateFrame("Frame", "HydreUIRepBar", UIParent)
	h:SetFrameStrata("LOW")
	h:SetSize(476, 4)
	h:EnableMouse(true)
	h.track = h:CreateTexture(nil, "BACKGROUND")
	h.track:SetAllPoints()
	h.track:SetColorTexture(T:RGB("track"))
	h.fill = h:CreateTexture(nil, "ARTWORK")
	h.fill:SetPoint("TOPLEFT")
	h.fill:SetPoint("BOTTOMLEFT")
	h.fill:SetColorTexture(T:RGB("gain"))
	h.text = Widgets:Text(h, "unitInfo", "text2")
	h.text:SetShadowOffset(1, -1)
	h.text:SetShadowColor(0, 0, 0, 1)
	h:SetScript("OnEnter", repTip)
	h:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	holders.rep = h
	hideGameRep()
end

local function layoutAll()
	if not built then return end
	for _, def in ipairs(ALL) do layoutBar(def) end
	layoutExtra()
	layoutVehicle()
	layoutRep()
end

-- Opacité : au survol, pleine ; sinon celle du réglage (« au survol » : invisible). Pas protégée : aussi en combat.
local function updateAlpha()
	for _, def in ipairs(ALL) do
		local bar = bars[def.key]
		if bar and bar:IsShown() then
			local s = BS(def.key)
			local a = bar:IsMouseOver(4, -4, -4, 4) and 1 or (s.vis == "hover" and 0 or s.alpha / 100)
			if bar:GetAlpha() ~= a then bar:SetAlpha(a) end
		end
	end
end

-- Barres du jeu : rangées dans un cadre caché (leurs boutons sont dans les nôtres)
-- Barre des sacs et micro-menu du jeu (demande du joueur, 0.33.0) : cachés (invisibles et sans souris), ou
-- habillés et montrés au survol ; jamais déplacés ni cachés pour de bon (pièces du mode édition du jeu ; les
-- raccourcis du micro-menu d'Hydre cliquent encore ses boutons).
local GAME_BAGBAR = { "BagsBar", "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot",
	"CharacterBag2Slot", "CharacterBag3Slot", "CharacterReagentBag0Slot", "KeyRingButton", "BagBarExpandToggle" }
local GAME_MICRO = { "MicroMenuContainer", "MicroMenu", "MicroButtonAndBagsBar", "CharacterMicroButton",
	"ProfessionMicroButton", "SpellbookMicroButton", "TalentMicroButton", "PlayerSpellsMicroButton",
	"LegacyMicroButton", "QuestLogMicroButton", "GuildMicroButton", "SocialsMicroButton", "LFDMicroButton",
	"LFGMicroButton", "CollectionsMicroButton", "StoreMicroButton", "MainMenuMicroButton", "HelpMicroButton",
	"HousingMicroButton", "EJMicroButton", "AchievementMicroButton", "WorldMapMicroButton", "PVPMicroButton" }
local GAME_KEYS = { "bagBar", "micro" }
local mutedFrames = {}   -- cadre » clé du réglage (« bagBar », « micro »)
local mouseTaken = {}    -- cadres dont on a coupé la souris (rendue quand la barre n'est plus cachée)
local wantAlpha = {}     -- clé » opacité voulue pour ses cadres
local gamePanels = {}    -- clé » fond à nous derrière ses boutons
local skinnedGame = {}   -- boutons de sacs habillés (une fois pour toutes)

local function gameMode(key)
	return S()[key] == "hide" and "hide" or "hover" -- choix du joueur : caché, ou habillé et montré au survol
end

local function gameNames(key)
	if key == "bagBar" then return GAME_BAGBAR end
	local out = {}
	for _, n in ipairs(GAME_MICRO) do out[#out + 1] = n end
	for _, n in ipairs(type(_G.MICRO_BUTTONS) == "table" and _G.MICRO_BUTTONS or {}) do
		if type(n) == "string" then out[#out + 1] = n end
	end
	return out
end

-- Boutons visibles de la barre (pas ses conteneurs) : ils donnent la place du fond
local function gameButtons(key)
	local out, seen = {}, {}
	for _, name in ipairs(gameNames(key)) do
		local f = _G[name]
		local isButton = key == "bagBar" and name ~= "BagsBar" or name:find("MicroButton$")
		if isButton and f and not seen[f] and f.IsShown and not (f.IsForbidden and f:IsForbidden()) then
			seen[f] = true
			out[#out + 1] = f
		end
	end
	return out
end

local function takeMouse(f, depth)
	if depth > 4 or not f or (f.IsForbidden and f:IsForbidden()) then return end
	if f.IsMouseEnabled and f:IsMouseEnabled() and pcall(f.EnableMouse, f, false) then mouseTaken[f] = true end
	for _, child in ipairs({ f:GetChildren() }) do takeMouse(child, depth + 1) end
end

local function giveMouse(root)
	for f in pairs(mouseTaken) do
		local p = f
		for _ = 1, 5 do
			if p == root then
				pcall(f.EnableMouse, f, true)
				mouseTaken[f] = nil
				break
			end
			p = p and p.GetParent and p:GetParent()
		end
	end
end

-- Fond de barre à nous (celui des barres d'HydreUI), posé derrière les boutons du jeu sans s'y attacher : sa place
-- est relue sur l'écran à chaque passage (pas protégé : aussi en combat).
local function gamePanel(key)
	local p = gamePanels[key]
	if not p then
		p = CreateFrame("Frame", nil, UIParent)
		local bg = p:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(T:RGB("bg"))
		Widgets:Border(p, "line2")
		gamePanels[key] = p
	end
	return p
end

local STRATAS = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }

local function placeGamePanel(key)
	local p = gamePanels[key]
	if not p then return end
	local scale = UIParent:GetEffectiveScale()
	local l, b, r, t, first
	for _, f in ipairs(gameButtons(key)) do
		if f:IsVisible() then
			local x, y, w, h = f:GetRect()
			if x and not (issecret(x) or issecret(y) or issecret(w) or issecret(h)) then
				local k = f:GetEffectiveScale() / scale
				x, y, w, h = x * k, y * k, w * k, h * k
				l, b = math.min(l or x, x), math.min(b or y, y)
				r, t = math.max(r or x + w, x + w), math.max(t or y + h, y + h)
				first = first or f
			end
		end
	end
	if not first or gameMode(key) == "hide" then return p:Hide() end
	-- une strate sous celle des boutons : au même niveau, le fond passait devant les boutons du micro-menu
	local strata = first:GetFrameStrata()
	for i = 2, #STRATAS do
		if STRATAS[i] == strata then strata = STRATAS[i - 1] break end
	end
	p:SetFrameStrata(strata)
	p:SetFrameLevel(0)
	p:ClearAllPoints()
	p:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l - 4, b - 4)
	p:SetSize(r - l + 8, t - b + 8)
	p:Show()
end

-- Boutons de sacs : habit des boutons d'action (carré net, liseré fin, icône rognée). Les boutons sans icône à part
-- (trousseau, flèche, micro-menu : l'image du jeu porte aussi l'icône) gardent leur image, sur notre fond.
local function skinGameButtons(key)
	if key ~= "bagBar" then return end
	for _, f in ipairs(gameButtons(key)) do
		if not skinnedGame[f] and (f.icon or f.Icon) and f.GetNormalTexture then
			skinnedGame[f] = true
			local ok, err = pcall(skin, f)
			if not ok then _G.geterrorhandler()(err) end
		end
	end
end

local function setGameAlpha(key, a)
	if wantAlpha[key] == a then return end
	wantAlpha[key] = a
	for f, k in pairs(mutedFrames) do
		if k == key then f:SetAlpha(a) end
	end
	if gamePanels[key] then gamePanels[key]:SetAlpha(a) end
end

-- « Au survol » : pleine sous la souris, invisible sinon (pas protégée : aussi en combat)
local function updateGameAlpha()
	if not (el.on and built) then return end
	for _, key in ipairs(GAME_KEYS) do
		local mode = gameMode(key)
		if mode ~= "hide" then placeGamePanel(key) end
		if mode == "hover" then
			local p = gamePanels[key]
			setGameAlpha(key, (p and p:IsShown() and p:IsMouseOver()) and 1 or 0)
		end
	end
end

-- Hors combat seulement (souris de boutons du jeu) ; élément coupé : rendus tels quels.
local function muteGame(key)
	if _G.InCombatLockdown() then return UI:AfterCombat(function() muteGame(key) end) end
	local mode = el.on and gameMode(key) or "off"
	for _, name in ipairs(gameNames(key)) do
		local f = _G[name]
		if f and f.SetAlpha and not (f.IsForbidden and f:IsForbidden()) then
			if not mutedFrames[f] then
				mutedFrames[f] = key
				_G.hooksecurefunc(f, "SetAlpha", function(self, a)
					local w = wantAlpha[mutedFrames[self]]
					if el.on and w and a ~= w then self:SetAlpha(w) end
				end)
				if f.HookScript then
					f:HookScript("OnShow", function(self)
						if el.on and gameMode(mutedFrames[self]) == "hide" then
							UI:AfterCombat(function() takeMouse(self, 0) end)
						end
					end)
				end
			end
			if mode == "hide" then takeMouse(f, 0) else giveMouse(f) end
		end
	end
	wantAlpha[key] = nil
	if mode == "off" then
		for f, k in pairs(mutedFrames) do
			if k == key then f:SetAlpha(1) end
		end
		if gamePanels[key] then gamePanels[key]:Hide() end
		return
	end
	if mode ~= "hide" then
		skinGameButtons(key)
		gamePanel(key)
	end
	placeGamePanel(key)
	setGameAlpha(key, 0) -- « au survol » : le passage suivant la montre si la souris est dessus
end

local GAME_BARS = { "MainMenuBar", "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
	"MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7" }

for _, g in ipairs(GROUPS) do
	for _, name in ipairs(g.game) do GAME_BARS[#GAME_BARS + 1] = name end
end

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
	for _, key in ipairs(GAME_KEYS) do muteGame(key) end
	for _, def in ipairs(ALL) do createBar(def) end
	for _, fn in ipairs({ createExtra, createVehicle, createRep }) do
		local ok, err = pcall(fn)
		if not ok then _G.geterrorhandler()(err) end
	end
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
	_G.C_Timer.NewTicker(0.1, function()
		updateAlpha()
		updateGameAlpha()
	end)
end

---------------------------------------------------------------------------
-- Mode édition : chaque barre se place
---------------------------------------------------------------------------
local function registerEdit()
	local E = UI.Edit
	if not E then return end
	for _, def in ipairs(ALL) do
		E:Register({
			key = "ab." .. def.key, name = L[def.name], owner = L.AB_NAME, point = "CENTER",
			get = function() return bars[def.key] end,
			offered = function()
				if def.stance and numForms() == 0 then return false end
				return BS(def.key).show and BS(def.key).vis ~= "never"
			end,
			hidden = def.pet and L.AB_PET_WHEN or nil,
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
				if def.max == 12 then
					S().pick = def.key
					UI.Window:Open("el:barres:bars")
				else
					S().pickGroup = def.key
					UI.Window:Open("el:barres:groups")
				end
			end,
		})
	end
	for _, sp in ipairs(SPECIALS) do
		E:Register({
			key = "ab." .. sp.key, name = L[sp.name], owner = L.AB_NAME, point = "CENTER", hidden = L[sp.hidden],
			get = function() return holders[sp.key] end,
			getPos = function()
				local p = S().pos and S().pos[sp.key]
				if p then return p[1], p[2], p[3], p[4] or p[1] end
				return sp.pos[1], sp.pos[2], sp.pos[3], sp.pos[1]
			end,
			setPos = function(point, x, y)
				local s = S()
				s.pos = s.pos or {}
				s.pos[sp.key] = point and { point, x, y, "CENTER" } or nil
				UI:AfterCombat(sp.key == "extra" and layoutExtra or layoutVehicle)
			end,
			resize = { label = L.AB_SIZE, minW = 20, maxW = 96,
				get = function() local v = BS(sp.key).size return v, v end,
				apply = function(w)
					BS(sp.key).size = math.floor(w + 0.5)
					UI:AfterCombat(sp.key == "extra" and layoutExtra or layoutVehicle)
				end },
			settings = function() UI.Window:Open("el:barres:specials") end,
		})
	end
	E:Register({
		key = "ab.rep", name = L.AB_REP, owner = L.AB_NAME, point = "CENTER", hidden = L.AB_REP_WHEN,
		get = function() return holders.rep end,
		offered = function() return BS("rep").show and true or false end,
		getPos = function()
			local p = S().pos and S().pos.rep
			if p then return p[1], p[2], p[3], p[4] or p[1] end
			return REP.pos[1], REP.pos[2], REP.pos[3], REP.pos[1]
		end,
		setPos = function(point, x, y)
			local s = S()
			s.pos = s.pos or {}
			s.pos.rep = point and { point, x, y, "CENTER" } or nil
			layoutRep()
		end,
		resize = { label = L.AB_REP, minW = 60, maxW = 1600, minH = 2, maxH = 24,
			get = function() local s = BS("rep") return s.width, s.height end,
			apply = function(w, h)
				local s = BS("rep")
				s.width, s.height = math.floor(w + 0.5), math.floor(h + 0.5)
				layoutRep()
			end },
		settings = function() UI.Window:Open("el:barres:rep") end,
	})
	-- mode test : une fausse faction suivie
	E:OnTest("ab.rep", function(on)
		repTesting = on and true or false
		updateRep()
	end)
end

---------------------------------------------------------------------------
-- Réglages : tiroir ; « Barres 1 à 8 » : un menu choisit la barre, ses réglages dessous
---------------------------------------------------------------------------
-- deux colonnes (la page dépassait en bas de la fenêtre) : barre et disposition ; visibilité et textes
local COL_W, COL_GAP, ROW_H, GAP_ROWS, SLIDER_W = 350, 40, 44, 22, 120

-- Une page « un menu choisit la barre » : barres 1 à 8, ou familier et postures (sans « Boutons » : le jeu
-- décide ; textes : le raccourci seulement)
local function pickPage(list, field, groups)
	local function pickKey()
		local k = S()[field]
		return BAR[k] and k or list[1].key
	end

	return function(frame)
		local c = {}
		local rows = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
		local right = CreateFrame("Frame", nil, frame)
		right:SetPoint("TOPLEFT", frame, "TOPLEFT", COL_W + COL_GAP, 0)
		right:SetSize(COL_W, 10)
		local rows2 = Widgets:Rows(right, COL_W, ROW_H, GAP_ROWS)
		local items = {}
		for _, def in ipairs(list) do items[#items + 1] = { def.key, L[def.name] } end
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
			S()[field] = v
			frame.refresh(frame)
		end)
		rows:Row(L.AB_PICK, nil, c.pick)
		rows:Gap()
		rows:Section(L.AB_SEC_LAYOUT)
		c.show = Widgets:Switch(frame, set("show"))
		rows:Row(L.AB_SHOW, nil, c.show)
		if not groups then
			c.count = Widgets:Slider(frame, { min = 1, max = 12, step = 1, width = SLIDER_W, value = 12,
				onChange = set("count") })
			rows:Row(L.AB_COUNT, nil, c.count)
		end
		c.per = Widgets:Slider(frame, { min = 1, max = groups and 10 or 12, step = 1, width = SLIDER_W, value = 12,
			onChange = set("per") })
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
		c.cd = Widgets:Switch(frame, set("cd"))
		rows2:Row(L.AB_CD, L.AB_CD_DESC, c.cd)
		if not groups then
			c.macro = Widgets:Switch(frame, set("macro"))
			rows2:Row(L.AB_MACRO, nil, c.macro)
			c.charges = Widgets:Switch(frame, set("charges"))
			rows2:Row(L.AB_CHARGES, nil, c.charges)
		end
		frame.controls = c
		frame.refresh = function(f)
			local s, k = BS(pickKey()), f.controls
			k.pick:SetValue(pickKey())
			k.show:SetChecked(s.show and true or false)
			if k.count then k.count:SetValue(s.count) end
			k.per:SetValue(s.per)
			k.size:SetValue(s.size)
			k.gap:SetValue(s.gap)
			k.panel:SetChecked(s.panel and true or false)
			k.vis:SetValue(s.vis)
			k.alpha:SetValue(s.alpha)
			k.hotkey:SetChecked(s.hotkey and true or false)
			k.cd:SetChecked(s.cd ~= false)
			if k.macro then k.macro:SetChecked(s.macro and true or false) end
			if k.charges then k.charges:SetChecked(s.charges and true or false) end
		end
	end
end

-- Boutons spéciaux : leur taille ; barre des sacs et micro-menu du jeu
local function specialsPage(frame)
	local rows = Widgets:Rows(frame, 600, ROW_H, GAP_ROWS)
	local c = {}
	rows:Section(L.AB_SEC_GAME)
	for _, key in ipairs(GAME_KEYS) do
		c[key] = Widgets:Choice(frame, { { "hide", L.AB_GAME_HIDE }, { "hover", L.AB_GAME_HOVER } }, function(v)
			S()[key] = v
			if built then muteGame(key) end
		end)
	end
	rows:Row(L.AB_BAGBAR, L.AB_BAGBAR_DESC, c.bagBar)
	rows:Row(L.AB_MICRO, L.AB_MICRO_DESC, c.micro)
	rows:Gap()
	rows:Section(L.AB_SEC_LAYOUT)
	for _, sp in ipairs(SPECIALS) do
		local fn = sp.key == "extra" and layoutExtra or layoutVehicle
		c[sp.key] = Widgets:Slider(frame, { min = 20, max = 96, step = 1, width = 150, value = BS(sp.key).size,
			onChange = function(v)
				BS(sp.key).size = v
				UI:AfterCombat(fn)
			end })
		rows:Row(L[sp.name], L[sp.hidden], c[sp.key])
	end
	frame.controls = c
end

-- Réputation : montrer, largeur, épaisseur, texte, barres du jeu
local function repPage(frame)
	local rows = Widgets:Rows(frame, 600, ROW_H, GAP_ROWS)
	local c = {}
	local function set(key)
		return function(v)
			BS("rep")[key] = v
			layoutRep()
			if key == "hideGame" and v then UI:AfterCombat(hideGameRep) end
		end
	end
	rows:Section(L.AB_SEC_LAYOUT)
	c.show = Widgets:Switch(frame, set("show"))
	rows:Row(L.AB_SHOW, L.AB_REP_SHOW_DESC, c.show)
	c.width = Widgets:Slider(frame, { min = 60, max = 1600, step = 2, width = 150, value = 476, onChange = set("width") })
	rows:Row(L.AB_REP_WIDTH, nil, c.width)
	c.height = Widgets:Slider(frame, { min = 2, max = 24, step = 1, width = 150, value = 4, onChange = set("height") })
	rows:Row(L.AB_REP_HEIGHT, nil, c.height)
	c.text = Widgets:Switch(frame, set("text"))
	rows:Row(L.AB_REP_TEXT, L.AB_REP_TEXT_DESC, c.text)
	c.hideGame = Widgets:Switch(frame, set("hideGame"))
	rows:Row(L.AB_REP_HIDE_GAME, L.AB_REP_HIDE_GAME_DESC, c.hideGame)
	frame.controls = c
end

local PAGES = {
	{ key = "bars", label = L.AB_SUB_BARS, desc = L.AB_SUB_BARS_DESC, build = pickPage(BARS, "pick"),
		onShow = function(frame) frame.refresh(frame) end },
	{ key = "groups", label = L.AB_SUB_GROUPS, desc = L.AB_SUB_GROUPS_DESC, build = pickPage(GROUPS, "pickGroup", true),
		onShow = function(frame) frame.refresh(frame) end },
	{ key = "specials", label = L.AB_SUB_SPECIALS, desc = L.AB_SUB_SPECIALS_DESC, build = specialsPage,
		onShow = function(frame)
			for _, sp in ipairs(SPECIALS) do frame.controls[sp.key]:SetValue(BS(sp.key).size) end
			for _, key in ipairs(GAME_KEYS) do frame.controls[key]:SetValue(gameMode(key)) end
		end },
	{ key = "rep", label = L.AB_SUB_REP, desc = L.AB_SUB_REP_DESC, build = repPage,
		onShow = function(frame)
			local s, k = BS("rep"), frame.controls
			k.show:SetChecked(s.show and true or false)
			k.width:SetValue(s.width)
			k.height:SetValue(s.height)
			k.text:SetChecked(s.text and true or false)
			k.hideGame:SetChecked(s.hideGame and true or false)
		end },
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
	settings = { pick = "b1", pickGroup = "pet", bagBar = "hide", micro = "hide" }, -- et pos = { [barre] = { point, x, y } }, b1..b8 = réglages changés de chaque barre
	pages = PAGES,
	Enable = function()
		el:SetCVar("countdownForCooldowns", 1) -- chiffres des recharges (le jeu les écrit lui-même)
		UI:AfterCombat(build) -- boutons protégés : jamais rangés en combat
		UI:On("PLAYER_ENTERING_WORLD", el, function()
			UI:AfterCombat(layoutAll)
			if built then
				UI:AfterCombat(hideGameRep) -- barres du jeu créées entre-temps : sans souris
				for _, key in ipairs(GAME_KEYS) do muteGame(key) end
			end
		end)
		UI:On("PLAYER_LEVEL_UP", el, function() if built then UI:AfterCombat(hideGameRep) end end)
		-- postures apprises ou perdues : leur barre se refait (hors combat)
		UI:On("UPDATE_FACTION", el, updateRep)
		UI:On("UPDATE_SHAPESHIFT_FORMS", el, function()
			UI:AfterCombat(function() if built then layoutBar(BAR.stance) end end)
		end)
		registerEdit()
	end,
	Disable = function()
		if UI.Edit then
			for _, def in ipairs(ALL) do UI.Edit:Unregister("ab." .. def.key) end
			for _, sp in ipairs(SPECIALS) do UI.Edit:Unregister("ab." .. sp.key) end
			UI.Edit:Unregister("ab.rep")
			UI.Edit:OffTest("ab.rep")
		end
		UI:OffAll(el)
	end,
})
