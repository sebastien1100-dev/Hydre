-- Hydre, module Marchand (0.7.42) : réassort et vente chez les marchands. Étape 1 : onglet « Réassort »
-- (docs/maquette-marchand-reassort.png) : objets à toujours avoir sur chaque perso, et suggestions tirées des sorts
-- qu'il connaît (composants). Étape 2 (0.7.43) : panneau collé au marchand et achats (MerchantUI.lua). Étape 3
-- (0.7.44) : onglet « Vente » (SaleUI.lua, docs/maquette-marchand-vente.png) et vente chez le marchand.
-- Ne dépend que du noyau.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local M = Hydre.Marchand.Calc
local UI = Hydre.Marchand.RestockUI
local Shop = Hydre.Marchand.MerchantUI
local Sale = Hydre.Marchand.SaleUI

local CreateFrame = _G.CreateFrame

local module, page

---------------------------------------------------------------------------
-- Rubrique : onglets « Réassort » et « Vente » (en haut à droite)
---------------------------------------------------------------------------
local function refreshPage()
	if not (page and page:IsVisible()) then return end
	for _, tb in ipairs(page.tabs) do
		local on = tb.key == page.tab
		tb.text:SetTextColor(T:RGB(on and "white" or "text2"))
		tb.line:SetShown(on)
	end
	page.restock:SetShown(page.tab == "restock")
	page.sale:SetShown(page.tab == "sale")
	if page.tab == "sale" then Sale:Refresh() else UI:Refresh() end
end

local function buildPage(root)
	page = root
	root.tabs = {}
	local x = 0
	for i, t in ipairs({ { "sale", L.MAR_TAB_SALE }, { "restock", L.MAR_TAB_RESTOCK } }) do
		local tb = CreateFrame("Button", nil, root)
		tb.text = Widgets:Text(tb, "text", "text2", t[2])
		tb.text:SetPoint("RIGHT")
		tb.line = Widgets:Line(tb, "text", "ARTWORK")
		tb.line:SetPoint("BOTTOMLEFT", 0, -3)
		tb.line:SetPoint("BOTTOMRIGHT", 0, -3)
		tb:SetSize(math.ceil(tb.text:GetStringWidth()) + 2, 18)
		tb:SetPoint("TOPRIGHT", root, "TOPRIGHT", -x, 0)
		tb.key = t[1]
		tb:SetScript("OnClick", function(self)
			root.tab = self.key
			refreshPage()
		end)
		root.tabs[i] = tb
		x = x + tb:GetWidth() + 24
	end
	root.tab = "restock"
	root.restock = CreateFrame("Frame", nil, root)
	root.restock:SetAllPoints()
	root.sale = CreateFrame("Frame", nil, root)
	root.sale:SetAllPoints()
	root.sale:Hide()
	UI:Build(root.restock, module)
	Sale:Build(root.sale, module)
end

local function refreshAll()
	UI:Refresh()
	Sale:Refresh()
end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function readable(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

---------------------------------------------------------------------------
-- Composants des sorts connus du perso en jeu (ligne « Composants » de l'infobulle de chaque sort)
---------------------------------------------------------------------------
local function strip(s)
	return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", " "))
end

local function prefix()
	local p = type(_G.SPELL_REAGENTS) == "string" and _G.SPELL_REAGENTS or ""
	p = strip(p):gsub("%%s", ""):gsub("%s+$", "")
	return p ~= "" and p or nil
end

-- Texte de la ligne « Composants » ; second résultat true si l'infobulle n'est pas encore chargée.
local function reagentLine(spellID, pre)
	local TI = _G.C_TooltipInfo
	local ok, data = call(TI and TI.GetSpellByID, spellID)
	if not (ok and type(data) == "table" and type(data.lines) == "table" and data.lines[1]) then return nil, true end
	for _, line in ipairs(data.lines) do
		local t = readable(line.leftText)
		if type(t) == "string" then
			local plain = strip(t)
			if (pre and plain:sub(1, #pre) == pre) or plain:find("^Composants") or plain:find("^Reagents") then
				return t
			end
		end
	end
	return nil, #data.lines < 2
end

-- Sorts connus (nouveau grimoire, sinon l'ancien) : { [spellID] = nom }.
local function knownSpells()
	local out = {}
	local SB = _G.C_SpellBook
	local bank = _G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Player or 0
	local types = {}
	for k, v in pairs(_G.Enum and _G.Enum.SpellBookItemType or {}) do types[v] = k end
	local okL, n = call(SB and SB.GetNumSpellBookSkillLines)
	for i = 1, okL and type(n) == "number" and n or 0 do
		local okI, info = call(SB.GetSpellBookSkillLineInfo, i)
		if okI and type(info) == "table" then
			local offset, count = info.itemIndexOffset or 0, info.numSpellBookItems or 0
			for idx = offset + 1, offset + count do
				local okB, item = call(SB.GetSpellBookItemInfo, idx, bank)
				if okB and type(item) == "table" and item.spellID and types[item.itemType] == "Spell" then
					out[item.spellID] = readable(item.name) or tostring(item.spellID)
				end
			end
		end
	end
	if next(out) then return out end
	local okT, tabs = call(_G.GetNumSpellTabs)
	for t = 1, okT and type(tabs) == "number" and tabs or 0 do
		local okA, _, _, offset, count = call(_G.GetSpellTabInfo, t)
		for idx = (okA and offset or 0) + 1, (okA and offset or 0) + (okA and count or 0) do
			local okB, kind, id = call(_G.GetSpellBookItemInfo, idx, "spell")
			if okB and kind == "SPELL" and id then
				local okN, name = call(_G.GetSpellBookItemName, idx, "spell")
				out[id] = okN and readable(name) or tostring(id)
			end
		end
	end
	return out
end

-- Noms des composants connus (lus dans le jeu) » numéro ; pending : des noms pas encore chargés.
local function nameMap()
	local I = _G.C_Item
	local map, pending = {}, false
	for id in pairs(M.REAGENTS) do
		local ok, name = call(I and I.GetItemNameByID, id)
		name = ok and readable(name)
		if type(name) == "string" and name ~= "" then
			map[name] = id
			Hydre.db.itemNames[id] = Hydre.db.itemNames[id] or name
		else
			pending = true
			call(I and I.RequestLoadItemDataByID, id)
		end
	end
	return map, pending
end

local tries = 0
local scan

local function later(sec)
	if _G.C_Timer then _G.C_Timer.After(sec, function() if module and module.running then scan() end end) end
end

scan = function()
	local key = Data:Key()
	if not key then return end
	local map, pending = nameMap()
	local pre = prefix()
	local found, unloaded = {}, false
	for spellID, spellName in pairs(knownSpells()) do
		local line, notYet = reagentLine(spellID, pre)
		if line then
			for _, name in ipairs(M:ReagentNames(line)) do
				local id = map[name]
				if id then found[id] = spellName end
			end
		elseif notYet then
			unloaded = true
			call(_G.C_Spell and _G.C_Spell.RequestLoadSpellData, spellID)
		end
	end
	module.db.suggest[key] = found
	UI:Refresh()
	-- infobulles ou noms pas encore chargés : relu un peu plus tard (trois fois au plus)
	if (pending or unloaded) and tries < 3 then
		tries = tries + 1
		later(4)
	end
end

local queued = false
local function queueScan()
	if queued then return end
	queued = true
	if _G.C_Timer then
		_G.C_Timer.After(2, function()
			queued = false
			if module and module.running then
				tries = 0
				scan()
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
module = Hydre:RegisterModule({
	key = "marchand",
	name = L.MOD_MARCHAND,
	desc = L.MOD_MARCHAND_DESC,
	defaultOn = true,
	order = 45,
	defaults = {
		restock = {}, -- [clé du perso] = { [itemID] = { keep, why } }
		refused = {}, -- [clé du perso] = { [itemID] = true }
		suggest = {}, -- [clé du perso] = { [itemID] = nom du sort }
		prices = {},  -- [itemID] = prix d'achat à l'unité, relevé chez les marchands
		vendors = {}, -- [itemID] = { who, zone } : dernier marchand vu qui le vend
		sell = {},    -- [itemID] = true : liste « à vendre » (compte)
		keep = {},    -- [itemID] = true : liste « jamais vendre » (compte)
		sales = {},   -- { { t, key, copper, n } } : ventes des 30 derniers jours
		sellGrey = true, -- vendre les objets gris
		sellMarked = true, -- vendre aussi la liste « à vendre »
		autoSell = false, -- vendre tout seul à l'ouverture d'un marchand
		autoBuy = false, -- acheter tout seul à l'ouverture d'un marchand
		maxSpend = 5, -- plafond par passage chez un marchand, en pièces d'or
	},
	pages = {
		{
			key = "marchand",
			label = L.PAGE_MARCHAND,
			tooltip = L.PAGE_MARCHAND_TIP,
			group = 2,
			order = 4,
			build = buildPage,
			onShow = refreshPage,
		},
	},
	OnEnable = function(self)
		UI:SetModule(self)
		Shop:SetModule(self)
		Sale:SetModule(self)
		self:On("HYDRE_DATA_CHANGED", refreshAll)
		self:On("ITEM_DATA_LOAD_RESULT", refreshAll)
		self:On("SPELLS_CHANGED", queueScan)
		self:On("MERCHANT_SHOW", function() Shop:MerchantShown() end)
		self:On("MERCHANT_UPDATE", function() Shop:MerchantUpdated() end)
		self:On("MERCHANT_CLOSED", function() Shop:MerchantClosed() end)
		self:On("BAG_UPDATE_DELAYED", function() Shop:BagsChanged() end)
		later(5) -- après la connexion : grimoire et infobulles prêts
	end,
	OnDisable = function() Shop:MerchantClosed() end,
})
