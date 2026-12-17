-- Hydre, module Repaire : ranger tout le compte (0.7.27), maquette validée docs/maquette-rangement-trajet.png.
-- Le bouton « Ranger tout le compte » (page Rangement) fait le trajet perso par perso d'après la répartition
-- (Stash:TidyPlan) ; une fenêtre libre (déplaçable, pas collée à une fenêtre du jeu, même allure que celle de
-- « réunir les composants ») le montre, un bloc par perso ; chaque ligne se coche toute seule (Stash:TidyProgress,
-- d'après les relevés). Gardé dans les sauvegardes (module.db.tidy) : la fenêtre revient d'un perso à l'autre
-- jusqu'à ce que tout soit fait ou qu'on la ferme. Le travail : panneaux banque (sortir, ranger) et courrier
-- (envoyer) de Rangement ; le courrier se relève avec la boîte aux lettres du jeu.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local time = _G.time

local R = Hydre.Repaire
local Stash = R.Stash

local UI = {}
R.TidyUI = UI

local W, PAD, MARK, MAX_H = 440, 14, 12, 620
local module, win
local seen = {} -- état de chaque ligne au dernier affichage (message quand une ligne se coche)
local queued = false

function UI:SetModule(m)
	module = m
	-- place de la fenêtre : mode édition du noyau (0.7.28) ; en haut à droite, sous la minicarte, par défaut
	if m then
		Hydre.Edit:Register({
			key = "tidy", name = L.REP_EDIT_TIDY, owner = L.REP_EDIT_OWNER, hidden = L.REP_EDIT_WHEN,
			point = "TOPRIGHT", w = W, h = 420,
			x = function() return _G.UIParent:GetWidth() / 2 - 80 end, y = 200,
			get = function() return win end,
			test = function(on) UI:Test(on) end,
		})
	end
end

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

-- « Étoffe de laine 31 · Poussière étrange 6 » (trois objets au plus, puis « et 4 autres »)
local function itemsText(list)
	local parts = {}
	for i, it in ipairs(list or {}) do
		if i > 3 then
			parts[#parts + 1] = L.REP_TIDY_MORE:format(#list - 3)
			break
		end
		parts[#parts + 1] = ("%s %d"):format(it.name or itemName(it.id), it.n)
	end
	return table.concat(parts, " · ")
end

-- Répartition du moment et ce qu'il faut pour le trajet.
local function state()
	local moves, keepers, _, places = R.Allocation()
	local db = module.db
	return moves, keepers, places, { bank = db.bankChar, hv = db.hvChar }
end

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------

local function build()
	win = CreateFrame("Frame", "HydreTidyWindow", _G.UIParent)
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
		Hydre.Edit:Save("tidy")
	end)
	Widgets:Parchment(win) -- vieux parchemin foncé, couleur de classe (0.7.120)
	-- en-tête commun (docs/maquette-fenetres-style.png, B, 0.7.106)
	local head = Widgets:Header(win, L.REP_TIDY_TITLE, "parchment")
	head:AddButton(T.tex.close, 12, function() UI:Close() end, L.FW_CLOSE, L.REP_TIDY_CLOSE_TIP)
	-- réduire : la fenêtre ne garde que son titre et l'avancement (0.7.27)
	local mini
	mini = head:AddButton(T.tex.dash, 12, function()
		module.db.tidyMin = not module.db.tidyMin or nil
		Widgets:ShowTooltip(mini, module.db.tidyMin and L.REP_TIDY_EXPAND or L.REP_TIDY_REDUCE)
		UI:Refresh()
	end)
	mini:HookScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, module.db.tidyMin and L.REP_TIDY_EXPAND or L.REP_TIDY_REDUCE)
	end)
	mini:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	head:AddButton(T.tex.cancel, 12, function() UI:Cancel() end, L.REP_TIDY_CANCEL, L.REP_TIDY_CANCEL_TIP)
	win.progress = Widgets:Text(win, "small", "text2")
	win.progress:SetPoint("TOPLEFT", PAD, -48)
	win.bar = Widgets:Bar(win, W - PAD * 2, 2)
	win.bar:SetPoint("TOPLEFT", PAD, -66)
	win.body = CreateFrame("Frame", nil, win)
	win.body:SetPoint("TOPLEFT", 0, -78)
	win.body:SetPoint("TOPRIGHT", 0, -78)
	win.body:SetHeight(1)
	win.body:EnableMouseWheel(true)
	win.body:SetScript("OnMouseWheel", function(_, delta)
		win.offset = math.max(0, (win.offset or 0) - delta)
		UI:Refresh()
	end)
	win.more = Widgets:Text(win, "small", "text3")
	win.heads, win.lines, win.seps, win.offset = {}, {}, {}, 0
	win:Hide()
end

local function head(i)
	local h = win.heads[i]
	if h then return h end
	h = CreateFrame("Frame", nil, win.body)
	h:SetHeight(28)
	h.hl = win.body:CreateTexture(nil, "BACKGROUND")
	h.hl:SetColorTexture(T:Hollow())
	h.hl:SetAlpha(0.6)
	h.num = Widgets:Text(h, "text", "text3")
	h.num:SetPoint("LEFT", PAD, 0)
	h.icon = Widgets:ClassIcon(h, 20)
	h.icon:SetPoint("LEFT", PAD + 16, 0)
	h.name = Widgets:Text(h, "text", "text")
	h.name:SetPoint("LEFT", PAD + 46, 0)
	h.tag = Widgets:Text(h, "small", "text3")
	h.tag:SetPoint("LEFT", h.name, "RIGHT", 8, 0)
	h.state = Widgets:Label(h, "")
	h.state:SetPoint("RIGHT", -PAD, 0)
	win.heads[i] = h
	return h
end

local function line(i)
	local l = win.lines[i]
	if l then return l end
	l = CreateFrame("Frame", nil, win.body)
	l:SetHeight(24)
	l.dot = l:CreateTexture(nil, "ARTWORK")
	l.dot:SetTexture(T.tex.dot)
	l.dot:SetSize(MARK, MARK)
	l.dot:SetPoint("LEFT", PAD + 46, 0)
	l.hole = l:CreateTexture(nil, "ARTWORK", nil, 1)
	l.hole:SetTexture(T.tex.dot)
	l.hole:SetSize(MARK - 3, MARK - 3)
	l.hole:SetPoint("CENTER", l.dot, "CENTER")
	l.hole:SetVertexColor(T:RGB("bg"))
	l.check = l:CreateTexture(nil, "ARTWORK", nil, 2)
	l.check:SetTexture(T.tex.check)
	l.check:SetSize(MARK - 2, MARK - 2)
	l.check:SetPoint("CENTER", l.dot, "CENTER")
	l.check:SetVertexColor(T:RGB("bg"))
	l.title = Widgets:Text(l, "text", "text")
	l.title:SetPoint("LEFT", PAD + 46 + MARK + 8, 0)
	l.where = Widgets:Text(l, "small", "text2")
	l.where:SetPoint("RIGHT", -PAD, 0)
	l.items = Widgets:Text(l, "small", "text2")
	l.items:SetPoint("LEFT", l.title, "RIGHT", 8, 0)
	l.items:SetPoint("RIGHT", l.where, "LEFT", -8, 0)
	l.items:SetJustifyH("LEFT")
	l.items:SetWordWrap(false)
	l:EnableMouse(true)
	l:SetScript("OnEnter", function(self)
		if self.full then Widgets:ShowTooltip(self, self.title:GetText(), self.full) end
	end)
	l:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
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

local TAGS = { send = "REP_TIDY_TAG_SEND", recv = "REP_TIDY_TAG_RECV", stash = "REP_TIDY_TAG_STASH",
	bank = "REP_STASH_HV", hv = "REP_STASH_AHCHAR", back = "REP_TIDY_TAG_BACK" }

-- « Malachite 6 : 4 dans le courrier, 1 de Freezy Mercury » (d'où vient chaque objet ; demande du joueur)
local function itemLine(it, chars)
	local text = ("%s %d"):format(it.name or itemName(it.id), it.n)
	if not it.from then return text end
	local parts = {}
	if it.from.mail then parts[#parts + 1] = L.REP_TIDY_SRC_MAIL:format(it.from.mail) end
	if it.from.bags then parts[#parts + 1] = L.REP_TIDY_SRC_BAGS:format(it.from.bags) end
	local who = {}
	for k, n in pairs(it.from) do
		if k ~= "mail" and k ~= "bags" then who[#who + 1] = { k = k, n = n } end
	end
	table.sort(who, function(a, b) return a.k < b.k end)
	for _, w in ipairs(who) do
		local c = chars[w.k]
		parts[#parts + 1] = L.REP_TIDY_SRC_FROM:format(w.n, c and T:Wrap(Data:DisplayName(c), c.class or "text") or w.k)
	end
	if #parts == 0 then return text end
	return text .. " : " .. table.concat(parts, ", ")
end

local testing, wasShown = false, false -- mode test du mode édition (0.7.141)
local paint

function UI:Refresh()
	if testing or not (win and win:IsShown() and module) then return end
	local tidy = module.db.tidy
	if not (tidy and tidy.plan) then return win:Hide() end
	local chars = Hydre.db.chars
	local plan = tidy.plan
	local moves, keepers, places = state()
	local total, done = Stash:TidyProgress(plan, moves, keepers, places, Data:Key())
	if seen.at ~= tidy.at then seen = { at = false } end
	if total > 0 and done >= total then
		module.db.tidy = nil
		Hydre:Print(L.REP_TIDY_DONE)
		return win:Hide()
	end
	-- prochain perso à connecter (le premier bloc pas fini qui n'est pas le perso en jeu)
	local nextKey, meBusy = nil, false
	for _, b in ipairs(plan.blocks) do
		if not b.done then
			if b.key == Data:Key() then meBusy = true elseif not nextKey then nextKey = b.key end
		end
	end
	local nPersos, seenK = 0, {}
	for _, b in ipairs(plan.blocks) do
		if not seenK[b.key] then seenK[b.key] = true; nPersos = nPersos + 1 end
	end
	local prog = L.FW_PROGRESS:format(nPersos, done, total)
	local nc = nextKey and chars[nextKey]
	if nc then
		prog = prog .. " · " .. (meBusy and L.REP_TIDY_THEN or L.REP_TIDY_NEXT):format(T:Wrap(Data:DisplayName(nc), nc.class or "text"))
	end
	-- messages pour les lignes qui viennent de se cocher (tous les blocs, même ceux hors de la fenêtre) ; seule la
	-- suite est montrée : les persos et les lignes déjà faits disparaissent (0.7.27, demande du joueur)
	local todo = {}
	for _, b in ipairs(plan.blocks) do
		local left = {}
		for li, ln in ipairs(b.lines) do
			local id = b.key .. ":" .. li
			local isDone = ln.state == "done"
			if seen.at == tidy.at and isDone and seen[id] == false then
				Hydre:Print(L.REP_TIDY_STEP_DONE:format(UI.LineTitle(ln, chars), itemsText(ln.items)))
			end
			seen[id] = isDone
			if not isDone then left[#left + 1] = ln end
		end
		if not b.done and #left > 0 then todo[#todo + 1] = { b = b, lines = left } end
	end
	seen.at = tidy.at
	paint(todo, chars, prog, total > 0 and done / total or 0)
end

-- Dessine les blocs à faire (todo : { b = bloc, lines = lignes pas encore faites }), l'avancement (texte, part faite).
paint = function(todo, chars, prog, frac)
	win.progress:SetText(prog)
	win.bar:SetValue(frac, "accent")
	for _, h in ipairs(win.heads) do h:Hide(); h.hl:Hide() end
	for _, l in ipairs(win.lines) do l:Hide() end
	for _, s in ipairs(win.seps) do s:Hide() end
	win.offset = math.max(0, math.min(win.offset or 0, #todo - 1))
	local y, nl, shown = 4, 0, 0
	for bi, v in ipairs(todo) do
		local b = v.b
		local need = 28 + 6 + #v.lines * 24 + 14
		if bi > win.offset and y + need <= MAX_H then
			shown = shown + 1
			local c = chars[b.key]
			local h = head(shown)
			local top = y
			h:ClearAllPoints()
			h:SetPoint("TOPLEFT", 0, -y)
			h:SetPoint("TOPRIGHT", 0, -y)
			h.num:SetText(bi)
			h.num:SetTextColor(T:RGB(b.ingame and "white" or "text3"))
			h.icon:SetClass(c and c.class)
			h.name:SetText(c and Data:DisplayName(c) or b.key)
			h.name:SetTextColor(T:RGB(c and c.class or "text"))
			local tags = {}
			for _, t in ipairs(b.tags or {}) do tags[#tags + 1] = L[TAGS[t]] or t end
			h.tag:SetText(table.concat(tags, " · "))
			if b.done then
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
			y = y + 34
			for _, ln in ipairs(v.lines) do
				nl = nl + 1
				local l = line(nl)
				local isDone, now = ln.state == "done", ln.state == "now"
				l.title:SetText(UI.LineTitle(ln, chars))
				local txt = itemsText(ln.items)
				l.items:SetText(txt)
				local full = {}
				for _, it in ipairs(ln.items) do full[#full + 1] = itemLine(it, chars) end
				l.full = table.concat(full, "\n")
				l.where:SetText(isDone and L.FW_DONE_WHERE
					or ((ln.kind == "mail" or ln.kind == "send") and L.FW_AT_MAIL or L.FW_AT_BANK))
				l.title:SetTextColor(T:RGB(isDone and "gain" or (now and "white" or "text")))
				l.where:SetTextColor(T:RGB(isDone and "gain" or "text2"))
				l.dot:SetVertexColor(T:RGB(isDone and "gain" or (now and "accent" or "label")))
				l.hole:SetShown(not isDone and not now)
				l.check:SetShown(isDone)
				l:ClearAllPoints()
				l:SetPoint("TOPLEFT", 0, -y)
				l:SetPoint("TOPRIGHT", 0, -y)
				l:Show()
				y = y + 24
			end
			if b.ingame then
				h.hl:ClearAllPoints()
				h.hl:SetPoint("TOPLEFT", win.body, "TOPLEFT", 6, -(top - 4))
				h.hl:SetPoint("BOTTOMRIGHT", win.body, "TOPRIGHT", -6, -(y + 2))
				h.hl:Show()
			end
			y = y + 6
			local s = sep(shown)
			s:ClearAllPoints()
			s:SetPoint("TOPLEFT", PAD, -y)
			s:SetPoint("TOPRIGHT", -PAD, -y)
			s:Show()
			y = y + 8
		end
	end
	-- blocs hors de la fenêtre : « molette : 3 autres persos »
	local hidden = #todo - shown
	win.more:SetShown(hidden > 0)
	if hidden > 0 then
		win.more:SetText(L.REP_TIDY_HIDDEN:format(hidden))
		win.more:ClearAllPoints()
		win.more:SetPoint("TOPLEFT", win.body, "TOPLEFT", PAD, -(y + 2))
		y = y + 20
	end
	-- réduite : titre et avancement seulement
	local min = module.db.tidyMin
	win.body:SetShown(not min)
	if min then
		win.more:Hide()
		return win:SetHeight(78)
	end
	win:SetHeight(78 + y + PAD)
end

-- Mode test du mode édition (0.7.141) : un trajet d'exemple (persos inventés), même sans rangement en cours.
-- Coupé : la fenêtre revient comme avant (le vrai trajet, ou cachée).
function UI:Test(on)
	if on then
		wasShown = win ~= nil and win:IsShown()
		testing = true
		if not win then build() end
		win:SetScale(Hydre.Window:Scale())
		Hydre.Edit:Place("tidy")
		win:Show()
		local names = Data.DEMO_NAMES or {}
		local function pick(class, i) return names[class] and names[class][i] and names[class][i][1] or "?" end
		local chars = {
			["ex:h"] = { name = pick("HUNTER", 1), class = "HUNTER", level = 31 },
			["ex:w"] = { name = pick("WARRIOR", 1), class = "WARRIOR", level = 27 },
		}
		local wool, dust = { name = L.EDIT_EX_ITEM_4, n = 14 }, { name = L.EDIT_EX_ITEM_5, n = 6 }
		local todo = {
			{ b = { key = "ex:h", ingame = true, tags = { "send" } }, lines = {
				{ kind = "out", state = "now", items = { wool } },
				{ kind = "send", to = "ex:w", state = "later", items = { wool, dust } } } },
			{ b = { key = "ex:w", tags = { "recv" } }, lines = {
				{ kind = "mail", state = "later", items = { wool, dust } },
				{ kind = "stash", state = "later", items = { wool, dust } } } },
		}
		local prog = L.FW_PROGRESS:format(2, 2, 6) .. " · "
			.. L.REP_TIDY_THEN:format(T:Wrap(chars["ex:w"].name, "WARRIOR"))
		paint(todo, chars, prog, 2 / 6)
	else
		testing = false
		if wasShown then self:Refresh() elseif win then win:Hide() end
		wasShown = false
	end
end

-- Titre d'une ligne : « Relever le courrier », « Envoyer à Lise Clairval »...
function UI.LineTitle(ln, chars)
	if ln.kind == "send" then
		local c = chars[ln.to]
		return L.REP_TIDY_SEND:format(c and T:Wrap(Data:DisplayName(c), c.class or "text") or "?")
	end
	return ({ mail = L.REP_TIDY_MAIL, out = L.REP_TIDY_OUT, stash = L.REP_TIDY_STASH })[ln.kind] or "?"
end

-- Relevés qui changent : une seule mise à jour pour une rafale.
function UI:Changed()
	if not (win and win:IsShown()) or queued then return end
	queued = true
	Hydre:After(0.5, function()
		queued = false
		UI:Refresh()
	end)
end

---------------------------------------------------------------------------
-- Ouvrir, fermer
---------------------------------------------------------------------------
-- Nombre d'étapes et de persos du trajet qu'on ferait maintenant (texte à côté du bouton).
function UI:Count()
	local moves, keepers, places, roles = state()
	local plan = Stash:TidyPlan(moves, keepers, places, Data:Key(), roles)
	local n = 0
	for _, b in ipairs(plan.blocks) do n = n + #b.lines end
	return n, #plan.blocks
end

-- Le bouton : le trajet est (re)fait d'après la répartition du moment.
function UI:Start()
	local moves, keepers, places, roles = state()
	local plan = Stash:TidyPlan(moves, keepers, places, Data:Key(), roles)
	if #plan.blocks == 0 then
		module.db.tidy = nil
		if win then win:Hide() end
		Hydre:Print(L.REP_TIDY_NONE)
		return
	end
	for _, b in ipairs(plan.blocks) do b.rank = nil end
	module.db.tidy = { at = time(), plan = plan }
	self:Show()
end

function UI:Show()
	local tidy = module and module.db.tidy
	if not tidy then return end
	if not win then build() end
	win:SetScale(Hydre.Window:Scale())
	win:ClearAllPoints()
	-- place d'avant le mode édition (0.7.28) : reprise une fois, puis rangée par le mode édition
	local pos = module.db.tidyPos
	if pos and pos.point and not Hydre.Edit:Has("tidy") then
		win:SetPoint(pos.point, _G.UIParent, pos.rel or pos.point, pos.x or 0, pos.y or 0)
		Hydre.Edit:Save("tidy")
	end
	module.db.tidyPos = nil
	Hydre.Edit:Place("tidy")
	win:Show()
	win:Raise()
	self:Refresh()
end

-- La croix : la fenêtre se cache jusqu'à la prochaine connexion (le trajet reste).
function UI:Close()
	if win then win:Hide() end
end

-- Le cercle barré : le trajet est abandonné, la fenêtre ne revient plus.
function UI:Cancel()
	if not module then return end
	module.db.tidy = nil
	if win then win:Hide() end
	Hydre:Print(L.REP_TIDY_CANCELLED)
	if R.Refresh then R.Refresh() end
end

-- Connexion : la fenêtre revient à chaque connexion tant que le trajet n'est ni fini ni annulé
-- (les relevés arrivent juste après).
function UI:Login()
	if module and module.db.tidy then Hydre:After(1.5, function() UI:Show() end) end
end

function UI:Stop()
	Hydre.Edit:Unregister("tidy")
	if win then win:Hide() end
end
