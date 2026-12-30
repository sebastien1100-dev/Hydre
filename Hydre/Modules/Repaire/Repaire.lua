-- Hydre, module Repaire (étape 5) : sacs et banques du compte. 5.1 « Trier » : rubrique Repaire (place libre du
-- compte, perso le plus plein, banques à revoir ; sacs et banque de chaque perso) et deux boutons « Trier mes sacs »,
-- « Trier la banque » (fonctions de tri du jeu, C_Container.SortBags / SortBankBags ; essai 0.5.0).
-- Maquette validée : docs/maquette-repaire.png. Version simple d'abord (joueur, 01/12/2026) ; on améliorera ensuite.
-- 5.2 « Ranger en banque » : panneau collé à la banque (StashUI.lua) ; ici le choix du perso « banque / HV ».
-- Ne dépend que du noyau (relevés des sacs et de la banque : Core/DataInventory.lua ; métiers qui se servent d'un
-- objet : Hydre:ReagentProfessions, rempli par Savoir-faire).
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
	r = CreateFrame("Frame", nil, page.place)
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

local buildRecv

local function build(root)
	page = root
	root.rows, root.offset = {}, 0
	-- onglets « Place » et « À recevoir » (en haut à droite)
	root.tabs = {}
	local x = 0
	-- onglet « Or » (0.7.34, docs/maquette-rangement-or.png) : centraliser l'or du compte (GoldUI.lua)
	-- onglet « Journal » (0.7.94, docs/maquette-rangement-journal.png) : lettres envoyées et reçues (LogUI.lua)
	for i, t in ipairs({ { "log", L.REP_TAB_LOG }, { "gold", L.REP_TAB_GOLD }, { "conso", L.REP_TAB_CONSO },
		{ "recv", L.REP_TAB_RECV }, { "place", L.REP_TAB_PLACE } }) do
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
			R.Refresh()
		end)
		root.tabs[i] = tb
		x = x + tb:GetWidth() + 24
	end
	root.tab = "place"
	-- ranger tout le compte (0.7.27, docs/maquette-rangement-trajet.png) : à gauche, au-dessus des deux onglets
	root.tidy = Widgets:Button(root, L.REP_TIDY_BTN, true, function() R.TidyUI:Start() end)
	root.tidy:SetPoint("TOPLEFT", 0, 4)
	root.tidy:HookScript("OnEnter", function(self) Widgets:ShowTooltip(self, L.REP_TIDY_BTN, L.REP_TIDY_TIP) end)
	root.tidy:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	root.tidyN = Widgets:Text(root, "small", "text2")
	root.tidyN:SetPoint("LEFT", root.tidy, "RIGHT", 12, 0)
	local frame = CreateFrame("Frame", nil, root)
	frame:SetPoint("TOPLEFT", 0, -30)
	frame:SetPoint("BOTTOMRIGHT")
	root.place = frame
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
	frame.sBags, frame.sFull, frame.sStale = frame.sBags, frame.sFull, frame.sStale
	root.sBags, root.sFull, root.sStale = frame.sBags, frame.sFull, frame.sStale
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
	root.sortBags, root.sortBank = frame.sortBags, frame.sortBank
	-- objets à ouvrir (0.7.181, OpenUI.lua) : montrer le bouton ; objets ignorés, tout remettre
	frame.openShow = Widgets:Check(frame, function(checked)
		module.db.openShow = checked
		R.OpenUI:Update()
	end)
	frame.openShow:SetPoint("BOTTOMLEFT", 0, 12)
	frame.openShow.text = Widgets:Text(frame, "text", "text", L.REP_OPEN_SHOW)
	frame.openShow.text:SetPoint("LEFT", frame.openShow, "RIGHT", 8, 0)
	frame.openShow:HookScript("OnEnter", function(self) Widgets:ShowTooltip(self, L.REP_OPEN_SHOW, L.REP_OPEN_SHOW_TIP) end)
	frame.openShow:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	frame.openIgn = CreateFrame("Button", nil, frame)
	frame.openIgn.text = Widgets:Text(frame.openIgn, "small", "text2")
	frame.openIgn.text:SetPoint("LEFT")
	frame.openIgn:SetPoint("LEFT", frame.openShow.text, "RIGHT", 16, 0)
	frame.openIgn:SetScript("OnClick", function()
		R.OpenUI:ClearIgnored()
		R.Refresh()
	end)
	frame.openIgn:SetScript("OnEnter", function(self)
		self.text:SetTextColor(T:RGB("text"))
		Widgets:ShowTooltip(self, L.REP_OPEN_SHOW, L.REP_OPEN_IGNORED_TIP)
	end)
	frame.openIgn:SetScript("OnLeave", function(self)
		self.text:SetTextColor(T:RGB("text2"))
		Widgets:HideTooltip(self)
	end)
	buildRecv(root)
	R.GoldUI:Build(root)
	R.LogUI:Build(root)
	R.ConsoUI:Build(root) -- onglet « Consommables » (0.7.183)
end

---------------------------------------------------------------------------
-- Onglet « À recevoir » (maquette docs/maquette-repaire-recevoir.png) : chaque métier du compte et le perso qui en
-- reçoit les composants (choisi, sinon le plus haut), ce qu'il doit recevoir ; « Personne ne s'en sert » et le perso
-- banque / HV ; à droite, le détail de la ligne choisie (objet par objet, et chez qui il se trouve).
---------------------------------------------------------------------------
local RECV_ROW, LEFT_W = 40, 470
local HV_H = 260 -- règles du perso HV, au-dessus de « Lui partira »

local function itemName(id)
	local name = Hydre.db.itemNames and Hydre.db.itemNames[id]
	if name then return name end
	local ok, n = pcall(_G.C_Item and _G.C_Item.GetItemNameByID, id)
	if ok and type(n) == "string" and not (_G.issecretvalue and _G.issecretvalue(n)) then return n end
	return "?"
end

local function recvRow(i)
	local v = page.recv
	local r = v.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, v)
	r:SetSize(LEFT_W, RECV_ROW)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -7, 2)
	r.hover:SetPoint("BOTTOMRIGHT", 7, -2)
	r.hover:SetColorTexture(T:Hollow())
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 0, -8)
	r.name:SetWidth(150)
	r.dot = r:CreateTexture(nil, "OVERLAY")
	r.dot:SetTexture(T.tex.dot)
	r.dot:SetSize(4, 4)
	r.dot:SetVertexColor(T:RGB("accent"))
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	r.sub:SetWidth(170)
	r.n = Widgets:Text(r, "small", "text")
	r.n:SetPoint("TOPRIGHT", 0, -9)
	r.dd = Widgets:Dropdown(r, 170, function() return r.choices() end, function(value) r.onPick(value) end)
	r.dd:SetPoint("TOPLEFT", 165, -4)
	r:SetScript("OnClick", function(self)
		if not self.sel then return end -- titre « Rôles du compte »
		page.recvSel = self.sel
		R.Refresh()
	end)
	v.rows[i] = r
	return r
end

local function detailRow(i)
	local v = page.recv
	local r = v.details[i]
	if r then return r end
	r = CreateFrame("Frame", nil, v)
	r:SetHeight(36)
	r.icon = Widgets:ClassIcon(r, 15)
	r.icon:SetPoint("TOPLEFT", 0, -2)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 22, -2)
	r.name:SetWidth(220)
	r.n = Widgets:Text(r, "small", "text")
	r.n:SetPoint("TOPRIGHT", 0, -3)
	r.where = Widgets:Text(r, "small", "text3")
	r.where:SetPoint("TOPLEFT", 22, -19)
	r.where:SetWidth(320)
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.id then Widgets:ShowGameTip(self, "item", self.id, { "TOPRIGHT", self, "TOPLEFT", -8, 0 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	v.details[i] = r
	return r
end

function buildRecv(root)
	local v = CreateFrame("Frame", nil, root)
	v:SetPoint("TOPLEFT", 0, -30)
	v:SetPoint("BOTTOMRIGHT")
	root.recv = v
	v.rows, v.details = {}, {}
	v:EnableMouseWheel(true)
	v:SetScript("OnMouseWheel", function(_, delta)
		page.recvOffset = math.max(0, (page.recvOffset or 0) - delta)
		R.Refresh()
	end)
	local h1 = Widgets:Label(v, L.REP_RECV_PROF)
	h1:SetPoint("TOPLEFT", 0, -8)
	local h2 = Widgets:Label(v, L.REP_RECV_BY)
	h2:SetPoint("TOPLEFT", 165, -8)
	local h3 = Widgets:Label(v, L.REP_RECV_N)
	h3:SetPoint("TOPRIGHT", v, "TOPLEFT", LEFT_W, -8)
	local l1 = Widgets:Line(v, "line")
	l1:SetPoint("TOPLEFT", 0, -22)
	l1:SetWidth(LEFT_W)
	v.dTitle = Widgets:Section(v, "")
	v.dTitle:SetPoint("TOPLEFT", LEFT_W + 40, -8)
	v.dTitle:SetPoint("TOPRIGHT", 0, -8)
	v.dNone = Widgets:Text(v, "small", "text3")
	v.dNone:SetPoint("TOPLEFT", LEFT_W + 40, -34)
	-- perso HV : ses règles au-dessus de « Lui partira » (0.7.26, docs/maquette-rangement-roles.png)
	local h = CreateFrame("Frame", nil, v)
	h:SetPoint("TOPLEFT", LEFT_W + 40, -30)
	h:SetPoint("TOPRIGHT", 0, -30)
	h:SetHeight(HV_H)
	v.hv = h
	local function rule(y, name, sub, color)
		local n = Widgets:Text(h, "text", color or "text", name)
		n:SetPoint("TOPLEFT", 0, -y)
		local st = Widgets:Text(h, "small", "text3", sub)
		st:SetPoint("TOPLEFT", n, "BOTTOMLEFT", 0, -2)
		return n
	end
	rule(8, L.REP_HV_DEST, L.REP_HV_DEST_SUB)
	h.destN = Widgets:Text(h, "small", "text")
	h.destN:SetPoint("TOPRIGHT", 0, -9)
	rule(56, L.REP_HV_GEAR, L.REP_HV_GEAR_SUB)
	h.gear = Widgets:Switch(h, function(checked)
		module.db.hvGear = checked
		R.Refresh()
		if R.StashUI then R.StashUI:Refresh() end
	end)
	h.gear:SetPoint("TOPRIGHT", 0, -58)
	rule(104, L.REP_HV_SURPLUS, L.REP_HV_SURPLUS_SUB)
	h.surplus = Widgets:Slider(h, { min = 0, max = 500, step = 10, width = 220, onChange = function(value, final)
		module.db.hvSurplus = value
		if final then
			R.Refresh()
			if R.StashUI then R.StashUI:Refresh() end
		end
	end })
	h.surplus:SetPoint("TOPRIGHT", 0, -144)
	-- règle à venir : demande les prix de l'hôtel des ventes (futur module HV), grisée en attendant
	rule(180, L.REP_HV_WORTH, L.REP_HV_WORTH_SUB, "text3")
	h.worth = Widgets:Switch(h, function() end)
	h.worth:SetPoint("TOPRIGHT", 0, -182)
	h.worth:SetChecked(false)
	h.worth:Disable()
	h.worth:SetAlpha(0.4)
	local lab = Widgets:Section(h, L.REP_HV_LEAVES)
	lab:SetPoint("TOPLEFT", 0, -(HV_H - 22))
	lab:SetPoint("TOPRIGHT", 0, -(HV_H - 22))
end

-- Ce que reçoit chaque ligne : { [ligne] = { [objet] = { n, from = { [clé] = n } } } } (ligne : métier, ou un rôle
-- du compte, « bank » ou « hv »).
local function received(moves)
	local out = {}
	for _, m in ipairs(moves) do
		local line = m.prof or m.role or "bank"
		out[line] = out[line] or {}
		local e = out[line][m.id] or { n = 0, from = {} }
		out[line][m.id] = e
		e.n = e.n + m.n
		e.from[m.from] = (e.from[m.from] or 0) + m.n
		e.to = m.to
		e.why = e.why or m.why
	end
	return out
end

local function countText(list)
	local n, objects = 0, 0
	for _, e in pairs(list or {}) do
		objects = objects + 1
		n = n + e.n
	end
	if objects == 0 then return L.REP_RECV_NOTHING, true end
	return L.REP_RECV_COUNT:format(objects, n), false
end

local function refreshRecv()
	local v = page.recv
	local chars = Hydre.db.chars
	local db = module.db
	db.recipients = db.recipients or {}
	local moves, _, _, places = R.Allocation()
	local got = received(moves)
	local Stash = R.Stash
	local all = {}
	for w in (L.SF_ALL or ""):gmatch("[^,]+") do all[#all + 1] = w end
	local profs = Stash:Professions(chars, all)
	local lines = {}
	for _, prof in ipairs(profs) do lines[#lines + 1] = prof end
	lines[#lines + 1] = "class"
	-- rôles du compte (0.7.25, docs/maquette-rangement-roles.png) : perso Banque, perso HV
	lines[#lines + 1] = "roles"
	lines[#lines + 1] = "bank"
	lines[#lines + 1] = "hv"
	if not page.recvSel or page.recvSel == "roles" then page.recvSel = lines[1] end
	for _, r in ipairs(v.rows) do r:Hide() end
	local y = 30
	-- molette : autant de lignes que de place
	local fit = math.max(1, math.floor(((v:GetHeight() or 400) - 40) / (RECV_ROW + 2)))
	page.recvOffset = math.max(0, math.min(page.recvOffset or 0, #lines - fit))
	local visible = {}
	for k = page.recvOffset + 1, math.min(#lines, page.recvOffset + fit) do visible[#visible + 1] = lines[k] end
	for i, line in ipairs(visible) do
		local r = recvRow(i)
		r.sel = line ~= "roles" and line or nil
		local on = page.recvSel == line
		r.hover:SetShown(on)
		r.dd:SetShown(line ~= "class" and line ~= "roles")
		-- sous-titre : toute la largeur sur la ligne sans menu déroulant, sinon la colonne du nom (texte tronqué, 0.7.24)
		r.sub:SetWidth(line == "class" and (LEFT_W - 70) or 160)
		r.name:SetWidth(line == "roles" and LEFT_W or 150) -- titre « Rôles du compte » : toute la largeur
		if line == "class" then
			-- objets réservés à une classe : chacun va au perso de sa classe (pas de choix)
			r.name:SetText(L.REP_RECV_CLASS)
			r.sub:SetText(L.REP_RECV_CLASS_SUB)
		elseif line == "roles" then
			r.name:SetText(T:SmallCaps(L.REP_ROLES))
			r.sub:SetText("")
		elseif line == "bank" or line == "hv" then
			-- perso Banque (ce dont personne ne se sert, gardé dans sa banque) ; perso HV (à vendre, gardé dans ses sacs)
			local field = line == "bank" and "bankChar" or "hvChar"
			r.name:SetText(line == "bank" and L.REP_ROLE_BANK or L.REP_ROLE_HV)
			r.sub:SetText(line == "bank" and L.REP_ROLE_BANK_SUB or L.REP_ROLE_HV_SUB)
			local rc = db[field] and chars[db[field]]
			r.dd:SetValue(db[field], rc and Data:DisplayName(rc) or L.REP_HV_NONE, rc and rc.class or "text3")
			r.choices = function()
				local list = { { false, L.REP_HV_NONE, "text3" } }
				local keys = {}
				for key in pairs(chars) do keys[#keys + 1] = key end
				table.sort(keys, function(a, b) return Data:DisplayName(chars[a]) < Data:DisplayName(chars[b]) end)
				for _, key in ipairs(keys) do list[#list + 1] = { key, Data:DisplayName(chars[key]), chars[key].class } end
				return list
			end
			r.onPick = function(value)
				db[field] = value or nil
				R.Refresh()
				if R.StashUI then R.StashUI:Refresh() end
			end
		else
			r.name:SetText(line)
			r.sub:SetText(line == L.REP_FIRSTAID and L.REP_RECV_FIRSTAID_SUB or "")
			local who = Stash:Recipient(chars, line, db.recipients[line])
			local c = who and chars[who]
			local p = c and c.professions and c.professions[line]
			-- à droite : le niveau, ou un petit trait gris (métier pas appris ; icône de l'interrupteur coupé)
			local col = T:Color("text3")
			local dash = ("|T%s:0:0:0:0:32:32:0:32:0:32:%d:%d:%d|t"):format(T.tex.dash,
				math.floor(col.r * 255 + 0.5), math.floor(col.g * 255 + 0.5), math.floor(col.b * 255 + 0.5))
			local function right(pp) return pp and tostring(pp.rank or 0) or dash end
			r.dd:SetValue(who, c and Data:DisplayName(c) or L.REP_HV_NONE, c and c.class or "text3", c and right(p) or nil)
			r.choices = function()
				-- d'abord ceux qui pratiquent le métier (du plus haut au plus bas), puis les autres (« pas appris »)
				local list = {}
				for key, ch in pairs(chars) do
					local pp = ch.professions and ch.professions[line]
					list[#list + 1] = { key, Data:DisplayName(ch), ch.class, right(pp), pp and (pp.rank or 0) or -1 }
				end
				table.sort(list, function(a, b)
					if a[5] ~= b[5] then return a[5] > b[5] end
					return a[2] < b[2]
				end)
				return list
			end
			r.onPick = function(value)
				db.recipients[line] = value
				R.Refresh()
				if R.StashUI then R.StashUI:Refresh() end
			end
		end
		r.name:SetTextColor(T:RGB(line == "roles" and "label" or (on and "white" or "text")))
		r.dot:ClearAllPoints()
		r.dot:SetPoint("LEFT", r.name, "LEFT", math.ceil(r.name:GetStringWidth()) + 6, 0)
		r.dot:SetShown(on)
		local txt, none = countText(got[line == "class" and L.REP_RECV_CLASS or line])
		if line == "roles" then txt = "" end
		r.n:SetText(txt)
		r.n:SetTextColor(T:RGB(none and "text3" or "text"))
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:Show()
		y = y + RECV_ROW + ((line == L.REP_FIRSTAID or line == "bank" or line == "hv") and 8 or 0)
	end
	-- détail de la ligne choisie
	local sel = page.recvSel
	local who
	if sel == "class" then
		who = nil
	elseif sel == "bank" or sel == "hv" then
		local k = sel == "bank" and db.bankChar or db.hvChar
		who = k and chars[k]
	else
		local k = Stash:Recipient(chars, sel, db.recipients[sel])
		who = k and chars[k]
	end
	if sel == "class" then
		v.dTitle:SetText(L.REP_RECV_CLASS)
	else
		local title = sel == "bank" and L.REP_ROLE_BANK or (sel == "hv" and L.REP_ROLE_HV or sel)
		v.dTitle:SetText(title .. "  »  "
			.. (who and Data:DisplayName(who) or "-"))
	end
	for _, d in ipairs(v.details) do d:Hide() end
	-- perso HV : ses règles en haut du détail
	local isHv = sel == "hv"
	v.hv:SetShown(isHv)
	if isHv then
		local nDest = 0
		for _, d in pairs(Hydre.db.itemDest or {}) do
			if d == "hv" then nDest = nDest + 1 end
		end
		v.hv.destN:SetText(L.REP_HV_DEST_N:format(nDest))
		v.hv.gear:SetChecked(db.hvGear)
		v.hv.surplus:SetValue(db.hvSurplus or 0)
	end
	local items = {}
	for id, e in pairs(got[sel == "class" and L.REP_RECV_CLASS or sel] or {}) do items[#items + 1] = { id = id, e = e } end
	table.sort(items, function(a, b) return itemName(a.id) < itemName(b.id) end)
	v.dNone:SetText(#items == 0 and L.REP_RECV_DETAIL_NONE or "")
	local dy = isHv and (34 + HV_H) or 34
	v.dNone:ClearAllPoints()
	v.dNone:SetPoint("TOPLEFT", LEFT_W + 40, -dy)
	local maxRows = math.max(1, math.floor(((v:GetHeight() or 400) - dy - 6) / 40))
	for i, it in ipairs(items) do
		if i > maxRows then break end
		local d = detailRow(i)
		d.id = it.id
		local okI, icon = pcall(_G.C_Item and _G.C_Item.GetItemIconByID, it.id)
		d.icon:SetItem(okI and icon or nil, "line2")
		d.name:SetText(itemName(it.id))
		d.n:SetText("×" .. it.e.n)
		local parts = {}
		for key, n in pairs(it.e.from) do
			local c = chars[key]
			local pl = places[key] and places[key][it.id] or {}
			local where = {}
			for _, place in ipairs({ "bags", "bank", "mail" }) do
				if pl[place] then where[#where + 1] = L["REP_PLACE_" .. place:upper()] end
			end
			local who = c and T:Wrap(Data:DisplayName(c), c.class or "text") or "?"
			parts[#parts + 1] = L.REP_RECV_FROM:format(who, table.concat(where, ", "), n)
		end
		table.sort(parts)
		-- objet de classe : à qui il va
		local to = sel == "class" and it.e.to and chars[it.e.to]
		if to then table.insert(parts, 1, "» " .. T:Wrap(Data:DisplayName(to), to.class or "text")) end
		-- perso HV : pourquoi l'objet lui part
		local why = isHv and it.e.why
		if why == "surplus" then
			table.insert(parts, 1, L.REP_HV_WHY_SURPLUS:format(db.hvSurplus or 0))
		elseif why then
			table.insert(parts, 1, why == "gear" and L.REP_HV_WHY_GEAR or L.REP_HV_WHY_DEST)
		end
		d.where:SetText(table.concat(parts, " · "))
		d:ClearAllPoints()
		d:SetPoint("TOPLEFT", v, "TOPLEFT", LEFT_W + 40, -dy)
		d:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, -dy)
		d:Show()
		dy = dy + 40
	end
end

local function setEnabled(b, why)
	b.why = why
	b:SetEnabled(not why)
	b:SetAlpha(why and 0.4 or 1)
end

function R.Refresh()
	if not (page and page:IsVisible()) then return end
	for _, tb in ipairs(page.tabs) do
		local on = tb.key == page.tab
		tb.text:SetTextColor(T:RGB(on and "white" or "text2"))
		tb.line:SetShown(on)
	end
	page.place:SetShown(page.tab == "place")
	page.recv:SetShown(page.tab == "recv")
	page.gold:SetShown(page.tab == "gold")
	page.log:SetShown(page.tab == "log")
	page.conso:SetShown(page.tab == "conso")
	local steps, nChars = R.TidyUI:Count()
	page.tidyN:SetText(steps > 0 and L.REP_TIDY_COUNT:format(steps, nChars) or L.REP_TIDY_NONE)
	if page.tab == "recv" then return refreshRecv() end
	if page.tab == "gold" then return R.GoldUI:Refresh() end
	if page.tab == "log" then return R.LogUI:Refresh() end
	if page.tab == "conso" then return R.ConsoUI:Refresh() end
	local now = time()
	local sum = Stock:Summary(Hydre.db.chars, now)
	page.sBags.big:SetText(("%d / %d"):format(sum.free, sum.total))
	page.sBags.sub:SetText(L.REP_FREE_SLOTS)
	local f = sum.fullest
	page.sFull.big:SetText(f and Data:DisplayName(f.c) or "-")
	page.sFull.big:SetTextColor(T:RGB(f and f.c and f.c.class or "text")) -- couleur de classe (0.7.24)
	page.sFull.sub:SetText(f and L.REP_FULLEST_SUB:format(f.free, f.total) or "")
	page.sFull.sub:SetTextColor(T:RGB(f and f.free <= Stock.FULL and "gold" or "text2"))
	page.sStale.big:SetText(L.REP_CHARS:format(sum.stale))
	page.sStale.sub:SetText(L.REP_STALE_SUB)
	page.place.openShow:SetChecked(module.db.openShow ~= false)
	local nIgn = R.OpenUI:IgnoredCount()
	page.place.openIgn.text:SetText(nIgn > 0 and L.REP_OPEN_IGNORED:format(nIgn) or "")
	page.place.openIgn:SetSize(math.max(1, page.place.openIgn.text:GetStringWidth()), 18)
	page.place.openIgn:SetShown(nIgn > 0)

	for _, r in ipairs(page.rows) do r:Hide() end
	local fit = math.max(1, math.floor(((page.place:GetHeight() or 400) - ROW_Y - 50) / ROW))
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
	defaults = {
		keep = {},          -- [n° d'objet] = true : gardé sur soi, jamais rangé ni envoyé (StashUI.lua)
		autoStash = false,  -- ranger tout seul à l'ouverture de la banque, puis trier banque et sacs
		autoMail = false,   -- envoyer tout seul à l'ouverture de la boîte aux lettres, puis trier les sacs (MailUI.lua)
		autoTake = false,   -- relever tout seul les composants d'une récupération à l'ouverture (InboxUI.lua)
		-- bankChar = clé du perso Banque (ce dont personne ne se sert, et ce que le joueur y envoie)
		-- hvChar = clé du perso HV (ce que le joueur a désigné à vendre ; 0.7.25)
		hvGear = false,     -- l'équipement à désenchanter va au perso HV plutôt qu'à l'enchanteur (0.7.26)
		hvSurplus = 0,      -- au-delà de ce nombre d'un objet d'artisanat sur le compte : au perso HV (0 : jamais)
		hvAuto = true,      -- panneau « à vendre » ouvert avec l'hôtel des ventes, sur le perso HV (AuctionUI.lua)
		sellQty = {},       -- [n° d'objet] = quantité mise en vente d'un coup, retenue (AuctionUI.lua)
		goldReserve = 50000, -- or : réserve gardée par chaque perso, en cuivre (Gold.lua) ; goldChar : perso central
		goldAuto = false,   -- or : envoyer tout seul à l'ouverture de la boîte aux lettres (MailUI.lua)
		goldCover = true,   -- or : le perso central envoie aux persos ce qui manque pour leurs besoins (0.7.35)
		openShow = true,    -- bouton des objets à ouvrir (OpenUI.lua, 0.7.181)
		openIgnore = {},    -- [n° d'objet] = true : objet à ouvrir qui n'est plus proposé
		consoShow = true,   -- barre des consommables (ConsoUI.lua, 0.7.183)
		consoAuto = true,   -- un consommable jamais vu s'ajoute tout seul au bout de la barre
		consoCombatHide = false, -- barre cachée en combat
		consoOrder = {},    -- n° des consommables, dans l'ordre de la barre
		consoRemoved = {},  -- n° retirés de la barre (le dernier retiré à la fin)
		mailFav = {},       -- carnet du courrier (BookUI.lua, 0.7.184) : [nom] = true, épinglé en haut
		mailHide = {},      -- [nom] = true : envoi récent retiré du carnet
		-- goldAhead : niveaux couverts d'avance pour tous (Gold.lua, 2 par défaut) ; goldUpTo[clé] : niveau d'un perso
		-- goldReserveBy[clé] = réserve propre à un perso ; goldLog = envois réussis (60 jours)
		-- tidy = { at, plan } : ranger tout le compte en cours (TidyUI.lua) ; tidyMin : réduite (place : mode édition)
		-- keep : ancienne liste « gardé sur moi », reprise dans le noyau (HydreDB.itemDest) en 0.7.25
	},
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
		-- « gardé sur moi » : désormais dans le noyau (choix aussi fait dans l'Inventaire), reprise de l'ancienne liste
		for id in pairs(self.db.keep or {}) do
			if Hydre:ItemDest(id) == nil then Hydre:SetItemDest(id, "keep") end
		end
		self.db.keep = {}
		-- pour l'Inventaire (par le noyau) : qui tient les rôles du compte
		local db = self.db
		Hydre:SetRoleSource("repaire", function() return { bank = db.bankChar, hv = db.hvChar } end)
		self:On("HYDRE_ITEMDEST_CHANGED", function()
			R.Refresh()
			R.StashUI:BagsChanged()
			R.MailUI:BagsChanged()
			R.AuctionUI:Changed()
			R.TidyUI:Changed()
		end)
		R.StashUI:SetModule(self)
		R.MailUI:SetModule(self)
		R.InboxUI:SetModule(self)
		R.FetchUI:SetModule(self)
		R.AuctionUI:SetModule(self)
		R.TidyUI:SetModule(self)
		R.GoldUI:SetModule(self)
		R.LogUI:SetModule(self)
		R.OpenUI:SetModule(self)
		R.ConsoUI:SetModule(self)
		R.BookUI:SetModule(self)
		self:On("FRIENDLIST_UPDATE", function() R.BookUI:Refresh() end)
		-- raccourci du micro-menu (module Interface, par le noyau) : ranger tout le compte
		Hydre:SetShortcut("tidy", {
			run = function() R.TidyUI:Start() end,
			tip = function()
				local steps, nChars = R.TidyUI:Count()
				return steps > 0 and L.REP_TIDY_COUNT:format(steps, nChars) or L.REP_TIDY_NONE
			end,
		})
		R.TidyUI:Login()
		-- pour le Trésor (module Personnages, par le noyau) : or centralisé sur la période, renvoyé aux persos
		Hydre:SetGoldSummary("repaire", function(days)
			local central = db.goldChar
			if not (central and Hydre.db.chars[central]) then return nil end
			local got, letters, back = R.Gold:Received(db, central, _G.time(), days)
			return { got = got, letters = letters, back = back, central = central }
		end)
		-- besoins des persos déclarés ou changés par un autre module (liste d'achat...) : l'onglet « Or » suit
		self:On("HYDRE_GOLDNEEDS_CHANGED", function()
			R.Refresh()
			R.MailUI:BagsChanged()
		end)
		-- hôtel des ventes (0.7.26) : panneau « à vendre » du perso HV
		local util = _G.C_EventUtils
		local function on(event, fn)
			if util and util.IsEventValid and not util.IsEventValid(event) then return end
			pcall(self.On, self, event, fn)
		end
		on("AUCTION_HOUSE_SHOW", function() R.AuctionUI:Opened() end)
		on("AUCTION_HOUSE_CLOSED", function() R.AuctionUI:Closed() end)
		on("COMMODITY_SEARCH_RESULTS_UPDATED", function(id) R.AuctionUI:Results(id) end)
		on("ITEM_SEARCH_RESULTS_UPDATED", function(key)
			if type(key) == "table" then R.AuctionUI:Results(key.itemID, key) end
		end)
		self:On("MAIL_SHOW", function() R.MailUI:MailOpened() end)
		self:On("MAIL_CLOSED", function() R.MailUI:MailClosed() end)
		self:On("MAIL_INBOX_UPDATE", function() R.MailUI:InboxChanged() end)
		self:On("MAIL_SEND_SUCCESS", function() R.MailUI:SendResult(true) end)
		self:On("MAIL_FAILED", function() R.MailUI:SendResult(false) end)
		self:On("UI_ERROR_MESSAGE", function(_, msg) R.MailUI:GameError(msg) end)
		self:On("BANKFRAME_OPENED", function()
			bankOpen = true
			R.Refresh()
			R.StashUI:BankOpened()
			R.FetchUI:BankOpened()
		end)
		self:On("BANKFRAME_CLOSED", function()
			bankOpen = false
			R.Refresh()
			R.StashUI:BankClosed()
			R.FetchUI:BankClosed()
		end)
		self:On("BAG_UPDATE_DELAYED", function()
			R.OpenUI:Update()
			R.ConsoUI:Update()
			R.StashUI:BagsChanged()
			R.MailUI:BagsChanged()
			R.FetchUI:Changed()
			R.AuctionUI:Changed()
		end)
		-- récupération préparée ou annulée (Savoir-faire), banque relue : le panneau « à récupérer » suit
		self:On("HYDRE_FETCH_CHANGED", function()
			R.FetchUI:Changed()
			R.StashUI:BagsChanged()
			R.MailUI:BagsChanged()
		end)
		self:On("PLAYER_REGEN_DISABLED", function()
			R.OpenUI:CombatStart()
			R.ConsoUI:CombatStart()
			R.Refresh()
		end)
		self:On("PLAYER_REGEN_ENABLED", function()
			R.OpenUI:CombatEnd()
			R.ConsoUI:CombatEnd()
			R.Refresh()
		end)
		Hydre:After(2, function()
			R.OpenUI:Update()
			R.ConsoUI:Update()
		end)
		self:On("BAG_UPDATE_COOLDOWN", function() R.ConsoUI:Cooldowns() end)
		self:On("HYDRE_DATA_CHANGED", function()
			R.Refresh()
			R.TidyUI:Changed()
		end)
		self:On("HYDRE_WINDOW_SHOWN", function() R.Refresh() end)
	end,
	OnDisable = function()
		Hydre:SetRoleSource("repaire", nil)
		Hydre:SetShortcut("tidy", nil)
		Hydre:SetGoldSummary("repaire", nil)
		R.StashUI:Stop()
		R.MailUI:Stop()
		R.FetchUI:Stop()
		R.AuctionUI:Stop()
		R.TidyUI:Stop()
		R.OpenUI:Stop()
		R.ConsoUI:Stop()
	end,
})
