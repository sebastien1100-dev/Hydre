-- Hydre, module Repaire : où va chaque composant (5.2, 5.2b), sans interface. Testé hors du jeu (tools/tests/run.lua).
-- Règles du joueur (01/12/2026), maquettes validées docs/maquette-repaire-ranger.png et docs/maquette-repaire-recevoir.png :
--   1. chaque métier du compte a un perso qui en reçoit les composants (« Reçu par » : choisi par le joueur, sinon
--      le plus haut dans ce métier) ;
--   2. un composant va au perso qui reçoit le métier qui s'en sert le plus (le plus de recettes ; 0.5.14 : avant,
--      l'ordre alphabétique, et le cuir partait à la Couture) ; s'il le reçoit lui-même, il le garde, dans sa banque ;
--   3. tissu (Couture et Secourisme) : au couturier, à hauteur de ce que son plan de montée demande encore, le
--      surplus au secouriste ;
--   3b. herbe, minerai, cuir dont aucun métier qui s'en sert n'a de receveur (pas d'alchimiste, de forgeron, de
--       travailleur du cuir...) : au perso qui reçoit le métier de récolte (Herboristerie, Minage, Dépeçage ;
--       0.7.22, demande du joueur) ;
--   4. composant dont personne ne se sert : au perso « banque / HV » ;
--   4b. arme ou armure verte, bleue, violette, pas liée quand ramassée : au perso qui reçoit l'Enchantement (0.5.24) ;
--   4c. objet réservé à une classe (« Classes : Mage », parchemins de Compréhension...) : au perso de cette classe le
--       plus haut en niveau (0.5.34), avant toute autre règle ;
--   4d. outil de métier (bâtonnet runique, silex et amadou, marteau de forgeron...) : reste dans les sacs de qui
--       pratique le métier ; chez un autre, il part au receveur du métier ; jamais à la banque (0.7.25) ;
--   4e. perso HV (0.7.26, maquettes docs/maquette-rangement-roles.png et maquette-rangement-hv.png) : si le joueur
--       l'a demandé, l'équipement à désenchanter va au perso HV plutôt qu'à l'enchanteur, et le surplus d'un objet
--       d'artisanat au-delà d'un seuil (quantité sur tout le compte) part au perso HV ;
--   5. objet « gardé sur moi » : ne bouge jamais.
-- « Qui se sert de quoi » et « combien il en faut encore » : demandés au noyau (remplis par Savoir-faire).
local Hydre = _G.Hydre

local R = Hydre.Repaire or {}
Hydre.Repaire = R

local Stash = {}
R.Stash = Stash

-- Perso qui reçoit un métier : celui choisi (même s'il n'a pas encore appris ce métier), sinon le plus haut dans ce
-- métier, sinon personne.
function Stash:Recipient(chars, prof, chosen)
	if chosen and chars[chosen] then return chosen end
	local best, bestRank
	for key, ch in pairs(chars) do
		local p = ch.professions and ch.professions[prof]
		if p and (not best or (p.rank or 0) > bestRank or ((p.rank or 0) == bestRank and key < best)) then
			best, bestRank = key, p.rank or 0
		end
	end
	return best
end

-- Métiers à montrer : ceux du compte (au moins un perso) et ceux de la liste « all » (tous les métiers du jeu), triés.
function Stash:Professions(chars, all)
	local set, list = {}, {}
	for _, prof in ipairs(all or {}) do
		if not set[prof] then
			set[prof] = true
			list[#list + 1] = prof
		end
	end
	for _, c in pairs(chars) do
		for prof in pairs(c.professions or {}) do
			if not set[prof] then
				set[prof] = true
				list[#list + 1] = prof
			end
		end
	end
	table.sort(list)
	return list
end

-- Perso d'une des classes données, le plus haut en niveau (à égalité : par clé), sinon nil.
function Stash:ClassRecipient(chars, classes)
	local best, bestLvl
	for key, ch in pairs(chars) do
		if ch.class and classes[ch.class] then
			local lvl = ch.level or 0
			if not best or lvl > bestLvl or (lvl == bestLvl and key < best) then best, bestLvl = key, lvl end
		end
	end
	return best
end

-- Répartition de tout le compte.
-- holdings[clé][objet] = quantité (sacs, banque, courrier) ; ids : objets à considérer ; opts :
--   uses(id) » { [métier] = true } ; trade[id] : composant d'artisanat ; keep[id] : gardé sur soi ;
--   chosen[métier] = clé choisie ; bank = clé du perso Banque (ancien nom : hv) ; ah = clé du perso HV ;
--   dest(id) » "bank", "hv", "keep" ou nil : où le joueur a dit que l'objet doit aller (Inventaire, 0.7.25) ; need(clé, métier, id) » quantité encore demandée
--   par le plan de montée (ou nil) ; tailor, firstAid : noms des métiers Couture et Secourisme ;
--   gatherOf(id) » métier de récolte de l'objet (« Herboristerie » pour une herbe) ou nil : son receveur prend
--   l'objet quand aucun métier qui s'en sert n'a de receveur ;
--   toolOf(id) » métier dont l'objet est l'outil, ou nil ;
--   hvGear : l'équipement (gear(id) vrai) va au perso HV ; surplus : seuil par objet (0 ou nil : jamais) ;
--   classOf(id) » { [CLASSE] = true } ou nil (objet réservé à ces classes) ; classLine : nom de la ligne de ces
--   objets (« Objets de classe »), mis dans move.prof.
-- Rend moves = { { id, from, to, n, prof, role, why } } (why, pour le perso HV : "dest", "gear" ou "surplus"),
-- keepers (plus bas) et forSale[id] = { why, n } : ce que le perso HV vend (n : surplus seulement ; sinon tout). (prof nil : un rôle du compte, role = "bank" ou "hv") et
-- keepers[id] = { [clé] = true } : qui garde l'objet dans sa banque (le receveur ; pour le tissu partagé, le
-- couturier et le secouriste ; pas le perso HV : il garde dans ses sacs ce qui est à vendre).
function Stash:Allocate(chars, holdings, ids, opts)
	local moves, keepers, forSale = {}, {}, {}
	local recipients = {}
	-- receveurs choisis : la liste n'existe qu'après la première ouverture de l'onglet « À recevoir » (0.7.33)
	local chosen = opts.chosen or {}
	local function rec(prof)
		if recipients[prof] == nil then recipients[prof] = self:Recipient(chars, prof, chosen[prof]) or false end
		return recipients[prof] or nil
	end
	local holders = {}
	for key in pairs(holdings) do holders[#holders + 1] = key end
	table.sort(holders)
	local bankKey = opts.bank or opts.hv
	for _, id in ipairs(ids) do
		local want = opts.dest and opts.dest(id)
		if not opts.keep[id] and want ~= "keep" then
			local classes = opts.classOf and opts.classOf(id)
			local set = not classes and opts.uses(id) or nil
			local dest, prof, role
			-- choisi par le joueur (Inventaire) : au perso Banque ou au perso HV, avant toute règle
			if want == "bank" and bankKey then
				dest, role, classes, set = bankKey, "bank", nil, nil
			elseif want == "hv" and opts.ah then
				dest, role, classes, set = opts.ah, "hv", nil, nil
			elseif not want and not classes and opts.hvGear and opts.ah and opts.gear and opts.gear(id) then
				-- équipement que personne ne porte : à vendre plutôt qu'à désenchanter (choix du joueur, 0.7.26)
				dest, role, classes, set = opts.ah, "hv", nil, nil
			end
			local why = role == "hv" and (want == "hv" and "dest" or "gear") or nil
			local first = #moves + 1
			local shared = set and set[opts.tailor] and set[opts.firstAid]
			-- métier de récolte d'où vient l'objet (herbe : Herboristerie ; minerai : Minage ; cuir : Dépeçage)
			local gather = not classes and opts.gatherOf and opts.gatherOf(id) or nil
			if gather and not rec(gather) then gather = nil end
			local tool = not dest and opts.toolOf and opts.toolOf(id) or nil
			if tool then
				-- outil : gardé dans les sacs de qui pratique le métier (pas de rangement en banque), sinon au receveur
				local r = rec(tool)
				for _, h in ipairs(holders) do
					local n = holdings[h][id] or 0
					local ch = chars[h]
					local uses = ch and ch.professions and ch.professions[tool]
					if n > 0 and r and h ~= r and not uses then
						moves[#moves + 1] = { id = id, from = h, to = r, n = n, prof = tool }
					end
				end
				classes, set, shared, gather = nil, nil, nil, nil
			elseif dest then -- choix du joueur : aucune règle à appliquer
			elseif classes then
				dest = self:ClassRecipient(chars, classes)
				prof = opts.classLine
			elseif set then
				-- le métier qui s'en sert le plus (nombre de recettes), parmi ceux qui ont un receveur ; à égalité, par nom
				local profs = {}
				for p in pairs(set) do profs[#profs + 1] = p end
				table.sort(profs, function(a, b)
					local na, nb = tonumber(set[a]) or 1, tonumber(set[b]) or 1
					if na ~= nb then return na > nb end
					return a < b
				end)
				if gather and not rec(profs[1]) then
					-- récolte dont le métier principal n'a personne (herbe sans alchimiste) : au récolteur, pas à un
					-- métier qui n'en prend que pour une recette (Mage royal : 10 recettes d'Alchimie, 1 de Cuisine)
					dest, prof = rec(gather), gather
				else
					for _, p in ipairs(profs) do
						local r = rec(p)
						if r and not dest then dest, prof = r, p end
					end
				end
			end
			-- personne pour s'en servir : au récolteur, sinon (composant d'artisanat) au perso Banque
			if tool then -- déjà réglé
			elseif not dest and gather then
				dest, prof = rec(gather), gather
			elseif not dest and not classes and not set and opts.trade[id] and bankKey then
				dest, role = bankKey, "bank"
			end
			if shared and not role and rec(opts.tailor) then
				-- tissu : au couturier jusqu'à son besoin, le surplus au secouriste
				local T, F = rec(opts.tailor), rec(opts.firstAid)
				local need = opts.need and opts.need(T, opts.tailor, id) or 0
				local left = math.max(0, need - (holdings[T] and holdings[T][id] or 0))
				keepers[id] = { [T] = true }
				if F then keepers[id][F] = true end
				for _, h in ipairs(holders) do
					local n = holdings[h][id] or 0
					if n > 0 and h ~= T then
						local toT = math.min(n, left)
						left = left - toT
						if toT > 0 then moves[#moves + 1] = { id = id, from = h, to = T, n = toT, prof = opts.tailor } end
						local rest = n - toT
						if rest > 0 and F and F ~= h then
							moves[#moves + 1] = { id = id, from = h, to = F, n = rest, prof = opts.firstAid }
						end
					end
				end
			elseif dest then
				if role ~= "hv" then keepers[id] = { [dest] = true } else forSale[id] = { why = why } end
				for _, h in ipairs(holders) do
					local n = holdings[h][id] or 0
					if n > 0 and h ~= dest then
						moves[#moves + 1] = { id = id, from = h, to = dest, n = n, prof = prof, role = role, why = why }
					end
				end
			end
			-- surplus au-delà du seuil (tout le compte) : au perso HV (0.7.26) ; pas les outils, objets de classe, choix du joueur
			if opts.surplus and opts.surplus > 0 and opts.ah and opts.trade[id] and role ~= "hv" and not tool and not classes
				and not want and dest ~= opts.ah then
				local n = self:Surplus(id, holdings, holders, moves, first, opts.ah, opts.surplus)
				if n then forSale[id] = { why = "surplus", n = n } end
			end
		end
	end
	return moves, keepers, forSale
end

-- Surplus d'un objet au perso HV : ce qui dépasse « limit » sur tout le compte. Les piles qui partaient déjà
-- quelque part partent au perso HV à la place (celles du perso HV restent chez lui), puis, s'il en faut encore,
-- celles des receveurs. moves[first..] : les déplacements de cet objet ; modifiés sur place. Rend la quantité que le
-- perso HV aura à vendre (nil : pas de surplus).
function Stash:Surplus(id, holdings, holders, moves, first, hv, limit)
	local total = 0
	for _, h in ipairs(holders) do total = total + (holdings[h][id] or 0) end
	local need = total - limit
	if need <= 0 then return end
	local excess = need
	local out = {}
	-- 1. ce que le perso HV a déjà compte ; ce qu'il allait envoyer, il le garde
	local stays = holdings[hv] and holdings[hv][id] or 0
	for k = first, #moves do
		if moves[k].from == hv then stays = stays - moves[k].n end
	end
	need = need - math.max(0, stays)
	for k = first, #moves do
		local m = moves[k]
		if m.from == hv and need > 0 then
			local take = math.min(m.n, need)
			m.n, need = m.n - take, need - take
		end
	end
	-- 2. ce qui partait vers un receveur part au perso HV
	for k = first, #moves do
		local m = moves[k]
		if m.from ~= hv and need > 0 then
			local take = math.min(m.n, need)
			m.n, need = m.n - take, need - take
			out[#out + 1] = { id = id, from = m.from, to = hv, n = take, role = "hv", why = "surplus" }
		end
	end
	-- 3. encore trop : pris chez ceux qui le gardent
	for _, h in ipairs(holders) do
		if need <= 0 then break end
		if h ~= hv then
			local left = holdings[h][id] or 0
			for k = first, #moves do
				if moves[k].from == h then left = left - moves[k].n end
			end
			for _, o in ipairs(out) do
				if o.from == h then left = left - o.n end
			end
			if left > 0 then
				local take = math.min(left, need)
				need = need - take
				out[#out + 1] = { id = id, from = h, to = hv, n = take, role = "hv", why = "surplus" }
			end
		end
	end
	for k = #moves, first, -1 do
		if moves[k].n <= 0 then table.remove(moves, k) end
	end
	for _, o in ipairs(out) do moves[#moves + 1] = o end
	return excess
end

-- Prix d'une mise en vente : 1 pièce de cuivre (« step » : 100 si l'hôtel des ventes ne prend pas le cuivre) sous la
-- vente la moins chère qui n'est pas à soi ; la moins chère est à soi : le même prix ; aucune vente : nil.
-- offers = { { price, mine } } (prix à l'unité).
function Stash:Undercut(offers, step)
	step = step or 1
	local best, bestMine
	for _, o in ipairs(offers) do
		if o.price and o.price > 0 and (not best or o.price < best or (o.price == best and o.mine)) then
			best, bestMine = o.price, o.mine
		end
	end
	if not best then return nil end
	if bestMine then return best, best end
	local price = math.floor((best - 1) / step) * step
	if price < step then price = step end
	return price, best
end

-- Panneau de la banque, pour le perso connecté : piles à ranger (à lui) et piles à envoyer, d'après la répartition.
-- stacks = { { bag, slot, id, count } } (ses sacs) ; moves, keepers : Allocate.
-- Rend { bank = { pile... }, send = { [clé] = { key, items = { pile... } } } }.
-- Une pile plus grosse que ce qui part est rendue coupée : { bag, slot, id, count = ce qui part, split = true }
-- (coupée avant l'envoi, MailUI). Les petites piles partent d'abord, entières : après la coupe, la pile coupée est
-- prise telle quelle (0.7.88 : avant, la pile entière partait).
function Stash:ForMe(me, stacks, moves, keepers)
	local toSend, ids = {}, {} -- [id] = { { to, n } }
	for _, m in ipairs(moves) do
		if m.from == me and m.n > 0 then
			if not toSend[m.id] then
				toSend[m.id] = {}
				ids[#ids + 1] = m.id
			end
			table.insert(toSend[m.id], { to = m.to, n = m.n })
		end
	end
	local byId = {}
	for k, st in ipairs(stacks) do
		if toSend[st.id] then
			byId[st.id] = byId[st.id] or {}
			table.insert(byId[st.id], { st = st, k = k })
		end
	end
	local out, sent = { bank = {}, send = {} }, {}
	for _, id in ipairs(ids) do
		local order = byId[id] or {}
		table.sort(order, function(a, b)
			if a.st.count ~= b.st.count then return a.st.count < b.st.count end
			return a.k < b.k
		end)
		for _, t in ipairs(toSend[id]) do
			for _, o in ipairs(order) do
				if t.n <= 0 then break end
				local st = o.st
				if not sent[st] then
					sent[st] = true
					local g = out.send[t.to] or { key = t.to, items = {} }
					out.send[t.to] = g
					if st.count <= t.n then
						g.items[#g.items + 1] = st
						t.n = t.n - st.count
					else
						g.items[#g.items + 1] = { bag = st.bag, slot = st.slot, id = st.id, count = t.n, split = true }
						t.n = 0
					end
				end
			end
		end
	end
	for _, st in ipairs(stacks) do
		if not sent[st] and keepers[st.id] and keepers[st.id][me] then
			out.bank[#out.bank + 1] = st
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Ranger tout le compte (0.7.27, docs/maquette-rangement-trajet.png) : le trajet perso par perso, d'après la
-- répartition (Allocate). Testé hors du jeu.
---------------------------------------------------------------------------
local function add(t, id, n)
	if n and n > 0 then t[id] = (t[id] or 0) + n end
end

local function list(map)
	local out = {}
	for id, n in pairs(map) do out[#out + 1] = { id = id, n = n } end
	table.sort(out, function(a, b) return a.id < b.id end)
	return out
end

local function at(places, key, id, place)
	local p = places[key] and places[key][id]
	return p and p[place] or 0
end

-- Trajet : moves, keepers (Allocate), places[clé][objet] = { bags, bank, mail }, me = perso en jeu, roles = { bank,
-- hv } (clés des persos Banque et HV). Lignes d'un perso, dans l'ordre :
--   "mail" (relever le courrier : ce qui lui arrive, ce qui l'attend déjà), "out" (sortir de la banque ce qui part),
--   "stash" (ranger en banque ce qu'il garde), "send" (envoyer à to ; une ligne par perso).
-- Objets des lignes mail et stash : { id, n, from = { mail = n, bags = n, [clé d'un perso] = n } } (d'où ils viennent).
-- Ordre (le moins de connexions possible, demande du joueur) : chaque perso passe après tous ceux qui lui envoient,
-- et fait tout en une fois. Le perso en jeu commence par ce qu'il peut faire tout de suite (sortir, envoyer) ; s'il
-- attend des envois, il revient plus loin pour relever et ranger. Parmi les persos prêts : celui qui débloque le plus
-- d'autres d'abord, les persos Banque et HV en dernier. Envois croisés (A envoie à B, B à A) : celui qui attend le
-- moins passe d'abord pour envoyer, et revient pour relever et ranger.
-- Rend { blocks = { { key, part = "all" | "send" | "recv", tags = { "send", "recv", "stash", "bank", "hv" },
--                     lines = { { kind, to, items } } } } }.
function Stash:TidyPlan(moves, keepers, places, me, roles)
	roles = roles or {}
	local sends, incoming, outBank, moved, fromWho = {}, {}, {}, {}, {}
	for _, m in ipairs(moves) do
		sends[m.from] = sends[m.from] or {}
		sends[m.from][m.to] = sends[m.from][m.to] or {}
		add(sends[m.from][m.to], m.id, m.n)
		incoming[m.to] = incoming[m.to] or {}
		add(incoming[m.to], m.id, m.n)
		moved[m.from] = moved[m.from] or {}
		add(moved[m.from], m.id, m.n)
		fromWho[m.to] = fromWho[m.to] or {}
		fromWho[m.to][m.id] = fromWho[m.to][m.id] or {}
		add(fromWho[m.to][m.id], m.from, m.n)
	end
	-- ce qui part de la banque : ce qui part, moins ce que les sacs et le courrier ont déjà
	for key, ids in pairs(moved) do
		for id, n in pairs(ids) do
			local fromBank = math.min(at(places, key, id, "bank"),
				n - at(places, key, id, "bags") - at(places, key, id, "mail"))
			if fromBank > 0 then
				outBank[key] = outBank[key] or {}
				outBank[key][id] = fromBank
			end
		end
	end
	local function withFrom(map, key, src)
		local out = list(map)
		for _, it in ipairs(out) do it.from = src[it.id] end
		return out
	end
	-- les deux parties de chaque perso : recevoir (relever, ranger), envoyer (sortir, envoyer)
	local recvPart, sendPart, keys, seen = {}, {}, {}, {}
	local function note(k) if k and not seen[k] then seen[k] = true; keys[#keys + 1] = k end end
	for k in pairs(sends) do note(k) end
	for k in pairs(incoming) do note(k) end
	for k in pairs(places) do note(k) end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local mail, mailFrom = {}, {}
		for id, n in pairs(incoming[key] or {}) do
			add(mail, id, n)
			mailFrom[id] = {}
			for who, m in pairs(fromWho[key][id]) do mailFrom[id][who] = m end
		end
		for id, p in pairs(places[key] or {}) do
			if (p.mail or 0) > 0 and keepers[id] and keepers[id][key] then
				add(mail, id, p.mail)
				mailFrom[id] = mailFrom[id] or {}
				mailFrom[id].mail = p.mail
			end
		end
		-- ranger : ce qu'il garde dans sa banque et qui est dans ses sacs, son courrier, ou lui arrive
		local stash, stashFrom = {}, {}
		for id, k in pairs(keepers) do
			if k[key] then
				local bags, ml = at(places, key, id, "bags"), at(places, key, id, "mail")
				local leaving = moved[key] and moved[key][id] or 0
				local src = {}
				-- ce qui part est pris d'abord dans les sacs, puis le courrier
				local b2 = math.max(0, bags - leaving)
				local m2 = math.max(0, ml - math.max(0, leaving - bags))
				if b2 > 0 then src.bags = b2 end
				if m2 > 0 then src.mail = m2 end
				local n = b2 + m2
				for who, m in pairs(fromWho[key] and fromWho[key][id] or {}) do
					src[who] = m
					n = n + m
				end
				if n > 0 then
					stash[id] = n
					stashFrom[id] = src
				end
			end
		end
		local r, sp = {}, {}
		if next(mail) then r[#r + 1] = { kind = "mail", items = withFrom(mail, key, mailFrom) } end
		-- ce qui part et attend dans son courrier : à relever avant d'envoyer (sans attendre les autres)
		local leaveMail = {}
		for id, n in pairs(moved[key] or {}) do
			local m = math.min(at(places, key, id, "mail"), math.max(0, n - at(places, key, id, "bags")))
			if m > 0 then leaveMail[id] = m end
		end
		if next(leaveMail) then sp[#sp + 1] = { kind = "mail", early = true, items = list(leaveMail) } end
		if outBank[key] then sp[#sp + 1] = { kind = "out", items = list(outBank[key]) } end
		if next(stash) then r[#r + 1] = { kind = "stash", items = withFrom(stash, key, stashFrom) } end
		local dests = {}
		for to in pairs(sends[key] or {}) do dests[#dests + 1] = to end
		table.sort(dests)
		for _, to in ipairs(dests) do sp[#sp + 1] = { kind = "send", to = to, items = list(sends[key][to]) } end
		recvPart[key], sendPart[key] = r, sp
	end
	-- qui envoie à qui
	local senders, outDeg = {}, {}
	for from, dests in pairs(sends) do
		for to in pairs(dests) do
			if to ~= from then
				senders[to] = senders[to] or {}
				senders[to][from] = true
				outDeg[from] = (outDeg[from] or 0) + 1
			end
		end
	end
	local sent, finished, blocks = {}, {}, {}
	local function pending(k)
		local n = 0
		for from in pairs(senders[k] or {}) do
			if not sent[from] then n = n + 1 end
		end
		return n
	end
	local function emit(k, part)
		-- dans l'ordre : relever, sortir, ranger, envoyer (un seul « relever » quand il fait tout en une fois)
		local byKind, sendL = {}, {}
		local function take(l)
			if l.kind == "send" then
				sendL[#sendL + 1] = l
			elseif byKind[l.kind] then
				local merged = {}
				for _, it in ipairs(byKind[l.kind].items) do merged[it.id] = it end
				for _, it in ipairs(l.items) do
					local e = merged[it.id]
					if e then
						e.n = e.n + it.n
						e.from = e.from or {}
						e.from.mail = (e.from.mail or 0) + it.n
					else
						merged[it.id] = it
					end
				end
				local items = {}
				for _, it in pairs(merged) do items[#items + 1] = it end
				table.sort(items, function(a, b) return a.id < b.id end)
				byKind[l.kind] = { kind = l.kind, items = items }
			else
				byKind[l.kind] = l
			end
		end
		if part ~= "send" then for _, l in ipairs(recvPart[k]) do take(l) end end
		if part ~= "recv" then for _, l in ipairs(sendPart[k]) do take(l) end end
		local lines = {}
		for _, kind in ipairs({ "mail", "out", "stash" }) do
			if byKind[kind] then lines[#lines + 1] = byKind[kind] end
		end
		for _, l in ipairs(sendL) do lines[#lines + 1] = l end
		if #lines > 0 then blocks[#blocks + 1] = { key = k, part = part, lines = lines } end
		if part ~= "recv" then sent[k] = true end
		if part ~= "send" then finished[k] = true end
	end
	local function hasWork(k) return #recvPart[k] > 0 or #sendPart[k] > 0 end
	-- le perso en jeu : ce qu'il peut faire tout de suite
	if me and recvPart[me] and hasWork(me) then
		if pending(me) == 0 then emit(me, "all") else emit(me, "send") end
	end
	local function isRole(k) return k == roles.bank or k == roles.hv end
	local function better(a, b)
		if isRole(a) ~= isRole(b) then return not isRole(a) end
		-- ceux qui ont encore à envoyer d'abord (ils débloquent les autres)
		local oa, ob = not sent[a] and outDeg[a] or 0, not sent[b] and outDeg[b] or 0
		if oa ~= ob then return oa > ob end
		return a < b
	end
	while true do
		local best, bestPart
		for _, k in ipairs(keys) do
			if not finished[k] and hasWork(k) and pending(k) == 0 then
				if not best or better(k, best) then best, bestPart = k, sent[k] and "recv" or "all" end
			end
		end
		if not best then
			-- envois croisés : celui qui attend le moins envoie d'abord, et reviendra
			local bestN
			for _, k in ipairs(keys) do
				if not finished[k] and not sent[k] and hasWork(k) then
					local n = pending(k)
					if not best or n < bestN or (n == bestN and better(k, best)) then best, bestN = k, n end
				end
			end
			bestPart = "send"
		end
		if not best then break end
		emit(best, bestPart)
	end
	-- étiquettes
	for _, b in ipairs(blocks) do
		local tags, has = {}, {}
		for _, l in ipairs(b.lines) do has[l.kind] = true end
		if b.key == roles.bank then tags[#tags + 1] = "bank" end
		if b.key == roles.hv then tags[#tags + 1] = "hv" end
		if b.part == "recv" then tags[#tags + 1] = "back" end
		if #tags == 0 or (#tags == 1 and tags[1] == "back") then
			if has.send then tags[#tags + 1] = "send" end
			if has.mail then tags[#tags + 1] = "recv" end
			if has.stash then tags[#tags + 1] = "stash" end
		end
		b.tags = tags
	end
	return { blocks = blocks }
end

-- Avancement du trajet, d'après la répartition et les relevés du moment (mêmes entrées que TidyPlan). Chaque ligne
-- reçoit done ; state = "done", "now" (première à faire sur le perso en jeu), "todo". Rend total, done.
function Stash:TidyProgress(plan, moves, keepers, places, me)
	local left = {} -- [de][vers][objet] : ce qui doit encore partir
	local leftFrom = {}
	for _, m in ipairs(moves) do
		left[m.from] = left[m.from] or {}
		left[m.from][m.to] = left[m.from][m.to] or {}
		left[m.from][m.to][m.id] = true
		leftFrom[m.from] = leftFrom[m.from] or {}
		leftFrom[m.from][m.id] = true
	end
	local sentTo = {} -- [vers] = tous les envois du trajet vers lui sont faits
	for _, b in ipairs(plan.blocks) do
		for _, l in ipairs(b.lines) do
			if l.kind == "send" then
				l.done = true
				for _, it in ipairs(l.items) do
					if left[b.key] and left[b.key][l.to] and left[b.key][l.to][it.id] then l.done = false end
				end
				if not l.done then sentTo[l.to] = false elseif sentTo[l.to] == nil then sentTo[l.to] = true end
			end
		end
	end
	local total, done = 0, 0
	local meNow = false
	for _, b in ipairs(plan.blocks) do
		local k = b.key
		for _, l in ipairs(b.lines) do
			if l.kind == "out" then
				l.done = true
				for _, it in ipairs(l.items) do
					if at(places, k, it.id, "bank") > 0 and leftFrom[k] and leftFrom[k][it.id] then l.done = false end
				end
			elseif l.kind == "mail" then
				-- relever avant d'envoyer (early) : sans attendre les envois des autres
				l.done = l.early or sentTo[k] ~= false
				for _, it in ipairs(l.items) do
					if at(places, k, it.id, "mail") > 0 then l.done = false end
				end
			elseif l.kind == "stash" then
				l.done = true
				for _, it in ipairs(l.items) do
					local keep = keepers[it.id] and keepers[it.id][k]
					local leaving = leftFrom[k] and leftFrom[k][it.id]
					if keep and not leaving and (at(places, k, it.id, "bags") > 0 or at(places, k, it.id, "mail") > 0) then
						l.done = false
					end
				end
				-- ce qui doit encore lui arriver n'est pas rangé
				if sentTo[k] == false then l.done = false end
			end
		end
		b.done = true
		local nowSet = false
		for _, l in ipairs(b.lines) do
			if not l.done then b.done = false end
		end
		-- en jeu : le premier bloc pas fini du perso connecté (il peut en avoir deux : envoyer, puis recevoir)
		b.ingame = k == me and not meNow
		if b.ingame and not b.done then meNow = true end
		b.done = true
		for _, l in ipairs(b.lines) do
			total = total + 1
			if l.done then
				done = done + 1
				l.state = "done"
			else
				b.done = false
				if b.ingame and not nowSet then l.state, nowSet = "now", true else l.state = "todo" end
			end
		end
	end
	return total, done
end
