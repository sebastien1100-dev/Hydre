-- Hydre : liste à récupérer, commune aux modules (docs/maquette-metiers-recuperer.png, maquette-metiers-trajet.png).
-- Un module (Savoir-faire : composants pour monter un métier) dit ce qu'un perso doit avoir dans ses sacs ; le noyau
-- calcule le trajet perso par perso pour l'y faire arriver, et le garde dans les sauvegardes du compte (il reste d'un
-- perso à l'autre). Repaire fait le travail (sortir de la banque, envoyer par courrier) ; une fenêtre libre montre le
-- trajet. Les modules ne dépendent pas l'un de l'autre : ils passent par ici.
--
-- HydreDB.fetch = { to = clé du perso qui reçoit, what = « Travail du cuir », goal = 75, at = time(),
--                   items = { { id, n } }, route = Fetch:Route(...) }   (nil : rien en cours)
-- Message : HYDRE_FETCH_CHANGED
local Hydre = _G.Hydre
local L = Hydre.L
local Data = Hydre.Data

local time = _G.time

local Fetch = {}
Hydre.Fetch = Fetch

local function count(c, place, id)
	local t = c and c.inv and c.inv[place]
	return t and t[id] or 0
end

-- Liste { { id, n } } dans l'ordre des objets demandés, depuis une table [id] = n.
local function ordered(items, map)
	local out = {}
	for _, it in ipairs(items) do
		local n = map[it.id]
		if n and n > 0 then out[#out + 1] = { id = it.id, n = n } end
	end
	return out
end

-- Trajet pour que le perso toKey ait items = { { id, n } } dans ses sacs ; chars = HydreDB.chars.
-- Chez lui d'abord : ses sacs (rien à faire), son courrier (à relever), sa banque (à sortir). Puis les autres persos,
-- celui qui en a le plus d'abord : ses sacs, puis sa banque, et il envoie le tout par courrier. Le reste manque.
-- Rend { senders = { { key, bank = { { id, n } }, send = { { id, n } } } },
--        receiver = { key, mail = { { id, n } }, bank = { { id, n } }, incoming = { { id, n } } },
--        missing = { { id, n } } }   (les objets portés et le courrier des autres persos ne comptent pas)
function Fetch:Route(toKey, items, chars)
	local to = chars[toKey]
	local mail, bank, incoming, missing = {}, {}, {}, {}
	local senders, byKey = {}, {}
	local others = {}
	for key, c in pairs(chars) do
		if key ~= toKey then others[#others + 1] = { key = key, c = c } end
	end
	for _, it in ipairs(items) do
		local id, need = it.id, it.n
		need = need - math.min(need, count(to, "bags", id))
		local t = math.min(need, count(to, "mail", id))
		if t > 0 then mail[id], need = t, need - t end
		t = math.min(need, count(to, "bank", id))
		if t > 0 then bank[id], need = t, need - t end
		if need > 0 then
			table.sort(others, function(a, b)
				local na = count(a.c, "bags", id) + count(a.c, "bank", id)
				local nb = count(b.c, "bags", id) + count(b.c, "bank", id)
				if na ~= nb then return na > nb end
				return a.key < b.key
			end)
			for _, o in ipairs(others) do
				if need <= 0 then break end
				local fromBags = math.min(need, count(o.c, "bags", id))
				local fromBank = math.min(need - fromBags, count(o.c, "bank", id))
				if fromBags + fromBank > 0 then
					local s = byKey[o.key]
					if not s then
						s = { key = o.key, bank = {}, send = {} }
						byKey[o.key] = s
						senders[#senders + 1] = s
					end
					if fromBank > 0 then s.bank[id] = fromBank end
					s.send[id] = fromBags + fromBank
					incoming[id] = (incoming[id] or 0) + fromBags + fromBank
					need = need - fromBags - fromBank
				end
			end
		end
		if need > 0 then missing[id] = need end
	end
	for _, s in ipairs(senders) do
		s.bank, s.send = ordered(items, s.bank), ordered(items, s.send)
	end
	return {
		senders = senders,
		receiver = { key = toKey, mail = ordered(items, mail), bank = ordered(items, bank),
			incoming = ordered(items, incoming) },
		missing = ordered(items, missing),
	}
end

-- Quelque chose à faire ? (sinon tout est déjà dans les sacs du perso, ou rien n'est sur le compte)
function Fetch:HasWork(route)
	return #route.senders > 0 or #route.receiver.mail > 0 or #route.receiver.bank > 0
end

function Fetch:Get()
	return Hydre.db.fetch
end

-- Prépare (ou refait) la récupération : rend le trajet, ou nil s'il n'y a rien à faire venir.
function Fetch:Set(toKey, what, goal, items)
	local route = self:Route(toKey, items, Hydre.db.chars)
	if not self:HasWork(route) then
		Hydre.db.fetch = nil
		Hydre:Fire("HYDRE_FETCH_CHANGED")
		return nil
	end
	Hydre.db.fetch = { to = toKey, what = what, goal = goal, at = time(), items = items, route = route }
	Hydre:Fire("HYDRE_FETCH_CHANGED")
	return route
end

function Fetch:Clear()
	Hydre.db.fetch = nil
	Hydre:Fire("HYDRE_FETCH_CHANGED")
end

-- « Sauge Vivace, Basile Givre, puis Ronce Sauvage » : les persos du trajet, pour le message du chat.
function Fetch:Names(route)
	local chars, names = Hydre.db.chars, {}
	for _, s in ipairs(route.senders) do
		names[#names + 1] = Data:DisplayName(chars[s.key]) or s.key
	end
	local last = Data:DisplayName(chars[route.receiver.key]) or route.receiver.key
	if #names == 0 then return last end
	return L.FETCH_THEN:format(table.concat(names, ", "), last)
end
