-- Hydre, module Pêche (0.7.186, docs/maquette-mode-peche.png, A, validée le 30/12/2026) : un mode qu'on allume pour
-- pêcher (micro-menu, touche, /hydre peche, sa rubrique). Allumé : une petite barre (canne pour lancer, niveau de la
-- Pêche, appât et son temps), lancer d'un double-clic droit sur le monde, son du bouchon plus fort (musique et
-- ambiance coupées), butin automatique, canne mise ; éteint : réglages du jeu et équipement rendus.
-- Ce que le jeu permet : lancer par un bouton protégé (sort Pêche) ; le double-clic pose un raccourci temporaire
-- (SetOverrideBindingClick) du clic droit vers ce bouton, jamais en combat ; ferrer reste au joueur (aucun addon ne
-- peut cliquer le bouchon). Touche unique au choix (0.7.189) : elle lance, puis, bouchon à l'eau, elle devient la
-- touche « Interagir avec la cible » du jeu, qui le relève sans viser ; rendue à son usage normal le mode éteint et
-- en combat. En combat : barre cachée par le jeu (pilote d'état), double-clic sans effet.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local InCombatLockdown = _G.InCombatLockdown
local GetTime = _G.GetTime

local C = Hydre.Peche.Calc

local W, H = 350, 80 -- agrandie, textes plus grands et plus clairs (0.7.189, demande du joueur)
local ROD, LURE = 54, 36

local module, bar, rod, lure, owner
local keyOwner, fishing = nil, false -- touche unique ; bouchon à l'eau ?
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
local function keyText(key)
	if not key then return L.FISH_KEY_NONE end
	local ok, t = call(_G.GetBindingText, key)
	t = ok and safe(t)
	return type(t) == "string" and t ~= "" and t or key
end

local function showRodTip(self)
	local rows = { { L.FISH_CLICK, L.FISH_CLICK_CAST } }
	if module.db.dbl ~= false then rows[#rows + 1] = { L.FISH_DBL, L.FISH_DBL_CAST } end
	if module.db.key then rows[#rows + 1] = { L.FISH_KEY_TIP_ROW:format(keyText(module.db.key)), L.FISH_KEY_CAST } end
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
		bar.hint:SetTextColor(T:RGB("text"))
	elseif kind then
		bar.hint:SetText(kind == "max" and L.FISH_MAX or L.FISH_CAP)
		bar.hint:SetTextColor(T:RGB(kind == "max" and "text" or "gold"))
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
	local blink = not ex and active and module.db.lureWarn ~= false and C:LureMissing(best, left, poleEquipped())
	if blink ~= lure.pulse:IsPlaying() then
		lure.flash:SetShown(blink)
		lure.glow:SetShown(blink)
		if blink then lure.pulse:Play() else lure.pulse:Stop() end
	end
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
	-- agir au relâcher, quel que soit le réglage du jeu « lancer en appuyant » (ActionButtonUseKeyDown) : sans cet
	-- attribut, le jeu attendait l'appui, jamais reçu ici, et le clic ne faisait rien (0.7.189)
	rod:RegisterForClicks("AnyUp")
	rod:SetAttribute("useOnKeyDown", false)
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

	-- ombre noire sous les textes : lisibles sur tous les décors
	local function shade(fs)
		fs:SetShadowColor(0, 0, 0, 1)
		fs:SetShadowOffset(1, -1)
		return fs
	end
	bar.skill = shade(Widgets:Text(bar, "hero", "text"))
	bar.skill:SetPoint("TOPLEFT", rod, "TOPRIGHT", 14, -3)
	bar.track = bar:CreateTexture(nil, "ARTWORK")
	bar.track:SetSize(180, 4)
	bar.track:SetPoint("TOPLEFT", bar.skill, "BOTTOMLEFT", 0, -6)
	bar.track:SetColorTexture(0.3, 0.27, 0.23)
	bar.fill = bar:CreateTexture(nil, "OVERLAY")
	bar.fill:SetHeight(4)
	bar.fill:SetPoint("LEFT", bar.track, "LEFT")
	bar.fill:SetColorTexture(T:RGB("pclass"))
	bar.hint = shade(Widgets:Text(bar, "strong", "text"))
	bar.hint:SetPoint("TOPLEFT", bar.track, "BOTTOMLEFT", 0, -6)

	lure = CreateFrame("Button", "HydreFishLure", bar, "SecureActionButtonTemplate")
	lure:SetSize(LURE, LURE)
	lure:SetPoint("TOPRIGHT", -18, -12)
	lure:RegisterForClicks("AnyUp")
	lure:SetAttribute("useOnKeyDown", false) -- comme la canne
	lure:SetAttribute("type", "macro")
	lure.icon = Widgets:GrungeIcon(lure, LURE)
	lure.icon:SetPoint("CENTER")
	-- nombre : gras, contour noir épais, comme sur la barre des consommables
	lure.count = lure.icon:CreateFontString(nil, "OVERLAY")
	if not lure.count:SetFont(T.fonts.medium, 14, "THICKOUTLINE") then
		lure.count:SetFont(_G.STANDARD_TEXT_FONT, 14, "THICKOUTLINE")
	end
	lure.count:SetTextColor(1, 1, 1)
	lure.count:SetPoint("BOTTOMRIGHT", lure.icon, "BOTTOMRIGHT", 1, 0)
	lure.time = shade(Widgets:Text(bar, "strong", "gold"))
	lure.time:SetPoint("TOP", lure, "BOTTOM", 0, -3)
	hover(lure)
	-- appât à poser : lueur dorée qui bat autour de l'icône et sur elle
	lure.glow = lure:CreateTexture(nil, "BACKGROUND")
	lure.glow:SetTexture(T.tex.glow)
	lure.glow:SetVertexColor(T:RGB("gold"))
	lure.glow:SetSize(LURE * 2, LURE * 2)
	lure.glow:SetPoint("CENTER")
	lure.flash = lure.icon:CreateTexture(nil, "OVERLAY", nil, -1) -- sous le nombre
	lure.flash:SetPoint("TOPLEFT", 3, -3)
	lure.flash:SetPoint("BOTTOMRIGHT", -3, 3)
	lure.flash:SetColorTexture(T:RGB("gold"))
	lure.flash:SetBlendMode("ADD")
	lure.pulse = lure:CreateAnimationGroup()
	lure.pulse:SetLooping("BOUNCE")
	for tex, top in pairs({ [lure.glow] = 1, [lure.flash] = 0.5 }) do
		tex:SetAlpha(0)
		tex:Hide()
		local a = lure.pulse:CreateAnimation("Alpha")
		a:SetTarget(tex)
		a:SetFromAlpha(0)
		a:SetToAlpha(top)
		a:SetDuration(0.6)
		a:SetSmoothing("IN_OUT")
	end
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

-- Repère : grande icône de pêche au-dessus du bouchon (0.7.189). Le jeu ne dit pas où est le bouchon ni quand ça
-- mord : on accroche l'icône à la plaque de l'objet visé par « Interagir » ; sans plaque, rien (l'icône du jeu reste).
local mark
local function plateOfBobber()
	if not (active and fishing) or module.db.mark == false or InCombatLockdown() then return nil end
	local okG, go = call(_G.UnitIsGameObject, "softinteract")
	if okG and safe(go) == false then return nil end -- un PNJ à côté : pas le bouchon
	local okP, plate = call(_G.C_NamePlate and _G.C_NamePlate.GetNamePlateForUnit, "softinteract")
	plate = okP and safe(plate)
	if not plate or (plate.IsForbidden and plate:IsForbidden()) then return nil end
	return plate
end

local function updateMark()
	local plate = plateOfBobber()
	if not plate then
		if mark then
			mark:Hide()
			mark:ClearAllPoints()
		end
		return
	end
	if not mark then
		mark = Widgets:GrungeIcon(_G.UIParent, 44)
		mark:SetFrameStrata("HIGH")
	end
	mark:SetItem(fishIcon())
	mark:ClearAllPoints()
	-- centrée sur la roue dentée du jeu (24 au-dessus de la plaque, vu en jeu), pour la couvrir entièrement
	mark:SetShown((pcall(mark.SetPoint, mark, "CENTER", plate, "CENTER", 0, 24)))
end

-- Touche unique : lancer, ou relever quand le bouchon est à l'eau (hors combat seulement).
local function clearKey()
	if keyOwner and not InCombatLockdown() then _G.ClearOverrideBindings(keyOwner) end
end

local function applyKey()
	if InCombatLockdown() then return end
	clearKey()
	local key = module.db.key
	if not (active and key and rod) then return end
	keyOwner = keyOwner or CreateFrame("Frame")
	if fishing then
		_G.SetOverrideBinding(keyOwner, true, key, "INTERACTTARGET")
	else
		_G.SetOverrideBindingClick(keyOwner, true, key, "HydreFishCast")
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
	updateMark()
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
		applyKey()
	else
		disarm()
		clearKey()
		fishing = false
		updateMark()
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
	{ "mark", L.FISH_OPT_MARK, L.FISH_OPT_MARK_SUB },
	{ "lureWarn", L.FISH_OPT_WARN },
	{ "idle", L.FISH_OPT_IDLE },
}
local ROW, LW = 40, 520

-- Réglage changé pendant la pêche : réglages du jeu reposés.
local function reapply()
	if active and not InCombatLockdown() then
		restoreCVars()
		applyCVars()
	end
end

-- Case de la touche : clic, puis la touche ; Échap annule, clic droit l'enlève.
local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
local function keyButton(parent)
	local k = CreateFrame("Button", nil, parent)
	k:SetSize(110, 24)
	local bg = k:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:Hollow())
	Widgets:Border(k, "line2")
	k.text = Widgets:Text(k, "text", "text")
	k.text:SetPoint("CENTER")
	k:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local function stop()
		k.waiting = false
		k:EnableKeyboard(false)
		k:SetScript("OnKeyDown", nil)
		k:SetBorderColor("line2")
		k.text:SetText(keyText(module.db.key))
	end
	local function choose(key)
		if key and not InCombatLockdown() then
			local mods = (_G.IsAltKeyDown() and "ALT-" or "") .. (_G.IsControlKeyDown() and "CTRL-" or "")
				.. (_G.IsShiftKeyDown() and "SHIFT-" or "")
			module.db.key = mods .. key
			reapply()
			applyKey()
		end
		stop()
	end
	k:SetScript("OnMouseDown", function(_, mouse)
		if k.waiting and MOUSE[mouse] then choose(MOUSE[mouse]) end
	end)
	k:SetScript("OnClick", function(_, mouse)
		if InCombatLockdown() or k.waiting then return end
		if mouse == "RightButton" then
			module.db.key = nil
			reapply()
			applyKey()
			stop()
			return
		end
		k.waiting = true
		k.text:SetText("...")
		k:SetBorderColor("accent")
		k:EnableKeyboard(true)
		k:SetPropagateKeyboardInput(false)
		k:SetScript("OnKeyDown", function(_, key)
			if key == "ESCAPE" then
				stop()
			elseif not (key:find("SHIFT$") or key:find("CTRL$") or key:find("ALT$")) then
				choose(key)
			end
		end)
	end)
	k:SetScript("OnHide", function() if k.waiting then stop() end end)
	k.Refresh = stop
	Widgets:SetTooltip(k, L.FISH_KEY, L.FISH_KEY_TIP)
	return k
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

	-- touche unique : en haut, à droite du bouton
	frame.key = keyButton(frame)
	frame.key:SetPoint("RIGHT", frame.toggle, "LEFT", LW, 0)
	local kt = Widgets:Text(frame, "text", "text", L.FISH_KEY)
	kt:SetPoint("RIGHT", frame.key, "LEFT", -12, 0)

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
			if key == "sound" or key == "loot" or key == "mark" then reapply() end
			if key == "mark" then updateMark() end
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
	frame.key.Refresh()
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
		mark = true,      -- icône au-dessus du bouchon
		lureWarn = true,  -- rappel 30 s avant la fin de l'appât
		idle = false,     -- éteint seul après 5 min sans lancer
		volume = 100,     -- volume général pendant la pêche, en % (effets à fond)
		-- key (touche unique lancer / relever, aucune au départ), active (mode allumé), saved (réglages du jeu d'avant), gear[perso] (armes d'avant)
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
			clearKey() -- la touche reprend son usage normal en combat
			if mark then mark:Hide() end
			lastDown = nil
		end)
		self:On("PLAYER_REGEN_ENABLED", function()
			if active then
				setLureMacro()
				applyKey()
			end
		end)
		self:On("BAG_UPDATE_DELAYED", function()
			if active then
				setLureMacro()
				paint()
			end
		end)
		-- objet visé par « Interagir » changé, sa plaque arrivée ou partie : le repère suit
		for _, ev in ipairs({ "PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
			pcall(self.On, self, ev, function() if fishing or (mark and mark:IsShown()) then updateMark() end end)
		end
		self:On("SKILL_LINES_CHANGED", function() if active then paint() end end)
		self:On("UNIT_SPELLCAST_CHANNEL_START", function(unit, _, spellID)
			if unit ~= "player" or not active then return end
			local S = _G.C_Spell
			local ok, n = call(S and S.GetSpellName, safe(spellID))
			if ok and safe(n) == fishName() then
				lastCast, fishing = GetTime(), true
				applyKey()
				updateMark()
			end
		end)
		self:On("UNIT_SPELLCAST_CHANNEL_STOP", function(unit)
			if unit ~= "player" or not fishing then return end
			fishing = false
			updateMark()
			-- un instant après : la touche encore enfoncée ne relance pas la canne avant le butin
			Hydre:After(0.4, function() if active then applyKey() end end)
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
