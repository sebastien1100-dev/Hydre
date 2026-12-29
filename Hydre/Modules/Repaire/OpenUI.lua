-- Hydre, module Repaire (Rangement) : objets à ouvrir (docs/maquette-objets-a-ouvrir.png, A, validée le 29/12/2026 ;
-- 0.7.181). Un seul bouton à l'écran montre le prochain objet des sacs que le jeu dit « à ouvrir » (palourdes, sacs,
-- coffres...) et son nombre ; un clic en ouvre un. Ouvrir tout seul est impossible (le jeu réserve l'usage d'un objet
-- des sacs à un clic du joueur) : bouton protégé, macro « /use sac case », jamais touché en combat (caché juste avant).
-- Clic droit : l'objet n'est plus proposé (liste dans les réglages de Rangement). Placé dans le mode édition.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local InCombatLockdown = _G.InCombatLockdown

local R = Hydre.Repaire
local UI = {}
R.OpenUI = UI

local SIZE = 48
local PAD = 4
local EXAMPLE = 5523 -- Petite palourde couverte de bernacles : exemple du mode test

local module, btn
local list = {}      -- objets à ouvrir, dans l'ordre des sacs : { id, bag, slot, count, name, icon, quality }
local testing, dirty = false, false

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

function UI:SetModule(m)
	module = m
end

local function on()
	return module and module.running and module.db.openShow ~= false
end

---------------------------------------------------------------------------
-- Lecture des sacs
---------------------------------------------------------------------------
-- Coffre fermé à clé : son infobulle le dit (texte « Verrouillé » du jeu) ; il n'est proposé qu'une fois crocheté.
local function locked(bag, slot)
	local TI = _G.C_TooltipInfo
	local okT, data = call(TI and TI.GetBagItem, bag, slot)
	if not (okT and type(data) == "table" and type(data.lines) == "table") then return false end
	local word = _G.LOCKED
	if type(word) ~= "string" then return false end
	for _, ln in ipairs(data.lines) do
		local t = safe(ln.leftText)
		if type(t) == "string" and t == word then return true end
	end
	return false
end

-- Objets à ouvrir des sacs, regroupés par objet (le premier emplacement trouvé sert au clic), ignorés retirés.
function UI:Read()
	local C = _G.C_Container
	local out, byId = {}, {}
	local ignore = module and module.db.openIgnore or {}
	for bag = 0, (_G.NUM_BAG_SLOTS or 4) do
		local okN, n = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okN and safe(n) or 0) do
			local okI, raw = call(C.GetContainerItemInfo, bag, slot)
			local info = okI and type(raw) == "table" and raw or {} --[[@as table]]
			local id = safe(info.itemID)
			if id and safe(info.hasLoot) and not ignore[id] then
				local e = byId[id]
				if e then
					e.count = e.count + (safe(info.stackCount) or 1)
				elseif not locked(bag, slot) then
					e = { id = id, bag = bag, slot = slot, count = safe(info.stackCount) or 1,
						name = safe(info.itemName), icon = safe(info.iconFileID), quality = safe(info.quality) }
					byId[id] = e
					out[#out + 1] = e
				end
			end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Bouton
---------------------------------------------------------------------------
local function itemName(e)
	if e.name then return e.name end
	local ok, n = call(_G.C_Item and _G.C_Item.GetItemNameByID, e.id)
	return ok and safe(n) or "?"
end

local function showTip(self)
	local e = testing and { id = EXAMPLE, count = 7, quality = 1 } or list[1]
	if not e then return end
	local rows = {
		{ L.REP_OPEN_CLICK, L.REP_OPEN_CLICK_DO },
		{ L.REP_OPEN_RCLICK, L.REP_OPEN_RCLICK_DO },
	}
	if #list > 1 and not testing then
		rows[#rows + 1] = { false }
		for i = 2, math.min(#list, 8) do
			local o = list[i]
			rows[#rows + 1] = { i == 2 and L.REP_OPEN_THEN or nil, itemName(o), "q" .. (o.quality or 1),
				right = "x " .. o.count }
		end
	end
	Widgets:ShowDetail(self, {
		title = itemName(e), titleColor = "q" .. (e.quality or 1),
		subtitle = L.REP_OPEN_IN_BAGS:format(e.count),
		rows = rows,
		anchor = { "BOTTOMLEFT", self, "TOPLEFT", 0, 6 },
	})
end

local function paint(e, more)
	local icon = e.icon
	if not icon then
		local ok, i = call(_G.C_Item and _G.C_Item.GetItemIconByID, e.id)
		icon = ok and safe(i) or nil
	end
	btn.icon:SetItem(icon)
	btn.count:SetText(e.count > 1 and e.count or "")
	btn.name:SetText(itemName(e))
	btn.name:SetTextColor(T:RGB("q" .. (e.quality or 1)))
	btn.more:SetText(more > 0 and (more == 1 and L.REP_OPEN_MORE1 or L.REP_OPEN_MORE:format(more)) or "")
end

local function build()
	btn = CreateFrame("Button", "HydreOpenButton", _G.UIParent, "SecureActionButtonTemplate")
	btn:SetFrameStrata("MEDIUM")
	btn:SetClampedToScreen(true)
	btn:SetSize(SIZE + PAD * 2, SIZE + PAD * 2)
	btn:RegisterForClicks("AnyUp", "AnyDown")
	btn:SetAttribute("type", "macro")
	btn:SetAttribute("type2", "") -- clic droit : rien d'autre que « ne plus proposer » (PostClick)
	btn.icon = Widgets:GrungeIcon(btn, SIZE)
	btn.icon:SetPoint("CENTER")
	btn.count = Widgets:Text(btn.icon, "text", "text")
	btn.count:SetPoint("BOTTOMRIGHT", btn.icon, "BOTTOMRIGHT", -3, 3)
	btn.name = Widgets:Text(btn, "small", "text")
	btn.name:SetPoint("TOP", btn, "BOTTOM", 0, -4)
	btn.more = Widgets:Text(btn, "small", "text3")
	btn.more:SetPoint("TOP", btn.name, "BOTTOM", 0, -2)
	btn.hover = btn:CreateTexture(nil, "ARTWORK")
	btn.hover:SetAllPoints(btn.icon)
	btn.hover:SetColorTexture(1, 1, 1)
	btn.hover:SetAlpha(0)
	btn:SetScript("OnEnter", function(self)
		self.hover:SetAlpha(0.06)
		showTip(self)
	end)
	btn:SetScript("OnLeave", function(self)
		self.hover:SetAlpha(0)
		Widgets:HideDetail(self)
	end)
	btn:HookScript("PostClick", function(self, mouse)
		if testing then return end
		local e = list[1]
		if mouse == "RightButton" and e and module then
			module.db.openIgnore = module.db.openIgnore or {}
			module.db.openIgnore[e.id] = true
			Hydre:Print(L.REP_OPEN_IGNORED_MSG:format(itemName(e)))
			if R.Refresh then R.Refresh() end
		end
		Widgets:HideDetail(self)
		Hydre:After(0.3, function() UI:Update() end)
	end)
	btn:Hide()
	Hydre.Edit:Register({
		key = "open", name = L.REP_OPEN_TITLE, owner = L.REP_EDIT_OWNER, hidden = L.REP_OPEN_WHEN,
		point = "CENTER", w = SIZE + PAD * 2, h = SIZE + PAD * 2, x = 300, y = -120,
		get = function() return btn end,
		settings = function()
			local W = Hydre.Window
			W:Create()
			W.frame:Show()
			W:Select("repaire")
		end,
		test = function(t) UI:Test(t) end,
	})
	Hydre.Edit:Place("open")
end

-- Relit les sacs et pose le bouton (jamais en combat : remis à la sortie du combat).
function UI:Update()
	if testing then return end
	if InCombatLockdown() then
		dirty = true
		return
	end
	dirty = false
	if not on() then
		list = {}
		if btn then
			btn:SetAttribute("macrotext", nil)
			btn:Hide()
		end
		return
	end
	list = self:Read()
	local e = list[1]
	if not e then
		if btn then
			btn:SetAttribute("macrotext", nil)
			btn:Hide()
		end
		return
	end
	if not btn then build() end
	btn:SetAttribute("type", "macro")
	btn:SetAttribute("macrotext", ("/use %d %d"):format(e.bag, e.slot))
	paint(e, #list - 1)
	btn:Show()
end

-- Juste avant le combat (PLAYER_REGEN_DISABLED, le jeu permet encore de toucher au bouton) : caché, macro vidée.
function UI:CombatStart()
	if not btn or InCombatLockdown() then return end
	btn:SetAttribute("macrotext", nil)
	btn:Hide()
	dirty = true
end

function UI:CombatEnd()
	if dirty or (btn and not btn:IsShown()) then self:Update() end
end

-- Mode test du mode édition : un exemple (palourde), rien à ouvrir.
function UI:Test(t)
	if InCombatLockdown() then return end
	testing = t and true or false
	if not btn then build() end
	if testing then
		btn:SetAttribute("macrotext", nil)
		paint({ id = EXAMPLE, count = 7, quality = 1 }, 2)
		btn:Show()
	else
		self:Update()
	end
end

function UI:Stop()
	list = {}
	testing = false
	if btn and not InCombatLockdown() then
		btn:SetAttribute("macrotext", nil)
		btn:Hide()
	end
end

-- Objets ignorés (réglages) : nombre, et tout remettre.
function UI:IgnoredCount()
	local n = 0
	for _ in pairs(module and module.db.openIgnore or {}) do n = n + 1 end
	return n
end

function UI:ClearIgnored()
	if not module then return end
	module.db.openIgnore = {}
	self:Update()
end
