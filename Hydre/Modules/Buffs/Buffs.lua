-- Hydre, module Buffs (0.7.49) : buffs à la volée. Rubrique « Buffs et auras » (nom du joueur) dans la section Interface (maquettes validées :
-- docs/maquette-buffs.png, docs/maquette-buffs-paladin.png). À gauche l'aperçu du bouton flottant (Button.lua) et
-- l'affichage ; à droite les buffs du perso (cible, toi, groupe) et le groupe, ou, pour un paladin, le plan des
-- bénédictions par classe et son aura. Étape 1 : un seul paladin (le perso en jeu) ; plusieurs paladins viendront à
-- l'étape 2. Ne dépend que du noyau.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local M = Hydre.Buffs.Calc
local B = Hydre.Buffs.Button
local C = Hydre.Buffs.Comm
local A = Hydre.Buffs.Allies

local module, page
local LW, RX = 380, 430          -- colonne de gauche (largeur) ; début de celle de droite
-- colonne de gauche resserrée en 0.7.101 (une ligne de plus : « Cadre du bouton »), même hauteur qu'avant
local ROW, ROW2, SPELL_H, MEMBER_H, PLAN_H = 36, 31, 42, 28, 28
local CHECK_X = { -155, -100, -45 } -- centres des cases cible / toi / groupe (depuis le bord droit)
local BLESS_SHORT = { might = "BUF_B_MIGHT", wisdom = "BUF_B_WISDOM", kings = "BUF_B_KINGS", light = "BUF_B_LIGHT",
	salvation = "BUF_B_SALVATION" }

local function me() return Data:Get(Data:Key()) or {} end
local PET_ICON = "Interface\\Icons\\Ability_Hunter_BeastCall" -- icône du jeu (Appel du familier) pour les familiers
local refreshAura -- plus bas : bloc de l'aura de classe

local function changed()
	B:Request()
end

---------------------------------------------------------------------------
-- Aperçu : le bouton tel qu'en jeu, et les trois suivants
---------------------------------------------------------------------------
local function buildPreview(root)
	local l = Widgets:Label(root, L.BUF_PREVIEW)
	l:SetPoint("TOPLEFT", 0, -57)
	root.keyHint = Widgets:Label(root, L.BUF_KEY) -- « TOUCHE », devant la case de la touche (posée par buildSettings)
	local line = Widgets:Line(root, "line")
	line:SetPoint("TOPLEFT", 0, -73)
	line:SetSize(LW, 1)
	local box = CreateFrame("Frame", nil, root)
	box:SetPoint("TOPLEFT", 0, -84)
	box:SetSize(LW, 106)
	local bg = box:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	local card = CreateFrame("Frame", nil, box)
	card:SetPoint("LEFT", 18, 0)
	card:SetSize(220, 84)
	card.bg = card:CreateTexture(nil, "BACKGROUND")
	card.bg:SetAllPoints()
	card.bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(card, "line2")
	card.icon = B.GrungeIcon(card, 46) -- comme le bouton (0.7.115)
	card.icon:SetPoint("LEFT", 10, 0)
	card.key = card.icon.key
	card.name = Widgets:Text(card, "text", "text")
	card.name:SetPoint("TOPLEFT", 66, -12)
	card.name:SetWidth(148)
	card.name:SetWordWrap(false)
	card.name:SetJustifyH("LEFT")
	card.sub = Widgets:Text(card, "small", "text2")
	card.sub:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -2)
	card.who = Widgets:Text(card, "text", "text")
	card.who:SetPoint("TOPLEFT", card.sub, "BOTTOMLEFT", 0, -5)
	card.who:SetWidth(148)
	card.who:SetWordWrap(false)
	card.who:SetJustifyH("LEFT")
	card.kind = Widgets:Text(card, "small", "text3")
	card.kind:SetPoint("TOPLEFT", card.who, "BOTTOMLEFT", 0, -2)
	root.card = card
	root.none = Widgets:Text(box, "small", "text3", L.BUF_NONE)
	root.none:SetPoint("LEFT", 18, 0)
	local nx = Widgets:Label(box, L.BUF_NEXT)
	nx:SetPoint("TOPLEFT", 252, -12)
	root.nextLabel = nx
	root.nextRows = {}
	for i = 1, 3 do
		local r = CreateFrame("Frame", nil, box)
		r:SetSize(120, 26)
		r:SetPoint("TOPLEFT", 252, -26 - (i - 1) * 26)
		r.icon = Widgets:ClassIcon(r, 16)
		r.icon:SetPoint("LEFT", 0, 0)
		r.who = Widgets:Text(r, "small", "text")
		r.who:SetPoint("TOPLEFT", 22, -1)
		r.who:SetWidth(100)
		r.who:SetWordWrap(false)
		r.who:SetJustifyH("LEFT")
		r.spell = Widgets:Text(r, "small", "text3")
		r.spell:SetPoint("TOPLEFT", r.who, "BOTTOMLEFT", 0, -1)
		r.spell:SetWidth(100)
		r.spell:SetWordWrap(false)
		r.spell:SetJustifyH("LEFT")
		root.nextRows[i] = r
	end
end

-- Rien ne manque : le bouton en exemple (pâle), avec un sort que le perso connaît, pour voir à quoi il ressemble.
local function example(c)
	local cls = c.class
	local list = {}
	for _, sp in ipairs(M:Spells(cls)) do list[#list + 1] = sp end
	if cls == "PALADIN" then
		local key = Data:Key()
		local plan = key and module.db.plan[key] or {}
		list[#list + 1] = M:Blessing(plan.PALADIN or M.PLAN_DEFAULT.PALADIN or "wisdom")
	end
	for _, a in ipairs(M:Auras(cls) or {}) do list[#list + 1] = a end
	for _, sp in ipairs(list) do
		local id, rank = M:BestRank(sp, B.Known)
		if id then return { id = id, rank = rank, kind = "self", class = cls, example = true } end
	end
	return nil
end

local function refreshPreview()
	local q = B.queue or {}
	local c = me()
	local e = q[1] or example(c)
	local key = module.db.key
	page.card:SetShown(e ~= nil)
	page.card:SetAlpha(e and e.example and 0.55 or 1)
	page.none:SetShown(e == nil)
	page.nextLabel:SetShown(#q > 1)
	if e then
		local card = page.card
		local compact = module.db.compact
		card:SetWidth(compact and 66 or 220)
		card.bg:SetShown(module.db.framed ~= false)
		card:SetBorderShown(module.db.framed ~= false)
		for _, t in ipairs({ card.name, card.sub, card.who, card.kind }) do t:SetShown(not compact) end
		card.icon:SetItem(B.SpellIcon(e.id), B.EdgeColor(e, c.class, compact))
		card.key:SetText(M:KeyText(key, true, L))
		card.name:SetText(B.SpellName(e.id))
		card.sub:SetText(B.Why(e))
		card.sub:SetTextColor(T:RGB(e.remaining and "gold" or "text2"))
		card.who:SetText("» " .. (e.kind == "self" and L.BUF_YOU or e.name))
		card.who:SetTextColor(T:RGB(e.kind == "self" and "text" or (e.class ~= "PET" and e.class or "text")))
		card.kind:SetText(e.example and L.BUF_EXAMPLE or (e.weapon and L.BUF_K_WEAPON) or B.KindText(e.kind))
		if e.example then card.sub:SetText(L.BUF_RANK:format(e.rank)) end
	end
	for i, r in ipairs(page.nextRows) do
		local n = q[i + 1]
		r:SetShown(n ~= nil)
		if n then
			r.icon:SetItem(B.SpellIcon(n.id), "label")
			r.who:SetText(n.kind == "self" and L.BUF_YOU or n.name)
			r.who:SetTextColor(T:RGB(n.kind == "self" and "text" or (n.class ~= "PET" and n.class or "text")))
			local sp = B.SpellName(n.id)
			r.spell:SetText(n.kind == "around" and sp and (sp .. " · " .. L.BUF_K_AROUND_S) or sp)
		end
	end
end

---------------------------------------------------------------------------
-- Affichage (réglages)
---------------------------------------------------------------------------
local function keyButton(root)
	local k = CreateFrame("Button", nil, root)
	k:SetSize(110, 24)
	local bg = k:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(k, "line2")
	k.text = Widgets:Text(k, "text", "text")
	k.text:SetPoint("CENTER")
	k:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local function stop(self)
		self.waiting = false
		self:EnableKeyboard(false)
		self:EnableMouseWheel(false)
		self:SetScript("OnKeyDown", nil)
		self:SetBorderColor("line2")
		Hydre.Buffs.RefreshPage()
	end
	local function set(self, key)
		local mods = (_G.IsAltKeyDown() and "ALT-" or "") .. (_G.IsControlKeyDown() and "CTRL-" or "")
			.. (_G.IsShiftKeyDown() and "SHIFT-" or "")
		module.db.key = mods .. key
		B:ApplyKey()
		stop(self)
	end
	-- boutons de la souris (molette cliquée, boutons 4 et 5) et molette, sur la case, pendant l'attente
	local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
	k:SetScript("OnMouseDown", function(self, mouse)
		if self.waiting and MOUSE[mouse] then set(self, MOUSE[mouse]) end
	end)
	k:SetScript("OnMouseWheel", function(self, delta)
		if self.waiting then set(self, delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end
	end)
	k:SetScript("OnClick", function(self, mouse)
		if _G.InCombatLockdown() or self.waiting then return end
		if mouse == "RightButton" then
			module.db.key = nil
			B:ApplyKey()
			stop(self)
			return
		end
		self.waiting = true
		self.text:SetText("...")
		self:SetBorderColor("accent")
		self:EnableKeyboard(true)
		self:EnableMouseWheel(true)
		self:SetPropagateKeyboardInput(false)
		self:SetScript("OnKeyDown", function(f, key)
			if key == "ESCAPE" then
				stop(f)
				return
			end
			if key:find("SHIFT$") or key:find("CTRL$") or key:find("ALT$") then return end
			set(f, key)
		end)
	end)
	k:SetScript("OnHide", function(self) if self.waiting then stop(self) end end)
	Widgets:SetTooltip(k, L.BUF_KEY, L.BUF_KEY_TIP)
	return k
end

local function buildSettings(root)
	local l = Widgets:Label(root, L.BUF_DISPLAY)
	l:SetPoint("TOPLEFT", 0, -212)
	local y = 228
	local line = Widgets:Line(root, "line")
	line:SetPoint("TOPLEFT", 0, -y)
	line:SetSize(LW, 1)
	root.switches = {}
	for _, o in ipairs({ { "show", L.BUF_S_SHOW, L.BUF_S_SHOW_SUB }, { "combatHide", L.BUF_S_COMBAT, L.BUF_S_COMBAT_SUB },
		{ "compact", L.BUF_S_COMPACT, L.BUF_S_COMPACT_SUB }, { "framed", L.BUF_S_FRAMED, L.BUF_S_FRAMED_SUB },
		{ "targetFirst", L.BUF_S_ORDER, L.BUF_S_ORDER_SUB },
		{ "around", L.BUF_S_AROUND, L.BUF_S_AROUND_SUB, L.BUF_S_AROUND_TIP },
		{ "thanks", L.BUF_S_THANKS, L.BUF_S_THANKS_SUB, L.BUF_S_THANKS_TIP } }) do
		local t = Widgets:Text(root, "text", "text", o[2])
		t:SetPoint("TOPLEFT", 0, -(y + 6))
		local d = Widgets:Text(root, "small", "text2", o[3])
		d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -3)
		local sw = Widgets:Switch(root, function(checked)
			module.db[o[1]] = checked
			if o[1] == "around" then A:ApplyCVar() end
			changed()
		end)
		if o[4] then Widgets:SetTooltip(sw, o[2], o[4]) end
		sw:SetPoint("RIGHT", root, "TOPLEFT", LW, -(y + ROW / 2))
		root.switches[o[1]] = sw
		y = y + ROW
		local ln = Widgets:Line(root, "line")
		ln:SetPoint("TOPLEFT", 0, -y)
		ln:SetSize(LW, 1)
	end
	root.sliders = {}
	for _, o in ipairs({ { "warn", L.BUF_S_WARN, 0, 10, 1, L.BUF_MIN }, { "size", L.BUF_S_SIZE, 32, 72, 4, L.BUF_PX } }) do
		local t = Widgets:Text(root, "text", "text", o[2])
		t:SetPoint("LEFT", root, "TOPLEFT", 0, -(y + ROW2 / 2))
		local s = Widgets:Slider(root, {
			min = o[3], max = o[4], step = o[5], width = 150, value = module.db[o[1]],
			format = function(v) return o[6]:format(v) end,
			onChange = function(v)
				module.db[o[1]] = v
				changed()
			end,
		})
		s:SetPoint("RIGHT", root, "TOPLEFT", LW, -(y + ROW2 / 2))
		root.sliders[o[1]] = s
		y = y + ROW2
		local ln = Widgets:Line(root, "line")
		ln:SetPoint("TOPLEFT", 0, -y)
		ln:SetSize(LW, 1)
	end
	-- la touche : petite case dans l'en-tête de l'aperçu (0.7.54, docs/maquette-buffs-merci.png)
	root.keyBtn = keyButton(root)
	root.keyBtn:SetSize(40, 20)
	root.keyBtn:SetPoint("RIGHT", root, "TOPLEFT", LW, -63)
	root.keyHint:ClearAllPoints()
	root.keyHint:SetPoint("RIGHT", root.keyBtn, "LEFT", -8, 0)
end

---------------------------------------------------------------------------
-- Droite : mes buffs (cible, toi, groupe) et le groupe
---------------------------------------------------------------------------
local function check(parent)
	local c = CreateFrame("Button", nil, parent)
	c:SetSize(15, 15)
	c.bg = c:CreateTexture(nil, "BACKGROUND")
	c.bg:SetAllPoints()
	Widgets:Border(c, "line2")
	c.mark = c:CreateTexture(nil, "ARTWORK")
	c.mark:SetTexture(T.tex.check)
	c.mark:SetSize(12, 12)
	c.mark:SetPoint("CENTER")
	c.mark:SetVertexColor(T:RGB("bg"))
	c.dash = Widgets:Text(parent, "small", "text3", "-")
	c.dash:SetPoint("CENTER", c, "CENTER")
	function c:Set(state) -- true, false, nil (pas possible)
		self:SetShown(state ~= nil)
		self.dash:SetShown(state == nil)
		self.mark:SetShown(state == true)
		self.bg:SetColorTexture(T:RGB(state and "accent" or "tile"))
		self:SetBorderColor(state and "accent" or "line2")
	end
	return c
end

local function spellRow(i)
	local rows = page.spellRows
	if rows[i] then return rows[i] end
	local r = CreateFrame("Frame", nil, page.mine)
	r:SetHeight(SPELL_H)
	r.icon = Widgets:ClassIcon(r, 22)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 31, -6)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	r.checks = {}
	for k, kind in ipairs(M.KINDS) do
		local c = check(r)
		c:SetPoint("CENTER", r, "RIGHT", CHECK_X[k], 0)
		c:SetScript("OnClick", function()
			local cls = me().class or ""
			module.db.scopes[cls] = module.db.scopes[cls] or {}
			local sc = M:Scopes(module.db.scopes[cls][r.spell.key], r.spell)
			sc[kind] = not sc[kind]
			module.db.scopes[cls][r.spell.key] = sc
			changed()
		end)
		r.checks[kind] = c
	end
	-- enchantement d'arme (chaman) : bouton rond dans la colonne « toi », un seul choisi à la fois ; un clic sur
	-- celui déjà choisi n'en garde aucun
	local radio = CreateFrame("Button", nil, r)
	radio:SetSize(16, 16)
	radio:SetPoint("CENTER", r, "RIGHT", CHECK_X[2], 0)
	radio.ring = radio:CreateTexture(nil, "ARTWORK")
	radio.ring:SetAllPoints()
	radio.ring:SetTexture(T.tex.ring)
	radio.dot = radio:CreateTexture(nil, "OVERLAY")
	radio.dot:SetSize(8, 8)
	radio.dot:SetPoint("CENTER")
	radio.dot:SetTexture(T.tex.dot)
	radio.dot:SetVertexColor(T:RGB("accent"))
	function radio:Set(on)
		self.ring:SetVertexColor(T:RGB(on and "accent" or "line2"))
		self.dot:SetShown(on)
	end
	radio:SetScript("OnClick", function()
		local key = Data:Key()
		if not key then return end
		local cur = module.db.imbue[key] or M.IMBUE_DEFAULT
		module.db.imbue[key] = cur == r.spell.key and "none" or r.spell.key
		changed()
	end)
	Widgets:SetTooltip(radio, L.BUF_WEAPON, L.BUF_WEAPON_TIP)
	r.radio = radio
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.id then Widgets:ShowGameTip(self, "spell", self.id, { "TOPRIGHT", self, "TOPLEFT", -8, 0 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	rows[i] = r
	return r
end

local function memberRow(i)
	local rows = page.memberRows
	if rows[i] then return rows[i] end
	local r = CreateFrame("Frame", nil, page.mine)
	r:SetHeight(MEMBER_H)
	r.icon = Widgets:ClassIcon(r, 22)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 30, 0)
	r.name:SetWidth(170)
	r.name:SetWordWrap(false)
	r.name:SetJustifyH("LEFT")
	r.buffs = {}
	for k = 1, 2 do
		r.buffs[k] = Widgets:Text(r, "small", "gain")
		r.buffs[k]:SetPoint("LEFT", 230 + (k - 1) * 95, 0)
		r.buffs[k]:SetWidth(90)
		r.buffs[k]:SetWordWrap(false)
		r.buffs[k]:SetJustifyH("LEFT")
	end
	rows[i] = r
	return r
end

-- Arme en main droite (chaman) : ce qu'elle porte, et l'enchantement choisi (docs/maquette-buffs-chaman.png).
local function refreshWeapon(show, y)
	local f = page.weapon
	f:SetShown(show)
	if not show then return end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", 0, -(y + 26))
	f:SetPoint("TOPRIGHT", 0, -(y + 26))
	local w = B.Weapon()
	local key = Data:Key()
	local choice = (key and module.db.imbue[key]) or M.IMBUE_DEFAULT
	local planned
	for _, sp in ipairs(M:Spells("SHAMAN")) do
		if sp.weapon and sp.key == choice then
			local id = M:BestRank(sp, B.Known)
			planned = id and B.SpellName(id)
		end
	end
	f.plan:SetText(planned and L.BUF_WEAPON_PLAN:format(planned) or L.BUF_WEAPON_NONE)
	if not w then
		f.icon:SetItem(nil, "line2")
		f.name:SetText(L.BUF_WEAPON_EMPTY)
		f.name:SetTextColor(T:RGB("text3"))
		f.state:SetText("")
		return
	end
	local name, quality, icon = B.ItemBasics(w.id)
	local q = "q" .. tostring(quality or 1)
	f.icon:SetItem(icon, q)
	f.name:SetText(name or "?")
	f.name:SetTextColor(T:RGB(q))
	if w.has then
		local left = w.remaining ~= math.huge and Hydre:FormatDuration(math.max(60, w.remaining)) or nil
		f.state:SetText(left and L.BUF_WEAPON_ON_LEFT:format(left) or L.BUF_WEAPON_ON)
		f.state:SetTextColor(T:RGB("gain"))
	else
		f.state:SetText(L.BUF_WEAPON_OFF)
		f.state:SetTextColor(T:RGB("gold"))
	end
end

local function refreshMine()
	local c = me()
	local cls = c.class
	local d = module.db
	for _, r in ipairs(page.spellRows) do r:Hide() end
	for _, r in ipairs(page.memberRows) do r:Hide() end
	page.mineSub:SetText(T:SmallCaps(L.BUF_KNOWN:format(Data:ClassName(c):lower(), c.level or 0)))
	local y, n = 26, 0
	local groupSpells = {}
	local hasWeapon = false
	for _, spell in ipairs(M:Spells(cls)) do
		if M:IsKnown(spell, B.Known) then
			n = n + 1
			local r = spellRow(n)
			local id, rank = M:BestRank(spell, B.Known)
			r.spell, r.id = spell, id
			r.icon:SetItem(B.SpellIcon(id), "label")
			r.name:SetText(B.SpellName(id))
			local lvl = spell.ranks[rank][2]
			r.sub:SetText(L.BUF_RANK:format(rank) .. " · " .. (spell.weapon and L.BUF_WEAPON_SUB or L.BUF_LEVEL:format(lvl)))
			local sc = M:Scopes((d.scopes[cls or ""] or {})[spell.key], spell)
			for _, kind in ipairs(M.KINDS) do
				if spell.can[kind] then r.checks[kind]:Set(sc[kind] == true) else r.checks[kind]:Set(nil) end
			end
			r.radio:SetShown(spell.weapon == true)
			if spell.weapon then
				hasWeapon = true
				r.checks.self:Hide()
				r.checks.self.dash:Hide()
				local key = Data:Key()
				r.radio:Set(((key and d.imbue[key]) or M.IMBUE_DEFAULT) == spell.key)
			end
			if sc.group then groupSpells[#groupSpells + 1] = spell end
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -y)
			r:SetPoint("TOPRIGHT", 0, -y)
			r:Show()
			y = y + SPELL_H
		end
	end
	page.mineNone:SetShown(n == 0)
	page.heads:SetShown(n > 0)
	-- groupe : qui a quoi
	local members = {}
	for _, u in ipairs(B.units or {}) do
		if u.kind == "self" or u.kind == "group" then members[#members + 1] = u end
	end
	local show = #groupSpells > 0 and #members > 1
	page.groupLabel:SetShown(show)
	page.groupCount:SetShown(show)
	page.groupLine:SetShown(show)
	refreshWeapon(hasWeapon and not show, y)
	if not show then
		if hasWeapon then y = y + 26 + 24 + 40 end
		return refreshAura(57 + math.max(y, 40) + 22)
	end
	y = y + 26
	page.groupLabel:ClearAllPoints()
	page.groupLabel:SetPoint("TOPLEFT", 0, -y)
	page.groupCount:ClearAllPoints()
	page.groupCount:SetPoint("TOPRIGHT", 0, -y)
	page.groupLine:ClearAllPoints()
	page.groupLine:SetPoint("TOPLEFT", 0, -(y + 16))
	page.groupLine:SetPoint("TOPRIGHT", 0, -(y + 16))
	y = y + 24
	local covered = 0
	for i, u in ipairs(members) do
		if i > 8 then break end
		local r = memberRow(i)
		if u.class == "PET" then r.icon:SetItem(PET_ICON, "text") else r.icon:SetClass(u.class) end
		r.name:SetText(u.kind == "self" and L.BUF_YOU or u.name)
		r.name:SetTextColor(T:RGB(u.kind == "self" and "text" or (u.class or "text")))
		local all = true
		for k, fs in ipairs(r.buffs) do
			local spell = groupSpells[k]
			fs:SetShown(spell ~= nil)
			if spell then
				local left = M:Remaining(u.auras, spell)
				local ok = left ~= nil and (left == math.huge or left > (d.warn or 0) * 60)
				all = all and ok
				fs:SetText(B.SpellName(spell.ranks[1][1]))
				fs:SetTextColor(T:RGB(ok and "gain" or "gold"))
			end
		end
		if all then covered = covered + 1 end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r:Show()
		y = y + MEMBER_H
	end
	page.groupCount:SetText(T:SmallCaps(L.BUF_COVERED:format(covered, math.min(#members, 8))))
	return refreshAura(57 + y + 22)
end

---------------------------------------------------------------------------
-- Droite, paladin : bénédictions par classe et aura
---------------------------------------------------------------------------
-- Listes : bénédictions et auras que le perso connaît (une pas encore apprise n'y est pas).
local function blessingItems()
	local out = {}
	for _, b in ipairs(M.BLESSINGS) do
		if M:IsKnown(b, B.Known) then out[#out + 1] = { b.key, L[BLESS_SHORT[b.key]] } end
	end
	return out
end

local function auraItems()
	local out = {}
	local cls = me().class
	for _, a in ipairs(M:Auras(cls) or {}) do
		local id = not a.noCycle and M:BestRank(a, B.Known)
		if id then out[#out + 1] = { a.key, B.SpellName(id) } end
	end
	return out
end

-- Colonnes des paladins (étape 2) : la mienne se règle, les autres viennent de leur plan (Hydre ou PallyPower).
local CW, COLS = 86, 4
local HEAD_H = 70 -- en-tête des colonnes : nom, d'où vient le plan, bénédictions connues
local function colX(k, n) return -((n - k) * CW + CW / 2) end

local function cell(parent)
	local c = CreateFrame("Frame", nil, parent)
	c:SetSize(CW - 6, 22)
	local bg = c:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(c, "line2")
	c.text = Widgets:Text(c, "small", "text2")
	c.text:SetPoint("CENTER")
	c.text:SetWidth(CW - 12)
	c.text:SetJustifyH("CENTER")
	return c
end

local function setMine(cls, v)
	local key = Data:Key()
	if not key then return end
	module.db.plan[key] = module.db.plan[key] or {}
	module.db.plan[key][cls] = v
	C:AnnounceSoon()
	changed()
end

local function buildPaladin(root)
	local p = CreateFrame("Frame", nil, root)
	p:SetPoint("TOPLEFT", RX, -57)
	p:SetPoint("BOTTOMRIGHT", 0, 0)
	root.pal = p
	local l = Widgets:Label(p, L.BUF_PLAN)
	l:SetPoint("TOPLEFT", 0, 0)
	p.count = Widgets:Label(p, "")
	p.count:SetPoint("TOPRIGHT", 0, 0)
	local line = Widgets:Line(p, "line")
	line:SetPoint("TOPLEFT", 0, -16)
	line:SetPoint("TOPRIGHT", 0, -16)
	p.knownLabel = Widgets:Text(p, "small", "text3", L.BUF_KNOWN)
	p.knownLabel:SetPoint("TOPLEFT", 30, -51)
	p.heads = {}
	for k = 1, COLS do
		local h = CreateFrame("Frame", nil, p)
		h:SetSize(CW, HEAD_H - 20)
		h.name = Widgets:Text(h, "small", "PALADIN")
		h.name:SetPoint("TOP", 0, 0)
		h.name:SetWidth(CW - 4)
		h.name:SetJustifyH("CENTER")
		h.via = Widgets:Text(h, "small", "text3")
		h.via:SetPoint("TOP", h.name, "BOTTOM", 0, -1)
		h.via:SetWidth(CW - 4)
		h.via:SetJustifyH("CENTER")
		h.icons = {}
		for i, b in ipairs(M.BLESSINGS) do
			local t = h:CreateTexture(nil, "ARTWORK")
			t:SetSize(12, 12)
			t:SetPoint("TOP", h, "TOP", (i - 3) * 15, -27)
			t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
			t:SetTexture(B.SpellIcon(b.ranks[1][1]))
			h.icons[i] = t
		end
		h:EnableMouse(true)
		h:SetScript("OnEnter", function(self)
			if self.tip then Widgets:ShowTooltip(self, self.tipTitle, self.tip) end
		end)
		h:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
		p.heads[k] = h
	end
	p.rows = {}
	local y = HEAD_H
	for i, cls in ipairs(M.PLAN_CLASSES) do
		local r = CreateFrame("Frame", nil, p)
		r:SetHeight(PLAN_H)
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r.icon = Widgets:ClassIcon(r, 22)
		r.icon:SetPoint("LEFT", 0, 0)
		if cls == "PET" then r.icon:SetItem(PET_ICON, "text") else r.icon:SetClass(cls) end
		r.name = Widgets:Text(r, "text", cls ~= "PET" and cls or "text",
			cls == "PET" and L.BUF_PETS or ((_G.LOCALIZED_CLASS_NAMES_MALE or {})[cls] or cls))
		r.name:SetPoint("LEFT", 30, 0)
		r.cls = cls
		r.pick = Widgets:Dropdown(r, CW - 4, blessingItems, function(v) setMine(cls, v) end)
		T:Apply(r.pick.text, "small", "text")
		r.pick.text:SetWidth(CW - 26)
		Widgets:SetTooltip(r.pick, L.BUF_PLAN, L.BUF_PLAN_TIP)
		r.cells = {}
		for k = 2, COLS do r.cells[k] = cell(r) end
		local ln = Widgets:Line(r, "line")
		ln:SetPoint("BOTTOMLEFT")
		ln:SetPoint("BOTTOMRIGHT")
		p.rows[i] = r
		y = y + PLAN_H
	end
	-- doublons, dernier plan, « Répartir »
	local f = CreateFrame("Frame", nil, p)
	f:SetPoint("TOPLEFT", 0, -(y + 6))
	f:SetPoint("TOPRIGHT", 0, -(y + 6))
	f:SetHeight(84)
	p.foot = f
	f.split = Widgets:Button(f, L.BUF_SPLIT, true, function() C:Split() end)
	f.split:SetPoint("TOPRIGHT", 0, 0)
	Widgets:SetTooltip(f.split, L.BUF_SPLIT, L.BUF_SPLIT_TIP)
	f.status = Widgets:Text(f, "small", "text3")
	f.status:SetPoint("RIGHT", f.split, "LEFT", -10, 0)
	f.status:SetJustifyH("RIGHT")
	f.dup = Widgets:Text(f, "small", "loss")
	f.dup:SetPoint("LEFT", f, "TOPLEFT", 0, -13)
	f.dup:SetWidth(200)
	local dupHit = CreateFrame("Frame", nil, f)
	dupHit:SetAllPoints(f.dup)
	dupHit:EnableMouse(true)
	dupHit:SetScript("OnEnter", function(self)
		if f.dupTip then Widgets:ShowTooltip(self, L.BUF_DUP_TITLE, f.dupTip) end
	end)
	dupHit:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	local fl = Widgets:Line(f, "line")
	fl:SetPoint("TOPLEFT", 0, -34)
	fl:SetPoint("TOPRIGHT", 0, -34)
	local ft = Widgets:Text(f, "text", "text", L.BUF_FOLLOW)
	ft:SetPoint("TOPLEFT", 0, -44)
	local fs = Widgets:Text(f, "small", "text2", L.BUF_FOLLOW_SUB)
	fs:SetPoint("TOPLEFT", ft, "BOTTOMLEFT", 0, -3)
	f.follow = Widgets:Switch(f, function(checked)
		module.db.follow = checked
		C:AnnounceSoon()
	end)
	f.follow:SetPoint("RIGHT", f, "TOPRIGHT", 0, -58)
end

-- Aura de classe (paladin, chasseur) : posée sous la colonne de droite, rappelée quand il n'y en a aucune.
-- Plusieurs paladins : une aura chacun, en colonnes comme les bénédictions.
local function buildAura(root)
	local a = CreateFrame("Frame", nil, root)
	a:SetHeight(60)
	root.auraBlock = a
	a.label = Widgets:Label(a, L.BUF_AURAS)
	a.label:SetPoint("TOPLEFT", 0, 0)
	local aline = Widgets:Line(a, "line")
	aline:SetPoint("TOPLEFT", 0, -16)
	aline:SetPoint("TOPRIGHT", 0, -16)
	a.icon = Widgets:ClassIcon(a, 22)
	a.icon:SetPoint("TOPLEFT", 0, -28)
	a.text = Widgets:Text(a, "text", "text", L.BUF_AURA_MINE)
	a.text:SetPoint("TOPLEFT", 30, -32)
	local function pick(v)
		local key = Data:Key()
		if not key then return end
		module.db.aura[key] = v
		C:AnnounceSoon()
		changed()
	end
	a.pick = Widgets:Dropdown(a, 170, auraItems, pick)
	a.pick:SetPoint("RIGHT", a, "TOPRIGHT", -150, -39) -- à gauche de « Activé » et de l'interrupteur
	Widgets:SetTooltip(a.pick, L.BUF_AURAS, L.BUF_AURA_TIP)
	a.small = Widgets:Dropdown(a, CW - 4, auraItems, pick)
	T:Apply(a.small.text, "small", "text")
	a.small.text:SetWidth(CW - 26)
	Widgets:SetTooltip(a.small, L.BUF_AURAS, L.BUF_AURA_TIP)
	a.cells = {}
	for k = 2, COLS do a.cells[k] = cell(a) end
	a.switch = Widgets:Switch(a, function(checked)
		module.db.auraOn = checked
		changed()
	end)
	a.switch:SetPoint("RIGHT", a, "TOPRIGHT", 0, -39)
end

local function auraName(key)
	local a = key and M:Aura(key, "PALADIN")
	local id = a and a.ranks[#a.ranks][1]
	return id and B.SpellName(id) or "?"
end

-- y : haut du bloc, depuis le haut de la page ; cols : colonnes des paladins (plusieurs : une aura chacun).
-- Rend le bas de la colonne de droite (depuis le haut de la page).
refreshAura = function(y, cols)
	local bottom = y + 52
	local a = page.auraBlock
	local key = Data:Key()
	local cls = me().class
	local list = M:Auras(cls)
	a:SetShown(list ~= nil)
	if not list then return y - 22 end
	a:ClearAllPoints()
	a:SetPoint("TOPLEFT", page, "TOPLEFT", RX, -y)
	a:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -y)
	local hunter = cls == "HUNTER"
	local multi = cols and #cols > 1
	a.label:SetText(T:SmallCaps(hunter and L.BUF_ASPECT or L.BUF_AURAS))
	a.text:SetText(hunter and L.BUF_ASPECT_MINE or (multi and L.BUF_AURA_EACH or L.BUF_AURA_MINE))
	local aura = M:Aura(key and module.db.aura[key] or M.AURA_DEFAULT[cls], cls)
	local id = aura and M:BestRank(aura, B.Known)
	a.icon:SetItem(id and B.SpellIcon(id) or nil, cls)
	local name = id and B.SpellName(id) or L.BUF_NONE_KNOWN
	a.pick:SetShown(not multi)
	a.switch:SetShown(not multi)
	a.small:SetShown(multi or false)
	a.pick:SetValue(aura and aura.key, name, id and "text" or "text3")
	a.switch:SetChecked(module.db.auraOn)
	for k = 2, COLS do a.cells[k]:Hide() end
	if not multi then return bottom end
	local n = #cols
	-- doublon d'aura : la même chez deux paladins
	local seen = {}
	for _, c in ipairs(cols) do
		if c.aura then seen[c.aura] = (seen[c.aura] or 0) + 1 end
	end
	a.small:ClearAllPoints()
	a.small:SetPoint("CENTER", a, "TOPRIGHT", colX(1, n), -39)
	a.small:SetValue(aura and aura.key, name, (aura and (seen[aura.key] or 0) > 1) and "loss" or (id and "text" or "text3"))
	for k = 2, n do
		local c, box = cols[k], a.cells[k]
		box:ClearAllPoints()
		box:SetPoint("CENTER", a, "TOPRIGHT", colX(k, n), -39)
		box:Show()
		if c.via then
			box.text:SetText(c.aura and auraName(c.aura) or "-")
			box:SetBorderColor(c.aura and (seen[c.aura] or 0) > 1 and "loss" or "line2")
		else
			box.text:SetText("?")
			box:SetBorderColor("line")
		end
		box.text:SetTextColor(T:RGB(c.via and "text2" or "text3"))
	end
	return bottom
end

local function ago(t)
	local s = math.max(0, (_G.time() - (t or 0)))
	return s < 60 and L.BUF_AGO_NOW or L.BUF_AGO:format(Hydre:FormatDuration(s))
end

local function refreshPaladin()
	local p = page.pal
	local c = me()
	local cols, total = C:Columns()
	local n = #cols
	cols[1].name = Data:DisplayName(c)
	p.count:SetText(T:SmallCaps(total > 1 and L.BUF_N_PALADINS:format(total) or L.BUF_ONE_PALADIN))
	-- doublons, sur les paladins dont on connaît le plan
	local known = {}
	for _, col in ipairs(cols) do
		if col.me or col.via then known[#known + 1] = col end
	end
	local dups = M:Duplicates(known)
	local dupAt = {}
	for _, d in ipairs(dups) do
		dupAt[d.class] = dupAt[d.class] or {}
		dupAt[d.class][d.key] = true
	end
	-- en-têtes
	p.knownLabel:SetShown(n > 1)
	for k = 1, COLS do
		local h = p.heads[k]
		local col = cols[k]
		h:SetShown(col ~= nil)
		if col then
			h:ClearAllPoints()
			h:SetPoint("TOP", p, "TOPRIGHT", colX(k, n), -22)
			h.name:SetText(col.name)
			h.name:SetTextColor(T:RGB((col.me or col.via) and "PALADIN" or "text3"))
			local via = col.me and L.BUF_YOU or (col.via == "hydre" and L.BUF_VIA_HYDRE)
				or (col.via == "pp" and L.BUF_VIA_PP) or L.BUF_VIA_NONE
			h.via:SetText(via)
			h.via:SetTextColor(T:RGB(col.via == "hydre" and "gain" or "text3"))
			for i, b in ipairs(M.BLESSINGS) do
				local t = h.icons[i]
				t:SetShown(n > 1)
				local has = col.known and col.known[b.key]
				t:SetAlpha(has and 1 or 0.18)
				t:SetDesaturated(not has)
			end
			h.tipTitle = col.name
			h.tip = col.me and L.BUF_HEAD_ME_TIP or (col.via and L.BUF_HEAD_TIP or L.BUF_HEAD_NONE_TIP)
		end
	end
	-- lignes
	for _, r in ipairs(p.rows) do
		local mine = cols[1].plan[r.cls]
		local ok = M:IsKnown(M:Blessing(mine), B.Known)
		local dup = dupAt[r.cls] and dupAt[r.cls][mine]
		r.pick:ClearAllPoints()
		r.pick:SetPoint("CENTER", r, "RIGHT", colX(1, n), 0)
		r.pick:SetValue(mine, L[BLESS_SHORT[mine]], dup and "loss" or (ok and "text" or "text3"))
		for k = 2, COLS do
			local box, col = r.cells[k], cols[k]
			box:SetShown(col ~= nil)
			if col then
				box:ClearAllPoints()
				box:SetPoint("CENTER", r, "RIGHT", colX(k, n), 0)
				local b = col.via and col.plan and col.plan[r.cls]
				box.text:SetText(col.via and (b and L[BLESS_SHORT[b]] or "-") or "?")
				box.text:SetTextColor(T:RGB(col.via and "text2" or "text3"))
				box:SetBorderColor(b and dupAt[r.cls] and dupAt[r.cls][b] and "loss" or (col.via and "line2" or "line"))
			end
		end
	end
	-- pied : doublons, dernier plan, répartir, suivre
	local f = p.foot
	f:SetShown(n > 1)
	local y = 57 + HEAD_H + #M.PLAN_CLASSES * PLAN_H
	if n > 1 then
		if #dups == 0 then
			f.dup:SetText("")
			f.dupTip = nil
		else
			local d = dups[1]
			local cname = d.class == "PET" and L.BUF_PETS or ((_G.LOCALIZED_CLASS_NAMES_MALE or {})[d.class] or d.class)
			f.dup:SetText(#dups == 1 and L.BUF_DUP_ONE:format(cname, L[BLESS_SHORT[d.key]]) or L.BUF_DUP_MANY:format(#dups))
			local lines = {}
			for _, e in ipairs(dups) do
				local cn = e.class == "PET" and L.BUF_PETS or ((_G.LOCALIZED_CLASS_NAMES_MALE or {})[e.class] or e.class)
				lines[#lines + 1] = cn .. " : " .. L[BLESS_SHORT[e.key]] .. " (" .. table.concat(e.names, ", ") .. ")"
			end
			f.dupTip = table.concat(lines, "\n")
		end
		local last = C.last
		if not last then
			f.status:SetText("")
		elseif last.mine then
			f.status:SetText(L.BUF_LAST_MINE:format(ago(last.at)))
		else
			f.status:SetText((last.applied and L.BUF_LAST_APPLIED or L.BUF_LAST_KEPT):format(last.by, ago(last.at)))
		end
		f.status:SetWidth(440 - f.split:GetWidth() - 220)
		f.follow:SetChecked(module.db.follow)
		y = y + 6 + 84 + 6
	else
		y = y + 22
	end
	return refreshAura(y, cols)
end

---------------------------------------------------------------------------
-- Droite, en bas : au-dessus des alliés (étape 3, docs/maquette-buffs-allies.png)
---------------------------------------------------------------------------
local ALLIES_FULL, ALLIES_SMALL = 112, 62 -- hauteur avec et sans le petit aperçu
local SCENE = { { 30, 50, "WARRIOR", 0 }, { 98, 62, "MAGE", 1 }, { 166, 42, "DRUID", 1 } } -- x, y du nom, classe, icônes

local function buildAllies(root)
	local f = CreateFrame("Frame", nil, root)
	f:SetHeight(ALLIES_FULL)
	root.allies = f
	local l = Widgets:Label(f, L.BUF_ALLIES)
	l:SetPoint("TOPLEFT", 0, 0)
	local r = Widgets:Label(f, L.BUF_ALLIES_WHERE)
	r:SetPoint("TOPRIGHT", 0, 0)
	local line = Widgets:Line(f, "line")
	line:SetPoint("TOPLEFT", 0, -16)
	line:SetPoint("TOPRIGHT", 0, -16)
	-- petit aperçu : trois alliés, leur barre de nom, l'icône du buff qui leur manque
	local scene = CreateFrame("Frame", nil, f)
	scene:SetPoint("TOPLEFT", 0, -26)
	scene:SetSize(196, 82)
	local bg = scene:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:SetTooltip(scene, L.BUF_ALLIES, L.BUF_ALLIES_TIP)
	scene.icons = {}
	for _, s in ipairs(SCENE) do
		local name = Widgets:Text(scene, "small", s[3], (_G.LOCALIZED_CLASS_NAMES_MALE or {})[s[3]] or s[3])
		name:SetPoint("BOTTOM", scene, "TOPLEFT", s[1], -s[2])
		local bar = scene:CreateTexture(nil, "ARTWORK")
		bar:SetColorTexture(T:RGB(s[3]))
		bar:SetSize(52, 2)
		bar:SetPoint("TOP", name, "BOTTOM", 0, -3)
		if s[4] > 0 then
			local icon = Widgets:ClassIcon(scene, 16)
			icon:SetPoint("BOTTOM", name, "TOP", 0, 3)
			scene.icons[#scene.icons + 1] = icon
		end
	end
	f.scene = scene
	-- réglages
	local set = CreateFrame("Frame", nil, f)
	set:SetPoint("TOPLEFT", 0, -26)
	set:SetPoint("BOTTOMRIGHT")
	f.set = set
	f.title = Widgets:Text(set, "text", "text", L.BUF_ALLIES_ON)
	f.sub = Widgets:Text(set, "small", "text2", L.BUF_ALLIES_ON_SUB)
	f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
	f.switch = Widgets:Switch(set, function(checked)
		module.db.allies = checked
		A:ApplyCVar()
		A:Update(B.all or {})
	end)
	f.switch.state:Hide()
	Widgets:SetTooltip(f.switch, L.BUF_ALLIES, L.BUF_ALLIES_TIP)
	f.sep = Widgets:Line(set, "line")
	f.sizeText = Widgets:Text(set, "text", "text", L.BUF_ALLIES_SIZE)
	f.size = Widgets:Slider(set, {
		min = 16, max = 40, step = 2, width = 90, value = module.db.alliesSize,
		format = function(v) return L.BUF_PX:format(v) end,
		onChange = function(v)
			module.db.alliesSize = v
			A:Place()
		end,
	})
end

-- top : haut du bloc, depuis le haut de la page. Avec l'aperçu s'il y a la place, sinon une seule ligne.
local function refreshAllies(top)
	local f = page.allies
	local room = (page:GetHeight() or 0) - top
	local full = room >= ALLIES_FULL
	f:SetShown(room >= ALLIES_SMALL)
	if room < ALLIES_SMALL then return end
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", page, "TOPLEFT", RX, -top)
	f:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -top)
	f:SetHeight(full and ALLIES_FULL or ALLIES_SMALL)
	f.scene:SetShown(full)
	local x = full and 212 or 0
	f.title:ClearAllPoints()
	f.switch:ClearAllPoints()
	f.sizeText:ClearAllPoints()
	f.size:ClearAllPoints()
	f.sub:SetShown(full)
	f.sep:SetShown(full)
	f.sizeText:SetShown(full)
	if full then
		f.title:SetPoint("TOPLEFT", x, -4)
		f.switch:SetPoint("RIGHT", f.set, "TOPRIGHT", 0, -17)
		f.sep:ClearAllPoints()
		f.sep:SetPoint("TOPLEFT", x, -44)
		f.sep:SetPoint("TOPRIGHT", 0, -44)
		f.sizeText:SetPoint("LEFT", f.set, "TOPLEFT", x, -64)
		f.size:SetPoint("RIGHT", f.set, "TOPRIGHT", 0, -64)
	else
		f.title:SetPoint("LEFT", f.set, "TOPLEFT", 0, -18)
		f.switch:SetPoint("RIGHT", f.set, "TOPRIGHT", 0, -18)
		f.size:SetPoint("RIGHT", f.switch, "LEFT", -14, 0)
	end
	f.switch:SetChecked(module.db.allies)
	f.size:SetValue(module.db.alliesSize)
	-- icône de l'aperçu : le premier buff qui manque à un allié, sinon un sort que le perso connaît
	local c = me()
	local e
	for _, q in ipairs(B.all or {}) do
		if q.kind ~= "self" then
			e = q
			break
		end
	end
	e = e or example(c)
	for _, icon in ipairs(f.scene.icons) do icon:SetItem(e and B.SpellIcon(e.id) or nil, c.class or "text") end
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
local function refresh()
	if not (page and page:IsVisible() and module) then return end
	local d = module.db
	for k, sw in pairs(page.switches) do sw:SetChecked(d[k]) end
	for k, s in pairs(page.sliders) do s:SetValue(d[k]) end
	local key = d.key
	page.keyBtn.text:SetText(M:KeyText(key, false, L))
	page.keyBtn:SetWidth(math.max(40, math.min(140, page.keyBtn.text:GetStringWidth() + 18)))
	refreshPreview()
	local paladin = me().class == "PALADIN"
	page.pal:SetShown(paladin)
	page.mine:SetShown(not paladin)
	local bottom
	if paladin then bottom = refreshPaladin() else bottom = refreshMine() end
	refreshAllies((bottom or 400) + 22)
end

Hydre.Buffs.RefreshPage = refresh

local function build(root)
	page = root
	local title = Widgets:Text(root, "hero", "text", L.BUF_TITLE)
	title:SetPoint("TOPLEFT", 0, -20)
	local sub = Widgets:Text(root, "text", "text2", L.BUF_SUB)
	sub:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 10, 1)
	buildPreview(root)
	buildSettings(root)
	-- droite, autres classes
	local mine = CreateFrame("Frame", nil, root)
	mine:SetPoint("TOPLEFT", RX, -57)
	mine:SetPoint("BOTTOMRIGHT", 0, 0)
	root.mine = mine
	local ml = Widgets:Label(mine, L.BUF_MINE)
	ml:SetPoint("TOPLEFT", 0, 0)
	root.mineSub = Widgets:Label(mine, "")
	root.mineSub:SetPoint("TOPRIGHT", 0, 0)
	local mline = Widgets:Line(mine, "line")
	mline:SetPoint("TOPLEFT", 0, -16)
	mline:SetPoint("TOPRIGHT", 0, -16)
	local heads = CreateFrame("Frame", nil, mine)
	heads:SetPoint("TOPLEFT", 0, -16)
	heads:SetPoint("TOPRIGHT", 0, -16)
	heads:SetHeight(12)
	for k, text in ipairs({ L.BUF_K_TARGET, L.BUF_K_SELF, L.BUF_K_GROUP }) do
		local h = Widgets:Label(heads, text)
		h:SetPoint("TOP", heads, "TOPRIGHT", CHECK_X[k], -6)
	end
	root.heads = heads
	root.mineNone = Widgets:Text(mine, "small", "text3", L.BUF_NO_SPELL)
	root.mineNone:SetPoint("TOPLEFT", 0, -28)
	root.groupLabel = Widgets:Label(mine, L.BUF_GROUP)
	root.groupCount = Widgets:Label(mine, "")
	root.groupLine = Widgets:Line(mine, "line")
	root.spellRows, root.memberRows = {}, {}
	local wf = CreateFrame("Frame", nil, mine)
	wf:SetHeight(64)
	local wl = Widgets:Label(wf, L.BUF_WEAPON)
	wl:SetPoint("TOPLEFT", 0, 0)
	local wr = Widgets:Label(wf, L.BUF_WEAPON_HAND)
	wr:SetPoint("TOPRIGHT", 0, 0)
	local wline = Widgets:Line(wf, "line")
	wline:SetPoint("TOPLEFT", 0, -16)
	wline:SetPoint("TOPRIGHT", 0, -16)
	wf.icon = Widgets:ClassIcon(wf, 22)
	wf.icon:SetPoint("TOPLEFT", 0, -28)
	wf.name = Widgets:Text(wf, "text", "text")
	wf.name:SetPoint("TOPLEFT", 31, -26)
	wf.name:SetWidth(220)
	wf.name:SetWordWrap(false)
	wf.name:SetJustifyH("LEFT")
	wf.state = Widgets:Text(wf, "small", "gold")
	wf.state:SetPoint("TOPLEFT", wf.name, "BOTTOMLEFT", 0, -2)
	wf.plan = Widgets:Text(wf, "small", "text2")
	wf.plan:SetPoint("RIGHT", wf, "TOPRIGHT", 0, -39)
	wf:Hide()
	root.weapon = wf
	buildPaladin(root)
	buildAura(root)
	buildAllies(root)
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
module = Hydre:RegisterModule({
	key = "buffs",
	name = L.MOD_BUFFS,
	desc = L.MOD_BUFFS_DESC,
	defaultOn = true,
	order = 62,
	defaults = {
		show = true,        -- bouton flottant affiché (quand un buff manque)
		combatHide = true,  -- caché en combat (il ne change de toute façon plus en combat)
		compact = false,    -- mode réduit : l'icône seule avec sa touche
		framed = true,      -- cadre du bouton : fond sombre et liseré (coupé : l'icône seule, sans fond, 0.7.101)
		targetFirst = true, -- ordre : cible, toi, groupe (sinon toi d'abord)
		warn = 2,           -- prévenir quand il reste moins de N minutes
		size = 48,          -- taille de l'icône du bouton
		scopes = {},        -- [classe] = { [clé du sort] = { target, self, group } }
		plan = {},          -- [clé du perso] = { [classe] = clé de bénédiction } (paladin)
		aura = {},          -- [clé du perso] = clé de l'aura (paladin)
		auraOn = true,      -- rappeler l'aura du paladin
		follow = true,      -- plusieurs paladins : un plan reçu remplace le mien
		allies = false,     -- icônes au-dessus des alliés (barres de nom alliées allumées)
		alliesSize = 24,    -- taille de ces icônes
		around = false,     -- joueurs croisés en monde ouvert (0.7.53), pris sur les barres de nom alliées
		thanks = false,     -- remercier qui te buffe : une émote au hasard (0.7.54)
		imbue = {},         -- [clé du perso] = enchantement d'arme choisi (chaman, 0.7.55) ; "none" : aucun
		-- alliesWas : valeur de nameplateShowFriendlyPlayers avant Hydre (rendue quand c'est coupé)
	},
	pages = {
		{
			key = "buffs",
			label = L.PAGE_BUFFS,
			tooltip = L.PAGE_BUFFS_TIP,
			group = 4,
			order = 3,
			build = build,
			onShow = function()
				C:Request()
				refresh()
			end,
		},
	},
	OnEnable = function(self)
		self.db.scopes = self.db.scopes or {}
		self.db.plan = self.db.plan or {}
		self.db.aura = self.db.aura or {}
		self.db.imbue = self.db.imbue or {}
		B:SetModule(self)
		C:SetModule(self, B)
		A:SetModule(self)
		local function req() B:Request() end
		-- joueurs croisés : une barre de nom qui arrive ou part change la file
		self:On("NAME_PLATE_UNIT_ADDED", function()
			A:Place()
			if self.db.around then req() end
		end)
		self:On("NAME_PLATE_UNIT_REMOVED", function()
			A:Place()
			if self.db.around then req() end
		end)
		self:On("UNIT_AURA", function(unit, info)
			-- remercier qui te buffe (0.7.54) : seul, hors donjon et hors combat (comme WarbandKeeper)
			if unit == "player" and self.db.thanks then B:Thanks(info) end
			if unit == "player" or unit == "target" or unit == "pet" or (type(unit) == "string"
				and (unit:find("^party") or unit:find("^raid") or (self.db.around and unit:find("^nameplate")))) then
				req()
			end
		end)
		self:On("ZONE_CHANGED_NEW_AREA", req)
		-- arme changée ou enchantement posé / fini (chaman)
		self:On("UNIT_INVENTORY_CHANGED", function(unit)
			if unit == "player" then req() end
		end)
		self:On("PLAYER_MOUNT_DISPLAY_CHANGED", req)
		-- refus du jeu juste après un clic sur un joueur croisé (hors de vue...) : écarté 2 min
		self:On("UNIT_SPELLCAST_FAILED", function(unit)
			if unit == "player" then B:CastRefused() end
		end)
		self:On("UI_ERROR_MESSAGE", function(a, b)
			B:CastRefused(type(b) == "string" and b or (type(a) == "string" and a) or nil)
		end)
		self:On("PLAYER_UPDATE_RESTING", req)
		self:On("PLAYER_TARGET_CHANGED", req)
		self:On("GROUP_ROSTER_UPDATE", function()
			req()
			C:Roster()
		end)
		self:On("CHAT_MSG_ADDON", function(prefix, msg, ch, from) C:OnMessage(prefix, msg, ch, from) end)
		self:On("UNIT_PET", req)
		self:On("PLAYER_LEVEL_UP", req)
		self:On("SPELLS_CHANGED", function()
			req()
			if C:IsPaladin() then C:AnnounceSoon() end
		end)
		self:On("PLAYER_REGEN_DISABLED", function() B:EnterCombat() end)
		self:On("PLAYER_REGEN_ENABLED", function() B:LeaveCombat() end)
		Hydre:After(2, function()
			if self.running then
				B:ApplyKey()
				B:Update()
				B:Tick()
				C:Start()
				A:Start()
			end
		end)
	end,
	OnDisable = function()
		B:Stop()
		C:Stop()
		A:Stop()
	end,
})
