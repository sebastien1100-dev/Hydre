-- Lit la sauvegarde d'Hydre (HydreDB) et écrit Hydre/Modules/SavoirFaire/VendorData.lua : les objets vendus par les
-- marchands (relevés de Savoir-faire), fusionnés avec ceux déjà fournis. Lancé par tools/export_vendor.py (LuaJIT).
-- arg[1] : chemin de la sauvegarde (WTF\Account\<compte>\SavedVariables\Hydre.lua) ; arg[2] : fichier de données.
local saved, dataPath = arg[1], arg[2]
assert(saved and dataPath, "usage : luajit export_vendor.lua <Hydre.lua sauvegardé> <VendorData.lua>")

-- données déjà fournies (fichier généré : une table P.VendorData)
local P = {}
local chunk = loadfile(dataPath)
if chunk then
	_G.Hydre = { SavoirFaire = P }
	pcall(chunk)
end
local data = {}
for id, v in pairs(P.VendorData or {}) do data[id] = { price = v[1], who = v[2], zone = v[3] } end
local before = 0
for _ in pairs(data) do before = before + 1 end

assert(loadfile(saved))()
local settings = _G.HydreDB and _G.HydreDB.moduleSettings and _G.HydreDB.moduleSettings.savoirfaire
for id, v in pairs(settings and settings.vendor or {}) do
	if type(id) == "number" and type(v) == "table" and type(v.price) == "number" then
		data[id] = { price = v.price, who = v.who, zone = v.zone }
	end
end

local ids = {}
for id in pairs(data) do ids[#ids + 1] = id end
table.sort(ids)

local function str(s)
	if type(s) ~= "string" then return "nil" end
	return ("%q"):format(s)
end

local out = {
	"-- Hydre, module Savoir-faire : objets vendus par les marchands (prix à l'unité en cuivre, marchand, lieu).",
	"-- Fichier GÉNÉRÉ par tools/export_vendor.py à partir des relevés faits en jeu (sauvegarde d'Hydre du",
	"-- mainteneur) : ne pas modifier à la main. Sert tant qu'aucun perso du joueur n'a ouvert le marchand ; un relevé",
	"-- fait en jeu le remplace.",
	"-- [n° d'objet] = { prix, marchand, lieu }",
	"local Hydre = _G.Hydre",
	"local P = Hydre.SavoirFaire or {}",
	"Hydre.SavoirFaire = P",
	"",
	"P.VendorData = {",
}
for _, id in ipairs(ids) do
	local v = data[id]
	local price = math.floor(v.price * 1000 + 0.5) / 1000
	out[#out + 1] = ("\t[%d] = { %s, %s, %s },"):format(id, tostring(price), str(v.who), str(v.zone))
end
out[#out + 1] = "}"
local f = assert(io.open(dataPath, "wb")) -- "wb" : fins de ligne LF, même sous Windows
f:write(table.concat(out, "\n") .. "\n")
f:close()
print(("%s : %d objet(s) vendu(s) par des marchands (%d avant)"):format(dataPath, #ids, before))
