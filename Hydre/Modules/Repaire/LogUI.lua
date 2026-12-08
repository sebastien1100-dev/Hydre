-- Hydre, module Repaire : onglet « Journal » de la rubrique Rangement (0.7.94, maquette validée :
-- docs/maquette-rangement-journal.png). Toutes les lettres envoyées et reçues par les persos du compte, par Hydre ou à
-- la main, 60 jours (relevé du noyau : Core/DataMail.lua, Hydre.db.mailLog). Recherche par perso ou par objet ;
-- Tout / Envoyées / Reçues. Une ligne par lettre, groupées par jour : heure, de qui à qui, objets, or ; le détail
-- complet au survol.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local date = _G.date
local time = _G.time

local R = Hydre.Repaire

local UI = {}
R.LogUI = UI

local LIST_Y, ROW, DAY_ROW = 92, 30, 30
local COL_WHO, COL_WHAT, MONEY_W = 64, 380, 110
local SLOTS, ICON = 4, 18
local SEARCH_W = 300

local module, v
local asked = {}

function UI:SetModule(m) module = m end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function safe(v2)
	if _G.issecretvalue and _G.issecretvalue(v2) then return nil end
	return v2
end

-- Icône, couleur de qualité et nom d'un objet (le nom gardé par le noyau, sinon demandé au jeu).
local function itemLook(id)
	local CI = _G.C_Item
	local okI, icon = call(CI and CI.GetItemIconByID, id)
	local okQ, q = call(CI and CI.GetItemQualityByID, id)
	icon, q = okI and safe(icon) or nil, okQ and safe(q) or nil
	if q == nil and not asked[id] and CI and CI.RequestLoadItemDataByID then
		asked[id] = true
		call(CI.RequestLoadItemDataByID, id)
	end
	local name = Hydre.db.itemNames and Hydre.db.itemNames[id]
	if type(name) ~= "string" then
		local okN, n = call(CI and CI.GetItemNameByID, id)
		name = okN and safe(n) or nil
	end
	return icon, "q" .. tostring(q or 1), type(name) == "string" and name or ("#" .. id)
end

-- Nom court d'un perso du compte, à sa couleur de classe ; hors du compte : son nom, en blanc.
local function who(key, name)
	local c = key and Hydre.db.chars[key]
	if c then return T:Wrap(Data:ShortName(c), c.class or "text") end
	return T:Wrap(name or "?", "text")
end

local function dayText(t)
	local d = date("*t", t)
	local today = date("*t", time())
	local yesterday = date("*t", time() - 86400)
	if d.year == today.year and d.yday == today.yday then return L.REP_LOG_TODAY end
	if d.year == yesterday.year and d.yday == yesterday.yday then return L.REP_LOG_YESTERDAY end
	return ("%02d/%02d"):format(d.day, d.month)
end

local function tagText(e)
	local by = e.hydre and L.REP_LOG_HYDRE or L.REP_LOG_HAND
	return e.dir == "in" and L.REP_LOG_TAG_IN:format(by) or by
end

---------------------------------------------------------------------------
-- Lignes
---------------------------------------------------------------------------
local function showTip(r)
	local e = r.entry
	if not e then return end
	local lines = {}
	local what = e.dir == "in" and (e.hydre and L.REP_LOG_TIP_IN_HYDRE or L.REP_LOG_TIP_IN_HAND)
		or (e.hydre and L.REP_LOG_TIP_OUT_HYDRE or L.REP_LOG_TIP_OUT_HAND)
	lines[1] = what .. L.REP_LOG_TIP_WHEN:format(date("%d/%m", e.t), date("%H:%M", e.t))
	for _, it in ipairs(e.items or {}) do
		local _, color, name = itemLook(it.id)
		lines[#lines + 1] = T:Wrap(name, color) .. (it.n > 1 and (" × " .. it.n) or "")
	end
	if (e.money or 0) > 0 then lines[#lines + 1] = Hydre:FormatMoney(e.money) end
	Widgets:ShowTooltip(r, who(e.from, e.fromName) .. " » " .. who(e.to, e.toName), table.concat(lines, "\n"))
end

local function row(i)
	local r = v.rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, v)
	r:SetHeight(ROW)
	r:EnableMouse(true)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetAllPoints()
	r.hover:SetColorTexture(1, 1, 1)
	r.hover:SetAlpha(0)
	r.time = Widgets:Text(r, "small", "text2")
	r.time:SetPoint("LEFT", 0, 0)
	r.who = Widgets:Text(r, "text", "text")
	r.who:SetPoint("LEFT", COL_WHO, 0)
	r.who:SetWordWrap(false)
	r.tag = Widgets:Text(r, "small", "text3")
	r.tag:SetPoint("LEFT", r.who, "RIGHT", 8, 0)
	r.day = Widgets:Label(r, "")
	r.day:SetPoint("BOTTOMLEFT", 0, 6)
	r.slots = {}
	for k = 1, SLOTS do
		local s = { icon = Widgets:ClassIcon(r, ICON), name = Widgets:Text(r, "text", "text") }
		s.name:SetPoint("LEFT", s.icon, "RIGHT", 6, 0)
		s.name:SetWordWrap(false)
		r.slots[k] = s
	end
	r.more = Widgets:Text(r, "small", "text3")
	r.money = Widgets:Text(r, "text", "text")
	r.money:SetPoint("RIGHT", 0, 0)
	r.money:SetJustifyH("RIGHT")
	r.line = Widgets:Line(r, "line")
	r.line:SetPoint("BOTTOMLEFT", 0, 0)
	r.line:SetPoint("BOTTOMRIGHT", 0, 0)
	r:SetScript("OnEnter", function(self)
		if not self.entry then return end
		self.hover:SetAlpha(0.04)
		showTip(self)
	end)
	r:SetScript("OnLeave", function(self)
		self.hover:SetAlpha(0)
		Widgets:HideTooltip(self)
	end)
	v.rows[i] = r
	return r
end

local function fillDay(r, text)
	r.entry = nil
	r:SetHeight(DAY_ROW)
	r.day:SetText(T:SmallCaps(text))
	r.day:Show()
	for _, f in ipairs({ r.time, r.who, r.tag, r.more, r.money, r.line }) do f:Hide() end
	for _, s in ipairs(r.slots) do
		s.icon:Hide()
		s.name:Hide()
	end
end

local function fillMail(r, e, width)
	r.entry = e
	r:SetHeight(ROW)
	r.day:Hide()
	for _, f in ipairs({ r.time, r.who, r.tag, r.money, r.line }) do f:Show() end
	r.time:SetText(date("%H:%M", e.t))
	r.who:SetText(who(e.from, e.fromName) .. T:Wrap("  »  ", "text3") .. who(e.to, e.toName))
	r.who:SetWidth(0)
	local room = COL_WHAT - COL_WHO - 110
	if r.who:GetStringWidth() > room then r.who:SetWidth(room) end
	r.tag:SetText(tagText(e))
	r.money:SetText((e.money or 0) > 0 and Hydre:FormatMoney(e.money) or T:Wrap("-", "text3"))
	-- objets : autant qu'il en tient avant la colonne de l'or, « +N » pour les autres
	local limit = width - MONEY_W
	local x, shown = COL_WHAT, 0
	local items = e.items or {}
	for k, s in ipairs(r.slots) do
		local it = items[k]
		local fits = false
		if it then
			local icon, color, name = itemLook(it.id)
			s.icon:SetItem(icon, color)
			s.name:SetText(name .. (it.n > 1 and (" × " .. it.n) or ""))
			s.name:SetTextColor(T:RGB(color))
			s.name:SetWidth(0)
			local w = ICON + 6 + math.ceil(s.name:GetStringWidth())
			if x + w <= limit - 40 or (k == 1) then
				if x + w > limit - 40 then s.name:SetWidth(math.max(40, limit - 40 - x - ICON - 6)) end
				s.icon:ClearAllPoints()
				s.icon:SetPoint("LEFT", r, "LEFT", x, 0)
				x = x + w + 18
				fits = true
				shown = shown + 1
			end
		end
		s.icon:SetShown(fits)
		s.name:SetShown(fits)
		if it and not fits then break end
	end
	for k = shown + 1, SLOTS do
		r.slots[k].icon:Hide()
		r.slots[k].name:Hide()
	end
	r.more:ClearAllPoints()
	if #items == 0 then
		r.more:SetPoint("LEFT", r, "LEFT", COL_WHAT, 0)
		r.more:SetText(L.REP_LOG_GOLD_ONLY)
		r.more:Show()
	elseif #items > shown then
		r.more:SetPoint("LEFT", r, "LEFT", x, 0)
		r.more:SetText(L.REP_LOG_MORE:format(#items - shown))
		r.more:Show()
	else
		r.more:Hide()
	end
end

---------------------------------------------------------------------------
-- Champ de recherche, filtre
---------------------------------------------------------------------------
local function searchBox(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(SEARCH_W, 28)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(f, "line2")
	local glass = f:CreateTexture(nil, "ARTWORK")
	glass:SetTexture(T.tex.search)
	glass:SetSize(14, 14)
	glass:SetPoint("LEFT", 9, 0)
	glass:SetVertexColor(T:RGB("text2"))
	local box = CreateFrame("EditBox", nil, f)
	box:SetPoint("TOPLEFT", 30, 0)
	box:SetPoint("BOTTOMRIGHT", -26, 0)
	box:SetAutoFocus(false)
	box:SetMaxLetters(40)
	T:Apply(box, "text", "text")
	local hint = Widgets:Text(f, "text", "text3", L.REP_LOG_SEARCH)
	hint:SetPoint("LEFT", box, "LEFT", 0, 0)
	local clear = Widgets:IconButton(f, T.tex.close, 12, "text2")
	clear:SetPoint("RIGHT", -8, 0)
	local function look()
		local text = box:GetText() or ""
		hint:SetShown(text == "" and not box:HasFocus())
		clear:SetShown(text ~= "")
	end
	box:SetScript("OnTextChanged", function(self)
		look()
		v.query = self:GetText() or ""
		v.offset = 0
		UI:Refresh()
	end)
	box:SetScript("OnEditFocusGained", look)
	box:SetScript("OnEditFocusLost", look)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	clear:SetScript("OnClick", function()
		box:SetText("")
		box:ClearFocus()
	end)
	look()
	f.box = box
	return f
end

function UI:Build(root)
	v = CreateFrame("Frame", nil, root)
	v:SetPoint("TOPLEFT", 0, -30)
	v:SetPoint("BOTTOMRIGHT")
	v.rows, v.offset, v.query, v.dir = {}, 0, "", nil
	root.log = v
	v:EnableMouseWheel(true)
	v:SetScript("OnMouseWheel", function(_, delta)
		v.offset = math.max(0, (v.offset or 0) - delta * 3)
		UI:Refresh()
	end)
	v.search = searchBox(v)
	v.search:SetPoint("TOPLEFT", 0, -10)
	-- Tout · Envoyées · Reçues (le choix en blanc, souligné)
	v.filters = {}
	local x = 0
	for i, t in ipairs({ { "in", L.REP_LOG_IN }, { "out", L.REP_LOG_OUT }, { false, L.REP_LOG_ALL } }) do
		local b = CreateFrame("Button", nil, v)
		b.text = Widgets:Text(b, "text", "text2", t[2])
		b.text:SetPoint("RIGHT")
		b.line = Widgets:Line(b, "text", "ARTWORK")
		b.line:SetPoint("BOTTOMLEFT", 0, -3)
		b.line:SetPoint("BOTTOMRIGHT", 0, -3)
		b:SetSize(math.ceil(b.text:GetStringWidth()) + 2, 18)
		b:SetPoint("TOPRIGHT", v, "TOPRIGHT", -x, -15)
		b.dir = t[1] or nil
		b:SetScript("OnClick", function(self)
			v.dir, v.offset = self.dir, 0
			UI:Refresh()
		end)
		v.filters[i] = b
		x = x + b:GetWidth() + 24
	end
	local lbl = Widgets:Label(v, L.REP_LOG_LETTERS)
	lbl:SetPoint("TOPRIGHT", v, "TOPRIGHT", -(x - 4), -17)
	-- en-tête
	local function head(text, px, right)
		local h = Widgets:Label(v, text)
		if right then h:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, -(LIST_Y - 26)) else
			h:SetPoint("TOPLEFT", px, -(LIST_Y - 26)) end
	end
	head(L.REP_LOG_TIME, 0)
	head(L.REP_LOG_WHO, COL_WHO)
	head(L.REP_LOG_WHAT, COL_WHAT)
	head(L.REP_LOG_GOLD, 0, true)
	local line = Widgets:Line(v, "line")
	line:SetPoint("TOPLEFT", 0, -(LIST_Y - 10))
	line:SetPoint("TOPRIGHT", 0, -(LIST_Y - 10))
	v.none = Widgets:Text(v, "text", "text3", L.REP_LOG_NONE)
	v.none:SetPoint("TOPLEFT", 0, -(LIST_Y + 8))
	v.count = Widgets:Text(v, "small", "text3")
	v.count:SetPoint("BOTTOMLEFT", 0, 6)
end

---------------------------------------------------------------------------
-- Mise à jour
---------------------------------------------------------------------------
function UI:Refresh()
	if not (v and v:IsVisible() and module) then return end
	for _, b in ipairs(v.filters) do
		local on = b.dir == v.dir
		b.text:SetTextColor(T:RGB(on and "white" or "text2"))
		b.line:SetShown(on)
	end
	local list = Hydre.Mail:FindLog(v.query, v.dir)
	-- lignes : un jour, puis ses lettres
	local lines, day = {}, nil
	for _, e in ipairs(list) do
		local d = dayText(e.t or 0)
		if d ~= day then
			lines[#lines + 1] = { day = d }
			day = d
		end
		lines[#lines + 1] = { e = e }
	end
	local height = v:GetHeight() - LIST_Y - 30
	local fit = math.max(1, math.floor(height / ROW))
	v.offset = math.max(0, math.min(v.offset or 0, #lines - fit))
	local width = v:GetWidth()
	local y, n = LIST_Y, 0
	for k = v.offset + 1, math.min(#lines, v.offset + fit) do
		n = n + 1
		local r = row(n)
		local ln = lines[k]
		if ln.day then fillDay(r, ln.day) else fillMail(r, ln.e, width) end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r:Show()
		y = y + (ln.day and DAY_ROW or ROW)
	end
	for k = n + 1, #v.rows do v.rows[k]:Hide() end
	v.none:SetShown(#list == 0)
	v.count:SetText(L.REP_LOG_COUNT:format(#list))
end
