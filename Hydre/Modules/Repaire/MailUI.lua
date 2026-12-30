-- Hydre, module Repaire : panneau « envoyer » (5.3), collé à DROITE de la boîte aux lettres (fenêtre du jeu jamais
-- modifiée). Maquette validée : docs/maquette-repaire-courrier.png. Ce que ce perso doit envoyer (règles et choix de
-- l'onglet « À recevoir » : Stash.lua), une lettre par perso (12 piles au plus, plusieurs lettres sinon).
-- Envoi (essai 0.5.21 réussi) : objets joints (C_Container.PickupContainerItem puis ClickSendMailItemButton),
-- SendMail au nom complet « Prénom Nom », lettre suivante après MAIL_SEND_SUCCESS ; puis tri des sacs.
-- Onglets (0.7.22, docs/maquette-metiers-relever.png) : « Relever les composants » (InboxUI.lua), seulement quand une
-- récupération attend des lettres dans cette boîte, et « Envoyer aux persos » (ce fichier).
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
local TABS = 32 -- hauteur de la barre d'onglets, au-dessus du contenu
local PER_LETTER = _G.ATTACHMENTS_MAX_SEND or 12
local FEE = 30 -- frais de port par pile jointe (relevé à l'essai : 30 pièces de cuivre pour une pile)
local module, panel
local open, busy = false, false
local closed = false -- fermé à la croix : ne revient qu'à la prochaine ouverture de la boîte aux lettres
local waiting -- envoi en cours : function(ok) appelée par MAIL_SEND_SUCCESS / MAIL_FAILED
local lastError, current -- message d'erreur du jeu pendant l'envoi ; lettre en cours (pour le message)
local fresh = false -- boîte tout juste ouverte : choisir l'onglet

function UI:SetModule(m) module = m end
function UI:Busy() return busy end
function UI:IsOpen() return open end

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

-- Lettre (ou nouvelle lettre, sans objet) à un perso pour y poser de l'or : la première qui lui part, hors trajet.
local function letterTo(out, to, c)
	for _, lt in ipairs(out) do
		if lt.to == to and not lt.fetch then return lt, false end
	end
	local lt = { to = to, c = c, stacks = {} }
	out[#out + 1] = lt
	return lt, true
end

local function allFees(out)
	local fees = 0
	for _, lt in ipairs(out) do fees = fees + FEE * math.max(1, #lt.stacks) end
	return fees
end

-- Or à envoyer au perso central (0.7.34, Gold.lua) : posé sur la première lettre qui lui part, sinon une lettre à
-- lui, sans objet. Montant : l'or de ce perso au-delà de sa réserve et de ses besoins (0.7.35), frais payés.
-- Sur le perso central (0.7.35) : ce qui manque aux persos pour leurs besoins, une lettre à chacun, tant que son or
-- le permet.
local function addGold(out)
	local db, chars, me = module.db, Hydre.db.chars, Data:Key()
	local to = db.goldChar
	local c, mine = to and chars[to], me and chars[me]
	if not (c and me) then return end
	local G = R.Gold
	if to == me then
		if db.goldCover == false then return end
		local rows = select(1, G:Plan(chars, db, (G:Needs(chars, db))))
		local left = (_G.GetMoney and _G.GetMoney() or 0) - allFees(out)
		for _, row in ipairs(rows) do
			if row.get then
				local has
				for _, lt in ipairs(out) do
					if lt.to == row.key and not lt.fetch then has = true end
				end
				local cost = row.get + (has and 0 or G.FEE)
				if cost <= left then
					local lt = letterTo(out, row.key, row.c)
					lt.money, lt.need = row.get, true
					left = left - cost
				end
			end
		end
		return
	end
	if c.faction and mine and mine.faction and c.faction ~= mine.faction then return end
	local has
	for _, lt in ipairs(out) do
		if lt.to == to and not lt.fetch then has = true end
	end
	local fees = allFees(out) + (has and 0 or G.FEE)
	local _, need = Hydre:GoldNeeds(me, { upTo = (G:UpTo(db, me, mine and mine.level)) })
	local x = G:Excess(_G.GetMoney and _G.GetMoney() or 0, G:Reserve(db, me) + (need or 0), fees)
	if not x then return end
	local mail = letterTo(out, to, c)
	mail.money = x
end

-- Lettres à envoyer : { { to = clé, c, profs, hv, fetch, money, stacks = { pile... } } } (12 piles au plus par lettre).
-- D'abord celles du trajet d'une récupération (Core/Fetch.lua, 0.7.21), puis celles des règles de Repaire, puis l'or.
local function letters()
	local res = R.ForMe()
	local keys = {}
	for key in pairs(res.send) do keys[#keys + 1] = key end
	table.sort(keys)
	local out = {}
	local fto, fstacks, fwhat = R.FetchSend()
	if fto then
		local cur
		for _, st in ipairs(fstacks) do
			if not cur or #cur.stacks >= PER_LETTER then
				cur = { to = fto, c = Hydre.db.chars[fto], fetch = fwhat or "?", stacks = {} }
				out[#out + 1] = cur
			end
			cur.stacks[#cur.stacks + 1] = st
		end
	end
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
	addGold(out)
	return out
end

-- Frais de port d'une lettre : par pile jointe ; une lettre sans objet (or seul) en paie une.
local function fee(lt) return FEE * math.max(1, #lt.stacks) end

---------------------------------------------------------------------------
-- Envoi, lettre par lettre
---------------------------------------------------------------------------
-- Une case vide des sacs, hors de celles déjà prises (taken["sac:case"]), ou nil.
local function freeBagSlot(taken)
	local C = _G.C_Container
	for _, bag in ipairs(Hydre.Inventory:BagContainers()) do
		local okS, slots = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okS and safe(slots) or 0) do
			local okI, raw = call(C.GetContainerItemInfo, bag, slot)
			if okI and raw == nil and not taken[bag .. ":" .. slot] then return bag, slot end
		end
	end
end

-- Piles à couper (trajet d'une récupération) : le jeu joint la pile ENTIÈRE si on joint une pile tout juste coupée
-- (60 envoyés au lieu de 56, 0.7.21). On coupe donc d'abord chaque pile dans une case libre des sacs, une à une,
-- puis on relit les sacs : les piles ont alors le bon nombre et partent entières. Rend false s'il n'y a pas de place.
local function prepareSplits(splits, done, failed)
	local C, taken = _G.C_Container, {}
	local function step(i)
		if i > #splits or not open then return done() end
		local st = splits[i]
		local bag, slot = freeBagSlot(taken)
		if not bag then
			busy = false
			Hydre:Print(L.REP_MAIL_SPLIT_ROOM)
			UI:Refresh()
			failed()
			return
		end
		taken[bag .. ":" .. slot] = true
		call(_G.ClearCursor)
		call(C.SplitContainerItem, st.bag, st.slot, st.count)
		call(C.PickupContainerItem, bag, slot)
		call(_G.ClearCursor)
		Hydre:After(0.4, function() step(i + 1) end)
	end
	step(1)
end

-- only = { id, to, fetch } : un seul objet pour un seul perso (clic gauche sur sa ligne, 0.7.22), sans tri des sacs ;
-- only = { gold = true } : seulement l'or (envoi tout seul de l'or, 0.7.34).
-- take : relever les composants à la fin de CET envoi (envoi tout seul à l'ouverture, les deux interrupteurs). Rend
-- true si l'envoi est lancé (il relèvera lui-même à la fin) ; false : rien n'est parti, à l'appelant de relever
-- (0.7.96 : avant, un drapeau restait levé après un envoi interrompu et relevait plus tard, tout seul).
local function takeLater(take)
	if take then Hydre:After(2.5, function() if open then R.InboxUI:TakeAll(true) end end) end
end

function UI:Send(auto, tries, only, take)
	if busy or R.InboxUI:Busy() or not open or (_G.InCombatLockdown and _G.InCombatLockdown()) then return false end
	local list = letters()
	if only and only.gold then
		local mine = {}
		for _, lt in ipairs(list) do
			if lt.money then mine[#mine + 1] = { to = lt.to, c = lt.c, money = lt.money, need = lt.need, stacks = {} } end
		end
		list = mine
	elseif only then
		local mine = {}
		for _, lt in ipairs(list) do
			if lt.to == only.to and (lt.fetch ~= nil) == only.fetch then
				local stacks = {}
				for _, st in ipairs(lt.stacks) do
					if st.id == only.id then stacks[#stacks + 1] = st end
				end
				if #stacks > 0 then
					mine[#mine + 1] = { to = lt.to, c = lt.c, profs = lt.profs, hv = lt.hv, fetch = lt.fetch, stacks = stacks }
				end
			end
		end
		list = mine
	end
	if #list == 0 then
		if not auto then Hydre:Print(L.REP_MAIL_NOTHING) end
		return false
	end
	local splits = {}
	for _, lt in ipairs(list) do
		for _, st in ipairs(lt.stacks) do
			if st.split then splits[#splits + 1] = st end
		end
	end
	if #splits > 0 then
		if (tries or 0) >= 2 then
			Hydre:Print(L.REP_MAIL_SPLIT_FAILED)
			return false
		end
		busy = true
		UI:Refresh()
		prepareSplits(splits, function()
			-- le temps que le jeu range les piles coupées, puis l'envoi avec les sacs relus
			Hydre:After(0.8, function()
				busy = false
				if not UI:Send(auto, (tries or 0) + 1, only, take) then takeLater(take) end
			end)
		end, function() takeLater(take) end)
		return true
	end
	local fees = 0
	for _, lt in ipairs(list) do fees = fees + fee(lt) + (lt.money or 0) end
	if (_G.GetMoney and _G.GetMoney() or 0) < fees then
		Hydre:Print(L.REP_MAIL_NO_GOLD)
		return false
	end
	busy = true
	local sent, C = 0, _G.C_Container
	local function finish(failed)
		busy, waiting = false, nil
		takeLater(take)
		if failed then
			-- la raison donnée par le jeu (message rouge) et la lettre refusée
			Hydre:Print(L.REP_MAIL_FAILED_WHY, sent, current and current.name or "?", current and current.n or 0,
				lastError or L.REP_MAIL_NO_REASON)
		elseif only then
			Hydre:Print(L.REP_MAIL_ONE_DONE, sent)
			Hydre:After(0.5, function() UI:Refresh() end)
			return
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
		if slot == 0 and not lt.money then return step(i + 1) end
		if lt.money then call(_G.SetSendMailMoney, lt.money) end
		local tok = {} -- jeton de cette lettre : le délai de 10 s ne vaut que pour elle
		current, lastError = { name = name, n = slot, tok = tok }, nil
		waiting = function(ok)
			waiting = nil
			if not ok then return finish(true) end
			sent = sent + 1
			if lt.money then
				R.Gold:Log(module.db, Data:Key(), lt.to, lt.money, _G.time())
				R.Refresh()
			end
			Hydre:After(0.5, function() step(i + 1) end)
		end
		Hydre.Mail:ByHydre(_G.SendMail, name, L.REP_MAIL_SUBJECT, "") -- journal des courriers : « par Hydre »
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
	r.coin = r:CreateTexture(nil, "OVERLAY") -- pièce d'or dans la case de la ligne « Or »
	r.coin:SetTexture(T.tex.coin)
	r.coin:SetSize(9, 9)
	r.coin:SetPoint("CENTER", r.icon, "CENTER")
	r.coin:SetVertexColor(T:RGB("gold"))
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
				{ { self.fetch and L.REP_MAIL_FETCH_ITEM_TIP or L.REP_MAIL_KEEP_TIP, "text2" } })
		end
	end)
	-- clic droit : gardé sur moi, plus envoyé (même liste que le panneau de la banque, partie « Gardés sur moi ») ;
	-- clic gauche : envoyer seulement cet objet, tout de suite (0.7.22, demande du joueur)
	r:SetScript("OnMouseUp", function(self, button)
		if not self.id or busy then return end
		Widgets:HideGameTip(self)
		if button == "RightButton" then
			if self.fetch then return end -- composants d'une récupération : réservés au trajet
			Hydre:SetItemDest(self.id, "keep")
			UI:Show()
		elseif button == "LeftButton" and self.to then
			UI:Send(false, nil, { id = self.id, to = self.to, fetch = self.fetch })
		end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	panel.rows[i] = r
	return r
end

local function build()
	panel = CreateFrame("Frame", "HydreMailPanel", _G.UIParent)
	panel:SetSize(W, 540 + TABS)
	panel:SetFrameStrata("HIGH")
	panel:SetClampedToScreen(true)
	Widgets:Parchment(panel) -- vieux parchemin foncé, couleur de classe (0.7.120)
	-- en-tête commun (docs/maquette-fenetres-style.png, B, 0.7.106)
	local head = Widgets:Header(panel, L.REP_MAIL_TITLE, "parchment")
	-- croix : fermer le panneau (il revient à la prochaine ouverture de la boîte aux lettres)
	head:AddButton(T.tex.close, 12, function()
		closed = true
		UI:Hide()
	end, L.REP_MAIL_CLOSE, L.REP_MAIL_CLOSE_TIP)
	-- onglets : « Relever les composants » (seulement s'il y a des lettres à relever), « Envoyer aux persos »
	panel.tabs = {}
	-- « Carnet » (0.7.184, docs/maquette-courrier-carnet.png) : mes persos, amis, envois récents (BookUI.lua)
	for _, t in ipairs({ { "take", L.REP_TAB_TAKE, L.REP_TAB_TAKE_TIP }, { "send", L.REP_TAB_SEND, L.REP_TAB_SEND_TIP },
		{ "book", L.REP_TAB_BOOK, L.REP_TAB_BOOK_TIP } }) do
		local b = CreateFrame("Button", nil, panel)
		b.text = Widgets:Text(b, "text", "text2", t[2])
		b.text:SetPoint("LEFT")
		b.n = Widgets:Text(b, "small", "text3")
		b.n:SetPoint("LEFT", b.text, "RIGHT", 5, 0)
		b.line = Widgets:Line(b, "text", "ARTWORK")
		b.line:SetPoint("BOTTOMLEFT", b.text, "BOTTOMLEFT", 0, -4)
		b.line:SetPoint("BOTTOMRIGHT", b.text, "BOTTOMRIGHT", 0, -4)
		b:SetHeight(18)
		b.key, b.label = t[1], t[2]
		b:SetScript("OnClick", function(self)
			panel.tab = self.key
			UI:Refresh()
		end)
		Widgets:SetTooltip(b, t[2], t[3])
		panel.tabs[t[1]] = b
	end
	local lt = Widgets:Line(panel, "line")
	lt:SetPoint("TOPLEFT", 14, -(TABS + 34))
	lt:SetPoint("TOPRIGHT", -14, -(TABS + 34))
	panel.tabLine = lt
	panel.tab = "send"
	-- contenu de chaque onglet, sous la barre
	local sendBox = CreateFrame("Frame", nil, panel)
	sendBox:SetPoint("TOPLEFT", 0, -TABS)
	sendBox:SetPoint("BOTTOMRIGHT", 0, 0)
	panel.sendBox = sendBox
	panel.takeBox = CreateFrame("Frame", nil, panel)
	panel.takeBox:SetPoint("TOPLEFT", 0, -TABS)
	panel.takeBox:SetPoint("BOTTOMRIGHT", 0, 0)
	R.InboxUI:Build(panel.takeBox)
	panel.bookBox = CreateFrame("Frame", nil, panel)
	panel.bookBox:SetPoint("TOPLEFT", 0, -TABS)
	panel.bookBox:SetPoint("BOTTOMRIGHT", 0, 0)
	R.BookUI:Build(panel.bookBox)
	panel.who = Widgets:Text(sendBox, "text", "text")
	panel.who:SetPoint("TOPLEFT", 14, -46)
	panel.count = Widgets:Text(sendBox, "small", "text2")
	panel.count:SetPoint("TOPRIGHT", -14, -47)
	local l1 = Widgets:Line(sendBox, "line")
	l1:SetPoint("TOPLEFT", 14, -66)
	l1:SetPoint("TOPRIGHT", -14, -66)
	panel.list = CreateFrame("Frame", nil, sendBox)
	panel.list:SetPoint("TOPLEFT", 14, -74)
	panel.list:SetPoint("BOTTOMRIGHT", -14, 150)
	panel.list:EnableMouseWheel(true)
	panel.list:SetScript("OnMouseWheel", function(_, delta)
		panel.offset = math.max(0, (panel.offset or 0) - delta * 2)
		UI:Refresh()
	end)
	panel.rows, panel.offset = {}, 0
	local l2 = Widgets:Line(sendBox, "line")
	l2:SetPoint("BOTTOMLEFT", 14, 140)
	l2:SetPoint("BOTTOMRIGHT", -14, 140)
	panel.feeLabel = Widgets:Label(sendBox, L.REP_MAIL_FEES)
	panel.feeLabel:SetPoint("BOTTOMLEFT", 14, 116)
	panel.fee = Widgets:Text(sendBox, "text", "text")
	panel.fee:SetPoint("BOTTOMRIGHT", -14, 114)
	panel.goldLabel = Widgets:Label(sendBox, L.REP_MAIL_GOLD)
	panel.goldLabel:SetPoint("BOTTOMLEFT", 14, 94)
	panel.gold = Widgets:Text(sendBox, "text", "text2")
	panel.gold:SetPoint("BOTTOMRIGHT", -14, 92)
	panel.btn = Widgets:Button(sendBox, L.REP_MAIL_BTN, true, function() UI:Send(false) end)
	panel.btn:SetHeight(28)
	panel.btn:SetPoint("BOTTOMLEFT", 14, 50)
	panel.btn:SetPoint("BOTTOMRIGHT", -14, 50)
	panel.btn:HookScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, L.REP_MAIL_BTN_TITLE, self.why or L.REP_MAIL_BTN_TIP)
	end)
	panel.btn:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	local al = Widgets:Text(sendBox, "small", "text2", L.REP_MAIL_AUTO)
	al:SetPoint("BOTTOMLEFT", 14, 18)
	panel.auto = Widgets:Switch(sendBox, function(checked) module.db.autoMail = checked end)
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
	local inbox, others = R.InboxUI:Letters()
	-- plus rien à envoyer ni à relever : le carnet (0.7.184 ; avant, le panneau s'en allait)
	if #list == 0 and #inbox == 0 and not busy and not R.InboxUI:Busy() and panel.tab ~= "book" then
		panel.tab = "book"
	end
	-- onglet affiché : « Relever » seulement s'il y a des lettres à relever (ou un relevé en cours)
	local canTake = #inbox > 0 or R.InboxUI:Busy()
	if panel.tab == "take" and not canTake then panel.tab = "send" end
	if panel.tab == "send" and #list == 0 and not busy and canTake then panel.tab = "take" end
	local tt, ts, tb = panel.tabs.take, panel.tabs.send, panel.tabs.book
	tt:SetShown(canTake)
	tt.n:SetText(#inbox)
	tt.n:SetTextColor(T:RGB("accent"))
	ts.n:SetText(#list > 0 and #list or "")
	tt:ClearAllPoints()
	ts:ClearAllPoints()
	tb:ClearAllPoints()
	tt:SetPoint("TOPLEFT", 14, -44)
	ts:SetPoint("TOPLEFT", canTake and tt or panel, canTake and "TOPRIGHT" or "TOPLEFT", canTake and 22 or 14,
		canTake and 0 or -44)
	tb:SetPoint("TOPLEFT", ts, "TOPRIGHT", 22, 0)
	for _, b in pairs(panel.tabs) do
		local on = b.key == panel.tab
		b:SetWidth(math.ceil(b.text:GetStringWidth() + 5 + b.n:GetStringWidth()) + 2)
		b.text:SetTextColor(T:RGB(on and "white" or "text2"))
		b.line:SetShown(on)
	end
	panel.takeBox:SetShown(panel.tab == "take")
	panel.sendBox:SetShown(panel.tab == "send")
	panel.bookBox:SetShown(panel.tab == "book")
	if panel.tab == "take" then
		R.InboxUI:Refresh(inbox, others)
		return
	end
	if panel.tab == "book" then
		R.BookUI:Refresh()
		return
	end
	panel.count:SetText(L.REP_MAIL_LETTERS:format(#list))
	-- lignes : un titre par destinataire (lettres, frais), puis ses objets
	local entries, fees, gold = {}, 0, 0
	local byTo, order = {}, {}
	for _, lt in ipairs(list) do
		local gk = lt.fetch and (lt.to .. "#fetch") or lt.to -- le trajet : un titre à part
		if not byTo[gk] then
			byTo[gk] = { to = lt.to, c = lt.c, profs = lt.profs, hv = lt.hv, fetch = lt.fetch, n = 0, stacks = {} }
			if lt.to == module.db.goldChar and not lt.fetch then byTo[gk].central = true end
			order[#order + 1] = gk
		end
		local g = byTo[gk]
		g.n = g.n + 1
		for _, st in ipairs(lt.stacks) do g.stacks[#g.stacks + 1] = st end
		g.money = lt.money or g.money
		g.need = lt.need or g.need
		fees = fees + fee(lt)
		gold = gold + (lt.money or 0)
	end
	for _, key in ipairs(order) do
		local g = byTo[key]
		local why = table.concat(g.profs or {}, ", ")
		if g.hv then why = why ~= "" and (why .. ", " .. g.hv) or g.hv end
		if g.central then why = why ~= "" and (L.REP_GOLD_KEEPS .. ", " .. why) or L.REP_GOLD_KEEPS end
		if g.need then why = why ~= "" and (why .. ", " .. L.REP_MAIL_GOLD_NEED) or L.REP_MAIL_GOLD_NEED end
		if g.fetch then why = L.REP_MAIL_FETCH:format(g.fetch) end
		entries[#entries + 1] = { who = g.c, sub = L.REP_MAIL_WHO_SUB:format(why, g.n) }
		if g.money then entries[#entries + 1] = { gold = g.money, need = g.need } end
		for _, it in ipairs(R.GroupStacks(g.stacks)) do
			entries[#entries + 1] = { id = it.id, n = it.count, to = g.to, fetch = g.fetch ~= nil }
		end
	end
	if #entries == 0 then entries[1] = { text = L.REP_MAIL_NOTHING } end
	for _, r in ipairs(panel.rows) do r:Hide() end
	local fit = math.max(1, math.floor((panel.list:GetHeight() or 300) / ROW))
	panel.offset = math.max(0, math.min(panel.offset or 0, #entries - fit))
	for i = 1, math.min(fit, #entries - panel.offset) do
		local e = entries[panel.offset + i]
		local r = line(i)
		r.id, r.to, r.fetch = e.id, e.to, e.fetch
		r.gold = e.gold
		for _, w in ipairs({ r.icon, r.coin, r.name, r.n, r.who, r.sub }) do w:Hide() end
		if e.who then
			r.who:SetText(Data:DisplayName(e.who))
			r.who:SetTextColor(T:RGB(e.who.class or "text"))
			r.sub:SetText(e.sub)
			r.who:Show()
			r.sub:Show()
		elseif e.gold then
			-- or au perso central : pièce, « Or » et la réserve gardée, le montant à droite
			r.icon:SetItem(nil, "gold")
			r.coin:Show()
			local sub = e.need and L.REP_MAIL_GOLD_NEED
				or L.REP_MAIL_GOLD_SUB:format(Hydre:FormatMoney(R.Gold:Reserve(module.db, Data:Key())))
			r.name:SetText(T:Wrap(L.REP_MAIL_GOLD_LINE, "gold") .. "  " .. T:Wrap(sub, "text3"))
			r.n:SetText(Hydre:FormatMoney(e.gold))
			r.icon:Show()
			r.name:Show()
			r.n:Show()
		elseif e.id then
			local okI, icon = call(_G.C_Item and _G.C_Item.GetItemIconByID, e.id)
			local qc = T:ItemColor(e.id) -- qualité de l'objet (0.7.126)
			r.icon:SetItem(okI and safe(icon) or nil, qc)
			r.name:SetText(itemName(e.id))
			r.name:SetTextColor(T:RGB(qc))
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
	elseif money < fees + gold then
		why = L.REP_MAIL_NO_GOLD
	elseif busy then
		why = L.REP_MAIL_BUSY
	elseif R.InboxUI:Busy() then
		why = L.REP_INBOX_BUSY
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
	local inbox = R.InboxUI:Letters()
	if not panel then build() end
	if fresh then
		-- ouverture de la boîte : « Relever » s'il y a des lettres à relever, « Envoyer » s'il y a à envoyer, sinon le
		-- carnet (0.7.184 : le panneau s'ouvre toujours avec la boîte)
		panel.tab = #inbox > 0 and "take" or (#letters() > 0 and "send" or "book")
		fresh = false
	end
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", f, "TOPRIGHT", 8, 0)
	panel:Show()
	Widgets:Follow(panel, mailFrame, function() UI:Hide() end)
	self:Refresh()
	Hydre:After(0.3, function() Widgets:Redraw(panel) end)
end

-- Piles qu'Hydre a à envoyer à ce nom (infobulle du carnet).
function UI:PendingFor(name)
	local n = 0
	for _, lt in ipairs(letters()) do
		if lt.to == name then n = n + #lt.stacks end
	end
	return n
end

function UI:Hide()
	if panel then panel:Hide() end
end

---------------------------------------------------------------------------
-- Évènements (branchés par Repaire.lua)
---------------------------------------------------------------------------
function UI:MailOpened()
	open, closed, fresh = true, false, true
	Hydre:After(0.3, function()
		if not open then return end
		UI:Show()
		-- tout seul : un instant après, que la boîte aux lettres soit prête ; envoyer d'abord (place dans les sacs),
		-- puis relever les composants
		if module.db.autoMail then
			Hydre:After(1, function()
				local take = module.db.autoTake and true or false
				if not UI:Send(true, nil, nil, take) and take then R.InboxUI:TakeAll(true) end
			end)
		elseif module.db.autoTake then
			Hydre:After(1, function() R.InboxUI:TakeAll(true) end)
		end
		-- or seul, tout seul (onglet « Or ») : quand les objets ne partent pas tout seuls
		if module.db.goldAuto and not module.db.autoMail then
			Hydre:After(module.db.autoTake and 4 or 1, function()
				if open and not busy and not R.InboxUI:Busy() then UI:Send(true, nil, { gold = true }) end
			end)
		end
	end)
end

function UI:MailClosed()
	open, busy, waiting = false, false, nil
	R.InboxUI:Stop()
	self:Hide()
end

-- Module coupé : tout s'arrête (envoi et relevé en cours compris).
function UI:Stop()
	open, busy, waiting = false, false, nil
	R.InboxUI:Stop()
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

-- Boîte relue par le jeu (MAIL_INBOX_UPDATE) : l'onglet « Relever » suit (lettre vidée, nouvelle lettre).
function UI:InboxChanged()
	if open and not closed and not busy then self:Show() end
end
