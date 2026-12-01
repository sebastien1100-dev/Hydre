-- Hydre, module Repaire (étape 5) : sacs et banques du compte. 5.1 « Trier » : rubrique Repaire (place libre du
-- compte, perso le plus plein, banques à revoir ; sacs et banque de chaque perso) et deux boutons « Trier mes sacs »,
-- « Trier la banque » (fonctions de tri du jeu, C_Container.SortBags / SortBankBags ; essai 0.5.0).
-- Maquette validée : docs/maquette-repaire.png. Version simple d'abord (joueur, 01/12/2026) ; on améliorera ensuite.
-- Ne dépend que du noyau (relevés des sacs et de la banque : Core/DataInventory.lua).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local time = _G.time

local R = Hydre.Repaire
local Stock = R.Stock

local ROW_Y, ROW = 150, 36
local module, page
local bankOpen = false

local function inCombat() return _G.InCombatLockdown and _G.InCombatLockdown() end

local function stat(parent, x, label)
	local s = {}
	s.label = Widgets:Label(parent, label)
	s.label:SetPoint("TOPLEFT", x, -8)
	s.big = Widgets:Text(parent, "big", "text")
	s.big:SetPoint("TOPLEFT", s.label, "BOTTOMLEFT", 0, -8)
	s.sub = Widgets:Text(parent, "small", "text2")
	s.sub:SetPoint("TOPLEFT", s.big, "BOTTOMLEFT", 0, -4)
	return s
end

local function row(i)
	local r = page.rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, page)
	r:SetHeight(ROW)
	r.icon = Widgets:ClassIcon(r, 20)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 28, 0)
	r.name:SetWidth(210)
	r.bags = Widgets:Bar(r, 110, 3)
	r.bags:SetPoint("LEFT", 240, 0)
	r.bagsText = Widgets:Text(r, "small", "text2")
	r.bagsText:SetPoint("LEFT", r.bags, "RIGHT", 10, 0)
	r.bank = Widgets:Bar(r, 100, 3)
	r.bank:SetPoint("LEFT", 460, 0)
	r.bankText = Widgets:Text(r, "small", "text2")
	r.bankText:SetPoint("LEFT", r.bank, "RIGHT", 10, 0)
	r.ago = Widgets:Text(r, "small", "text3")
	r.ago:SetPoint("RIGHT", 0, 0)
	r.ago:SetWidth(120)
	r.ago:SetJustifyH("RIGHT")
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	page.rows[i] = r
	return r
end

local function build(frame)
	page = frame
	frame.rows, frame.offset = {}, 0
	frame.sBags = stat(frame, 0, L.REP_BAGS_ALL)
	frame.sFull = stat(frame, 260, L.REP_FULLEST)
	frame.sStale = stat(frame, 520, L.REP_STALE)
	local who = Widgets:Label(frame, L.REP_BY_CHAR)
	who:SetPoint("TOPLEFT", 0, -(ROW_Y - 22))
	local bags = Widgets:Label(frame, L.REP_BAGS)
	bags:SetPoint("TOPLEFT", 240, -(ROW_Y - 22))
	local bank = Widgets:Label(frame, L.REP_BANK)
	bank:SetPoint("TOPLEFT", 460, -(ROW_Y - 22))
	local line = Widgets:Line(frame, "line")
	line:SetPoint("TOPLEFT", 0, -(ROW_Y - 8))
	line:SetPoint("TOPRIGHT", 0, -(ROW_Y - 8))
	frame:EnableMouseWheel(true)
	frame:SetScript("OnMouseWheel", function(_, delta)
		page.offset = math.max(0, (page.offset or 0) - delta)
		R.Refresh()
	end)
	frame.sortBank = Widgets:Button(frame, L.REP_SORT_BANK, true, function() R.SortBank() end)
	frame.sortBank:SetPoint("BOTTOMRIGHT", 0, 6)
	frame.sortBank:SetWidth(150)
	frame.sortBags = Widgets:Button(frame, L.REP_SORT_BAGS, true, function() R.SortBags() end)
	frame.sortBags:SetPoint("RIGHT", frame.sortBank, "LEFT", -10, 0)
	frame.sortBags:SetWidth(150)
	for _, b in ipairs({ frame.sortBags, frame.sortBank }) do
		b:HookScript("OnEnter", function(self)
			Widgets:ShowTooltip(self, self.label:GetText(), self.why or (self == frame.sortBank and L.REP_SORT_BANK_TIP
				or L.REP_SORT_BAGS_TIP))
		end)
		b:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	end
end

local function setEnabled(b, why)
	b.why = why
	b:SetEnabled(not why)
	b:SetAlpha(why and 0.4 or 1)
end

function R.Refresh()
	if not (page and page:IsVisible()) then return end
	local now = time()
	local sum = Stock:Summary(Hydre.db.chars, now)
	page.sBags.big:SetText(("%d / %d"):format(sum.free, sum.total))
	page.sBags.sub:SetText(L.REP_FREE_SLOTS)
	local f = sum.fullest
	page.sFull.big:SetText(f and Data:DisplayName(f.c) or "-")
	page.sFull.sub:SetText(f and L.REP_FULLEST_SUB:format(f.free, f.total) or "")
	page.sFull.sub:SetTextColor(T:RGB(f and f.free <= Stock.FULL and "gold" or "text2"))
	page.sStale.big:SetText(L.REP_CHARS:format(sum.stale))
	page.sStale.sub:SetText(L.REP_STALE_SUB)

	for _, r in ipairs(page.rows) do r:Hide() end
	local fit = math.max(1, math.floor(((page:GetHeight() or 400) - ROW_Y - 50) / ROW))
	page.offset = math.max(0, math.min(page.offset or 0, #sum.rows - fit))
	for i = 1, math.min(fit, #sum.rows - page.offset) do
		local it = sum.rows[page.offset + i]
		local r = row(i)
		local c = it.c
		r.icon:SetClass(c.class)
		r.name:SetText(Data:DisplayName(c))
		r.name:SetTextColor(T:RGB(c.class or "text"))
		if it.bags then
			local full = it.bags.free <= Stock.FULL
			r.bags:SetValue(1 - it.bags.free / it.bags.total, full and "gold" or (c.class or "text"))
			r.bagsText:SetText(L.REP_FREE_OF:format(it.bags.free, it.bags.total))
			r.bagsText:SetTextColor(T:RGB(full and "gold" or "text2"))
			r.bags:Show()
		else
			r.bags:Hide()
			r.bagsText:SetText("")
		end
		if it.bank then
			r.bank:SetValue(1 - it.bank.free / it.bank.total, c.class or "text")
			r.bankText:SetText(L.REP_FREE_OF:format(it.bank.free, it.bank.total))
			r.bank:Show()
		else
			r.bank:Hide()
			r.bankText:SetText("")
		end
		if it.bankAt then
			r.ago:SetText(L.CHARS_AGO:format(Hydre:FormatDuration(now - it.bankAt)))
			r.ago:SetTextColor(T:RGB("text3"))
		else
			r.ago:SetText(L.REP_BANK_NEVER)
			r.ago:SetTextColor(T:RGB("gold"))
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -(ROW_Y + (i - 1) * ROW))
		r:SetPoint("TOPRIGHT", 0, -(ROW_Y + (i - 1) * ROW))
		r:Show()
	end
	setEnabled(page.sortBags, inCombat() and L.REP_COMBAT or nil)
	setEnabled(page.sortBank, (not bankOpen and L.REP_BANK_CLOSED) or (inCombat() and L.REP_COMBAT) or nil)
end

---------------------------------------------------------------------------
-- Tri (fonctions du jeu : rien n'est déplacé par Hydre lui-même)
---------------------------------------------------------------------------
function R.SortBags()
	if inCombat() then return end
	local C = _G.C_Container
	if C and C.SortBags then pcall(C.SortBags) end
end

function R.SortBank()
	if inCombat() or not bankOpen then return end
	local C = _G.C_Container
	if C and C.SortBankBags then pcall(C.SortBankBags) end
end

module = Hydre:RegisterModule({
	key = "repaire",
	name = L.MOD_REP,
	desc = L.MOD_REP_DESC,
	defaultOn = true,
	order = 40,
	defaults = {},
	pages = {
		{
			key = "repaire",
			label = L.PAGE_REP,
			tooltip = L.PAGE_REP_TIP,
			group = 2,
			order = 3,
			build = build,
			onShow = function() R.Refresh() end,
		},
	},
	OnEnable = function(self)
		self:On("BANKFRAME_OPENED", function()
			bankOpen = true
			R.Refresh()
		end)
		self:On("BANKFRAME_CLOSED", function()
			bankOpen = false
			R.Refresh()
		end)
		self:On("PLAYER_REGEN_DISABLED", function() R.Refresh() end)
		self:On("PLAYER_REGEN_ENABLED", function() R.Refresh() end)
		self:On("HYDRE_DATA_CHANGED", function() R.Refresh() end)
		self:On("HYDRE_WINDOW_SHOWN", function() R.Refresh() end)
	end,
})
