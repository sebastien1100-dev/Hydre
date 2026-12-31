-- Hydre, module Pêche (0.7.186, docs/maquette-mode-peche.png, A, validée le 30/12/2026) : un mode qu'on allume pour
-- pêcher (micro-menu, touche, /hydre peche, sa rubrique). Allumé : une petite barre (canne pour lancer, niveau de la
-- Pêche, appât et son temps), lancer d'un double-clic droit sur le monde, son du bouchon plus fort (musique et
-- ambiance coupées), butin automatique, canne mise ; éteint : réglages du jeu et équipement rendus.
-- Ce que le jeu permet : lancer par un bouton protégé (sort Pêche) ; le double-clic pose un raccourci temporaire
-- (SetOverrideBindingClick) du clic droit vers ce bouton, jamais en combat ; ferrer reste au joueur (aucun addon ne
-- peut cliquer le bouchon). En combat : barre cachée par le jeu (pilote d'état), double-clic sans effet.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local InCombatLockdown = _G.InCombatLockdown
local GetTime = _G.GetTime

local C = Hydre.Peche.Calc

local W, H = 300, 64
local ROD, LURE = 44, 30

local module, bar, rod, lure, owner
local active, testing, hooked, armed = false, false, false, false
local lastDown, lastCast, lureLeft = nil, nil, 0
local ticker
local LURE_SLOT = 16

_G.BINDING_HEADER_HYDRE = "Hydre"
_G.BINDING_NAME_HYDRE_FISH = L.FISH_BINDING

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

---------------------------------------------------------------------------
-- Lectures
---------------------------------------------------------------------------
local function fishName()
	local S = _G.C_Spell
	local ok, n = call(S and S.GetSpellName, C.SPELL)
	n = ok and safe(n)
	if type(n) == "string" and n ~= "" then return n end
	return L.MOD_FISH
end

local function fishIcon()
	local S = _G.C_Spell
	local ok, t = call(S and S.GetSpellTexture, C.SPELL)
	return ok and safe(t) or 136245
end

-- Niveau de la Pêche : liste des métiers (client moderne), sinon liste des compétences.
local function readSkill()
	local okP, _, _, _, fish = call(_G.GetProfessions)
	fish = okP and safe(fish)
	if fish then
		local okI, _, _, rank, max = call(_G.GetProfessionInfo, fish)
		if okI and safe(rank) then return safe(rank), safe(max) end
	end
	local name = fishName()
	local okN, n = call(_G.GetNumSkillLines)
	for i = 1, okN and safe(n) or 0 do
		local okS, sname, header, _, rank, _, _, max = call(_G.GetSkillLineInfo, i)
		if okS and not header and safe(sname) == name then return safe(rank), safe(max) end
	end
	return nil, nil
end

local function itemInfo(id)
	local I = _G.C_Item
	local ok, _, _, _, _, icon, classID, subClassID = call(I and I.GetItemInfoInstant, id)
	if not ok then return nil end
	return icon, classID, subClassID
end

local function itemName(id)
	local ok, n = call(_G.C_Item and _G.C_Item.GetItemNameByID, id)
	return ok and safe(n) or ("#" .. id)
end

-- Sacs : appâts (n° » nombre) et première canne trouvée.
local function readBags()
	local Ct = _G.C_Container
	local lures, pole = {}, nil
	for bag = 0, (_G.NUM_BAG_SLOTS or 4) do
		local okN, n = call(Ct and Ct.GetContainerNumSlots, bag)
		for slot = 1, (okN and safe(n) or 0) do
			local okI, raw = call(Ct.GetContainerItemInfo, bag, slot)
			local info = okI and type(raw) == "table" and raw or {} --[[@as table]]
			local id = safe(info.itemID)
			if id then
				if C:LureBonus(id) then lures[id] = (lures[id] or 0) + (safe(info.stackCount) or 1) end
				if not pole then
					local _, cls, sub = itemInfo(id)
					if C:IsPole(cls, sub) then pole = id end
				end
			end
		end
	end
	return lures, pole
end

local function poleEquipped()
	local ok, id = call(_G.GetInventoryItemID, "player", LURE_SLOT)
	id = ok and safe(id)
	if not id then return false end
	local _, cls, sub = itemInfo(id)
	return C:IsPole(cls, sub)
end

-- Appât posé sur l'arme : secondes restantes (0 sans appât).
local function readLure()
	local ok, has, ms = call(_G.GetWeaponEnchantInfo)
	if ok and safe(has) and safe(ms) then return safe(ms) / 1000 end
	return 0
end

---------------------------------------------------------------------------
-- Barre
---------------------------------------------------------------------------
local function showRodTip(self)
	local rows = { { L.FISH_CLICK, L.FISH_CLICK_CAST } }
	if module.db.dbl ~= false then rows[#rows + 1] = { L.FISH_DBL, L.FISH_DBL_CAST } end
	Widgets:ShowDetail(self, { title = fishName(), titleColor = "pclass", rows = rows, labelW = 130,
		anchor = { "BOTTOMLEFT", self, "TOPLEFT", 0, 6 }, parchment = true })
end

local function showLureTip(self)
	local lures = readBags()
	local best = C:BestLure(lures)
	local left = testing and 372 or lureLeft
	local rows = {
		{ L.FISH_LURE_ON, left > 0 and C:Clock(left) or L.FISH_NO_LURE, left > 0 and "gold" or "text2" },
		{ L.FISH_LURE_BAGS, best and L.FISH_LURE_ITEM:format(itemName(best), lures[best], C:LureBonus(best))
			or L.FISH_LURE_NONE_BAGS, best and "text" or "text2" },
	}
	if best then rows[#rows + 1] = { L.FISH_CLICK, L.FISH_LURE_CLICK } end
	Widgets:ShowDetail(self, { title = L.FISH_LURE, titleColor = "pclass", rows = rows, labelW = 110,
		anchor = { "BOTTOMRIGHT", self, "TOPRIGHT", 0, 6 }, parchment = true })
end

local function hover(b)
	b.hl = b:CreateTexture(nil, "OVERLAY")
	b.hl:SetAllPoints(b.icon)
	b.hl:SetColorTexture(1, 1, 1)
	b.hl:SetAlpha(0)
end

-- Remplit la barre (niveau, appât) ; ex : valeurs d'exemple du mode test.
local function paint(ex)
	if not bar then return end
	local rank, max
	if ex then rank, max = 142, 225 else rank, max = readSkill() end
	local kind, n = C:Skill(rank, max)
	if kind then
		bar.skill:SetText(L.FISH_SKILL:format(rank, max))
		bar.fill:SetWidth(math.max(0.01, bar.track:GetWidth() * math.min(1, rank / max)))
		bar.fill:Show()
	else
		bar.skill:SetText(L.FISH_UNKNOWN)
		bar.fill:Hide()
	end
	if kind == "left" then
		bar.hint:SetText(L.FISH_LEFT:format(n))
		bar.hint:SetTextColor(T:RGB("text3"))
	elseif kind then
		bar.hint:SetText(kind == "max" and L.FISH_MAX or L.FISH_CAP)
		bar.hint:SetTextColor(T:RGB(kind == "max" and "text3" or "gold"))
	else
		bar.hint:SetText("")
	end
	local left = ex and 372 or lureLeft
	local lures = ex and {} or readBags()
	local best = C:BestLure(lures)
	local icon = itemInfo(best or 6530)
	lure.icon:SetItem(icon)
	lure.icon:SetAlpha((ex or left > 0 or best) and 1 or 0.4)
	lure.time:SetText(left > 0 and C:Clock(left) or "")
	lure.time:SetTextColor(T:RGB(left > 0 and left <= C.WARN and "loss" or "gold"))
	lure.count:SetText(best and lures[best] > 1 and lures[best] or "")
end

-- Macro de l'appât (le meilleur des sacs, posé sur l'arme) : seulement hors combat.
local function setLureMacro()
	if not lure or InCombatLockdown() then return end
	local best = C:BestLure((readBags()))
	lure:SetAttribute("macrotext", best and ("/use item:%d\n/use %d"):format(best, LURE_SLOT) or nil)
end

local function build()
	bar = CreateFrame("Frame", "HydreFishBar", _G.UIParent)
	bar:SetSize(W, H)
	bar:SetFrameStrata("MEDIUM")
	bar:SetClampedToScreen(true)
	Widgets:Parchment(bar, "bar")

	rod = CreateFrame("Button", "HydreFishCast", bar, "SecureActionButtonTemplate")
	rod:SetSize(ROD, ROD)
	rod:SetPoint("LEFT", 10, 0)
	rod:RegisterForClicks("AnyUp")
	rod:SetAttribute("type", "spell")
	rod:SetAttribute("spell", fishName())
	rod.icon = Widgets:GrungeIcon(rod, ROD)
	rod.icon:SetPoint("CENTER")
	rod.icon:SetItem(fishIcon())
	hover(rod)
	rod:SetScript("OnEnter", function(self)
		self.hl:SetAlpha(0.06)
		showRodTip(self)
	end)
	rod:SetScript("OnLeave", function(self)
		self.hl:SetAlpha(0)
		Widgets:HideDetail(self)
	end)
	rod:HookScript("PostClick", function()
		if armed then -- double-clic : le raccourci temporaire du clic droit est retiré
			Hydre:After(0, function() if armed and not InCombatLockdown() then
				armed = false
				_G.ClearOverrideBindings(owner)
			end end)
		end
	end)

	bar.skill = Widgets:Text(bar, "text", "text")
	bar.skill:SetPoint("TOPLEFT", rod, "TOPRIGHT", 12, -2)
	bar.track = bar:CreateTexture(nil, "ARTWORK")
	bar.track:SetSize(130, 3)
	bar.track:SetPoint("TOPLEFT", bar.skill, "BOTTOMLEFT", 0, -5)
	bar.track:SetColorTexture(0.2, 0.18, 0.15)
	bar.fill = bar:CreateTexture(nil, "OVERLAY")
	bar.fill:SetHeight(3)
	bar.fill:SetPoint("LEFT", bar.track, "LEFT")
	bar.fill:SetColorTexture(T:RGB("pclass"))
	bar.hint = Widgets:Text(bar, "small", "text3")
	bar.hint:SetPoint("TOPLEFT", bar.track, "BOTTOMLEFT", 0, -5)

	lure = CreateFrame("Button", "HydreFishLure", bar, "SecureActionButtonTemplate")
	lure:SetSize(LURE, LURE)
	lure:SetPoint("TOPRIGHT", -16, -8)
	lure:RegisterForClicks("AnyUp")
	lure:SetAttribute("type", "macro")
	lure.icon = Widgets:GrungeIcon(lure, LURE)
	lure.icon:SetPoint("CENTER")
	lure.count = Widgets:Text(lure.icon, "small", "text")
	lure.count:SetPoint("BOTTOMRIGHT", lure.icon, "BOTTOMRIGHT", -1, 1)
	lure.time = Widgets:Text(bar, "small", "gold")
	lure.time:SetPoint("TOP", lure, "BOTTOM", 0, -3)
	hover(lure)
	lure:SetScript("OnEnter", function(self)
		self.hl:SetAlpha(0.06)
		showLureTip(self)
	end)
	lure:SetScript("OnLeave", function(self)
		self.hl:SetAlpha(0)
		Widgets:HideDetail(self)
	end)
	lure:HookScript("PostClick", function() Hydre:After(0.5, function() paint() end) end)

	bar:Hide()
	Hydre.Edit:Register({
		key = "peche", name = L.FISH_EDIT_NAME, owner = L.FISH_EDIT_OWNER, hidden = L.FISH_EDIT_WHEN,
		point = "CENTER", w = W, h = H, x = 0, y = -220,
		get = function() return bar end,
		settings = function() Hydre:OpenPage("peche") end,
		test = function(t) module.Test(t) end,
	})
	Hydre.Edit:Place("peche")
end

---------------------------------------------------------------------------
-- Double-clic droit
---------------------------------------------------------------------------
local function disarm()
	if armed and not InCombatLockdown() then
		armed = false
		_G.ClearOverrideBindings(owner)
	end
end

local function onWorldDown(_, button)
	if button ~= "RightButton" or not active or module.db.dbl == false or InCombatLockdown() then return end
	local now = GetTime()
	local okU, unit = call(_G.UnitExists, "mouseover")
	if okU and safe(unit) then
		lastDown = nil
		return
	end
	if C:IsDouble(lastDown, now) then
		lastDown = nil
		armed = true
		_G.SetOverrideBindingClick(owner, true, "BUTTON2", "HydreFishCast")
		Hydre:After(1, disarm) -- relâché ailleurs : rien ne reste
	else
		lastDown = now
	end
end

---------------------------------------------------------------------------
-- Réglages du jeu et équipement
---------------------------------------------------------------------------
local function getCVar(k)
	local CV = _G.C_CVar
	local ok, v = call(CV and CV.GetCVar or _G.GetCVar, k)
	return ok and v or nil
end

local function setCVar(k, v)
	local CV = _G.C_CVar
	call(CV and CV.SetCVar or _G.SetCVar, k, v)
end

-- Pose les réglages de la pêche ; les valeurs d'avant sont gardées une seule fois (rendues en éteignant, même après
-- un /reload pendant la pêche).
local function applyCVars()
	local db = module.db
	db.saved = db.saved or {}
	for k, v in pairs(C:CVars(db)) do
		local cur = getCVar(k)
		if cur ~= nil then
			if db.saved[k] == nil then db.saved[k] = cur end
			setCVar(k, v)
		end
	end
end

local function restoreCVars()
	local db = module.db
	for k, v in pairs(db.saved or {}) do setCVar(k, v) end
	db.saved = nil
end

local function charKey()
	local ok, k = pcall(Hydre.Data.Key, Hydre.Data)
	return ok and k or "?"
end

local function equip(link, slot)
	local I = _G.C_Item
	---@diagnostic disable-next-line: deprecated
	call(I and I.EquipItemByName or _G.EquipItemByName, link, slot)
end

local function equipPole()
	if module.db.pole == false or poleEquipped() then return end
	local _, pole = readBags()
	if not pole then
		Hydre:Print(L.FISH_NO_POLE)
		return
	end
	local okM, mh = call(_G.GetInventoryItemLink, "player", 16)
	local okO, oh = call(_G.GetInventoryItemLink, "player", 17)
	module.db.gear = module.db.gear or {}
	module.db.gear[charKey()] = { mh = okM and safe(mh) or false, oh = okO and safe(oh) or false }
	equip(pole, 16)
end

local function restoreGear()
	local gear = module.db.gear and module.db.gear[charKey()]
	if not gear then return end
	module.db.gear[charKey()] = nil
	if module.db.restore == false then return end
	if gear.mh then equip(gear.mh, 16) end
	if gear.oh then Hydre:After(0.6, function() if not InCombatLockdown() then equip(gear.oh, 17) end end) end
end

---------------------------------------------------------------------------
-- Allumer, éteindre
---------------------------------------------------------------------------
local function tick()
	if not active then return end
	local before = lureLeft
	lureLeft = readLure()
	local alert = C:LureAlert(before, lureLeft)
	if alert and module.db.lureWarn ~= false then
		local f = _G.UIErrorsFrame
		local r, g, b = T:RGB("gold")
		if f then f:AddMessage(alert == "soon" and L.FISH_LURE_SOON or L.FISH_LURE_GONE, r, g, b) end
	end
	if module.db.idle and not InCombatLockdown() and C:Idle(lastCast, GetTime()) then
		Hydre:Print(L.FISH_IDLE_MSG)
		module.SetActive(false)
		return
	end
	if bar and bar:IsVisible() then paint() end
end

local function offerShortcut()
	Hydre:SetShortcut("peche", {
		run = function() module.Toggle() end,
		on = function() return active end,
		tip = function() return active and L.FISH_TIP_ON or L.FISH_TIP_OFF end,
	})
end

local function refreshPage()
	local W2 = Hydre.Window
	if W2 and W2.frame and W2.frame:IsShown() and W2.current == "peche" then W2:Select("peche") end
end

-- resume : reprise après un /reload ou une connexion (ni équipement ni message).
local function setActive(on, resume)
	if InCombatLockdown() then
		Hydre:Print(L.FISH_COMBAT)
		return
	end
	on = on and true or false
	if on == active and not resume then return end
	active = on
	module.db.active = on
	if not bar then build() end
	if on then
		if not hooked then
			hooked = true
			_G.WorldFrame:HookScript("OnMouseDown", onWorldDown)
		end
		applyCVars()
		if not resume then
			equipPole()
			Hydre:Print(L.FISH_ON_MSG)
		end
		rod:SetAttribute("spell", fishName())
		setLureMacro()
		lastCast, lureLeft = GetTime(), readLure()
		_G.RegisterStateDriver(bar, "visibility", "[combat] hide; show")
		paint()
		if not ticker then ticker = Hydre:Ticker(0.5, tick) end
	else
		disarm()
		_G.UnregisterStateDriver(bar, "visibility")
		if not testing then bar:Hide() end
		restoreCVars()
		restoreGear()
		if ticker then ticker:Cancel() ticker = nil end
		if not resume then Hydre:Print(L.FISH_OFF_MSG) end
	end
	offerShortcut()
	refreshPage()
end

---------------------------------------------------------------------------
-- Rubrique
---------------------------------------------------------------------------
local OPTS = {
	{ "dbl", L.FISH_OPT_DBL, L.FISH_OPT_DBL_SUB },
	{ "sound", L.FISH_OPT_SOUND, L.FISH_OPT_SOUND_SUB },
	{ "loot", L.FISH_OPT_LOOT },
	{ "pole", L.FISH_OPT_POLE, L.FISH_OPT_POLE_SUB },
	{ "restore", L.FISH_OPT_RESTORE },
	{ "lureWarn", L.FISH_OPT_WARN },
	{ "idle", L.FISH_OPT_IDLE },
}
local ROW, LW = 44, 520

-- Réglage changé pendant la pêche : réglages du jeu reposés.
local function reapply()
	if active and not InCombatLockdown() then
		restoreCVars()
		applyCVars()
	end
end

local function buildPage(frame)
	local title = Widgets:Text(frame, "name", "text", L.PAGE_FISH)
	title:SetPoint("TOPLEFT", 0, -17)
	local sub = Widgets:Text(frame, "small", "text2", L.FISH_SUB)
	sub:SetPoint("LEFT", title, "RIGHT", 8, 0)
	frame.toggle = Widgets:ParchmentButton(frame, L.FISH_TURN_ON, function() module.Toggle() end)
	frame.toggle:SetWidth(220)
	frame.toggle:SetPoint("TOPLEFT", 0, -52)
	Widgets:SetTooltip(frame.toggle, L.MM_FISH, L.FISH_TOGGLE_TIP)

	local sec = Widgets:Section(frame, L.FISH_SETTINGS)
	sec:SetPoint("TOPLEFT", 0, -106)
	sec:SetWidth(LW)
	frame.checks = {}
	local y = 121
	for _, o in ipairs(OPTS) do
		local key = o[1]
		local t = Widgets:Text(frame, "text", "text", o[2])
		if o[3] then
			t:SetPoint("TOPLEFT", 0, -(y + 6))
			local d = Widgets:Text(frame, "small", "text2", o[3])
			d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3)
		else
			t:SetPoint("LEFT", frame, "TOPLEFT", 0, -(y + ROW / 2))
		end
		local ck = Widgets:Check(frame, function(checked)
			module.db[key] = checked
			if key == "sound" or key == "loot" then reapply() end
		end)
		ck:SetPoint("RIGHT", frame, "TOPLEFT", LW, -(y + ROW / 2))
		frame.checks[key] = ck
		local ln = Widgets:Line(frame, "line")
		ln:SetPoint("TOPLEFT", 0, -(y + ROW))
		ln:SetWidth(LW)
		y = y + ROW
	end
	local vt = Widgets:Text(frame, "text", "text", L.FISH_VOLUME)
	vt:SetPoint("LEFT", frame, "TOPLEFT", 0, -(y + ROW / 2))
	frame.volume = Widgets:Slider(frame, {
		min = 0, max = 100, step = 5, width = 150,
		format = function(v) return L.FISH_PCT:format(v) end,
		onChange = function(v, final)
			module.db.volume = v
			if final then reapply() end
		end,
	})
	frame.volume:SetPoint("RIGHT", frame, "TOPLEFT", LW, -(y + ROW / 2))
end

local function showPage(frame)
	frame.toggle.label:SetText(active and L.FISH_TURN_OFF or L.FISH_TURN_ON)
	for key, ck in pairs(frame.checks) do ck:SetChecked(module.db[key] ~= false) end
	frame.volume:SetValue(module.db.volume or 100)
end

---------------------------------------------------------------------------
-- Module
---------------------------------------------------------------------------
module = Hydre:RegisterModule({
	key = "peche",
	name = L.MOD_FISH,
	desc = L.MOD_FISH_DESC,
	defaultOn = true,
	order = 35,
	defaults = {
		dbl = true,       -- lancer d'un double-clic droit
		sound = true,     -- son du bouchon plus fort (musique et ambiance coupées)
		loot = true,      -- butin automatique
		pole = true,      -- canne mise en allumant
		restore = true,   -- équipement d'avant remis en éteignant
		lureWarn = true,  -- rappel 30 s avant la fin de l'appât
		idle = false,     -- éteint seul après 5 min sans lancer
		volume = 100,     -- volume des effets pendant la pêche, en %
		-- active (mode allumé), saved (réglages du jeu d'avant), gear[perso] (armes d'avant)
	},
	pages = {
		{
			key = "peche",
			label = L.PAGE_FISH,
			tooltip = L.PAGE_FISH_TIP,
			group = 2,
			order = 5,
			build = buildPage,
			onShow = showPage,
		},
	},
	OnEnable = function(self)
		owner = owner or CreateFrame("Frame")
		offerShortcut()
		self:On("PLAYER_REGEN_DISABLED", function()
			disarm() -- juste avant le combat, le jeu le permet encore
			lastDown = nil
		end)
		self:On("PLAYER_REGEN_ENABLED", function() if active then setLureMacro() end end)
		self:On("BAG_UPDATE_DELAYED", function()
			if active then
				setLureMacro()
				paint()
			end
		end)
		self:On("SKILL_LINES_CHANGED", function() if active then paint() end end)
		self:On("UNIT_SPELLCAST_CHANNEL_START", function(unit, _, spellID)
			if unit ~= "player" or not active then return end
			local S = _G.C_Spell
			local ok, n = call(S and S.GetSpellName, safe(spellID))
			if ok and safe(n) == fishName() then lastCast = GetTime() end
		end)
		-- mode laissé allumé (/reload, connexion) : repris tel quel ; réglages du jeu d'une pêche interrompue rendus
		if self.db.active then
			Hydre:AfterCombat(function() setActive(true, true) end)
		elseif self.db.saved then
			restoreCVars()
		end
	end,
	OnDisable = function(self)
		if active then
			Hydre:AfterCombat(function()
				setActive(false)
				self.db.active = false
			end)
		end
		Hydre:SetShortcut("peche", nil)
	end,
})

function module.SetActive(on) setActive(on) end
function module.Toggle()
	if not module.running then return end
	setActive(not active)
end

-- Mode test du mode édition : la barre avec un exemple, rien de lancé.
function module.Test(t)
	if InCombatLockdown() then return end
	testing = t and true or false
	if not bar then build() end
	if testing then
		paint(true)
		bar:Show()
	elseif active then
		paint()
	else
		bar:Hide()
	end
end
