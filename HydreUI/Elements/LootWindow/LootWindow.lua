-- HydreUI · Fenêtre de butin (docs/maquette-ui-fenetre-butin.png, B, validée le 13/12/2026). À la place de la
-- fenêtre de butin du jeu (LootFrame : invisible et sans souris, jamais modifiée autrement ; elle reste ouverte
-- pour le jeu, Échap la ferme comme avant) : une fenêtre au style des sacs d'HydreUI, l'argent en tête, les objets
-- en cases carrées (liseré de qualité, or pour la quête), le nom au survol. Clic : le jeu ramasse (LootSlot) ;
-- Maj + clic : lien ; « Tout prendre ». Comme le jeu (là où il met sa fenêtre), au curseur ou à une place fixe (mode
-- édition). Ouverte seulement quand il faut choisir (0.47.2, idées vues dans EllesmereUI) : ramassage automatique du
-- jeu ou « ramasser tout de suite » (dès LOOT_READY, Maj : la fenêtre) : rien ne s'ouvre, sauf si quelque chose
-- reste (sac plein, objet en jet de groupe). Couper : /reload.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local LW = UI.LootWindowLogic
local BL = UI.BagsLogic

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local hooksecurefunc = _G.hooksecurefunc

local el
local function S() return el:Settings() end

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local r = { pcall(fn, ...) }
	if r[1] then return unpack(r, 2) end
end

local DEFAULT_POS = { "TOPLEFT", 300, -260, "TOPLEFT" }
local HEADER, PAD, GAP, MONEY_H, FOOTER, PER = 34, 12, 6, 30, 44, 5
local SLOT_ITEM, SLOT_MONEY = 1, 2

local built = false
local win, title, money, grid, footer, takeAll
local buttons = {}
local isOpen = false
local testing = false
local lastClicked
local auto = false -- ce butin est ramassé sans nous (le jeu ou « ramasser tout de suite ») : fenêtre si quelque chose reste
local autoTimer

local FAKE = {
	title = L.LW_FAKE_TITLE,
	money = 23714,
	items = {
		{ slot = 1, icon = "Interface\\Icons\\INV_Sword_39", name = L.LW_FAKE_1, quality = 4, count = 1 },
		{ slot = 2, icon = "Interface\\Icons\\INV_Jewelry_Ring_03", name = L.LW_FAKE_2, quality = 3, count = 1 },
		{ slot = 3, icon = "Interface\\Icons\\INV_Bracer_07", name = L.LW_FAKE_3, quality = 2, count = 1 },
		{ slot = 4, icon = "Interface\\Icons\\INV_Fabric_Silk_01", name = L.LW_FAKE_4, quality = 1, count = 7 },
		{ slot = 5, icon = "Interface\\Icons\\INV_Misc_Bone_01", name = L.LW_FAKE_5, quality = 0, count = 3 },
		{ slot = 6, icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", name = L.LW_FAKE_6, quality = 1,
			count = 1, quest = true },
	},
}

local function alpha() return (S().alpha or 95) / 100 end
local function size() return S().iconSize or 40 end

---------------------------------------------------------------------------
-- Fenêtre du jeu : invisible et sans souris (comme les fenêtres de jet)
---------------------------------------------------------------------------
local muted = false

local function noMouse(f, depth)
	if depth > 5 or not f or (f.IsForbidden and f:IsForbidden()) then return end
	if f.EnableMouse then pcall(f.EnableMouse, f, false) end
	if f.EnableMouseWheel then pcall(f.EnableMouseWheel, f, false) end
	for _, child in ipairs({ f:GetChildren() }) do noMouse(child, depth + 1) end
end

-- Son fondu d'ouverture (animation) remettait sa transparence sans passer par SetAlpha (vu en jeu, 0.46.3) : arrêté
-- dès qu'il démarre ; ses lignes d'objets, faites un peu après l'ouverture : la souris leur est retirée encore une
-- fois juste après, et à chaque changement du butin.
local hookedAnims = {}

local function stopAnims(f, depth)
	if depth > 2 or not f or (f.IsForbidden and f:IsForbidden()) then return end
	if f.GetAnimationGroups then
		for _, ag in ipairs({ f:GetAnimationGroups() }) do
			if not hookedAnims[ag] then
				hookedAnims[ag] = true
				ag:HookScript("OnPlay", function(self)
					if el.on then
						self:Stop()
						local lf = _G.LootFrame
						if lf then lf:SetAlpha(0) end
					end
				end)
			end
			if ag:IsPlaying() then ag:Stop() end
		end
	end
	for _, child in ipairs({ f:GetChildren() }) do stopAnims(child, depth + 1) end
end

-- Hors de l'écran (0.47.3 : la transparence ne suffisait pas, on la voyait encore) : elle reste ouverte pour le jeu,
-- mais loin à gauche de l'écran ; la place que le jeu lui donne est notée (« Comme le jeu »).
local gamePoint -- { point, relatif, point relatif, x, y } donné par le jeu
local parking = false

local function park(f)
	if parking then return end
	parking = true
	pcall(f.SetClampedToScreen, f, false)
	f:ClearAllPoints()
	f:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -4000, 0)
	parking = false
end

local function hideGame(f)
	stopAnims(f, 0)
	f:SetAlpha(0)
	noMouse(f, 0)
	park(f)
end

local function muteGame()
	local f = _G.LootFrame
	if not f or (f.IsForbidden and f:IsForbidden()) then return end
	if not muted then
		muted = true
		-- sa place d'origine, avant la première mise hors de l'écran
		local p = { f:GetPoint(1) }
		if p[1] then gamePoint = p end
		hooksecurefunc(f, "SetPoint", function(self, ...)
			if parking or not el.on then return end
			gamePoint = { ... }
			park(self)
		end)
		hooksecurefunc(f, "SetAlpha", function(self, a) if a ~= 0 and el.on then self:SetAlpha(0) end end)
		f:HookScript("OnShow", function(self)
			if el.on then
				hideGame(self)
				_G.C_Timer.After(0, function() if el.on then hideGame(self) end end)
			end
		end)
	end
	hideGame(f)
end

---------------------------------------------------------------------------
-- Lecture du butin
---------------------------------------------------------------------------
local function moneyString(copper)
	local out = {}
	for _, part in ipairs(BL.Money(copper)) do
		local value, kind = part[1], part[2]
		local col = T:Color(kind)
		local coin = ("|T%s:0:0:0:0:64:64:0:64:0:64:%d:%d:%d|t"):format(T.tex.coin, math.floor(col.r * 255 + 0.5),
			math.floor(col.g * 255 + 0.5), math.floor(col.b * 255 + 0.5))
		out[#out + 1] = tostring(value) .. " " .. coin
	end
	return table.concat(out, "  ")
end

-- » { title, money (cuivre ou texte du jeu), moneySlot, items = { { slot, icon, name, quality, count, quest,
--     locked, currency } } }
local function read()
	if testing then return FAKE end
	local d = { items = {} }
	local n = call(_G.GetNumLootItems) or 0
	for slot = 1, n do
		local kind = call(_G.GetLootSlotType, slot)
		local icon, name, count, currencyID, quality, locked, isQuest, questID, isActive =
			call(_G.GetLootSlotInfo, slot)
		if kind == SLOT_MONEY then
			d.moneySlot = slot
			d.money = LW.ParseMoney(name, _G.GOLD_AMOUNT, _G.SILVER_AMOUNT, _G.COPPER_AMOUNT)
				or (type(name) == "string" and name:gsub("\n", " ") or nil)
		elseif icon then
			d.items[#d.items + 1] = { slot = slot, icon = icon, name = name, quality = quality, count = count,
				quest = (isQuest or (questID and questID > 0)) and true or false, locked = locked,
				starts = questID and questID > 0 and not isActive, currency = currencyID ~= nil }
		end
	end
	local dead = call(_G.UnitIsDead, "target")
	local who = dead and call(_G.GetUnitName, "target", true)
	d.title = (type(who) == "string" and who ~= "") and who or L.LW_TITLE
	return d
end

---------------------------------------------------------------------------
-- Cases
---------------------------------------------------------------------------
local function tooltip(self)
	local tip = _G.GameTooltip
	tip:SetOwner(self, "ANCHOR_RIGHT")
	if testing then
		local it = self.item
		tip:AddLine(it.name, T:RGB("q" .. math.min(7, it.quality or 1)))
	elseif self.item.currency and tip.SetLootCurrency then
		pcall(tip.SetLootCurrency, tip, self.item.slot)
	else
		pcall(tip.SetLootItem, tip, self.item.slot)
	end
	tip:Show()
end

local function flash(b)
	b.edge:SetColorTexture(T:RGB("loss"))
	_G.C_Timer.After(0.6, function() if b.item then b:Paint() end end)
end

local function onClick(self)
	local it = self.item
	if not it or testing then return end
	if _G.IsModifiedClick and _G.IsModifiedClick() then
		local link = call(_G.GetLootSlotLink, it.slot)
		if link and _G.HandleModifiedItemClick then _G.HandleModifiedItemClick(link) end
		return
	end
	lastClicked = self
	call(_G.LootSlot, it.slot)
end

local function newButton(i)
	local b = CreateFrame("Button", nil, grid)
	b.edge = b:CreateTexture(nil, "BACKGROUND", nil, -8)
	b.edge:SetAllPoints()
	b.bg = b:CreateTexture(nil, "BACKGROUND", nil, -7)
	b.bg:SetPoint("TOPLEFT", 1, -1)
	b.bg:SetPoint("BOTTOMRIGHT", -1, 1)
	b.bg:SetColorTexture(T:RGB("tile"))
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 2, -2)
	b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.hl = b:CreateTexture(nil, "HIGHLIGHT")
	b.hl:SetAllPoints(b.icon)
	b.hl:SetColorTexture(1, 1, 1, 0.1)
	b.count = b:CreateFontString(nil, "OVERLAY")
	b.count:SetPoint("BOTTOMRIGHT", -3, 3)
	b.starts = b:CreateTexture(nil, "OVERLAY")
	b.starts:SetTexture(T.tex.dot)
	b.starts:SetVertexColor(T:RGB("gold"))
	b.starts:SetSize(10, 10)
	b.starts:SetPoint("TOPLEFT", 3, -3)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", tooltip)
	b:SetScript("OnLeave", function() _G.GameTooltip:Hide() end)
	function b:Paint()
		local it = self.item
		local edge = "label"
		if type(it.quality) == "number" and it.quality >= 2 then edge = "q" .. math.min(7, it.quality) end
		if it.quest then edge = "gold" end
		self.edge:SetColorTexture(T:RGB(edge))
		self.icon:SetTexture(it.icon)
		self.icon:SetDesaturated(it.locked and true or false)
		self.icon:SetAlpha((S().greyLast and it.quality == 0) and 0.55 or 1)
		self.count:SetText((it.count or 0) > 1 and it.count or "")
		self.starts:SetShown(it.starts and true or false)
	end
	buttons[i] = b
	return b
end

---------------------------------------------------------------------------
-- Disposition
---------------------------------------------------------------------------
local function placeAtCursor()
	local x, y = _G.GetCursorPosition()
	local s = UIParent:GetEffectiveScale()
	x, y = x / s, y / s
	-- la première case sous la souris
	local dx = PAD + size() / 2
	local dy = HEADER + (money:IsShown() and MONEY_H or 0) + 8 + size() / 2
	win:ClearAllPoints()
	win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x - dx, y + dy)
end

local function place()
	if not win then return end
	local where = S().place
	if where == "cursor" and not testing then
		placeAtCursor()
		return
	end
	if where == "game" and not testing and gamePoint then
		-- là où le jeu met sa fenêtre (il suit son réglage « butin sous la souris »)
		local gp = gamePoint
		win:ClearAllPoints()
		if not pcall(win.SetPoint, win, gp[1], gp[2] or UIParent, gp[3] or gp[1], gp[4] or 0, gp[5] or 0) then
			win:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 300, -260)
		end
		return
	end
	local p = S().pos or DEFAULT_POS
	win:ClearAllPoints()
	win:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
end

local function refresh()
	if not built then return end
	local d = read()
	local items = LW.Order(d.items, S().greyLast)
	if #items == 0 and not d.money then
		win:Hide()
		return
	end
	title:SetText(T:Upper(d.title))
	win.bg:SetColorTexture(T:RGB("bg"))
	win.bg:SetAlpha(alpha())
	-- argent
	local hasMoney = d.money ~= nil
	money:SetShown(hasMoney)
	if hasMoney then
		money.text:SetText(type(d.money) == "number" and moneyString(d.money) or d.money)
		money.slot = d.moneySlot
	end
	-- cases
	local s = size()
	for _, b in ipairs(buttons) do b:Hide() end
	for i, it in ipairs(items) do
		local b = buttons[i] or newButton(i)
		b.item = it
		b:SetSize(s, s)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", grid, "TOPLEFT", ((i - 1) % PER) * (s + GAP), -math.floor((i - 1) / PER) * (s + GAP))
		T:SetFontSize(b.count, "text", math.max(8, math.floor(s * 0.3 + 0.5)), nil, "OUTLINE")
		b.count:SetTextColor(1, 1, 1)
		b:Paint()
		b:Show()
	end
	local cols, rows = LW.Grid(#items, PER)
	local gw = math.max(cols, 3) * (s + GAP) - GAP
	local gh = rows > 0 and rows * (s + GAP) - GAP or 0
	grid:ClearAllPoints()
	grid:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -(HEADER + (hasMoney and MONEY_H or 0) + 8))
	grid:SetSize(math.max(1, gw), math.max(1, gh))
	local showAll = S().takeAll and #items > 0
	footer:SetShown(showAll)
	local w = math.max(gw + PAD * 2, title:GetStringWidth() + PAD * 2 + 40, 200)
	local h = HEADER + (hasMoney and MONEY_H or 0) + 8 + gh + (gh > 0 and 12 or 4) + (showAll and FOOTER or 0)
	win:SetSize(math.ceil(w), math.ceil(h))
end

local function takeEverything()
	if testing then return end
	local n = call(_G.GetNumLootItems) or 0
	for slot = n, 1, -1 do call(_G.LootSlot, slot) end
end

local function close()
	if testing then return end
	if isOpen then call(_G.CloseLoot) end
	win:Hide()
end

local function build()
	if built then return end
	built = true
	win = CreateFrame("Frame", "HydreUILootWindow", UIParent)
	win:SetFrameStrata("HIGH")
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	win:EnableMouse(true)
	win:Hide()
	win.bg = win:CreateTexture(nil, "BACKGROUND", nil, -8)
	win.bg:SetAllPoints()
	Widgets:Border(win, "line2")
	local line = Widgets:Line(win, "line2")
	line:SetPoint("TOPLEFT", 1, -HEADER)
	line:SetPoint("TOPRIGHT", -1, -HEADER)
	title = Widgets:Label(win, "")
	title:SetPoint("LEFT", win, "TOPLEFT", PAD, -HEADER / 2)
	local x = Widgets:IconButton(win, T.tex.close, 12, "accent")
	x:SetColor("accent", "white")
	x:SetPoint("RIGHT", win, "TOPRIGHT", -8, -HEADER / 2)
	x:SetScript("OnClick", close)
	-- argent : un clic le ramasse
	money = CreateFrame("Button", nil, win)
	money:SetPoint("TOPLEFT", PAD, -HEADER - 4)
	money:SetPoint("TOPRIGHT", -PAD, -HEADER - 4)
	money:SetHeight(MONEY_H - 4)
	money.text = Widgets:Text(money, "text", "text")
	money.text:SetPoint("LEFT")
	money:SetScript("OnClick", function(self)
		if self.slot and not testing then call(_G.LootSlot, self.slot) end
	end)
	grid = CreateFrame("Frame", nil, win)
	footer = CreateFrame("Frame", nil, win)
	footer:SetPoint("BOTTOMLEFT")
	footer:SetPoint("BOTTOMRIGHT")
	footer:SetHeight(FOOTER)
	local fl = Widgets:Line(footer, "line2")
	fl:SetPoint("TOPLEFT", 1, 0)
	fl:SetPoint("TOPRIGHT", -1, 0)
	takeAll = Widgets:Button(footer, L.LW_TAKE_ALL, true, takeEverything)
	takeAll:SetPoint("RIGHT", footer, "RIGHT", -PAD, -1)
end

---------------------------------------------------------------------------
-- Évènements
---------------------------------------------------------------------------
local function open()
	if not isOpen then return end
	muteGame()
	refresh()
	if (call(_G.GetNumLootItems) or 0) == 0 then return end
	place()
	win:Show()
end

-- Ramassé sans nous : la fenêtre seulement si quelque chose reste après un moment (sac plein, objet en jet de groupe,
-- confirmation) ; « sac plein » l'ouvre aussitôt
local function waitAuto()
	auto = true
	if autoTimer then autoTimer:Cancel() end
	autoTimer = _G.C_Timer.NewTimer(0.8, function()
		autoTimer = nil
		if isOpen and auto then
			auto = false
			open()
		end
	end)
end

local function takeAllNow()
	local n = call(_G.GetNumLootItems) or 0
	if n == 0 then
		call(_G.CloseLoot) -- rien à prendre : le butin ne se fermerait jamais tout seul
		return
	end
	for slot = 1, n do
		_G.C_Timer.After(0.05 * (slot - 1), function() if isOpen then call(_G.LootSlot, slot) end end)
	end
end

-- Butin prêt (avant l'ouverture des fenêtres) : « ramasser tout de suite », sauf Maj ou ramassage du jeu
local function onReady(autoLoot)
	isOpen = true
	if autoLoot then
		waitAuto()
	elseif S().fastLoot and not _G.IsShiftKeyDown() then
		waitAuto()
		takeAllNow()
	end
end

local function onOpened(autoLoot)
	isOpen = true
	if autoLoot or auto then
		if not auto then waitAuto() end
	else
		open()
	end
end

local function onClosed()
	isOpen = false
	auto = false
	if autoTimer then
		autoTimer:Cancel()
		autoTimer = nil
	end
	lastClicked = nil
	if win and not testing then win:Hide() end
end

local function onSlotChanged()
	local f = _G.LootFrame
	if f and el.on then hideGame(f) end
	if isOpen and win and win:IsShown() then refresh() end
end

local function onError(_, message)
	if not (message and message == _G.ERR_INV_FULL) then return end
	if auto and isOpen then
		-- sac plein pendant un ramassage sans nous : la fenêtre, pour voir ce qui reste
		auto = false
		if autoTimer then
			autoTimer:Cancel()
			autoTimer = nil
		end
		open()
	elseif lastClicked and lastClicked:IsShown() then
		flash(lastClicked)
	end
end

---------------------------------------------------------------------------
-- Mode édition (place fixe) et mode test
---------------------------------------------------------------------------
local function registerEdit()
	local E = UI.Edit
	if not E then return end
	E:Register({
		key = "lootwindow", name = L.LW_NAME, owner = L.LW_NAME, point = "TOPLEFT",
		get = function() return win end,
		offered = function() return S().place == "fixed" end,
		hidden = L.LW_HIDDEN,
		getPos = function()
			local p = S().pos or DEFAULT_POS
			return p[1], p[2], p[3], p[4] or p[1]
		end,
		setPos = function(point, px, py)
			S().pos = point and { point, px, py, "CENTER" } or nil
			place()
		end,
		settings = function() UI.Window:Open("el:fenetrebutin") end,
	})
	E:OnTest("lootwindow", function(on)
		testing = on and true or false
		if testing then
			refresh()
			place()
			win:Show()
		elseif not isOpen then
			win:Hide()
		else
			open()
		end
	end)
end

---------------------------------------------------------------------------
-- Réglages
---------------------------------------------------------------------------
local COL_W, COL_GAP, ROW_H, GAP_ROWS, SLIDER_W = 350, 40, 44, 22, 120

local function apply()
	if built and win:IsShown() then refresh() end
end

local function buildPage(frame)
	local c = {}
	-- rangé sous « Habillage » : l'élément s'allume en tête de sa page
	local top = Widgets:Rows(frame, COL_W * 2 + COL_GAP, ROW_H, GAP_ROWS)
	c.on = Widgets:Switch(frame, function(v)
		if UI.Elements:Set("fenetrebutin", v) then UI:Print(L.RELOAD_NEEDED) end
	end)
	top:Row(L.UF_SHOW, el.desc, c.on)
	local body = CreateFrame("Frame", nil, frame)
	body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(ROW_H + GAP_ROWS))
	body:SetSize(COL_W * 2 + COL_GAP, 10)
	local rows1 = Widgets:Rows(body, COL_W, ROW_H, GAP_ROWS)
	local right = CreateFrame("Frame", nil, body)
	right:SetPoint("TOPLEFT", body, "TOPLEFT", COL_W + COL_GAP, 0)
	right:SetSize(COL_W, 10)
	local rows2 = Widgets:Rows(right, COL_W, ROW_H, GAP_ROWS)
	rows1:Section(L.LW_NAME)
	c.place = Widgets:Choice(frame, { { "game", L.LW_PLACE_GAME }, { "cursor", L.LW_PLACE_CURSOR },
		{ "fixed", L.LW_PLACE_FIXED } }, function(v)
		S().place = v
	end)
	rows1:Row(L.LW_PLACE, L.LW_PLACE_DESC, c.place)
	c.iconSize = Widgets:Slider(frame, { min = 28, max = 60, step = 2, width = SLIDER_W, value = S().iconSize,
		onChange = function(v)
			S().iconSize = v
			apply()
		end })
	rows1:Row(L.LW_ICON, nil, c.iconSize)
	c.alpha = Widgets:Slider(frame, { min = 30, max = 100, step = 5, width = SLIDER_W, value = S().alpha,
		format = function(v) return ("%d %%"):format(v) end,
		onChange = function(v)
			S().alpha = v
			apply()
		end })
	rows1:Row(L.LW_ALPHA, L.LW_ALPHA_DESC, c.alpha)
	rows2:Section(L.LW_SEC_TAKE)
	c.fastLoot = Widgets:Switch(frame, function(v) S().fastLoot = v end)
	rows2:Row(L.LW_FAST, L.LW_FAST_DESC, c.fastLoot)
	c.takeAll = Widgets:Switch(frame, function(v)
		S().takeAll = v
		apply()
	end)
	rows2:Row(L.LW_TAKE_ALL_ROW, nil, c.takeAll)
	c.greyLast = Widgets:Switch(frame, function(v)
		S().greyLast = v
		apply()
	end)
	rows2:Row(L.LW_GREY, L.LW_GREY_DESC, c.greyLast)
	frame.controls = c
end

local function showPage(frame)
	local c = frame.controls
	c.on:SetChecked(UI.Elements:IsWanted("fenetrebutin"))
	c.place:SetValue(S().place)
	c.iconSize:SetValue(S().iconSize)
	c.alpha:SetValue(S().alpha)
	c.takeAll:SetChecked(S().takeAll and true or false)
	c.greyLast:SetChecked(S().greyLast and true or false)
	c.fastLoot:SetChecked(S().fastLoot and true or false)
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
el = UI.Elements:Register({
	key = "fenetrebutin",
	name = L.LW_NAME,
	desc = L.LW_DESC,
	order = 49,
	parent = "habillage", -- rangé sous « Habillage » (0.48.0)
	default = false,
	reload = true, -- fenêtre du jeu rendue après un /reload
	settings = { place = "game", iconSize = 40, alpha = 95, takeAll = true, greyLast = true, fastLoot = true },
	-- et pos = { point, x, y, relPoint }
	page = { build = buildPage, onShow = showPage },
	Enable = function()
		build()
		muteGame()
		-- 0.47.2 : nouvelle place par défaut « comme le jeu » (avant : au curseur), une fois
		if not S().placeV then
			S().placeV = 1
			if S().place == "cursor" then S().place = "game" end
		end
		pcall(UI.On, UI, "LOOT_READY", el, onReady)
		UI:On("LOOT_OPENED", el, onOpened)
		UI:On("LOOT_CLOSED", el, onClosed)
		UI:On("LOOT_SLOT_CLEARED", el, onSlotChanged)
		pcall(UI.On, UI, "LOOT_SLOT_CHANGED", el, onSlotChanged)
		UI:On("UI_ERROR_MESSAGE", el, onError)
		registerEdit()
	end,
	Disable = function()
		UI:OffAll(el)
		if win then win:Hide() end
		testing = false
		if UI.Edit then
			UI.Edit:OffTest("lootwindow")
			UI.Edit:Unregister("lootwindow")
		end
	end,
})
