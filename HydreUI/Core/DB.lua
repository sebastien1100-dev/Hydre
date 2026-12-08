-- HydreUI : sauvegarde du compte (HydreUIDB), valeurs par défaut et migration de version.
local UI = _G.HydreUI

local DB = {}
UI.DB = DB

-- Numéro de schéma : monté quand la forme de la sauvegarde change, avec une migration ci-dessous.
local SCHEMA = 1

local DEFAULTS = {
	schema = SCHEMA,
	elements = {},  -- [clé] = true / false (absent : valeur par défaut de l'élément)
	settings = {},  -- [clé] = réglages de l'élément
	cvars = {},     -- [clé] = { [CVar] = valeur d'avant } : rendue quand l'élément est coupé (Core/Elements.lua)
	window = {},    -- position de la fenêtre de réglages (Core/Window.lua)
}

-- Migrations : MIGRATIONS[n] fait passer une sauvegarde du schéma n - 1 au schéma n.
local MIGRATIONS = {
	-- [2] = function(db) end,
}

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

function DB:Init()
	local db = _G.HydreUIDB
	if type(db) ~= "table" then db = {} end
	local from = tonumber(db.schema) or SCHEMA
	for n = from + 1, SCHEMA do
		if MIGRATIONS[n] then MIGRATIONS[n](db) end
	end
	fillDefaults(db, DEFAULTS)
	db.schema = SCHEMA
	_G.HydreUIDB = db
	UI.db = db
end
