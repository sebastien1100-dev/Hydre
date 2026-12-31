-- HydreUI · Fenêtre des marchands (docs/maquette-ui-marchand.png, A, validée le 13/12/2026). À la place de la
-- fenêtre du jeu (MerchantFrame : invisible et sans souris, jamais modifiée autrement ; elle reste ouverte pour le
-- jeu : vente par clic droit dans les sacs, Échap, panneaux d'Hydre collés à elle) : une fenêtre au style des sacs,
-- posée exactement sur elle (même place, même taille). Onglets Acheter / Racheter, liste en deux colonnes qui défile
-- (case carrée au liseré de qualité, nom, prix en pièces), ton or et « Réparer » en bas.
-- Clic droit : acheter (le jeu achète, BuyMerchantItem) ; Maj + clic droit : combien ; clic gauche : prendre l'objet
-- (à poser dans un sac) ; Maj ou Ctrl + clic gauche : lien, cabine d'essayage. Couper : /reload.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local ML = UI.MerchantLogic
local BL = UI.BagsLogic

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local hooksecurefunc = _G.hooksecurefunc

local el

local function call(fn, ...)
	if type(fn) ~= "function" then return nil end
	local r = { pcall(fn, ...) }
	if r[1] then return unpack(r, 2) end
end

local issecret = _G.issecretvalue or function() return false end
local function plain(v)
	if v == nil or issecret(v) then return nil end
	return v
end

local HEADER, TABS_H, FOOTER, PAD, GAPC, ROW, ICON = 34, 30, 40, 12, 12, 46, 32

local function sellCursor()
	local kind = call(_G.GetCursorInfo)
	if kind == "item" then
		call(_G.PickupMerchantItem, 0)
		return true
	end
end

local built = false
local win, title, tabs, scroll, footer, moneyText, repairBtn
local rows = {}
local tab = "buy"

---------------------------------------------------------------------------
-- Fenêtre du jeu : invisible et sans souris (comme la fenêtre de butin)
---------------------------------------------------------------------------
local muted = false

local function noMouse(f, depth)
	if depth > 6 or not f or (f.IsForbidden and f:IsForbidden()) then return end
	if f.EnableMouse then pcall(f.EnableMouse, f, false) end
	if f.EnableMouseWheel then pcall(f.EnableMouseWheel, f, false) end
	for _, child in ipairs({ f:GetChildren() }) do noMouse(child, depth + 1) end
end

local function muteGame()
	local f = _G.MerchantFrame
	if not f or (f.IsForbidden and f:IsForbidden()) then return end
	if not muted then
		muted = true
		hooksecurefunc(f, "SetAlpha", function(self, a) if a ~= 0 and el.on then self:SetAlpha(0) end end)
		f:HookScript("OnShow", function(self)
			if el.on then
				self:SetAlpha(0)
				noMouse(self, 0)
			end
		end)
	end
	f:SetAlpha(0)
	noMouse(f, 0)
end

---------------------------------------------------------------------------
-- Lecture
---------------------------------------------------------------------------
local function coinTex(kind)
	local col = T:Color(kind)
	return ("|T%s:0:0:0:0:64:64:0:64:0:64:%d:%d:%d|t"):format(T.tex.coin, math.floor(col.r * 255 + 0.5),
		math.floor(col.g * 255 + 0.5), math.floor(col.b * 255 + 0.5))
end

local function moneyString(copper)
	local out = {}
	for _, part in ipairs(BL.Money(copper)) do
		local v = _G.BreakUpLargeNumbers and part[2] == "gold" and _G.BreakUpLargeNumbers(part[1]) or tostring(part[1])
		out[#out + 1] = v .. " " .. coinTex(part[2])
	end
	return table.concat(out, " ")
end

local function money() return plain(call(_G.GetMoney)) or 0 end

local function qualityOf(link)
	if type(link) ~= "string" then return nil end
	local CI = _G.C_Item
	local q = plain(call(CI and CI.GetItemQualityByID, link))
	if type(q) ~= "number" then
		local _, _, q2 = call(CI and CI.GetItemInfo, link)
		q = plain(q2)
	end
	return type(q) == "number" and q or nil
end

-- Coût en jetons (objets ou monnaies) : « 3 |T...|t 1 |T...|t »
local function extendedCost(i)
	local n = plain(call(_G.GetMerchantItemCostInfo, i)) or 0
	local out = {}
	for k = 1, type(n) == "number" and n or 0 do
		local tex, value = call(_G.GetMerchantItemCostItem, i, k)
		if plain(tex) and plain(value) then out[#out + 1] = ("%d |T%s:0|t"):format(value, tex) end
	end
	return table.concat(out, " ")
end

-- » { { index, name, icon, price, priceText, extra, quality, usable, link, ext } }
local function readBuy()
	local MF = _G.C_MerchantFrame
	local n = plain(call(_G.GetMerchantNumItems)) or 0
	local out = {}
	for i = 1, type(n) == "number" and n or 0 do
		local info = call(MF and MF.GetItemInfo, i)
		if type(info) == "table" then
			local link = plain(call(_G.GetMerchantItemLink, i))
			local price = plain(info.price) or 0
			local ext = plain(info.hasExtendedCost) and true or false
			local text = ""
			if price > 0 then text = moneyString(price) end
			if ext then text = (text ~= "" and (text .. " ") or "") .. extendedCost(i) end
			out[#out + 1] = { index = i, name = plain(info.name), icon = plain(info.texture), price = price,
				priceText = text, ext = ext, link = link, quality = qualityOf(link),
				usable = plain(info.isUsable) ~= false,
				extra = ML.Extra(plain(info.stackCount), plain(info.numAvailable), L.MC_STOCK) }
		end
	end
	return out
end

local function readBuyback()
	local MF = _G.C_MerchantFrame
	local n = plain(call(_G.GetNumBuybackItems)) or 0
	local out = {}
	for i = 1, type(n) == "number" and n or 0 do
		local name, icon, price, quantity, _, usable = call(_G.GetBuybackItemInfo or (MF and MF.GetBuybackItemInfo), i)
		if type(name) == "table" then -- forme « table » éventuelle
			local t = name
			name, icon, price, quantity, usable = t.name, t.texture, t.price, t.quantity, t.isUsable
		end
		local link = plain(call(_G.GetBuybackItemLink, i))
		if plain(icon) then
			out[#out + 1] = { index = i, buyback = true, name = plain(name), icon = plain(icon),
				price = plain(price) or 0, priceText = moneyString(plain(price) or 0), link = link,
				quality = qualityOf(link), usable = plain(usable) ~= false,
				extra = (plain(quantity) or 1) > 1 and ("x" .. quantity) or "" }
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Lignes
---------------------------------------------------------------------------
local function tooltip(self)
	local it = self.item
	if not it then return end
	local tip = _G.GameTooltip
	tip:SetOwner(self, "ANCHOR_RIGHT")
	if it.buyback then
		pcall(tip.SetBuybackItem, tip, it.index)
	else
		pcall(tip.SetMerchantItem, tip, it.index)
	end
	tip:Show()
end

local function splitBuy(self)
	local it = self.item
	local max = plain(call(_G.GetMerchantItemMaxStack, it.index)) or 1
	local SF = _G.StackSplitFrame
	if not SF or max <= 1 then
		call(_G.BuyMerchantItem, it.index)
		return
	end
	self.SplitStack = function(_, n) if n and n > 0 then call(_G.BuyMerchantItem, it.index, n) end end
	if SF.OpenStackSplitFrame then
		pcall(SF.OpenStackSplitFrame, SF, max, self, "BOTTOMLEFT", "TOPLEFT")
	elseif _G.OpenStackSplitFrame then
		pcall(_G.OpenStackSplitFrame, max, self, "BOTTOMLEFT", "TOPLEFT")
	end
end

local function buy(it)
	if it.ext then
		-- payé en jetons : demander d'abord (comme le jeu)
		local dlg = _G.StaticPopup_Show("HYDREUI_MERCHANT_TOKEN", it.name or "", it.priceText or "")
		if dlg then dlg.data = it.index end
		return
	end
	call(_G.BuyMerchantItem, it.index)
end

local function onClick(self, button)
	local it = self.item
	if not it or sellCursor() then return end
	if it.buyback then
		call(_G.BuybackItem, it.index)
		return
	end
	if button == "RightButton" then
		if _G.IsShiftKeyDown() then splitBuy(self) else buy(it) end
		return
	end
	if _G.IsModifiedClick and _G.IsModifiedClick() and it.link and _G.HandleModifiedItemClick then
		_G.HandleModifiedItemClick(it.link)
		return
	end
	call(_G.PickupMerchantItem, it.index)
end

local function newRow(i)
	local r = CreateFrame("Button", nil, scroll.child)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r:RegisterForDrag("LeftButton")
	r.hl = r:CreateTexture(nil, "BACKGROUND")
	r.hl:SetAllPoints()
	r.hl:SetColorTexture(1, 1, 1, 0.04)
	r.hl:Hide()
	r.edge = r:CreateTexture(nil, "BORDER")
	r.edge:SetSize(ICON, ICON)
	r.edge:SetPoint("LEFT", 0, 0)
	r.bg = r:CreateTexture(nil, "BORDER", nil, 1)
	r.bg:SetPoint("TOPLEFT", r.edge, "TOPLEFT", 1, -1)
	r.bg:SetPoint("BOTTOMRIGHT", r.edge, "BOTTOMRIGHT", -1, 1)
	r.bg:SetColorTexture(T:RGB("tile"))
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetPoint("TOPLEFT", r.edge, "TOPLEFT", 2, -2)
	r.icon:SetPoint("BOTTOMRIGHT", r.edge, "BOTTOMRIGHT", -2, 2)
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.red = r:CreateTexture(nil, "ARTWORK", nil, 1)
	r.red:SetAllPoints(r.icon)
	local lr, lg, lb = T:RGB("loss")
	r.red:SetColorTexture(lr, lg, lb, 0.35)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", r.edge, "TOPRIGHT", 8, -1)
	r.name:SetPoint("RIGHT", r, "RIGHT", -2, 0)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.price = Widgets:Text(r, "small", "text")
	r.price:SetPoint("BOTTOMLEFT", r.edge, "BOTTOMRIGHT", 8, 1)
	r.extra = Widgets:Text(r, "small", "text3")
	r.extra:SetPoint("LEFT", r.price, "RIGHT", 6, 0)
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT", 0, -6)
	line:SetPoint("BOTTOMRIGHT", 0, -6)
	r:SetScript("OnClick", onClick)
	r:SetScript("OnReceiveDrag", sellCursor)
	r:SetScript("OnDragStart", function(self)
		if self.item and not self.item.buyback then call(_G.PickupMerchantItem, self.item.index) end
	end)
	r:SetScript("OnEnter", function(self)
		self.hl:Show()
		tooltip(self)
	end)
	r:SetScript("OnLeave", function(self)
		self.hl:Hide()
		_G.GameTooltip:Hide()
	end)
	rows[i] = r
	return r
end

local function paintRow(r, it, m)
	r.item = it
	local q = it.quality
	local edge = (type(q) == "number" and q >= 2) and ("q" .. math.min(7, q)) or "label"
	r.edge:SetColorTexture(T:RGB(edge))
	r.icon:SetTexture(it.icon)
	r.red:SetShown(not it.usable)
	r.name:SetText(it.name or "")
	r.name:SetTextColor(T:RGB(not it.usable and "loss" or ((type(q) == "number" and q >= 1) and ("q" .. math.min(7, q))
		or "text")))
	r.price:SetText(it.priceText)
	r.price:SetTextColor(T:RGB(ML.TooExpensive(it.price, m) and "loss" or "text"))
	r.extra:SetText(it.extra or "")
end

---------------------------------------------------------------------------
-- Disposition
---------------------------------------------------------------------------
local function refresh()
	if not built or not win:IsShown() then return end
	local list = tab == "buyback" and readBuyback() or readBuy()
	local m = money()
	local w = win:GetWidth() - PAD * 2
	local colW = math.floor((w - GAPC - 8) / 2)
	for _, r in ipairs(rows) do r:Hide() end
	for i, it in ipairs(list) do
		local r = rows[i] or newRow(i)
		local row, col = ML.Cell(i, 2)
		r:SetSize(colW, ROW - 12)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", scroll.child, "TOPLEFT", col * (colW + GAPC), -(row * ROW + 6))
		paintRow(r, it, m)
		r:Show()
	end
	scroll:SetContentHeight(math.ceil(#list / 2) * ROW + 6)
	moneyText:SetText(moneyString(m))
	-- réparer
	local can = plain(call(_G.CanMerchantRepair))
	local cost = plain(call(_G.GetRepairAllCost)) or 0
	repairBtn:SetShown(can and cost > 0 and true or false)
	if can and cost > 0 then
		repairBtn.label:SetText(L.MC_REPAIR:format(moneyString(cost)))
		repairBtn:SetWidth(math.ceil(repairBtn.label:GetStringWidth()) + 28)
		repairBtn.label:SetTextColor(T:RGB(cost > m and "loss" or "accent"))
	end
end

local function setTitle()
	local name = plain(call(_G.UnitName, "npc"))
	title:SetText(T:Upper(type(name) == "string" and name or L.MC_NAME))
end

local function build()
	if built then return end
	built = true
	win = CreateFrame("Frame", "HydreUIMerchant", UIParent)
	win:SetFrameStrata("HIGH")
	win:SetToplevel(true)
	win:EnableMouse(true)
	win:Hide()
	local bg = win:CreateTexture(nil, "BACKGROUND", nil, -8)
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(win, "line2")
	local hline = Widgets:Line(win, "line2")
	hline:SetPoint("TOPLEFT", 1, -HEADER)
	hline:SetPoint("TOPRIGHT", -1, -HEADER)
	title = Widgets:Label(win, "")
	title:SetPoint("LEFT", win, "TOPLEFT", PAD, -HEADER / 2)
	title:SetPoint("RIGHT", win, "TOPRIGHT", -34, 0)
	title:SetJustifyH("LEFT")
	title:SetWordWrap(false)
	local x = Widgets:IconButton(win, T.tex.close, 12, "accent")
	x:SetColor("accent", "white")
	x:SetPoint("RIGHT", win, "TOPRIGHT", -8, -HEADER / 2)
	x:SetScript("OnClick", function() call(_G.CloseMerchant) end)
	tabs = Widgets:Tabs(win, 200, { { "buy", L.MC_BUY }, { "buyback", L.MC_BUYBACK } }, function(v)
		tab = v
		scroll:SetVerticalScroll(0)
		refresh()
	end)
	tabs:SetPoint("TOPLEFT", PAD - 8, -HEADER - 2)
	tabs:SetValue(tab)
	scroll = Widgets:Scroll(win)
	scroll:SetPoint("TOPLEFT", PAD, -(HEADER + TABS_H + 6))
	scroll:SetPoint("BOTTOMRIGHT", -PAD - 6, FOOTER + 4)
	footer = CreateFrame("Frame", nil, win)
	footer:SetPoint("BOTTOMLEFT")
	footer:SetPoint("BOTTOMRIGHT")
	footer:SetHeight(FOOTER)
	local fl = Widgets:Line(footer, "line2")
	fl:SetPoint("TOPLEFT", 1, 0)
	fl:SetPoint("TOPRIGHT", -1, 0)
	moneyText = Widgets:Text(footer, "text", "text")
	moneyText:SetPoint("LEFT", PAD, 0)
	repairBtn = Widgets:Button(footer, "", true, function() call(_G.RepairAllItems) end)
	repairBtn:SetPoint("RIGHT", -PAD, 0)
	Widgets:SetTooltip(repairBtn, L.MC_REPAIR_TIP, L.MC_REPAIR_TIP_DESC)
	-- un objet posé sur la fenêtre : vendu (comme sur celle du jeu)
	win:SetScript("OnReceiveDrag", sellCursor)
	win:SetScript("OnMouseUp", sellCursor)

	_G.StaticPopupDialogs["HYDREUI_MERCHANT_TOKEN"] = {
		text = L.MC_CONFIRM, button1 = _G.YES, button2 = _G.NO,
		OnAccept = function(self) if self.data then call(_G.BuyMerchantItem, self.data) end end,
		timeout = 0, whileDead = true, hideOnEscape = true,
	}
end

local function attach()
	local f = _G.MerchantFrame
	win:ClearAllPoints()
	if f then
		win:SetPoint("TOPLEFT", f, "TOPLEFT")
		win:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT")
	else
		win:SetPoint("CENTER")
		win:SetSize(340, 440)
	end
end

local function onShow()
	build()
	muteGame()
	tab = "buy"
	tabs:SetValue(tab)
	attach()
	setTitle()
	win:Show()
	scroll:SetVerticalScroll(0)
	refresh()
end

local function onClosed()
	if win then win:Hide() end
	local SF = _G.StackSplitFrame
	if SF and SF:IsShown() then SF:Hide() end
end

---------------------------------------------------------------------------
-- Page (rangée sous « Habillage », 0.48.1) : l'élément s'allume en tête ; pas d'autre réglage
---------------------------------------------------------------------------
local function buildPage(frame)
	local rows = Widgets:Rows(frame, 450, 44, 22)
	frame.on = Widgets:Switch(frame, function(v)
		if UI.Elements:Set("marchand", v) then UI:Print(L.RELOAD_NEEDED) end
	end)
	rows:Row(L.UF_SHOW, nil, frame.on)
end

local function showPage(frame)
	frame.on:SetChecked(UI.Elements:IsWanted("marchand"))
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
el = UI.Elements:Register({
	key = "marchand",
	name = L.MC_NAME,
	desc = L.MC_DESC,
	order = 47,
	parent = "habillage", -- rangée sous « Habillage » (0.48.1)
	default = false,
	reload = true, -- fenêtre du jeu rendue après un /reload
	settings = {},
	page = { build = buildPage, onShow = showPage },
	Enable = function()
		muteGame()
		UI:On("MERCHANT_SHOW", el, onShow)
		UI:On("MERCHANT_CLOSED", el, onClosed)
		UI:On("MERCHANT_UPDATE", el, refresh)
		pcall(UI.On, UI, "MERCHANT_FILTER_ITEM_UPDATE", el, refresh)
		UI:On("PLAYER_MONEY", el, refresh)
		UI:On("UPDATE_INVENTORY_DURABILITY", el, refresh)
		UI:On("BAG_UPDATE_DELAYED", el, refresh)
		local f = _G.MerchantFrame
		if f and f:IsShown() then onShow() end
	end,
	Disable = function()
		UI:OffAll(el)
		if win then win:Hide() end
	end,
})
