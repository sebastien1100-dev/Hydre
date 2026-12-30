-- Hydre, module Repaire (Rangement) : onglet « Carnet » du panneau Courrier (docs/maquette-courrier-carnet.png, A,
-- validée le 29/12/2026 ; 0.7.184). Mes persos (rôles Banque / HV, métiers), mes amis (liste du jeu, en ligne
-- d'abord), envois récents (journal du courrier, Hydre.db.mailLog), favoris épinglés en haut. Un clic écrit le nom
-- dans « À : » de la boîte du jeu (onglet Envoyer ouvert s'il ne l'est pas) : rien d'autre n'y change.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local time = _G.time

local R = Hydre.Repaire
local UI = {}
R.BookUI = UI

local HEAD_H, ROW_H, ROW2_H = 28, 26, 38
local RECENT_MAX = 10
local module, box

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

function UI:SetModule(m) module = m end

local function plain(s)
	return (s or ""):lower()
end

---------------------------------------------------------------------------
-- Calculs (testés hors du jeu)
---------------------------------------------------------------------------
-- « hier », « il y a 3 j »...
function UI:Ago(t, now)
	local days = math.floor((now - (t or now)) / 86400)
	if days <= 0 then return L.REP_BOOK_TODAY end
	if days == 1 then return L.REP_BOOK_YESTERDAY end
	return L.REP_BOOK_DAYS:format(days)
end

-- Entrées du carnet, par section : { { head = titre } , { name, label, class, right, sub, kind, key, online } ... }.
-- chars : persos du compte ; myKey : le perso en jeu (pas dans la liste) ; friends : { name, class, level, online,
-- area } ; log : journal ; d : réglages (mailFav, mailHide, bankChar, hvChar) ; query : recherche.
function UI:Entries(chars, myKey, friends, log, d, now, query)
	local fav, hide = d.mailFav or {}, d.mailHide or {}
	local q = plain(query)
	local function match(name) return q == "" or plain(name):find(q, 1, true) ~= nil end
	local seen = {}
	local favs, alts, frs, recents = {}, {}, {}, {}
	local function put(list, e)
		if seen[e.name] or not match(e.name) then return end
		seen[e.name] = true
		if fav[e.name] then favs[#favs + 1] = e else list[#list + 1] = e end
	end
	-- mes persos : du plus haut niveau au plus bas
	local keys = {}
	for key, c in pairs(chars) do
		if key ~= myKey and (c.fullName or c.name) then keys[#keys + 1] = key end
	end
	table.sort(keys, function(a, b)
		local la, lb = chars[a].level or 0, chars[b].level or 0
		if la ~= lb then return la > lb end
		return a < b
	end)
	for _, key in ipairs(keys) do
		local c = chars[key]
		local profs = {}
		for p in pairs(c.professions or {}) do profs[#profs + 1] = p end
		table.sort(profs)
		local role = (d.bankChar == key and L.REP_BOOK_BANK) or (d.hvChar == key and L.REP_BOOK_HV) or nil
		put(alts, { name = c.fullName or c.name, label = Data:DisplayName(c), class = c.class, kind = "alt", key = key,
			role = role, right = c.level and L.REP_BOOK_LEVEL:format(c.level) or nil,
			sub = #profs > 0 and table.concat(profs, " · ") or nil })
	end
	-- amis : en ligne d'abord, puis par nom
	local fl = {}
	for _, f in ipairs(friends) do fl[#fl + 1] = f end
	table.sort(fl, function(a, b)
		if (a.online and true or false) ~= (b.online and true or false) then return a.online and true or false end
		return a.name < b.name
	end)
	local online = 0
	for _, f in ipairs(fl) do
		if f.online then online = online + 1 end
		put(frs, { name = f.name, label = f.name, class = f.online and f.class or "text3", kind = "friend",
			online = f.online and true or false, right = f.online and (f.area or "") or (f.level and
			L.REP_BOOK_LEVEL:format(f.level) or nil) })
	end
	-- envois récents : dernier nom écrit d'abord, ni perso ni ami (déjà plus haut), ni retiré
	local out = {}
	for _, e in ipairs(log or {}) do
		if e.dir == "out" and e.toName and not e.to then out[#out + 1] = e end
	end
	table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
	for _, e in ipairs(out) do
		if #recents >= RECENT_MAX then break end
		if not hide[e.toName] then
			local what
			local it = e.items and e.items[1]
			if it then
				what = (Hydre.db.itemNames and Hydre.db.itemNames[it.id] or "?") .. " x" .. (it.n or 1)
				if #e.items > 1 then what = what .. " ..." end
			elseif (e.money or 0) > 0 then
				what = Hydre:FormatMoney(e.money)
			end
			put(recents, { name = e.toName, label = e.toName, class = "text", kind = "recent",
				right = self:Ago(e.t, now), sub = what })
		end
	end
	local entries = {}
	local function section(title, list)
		if #list == 0 then return end
		entries[#entries + 1] = { head = title }
		for _, e in ipairs(list) do entries[#entries + 1] = e end
	end
	section(L.REP_BOOK_FAVS, favs)
	section(L.REP_BOOK_ALTS:format(#alts), alts)
	section(L.REP_BOOK_FRIENDS:format(online), frs)
	section(L.REP_BOOK_RECENT, recents)
	return entries
end

---------------------------------------------------------------------------
-- Lecture des amis (jeu)
---------------------------------------------------------------------------
local classByName
local function classOf(info)
	local guid = safe(info.guid)
	if guid then
		local ok, _, cls = call(_G.GetPlayerInfoByGUID, guid)
		if ok and type(safe(cls)) == "string" then return cls end
	end
	if not classByName then
		classByName = {}
		for _, t in ipairs({ _G.LOCALIZED_CLASS_NAMES_MALE or {}, _G.LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
			for file, loc in pairs(t) do classByName[loc] = file end
		end
	end
	return classByName[safe(info.className) or ""] or "text"
end

local function readFriends()
	local FL = _G.C_FriendList
	local out = {}
	local okN, n = call(FL and FL.GetNumFriends)
	for i = 1, (okN and safe(n) or 0) do
		local ok, info = call(FL.GetFriendInfoByIndex, i)
		if ok and type(info) == "table" and type(safe(info.name)) == "string" then
			out[#out + 1] = { name = info.name, online = safe(info.connected) and true or false,
				level = safe(info.level), area = safe(info.area), class = classOf(info) }
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Écrire dans « À : » de la boîte du jeu
---------------------------------------------------------------------------
local function writeTo(name)
	local edit = _G.SendMailNameEditBox
	if not edit then return end
	local send = _G.SendMailFrame
	if send and not send:IsShown() and _G.MailFrameTab2 then call(_G.MailFrameTab2.Click, _G.MailFrameTab2) end
	edit:SetText(name)
	edit:SetCursorPosition(#name)
	local subject = _G.SendMailSubjectEditBox
	if subject then call(subject.SetFocus, subject) end
end

---------------------------------------------------------------------------
-- Onglet
---------------------------------------------------------------------------
local function searchBox(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(28)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:Hollow())
	Widgets:Border(f, "line2")
	local glass = f:CreateTexture(nil, "ARTWORK")
	glass:SetTexture(T.tex.search)
	glass:SetSize(14, 14)
	glass:SetPoint("LEFT", 9, 0)
	glass:SetVertexColor(T:RGB("text2"))
	local eb = CreateFrame("EditBox", nil, f)
	eb:SetPoint("TOPLEFT", 30, 0)
	eb:SetPoint("BOTTOMRIGHT", -26, 0)
	eb:SetAutoFocus(false)
	eb:SetMaxLetters(40)
	T:Apply(eb, "text", "text")
	local hint = Widgets:Text(f, "text", "text3", L.REP_BOOK_SEARCH)
	hint:SetPoint("LEFT", eb, "LEFT", 0, 0)
	local clear = Widgets:IconButton(f, T.tex.close, 12, "text2")
	clear:SetPoint("RIGHT", -8, 0)
	local function look()
		local text = eb:GetText() or ""
		hint:SetShown(text == "" and not eb:HasFocus())
		clear:SetShown(text ~= "")
	end
	eb:SetScript("OnTextChanged", function(self)
		look()
		box.query, box.offset = self:GetText() or "", 0
		UI:Refresh()
	end)
	eb:SetScript("OnEditFocusGained", look)
	eb:SetScript("OnEditFocusLost", look)
	eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	clear:SetScript("OnClick", function()
		eb:SetText("")
		eb:ClearFocus()
	end)
	look()
	return f
end

local function showTip(r)
	local e = r.e
	if not e then return end
	local rows = {}
	if e.kind == "alt" then
		local c = Hydre.db.chars[e.key] or {}
		local bags = c.slots and c.slots.bags
		if bags and bags.total then
			rows[#rows + 1] = { L.REP_BOOK_TIP_BAGS, L.REP_BOOK_TIP_FREE:format(bags.free or 0, bags.total) }
		end
		local n = R.MailUI.PendingFor and R.MailUI:PendingFor(e.name) or 0
		if n > 0 then rows[#rows + 1] = { L.REP_BOOK_TIP_SEND, L.REP_BOOK_TIP_STACKS:format(n), "accent" } end
		if e.sub then rows[#rows + 1] = { L.REP_BOOK_TIP_PROFS, e.sub } end
	elseif e.kind == "friend" then
		rows[#rows + 1] = { L.REP_BOOK_TIP_FRIEND, e.online and L.REP_BOOK_ONLINE or L.REP_BOOK_OFFLINE }
	elseif e.sub then
		rows[#rows + 1] = { L.REP_BOOK_TIP_LAST, e.sub }
	end
	rows[#rows + 1] = { false }
	rows[#rows + 1] = { L.REP_OPEN_CLICK, L.REP_BOOK_CLICK_DO }
	rows[#rows + 1] = { L.REP_OPEN_RCLICK, (module.db.mailFav or {})[e.name] and L.REP_BOOK_UNPIN or L.REP_BOOK_PIN }
	if e.kind == "recent" then rows[#rows + 1] = { L.REP_BOOK_SHIFT_RCLICK, L.REP_BOOK_FORGET } end
	Widgets:ShowDetail(r, { title = e.label, titleColor = e.class or "text", rows = rows, parchment = true,
		anchor = { "TOPLEFT", box:GetParent(), "TOPRIGHT", 6, 0 } })
end

local function row(i)
	local r = box.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, box.list)
	r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetAllPoints()
	r.hover:SetColorTexture(T:Hollow())
	r.hover:Hide()
	r.head = Widgets:Label(r, "")
	r.head:SetPoint("BOTTOMLEFT", 0, 6)
	r.headLine = Widgets:Line(r, "line2")
	r.headLine:SetPoint("BOTTOMLEFT", 0, 2)
	r.headLine:SetPoint("BOTTOMRIGHT", 0, 2)
	r.icon = Widgets:ClassIcon(r, 16)
	r.icon:SetPoint("TOPLEFT", 2, -5)
	r.dot = r:CreateTexture(nil, "ARTWORK")
	r.dot:SetTexture(T.tex.dot)
	r.dot:SetSize(8, 8)
	r.dot:SetPoint("TOPLEFT", 6, -9)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 26, -5)
	r.role = Widgets:Text(r, "small", "gold")
	r.role:SetPoint("LEFT", r.name, "RIGHT", 8, 0)
	r.right = Widgets:Text(r, "small", "text3")
	r.right:SetPoint("TOPRIGHT", 0, -7)
	r.right:SetJustifyH("RIGHT")
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	r.sub:SetPoint("RIGHT", 0, 0)
	r.sub:SetJustifyH("LEFT")
	r.sub:SetWordWrap(false)
	r:SetScript("OnEnter", function(self)
		if not self.e then return end
		self.hover:Show()
		showTip(self)
	end)
	r:SetScript("OnLeave", function(self)
		self.hover:Hide()
		Widgets:HideDetail(self)
	end)
	r:SetScript("OnClick", function(self, button)
		local e = self.e
		if not e then return end
		local d = module.db
		if button == "RightButton" then
			if _G.IsShiftKeyDown() and e.kind == "recent" then
				d.mailHide = d.mailHide or {}
				d.mailHide[e.name] = true
			else
				d.mailFav = d.mailFav or {}
				d.mailFav[e.name] = (not d.mailFav[e.name]) or nil
			end
			Widgets:HideDetail(self)
			UI:Refresh()
		else
			writeTo(e.name)
		end
	end)
	box.rows[i] = r
	return r
end

function UI:Build(parent)
	box = CreateFrame("Frame", nil, parent)
	box:SetAllPoints()
	box.rows, box.offset, box.query = {}, 0, ""
	box.search = searchBox(box)
	box.search:SetPoint("TOPLEFT", 14, -46)
	box.search:SetPoint("TOPRIGHT", -14, -46)
	box.list = CreateFrame("Frame", nil, box)
	box.list:SetPoint("TOPLEFT", 14, -80)
	box.list:SetPoint("BOTTOMRIGHT", -14, 14)
	box.list:EnableMouseWheel(true)
	box.list:SetScript("OnMouseWheel", function(_, delta)
		box.offset = math.max(0, box.offset - delta * 2)
		UI:Refresh()
	end)
	box.empty = Widgets:Text(box.list, "text", "text3", L.REP_BOOK_NONE)
	box.empty:SetPoint("TOPLEFT", 0, -10)
end

function UI:Refresh()
	if not (box and box:IsVisible() and module) then return end
	local entries = self:Entries(Hydre.db.chars, Data:Key(), readFriends(), Hydre.db.mailLog, module.db, time(),
		box.query)
	box.empty:SetShown(#entries == 0)
	box.offset = math.max(0, math.min(box.offset, #entries - 1))
	local h = box.list:GetHeight() or 400
	local y, n = 0, 0
	for i = box.offset + 1, #entries do
		local e = entries[i]
		local rh = e.head and HEAD_H or (e.sub and ROW2_H or ROW_H)
		if y + rh > h then break end
		n = n + 1
		local r = row(n)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("RIGHT", box.list, "RIGHT", 0, 0)
		r:SetHeight(rh)
		local isHead = e.head ~= nil
		r.e = (not isHead) and e or nil
		r:EnableMouse(not isHead)
		r.head:SetShown(isHead)
		r.headLine:SetShown(isHead)
		r.icon:SetShown(e.kind == "alt")
		r.dot:SetShown(e.kind == "friend")
		for _, w in ipairs({ r.name, r.role, r.right, r.sub }) do w:SetShown(not isHead) end
		if isHead then
			r.head:SetText(T:SmallCaps(e.head))
		else
			if e.kind == "alt" then r.icon:SetClass(e.class) end
			if e.kind == "friend" then r.dot:SetVertexColor(T:RGB(e.online and "gain" or "text3")) end
			r.name:SetText(e.label)
			r.name:SetTextColor(T:RGB(e.class or "text"))
			r.role:SetText(e.role or "")
			r.right:SetText(e.right or "")
			r.sub:SetText(e.sub or "")
		end
		r:Show()
		y = y + rh
	end
	for i = n + 1, #box.rows do box.rows[i]:Hide() end
end
