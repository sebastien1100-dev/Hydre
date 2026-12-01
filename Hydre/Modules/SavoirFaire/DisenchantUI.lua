-- Hydre, module Savoir-faire : panneau « désenchanter » (4.6), collé à GAUCHE des sacs (fenêtre du jeu jamais
-- modifiée). Maquette validée : docs/maquette-desenchanter.png. Enchanteur : bouton « Désenchanter » par un bouton
-- protégé du jeu (macro « /cast Désenchanter » puis « /use sac case », essai 0.4.34 réussi), un clic par objet,
-- jamais créé, déplacé, montré ou caché en combat. Pas enchanteur : la même liste, sans bouton, et à quel perso du
-- compte envoyer les objets, sous la forme d'une seule ligne discrète sous les sacs (« 5 objets à envoyer à ... »),
-- qu'on déplie d'un clic (choix du joueur, 01/12/2026). Clic droit sur un objet : « à garder » (plus jamais proposé ; clic droit à nouveau :
-- rendu). Bleu et violet : un premier clic pour confirmer.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local P = Hydre.SavoirFaire
local DE = P.Disenchant

local UI = {}
P.DisenchantUI = UI

local W, ROW = 380, 44
local module, panel, secure, securePending, bar
local expanded = false -- pas enchanteur : panneau déplié (sinon la ligne discrète)
local confirmed = {} -- [« sac:case:objet »] = true : bleu ou violet confirmé
local pendingDE     -- objet en cours de désenchantement (pour le relevé du butin)

function UI:SetModule(m) module = m end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function inCombat() return _G.InCombatLockdown and _G.InCombatLockdown() end

local function itemName(id)
	local name = Hydre.db.itemNames and Hydre.db.itemNames[id]
	if name then return name end
	local ok, n = call(_G.C_Item and _G.C_Item.GetItemNameByID, id)
	n = ok and safe(n)
	return type(n) == "string" and n or "?"
end

-- Fenêtres de sacs connues, dans l'ordre : EllesmereUI (relevé par /hydre cadre, 0.4.38), puis celles du jeu.
local BAG_FRAMES = { "EUI_MainBagFrame", "ContainerFrameCombinedBags", "ContainerFrame1" }

-- Avec EllesmereUI, la fenêtre de sacs du jeu reste « affichée » en coulisses : seule la sienne compte alors.
local function bagFrame()
	local eui = _G.EUI_MainBagFrame
	if eui and eui.IsShown then return eui:IsShown() and eui or nil end
	for _, name in ipairs(BAG_FRAMES) do
		local f = _G[name]
		if f and f.IsShown and f:IsShown() then return f end
	end
end

-- Objets des sacs : armes et armures vertes, bleues, violettes.
local function readBags()
	local C, CI = _G.C_Container, _G.C_Item
	local out = {}
	for bag = 0, 4 do
		local okS, slots = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okS and safe(slots) or 0) do
			local okI, raw = call(C.GetContainerItemInfo, bag, slot)
			local info = okI and type(raw) == "table" and raw or {} --[[@as table]]
			local id = safe(info.itemID)
			local q = id and safe(info.quality)
			if id and q and q >= 2 and q <= 4 then
				local okT, _, _, _, _, _, classID = call(CI and CI.GetItemInfoInstant, id)
				if okT and (classID == 2 or classID == 4) then
					local link = safe(info.hyperlink)
					local okL, ilvl = call(CI and CI.GetDetailedItemLevelInfo, link or id)
					local okP, _, _, _, _, _, _, _, _, _, _, sell = call(CI and CI.GetItemInfo, id)
					out[#out + 1] = { bag = bag, slot = slot, id = id, link = link, quality = q,
						ilvl = okL and safe(ilvl) or 1, weapon = classID == 2, price = okP and safe(sell) or 0 }
				end
			end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Bouton protégé par-dessus « Désenchanter »
---------------------------------------------------------------------------
local function placeSecure(macro)
	if inCombat() then
		securePending = true
		return
	end
	securePending = false
	if not macro or not (panel and panel:IsShown()) then
		if secure then secure:Hide() end
		return
	end
	if not secure then
		secure = CreateFrame("Button", "HydreDisenchantButton", _G.UIParent, "SecureActionButtonTemplate")
		secure:SetFrameStrata("DIALOG")
		secure:RegisterForClicks("AnyUp", "AnyDown")
		secure:SetAttribute("type", "macro")
		secure:SetScript("OnEnter", function()
			panel.btn.hover:SetAlpha(0.08)
			Widgets:ShowTooltip(secure, L.SF_DE_BTN_TITLE, L.SF_DE_BTN_TIP)
		end)
		secure:SetScript("OnLeave", function()
			panel.btn.hover:SetAlpha(0)
			Widgets:HideTooltip(secure)
		end)
		-- objet lancé, et quand : seul un butin dans les 6 secondes compte (un sort raté ne laisse rien en attente)
		secure:HookScript("PostClick", function() pendingDE = panel.next and { it = panel.next, at = _G.GetTime() } end)
	end
	local b = panel.btn
	local l, bottom, w, h = b:GetRect()
	if not l then
		secure:Hide()
		return
	end
	local k = b:GetEffectiveScale() / _G.UIParent:GetEffectiveScale()
	secure:ClearAllPoints()
	secure:SetPoint("BOTTOMLEFT", _G.UIParent, "BOTTOMLEFT", l * k, bottom * k)
	secure:SetSize(w * k, h * k)
	secure:SetAttribute("macrotext", macro)
	secure:Show()
end

---------------------------------------------------------------------------
-- Panneau
---------------------------------------------------------------------------
local function row(i)
	local r = panel.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, panel.list)
	r:SetHeight(ROW)
	r:RegisterForClicks("RightButtonUp")
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -7, 3)
	r.hover:SetPoint("BOTTOMRIGHT", 7, -1)
	r.hover:SetColorTexture(T:RGB("tile"))
	r.icon = Widgets:ClassIcon(r, 18)
	r.icon:SetPoint("TOPLEFT", 0, -2)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 26, -2)
	r.name:SetWidth(W - 28 - 26 - 90)
	r.price = Widgets:Text(r, "small", "text2")
	r.price:SetPoint("TOPRIGHT", 0, -3)
	r.lvl = Widgets:Text(r, "small", "text3")
	r.lvl:SetPoint("TOPLEFT", 26, -21)
	r.res = Widgets:Text(r, "small", "text2")
	r.res:SetPoint("TOPLEFT", 90, -21)
	r.res:SetWidth(W - 28 - 90)
	r:SetScript("OnClick", function(self)
		if not self.it then return end
		module.db.deKeep[self.it.id] = not module.db.deKeep[self.it.id] or nil
		UI:Refresh()
	end)
	r:SetScript("OnEnter", function(self)
		if self.it then
			Widgets:ShowGameTip(self, "item", self.it.id, { "TOPRIGHT", panel, "TOPLEFT", -6, 0 },
				{ { self.it.kept and L.SF_DE_KEPT_TIP or L.SF_DE_KEEP_TIP, "text2" } })
		end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	panel.rows[i] = r
	return r
end

local function build()
	panel = CreateFrame("Frame", "HydreDisenchantPanel", _G.UIParent)
	panel:SetSize(W, 520)
	panel:SetFrameStrata("HIGH")
	panel:SetClampedToScreen(true)
	-- déplaçable par le haut du panneau ; la place est gardée (sinon : à gauche des sacs)
	panel:SetMovable(true)
	panel:EnableMouse(true)
	panel:RegisterForDrag("LeftButton")
	panel:SetScript("OnDragStart", function(self) self:StartMoving() end)
	panel:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local x, y = self:GetLeft(), self:GetTop()
		if x and y then module.db.dePos = { x = x, y = y } end
	end)
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(panel, "edge")
	local logo = panel:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(T.tex.logo32)
	logo:SetSize(20, 20)
	logo:SetPoint("TOPLEFT", 14, -13)
	local title = Widgets:Label(panel, L.SF_DE_TITLE)
	title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
	panel.who = Widgets:Text(panel, "text", "text")
	panel.who:SetPoint("TOPLEFT", 14, -46)
	panel.skill = Widgets:Text(panel, "small", "text2")
	panel.skill:SetPoint("TOPRIGHT", -14, -47)
	panel.fold = CreateFrame("Button", nil, panel)
	panel.fold.text = Widgets:Text(panel.fold, "small", "accent", L.SF_DE_FOLD)
	panel.fold.text:SetPoint("RIGHT")
	panel.fold:SetSize(math.ceil(panel.fold.text:GetStringWidth()) + 4, 16)
	panel.fold:SetPoint("TOPRIGHT", -14, -14)
	panel.fold:SetScript("OnClick", function()
		expanded = false
		UI:Show()
	end)
	panel.fold:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("white")) end)
	panel.fold:SetScript("OnLeave", function(self) self.text:SetTextColor(T:RGB("accent")) end)
	local l1 = Widgets:Line(panel, "line")
	l1:SetPoint("TOPLEFT", 14, -66)
	l1:SetPoint("TOPRIGHT", -14, -66)
	panel.label = Widgets:Label(panel, "")
	panel.label:SetPoint("TOPLEFT", 14, -86)
	local l2 = Widgets:Line(panel, "line")
	l2:SetPoint("TOPLEFT", 14, -100)
	l2:SetPoint("TOPRIGHT", -14, -100)
	panel.list = CreateFrame("Frame", nil, panel)
	panel.list:SetPoint("TOPLEFT", 14, -110)
	panel.list:SetPoint("TOPRIGHT", -14, -110)
	panel.list:SetHeight(ROW * 5)
	panel.list:EnableMouseWheel(true)
	panel.list:SetScript("OnMouseWheel", function(_, delta)
		panel.offset = math.max(0, (panel.offset or 0) - delta)
		UI:Refresh()
	end)
	panel.rows, panel.offset = {}, 0
	panel.more = Widgets:Text(panel, "small", "text3")
	panel.more:SetPoint("TOPLEFT", panel.list, "BOTTOMLEFT", 0, -2)
	panel.none = Widgets:Text(panel.list, "small", "text3")
	panel.none:SetPoint("TOPLEFT", 0, -6)
	panel.none:SetWidth(W - 28)
	panel.none:SetWordWrap(true)
	panel.totalLabel = Widgets:Label(panel, L.SF_DE_TOTAL)
	panel.totalLabel:SetPoint("TOPLEFT", panel.list, "BOTTOMLEFT", 0, -26)
	local l3 = Widgets:Line(panel, "line")
	l3:SetPoint("TOPLEFT", panel.totalLabel, "BOTTOMLEFT", 0, -5)
	l3:SetPoint("RIGHT", panel, "RIGHT", -14, 0)
	panel.total = Widgets:Text(panel, "small", "text2")
	panel.total:SetPoint("TOPLEFT", panel.totalLabel, "BOTTOMLEFT", 0, -14)
	panel.total:SetWidth(W - 28)
	panel.total:SetWordWrap(true)
	panel.total:SetJustifyH("LEFT")
	panel.btn = Widgets:Button(panel, L.SF_DE_BTN_TITLE, true)
	panel.btn:SetHeight(28)
	panel.btn:SetPoint("BOTTOMLEFT", 14, 44)
	panel.btn:SetPoint("BOTTOMRIGHT", -14, 44)
	-- clic sur notre bouton (le bouton protégé n'est pas posé) : confirmer un bleu ou un violet
	panel.btn:SetScript("OnClick", function()
		local it = panel.next
		if it and it.quality >= 3 and not panel.btn.why then
			confirmed[("%d:%d:%d"):format(it.bag, it.slot, it.id)] = true
			UI:Refresh()
		end
	end)
	panel.btn:SetScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, L.SF_DE_BTN_TITLE, self.why or L.SF_DE_CONFIRM_TIP)
	end)
	panel.btn:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	panel.sendTo = Widgets:Text(panel, "small", "text2")
	panel.sendTo:SetPoint("BOTTOMLEFT", 14, 52)
	panel.sendTo:SetWidth(W - 28)
	panel.sendTo:SetWordWrap(true)
	panel.sendTo:SetJustifyH("LEFT")
	local rl = Widgets:Text(panel, "small", "text2", L.SF_DE_RARE)
	rl:SetPoint("BOTTOMLEFT", 14, 16)
	panel.rare = Widgets:Switch(panel, function(checked)
		module.db.deRare = checked
		UI:Refresh()
	end)
	panel.rare:SetPoint("BOTTOMRIGHT", -14, 12)
end

-- Pas enchanteur : une ligne sous les sacs ; clic : le panneau complet (« replier » le referme).
local function buildBar()
	bar = CreateFrame("Button", "HydreDisenchantBar", _G.UIParent)
	bar:SetHeight(26)
	bar:SetFrameStrata("HIGH")
	bar:SetClampedToScreen(true)
	local bg = bar:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(bar, "edge")
	local logo = bar:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(T.tex.logo32)
	logo:SetSize(14, 14)
	logo:SetPoint("LEFT", 8, 0)
	bar.text = Widgets:Text(bar, "small", "text2")
	bar.text:SetPoint("LEFT", 28, 0)
	bar.more = Widgets:Text(bar, "small", "accent", L.SF_DE_OPEN)
	bar.more:SetPoint("RIGHT", -10, 0)
	bar:SetScript("OnClick", function()
		expanded = true
		UI:Show()
	end)
	bar:SetScript("OnEnter", function(self) self.more:SetTextColor(T:RGB("white")) end)
	bar:SetScript("OnLeave", function(self) self.more:SetTextColor(T:RGB("accent")) end)
end

-- Nombre d'objets à désenchanter et meilleur enchanteur du compte (pour la ligne discrète).
local function summary()
	local c, key = Data:Current(), Data:Key()
	local list = DE:List(readBags(), nil, module.db.deKeep, module.db.deRare)
	local n = 0
	for _, it in ipairs(list) do
		if not it.kept then n = n + 1 end
	end
	return n, DE:BestEnchanter(Hydre.db.chars, L.SF_ENCHANTING, key), c
end

local function isEnchanter()
	local c = Data:Current()
	return c and c.professions and c.professions[L.SF_ENCHANTING] ~= nil
end

function UI:Show()
	if not module then return end
	local f = bagFrame()
	if not f then return self:Hide() end
	if not isEnchanter() and not expanded then
		if panel then panel:Hide() end
		placeSecure(nil)
		local n, best = summary()
		if n == 0 then
			if bar then bar:Hide() end
			return
		end
		if not bar then buildBar() end
		bar.text:SetText(best and L.SF_DE_BAR:format(n, Data:DisplayName(best.c)) or L.SF_DE_BAR_NONE:format(n))
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -6)
		bar:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -6)
		bar:Show()
		Widgets:Follow(bar, bagFrame, function() UI:Hide() end)
		Hydre:After(0.3, function() if bar:IsShown() then Widgets:Redraw(bar) end end)
		return
	end
	if bar then bar:Hide() end
	if not panel then build() end
	panel:ClearAllPoints()
	-- 0.4.39 : le panneau se colle aux sacs d'EllesmereUI ; une place choisie avant (sacs pas reconnus) est oubliée
	if not module.db.deEUI then
		module.db.deEUI, module.db.dePos = true, nil
	end
	local pos = module.db.dePos
	if pos then
		panel:SetPoint("TOPLEFT", _G.UIParent, "BOTTOMLEFT", pos.x, pos.y)
	else
		panel:SetPoint("TOPRIGHT", f, "TOPLEFT", -8, 0)
	end
	panel:Show()
	Widgets:Follow(panel, bagFrame, function() UI:Hide() end)
	self:Refresh()
	-- au premier affichage, le jeu n'affiche pas toujours les textes posés tout de suite : on les repose
	Hydre:After(0.3, function() if panel:IsShown() then Widgets:Redraw(panel) end end)
end

function UI:Hide()
	if panel then panel:Hide() end
	if bar then bar:Hide() end
	expanded = false
	placeSecure(nil)
end

-- reset : vider les textes avant de les reposer (le jeu ne redessine pas un texte inchangé)
function UI:Refresh(reset)
	if not (panel and panel:IsShown()) then return end
	if reset then
		for _, fs in ipairs({ panel.who, panel.skill, panel.label, panel.more, panel.total, panel.sendTo }) do
			fs:SetText("")
		end
		for _, rw in ipairs(panel.rows) do
			for _, fs in ipairs({ rw.name, rw.price, rw.lvl, rw.res }) do fs:SetText("") end
		end
	end
	local db = module.db
	local key, c = Data:Key(), Data:Current()
	if not c then return end
	local profName = L.SF_ENCHANTING
	local p = c.professions and c.professions[profName]
	local skill = p and p.rank or nil
	panel.who:SetText(Data:DisplayName(c))
	panel.who:SetTextColor(T:RGB(c.class or "text"))
	panel.skill:SetText(skill and L.SF_DE_SKILL:format(profName, skill) or L.SF_DE_NOT_ENCHANTER)
	panel.fold:SetShown(skill == nil)
	local list, total = DE:List(readBags(), skill, db.deKeep, db.deRare)
	local count = 0
	for _, it in ipairs(list) do
		if not it.kept then count = count + 1 end
	end
	panel.label:SetText(T:SmallCaps(L.SF_DE_IN_BAGS:format(count)))
	-- liste (5 lignes, molette)
	for _, r in ipairs(panel.rows) do r:Hide() end
	panel.offset = math.max(0, math.min(panel.offset or 0, #list - 5))
	local nextIt
	for _, it in ipairs(list) do
		if not it.kept and it.ok then
			nextIt = it
			break
		end
	end
	panel.next = nextIt
	for i = 1, math.min(5, #list - panel.offset) do
		local it = list[panel.offset + i]
		local r = row(i)
		r.it = it
		local q = "q" .. it.quality
		local dim = it.kept or (skill ~= nil and not it.ok)
		r.hover:SetShown(it == nextIt)
		local okIc, icon = call(_G.C_Item and _G.C_Item.GetItemIconByID, it.id)
		r.icon:SetItem(okIc and safe(icon) or nil, dim and "line2" or q)
		r.name:SetText(itemName(it.id))
		r.name:SetTextColor(T:RGB(dim and "text3" or q))
		r.price:SetText(it.price > 0 and Hydre:FormatMoney(it.price) or "")
		r.lvl:SetText(L.SF_DE_ILVL:format(it.ilvl))
		if it.kept then
			r.res:SetText(L.SF_DE_KEPT)
		elseif skill ~= nil and not it.ok then
			r.res:SetText(L.SF_DE_REQ:format(it.req))
		else
			local res = it.res
			r.res:SetText(L.SF_DE_RES:format(itemName(res.id), res.min == res.max and tostring(res.min)
				or (res.min .. "-" .. res.max)))
		end
		r.res:SetTextColor(T:RGB(dim and "text3" or "text2"))
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -((i - 1) * ROW))
		r:SetPoint("TOPRIGHT", 0, -((i - 1) * ROW))
		r:Show()
	end
	local hidden = #list - panel.offset - 5
	panel.more:SetText(hidden > 0 and L.SF_DE_MORE:format(hidden) or "")
	panel.none:SetShown(#list == 0)
	panel.none:SetText(L.SF_DE_NONE)
	-- total probable
	local parts = {}
	for id, n in pairs(total) do parts[#parts + 1] = { id = id, n = n } end
	table.sort(parts, function(a, b) return a.n > b.n end)
	local txt = {}
	for _, x in ipairs(parts) do txt[#txt + 1] = ("%s ×%d"):format(itemName(x.id), math.floor(x.n + 0.5)) end
	panel.total:SetText(#txt > 0 and table.concat(txt, " · ") or "")
	panel.rare:SetChecked(db.deRare)
	-- enchanteur : bouton ; sinon : à qui envoyer
	if skill then
		panel.sendTo:Hide()
		panel.btn:Show()
		local why
		if not nextIt then
			why = L.SF_DE_NOTHING
		elseif inCombat() then
			why = L.SF_DE_COMBAT
		end
		local needConfirm = nextIt and nextIt.quality >= 3
			and not confirmed[("%d:%d:%d"):format(nextIt.bag, nextIt.slot, nextIt.id)]
		panel.btn.why = why
		panel.btn.label:SetText(nextIt and (needConfirm and L.SF_DE_CONFIRM or L.SF_DE_BTN):format(itemName(nextIt.id))
			or L.SF_DE_BTN_TITLE)
		panel.btn:SetAlpha(why and 0.4 or 1)
		local okN, spell = call(_G.C_Spell and _G.C_Spell.GetSpellName, DE.SPELL)
		spell = okN and safe(spell)
		local macro = not why and not needConfirm and spell
			and ("/cast %s\n/use %d %d"):format(spell, nextIt.bag, nextIt.slot) or nil
		Hydre:After(0, function() placeSecure(macro) end)
	else
		panel.btn:Hide()
		placeSecure(nil)
		local best = DE:BestEnchanter(Hydre.db.chars, profName, key)
		panel.sendTo:SetText(best and L.SF_DE_SEND:format(T:Wrap(Data:DisplayName(best.c), best.c.class or "text"),
			profName, best.rank) or L.SF_DE_SEND_NONE)
		panel.sendTo:Show()
	end
end

---------------------------------------------------------------------------
-- Évènements (branchés par SavoirFaire.lua)
---------------------------------------------------------------------------
-- Sacs ouverts ou fermés : le jeu crée sa fenêtre des sacs à la première ouverture ; on suit donc aussi ses
-- fonctions d'ouverture (hooksecurefunc : rien n'est remplacé), puis on s'accroche à la fenêtre dès qu'elle existe.
local function bagsMoved()
	_G.C_Timer.After(0.05, function()
		if not (module and module.running) then return end
		UI:HookBags()
		if bagFrame() then UI:Show() else UI:Hide() end
	end)
end

local hooked = false
function UI:HookBags()
	if not hooked then
		hooked = true
		for _, fn in ipairs({ "OpenAllBags", "CloseAllBags", "ToggleAllBags", "OpenBackpack", "CloseBackpack",
			"ToggleBackpack", "OpenBag", "CloseBag", "ToggleBag" }) do
			if type(_G[fn]) == "function" then _G.hooksecurefunc(fn, bagsMoved) end
		end
	end
	for _, name in ipairs(BAG_FRAMES) do
		local f = _G[name]
		if f and not f.hydreDE then
			f.hydreDE = true
			f:HookScript("OnShow", bagsMoved)
			f:HookScript("OnHide", bagsMoved)
		end
	end
end

function UI:CombatEnded()
	if securePending then self:Refresh() end
	if panel and not panel:IsShown() then placeSecure(nil) end
end

-- Butin ouvert juste après un désenchantement : relevé de ce qu'il a donné.
function UI:Loot(items)
	local p = pendingDE
	pendingDE = nil
	local it = p and (_G.GetTime() - p.at) <= 6 and p.it or nil
	if it and next(items) then DE:Record(module.db, it.ilvl, it.quality, it.weapon, items) end
end

function UI:BagsChanged()
	if panel and panel:IsShown() then self:Refresh() end
	if bar and bar:IsShown() then self:Show() end
end

-- Textes reposés à l'image suivante après chaque mise à jour (Widgets:Redraw : sur Forever, un texte tout juste posé
-- ne s'affiche parfois pas).
do
	local refresh = UI.Refresh
	---@diagnostic disable-next-line: duplicate-set-field
	UI.Refresh = function(self, ...)
		refresh(self, ...)
		_G.C_Timer.After(0, function()
			if panel and panel:IsShown() then Widgets:Redraw(panel) end
		end)
	end
end
