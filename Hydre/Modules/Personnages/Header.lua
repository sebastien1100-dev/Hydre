-- Hydre, module Personnages : bandeau du haut (fourni vide par le noyau). docs/maquette-personnages.png
-- À gauche le perso en jeu ; à droite les repères : trésor sur 7 jours, composants du compte au prix de l'hôtel des
-- ventes (avec Auctionator, 0.7.156), temps de jeu de la semaine, repos plein.
-- (Le quatrième, « Chaque jour », viendra avec le module des journalières.)
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local time = _G.time

local P = Hydre.Personnages
local Calc = P.Calc

local Header = {}
P.Header = Header

local STAT_X = { 431, 601, 751 } -- début de chaque repère dans le bandeau (maquette / 2)
local STAT_X4 = { 371, 521, 631, 771 } -- avec le repère « Composants » (docs/maquette-bandeau-composants.png, A)
local COMP_EVERY = 30 -- secondes entre deux calculs de la valeur des composants
local SPARK_W, SPARK_H = 54, 13

local box -- cadre du module, posé dans le bandeau du noyau

-- Repère : étiquette, grand chiffre, ligne du dessous, infobulle en clair.
local function stat(parent, x, label, tip)
	local f = CreateFrame("Frame", nil, parent)
	f:SetPoint("TOPLEFT", x, -24)
	f:SetSize(150, 60)
	f.label = Widgets:Label(f, label)
	f.label:SetPoint("TOPLEFT", 0, 0)
	f.big = Widgets:Text(f, "bigStrong", "text") -- grands chiffres du bandeau en gras (demande du joueur, 0.3.18)
	f.big:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -5)
	f.sub = Widgets:Text(f, "small", "text2")
	f.sub:SetPoint("TOPLEFT", f.big, "BOTTOMLEFT", 0, -3)
	f:EnableMouse(true)
	if tip then Widgets:SetTooltip(f, label, tip, "ANCHOR_BOTTOM") end
	return f
end

-- Petite courbe (traits fins) ; ignorée si le jeu ne sait pas tracer de traits.
local function sparkline(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(SPARK_W, SPARK_H)
	f.segs = {}
	function f:SetValues(values, color)
		for _, s in ipairs(self.segs) do s:Hide() end
		if not self.CreateLine or #values < 2 then return end
		local lo, hi = math.huge, -math.huge
		for _, v in ipairs(values) do lo, hi = math.min(lo, v), math.max(hi, v) end
		local span = (hi - lo > 0) and (hi - lo) or 1
		local function pt(i)
			local x = (i - 1) / (#values - 1) * SPARK_W
			local y = (hi - lo > 0) and ((values[i] - lo) / span * SPARK_H) or SPARK_H / 2
			return x, y
		end
		for i = 1, #values - 1 do
			local s = self.segs[i]
			if not s then
				s = self:CreateLine(nil, "ARTWORK")
				s:SetThickness(1)
				self.segs[i] = s
			end
			local x1, y1 = pt(i)
			local x2, y2 = pt(i + 1)
			s:SetStartPoint("BOTTOMLEFT", self, x1, y1)
			s:SetEndPoint("BOTTOMLEFT", self, x2, y2)
			s:SetColorTexture(T:RGB(color))
			s:Show()
		end
	end
	return f
end

local function place(f, x)
	f:ClearAllPoints()
	f:SetPoint("TOPLEFT", x, -24)
end

-- Objet d'artisanat (classe « Artisanat » du jeu, n° 7) ; retenu, la classe d'un objet ne change pas.
local classOf = {}
local function isComp(id)
	local cls = classOf[id]
	if cls == nil then
		local CI = _G.C_Item
		local ok, _, _, _, _, _, classID = pcall(CI and CI.GetItemInfoInstant, id)
		cls = ok and type(classID) == "number" and classID or false
		if cls then classOf[id] = cls end
	end
	return cls == 7
end

local function components(now)
	if not box.comp.data or now - (box.comp.at or 0) >= COMP_EVERY then
		box.comp.data = Calc:Components(Hydre.db.chars, isComp, function(id) return Hydre.AH:Price(id) end)
		box.comp.at = now
	end
	return box.comp.data
end

-- Infobulle du repère : les plus chers, par perso, objets sans prix, âge du relevé.
local function compDetail(d)
	local rows = {}
	for i = 1, math.min(4, #d.top) do
		local it = d.top[i]
		rows[#rows + 1] = { i == 1 and L.STAT_COMP_TOP or nil, Hydre.db.itemNames[it.id] or ("#" .. it.id),
			T:ItemColor(it.id), right = L.STAT_COMP_QTY:format(Hydre:FormatNumber(it.n), Calc:MoneyShort(it.value)),
			rightColor = "text" }
	end
	if #d.chars > 0 then rows[#rows + 1] = { false } end
	for i = 1, math.min(5, #d.chars) do
		local c = Hydre.db.chars[d.chars[i].key] or {}
		rows[#rows + 1] = { i == 1 and L.STAT_COMP_CHARS or nil, Data:DisplayName(c), c.class or "text",
			right = Calc:MoneyShort(d.chars[i].value), rightColor = "text" }
	end
	local foot = {}
	if d.noPrice > 0 then foot[#foot + 1] = L.STAT_COMP_NOPRICE:format(d.noPrice) end
	local age = d.top[1] and Hydre.AH:Age(d.top[1].id)
	if age then foot[#foot + 1] = age < 1 and L.STAT_COMP_AGE0 or L.STAT_COMP_AGE:format(age) end
	return {
		title = L.STAT_COMP_TITLE,
		subtitle = L.STAT_COMP_SUBTITLE,
		rows = rows,
		labelW = 110,
		footer = #foot > 0 and table.concat(foot, " · ") or nil,
		anchor = "BELOW",
	}
end

local function build()
	local header = Hydre.Window:GetHeader()
	box = CreateFrame("Frame", nil, header)
	box:SetAllPoints()

	box.icon = Widgets:ClassIcon(box, 54, true)
	box.icon:SetPoint("LEFT", 0, -3)
	box.ingame = Widgets:Label(box, L.CHARS_INGAME)
	box.ingame:SetPoint("TOPLEFT", 66, -26)
	box.name = Widgets:Text(box, "hero", "text")
	box.name:SetPoint("TOPLEFT", box.ingame, "BOTTOMLEFT", 0, -5)
	box.sub = Widgets:Text(box, "small", "text2")
	box.sub:SetPoint("TOPLEFT", box.name, "BOTTOMLEFT", 0, -4)
	for _, t in ipairs({ box.name, box.sub }) do t:SetWordWrap(false) end -- coupés avant le premier repère

	box.gold = stat(box, STAT_X[1], L.STAT_GOLD, L.STAT_GOLD_TIP)
	box.gold.coin = box.gold:CreateTexture(nil, "OVERLAY")
	box.gold.coin:SetTexture(T.tex.coin)
	box.gold.coin:SetSize(12, 12) -- vraie pièce, centrée sur le chiffre
	box.gold.coin:SetPoint("LEFT", box.gold.big, "RIGHT", 7, 1)
	box.gold.coin:SetVertexColor(T:RGB("gold"))
	box.gold.spark = sparkline(box.gold)
	box.gold.spark:SetPoint("BOTTOMLEFT", box.gold.coin, "BOTTOMRIGHT", 12, -6)

	-- composants du compte au prix d'Auctionator (0.7.156)
	box.comp = stat(box, STAT_X4[2], L.STAT_COMP, nil)
	box.comp.coin = box.comp:CreateTexture(nil, "OVERLAY")
	box.comp.coin:SetTexture(T.tex.coin)
	box.comp.coin:SetSize(12, 12)
	box.comp.coin:SetPoint("LEFT", box.comp.big, "RIGHT", 7, 1)
	box.comp.coin:SetVertexColor(T:RGB("gold"))
	box.comp:SetScript("OnEnter", function(self)
		Widgets:ShowDetail(self, compDetail(components(time())))
	end)
	box.comp:SetScript("OnLeave", function(self) Widgets:HideDetail(self) end)

	box.week = stat(box, STAT_X[2], L.STAT_WEEK, L.STAT_WEEK_TIP)
	box.rest = stat(box, STAT_X[3], L.STAT_REST, L.STAT_REST_TIP)
	-- repos plein : chiffre centré sous son étiquette (demande du joueur, 0.3.17)
	box.rest.big:ClearAllPoints()
	box.rest.big:SetPoint("TOP", box.rest.label, "BOTTOM", 0, -5)
end

function Header:Refresh()
	if not box then
		if not Hydre.Window.frame then return end -- fenêtre jamais ouverte : construit à la première ouverture
		build()
	end
	box:Show()
	local now = time()
	local chars = Hydre.db.chars
	local key = Data:Key()
	local c = Data:Current()

	-- repères : un de plus avec Auctionator (composants du compte)
	local withComp = Hydre.AH and Hydre.AH:Available() or false
	local xs = withComp and STAT_X4 or { STAT_X[1], nil, STAT_X[2], STAT_X[3] }
	place(box.gold, xs[1])
	place(box.week, xs[3])
	place(box.rest, xs[4])
	box.comp:SetShown(withComp)
	if withComp then
		place(box.comp, xs[2])
		local d = components(now)
		box.comp.big:SetText(Hydre:FormatNumber(math.floor(d.total / 10000)))
		box.comp.sub:SetText(L.STAT_COMP_SUB:format(Hydre:FormatNumber(d.count)))
	end
	for _, t in ipairs({ box.name, box.sub }) do t:SetWidth(xs[1] - 66 - 14) end

	-- perso en jeu
	if c then
		box.icon:SetClass(c.class)
		box.name:SetText(Data:DisplayName(c))
		box.name:SetTextColor(T:RGB(c.class or "text"))
		local sub = L.CHARS_SUB:format(c.level or 0, Calc:Zone(c))
		if c.lastLogin then sub = sub .. " · " .. L.CHARS_SINCE:format(Hydre:FormatDuration(now - c.lastLogin)) end
		box.sub:SetText(sub)
	end

	-- trésor sur 7 jours
	local series, delta = Calc:MoneySeries(chars, now, 7)
	box.gold.big:SetText(Hydre:FormatNumber(math.floor(Data:AccountMoney() / 10000)))
	if delta > 0 then
		box.gold.sub:SetText("+" .. Calc:MoneyShort(delta))
		box.gold.sub:SetTextColor(T:RGB("gain"))
	elseif delta < 0 then
		box.gold.sub:SetText("-" .. Calc:MoneyShort(delta))
		box.gold.sub:SetTextColor(T:RGB("loss"))
	else
		box.gold.sub:SetText(L.STAT_SAME)
		box.gold.sub:SetTextColor(T:RGB("text3"))
	end
	box.gold.spark:SetValues(series, delta < 0 and "loss" or "gain")

	-- temps de jeu de la semaine
	local played, n = Calc:WeekPlayed(chars, now)
	box.week.big:SetText(Hydre:FormatDuration(played))
	box.week.sub:SetText(L.STAT_WEEK_SUB:format(n))

	-- repos plein
	local full, total, nextC, nextT = Calc:RestSummary(chars, now, key)
	box.rest:SetShown(total > 0)
	box.rest.big:SetText(("%d / %d"):format(full, total))
	-- la ligne du dessous reste alignée à gauche, sous le chiffre centré
	box.rest.sub:ClearAllPoints()
	box.rest.sub:SetPoint("TOPLEFT", box.rest.label, "BOTTOMLEFT", 0, -(8 + box.rest.big:GetStringHeight()))
	if nextC then
		box.rest.sub:SetText(L.STAT_REST_NEXT:format(Data:ShortName(nextC), Hydre:FormatDuration(nextT)))
	elseif full == total then
		box.rest.sub:SetText(L.STAT_REST_ALL)
	else
		box.rest.sub:SetText("")
	end
	box.rest.sub:SetTextColor(T:RGB("accent"))
end

function Header:Hide()
	if box then box:Hide() end
end
