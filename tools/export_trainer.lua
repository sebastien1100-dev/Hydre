-- Lit la sauvegarde d'Hydre (HydreDB) et écrit Hydre/Modules/Progression/TrainerData.lua : les sorts relevés chez
-- les maîtres de classe, fusionnés avec ceux déjà fournis. Lancé par tools/export_trainer.py (LuaJIT).
-- arg[1] : chemin de la sauvegarde (WTF\Account\<compte>\SavedVariables\Hydre.lua) ; arg[2] : fichier de données.
local saved, dataPath = arg[1], arg[2]
assert(saved and dataPath, "usage : luajit export_trainer.lua <Hydre.lua sauvegardé> <TrainerData.lua>")

-- données déjà fournies (fichier généré : une table P.TrainerData)
local P = {}
local chunk = loadfile(dataPath)
if chunk then
	_G.Hydre = { Progression = P }
	pcall(chunk)
end
local data = P.TrainerData or {}
local costs = P.BeastCosts or {}

assert(loadfile(saved))()
local settings = _G.HydreDB and _G.HydreDB.moduleSettings and _G.HydreDB.moduleSettings.progression
local trainer = settings and settings.trainer or {}
for k, v in pairs(settings and settings.beastCosts or {}) do costs[k] = v end

-- relevés d'avant 0.3.36 : techniques du familier rangées avec les sorts du chasseur » catalogue HUNTER_PET
local PET = {}
for _, w in ipairs({ "Grondement", "Armure naturelle", "Endurance supérieure", "Résistance à l'Ombre",
	"Résistance à la Nature", "Résistance au Feu", "Résistance au Givre", "Résistance aux Arcanes", "Growl",
	"Natural Armor", "Great Stamina", "Shadow Resistance", "Nature Resistance", "Fire Resistance", "Frost Resistance",
	"Arcane Resistance" }) do PET[w] = true end
if trainer.HUNTER then
	for key, s in pairs(trainer.HUNTER.spells or {}) do
		if PET[s.name] then
			trainer.HUNTER_PET = trainer.HUNTER_PET or { spells = {}, at = trainer.HUNTER.at }
			trainer.HUNTER_PET.spells[key] = s
			trainer.HUNTER.spells[key] = nil
		end
	end
end
-- données déjà fournies : même rangement
if data.HUNTER then
	local keep, moved = {}, {}
	for _, s in ipairs(data.HUNTER.spells or {}) do
		if PET[s[1]] then moved[#moved + 1] = s else keep[#keep + 1] = s end
	end
	data.HUNTER.spells = keep
	if #moved > 0 then
		data.HUNTER_PET = data.HUNTER_PET or { at = data.HUNTER.at, spells = {} }
		for _, s in ipairs(moved) do table.insert(data.HUNTER_PET.spells, s) end
	end
end

local added = {}
for class, cat in pairs(trainer) do
	local byKey = {}
	for _, s in ipairs((data[class] or {}).spells or {}) do byKey[s[1] .. "#" .. s[2]] = s end
	local n = 0
	for _, s in pairs(cat.spells or {}) do
		byKey[s.name .. "#" .. (s.rank or 0)] = { s.name, s.rank or 0, s.level or 0, s.cost or 0, s.icon or 0, s.tip }
		n = n + 1
	end
	local list = {}
	for _, s in pairs(byKey) do list[#list + 1] = s end
	table.sort(list, function(a, b)
		if a[3] ~= b[3] then return a[3] < b[3] end
		if a[1] ~= b[1] then return a[1] < b[1] end
		return a[2] < b[2]
	end)
	data[class] = { at = math.max(cat.at or 0, (data[class] or {}).at or 0), spells = list }
	added[#added + 1] = ("%s : %d sort(s) relevé(s), %d au total"):format(class, n, #list)
end

-- description d'un sort (lignes de son infobulle) écrite en table Lua
local function color(c)
	if type(c) ~= "table" then return "nil" end
	return ("{ r = %.3f, g = %.3f, b = %.3f }"):format(c.r or 1, c.g or 1, c.b or 1)
end
local function tipText(tip)
	if type(tip) ~= "table" or not tip[1] then return "nil" end
	local parts = {}
	for _, l in ipairs(tip) do
		parts[#parts + 1] = ("{ leftText = %q, leftColor = %s%s }"):format(l.leftText or "", color(l.leftColor),
			l.rightText and (", rightText = %q, rightColor = %s"):format(l.rightText, color(l.rightColor)) or "")
	end
	return "{ " .. table.concat(parts, ", ") .. " }"
end

local classes = {}
for class in pairs(data) do classes[#classes + 1] = class end
table.sort(classes)
local out = {}
out[#out + 1] = [[-- Hydre, module Progression : sorts des maîtres de classe fournis avec l'addon (3.2).
-- FICHIER GÉNÉRÉ par tools/export_trainer.py à partir des relevés faits en jeu chez les maîtres de classe (sauvegarde
-- d'Hydre du mainteneur) : ne pas modifier à la main. Sert quand aucun perso du joueur n'a encore ouvert le maître de
-- sa classe ; un relevé fait chez le maître le remplace.
-- [CLASSE] = { at = date du relevé, spells = { { nom, rang, niveau, prix en cuivre, icône, description }, ... } }
local Hydre = _G.Hydre
local P = Hydre.Progression

P.TrainerData = {]]
for _, class in ipairs(classes) do
	local d = data[class]
	out[#out + 1] = ("\t%s = { at = %d, spells = {"):format(class, d.at or 0)
	for _, s in ipairs(d.spells) do
		out[#out + 1] = ("\t\t{ %q, %d, %d, %d, %d, %s },"):format(s[1], s[2], s[3], s[4], tonumber(s[5]) or 0,
			tipText(s[6]))
	end
	out[#out + 1] = "\t} },"
end
out[#out + 1] = "}"
-- coûts complets des rangs des techniques de familier (points d'apprentissage), relevés par Hydre
local ckeys = {}
for k in pairs(costs) do ckeys[#ckeys + 1] = k end
table.sort(ckeys)
out[#out + 1] = "\nP.BeastCosts = {"
for _, k in ipairs(ckeys) do out[#out + 1] = ("\t[%q] = %d,"):format(k, costs[k]) end
out[#out + 1] = "}"
added[#added + 1] = ("coûts des rangs du familier : %d"):format(#ckeys)
local f = assert(io.open(dataPath, "wb"))
f:write(table.concat(out, "\n") .. "\n")
f:close()
for _, line in ipairs(added) do print(line) end
print(("%d classe(s) dans %s"):format(#classes, dataPath))
