-- Hydre, module Progression : onglet « XP » (3.3). Maquette validée : docs/maquette-progression-xp.png.
-- Quatre repères (XP par heure sur 7 jours, niveau suivant dans, séance, repos), barre du niveau (part reposée),
-- XP par jour sur 14 jours (passages de niveau marqués, survol), d'où vient l'XP, niveaux (date, temps de jeu).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local date, time = _G.date, _G.time

local P = Hydre.Progression
local XP = P.XP

local UI = {}
P.XPUI = UI

-- mise en page (maquette / 2, depuis le haut à gauche de la rubrique)
local STAT_Y, STAT_X = 74, { 0, 220, 440, 660 }
local BAR_Y = 146 -- sous les lignes des repères
local CHART_LABEL, CHART_T, CHART_B, CHART_W = 169, 196, 334, 471
local ORIGIN_Y = 404
local RX, ROW0, ROW_H, ROWS = 511, 186, 26, 7
local DAYS = 14

local view, module

local function stat(x, label)
	local f = {}
	f.label = Widgets:Label(view, label)
	f.label:SetPoint("TOPLEFT", x, -STAT_Y)
	f.big = Widgets:Text(view, "big", "text")
	f.big:SetPoint("TOPLEFT", x, -(STAT_Y + 14))
	f.sub = Widgets:Text(view, "small", "text2")
	f.sub:SetPoint("TOPLEFT", x, -(STAT_Y + 50))
	return f
end

local function bar(color, layer)
	local t = view:CreateTexture(nil, layer or "ARTWORK")
	t:SetColorTexture(T:RGB(color))
	return t
end

function UI:Build(root, mod)
	module = mod
	view = CreateFrame("Frame", nil, root)
	view:SetAllPoints()
	view:Hide()
	root.xpView = view

	view.rate = stat(STAT_X[1], L.PROG_XP_RATE)
	view.next = stat(STAT_X[2], "")
	view.session = stat(STAT_X[3], L.PROG_XP_SESSION)
	view.rest = stat(STAT_X[4], L.PROG_XP_REST)

	-- barre du niveau : piste, XP faite (couleur de classe), part reposée (turquoise)
	view.track = bar("line2", "BACKGROUND")
	view.track:SetPoint("TOPLEFT", 0, -BAR_Y)
	view.track:SetPoint("TOPRIGHT", 0, -BAR_Y)
	view.track:SetHeight(3)
	view.done = bar("text")
	view.done:SetPoint("TOPLEFT", view.track, "TOPLEFT")
	view.done:SetHeight(3)
	view.rested = bar("accent")
	view.rested:SetPoint("TOPLEFT", view.done, "TOPRIGHT")
	view.rested:SetHeight(3)

	-- XP par jour
	local cl = Widgets:Label(view, L.PROG_XP_DAYS:format(DAYS))
	cl:SetPoint("TOPLEFT", 0, -CHART_LABEL)
	local base = Widgets:Line(view, "line")
	base:SetPoint("TOPLEFT", 0, -(CHART_B + 1))
	base:SetWidth(CHART_W)
	view.bars, view.dates = {}, {}
	for i = 1, DAYS do
		local b = CreateFrame("Frame", nil, view)
		b.segs = {} -- mode compte : un morceau par perso
		b.fill = b:CreateTexture(nil, "ARTWORK")
		b.fill:SetPoint("BOTTOMLEFT")
		b.fill:SetPoint("BOTTOMRIGHT")
		b.dot = b:CreateTexture(nil, "OVERLAY")
		b.dot:SetTexture(T.tex.dot)
		b.dot:SetSize(5, 5)
		b.dot:SetVertexColor(T:RGB("accent"))
		b.lvl = Widgets:Text(b, "small", "accent")
		b.lvl:SetPoint("BOTTOM", b.dot, "TOP", 0, 2)
		b:EnableMouse(true)
		b:SetScript("OnEnter", function(self)
			local d = self.data
			if not d then return end
			if d.parts then -- tout le compte : le détail par perso
				local lines = {}
				for _, p in ipairs(d.parts) do
					lines[#lines + 1] = T:Wrap(Hydre.Data:DisplayName(p.c), p.c.class or "text") .. "  "
						.. Hydre:FormatNumber(p.xp)
				end
				if #lines == 0 then lines[1] = L.PROG_XP_TIP_XP:format("0") end
				Widgets:ShowTooltip(self, date(L.DATE_SHORT, d.t) .. " · " .. L.PROG_XP_TIP_XP:format(Hydre:FormatNumber(d.xp)),
					table.concat(lines, "\n"))
				return
			end
			local lines = L.PROG_XP_TIP_XP:format(Hydre:FormatNumber(d.xp))
			if d.played > 0 then
				lines = lines .. "\n" .. L.PROG_XP_TIP_PLAYED:format(Hydre:FormatDuration(d.played))
				if d.xp > 0 then
					lines = lines .. "\n" .. L.PROG_XP_TIP_RATE:format(Hydre:FormatNumber(math.floor(d.xp / d.played * 3600)))
				end
			end
			if d.level then lines = lines .. "\n" .. L.PROG_XP_TIP_LEVEL:format(d.level) end
			Widgets:ShowTooltip(self, date(L.DATE_SHORT, d.t), lines)
		end)
		b:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
		view.bars[i] = b
	end
	for i = 1, 3 do view.dates[i] = Widgets:Text(view, "small", "text2") end
	local note = Widgets:Text(view, "small", "text3", L.PROG_XP_NOTE)
	note:SetPoint("TOPLEFT", 0, -(CHART_B + 30))

	-- d'où vient l'XP
	local ol = Widgets:Label(view, L.PROG_XP_ORIGIN)
	ol:SetPoint("TOPLEFT", 0, -ORIGIN_Y)
	view.otrack = bar("line2", "BACKGROUND")
	view.otrack:SetPoint("TOPLEFT", 0, -(ORIGIN_Y + 14))
	view.otrack:SetSize(CHART_W, 5)
	view.oquest = bar("gold")
	view.oquest:SetPoint("TOPLEFT", view.otrack, "TOPLEFT")
	view.oquest:SetHeight(5)
	view.oq = Widgets:Text(view, "text", "gold")
	view.oq:SetPoint("TOPLEFT", 0, -(ORIGIN_Y + 28))
	view.oo = Widgets:Text(view, "text", "text2")
	view.oo:SetPoint("LEFT", view.oq, "RIGHT", 30, 0)

	-- niveaux
	local nl = Widgets:Label(view, L.PROG_XP_LEVELS)
	nl:SetPoint("TOPLEFT", RX, -CHART_LABEL)
	local pl = Widgets:Label(view, L.PROG_XP_COL_PLAYED)
	pl:SetPoint("TOPRIGHT", 0, -CHART_LABEL)
	local ln = Widgets:Line(view, "line")
	ln:SetPoint("TOPLEFT", RX, -(CHART_LABEL + 10))
	ln:SetPoint("TOPRIGHT", 0, -(CHART_LABEL + 10))
	view.rows = {}
	for i = 1, ROWS do
		local r = {}
		r.name = Widgets:Text(view, "text", "text") -- mode compte : le perso, en couleur de classe
		r.name:SetPoint("TOPLEFT", RX, -(ROW0 + (i - 1) * ROW_H))
		r.level = Widgets:Text(view, "text", "text")
		r.level:SetPoint("TOPLEFT", RX, -(ROW0 + (i - 1) * ROW_H))
		r.day = Widgets:Text(view, "small", "text2")
		r.day:SetPoint("TOPLEFT", RX + 60, -(ROW0 + (i - 1) * ROW_H + 1))
		r.played = Widgets:Text(view, "text", "text")
		r.played:SetPoint("TOPRIGHT", 0, -(ROW0 + (i - 1) * ROW_H))
		r.line = Widgets:Line(view, "line")
		r.line:SetPoint("TOPLEFT", RX, -(ROW0 + (i - 1) * ROW_H + 18))
		r.line:SetPoint("TOPRIGHT", 0, -(ROW0 + (i - 1) * ROW_H + 18))
		view.rows[i] = r
	end
	view.avg = Widgets:Text(view, "small", "text2")
	view.before = Widgets:Text(view, "small", "text3", L.PROG_XP_BEFORE)
	view.none = Widgets:Text(view, "small", "text3", L.PROG_XP_NONE)

end

-- place des colonnes de la liste des niveaux : un perso (niveau, date) ou tout le compte (perso, niveau, date)
local function levelColumns(account)
	for i, r in ipairs(view.rows) do
		local y = -(ROW0 + (i - 1) * ROW_H)
		r.level:ClearAllPoints()
		r.level:SetPoint("TOPLEFT", account and RX + 130 or RX, y)
		r.day:ClearAllPoints()
		r.day:SetPoint("TOPLEFT", account and RX + 185 or RX + 60, y - 1)
		if not account then r.name:Hide() end
	end
end

local function showStats(account)
	view.track:SetShown(not account)
	view.done:SetShown(not account)
	view.rested:SetShown(not account)
	for _, b in ipairs(view.bars) do
		if not account then
			for _, s in ipairs(b.segs) do s:Hide() end
		end
	end
	levelColumns(account)
end

function UI:Refresh(key, c)
	if not (view and view:IsVisible()) then return end
	showStats(false)
	view.rate.label:SetText(T:SmallCaps(L.PROG_XP_RATE))
	local online = key == Hydre.Data:Key()
	-- perso pas connecté : sa dernière séance, pas « cette séance » (0.7.108)
	view.session.label:SetText(T:SmallCaps(online and L.PROG_XP_SESSION or L.PROG_XP_LAST_SESSION))
	view.rest.label:SetText(T:SmallCaps(L.PROG_XP_REST))
	view.session.big:SetTextColor(T:RGB("text"))
	local now = time()
	local e = module.db.xp[key]
	local maxed = c.level and c.maxLevel and c.level >= c.maxLevel
	local weekXP, questShare, rate = XP:Week(e, c.sessions, now)

	view.rate.big:SetText(rate and Hydre:FormatNumber(rate) or "-")
	view.rate.sub:SetText(rate and L.PROG_XP_RATE_SUB or L.PROG_XP_RATE_NONE)
	local left = (c.xpMax or 0) - (c.xp or 0)
	view.next.label:SetText(T:SmallCaps(L.PROG_XP_NEXT:format((c.level or 0) + 1)))
	local eta = (not maxed) and XP:TimeToLevel(c, rate)
	view.next.big:SetText(maxed and "-" or (eta and L.PROG_XP_ETA:format(Hydre:FormatDuration(eta)) or "?"))
	view.next.sub:SetText(maxed and L.PROG_XP_MAXED or L.PROG_XP_LEFT:format(Hydre:FormatNumber(left)))
	local sxp = e and e.session and c.sessions and c.sessions[#c.sessions] and e.session.s == c.sessions[#c.sessions].s
		and e.session.xp or 0
	view.session.big:SetText("+" .. Hydre:FormatNumber(sxp))
	view.session.big:SetTextColor(T:RGB(sxp > 0 and "gain" or "text2"))
	view.session.sub:SetText(L.PROG_XP_SESSION_SUB:format(Hydre:FormatDuration(XP:SessionLength(c.sessions, now, online))))
	local rested = (not maxed) and c.rested or 0
	view.rest.big:SetText(Hydre:FormatNumber(rested))
	view.rest.sub:SetText(rested > 0 and L.PROG_XP_REST_SUB or L.PROG_XP_REST_NONE)
	view.rest.sub:SetTextColor(T:RGB(rested > 0 and "accent" or "text2"))

	-- barre du niveau
	local W = view:GetWidth() or 870
	local frac = (c.xpMax and c.xpMax > 0) and math.min(1, (c.xp or 0) / c.xpMax) or 0
	local rfrac = (c.xpMax and c.xpMax > 0) and math.min(1 - frac, rested / c.xpMax) or 0
	if maxed then frac, rfrac = 1, 0 end
	view.done:SetVertexColor(1, 1, 1)
	view.done:SetColorTexture(T:RGB(c.class or "text"))
	view.done:SetWidth(math.max(0.5, W * frac))
	view.rested:SetWidth(math.max(0.5, W * rfrac))
	view.rested:SetShown(rfrac > 0)

	-- XP par jour
	local days = XP:Days(e, c.sessions, now, DAYS)
	local top = 1
	for _, d in ipairs(days) do top = math.max(top, d.xp) end
	local bw = CHART_W / DAYS
	local H = CHART_B - CHART_T
	for i, d in ipairs(days) do
		local b = view.bars[i]
		b.data = d
		b:ClearAllPoints()
		b:SetPoint("BOTTOMLEFT", view, "TOPLEFT", (i - 1) * bw + 3, -CHART_B)
		b:SetSize(bw - 6, H)
		b.fill:Show()
		local h = d.xp > 0 and math.max(2, H * d.xp / top) or 0
		b.fill:SetHeight(math.max(0.5, h))
		-- couleur de la classe du perso qui a gagné l'XP ; aujourd'hui plein, les jours d'avant un peu estompés
		local cr, cg, cb = T:RGB(c.class or "text")
		b.fill:SetColorTexture(cr, cg, cb, i == #days and 1 or 0.7)
		b.fill:SetShown(h > 0)
		b.dot:ClearAllPoints()
		b.dot:SetPoint("BOTTOM", b, "BOTTOM", 0, h + 8)
		b.dot:SetShown(d.level ~= nil)
		b.lvl:SetText(d.level or "")
		b.lvl:SetShown(d.level ~= nil)
	end
	local marks = { { 1, "TOPLEFT" }, { math.ceil(DAYS / 2), "TOP" }, { DAYS, "TOPRIGHT" } }
	for k, mk in ipairs(marks) do
		local i, anchor = mk[1], mk[2]
		local fs = view.dates[k]
		fs:SetText(i == DAYS and L.TREASURE_TODAY or date(L.DATE_SHORT, days[i].t))
		fs:ClearAllPoints()
		local x = anchor == "TOPLEFT" and 0 or (anchor == "TOPRIGHT" and CHART_W or (i - 0.5) * bw)
		fs:SetPoint(anchor, view, "TOPLEFT", x, -(CHART_B + 8))
	end

	-- d'où vient l'XP (7 jours)
	local q = math.floor(questShare * 100 + 0.5)
	view.oquest:SetWidth(math.max(0.5, CHART_W * questShare))
	view.oquest:SetShown(questShare > 0)
	if weekXP > 0 then
		view.oq:SetText(L.PROG_XP_QUESTS:format(q))
		view.oo:SetText(L.PROG_XP_OTHER:format(100 - q))
	else -- rien relevé : pas de pourcentages trompeurs
		view.oq:SetText("")
		view.oo:SetText(L.PROG_XP_ORIGIN_NONE)
	end

	-- niveaux (le plus récent en haut)
	local levels = e and e.levels or {}
	local sum, n = 0, 0
	for _, l in ipairs(levels) do
		if l.played then sum, n = sum + l.played, n + 1 end
	end
	local shown = 0
	for i, r in ipairs(view.rows) do
		local l = levels[#levels - i + 1]
		r.level:SetShown(l ~= nil)
		r.day:SetShown(l ~= nil)
		r.played:SetShown(l ~= nil)
		r.line:SetShown(l ~= nil)
		if l then
			shown = i
			r.level:SetText(L.PROG_LEVEL:format(l.level))
			r.day:SetText(date(L.DATE_SHORT, l.at))
			r.played:SetText(l.played and Hydre:FormatDuration(l.played) or "?")
			r.played:SetTextColor(T:RGB(l.played and "text" or "text3"))
		end
	end
	local y = ROW0 + shown * ROW_H + 6
	view.none:SetShown(shown == 0)
	view.none:ClearAllPoints()
	view.none:SetPoint("TOPLEFT", RX, -ROW0)
	if shown == 0 then y = ROW0 + 22 end
	view.before:Show()
	view.avg:SetShown(n > 0)
	view.avg:SetText(n > 0 and L.PROG_XP_AVG:format(Hydre:FormatDuration(math.floor(sum / n))) or "")
	view.avg:ClearAllPoints()
	view.avg:SetPoint("TOPLEFT", RX, -y)
	view.before:ClearAllPoints()
	view.before:SetPoint("TOPLEFT", RX, -(y + (n > 0 and 18 or 0)))
end

---------------------------------------------------------------------------
-- Tout le compte (docs/maquette-progression-xp-compte.png)
---------------------------------------------------------------------------
function UI:RefreshAccount()
	if not (view and view:IsVisible()) then return end
	showStats(true)
	local now = time()
	local chars = Hydre.db.chars
	local days, week = XP:Account(module.db, chars, now, DAYS)

	view.rate.label:SetText(T:SmallCaps(L.PROG_XP_RATE))
	view.rate.big:SetText(week.rate and Hydre:FormatNumber(week.rate) or "-")
	view.rate.sub:SetText(week.rate and L.PROG_XP_ACC_RATE_SUB or L.PROG_XP_RATE_NONE)
	view.next.label:SetText(T:SmallCaps(L.PROG_XP_ACC_WEEK))
	view.next.big:SetText(Hydre:FormatNumber(week.xp))
	view.next.sub:SetText(L.PROG_XP_ACC_WEEK_SUB:format(week.chars))
	view.session.label:SetText(T:SmallCaps(L.PROG_XP_ACC_LEVELS))
	view.session.big:SetText(week.levels)
	view.session.big:SetTextColor(T:RGB("text"))
	view.session.sub:SetText(L.PROG_XP_ACC_LEVELS_SUB)
	-- repos plein (150 % d'un niveau), sans estimer le repos gagné depuis la dernière connexion
	local full, total = 0, 0
	for _, ch in pairs(chars) do
		if not (ch.level and ch.maxLevel and ch.level >= ch.maxLevel) then
			total = total + 1
			if ch.rested and ch.xpMax and ch.xpMax > 0 and ch.rested >= ch.xpMax * 1.5 - 1 then full = full + 1 end
		end
	end
	view.rest.label:SetText(T:SmallCaps(L.STAT_REST))
	view.rest.big:SetText(("%d / %d"):format(full, total))
	view.rest.sub:SetText(L.PROG_XP_ACC_REST_SUB)
	view.rest.sub:SetTextColor(T:RGB("accent"))

	-- XP par jour : un morceau par perso, à la couleur de sa classe
	local top = 1
	for _, d in ipairs(days) do top = math.max(top, d.xp) end
	local bw = CHART_W / DAYS
	local H = CHART_B - CHART_T
	for i, d in ipairs(days) do
		local b = view.bars[i]
		b.data = d
		b:ClearAllPoints()
		b:SetPoint("BOTTOMLEFT", view, "TOPLEFT", (i - 1) * bw + 3, -CHART_B)
		b:SetSize(bw - 6, H)
		b.fill:Hide()
		b.dot:Hide()
		b.lvl:Hide()
		local y = 0
		for k, p in ipairs(d.parts) do
			local seg = b.segs[k]
			if not seg then
				seg = b:CreateTexture(nil, "ARTWORK")
				b.segs[k] = seg
			end
			local h = math.max(1, H * p.xp / top)
			seg:ClearAllPoints()
			seg:SetPoint("BOTTOMLEFT", 0, y)
			seg:SetPoint("BOTTOMRIGHT", 0, y)
			seg:SetHeight(h - (k < #d.parts and 1 or 0)) -- fin trait sombre entre deux persos
			seg:SetColorTexture(T:RGB(p.c.class or "text"))
			seg:Show()
			y = y + h
		end
		for k = #d.parts + 1, #b.segs do b.segs[k]:Hide() end
	end
	local marks = { { 1, "TOPLEFT" }, { math.ceil(DAYS / 2), "TOP" }, { DAYS, "TOPRIGHT" } }
	for k, mk in ipairs(marks) do
		local i, anchor = mk[1], mk[2]
		local fs = view.dates[k]
		fs:SetText(i == DAYS and L.TREASURE_TODAY or date(L.DATE_SHORT, days[i].t))
		fs:ClearAllPoints()
		local x = anchor == "TOPLEFT" and 0 or (anchor == "TOPRIGHT" and CHART_W or (i - 0.5) * bw)
		fs:SetPoint(anchor, view, "TOPLEFT", x, -(CHART_B + 8))
	end

	-- d'où vient l'XP (compte, 7 jours)
	local share = week.xp > 0 and math.min(1, week.quest / week.xp) or 0
	local q = math.floor(share * 100 + 0.5)
	view.oquest:SetWidth(math.max(0.5, CHART_W * share))
	view.oquest:SetShown(share > 0)
	if week.xp > 0 then
		view.oq:SetText(L.PROG_XP_QUESTS:format(q))
		view.oo:SetText(L.PROG_XP_OTHER:format(100 - q))
	else
		view.oq:SetText("")
		view.oo:SetText(L.PROG_XP_ORIGIN_NONE)
	end

	-- niveaux gagnés sur le compte
	local levels = XP:AccountLevels(module.db, chars)
	local shown = 0
	for i, r in ipairs(view.rows) do
		local l = levels[i]
		for _, fs in ipairs({ r.name, r.level, r.day, r.played, r.line }) do fs:SetShown(l ~= nil) end
		if l then
			shown = i
			r.name:SetText(Hydre.Data:DisplayName(l.c))
			r.name:SetTextColor(T:RGB(l.c.class or "text"))
			r.level:SetText(L.PROG_LEVEL:format(l.level))
			r.day:SetText(date(L.DATE_SHORT, l.at))
			r.played:SetText(l.played and Hydre:FormatDuration(l.played) or "?")
			r.played:SetTextColor(T:RGB(l.played and "text" or "text3"))
		end
	end
	view.none:SetShown(shown == 0)
	view.none:ClearAllPoints()
	view.none:SetPoint("TOPLEFT", RX, -ROW0)
	view.avg:Hide()
	view.before:Hide()
end
