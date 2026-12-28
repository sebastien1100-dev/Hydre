-- Hydre, module Personnages (étape 2) : rubrique « Personnages » (liste des persos du compte) et bandeau du haut.
-- Maquette validée : docs/maquette-personnages.png. Ne lit que les données du noyau (Core/Data*.lua).
-- 2.1 : liste, infobulle détaillée, oublier un perso, bandeau. 2.2 : rubrique Trésor (Treasure.lua).
-- 2.3 : rubrique Inventaire (Inventory.lua).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local time = _G.time

local P = Hydre.Personnages
local Calc = P.Calc
local Header = P.Header
local Treasure = P.Treasure
local Inventory = P.Inventory

local ROW_H = 53
local LIST_TOP = 40          -- trait sous l'en-tête des colonnes
local COL_NAME = 42          -- colonnes (maquette / 2, depuis le bord gauche du contenu)
local COL_BAR, BAR_W = 326, 120
local COL_PCT = 456
local COL_PROF, PROF_W = 500, 176
local COL_REPAIR = 752       -- bord droit du titre Réparations (0.7.144, maquette-reparations.png, A)
local repairX = COL_REPAIR - 45 -- milieu de ce titre (mesuré à la construction) : coût et % centrés dessous
local COL_REST = 812         -- bord droit de la colonne Repos ; l'or est aligné sur le bord droit du contenu
local POPUP = "HYDRE_FORGET_CHAR"

local module
local page

---------------------------------------------------------------------------
-- Infobulle détaillée d'un perso
---------------------------------------------------------------------------
local function restText(pct, full)
	return full and L.CHARS_REST_FULL or L.PERCENT:format(pct)
end

-- Couleur d'après l'objet le plus abîmé : sous 25 % rouge, sous 50 % or.
local function wornColor(pct)
	return pct < 25 and "loss" or (pct < 50 and "gold" or "text3")
end

-- Perso du compte dont l'objet porté est le plus abîmé, ou nil : signalé seulement s'il y a au moins deux persos
-- avec quelque chose à réparer (seul, il serait toujours « le plus abîmé »).
local function mostWorn(chars)
	local best, bestPct, n = nil, nil, 0
	for key, c in pairs(chars) do
		local r = c.repair
		if r and (r.cost or 0) > 0 and r.worst then
			n = n + 1
			if not bestPct or r.worst < bestPct then best, bestPct = key, r.worst end
		end
	end
	return n >= 2 and best or nil
end

local function detailFor(key, c, now)
	local live = key == Data:Key()
	local rows = {}
	local function add(label, value, color) rows[#rows + 1] = { label, value, color } end

	add(L.CHARS_TIP_GOLD, Hydre:FormatMoney(c.money))
	if c.played then
		add(L.CHARS_TIP_PLAYED, Hydre:FormatDuration(c.played))
	else
		add(L.CHARS_TIP_PLAYED, L.CHARS_TIP_PLAYED_UNKNOWN, "text3")
	end
	if Calc:IsMaxLevel(c) then
		add(L.CHARS_TIP_LEVEL, L.CHARS_TIP_LEVEL_MAX:format(c.level or 0))
	else
		local pct, full = Calc:RestPct(c, now, live)
		add(L.CHARS_TIP_LEVEL, L.CHARS_TIP_LEVEL_VALUE:format(c.level or 0, math.floor(Calc:XPFrac(c) * 100),
			restText(pct, full)))
	end
	local s = c.slots or {}
	if s.bags then
		add(L.CHARS_TIP_BAGS, L.CHARS_TIP_FREE:format(s.bags.free, s.bags.total))
	else
		add(L.CHARS_TIP_BAGS, L.CHARS_TIP_UNSEEN, "text3")
	end
	if s.bank then
		add(L.CHARS_TIP_BANK, L.CHARS_TIP_FREE:format(s.bank.free, s.bank.total))
	else
		add(L.CHARS_TIP_BANK, L.CHARS_TIP_UNSEEN, "text3")
	end
	local m = c.mail
	if not m then
		add(L.CHARS_TIP_MAIL, L.CHARS_TIP_UNSEEN, "text3")
	elseif (m.letters or 0) == 0 then
		add(L.CHARS_TIP_MAIL, L.CHARS_TIP_MAIL_EMPTY)
	else
		local text = L.CHARS_TIP_LETTERS:format(m.letters)
		if m.money and m.money > 0 then text = text .. " · " .. Hydre:FormatMoney(m.money) end
		if m.expires then
			local left = m.expires - now
			text = text .. " · " .. (left > 0 and L.MAIL_EXPIRES:format(Hydre:FormatDuration(left)) or L.MAIL_EXPIRED)
		end
		add(L.CHARS_TIP_MAIL, text)
	end
	local rep = c.repair
	if not rep then
		add(L.CHARS_TIP_REPAIR, L.CHARS_TIP_UNSEEN, "text3")
	elseif (rep.cost or 0) == 0 then
		add(L.CHARS_TIP_REPAIR, L.CHARS_REPAIR_NONE, "text3")
	else
		local text = Hydre:FormatMoney(rep.cost)
		if rep.worstName then text = text .. " · " .. L.CHARS_TIP_REPAIR_WORST:format(rep.worstName, rep.worst) end
		add(L.CHARS_TIP_REPAIR, text)
	end

	rows[#rows + 1] = { false }
	local profs = Calc:Professions(c, false)
	if #profs == 0 then
		add(L.CHARS_TIP_PROF, L.CHARS_NO_PROF, "text3")
	else
		for i, name in ipairs(profs) do
			local p = c.professions[name]
			add(i == 1 and L.CHARS_TIP_PROF or nil, L.PROF_LEVEL:format(name, p.rank or 0, p.max or 0))
		end
	end

	local where = Calc:Zone(c)
	local when = live and L.CHARS_INGAME:lower()
		or (c.lastSeen and L.DATA_SEEN:format(Hydre:FormatDuration(now - c.lastSeen)))
	return {
		title = Data:DisplayName(c),
		titleColor = c.class or "text",
		subtitle = Data:ClassName(c) .. " · " .. where .. (when and (" · " .. when) or ""),
		rows = rows,
		footer = (not live) and L.CHARS_TIP_FORGET or nil,
		anchor = "BELOW",
		x = COL_BAR,
	}
end

---------------------------------------------------------------------------
-- Oublier un perso (clic droit, avec confirmation)
---------------------------------------------------------------------------
local function askForget(key, c)
	if key == Data:Key() then return end -- jamais le perso en jeu
	local dialogs = _G.StaticPopupDialogs
	if not (dialogs and _G.StaticPopup_Show) then return end
	if not dialogs[POPUP] then
		dialogs[POPUP] = {
			text = L.CHARS_FORGET_CONFIRM,
			button1 = _G.YES or "Oui",
			button2 = _G.NO or "Non",
			OnAccept = function(_, data)
				if data and Data:Forget(data.key) then Hydre:Print(L.CHARS_FORGOTTEN, data.name) end
			end,
			timeout = 0,
			whileDead = true,
			hideOnEscape = true,
			preferredIndex = 3,
		}
	end
	local name = Data:DisplayName(c)
	_G.StaticPopup_Show(POPUP, T:Wrap(name, c.class or "text"), nil, { key = key, name = name })
end

---------------------------------------------------------------------------
-- Lignes
---------------------------------------------------------------------------
local function makeRow(parent)
	local r = CreateFrame("Button", nil, parent)
	r:SetHeight(ROW_H)
	r:RegisterForClicks("RightButtonUp")

	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -9, 0)
	r.hover:SetPoint("BOTTOMRIGHT", 9, 1)
	r.hover:SetColorTexture(T:Hollow())
	r.hover:SetAlpha(0)

	r.icon = Widgets:ClassIcon(r, 30)
	-- calée sur un pixel entier : centrée dans une ligne de 53, elle tombait sur un demi-pixel et le bas du liseré
	-- disparaissait
	r.icon:SetPoint("TOPLEFT", 0, -math.floor((ROW_H - 30) / 2))
	r.name = Widgets:Text(r, "name", "text")
	r.name:SetPoint("TOPLEFT", COL_NAME, -10)
	r.tag = Widgets:Label(r, L.CHARS_INGAME)
	r.tag:SetPoint("LEFT", r.name, "RIGHT", 9, 0)
	r.worn = Widgets:Label(r, L.CHARS_REPAIR_WORST, "loss") -- perso le plus abîmé du compte (0.7.144)
	r.sub = Widgets:Text(r, "small", "text2")
	r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4)
	r.sub:SetWidth(COL_BAR - COL_NAME - 12)

	r.bar = Widgets:Bar(r, BAR_W, 2)
	r.bar:SetPoint("LEFT", COL_BAR, 0)
	r.pct = Widgets:Text(r, "small", "text3")
	r.pct:SetPoint("LEFT", COL_PCT, 0)
	r.up = Widgets:Text(r, "label", "rested") -- le repos fait passer le niveau : sous la barre, en bleu (0.7.164)
	r.up:SetPoint("TOPLEFT", r.bar, "BOTTOMLEFT", 0, -4)

	-- deux métiers principaux, un par ligne (les secondaires sont dans l'infobulle)
	r.prof = Widgets:Text(r, "text", "text2")
	r.prof:SetWidth(PROF_W)
	r.prof:SetJustifyH("LEFT")
	r.prof2 = Widgets:Text(r, "text", "text2")
	r.prof2:SetPoint("TOPLEFT", r, "LEFT", COL_PROF, -2)
	r.prof2:SetWidth(PROF_W)
	r.prof2:SetJustifyH("LEFT")

	-- Réparations : coût en pièces, et dessous la durabilité de l'objet le plus abîmé, centrés sous le titre
	r.repair = Widgets:Coins(r, "small")
	-- le montant garde un blanc après sa dernière pièce : décalé de sa moitié pour être bien centré
	r.repair:SetPoint("TOP", r, "TOPLEFT", repairX + math.floor(T:Size("small") * 0.3 + 0.5), -13)
	r.repairPct = Widgets:Text(r, "small", "text3")
	r.repairPct:SetPoint("TOP", r, "TOPLEFT", repairX, -30)
	r.repairPct:SetJustifyH("CENTER")
	r.repairNone = Widgets:Text(r, "small", "text3")
	r.repairNone:SetPoint("CENTER", r, "LEFT", repairX, 0)
	r.repairNone:SetJustifyH("CENTER")

	r.rest = Widgets:Text(r, "text", "text2")
	r.rest:SetPoint("RIGHT", r, "LEFT", COL_REST, 0)
	r.rest:SetJustifyH("RIGHT")

	r.money = Widgets:Money(r, "name")
	r.money:SetPoint("RIGHT", 0, 0)

	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")

	r:SetScript("OnEnter", function(self)
		self.hover:SetAlpha(0.6)
		local c = Hydre.db.chars[self.key]
		if c then Widgets:ShowDetail(self, detailFor(self.key, c, time())) end
	end)
	r:SetScript("OnLeave", function(self)
		self.hover:SetAlpha(0)
		Widgets:HideDetail(self)
	end)
	r:SetScript("OnClick", function(self, button)
		local c = Hydre.db.chars[self.key]
		if button == "RightButton" and c then askForget(self.key, c) end
	end)
	return r
end

local function fillRepair(r, c, worstKey)
	local rep = c.repair
	local cost = rep and rep.cost or 0
	local worst = cost > 0 and r.key == worstKey
	r.worn:SetShown(worst)
	if worst then
		r.worn:ClearAllPoints()
		r.worn:SetPoint("LEFT", r.tag:IsShown() and r.tag or r.name, "RIGHT", 9, 0)
	end
	r.repair:SetShown(cost > 0)
	r.repairPct:SetShown(cost > 0)
	r.repairNone:SetShown(cost == 0)
	if cost == 0 then
		r.repairNone:SetText(rep and L.CHARS_REPAIR_NONE or "-")
		return
	end
	r.repair:SetAmount(cost, false, "text")
	local pct = rep.worst or 100
	r.repairPct:SetText(L.PERCENT:format(pct))
	r.repairPct:SetTextColor(T:RGB(wornColor(pct)))
end

local function fillRow(r, key, c, now, current, worstKey)
	local live = key == current
	r.key = key
	r.icon:SetClass(c.class)
	r.name:SetText(Data:DisplayName(c))
	r.name:SetTextColor(T:RGB(c.class or "text"))
	r.tag:SetShown(live)
	local sub = L.CHARS_SUB:format(c.level or 0, Calc:Zone(c))
	if not live and c.lastSeen then sub = sub .. " · " .. L.CHARS_AGO:format(Hydre:FormatDuration(now - c.lastSeen)) end
	r.sub:SetText(sub)

	local maxed = Calc:IsMaxLevel(c)
	local frac = Calc:XPFrac(c)
	r.bar:SetValue(frac, c.class or "text")
	r.pct:SetText(maxed and L.CHARS_MAX or L.PERCENT:format(math.floor(frac * 100)))
	-- XP du repos (turquoise) dans la barre, et « +1 niv. » quand le repos couvre la fin du niveau
	local rested = maxed and 0 or Calc:Rested(c, now, live)
	r.bar:SetExtra((c.xpMax and c.xpMax > 0) and rested / c.xpMax or 0, "rested", true) -- repos : bleu hachuré (0.7.163)
	local covers = not maxed and c.xpMax and c.xpMax > 0 and (c.xp or 0) + rested >= c.xpMax
	r.up:SetText(covers and L.CHARS_REST_LEVEL or "")

	local profs = Calc:Professions(c, true)
	if #profs > 0 then
		local parts = {}
		for i = 1, math.min(2, #profs) do
			parts[i] = profs[i] .. " " .. (c.professions[profs[i]].rank or 0)
		end
		r.prof:SetText(parts[1])
		r.prof:SetTextColor(T:RGB("text2"))
		r.prof2:SetText(parts[2] or "")
		r.prof:ClearAllPoints()
		if parts[2] then
			r.prof:SetPoint("BOTTOMLEFT", r, "LEFT", COL_PROF, 2)
		else
			r.prof:SetPoint("LEFT", COL_PROF, 0)
		end
	else
		r.prof2:SetText("")
		r.prof:ClearAllPoints()
		r.prof:SetPoint("LEFT", COL_PROF, 0)
		r.prof:SetText(L.CHARS_NO_PROF)
		r.prof:SetTextColor(T:RGB("text3"))
	end

	if maxed then
		r.rest:SetText("-")
		r.rest:SetTextColor(T:RGB("text3"))
	else
		local pct, full = Calc:RestPct(c, now, live)
		r.rest:SetText(restText(pct, full))
		r.rest:SetTextColor(T:RGB(full and "rested" or "text2")) -- « plein » en bleu (0.7.164)
	end
	r.money:SetAmount(c.money)
	fillRepair(r, c, worstKey)
end

---------------------------------------------------------------------------
-- Écran
---------------------------------------------------------------------------
local function refreshList()
	if not (page and page:IsVisible()) then return end
	local now = time()
	local current = Data:Key()
	local list = Calc:Sorted(Hydre.db.chars, current)
	local worstKey = mostWorn(Hydre.db.chars)
	page.child:SetWidth(page.scroll:GetWidth())
	for _, r in ipairs(page.rows) do r:Hide() end
	for i, item in ipairs(list) do
		local r = page.rows[i]
		if not r then
			r = makeRow(page.child)
			page.rows[i] = r
		end
		r:ClearAllPoints()
		-- 9 de marge de chaque côté dans le défilement : place du fond de survol
		r:SetPoint("TOPLEFT", 9, -(i - 1) * ROW_H)
		r:SetPoint("TOPRIGHT", -9, -(i - 1) * ROW_H)
		fillRow(r, item.key, item.c, now, current, worstKey)
		r:Show()
		-- infobulle ouverte : remise à jour
		if r:IsMouseOver() then r:GetScript("OnEnter")(r) end
	end
	page.child:SetHeight(math.max(1, #list * ROW_H))
end

local function build(frame)
	page = frame
	frame.rows = {}
	local cols = {
		{ L.CHARS_COL_NAME, 0 }, { L.CHARS_COL_LEVEL, COL_BAR }, { L.CHARS_COL_PROF, COL_PROF },
	}
	for _, col in ipairs(cols) do
		local lab = Widgets:Label(frame, col[1])
		lab:SetPoint("TOPLEFT", col[2], -26)
	end
	local repair = Widgets:Label(frame, L.CHARS_COL_REPAIR)
	repair:SetPoint("TOPRIGHT", frame, "TOPLEFT", COL_REPAIR, -26)
	repairX = COL_REPAIR - math.floor(repair:GetStringWidth() / 2 + 0.5)
	local rest = Widgets:Label(frame, L.CHARS_COL_REST)
	rest:SetPoint("TOPRIGHT", frame, "TOPLEFT", COL_REST, -26)
	local gold = Widgets:Label(frame, L.CHARS_COL_GOLD)
	gold:SetPoint("TOPRIGHT", 0, -26)
	local line = Widgets:Line(frame, "line")
	line:SetPoint("TOPLEFT", 0, -LIST_TOP)
	line:SetPoint("TOPRIGHT", 0, -LIST_TOP)

	-- liste qui défile à la molette quand il y a plus de persos que de place
	local scroll = CreateFrame("ScrollFrame", nil, frame)
	scroll:SetPoint("TOPLEFT", -9, -(LIST_TOP + 1))
	scroll:SetPoint("BOTTOMRIGHT", 9, 16) -- pas de légende en bas : la liste prend la place
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(1, 1)
	scroll:SetScrollChild(child)
	scroll:SetScript("OnSizeChanged", function(_, w) child:SetWidth(w) end)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = self:GetVerticalScrollRange()
		self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * ROW_H)))
	end)
	frame.scroll, frame.child = scroll, child
end

---------------------------------------------------------------------------
-- Mise à jour (regroupée : plusieurs changements de données d'affilée ne redessinent qu'une fois)
---------------------------------------------------------------------------
local queued = false
local function refreshAll()
	if not (module and module.running) then return end
	local win = Hydre.Window.frame
	if not (win and win:IsShown()) then return end
	Header:Refresh()
	refreshList()
	Treasure:Refresh()
	Inventory:Refresh()
end

local function request()
	if queued then return end
	queued = true
	Hydre:After(0.2, function()
		queued = false
		refreshAll()
	end)
end

module = Hydre:RegisterModule({
	key = "personnages",
	name = L.MOD_CHARS,
	desc = L.MOD_CHARS_DESC,
	defaultOn = true,
	order = 10,
	defaults = {
		period = 30,   -- Trésor : période de la courbe (7, 30 ou 60 jours)
		place = "all", -- Inventaire : où chercher (all, bags, bank, worn, mail)
		-- rappels du compte, cloche du bandeau (0.7.177) : sortes, seuils, perso en jeu seul, ligne dans le chat
		remMail = true, remBags = true, remTalents = true, remRest = true, remProf = true,
		remMailDays = 3, remBagSlots = 4, remOnly = false, remChat = true,
	},
	pages = {
		{
			key = "personnages",
			label = L.PAGE_CHARS,
			tooltip = L.PAGE_CHARS_TIP,
			group = 1,
			order = 1,
			build = build,
			onShow = refreshList,
		},
		{
			key = "tresor",
			label = L.PAGE_TREASURE,
			tooltip = L.PAGE_TREASURE_TIP,
			group = 1,
			order = 2,
			build = function(frame) Treasure:Build(frame, module) end,
			onShow = function() Treasure:Refresh() end,
		},
		{
			key = "inventaire",
			label = L.PAGE_INVENTORY,
			tooltip = L.PAGE_INVENTORY_TIP,
			group = 1,
			order = 3,
			build = function(frame) Inventory:Build(frame, module) end,
			onShow = function() Inventory:Refresh() end,
		},
	},
	OnEnable = function(self)
		self:On("HYDRE_DATA_CHANGED", request)
		self:On("HYDRE_WINDOW_SHOWN", refreshAll)
		self:On("HYDRE_THEME_CHANGED", request)
		self:On("HYDRE_ITEMDEST_CHANGED", request) -- pastille « banque » / « HV » / « gardé » de l'Inventaire
		-- rappels dans le chat à l'arrivée en jeu (pas après un /reload), une fois les relevés faits
		self:On("PLAYER_ENTERING_WORLD", function(isLogin)
			if isLogin then Hydre:After(8, function() Header:Announce() end) end
		end)
		-- « depuis 42 min », « il y a 3 h », repos estimé : remis à jour chaque minute, fenêtre ouverte
		self.ticker = Hydre:Ticker(60, refreshAll)
		-- Inventaire : qualité d'un objet pas encore connue du jeu, arrivée plus tard
		local util = _G.C_EventUtils
		if not (util and util.IsEventValid) or util.IsEventValid("ITEM_DATA_LOAD_RESULT") then
			pcall(self.On, self, "ITEM_DATA_LOAD_RESULT", request)
		end
		refreshAll()
	end,
	OnDisable = function(self)
		if self.ticker then self.ticker:Cancel() end
		self.ticker = nil
		Header:Hide()
		local dialogs = _G.StaticPopupDialogs
		if dialogs then dialogs[POPUP] = nil end
	end,
})
