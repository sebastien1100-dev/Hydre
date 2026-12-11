-- HydreUI : sauvegarde du compte (HydreUIDB), valeurs par défaut et migration de version.
local UI = _G.HydreUI

local DB = {}
UI.DB = DB

-- Numéro de schéma : monté quand la forme de la sauvegarde change, avec une migration ci-dessous.
local SCHEMA = 2

local DEFAULTS = {
	schema = SCHEMA,
	elements = {},  -- [clé] = true / false (absent : valeur par défaut de l'élément)
	settings = {},  -- [clé] = réglages de l'élément
	cvars = {},     -- [clé] = { [CVar] = valeur d'avant } : rendue quand l'élément est coupé (Core/Elements.lua)
	window = {},    -- position de la fenêtre de réglages (Core/Window.lua)
	money = {},     -- [« Nom - Royaume »] = { name, class, money, seen } : or de chaque perso (Sacs, 0.24.1)
	scale = { on = false, value = "pixel" },
	edit = { grid = true, gridSize = 16, snap = true }, -- mode édition (Core/EditMode.lua, 0.10.0) -- Scaling, rubrique Réglages (Core/Settings.lua) : « pixel » ou un nombre
}

-- Migrations : MIGRATIONS[n] fait passer une sauvegarde du schéma n - 1 au schéma n.
local MIGRATIONS = {
	-- 2 (0.5.0) : l'élément « Échelle de l'interface » devient le Scaling des Réglages ; son état et sa valeur sont
	-- repris.
	[2] = function(db)
		local on = type(db.elements) == "table" and db.elements.echelle
		local s = type(db.settings) == "table" and db.settings.echelle
		db.scale = { on = on == true, value = type(s) == "table" and s.scale or "pixel" }
		if type(db.elements) == "table" then db.elements.echelle = nil end
		if type(db.settings) == "table" then db.settings.echelle = nil end
	end,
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
