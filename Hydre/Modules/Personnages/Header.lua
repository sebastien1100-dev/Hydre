-- Hydre, module Personnages : bandeau du haut (fourni vide par le noyau). docs/maquette-personnages.png
-- À gauche le perso en jeu ; à droite trois repères : trésor sur 7 jours, temps de jeu de la semaine, repos plein.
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
	Widgets:SetTooltip(f, label, tip, "ANCHOR_BOTTOM")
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

	box.gold = stat(box, STAT_X[1], L.STAT_GOLD, L.STAT_GOLD_TIP)
	box.gold.coin = box.gold:CreateTexture(nil, "OVERLAY")
	box.gold.coin:SetTexture(T.tex.coin)
	box.gold.coin:SetSize(12, 12) -- vraie pièce, centrée sur le chiffre
	box.gold.coin:SetPoint("LEFT", box.gold.big, "RIGHT", 7, 1)
	box.gold.coin:SetVertexColor(T:RGB("gold"))
	box.gold.spark = sparkline(box.gold)
	box.gold.spark:SetPoint("BOTTOMLEFT", box.gold.coin, "BOTTOMRIGHT", 12, -6)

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
		box.gold.sub:SetTextColor(T:RGB("text2"))
	else
		box.gold.sub:SetText(L.STAT_SAME)
		box.gold.sub:SetTextColor(T:RGB("text3"))
	end
	box.gold.spark:SetValues(series, delta < 0 and "text3" or "gain")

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
		box.rest.sub:SetText(L.STAT_REST_NEXT:format(nextC.name or Data:DisplayName(nextC), Hydre:FormatDuration(nextT)))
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
