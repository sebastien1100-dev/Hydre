-- Hydre, module Buffs (0.7.49) : bouton flottant (bouton protégé du jeu, touche attachable) qui propose le buff qui
-- manque ou qui finit bientôt (docs/maquette-buffs.png). Un clic = le sort, jamais lancé tout seul. En combat, rien
-- n'est changé (attributs, place, affichage) : la mise à jour attend PLAYER_REGEN_ENABLED. Effets lus dans un pcall,
-- valeurs « secrètes » écartées.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local InCombatLockdown = _G.InCombatLockdown

local M = Hydre.Buffs.Calc
local B = { queue = {} }
Hydre.Buffs.Button = B

local module, btn
local dirty = false
local PAD, TEXT_W = 10, 210

function B:SetModule(m) module = m end

local function readable(v)
	if v == nil then return nil end
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

---------------------------------------------------------------------------
-- Lecture du jeu
---------------------------------------------------------------------------
function B.Known(id)
	local SB = _G.C_SpellBook
	local ok, v = call(SB and SB.IsSpellKnown, id)
	if ok and v then return true end
	ok, v = call(SB and SB.IsSpellInSpellBook, id)
	if ok and v then return true end
	-- anciens noms (selon la version du jeu)
	ok, v = call(rawget(_G, "IsPlayerSpell"), id)
	if ok and v then return true end
	ok, v = call(rawget(_G, "IsSpellKnown"), id)
	return ok and v == true
end

function B.SpellName(id)
	local S = _G.C_Spell
	local ok, name = call(S and S.GetSpellName, id)
	name = ok and readable(name)
	return type(name) == "string" and name or ("#" .. tostring(id))
end

function B.SpellIcon(id)
	local S = _G.C_Spell
	local ok, icon = call(S and S.GetSpellTexture, id)
	return ok and readable(icon) or nil
end

-- Effets de l'unité : { [n° du sort] = secondes restantes (math.huge : sans fin) }.
local function auras(unit)
	local out = {}
	local A = _G.C_UnitAuras
	if not (A and A.GetAuraDataByIndex) then return out end
	local now = _G.GetTime()
	for i = 1, 40 do
		local ok, a = pcall(A.GetAuraDataByIndex, unit, i, "HELPFUL")
		if not (ok and type(a) == "table") then break end
		local id, exp = readable(a.spellId), readable(a.expirationTime)
		if type(id) == "number" then
			local left = (type(exp) == "number" and exp > 0) and (exp - now) or math.huge
			if not out[id] or left > out[id] then out[id] = left end
		end
	end
	return out
end
B.Auras = auras

local function unitInfo(unit, kind)
	local ok, name = call(_G.GetUnitName, unit, true)
	name = ok and readable(name)
	local _, rawClass = _G.UnitClass(unit)
	local class = readable(rawClass)
	if kind ~= "self" and not _G.UnitIsPlayer(unit) then class = "PET" end
	local lvl = readable(_G.UnitLevel(unit))
	if type(lvl) ~= "number" or lvl <= 0 then lvl = 60 end
	return { unit = unit, name = type(name) == "string" and name or "?", class = class, level = lvl, kind = kind,
		auras = auras(unit) }
end

local function usable(unit)
	return _G.UnitExists(unit) and not _G.UnitIsDeadOrGhost(unit) and _G.UnitIsConnected(unit)
		and _G.UnitCanAssist("player", unit)
end

-- Unités dans l'ordre voulu (cible, toi, groupe ; ou toi d'abord), sans doublons. pets : familiers aussi (paladin).
function B:Units(targetFirst, pets)
	local list, seen = {}, {}
	local function add(unit, kind)
		if not usable(unit) then return end
		for _, u in ipairs(seen) do
			if _G.UnitIsUnit(u, unit) then return end
		end
		seen[#seen + 1] = unit
		list[#list + 1] = unitInfo(unit, kind)
	end
	local function target()
		if _G.UnitExists("target") and (_G.UnitIsPlayer("target") or pets) then add("target", "target") end
	end
	if targetFirst then target() end
	add("player", "self")
	if not targetFirst then target() end
	local raid = _G.IsInRaid and _G.IsInRaid()
	local prefix, n = raid and "raid" or "party", raid and 40 or 4
	for i = 1, n do add(prefix .. i, "group") end
	if pets then
		add("pet", "group")
		for i = 1, 4 do add("partypet" .. i, "group") end
	end
	return list
end

local function inRange(id, unit)
	if unit == "player" then return true end
	local S = _G.C_Spell
	local ok, r = call(S and S.IsSpellInRange, id, unit)
	if ok and r == false then return false end
	return true
end

-- File des buffs à donner (perso en jeu), sans ceux hors de portée ; puis les unités et la file entière.
function B:Compute()
	local c = Data:Get(Data:Key()) or {}
	local class = c.class
	local d = module.db
	local key = Data:Key()
	local units = self:Units(d.targetFirst, class == "PALADIN")
	local selfAuras
	for _, u in ipairs(units) do
		if u.kind == "self" then selfAuras = u.auras end
	end
	local q = M:Queue({
		class = class,
		units = units,
		known = B.Known,
		warn = (d.warn or 0) * 60,
		scopes = d.scopes[class or ""] or {},
		plan = key and d.plan[key] or {},
		aura = d.auraOn and (key and d.aura[key] or M.AURA_DEFAULT[class or ""]) or nil,
		selfAuras = selfAuras or auras("player"),
		selfName = c.fullName or c.name,
	})
	local out = {}
	for _, e in ipairs(q) do
		if inRange(e.id, e.unit) then out[#out + 1] = e end
	end
	return out, units, q
end

---------------------------------------------------------------------------
-- Bouton flottant
---------------------------------------------------------------------------
-- Pastille de la touche, posée à cheval sur le coin bas droit de l'icône (fond sombre, liseré gris) :
-- pill:SetText("S3") ; cachée quand il n'y a pas de touche.
function B.KeyPill(icon)
	local pill = CreateFrame("Frame", nil, icon)
	pill:SetFrameLevel(icon:GetFrameLevel() + 3)
	pill:SetPoint("CENTER", icon, "BOTTOMRIGHT", -3, 3)
	pill:SetHeight(14)
	local bg = pill:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("outer"))
	Widgets:Border(pill, "label")
	local text = Widgets:Text(pill, "small", "white")
	text:SetPoint("CENTER", 0, 0)
	function pill:SetText(v)
		text:SetText(v or "")
		pill:SetWidth(math.max(14, math.ceil(text:GetStringWidth()) + 8))
		pill:SetShown(v ~= nil and v ~= "")
	end
	pill:Hide()
	return pill
end

local function size() return module.db.size or 48 end

-- Mode réduit : l'icône seule avec sa touche (le liseré prend la couleur de qui reçoit le buff).
local function layout()
	local s = size()
	local compact = module.db.compact
	if compact then
		btn:SetSize(s + PAD * 2, s + PAD * 2)
	else
		btn:SetSize(s + PAD * 3 + TEXT_W, math.max(s + PAD * 2, 70))
	end
	btn.icon:SetSize(s, s)
	for _, t in ipairs({ btn.name, btn.sub, btn.who, btn.kind }) do t:SetShown(not compact) end
end

local function build()
	btn = CreateFrame("Button", "HydreBuffButton", _G.UIParent, "SecureActionButtonTemplate")
	btn:SetFrameStrata("MEDIUM")
	btn:SetClampedToScreen(true)
	btn:RegisterForClicks("AnyUp", "AnyDown")
	btn:SetAttribute("type", "spell")
	local bg = btn:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(btn, "line2")
	btn.icon = Widgets:ClassIcon(btn, size())
	btn.icon:SetPoint("LEFT", PAD, 0)
	btn.key = B.KeyPill(btn.icon)
	btn.name = Widgets:Text(btn, "text", "text")
	btn.name:SetPoint("TOPLEFT", btn.icon, "TOPRIGHT", PAD, 2)
	btn.name:SetWidth(TEXT_W)
	btn.name:SetJustifyH("LEFT")
	btn.name:SetWordWrap(false)
	btn.sub = Widgets:Text(btn, "small", "text2")
	btn.sub:SetPoint("TOPLEFT", btn.name, "BOTTOMLEFT", 0, -2)
	btn.who = Widgets:Text(btn, "text", "text")
	btn.who:SetPoint("TOPLEFT", btn.sub, "BOTTOMLEFT", 0, -5)
	btn.who:SetWidth(TEXT_W)
	btn.who:SetJustifyH("LEFT")
	btn.who:SetWordWrap(false)
	btn.kind = Widgets:Text(btn, "small", "text3")
	btn.kind:SetPoint("TOPLEFT", btn.who, "BOTTOMLEFT", 0, -2)
	btn.hover = btn:CreateTexture(nil, "ARTWORK")
	btn.hover:SetAllPoints()
	btn.hover:SetColorTexture(T:RGB("accent"))
	btn.hover:SetAlpha(0)
	btn:SetScript("OnEnter", function(self)
		self.hover:SetAlpha(0.06)
		local e = B.queue[1]
		if e then Widgets:ShowGameTip(self, "spell", e.id, { "BOTTOMLEFT", self, "TOPLEFT", 0, 6 }) end
	end)
	btn:SetScript("OnLeave", function(self)
		self.hover:SetAlpha(0)
		Widgets:HideGameTip(self)
	end)
	layout()
	btn:Hide()
	Hydre.Edit:Register({
		key = "buffs", name = L.BUF_BTN_TITLE, owner = L.BUF_BTN_OWNER, hidden = L.BUF_BTN_WHEN,
		point = "CENTER", w = 290, h = 70, x = -300, y = -120,
		get = function() return btn end,
		settings = function()
			local W = Hydre.Window
			W:Create()
			W.frame:Show()
			W:Select("buffs")
		end,
	})
	Hydre.Edit:Place("buffs")
end

-- Texte « rang 5 · finit dans 1 min » / « absent ».
function B.Why(e)
	local why
	if e.remaining == nil then
		why = L.BUF_MISSING
	else
		why = L.BUF_ENDS:format(Hydre:FormatDuration(math.max(60, e.remaining)))
	end
	return L.BUF_RANK:format(e.rank) .. " · " .. why
end

-- Couleur du liseré de l'icône : la classe du perso ; en mode réduit, celle de qui reçoit le buff.
function B.EdgeColor(e, myClass, compact)
	if compact and e.kind ~= "self" then return e.class ~= "PET" and e.class or "text" end
	return myClass or "text"
end

function B.KindText(kind)
	return (kind == "target" and L.BUF_K_TARGET) or (kind == "self" and L.BUF_K_SELF) or L.BUF_K_GROUP
end

local function paint()
	local e = B.queue[1]
	if not e then return end
	local c = Data:Get(Data:Key()) or {}
	btn.icon:SetItem(B.SpellIcon(e.id), B.EdgeColor(e, c.class, module.db.compact))
	btn.name:SetText(B.SpellName(e.id))
	btn.sub:SetText(B.Why(e))
	btn.sub:SetTextColor(T:RGB(e.remaining and "gold" or "text2"))
	btn.who:SetText("» " .. (e.kind == "self" and L.BUF_YOU or e.name))
	btn.who:SetTextColor(T:RGB(e.kind == "self" and "text" or (e.class ~= "PET" and e.class or "text")))
	btn.kind:SetText(B.KindText(e.kind))
	btn.key:SetText(M:KeyText(module.db.key, true, L))
end

-- Relit tout et pose le bouton (jamais en combat : remis à la sortie du combat).
function B:Update()
	if not (module and module.running) then return end
	local q, units, all = self:Compute()
	self.queue, self.units, self.all = q, units, all
	if Hydre.Buffs.Allies then Hydre.Buffs.Allies:Update(all) end
	if Hydre.Buffs.RefreshPage then Hydre.Buffs.RefreshPage() end
	if InCombatLockdown() then
		dirty = true
		return
	end
	dirty = false
	if not btn then build() end
	layout()
	local e = q[1]
	local d = module.db
	if e and d.show then
		btn:SetAttribute("spell", e.id)
		btn:SetAttribute("unit", e.unit)
		paint()
		btn:Show()
	else
		btn:SetAttribute("spell", nil)
		btn:Hide()
	end
end

local queued = false
function B:Request()
	if queued then return end
	queued = true
	Hydre:After(0.3, function()
		queued = false
		B:Update()
	end)
end

-- Touche attachée au bouton (hors combat).
function B:ApplyKey()
	if not btn then build() end
	if InCombatLockdown() then
		Hydre:AfterCombat(function() B:ApplyKey() end)
		return
	end
	_G.ClearOverrideBindings(btn)
	local key = module and module.running and module.db.key
	if key and key ~= "" then _G.SetOverrideBindingClick(btn, true, key, "HydreBuffButton", "LeftButton") end
	if B.queue[1] then btn.key:SetText(M:KeyText(key, true, L)) end
end

function B:Place()
	if btn and not InCombatLockdown() then Hydre.Edit:Place("buffs") end
end

function B:EnterCombat()
	-- PLAYER_REGEN_DISABLED arrive juste avant le verrou du combat : dernière chance de cacher le bouton
	if module.db.combatHide and btn and not InCombatLockdown() then btn:Hide() end
end

function B:LeaveCombat()
	if dirty or module.db.combatHide then self:Update() end
end

function B:Stop()
	if not btn then return end
	local function off()
		_G.ClearOverrideBindings(btn)
		btn:Hide()
	end
	if InCombatLockdown() then Hydre:AfterCombat(off) else off() end
end

-- Toutes les 5 s (effets qui finissent) tant que le module tourne.
local tickToken
function B:Tick()
	local token = {}
	tickToken = token
	local function loop()
		Hydre:After(5, function()
			if tickToken ~= token or not (module and module.running) then return end
			if not InCombatLockdown() then B:Update() end
			loop()
		end)
	end
	loop()
end
