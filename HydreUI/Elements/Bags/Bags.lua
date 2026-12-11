-- HydreUI · Sacs (docs/maquette-ui-sacs.png, validée le 11/12/2026). Étape 1 : une fenêtre pour tous les sacs du
-- joueur, à la place de ceux du jeu (touche B, clic sur un sac, marchand) : par catégories (Équipement,
-- Consommables, Artisanat, Quêtes, Divers, Camelote, Places libres) ou en vrac ; sacs spéciaux (carquois, herbes...)
-- à part en bas ; recherche ; en bas les sacs équipés, les places libres et l'argent. Cases carrées comme les boutons
-- d'action : liseré de la qualité, niveau d'objet, nombre, pastille d'un nouvel objet, objets de quête.
-- Bouton « Trier » : la fonction de tri du jeu. Survol de l'argent : l'or de chaque perso du compte, noté par
-- HydreUI (HydreUIDB.money) : HydreUI n'a pas besoin d'Hydre.
-- La banque reste celle du jeu (étape 2). Vente de la camelote et tri : à Hydre (Marchand, Rangement).
-- Idées reprises de CœurUI (module Sacs et banque, projet du joueur), simplifiées ; ses pièges évités :
-- * les cases sont les boutons d'objet du jeu (ContainerFrameItemButtonTemplate) : clics, glisser, infobulle,
--   utilisation restent les siens ;
-- * le sac d'une case : le numéro (SetID) de son cadre parent, que le jeu lit lui-même. Rien d'écrit par HydreUI sur
--   ce chemin (ni fonction GetBagID, ni champ bagID) : sinon le jeu bloque le clic droit qui utilise un objet
--   (ADDON_ACTION_FORBIDDEN, « UseContainerItem », vu dans CœurUI 0.65.1) ;
-- * fenêtre déplacée en glissant sa barre de titre (ou au mode édition) ;
-- * les fenêtres de sacs du jeu sont cachées dès qu'elles s'ouvrent ; ses touches ouvrent la nôtre
--   (hooksecurefunc sur ses fonctions, jamais réécrites) ; une touche du jeu appelle plusieurs fonctions à la
--   suite : l'intention est notée, décidée à l'image suivante.
-- Couper l'élément demande un /reload.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local BL = UI.BagsLogic

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent

local el
local function S() return el:Settings() end

local issecret = _G.issecretvalue or function() return false end
local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, a, b, c, d, e, f, g = pcall(fn, ...)
	if ok then return a, b, c, d, e, f, g end
end

local HEADER, SEARCH_H, FOOTER, PAD, GAP, LABEL_H = 34, 22, 34, 12, 4, 22
local DEFAULT_POS = { "BOTTOMRIGHT", -60, 110, "BOTTOMRIGHT" }
local CAT_NAMES = { equip = "BG_CAT_EQUIP", consum = "BG_CAT_CONSUM", craft = "BG_CAT_CRAFT", quest = "BG_CAT_QUEST",
	misc = "BG_CAT_MISC", junk = "BG_CAT_JUNK", free = "BG_CAT_FREE" }

local win, content, search, footer, moneyText, freeText
local holders, buttons = {}, {}    -- sac » cadre porteur (son n° = le sac) ; sac » case » bouton
local labels, rights, lines = {}, {}, {}
local bagSlots = {}
local query = ""
local dirty = true

---------------------------------------------------------------------------
-- Sacs du joueur
---------------------------------------------------------------------------
local function lastBag()
	return _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4
end

local function container() return _G.C_Container end

local function numSlots(bag)
	local n = call(container().GetContainerNumSlots, bag)
	return type(n) == "number" and n or 0
end

-- places libres, famille du sac (0 : sac normal ; sinon carquois, herbes, âmes...)
local function freeAndFamily(bag)
	local free, family = call(container().GetContainerNumFreeSlots, bag)
	return type(free) == "number" and free or 0, type(family) == "number" and family or 0
end

---------------------------------------------------------------------------
-- Cases
---------------------------------------------------------------------------
local function holderFor(bag)
	local h = holders[bag]
	if h then return h end
	h = CreateFrame("Frame", nil, content)
	-- le sac : le n° du cadre parent, lu par le jeu ; rien d'autre écrit sur ce chemin (voir en tête)
	h:SetID(bag)
	h:SetAllPoints()
	holders[bag] = h
	buttons[bag] = {}
	return h
end

local function skin(b)
	local d = {}
	b.hydre = d
	-- tout le dessin du jeu invisible (cadre, fond de case vide, marques), sauf la surbrillance du survol
	local icon = b.icon or b.Icon
	for _, region in ipairs({ b:GetRegions() }) do
		if region.GetObjectType and region:GetObjectType() == "Texture" and region:GetDrawLayer() ~= "HIGHLIGHT" then
			region:SetAlpha(0)
		end
	end
	if icon then icon:SetAlpha(0) end
	local normal = b.GetNormalTexture and b:GetNormalTexture()
	if normal then normal:SetAlpha(0) end
	-- case : liseré (qualité), fond sombre, icône carrée rognée
	d.edge = b:CreateTexture(nil, "BACKGROUND", nil, -8)
	d.edge:SetAllPoints()
	d.bg = b:CreateTexture(nil, "BACKGROUND", nil, -7)
	d.bg:SetPoint("TOPLEFT", 1, -1)
	d.bg:SetPoint("BOTTOMRIGHT", -1, 1)
	d.icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
	d.icon:SetPoint("TOPLEFT", 2, -2)
	d.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	d.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local hl = b.GetHighlightTexture and b:GetHighlightTexture()
	if hl then
		hl:SetColorTexture(1, 1, 1, 0.1)
		hl:ClearAllPoints()
		hl:SetPoint("TOPLEFT", 2, -2)
		hl:SetPoint("BOTTOMRIGHT", -2, 2)
		hl:SetAlpha(1)
	end
	local pushed = b.GetPushedTexture and b:GetPushedTexture()
	if pushed then
		pushed:SetColorTexture(0, 0, 0, 0.3)
		pushed:SetAllPoints(d.icon)
		pushed:SetAlpha(1)
	end
	local over = CreateFrame("Frame", nil, b)
	over:SetAllPoints()
	over:SetFrameLevel(b:GetFrameLevel() + 4)
	d.ilvl = over:CreateFontString(nil, "OVERLAY")
	d.ilvl:SetPoint("BOTTOMLEFT", 3, 3)
	d.new = over:CreateTexture(nil, "OVERLAY")
	d.new:SetTexture(T.tex.dot)
	d.new:SetVertexColor(T:RGB("accent"))
	d.new:SetSize(8, 8)
	d.new:SetPoint("CENTER", b, "TOPRIGHT", -3, -3)
	d.new:Hide()
	d.starts = over:CreateTexture(nil, "OVERLAY")
	d.starts:SetTexture(T.tex.dot)
	d.starts:SetVertexColor(T:RGB("gold"))
	d.starts:SetSize(13, 13)
	d.starts:SetPoint("CENTER", b, "TOPLEFT", 4, -4)
	d.mark = over:CreateFontString(nil, "OVERLAY")
	T:SetFontSize(d.mark, "text", 10)
	d.mark:SetText("!")
	d.mark:SetTextColor(0.06, 0.07, 0.09)
	d.mark:SetPoint("CENTER", d.starts, "CENTER", 0, 0)
	d.starts:Hide()
	d.mark:Hide()
	d.dim = over:CreateTexture(nil, "OVERLAY", nil, 7)
	d.dim:SetAllPoints()
	d.dim:SetColorTexture(0.024, 0.024, 0.027, 0.75)
	d.dim:Hide()
	if b.Count then
		b.Count:SetParent(over)
		b.Count:ClearAllPoints()
		b.Count:SetPoint("BOTTOMRIGHT", -3, 3)
	end
	local cd = b.Cooldown or (b:GetName() and _G[b:GetName() .. "Cooldown"])
	if cd then
		cd:ClearAllPoints()
		cd:SetPoint("TOPLEFT", 2, -2)
		cd:SetPoint("BOTTOMRIGHT", -2, 2)
		d.cooldown = cd
	end
	-- survol : le nouvel objet n'est plus nouveau
	b:HookScript("OnEnter", function(self)
		local dd = self.hydre
		if dd.new:IsShown() then
			local NI = _G.C_NewItems
			if NI and NI.RemoveNewItem then pcall(NI.RemoveNewItem, dd.bag, dd.slot) end
			dd.new:Hide()
		end
	end)
end

local nextButton = 0
local function buttonFor(bag, slot)
	local list = buttons[bag]
	local b = list and list[slot]
	if b then return b end
	local h = holderFor(bag)
	nextButton = nextButton + 1
	local name = "HydreUIBagsSlot" .. nextButton
	local ok, created = pcall(CreateFrame, "ItemButton", name, h, "ContainerFrameItemButtonTemplate")
	if not ok then ok, created = pcall(CreateFrame, "Button", name, h, "ContainerFrameItemButtonTemplate") end
	if not ok then error(created) end
	b = created
	b:SetID(slot)
	skin(b)
	b.hydre.bag, b.hydre.slot = bag, slot
	buttons[bag][slot] = b
	return b
end

-- Ce qu'on sait d'une case : nil (libre) ou { info du jeu, classID, equipLoc, isQuest, starts, name }
local function readSlot(bag, slot)
	local info = call(container().GetContainerItemInfo, bag, slot)
	if type(info) ~= "table" or not info.iconFileID then return nil end
	local CI = _G.C_Item
	local key = info.hyperlink or info.itemID
	local _, _, _, equipLoc, _, classID = call(CI and CI.GetItemInfoInstant, key)
	local q = call(container().GetContainerItemQuestInfo, bag, slot)
	local isQuest = type(q) == "table" and (q.isQuestItem or q.questID) and true or false
	local starts = type(q) == "table" and q.questID and not q.isActive and true or false
	local name = type(info.hyperlink) == "string" and info.hyperlink:match("%[(.-)%]") or nil
	if not name and info.itemID then name = call(CI and CI.GetItemNameByID, info.itemID) end
	return { info = info, quality = info.quality, itemID = info.itemID, classID = classID, equipLoc = equipLoc,
		isQuest = isQuest, starts = starts, name = name, bag = bag, slot = slot }
end

local function paintButton(b, it, size)
	local s, d = S(), b.hydre
	local info = it and it.info
	local count = info and info.stackCount or 0
	if _G.SetItemButtonCount then pcall(_G.SetItemButtonCount, b, count) end
	if b.Count then T:SetFontSize(b.Count, "text", math.max(8, math.floor(size * 0.3 + 0.5)), nil, "OUTLINE") end
	T:SetFontSize(d.ilvl, "text", math.max(8, math.floor(size * 0.27 + 0.5)), nil, "OUTLINE")
	if not it then
		d.icon:Hide()
		d.edge:SetColorTexture(T:RGB("line2"))
		d.bg:SetColorTexture(0.067, 0.071, 0.078)
		d.ilvl:SetText("")
		d.new:Hide()
		d.starts:Hide()
		d.mark:Hide()
		if d.cooldown then d.cooldown:Hide() end
		return
	end
	d.icon:SetTexture(info.iconFileID)
	d.icon:Show()
	d.icon:SetDesaturated(info.isLocked and true or false)
	d.icon:SetAlpha(it.quality == 0 and 0.55 or 1)
	d.bg:SetColorTexture(T:RGB("tile"))
	-- liseré : quête (jaune), sinon qualité à partir de « peu commun », sinon gris fin
	local edge = "label"
	if s.quality and type(it.quality) == "number" and it.quality >= 2 then edge = "q" .. math.min(7, it.quality) end
	if s.quest and it.isQuest then edge = "gold" end
	d.edge:SetColorTexture(T:RGB(edge))
	local starts = s.quest and it.starts
	d.starts:SetShown(starts and true or false)
	d.mark:SetShown(starts and true or false)
	-- niveau d'objet : équipement, à la couleur de la qualité
	local lvl
	if s.ilvl then
		local CI = _G.C_Item
		lvl = BL.ShowLevel(it.classID, it.equipLoc, info.hyperlink and call(CI and CI.GetDetailedItemLevelInfo,
			info.hyperlink))
	end
	d.ilvl:SetText(lvl or "")
	d.ilvl:SetTextColor(T:RGB(type(it.quality) == "number" and it.quality >= 2 and ("q" .. math.min(7, it.quality))
		or "text"))
	-- nouvel objet
	local NI = _G.C_NewItems
	local new = s.new and NI and NI.IsNewItem and call(NI.IsNewItem, it.bag, it.slot)
	d.new:SetShown(new and true or false)
	-- recharge
	if d.cooldown and _G.CooldownFrame_Set then
		local start, duration, enable = call(container().GetContainerItemCooldown, it.bag, it.slot)
		pcall(_G.CooldownFrame_Set, d.cooldown, start or 0, duration or 0, enable or 0)
	end
end

---------------------------------------------------------------------------
-- Disposition
---------------------------------------------------------------------------
local function pooled(pool, i, make)
	local o = pool[i]
	if not o then
		o = make()
		pool[i] = o
	end
	o:Show()
	return o
end

local function newLabel() return Widgets:Label(content, "") end
local function newRight() return Widgets:Text(content, "small", "text3", "") end
local function newLine() return Widgets:Line(content, "line") end

local function moneyString(copper)
	local out = {}
	for _, part in ipairs(BL.Money(copper)) do
		local value, kind = part[1], part[2]
		local col = T:Color(kind)
		local coin = ("|T%s:0:0:0:0:64:64:0:64:0:64:%d:%d:%d|t"):format(T.tex.coin, math.floor(col.r * 255 + 0.5),
			math.floor(col.g * 255 + 0.5), math.floor(col.b * 255 + 0.5))
		local v = _G.BreakUpLargeNumbers and kind == "gold" and _G.BreakUpLargeNumbers(value) or tostring(value)
		out[#out + 1] = v .. " " .. coin
	end
	return table.concat(out, "  ")
end

-- Or de chaque perso du compte (infobulle de l'argent) : noté par HydreUI à chaque changement, jamais à la
-- déconnexion (le jeu y rend de fausses valeurs). Nom complet (« Prénom Nom ») : GetUnitName, jamais découpé.
local function charKey()
	local name = call(_G.GetUnitName, "player", true) or call(_G.UnitName, "player")
	if type(name) ~= "string" or issecret(name) or name == "" then return nil end
	local realm = call(_G.GetRealmName)
	return (type(realm) == "string" and realm ~= "" and not issecret(realm)) and (name .. " - " .. realm) or name, name
end

local function noteMoney()
	local key, name = charKey()
	local money = call(_G.GetMoney)
	if not key or type(money) ~= "number" or issecret(money) then return end
	local _, class = call(_G.UnitClass, "player")
	UI.db.money[key] = { name = name, class = (type(class) == "string" and not issecret(class)) and class or nil,
		money = money, seen = _G.time() }
end

local moneySep -- trait de l'infobulle de l'argent (posé sur l'infobulle du jeu, une fois)
local function moneyTooltip(owner)
	noteMoney()
	local list, total = {}, 0
	for _, c in pairs(UI.db.money) do
		if type(c) == "table" and type(c.money) == "number" then
			list[#list + 1] = c
			total = total + c.money
		end
	end
	table.sort(list, function(a, b) return a.money > b.money end)
	local tip = _G.GameTooltip
	tip:SetOwner(owner, "ANCHOR_TOPRIGHT")
	tip:AddDoubleLine(L.BG_MONEY_TITLE, moneyString(total), 1, 1, 1, 1, 1, 1)
	-- léger trait entre le total et les persos : posé au milieu d'une ligne vide
	tip:AddLine(" ")
	local gapLine = tip:NumLines()
	for _, c in ipairs(list) do
		local r, g, b = T:RGB(c.class or "text")
		tip:AddDoubleLine(c.name or "?", moneyString(c.money), r, g, b, 1, 1, 1)
	end
	tip:Show()
	local sep = moneySep
	if not sep then
		sep = tip:CreateTexture(nil, "ARTWORK")
		sep:SetHeight(1)
		moneySep = sep
		tip:HookScript("OnHide", function() sep:Hide() end)
		if tip.HasScript and tip:HasScript("OnTooltipCleared") then
			tip:HookScript("OnTooltipCleared", function() sep:Hide() end)
		end
	end
	local fs = _G["GameTooltipTextLeft" .. gapLine]
	if fs then
		sep:SetColorTexture(T:RGB("label"))
		sep:ClearAllPoints()
		sep:SetPoint("LEFT", fs, "LEFT", 0, 0)
		sep:SetWidth(math.max(20, tip:GetWidth() - 20))
		sep:Show()
	end
end

local function updateFooter()
	local free = 0
	for bag = 0, lastBag() do
		local f, family = freeAndFamily(bag)
		if family == 0 then free = free + f end
	end
	freeText:SetText(L.BG_FREE:format(free))
	moneyText:SetText(moneyString(call(_G.GetMoney) or 0))
	local CC = container()
	local shown = S().slots
	for i, sb in ipairs(bagSlots) do
		sb:SetShown(shown and true or false)
		local inv = call(CC.ContainerIDToInventoryID, i)
		sb.inv = inv
		local tex = inv and call(_G.GetInventoryItemTexture, "player", inv)
		sb.icon:SetTexture(tex)
		sb.icon:SetShown(tex ~= nil)
	end
	freeText:ClearAllPoints()
	if shown and bagSlots[1] then
		freeText:SetPoint("LEFT", bagSlots[#bagSlots], "RIGHT", 10, 0)
	else
		freeText:SetPoint("LEFT", footer, "LEFT", PAD, 0)
	end
end

local function refresh()
	if not win then return end
	if not win:IsShown() then
		dirty = true
		return
	end
	dirty = false
	local s = S()
	local size, per = s.size, s.per
	-- toutes les cases cachées, puis montrées là où elles vont
	for _, list in pairs(buttons) do
		for _, b in pairs(list) do b:Hide() end
	end
	for _, pool in ipairs({ labels, rights, lines }) do
		for _, o in ipairs(pool) do o:Hide() end
	end
	local normal, special = {}, {}
	for bag = 0, lastBag() do
		local n = numSlots(bag)
		if n > 0 then
			local _, family = freeAndFamily(bag)
			local list = (s.special and family ~= 0) and special or normal
			list[#list + 1] = bag
		end
	end
	local width = PAD * 2 + per * size + (per - 1) * GAP
	local y = 0
	local nl, nr, nline = 0, 0, 0
	local function place(items)
		for i, it in ipairs(items) do
			local b = buttonFor(it.bag, it.slot)
			b:SetSize(size, size)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", content, "TOPLEFT", PAD + ((i - 1) % per) * (size + GAP),
				-(y + math.floor((i - 1) / per) * (size + GAP)))
			paintButton(b, it.item, size)
			b.hydre.dim:SetShown(query ~= "" and not (it.item and BL.Match(it.item.name, query)))
			b:Show()
		end
		if #items > 0 then y = y + math.ceil(#items / per) * (size + GAP) - GAP end
	end
	local function title(text, right)
		nl = nl + 1
		local lb = pooled(labels, nl, newLabel)
		lb:SetText(T:SmallCaps(text))
		lb:ClearAllPoints()
		lb:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, -(y + 6))
		if right then
			nr = nr + 1
			local r = pooled(rights, nr, newRight)
			r:SetText(right)
			r:ClearAllPoints()
			r:SetPoint("TOPRIGHT", content, "TOPLEFT", width - PAD, -(y + 6))
		end
		y = y + LABEL_H
	end
	local function line()
		nline = nline + 1
		local ln = pooled(lines, nline, newLine)
		ln:ClearAllPoints()
		ln:SetPoint("TOPLEFT", content, "TOPLEFT", PAD, -(y + 8))
		ln:SetPoint("TOPRIGHT", content, "TOPLEFT", width - PAD, -(y + 8))
		y = y + 10
	end
	local function read(bag)
		local out = {}
		for slot = 1, numSlots(bag) do out[#out + 1] = { bag = bag, slot = slot, item = readSlot(bag, slot) } end
		return out
	end
	y = 8
	if s.categories then
		local groups = {}
		for _, key in ipairs(BL.CATEGORIES) do groups[key] = {} end
		for _, bag in ipairs(normal) do
			for _, it in ipairs(read(bag)) do
				local g = groups[BL.Category(it.item)]
				g[#g + 1] = it
			end
		end
		local first = true
		for _, key in ipairs(BL.CATEGORIES) do
			local g = groups[key]
			if #g > 0 then
				if key ~= "free" then
					table.sort(g, function(a, b)
						return BL.Before({ quality = a.item.quality, itemID = a.item.itemID, bag = a.bag, slot = a.slot },
							{ quality = b.item.quality, itemID = b.item.itemID, bag = b.bag, slot = b.slot })
					end)
				end
				if not first then y = y + 8 end
				first = false
				title(L[CAT_NAMES[key]] .. " · " .. #g)
				place(g)
			end
		end
	else
		local all = {}
		for _, bag in ipairs(normal) do
			for _, it in ipairs(read(bag)) do all[#all + 1] = it end
		end
		place(all)
	end
	for _, bag in ipairs(special) do
		y = y + 6
		line()
		local free = freeAndFamily(bag)
		local name = call(container().GetBagName, bag) or ""
		title(type(name) == "string" and name or "", L.BG_SPECIAL_FREE:format(free, numSlots(bag)))
		place(read(bag))
	end
	y = y + 10
	win:SetSize(math.max(width, 260), HEADER + SEARCH_H + 10 + y + FOOTER)
	updateFooter()
end

local pending = false
local function requestRefresh()
	if pending then return end
	pending = true
	_G.C_Timer.After(0, function()
		pending = false
		refresh()
	end)
end

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------
local function placeWindow()
	local p = S().pos or DEFAULT_POS
	win:ClearAllPoints()
	win:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
end

local function headerButton(texture, size)
	local b = Widgets:IconButton(win, texture, size, "accent")
	b:SetColor("accent", "white")
	return b
end

local function build()
	if win then return end
	win = CreateFrame("Frame", "HydreUIBags", UIParent)
	win:SetFrameStrata("MEDIUM")
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	win:EnableMouse(true)
	win:Hide()
	local bg = win:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(win, "line2")
	_G.tinsert(_G.UISpecialFrames, "HydreUIBags") -- Échap la ferme
	-- déplacée en glissant sa barre de titre ; rangée par son coin bas droit (elle grandit vers le haut et la gauche)
	win:SetMovable(true)
	local drag = CreateFrame("Frame", nil, win)
	drag:SetPoint("TOPLEFT")
	drag:SetPoint("TOPRIGHT")
	drag:SetHeight(HEADER)
	drag:EnableMouse(true)
	drag:RegisterForDrag("LeftButton")
	drag:SetScript("OnDragStart", function() win:StartMoving() end)
	drag:SetScript("OnDragStop", function()
		win:StopMovingOrSizing()
		local right, bottom = win:GetRight(), win:GetBottom()
		if right and bottom then
			S().pos = { "BOTTOMRIGHT", math.floor(right - UIParent:GetRight() + 0.5), math.floor(bottom + 0.5), "BOTTOMRIGHT" }
		end
		placeWindow()
	end)
	local titleText = Widgets:Label(win, L.BG_TITLE)
	titleText:SetPoint("LEFT", win, "TOPLEFT", PAD, -HEADER / 2)
	local close = headerButton(T.tex.close, 12)
	close:SetFrameLevel(drag:GetFrameLevel() + 2)
	close:SetPoint("RIGHT", win, "TOPRIGHT", -6, -HEADER / 2)
	close:SetScript("OnClick", function() win:Hide() end)
	local grid = headerButton(T.tex.grid, 13)
	grid:SetFrameLevel(drag:GetFrameLevel() + 2)
	grid:SetPoint("RIGHT", close, "LEFT", -2, 0)
	grid:SetScript("OnClick", function(self)
		S().categories = not S().categories
		refresh()
		Widgets:ShowTooltip(self, S().categories and L.BG_TO_GRID or L.BG_TO_CATS)
	end)
	grid:HookScript("OnEnter", function(self) Widgets:ShowTooltip(self, S().categories and L.BG_TO_GRID or L.BG_TO_CATS) end)
	grid:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	local drawer = headerButton(T.tex.drawer, 13)
	drawer:SetFrameLevel(drag:GetFrameLevel() + 2)
	drawer:SetPoint("RIGHT", grid, "LEFT", -2, 0)
	drawer:SetScript("OnClick", function()
		S().slots = not S().slots
		updateFooter()
	end)
	Widgets:SetTooltip(drawer, L.BG_SLOTS, L.BG_SLOTS_DESC)
	-- trier : la fonction de tri du jeu (pas en combat)
	local sort = headerButton(T.tex.tidy, 14)
	sort:SetFrameLevel(drag:GetFrameLevel() + 2)
	sort:SetPoint("RIGHT", drawer, "LEFT", -2, 0)
	sort:SetScript("OnClick", function()
		if _G.InCombatLockdown() then return UI:Print(L.BG_SORT_COMBAT) end
		local CC = container()
		if CC and CC.SortBags then pcall(CC.SortBags) elseif type(_G.SortBags) == "function" then pcall(_G.SortBags) end
	end)
	Widgets:SetTooltip(sort, L.BG_SORT, L.BG_SORT_DESC)
	local hline = Widgets:Line(win, "line2")
	hline:SetPoint("TOPLEFT", win, "TOPLEFT", 1, -HEADER)
	hline:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, -HEADER)

	-- recherche
	search = CreateFrame("EditBox", nil, win)
	search:SetAutoFocus(false)
	search:SetHeight(SEARCH_H)
	search:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -(HEADER + 8))
	search:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD, -(HEADER + 8))
	search:SetTextInsets(24, 6, 0, 0)
	T:SetFontSize(search, "text", 11)
	search:SetTextColor(T:RGB("text"))
	local sbg = search:CreateTexture(nil, "BACKGROUND")
	sbg:SetAllPoints()
	sbg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(search, "line2")
	local glass = search:CreateTexture(nil, "ARTWORK")
	glass:SetTexture(T.tex.track)
	glass:SetVertexColor(T:RGB("text2"))
	glass:SetSize(12, 12)
	glass:SetPoint("LEFT", 7, 0)
	local hint = Widgets:Text(search, "small", "text3", L.BG_SEARCH)
	hint:SetPoint("LEFT", 24, 0)
	search:SetScript("OnEditFocusGained", function(self) self:SetBorderColor("accent") end)
	search:SetScript("OnEditFocusLost", function(self) self:SetBorderColor("line2") end)
	search:SetScript("OnEscapePressed", function(self)
		self:SetText("")
		self:ClearFocus()
	end)
	search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	search:SetScript("OnTextChanged", function(self)
		local t = self:GetText() or ""
		hint:SetShown(t == "")
		if t ~= query then
			query = t
			refresh()
		end
	end)

	content = CreateFrame("Frame", nil, win)
	content:SetPoint("TOPLEFT", win, "TOPLEFT", 0, -(HEADER + SEARCH_H + 10))
	content:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 0, FOOTER)

	-- bas : sacs équipés, places libres, argent
	footer = CreateFrame("Frame", nil, win)
	footer:SetPoint("BOTTOMLEFT")
	footer:SetPoint("BOTTOMRIGHT")
	footer:SetHeight(FOOTER)
	local fline = Widgets:Line(footer, "line2")
	fline:SetPoint("TOPLEFT", 1, 0)
	fline:SetPoint("TOPRIGHT", -1, 0)
	for i = 1, (_G.NUM_BAG_SLOTS or 4) do
		local sb = CreateFrame("Button", nil, footer)
		sb:SetSize(20, 20)
		sb:SetPoint("LEFT", footer, "LEFT", PAD + (i - 1) * 24, 0)
		local e = sb:CreateTexture(nil, "BACKGROUND", nil, -8)
		e:SetAllPoints()
		e:SetColorTexture(T:RGB("label"))
		local ib = sb:CreateTexture(nil, "BACKGROUND", nil, -7)
		ib:SetPoint("TOPLEFT", 1, -1)
		ib:SetPoint("BOTTOMRIGHT", -1, 1)
		ib:SetColorTexture(T:RGB("tile"))
		sb.icon = sb:CreateTexture(nil, "ARTWORK")
		sb.icon:SetPoint("TOPLEFT", 2, -2)
		sb.icon:SetPoint("BOTTOMRIGHT", -2, 2)
		sb.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		sb:RegisterForDrag("LeftButton")
		local function useSlot(self)
			if not self.inv then return end
			if call(_G.CursorHasItem) then call(_G.PutItemInBag, self.inv) else call(_G.PickupBagFromSlot, self.inv) end
		end
		sb:SetScript("OnClick", useSlot)
		sb:SetScript("OnDragStart", function(self) if self.inv then call(_G.PickupBagFromSlot, self.inv) end end)
		sb:SetScript("OnReceiveDrag", useSlot)
		sb:SetScript("OnEnter", function(self)
			if not self.inv then return end
			local tip = _G.GameTooltip
			tip:SetOwner(self, "ANCHOR_TOP")
			---@diagnostic disable-next-line: missing-parameter
			if not tip:SetInventoryItem("player", self.inv) then tip:SetText(L.BG_EMPTY_SLOT) end
			tip:Show()
		end)
		sb:SetScript("OnLeave", function() _G.GameTooltip:Hide() end)
		bagSlots[i] = sb
	end
	freeText = Widgets:Text(footer, "small", "text2", "")
	moneyText = Widgets:Text(footer, "small", "text", "")
	moneyText:SetPoint("RIGHT", footer, "RIGHT", -PAD, 0)
	-- survol de l'argent : l'or de chaque perso du compte
	local moneyHit = CreateFrame("Frame", nil, footer)
	moneyHit:SetPoint("TOPLEFT", moneyText, "TOPLEFT", -4, 6)
	moneyHit:SetPoint("BOTTOMRIGHT", moneyText, "BOTTOMRIGHT", 4, -6)
	moneyHit:EnableMouse(true)
	moneyHit:SetScript("OnEnter", moneyTooltip)
	moneyHit:SetScript("OnLeave", function() _G.GameTooltip:Hide() end)

	win:SetScript("OnShow", function()
		refresh()
	end)
	win:SetScript("OnHide", function()
		search:SetText("")
		search:ClearFocus()
	end)
	placeWindow()
	win:SetSize(300, 200)
end

---------------------------------------------------------------------------
-- Ouvrir et fermer, à la place des sacs du jeu
---------------------------------------------------------------------------
local intent
local function want(what)
	if not el.on or not what then return end
	if intent == "toggle" then return end -- un basculement l'emporte sur les ouvertures et fermetures internes
	intent = what
	_G.C_Timer.After(0, function()
		local w = intent
		intent = nil
		if not win or not w then return end
		if w == "toggle" then
			win:SetShown(not win:IsShown())
		elseif w == "open" then
			win:Show()
		else
			win:Hide()
		end
	end)
end

local function isPlayerBagFrame(frame)
	if frame == _G.ContainerFrameCombinedBags then return true end
	local id = frame.GetID and frame:GetID()
	return type(id) == "number" and id >= 0 and id <= lastBag()
end

local hookedFrames = {}
local function hideGameBags()
	local frames = { _G.ContainerFrameCombinedBags }
	for i = 1, (_G.NUM_CONTAINER_FRAMES or 13) do frames[#frames + 1] = _G["ContainerFrame" .. i] end
	for _, frame in ipairs(frames) do
		if frame and not hookedFrames[frame] then
			hookedFrames[frame] = true
			frame:HookScript("OnShow", function(self)
				if el.on and isPlayerBagFrame(self) then self:Hide() end
			end)
		end
		if frame and frame:IsShown() and isPlayerBagFrame(frame) then frame:Hide() end
	end
end

local togglesHooked = false
local function hookToggles()
	if togglesHooked then return end
	togglesHooked = true
	local function hook(name, what)
		if type(_G[name]) == "function" then
			_G.hooksecurefunc(name, function(...)
				if type(what) == "function" then want(what(...)) else want(what) end
			end)
		end
	end
	local function forPlayerBag(state)
		return function(id) return (type(id) == "number" and id >= 0 and id <= lastBag()) and state or nil end
	end
	hook("ToggleAllBags", "toggle")
	hook("ToggleBackpack", "toggle")
	hook("ToggleBag", forPlayerBag("toggle"))
	hook("OpenAllBags", "open")
	hook("OpenBackpack", "open")
	hook("OpenBag", forPlayerBag("open"))
	hook("CloseAllBags", "close")
	hook("CloseBackpack", "close")
	hook("CloseBag", forPlayerBag("close"))
end

local function registerEdit()
	local E = UI.Edit
	if not E then return end
	E:Register({
		key = "bags.window", name = L.BG_TITLE_PLAIN, owner = L.BG_NAME, point = "BOTTOMRIGHT",
		get = function() return win end,
		hidden = L.BG_HIDDEN,
		getPos = function()
			local p = S().pos or DEFAULT_POS
			return p[1], p[2], p[3], p[4] or p[1]
		end,
		setPos = function(point, x, y)
			S().pos = point and { point, x, y, "CENTER" } or nil
			placeWindow()
		end,
		settings = function() UI.Window:Open("el:sacs") end,
	})
end

---------------------------------------------------------------------------
-- Rubrique de réglages (deux colonnes)
---------------------------------------------------------------------------
local COL_W, COL_GAP, ROW_H, GAP_ROWS, SLIDER_W = 350, 40, 44, 22, 120

local function buildPage(frame)
	local c = {}
	local rows = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
	local right = CreateFrame("Frame", nil, frame)
	right:SetPoint("TOPLEFT", frame, "TOPLEFT", COL_W + COL_GAP, 0)
	right:SetSize(COL_W, 10)
	local rows2 = Widgets:Rows(right, COL_W, ROW_H, GAP_ROWS)
	local function set(key)
		return function(v)
			S()[key] = v
			refresh()
		end
	end
	local function switch(key)
		c[key] = Widgets:Switch(frame, set(key))
		return c[key]
	end
	local function slider(key, min, max, step)
		c[key] = Widgets:Slider(frame, { min = min, max = max, step = step, width = SLIDER_W, value = S()[key],
			onChange = set(key) })
		return c[key]
	end
	rows:Section(L.BG_SEC_SORT)
	rows:Row(L.BG_CATEGORIES, L.BG_CATEGORIES_DESC, switch("categories"))
	rows:Row(L.BG_SPECIAL, L.BG_SPECIAL_DESC, switch("special"))
	rows:Gap()
	rows:Section(L.BG_SEC_LAYOUT)
	rows:Row(L.BG_PER, nil, slider("per", 6, 20, 1))
	rows:Row(L.BG_SIZE, nil, slider("size", 28, 52, 2))
	rows2:Section(L.BG_SEC_SHOW)
	rows2:Row(L.BG_ILVL, nil, switch("ilvl"))
	rows2:Row(L.BG_QUALITY, nil, switch("quality"))
	rows2:Row(L.BG_NEW, L.BG_NEW_DESC, switch("new"))
	rows2:Row(L.BG_QUEST, L.BG_QUEST_DESC, switch("quest"))
	frame.controls = c
end

local function showPage(frame)
	local s, c = S(), frame.controls
	for _, key in ipairs({ "per", "size" }) do c[key]:SetValue(s[key]) end
	for _, key in ipairs({ "categories", "special", "ilvl", "quality", "new", "quest" }) do
		c[key]:SetChecked(s[key] and true or false)
	end
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
el = UI.Elements:Register({
	key = "sacs",
	name = L.BG_NAME,
	desc = L.BG_DESC,
	order = 40,
	default = false,
	reload = true, -- les sacs du jeu ne reviennent qu'après un /reload
	settings = { categories = true, special = true, per = 10, size = 38, ilvl = true, quality = true, new = true,
		quest = true, slots = true }, -- et pos = { point, x, y, relPoint }
	page = { build = buildPage, onShow = showPage },
	Enable = function()
		build()
		hideGameBags()
		hookToggles()
		for _, event in ipairs({ "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "BAG_NEW_ITEMS_UPDATED",
			"QUEST_ACCEPTED", "QUEST_REMOVED", "UNIT_QUEST_LOG_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
			"BAG_CONTAINER_UPDATE" }) do
			pcall(UI.On, UI, event, el, requestRefresh)
		end
		noteMoney()
		UI:On("PLAYER_MONEY", el, function()
			noteMoney()
			requestRefresh()
		end)
		registerEdit()
		if dirty and win:IsShown() then refresh() end
	end,
	Disable = function()
		UI:OffAll(el)
		if win then win:Hide() end
		if UI.Edit then UI.Edit:Unregister("bags.window") end
	end,
})
