-- Hydre : sauvegardes (HydreDB pour le compte, HydreCharDB pour le perso),
-- valeurs par défaut et migration de version.
local Hydre = _G.Hydre

local DB = {}
Hydre.DB = DB

-- Numéro de schéma : monté quand la forme des sauvegardes change, avec une migration ci-dessous.
local SCHEMA = 2

local ACCOUNT_DEFAULTS = {
	schema = SCHEMA,
	dev = false,
	settings = {
		textSize = 12,     -- taille du texte (minimum fixé dans Réglages)
		scale = 1,         -- échelle de la fenêtre
		height = 640,      -- hauteur de la fenêtre (Core/Window.lua, 0.7.190)
		locked = false,    -- position et taille verrouillées
		minimap = { show = true, angle = 200 },
		editGrid = true,   -- mode édition : grille montrée,
		editGridSize = 16, -- sa taille (de 2 en 2),
		editSnap = true,   -- magnétisme
	},
	layout = {},           -- [clé] = { x, y, w, h } : place des éléments déplaçables (Core/EditMode.lua)
	window = {},           -- position de la fenêtre
	modules = {},          -- [clé] = true / false (absent : valeur par défaut du module)
	moduleSettings = {},   -- [clé] = réglages du module
	chars = {},            -- ["Nom-Royaume"] = fiche du perso (Core/Data.lua)
	itemNames = {},        -- [itemID] = nom de l'objet (Core/DataInventory.lua, pour la recherche)
	sellList = {},         -- [itemID] = { from, t, new } : liste « à vendre » du compte (voir plus bas, 0.7.77)
}

local CHAR_DEFAULTS = {
	schema = SCHEMA,
}

-- Migrations : MIGRATIONS[n] fait passer une sauvegarde du schéma n - 1 au schéma n.
local MIGRATIONS = {
	-- 0.7.77 : la liste « à vendre » du module Marchand passe dans le noyau (idée 20)
	[2] = function(db)
		local ms = type(db.moduleSettings) == "table" and db.moduleSettings.marchand
		if type(ms) ~= "table" or type(ms.sell) ~= "table" then return end
		db.sellList = type(db.sellList) == "table" and db.sellList or {}
		for id in pairs(ms.sell) do
			if type(id) == "number" then db.sellList[id] = db.sellList[id] or {} end
		end
		ms.sell = nil
	end,
}

-- Complète t avec les valeurs de defaults qui manquent (sans écraser l'existant).
local function fillDefaults(t, defaults)
	for k, v in pairs(defaults) do
		if type(v) == "table" then
			if type(t[k]) ~= "table" then t[k] = {} end
			fillDefaults(t[k], v)
		elseif t[k] == nil then
			t[k] = v
		end
	end
end

local function migrate(db)
	local from = tonumber(db.schema) or 0
	for n = from + 1, SCHEMA do
		if MIGRATIONS[n] then MIGRATIONS[n](db) end
	end
	db.schema = SCHEMA
end

function DB:Init()
	if type(_G.HydreDB) ~= "table" then _G.HydreDB = {} end
	if type(_G.HydreCharDB) ~= "table" then _G.HydreCharDB = {} end

	local account, char = _G.HydreDB, _G.HydreCharDB
	local isNew = account.schema == nil

	if not isNew then migrate(account) end
	if char.schema ~= nil then migrate(char) end

	-- réglage retiré en 0.7.132 (la couleur de classe est la couleur d'Hydre pour tous)
	if type(account.settings) == "table" then account.settings.accentClass = nil end
	fillDefaults(account, ACCOUNT_DEFAULTS)
	fillDefaults(char, CHAR_DEFAULTS)

	Hydre.db = account
	Hydre.charDB = char
end

-- Réglages propres à un module : Hydre.DB:ModuleSettings("cle", { valeurs par défaut })
function DB:ModuleSettings(key, defaults)
	local all = Hydre.db.moduleSettings
	if type(all[key]) ~= "table" then all[key] = {} end
	if defaults then fillDefaults(all[key], defaults) end
	return all[key]
end

---------------------------------------------------------------------------
-- Liste « à vendre » du compte (0.7.77, idée 20, docs/maquette-liste-a-vendre.png) : remplie par tous les modules
-- (Marchand, Désenchanter de Métiers...), vendue par Marchand. Hydre.db.sellList[itemID] = { from, t, new } ;
-- from : d'où vient l'objet ("de" : mis à vendre depuis Désenchanter, "notde" : ne peut pas être désenchanté, nil :
-- ajouté dans Marchand) ; new : pas encore vu chez un marchand.
---------------------------------------------------------------------------
function Hydre:IsMarkedSell(id)
	return id ~= nil and Hydre.db.sellList[id] ~= nil
end

function Hydre:MarkSell(id, from)
	if type(id) ~= "number" then return end
	Hydre.db.sellList[id] = { from = from, t = _G.time(), new = from ~= nil or nil }
end

function Hydre:UnmarkSell(id)
	if id then Hydre.db.sellList[id] = nil end
end

-- Un module peut-il proposer « à vendre » ? Seulement quand Marchand tourne (lui seul vend).
function Hydre:CanSell()
	local m = Hydre.Modules and Hydre.Modules:Get("marchand")
	return m ~= nil and m.running == true
end
