-- Hydre, module Repaire : centraliser l'or (0.7.34, idée 3 de la ROADMAP ; maquettes validées :
-- docs/maquette-rangement-or.png, docs/maquette-rangement-or-courrier.png). Calculs seulement (testés hors du jeu) :
-- réserve de chaque perso, or à envoyer au perso central, journal de ce qui a été centralisé.
-- Réglages (module.db) : goldChar = clé du perso qui garde l'or (nil : coupé) ; goldReserve = réserve de chaque perso
-- (cuivre) ; goldReserveBy[clé] = réserve plus haute pour ce perso ; goldAuto = envoyer tout seul à l'ouverture de la
-- boîte aux lettres ; goldLog = { { t, from, to, n } } (60 jours).
-- Besoins des persos (0.7.35, maquette docs/maquette-rangement-or-besoins.png) : ce que ses plans coûtent encore
-- (Hydre:GoldNeeds, déclaré par Leveling et Métiers) s'ajoute à la réserve du perso ; s'il n'a pas de quoi, le perso
-- central lui envoie ce qui manque (goldCover, activé par défaut). Jusqu'où (0.7.35, maquette
-- docs/maquette-rangement-or-niveau-b.png) : goldAhead = niveaux couverts d'avance pour tous (2 : le prochain palier) ;
-- goldUpTo[clé] = niveau choisi pour un perso, oublié quand il l'atteint.
local Hydre = _G.Hydre
local R = Hydre.Repaire or {}
Hydre.Repaire = R

local G = {}
R.Gold = G

G.RESERVE_DEFAULT = 50000 -- 5 po
G.MIN_SEND = 10000        -- 1 po : en dessous, pas de lettre pour si peu
G.FEE = 30                -- frais de port d'une lettre sans objet (cuivre)
G.KEEP_DAYS = 60

-- Réserve d'un perso (cuivre) : la sienne si le joueur l'a réglée, sinon celle de tous.
function G:Reserve(db, key)
	local by = db.goldReserveBy
	return (by and by[key]) or db.goldReserve or self.RESERVE_DEFAULT
end

-- Or à envoyer : ce qui dépasse la réserve, frais de la lettre payés ; nil sous le minimum.
function G:Excess(money, reserve, fee)
	local x = (money or 0) - (reserve or 0) - (fee or 0)
	if x < self.MIN_SEND then return nil end
	return x
end

-- Ce que le perso central envoie à un perso pour ses besoins : de quoi avoir sa réserve plus ses besoins (or sur
-- lui et au courrier, où l'or déjà envoyé l'attend) ; nil s'il a de quoi. La réserve est complétée : sans cela, l'or
-- reçu la remplirait d'abord et le besoin resterait « non couvert » à chaque visite (envois sans fin).
function G:Missing(need, have, reserve)
	if not need or need <= 0 then return nil end
	local x = (reserve or 0) + need - (have or 0)
	if x <= 0 then return nil end
	return x
end

-- Persos qui peuvent écrire au perso central (même faction : le courrier ne passe pas d'une faction à l'autre).
local function sameSide(a, b)
	return not (a and b and a.faction and b.faction) or a.faction == b.faction
end

-- Une ligne par perso : { key, c, money, reserve, custom, send, central, need, get }, le perso central en premier,
-- puis par nom ; total à centraliser, nombre de persos qui envoient, or que le central envoie pour les besoins et
-- nombre de persos qui le reçoivent. needs = { [clé] = cuivre }. Sans perso central : rien à envoyer.
function G:Plan(chars, db, needs)
	needs = needs or {}
	local cover = db.goldCover ~= false
	local give, ng = 0, 0
	local central = db.goldChar and chars[db.goldChar] and db.goldChar or nil
	local rows, total, n = {}, 0, 0
	for key, c in pairs(chars) do
		if not central or sameSide(c, chars[central]) then
			local reserve = self:Reserve(db, key)
			local row = { key = key, c = c, money = c.money or 0, reserve = reserve,
				custom = db.goldReserveBy and db.goldReserveBy[key] ~= nil, central = key == central,
				need = key ~= central and needs[key] or 0 }
			if central and key ~= central then
				row.send = self:Excess(row.money, reserve + row.need, self.FEE)
				if row.send then
					total, n = total + row.send, n + 1
				elseif cover then
					local have = row.money + (c.mail and c.mail.money or 0)
					row.get = self:Missing(row.need, have, reserve)
					if row.get then give, ng = give + row.get, ng + 1 end
				end
			end
			rows[#rows + 1] = row
		end
	end
	table.sort(rows, function(a, b)
		if a.central ~= b.central then return a.central end
		local na, nb = a.c.fullName or a.c.name or a.key, b.c.fullName or b.c.name or b.key
		return na < nb
	end)
	return rows, total, n, give, ng
end

-- Note un envoi réussi ; garde 60 jours.
function G:Log(db, from, to, n, now)
	db.goldLog = db.goldLog or {}
	local log = db.goldLog
	log[#log + 1] = { t = now, from = from, to = to, n = n }
	local keep = {}
	for _, e in ipairs(log) do
		if now - (e.t or 0) <= self.KEEP_DAYS * 86400 then keep[#keep + 1] = e end
	end
	db.goldLog = keep
end

-- Reçu par le perso central sur les derniers jours : montant et nombre de lettres ; renvoyé par lui aux persos
-- (besoins) : montant.
function G:Received(db, to, now, days)
	local sum, letters, back = 0, 0, 0
	for _, e in ipairs(db.goldLog or {}) do
		if now - (e.t or 0) <= days * 86400 then
			if e.to == to then
				sum, letters = sum + (e.n or 0), letters + 1
			elseif e.from == to then
				back = back + (e.n or 0)
			end
		end
	end
	return sum, letters, back
end

G.AHEAD_DEFAULT = 2
G.AHEAD_MAX = 10
G.LEVEL_MAX = 60

-- Niveaux couverts d'avance pour tous (goldNext coupé, réglage d'avant : 0).
function G:Ahead(db)
	if db.goldAhead then return db.goldAhead end
	return db.goldNext == false and 0 or self.AHEAD_DEFAULT
end

-- Niveau jusqu'où les besoins d'un perso sont couverts, et s'il est propre à ce perso. Un niveau choisi que le perso
-- a atteint est oublié : il repasse au réglage de tous.
function G:UpTo(db, key, level)
	level = level or 0
	local by = db.goldUpTo
	local own = by and by[key]
	if own and own > level then return own, true end
	if own and by then by[key] = nil end
	return math.min(self.LEVEL_MAX, level + self:Ahead(db)), false
end

-- Besoins de chaque perso (Hydre:GoldNeeds, déclarés par les autres modules) : { [clé] = cuivre } et le détail
-- { [clé] = liste }.
function G:Needs(chars, db)
	local totals, lists = {}, {}
	for key, c in pairs(chars) do
		local list, n = Hydre:GoldNeeds(key, { upTo = (self:UpTo(db, key, c.level)) })
		if n > 0 then totals[key], lists[key] = n, list end
	end
	return totals, lists
end
