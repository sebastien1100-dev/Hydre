-- Hydre, module Progression : barre d'XP (0.7.29). Maquettes validées : docs/maquette-progression-barre-xp.png
-- (onglet « Barre » du Leveling) et docs/maquette-progression-barre-xp-jeu.png (la barre en jeu).
-- Une barre à nous, sous la souris du joueur : XP faite (couleur de classe), repos (turquoise), quêtes finies à rendre
-- (or pâle), repères des dixièmes ; textes au-dessus (ou au survol seulement) ; survol : tous les chiffres.
-- La barre d'XP du jeu n'est jamais touchée. Place et taille : mode édition (Core/EditMode.lua, clé « xpbar »).
-- Réglages du compte (module.db.bar), les mêmes pour tous les persos.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local time = _G.time

local P = Hydre.Progression
local XP = P.XP

local UI = {}
P.XPBarUI = UI

local OWNER = "Hydre.XPBar"
local TICKS = 10
local DEF_W, DEF_H = 600, 6

-- textes de la barre, dans l'ordre des réglages : clé, nom, couleur
local TEXTS = {
	{ "level", L.PROG_BAR_N_LEVEL, "text" },
	{ "pct", L.PROG_BAR_N_PCT, "text" },
	{ "left", L.PROG_BAR_N_LEFT, "text" },
	{ "rest", L.PROG_BAR_N_REST, "rested" },
	{ "quests", L.PROG_BAR_N_QUESTS, "gold" },
	{ "rate", L.PROG_BAR_N_RATE, "text" },
	{ "eta", L.PROG_BAR_N_ETA, "text" },
	{ "session", L.PROG_BAR_N_SESSION, "gain" },
}
local COLOR = {}
for _, t in ipairs(TEXTS) do COLOR[t[1]] = t[3] end
-- deux lignes de textes (0.7.29, demande du joueur : sur une barre étroite, une seule ligne se chevauchait) :
-- au-dessus, où en est le niveau ; en dessous, ce qui l'accélère et le rythme
local SPOTS = {
	{ "above", "LEFT", { "level", "pct", "left" } },
	{ "above", "RIGHT", { "eta" } },
	{ "below", "LEFT", { "rest", "quests" } },
	{ "below", "RIGHT", { "rate", "session" } },
}
local GAP = 4

local module, bar, view, ticker
local quests = { n = 0, xp = 0 }

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function num(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return type(v) == "number" and v or nil
end

local function fmt(n) return Hydre:FormatNumber(n) end

---------------------------------------------------------------------------
-- Relevés
---------------------------------------------------------------------------
-- Quêtes du journal finies (à rendre) et l'XP qu'elles donneront.
local function readQuests()
	local QL = _G.C_QuestLog
	local n, total = 0, 0
	local okN, count = call(QL and QL.GetNumQuestLogEntries)
	for i = 1, (okN and tonumber(count) or 0) do
		local okI, info = call(QL.GetInfo, i)
		if okI and type(info) == "table" and not info.isHeader and type(info.questID) == "number" then
			local id = info.questID
			local okC, done = call(QL.IsComplete, id)
			if not (okC and done == true) then okC, done = call(QL.ReadyForTurnIn, id) end
			if okC and done == true then
				n = n + 1
				local okX, x = call(_G.GetQuestLogRewardXP, id)
				x = okX and num(x)
				if x and x > 0 then total = total + x end
			end
		end
	end
	quests.n, quests.xp = n, total
end

-- État du perso connecté, lu dans le jeu (la fiche du noyau en secours).
local function state()
	local key, c = Data:Key(), Data:Current()
	if not (key and c) then return nil end
	local level = num(_G.UnitLevel and _G.UnitLevel("player")) or c.level or 0
	local xp = num(_G.UnitXP and _G.UnitXP("player")) or c.xp or 0
	local max = num(_G.UnitXPMax and _G.UnitXPMax("player")) or c.xpMax or 0
	local rested = num(_G.GetXPExhaustion and _G.GetXPExhaustion()) or 0
	local maxed = c.maxLevel and level >= c.maxLevel or false
	local now = time()
	local e = module.db.xp[key]
	local last = c.sessions and c.sessions[#c.sessions]
	local sstart = last and last.s
	local sxp = (e and e.session and sstart and e.session.s == sstart) and e.session.xp or 0
	local sdur = sstart and math.max(0, now - sstart) or 0
	local rate, fromSession = XP:SessionRate(sxp, sdur), true
	if not rate then
		local _, _, week = XP:Week(e, c.sessions, now)
		rate, fromSession = week, false
	end
	return {
		name = Data:DisplayName(c), class = c.class, level = level, maxed = maxed,
		xp = xp, max = max, rested = maxed and 0 or rested,
		qn = maxed and 0 or quests.n, qxp = maxed and 0 or quests.xp,
		rate = rate, fromSession = fromSession,
		eta = (not maxed) and XP:TimeToLevel({ xp = xp, xpMax = max }, rate) or nil,
		sxp = sxp, sdur = sdur,
	}
end

-- Textes de la barre (nil : rien à dire).
local function pieces(d)
	local pct = d.max > 0 and math.floor(d.xp / d.max * 100) or 0
	local p = { level = L.PROG_BAR_T_LEVEL:format(d.level) }
	if d.maxed then return p end
	p.pct = L.PERCENT:format(pct)
	p.left = L.PROG_XP_LEFT:format(fmt(d.max - d.xp))
	if d.rested > 0 then p.rest = L.PROG_BAR_T_REST:format(fmt(d.rested)) end
	if d.qn > 0 then p.quests = L.PROG_BAR_T_QUESTS:format(d.qn, fmt(d.qxp)) end
	if d.rate then p.rate = L.PROG_BAR_T_RATE:format(fmt(d.rate)) end
	if d.eta then p.eta = L.PROG_BAR_T_ETA:format(d.level + 1, Hydre:FormatDuration(d.eta)) end
	if d.sxp > 0 then p.session = L.PROG_BAR_T_SESSION:format(fmt(d.sxp), Hydre:FormatDuration(d.sdur)) end
	return p
end

local function side(p, keys, s)
	local out = {}
	for _, k in ipairs(keys) do
		if p[k] and s[k] then out[#out + 1] = T:Wrap(p[k], COLOR[k]) end
	end
	return table.concat(out, "    ")
end

---------------------------------------------------------------------------
-- La barre (en jeu et dans l'aperçu)
---------------------------------------------------------------------------
local function tex(f, layer, sub, color, alpha)
	local t = f:CreateTexture(nil, layer, nil, sub)
	t:SetColorTexture(T:RGB(color))
	t:SetAlpha(alpha or 1)
	return t
end

-- Habillage (docs/maquette-progression-barre-xp-parchemin.png, C, 0.7.142) : barre aux bords rongés (masque) sur
-- une bande fine de parchemin ; réglage « Fond en parchemin » : la bande large de A, sous la barre et ses textes.
-- XP faite en couleur de classe, puis quêtes à rendre en or, puis repos en bleu rayé comme dans le jeu (0.7.161,
-- demande du joueur ; avant : couleur de classe pâle), piste en creux sombre.
local BAND_X, BAND_Y = 18, 26 -- bande large : déborde de la barre (côtés, haut et bas, pour les textes)

local function newBar(parent, name)
	local f = CreateFrame("Frame", name, parent)
	f.strip = Widgets:Parchment(f, "bar")
	f.strip:ClearAllPoints()
	f.strip:SetPoint("TOPLEFT", -10, 7)
	f.strip:SetPoint("BOTTOMRIGHT", 10, -7)
	f.band = Widgets:Parchment(f, "bar")
	f.band:ClearAllPoints()
	f.band:SetPoint("TOPLEFT", -BAND_X, BAND_Y)
	f.band:SetPoint("BOTTOMRIGHT", BAND_X, -BAND_Y)
	f.mask = f:CreateMaskTexture()
	f.mask:SetTexture(T.tex.xpMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	f.mask:SetAllPoints()
	f.track = f:CreateTexture(nil, "BACKGROUND", nil, 1)
	f.track:SetColorTexture(0.03, 0.027, 0.024, 0.85)
	f.track:SetAllPoints()
	f.done = tex(f, "ARTWORK", 0, "text")
	f.done:SetPoint("TOPLEFT")
	f.done:SetPoint("BOTTOMLEFT")
	-- quêtes à rendre (jaune) juste après l'XP faite, puis le repos (bleu rayé), 0.7.161
	f.quest = tex(f, "ARTWORK", 0, "gold", 0.85)
	f.quest:SetPoint("TOPLEFT", f.done, "TOPRIGHT")
	f.quest:SetPoint("BOTTOMLEFT", f.done, "BOTTOMRIGHT")
	f.rest = tex(f, "ARTWORK", 0, "rested", 0.85)
	f.rest:SetPoint("TOPLEFT", f.quest, "TOPRIGHT")
	f.rest:SetPoint("BOTTOMLEFT", f.quest, "BOTTOMRIGHT")
	f.stripes = f:CreateTexture(nil, "ARTWORK", nil, 1)
	f.stripes:SetTexture(T.tex.stripes, "REPEAT", "REPEAT")
	f.stripes:SetHorizTile(true)
	f.stripes:SetVertTile(true)
	f.stripes:SetAllPoints(f.rest)
	f.ticks = {}
	for i = 1, TICKS - 1 do f.ticks[i] = tex(f, "OVERLAY", 0, "outer", 0.6) end
	for _, t in ipairs({ f.track, f.done, f.rest, f.stripes, f.quest }) do t:AddMaskTexture(f.mask) end
	for _, t in ipairs(f.ticks) do t:AddMaskTexture(f.mask) end
	-- textes plus lisibles sur le décor du jeu : taille normale, ombre sombre
	f.texts = {}
	for i, spot in ipairs(SPOTS) do
		local fs = Widgets:Text(f, "text", "text")
		fs:SetShadowOffset(1, -1)
		fs:SetShadowColor(0, 0, 0, 0.9)
		fs:SetJustifyH(spot[2])
		if spot[1] == "above" then
			fs:SetPoint("BOTTOM" .. spot[2], f, "TOP" .. spot[2], 0, GAP)
		else
			fs:SetPoint("TOP" .. spot[2], f, "BOTTOM" .. spot[2], 0, -GAP)
		end
		f.texts[i] = fs
	end

	-- d : state() ; s : réglages ; texts : textes montrés
	function f:Draw(d, s, texts)
		local w = self:GetWidth()
		local done, rest, q = XP:BarParts(d.xp, d.max, d.rested, d.qxp)
		if d.maxed then done, rest, q = 1, 0, 0 end
		local r, g, b = T:RGB(d.class or "text")
		self.done:SetColorTexture(r, g, b)
		local br, bg, bb = T:RGB("rested")
		self.rest:SetColorTexture(br * 0.75, bg * 0.75, bb * 0.75) -- repos : bleu rayé (0.7.161)
		self.stripes:SetVertexColor(br, bg, bb, 0.8)
		self.stripes:SetShown(rest > 0)
		self.band:SetShown(s.bg == true)
		self.strip:SetShown(s.bg ~= true)
		self.done:SetWidth(math.max(0.01, w * done))
		self.done:SetShown(done > 0)
		self.rest:SetWidth(math.max(0.01, w * rest))
		self.rest:SetShown(rest > 0)
		self.quest:SetWidth(math.max(0.01, w * q))
		self.quest:SetShown(q > 0)
		for i, t in ipairs(self.ticks) do
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", math.floor(w * i / TICKS + 0.5), 0)
			t:SetPoint("BOTTOMLEFT", math.floor(w * i / TICKS + 0.5), 0)
			t:SetWidth(1)
		end
		local p = pieces(d)
		for i, spot in ipairs(SPOTS) do
			-- texte vidé puis remis (0.7.175) : écrit avant que la police soit prête (au démarrage), il restait vide, et
			-- le jeu ne redessine pas un texte inchangé (la ligne du haut ne revenait pas)
			self.texts[i]:SetText("")
			self.texts[i]:SetText(side(p, spot[3], s))
			self.texts[i]:SetShown(texts)
		end
	end
	return f
end

local function tipRows(d)
	local pct = d.max > 0 and math.floor(d.xp / d.max * 100) or 0
	if d.maxed then return { { L.PROG_BAR_TIP_LEVEL, L.PROG_XP_MAXED, "text2" } } end
	return {
		{ L.PROG_BAR_TIP_LEVEL, L.PROG_BAR_TIP_LEVEL_V:format(fmt(d.xp), fmt(d.max), pct) },
		{ L.PROG_BAR_TIP_LEFT, fmt(d.max - d.xp) },
		{ L.PROG_XP_REST, d.rested > 0 and L.PROG_BAR_TIP_REST_V:format(fmt(d.rested)) or L.PROG_XP_REST_NONE,
			d.rested > 0 and "rested" or "text2" },
		{ L.PROG_BAR_N_QUESTS, d.qn > 0 and L.PROG_BAR_TIP_QUESTS_V:format(d.qn, fmt(d.qxp)) or L.PROG_BAR_EX_NO_QUEST,
			d.qn > 0 and "gold" or "text2" },
		{ L.PROG_BAR_N_RATE, d.rate and (d.fromSession and L.PROG_BAR_TIP_RATE_S or L.PROG_BAR_TIP_RATE_W):format(
			fmt(d.rate)) or L.PROG_XP_RATE_NONE, d.rate and "text" or "text2" },
		{ L.PROG_XP_NEXT:format(d.level + 1), d.eta and L.PROG_XP_ETA:format(Hydre:FormatDuration(d.eta)) or "?" },
		{ L.PROG_XP_SESSION, L.PROG_BAR_T_SESSION:format(fmt(d.sxp), Hydre:FormatDuration(d.sdur)),
			d.sxp > 0 and "gain" or "text2" },
	}
end

local function showTip(owner, d)
	Widgets:ShowDetail(owner, {
		title = d.name .. " · " .. L.PROG_BAR_T_LEVEL:format(d.level),
		titleColor = d.class or "text",
		rows = tipRows(d), labelW = 170, anchor = "ABOVE", y = 26,
	})
end

---------------------------------------------------------------------------
-- Mise à jour
---------------------------------------------------------------------------
local function settings() return module.db.bar end

local refreshView

-- Mode test du mode édition (0.7.141) : la barre montre un exemple (niveau 34 à 46 %, repos, quêtes à rendre),
-- même cachée d'habitude (niveau maximum, barre coupée). Coupé : la vraie barre revient.
local testing = false

local function example()
	local c = Data:Current() or {}
	return { name = Data:DisplayName(c), class = c.class, level = 34, maxed = false, xp = 18950, max = 41200,
		rested = 4300, qn = 3, qxp = 5200, rate = 14200, fromSession = true, eta = 4800, sxp = 9100, sdur = 2400 }
end

function UI:Test(on)
	testing = on and true or false
	if not bar then return end
	if testing then
		Widgets:HideDetail(bar)
		bar:Show()
		bar:Draw(example(), settings(), true)
	else
		UI:Update()
	end
end

function UI:Update()
	if not (module and module.running) then return end
	local s = settings()
	local d = state()
	if bar and testing then
		bar:Draw(example(), s, true) -- taille changée dans le mode édition : l'exemple suit
	elseif bar then
		local show = s.show and d and not (s.hideMax and d.maxed)
		bar:SetShown(show and true or false)
		if show then bar:Draw(d, s, s.texts ~= "hover" or bar.hover) end
		if bar.hover and d then showTip(bar, d) end
	end
	if view and view:IsVisible() then refreshView(d) end
end

-- Relevé regroupé (plusieurs évènements d'affilée = une seule mise à jour), après celui de l'XP (Progression.lua).
local queued, questsQueued = false, false
local function request(withQuests)
	if withQuests then questsQueued = true end
	if queued then return end
	queued = true
	Hydre:After(0.3, function()
		queued = false
		if questsQueued then
			questsQueued = false
			readQuests()
		end
		UI:Update()
	end)
end

---------------------------------------------------------------------------
-- Réglages : onglet « Barre » du Leveling
---------------------------------------------------------------------------
local function openSettings()
	local W = Hydre.Window
	P.wantTab = "bar"
	W:Create()
	W.frame:Show()
	W:Select("progression")
end

-- mise en page (maquette / 2, depuis le haut à gauche de la rubrique)
local PREV_Y, BOX_Y, BOX_H = 58, 82, 78
local COL_Y, LEFT_W, RX = 182, 400, 470
local ROW_L, ROW_R, EX_X = 46, 33, 165

local function line(parent, x, y, w)
	local ln = Widgets:Line(parent, "line")
	ln:SetPoint("TOPLEFT", x, -y)
	if w then ln:SetWidth(w) else ln:SetPoint("TOPRIGHT", 0, -y) end
	return ln
end

function UI:Build(root)
	view = CreateFrame("Frame", nil, root)
	view:SetAllPoints()
	view:Hide()
	root.barView = view

	-- aperçu : la barre telle qu'en jeu, sur un fond sombre
	local pl = Widgets:Section(view, L.PROG_BAR_PREVIEW)
	pl:SetPoint("TOPLEFT", 0, -PREV_Y)
	pl:SetPoint("TOPRIGHT", 0, -PREV_Y)
	line(view, 0, PREV_Y + 14)
	local box = CreateFrame("Frame", nil, view)
	box:SetPoint("TOPLEFT", 0, -BOX_Y)
	box:SetPoint("TOPRIGHT", 0, -BOX_Y)
	box:SetHeight(BOX_H)
	local bg = box:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:Hollow(0.35))
	box:EnableMouse(true)
	Widgets:SetTooltip(box, L.PROG_BAR_TITLE, L.PROG_BAR_PREVIEW_TIP)
	view.preview = newBar(box)
	view.preview:SetPoint("LEFT", 60, 0)
	view.preview:SetPoint("RIGHT", -60, 0)
	view.preview:SetHeight(DEF_H)
	view.preview:SetScript("OnSizeChanged", function() UI:RefreshView() end)

	-- colonne « Barre »
	local cl = Widgets:Section(view, L.PROG_BAR_COL)
	cl:SetPoint("TOPLEFT", 0, -COL_Y)
	cl:SetWidth(LEFT_W)
	line(view, 0, COL_Y + 14, LEFT_W)
	local y = COL_Y + 15
	local function row(title, sub, control)
		local name = Widgets:Text(view, "text", "text", title)
		local ry = y
		if sub then
			name:SetPoint("TOPLEFT", 0, -(ry + 10))
			local s = Widgets:Text(view, "small", "text2", sub)
			s:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
		else
			name:SetPoint("LEFT", view, "TOPLEFT", 0, -(ry + ROW_L / 2))
		end
		control:SetPoint("RIGHT", view, "TOPLEFT", LEFT_W, -(ry + ROW_L / 2))
		line(view, 0, ry + ROW_L, LEFT_W)
		y = y + ROW_L
	end
	view.show = Widgets:Switch(view, function(checked)
		settings().show = checked
		UI:Update()
	end)
	row(L.PROG_BAR_SHOW, L.PROG_BAR_SHOW_SUB, view.show)
	view.hideMax = Widgets:Switch(view, function(checked)
		settings().hideMax = checked
		UI:Update()
	end)
	row(L.PROG_BAR_HIDE_MAX, nil, view.hideMax)
	-- textes au survol seulement (activé) ou toujours au-dessus et en dessous de la barre (coupé)
	view.texts = Widgets:Switch(view, function(checked)
		settings().texts = checked and "hover" or "above"
		UI:Update()
	end)
	row(L.PROG_BAR_TEXTS, nil, view.texts)
	-- fond en parchemin (0.7.142) : la bande large sous la barre et ses textes ; coupé, une bande fine
	view.bg = Widgets:Switch(view, function(checked)
		settings().bg = checked
		UI:Update()
	end)
	row(L.PROG_BAR_BG, nil, view.bg)
	-- taille de la barre (0.7.174, demande du joueur) : la même que celle du mode édition (Hydre.db.layout.xpbar)
	local function setSize(w, h)
		local lay = Hydre.db.layout
		local p = lay.xpbar or {}
		lay.xpbar = p
		p.w, p.h = w or p.w or DEF_W, h or p.h or DEF_H
		if bar then Hydre.Edit:Place("xpbar") end
		UI:RefreshView()
	end
	view.width = Widgets:Slider(view, {
		min = 150, max = 2400, step = 10, width = 150, value = DEF_W,
		format = function(v) return L.BUF_PX:format(v) end,
		onChange = function(v) setSize(v, nil) end,
	})
	row(L.PROG_BAR_WIDTH, nil, view.width)
	view.height = Widgets:Slider(view, {
		min = 2, max = 24, step = 1, width = 150, value = DEF_H,
		format = function(v) return L.BUF_PX:format(v) end,
		onChange = function(v) setSize(nil, v) end,
	})
	row(L.PROG_BAR_HEIGHT, nil, view.height)

	-- colonne « Textes affichés »
	local tl = Widgets:Section(view, L.PROG_BAR_COL_TEXTS)
	tl:SetPoint("TOPLEFT", RX, -COL_Y)
	tl:SetPoint("TOPRIGHT", 0, -COL_Y)
	line(view, RX, COL_Y + 14)
	view.rows = {}
	for i, t in ipairs(TEXTS) do
		local ry = COL_Y + 15 + (i - 1) * ROW_R
		local r = {}
		r.name = Widgets:Text(view, "text", "text", t[2])
		r.name:SetPoint("LEFT", view, "TOPLEFT", RX, -(ry + ROW_R / 2))
		r.ex = Widgets:Text(view, "small", "text3")
		r.ex:SetPoint("LEFT", view, "TOPLEFT", RX + EX_X, -(ry + ROW_R / 2))
		r.sw = Widgets:Switch(view, function(checked)
			settings()[t[1]] = checked
			UI:Update()
		end)
		r.sw:SetPoint("RIGHT", view, "TOPRIGHT", 0, -(ry + ROW_R / 2))
		r.ex:SetPoint("RIGHT", r.sw, "LEFT", -10, 0)
		r.ex:SetJustifyH("LEFT")
		r.ex:SetWordWrap(false)
		r.sw.state:Hide() -- l'exemple tient la place de « Activé / Désactivé »
		line(view, RX, ry + ROW_R)
		view.rows[t[1]] = r
	end
end

-- Exemple montré à côté de chaque texte (valeurs du perso connecté).
local function example(key, d, p)
	if key == "rest" then
		return p.rest and L.PROG_BAR_EX_REST:format(p.rest) or L.PROG_XP_REST_NONE
	elseif key == "quests" then
		return p.quests and L.PROG_BAR_EX_QUESTS:format(p.quests) or L.PROG_BAR_EX_NO_QUEST
	elseif key == "rate" then
		if not p.rate then return L.PROG_XP_RATE_NONE end
		return (d.fromSession and L.PROG_BAR_EX_RATE_S or L.PROG_BAR_EX_RATE_W):format(p.rate)
	elseif key == "session" then
		return L.PROG_BAR_T_SESSION:format(fmt(d.sxp), Hydre:FormatDuration(d.sdur))
	end
	return p[key] or "-"
end

refreshView = function(d)
	local s = settings()
	view.show:SetChecked(s.show)
	view.hideMax:SetChecked(s.hideMax)
	view.texts:SetChecked(s.texts == "hover")
	view.bg:SetChecked(s.bg == true)
	local p = d and pieces(d) or {}
	for _, t in ipairs(TEXTS) do
		local r = view.rows[t[1]]
		r.sw:SetChecked(s[t[1]])
		r.name:SetTextColor(T:RGB(s[t[1]] and "text" or "text3"))
		r.ex:SetText(d and example(t[1], d, p) or "")
	end
	local h = Hydre.db.layout.xpbar and Hydre.db.layout.xpbar.h or DEF_H
	local w = Hydre.db.layout.xpbar and Hydre.db.layout.xpbar.w or DEF_W
	view.width:SetValue(w)
	view.height:SetValue(h)
	view.preview:SetHeight(math.max(2, math.min(24, h)))
	if d then
		view.preview:Show()
		view.preview:Draw(d, s, true)
	else
		view.preview:Hide()
	end
end

function UI:RefreshView()
	if view and view:IsVisible() then refreshView(state()) end
end

---------------------------------------------------------------------------
-- Marche et arrêt (avec le module)
---------------------------------------------------------------------------
local function buildBar()
	if bar then return end
	bar = newBar(_G.UIParent, "HydreXPBar")
	bar:SetFrameStrata("LOW")
	bar:SetSize(DEF_W, DEF_H)
	bar:Hide()
	bar:EnableMouse(true)
	bar:SetHitRectInsets(0, 0, -22, -22) -- les textes au-dessus et en dessous comptent pour le survol
	bar:SetScript("OnEnter", function(self)
		self.hover = true
		UI:Update()
	end)
	bar:SetScript("OnLeave", function(self)
		self.hover = false
		Widgets:HideDetail(self)
		UI:Update()
	end)
	bar:SetScript("OnSizeChanged", function() UI:Update() end)
end

function UI:Start(mod)
	module = mod
	buildBar()
	Hydre.Edit:Register({
		key = "xpbar", name = L.PROG_BAR_TITLE, owner = L.PROG_BAR_OWNER, hidden = L.PROG_BAR_WHEN,
		point = "BOTTOM", w = DEF_W, h = DEF_H, x = 0,
		y = function() return -_G.UIParent:GetHeight() / 2 + 130 end, -- au-dessus des barres d'action du jeu
		get = function() return bar end,
		resize = { minW = 150, maxW = 2400, minH = 2, maxH = 24, apply = function(w, h)
			bar:SetSize(w, h)
			UI:RefreshView()
		end },
		settings = openSettings,
		test = function(on) UI:Test(on) end,
	})
	Hydre.Edit:Place("xpbar")
	for _, event in ipairs({ "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "PLAYER_UPDATE_RESTING" }) do
		Hydre:On(event, OWNER, function() request(false) end)
	end
	for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "PLAYER_ENTERING_WORLD" }) do
		Hydre:On(event, OWNER, function() request(true) end)
	end
	Hydre:On("HYDRE_THEME_CHANGED", OWNER, function() request(false) end)
	-- temps de la séance et temps avant le niveau : remis à jour chaque minute
	ticker = Hydre:Ticker(60, function() request(false) end)
	request(true)
	Hydre:After(5, function() request(true) end) -- après le chargement de la police et des quêtes (0.7.175)
end

function UI:Stop()
	Hydre:OffAll(OWNER)
	if ticker then ticker:Cancel() end
	ticker = nil
	Hydre.Edit:Unregister("xpbar")
	if bar then
		bar:Hide()
		Widgets:HideDetail(bar)
	end
end
