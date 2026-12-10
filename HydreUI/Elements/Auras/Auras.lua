-- HydreUI · Buffs et débuffs (docs/maquette-ui-effets.png, A, validée le 10/12/2026 ; places : demande du joueur) :
-- tes buffs en haut de l'écran (durée sous l'icône), tes débuffs au-dessus de ta barre à droite du nom, les effets de
-- ta cible au-dessus de son cadre (débuffs puis buffs), en combat aussi.
-- En combat, le jeu ne laisse lire aucun effet aux addons (relevé /hui effets) : HydreUI se sert du conteneur d'effets
-- du jeu (cadre « AuraContainer », idée vue dans EllesmereUI, rien de copié ; essai /hui conteneur) : on le lie à une
-- unité, le jeu y dessine lui-même les effets ; HydreUI ne fait que préparer chaque bouton à sa création (icône
-- arrondie, liseré, durée, charges). Après sa création, un bouton n'accepte plus rien en combat : un réglage changé
-- refait les conteneurs, hors combat. Les buffs et débuffs du jeu sont cachés, puis rendus quand l'élément est coupé.
-- Mode test (tête « Mode test » du mode édition, docs/maquette-ui-mode-test.png) : de faux effets, tenus par
-- HydreUI, à la place des vrais, pour voir les réglages ; coupé à la fin du mode édition (un combat le ferme).
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local A = UI.AurasLogic

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local GetTime = _G.GetTime

local el
local function S() return el:Settings() end

local BUFF_POS = { "TOPRIGHT", -230, -16, "TOPRIGHT" } -- à gauche de la minicarte, comme ceux du jeu
local DEBUFF_POS = { "TOPRIGHT", -230, -110, "TOPRIGHT" } -- tes débuffs « sous tes buffs » (réglage Place)
local GAP = 4           -- entre deux icônes
local FLASH_STEP = 0.25 -- clignotement : allumé / éteint, en secondes

-- Les quatre rangées. prefix : début de leurs réglages (« buffSize », « buffTextPos »...) ; anchor : coin fixe ;
-- per : icônes par ligne (tes buffs : réglage « Par ligne ») ; def : taille des icônes ; text : taille de la durée.
local PARTS = {
	{ key = "buffs", prefix = "buff", unit = "player", filter = "HELPFUL", kind = "buff", max = 40, cancel = true,
		enchants = true, anchor = "TOPRIGHT", growX = "Left", growY = "Down", def = 30, text = 11 },
	{ key = "debuffs", prefix = "debuff", unit = "player", filter = "HARMFUL", kind = "debuff", max = 16,
		anchor = "BOTTOMRIGHT", growX = "Left", growY = "Up", per = 8, def = 24, text = 10 },
	{ key = "targetDebuffs", prefix = "targetDebuff", unit = "target", filter = "HARMFUL", kind = "debuff", max = 16,
		anchor = "BOTTOMLEFT", growX = "Right", growY = "Up", per = 6, def = 22, text = 10 },
	{ key = "targetBuffs", prefix = "targetBuff", unit = "target", filter = "HELPFUL", kind = "buff", max = 16,
		anchor = "BOTTOMLEFT", growX = "Right", growY = "Up", per = 6, def = 16, text = 10 },
}
local PART = {}
for _, p in ipairs(PARTS) do PART[p.key] = p end

local live = {}    -- conteneurs du jeu en service, par rangée
local fakes = {}   -- rangées du mode test, par rangée
local holders = {}  -- cadres placés par le mode édition : tes buffs, tes débuffs « sous tes buffs »
local HOLD = { buffs = { name = "HydreUIBuffs", pos = BUFF_POS }, debuffs = { name = "HydreUIDebuffs", pos = DEBUFF_POS } }
local hooked, testing, ticker

local function sizeOf(p) return S()[p.prefix .. "Size"] or p.def end

-- Rangée en haut de l'écran, dans son cadre à placer : tes buffs ; tes débuffs si leur place est « sous tes buffs »
local function atTop(p)
	return p.key == "buffs" or (p.key == "debuffs" and S().debuffPlace == "top")
end

local function parentOf(p) return atTop(p) and holders[p.key] or UIParent end

-- Coin fixe et sens : en haut, de droite à gauche puis vers le bas (comme ceux du jeu)
local function flowOf(p)
	if atTop(p) then return "TOPRIGHT", "Left", "Down" end
	return p.anchor, p.growX, p.growY
end

local function lineOf(p, size)
	if atTop(p) then return (S().buffRow or 12) * (size + GAP) - GAP end
	return p.per * (size + GAP)
end

---------------------------------------------------------------------------
-- Durée : place, taille, seuil, clignotement (demande du joueur). Pour les vrais effets, tout est calculé par le jeu,
-- même en combat : une courbe de couleur suivant le temps restant (cachée au-dessus du seuil, rouge qui clignote à
-- la fin ; règles dans Logic.lua, les mêmes pour le mode test).
---------------------------------------------------------------------------
-- Réglages du texte d'une rangée ; h : place prise par la durée sous ou sur une rangée
local function textOf(p)
	local s = S()
	local pos = s[p.prefix .. "TextPos"] or "below"
	local size = s[p.prefix .. "TextSize"] or p.text
	return { pos = pos, size = size, under = s[p.prefix .. "TextUnder"] or 0, flash = s[p.prefix .. "Flash"] or 0,
		h = pos == "inside" and 0 or size + 4 }
end

-- Couleur d'un aspect de la durée (A.Look) : r, g, b, a
local function lookColor(look)
	if look == "on" or look == "off" then
		local r, g, b = T:RGB("loss")
		return r, g, b, look == "on" and 1 or 0.2
	end
	local r, g, b = T:RGB("text")
	return r, g, b, look and 1 or 0
end

-- Écriture de la durée, donnée au jeu (sans elle, il n'écrit rien) : « 42 », « 25 m », « 2 h », arrondie au-dessus
-- (comme A.Format, le mode test). Règles par tranches (C_StringUtil.CreateNumericRuleFormatter) ; sinon le
-- formateur en secondes du jeu (« 42 s », « 25 m »...).
local formatter -- (fait une fois ; false : rien de possible)
local function durationFormatter()
	if formatter ~= nil then return formatter or nil end
	formatter = false
	local SU, Enum = _G.C_StringUtil, _G.Enum
	if not SU then return nil end
	if SU.CreateNumericRuleFormatter and Enum.NumericRuleFormatRounding then
		local up = Enum.NumericRuleFormatRounding.Up
		local ok, f = pcall(SU.CreateNumericRuleFormatter)
		if ok and f and pcall(f.SetBreakpoints, f, {
			{ threshold = 0, format = "%d", step = 1, rounding = up },
			{ threshold = 60, format = A.MIN_FORMAT, step = 60, rounding = up, components = { { div = 60 } } },
			{ threshold = 3600, format = A.HOUR_FORMAT, step = 3600, rounding = up, components = { { div = 3600 } } },
		}) then
			formatter = f
			return f
		end
	end
	local CU, I = _G.C_CurveUtil, Enum.SecondsFormatterInterval
	if SU.CreateSecondsFormatter and CU and CU.CreateCurve and I then
		local ok = pcall(function()
			local steps = CU.CreateCurve()
			steps:AddPoint(60, I.Minutes)
			steps:AddPoint(3600, I.Hours)
			local f = SU.CreateSecondsFormatter()
			if Enum.SecondsFormatterAbbreviation then
				f:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
			end
			f:SetMinInterval(I.Seconds)
			f:SetMaxIntervalCurve(steps)
			f:SetDesiredUnitCount(1)
			formatter = f
		end)
		if not ok then formatter = false end
	end
	return formatter or nil
end

local function durationOptions(t)
	local opts = { textFormatter = durationFormatter() }
	local curve
	local CU, Enum, CreateColor = _G.C_CurveUtil, _G.Enum, _G.CreateColor
	if (t.under > 0 or t.flash > 0) and CU and CU.CreateColorCurve and CreateColor and Enum and Enum.LuaCurveType then
		curve = CU.CreateColorCurve()
		curve:SetType(Enum.LuaCurveType.Step)
		for _, pt in ipairs(A.CurvePoints(t.under, t.flash, FLASH_STEP)) do
			curve:AddPoint(pt[1], CreateColor(lookColor(pt[2])))
		end
	end
	local D = _G.C_DurationUtil
	if curve and t.flash > 0 and D and D.CreateDurationTextBinding then -- relue souvent, pour clignoter
		local ok, binding = pcall(D.CreateDurationTextBinding)
		if ok and binding then
			if opts.textFormatter then pcall(binding.SetFormatter, binding, opts.textFormatter) end
			pcall(binding.SetUpdateInterval, binding, 0.1)
			opts = { binding = binding }
		end
	end
	if curve then
		local e = Enum.DurationTextBindingProperty
		local prop = e and e.RemainingDuration
		if prop == nil then prop = 0 end
		opts.textColor = { curve = curve, property = prop }
	end
	return opts
end

---------------------------------------------------------------------------
-- Boutons : habillés une fois (les vrais, à leur création : après, plus rien d'accepté en combat)
---------------------------------------------------------------------------
-- kind : « buff » (liseré gris), « debuff » (liseré de la couleur du type, par le jeu), « enchant » (violet)
local function dress(button, kind)
	local d = {}
	d.outer = button:CreateMaskTexture()
	d.outer:SetTexture(T.tex.roundMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	d.outer:SetAllPoints()
	local inner = button:CreateMaskTexture()
	inner:SetTexture(T.tex.roundMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	inner:SetPoint("TOPLEFT", 1, -1)
	inner:SetPoint("BOTTOMRIGHT", -1, 1)

	d.edge = button:CreateTexture(nil, "BACKGROUND")
	d.edge:SetAllPoints()
	d.edge:SetColorTexture(T:RGB(kind == "enchant" and "enchant" or "label"))
	d.edge:AddMaskTexture(d.outer)

	d.icon = button:CreateTexture(nil, "ARTWORK")
	d.icon:SetPoint("TOPLEFT", 1, -1)
	d.icon:SetPoint("BOTTOMRIGHT", -1, 1)
	d.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	d.icon:AddMaskTexture(inner)

	d.count = button:CreateFontString(nil, "OVERLAY")
	T:Apply(d.count, "unitValue", "white")
	d.count:SetPoint("BOTTOMRIGHT", 0, 1)
	-- durée : claire, cerclée de noir, lisible sur le monde du jeu ; sous, sur ou au-dessus de l'icône
	d.dur = button:CreateFontString(nil, "OVERLAY")
	T:Apply(d.dur, "unitInfo", "text")
	return d
end

-- Taille du bouton et de ses textes, place de la durée
local function fit(button, d, size, t)
	button:SetSize(size, size)
	T:SetFontSize(d.count, "unitValue", math.max(10, math.floor(size * 0.42 + 0.5)), nil, "OUTLINE")
	T:SetFontSize(d.dur, "unitInfo", t.size, nil, "OUTLINE")
	d.dur:ClearAllPoints()
	if t.pos == "inside" then
		d.dur:SetPoint("CENTER", 0, 0)
	elseif t.pos == "above" then
		d.dur:SetPoint("BOTTOM", button, "TOP", 0, 1)
	else
		d.dur:SetPoint("TOP", button, "BOTTOM", 0, -1)
	end
end

local function initializer(size, kind, cancel, t)
	local opts = durationOptions(t)
	return function(button)
		local d = dress(button, kind)
		fit(button, d, size, t) -- textes habillés d'abord : le jeu y écrit dès leur déclaration
		pcall(button.SetIcon, button, d.icon)
		pcall(button.SetApplicationCount, button, d.count, {})
		-- options refusées (jeu plus ancien) : la durée simple
		if not pcall(button.SetDurationText, button, d.dur, opts) then pcall(button.SetDurationText, button, d.dur, {}) end
		if kind == "debuff" and button.AddDispelTypeTexture then
			local typed = button:CreateTexture(nil, "BORDER")
			typed:SetAllPoints()
			typed:SetColorTexture(1, 1, 1)
			typed:AddMaskTexture(d.outer)
			pcall(button.AddDispelTypeTexture, button, typed)
		end
		if cancel and button.SetCancelAuraButtons then
			pcall(button.SetCancelAuraButtons, button, "RightButtonUp") -- clic droit : enlever le buff (hors combat)
		elseif button.SetMouseClickEnabled then
			pcall(button.SetMouseClickEnabled, button, false) -- le clic va au cadre dessous (cibler...)
		end
	end
end

local function flow(token)
	local F = _G.AnchorUtil and _G.AnchorUtil.FlowDirection
	return F and F[token]
end

local function layoutOf(size, t)
	return { elementWidth = size, elementHeight = size, elementSpacing = GAP, lineSpacing = math.max(GAP, t.h),
		groupSpacing = GAP * 2, groupLineSpacing = math.max(GAP, t.h) }
end

-- Conteneur du jeu pour une rangée, lié à son unité
local function container(parent, p)
	local C = _G.C_AddOns
	if C and not C.IsAddOnLoaded("Blizzard_AuraContainer") then pcall(C.LoadAddOn, "Blizzard_AuraContainer") end
	local ok, c = pcall(CreateFrame, "AuraContainer", nil, parent, "CustomAuraContainerTemplate")
	if not ok then return nil end
	local size, t = sizeOf(p), textOf(p)
	c:SetSize(1, 1)
	local function call(names, ...)
		for _, n in ipairs(names) do
			if c[n] then return pcall(c[n], c, ...) end
		end
	end
	local anchor, growX, growY = flowOf(p)
	call({ "SetFlowLayoutAnchorPoint", "SetAuraLayoutAnchorPoint" }, anchor)
	call({ "SetFlowLayoutGrowthDirection", "SetAuraLayoutGrowthDirection" }, flow(growX), flow(growY))
	call({ "SetFlowLayoutMaximumLineSize", "SetAuraLayoutRowWidth" }, lineOf(p, size))
	if p.enchants and c.AddItemEnchantment and _G.AuraContainerItemEnchantmentSlot then
		for _, slot in ipairs({ "MainHand", "OffHand", "Ranged" }) do
			local id = _G.AuraContainerItemEnchantmentSlot[slot]
			if id ~= nil then
				pcall(c.AddItemEnchantment, c, id, { initializeFrame = initializer(size, "enchant", true, t),
					hidePermanent = true })
			end
		end
		local layout = layoutOf(size, t)
		local P = _G.CustomAuraContainerItemEnchantmentPlacement
		layout.placement = P and P.BeforeAuraGroups
		if c.SetItemEnchantmentLayout then pcall(c.SetItemEnchantmentLayout, c, layout) end
	end
	pcall(c.AddAuraGroup, c, p.key, p.filter, { maxFrameCount = p.max,
		initializeFrame = initializer(size, p.kind, p.cancel, t), layout = layoutOf(size, t) })
	pcall(c.SetUnit, c, p.unit)
	pcall(c.UpdateAllAuras, c)
	return c
end

---------------------------------------------------------------------------
-- Mode test : faux effets (icônes du jeu), durées qui défilent en boucle
---------------------------------------------------------------------------
local I = "Interface\\Icons\\"
local FAKE = {
	buffs = {
		{ I .. "INV_Stone_02", 1500, kind = "enchant" }, -- enchantement d'arme (devant, comme dans le jeu)
		{ I .. "Spell_Holy_WordFortitude", 1800 }, { I .. "Spell_Nature_Regeneration", 1800 },
		{ I .. "Spell_Holy_MagicalSentry", 1800 }, { I .. "Spell_Holy_GreaterBlessingofKings", 600 },
		{ I .. "Spell_Holy_PowerWordShield", 30 }, { I .. "Spell_Nature_Rejuvenation", 12, count = 3 },
		{ I .. "Spell_Holy_DevotionAura" }, -- sans fin
	},
	debuffs = {
		{ I .. "Spell_Shadow_ShadowWordPain", 18, type = "Magic" },
		{ I .. "Spell_Shadow_CurseOfTounges", 8, type = "Curse" },
		{ I .. "Spell_Nature_CorrosiveBreath", 15, type = "Poison", count = 2 },
	},
	targetDebuffs = {
		{ I .. "Spell_Shadow_ShadowWordPain", 18, type = "Magic" }, { I .. "Spell_Fire_Immolation", 15 },
		{ I .. "Ability_Warrior_Sunder", 30, count = 5 }, { I .. "Spell_Frost_FrostNova", 6, type = "Magic" },
	},
	targetBuffs = {
		{ I .. "Spell_Holy_WordFortitude", 1800 }, { I .. "Spell_Nature_Thorns", 600 },
	},
}
-- Couleurs des types (celles du jeu ; une table à nous : rien du jeu à lire, qui pourrait manquer)
local DISPEL = { Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 },
	none = { 0.8, 0, 0 } }

local function dispelColor(kind)
	local c = DISPEL[kind] or DISPEL.none
	return c[1], c[2], c[3]
end

local function makeFake(p)
	local f = CreateFrame("Frame", nil, parentOf(p))
	f:SetFrameStrata("MEDIUM")
	f.buttons = {}
	for i, a in ipairs(FAKE[p.key]) do
		local b = CreateFrame("Frame", nil, f)
		local kind = a.kind or p.kind
		b.d = dress(b, kind)
		b.d.icon:SetTexture(a[1])
		if kind == "debuff" then b.d.edge:SetColorTexture(dispelColor(a.type or "none")) end
		b.d.count:SetText(a.count and tostring(a.count) or "")
		b.fake = a
		b.offset = i * 7.3 -- durées décalées : pas toutes au même moment
		f.buttons[i] = b
	end
	return f
end

-- Taille, place des icônes et de la durée (à chaque réglage, tout de suite)
local function fitFakes()
	for key, f in pairs(fakes) do
		local p = PART[key]
		local size, t = sizeOf(p), textOf(p)
		local anchor, growX, growY = flowOf(p)
		f:SetParent(parentOf(p)) -- (place changée : en haut ou sur ton cadre)
		f:SetFrameStrata("MEDIUM")
		local per = A.PerLine(lineOf(p, size), size, GAP)
		local ls = math.max(GAP, t.h)
		local sx = growX == "Left" and -1 or 1
		local sy = growY == "Up" and 1 or -1
		local n = #f.buttons
		for i, b in ipairs(f.buttons) do
			fit(b, b.d, size, t)
			local col, row = A.Cell(i, per)
			b:ClearAllPoints()
			b:SetPoint(anchor, f, anchor, sx * col * (size + GAP), sy * row * (size + ls))
		end
		local rows = math.floor((n - 1) / per) + 1
		f:SetSize(math.min(n, per) * (size + GAP) - GAP, rows * (size + ls) - ls)
		f.t = t
	end
end

local function tick()
	local now = GetTime()
	for _, f in pairs(fakes) do
		if f:IsShown() then
			for _, b in ipairs(f.buttons) do
				local dur = b.fake[2]
				if dur then
					local rem = dur - ((now + b.offset) % dur)
					local look = A.Look(rem, f.t.under, f.t.flash, FLASH_STEP)
					b.d.dur:SetText(A.Format(rem))
					b.d.dur:SetTextColor(lookColor(look))
				else
					b.d.dur:SetText("")
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Places (les vrais conteneurs et le mode test, aux mêmes endroits)
---------------------------------------------------------------------------
-- Barre de vie d'un cadre d'HydreUI (Cadres d'unité), sinon le cadre du jeu
local function barOf(unit)
	local f = _G[unit == "player" and "HydreUIPlayerFrame" or "HydreUITargetFrame"]
	if f and f.health and f:IsShown() then return f.health, true end
	if f and f.health and unit == "target" then return f.health, true end -- caché sans cible : il reviendra
	return _G[unit == "player" and "PlayerFrame" or "TargetFrame"], false
end

-- Place gardée par son coin haut droit (les icônes partent de là) : une taille changée ne déplace plus la rangée.
-- Le mode édition range parfois un autre coin (le plus proche du bord) : ramené au coin haut droit, avec la taille
-- du cadre à ce moment-là.
local function toTopRight(pos, w, h)
	if pos[1] == "TOPRIGHT" then return pos end
	return { "TOPRIGHT", math.floor(A.CornerX(pos[1], pos[2], w) + 0.5), math.floor(A.CornerY(pos[1], pos[3], h) + 0.5),
		pos[4] or pos[1] }
end

local function placeHolders()
	local s = S()
	for key, h in pairs(holders) do
		local p = PART[key]
		local size = sizeOf(p)
		local w, ht = lineOf(p, size), size + textOf(p).h
		local pos = s.pos and s.pos[key] or HOLD[key].pos
		if pos[1] ~= "TOPRIGHT" then -- place d'avant (0.15.0) : ramenée une fois (taille d'après les réglages)
			pos = toTopRight(pos, w, ht)
			s.pos[key] = pos
		end
		h:ClearAllPoints()
		h:SetPoint(pos[1], UIParent, pos[4] or pos[1], pos[2], pos[3])
		h:SetSize(w, ht)
	end
end

-- Écart entre une barre et la rangée posée dessus : la place de la durée si elle est sous les icônes
local function lift(p)
	local t = textOf(p)
	return (t.pos == "below" and t.h or 0) + 4
end

-- (le conteneur du jeu rend des réponses secrètes, même « montré ? » : on ne lui demande rien, les réglages suffisent ;
-- une rangée qui ne se place pas n'empêche pas les autres)
local function placeSet(set)
	local tbar = barOf("target")
	local s = S()
	for _, p in ipairs(PARTS) do
		local f = set[p.key]
		if f then
			local ok, err = pcall(function()
				f:ClearAllPoints()
				if atTop(p) then
					local t = textOf(p)
					f:SetPoint("TOPRIGHT", holders[p.key], "TOPRIGHT", 0, t.pos == "above" and -t.h or 0)
				elseif p.key == "debuffs" then
					f:SetPoint("BOTTOMRIGHT", barOf("player"), "TOPRIGHT", 0, lift(p))
				elseif p.key == "targetDebuffs" then
					f:SetPoint("BOTTOMLEFT", tbar, "TOPLEFT", 0, lift(p))
				elseif set.targetDebuffs and s.targetDebuffs ~= false then -- après ses débuffs
					f:SetPoint("BOTTOMLEFT", set.targetDebuffs, "BOTTOMRIGHT", GAP * 2,
						lift(p) - lift(PART.targetDebuffs))
				else -- ou à leur place s'ils sont coupés
					f:SetPoint("BOTTOMLEFT", tbar, "TOPLEFT", 0, lift(p))
				end
			end)
			if not ok then _G.geterrorhandler()(err) end
		end
	end
end

local function placeAll()
	placeHolders()
	placeSet(live)
	placeSet(fakes)
end

---------------------------------------------------------------------------
-- Mode test : montré à la place des vrais effets
---------------------------------------------------------------------------
local function syncTest()
	local on = el.on and testing or false
	local s = S()
	if on then
		for _, p in ipairs(PARTS) do
			if not fakes[p.key] and (not atTop(p) or holders[p.key]) then
				local ok, f = pcall(makeFake, p) -- une rangée en panne n'empêche pas les autres
				if ok then fakes[p.key] = f else _G.geterrorhandler()(f) end
			end
		end
		fitFakes()
	end
	for _, p in ipairs(PARTS) do
		local shown = on and s[p.key] ~= false
		if fakes[p.key] then fakes[p.key]:SetShown(shown) end
		if live[p.key] then live[p.key]:SetAlpha(shown and 0 or 1) end
	end
	if _G.InCombatLockdown() then placeSet(fakes) else placeAll() end -- en combat, rien du jeu ne bouge
	if on then
		if not ticker then
			ticker = CreateFrame("Frame")
			local acc = 0
			ticker:SetScript("OnUpdate", function(_, elapsed)
				acc = acc + elapsed
				if acc >= 0.05 then
					acc = 0
					tick()
				end
			end)
		end
		ticker:Show()
		tick()
	elseif ticker then
		ticker:Hide()
	end
end

---------------------------------------------------------------------------
-- Buffs et débuffs du jeu : cachés tant que les nôtres sont là
---------------------------------------------------------------------------
local function gameShown()
	local s = S()
	local bf, df = _G.BuffFrame, _G.DebuffFrame
	if bf then bf:SetShown(not (el.on and s.buffs ~= false)) end
	if df then df:SetShown(not (el.on and s.debuffs ~= false)) end
end

local function hookGame()
	if hooked then return end
	hooked = true
	for _, name in ipairs({ "BuffFrame", "DebuffFrame" }) do
		local f = _G[name]
		if f then
			_G.hooksecurefunc(f, "Show", function(self)
				if not el.on then return end
				local key = name == "BuffFrame" and "buffs" or "debuffs"
				if S()[key] ~= false then self:Hide() end
			end)
		end
	end
end

---------------------------------------------------------------------------
-- Conteneurs : (re)faits hors combat
---------------------------------------------------------------------------
local function clear()
	for k, c in pairs(live) do
		c:Hide() -- caché : le jeu ne le tient plus à jour (on ne peut pas le détruire)
		live[k] = nil
	end
end

local function build()
	clear()
	if not el.on then return end
	local s = S()
	for key, h in pairs(HOLD) do
		if s[key] ~= false and atTop(PART[key]) then
			holders[key] = holders[key] or CreateFrame("Frame", h.name, UIParent)
			holders[key]:Show()
		elseif holders[key] then
			holders[key]:Hide()
		end
	end
	for _, p in ipairs(PARTS) do
		if s[p.key] ~= false then live[p.key] = container(parentOf(p), p) end
	end
	gameShown()
	syncTest() -- et places
end

-- Un réglage changé : le mode test suit tout de suite ; les conteneurs, refaits une fois le curseur lâché (chaque
-- conteneur refait reste en mémoire, caché)
local pending
local function rebuild()
	if el.on then syncTest() end
	if pending then return end
	pending = true
	_G.C_Timer.After(0.4, function()
		pending = false
		UI:AfterCombat(build)
	end)
end

local function refreshAuras()
	for _, c in pairs(live) do pcall(c.UpdateAllAuras, c) end
end

---------------------------------------------------------------------------
-- Mode édition : tes buffs (place) ; débuffs et cible suivent leurs cadres
---------------------------------------------------------------------------
local function registerEdit()
	local E = UI.Edit
	if not E then return end
	for _, h in ipairs({ { "buffs", L.AU_EDIT_BUFFS, "pbuffs" }, { "debuffs", L.AU_EDIT_DEBUFFS, "pdebuffs" } }) do
		local key = h[1]
		E:Register({
			key = "au." .. key, name = h[2], owner = L.AU_NAME, point = "TOPRIGHT",
			get = function() return holders[key] end,
			offered = function() return S()[key] ~= false and atTop(PART[key]) end,
			getPos = function()
				local pos = S().pos and S().pos[key] or HOLD[key].pos
				return pos[1], pos[2], pos[3], pos[4] or pos[1]
			end,
			setPos = function(point, x, y)
				local s = S()
				s.pos = s.pos or {}
				local hf = holders[key]
				s.pos[key] = point and toTopRight({ point, x, y, "CENTER" }, hf and hf:GetWidth() or 0,
					hf and hf:GetHeight() or 0) or nil
				UI:AfterCombat(placeAll)
			end,
			settings = function() UI.Window:Open("el:effets:" .. h[3]) end,
		})
	end
	E:OnTest("effets", function(on)
		testing = on
		syncTest()
	end)
end

---------------------------------------------------------------------------
-- Rubrique de réglages : un tiroir, une sous-rubrique par rangée (on y ajoutera des réglages avec le temps)
---------------------------------------------------------------------------
local LEFT_W, ROW_H, GAP_ROWS, SLIDER_W = 450, 40, 20, 150

-- Une rangée : montrer, (tes débuffs : place), taille des icônes (et, pour tes buffs, combien par ligne) ; durée :
-- place, taille, seuil, clignotement.
local function partPage(title, showDesc, p, min, max, withRow, withPlace)
	local prefix = p.prefix
	local function build(frame)
		local c = {}
		local rows = Widgets:Rows(frame, LEFT_W, ROW_H, GAP_ROWS)
		local function set(key)
			return function(v)
				S()[key] = v
				rebuild()
			end
		end
		rows:Section(title)
		c.show = Widgets:Switch(frame, set(p.key))
		rows:Row(L.AU_SHOW, showDesc, c.show)
		if withPlace then
			c.place = Widgets:Choice(frame, { { "frame", L.AU_PLACE_FRAME }, { "top", L.AU_PLACE_TOP } },
				set("debuffPlace"))
			rows:Row(L.AU_PLACE, L.AU_PLACE_DESC, c.place)
		end
		c.size = Widgets:Slider(frame, { min = min, max = max, step = 1, width = SLIDER_W,
			value = sizeOf(p), onChange = set(prefix .. "Size") })
		rows:Row(L.AU_SIZE, nil, c.size)
		if withRow then
			c.row = Widgets:Slider(frame, { min = 4, max = 20, step = 1, width = SLIDER_W, value = S().buffRow or 12,
				onChange = set("buffRow") })
			rows:Row(L.AU_ROW, L.AU_ROW_DESC, c.row)
		end
		rows:Gap()
		rows:Section(L.AU_SEC_TEXT)
		c.pos = Widgets:Choice(frame, {
			{ "below", L.AU_POS_BELOW }, { "inside", L.AU_POS_INSIDE }, { "above", L.AU_POS_ABOVE },
		}, set(prefix .. "TextPos"))
		rows:Row(L.AU_TEXT_POS, nil, c.pos)
		c.textSize = Widgets:Slider(frame, { min = 8, max = 20, step = 1, width = SLIDER_W,
			value = textOf(p).size, onChange = set(prefix .. "TextSize") })
		rows:Row(L.AU_TEXT_SIZE, nil, c.textSize)
		c.under = Widgets:Slider(frame, { min = 0, max = 600, step = 10, width = SLIDER_W,
			value = textOf(p).under, onChange = set(prefix .. "TextUnder") })
		rows:Row(L.AU_TEXT_UNDER, L.AU_TEXT_UNDER_DESC, c.under)
		c.flash = Widgets:Slider(frame, { min = 0, max = 30, step = 1, width = SLIDER_W,
			value = textOf(p).flash, onChange = set(prefix .. "Flash") })
		rows:Row(L.AU_FLASH, L.AU_FLASH_DESC, c.flash)
		frame.controls = c
	end
	local function show(frame)
		local s, c, t = S(), frame.controls, textOf(p)
		c.show:SetChecked(s[p.key] ~= false)
		c.size:SetValue(sizeOf(p))
		if c.row then c.row:SetValue(s.buffRow or 12) end
		if c.place then c.place:SetValue(s.debuffPlace or "frame") end
		c.pos:SetValue(t.pos)
		c.textSize:SetValue(t.size)
		c.under:SetValue(t.under)
		c.flash:SetValue(t.flash)
	end
	return build, show
end

local PAGES = {}
for _, q in ipairs({
	{ "pbuffs", L.AU_SUB_PBUFFS, L.AU_SUB_PBUFFS_DESC, "buffs", L.AU_BUFFS_DESC, 20, 48, true },
	{ "pdebuffs", L.AU_SUB_PDEBUFFS, L.AU_SUB_PDEBUFFS_DESC, "debuffs", L.AU_DEBUFFS_DESC, 16, 40, false, true },
	{ "tbuffs", L.AU_SUB_TBUFFS, L.AU_SUB_TBUFFS_DESC, "targetBuffs", L.AU_TBUFFS_DESC, 12, 36 },
	{ "tdebuffs", L.AU_SUB_TDEBUFFS, L.AU_SUB_TDEBUFFS_DESC, "targetDebuffs", L.AU_TDEBUFFS_DESC, 14, 40 },
}) do
	local build, show = partPage(q[2], q[5], PART[q[4]], q[6], q[7], q[8], q[9])
	PAGES[#PAGES + 1] = { key = q[1], label = q[2], desc = q[3], build = build, onShow = show }
end

---------------------------------------------------------------------------
-- Relevé /hui rangees : où sont les quatre rangées (vraies et du mode test), et la barre où elles se posent
---------------------------------------------------------------------------
-- (le conteneur du jeu rend des valeurs secrètes, même sa place : rien n'y est comparé ni calculé)
local function secret(v)
	local fn = _G.issecretvalue
	return fn and fn(v) or false
end

local function word(v)
	if secret(v) then return "SECRET" end
	if type(v) == "number" then return ("%d"):format(v) end
	return tostring(v)
end

local function rect(f)
	if not f then return "aucun" end
	local ok, l, b, w, h = pcall(f.GetRect, f)
	local okP, pts = pcall(f.GetNumPoints, f)
	local rel = "-"
	if okP and not secret(pts) and type(pts) == "number" and pts > 0 then
		local okR, _, r = pcall(f.GetPoint, f, 1)
		if okR and not secret(r) then rel = r and (r.GetName and r:GetName() or "sans nom") or "nil" end
	end
	local kids, shown = { f:GetChildren() }, 0
	for _, k in ipairs(kids) do
		local okS, v = pcall(k.IsShown, k)
		if okS and not secret(v) and v then shown = shown + 1 end
	end
	return ("montré %s · visible %s · alpha %s · strate %s · place %s · points %s (sur %s) · enfants %d (montrés %d)"):format(
		word(f:IsShown()), word(f:IsVisible()), word(f:GetEffectiveAlpha()), word(f:GetFrameStrata()),
		ok and ("%s, %s, %sx%s"):format(word(l), word(b), word(w), word(h)) or "erreur", okP and word(pts) or "erreur",
		rel, #kids, shown)
end

function UI.AurasReport(out)
	local s = S()
	out(("élément %s · mode test %s · calculs %s · conteneur du jeu %s"):format(tostring(el.on), tostring(testing),
		tostring(A ~= nil), tostring(_G.C_AddOns and _G.C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer"))))
	local bar, ours = barOf("player")
	out("   ta barre (" .. (ours and "HydreUI" or "jeu") .. ") : " .. rect(bar))
	local tbar, tours = barOf("target")
	out("   barre de la cible (" .. (tours and "HydreUI" or "jeu") .. ") : " .. rect(tbar))
	out("   cadre de tes buffs : " .. rect(holders.buffs))
	out("   cadre de tes débuffs (en haut) : " .. rect(holders.debuffs))
	for _, p in ipairs(PARTS) do
		out(("   %s (réglage %s)"):format(p.key, tostring(s[p.key] ~= false)))
		out("      vrai : " .. rect(live[p.key]))
		out("      test : " .. rect(fakes[p.key]))
	end
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
el = UI.Elements:Register({
	key = "effets",
	name = L.AU_NAME,
	desc = L.AU_DESC,
	order = 20,
	default = false,
	settings = {
		pos = {},
		buffs = true, buffSize = 30, buffRow = 12, -- tes buffs, en haut de l'écran
		debuffs = true, debuffSize = 24,          -- tes débuffs, au-dessus de ta barre
		debuffPlace = "frame",                    -- frame (sur ton cadre) ou top (sous tes buffs, mode édition)
		targetDebuffs = true, targetDebuffSize = 22, -- débuffs de ta cible, au-dessus de son cadre
		targetBuffs = true, targetBuffSize = 16,     -- ses buffs, à côté (plus petits)
		-- durée de chaque rangée : place (below, inside, above), taille, seuil (s, 0 : toujours), clignotement (s, 0 : non)
		buffTextPos = "below", buffTextSize = 11, buffTextUnder = 0, buffFlash = 0,
		debuffTextPos = "below", debuffTextSize = 10, debuffTextUnder = 0, debuffFlash = 0,
		targetDebuffTextPos = "below", targetDebuffTextSize = 10, targetDebuffTextUnder = 0, targetDebuffFlash = 0,
		targetBuffTextPos = "below", targetBuffTextSize = 10, targetBuffTextUnder = 0, targetBuffFlash = 0,
	},
	pages = PAGES,
	Enable = function()
		hookGame()
		build()
		-- le jeu change d'unité ou de cadre : on relit (sur Forever, un effet remplacé peut laisser une case vide)
		UI:On("PLAYER_TARGET_CHANGED", el, function()
			if live.targetDebuffs then pcall(live.targetDebuffs.UpdateAllAuras, live.targetDebuffs) end
			if live.targetBuffs then pcall(live.targetBuffs.UpdateAllAuras, live.targetBuffs) end
		end)
		UI:On("PLAYER_REGEN_ENABLED", el, refreshAuras)
		UI:On("PLAYER_ENTERING_WORLD", el, function()
			UI:AfterCombat(placeAll) -- les cadres d'unité sont peut-être faits après nous
			refreshAuras()
		end)
		registerEdit()
	end,
	Disable = function()
		if UI.Edit then
			UI.Edit:Unregister("au.buffs")
			UI.Edit:Unregister("au.debuffs")
			UI.Edit:OffTest("effets")
		end
		UI:OffAll(el)
		testing = false
		syncTest()
		clear()
		for _, h in pairs(holders) do h:Hide() end
		gameShown()
	end,
})
