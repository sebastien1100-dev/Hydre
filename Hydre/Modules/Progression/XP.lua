-- Hydre, module Progression : XP (3.3), sans interface. Testé hors du jeu (tools/tests/run.lua).
-- Relevé de chaque gain d'XP (jour par jour, part des quêtes), des passages de niveau (date, temps de jeu passé au
-- niveau) et de la séance en cours ; calculs : XP par heure sur 7 jours, temps estimé avant le niveau suivant.
--
-- Rangé dans module.db.xp[clé du perso] :
--   last = { level, xp, max }                         -- dernier état lu (pour calculer le gain suivant)
--   days = { ["AAAA-MM-JJ"] = { xp = n, quest = n } }  -- XP gagnée par jour, dont celle des quêtes rendues
--   levels = { { level, at, played } }                -- niveau atteint, date, temps de jeu passé au niveau d'avant
--   session = { s = début de séance, xp = n }          -- XP de la séance en cours (gardée au /reload)
--   levelPlayed = temps de jeu estimé au dernier passage de niveau
local Hydre = _G.Hydre
local date, time = _G.date, _G.time

local P = Hydre.Progression
local XP = {}
P.XP = XP

local DAY = 86400
local KEEP_DAYS = 60

function XP:Day(t)
	return date("%Y-%m-%d", t)
end

function XP:Entry(db, key)
	db.xp[key] = db.xp[key] or { days = {}, levels = {} }
	return db.xp[key]
end

-- XP gagnée entre deux relevés (passage de niveau compris). Rend 0 si rien de sûr (premier relevé, perte d'XP).
function XP:Gain(last, level, xp, max)
	if not (last and last.level and level and xp) then return 0 end
	if level == last.level then
		return math.max(0, xp - (last.xp or 0))
	elseif level == last.level + 1 then
		return math.max(0, (last.max or 0) - (last.xp or 0)) + xp
	end
	return 0
end

-- Note un relevé d'XP ; quest : XP d'une quête rendue (déjà comprise dans le gain). Rend le gain.
function XP:Record(e, level, xp, max, now, sessionStart)
	local gain
	if e.last and level == e.last.level and xp < (e.last.xp or 0) then
		-- l'XP repart de zéro avant que le jeu ne donne le nouveau niveau : c'est un passage de niveau
		gain = math.max(0, (e.last.max or 0) - (e.last.xp or 0)) + xp
		level = level + 1
	else
		gain = self:Gain(e.last, level, xp, max)
	end
	e.last = { level = level, xp = xp, max = max }
	if not e.session or e.session.s ~= sessionStart then e.session = { s = sessionStart, xp = 0 } end
	if gain > 0 then
		local d = self:Day(now)
		e.days[d] = e.days[d] or { xp = 0, quest = 0 }
		e.days[d].xp = e.days[d].xp + gain
		e.session.xp = e.session.xp + gain
	end
	-- les jours trop anciens sont oubliés
	local old = self:Day(now - KEEP_DAYS * DAY)
	for d in pairs(e.days) do
		if d < old then e.days[d] = nil end
	end
	return gain
end

function XP:Quest(e, amount, now)
	if not (amount and amount > 0) then return end
	local d = self:Day(now)
	e.days[d] = e.days[d] or { xp = 0, quest = 0 }
	e.days[d].quest = e.days[d].quest + amount
end

-- Passage de niveau : date et temps de jeu passé au niveau d'avant (si le temps de jeu est connu).
function XP:LevelUp(e, level, now, playedNow, playedLevel)
	local spent
	if playedNow and e.levelPlayed then
		spent = playedNow - e.levelPlayed
	elseif playedLevel then
		spent = playedLevel -- temps au niveau donné par le jeu (/played), à défaut d'un passage de niveau relevé
	end
	e.levels[#e.levels + 1] = { level = level, at = now, played = spent and spent > 0 and spent or nil }
	e.levelPlayed = playedNow
end

-- Temps de jeu entre deux instants, d'après les séances relevées par le noyau.
function XP:PlayedBetween(sessions, from, to, now)
	local total = 0
	for _, s in ipairs(sessions or {}) do
		local a, b = math.max(s.s or 0, from), math.min(s.e or now, to, now)
		if b > a then total = total + (b - a) end
	end
	return total
end

-- Jours (du plus ancien à aujourd'hui) : { { day, t, xp, quest, played, level } } ; level = niveau atteint ce jour-là.
function XP:Days(e, sessions, now, n)
	local out = {}
	for i = n - 1, 0, -1 do
		local t = now - i * DAY
		local d = self:Day(t)
		local rec = e and e.days[d] or {}
		local c = date("*t", t)
		local from = time({ year = c.year, month = c.month, day = c.day, hour = 0 }) -- minuit, heure locale
		local item = { day = d, t = t, xp = rec.xp or 0, quest = rec.quest or 0,
			played = self:PlayedBetween(sessions, from, from + DAY, now) }
		for _, l in ipairs(e and e.levels or {}) do
			if self:Day(l.at) == d then item.level = math.max(item.level or 0, l.level) end
		end
		out[#out + 1] = item
	end
	return out
end

-- Sur 7 jours : XP, part des quêtes (0 à 1), XP par heure de jeu (nil sans temps de jeu).
function XP:Week(e, sessions, now)
	local xp, quest = 0, 0
	for _, d in ipairs(self:Days(e, sessions, now, 7)) do
		xp, quest = xp + d.xp, quest + d.quest
	end
	local played = self:PlayedBetween(sessions, now - 7 * DAY, now, now)
	local rate = (played >= 600 and xp > 0) and math.floor(xp / played * 3600 + 0.5) or nil
	return xp, xp > 0 and math.min(1, quest / xp) or 0, rate
end

-- Tout le compte : jours (du plus ancien à aujourd'hui) avec l'XP de chaque perso { { day, t, xp, parts = { { key, c,
-- xp } } } }, et sur 7 jours : XP, XP des quêtes, temps de jeu, niveaux gagnés, persos qui ont gagné de l'XP.
function XP:Account(db, chars, now, n)
	local days = {}
	for i = n - 1, 0, -1 do
		local t = now - i * DAY
		days[#days + 1] = { day = self:Day(t), t = t, xp = 0, parts = {} }
	end
	local week = { xp = 0, quest = 0, played = 0, levels = 0, chars = 0 }
	local from = self:Day(now - 6 * DAY)
	for key, c in pairs(chars) do
		local e = db.xp[key]
		if e then
			local gained = false
			for _, d in ipairs(days) do
				local rec = e.days[d.day]
				if rec and rec.xp > 0 then
					d.xp = d.xp + rec.xp
					d.parts[#d.parts + 1] = { key = key, c = c, xp = rec.xp }
					if d.day >= from then
						week.xp, week.quest = week.xp + rec.xp, week.quest + (rec.quest or 0)
						gained = true
					end
				end
			end
			for _, l in ipairs(e.levels or {}) do
				if self:Day(l.at) >= from then week.levels = week.levels + 1 end
			end
			if gained then week.chars = week.chars + 1 end
		end
		week.played = week.played + self:PlayedBetween(c.sessions, now - 7 * DAY, now, now)
	end
	for _, d in ipairs(days) do
		table.sort(d.parts, function(a, b)
			if (a.c.class or "") ~= (b.c.class or "") then return (a.c.class or "") < (b.c.class or "") end
			return a.key < b.key
		end)
	end
	week.rate = (week.played >= 600 and week.xp > 0) and math.floor(week.xp / week.played * 3600 + 0.5) or nil
	return days, week
end

-- Tous les niveaux gagnés sur le compte, du plus récent au plus ancien : { { key, c, level, at, played } }.
function XP:AccountLevels(db, chars)
	local out = {}
	for key, c in pairs(chars) do
		local e = db.xp[key]
		for _, l in ipairs(e and e.levels or {}) do
			out[#out + 1] = { key = key, c = c, level = l.level, at = l.at, played = l.played }
		end
	end
	table.sort(out, function(a, b) return a.at > b.at end)
	return out
end

-- Temps estimé avant le niveau suivant (secondes de jeu), au rythme donné.
function XP:TimeToLevel(c, rate)
	if not (rate and rate > 0 and c.xpMax and c.xp) then return nil end
	return math.floor((c.xpMax - c.xp) / rate * 3600)
end

-- Durée de la dernière séance : jusqu'à maintenant pour le perso connecté, jusqu'à sa fin (dernier relevé) pour un
-- autre (0.7.108 : avant, jusqu'à maintenant pour tous, et un perso pas joué depuis trois jours avait « 3 j »).
function XP:SessionLength(sessions, now, online)
	local last = sessions and sessions[#sessions]
	if not (last and last.s) then return 0 end
	local stop = online and now or (last.e or last.s)
	return math.max(0, stop - last.s)
end

-- XP par heure sur la séance (nil avant 10 minutes de jeu ou sans XP gagnée).
function XP:SessionRate(xp, seconds)
	if not (xp and xp > 0 and seconds and seconds >= 600) then return nil end
	return math.floor(xp / seconds * 3600 + 0.5)
end

-- Barre d'XP (0.7.29) : parts de la barre, de 0 à 1, à la suite l'une de l'autre : XP faite, repos (XP doublées),
-- quêtes finies à rendre. Jamais plus que la barre entière.
function XP:BarParts(xp, max, rested, quest)
	if not (max and max > 0) then return 0, 0, 0 end
	local done = math.max(0, math.min(1, (xp or 0) / max))
	-- quêtes à rendre juste après l'XP faite (toujours visibles), puis le repos (0.7.161)
	local q = math.max(0, math.min(1 - done, (quest or 0) / max))
	local rest = math.max(0, math.min(1 - done - q, (rested or 0) / max))
	return done, rest, q
end
