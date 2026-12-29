-- Hydre, module Savoir-faire : panneau « désenchanter » (4.6), collé à GAUCHE des sacs (fenêtre du jeu jamais
-- modifiée). Maquette validée : docs/maquette-desenchanter-compact.png (4.6b, 01/12/2026) : petit panneau, montré
-- seulement quand un objet des sacs est désenchantable ; icônes en grille (5 par ligne, 2 lignes, molette), sans nom
-- (l'infobulle le donne, avec les composants espérés) ; interrupteur « bleus et violets » en bas.
-- Enchanteur : bouton « Désenchanter » par un bouton protégé du jeu (macro « /cast Désenchanter » puis « /use sac
-- case », essai 0.4.34 réussi), un clic par objet, jamais créé, déplacé, montré ou caché en combat. Pas enchanteur :
-- une seule ligne discrète sous les sacs (« 5 objets à envoyer à ... »), qu'on déplie d'un clic (choix du joueur,
-- 01/12/2026). Clic sur une icône : la désenchanter au prochain clic ; clic droit : « à garder » (plus jamais
-- proposé ; clic droit à nouveau : rendu). Bleu et violet : un premier clic pour confirmer.
-- Avec Auctionator (docs/maquette-desenchanter-valeur.png, A, 0.7.172) : une pièce sur les objets qui rapportent plus à
-- l'hôtel des ventes ; le bouton les laisse de côté (sauf choisis d'un clic), « Les envoyer à l'HV » les désigne
-- pour le perso HV (Hydre:SetItemDest) ; l'infobulle compare hôtel des ventes, désenchantement et marchand.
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
local GRID_W = PER * S + (PER - 1) * GAP
-- plus large que la grille (centrée) : le titre et « replier », la ligne du bas et « Activé » tiennent (0.7.26)
local W = 270
local module, panel, secure, bar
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

-- Fenêtres de sacs connues, dans l'ordre : EllesmereUI (relevé par /hydre cadre, 0.4.38), celle d'HydreUI (sacs
-- en une fenêtre, 0.7.103 ; HydreUI cache alors celles du jeu), puis celles du jeu.
local BAG_FRAMES = { "EUI_MainBagFrame", "HydreUIBags", "ContainerFrameCombinedBags", "ContainerFrame1" }

-- Avec EllesmereUI, la fenêtre de sacs du jeu reste « affichée » en coulisses : seule la sienne compte alors.
local function bagFrame()
	-- sacs de Baganator (0.7.116) : la fenêtre que le joueur voit
	local bg = Widgets:BaganatorFrame("Backpack")
	if bg then return bg end
	-- sacs de NaowhForever (0.7.178) : les siens ; ceux du jeu, gardés ouverts en transparence, ne comptent pas
	local nw, naowh = Widgets:NaowhFrame("Backpack")
	if nw and nw:IsShown() then return nw end
	if naowh then return nil end
	local eui = _G.EUI_MainBagFrame
	if eui and eui.IsShown then return eui:IsShown() and eui or nil end
	for _, name in ipairs(BAG_FRAMES) do
		local f = _G[name]
		if f and f.IsShown and f:IsShown() then return f end
	end
end

P.BagFrame = bagFrame -- fenêtre des sacs affichée, pour le marteau des objets d'artisanat (CraftMarks.lua, 0.7.180)

-- Objet parti pour le perso HV (clic droit dans l'Inventaire, ou « Les envoyer à l'HV ») : il quitte le panneau.
local function goesToAH(id, bound)
	return not bound and Hydre.AH:Available() and Hydre:Roles() ~= nil and Hydre:ItemDest(id) == "hv"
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
				-- un objet mis « à vendre » quitte le panneau (liste du noyau, 0.7.77)
				if okT and (classID == 2 or classID == 4 or Hydre:OtherDisenchantable(id)) and not Hydre:NotDisenchantable(id)
					and not Hydre:IsMarkedSell(id) and not goesToAH(id, safe(info.isBound)) then
					local link = safe(info.hyperlink)
					local okL, ilvl = call(CI and CI.GetDetailedItemLevelInfo, link or id)
					local okP, _, _, _, _, _, _, _, _, _, _, sell = call(CI and CI.GetItemInfo, id)
					out[#out + 1] = { bag = bag, slot = slot, id = id, link = link, quality = q,
						ilvl = okL and safe(ilvl) or 1, weapon = classID == 2, price = okP and safe(sell) or 0,
						bound = safe(info.isBound) }
				end
			end
		end
	end
	return out
end

UI.ReadBags = readBags -- pour le relevé /hydre deliste

-- Armes et armures vertes à violettes des sacs qui ne peuvent pas être désenchantées (infobulle du jeu), pas encore
-- « à vendre » et qui se vendent : { [itemID] = true } (0.7.77, ligne « Mettre à vendre » du panneau).
local function readNotDisenchantable()
	local C, CI = _G.C_Container, _G.C_Item
	local out, n = {}, 0
	for bag = 0, 4 do
		local okS, slots = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okS and safe(slots) or 0) do
			local okI, raw = call(C.GetContainerItemInfo, bag, slot)
			local info = okI and type(raw) == "table" and raw or {} --[[@as table]]
			local id = safe(info.itemID)
			local q = id and safe(info.quality)
			if id and q and q >= 2 and q <= 4 and not out[id] and not Hydre:IsMarkedSell(id) and Hydre:NotDisenchantable(id) then
				local okP, _, _, _, _, _, _, _, _, _, _, sell = call(CI and CI.GetItemInfo, id)
				if okP and (safe(sell) or 0) > 0 then
					out[id] = true
					n = n + 1
				end
			end
		end
	end
	return out, n
end

---------------------------------------------------------------------------
-- Bouton protégé par-dessus « Désenchanter »
---------------------------------------------------------------------------
local function placeSecure(macro)
	if inCombat() then return end -- replacé à la fin du combat (CombatEnded)
	if not macro or not (panel and panel:IsShown()) then
		if secure then secure:Hide() end
		return
	end
	if not secure then
		secure = CreateFrame("Button", "HydreDisenchantButton", _G.UIParent, Widgets.SECURE_TEMPLATE)
		secure:SetFrameStrata("DIALOG")
		Widgets:HideInCombat(secure)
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
	if it.kept then return { { L.SF_DE_KEPT_TIP, "gold" }, { L.SF_DE_KEPT_BACK, "text2" } } end
	local main, second = DE:Result(it.ilvl, it.quality, it.weapon)
	local lines = {}
	local priced = it.ahNet or it.deValue -- au moins un prix d'Auctionator
	if priced then
		local function value(label, copper, none, key)
			local best = it.best == key
			lines[#lines + 1] = { label, best and "gold" or "text2", right = copper and Hydre:FormatMoney(copper) or none,
				rightColor = best and "gold" or (copper and "text" or "text3") }
		end
		lines[1] = { label = L.SF_DE_V_TITLE }
		value(it.bound and L.SF_DE_V_AH or L.SF_DE_V_AH_NET, it.ahNet, it.bound and L.SF_DE_V_BOUND or L.SF_AH_NOPRICE, "hv")
		value(L.SF_DE_V_DE, it.deValue, L.SF_AH_NOPRICE, "de")
		value(L.SF_DE_V_VENDOR, it.price > 0 and it.price or nil, "-", "vendor")
		lines[#lines + 1] = { false }
		lines[#lines + 1] = { L.SF_DE_V_GIVES:format(resText(main)), "text2" }
	else
		lines[1] = { T:SmallCaps(L.SF_DE_TIP_GIVES), "text2" }
		lines[2] = { resText(main), "text" }
	end
	if second then lines[#lines + 1] = { L.SF_DE_TIP_OR:format(resText(second)), "text2" } end
	local age = it.ahNet and Hydre.AH:Age(it.id)
	if age then lines[#lines + 1] = { age < 1 and L.STAT_COMP_AGE0 or L.STAT_COMP_AGE:format(age), "text3" } end
	local info = L.SF_DE_TIP_INFO:format(it.ilvl, it.req)
	if it.price > 0 and not priced then info = info .. " · " .. Hydre:FormatMoney(it.price) end
	lines[#lines + 1] = { info, (skill ~= nil and not it.ok) and "gold" or "text3" }
	if skill ~= nil then lines[#lines + 1] = { L.SF_DE_PICK_TIP, "text3" } end
	lines[#lines + 1] = { L.SF_DE_KEEP_TIP, "text3" }
	-- Maj + clic droit : « à vendre », seulement quand Marchand tourne (lui seul vend)
	if Hydre:CanSell() then lines[#lines + 1] = { L.SF_DE_SELL_TIP, "gold" } end
	return lines
end

local function cell(i)
	local r = panel.cells[i]
	if r then return r end
	r = CreateFrame("Button", nil, panel.grid)
	r:SetSize(S, S)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	-- objet choisi : quatre coins dorés autour de sa case, comme un viseur (demande du joueur, 0.7.151)
	r.hl = CreateFrame("Frame", nil, r)
	r.hl:SetPoint("TOPLEFT", -3, 3)
	r.hl:SetPoint("BOTTOMRIGHT", 3, -3)
	for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
		local h = r.hl:CreateTexture(nil, "OVERLAY")
		h:SetColorTexture(T:RGB("gold"))
		h:SetSize(7, 2)
		h:SetPoint(corner)
		local v = r.hl:CreateTexture(nil, "OVERLAY")
		v:SetColorTexture(T:RGB("gold"))
		v:SetSize(2, 7)
		v:SetPoint(corner)
	end
	-- case aux bords rongés, trait de la qualité dessous (fenêtre en parchemin, 0.7.119)
	r.icon = Widgets:GrungeIcon(r, S - 6, true)
	r.icon:SetPoint("CENTER")
	-- à vendre plutôt : une pièce sur un rond sombre, en bas à droite de l'icône (0.7.172)
	r.coin = CreateFrame("Frame", nil, r)
	r.coin:SetFrameLevel(r.icon:GetFrameLevel() + 3)
	r.coin:SetSize(15, 15)
	r.coin:SetPoint("BOTTOMRIGHT", 2, 1)
	local back = r.coin:CreateTexture(nil, "ARTWORK")
	back:SetTexture(T.tex.dot)
	back:SetVertexColor(T:RGB("outer"))
	back:SetAllPoints()
	local coin = r.coin:CreateTexture(nil, "OVERLAY")
	coin:SetTexture(T.tex.coin)
	coin:SetVertexColor(T:RGB("gold"))
	coin:SetSize(11, 11)
	coin:SetPoint("CENTER")
	r.coin:Hide()
	r:SetScript("OnClick", function(self, button)
		local it = self.it
		if not it then return end
		if button == "RightButton" and _G.IsShiftKeyDown() and Hydre:CanSell() then
			Hydre:MarkSell(it.id, "de")
			Widgets:HideGameTip(self)
			-- sa case montre « à vendre » un instant (docs/maquette-liste-a-vendre.png)
			local at = _G.GetTime()
			panel.soldAt = at
			Hydre:After(3, function()
				if panel.soldAt == at then
					panel.soldAt = nil
					UI:Refresh()
				end
			end)
			UI:Refresh()
			return
		elseif button == "RightButton" then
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
	-- toujours collé à gauche des sacs, jamais déplacé (demande du joueur, 0.7.28 : une fenêtre ancrée sur une autre
	-- ne se déplace pas ; pas dans le mode édition)
	panel:EnableMouse(true)
	-- vieux parchemin foncé, couleur de classe (docs/maquette-fenetres-parchemin.png, B, 0.7.119)
	Widgets:Parchment(panel)
	panel.head = Widgets:Header(panel, nil, "parchment")
	panel.title = panel.head.title
	panel.fold = panel.head:AddButton(T.tex.dash, 12, function()
		expanded = false
		UI:Show()
	end, L.SF_DE_FOLD)
	panel.skill = Widgets:Text(panel, "small", "text3")
	panel.skill:SetPoint("RIGHT", panel.head.right, "RIGHT", 0, 0)
	panel.head.line:SetPoint("RIGHT", panel.skill, "LEFT", -10, 0)
	panel.keptNote = Widgets:Text(panel, "text", "text3")
	panel.keptNote:Hide()
	panel.grid = CreateFrame("Frame", nil, panel)
	panel.grid:SetPoint("TOPLEFT", math.floor((W - GRID_W) / 2), -50)
	panel.grid:SetSize(GRID_W, S)
	panel.grid:EnableMouseWheel(true)
	panel.grid:SetScript("OnMouseWheel", function(_, delta)
		panel.offset = math.max(0, (panel.offset or 0) - delta)
		UI:Refresh()
	end)
	panel.cells, panel.offset = {}, 0
	-- case « à vendre » montrée un instant après Maj + clic droit
	panel.sold = CreateFrame("Frame", nil, panel.grid)
	panel.sold:SetSize(S, S)
	Widgets:Border(panel.sold, "line2")
	panel.sold.coin = panel.sold:CreateTexture(nil, "ARTWORK")
	panel.sold.coin:SetTexture(T.tex.coin)
	panel.sold.coin:SetVertexColor(T:RGB("gold"))
	panel.sold.coin:SetSize(12, 12)
	panel.sold.coin:SetPoint("CENTER", 0, 4)
	panel.sold.text = Widgets:Text(panel.sold, "small", "text3", L.SF_DE_SOLD)
	panel.sold.text:SetPoint("BOTTOM", 0, 2)
	panel.sold:Hide()
	-- objets impossibles à désenchanter : « Mettre à vendre » (Marchand activé seulement)
	panel.notDE = Widgets:Text(panel, "small", "text2")
	panel.notDE:SetJustifyH("LEFT")
	panel.notDEBtn = CreateFrame("Button", nil, panel)
	panel.notDEBtn.text = Widgets:Text(panel.notDEBtn, "small", "gold", L.SF_DE_TO_SELL)
	panel.notDEBtn.text:SetPoint("RIGHT")
	panel.notDEBtn:SetSize(math.ceil(panel.notDEBtn.text:GetStringWidth()) + 4, 16)
	panel.notDEBtn:SetScript("OnClick", function()
		for id in pairs(readNotDisenchantable()) do Hydre:MarkSell(id, "notde") end
		Widgets:HideTooltip(panel.notDEBtn)
		UI:Refresh()
	end)
	panel.notDEBtn:SetScript("OnEnter", function(self)
		self.text:SetTextColor(T:RGB("white"))
		Widgets:ShowTooltip(self, L.SF_DE_TO_SELL, L.SF_DE_TO_SELL_TIP)
	end)
	panel.notDEBtn:SetScript("OnLeave", function(self)
		self.text:SetTextColor(T:RGB("gold"))
		Widgets:HideTooltip(self)
	end)
	panel.notDELine = Widgets:Line(panel, "line")
	-- « Tout mettre à vendre » : tous les objets du panneau, sauf ceux « à garder » (demande du joueur, 0.7.80)
	panel.allSell = CreateFrame("Button", nil, panel)
	panel.allSell.text = Widgets:Text(panel.allSell, "small", "gold", L.SF_DE_ALL_SELL)
	panel.allSell.text:SetPoint("RIGHT")
	panel.allSell:SetSize(math.ceil(panel.allSell.text:GetStringWidth()) + 4, 16)
	panel.allSell:SetScript("OnClick", function(self)
		for _, it in ipairs(panel.list or {}) do
			-- ceux qui rapportent plus à l'hôtel des ventes restent : le marchand les paierait moins (0.7.172)
			if not it.kept and it.best ~= "hv" then Hydre:MarkSell(it.id, "de") end
		end
		Widgets:HideTooltip(self)
		UI:Refresh()
	end)
	panel.allSell:SetScript("OnEnter", function(self)
		self.text:SetTextColor(T:RGB("white"))
		Widgets:ShowTooltip(self, L.SF_DE_ALL_SELL, L.SF_DE_ALL_SELL_TIP)
	end)
	panel.allSell:SetScript("OnLeave", function(self)
		self.text:SetTextColor(T:RGB("gold"))
		Widgets:HideTooltip(self)
	end)
	-- « 3 à vendre plutôt · Les envoyer à l'HV » (Auctionator, 0.7.172)
	panel.better = Widgets:Text(panel, "small", "text2")
	panel.better:SetJustifyH("LEFT")
	panel.toAH = CreateFrame("Button", nil, panel)
	panel.toAH.text = Widgets:Text(panel.toAH, "small", "gold", L.SF_DE_TO_AH)
	panel.toAH.text:SetPoint("RIGHT")
	panel.toAH:SetSize(math.ceil(panel.toAH.text:GetStringWidth()) + 4, 16)
	panel.toAH:SetScript("OnClick", function(self)
		for _, it in ipairs(panel.list or {}) do
			if not it.kept and it.best == "hv" then Hydre:SetItemDest(it.id, "hv") end
		end
		Widgets:HideTooltip(self)
		UI:Refresh()
	end)
	panel.toAH:SetScript("OnEnter", function(self)
		local roles = Hydre:Roles()
		local c = roles and roles.hv and Hydre.db.chars[roles.hv]
		self.text:SetTextColor(T:RGB("white"))
		Widgets:ShowTooltip(self, L.SF_DE_TO_AH, L.SF_DE_TO_AH_TIP:format(c and Data:DisplayName(c) or "?"))
	end)
	panel.toAH:SetScript("OnLeave", function(self)
		self.text:SetTextColor(T:RGB("gold"))
		Widgets:HideTooltip(self)
	end)
	panel.btn = Widgets:ParchmentButton(panel, L.SF_DE_BTN_TITLE)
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
	rl:SetWidth(W - 24 - 30) -- place de la case à cocher
	rl:SetJustifyH("LEFT")
	rl:SetWordWrap(true)
	panel.rare = Widgets:Check(panel, function(checked)
		module.db.deRare = checked
		UI:Refresh()
	end)
	panel.rare:SetPoint("BOTTOMRIGHT", -14, 14)
end

-- Pas enchanteur : une ligne sous les sacs ; clic : le panneau complet (« replier » le referme).
local function buildBar()
	bar = CreateFrame("Button", "HydreDisenchantBar", _G.UIParent)
	bar:SetHeight(26)
	bar:SetFrameStrata("HIGH")
	bar:SetClampedToScreen(true)
	Widgets:Parchment(bar) -- comme le panneau (0.7.119)
	local logo = bar:CreateTexture(nil, "ARTWORK")
	T:SetLogo(logo, "logo32", "pclass")
	logo:SetSize(14, 14)
	logo:SetPoint("LEFT", 8, 0)
	bar.text = Widgets:Text(bar, "small", "text2")
	bar.text:SetPoint("LEFT", 28, 0)
	bar.more = Widgets:Text(bar, "small", "pclass", L.SF_DE_OPEN)
	bar.more:SetPoint("RIGHT", -10, 0)
	bar:SetScript("OnClick", function()
		expanded = true
		UI:Show()
	end)
	bar:SetScript("OnEnter", function(self) self.more:SetTextColor(T:RGB("white")) end)
	bar:SetScript("OnLeave", function(self) self.more:SetTextColor(T:RGB("pclass")) end)
end

-- Nombre d'objets à désenchanter et meilleur enchanteur du compte (pour la ligne discrète).
local function summary()
	local c, key = Data:Current(), Data:Key()
	local list = DE:List(readBags(), nil, module.db.deKeep, module.db.deRare)
	local n, boundN = 0, 0
	for _, it in ipairs(list) do
		-- un objet lié ne s'envoie pas à l'enchanteur (0.7.27) ; compté à part, pour le mettre à vendre (0.7.79)
		if not it.kept and not it.bound then n = n + 1 end
		if not it.kept and it.bound then boundN = boundN + 1 end
	end
	return n, DE:BestEnchanter(Hydre.db.chars, L.SF_ENCHANTING, key), c, boundN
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
		local n, best, _, boundN = summary()
		-- seulement des objets liés (pas envoyables) : la ligne reste, pour les mettre à vendre (Marchand activé)
		local sellBound = n == 0 and boundN > 0 and Hydre:CanSell()
		if n == 0 and not sellBound then
			if bar then bar:Hide() end
			return
		end
		if not bar then buildBar() end
		if sellBound then
			bar.text:SetText(boundN == 1 and L.SF_DE_BAR_BOUND_1 or L.SF_DE_BAR_BOUND_N:format(boundN))
		else
			bar.text:SetText(best and L.SF_DE_BAR:format(n, Data:DisplayName(best.c)) or L.SF_DE_BAR_NONE:format(n))
		end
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
	-- une place choisie avant 0.7.28 est oubliée : le panneau reste collé aux sacs
	module.db.dePos, module.db.deEUI = nil, nil
	panel:SetPoint("TOPRIGHT", f, "TOPLEFT", -8, 0)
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
	-- vendre ou désenchanter : prix d'Auctionator, s'il est là
	if Hydre.AH:Available() then
		for _, it in ipairs(list) do
			it.deValue = Hydre.AH:DisenchantPrice(it.link, it.id)
			it.best, it.ahNet = DE:Best(Hydre.AH:LinkPrice(it.link, it.id), it.deValue, it.price, it.bound)
		end
	end
	local betterN
	list, betterN = DE:SellLast(list)
	-- objet qui part au prochain clic : celui choisi d'un clic, sinon le premier faisable qu'il ne vaut pas mieux vendre
	local count, nextIt, first, keptN = 0, nil, nil, 0
	for _, it in ipairs(list) do
		if it.kept then keptN = keptN + 1 end
		if not it.kept and (it.ok or skill == nil) then
			count = count + 1
			if it.best ~= "hv" then first = first or it end
			if chosen and itemKey(it) == chosen then nextIt = it end
		end
	end
	nextIt = nextIt or first
	if skill == nil then nextIt = nil end
	panel.next = nextIt
	panel.list = list
	-- rien à désenchanter : pas de panneau (choix du joueur, 4.6b) ; sauf s'il reste des objets « à garder » : panneau
	-- quand même, objets grisés, pour pouvoir les rendre d'un clic droit (0.7.68, docs/maquette-desenchanter-garder.png)
	-- objets impossibles à désenchanter, à mettre « à vendre » (Marchand activé, 0.7.77)
	local notN = 0
	if Hydre:CanSell() then notN = select(2, readNotDisenchantable()) end
	if count == 0 and keptN == 0 and notN == 0 and not panel.soldAt then
		panel:Hide()
		placeSecure(nil)
		return
	end
	panel.head:SetTitle(L.SF_DE_HEAD:format(count)) -- en capitales, couleur de classe (0.7.119)
	panel.skill:SetText(skill and L.SF_DE_SKILL_SHORT:format(skill) or "")
	panel.skill:SetShown(skill ~= nil)
	panel.fold:SetShown(skill == nil)
	panel.head:Layout()
	-- grille : 5 par ligne, 2 lignes visibles, molette
	local lines = math.ceil((#list + (panel.soldAt and 1 or 0)) / PER)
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
		r.coin:SetShown(it.best == "hv" and not it.kept)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", ((k - 1) % PER) * (S + GAP), -math.floor((k - 1) / PER) * (S + GAP))
		r:Show()
	end
	-- la case « à vendre », juste après le dernier objet, quand elle tient dans les lignes montrées
	local sk = #list - panel.offset * PER + 1
	local showSold = panel.soldAt ~= nil and sk >= 1 and sk <= shown * PER
	panel.sold:SetShown(showSold)
	if showSold then
		panel.sold:ClearAllPoints()
		panel.sold:SetPoint("TOPLEFT", ((sk - 1) % PER) * (S + GAP), -math.floor((sk - 1) / PER) * (S + GAP))
	end
	-- seulement des objets « à garder » : leur nombre à côté, sur la première ligne
	local note = count == 0 and keptN > 0 and keptN < PER
	panel.keptNote:SetShown(note)
	if note then
		panel.keptNote:SetText(keptN == 1 and L.SF_DE_KEPT_1 or L.SF_DE_KEPT_N:format(keptN))
		panel.keptNote:ClearAllPoints()
		panel.keptNote:SetPoint("LEFT", panel.grid, "TOPLEFT", keptN * (S + GAP) + 6, -S / 2)
	end
	local gridH = shown > 0 and (shown * S + (shown - 1) * GAP) or 0
	panel.grid:SetHeight(math.max(1, gridH))
	local y = shown > 0 and (50 + gridH + 14) or 50
	panel.rare:SetChecked(db.deRare)
	-- enchanteur : bouton ; sinon : à qui envoyer
	local bottom
	if skill then
		panel.sendTo:Hide()
		panel.btn:ClearAllPoints()
		panel.btn:SetPoint("TOPLEFT", 12, -y)
		panel.btn:SetPoint("TOPRIGHT", -12, -y)
		panel.btn:Show()
		bottom = y + 26
		local why
		if not nextIt then
			why = count > 0 and L.SF_DE_ONLY_SELL or L.SF_DE_NOTHING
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
		bottom = y + math.ceil(panel.sendTo:GetStringHeight())
	end
	-- ligne « 3 à vendre plutôt · Les envoyer à l'HV » (le lien : Rangement activé et perso HV choisi)
	local roles = Hydre:Roles()
	panel.better:SetShown(betterN > 0)
	panel.toAH:SetShown(betterN > 0 and roles ~= nil and roles.hv ~= nil)
	if betterN > 0 then
		panel.better:SetText(L.SF_DE_BETTER:format(betterN))
		panel.better:ClearAllPoints()
		panel.better:SetPoint("TOPLEFT", 12, -(bottom + 11))
		panel.toAH:ClearAllPoints()
		panel.toAH:SetPoint("TOPRIGHT", -12, -(bottom + 10))
		bottom = bottom + 24
	end
	-- ligne « N objets impossibles à désenchanter · Mettre à vendre », au-dessus de l'interrupteur
	local showNot = notN > 0
	panel.notDE:SetShown(showNot)
	panel.notDEBtn:SetShown(showNot)
	panel.notDELine:SetShown(showNot)
	if showNot then
		panel.notDELine:ClearAllPoints()
		panel.notDELine:SetPoint("TOPLEFT", 12, -(bottom + 10))
		panel.notDELine:SetPoint("TOPRIGHT", -12, -(bottom + 10))
		panel.notDEBtn:ClearAllPoints()
		panel.notDEBtn:SetPoint("TOPRIGHT", -12, -(bottom + 18))
		panel.notDE:ClearAllPoints()
		panel.notDE:SetPoint("TOPLEFT", 12, -(bottom + 19))
		panel.notDE:SetWidth(W - 24 - panel.notDEBtn:GetWidth() - 6)
		panel.notDE:SetWordWrap(false)
		panel.notDE:SetText(notN == 1 and L.SF_DE_NOT_1 or L.SF_DE_NOT_N:format(notN))
		bottom = bottom + 32
	end
	-- « Tout mettre à vendre », à droite, sous le reste (Marchand activé, au moins un objet pas « à garder »)
	local vendorN = 0
	for _, it in ipairs(list) do
		if not it.kept and it.best ~= "hv" then vendorN = vendorN + 1 end
	end
	local showAll = count > 0 and vendorN > 0 and Hydre:CanSell()
	panel.allSell:SetShown(showAll)
	if showAll then
		panel.allSell:ClearAllPoints()
		panel.allSell:SetPoint("TOPRIGHT", -12, -(bottom + (showNot and 0 or 10)))
		bottom = bottom + (showNot and 20 or 28)
	end
	panel:SetHeight(bottom + 52)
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
	local frames = {}
	for _, name in ipairs(BAG_FRAMES) do frames[#frames + 1] = _G[name] end
	-- sacs de Baganator (0.7.117) : il remplace l'ouverture des sacs du jeu, on suit donc ses fenêtres
	for _, f in ipairs(Widgets:BaganatorFrames("Backpack")) do frames[#frames + 1] = f end
	local nw = Widgets:NaowhFrame("Backpack") -- NaowhForever (0.7.178) : fenêtre créée à sa première ouverture
	if nw then frames[#frames + 1] = nw end
	for _, f in ipairs(frames) do
		if f.HookScript and not f.hydreDE then
			f.hydreDE = true
			f:HookScript("OnShow", bagsMoved)
			f:HookScript("OnHide", bagsMoved)
		end
	end
end

-- le jeu a caché le bouton protégé à l'entrée en combat : remis en place si le panneau est encore là
function UI:CombatEnded()
	if panel and panel:IsShown() then
		self:Refresh()
	else
		placeSecure(nil)
	end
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
	self:HookBags() -- fenêtres d'un addon de sacs créées après notre chargement (Baganator, 0.7.117)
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
