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
-- Joueurs croisés que le jeu a refusé de buffer juste après un clic (hors de vue, sort plus puissant déjà là...) :
-- [nom] = moment ; passés 2 min, le bouton va au suivant (comme WarbandKeeper).
local refused = {}
local REFUSED_FOR = 120
local lastClick -- { name, at } : dernier clic sur un joueur croisé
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

local function flag(fn, unit)
	local ok, v = call(fn, unit)
	return ok and readable(v) == true
end

-- Joueurs croisés (0.7.53) : dehors et en donjon (demande du joueur), hors ville et auberge, pas à cheval ni en vol
-- (le sort te ferait descendre), pas mort ; jamais un joueur en combat, ni un joueur JcJ quand tu ne l'es pas (le
-- buffer te passerait en JcJ).
function B.AroundAllowed()
	local okR, resting = call(_G.IsResting)
	if okR and readable(resting) == true then return false end
	local okM, mounted = call(_G.IsMounted)
	if okM and readable(mounted) == true then return false end
	if flag(_G.UnitOnTaxi, "player") or flag(_G.UnitIsDeadOrGhost, "player") then return false end
	return true
end

local function strangerOk(unit, mePvp)
	if not (_G.UnitIsPlayer(unit) and usable(unit)) then return false end
	if flag(_G.UnitAffectingCombat, unit) then return false end
	if not mePvp and flag(_G.UnitIsPVP, unit) then return false end
	return true
end

-- Unités dans l'ordre voulu (cible, toi, groupe ; ou toi d'abord ; puis les joueurs croisés), sans doublons.
-- pets : familiers aussi (paladin). around : joueurs croisés, pris sur les barres de nom (nameplate1 à 40).
function B:Units(targetFirst, pets, around)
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
	if around and B.AroundAllowed() then
		local mePvp = flag(_G.UnitIsPVP, "player")
		local now = _G.GetTime()
		for i = 1, 40 do
			local unit = "nameplate" .. i
			if _G.UnitExists(unit) and strangerOk(unit, mePvp) then
				local n = #list
				add(unit, "around")
				local u = list[#list]
				if #list > n and (u.name == "?" or (refused[u.name] and now - refused[u.name] < REFUSED_FOR)) then
					list[#list] = nil -- sans nom lisible, on ne peut pas le cibler ; ou refusé par le jeu à l'instant
				end
			end
		end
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
	local units = self:Units(d.targetFirst, class == "PALADIN", d.around)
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
	-- joueur croisé : le jeu ignore /cast vers une barre de nom ; la macro du bouton le cible par son nom, lance le
	-- sort sur la cible, puis remet la cible d'avant (M:AroundMacro)
	-- souris : le bouton protégé agit à l'appui ou au relâché selon le réglage du jeu ; sous la souris, au relâché
	-- seulement (une seule action) ; la touche suit de nouveau le réglage du jeu ensuite (repris de WarbandKeeper)
	btn:HookScript("OnEnter", function(self)
		if not InCombatLockdown() then self:SetAttribute("useOnKeyDown", false) end
	end)
	btn:HookScript("OnLeave", function(self)
		if not InCombatLockdown() then self:SetAttribute("useOnKeyDown", nil) end
	end)
	btn:HookScript("PostClick", function()
		local e = B.queue[1]
		lastClick = e and e.kind == "around" and e.name and { name = e.name, at = _G.GetTime() } or nil
		Hydre:After(0.4, function() B:Request() end)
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
	return (kind == "target" and L.BUF_K_TARGET) or (kind == "self" and L.BUF_K_SELF)
		or (kind == "around" and L.BUF_K_AROUND) or L.BUF_K_GROUP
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
		if e.kind == "around" then
			btn:SetAttribute("type", "macro")
			btn:SetAttribute("macrotext", M:AroundMacro(e.name, B.SpellName(e.id), _G.UnitExists("target")))
		else
			btn:SetAttribute("type", "spell")
			btn:SetAttribute("macrotext", nil)
		end
		btn:SetAttribute("spell", e.id)
		btn:SetAttribute("unit", e.unit)
		paint()
		btn:Show()
	else
		-- rien à buffer : macro vidée aussi, sinon la touche (qui clique le bouton même caché) rejouerait la dernière
		btn:SetAttribute("type", "spell")
		btn:SetAttribute("macrotext", nil)
		btn:SetAttribute("spell", nil)
		btn:Hide()
	end
end

-- Erreurs qui viennent de toi, pas du joueur visé (sort pas prêt, mana, en mouvement...) : le même joueur est
-- proposé de nouveau au lieu d'être écarté.
local SELF_ERRORS = {
	"SPELL_FAILED_NOT_READY", "ERR_SPELL_COOLDOWN", "ERR_ABILITY_COOLDOWN", "SPELL_FAILED_SPELL_IN_PROGRESS",
	"ERR_SPELL_IN_PROGRESS", "SPELL_FAILED_NO_POWER", "ERR_OUT_OF_MANA", "SPELL_FAILED_MOVING",
	"SPELL_FAILED_INTERRUPTED", "SPELL_FAILED_STUNNED", "SPELL_FAILED_SILENCED", "SPELL_FAILED_PACIFIED",
	"SPELL_FAILED_NOT_MOUNTED", "SPELL_FAILED_NOT_SHAPESHIFT", "SPELL_FAILED_REAGENTS", "ERR_NOT_WHILE_MOVING",
	"SPELL_FAILED_AFFECTING_COMBAT", "SPELL_FAILED_CASTER_DEAD", "ERR_USE_LOCKED",
}
local function selfError(msg)
	if type(msg) ~= "string" then return false end
	for _, k in ipairs(SELF_ERRORS) do
		if _G[k] == msg then return true end
	end
	return false
end

-- Refus du jeu juste après un clic sur un joueur croisé : écarté 2 min. La décision attend 0,15 s : le message
-- d'erreur et l'échec du sort arrivent ensemble, dans un ordre quelconque ; une erreur qui vient de toi l'annule.
function B:CastRefused(msg)
	local c = lastClick
	if not (c and _G.GetTime() - c.at < 1.5 and not c.done) then return end
	if selfError(msg) then c.mine = true end
	if c.pending then return end
	c.pending = true
	Hydre:After(0.15, function()
		c.pending = nil
		if c.mine or c.done then return end
		c.done = true
		refused[c.name] = _G.GetTime()
		B:Request()
	end)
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
	-- PLAYER_REGEN_DISABLED arrive juste avant le verrou du combat : dernière chance de cacher le bouton, et de vider
	-- la macro d'un joueur croisé (sinon la touche changerait ta cible en plein combat)
	if not btn or InCombatLockdown() then return end
	if btn:GetAttribute("type") == "macro" then btn:SetAttribute("macrotext", nil) end
	if module.db.combatHide then btn:Hide() end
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

-- Toutes les 5 s (effets qui finissent) tant que le module tourne ; chaque seconde avec les joueurs croisés (ils
-- entrent et sortent de portée sans que le jeu le dise).
local tickToken
function B:Tick()
	local token = {}
	tickToken = token
	local function loop()
		local every = (module and module.db.around and B.AroundAllowed()) and 1 or 5
		Hydre:After(every, function()
			if tickToken ~= token or not (module and module.running) then return end
			if not InCombatLockdown() then B:Update() end
			loop()
		end)
	end
	loop()
end
