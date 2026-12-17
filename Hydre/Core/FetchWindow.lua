-- Hydre : fenêtre libre du trajet d'une récupération (docs/maquette-metiers-trajet.png). Déplaçable, pas collée à
-- une fenêtre du jeu. Un bloc par perso, dans l'ordre : ceux qui envoient, puis celui qui reçoit ; chaque ligne se
-- coche toute seule (Fetch:Progress, d'après les relevés). Gardée d'un perso à l'autre (HydreDB.fetch.shown,
-- position dans HydreDB.fetchPos) jusqu'à ce que tout soit arrivé ou qu'on la ferme (croix).
-- Ouverte par le clic sur l'icône « récupérer » (Savoir-faire), rouverte à chaque connexion tant que shown.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data
local Fetch = Hydre.Fetch

local CreateFrame = _G.CreateFrame

local FW = {}
Hydre.FetchWindow = FW

local W, PAD, MARK = 420, 14, 12
local win
local seen = {} -- état de chaque ligne au dernier affichage (message quand une ligne se coche) ; at = trajet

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
	return type(n) == "string" and n or ("#" .. id)
end

-- « Cuir moyen 14 · Teinture grise 4 »
local function itemsText(list, fmt)
	local parts = {}
	for _, it in ipairs(list or {}) do
		parts[#parts + 1] = (fmt or "%s %d"):format(it.name or itemName(it.id), it.n)
	end
	return table.concat(parts, " · ")
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------
-- place : mode édition du noyau (Core/EditMode.lua, 0.7.28) ; par défaut en haut à droite, à gauche de la fenêtre
-- du trajet du rangement (qui est contre le bord) : les deux ne se recouvrent pas
Hydre.Edit:Register({
	key = "fetch", name = L.EDIT_FETCH, owner = L.EDIT_CORE, hidden = L.EDIT_FETCH_WHEN,
	point = "TOPRIGHT", w = W, h = 360,
	x = function() return _G.UIParent:GetWidth() / 2 - 80 - 440 - 16 end, y = 200,
	get = function() return win end,
	test = function(on) FW:Test(on) end,
})

local function build()
	win = CreateFrame("Frame", "HydreFetchWindow", _G.UIParent)
	win:SetSize(W, 300)
	win:SetFrameStrata("HIGH")
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", function(self) self:StartMoving() end)
	win:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		Hydre.Edit:Save("fetch")
	end)
	Widgets:Parchment(win) -- vieux parchemin foncé, couleur de classe (0.7.120)
	-- en-tête commun (docs/maquette-fenetres-style.png, B, 0.7.106)
	local head = Widgets:Header(win, L.FW_TITLE, "parchment")
	head:AddButton(T.tex.close, 12, function() FW:Close() end, L.FW_CLOSE, L.FW_CLOSE_TIP)
	win.what = Widgets:Text(win, "text", "text")
	win.what:SetPoint("TOPLEFT", PAD, -46)
	win.what:SetWidth(W - PAD * 2 - 90)
	win.goal = Widgets:Text(win, "small", "text2")
	win.goal:SetPoint("TOPRIGHT", -PAD, -47)
	win.progress = Widgets:Text(win, "small", "text2")
	win.progress:SetPoint("TOPLEFT", PAD, -68)
	win.bar = Widgets:Bar(win, W - PAD * 2, 2)
	win.bar:SetPoint("TOPLEFT", PAD, -86)
	win.body = CreateFrame("Frame", nil, win)
	win.body:SetPoint("TOPLEFT", 0, -98)
	win.body:SetPoint("TOPRIGHT", 0, -98)
	win.body:SetHeight(1)
	win.heads, win.lines, win.seps = {}, {}, {}
	win.leftLabel = Widgets:Label(win.body, L.FW_LEFT)
	win.leftText = Widgets:Text(win.body, "small", "text2")
	win.leftText:SetWidth(W - PAD * 2)
	win.leftText:SetWordWrap(true)
	win:Hide()
end

-- tête d'un bloc : numéro, icône de classe, nom, « Chasseur · niv. 31 », état à droite
local function head(i)
	local h = win.heads[i]
	if h then return h end
	h = CreateFrame("Frame", nil, win.body)
	h:SetHeight(34)
	h.hl = win.body:CreateTexture(nil, "BACKGROUND")
	h.hl:SetColorTexture(T:Hollow())
	h.hl:SetAlpha(0.6)
	h.num = Widgets:Text(h, "text", "text3")
	h.num:SetPoint("LEFT", PAD, 0)
	h.icon = Widgets:ClassIcon(h, 22)
	h.icon:SetPoint("LEFT", PAD + 16, 0)
	h.name = Widgets:Text(h, "text", "text")
	h.name:SetPoint("TOPLEFT", PAD + 48, -2)
	h.name:SetWidth(W - PAD * 2 - 48 - 90)
	h.tag = Widgets:Text(h, "small", "text3")
	h.tag:SetPoint("TOPLEFT", h.name, "BOTTOMLEFT", 0, -2)
	h.state = Widgets:Label(h, "")
	h.state:SetPoint("RIGHT", -PAD, 0)
	win.heads[i] = h
	return h
end

-- ligne d'action : rond (fait, à faire maintenant, plus tard), titre, endroit, objets
local function line(i)
	local l = win.lines[i]
	if l then return l end
	l = CreateFrame("Frame", nil, win.body)
	l:SetHeight(36)
	l.dot = l:CreateTexture(nil, "ARTWORK")
	l.dot:SetTexture(T.tex.dot)
	l.dot:SetSize(MARK, MARK)
	l.dot:SetPoint("TOPLEFT", PAD + 48, -3)
	l.hole = l:CreateTexture(nil, "ARTWORK", nil, 1)
	l.hole:SetTexture(T.tex.dot)
	l.hole:SetSize(MARK - 3, MARK - 3)
	l.hole:SetPoint("CENTER", l.dot, "CENTER")
	l.hole:SetVertexColor(T:RGB("bg"))
	l.check = l:CreateTexture(nil, "ARTWORK", nil, 2)
	l.check:SetTexture(T.tex.check)
	l.check:SetSize(MARK - 2, MARK - 2)
	l.check:SetPoint("CENTER", l.dot, "CENTER")
	l.check:SetVertexColor(T:RGB("bg")) -- coche sombre sur le rond vert
	l.title = Widgets:Text(l, "text", "text")
	l.title:SetPoint("TOPLEFT", PAD + 48 + MARK + 8, 0)
	l.title:SetWidth(W - PAD * 2 - 48 - MARK - 8 - 110)
	l.where = Widgets:Text(l, "small", "text2")
	l.where:SetPoint("TOPRIGHT", -PAD, -1)
	l.items = Widgets:Text(l, "small", "text2")
	l.items:SetPoint("TOPLEFT", l.title, "BOTTOMLEFT", 0, -2)
	l.items:SetWidth(W - PAD * 2 - 48 - MARK - 8)
	l.items:SetWordWrap(true)
	win.lines[i] = l
	return l
end

local function sep(i)
	local s = win.seps[i]
	if s then return s end
	s = Widgets:Line(win.body, "line")
	win.seps[i] = s
	return s
end

---------------------------------------------------------------------------
-- Remplissage
---------------------------------------------------------------------------
local LINE_TEXT = {
	bank = { "FW_BANK", "FW_AT_BANK" },
	send = { "FW_SEND", "FW_AT_MAIL" },
	mail = { "FW_MAIL", "FW_AT_MAIL" },
	craft = { "FW_CRAFT", "FW_AT_CRAFT" },
}

local testing, wasShown = false, false -- mode test du mode édition (0.7.141)

-- Dessine le trajet F, son avancement p (Fetch:Progress), d'après les fiches chars. example : exemple du mode test
-- (aucun message dans le chat, rien de noté).
local function paint(F, p, chars, example)
	local rc = chars[F.to]
	win.what:SetText(L.FW_WHAT:format(F.what or "?", T:Wrap(Data:DisplayName(rc), rc and rc.class or "text")))
	win.goal:SetText(L.FW_GOAL:format(F.goal or 0))
	win.progress:SetText(L.FW_PROGRESS:format(#p.blocks, p.done, p.total))
	win.bar:SetValue(p.total > 0 and p.done / p.total or 0, "accent")

	for _, h in ipairs(win.heads) do h:Hide(); h.hl:Hide() end
	for _, l in ipairs(win.lines) do l:Hide() end
	for _, s in ipairs(win.seps) do s:Hide() end
	local y, nl = 4, 0
	for bi, b in ipairs(p.blocks) do
		local c = chars[b.key]
		local h = head(bi)
		local top = y
		h:ClearAllPoints()
		h:SetPoint("TOPLEFT", 0, -y)
		h:SetPoint("TOPRIGHT", 0, -y)
		h.num:SetText(bi)
		h.num:SetTextColor(T:RGB(b.ingame and "white" or "text3"))
		h.icon:SetClass(c and c.class)
		h.name:SetText(Data:DisplayName(c))
		h.name:SetTextColor(T:RGB(c and c.class or "text"))
		local tag = L.FW_TAG:format(Data:ClassName(c) or "", c and c.level or 0)
		h.tag:SetText(b.receiver and L.FW_TAG_CRAFTS:format(tag) or tag)
		-- fait : en vert (gains), bien visible, même sur le perso en jeu (demande du joueur, 0.7.21)
		if b.done and not b.receiver then
			h.state:SetText(T:SmallCaps(L.FW_DONE))
			h.state:SetTextColor(T:RGB("gain"))
		elseif b.ingame then
			h.state:SetText(T:SmallCaps(L.FW_INGAME))
			h.state:SetTextColor(T:RGB("accent"))
		else
			h.state:SetText(T:SmallCaps(L.FW_CONNECT))
			h.state:SetTextColor(T:RGB("text2"))
		end
		h:Show()
		y = y + 40
		for _, ln in ipairs(b.lines) do
			nl = nl + 1
			local l = line(nl)
			local txt = LINE_TEXT[ln.kind]
			local title = L[txt[1]]
			if ln.kind == "send" then title = title:format(Data:DisplayName(rc)) end
			l.title:SetText(title)
			l.where:SetText(L[txt[2]])
			l.items:SetText(ln.kind == "craft" and L.FW_CRAFT_SUB or itemsText(ln.items))
			local done, now = ln.state == "done", ln.state == "now"
			if done then l.where:SetText(L.FW_DONE_WHERE) end
			l.title:SetTextColor(T:RGB(done and "gain" or (now and "white" or "text")))
			l.where:SetTextColor(T:RGB(done and "gain" or "text2"))
			l.items:SetTextColor(T:RGB(done and "text2" or "text2"))
			l.dot:SetVertexColor(T:RGB(done and "gain" or (now and "accent" or "label")))
			l.hole:SetShown(not done and not now)
			l.check:SetShown(done)
			-- étape qui vient d'être faite : un message dans le chat
			-- (une étape gardée après un recalcul reprend l'état de la ligne dont elle vient : pas de message en double)
			if not example then
				local id = b.key .. ":" .. ln.kind
				local prev = seen[id]
				if ln.logged then
					id = "log:" .. ln.logged
					prev = seen[id]
					if prev == nil then prev = seen[b.key .. ":" .. ln.kind] end
				end
				if seen.at == F.at and done and prev == false then
					Hydre:Print(L.FW_STEP_DONE:format(title, itemsText(ln.items)))
				end
				seen[id] = done
			end
			l:ClearAllPoints()
			l:SetPoint("TOPLEFT", 0, -y)
			l:SetPoint("TOPRIGHT", 0, -y)
			local lh = math.max(30, math.ceil(l.title:GetStringHeight() + 2 + l.items:GetStringHeight()) + 8)
			l:SetHeight(lh)
			l:Show()
			y = y + lh
		end
		if b.ingame then
			h.hl:ClearAllPoints()
			h.hl:SetPoint("TOPLEFT", win.body, "TOPLEFT", 6, -(top - 4))
			h.hl:SetPoint("BOTTOMRIGHT", win.body, "TOPRIGHT", -6, -(y + 2))
			h.hl:Show()
		end
		y = y + 8
		local s = sep(bi)
		s:ClearAllPoints()
		s:SetPoint("TOPLEFT", PAD, -y)
		s:SetPoint("TOPRIGHT", -PAD, -y)
		s:Show()
		y = y + 12
	end
	if not example then seen.at = F.at end
	-- ce qui reste à acheter ou trouver (aucun perso ne l'a)
	local left = {}
	local buy = itemsText(F.buy, L.FW_BUY)
	if buy ~= "" then left[#left + 1] = buy end
	local find = {}
	for _, list in ipairs({ F.find or {}, F.route.missing or {} }) do
		for _, it in ipairs(list) do find[#find + 1] = it end
	end
	local f = itemsText(find, L.FW_FIND)
	if f ~= "" then left[#left + 1] = f end
	if #left > 0 then
		win.leftLabel:ClearAllPoints()
		win.leftLabel:SetPoint("TOPLEFT", PAD, -(y + 4))
		win.leftLabel:Show()
		win.leftText:SetText(table.concat(left, " · "))
		win.leftText:ClearAllPoints()
		win.leftText:SetPoint("TOPLEFT", PAD, -(y + 22))
		win.leftText:Show()
		y = y + 22 + win.leftText:GetStringHeight() + 4
	else
		win.leftLabel:Hide()
		win.leftText:Hide()
	end
	win:SetHeight(98 + y + PAD)
end

function FW:Refresh()
	if testing or not (win and win:IsShown()) then return end
	local F = Fetch:Get()
	if not (F and F.route) then return win:Hide() end
	local chars = Hydre.db.chars
	local p = Fetch:Progress(F, chars, Data:Key())
	if seen.at ~= F.at then
		-- nouveau trajet (ou premier affichage) : on note l'état sans message
		seen = { at = false }
	end
	if p.complete then
		Fetch:Clear()
		Hydre:Print(L.FW_COMPLETE:format(Data:DisplayName(chars[F.to])))
		return win:Hide()
	end
	paint(F, p, chars, false)
end

-- Mode test du mode édition (0.7.141) : un trajet d'exemple (persos inventés), même sans récupération en cours.
-- Coupé : la fenêtre revient comme avant (le vrai trajet, ou cachée).
function FW:Test(on)
	if on then
		wasShown = win ~= nil and win:IsShown()
		testing = true
		if not win then build() end
		win:SetScale(Hydre.Window:Scale())
		Hydre.Edit:Place("fetch")
		win:Show()
		local names = Data.DEMO_NAMES or {}
		local function pick(class, i) return names[class] and names[class][i] and names[class][i][1] or "?" end
		local chars = {
			["ex:a"] = { name = pick("MAGE", 2), class = "MAGE", level = 41 },
			["ex:b"] = { name = pick("HUNTER", 1), class = "HUNTER", level = 31 },
		}
		local leather, thread = { name = L.EDIT_EX_ITEM_1, n = 20 }, { name = L.EDIT_EX_ITEM_2, n = 8 }
		local F = { what = L.EDIT_EX_FETCH_WHAT, goal = 150, to = "ex:b", route = { missing = {} },
			buy = { { name = L.EDIT_EX_ITEM_3, n = 4 } } }
		local p = { done = 1, total = 4, blocks = {
			{ key = "ex:a", ingame = true, lines = {
				{ kind = "bank", state = "done", items = { leather } },
				{ kind = "send", state = "now", items = { leather, thread } } } },
			{ key = "ex:b", receiver = true, lines = {
				{ kind = "mail", state = "later", items = { leather, thread } },
				{ kind = "craft", state = "later", items = {} } } },
		} }
		paint(F, p, chars, true)
	else
		testing = false
		if wasShown then self:Refresh() elseif win then win:Hide() end
		wasShown = false
	end
end

---------------------------------------------------------------------------
-- Ouvrir, fermer
---------------------------------------------------------------------------
function FW:Show()
	local F = Fetch:Get()
	if not F then return end
	if not win then build() end
	F.shown = true
	win:SetScale(Hydre.Window:Scale())
	win:ClearAllPoints()
	-- place d'avant le mode édition (0.7.28) : reprise une fois, puis rangée par le mode édition
	local pos = Hydre.db.fetchPos
	if pos and pos.point and not Hydre.Edit:Has("fetch") then
		win:SetPoint(pos.point, _G.UIParent, pos.rel or pos.point, pos.x or 0, pos.y or 0)
		Hydre.Edit:Save("fetch")
	end
	Hydre.db.fetchPos = nil
	Hydre.Edit:Place("fetch")
	win:Show()
	win:Raise() -- au premier plan à chaque ouverture (clic sur l'icône)
	self:Refresh()
end

-- La croix : la fenêtre se cache (le trajet reste ; l'icône « récupérer » la rouvre).
function FW:Close()
	local F = Fetch:Get()
	if F then F.shown = false end
	if win then win:Hide() end
end

Hydre:On("HYDRE_READY", "Hydre.FetchWindow", function()
	local F = Fetch:Get()
	if F and F.shown then
		-- les relevés des sacs et de la banque arrivent juste après la connexion
		Hydre:After(1, function() FW:Show() end)
	end
end)

Hydre:On("HYDRE_DATA_CHANGED", "Hydre.FetchWindow", function() FW:Refresh() end)

Hydre:On("HYDRE_FETCH_CHANGED", "Hydre.FetchWindow", function()
	local F = Fetch:Get()
	if F and F.shown then FW:Show() elseif win then win:Hide() end
end)
