-- Hydre, module Personnages : calculs sans interface (ordre de la liste, repos estimé, or sur 7 jours, temps de
-- jeu de la semaine). Testés hors du jeu (tools/tests/run.lua). Ne lit que les fiches du noyau (Core/Data.lua).
local Hydre = _G.Hydre
local L = Hydre.L

local date = _G.date

local P = Hydre.Personnages or {}
Hydre.Personnages = P -- espace des fichiers du module (Calc, Header, Personnages)

local Calc = {}
P.Calc = Calc

-- Repos : jusqu'à 150 % d'un niveau ; 5 % d'un niveau toutes les 8 h dans une auberge ou une capitale,
-- quatre fois moins vite ailleurs.
local REST_CAP = 1.5
local REST_PER_SEC = 0.05 / (8 * 3600)
local REST_OUTSIDE = 0.25
local DAY = 86400

---------------------------------------------------------------------------
-- Liste
---------------------------------------------------------------------------
-- { { key, c } } : le perso en jeu en premier, puis par niveau, puis par nom.
function Calc:Sorted(chars, currentKey)
	local list = {}
	for key, c in pairs(chars) do list[#list + 1] = { key = key, c = c } end
	table.sort(list, function(a, b)
		if (a.key == currentKey) ~= (b.key == currentKey) then return a.key == currentKey end
		local la, lb = a.c.level or 0, b.c.level or 0
		if la ~= lb then return la > lb end
		return a.key < b.key
	end)
	return list
end

function Calc:IsMaxLevel(c)
	return (c.level and c.maxLevel and c.level >= c.maxLevel) and true or false
end

-- Part de l'XP du niveau en cours (0 à 1) ; 1 au niveau maximum.
function Calc:XPFrac(c)
	if self:IsMaxLevel(c) then return 1 end
	if not (c.xpMax and c.xpMax > 0) then return 0 end
	return math.max(0, math.min(1, (c.xp or 0) / c.xpMax))
end

-- Lieu sans la partie entre parenthèses : « Marche de l'Ouest (Westfall) » » « Marche de l'Ouest ».
function Calc:Zone(c)
	local zone = c.zone
	if not zone or zone == "" then return "?" end
	local short = zone:gsub("%s*%b()", ""):gsub("^%s+", ""):gsub("%s+$", "")
	return short ~= "" and short or zone
end

-- Métiers triés : principaux d'abord, puis par nom. primaryOnly : seulement les principaux.
function Calc:Professions(c, primaryOnly)
	local names = {}
	for name, p in pairs(c.professions or {}) do
		if p.primary or not primaryOnly then names[#names + 1] = name end
	end
	local list = c.professions
	table.sort(names, function(a, b)
		local pa, pb = list[a].primary and 0 or 1, list[b].primary and 0 or 1
		if pa ~= pb then return pa < pb end
		return a < b
	end)
	return names
end

---------------------------------------------------------------------------
-- Repos
---------------------------------------------------------------------------
local function restRate(c)
	return c.xpMax * REST_PER_SEC * (c.resting and 1 or REST_OUTSIDE)
end

-- XP reposée maintenant et son plafond. Le jeu ne la donne que pour le perso connecté (live) ; pour les autres,
-- elle est estimée depuis leur dernier passage (lastSeen) selon l'endroit où ils se sont déconnectés.
function Calc:Rested(c, now, live)
	if not (c.xpMax and c.xpMax > 0) then return 0, 0 end
	local cap = c.xpMax * REST_CAP
	local r = c.rested or 0
	if not live and c.lastSeen then
		r = r + math.max(0, now - c.lastSeen) * restRate(c)
	end
	return math.min(cap, r), cap
end

-- Repos en % d'un niveau (0 à 150), et s'il est plein.
function Calc:RestPct(c, now, live)
	local r, cap = self:Rested(c, now, live)
	if cap == 0 then return 0, false end
	return math.floor(r / c.xpMax * 100 + 0.5), r >= cap * 0.995
end

-- Secondes avant le repos plein ; 0 s'il l'est ; nil s'il ne se remplit pas (perso en jeu hors auberge, niveau max).
function Calc:TimeToFull(c, now, live)
	if self:IsMaxLevel(c) or not (c.xpMax and c.xpMax > 0) then return nil end
	local r, cap = self:Rested(c, now, live)
	if r >= cap * 0.995 then return 0 end
	if live and not c.resting then return nil end
	return (cap - r) / restRate(c)
end

-- Repère « Repos plein » : persos pleins, persos comptés (hors niveau max), prochain perso plein et dans combien.
function Calc:RestSummary(chars, now, currentKey)
	local full, total, nextC, nextT = 0, 0, nil, nil
	for key, c in pairs(chars) do
		if not self:IsMaxLevel(c) and c.xpMax and c.xpMax > 0 then
			total = total + 1
			local t = self:TimeToFull(c, now, key == currentKey)
			if t == 0 then
				full = full + 1
			elseif t and (not nextT or t < nextT) then
				nextC, nextT = c, t
			end
		end
	end
	return full, total, nextC, nextT
end

---------------------------------------------------------------------------
-- Or sur 7 jours
---------------------------------------------------------------------------
-- Or d'un perso à la fin d'un jour (« AAAA-MM-JJ ») : dernière valeur connue ce jour-là ou avant. Avant son premier
-- relevé, sa première valeur connue : un perso nouveau sur le compte ne compte pas comme un gain.
local function moneyAt(c, day)
	local log = c.moneyLog
	if not (log and next(log)) then return c.money or 0 end
	local bestKey, best, firstKey, first
	for k, v in pairs(log) do
		if k <= day and (not bestKey or k > bestKey) then bestKey, best = k, v end
		if not firstKey or k < firstKey then firstKey, first = k, v end
	end
	return best or first or 0
end

-- Or du compte jour par jour : days + 1 valeurs (il y a days jours » aujourd'hui), et l'écart sur la période.
function Calc:MoneySeries(chars, now, days)
	days = days or 7
	local series = {}
	for i = days, 0, -1 do
		local day = date("%Y-%m-%d", now - i * DAY)
		local total = 0
		for _, c in pairs(chars) do
			total = total + (i == 0 and (c.money or 0) or moneyAt(c, day))
		end
		series[#series + 1] = total
	end
	return series, series[#series] - series[1]
end

-- Gain ou perte d'un perso sur la période (or d'aujourd'hui moins celui d'il y a days jours).
function Calc:CharDelta(c, now, days)
	return (c.money or 0) - moneyAt(c, date("%Y-%m-%d", now - days * DAY))
end

-- Premier jour d'or relevé sur le compte (« AAAA-MM-JJ »), nil si aucun.
function Calc:FirstDay(chars)
	local first
	for _, c in pairs(chars) do
		for k in pairs(c.moneyLog or {}) do
			if not first or k < first then first = k end
		end
	end
	return first
end

-- Or joint aux lettres pas encore retirées : total, et nombre de persos concernés.
function Calc:MailMoney(chars)
	local total, n = 0, 0
	for _, c in pairs(chars) do
		local m = c.mail and c.mail.money or 0
		if m > 0 then
			total, n = total + m, n + 1
		end
	end
	return total, n
end

-- Persos triés du plus riche au plus pauvre : { { key, c } }.
function Calc:ByMoney(chars)
	local list = {}
	for key, c in pairs(chars) do list[#list + 1] = { key = key, c = c } end
	table.sort(list, function(a, b)
		local ma, mb = a.c.money or 0, b.c.money or 0
		if ma ~= mb then return ma > mb end
		return a.key < b.key
	end)
	return list
end

-- Bornes « rondes » de l'axe de la courbe, en pièces d'or : bas, haut (haut > bas).
function Calc:GoldRange(values)
	local lo, hi = math.huge, -math.huge
	for _, v in ipairs(values) do lo, hi = math.min(lo, v), math.max(hi, v) end
	if lo == math.huge then return 0, 1 end
	lo, hi = math.floor(lo / 10000), math.ceil(hi / 10000)
	if hi <= lo then hi = lo + 1 end
	return lo, hi
end

-- « 3 po 12 pa », « 45 pa 10 pc », « 8 pc » : les deux plus grosses pièces non nulles.
function Calc:MoneyShort(copper)
	copper = math.abs(math.floor(copper or 0))
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	if g > 0 then
		if s > 0 then return L.MONEY_SHORT_GS:format(Hydre:FormatNumber(g), s) end
		return L.MONEY_SHORT_G:format(Hydre:FormatNumber(g))
	end
	if s > 0 then
		if c > 0 then return L.MONEY_SHORT_SC:format(s, c) end
		return L.MONEY_SHORT_S:format(s)
	end
	return L.MONEY_SHORT_C:format(c)
end

---------------------------------------------------------------------------
-- Temps de jeu des 7 derniers jours (séances relevées par le noyau), et nombre de persos joués.
---------------------------------------------------------------------------
function Calc:WeekPlayed(chars, now)
	local from = now - 7 * DAY
	local total, n = 0, 0
	for _, c in pairs(chars) do
		local own = 0
		for _, s in ipairs(c.sessions or {}) do
			local a, b = math.max(s.s or 0, from), math.min(s.e or s.s or 0, now)
			if b > a then own = own + (b - a) end
		end
		if own > 0 then
			total, n = total + own, n + 1
		end
	end
	return total, n
end

---------------------------------------------------------------------------
-- Inventaire du compte (2.3) : objets dont le nom contient le texte (majuscules et accents ignorés ; plusieurs
-- objets séparés par « ; » : ceux qui contiennent l'un des textes ; ids : objets glissés dans le champ, cherchés par
-- leur numéro, en plus du texte), dans un
-- endroit (place = "bags", "bank", "worn", "mail") ou partout (place = nil ou "all").
-- Rend { { id, name, total, owners = { { key, c, total, by = { bags = n, ... } } } } }, par nom ;
-- les persos du plus pourvu au moins pourvu. Sans texte : tous les objets du compte.
---------------------------------------------------------------------------
local PLACES = { "bags", "bank", "worn", "mail" }

function Calc:Inventory(chars, names, text, place, ids)
	local plain = Hydre.Inventory.Plain
	local terms = {}
	for part in (text or ""):gmatch("[^;]+") do
		local t = plain(part:match("^%s*(.-)%s*$"))
		if t ~= "" then terms[#terms + 1] = t end
	end
	ids = ids or {}
	local anyId = next(ids) ~= nil
	local function match(name, id)
		if ids[id] then return true end
		if #terms == 0 then return not anyId end
		for _, t in ipairs(terms) do
			if name:find(t, 1, true) then return true end
		end
		return false
	end
	local items, plains = {}, {}
	local keys = {}
	for key in pairs(chars) do keys[#keys + 1] = key end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local c = chars[key]
		local inv = c.inv or {}
		for _, where in ipairs(PLACES) do
			if (place == nil or place == "all" or place == where) and inv[where] then
				for id, n in pairs(inv[where]) do
					if n > 0 then
						local item = items[id]
						if item == nil then
							local name = names[id] or ("#" .. id)
							plains[id] = plain(name)
							item = match(plains[id], id)
								and { id = id, name = name, total = 0, owners = {}, byKey = {} } or false
							items[id] = item
						end
						if item then
							local o = item.byKey[key]
							if not o then
								o = { key = key, c = c, total = 0, by = {} }
								item.byKey[key] = o
								item.owners[#item.owners + 1] = o
							end
							o.by[where] = (o.by[where] or 0) + n
							o.total = o.total + n
							item.total = item.total + n
						end
					end
				end
			end
		end
	end
	local list = {}
	for _, item in pairs(items) do
		if item then
			item.byKey = nil
			table.sort(item.owners, function(a, b)
				if a.total ~= b.total then return a.total > b.total end
				return a.key < b.key
			end)
			list[#list + 1] = item
		end
	end
	table.sort(list, function(a, b)
		local pa, pb = plains[a.id], plains[b.id]
		if pa ~= pb then return pa < pb end
		return a.id < b.id
	end)
	return list
end

---------------------------------------------------------------------------
-- Composants du compte (repère du bandeau, docs/maquette-bandeau-composants.png, A, 0.7.156) : objets d'artisanat
-- (isComp(id)) de tous les persos, sacs, banque et courrier, à leur prix (price(id), cuivre ou nil).
-- Rend { total, count (objets), noPrice (sortes d'objets sans prix), top = { { id, n, value } } (du plus cher),
-- chars = { { key, value } } (du plus riche) }.
---------------------------------------------------------------------------
function Calc:Components(chars, isComp, price)
	local out = { total = 0, count = 0, noPrice = 0, top = {}, chars = {} }
	local items, byChar, prices = {}, {}, {}
	for key, c in pairs(chars) do
		local inv = c.inv or {}
		for _, where in ipairs({ "bags", "bank", "mail" }) do
			for id, n in pairs(inv[where] or {}) do
				if n > 0 and isComp(id) then
					local it = items[id]
					if not it then
						prices[id] = price(id) or false
						it = { id = id, n = 0, value = 0 }
						items[id] = it
						if not prices[id] then out.noPrice = out.noPrice + 1 end
					end
					it.n = it.n + n
					out.count = out.count + n
					local p = prices[id]
					if p then
						it.value = it.value + p * n
						out.total = out.total + p * n
						byChar[key] = (byChar[key] or 0) + p * n
					end
				end
			end
		end
	end
	for _, it in pairs(items) do
		if it.value > 0 then out.top[#out.top + 1] = it end
	end
	table.sort(out.top, function(a, b)
		if a.value ~= b.value then return a.value > b.value end
		return a.id < b.id
	end)
	for key, v in pairs(byChar) do out.chars[#out.chars + 1] = { key = key, value = v } end
	table.sort(out.chars, function(a, b)
		if a.value ~= b.value then return a.value > b.value end
		return a.key < b.key
	end)
	return out
end

---------------------------------------------------------------------------
-- Rappels du compte (cloche du bandeau, docs/maquette-bandeau-rappels.png, B, 0.7.177)
---------------------------------------------------------------------------
Calc.REMIND_KINDS = { "mail", "bags", "talents", "rest", "prof" }
local REMIND_ORDER = {}
for i, k in ipairs(Calc.REMIND_KINDS) do REMIND_ORDER[k] = i end
local PROF_CAP = 300 -- au-dessous, un métier au bout de son palier peut monter chez le maître

-- o : réglages du module (o.mail, o.bags, o.talents, o.rest, o.prof : sortes cochées ; o.mailDays, o.bagSlots :
-- seuils ; o.onlyCurrent : seulement le perso en jeu).
-- Rend { { kind, key, c, urgent, left (courrier : secondes), letters, free (cases), points, prof, rank, max } },
-- les urgents d'abord, puis dans l'ordre des sortes, puis le plus pressé.
function Calc:Reminders(chars, now, currentKey, o)
	local out = {}
	local function add(r)
		out[#out + 1] = r
	end
	for key, c in pairs(chars) do
		if not o.onlyCurrent or key == currentKey then
			local m = c.mail
			if o.mail and m and m.expires and (m.letters or 0) > 0 then
				local left = m.expires - now
				if left > 0 and left < (o.mailDays or 3) * DAY then
					add({ kind = "mail", key = key, c = c, urgent = left < DAY, left = left, letters = m.letters, sort = left })
				end
			end
			local bags = c.slots and c.slots.bags
			if o.bags and bags and (bags.total or 0) > 0 and (bags.free or 0) < (o.bagSlots or 4) then
				add({ kind = "bags", key = key, c = c, urgent = (bags.free or 0) == 0, free = bags.free or 0,
					sort = bags.free or 0 })
			end
			if o.talents and (c.talentPoints or 0) > 0 then
				add({ kind = "talents", key = key, c = c, points = c.talentPoints, sort = -c.talentPoints })
			end
			if o.rest and self:TimeToFull(c, now, key == currentKey) == 0 then
				add({ kind = "rest", key = key, c = c, sort = 0 })
			end
			if o.prof then
				for name, p in pairs(c.professions or {}) do
					if (p.max or 0) > 0 and p.max < PROF_CAP and (p.rank or 0) >= p.max then
						add({ kind = "prof", key = key, c = c, prof = name, rank = p.rank, max = p.max, sort = -p.max })
					end
				end
			end
		end
	end
	table.sort(out, function(a, b)
		local ua, ub = a.urgent and true or false, b.urgent and true or false
		if ua ~= ub then return ua end
		if a.kind ~= b.kind then return REMIND_ORDER[a.kind] < REMIND_ORDER[b.kind] end
		if a.sort ~= b.sort then return a.sort < b.sort end
		if a.key ~= b.key then return a.key < b.key end
		return (a.prof or "") < (b.prof or "")
	end)
	return out
end
