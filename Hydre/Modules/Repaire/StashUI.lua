-- Hydre, module Repaire : panneau « ranger en banque » (5.2), collé à GAUCHE de la banque (EllesmereUI ou jeu ;
-- fenêtre du jeu jamais modifiée). Maquette validée : docs/maquette-repaire-ranger.png. « Ranger, puis trier » :
-- dépôt objet par objet par le clic droit du jeu (C_Container.UseContainerItem, banque ouverte ; essai 0.5.8), puis
-- tri de la banque et des sacs. Interrupteur : la même chose toute seule à l'ouverture de la banque.
-- « À envoyer » : préparé ici, envoyé à la boîte aux lettres (5.3).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local R = Hydre.Repaire
local Stash = R.Stash

local UI = {}
R.StashUI = UI

local W, ROW = 380, 24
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

-- Objets des sacs (et du sac de composants), par pile : { bag, slot, id, count, trade }.
local function readBags()
	local C, CI = _G.C_Container, _G.C_Item
	local out = {}
	for _, bag in ipairs(Hydre.Inventory:BagContainers()) do
		local okS, slots = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okS and safe(slots) or 0) do
			local okI, raw = call(C.GetContainerItemInfo, bag, slot)
			local info = okI and type(raw) == "table" and raw or {} --[[@as table]]
			local id = safe(info.itemID)
			if id then
				local okT, _, _, _, _, _, classID = call(CI and CI.GetItemInfoInstant, id)
				out[#out + 1] = { bag = bag, slot = slot, id = id, count = safe(info.stackCount) or 1,
					trade = okT and classID == 7, bound = safe(info.isBound) }
			end
		end
	end
	return out
end

local function bankFree()
	local C, free = _G.C_Container, 0
	for _, bag in ipairs(Hydre.Inventory:BankContainers()) do
		local ok, n = call(C and C.GetContainerNumFreeSlots, bag)
		n = ok and safe(n)
		if type(n) == "number" then free = free + n end
	end
	return free
end

-- Répartition de tout le compte (règles : Stash.lua) : quantités de chaque perso (sacs, banque, courrier), puis
-- Stash:Allocate. Rend moves, keepers, holdings, places[clé][objet] = { bags, bank, mail }, forSale (perso HV).
function R.Allocation()
	local db = module.db
	local holdings, places, ids, seen = {}, {}, {}, {}
	local trade, gear, herb, boundType = {}, {}, {}, {}
	local CI = _G.C_Item
	for key, c in pairs(Hydre.db.chars) do
		local inv = c.inv or {}
		local bound = inv.bound or {}
		holdings[key], places[key] = {}, {}
		for _, place in ipairs({ "bags", "bank", "mail" }) do
			for id, n in pairs(inv[place] or {}) do
				-- un objet lié ne s'envoie pas : ni compté, ni réparti (relevé des sacs et de la banque, et objets liés
				-- quand ramassés ou de quête, d'après le jeu ; 0.7.27)
				n = n - ((bound[place] or {})[id] or 0)
				if place ~= "mail" and n > 0 then
					if boundType[id] == nil then
						local okB, _, _, _, _, _, _, _, _, _, _, _, _, _, bind = call(CI and CI.GetItemInfo, id)
						bind = okB and safe(bind)
						boundType[id] = bind == 1 or bind == 4
					end
					if boundType[id] then n = 0 end
				end
				if n > 0 then
					holdings[key][id] = (holdings[key][id] or 0) + n
					places[key][id] = places[key][id] or {}
					places[key][id][place] = (places[key][id][place] or 0) + n
					if not seen[id] then
						seen[id] = true
						ids[#ids + 1] = id
						local okT, _, _, _, _, _, classID, subclassID = call(CI and CI.GetItemInfoInstant, id)
						trade[id] = okT and classID == 7
						herb[id] = trade[id] and subclassID == 9 -- artisanat · herbe
						-- arme ou armure verte, bleue, violette, pas liée quand ramassée : à désenchanter (0.5.24) ; aussi les
						-- autres objets désenchantables (Effigie en cire rudimentaire..., 0.5.31)
						if okT and (classID == 2 or classID == 4 or Hydre:OtherDisenchantable(id)) then
							local okQ, q = call(CI.GetItemQualityByID, id)
							local okB, _, _, _, _, _, _, _, _, _, _, _, _, _, bind = call(CI.GetItemInfo, id)
							q, bind = okQ and safe(q), okB and safe(bind)
							gear[id] = type(q) == "number" and q >= 2 and q <= 4 and bind ~= nil and bind ~= 1
						end
					end
				end
			end
		end
	end
	table.sort(ids)
	local moves, keepers, forSale = Stash:Allocate(Hydre.db.chars, holdings, ids, {
		uses = function(id)
			if gear[id] then return { [L.REP_ENCHANTING] = 1 } end -- équipement : à l'enchanteur
			return Hydre:ReagentProfessions(id)
		end,
		trade = trade, keep = db.keep, chosen = db.recipients, bank = db.bankChar, ah = db.hvChar,
		-- perso HV (0.7.26) : l'équipement, et le surplus au-delà d'un seuil, si le joueur l'a demandé
		hvGear = db.hvGear, gear = function(id) return gear[id] end, surplus = db.hvSurplus,
		-- où le joueur a dit qu'un objet doit aller (Inventaire, panneaux : gardé sur moi), noyau (0.7.25)
		dest = function(id) return Hydre:ItemDest(id) end,
		-- herbe, minerai, cuir sans perso pour s'en servir : au récolteur (0.7.22) ; table de récolte de Savoir-faire,
		-- sinon le type d'objet du jeu (artisanat · herbe)
		gatherOf = function(id) return Hydre:GatherProfession(id) or (herb[id] and L.REP_HERBALISM) or nil end,
		-- outil de métier : reste chez qui pratique le métier (0.7.25)
		toolOf = function(id) return Hydre:ToolProfession(id) end,
		-- objet réservé à une classe : au perso de cette classe (0.5.34)
		classOf = function(id) return Hydre:ItemClasses(id) or nil end, classLine = L.REP_RECV_CLASS,
		need = function(key, prof, id) return Hydre:ReagentNeed(key, prof, id) end,
		tailor = L.REP_TAILORING, firstAid = L.REP_FIRSTAID,
	})
	return moves, keepers, holdings, places, forSale
end

-- Quantités réservées par une récupération pour le perso connecté : [id] = n.
function R.FetchReserved()
	local F, Fetch, me = Hydre.Fetch:Get(), Hydre.Fetch, Data:Key()
	local reserved = {}
	local role = Fetch:RoleOf(F, me)
	if role == "receiver" then
		for _, it in ipairs(F.items or {}) do reserved[it.id] = it.n end
	elseif role == "sender" then
		for _, it in ipairs(Fetch:ToSend(F, me, Hydre.db.chars)) do reserved[it.id] = it.n end
	end
	return reserved
end

-- Lettres du trajet d'une récupération (panneau du courrier) : piles des sacs à envoyer au perso qui reçoit, la
-- dernière coupée s'il en faut moins (count = ce qui part, split = true). Rend to (clé), stacks, ou nil.
function R.FetchSend()
	local F, Fetch, me = Hydre.Fetch:Get(), Hydre.Fetch, Data:Key()
	if Fetch:RoleOf(F, me) ~= "sender" then return nil end
	local want = Fetch:ToSend(F, me, Hydre.db.chars)
	if #want == 0 then return nil end
	local stacks = {}
	for _, w in ipairs(Fetch:Withdrawals(readBags(), want)) do
		local st = w.stack
		stacks[#stacks + 1] = { bag = st.bag, slot = st.slot, id = st.id, count = w.n, split = w.split }
	end
	if #stacks == 0 then return nil end
	return F.to, stacks, F.what
end

-- Pour le perso connecté : piles à ranger en banque et piles à envoyer (groupes par perso, avec leurs métiers).
local function classify()
	local me = Data:Key()
	local moves, keepers = R.Allocation()
	local stacks = {}
	-- récupération en cours (Core/Fetch.lua) : ce que ce perso attend, ou doit envoyer au perso qui le reçoit,
	-- reste dans ses sacs (ni rangé en banque, ni envoyé à un autre ; l'envoi du trajet est une lettre à part)
	local reserved = R.FetchReserved()
	for _, it in ipairs(readBags()) do
		local r = reserved[it.id] or 0
		if r > 0 then
			reserved[it.id] = math.max(0, r - it.count)
		elseif not it.bound then
			stacks[#stacks + 1] = it -- un objet lié ne s'envoie pas
		end
	end
	local res = Stash:ForMe(me, stacks, moves, keepers)
	for key, g in pairs(res.send) do
		g.c = Hydre.db.chars[key]
		g.profs = {}
		local set = {}
		for _, m in ipairs(moves) do
			if m.from == me and m.to == key then
				if m.prof then
					if not set[m.prof] then
						set[m.prof] = true
						g.profs[#g.profs + 1] = m.prof
					end
				else
					-- rôle du compte : « perso Banque » ou « perso HV » (titre de la ligne)
					g.hv = m.role == "hv" and L.REP_STASH_AHCHAR or L.REP_STASH_HV
				end
			end
		end
		table.sort(g.profs)
	end
	return res
end

-- Pour le panneau du courrier (MailUI.lua) : la même répartition, et le regroupement par objet.
function R.ForMe() return classify() end

-- Regroupe les piles d'un même objet : { { id, count, stacks = { item... } } }, par nom.
local function group(list)
	local by, out = {}, {}
	for _, it in ipairs(list) do
		local g = by[it.id]
		if not g then
			g = { id = it.id, count = 0, stacks = {} }
			by[it.id] = g
			out[#out + 1] = g
		end
		g.count = g.count + it.count
		g.stacks[#g.stacks + 1] = it
	end
	table.sort(out, function(a, b) return itemName(a.id) < itemName(b.id) end)
	return out
end

-- Ranger tout le compte en cours (0.7.27) : ce qui part de chez ce perso et dort dans sa banque, à sortir avant
-- d'envoyer : { { id, n } } (ce qui part, moins ce que les sacs ont déjà).
local function bankOut()
	if not (module.db.tidy and module.db.tidy.plan) then return {} end
	local me = Data:Key()
	local moves = R.Allocation()
	local leaving, inBags = {}, {}
	for _, m in ipairs(moves) do
		if m.from == me then leaving[m.id] = (leaving[m.id] or 0) + m.n end
	end
	for _, it in ipairs(readBags()) do inBags[it.id] = (inBags[it.id] or 0) + it.count end
	local out = {}
	for id, n in pairs(leaving) do
		local want = n - (inBags[id] or 0)
		if want > 0 then out[#out + 1] = { id = id, n = want } end
	end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

---------------------------------------------------------------------------
-- Ranger, puis trier
---------------------------------------------------------------------------
-- onlyId : un seul objet (clic gauche sur sa ligne, 0.7.22) : ses piles seulement, sans tri.
function UI:Deposit(auto, onlyId, outDone)
	if busy or not open or (_G.InCombatLockdown and _G.InCombatLockdown()) then return end
	-- ranger tout le compte : d'abord sortir ce qui part (puis l'envoyer à la boîte aux lettres)
	if not onlyId and not outDone and R.BankStacks and R.Withdraw then
		local take = Hydre.Fetch:Withdrawals(R.BankStacks(), bankOut())
		if #take > 0 then
			busy = true
			R.Withdraw(take, function(n, full)
				busy = false
				Hydre:Print(full and L.REP_FETCH_FULL or L.REP_TIDY_OUT_DONE, n)
				Hydre:After(0.8, function() UI:Deposit(auto, nil, true) end)
			end)
			return
		end
	end
	local list = classify().bank
	if onlyId then
		local mine = {}
		for _, it in ipairs(list) do
			if it.id == onlyId then mine[#mine + 1] = it end
		end
		list = mine
	end
	if #list == 0 then
		if not auto then Hydre:Print(L.REP_STASH_NOTHING) end
		return
	end
	busy = true
	local done, full = 0, false
	local C = _G.C_Container
	local function step(i)
		if i > #list or not open or full then
			busy = false
			if onlyId then
				Hydre:Print(full and L.REP_STASH_FULL or L.REP_STASH_ONE_DONE, done)
				Hydre:After(0.5, function() UI:Refresh() end)
				return
			end
			Hydre:Print(full and L.REP_STASH_FULL or L.REP_STASH_DONE, done)
			-- puis trier la banque et les sacs (tri du jeu)
			Hydre:After(0.5, function()
				if open and C and C.SortBankBags then pcall(C.SortBankBags) end
				Hydre:After(1.5, function()
					if C and C.SortBags then pcall(C.SortBags) end
					UI:Refresh()
				end)
			end)
			return
		end
		if bankFree() == 0 then
			full = true
			return step(i)
		end
		local it = list[i]
		local ok, raw = call(C.GetContainerItemInfo, it.bag, it.slot)
		if ok and type(raw) == "table" and safe(raw.itemID) == it.id then
			if call(C.UseContainerItem, it.bag, it.slot) then done = done + 1 end
		end
		Hydre:After(0.25, function() step(i + 1) end)
	end
	step(1)
end

---------------------------------------------------------------------------
-- Panneau
---------------------------------------------------------------------------
local function line(i)
	local r = panel.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, panel.list)
	r:SetHeight(ROW)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r.label = Widgets:Label(r, "")
	r.label:SetPoint("BOTTOMLEFT", 0, 4)
	r.right = Widgets:Text(r, "small", "text3")
	r.right:SetPoint("BOTTOMRIGHT", 0, 4)
	r.sep = Widgets:Line(r, "line")
	r.sep:SetPoint("BOTTOMLEFT")
	r.sep:SetPoint("BOTTOMRIGHT")
	r.icon = Widgets:ClassIcon(r, 15)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 22, 0)
	r.name:SetWidth(W - 28 - 22 - 70)
	r.n = Widgets:Text(r, "small", "text")
	r.n:SetPoint("RIGHT", 0, 0)
	r.who = Widgets:Text(r, "text", "text")
	r.who:SetPoint("LEFT", 0, 0)
	r.profs = Widgets:Text(r, "small", "text3")
	r.profs:SetPoint("LEFT", r.who, "RIGHT", 8, 0)
	-- clic droit : garder sur moi (jamais rangé ni envoyé), ou ne plus le garder (partie « Gardés sur moi ») ;
	-- clic gauche sur un objet à ranger : le ranger tout de suite (0.7.22, demande du joueur)
	r:SetScript("OnClick", function(self, button)
		if not self.id or busy then return end
		if button == "RightButton" then
			Hydre:SetItemDest(self.id, Hydre:ItemDest(self.id) ~= "keep" and "keep" or nil)
			Widgets:HideGameTip(self)
			UI:Refresh()
		elseif self.kind == "bank" then
			Widgets:HideGameTip(self)
			UI:Deposit(false, self.id)
		end
	end)
	r:SetScript("OnEnter", function(self)
		if self.id then
			local tip = self.kind == "kept" and L.REP_KEPT_TIP or (self.kind == "bank" and L.REP_STASH_ITEM_TIP)
				or L.REP_KEEP_TIP
			Widgets:ShowGameTip(self, "item", self.id, { "TOPRIGHT", panel, "TOPLEFT", -6, 0 }, { { tip, "text2" } })
		end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	panel.rows[i] = r
	return r
end

local function build()
	panel = CreateFrame("Frame", "HydreStashPanel", _G.UIParent)
	panel:SetSize(W, 560)
	panel:SetFrameStrata("HIGH")
	panel:SetClampedToScreen(true)
	Widgets:Parchment(panel) -- vieux parchemin foncé, couleur de classe (0.7.120)
	-- en-tête commun (docs/maquette-fenetres-style.png, B, 0.7.106)
	local head = Widgets:Header(panel, L.REP_STASH_TITLE, "parchment")
	panel.who = Widgets:Text(panel, "text", "text")
	panel.who:SetPoint("TOPLEFT", 14, -46)
	panel.free = Widgets:Text(panel, "small", "text2")
	panel.free:SetPoint("TOPRIGHT", -14, -47)
	local l1 = Widgets:Line(panel, "line")
	l1:SetPoint("TOPLEFT", 14, -66)
	l1:SetPoint("TOPRIGHT", -14, -66)
	panel.list = CreateFrame("Frame", nil, panel)
	panel.list:SetPoint("TOPLEFT", 14, -72)
	panel.list:SetPoint("BOTTOMRIGHT", -14, 96)
	panel.list:EnableMouseWheel(true)
	panel.list:SetScript("OnMouseWheel", function(_, delta)
		panel.offset = math.max(0, (panel.offset or 0) - delta * 2)
		UI:Refresh()
	end)
	panel.rows, panel.offset = {}, 0
	panel.btn = Widgets:Button(panel, L.REP_STASH_BTN, true, function() UI:Deposit(false) end)
	panel.btn:SetHeight(28)
	panel.btn:SetPoint("BOTTOMLEFT", 14, 50)
	panel.btn:SetPoint("BOTTOMRIGHT", -14, 50)
	panel.btn:HookScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, L.REP_STASH_BTN_TITLE, self.why or L.REP_STASH_BTN_TIP)
	end)
	panel.btn:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	local al = Widgets:Text(panel, "small", "text2", L.REP_STASH_AUTO)
	al:SetPoint("BOTTOMLEFT", 14, 18)
	panel.auto = Widgets:Switch(panel, function(checked) module.db.autoStash = checked end)
	panel.auto:SetPoint("BOTTOMRIGHT", -14, 14)
end

function UI:Refresh(reset)
	if not (panel and panel:IsShown()) then return end
	local db = module.db
	local c = Data:Current()
	if not c then return end
	if reset then
		for _, fs in ipairs({ panel.who, panel.free, panel.btn.label }) do
			local t = fs:GetText()
			fs:SetText("")
			fs:SetText(t)
		end
	end
	panel.who:SetText(Data:DisplayName(c))
	panel.who:SetTextColor(T:RGB(c.class or "text"))
	panel.free:SetText(L.REP_STASH_FREE:format(bankFree()))
	local res = classify()
	-- lignes : titres de partie, persos, objets
	local entries = {}
	local function add(e) entries[#entries + 1] = e end
	local mine = {}
	for prof in pairs(c.professions or {}) do mine[#mine + 1] = prof end
	table.sort(mine)
	local bankGroups = group(res.bank)
	-- titre court ; les métiers sur la ligne dessous (le titre en petites capitales sortait du panneau)
	add({ label = L.REP_STASH_BANK })
	-- vos métiers, trois par ligne (sur deux lignes ou plus, plutôt que coupés)
	if #mine == 0 then
		add({ text = L.REP_STASH_MINE:format(L.REP_STASH_NONE_PROF) })
	else
		for k = 1, #mine, 3 do
			local part = table.concat({ unpack(mine, k, math.min(#mine, k + 2)) }, ", ") .. (k + 2 < #mine and "," or "")
			add({ text = k == 1 and L.REP_STASH_MINE:format(part) or part })
		end
	end
	for _, g in ipairs(bankGroups) do add({ id = g.id, n = g.count, kind = "bank" }) end
	if #bankGroups == 0 then add({ text = L.REP_STASH_EMPTY }) end
	local keys = {}
	for key in pairs(res.send) do keys[#keys + 1] = key end
	table.sort(keys)
	if #keys > 0 then
		add({ label = L.REP_STASH_SEND, right = L.REP_STASH_MAIL })
		for _, key in ipairs(keys) do
			local g = res.send[key]
			local profs = table.concat(g.profs, ", ")
			if g.hv then profs = profs ~= "" and (profs .. ", " .. g.hv) or g.hv end
			add({ who = g.c, profs = profs })
			for _, it in ipairs(group(g.items)) do add({ id = it.id, n = it.count, kind = "send" }) end
		end
	end
	-- ranger tout le compte : ce qui part et dort dans la banque, sorti avant de ranger (0.7.27)
	local out = bankOut()
	if #out > 0 then
		add({ label = L.REP_TIDY_OUT, right = L.REP_STASH_MAIL })
		for _, it in ipairs(out) do add({ id = it.id, n = it.n, kind = "out" }) end
	end
	-- gardés sur moi : clic droit pour ne plus les garder (avant, un objet gardé disparaissait du panneau)
	local kept, inBags = {}, {}
	for _, it in ipairs(readBags()) do inBags[it.id] = (inBags[it.id] or 0) + it.count end
	for id, d in pairs(Hydre.db.itemDest or {}) do
		if d == "keep" then kept[#kept + 1] = id end
	end
	if #kept > 0 then
		table.sort(kept, function(a, b) return itemName(a) < itemName(b) end)
		add({ label = L.REP_STASH_KEPT, right = L.REP_STASH_KEPT_RIGHT })
		for _, id in ipairs(kept) do add({ id = id, n = inBags[id] or 0, kind = "kept" }) end
	end
	if not Hydre:HasReagentSource() then add({ text = L.REP_STASH_NO_SOURCE }) end
	-- affichage (molette)
	for _, r in ipairs(panel.rows) do r:Hide() end
	local fit = math.max(1, math.floor((panel.list:GetHeight() or 300) / ROW))
	panel.offset = math.max(0, math.min(panel.offset or 0, #entries - fit))
	for i = 1, math.min(fit, #entries - panel.offset) do
		local e = entries[panel.offset + i]
		local r = line(i)
		r.id, r.kind = e.id, e.kind
		for _, w in ipairs({ r.label, r.right, r.sep, r.icon, r.name, r.n, r.who, r.profs }) do w:Hide() end
		if e.label then
			r.label:SetText(T:SmallCaps(e.label))
			r.right:SetText(e.right or "")
			r.label:Show()
			r.right:Show()
			r.sep:Show()
		elseif e.who then
			r.who:SetText(Data:DisplayName(e.who))
			r.who:SetTextColor(T:RGB(e.who.class or "text"))
			r.profs:SetText(e.profs or "")
			r.who:Show()
			r.profs:Show()
		elseif e.id then
			local okI, icon = call(_G.C_Item and _G.C_Item.GetItemIconByID, e.id)
			local qc = T:ItemColor(e.id) -- qualité de l'objet (0.7.126) ; gardé sur soi : grisé
			r.icon:SetItem(okI and safe(icon) or nil, qc)
			r.name:SetText(itemName(e.id))
			r.name:SetTextColor(T:RGB(e.kind == "kept" and "text2" or qc))
			r.n:SetText(e.n > 0 and ("×" .. e.n) or "")
			r.icon:Show()
			r.name:Show()
			r.n:Show()
		else
			r.name:SetText(e.text or "")
			r.name:SetTextColor(T:RGB("text3"))
			r.name:Show()
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -((i - 1) * ROW))
		r:SetPoint("TOPRIGHT", 0, -((i - 1) * ROW))
		r:Show()
	end
	local n = #res.bank + #out
	local why
	if n == 0 then why = L.REP_STASH_NOTHING elseif busy then why = L.REP_STASH_BUSY end
	panel.btn.why = why
	panel.btn.label:SetText(n > 0 and L.REP_STASH_BTN_N:format(n) or L.REP_STASH_BTN)
	panel.btn:SetAlpha(why and 0.4 or 1)
	panel.btn:SetEnabled(not why)
	panel.auto:SetChecked(db.autoStash)
	Hydre:After(0, function() if panel:IsShown() then Widgets:Redraw(panel.list) end end)
end

function UI:Show()
	local f = bankFrame()
	if not (module and f) then return end
	if not panel then build() end
	panel:ClearAllPoints()
	panel:SetPoint("TOPRIGHT", f, "TOPLEFT", -8, 0)
	panel:Show()
	Widgets:Follow(panel, bankFrame, function() UI:Hide() end)
	self:Refresh()
	Hydre:After(0.3, function() Widgets:Redraw(panel) end)
end

function UI:Hide()
	if panel then panel:Hide() end
end

---------------------------------------------------------------------------
-- Évènements (branchés par Repaire.lua)
---------------------------------------------------------------------------
function UI:BankOpened()
	open = true
	-- la fenêtre de banque (EllesmereUI ou jeu) s'affiche un instant après l'évènement
	Hydre:After(0.3, function()
		if not open then return end
		UI:Show()
		if module.db.autoStash then UI:Deposit(true) end
	end)
end

function UI:BankClosed()
	open, busy = false, false
	self:Hide()
end

-- Module coupé : tout s'arrête (rangement en cours compris).
function UI:Stop()
	open, busy = false, false
	self:Hide()
end

function UI:BagsChanged()
	if panel and panel:IsShown() and not busy then self:Refresh() end
end

R.GroupStacks = group
