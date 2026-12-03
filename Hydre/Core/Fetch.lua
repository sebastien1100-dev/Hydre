-- Hydre : liste à récupérer, commune aux modules (docs/maquette-metiers-recuperer.png, maquette-metiers-trajet.png).
-- Un module (Savoir-faire : composants pour monter un métier) dit ce qu'un perso doit avoir dans ses sacs ; le noyau
-- calcule le trajet perso par perso pour l'y faire arriver, et le garde dans les sauvegardes du compte (il reste d'un
-- perso à l'autre). Repaire fait le travail (sortir de la banque, envoyer par courrier) ; une fenêtre libre montre le
-- trajet. Les modules ne dépendent pas l'un de l'autre : ils passent par ici.
--
-- HydreDB.fetch = { to = clé du perso qui reçoit, what = « Travail du cuir », goal = 75, at = time(),
--                   items = { { id, n } }, route = Fetch:Route(...), had = relevé au départ (voir Snapshot),
--                   buy = { { id, n } }, find = { { id, n } } (à acheter, à trouver : rappel en bas de la fenêtre),
--                   shown = fenêtre du trajet affichée }   (nil : rien en cours)
-- HydreDB.fetchPos = position de la fenêtre du trajet (gardée d'une récupération à l'autre)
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

-- Ce qu'avait chaque perso du trajet au départ, par objet : had[clé][id] = { bags, bank, mail }. Une étape est faite
-- quand ses objets sont partis (banque, sacs) : comparé au relevé du moment (Fetch:Progress).
function Fetch:Snapshot(route, items, chars)
	local had = {}
	local keys = { route.receiver.key }
	for _, s in ipairs(route.senders) do keys[#keys + 1] = s.key end
	for _, key in ipairs(keys) do
		had[key] = {}
		for _, it in ipairs(items) do
			local c = chars[key]
			had[key][it.id] = { bags = count(c, "bags", it.id), bank = count(c, "bank", it.id), mail = count(c, "mail", it.id) }
		end
	end
	return had
end

-- Prépare (ou refait) la récupération : rend le trajet, ou nil s'il n'y a rien à faire venir.
-- extra = { buy = { { id, n } }, find = { { id, n } } } : rappel de ce qui reste à acheter ou trouver.
function Fetch:Set(toKey, what, goal, items, extra)
	local chars = Hydre.db.chars
	local route = self:Route(toKey, items, chars)
	if not self:HasWork(route) then
		Hydre.db.fetch = nil
		Hydre:Fire("HYDRE_FETCH_CHANGED")
		return nil
	end
	Hydre.db.fetch = { to = toKey, what = what, goal = goal, at = time(), items = items, route = route,
		had = self:Snapshot(route, items, chars), buy = extra and extra.buy or {}, find = extra and extra.find or {},
		shown = true }
	Hydre:Fire("HYDRE_FETCH_CHANGED")
	return route
end

function Fetch:Clear()
	Hydre.db.fetch = nil
	Hydre:Fire("HYDRE_FETCH_CHANGED")
end

-- Refait le trajet d'après les relevés du moment (courrier relevé : les objets ont changé de place). Les étapes déjà
-- faites sont gardées dans fetch.log = { { key, kind, items } } et restent cochées dans la fenêtre (Progress).
function Fetch:Recompute(fetch, chars)
	if not (fetch and fetch.route) then return end
	local p = self:Progress(fetch, chars, nil)
	fetch.log = fetch.log or {}
	for _, b in ipairs(p.blocks) do
		for _, l in ipairs(b.lines) do
			if l.done and not l.logged and l.kind ~= "craft" then
				fetch.log[#fetch.log + 1] = { key = b.key, kind = l.kind, items = l.items }
			end
		end
	end
	fetch.route = self:Route(fetch.to, fetch.items, chars)
	fetch.had = self:Snapshot(fetch.route, fetch.items, chars)
end

-- Ce que le perso c doit sortir de sa banque maintenant : { { id, n } } (ce qui manque dans ses sacs, dans la
-- limite de ce que la banque contient). c = fiche du perso (relevé des sacs et de la banque).
function Fetch:BankTake(fetch, c)
	local out = {}
	for _, it in ipairs(fetch and fetch.items or {}) do
		local want = it.n - count(c, "bags", it.id)
		local n = math.min(want, count(c, "bank", it.id))
		if n > 0 then out[#out + 1] = { id = it.id, n = n } end
	end
	return out
end

-- Ce que le perso key doit encore envoyer au perso qui reçoit : { { id, n } } (vide s'il n'envoie rien). Ce qui est
-- déjà parti de chez lui (sacs + banque, comparés au relevé du départ) est retiré.
function Fetch:ToSend(fetch, key, chars)
	local out = {}
	if not (fetch and fetch.route) then return out end
	local had = fetch.had and fetch.had[key] or {}
	local c = chars[key]
	for _, s in ipairs(fetch.route.senders) do
		if s.key == key then
			for _, it in ipairs(s.send) do
				local h = had[it.id] or {}
				local gone = math.max(0, ((h.bags or 0) + (h.bank or 0)) - (count(c, "bags", it.id) + count(c, "bank", it.id)))
				local n = it.n - gone
				if n > 0 then out[#out + 1] = { id = it.id, n = n } end
			end
		end
	end
	return out
end

-- Ce que le perso key doit sortir de sa banque maintenant : celui qui reçoit, ce qui manque dans ses sacs ;
-- celui qui envoie, ce qui lui reste à envoyer et n'est pas dans ses sacs.
function Fetch:BankTakeFor(fetch, key, chars)
	if not fetch then return {} end
	if key == fetch.to then return self:BankTake(fetch, chars[key]) end
	local c, out = chars[key], {}
	for _, it in ipairs(self:ToSend(fetch, key, chars)) do
		local n = math.min(it.n - count(c, "bags", it.id), count(c, "bank", it.id))
		if n > 0 then out[#out + 1] = { id = it.id, n = n } end
	end
	return out
end

-- Le perso key a-t-il quelque chose à faire dans cette récupération ? "receiver", "sender" ou nil.
function Fetch:RoleOf(fetch, key)
	if not (fetch and fetch.route) then return nil end
	if fetch.to == key then return "receiver" end
	for _, s in ipairs(fetch.route.senders) do
		if s.key == key then return "sender" end
	end
end

-- Piles de la banque à sortir pour take = { { id, n } } ; stacks = { { bag, slot, id, count } } (banque ouverte).
-- Les plus grosses piles entières d'abord, la dernière coupée si elle dépasse : { { stack, n, split = true|nil } }.
function Fetch:Withdrawals(stacks, take)
	local out = {}
	for _, t in ipairs(take) do
		local mine = {}
		for _, st in ipairs(stacks) do
			if st.id == t.id then mine[#mine + 1] = st end
		end
		table.sort(mine, function(a, b)
			if a.count ~= b.count then return a.count > b.count end
			if a.bag ~= b.bag then return a.bag < b.bag end
			return a.slot < b.slot
		end)
		local left = t.n
		for _, st in ipairs(mine) do
			if left <= 0 then break end
			if st.count <= left then
				out[#out + 1] = { stack = st, n = st.count }
				left = left - st.count
			else
				out[#out + 1] = { stack = st, n = left, split = true }
				left = 0
			end
		end
	end
	return out
end

-- Lettres de la boîte à relever pour la récupération (docs/maquette-metiers-relever.png).
-- letters = { { index, sender, cod = contre remboursement, items = { { a = n° de pièce jointe, id, n } } } }.
-- Rend { { index, sender, take = { pièces jointes à prendre }, other = autres pièces laissées } } et le nombre de
-- lettres pas touchées (sans composant, ou contre remboursement : jamais ouvertes, ce serait payer).
function Fetch:InboxPick(letters, fetch)
	local want = {}
	for _, it in ipairs(fetch and fetch.items or {}) do want[it.id] = true end
	local out, others = {}, 0
	for _, lt in ipairs(letters) do
		local take, other = {}, 0
		if not lt.cod then
			for _, it in ipairs(lt.items or {}) do
				if want[it.id] then take[#take + 1] = it else other = other + 1 end
			end
		end
		if #take > 0 then
			out[#out + 1] = { index = lt.index, sender = lt.sender, take = take, other = other }
		else
			others = others + 1
		end
	end
	return out, others
end

-- Avancement du trajet (fenêtre libre, docs/maquette-metiers-trajet.png), d'après les relevés du moment.
-- Un bloc par perso (ceux qui envoient, puis celui qui reçoit), des lignes { kind, items, done, state } :
--   kind = "bank" (sortir de la banque), "send" (envoyer au perso qui reçoit), "mail" (relever le courrier),
--   "craft" (monter le métier : la dernière, jamais cochée) ; state = "done", "now" (première à faire sur le perso
--   connecté me), "todo". Rend { blocks = { { key, receiver, lines, done, ingame } }, total, done, complete }
--   (complete : tout ce qui est sur le compte est dans les sacs du perso qui reçoit).
function Fetch:Progress(fetch, chars, me)
	local r, had = fetch.route, fetch.had or {}
	local function cnt(key, place, id) return count(chars[key], place, id) end
	local function was(key, id, place)
		local h = had[key] and had[key][id]
		return h and h[place] or 0
	end
	local blocks, sendersDone = {}, true
	for _, s in ipairs(r.senders) do
		local sendDone = true
		for _, it in ipairs(s.send) do
			local before = was(s.key, it.id, "bags") + was(s.key, it.id, "bank")
			if cnt(s.key, "bags", it.id) + cnt(s.key, "bank", it.id) > before - it.n then sendDone = false end
		end
		local lines = {}
		if #s.bank > 0 then
			local bankDone = sendDone
			if not bankDone then
				bankDone = true
				for _, it in ipairs(s.bank) do
					if cnt(s.key, "bank", it.id) > was(s.key, it.id, "bank") - it.n then bankDone = false end
				end
			end
			lines[#lines + 1] = { kind = "bank", items = s.bank, done = bankDone }
		end
		lines[#lines + 1] = { kind = "send", items = s.send, done = sendDone }
		if not sendDone then sendersDone = false end
		blocks[#blocks + 1] = { key = s.key, lines = lines }
	end
	local rc = r.receiver
	local short = {}
	for _, it in ipairs(r.missing) do short[it.id] = it.n end
	local complete = true
	for _, it in ipairs(fetch.items) do
		if cnt(rc.key, "bags", it.id) < it.n - (short[it.id] or 0) then complete = false end
	end
	local lines = {}
	local mailMap = {}
	for _, list in ipairs({ rc.mail, rc.incoming }) do
		for _, it in ipairs(list) do mailMap[it.id] = (mailMap[it.id] or 0) + it.n end
	end
	local mailItems = ordered(fetch.items, mailMap)
	if #mailItems > 0 then
		local mailDone = complete
		if not mailDone then
			mailDone = sendersDone
			for _, it in ipairs(mailItems) do
				if cnt(rc.key, "mail", it.id) > 0 then mailDone = false end
			end
		end
		lines[#lines + 1] = { kind = "mail", items = mailItems, done = mailDone }
	end
	if #rc.bank > 0 then
		local bankDone = complete
		local want = {}
		for _, it in ipairs(fetch.items) do want[it.id] = it.n end
		if not bankDone then
			bankDone = true
			for _, it in ipairs(rc.bank) do
				-- encore en banque, et les sacs n'ont pas tout ce qu'il faut de cet objet
				if cnt(rc.key, "bank", it.id) > was(rc.key, it.id, "bank") - it.n
					and cnt(rc.key, "bags", it.id) < (want[it.id] or 0) - (short[it.id] or 0) then
					bankDone = false
				end
			end
		end
		lines[#lines + 1] = { kind = "bank", items = rc.bank, done = bankDone }
	end
	lines[#lines + 1] = { kind = "craft", items = {}, done = false }
	blocks[#blocks + 1] = { key = rc.key, receiver = true, lines = lines }
	-- étapes faites avant un recalcul (Recompute) : en tête du bloc de leur perso ; un perso qui n'a plus rien à
	-- faire garde son bloc, avant celui qui reçoit
	for li, e in ipairs(fetch.log or {}) do
		local blk
		for _, b in ipairs(blocks) do
			if b.key == e.key then blk = b end
		end
		if not blk then
			blk = { key = e.key, lines = {} }
			table.insert(blocks, #blocks, blk)
		end
		local at = 1
		for i, l in ipairs(blk.lines) do
			if l.logged then at = i + 1 end
		end
		table.insert(blk.lines, at, { kind = e.kind, items = e.items, done = true, logged = li })
	end
	local total, done = 0, 0
	for _, b in ipairs(blocks) do
		b.ingame = b.key == me
		b.done = true
		local nowSet = false
		for _, l in ipairs(b.lines) do
			if l.kind ~= "craft" then
				total = total + 1
				if l.done then done = done + 1 else b.done = false end
			end
			if l.done then
				l.state = "done"
			elseif b.ingame and not nowSet and (l.kind ~= "craft" or b.done) then
				l.state, nowSet = "now", true
			else
				l.state = "todo"
			end
		end
	end
	return { blocks = blocks, total = total, done = done, complete = complete }
end

-- Courrier relevé par le perso connecté (un objet du trajet a quitté sa boîte) : le trajet est refait dès que ses
-- sacs sont relus (ou au bout d'un moment). Un courrier envoyé ne refait rien (le trajet garde ses expéditeurs).
-- courrier du perso connecté au dernier relevé, pour les objets du trajet ; recalcul attendu
local mailWas, pending

local function recompute()
	if not pending then return end
	pending = nil
	local F = Fetch:Get()
	if not (F and F.route) then return end
	Fetch:Recompute(F, Hydre.db.chars)
	Hydre:Fire("HYDRE_FETCH_CHANGED")
end

Hydre:On("HYDRE_DATA_CHANGED", "Hydre.Fetch", function(key, part)
	local F = Fetch:Get()
	if not (F and F.items) or key ~= Data:Key() then return end
	if part == "mail" then
		local c, now, dropped = Hydre.db.chars[key], {}, false
		for _, it in ipairs(F.items) do
			now[it.id] = count(c, "mail", it.id)
			if mailWas and now[it.id] < (mailWas[it.id] or 0) then dropped = true end
		end
		mailWas = now
		if dropped and not pending then
			pending = true
			Hydre:After(1.5, recompute)
		end
	elseif part == "bags" and pending then
		Hydre:After(0.2, recompute)
	end
end)

-- Ouverture de la banque (demande du joueur, 0.7.21) : refait une fois, juste après le relevé de la banque (0,2 s
-- après l'ouverture, Core/DataInventory.lua) ; pas à chaque objet sorti ensuite (« Tout sortir » garde son trajet).
local function bankOpened()
	local F = Fetch:Get()
	if not (F and F.route) or pending then return end
	pending = true
	Hydre:After(0.6, recompute)
end
local BANKER = _G.Enum and _G.Enum.PlayerInteractionType and _G.Enum.PlayerInteractionType.Banker
local function onGame(event, fn)
	local util = _G.C_EventUtils
	if util and util.IsEventValid and not util.IsEventValid(event) then return end
	pcall(Hydre.On, Hydre, event, "Hydre.Fetch", fn)
end
Hydre:On("HYDRE_READY", "Hydre.Fetch", function()
	onGame("BANKFRAME_OPENED", bankOpened)
	if BANKER then
		onGame("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(kind) if kind == BANKER then bankOpened() end end)
	end
end)

-- Ouverture des sacs (demande du joueur, 0.7.21) : le trajet est refait aussi, une seule fois même si le jeu ouvre
-- les sacs un par un. hooksecurefunc seulement : les fonctions du jeu ne sont jamais remplacées.
local function bagsOpened()
	local F = Fetch:Get()
	if not (F and F.route) or pending then return end
	pending = true
	Hydre:After(0.3, recompute)
end
for _, name in ipairs({ "OpenAllBags", "ToggleAllBags", "OpenBackpack", "ToggleBackpack", "OpenBag", "ToggleBag" }) do
	if type(_G[name]) == "function" then _G.hooksecurefunc(name, bagsOpened) end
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
