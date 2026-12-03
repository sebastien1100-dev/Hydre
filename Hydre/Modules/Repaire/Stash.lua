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
--   classOf(id) » { [CLASSE] = true } ou nil (objet réservé à ces classes) ; classLine : nom de la ligne de ces
--   objets (« Objets de classe »), mis dans move.prof.
-- Rend moves = { { id, from, to, n, prof, role } } (prof nil : un rôle du compte, role = "bank" ou "hv") et
-- keepers[id] = { [clé] = true } : qui garde l'objet dans sa banque (le receveur ; pour le tissu partagé, le
-- couturier et le secouriste ; pas le perso HV : il garde dans ses sacs ce qui est à vendre).
function Stash:Allocate(chars, holdings, ids, opts)
	local moves, keepers = {}, {}
	local recipients = {}
	local function rec(prof)
		if recipients[prof] == nil then recipients[prof] = self:Recipient(chars, prof, opts.chosen[prof]) or false end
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
			end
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
				if role ~= "hv" then keepers[id] = { [dest] = true } end
				for _, h in ipairs(holders) do
					local n = holdings[h][id] or 0
					if n > 0 and h ~= dest then
						moves[#moves + 1] = { id = id, from = h, to = dest, n = n, prof = prof, role = role }
					end
				end
			end
		end
	end
	return moves, keepers
end

-- Panneau de la banque, pour le perso connecté : piles à ranger (à lui) et piles à envoyer, d'après la répartition.
-- stacks = { { bag, slot, id, count } } (ses sacs) ; moves, keepers : Allocate.
-- Rend { bank = { pile... }, send = { [clé] = { key, items = { pile... } } } }.
function Stash:ForMe(me, stacks, moves, keepers)
	local toSend = {} -- [id] = { { to, n } }
	for _, m in ipairs(moves) do
		if m.from == me then
			toSend[m.id] = toSend[m.id] or {}
			table.insert(toSend[m.id], { to = m.to, n = m.n })
		end
	end
	local out = { bank = {}, send = {} }
	for _, st in ipairs(stacks) do
		local list = toSend[st.id]
		local sent = false
		if list then
			for _, t in ipairs(list) do
				if t.n > 0 then
					t.n = t.n - st.count
					local g = out.send[t.to] or { key = t.to, items = {} }
					out.send[t.to] = g
					g.items[#g.items + 1] = st
					sent = true
					break
				end
			end
		end
		if not sent and keepers[st.id] and keepers[st.id][me] then
			out.bank[#out.bank + 1] = st
		end
	end
	return out
end
