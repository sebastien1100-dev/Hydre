-- Hydre, module Repaire : centraliser l'or (0.7.34, idée 3 de la ROADMAP ; maquettes validées :
-- docs/maquette-rangement-or.png, docs/maquette-rangement-or-courrier.png). Calculs seulement (testés hors du jeu) :
-- réserve de chaque perso, or à envoyer au perso central, journal de ce qui a été centralisé.
-- Réglages (module.db) : goldChar = clé du perso qui garde l'or (nil : coupé) ; goldReserve = réserve de chaque perso
-- (cuivre) ; goldReserveBy[clé] = réserve plus haute pour ce perso ; goldAuto = envoyer tout seul à l'ouverture de la
-- boîte aux lettres ; goldLog = { { t, from, to, n } } (60 jours).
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

-- Persos qui peuvent écrire au perso central (même faction : le courrier ne passe pas d'une faction à l'autre).
local function sameSide(a, b)
	return not (a and b and a.faction and b.faction) or a.faction == b.faction
end

-- Une ligne par perso : { key, c, money, reserve, custom, send, central }, le perso central en premier, puis par nom ;
-- total à centraliser et nombre de persos qui envoient. Sans perso central : rien à envoyer.
function G:Plan(chars, db)
	local central = db.goldChar and chars[db.goldChar] and db.goldChar or nil
	local rows, total, n = {}, 0, 0
	for key, c in pairs(chars) do
		if not central or sameSide(c, chars[central]) then
			local reserve = self:Reserve(db, key)
			local row = { key = key, c = c, money = c.money or 0, reserve = reserve,
				custom = db.goldReserveBy and db.goldReserveBy[key] ~= nil, central = key == central }
			if central and key ~= central then
				row.send = self:Excess(row.money, reserve, self.FEE)
				if row.send then
					total, n = total + row.send, n + 1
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
	return rows, total, n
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

-- Reçu par le perso central sur les derniers jours : montant et nombre de lettres.
function G:Received(db, to, now, days)
	local sum, letters = 0, 0
	for _, e in ipairs(db.goldLog or {}) do
		if e.to == to and now - (e.t or 0) <= days * 86400 then
			sum, letters = sum + (e.n or 0), letters + 1
		end
	end
	return sum, letters
end
