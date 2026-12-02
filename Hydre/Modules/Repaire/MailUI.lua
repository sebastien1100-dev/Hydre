-- Hydre, module Repaire : panneau « envoyer » (5.3), collé à DROITE de la boîte aux lettres (fenêtre du jeu jamais
-- modifiée). Maquette validée : docs/maquette-repaire-courrier.png. Ce que ce perso doit envoyer (règles et choix de
-- l'onglet « À recevoir » : Stash.lua), une lettre par perso (12 piles au plus, plusieurs lettres sinon).
-- Envoi (essai 0.5.21 réussi) : objets joints (C_Container.PickupContainerItem puis ClickSendMailItemButton),
-- SendMail au nom complet « Prénom Nom », lettre suivante après MAIL_SEND_SUCCESS ; puis tri des sacs.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local R = Hydre.Repaire

local UI = {}
R.MailUI = UI

local W, ROW = 380, 24
local PER_LETTER = _G.ATTACHMENTS_MAX_SEND or 12
local FEE = 30 -- frais de port par pile jointe (relevé à l'essai : 30 pièces de cuivre pour une pile)
local module, panel
local open, busy = false, false
local closed = false -- fermé à la croix : ne revient qu'à la prochaine ouverture de la boîte aux lettres
local waiting -- envoi en cours : function(ok) appelée par MAIL_SEND_SUCCESS / MAIL_FAILED
local lastError, current -- message d'erreur du jeu pendant l'envoi ; lettre en cours (pour le message)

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

local function mailFrame()
	for _, name in ipairs({ "EUI_MailFrame", "MailFrame" }) do
		local f = _G[name]
		if f and f.IsShown and f:IsShown() then return f end
	end
end

-- Lettres à envoyer : { { to = clé, c, profs, hv, stacks = { pile... } } } (12 piles au plus par lettre).
local function letters()
	local res = R.ForMe()
	local keys = {}
	for key in pairs(res.send) do keys[#keys + 1] = key end
	table.sort(keys)
	local out = {}
	for _, key in ipairs(keys) do
		local g = res.send[key]
		local cur
		for _, st in ipairs(g.items) do
			if not cur or #cur.stacks >= PER_LETTER then
				cur = { to = key, c = g.c, profs = g.profs, hv = g.hv, stacks = {} }
				out[#out + 1] = cur
			end
			cur.stacks[#cur.stacks + 1] = st
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Envoi, lettre par lettre
---------------------------------------------------------------------------
function UI:Send(auto)
	if busy or not open or (_G.InCombatLockdown and _G.InCombatLockdown()) then return end
	local list = letters()
	if #list == 0 then
		if not auto then Hydre:Print(L.REP_MAIL_NOTHING) end
		return
	end
	local fees = 0
	for _, lt in ipairs(list) do fees = fees + FEE * #lt.stacks end
	if (_G.GetMoney and _G.GetMoney() or 0) < fees then
		Hydre:Print(L.REP_MAIL_NO_GOLD)
		return
	end
	busy = true
	local sent, C = 0, _G.C_Container
	local function finish(failed)
		busy, waiting = false, nil
		if failed then
			-- la raison donnée par le jeu (message rouge) et la lettre refusée
			Hydre:Print(L.REP_MAIL_FAILED_WHY, sent, current and current.name or "?", current and current.n or 0,
				lastError or L.REP_MAIL_NO_REASON)
		else
			Hydre:Print(L.REP_MAIL_DONE, sent)
		end
		Hydre:After(1, function()
			if C and C.SortBags then pcall(C.SortBags) end
			UI:Refresh()
		end)
	end
	local function step(i)
		if i > #list or not open then return finish(false) end
		local lt = list[i]
		local name = lt.c and (lt.c.fullName or lt.c.name)
		if not name then return step(i + 1) end
		call(_G.ClearSendMail)
		local slot = 0
		for _, st in ipairs(lt.stacks) do
			local ok, raw = call(C.GetContainerItemInfo, st.bag, st.slot)
			if ok and type(raw) == "table" and safe(raw.itemID) == st.id then
				call(_G.ClearCursor)
				call(C.PickupContainerItem, st.bag, st.slot)
				slot = slot + 1
				call(_G.ClickSendMailItemButton, slot)
			end
		end
		call(_G.ClearCursor)
		if slot == 0 then return step(i + 1) end
		local tok = {} -- jeton de cette lettre : le délai de 10 s ne vaut que pour elle
		current, lastError = { name = name, n = slot, tok = tok }, nil
		waiting = function(ok)
			waiting = nil
			if not ok then return finish(true) end
			sent = sent + 1
			Hydre:After(0.5, function() step(i + 1) end)
		end
		call(_G.SendMail, name, L.REP_MAIL_SUBJECT, "")
		-- sans réponse du jeu en 10 secondes : on arrête
		Hydre:After(10, function()
			if waiting and busy and current and current.tok == tok then finish(true) end
		end)
	end
	step(1)
end

---------------------------------------------------------------------------
-- Panneau
---------------------------------------------------------------------------
local function line(i)
	local r = panel.rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, panel.list)
	r:SetHeight(ROW)
	r.icon = Widgets:ClassIcon(r, 15)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 22, 0)
	r.name:SetWidth(W - 28 - 22 - 70)
	r.n = Widgets:Text(r, "small", "text")
	r.n:SetPoint("RIGHT", 0, 0)
	r.who = Widgets:Text(r, "text", "text")
	r.who:SetPoint("LEFT", 0, 0)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("LEFT", r.who, "RIGHT", 8, 0)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.id then
			Widgets:ShowGameTip(self, "item", self.id, { "TOPLEFT", panel, "TOPRIGHT", 6, 0 },
				{ { L.REP_MAIL_KEEP_TIP, "text2" } })
		end
	end)
	-- clic droit : gardé sur moi, plus envoyé (même liste que le panneau de la banque, où un clic droit le rend)
	r:SetScript("OnMouseUp", function(self, button)
		if button ~= "RightButton" or not self.id or busy then return end
		module.db.keep[self.id] = true
		Widgets:HideGameTip(self)
		UI:Show()
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	panel.rows[i] = r
	return r
end

local function build()
	panel = CreateFrame("Frame", "HydreMailPanel", _G.UIParent)
	panel:SetSize(W, 540)
	panel:SetFrameStrata("HIGH")
	panel:SetClampedToScreen(true)
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(panel, "edge")
	local logo = panel:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(T.tex.logo32)
	logo:SetSize(20, 20)
	logo:SetPoint("TOPLEFT", 14, -13)
	local title = Widgets:Label(panel, L.REP_MAIL_TITLE)
	title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
	-- croix : fermer le panneau (il revient à la prochaine ouverture de la boîte aux lettres)
	local close = Widgets:IconButton(panel, T.tex.close, 14, "accent")
	close:SetPoint("TOPRIGHT", -12, -16)
	close:SetScript("OnClick", function()
		closed = true
		UI:Hide()
	end)
	Widgets:SetTooltip(close, L.REP_MAIL_CLOSE, L.REP_MAIL_CLOSE_TIP)
	panel.who = Widgets:Text(panel, "text", "text")
	panel.who:SetPoint("TOPLEFT", 14, -46)
	panel.count = Widgets:Text(panel, "small", "text2")
	panel.count:SetPoint("TOPRIGHT", -14, -47)
	local l1 = Widgets:Line(panel, "line")
	l1:SetPoint("TOPLEFT", 14, -66)
	l1:SetPoint("TOPRIGHT", -14, -66)
	panel.list = CreateFrame("Frame", nil, panel)
	panel.list:SetPoint("TOPLEFT", 14, -74)
	panel.list:SetPoint("BOTTOMRIGHT", -14, 150)
	panel.list:EnableMouseWheel(true)
	panel.list:SetScript("OnMouseWheel", function(_, delta)
		panel.offset = math.max(0, (panel.offset or 0) - delta * 2)
		UI:Refresh()
	end)
	panel.rows, panel.offset = {}, 0
	local l2 = Widgets:Line(panel, "line")
	l2:SetPoint("BOTTOMLEFT", 14, 140)
	l2:SetPoint("BOTTOMRIGHT", -14, 140)
	panel.feeLabel = Widgets:Label(panel, L.REP_MAIL_FEES)
	panel.feeLabel:SetPoint("BOTTOMLEFT", 14, 116)
	panel.fee = Widgets:Text(panel, "text", "text")
	panel.fee:SetPoint("BOTTOMRIGHT", -14, 114)
	panel.goldLabel = Widgets:Label(panel, L.REP_MAIL_GOLD)
	panel.goldLabel:SetPoint("BOTTOMLEFT", 14, 94)
	panel.gold = Widgets:Text(panel, "text", "text2")
	panel.gold:SetPoint("BOTTOMRIGHT", -14, 92)
	panel.btn = Widgets:Button(panel, L.REP_MAIL_BTN, true, function() UI:Send(false) end)
	panel.btn:SetHeight(28)
	panel.btn:SetPoint("BOTTOMLEFT", 14, 50)
	panel.btn:SetPoint("BOTTOMRIGHT", -14, 50)
	panel.btn:HookScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, L.REP_MAIL_BTN_TITLE, self.why or L.REP_MAIL_BTN_TIP)
	end)
	panel.btn:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	local al = Widgets:Text(panel, "small", "text2", L.REP_MAIL_AUTO)
	al:SetPoint("BOTTOMLEFT", 14, 18)
	panel.auto = Widgets:Switch(panel, function(checked) module.db.autoMail = checked end)
	panel.auto:SetPoint("BOTTOMRIGHT", -14, 14)
end

function UI:Refresh(reset)
	if not (panel and panel:IsShown()) then return end
	local c = Data:Current()
	if not c then return end
	if reset then
		for _, fs in ipairs({ panel.who, panel.count, panel.fee, panel.gold, panel.btn.label }) do
			local t = fs:GetText()
			fs:SetText("")
			fs:SetText(t)
		end
	end
	panel.who:SetText(Data:DisplayName(c))
	panel.who:SetTextColor(T:RGB(c.class or "text"))
	local list = letters()
	-- plus rien à envoyer (tout est parti) : le panneau s'en va (demande du joueur)
	if #list == 0 and not busy then
		panel:Hide()
		return
	end
	panel.count:SetText(L.REP_MAIL_LETTERS:format(#list))
	-- lignes : un titre par destinataire (lettres, frais), puis ses objets
	local entries, fees = {}, 0
	local byTo, order = {}, {}
	for _, lt in ipairs(list) do
		if not byTo[lt.to] then
			byTo[lt.to] = { c = lt.c, profs = lt.profs, hv = lt.hv, n = 0, stacks = {} }
			order[#order + 1] = lt.to
		end
		local g = byTo[lt.to]
		g.n = g.n + 1
		for _, st in ipairs(lt.stacks) do g.stacks[#g.stacks + 1] = st end
		fees = fees + FEE * #lt.stacks
	end
	for _, key in ipairs(order) do
		local g = byTo[key]
		local why = table.concat(g.profs or {}, ", ")
		if g.hv then why = why ~= "" and (why .. ", " .. L.REP_STASH_HV) or L.REP_STASH_HV end
		entries[#entries + 1] = { who = g.c, sub = L.REP_MAIL_WHO_SUB:format(why, g.n) }
		for _, it in ipairs(R.GroupStacks(g.stacks)) do entries[#entries + 1] = { id = it.id, n = it.count } end
	end
	if #entries == 0 then entries[1] = { text = L.REP_MAIL_NOTHING } end
	for _, r in ipairs(panel.rows) do r:Hide() end
	local fit = math.max(1, math.floor((panel.list:GetHeight() or 300) / ROW))
	panel.offset = math.max(0, math.min(panel.offset or 0, #entries - fit))
	for i = 1, math.min(fit, #entries - panel.offset) do
		local e = entries[panel.offset + i]
		local r = line(i)
		r.id = e.id
		for _, w in ipairs({ r.icon, r.name, r.n, r.who, r.sub }) do w:Hide() end
		if e.who then
			r.who:SetText(Data:DisplayName(e.who))
			r.who:SetTextColor(T:RGB(e.who.class or "text"))
			r.sub:SetText(e.sub)
			r.who:Show()
			r.sub:Show()
		elseif e.id then
			local okI, icon = call(_G.C_Item and _G.C_Item.GetItemIconByID, e.id)
			r.icon:SetItem(okI and safe(icon) or nil, "line2")
			r.name:SetText(itemName(e.id))
			r.name:SetTextColor(T:RGB("text"))
			r.n:SetText("×" .. e.n)
			r.icon:Show()
			r.name:Show()
			r.n:Show()
		else
			r.name:SetText(e.text)
			r.name:SetTextColor(T:RGB("text3"))
			r.name:Show()
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -((i - 1) * ROW))
		r:SetPoint("TOPRIGHT", 0, -((i - 1) * ROW))
		r:Show()
	end
	local money = _G.GetMoney and _G.GetMoney() or 0
	panel.fee:SetText(Hydre:FormatMoney(fees))
	panel.gold:SetText(Hydre:FormatMoney(money))
	local why
	if #list == 0 then
		why = L.REP_MAIL_NOTHING
	elseif money < fees then
		why = L.REP_MAIL_NO_GOLD
	elseif busy then
		why = L.REP_MAIL_BUSY
	end
	panel.btn.why = why
	panel.btn.label:SetText(#list > 0 and L.REP_MAIL_BTN_N:format(#list) or L.REP_MAIL_BTN)
	panel.btn:SetEnabled(not why)
	panel.btn:SetAlpha(why and 0.4 or 1)
	panel.auto:SetChecked(module.db.autoMail)
	Hydre:After(0, function() if panel:IsShown() then Widgets:Redraw(panel.list) end end)
end

function UI:Show()
	local f = mailFrame()
	if not (module and f) then return end
	if #letters() == 0 then return self:Hide() end
	if not panel then build() end
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", f, "TOPRIGHT", 8, 0)
	panel:Show()
	Widgets:Follow(panel, mailFrame, function() UI:Hide() end)
	self:Refresh()
	Hydre:After(0.3, function() Widgets:Redraw(panel) end)
end

function UI:Hide()
	if panel then panel:Hide() end
end

---------------------------------------------------------------------------
-- Évènements (branchés par Repaire.lua)
---------------------------------------------------------------------------
function UI:MailOpened()
	open, closed = true, false
	Hydre:After(0.3, function()
		if not open then return end
		UI:Show()
		-- envoi tout seul : un instant après, que la boîte aux lettres soit prête
		if module.db.autoMail then Hydre:After(1, function() UI:Send(true) end) end
	end)
end

function UI:MailClosed()
	open, busy, waiting = false, false, nil
	self:Hide()
end

-- Module coupé : tout s'arrête (envoi en cours compris).
function UI:Stop()
	open, busy, waiting = false, false, nil
	self:Hide()
end

-- Message d'erreur du jeu (UI_ERROR_MESSAGE) pendant un envoi : gardé pour dire pourquoi la lettre est refusée.
function UI:GameError(msg)
	if busy and type(msg) == "string" and not (_G.issecretvalue and _G.issecretvalue(msg)) then lastError = msg end
end

function UI:SendResult(ok)
	if waiting then waiting(ok) end
end

-- Sacs changés, boîte ouverte : le panneau se met à jour, s'en va (plus rien) ou revient (un objet à envoyer arrive).
function UI:BagsChanged()
	if open and not busy and not closed then self:Show() end
end
