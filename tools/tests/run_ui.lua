---@diagnostic disable: undefined-global, lowercase-global -- outil hors du jeu (LuaJIT) : os, require, loadfile...
-- Tests hors du jeu du noyau d'HydreUI (LuaJIT), dans le même faux jeu que ceux d'Hydre (tools/tests/wow.lua).
-- Lancer : python tools/run_tests.py
local ROOT = (arg and arg[1]) or "."
package.path = ROOT .. "/tools/tests/?.lua;" .. package.path
local W = require("wow")

local FILES = {
	"HydreUI/Core/Init.lua",
	"HydreUI/Locales/frFR.lua",
	"HydreUI/Locales/enUS.lua",
	"HydreUI/Core/DB.lua",
	"HydreUI/Core/Elements.lua",
	"HydreUI/Core/Slash.lua",
}

-- CVars du faux jeu
local cvars = {}
_G.C_CVar = {
	GetCVar = function(name) return cvars[name] end,
	SetCVar = function(name, value) cvars[name] = tostring(value) end,
}

local combat = false
_G.InCombatLockdown = function() return combat end

-- Charge HydreUI à neuf ; register(UI) déclare des éléments avant la connexion. keepDB : garde la sauvegarde.
local function load(register, keepDB)
	local db = keepDB and _G.HydreUIDB or nil
	_G.HydreUI, _G.HydreUIDB = nil, db
	W.frames, W.hooks, W.timers, W.chat = {}, {}, {}, {}
	_G.SlashCmdList = {}
	for _, file in ipairs(FILES) do
		local chunk = assert(loadfile(ROOT .. "/" .. file))
		chunk("HydreUI", {})
	end
	if register then register(_G.HydreUI) end
	W.Fire("ADDON_LOADED", "HydreUI")
	W.Fire("PLAYER_LOGIN")
	W.Flush()
	return _G.HydreUI
end

local function slash(text)
	W.chat = {}
	_G.SlashCmdList.HYDREUI(text)
	return table.concat(W.chat, "\n")
end

local tests, failures = {}, 0
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

local function eq(actual, expected, what)
	if actual ~= expected then
		error(("%s : attendu « %s », obtenu « %s »"):format(what or "valeur", tostring(expected), tostring(actual)), 2)
	end
end

local function has(text, part, what)
	if not tostring(text):find(part, 1, true) then
		error(("%s : « %s » introuvable dans « %s »"):format(what or "texte", part, tostring(text)), 2)
	end
end

-- Élément d'essai : compte ses mises en place, change une CVar et s'inscrit à un évènement.
local function probe(key, opts)
	opts = opts or {}
	local count = { on = 0, off = 0 }
	local def = {
		key = key, name = "Essai " .. key, default = opts.default, reload = opts.reload,
		settings = { size = 10 },
		Enable = function(el)
			count.on = count.on + 1
			el:SetCVar("essaiCVar", "1")
			_G.HydreUI:On("PLAYER_TARGET_CHANGED", el, function() end)
		end,
		Disable = function() count.off = count.off + 1 end,
	}
	return def, count
end

local function registered(UI, event)
	for _, f in ipairs(W.frames) do
		if f.events[event] then return true end
	end
	return false
end

---------------------------------------------------------------------------
test("sans élément : /hui le dit, version et aide", function()
	local UI = load()
	eq(UI.db.schema, 1, "schéma de la sauvegarde")
	has(slash(""), "aucun élément")
	has(slash("version"), "version test")
	has(slash("aide"), "/hui on")
	has(slash("on minicarte"), "élément inconnu")
end)

test("élément coupé par défaut, allumé puis coupé : CVar rendue, évènements coupés", function()
	cvars.essaiCVar = "0"
	local def, count = probe("essai")
	local UI = load(function(UI) UI.Elements:Register(def) end)
	eq(count.on, 0, "pas allumé par défaut")
	eq(UI.db.settings.essai.size, 10, "réglages par défaut complétés")
	has(slash(""), "Essai essai (essai) : Désactivé")
	has(slash("on essai"), "Activé")
	eq(count.on, 1, "allumé")
	eq(cvars.essaiCVar, "1", "CVar changée")
	eq(registered(UI, "PLAYER_TARGET_CHANGED"), true, "évènement inscrit")
	has(slash("off essai"), "Désactivé")
	eq(count.off, 1, "coupé")
	eq(cvars.essaiCVar, "0", "CVar rendue")
	eq(UI.db.cvars.essai, nil, "plus rien de noté")
	eq(registered(UI, "PLAYER_TARGET_CHANGED"), false, "évènement coupé")
end)

test("allumé par défaut, et gardé d'une connexion à l'autre", function()
	local def, count = probe("parDefaut", { default = true })
	load(function(UI) UI.Elements:Register(def) end)
	eq(count.on, 1, "allumé au chargement")
	has(slash("off pardefaut"), "Désactivé") -- clé tapée en minuscules : trouvée quand même
	eq(count.off, 1, "coupé par la commande")
	local def2, count2 = probe("parDefaut", { default = true })
	load(function(UI) UI.Elements:Register(def2) end, true)
	eq(count2.on, 0, "reste coupé après une reconnexion")
end)

test("en combat : mis en place seulement à la fin du combat", function()
	local def, count = probe("combat")
	local UI = load(function(UI) UI.Elements:Register(def) end)
	combat = true
	UI.Elements:Set("combat", true)
	eq(count.on, 0, "rien en combat")
	combat = false
	W.Fire("PLAYER_REGEN_ENABLED")
	eq(count.on, 1, "allumé après le combat")
end)

test("élément qui demande un /reload pour être coupé", function()
	cvars.essaiCVar = "0"
	local def, count = probe("lourd", { default = true, reload = true })
	load(function(UI) UI.Elements:Register(def) end)
	local out = slash("off lourd")
	has(out, "/reload")
	eq(count.off, 0, "pas coupé à chaud")
	eq(cvars.essaiCVar, "0", "CVar déjà rendue")
end)

test("CVar restée notée (jeu arrêté brutalement) : rendue au chargement", function()
	cvars.essaiCVar = "0"
	local def = probe("brutal", { default = true })
	load(function(UI) UI.Elements:Register(def) end)
	eq(cvars.essaiCVar, "1", "changée")
	_G.HydreUIDB.elements.brutal = false -- coupé sans passer par Disable
	local def2 = probe("brutal", { default = true })
	load(function(UI) UI.Elements:Register(def2) end, true)
	eq(cvars.essaiCVar, "0", "rendue au chargement")
end)

---------------------------------------------------------------------------
for _, t in ipairs(tests) do
	W.Reset()
	combat = false
	local ok, err = pcall(t.fn)
	if ok then
		print("  ok   " .. t.name)
	else
		failures = failures + 1
		print("  ÉCHEC " .. t.name .. "\n       " .. tostring(err))
	end
end
print(("HydreUI : %d test(s), %d échec(s)"):format(#tests, failures))
os.exit(failures == 0 and 0 or 1)
