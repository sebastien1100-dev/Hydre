-- Hydre, module Repaire : panneau « à récupérer » (docs/maquette-metiers-recuperer.png), collé à DROITE de la
-- banque (EllesmereUI ou jeu ; fenêtre du jeu jamais modifiée ; le panneau « ranger » est à gauche).
-- Montré au perso qui reçoit une récupération en cours (Core/Fetch.lua) quand sa banque contient de quoi la remplir,
-- et à un perso qui envoie quand ce qu'il doit envoyer est dans sa banque (0.7.21).
-- « Tout sortir » : pile par pile, clic droit du jeu (C_Container.UseContainerItem, banque ouverte) ; une pile plus
-- grosse que ce qu'il faut est coupée (SplitContainerItem) et posée dans une case libre des sacs.
-- « Ailleurs » : ce que les autres persos enverront (boîte aux lettres, panneau d'envoi de Repaire).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local R = Hydre.Repaire

local UI = {}
R.FetchUI = UI

local W, ROW, SUB = 380, 24, 16
local module, panel
local open, busy = false, false

function UI:SetModule(m) module = m end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function itemName(id)
	local name = Hydre.db.itemNames and Hydre.db.itemNames[id]
	if name then return name end
	local ok, n = call(_G.C_Item and _G.C_Item.GetItemNameByID, id)
	n = ok and safe(n)
	return type(n) == "string" and n or "?"
end

local function itemIcon(id)
	local ok, icon = call(_G.C_Item and _G.C_Item.GetItemIconByID, id)
	return ok and safe(icon) or nil
end

local function itemColor(id)
	local ok, q = call(_G.C_Item and _G.C_Item.GetItemQualityByID, id)
	q = ok and safe(q)
	return type(q) == "number" and q >= 0 and q <= 7 and ("q" .. q) or "q1"
end

local function bankFrame()
	-- banque de Baganator (0.7.116) : la fenêtre que le joueur voit
	local bg = Widgets:BaganatorFrame("Bank")
	if bg then return bg end
	-- banque de NaowhForever (0.7.178) : celle du jeu reste alors ouverte, en transparence
	local nw = Widgets:NaowhFrame("Bank")
	if nw and nw:IsShown() then return nw end
	local eui = _G.EUI_BankFrame
	if eui and eui.IsShown and eui:IsShown() then return eui end
	-- banque d'HydreUI (0.7.107) : celle du jeu reste alors ouverte, mais invisible et hors de l'écran
	local hui = _G.HydreUIBank
	if hui and hui.IsShown and hui:IsShown() then return hui end
	local f = _G.BankFrame
	if f and f.IsShown and f:IsShown() then return f end
end

-- Récupération en cours où le perso connecté a quelque chose à faire, et son rôle ("receiver", "sender"), ou nil.
local function mine()
	local F = Hydre.Fetch:Get()
	local role = Hydre.Fetch:RoleOf(F, Data:Key())
	if role then return F, role end
end

-- Piles de la banque ouverte : { bag, slot, id, count }.
local function bankStacks()
	local C = _G.C_Container
	local out = {}
	for _, bag in ipairs(Hydre.Inventory:BankContainers()) do
		local okS, slots = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okS and safe(slots) or 0) do
			local okI, raw = call(C.GetContainerItemInfo, bag, slot)
			local info = okI and type(raw) == "table" and raw or {} --[[@as table]]
			local id = safe(info.itemID)
			if id then out[#out + 1] = { bag = bag, slot = slot, id = id, count = safe(info.stackCount) or 1 } end
		end
	end
	return out
end

local function bagFree()
	local C, free = _G.C_Container, 0
	for _, bag in ipairs(Hydre.Inventory:BagContainers()) do
		local ok, n = call(C and C.GetContainerNumFreeSlots, bag)
		n = ok and safe(n)
		if type(n) == "number" then free = free + n end
	end
	return free
end

-- Une case vide des sacs (pour poser une pile coupée), ou nil.
local function freeBagSlot()
	local C = _G.C_Container
	for _, bag in ipairs(Hydre.Inventory:BagContainers()) do
		local okS, slots = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okS and safe(slots) or 0) do
			local okI, raw = call(C.GetContainerItemInfo, bag, slot)
			if okI and raw == nil then return bag, slot end
		end
	end
end

local function toTake()
	local F = mine()
	if not F then return {} end
	return Hydre.Fetch:BankTakeFor(F, Data:Key(), Hydre.db.chars)
end

---------------------------------------------------------------------------
-- Tout sortir
---------------------------------------------------------------------------
-- Sortir de la banque ouverte, pile par pile : list = Fetch:Withdrawals(...) ; onEnd(done, full) à la fin.
-- Aussi pour « ranger tout le compte » (StashUI.lua : ce qui part, sorti avant de ranger).
function R.Withdraw(list, onEnd)
	local C = _G.C_Container
	local done, full = 0, false
	local function step(i)
		if i > #list or not open or full then
			call(_G.ClearCursor)
			return onEnd(done, full)
		end
		local w = list[i]
		local st = w.stack
		local ok, raw = call(C.GetContainerItemInfo, st.bag, st.slot)
		if ok and type(raw) == "table" and safe(raw.itemID) == st.id then
			local bag, slot = freeBagSlot()
			if not bag then
				full = true
				return step(i)
			end
			call(_G.ClearCursor)
			if w.split then
				-- pile trop grosse : on en coupe ce qu'il faut et on le pose dans une case libre des sacs
				call(C.SplitContainerItem, st.bag, st.slot, w.n)
				call(C.PickupContainerItem, bag, slot)
				call(_G.ClearCursor)
			else
				call(C.UseContainerItem, st.bag, st.slot)
			end
			done = done + 1
		end
		Hydre:After(0.3, function() step(i + 1) end)
	end
	step(1)
end

R.BankStacks = bankStacks

function UI:TakeAll()
	if busy or not open or (_G.InCombatLockdown and _G.InCombatLockdown()) then return end
	local list = Hydre.Fetch:Withdrawals(bankStacks(), toTake())
	if #list == 0 then
		Hydre:Print(L.REP_FETCH_NOTHING)
		return
	end
	busy = true
	self:Refresh()
	local C = _G.C_Container
	R.Withdraw(list, function(done, full)
		busy = false
		Hydre:Print(full and L.REP_FETCH_FULL or L.REP_FETCH_DONE, done)
		-- puis trier la banque (tri du jeu ; demande du joueur, 0.7.22)
		Hydre:After(0.5, function()
			if done > 0 and open and not (_G.InCombatLockdown and _G.InCombatLockdown()) and C and C.SortBankBags then
				pcall(C.SortBankBags)
			end
			UI:Refresh()
		end)
	end)
end

---------------------------------------------------------------------------
-- Panneau
---------------------------------------------------------------------------
local function row(i)
	local r = panel.rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, panel.list)
	r.label = Widgets:Label(r, "")
	r.label:SetPoint("BOTTOMLEFT", 0, 4)
	r.sep = Widgets:Line(r, "line")
	r.sep:SetPoint("BOTTOMLEFT")
	r.sep:SetPoint("BOTTOMRIGHT")
	r.icon = Widgets:ClassIcon(r, 15)
	r.icon:SetPoint("TOPLEFT", 0, -4)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 22, -4)
	r.name:SetWidth(W - 28 - 22 - 50)
	r.n = Widgets:Text(r, "small", "text")
	r.n:SetPoint("TOPRIGHT", 0, -5)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 22, -21)
	r.sub:SetWidth(W - 28 - 22)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.id then Widgets:ShowGameTip(self, "item", self.id, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	panel.rows[i] = r
	return r
end

local function build()
	panel = CreateFrame("Frame", "HydreFetchPanel", _G.UIParent)
	panel:SetSize(W, 300)
	panel:SetFrameStrata("HIGH")
	panel:SetClampedToScreen(true)
	Widgets:Parchment(panel) -- vieux parchemin foncé, couleur de classe (0.7.120)
	-- en-tête commun (docs/maquette-fenetres-style.png, B, 0.7.106)
	local head = Widgets:Header(panel, L.REP_FETCH_TITLE, "parchment")
	panel.what = Widgets:Text(panel, "text", "text")
	panel.what:SetPoint("TOPLEFT", 14, -46)
	panel.what:SetWidth(W - 28)
	local l1 = Widgets:Line(panel, "line")
	l1:SetPoint("TOPLEFT", 14, -66)
	l1:SetPoint("TOPRIGHT", -14, -66)
	panel.list = CreateFrame("Frame", nil, panel)
	panel.list:SetPoint("TOPLEFT", 14, -74)
	panel.list:SetPoint("TOPRIGHT", -14, -74)
	panel.list:SetHeight(1)
	panel.rows = {}
	panel.slots = Widgets:Text(panel, "small", "text2")
	panel.slots:SetPoint("BOTTOMLEFT", 14, 58)
	panel.btn = Widgets:Button(panel, L.REP_FETCH_BTN, true, function() UI:TakeAll() end)
	panel.btn:SetHeight(28)
	panel.btn:SetPoint("BOTTOMLEFT", 14, 16)
	panel.btn:SetPoint("BOTTOMRIGHT", -14, 16)
	panel.btn:HookScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, L.REP_FETCH_BTN, self.why or L.REP_FETCH_BTN_TIP)
	end)
	panel.btn:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
end

function UI:Refresh()
	if not (panel and panel:IsShown()) then return end
	local F, role = mine()
	if not F then return self:Hide() end
	local chars = Hydre.db.chars
	if role == "receiver" then
		panel.what:SetText(L.REP_FETCH_FOR:format(F.what or "?", F.goal or 0))
	else
		local rc = chars[F.to]
		panel.what:SetText(L.REP_FETCH_FOR_SEND:format(T:Wrap(Data:DisplayName(rc), rc and rc.class or "text"),
			F.what or "?"))
	end
	local take = toTake()
	local entries = {}
	for _, t in ipairs(take) do entries[#entries + 1] = { id = t.id, n = t.n } end
	if #take == 0 then entries[#entries + 1] = { text = L.REP_FETCH_EMPTY } end
	-- ailleurs : ce que les autres persos enverront, ce qui attend au courrier
	local other = {}
	for _, s in ipairs(role == "receiver" and F.route and F.route.senders or {}) do
		local c = chars[s.key]
		for _, it in ipairs(s.send) do
			other[#other + 1] = { id = it.id, n = it.n, sub = L.REP_FETCH_SENDER:format(Data:DisplayName(c)) }
		end
	end
	for _, it in ipairs(role == "receiver" and F.route and F.route.receiver.mail or {}) do
		other[#other + 1] = { id = it.id, n = it.n, sub = L.REP_FETCH_MAIL }
	end
	if #other > 0 then
		entries[#entries + 1] = { label = L.REP_FETCH_ELSEWHERE }
		for _, e in ipairs(other) do entries[#entries + 1] = e end
	end
	for _, r in ipairs(panel.rows) do r:Hide() end
	local y = 0
	for i, e in ipairs(entries) do
		local r = row(i)
		r.id = e.id
		local h
		r.label:SetShown(e.label ~= nil)
		r.sep:SetShown(e.label ~= nil)
		r.icon:SetShown(e.id ~= nil)
		r.n:SetShown(e.id ~= nil)
		r.sub:SetShown(e.sub ~= nil)
		if e.label then
			r.label:SetText(T:SmallCaps(e.label))
			r.name:Hide()
			h = ROW + 6
		else
			r.name:Show()
			if e.id then
				r.icon:SetItem(itemIcon(e.id), itemColor(e.id))
				r.name:SetText(itemName(e.id))
				r.name:SetTextColor(T:RGB(e.sub and "text2" or itemColor(e.id))) -- qualité (0.7.126)
				r.n:SetText("×" .. e.n)
				r.n:SetTextColor(T:RGB(e.sub and "text2" or "text"))
			else
				r.name:SetText(e.text or "")
				r.name:SetTextColor(T:RGB("text3"))
			end
			r.sub:SetText(e.sub or "")
			h = ROW + (e.sub and SUB or 0)
		end
		r:SetHeight(h)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r:Show()
		y = y + h
	end
	local stacks = #Hydre.Fetch:Withdrawals(bankStacks(), take)
	panel.slots:SetText(L.REP_FETCH_SLOTS:format(stacks, bagFree()))
	panel.slots:SetShown(#take > 0)
	panel:SetHeight(74 + y + 12 + 20 + 58)
	local why
	if #take == 0 then why = L.REP_FETCH_NOTHING elseif busy then why = L.REP_FETCH_BUSY end
	panel.btn.why = why
	panel.btn:SetAlpha(why and 0.4 or 1)
	panel.btn:SetEnabled(not why)
end

function UI:Show()
	local f = bankFrame()
	if not (module and f and mine()) then return end
	-- rien à sortir de cette banque : pas de panneau
	if #toTake() == 0 then return self:Hide() end
	if not panel then build() end
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", f, "TOPRIGHT", 8, 0)
	panel:Show()
	Widgets:Follow(panel, bankFrame, function() UI:Hide() end)
	self:Refresh()
	Hydre:After(0.3, function() if panel:IsShown() then Widgets:Redraw(panel) end end)
end

function UI:Hide()
	if panel then panel:Hide() end
end

---------------------------------------------------------------------------
-- Évènements (branchés par Repaire.lua)
---------------------------------------------------------------------------
function UI:BankOpened()
	open = true
	-- la fenêtre de banque (EllesmereUI ou jeu) s'affiche un instant après l'évènement ; le relevé de la banque aussi
	Hydre:After(0.4, function()
		if open then UI:Show() end
	end)
end

function UI:BankClosed()
	open, busy = false, false
	self:Hide()
end

function UI:Stop()
	open, busy = false, false
	self:Hide()
end

-- Sacs ou banque changés, récupération préparée ou annulée : le panneau suit.
function UI:Changed()
	if busy then return end
	if panel and panel:IsShown() then
		self:Refresh()
	elseif open then
		self:Show()
	end
end
