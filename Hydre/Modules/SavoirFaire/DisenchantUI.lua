-- Hydre, module Savoir-faire : panneau « désenchanter » (4.6), collé à GAUCHE des sacs (fenêtre du jeu jamais
-- modifiée). Maquette validée : docs/maquette-desenchanter-compact.png (4.6b, 01/12/2026) : petit panneau, montré
-- seulement quand un objet des sacs est désenchantable ; icônes en grille (5 par ligne, 2 lignes, molette), sans nom
-- (l'infobulle le donne, avec les composants espérés) ; interrupteur « bleus et violets » en bas.
-- Enchanteur : bouton « Désenchanter » par un bouton protégé du jeu (macro « /cast Désenchanter » puis « /use sac
-- case », essai 0.4.34 réussi), un clic par objet, jamais créé, déplacé, montré ou caché en combat. Pas enchanteur :
-- une seule ligne discrète sous les sacs (« 5 objets à envoyer à ... »), qu'on déplie d'un clic (choix du joueur,
-- 01/12/2026). Clic sur une icône : la désenchanter au prochain clic ; clic droit : « à garder » (plus jamais
-- proposé ; clic droit à nouveau : rendu). Bleu et violet : un premier clic pour confirmer.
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

local S, GAP, PER, ROWS = 34, 7, 5, 2 -- icônes : taille, écart, par ligne, lignes visibles
local W = PER * S + (PER - 1) * GAP + 28
local module, panel, secure, securePending, bar
local expanded = false -- pas enchanteur : panneau déplié (sinon la ligne discrète)
local confirmed = {} -- [« sac:case:objet »] = true : bleu ou violet confirmé
local pendingDE     -- objet en cours de désenchantement (pour le relevé du butin)
local chosen        -- « sac:case:objet » choisi d'un clic (sinon : le premier faisable)

local function itemKey(it) return ("%d:%d:%d"):format(it.bag, it.slot, it.id) end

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

-- Autres objets désenchantables (ni arme ni armure, comme l'« Effigie en cire rudimentaire » de Forever) : leur
-- infobulle parle du désenchantement. Réponse gardée pour la séance, seulement une fois l'infobulle chargée.
-- Connus d'avance (reconnus même avant que l'infobulle soit chargée) : 247883 Effigie en cire rudimentaire (niv. 10).
local otherDE = { [247883] = true }
local function otherDisenchantable(id)
	if otherDE[id] ~= nil then return otherDE[id] end
	local TI = _G.C_TooltipInfo
	local ok, data = call(TI and TI.GetItemByID, id)
	local lines = ok and type(data) == "table" and data.lines
	if type(lines) ~= "table" or #lines < 2 then
		call(_G.C_Item and _G.C_Item.RequestLoadItemDataByID, id)
		return false
	end
	local word = L.SF_DE_TIP_WORD
	for _, l in ipairs(lines) do
		local txt = safe(l.leftText)
		if type(txt) == "string" and txt:lower():find(word, 1, true) then
			otherDE[id] = true
			return true
		end
	end
	otherDE[id] = false
	return false
end

-- Objets des sacs : armes et armures vertes, bleues, violettes, et les autres objets désenchantables.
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
				if okT and (classID == 2 or classID == 4 or otherDisenchantable(id)) then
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
-- Infobulle d'une icône : celle de l'objet, puis ce que le désenchantement donnera, niveau requis, prix.
local function resText(r)
	return L.SF_DE_RES:format(itemName(r.id), r.min == r.max and tostring(r.min) or (r.min .. "-" .. r.max))
end

local function tipLines(it, skill)
	if it.kept then return { { L.SF_DE_KEPT_TIP, "text2" } } end
	local main, second = DE:Result(it.ilvl, it.quality, it.weapon)
	local lines = {
		{ T:SmallCaps(L.SF_DE_TIP_GIVES), "text2" },
		{ resText(main), "text" },
	}
	if second then lines[#lines + 1] = { L.SF_DE_TIP_OR:format(resText(second)), "text2" } end
	local info = L.SF_DE_TIP_INFO:format(it.ilvl, it.req)
	if it.price > 0 then info = info .. " · " .. Hydre:FormatMoney(it.price) end
	lines[#lines + 1] = { info, (skill ~= nil and not it.ok) and "gold" or "text3" }
	if skill ~= nil then lines[#lines + 1] = { L.SF_DE_PICK_TIP, "text3" } end
	lines[#lines + 1] = { L.SF_DE_KEEP_TIP, "text3" }
	return lines
end

local function cell(i)
	local r = panel.cells[i]
	if r then return r end
	r = CreateFrame("Button", nil, panel.grid)
	r:SetSize(S, S)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r.hl = r:CreateTexture(nil, "BACKGROUND")
	r.hl:SetPoint("TOPLEFT", -3, 3)
	r.hl:SetPoint("BOTTOMRIGHT", 3, -3)
	r.hl:SetColorTexture(T:RGB("line2"))
	r.icon = Widgets:ClassIcon(r, S)
	r.icon:SetPoint("CENTER")
	r:SetScript("OnClick", function(self, button)
		local it = self.it
		if not it then return end
		if button == "RightButton" then
			module.db.deKeep[it.id] = not module.db.deKeep[it.id] or nil
		elseif not it.kept and it.ok then
			chosen = itemKey(it)
		end
		UI:Refresh()
		if self:IsVisible() and self:IsMouseOver() then self:GetScript("OnEnter")(self) end
	end)
	r:SetScript("OnEnter", function(self)
		if self.it then
			Widgets:ShowGameTip(self, "item", self.it.id, { "TOPRIGHT", panel, "TOPLEFT", -6, 0 },
				tipLines(self.it, panel.skillRank))
		end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	panel.cells[i] = r
	return r
end

local function build()
	panel = CreateFrame("Frame", "HydreDisenchantPanel", _G.UIParent)
	panel:SetSize(W, 200)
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
	logo:SetSize(18, 18)
	logo:SetPoint("TOPLEFT", 12, -11)
	panel.title = Widgets:Label(panel, "")
	panel.title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
	panel.skill = Widgets:Text(panel, "small", "text3")
	panel.skill:SetPoint("TOPRIGHT", -12, -15)
	panel.fold = CreateFrame("Button", nil, panel)
	panel.fold.text = Widgets:Text(panel.fold, "small", "accent", L.SF_DE_FOLD)
	panel.fold.text:SetPoint("RIGHT")
	panel.fold:SetSize(math.ceil(panel.fold.text:GetStringWidth()) + 4, 16)
	panel.fold:SetPoint("TOPRIGHT", -12, -12)
	panel.fold:SetScript("OnClick", function()
		expanded = false
		UI:Show()
	end)
	panel.fold:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("white")) end)
	panel.fold:SetScript("OnLeave", function(self) self.text:SetTextColor(T:RGB("accent")) end)
	local l1 = Widgets:Line(panel, "line")
	l1:SetPoint("TOPLEFT", 12, -38)
	l1:SetPoint("TOPRIGHT", -12, -38)
	panel.grid = CreateFrame("Frame", nil, panel)
	panel.grid:SetPoint("TOPLEFT", 14, -50)
	panel.grid:SetSize(W - 28, S)
	panel.grid:EnableMouseWheel(true)
	panel.grid:SetScript("OnMouseWheel", function(_, delta)
		panel.offset = math.max(0, (panel.offset or 0) - delta)
		UI:Refresh()
	end)
	panel.cells, panel.offset = {}, 0
	panel.btn = Widgets:Button(panel, L.SF_DE_BTN_TITLE, true)
	panel.btn:SetHeight(26)
	-- clic sur notre bouton (le bouton protégé n'est pas posé) : confirmer un bleu ou un violet
	panel.btn:SetScript("OnClick", function()
		local it = panel.next
		if it and it.quality >= 3 and not panel.btn.why then
			confirmed[itemKey(it)] = true
			UI:Refresh()
		end
	end)
	panel.btn:SetScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, L.SF_DE_BTN_TITLE, self.why or L.SF_DE_CONFIRM_TIP)
	end)
	panel.btn:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	panel.sendTo = Widgets:Text(panel, "small", "text2")
	panel.sendTo:SetWidth(W - 24)
	panel.sendTo:SetWordWrap(true)
	panel.sendTo:SetJustifyH("LEFT")
	local rl = Widgets:Text(panel, "small", "text2", L.SF_DE_RARE)
	rl:SetPoint("BOTTOMLEFT", 12, 15)
	rl:SetWidth(W - 24 - 46)
	rl:SetJustifyH("LEFT")
	panel.rare = Widgets:Switch(panel, function(checked)
		module.db.deRare = checked
		UI:Refresh()
	end)
	panel.rare:SetPoint("BOTTOMRIGHT", -12, 10)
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
	if not panel:IsShown() then return end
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
		for _, fs in ipairs({ panel.title, panel.skill, panel.sendTo }) do fs:SetText("") end
	end
	local db = module.db
	local key, c = Data:Key(), Data:Current()
	if not c then return end
	local profName = L.SF_ENCHANTING
	local p = c.professions and c.professions[profName]
	local skill = p and p.rank or nil
	panel.skillRank = skill
	local list = DE:List(readBags(), skill, db.deKeep, db.deRare)
	-- objet qui part au prochain clic : celui choisi d'un clic, sinon le premier faisable
	local count, nextIt, first = 0, nil, nil
	for _, it in ipairs(list) do
		if not it.kept and (it.ok or skill == nil) then
			count = count + 1
			first = first or it
			if chosen and itemKey(it) == chosen then nextIt = it end
		end
	end
	nextIt = nextIt or first
	if skill == nil then nextIt = nil end
	panel.next = nextIt
	-- rien à désenchanter : pas de panneau (choix du joueur, 4.6b)
	if count == 0 then
		panel:Hide()
		placeSecure(nil)
		return
	end
	panel.title:SetText(T:SmallCaps(L.SF_DE_HEAD:format(count)))
	panel.skill:SetText(skill and L.SF_DE_SKILL_SHORT:format(skill) or "")
	panel.skill:SetShown(skill ~= nil)
	panel.fold:SetShown(skill == nil)
	-- grille : 5 par ligne, 2 lignes visibles, molette
	local lines = math.ceil(#list / PER)
	panel.offset = math.max(0, math.min(panel.offset or 0, lines - ROWS))
	local shown = math.min(ROWS, lines)
	for _, r in ipairs(panel.cells) do r:Hide() end
	for k = 1, math.min(shown * PER, #list - panel.offset * PER) do
		local it = list[panel.offset * PER + k]
		local r = cell(k)
		r.it = it
		local dim = it.kept or (skill ~= nil and not it.ok)
		local okIc, icon = call(_G.C_Item and _G.C_Item.GetItemIconByID, it.id)
		r.icon:SetItem(okIc and safe(icon) or nil, dim and "line2" or ("q" .. it.quality))
		r.icon:SetAlpha(dim and 0.35 or 1)
		r.hl:SetShown(it == nextIt)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", ((k - 1) % PER) * (S + GAP), -math.floor((k - 1) / PER) * (S + GAP))
		r:Show()
	end
	local gridH = shown * S + (shown - 1) * GAP
	panel.grid:SetHeight(gridH)
	local y = 50 + gridH + 14
	panel.rare:SetChecked(db.deRare)
	-- enchanteur : bouton ; sinon : à qui envoyer
	if skill then
		panel.sendTo:Hide()
		panel.btn:ClearAllPoints()
		panel.btn:SetPoint("TOPLEFT", 12, -y)
		panel.btn:SetPoint("TOPRIGHT", -12, -y)
		panel.btn:Show()
		panel:SetHeight(y + 26 + 52)
		local why
		if not nextIt then
			why = L.SF_DE_NOTHING
		elseif inCombat() then
			why = L.SF_DE_COMBAT
		end
		local needConfirm = nextIt and nextIt.quality >= 3 and not confirmed[itemKey(nextIt)]
		panel.btn.why = why
		panel.btn.label:SetText(needConfirm and L.SF_DE_CONFIRM_SHORT or L.SF_DE_BTN_TITLE)
		panel.btn:SetAlpha(why and 0.4 or 1)
		local okN, spell = call(_G.C_Spell and _G.C_Spell.GetSpellName, DE.SPELL)
		spell = okN and safe(spell)
		local macro
		if nextIt and not why and not needConfirm and spell then
			macro = ("/cast %s\n/use %d %d"):format(spell, nextIt.bag, nextIt.slot)
		end
		Hydre:After(0, function() placeSecure(macro) end)
	else
		panel.btn:Hide()
		placeSecure(nil)
		local best = DE:BestEnchanter(Hydre.db.chars, profName, key)
		panel.sendTo:SetText(best and L.SF_DE_SEND:format(T:Wrap(Data:DisplayName(best.c), best.c.class or "text"),
			profName, best.rank) or L.SF_DE_SEND_NONE)
		panel.sendTo:ClearAllPoints()
		panel.sendTo:SetPoint("TOPLEFT", 12, -y)
		panel.sendTo:Show()
		panel:SetHeight(y + math.ceil(panel.sendTo:GetStringHeight()) + 52)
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

-- Sacs changés : le panneau peut apparaître (un objet désenchantable arrive) ou disparaître (plus rien).
function UI:BagsChanged()
	if bagFrame() then self:Show() end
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
