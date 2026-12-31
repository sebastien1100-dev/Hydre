-- Hydre, module Interface : calculs du micro-menu, sans interface (testés hors du jeu : tools/tests/run.lua).
local Hydre = _G.Hydre

local C = {}
Hydre.Interface = Hydre.Interface or {}
Hydre.Interface.Calc = C

-- Raccourcis par défaut, de l'heure vers l'extérieur pour chaque côté (maquette docs/maquette-micro-menu.png).
C.LEFT = { "hydre", "hydreui", "char", "book", "talents", "quests", "map", "heritage", "curator" }
C.RIGHT = { "mail", "hearth", "social", "guild", "bags", "reload", "menu" }
-- Tous les raccourcis connus, dans l'ordre de la ligne « Raccourcis possibles ».
C.ALL = { "hydre", "hydreui", "char", "book", "talents", "quests", "map", "mail", "hearth", "social", "guild", "bags", "reload",
	"menu", "group", "prof", "help", "tidy", "lfg", "heritage", "curator", "fish" }

local function copy(list)
	local out = {}
	for i, v in ipairs(list) do out[i] = v end
	return out
end

-- Côtés de la barre rangés dans db (left, right) : listes créées à la première fois, raccourcis inconnus ou en double
-- retirés. available(key) : le raccourci existe sur ce client (sinon gardé en réserve, pas montré).
function C:Normalize(db)
	if type(db.left) ~= "table" or type(db.right) ~= "table" then
		db.left, db.right = copy(self.LEFT), copy(self.RIGHT)
	end
	local known, seen = {}, {}
	for _, k in ipairs(self.ALL) do known[k] = true end
	for _, side in ipairs({ "left", "right" }) do
		local out = {}
		for _, k in ipairs(db[side]) do
			if known[k] and not seen[k] then
				seen[k] = true
				out[#out + 1] = k
			end
		end
		db[side] = out
	end
	-- raccourci HydreUI (0.7.98) : posé une fois juste après celui d'Hydre (ou en tête de gauche), puis laissé où le
	-- joueur le met (même retiré de la barre)
	if not db.hydreuiAdded then
		db.hydreuiAdded = true
		if not seen.hydreui then
			local side, at = db.left, 1
			for _, s in ipairs({ db.left, db.right }) do
				for i, k in ipairs(s) do
					if k == "hydre" then side, at = s, i + 1 end
				end
			end
			table.insert(side, at, "hydreui")
		end
	end
	-- raccourci Héritage (0.7.140, demande du joueur) : posé une fois au bout de gauche, puis laissé où le joueur le met
	if not db.heritageAdded then
		db.heritageAdded = true
		if not seen.heritage then table.insert(db.left, "heritage") end
	end
	-- raccourci Curator (0.7.167, demande du joueur) : pareil ; montré seulement quand l'addon Curator est là
	if not db.curatorAdded then
		db.curatorAdded = true
		if not seen.curator then table.insert(db.left, "curator") end
	end
	-- raccourci du mode pêche (0.7.186, demande du joueur) : pareil ; montré seulement quand le module Pêche est actif
	if not db.fishAdded then
		db.fishAdded = true
		if not seen.fish then table.insert(db.left, "fish") end
	end
	return db
end

-- Raccourcis montrés d'un côté (ceux qui existent sur ce client).
function C:Shown(list, available)
	local out = {}
	for _, k in ipairs(list) do
		if not available or available(k) then out[#out + 1] = k end
	end
	return out
end

-- Raccourcis possibles : connus, existants, et sur aucun côté de la barre.
function C:Possible(db, available)
	local used = {}
	for _, k in ipairs(db.left or {}) do used[k] = true end
	for _, k in ipairs(db.right or {}) do used[k] = true end
	local out = {}
	for _, k in ipairs(self.ALL) do
		if not used[k] and (not available or available(k)) then out[#out + 1] = k end
	end
	return out
end

-- Couleur de la latence (ms) : vert jusqu'à 150, or jusqu'à 300, rouge adouci au-delà.
function C:LatencyColor(ms)
	if not ms then return "text2" end
	if ms <= 150 then return "gain" end
	if ms <= 300 then return "gold" end
	return "loss"
end

-- Taille des raccourcis en pixels (curseur : 20 à 50, pas de 2 ; 26 si inconnue). L'heure garde sa taille.
C.SIZE_MIN, C.SIZE_MAX, C.SIZE_STEP, C.SIZE_DEFAULT = 20, 50, 2, 26
function C:Size(v)
	v = tonumber(v) or self.SIZE_DEFAULT
	v = math.floor(v / self.SIZE_STEP + 0.5) * self.SIZE_STEP
	return math.max(self.SIZE_MIN, math.min(self.SIZE_MAX, v))
end

-- Icône dans une case de cette taille (un peu plus de la moitié de la case).
function C:IconSize(size)
	return math.floor(self:Size(size) * 0.62 + 0.5)
end

-- Taille des chiffres de l'heure : un peu plus de la moitié de la case, sans dépasser sa largeur (« 00:00 » fait
-- environ 2,8 fois la taille de la police, marges de 6 px de chaque côté).
function C:ClockFont(step, width)
	local size = math.floor(step * 0.56 + 0.5)
	size = math.min(size, math.floor(((width or 0) - 12) / 2.8))
	return math.max(8, size)
end

-- Amis : d'abord ceux qui jouent à WoW, puis les autres ; chacun par nom.
function C:SortFriends(list)
	table.sort(list, function(a, b)
		if (a.wow and true or false) ~= (b.wow and true or false) then return a.wow and true or false end
		return (a.name or ""):lower() < (b.name or ""):lower()
	end)
	return list
end

-- Couleur des images par seconde : fluide, juste, saccadé.
function C:FpsColor(fps)
	if not fps then return "text2" end
	if fps >= 50 then return "gain" end
	if fps >= 25 then return "gold" end
	return "loss"
end

-- Heure « 21:47 » (h, m) ; nil si inconnue.
function C:Clock(h, m)
	if not (h and m) then return nil end
	return ("%02d:%02d"):format(h, m)
end

---------------------------------------------------------------------------
-- Cercle autour du curseur (0.7.45, docs/maquette-curseur.png)
---------------------------------------------------------------------------
-- Épaisseurs des textures CursorRing1..10 (part du diamètre ; même liste dans tools/make_textures.py).
C.RING_RATIOS = { 0.015, 0.025, 0.035, 0.05, 0.065, 0.085, 0.11, 0.14, 0.18, 0.23 }
C.CURSOR_SIZE = { min = 24, max = 128, step = 4 }
C.CURSOR_THICK = { min = 1, max = 10, step = 1 }
C.CURSOR_ALPHA = { min = 10, max = 100, step = 5 }
-- Couleurs proposées, dans l'ordre de la maquette ; « class » = couleur de classe du perso en jeu.
C.CURSOR_COLORS = { "class", "accent", "white", "gold", "gain", "loss", "WARLOCK" }

-- Numéro de la texture d'anneau dont le trait est le plus proche de « épaisseur » pour cette taille.
function C:RingIndex(size, thick)
	local want = (thick or 4) / math.max(1, size or 48)
	local best, gap = 1, math.huge
	for i, r in ipairs(self.RING_RATIOS) do
		local g = math.abs(r - want)
		if g < gap then best, gap = i, g end
	end
	return best
end

-- Secousse de la souris : chemin parcouru et demi-tours horizontaux sur la dernière fraction de seconde.
-- st : état gardé d'une image à l'autre ; x, y : position ; now : temps (s). Rend true pendant une secousse.
C.SHAKE_WINDOW, C.SHAKE_PATH, C.SHAKE_TURNS = 0.4, 900, 3

function C:Shake(st, x, y, now)
	st.pts = st.pts or {}
	local pts = st.pts
	pts[#pts + 1] = { x = x, y = y, t = now }
	while #pts > 1 and now - pts[1].t > self.SHAKE_WINDOW do table.remove(pts, 1) end
	local path, turns, dir = 0, 0, 0
	for i = 2, #pts do
		local dx, dy = pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y
		path = path + math.sqrt(dx * dx + dy * dy)
		if math.abs(dx) > 2 then
			local d = dx > 0 and 1 or -1
			if dir ~= 0 and d ~= dir then turns = turns + 1 end
			dir = d
		end
	end
	return path >= self.SHAKE_PATH and turns >= self.SHAKE_TURNS
end

-- Traînée du curseur (0.7.46, docs/maquette-curseur-trainee.png) : aucune, ronds, trait, étincelles, comète.
C.TRAIL_KINDS = { "none", "dots", "line", "sparks", "comet" }
C.TRAIL_LEN = { min = 4, max = 30, step = 1 }

-- Durée de la traînée (s) selon sa longueur : 10 » 0,6 s ; 30 » 1,8 s (plus longue à la demande du joueur).
function C:TrailLife(len) return 0.06 * (len or 10) end

-- Historique des positions (la plus récente en dernier), gardé sur life secondes.
function C:TrailPush(hist, x, y, now, life)
	hist[#hist + 1] = { x = x, y = y, t = now }
	while #hist > 2 and now - hist[2].t > life do table.remove(hist, 1) end
end

-- Position de la souris il y a age secondes (entre deux relevés) ; nil si l'historique ne remonte pas si loin.
function C:TrailAt(hist, now, age)
	local when = now - age
	for i = #hist, 2, -1 do
		local a, b = hist[i - 1], hist[i]
		if a.t <= when then
			local k = b.t > a.t and (when - a.t) / (b.t - a.t) or 0
			return a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k
		end
	end
	return nil
end

-- Points à dessiner : { x, y, t (0 près du curseur » 1 au bout), i } ; rien là où la souris n'a pas bougé.
function C:TrailPoints(hist, now, kind, len, cx, cy)
	local out = {}
	if kind == "none" or not kind then return out end
	local life = self:TrailLife(len)
	local n = (kind == "line" and len * 3) or (kind == "sparks" and len * 2) or len
	for i = 1, n do
		local t = i / n
		local x, y = self:TrailAt(hist, now, life * t)
		if not x then break end
		if kind == "sparks" then -- éparpillées autour du chemin, de plus en plus loin vers le bout
			local jx, jy = ((i * 7919) % 97) / 97 - 0.5, ((i * 104729) % 89) / 89 - 0.5
			x, y = x + jx * 44 * t, y + jy * 44 * t
		end
		local dx, dy = x - cx, y - cy
		if dx * dx + dy * dy > 9 then out[#out + 1] = { x = x, y = y, t = t, i = i } end
	end
	return out
end
