-- Hydre, module Interface : calculs du micro-menu, sans interface (testés hors du jeu : tools/tests/run.lua).
local Hydre = _G.Hydre

local C = {}
Hydre.Interface = Hydre.Interface or {}
Hydre.Interface.Calc = C

-- Raccourcis par défaut, de l'heure vers l'extérieur pour chaque côté (maquette docs/maquette-micro-menu.png).
C.LEFT = { "hydre", "char", "book", "talents", "quests", "map" }
C.RIGHT = { "mail", "hearth", "social", "guild", "bags", "reload", "menu" }
-- Tous les raccourcis connus, dans l'ordre de la ligne « Raccourcis possibles ».
C.ALL = { "hydre", "char", "book", "talents", "quests", "map", "mail", "hearth", "social", "guild", "bags", "reload",
	"menu", "group", "prof", "help", "tidy" }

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
