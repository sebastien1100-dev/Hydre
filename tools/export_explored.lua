-- Lit la sauvegarde d'Hydre (HydreDB) et écrit Hydre/Modules/Quetes/ExploredData.lua : les parties de carte
-- découvertes par les persos du compte (relevés du module Quêtes), fusionnées avec celles déjà fournies. Lancé par
-- tools/export_explored.py (LuaJIT).
-- arg[1] : chemin de la sauvegarde (WTF\Account\<compte>\SavedVariables\Hydre.lua) ; arg[2] : fichier de données.
local saved, dataPath = arg[1], arg[2]
assert(saved and dataPath, "usage : luajit export_explored.lua <Hydre.lua sauvegardé> <ExploredData.lua>")

-- données déjà fournies (fichier généré : une table Q.ExploredData)
local Q = {}
local chunk = loadfile(dataPath)
if chunk then
	_G.Hydre = { Quetes = Q }
	pcall(chunk)
end
-- data[n° de carte][« x:y:l:h »] = { x, y, l, h, { n° de fichiers } }
local data = {}
local function add(mapID, x, y, w, h, ids)
	if type(mapID) ~= "number" or type(ids) ~= "table" or #ids == 0 then return end
	local key = ("%d:%d:%d:%d"):format(x or 0, y or 0, w or 0, h or 0)
	data[mapID] = data[mapID] or {}
	data[mapID][key] = { x or 0, y or 0, w or 0, h or 0, ids }
end
local function count()
	local n = 0
	for _, parts in pairs(data) do
		for _ in pairs(parts) do n = n + 1 end
	end
	return n
end
for mapID, list in pairs(Q.ExploredData or {}) do
	for _, v in ipairs(list) do add(mapID, v[1], v[2], v[3], v[4], v[5]) end
end
local before = count()

assert(loadfile(saved))()
local settings = _G.HydreDB and _G.HydreDB.moduleSettings and _G.HydreDB.moduleSettings.quetes
for mapID, parts in pairs(settings and settings.explored or {}) do
	for _, info in pairs(parts) do
		if type(info) == "table" then
			add(mapID, info.offsetX, info.offsetY, info.textureWidth, info.textureHeight, info.fileDataIDs)
		end
	end
end

local maps = {}
for id in pairs(data) do maps[#maps + 1] = id end
table.sort(maps)

local out = {
	"-- Hydre, module Quêtes : parties de carte découvertes (comme sur la carte du monde du jeu), livrées avec l'addon",
	"-- pour qu'une nouvelle installation montre déjà les cartes découvertes. Fichier GÉNÉRÉ par",
	"-- tools/export_explored.py à partir des relevés faits en jeu (sauvegarde d'Hydre du mainteneur) : ne pas modifier",
	"-- à la main. S'ajoute à ce que les persos du joueur découvrent eux-mêmes.",
	"-- [n° de carte] = { { décalage x, décalage y, largeur, hauteur, { n° des fichiers d'image } }, ... }",
	"local Hydre = _G.Hydre",
	"local Q = Hydre.Quetes or {}",
	"Hydre.Quetes = Q",
	"",
	"Q.ExploredData = {",
}
for _, mapID in ipairs(maps) do
	local keys = {}
	for k in pairs(data[mapID]) do keys[#keys + 1] = k end
	table.sort(keys)
	out[#out + 1] = ("\t[%d] = {"):format(mapID)
	for _, k in ipairs(keys) do
		local v = data[mapID][k]
		local ids = {}
		for i, fid in ipairs(v[5]) do ids[i] = tostring(fid) end
		out[#out + 1] = ("\t\t{ %d, %d, %d, %d, { %s } },"):format(v[1], v[2], v[3], v[4], table.concat(ids, ", "))
	end
	out[#out + 1] = "\t},"
end
out[#out + 1] = "}"
local f = assert(io.open(dataPath, "wb")) -- "wb" : fins de ligne LF, même sous Windows
f:write(table.concat(out, "\n") .. "\n")
f:close()
print(("%s : %d carte(s), %d partie(s) découverte(s) (%d avant)"):format(dataPath, #maps, count(), before))
