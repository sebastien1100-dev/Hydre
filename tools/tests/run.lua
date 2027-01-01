---@diagnostic disable: undefined-global, lowercase-global -- outil hors du jeu (LuaJIT) : os, require, loadfile...
-- Tests hors du jeu des données du compte d'Hydre (LuaJIT). Lancer : python tools/run_tests.py
-- Chaque test charge l'addon à neuf dans un faux jeu (tools/tests/wow.lua) ; HydreDB peut être gardé d'un chargement
-- à l'autre pour imiter un changement de perso.
local ROOT = (arg and arg[1]) or "."
package.path = ROOT .. "/tools/tests/?.lua;" .. package.path
local W = require("wow")

local FILES = {
	"Hydre/Core/Init.lua",
	"Hydre/Locales/frFR.lua",
	"Hydre/Locales/enUS.lua",
	"Hydre/Core/DB.lua",
	"Hydre/Core/Data.lua",
	"Hydre/Core/DataInventory.lua",
	"Hydre/Core/DataMail.lua",
	"Hydre/Core/DataProfessions.lua",
	"Hydre/Core/Fetch.lua",
	"Hydre/Core/Auctionator.lua", -- lien avec Auctionator (prix, listes d'achat)
	"Hydre/Core/Slash.lua",
	"Hydre/Core/EditMode.lua", -- mode édition (calculs de place et d'accroche)
	"Hydre/Modules/Personnages/Calc.lua", -- calculs du module Personnages (sans interface)
	"Hydre/Modules/Progression/Talents.lua", -- talents du module Progression (calculs sans interface)
	"Hydre/Modules/Progression/Trainer.lua", -- maître de classe du module Progression (calculs sans interface)
	"Hydre/Modules/Progression/XP.lua", -- XP du module Progression (calculs sans interface)
	"Hydre/Modules/Progression/Beast.lua", -- dressage du familier (calculs sans interface)
	"Hydre/Modules/SavoirFaire/Recipes.lua", -- recettes du module Savoir-faire (calculs sans interface)
	"Hydre/Modules/SavoirFaire/Plan.lua", -- plan pour monter un métier (calculs sans interface)
	"Hydre/Modules/SavoirFaire/GatherData.lua", -- table de départ des métiers de récolte
	"Hydre/Modules/SavoirFaire/Gather.lua", -- métiers de récolte (calculs sans interface)
	"Hydre/Modules/SavoirFaire/Disenchant.lua", -- désenchantement (calculs sans interface)
	"Hydre/Modules/Repaire/Stock.lua", -- sacs et banques du compte (calculs sans interface)
	"Hydre/Modules/Repaire/Stash.lua", -- où va chaque composant (calculs sans interface)
	"Hydre/Modules/Repaire/Gold.lua", -- centraliser l'or (calculs sans interface)
	"Hydre/Modules/Quetes/Quests.lua", -- quêtes du compte (calculs sans interface)
	"Hydre/Modules/Interface/Calc.lua", -- micro-menu (calculs sans interface)
	"Hydre/Modules/Marchand/Calc.lua", -- réassort (calculs sans interface)
	"Hydre/Modules/LFG/Calc.lua", -- recherche de groupe (calculs sans interface)
	"Hydre/Modules/Buffs/Calc.lua", -- buffs à la volée (calculs sans interface)
	"Hydre/Modules/Macros/Calc.lua", -- macros (calculs sans interface)
	"Hydre/Modules/Peche/Calc.lua", -- mode pêche (calculs sans interface)
}

-- Charge l'addon et connecte le perso de W.state. keepDB : garde les sauvegardes (changement de perso).
local function load(keepDB)
	local db = keepDB and _G.HydreDB or nil
	_G.Hydre, _G.HydreDB, _G.HydreCharDB = nil, db, nil
	W.frames, W.hooks, W.timers, W.chat = {}, {}, {}, {}
	_G.SlashCmdList = {}
	for _, file in ipairs(FILES) do
		local chunk = assert(loadfile(ROOT .. "/" .. file))
		chunk("Hydre", {})
		if file == "Hydre/Core/Init.lua" then
			-- thème : seulement ce que les fichiers de données utilisent (Core/Theme.lua crée des polices)
			_G.Hydre.Theme = { Wrap = function(_, text, _) return text end }
		end
	end
	W.Fire("ADDON_LOADED", "Hydre")
	W.Fire("PLAYER_LOGIN")
	W.Flush()
	return _G.Hydre
end

local function slash(text)
	W.chat = {}
	_G.SlashCmdList.HYDRE(text)
	return table.concat(W.chat, "\n")
end

---------------------------------------------------------------------------
-- Petit cadre de test
---------------------------------------------------------------------------
local tests, failures = {}, 0
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

local function eq(actual, expected, what)
	if actual ~= expected then
		error(("%s : attendu « %s », obtenu « %s »"):format(what or "valeur", tostring(expected), tostring(actual)), 2)
	end
end

local function has(text, part, what)
	if not tostring(text):find(part, 1, true) then
		error(("%s : « %s » ne contient pas « %s »"):format(what or "texte", tostring(text), part), 2)
	end
end

---------------------------------------------------------------------------
-- 1.1 Fiche des persos
---------------------------------------------------------------------------
test("mise en forme de l'or et des durées", function()
	local H = load()
	eq(H:FormatMoneyText(193887), "19 po 38 pa 87 pc", "or")
	eq(H:FormatMoneyText(0), "0 po 0 pa 0 pc", "or nul")
	eq(H:FormatDuration(400), "6 min", "minutes")
	eq(H:FormatDuration(24000), "6 h 40", "heures")
	eq(H:FormatDuration(300000), "3 j 11 h", "jours")
end)

test("fiche rangée sous le nom complet, royaume vide", function()
	local H = load()
	eq(H.Data:Key(), "Arsène Lupink-", "clé")
	local c = H.Data:Current()
	eq(c.name, "Arsène", "prénom")
	eq(c.fullName, "Arsène Lupink", "nom complet")
	eq(c.level, 16, "niveau")
	eq(c.money, 19387, "or")
	eq(c.zone, "Les Carmines", "zone")
end)

test("ancienne fiche sous le prénom seul reprise", function()
	load()
	_G.HydreDB.chars["Arsène-"] = _G.HydreDB.chars["Arsène Lupink-"]
	_G.HydreDB.chars["Arsène Lupink-"] = nil
	_G.HydreDB.chars["Arsène-"].played = 55800
	local H = load(true)
	eq(H.db.chars["Arsène-"], nil, "ancienne clé")
	eq(H.db.chars["Arsène Lupink-"].played, 55800, "temps de jeu repris")
end)

test("macros : texte « sort + cibles » (0.7.81)", function()
	local H = load()
	local M = H.Macros.Calc
	eq(M:Body("Soins rapides", { "mouseover", "target", "player" }, "help"),
		"#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] Soins rapides", "soin : survol, cible, soi")
	eq(M:Body("Châtiment", { "focus", "target", "player" }, "harm"),
		"#showtooltip\n/cast [@focus,harm,nodead][harm,nodead] Châtiment", "attaque : jamais sur soi")
	eq(M:Body("Cri psychique", {}, "any"), "#showtooltip\n/cast Cri psychique", "sans cible")
	eq(M:Kind(true, false) .. M:Kind(false, true) .. M:Kind(true, true), "helpharmany", "genre du sort")
	eq(M:FitName("Mot de pouvoir : Bouclier survol"), "Mot de pouvoir :", "nom coupé à 16")
	eq(#M:FitName("Dissipation éé magie"), 16, "16 octets au plus")
	eq(M:FitName("Soins rapides éclat"):sub(-1) ~= "\195", true, "jamais au milieu d'une lettre")
	local w = { mouseover = "survol", target = "cible", player = "soi" }
	eq(M:DefaultName("Soins", { "mouseover", "player" }, w), "Soins survol", "nom proposé")
	eq(M:Summary({ "mouseover", "target", "player" }, w), "survol » cible » soi", "résumé")
	eq(table.concat(M:Move({ "a", "b", "c" }, 2, -1), ","), "b,a,c", "monter")
	eq(table.concat(M:Move({ "a", "b", "c" }, 3, 1), ","), "a,b,c", "déjà en bas")
	local sp, tg, kd = M:Parse("#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] Soins rapides")
	eq(sp .. "|" .. table.concat(tg, ",") .. "|" .. kd, "Soins rapides|mouseover,target,player|help", "macro relue")
	sp, tg, kd = M:Parse(M:Body("Châtiment", { "focus", "target" }, "harm"))
	eq(sp .. "|" .. table.concat(tg, ",") .. "|" .. kd, "Châtiment|focus,target|harm", "aller-retour")
	eq(M:Parse("#showtooltip\n/cast [mod:shift] Soins"), nil, "pas une macro d'Hydre")
	eq(M:Parse("#showtooltip\r\n/cast [help,nodead][@player] Soins \n"), "Soins", "retours et fin de ligne tolérés")
	local body = M:Body("Coup de lame", { "mouseover", "target" }, "harm", { start = true, pet = true })
	eq(body, "#showtooltip\n/startattack [@mouseover,harm,nodead][harm,nodead]\n/petattack [@mouseover,harm,nodead][harm,nodead]\n/cast [@mouseover,harm,nodead][harm,nodead] Coup de lame", "attaque auto et familier")
	local _, tg2, _, o2 = M:Parse(body)
	eq(table.concat(tg2, ",") .. "|" .. tostring(o2.start) .. tostring(o2.pet), "mouseover,target|truetrue", "options relues")
	eq(M:Body("Soins", { "target" }, "help", { start = true }), "#showtooltip\n/cast [help,nodead] Soins", "jamais sur un sort d'ami")
	eq(M:Parse("/cast Soins\n/say coucou"), nil, "autre forme")
end)

test("macros : plusieurs sorts d'un seul appui (0.7.86)", function()
	local H = load()
	local M = H.Macros.Calc
	local seq = { { name = "Focalisation intérieure", kind = "any" }, { name = "Soins rapides", kind = "help" },
		{ name = "Rénovation", kind = "help" } }
	local body = M:Body("Soins rapides", { "mouseover", "player" }, "help", nil, seq)
	eq(body, "#showtooltip Soins rapides\n/cast Focalisation intérieure\n/cast [@mouseover,help,nodead][@player] Soins rapides\n/cast [@mouseover,help,nodead][@player] Rénovation", "sans cible, puis mêmes cibles")
	local sp, tg, kd, _, names = M:Parse(body)
	eq(sp .. "|" .. table.concat(tg, ",") .. "|" .. kd .. "|" .. table.concat(names, ","),
		"Soins rapides|mouseover,player|help|Focalisation intérieure,Soins rapides,Rénovation", "relue avec l'ordre")
	eq(M:Body("Soins", { "target" }, "help", nil, { { name = "Soins", kind = "help" } }),
		"#showtooltip\n/cast [help,nodead] Soins", "un seul sort : forme d'avant")
	eq(M:Parse("#showtooltip Soins\n/cast [help,nodead] Soins\n/cast [harm] Châtiment"), nil, "autres conditions : pas d'Hydre")
	eq(M:Parse("#showtooltip Autre\n/cast Soins\n/cast Châtiment"), nil, "sort principal absent")
	local b2 = M:Body("Coup", { "target" }, "harm", { start = true }, { { name = "Berserker", kind = "any" }, { name = "Coup", kind = "harm" } })
	eq(b2, "#showtooltip Coup\n/startattack [harm,nodead]\n/cast Berserker\n/cast [harm,nodead] Coup", "attaque auto d'abord")
	local s3, _, _, o3, n3 = M:Parse(b2)
	eq(s3 .. "|" .. tostring(o3.start) .. "|" .. #n3, "Coup|true|2", "relue avec l'attaque auto")
	eq(M:SameTargets("help", "help") and not M:SameTargets("any", "any") and not M:SameTargets("harm", "help"), true, "mêmes cibles")
end)

test("macros : améliorer une macro du perso (0.7.87)", function()
	local H = load()
	local M = H.Macros.Calc
	local kinds = { Charge = "harm", Soins = "help", Monture = "any" }
	local function kindOf(n) return kinds[n] end
	local a = M:Analyze("/cast Charge(Rang 2)", kindOf, "WARRIOR")
	local keys = {}
	for _, p in ipairs(a.props) do keys[#keys + 1] = p.key .. (p.on and "+" or "-") end
	eq(table.concat(keys, ","), "tip+,targets+,start+,rank-", "propositions du guerrier")
	eq(M:Improve(a, { tip = true, targets = true, start = true }),
		"#showtooltip\n/startattack [@mouseover,harm,nodead][harm,nodead]\n/cast [@mouseover,harm,nodead][harm,nodead] Charge(Rang 2)", "texte amélioré")
	eq(M:Improve(a, { rank = true }), "/cast Charge", "meilleur rang seul")
	local b = M:Analyze("#showtooltip\n/cast Soins", kindOf, "PRIEST")
	eq(#b.props .. b.props[1].key, "1targets", "soin : cibles seulement")
	eq(M:Improve(b, { targets = true }), "#showtooltip\n/cast [@mouseover,help,nodead][help,nodead][@player] Soins", "soin amélioré")
	eq(#M:Analyze("#showtooltip\n/cast Monture", kindOf, "PRIEST").props, 0, "rien à améliorer")
	eq(M:Analyze("/cast [mod:shift] Soins", kindOf, "PRIEST"), nil, "macro à conditions : rien proposé")
	eq(M:Analyze("/castsequence Soins, Charge", kindOf, "PRIEST"), nil, "autre forme")
	local known = {
		command = function(c) return c == "/cast" or c == "/use" or c == "/startattack" end,
		spell = function(n) return kinds[n] ~= nil end,
	}
	local function whats(body)
		local out = {}
		for _, e in ipairs(M:Check(body, known)) do out[#out + 1] = e.line .. ":" .. e.what .. (e.arg and ("=" .. tostring(e.arg)) or "") end
		return table.concat(out, " ")
	end
	eq(whats("#showtooltip\n/startattack\n/cast [@mouseover,harm,nodead][harm] Charge(Rang 2)"), "", "macro juste")
	eq(whats("/cats Charge"), "1:cmd=/cats", "commande inconnue")
	eq(whats("/cast Chrage"), "1:spell=Chrage", "sort inconnu")
	eq(whats("/cast [harm Charge"), "1:brackets", "crochet manquant")
	eq(whats("/cast [hram] Charge; Soins"), "1:cond=hram", "condition inconnue")
	eq(whats("/cast [nocombat,mod:alt,@focus] Soins; [target=player] Soins"), "", "no..., mod:, target=")
	eq(whats("/use 13\n#shwo\ncoucou"), "2:meta=#shwo 3:plain=coucou", "bijou, # et texte")
	eq(whats(string.rep("/cast Soins\n", 30)), "0:long=360", "trop longue")
	eq(whats("/\n/ cast Soins\n/cast Soins"), "1:cmd=/ 2:cmd=/ cast Soins", "« / » seul, sans planter")
end)

test("liste « à vendre » dans le noyau, reprise de celle de Marchand (0.7.77)", function()
	load()
	_G.HydreDB.schema = 1
	_G.HydreDB.sellList = nil
	_G.HydreDB.moduleSettings.marchand = { sell = { [20] = true, [21] = true }, keep = { [11] = true } }
	local H = load(true)
	eq(H.db.schema, 2, "schéma monté")
	eq(H:IsMarkedSell(20) and H:IsMarkedSell(21), true, "liste reprise")
	eq(H.db.moduleSettings.marchand.sell, nil, "ancienne liste retirée")
	eq(H.db.moduleSettings.marchand.keep[11], true, "« jamais vendre » gardé dans Marchand")
	H:MarkSell(30, "de")
	eq(H.db.sellList[30].from .. "," .. tostring(H.db.sellList[30].new), "de,true", "d'où il vient, tout juste ajouté")
	H:UnmarkSell(30)
	eq(H:IsMarkedSell(30), false, "retiré")
	eq(H:CanSell(), false, "Marchand pas chargé : pas de « à vendre » proposé")
end)

test("rien n'est relu à la déconnexion (fausses valeurs de Forever)", function()
	local H = load()
	W.state.money, W.state.xp, W.state.level = 0, 0, 15
	W.Fire("PLAYER_LOGOUT")
	local c = H.Data:Current()
	eq(c.money, 19387, "or")
	eq(c.level, 16, "niveau")
end)

test("or et XP suivis pendant le jeu", function()
	local H = load()
	W.state.money = 25000
	W.Fire("PLAYER_MONEY")
	eq(H.Data:Current().money, 25000, "or")
	W.Fire("PLAYER_LEVEL_UP", 17)
	eq(H.Data:Current().level, 17, "niveau de l'évènement")
end)

test("réparations : coût et objet le plus abîmé (0.7.144)", function()
	local H = load()
	local r = H.Data:RepairSummary({
		{ cur = 50, max = 100, cost = 171, name = "Casque" },
		{ cur = 18, max = 100, cost = 248, name = "Mantelet" },
		{ cur = 40, max = 40, name = "Bottes" },
		{ name = "Chemise" },
	})
	eq(r.cost, 419, "coût total")
	eq(r.worst, 18, "plus abîmé")
	eq(r.worstName, "Mantelet", "son nom")
	eq(r.avg, 56, "moyenne")
	eq(r.n, 3, "objets à durabilité")
	local none = H.Data:RepairSummary({})
	eq(none.cost, 0, "rien à réparer")
	eq(none.worst, 100, "rien d'abîmé")
	local dur = { [1] = { 30, 60 }, [3] = { 70, 70 } }
	_G.GetInventoryItemDurability = function(slot) local d = dur[slot]; if d then return d[1], d[2] end end
	_G.C_TooltipInfo = { GetInventoryItem = function(_, slot) return slot == 1 and { repairCost = 120 } or {} end }
	H.Data:ScanRepair()
	local c = H.Data:Current()
	eq(c.repair.cost, 120, "coût relevé")
	eq(c.repair.worst, 50, "durabilité relevée")
	_G.GetInventoryItemDurability, _G.C_TooltipInfo = nil, nil
end)

test("temps de jeu lu sur /played", function()
	local H = load()
	W.Fire("TIME_PLAYED_MSG", 55860, 3600)
	eq(H.Data:Current().played, 55860, "temps de jeu")
end)

test("un /reload garde l'heure de connexion et la séance en cours", function()
	local H = load()
	local start = H.Data:Current().lastLogin
	W.clock = W.clock + 3600
	W.Fire("PLAYER_LOGOUT")
	W.clock = W.clock + 5
	H = load(true)
	W.Fire("PLAYER_ENTERING_WORLD", false, true)
	local c = H.Data:Current()
	eq(c.lastLogin, start, "heure de connexion gardée")
	eq(#c.sessions, 1, "une seule séance")
	eq(c.sessions[1].s, start, "début de la séance gardé")
	-- vraie connexion (pas un /reload) : nouvelle séance
	W.clock = W.clock + 600
	H = load(true)
	W.Fire("PLAYER_ENTERING_WORLD", true, false)
	eq(H.Data:Current().lastLogin, W.clock, "nouvelle connexion")
	eq(#H.Data:Current().sessions, 2, "deux séances")
	W.clock = 1764400000
end)

test("deux persos : or du compte et pas de doublon", function()
	load()
	W.state.name, W.state.fullName, W.state.guid = "Bière", "Bière Bénite", "Player-1-0002"
	W.state.class, W.state.money, W.state.level = "PALADIN", 187037, 34
	local H = load(true)
	eq(#H.Data:Chars(), 2, "nombre de persos")
	eq(H.Data:AccountMoney(), 19387 + 187037, "or du compte")
	local out = slash("donnees")
	has(out, "Bière Bénite", "résumé")
	has(out, "Arsène Lupink", "résumé")
end)

test("mode captures : persos inventés à l'écran, vraies fiches intactes", function()
	load()
	W.state.name, W.state.fullName, W.state.guid = "Bière", "Bière Bénite", "Player-1-0002"
	W.state.class, W.state.money, W.state.level = "PALADIN", 187037, 34
	local H = load(true)
	local rogue, pala = H.db.chars["Arsène Lupink-"], H.db.chars["Bière Bénite-"]
	slash("demo")
	eq(H.Data:Demo(), true, "activé")
	eq(H.Data:DisplayName(rogue), "Félix Ombrelame", "voleur")
	eq(H.Data:DisplayName(pala), "Aube Lumière", "paladin")
	eq(H.Data:ShortName(pala), "Aube", "prénom")
	eq(pala.fullName, "Bière Bénite", "fiche intacte")
	local out = slash("donnees")
	has(out, "Aube Lumière", "résumé")
	if out:find("Bière", 1, true) then error("vrai nom encore affiché") end
	slash("demo")
	eq(H.Data:DisplayName(pala), "Bière Bénite", "coupé")
	eq(H.Data:ShortName(pala), "Bière", "prénom revenu")
end)

test("/hydre captures : chaque rubrique, cadre en pixels, réglages rendus", function()
	local H = load()
	-- écran 3440 x 1440, interface à l'échelle 0.8 (hauteur 960 unités), fenêtre à l'échelle 1 de l'interface
	_G.UIParent = { GetEffectiveScale = function() return 0.8 end }
	_G.GetPhysicalScreenSize = function() return 3440, 1440 end
	_G.GetScreenHeight = function() return 960 end
	local cvars, taken = { screenshotFormat = "jpeg" }, 0
	_G.C_CVar = { GetCVar = function(n) return cvars[n] end, SetCVar = function(n, v) cvars[n] = v end }
	_G.Screenshot = function()
		taken = taken + 1
		eq(cvars.screenshotFormat, "tga", "format pendant la série")
		eq(H.Data:Demo(), true, "persos inventés pendant la série")
	end
	local shown, selected = true, {}
	local frame = {
		IsShown = function() return shown end, GetEffectiveScale = function() return 0.8 end,
		GetLeft = function() return 100 end, GetRight = function() return 1100 end,
		GetTop = function() return 900 end, GetBottom = function() return 300 end,
	}
	H.Window = {
		frame = frame, current = "tresor", pages = { personnages = {}, tresor = {} },
		Create = function() end, Toggle = function() end,
		PageList = function() return { { key = "personnages", label = "P" }, { key = "tresor", label = "T" } } end,
		Select = function(self, key) selected[#selected + 1] = key; self.current = key end,
	}
	assert(loadfile(ROOT .. "/Hydre/Core/Dev.lua"))("Hydre", {})
	slash("captures")
	W.Flush()
	eq(taken, 2, "captures prises")
	local s = H.db.shots
	eq(#s, 2, "captures notées")
	eq(s[1].key, "personnages", "première rubrique")
	-- 1 unité à l'échelle 0.8 = 0.8 * 1440 / 768 = 1.5 px
	eq(s[1].rect.left, 150, "gauche")
	eq(s[1].rect.right, 1650, "droite")
	eq(s[1].rect.top, 1440 - 1350, "haut")
	eq(s[1].rect.bottom, 1440 - 450, "bas")
	eq(cvars.screenshotFormat, "jpeg", "format rendu")
	eq(H.Data:Demo(), false, "mode captures coupé à la fin")
	eq(selected[#selected], "tresor", "rubrique de départ rouverte")
end)

---------------------------------------------------------------------------
-- Fenêtre : taille à la souris
---------------------------------------------------------------------------
test("fenêtre : échelle par le coin, hauteur par le bord du bas", function()
	local H = load()
	assert(loadfile(ROOT .. "/Hydre/Core/Window.lua"))("Hydre", {})
	local Win = H.Window
	eq(Win:DragScale(1, 1000, 1000), 1, "sans bouger")
	eq(Win:DragScale(0.85, 1000, 1000), 0.85, "sans bouger, autre échelle")
	eq(Win:DragScale(1, 1000, 1120), 1.1, "par pas de 5 %")
	eq(Win:DragScale(1, 1000, 1120, nil, 0.25), 1.12, "sans cran pendant le glissé")
	eq(Win:DragScale(1, 1000, 5000), 1.4, "au plus 140 %")
	eq(Win:DragScale(1, 1000, -50), 0.6, "au moins 60 %")
	eq(Win:DragScale(1, 1000, 1400, 1.23), 1.2, "s'arrête au bord de l'écran")
	eq(Win:DragScale(1, 1000, 1400, 0.9), 1, "déjà au bord : ne grandit pas, ne rétrécit pas non plus")
	eq(Win:DragScale(1, 1000, 800, 0.9), 0.8, "au bord : peut rétrécir")
	eq(Win:FitHeight(nil, 1, 1000), 640, "hauteur de départ")
	eq(Win:FitHeight(300, 1, 1000), 640, "jamais plus courte")
	eq(Win:FitHeight(804.4, 1, 1000), 804, "unités entières")
	eq(Win:FitHeight(2000, 1.15, 1000), 869, "pas plus haute que l'écran")
	eq(Win:FitHeight(900, 1.61, 768), 640, "écran trop petit : hauteur de départ")
	eq(Win:ExtraRows(40), 0, "aucune ligne de plus au départ")
	Win.height = 740
	eq(Win:ExtraRows(40), 2, "deux lignes de plus")
end)

---------------------------------------------------------------------------
-- Mode édition : places et accroche
---------------------------------------------------------------------------
test("mode édition : place, accroche, où est l'élément", function()
	local H = load()
	local E = H.Edit
	-- écran 1000 x 600 ; cadre 200 x 100 dont le haut à droite est à (900, 500)
	local x, y = E.AnchorOf("TOPRIGHT", 700, 400, 200, 100, 1000, 600)
	eq(x, 400, "décalage x du point depuis le centre")
	eq(y, 200, "décalage y")
	local l, b = E.RectOf("TOPRIGHT", x, y, 200, 100, 1000, 600)
	eq(l, 700, "retour : gauche")
	eq(b, 400, "retour : bas")
	local cl, cb = E.RectOf("CENTER", 0, 0, 200, 100, 1000, 600)
	eq(cl, 400, "centré : gauche")
	eq(cb, 250, "centré : bas")
	-- accroche : le milieu (503) à 3 du milieu de l'écran (500)
	local d, hit = E.Snap({ 403, 503, 603 }, { 0, 500, 1000 }, 8, 16, 500)
	eq(d, -3, "accroché au milieu")
	eq(hit, 500, "cible atteinte")
	-- rien de proche : le bord gauche sur la grille (pas de 16 depuis le centre)
	d, hit = E.Snap({ 330, 430, 530 }, { 0, 500, 1000 }, 8, 16, 500)
	eq(d, -6, "grille : 330 » 324 (500 - 11 x 16)")
	eq(hit, nil, "pas de cible")
	d = E.Snap({ 330, 430, 530 }, { 0, 500, 1000 }, 8, 0, 500)
	eq(d, 0, "sans grille ni cible : ne bouge pas")
	eq(E.Where(0, -250, 1000, 600), "au centre, en bas de l'écran", "en mots")
	eq(E.Where(-400, 200, 1000, 600), "à gauche, en haut de l'écran", "en haut à gauche")
end)

---------------------------------------------------------------------------
-- 1.2 Sacs, banque, porté
---------------------------------------------------------------------------
test("objets liés relevés à part (ils ne s'envoient pas)", function()
	W.bags[0][1] = { 2589, 12, "Étoffe de lin" }
	W.bags[0][2] = { 15000, 1, "Branche simple", true }
	W.bags[0][3] = { 2589, 3, "Étoffe de lin", true }
	local H = load()
	W.Flush()
	local c = H.Data:Current()
	eq(c.inv.bags[2589], 15, "toute l'étoffe dans les sacs")
	eq(c.inv.bound.bags[15000], 1, "objet lié")
	eq(c.inv.bound.bags[2589], 3, "seulement la pile liée")
end)

test("sacs, porté et places libres", function()
	W.bags[0][1] = { 6948, 1, "Pierre de foyer" }
	W.bags[0][2] = { 2589, 12, "Étoffe de lin" }
	W.bags[0][3] = { 2589, 8, "Étoffe de lin" }
	W.worn[8] = { 2292, "Chaussures bordées de fourrure" }
	local H = load()
	W.Flush()
	local c = H.Data:Current()
	eq(c.inv.bags[2589], 20, "étoffe additionnée")
	eq(c.inv.worn[2292], 1, "porté")
	eq(c.slots.bags.free, 13, "places libres")
	eq(c.slots.bags.total, 16, "places en tout")
	has(slash("objet pierre de foyer"), "Pierre de foyer : 1 · Arsène Lupink 1 en sacs", "recherche")
	has(slash("objet " .. W.Link(2292, "Chaussures bordées de fourrure")), "1 porté(s)", "recherche par lien")
	has(slash("objet [Étoffe de lin]"), "20 en sacs", "recherche avec crochets")
	has(slash("objet etoffe"), "20 en sacs", "recherche sans accent ni majuscule")
	has(slash("objet ÉTOFFE"), "20 en sacs", "recherche en capitales accentuées")
	has(slash("objet zzz"), "aucun objet connu", "rien trouvé")
end)

test("banque relue seulement ouverte", function()
	local H = load()
	W.bank = { [-1] = { size = 28, [1] = { 2589, 5, "Étoffe de lin" } } }
	W.Fire("BANKFRAME_OPENED")
	W.Flush()
	local c = H.Data:Current()
	eq(c.inv.bank[2589], 5, "banque")
	eq(c.slots.bank.free, 27, "places libres en banque")
	W.Fire("BANKFRAME_CLOSED")
	W.bank = nil
	W.Fire("BAG_UPDATE_DELAYED")
	W.Flush()
	eq(c.inv.bank[2589], 5, "dernier relevé gardé")
end)

test("banque à onglets : le sac de composants n'est pas compté en banque", function()
	_G.Enum = { BagIndex = { ReagentBag = 5, CharacterBankTab_1 = 6, CharacterBankTab_2 = 7 } }
	local H = load()
	W.bags[5] = { size = 6, [1] = { 2589, 3, "Étoffe de lin" } }
	W.bank = { [-1] = { size = 28 }, [6] = { size = 48, [1] = { 2589, 5, "Étoffe de lin" } }, [7] = { size = 10 } }
	W.Fire("BANKFRAME_OPENED")
	W.Flush()
	local c = H.Data:Current()
	_G.Enum = nil
	eq(c.inv.bank[2589], 5, "banque : seulement l'onglet (pas le sac de composants)")
	eq(c.slots.bank.total, 58, "48 + 10 cases : les onglets seulement (pas le -1), lus une fois")
end)

test("sac de composants équipé compté dans le porté (0.7.114)", function()
	_G.Enum = { BagIndex = { ReagentBag = 5 } }
	W.worn[21] = { 4496, "Petit sac en soie" } -- sac 2
	W.worn[24] = { 30000, "Sac de composants" } -- sac de composants (5)
	local H = load()
	W.Flush()
	local c = H.Data:Current()
	_G.Enum = nil
	eq(c.inv.worn[4496], 1, "sac ordinaire porté")
	eq(c.inv.worn[30000], 1, "sac de composants porté")
end)

---------------------------------------------------------------------------
-- 1.3 Courrier
---------------------------------------------------------------------------
test("boîte aux lettres relevée", function()
	local H = load()
	W.inbox = {
		{ money = 120000, daysLeft = 4.5, items = { { 2589, 10, "Étoffe de lin" } } },
		{ money = 0, daysLeft = 29 },
	}
	W.Fire("MAIL_SHOW")
	W.Flush()
	local c = H.Data:Current()
	eq(c.mail.letters, 2, "lettres")
	eq(c.mail.money, 120000, "or joint")
	eq(c.mail.expires, W.clock + math.floor(4.5 * 86400), "expiration la plus proche")
	eq(c.inv.mail[2589], 10, "objet au courrier")
	has(slash("objet étoffe"), "10 au courrier", "recherche")
end)

test("courrier envoyé à un autre perso du compte", function()
	load()
	W.state.name, W.state.fullName, W.state.guid = "Bière", "Bière Bénite", "Player-1-0002"
	local H = load(true)
	W.send = { items = { { 2589, 3, "Étoffe de lin" } }, money = 5000 }
	W.Call("SendMail", "arsène lupink", "Sujet", "")
	W.Fire("MAIL_SEND_SUCCESS")
	local other = H.db.chars["Arsène Lupink-"]
	eq(other.inv.mail[2589], 3, "objet compté chez le destinataire")
	eq(other.mail.letters, 1, "lettre comptée")
	eq(other.mail.money, 5000, "or compté")
	-- envoi raté : rien n'est ajouté
	W.Call("SendMail", "Arsène Lupink", "Sujet", "")
	W.Fire("MAIL_FAILED")
	W.Fire("MAIL_SEND_SUCCESS")
	eq(other.mail.letters, 1, "envoi raté ignoré")
end)

test("journal des courriers : envoyées et reçues, par Hydre ou à la main (0.7.94)", function()
	load()
	W.state.name, W.state.fullName, W.state.guid = "Bière", "Bière Bénite", "Player-1-0002"
	local H = load(true)
	local function last() local l = H.db.mailLog or {} return l[#l] end
	local function items(e)
		local t = {}
		for _, it in ipairs(e.items) do t[#t + 1] = it.id .. "x" .. it.n end
		return table.concat(t, " ")
	end
	-- envoyée à un perso du compte, par Hydre
	W.send = { items = { { 2589, 3, "Étoffe de lin" } }, money = 5000 }
	H.Mail.byHydre = true
	W.Call("SendMail", "arsène lupink", "Sujet", "")
	H.Mail.byHydre = false
	eq(#(H.db.mailLog or {}), 0, "rien avant la confirmation du jeu")
	W.Fire("MAIL_SEND_SUCCESS")
	local e = last()
	eq(e.dir .. " " .. e.from .. " » " .. e.to .. " " .. items(e) .. " " .. e.money .. " " .. tostring(e.hydre),
		"out Bière Bénite- » Arsène Lupink- 2589x3 5000 true", "envoyée par Hydre")
	-- à la main, hors du compte ; envoi raté : rien
	W.send = { items = {}, money = 100 }
	W.Call("SendMail", "Tharn", "Sujet", "")
	W.Fire("MAIL_SEND_SUCCESS")
	e = last()
	eq(tostring(e.to) .. " " .. e.toName .. " " .. tostring(e.hydre), "nil Tharn nil", "à la main, hors du compte")
	W.Call("SendMail", "Tharn", "Sujet", "")
	W.Fire("MAIL_FAILED")
	W.Fire("MAIL_SEND_SUCCESS")
	eq(#H.db.mailLog, 2, "envoi raté : pas noté")
	-- reçue : un objet pris, puis un refusé (sacs pleins), puis tout le reste d'un coup
	W.inbox = { { sender = "Arsène Lupink", subject = "A", money = 2000,
		items = { { 2589, 10, "Étoffe de lin" }, { 2592, 4, "Étoffe de laine" } } },
		{ sender = "Hôtel des ventes", subject = "B", items = { { 2318, 5, "Cuir léger" } } } }
	W.Fire("MAIL_SHOW")
	W.Flush()
	W.Call("TakeInboxItem", 1, 1)
	table.remove(W.inbox[1].items, 1)
	W.Flush()
	e = last()
	eq(e.dir .. " " .. e.from .. " » " .. e.to .. " " .. items(e) .. " " .. e.money,
		"in Arsène Lupink- » Bière Bénite- 2589x10 0", "reçue : seulement l'objet pris")
	W.Call("TakeInboxItem", 2, 1)
	W.Flush()
	eq(#H.db.mailLog, 3, "sacs pleins : l'objet reste dans la lettre, rien de noté")
	W.Call("AutoLootMailItem", 1)
	table.remove(W.inbox, 1)
	W.Flush()
	e = last()
	eq(items(e) .. " " .. e.money, "2592x4 2000", "lettre vidée : le reste et l'or")
	-- prise juste avant de fermer la boîte : notée
	W.Call("TakeInboxMoney", 1)
	W.inbox[1].items = {}
	W.Fire("MAIL_CLOSED")
	e = last()
	eq(tostring(e.from) .. " " .. e.fromName .. " " .. items(e), "nil Hôtel des ventes 2318x5", "hors du compte, boîte fermée")
	-- recherche : perso ou objet, sans accents ; sens
	eq(#H.Mail:FindLog(nil, nil), 5, "toutes")
	eq(#H.Mail:FindLog("", "in"), 3, "reçues")
	eq(#H.Mail:FindLog("  ", "out"), 2, "envoyées")
	eq(#H.Mail:FindLog("tharn"), 1, "par perso hors du compte")
	eq(#H.Mail:FindLog("ETOFFE"), 3, "par objet, sans accents ni majuscules")
	eq(H.Mail:FindLog("arsène", "in")[1].items[1].id, 2592, "la plus récente d'abord")
	-- 60 jours
	H.Mail:AddLog({ dir = "out", items = {}, money = 1 }, W.clock + 61 * 86400)
	eq(#H.db.mailLog, 1, "plus de 60 jours : oubliées")
end)

---------------------------------------------------------------------------
-- 1.4 Métiers
---------------------------------------------------------------------------
test("métiers, client moderne", function()
	W.modern = {
		{ name = "Couture", rank = 120, max = 150, slot = 1 },
		{ name = "Enchantement", rank = 90, max = 150, slot = 2 },
		{ name = "Cuisine", rank = 75, max = 75, slot = 5 },
	}
	local H = load()
	W.Flush()
	local p = H.Data:Current().professions
	eq(p.Couture.rank, 120, "niveau")
	eq(p.Couture.max, 150, "maximum")
	eq(p.Couture.primary, true, "principal")
	eq(p.Cuisine.primary, false, "secondaire")
	local out = slash("donnees")
	has(out, "Couture 120 / 150, Enchantement 90 / 150, Cuisine 75 / 75", "résumé (principaux d'abord)")
end)

test("métiers, client classique (liste des compétences)", function()
	W.skillLines = {
		{ "Métiers", true, true },
		{ "Minage", false, nil, 60, 75 },
		{ "Compétences secondaires", true, true },
		{ "Pêche", false, nil, 30, 75 },
		{ "Armes", true, true },
		{ "Épées", false, nil, 80, 80 },
	}
	local H = load()
	W.Flush()
	local p = H.Data:Current().professions
	eq(p["Minage"].rank, 60, "métier principal")
	eq(p["Pêche"].primary, false, "métier secondaire")
	eq(p["Épées"], nil, "compétence d'arme écartée")
end)

test("métiers : section repliée ou lecture vide gardent l'ancien relevé", function()
	W.skillLines = {
		{ "Métiers", true, true },
		{ "Minage", false, nil, 60, 75 },
		{ "Compétences secondaires", true, true },
		{ "Pêche", false, nil, 30, 75 },
	}
	local H = load()
	W.Flush()
	-- section des métiers secondaires repliée : la pêche n'est plus lisible mais reste connue
	W.skillLines = {
		{ "Métiers", true, true },
		{ "Minage", false, nil, 61, 75 },
		{ "Compétences secondaires", true, false },
	}
	W.Fire("SKILL_LINES_CHANGED")
	W.Flush()
	local p = H.Data:Current().professions
	eq(p["Minage"].rank, 61, "niveau gagné")
	eq(p["Pêche"].rank, 30, "pêche gardée")
	-- liste vide (données pas prêtes) : rien n'est effacé
	W.skillLines = {}
	W.Fire("SKILL_LINES_CHANGED")
	W.Flush()
	eq(H.Data:Current().professions["Minage"].rank, 61, "relevé gardé")
end)

test("métiers : métier oublié retiré, même avec une section repliée (0.7.118)", function()
	W.skillLines = {
		{ "Métiers", true, true },
		{ "Minage", false, nil, 60, 75 },
		{ "Herboristerie", false, nil, 40, 75 },
		{ "Compétences secondaires", true, true },
		{ "Pêche", false, nil, 30, 75 },
	}
	local H = load()
	W.Flush()
	-- herboristerie oubliée, secondaires repliés : la pêche reste, l'herboristerie part
	W.skillLines = {
		{ "Métiers", true, true },
		{ "Minage", false, nil, 60, 75 },
		{ "Compétences secondaires", true, false },
	}
	W.Fire("SKILL_LINES_CHANGED")
	W.Flush()
	local p = H.Data:Current().professions
	eq(p["Herboristerie"], nil, "métier oublié retiré")
	eq(p["Pêche"].rank, 30, "pêche (section repliée) gardée")
end)

---------------------------------------------------------------------------
-- 2.1 Personnages : calculs
---------------------------------------------------------------------------
local HOUR, DAY = 3600, 86400

test("liste : perso en jeu en premier, puis par niveau", function()
	local H = load()
	local Calc = H.Personnages.Calc
	local chars = { a = { level = 34 }, b = { level = 17 }, c = { level = 12 }, d = { level = 2 } }
	local list = Calc:Sorted(chars, "b")
	eq(list[1].key, "b", "perso en jeu")
	eq(list[2].key, "a", "puis le plus haut niveau")
	eq(list[4].key, "d", "le plus bas en dernier")
	eq(Calc:Zone({ zone = "Marche de l'Ouest (Westfall)" }), "Marche de l'Ouest", "lieu sans parenthèses")
	eq(Calc:Zone({ zone = "Hurlevent" }), "Hurlevent", "lieu simple")
	eq(Calc:Zone({}), "?", "lieu inconnu")
end)

test("repos estimé : auberge, dehors, plein, prochain perso", function()
	local H = load()
	local Calc = H.Personnages.Calc
	local now = W.clock
	local inn = { level = 20, maxLevel = 60, xpMax = 1000, rested = 0, resting = true, lastSeen = now - 8 * HOUR }
	local out = { level = 20, maxLevel = 60, xpMax = 1000, rested = 0, resting = false, lastSeen = now - 32 * HOUR }
	local full = { level = 2, maxLevel = 60, xpMax = 1000, rested = 1500, lastSeen = now }
	local maxed = { level = 60, maxLevel = 60, xpMax = 0 }
	eq(Calc:RestPct(inn, now), 5, "auberge : 5 % en 8 h")
	eq(Calc:RestPct(out, now), 5, "dehors : 4 fois plus lent")
	local pct, isFull = Calc:RestPct(full, now)
	eq(pct, 150, "plafond")
	eq(isFull, true, "plein")
	eq(math.floor(Calc:TimeToFull(inn, now) / DAY + 0.5), 10, "temps avant le plein, en auberge (env. 10 j)")
	eq(Calc:TimeToFull(inn, now, true), Calc:TimeToFull({ level = 20, maxLevel = 60, xpMax = 1000, rested = 0,
		resting = true }, now, true), "perso en jeu : pas d'estimation, valeur du jeu")
	eq(Calc:TimeToFull({ level = 20, maxLevel = 60, xpMax = 1000, rested = 0, resting = false }, now, true), nil,
		"perso en jeu hors auberge : ne se remplit pas")
	local nFull, total, nextC = Calc:RestSummary({ inn = inn, out = out, full = full, maxed = maxed }, now, nil)
	eq(nFull, 1, "persos pleins")
	eq(total, 3, "niveau max pas compté")
	eq(nextC, inn, "prochain perso plein")
end)

test("rappels du compte : sortes, seuils, ordre, perso en jeu seul (0.7.177)", function()
	local H = load()
	local Calc = H.Personnages.Calc
	local now = W.clock
	local all = { mail = true, bags = true, talents = true, rest = true, prof = true, mailDays = 3, bagSlots = 4 }
	local chars = {
		a = { level = 20, maxLevel = 60, xpMax = 1000, rested = 0, lastSeen = now,
			mail = { letters = 2, expires = now + 12 * HOUR }, slots = { bags = { free = 10, total = 40 } },
			professions = { Forge = { rank = 150, max = 150 }, Minage = { rank = 120, max = 150 },
				Cuisine = { rank = 300, max = 300 } } },
		b = { level = 30, maxLevel = 60, xpMax = 1000, rested = 1500, lastSeen = now,
			mail = { letters = 1, expires = now + 2 * DAY }, slots = { bags = { free = 2, total = 40 } },
			talentPoints = 2 },
		c = { level = 40, maxLevel = 60, xpMax = 1000, rested = 0, lastSeen = now,
			mail = { letters = 1, expires = now + 5 * DAY }, slots = { bags = { free = 0, total = 40 } } },
		d = { level = 10, maxLevel = 60, xpMax = 1000, rested = 0, lastSeen = now,
			mail = { letters = 3, expires = now - HOUR } }, -- courrier déjà parti : pas de rappel
	}
	local list = Calc:Reminders(chars, now, "a", all)
	local got = {}
	for _, r in ipairs(list) do got[#got + 1] = r.kind .. ":" .. r.key .. (r.prof and (":" .. r.prof) or "") end
	eq(table.concat(got, " "), "mail:a bags:c mail:b bags:b talents:b rest:b prof:a:Forge",
		"urgents d'abord (courrier sous 1 j, sacs pleins), puis par sorte")
	eq(list[1].urgent, true, "courrier sous 1 j : urgent")
	eq(list[1].letters, 2, "nombre de lettres")
	all.mailDays, all.bagSlots, all.rest = 1, 1, false
	eq(#Calc:Reminders(chars, now, "a", all), 4, "seuils plus courts, repos coupé")
	all.onlyCurrent = true
	list = Calc:Reminders(chars, now, "b", all)
	eq(#list, 1, "seulement le perso en jeu")
	eq(list[1].kind, "talents", "ses talents")
	eq(#Calc:Reminders(chars, now, "a", {}), 0, "rien de coché : aucun rappel")
end)

test("or du compte sur 7 jours", function()
	local H = load()
	local Calc = H.Personnages.Calc
	local now = W.clock
	local function day(n) return os.date("%Y-%m-%d", now - n * DAY) end
	local chars = {
		a = { money = 50000, moneyLog = { [day(10)] = 10000, [day(3)] = 30000, [day(0)] = 50000 } },
		b = { money = 20000, moneyLog = { [day(0)] = 20000 } }, -- perso nouveau : pas un gain
	}
	local series, delta = Calc:MoneySeries(chars, now, 7)
	eq(#series, 8, "8 points")
	eq(series[1], 30000, "il y a 7 jours")
	eq(series[5], 50000, "il y a 3 jours")
	eq(series[8], 70000, "aujourd'hui")
	eq(delta, 40000, "écart sur 7 jours")
	eq(Calc:MoneyShort(31200), "3 po 12 pa", "montant court")
	eq(Calc:MoneyShort(-1250), "12 pa 50 pc", "montant court sans or")
	eq(H:FormatNumber(1284), "1 284", "milliers")
	eq(H:FormatNumber(12), "12", "petit nombre")
end)

test("trésor : écart par perso, courrier, ordre, axe de la courbe", function()
	local H = load()
	local Calc = H.Personnages.Calc
	local now = W.clock
	local function day(n) return os.date("%Y-%m-%d", now - n * DAY) end
	local chars = {
		a = { money = 187037, moneyLog = { [day(40)] = 100000, [day(0)] = 187037 }, mail = { money = 12000 } },
		b = { money = 25491, moneyLog = { [day(2)] = 25491 } },
		c = { money = 2271, mail = { money = 0 } },
	}
	eq(Calc:CharDelta(chars.a, now, 30), 87037, "gain sur 30 jours")
	eq(Calc:CharDelta(chars.b, now, 30), 0, "perso relevé depuis peu : pas de gain inventé")
	eq(Calc:FirstDay(chars), day(40), "premier jour relevé")
	local mail, n = Calc:MailMoney(chars)
	eq(mail, 12000, "or au courrier")
	eq(n, 1, "persos avec de l'or au courrier")
	local list = Calc:ByMoney(chars)
	eq(list[1].key, "a", "le plus riche en premier")
	eq(list[3].key, "c", "le plus pauvre en dernier")
	local lo, hi = Calc:GoldRange({ 125000, 215169 })
	eq(lo, 12, "axe : bas arrondi")
	eq(hi, 22, "axe : haut arrondi")
	lo, hi = Calc:GoldRange({ 50000, 50000 })
	eq(hi - lo, 1, "axe : courbe plate, écart minimal")
end)

test("temps de jeu des 7 derniers jours", function()
	local H = load()
	local Calc = H.Personnages.Calc
	local now = W.clock
	local chars = {
		a = { sessions = { { s = now - 2 * HOUR, e = now - HOUR }, { s = now - 9 * DAY, e = now - 8 * DAY } } },
		b = { sessions = { { s = now - 7 * DAY - HOUR, e = now - 7 * DAY + HOUR } } }, -- à cheval : moitié comptée
		c = { sessions = {} },
	}
	local total, n = Calc:WeekPlayed(chars, now)
	eq(total, 2 * HOUR, "temps de jeu")
	eq(n, 2, "persos joués")
end)

test("inventaire du compte : recherche, endroits, ordre", function()
	local H = load()
	local Calc = H.Personnages.Calc
	local names = { [1] = "Cuir léger", [2] = "Étoffe de lin", [3] = "Restes de cuir", [4] = "Pierre de foyer" }
	local chars = {
		a = { inv = { bags = { [1] = 26, [3] = 37, [4] = 1 }, mail = { [1] = 20 } } },
		b = { inv = { bank = { [1] = 40, [2] = 12 } } },
		c = { inv = { bags = { [3] = 20, [5] = 2 } } }, -- objet 5 : nom inconnu
	}
	local list = Calc:Inventory(chars, names, "CUIR")
	eq(#list, 2, "deux objets contiennent « cuir »")
	eq(list[1].name, "Cuir léger", "par nom")
	eq(list[1].total, 86, "total du compte")
	eq(list[1].owners[1].key, "a", "le plus pourvu en premier")
	eq(list[1].owners[1].by.mail, 20, "détail par endroit")
	eq(list[1].owners[2].by.bank, 40, "banque d'un autre perso")
	eq(#Calc:Inventory(chars, names, "etoffe"), 1, "accents ignorés")
	eq(#Calc:Inventory(chars, names, ""), 5, "sans texte : tous les objets")
	local bank = Calc:Inventory(chars, names, "cuir", "bank")
	eq(#bank, 1, "seulement la banque")
	eq(bank[1].total, 40, "total en banque")
	eq(#Calc:Inventory(chars, names, "xyz"), 0, "rien trouvé")
	local two = Calc:Inventory(chars, names, "Étoffe de lin ; Pierre de foyer ;")
	eq(#two, 2, "deux objets séparés par « ; »")
	eq(two[1].name, "Étoffe de lin", "premier objet")
	eq(two[2].name, "Pierre de foyer", "second objet")
	eq(#Calc:Inventory(chars, names, " ; "), 5, "séparateur seul : tous les objets")
	local picked = Calc:Inventory(chars, names, "", nil, { [2] = true, [4] = true })
	eq(#picked, 2, "objets glissés : seulement eux")
	eq(picked[2].name, "Pierre de foyer", "glissé (par nom)")
	eq(#Calc:Inventory(chars, names, "cuir", nil, { [4] = true }), 3, "objets glissés et texte tapé")
	eq(#Calc:Inventory(chars, names, "", nil, { [99] = true }), 0, "objet glissé absent du compte")
end)

test("progression : arbres, journal des talents, plan", function()
	local H = load()
	local Tal = H.Progression.Talents
	-- trois arbres séparés par de grands écarts, cases de 600 (relevé du paladin, 0.3.0)
	local nodes = {
		{ node = 1, name = "Focalisation", x = 1620, y = 2130, rank = 0, max = 5 },
		{ node = 2, name = "Lumière", x = 1020, y = 2730, rank = 0, max = 3 },
		{ node = 3, name = "Redoute", x = 6220, y = 2130, rank = 0, max = 5 },
		{ node = 4, name = "Bénédiction", x = 10280, y = 2130, rank = 5, max = 5 },
		{ node = 5, name = "Vengeance", x = 10280, y = 4530, rank = 1, max = 3 },
		{ node = 6, name = "Déviation", x = 9680, y = 2130, rank = 0, max = 5 },
	}
	local layout, n = Tal:Layout(nodes)
	eq(n, 3, "trois arbres")
	local byNode = {}
	for _, x in ipairs(layout) do byNode[x.node] = x end
	eq(byNode[2].tree, 1, "Sacré à gauche")
	eq(byNode[3].tree, 2, "Protection au milieu")
	eq(byNode[4].tree, 3, "Vindicte à droite")
	eq(byNode[1].col, 1, "colonne dans l'arbre")
	eq(byNode[2].row, 1, "rangée")
	eq(byNode[5].row, 4, "rangée 5")
	eq(byNode[4].col, 1, "colonne relative au bord de l'arbre")
	-- talent isolé loin à droite (4e « arbre ») : écarté, il reste 3 arbres
	local extra = {}
	for _, x in ipairs(nodes) do extra[#extra + 1] = x end
	extra[#extra + 1] = { node = 99, name = "Isolé", x = 14000, y = 2130, rank = 0, max = 5 }
	local lay4, n4 = Tal:Layout(extra)
	eq(n4, 3, "toujours 3 arbres")
	eq(#lay4, #nodes, "le talent isolé est écarté")

	-- premier relevé : ce qui est pris l'a été avant Hydre
	local m = {}
	local data = { spent = 6, free = 0, nodes = nodes }
	local c = { played = 3600, playedAt = 1000, sessions = { { s = 900, e = 2000 } } }
	local _, fresh = Tal:Record(m, data, 15, 2000, c)
	eq(#fresh, 0, "premier relevé : pas d'étape")
	eq(m.before.spent, 6, "points d'avant Hydre")
	-- un rang pris
	nodes[5].rank = 2
	data.spent = 7
	_, fresh = Tal:Record(m, data, 16, 2500, c)
	eq(#fresh, 1, "un rang pris")
	eq(m.journal[1].name, "Vengeance", "talent noté")
	eq(m.journal[1].rank, 2, "rang noté")
	eq(m.journal[1].level, 16, "niveau noté")
	eq(m.journal[1].played, 3600 + 1000, "temps de jeu estimé (dernier /played + séance)")
	-- relevé vide pas prêt : rien ne bouge
	_, fresh = Tal:Record(m, { spent = 0, free = 0, nodes = {} }, 16, 2600, c)
	eq(#fresh, 0, "relevé pas prêt ignoré")
	eq(m.spent, 7, "rangs gardés")

	-- plan : un point par niveau dès le 10 ; règles des arbres (5 points par rangée, prérequis au maximum)
	local plan = { name = "Vindicte", steps = {} }
	eq(Tal:AddStep(plan, 5, layout), false, "rangée 5 fermée sans 20 points dans l'arbre")
	eq(Tal:AddStep(plan, 4, layout), true, "ajout")
	for _ = 1, 4 do Tal:AddStep(plan, 4, layout) end
	local ok, why = Tal:AddStep(plan, 4, layout)
	eq(ok, false, "pas plus que le rang maximum")
	eq(why.kind, "max", "raison : rang maximum")
	ok, why = Tal:CanAdd(layout, plan, 5)
	eq(ok, false, "rangée encore fermée")
	eq(why.need, 20, "raison : 20 points dans l'arbre")
	for _ = 1, 5 do Tal:AddStep(plan, 6, layout) end -- Déviation 5/5 : 10 points dans l'arbre
	layout[#layout + 1] = { node = 7, name = "Sceau", tree = 3, col = 2, row = 2, max = 1, edges = { 8 } }
	layout[#layout + 1] = { node = 8, name = "Repentir", tree = 3, col = 2, row = 3, max = 3, edges = {} }
	layout[#layout + 1] = { node = 9, name = "Aura", tree = 3, col = 0, row = 2, max = 5, edges = {} }
	for _ = 1, 5 do Tal:AddStep(plan, 9, layout) end -- 15 points : rangée 4 ouverte
	ok, why = Tal:CanAdd(layout, plan, 8)
	eq(ok, false, "prérequis manquant")
	eq(why.kind, "prereq", "raison : prérequis")
	eq(why.node, 7, "prérequis : Sceau")
	eq(Tal:AddStep(plan, 7, layout), true, "prérequis pris")
	eq(Tal:AddStep(plan, 8, layout), true, "talent ouvert par son prérequis")
	local full = { steps = {} }
	for i = 1, 51 do full.steps[i] = 999 end
	local okF, whyF = Tal:CanAdd(layout, full, 4)
	eq(okF, false, "pas plus de 51 points dans un plan")
	eq(whyF.kind, "full", "raison : plan complet")
	-- trait donné dans les deux sens (talent du dessous qui « pointe » vers celui du dessus) : pas un prérequis
	layout[#layout].edges = { 7 }
	eq((Tal:CanAdd(layout, { steps = { 4, 4, 4, 4, 4, 6, 6, 6, 6, 6, 9, 9, 9, 9, 9 } }, 7)), true,
		"le talent du dessous n'est jamais un prérequis")
	-- étapes à venir : celles que le perso n'a pas encore (Bénédiction 5/5 déjà prise)
	local up = Tal:Upcoming(plan, m.ranks)
	eq(up[1].node, 6, "prochaine étape : Déviation")
	eq(up[1].rank, 1, "rang visé")
	eq(up[1].level, 15, "niveau de l'étape (6e point)")
	eq(Tal:Planned(plan)[4], 5, "points prévus par nœud")
	-- curseur « Points dépensés » : le plan au niveau choisi (une étape par niveau dès le 10)
	local early = Tal:PlanAt(plan, 12)
	eq(#early.steps, 3, "niv. 12 : trois étapes")
	eq(early.steps[3], plan.steps[3], "les premières, dans l'ordre")
	eq(Tal:PlanAt(plan, 9).steps[1], nil, "avant le niv. 10 : rien")
	eq(Tal:PlanAt(plan, 60), plan, "tout le plan : le plan lui-même")
end)

test("progression : maître, un rang deviné en double est retiré (même sort, même niveau)", function()
	local H = load()
	local Tr = H.Progression.Trainer
	local db = { trainer = { SHAMAN = { spells = {
		["Totem de Peau de pierre#1"] = { name = "Totem de Peau de pierre", rank = 1, level = 14, cost = 900 },
		["Totem de Peau de pierre#2"] = { name = "Totem de Peau de pierre", rank = 2, level = 14, cost = 900 },
		["Totem de Peau de pierre#3"] = { name = "Totem de Peau de pierre", rank = 3, level = 24, cost = 3400 },
		["Totem de Séisme#0"] = { name = "Totem de Séisme", rank = 0, level = 18, cost = 2000 },
	} } }, trainerChars = {}, skips = {} }
	local sum = Tr:Summary(db, "SHAMAN", "nestor", 10)
	local names = {}
	for _, row in ipairs(sum.levels) do
		for _, sp in ipairs(row.spells) do names[#names + 1] = sp.key end
	end
	eq(table.concat(names, ","), "Totem de Peau de pierre#2,Totem de Séisme#0,Totem de Peau de pierre#3",
		"le faux rang 1 du niveau 14 a disparu")
	eq(db.trainer.SHAMAN.spells["Totem de Peau de pierre#1"], nil, "retiré du relevé")
	-- données livrées avec l'addon : même nettoyage
	H.Progression.TrainerData = { HUNTER = { at = 1, spells = {
		{ "Aspect du faucon", 1, 28, 100, 0 }, { "Aspect du faucon", 3, 28, 100, 0 },
		{ "Aspect du faucon", 2, 38, 200, 0 }, { "Aspect du faucon", 4, 38, 200, 0 } } } }
	local cat = Tr:Catalog({ trainer = {}, trainerChars = {}, skips = {} }, "HUNTER")
	local keys = {}
	for k in pairs(cat.spells) do keys[#keys + 1] = k end
	table.sort(keys)
	eq(table.concat(keys, ","), "Aspect du faucon#3,Aspect du faucon#4", "données livrées nettoyées")
end)

test("progression : maître de classe (relevé, sorts sautés, coûts, achats)", function()
	local H = load()
	local Tr = H.Progression.Trainer
	eq(Tr:Rank("Rang 3"), 3, "rang en français")
	eq(Tr:Rank("Rank 2"), 2, "rang en anglais (le serveur mélange)")
	eq(Tr:Rank(""), 0, "sort sans rang")
	local db = { trainer = {}, trainerChars = {}, skips = {} }
	local services = {
		{ index = 1, name = "Sceau de fureur", rank = 3, category = "available", level = 26, cost = 5490 },
		{ index = 2, name = "Bouclier divin", rank = 1, category = "available", level = 34, cost = 9900 },
		{ index = 3, name = "Sceau de fureur", rank = 4, category = "unavailable", level = 34, cost = 9900 },
		{ index = 4, name = "Bouclier sacré", rank = 2, category = "unavailable", level = 40, cost = 13500 },
		{ index = 5, name = "Sceau de fureur", rank = 5, category = "unavailable", level = 42, cost = 14400 },
	}
	Tr:Record(db, "PALADIN", "bb", services, 34, 1000)
	-- sort appris avant la visite (pas listé, niveau 30) : connu du catalogue d'un autre perso
	db.trainer.PALADIN.spells["Exorcisme#2"] = { name = "Exorcisme", rank = 2, level = 28, cost = 7200 }
	local talents = { ["Bouclier sacré"] = false } -- talent ni appris ni prévu
	local sum = Tr:Summary(db, "PALADIN", "bb", 34, talents)
	eq(sum.now.n, 3, "à apprendre maintenant (niv. 34 et moins)")
	eq(sum.now.cost, 5490 + 9900 + 9900, "coût maintenant")
	eq(sum.total.n, 4, "choisis jusqu'au 60 (sans le sort de talent)")
	eq(#sum.levels, 4, "niveaux 26, 34, 40, 42 (Exorcisme 28 déjà appris)")
	eq(sum.levels[3].spells[1].state, "talent", "sort de talent pas compté")
	-- sauter un rang : les rangs suivants aussi ; reprendre : les rangs précédents aussi
	db.skips.PALADIN = {}
	Tr:ToggleSkip(db.skips.PALADIN, db.trainer.PALADIN.spells, "Sceau de fureur#4")
	eq(db.skips.PALADIN["Sceau de fureur#4"], true, "rang 4 sauté")
	eq(db.skips.PALADIN["Sceau de fureur#5"], true, "rang 5 sauté avec")
	eq(db.skips.PALADIN["Sceau de fureur#3"], nil, "rang 3 gardé")
	sum = Tr:Summary(db, "PALADIN", "bb", 34, talents)
	eq(sum.saved.n, 2, "deux sorts sautés")
	eq(sum.saved.cost, 9900 + 14400, "économie")
	Tr:ToggleSkip(db.skips.PALADIN, db.trainer.PALADIN.spells, "Sceau de fureur#5", true)
	eq(db.skips.PALADIN["Sceau de fureur#5"], nil, "Maj-clic : ce rang seul repris")
	eq(db.skips.PALADIN["Sceau de fureur#4"], true, "le rang 4 reste sauté")
	-- achats : disponibles, choisis, du moins cher au plus cher, sans dépasser l'or
	local list, left, spent = Tr:BuyList(services, db.skips.PALADIN, talents, 10000)
	eq(#list, 1, "un seul sort dans l'or")
	eq(list[1].name, "Sceau de fureur", "le moins cher d'abord")
	eq(#left, 1, "un sort attend l'or")
	eq(spent, 5490, "dépense")
	-- rangs manquants (maître du démoniste) : déduits des rangs d'avant, relevé ou déjà connus
	local fixed = Tr:FixRanks({
		{ name = "Trait de l'ombre", rank = 6, level = 44, category = "unavailable" },
		{ name = "Trait de l'ombre", rank = 0, level = 52, category = "unavailable" },
		{ name = "Trait de l'ombre", rank = 0, level = 60, category = "unavailable" },
		{ name = "Bannir", rank = 0, level = 28, category = "available" },
	}, { ["Trait de l'ombre#5"] = { name = "Trait de l'ombre", rank = 5, level = 38 } })
	eq(fixed[2].rank, 7, "rang déduit après le 6")
	eq(fixed[3].rank, 8, "rang suivant")
	eq(fixed[3].raw, 0, "rang lu gardé pour l'achat")
	eq(fixed[4].rank, 0, "sort à un seul rang : sans rang")
	-- maître des familiers, grimoires des démons (3.2b)
	eq(Tr:IsPetTrainer({ { name = "Grondement" }, { name = "Résistance au Feu" } }), true, "maître des familiers")
	eq(Tr:IsPetTrainer({ { name = "Grondement" }, { name = "Tir des arcanes" } }), false, "maître de classe")
	local gname, grank = Tr:ParseGrimoire("Grimoire d'Eclair de feu (rang 2)")
	eq(gname, "Eclair de feu", "grimoire : sort")
	eq(grank, 2, "grimoire : rang")
	eq(select(1, Tr:ParseGrimoire("Grimoire de Pacte de sang (rang 4)")), "Pacte de sang", "grimoire « de »")
	eq(Tr:ParseGrimoire("Pierre de foyer"), nil, "pas un grimoire")
	eq(Tr:DemonOf("Eclair de feu"), "IMP", "démon trouvé sans accent")
	eq(Tr:DemonOf("Tourment"), "VOIDWALKER", "marcheur du Vide")
	Tr:RecordGrimoires(db, "WARLOCK_DEMON", {
		{ name = "Eclair de feu", rank = 2, level = 8, cost = 100, item = 16302 },
		{ name = "Eclair de feu", rank = 3, level = 18, cost = 1500, item = 16316 },
		{ name = "Tourment", rank = 1, level = 10, cost = 500, item = 1 },
	}, 1000)
	local dsum = Tr:Summary(db, "WARLOCK_DEMON", "sl", 14, nil, {
		known = { ["Eclair de feu#2"] = true },
		group = function(sp) local d, o = Tr:DemonOf(sp.name) return d, d, o end,
	})
	eq(#dsum.levels, 2, "deux démons")
	eq(dsum.levels[1].label, "IMP", "diablotin d'abord")
	eq(#dsum.levels[1].spells, 1, "rang 2 appris : il reste le rang 3")
	eq(dsum.now.n, 1, "Tourment (niv. 10) à acheter maintenant")
	-- grimoire relu avant que le jeu ait chargé l'objet : niveau inconnu, celui d'avant est gardé (0.7.102)
	Tr:RecordGrimoires(db, "WARLOCK_DEMON", { { name = "Tourment", rank = 1, level = nil, cost = 500, item = 1 },
		{ name = "Tourment", rank = 2, level = nil, cost = 900, item = 2 } }, 1100)
	eq(db.trainer.WARLOCK_DEMON.spells["Tourment#1"].level, 10, "niveau inconnu : relevé d'avant gardé")
	eq(db.trainer.WARLOCK_DEMON.spells["Tourment#2"].level, 0, "jamais vu : 0 en attendant")
	Tr:RecordGrimoires(db, "WARLOCK_DEMON", { { name = "Tourment", rank = 2, level = 20, cost = 900, item = 2 } }, 1200)
	eq(db.trainer.WARLOCK_DEMON.spells["Tourment#2"].level, 20, "objet chargé : vrai niveau")
	-- anciens relevés du chasseur : techniques du familier rangées à part
	db.trainer.HUNTER = { spells = { ["Grondement#4"] = { name = "Grondement", rank = 4, level = 30, cost = 1600 },
		["Visée#2"] = { name = "Visée", rank = 2, level = 12, cost = 400 } } }
	eq(Tr:SplitPetSkills(db), 1, "une technique déplacée")
	eq(db.trainer.HUNTER.spells["Grondement#4"], nil, "plus dans les sorts du chasseur")
	eq(db.trainer.HUNTER_PET.spells["Grondement#4"].cost, 1600, "dans le familier")
	eq(db.trainer.HUNTER.spells["Visée#2"] ~= nil, true, "sort du chasseur gardé")
	-- sorts fournis avec l'addon : servent tant que le joueur n'a pas relevé le maître de la classe
	H.Progression.TrainerData = { MAGE = { at = 1, spells = { { "Éclair de givre", 2, 8, 200, 0 } } } }
	local cat = Tr:Catalog(db, "MAGE")
	eq(cat and cat.shipped, true, "données fournies utilisées")
	eq(cat.spells["Éclair de givre#2"].cost, 200, "prix fourni")
	eq(Tr:Catalog(db, "PALADIN").shipped, nil, "relevé du joueur prioritaire")
	eq(Tr:Summary(db, "MAGE", "zz", 4, {}).total.n, 1, "résumé sur les données fournies")
end)

test("progression : XP (gains, passage de niveau, quêtes, rythme)", function()
	local H = load()
	local X = H.Progression.XP
	local db = { xp = {} }
	local e = X:Entry(db, "bb")
	local now = W.clock
	eq(X:Record(e, 34, 1000, 40000, now, 1), 0, "premier relevé : pas de gain")
	eq(X:Record(e, 34, 1800, 40000, now, 1), 800, "gain simple")
	eq(X:Record(e, 34, 500, 40000, now, 1), 38200 + 500, "XP repartie à zéro avant le nouveau niveau")
	eq(e.last.level, 35, "niveau suivant supposé")
	eq(X:Record(e, 35, 900, 42000, now, 1), 400, "le jeu donne ensuite le nouveau niveau : pas de doublon")
	eq(X:Record(e, 36, 100, 44000, now, 1), (42000 - 900) + 100, "passage de niveau donné par le jeu")
	eq(e.session.xp, 800 + 38700 + 400 + 41200, "XP de la séance")
	X:Record(e, 36, 200, 44000, now, 2)
	eq(e.session.xp, 100, "nouvelle séance : repart de zéro")
	X:Quest(e, 5000, now)
	local d = e.days[X:Day(now)]
	eq(d.quest, 5000, "XP des quêtes du jour")
	-- passages de niveau : temps de jeu passé au niveau
	X:LevelUp(e, 35, now, nil, 7000)
	eq(e.levels[1].played, 7000, "premier passage : temps donné par le jeu")
	X:LevelUp(e, 36, now + 100, 20000, nil)
	eq(e.levels[2].played, nil, "temps inconnu sans repère")
	X:LevelUp(e, 37, now + 200, 26000, nil)
	eq(e.levels[3].played, 6000, "temps entre deux passages")
	-- rythme sur 7 jours : XP / temps de jeu
	local sessions = { { s = now - 2 * 3600, e = now } }
	local xp, share, rate = X:Week(e, sessions, now)
	eq(xp, d.xp, "XP de la semaine")
	eq(rate, math.floor(d.xp / 7200 * 3600 + 0.5), "XP par heure")
	eq(share > 0, true, "part des quêtes")
	eq(X:TimeToLevel({ xp = 1000, xpMax = 11000 }, 5000), 7200, "temps avant le niveau (10 000 XP à 5 000/h)")
	eq(#X:Days(e, sessions, now, 14), 14, "14 jours")
	-- tout le compte : XP de chaque perso par jour, semaine, niveaux
	local e2 = X:Entry(db, "sl")
	e2.days[X:Day(now)] = { xp = 3000, quest = 1000 }
	e2.levels = { { level = 14, at = now - 50 } }
	local chars = { bb = { class = "PALADIN", sessions = sessions }, sl = { class = "WARLOCK", sessions = {} } }
	local days, week = X:Account(db, chars, now, 14)
	eq(#days[14].parts, 2, "aujourd'hui : deux persos")
	eq(days[14].parts[1].key, "bb", "rangés par classe (PALADIN avant WARLOCK)")
	eq(days[14].xp, d.xp + 3000, "XP du jour sur le compte")
	eq(week.chars, 2, "persos qui ont gagné de l'XP")
	eq(week.levels, 4, "niveaux gagnés sur 7 jours (3 + 1)")
	local all = X:AccountLevels(db, chars)
	eq(all[1].level, 37, "niveau le plus récent en premier")
end)

test("progression : barre d'XP (parts de la barre, XP par heure de la séance)", function()
	local H = load()
	local X = H.Progression.XP
	local d, r, q = X:BarParts(15700, 34100, 4300, 5200)
	eq(math.floor(d * 1000), 460, "XP faite")
	eq(math.floor(r * 34100 + 0.5), 4300, "repos à la suite")
	eq(math.floor(q * 34100 + 0.5), 5200, "quêtes à rendre à la suite")
	d, r, q = X:BarParts(30000, 34100, 8000, 3000)
	eq(math.floor(q * 34100 + 0.5), 3000, "quêtes à rendre d'abord (0.7.161)")
	eq(math.floor((d + q + r) * 34100 + 0.5), 34100, "repos rogné au bout de la barre")
	d, r, q = X:BarParts(30000, 34100, 0, 8000)
	eq(math.floor((d + q) * 34100 + 0.5), 34100, "quêtes rognées au bout de la barre")
	eq(r, 0, "plus de place pour le repos")
	d, r, q = X:BarParts(100, 0, 50, 50)
	eq(d + r + q, 0, "niveau sans XP (maximum) : barre vide")
	eq(X:SessionRate(8450, 42 * 60), math.floor(8450 / 2520 * 3600 + 0.5), "XP par heure de la séance")
	eq(X:SessionRate(8450, 300), nil, "moins de 10 minutes : pas de rythme")
	eq(X:SessionRate(0, 3600), nil, "rien gagné : pas de rythme")
	-- durée de la dernière séance (0.7.108) : jusqu'à maintenant si connecté, jusqu'à sa fin sinon
	local ss = { { s = 1000, e = 2000 }, { s = 5000, e = 6800 } }
	eq(X:SessionLength(ss, 9000, true), 4000, "perso connecté : jusqu'à maintenant")
	eq(X:SessionLength(ss, 300000, false), 1800, "autre perso : jusqu'à la fin de sa séance")
	eq(X:SessionLength({}, 9000, false), 0, "aucune séance")
end)

test("pêche : appât, canne, niveau, double-clic, rappels, réglages du jeu", function()
	local H = load()
	local C = H.Peche.Calc
	eq(C:BestLure({}), nil, "aucun appât dans les sacs")
	local id, bonus = C:BestLure({ [6530] = 3, [6533] = 1, [6529] = 9 })
	eq(id, 6533, "le meilleur appât des sacs")
	eq(bonus, 100, "son bonus")
	eq(C:BestLure({ [6533] = 0, [6530] = 2 }), 6530, "un appât à 0 n'est pas proposé")
	eq(C:IsPole(2, 20), true, "canne à pêche")
	eq(C:IsPole(2, 7), false, "épée : pas une canne")
	local k, n = C:Skill(142, 225)
	eq(k, "left", "sous le plafond")
	eq(n, 83, "points avant le plafond")
	eq(C:Skill(225, 225), "cap", "plafond atteint")
	eq(C:Skill(375, 375), "max", "dernier rang plein")
	eq(C:Skill(nil, nil), nil, "Pêche non apprise")
	eq(C:IsDouble(10, 10.3), true, "deux clics en 0,3 s")
	eq(C:IsDouble(10, 10.6), false, "trop lents")
	eq(C:IsDouble(nil, 10), false, "premier clic")
	eq(C:Clock(372), "6:12", "temps de l'appât")
	eq(C:Clock(-4), "0:00", "jamais négatif")
	eq(C:LureAlert(31, 29), "soon", "passe sous 30 s")
	eq(C:LureAlert(29, 28), nil, "rappel une seule fois")
	eq(C:LureAlert(1, 0), "gone", "appât terminé")
	eq(C:LureAlert(0, 600), nil, "appât posé")
	eq(C:LureMissing(6529, 0, true), true, "appât dans les sacs, pas posé : clignote")
	eq(C:LureMissing(6529, 90, true), false, "appât posé")
	eq(C:LureMissing(nil, 0, true), false, "aucun appât dans les sacs")
	eq(C:LureMissing(6529, 0, false), false, "pas de canne en main")
	eq(C:Idle(100, 399), false, "moins de 5 min")
	eq(C:Idle(100, 400), true, "5 min sans lancer")
	local cv = C:CVars({ volume = 50 })
	eq(cv.Sound_MasterVolume, "0.50", "volume général")
	eq(cv.Sound_SFXVolume, "1", "effets à fond")
	eq(cv.Sound_MusicVolume, "0", "musique coupée")
	eq(cv.autoLootDefault, "1", "butin automatique")
	eq(cv.SoftTargetNameplateInteract, "1", "repère : plaque du bouchon demandée")
	eq(C:CVars({ mark = false }).SoftTargetInteract, nil, "ni touche ni repère : la visée du jeu n'est pas changée")
	eq(C:CVars({ mark = false, key = "E" }).SoftTargetInteract, "3", "touche unique : le jeu vise le bouchon")
	cv = C:CVars({ sound = false, loot = false, mark = false })
	eq(next(cv), nil, "rien de changé si tout est décoché")
end)

test("interface : micro-menu (côtés, raccourcis possibles, latence, heure)", function()
	local H = load()
	local C = H.Interface.Calc
	local db = C:Normalize({})
	eq(#db.left, 10, "dix raccourcis à gauche par défaut")
	eq(db.left[8], "heritage", "Héritage avant Curator")
	eq(db.left[9], "curator", "Curator avant la pêche")
	eq(db.left[10], "fish", "pêche au bout de gauche")
	eq(db.left[2], "hydreui", "HydreUI juste après Hydre")
	eq(db.right[1], "mail", "courrier contre l'heure à droite")
	db = C:Normalize({ left = { "char", "char", "inconnu", "map" }, right = { "map", "bags" }, hydreuiAdded = true,
		heritageAdded = true, curatorAdded = true, fishAdded = true })
	eq(table.concat(db.left, ","), "char,map", "doublons et inconnus retirés")
	eq(table.concat(db.right, ","), "bags", "un raccourci n'est que d'un côté")
	local function avail(k) return k ~= "prof" end
	eq(table.concat(C:Shown({ "char", "prof", "map" }, avail), ","), "char,map", "absent du client : pas montré")
	local p = C:Possible(C:Normalize({}), avail)
	eq(table.concat(p, ","), "group,help,tidy,lfg", "possibles : ni sur la barre ni absents")
	-- barre déjà réglée avant 0.7.98 : HydreUI posé une fois après Hydre, puis laissé où le joueur le met
	db = C:Normalize({ left = { "char" }, right = { "mail", "hydre", "bags" }, fishAdded = true })
	eq(table.concat(db.right, ","), "mail,hydre,hydreui,bags", "HydreUI ajouté après Hydre, du même côté")
	table.remove(db.right, 3)
	db = C:Normalize(db)
	eq(table.concat(db.right, ","), "mail,hydre,bags", "retiré par le joueur : pas remis")
	db = C:Normalize({ left = { "char" }, right = { "mail" }, fishAdded = true })
	eq(db.left[1], "hydreui", "sans Hydre sur la barre : en tête de gauche")
	-- barre déjà réglée avant 0.7.140 : Héritage posé une fois au bout de gauche, puis laissé où le joueur le met
	db = C:Normalize({ left = { "char", "map" }, right = { "mail" }, hydreuiAdded = true, curatorAdded = true,
		fishAdded = true })
	eq(table.concat(db.left, ","), "char,map,heritage", "Héritage ajouté au bout de gauche")
	db.left = { "char", "map" }
	db = C:Normalize(db)
	eq(table.concat(db.left, ","), "char,map", "retiré par le joueur : pas remis")
	db = C:Normalize({ left = { "char" }, right = { "heritage", "mail" }, hydreuiAdded = true, curatorAdded = true,
		fishAdded = true })
	eq(table.concat(db.right, ","), "heritage,mail", "déjà sur la barre : pas en double")
	-- barre déjà réglée avant 0.7.167 : Curator posé une fois au bout de gauche (montré seulement si l'addon est là)
	db = C:Normalize({ left = { "char" }, right = { "mail" }, hydreuiAdded = true, heritageAdded = true,
		fishAdded = true })
	eq(table.concat(db.left, ","), "char,curator", "Curator ajouté au bout de gauche")
	db.left = { "char" }
	eq(table.concat(C:Normalize(db).left, ","), "char", "Curator retiré par le joueur : pas remis")
	eq(table.concat(C:Shown({ "char", "curator" }, function(k) return k ~= "curator" end), ","), "char",
		"Curator absent : pas montré")
	-- barre déjà réglée avant 0.7.186 : la pêche posée une fois au bout de gauche
	db = C:Normalize({ left = { "char" }, right = { "mail" }, hydreuiAdded = true, heritageAdded = true,
		curatorAdded = true })
	eq(table.concat(db.left, ","), "char,fish", "pêche ajoutée au bout de gauche")
	db.left = { "char" }
	eq(table.concat(C:Normalize(db).left, ","), "char", "pêche retirée par le joueur : pas remise")
	eq(C:LatencyColor(48), "gain", "latence basse")
	eq(C:LatencyColor(220), "gold", "latence moyenne")
	eq(C:LatencyColor(400), "loss", "latence haute")
	eq(C:Size(nil), 26, "taille des raccourcis par défaut")
	eq(C:Size(31), 32, "taille au pas de 2")
	eq(C:Size(10), 20, "taille minimale")
	eq(C:Size(100), 50, "taille maximale")
	eq(C:IconSize(26), 16, "icône d'une case de 26")
	eq(C:ClockFont(26, 54), 15, "heure : case de 26")
	eq(C:ClockFont(50, 104), 28, "heure : case de 50, même proportion")
	eq(C:ClockFont(26, 30), 8, "heure : jamais sous 8")
	local fr = C:SortFriends({ { name = "zoé" }, { name = "Lu", wow = true }, { name = "arkane" }, { name = "Fael", wow = true } })
	eq(fr[1].name .. "," .. fr[2].name .. "," .. fr[3].name .. "," .. fr[4].name, "Fael,Lu,arkane,zoé", "amis : WoW d'abord")
	eq(C:FpsColor(60), "gain", "images fluides")
	eq(C:FpsColor(30), "gold", "images justes")
	eq(C:FpsColor(12), "loss", "images saccadées")
	eq(C:Clock(9, 5), "09:05", "heure sur deux chiffres")
	eq(C:Clock(nil, 5), nil, "heure inconnue")
end)

test("progression : dressage du familier (techniques, plan, à faire)", function()
	local H = load()
	local B = H.Progression.Beast
	local db = { beast = {}, petPlans = {}, beastSeen = {} }
	local e = B:Record(db, "lp", {
		{ name = "Morsure", rank = 1, cost = 1, level = 1 },
		{ name = "Morsure", rank = 2, cost = 4, level = 8 },
		{ name = "Armure naturelle", rank = 1, cost = 1, level = 1 },
		{ name = "Grondement", rank = 1, cost = 0, level = 1 },
	}, { family = "Crocilisque", level = 25 }, 125, 1, 1000)
	local catalog = { spells = { ["Armure naturelle#2"] = { name = "Armure naturelle", rank = 2, level = 12, cost = 1600 } } }
	local known = { ["Morsure#1"] = true, ["Grondement#1"] = true }
	local techs = B:Techniques(e, catalog, known)
	local by = {}
	for _, t in ipairs(techs) do by[t.name] = t end
	eq(by["Armure naturelle"].passive, true, "passive")
	eq(by["Morsure"].passive, false, "active")
	eq(by["Morsure"].max, 3, "rang suivant à apprivoiser")
	eq(by["Morsure"].ranks[3].tame, true, "rang 3 inconnu du chasseur")
	eq(techs[#techs].name, "Armure naturelle", "passives après les actives")
	local plans = B:Plans(db, "lp")
	plans.list[1] = { name = "Plan 1", ranks = {} }
	local plan = plans.list[1]
	B:SetTarget(plan, "Morsure", 3)
	B:SetTarget(plan, "Armure naturelle", 2)
	B:SetTarget(plan, "Grondement", 1)
	eq(B:State(by["Morsure"], 1, 3, known), "pet", "appris par le familier")
	eq(B:State(by["Morsure"], 2, 3, known), "teach", "à enseigner")
	eq(B:State(by["Morsure"], 3, 3, known), "tame", "à apprivoiser")
	eq(B:State(by["Armure naturelle"], 2, 2, known), "buy", "à acheter (rang suivant, maître des familiers)")
	local points, actives, unknown = B:PlanCost(plan, techs, known)
	eq(actives, 2, "deux actives (Morsure, Grondement)")
	eq(unknown, true, "coût inconnu (rang à apprivoiser)")
	local todo = B:Todo(plan, techs, known)
	eq(#todo.tame, 1, "apprivoiser Morsure 3")
	eq(#todo.buy, 1, "acheter Armure naturelle 2")
	eq(points >= 0, true, "points du plan")
	B:SetTarget(plan, "Morsure", 3)
	eq(plan.ranks["Morsure"], 2, "re-clic : rang d'avant")
	-- coûts complets construits par Hydre : technique inconnue du familier = coût complet ; connue = restant + payé
	db.beastCosts = {}
	B:LearnCosts(db, {
		{ name = "Endurance supérieure", rank = 1, cost = 5 }, { name = "Endurance supérieure", rank = 2, cost = 10 },
		{ name = "Armure naturelle", rank = 3, cost = 0, category = "used" },
		{ name = "Armure naturelle", rank = 4, cost = 5 },
	}, { ["Armure naturelle#3"] = true })
	eq(db.beastCosts["Endurance supérieure#2"], 10, "coût complet (technique inconnue du familier)")
	eq(db.beastCosts["Armure naturelle#4"], nil, "restant sans coût complet du rang 3 : pas de calcul")
	db.beastCosts["Armure naturelle#3"] = 10
	B:LearnCosts(db, { { name = "Armure naturelle", rank = 4, cost = 5 } }, { ["Armure naturelle#3"] = true })
	eq(db.beastCosts["Armure naturelle#4"], 15, "coût complet = restant (5) + rang 3 (10)")
	eq(B:CostTo(db, "Armure naturelle", 4, { ["Armure naturelle#3"] = true }), 5, "à mettre pour passer de 3 à 4")
	B:Observe(db, "Crocilisque", 25, "Marécage", { ["Morsure#3"] = true }, 1000)
	B:Observe(db, "Crocilisque", 20, "Loch Modan", { ["Morsure#3"] = true }, 1001)
	eq(db.beastSeen.Crocilisque["Morsure#3"].level, 20, "relevé : plus bas niveau vu")
end)

test("progression : anciens rangs sur les barres d'action", function()
	local H = load()
	local Tr = H.Progression.Trainer
	local old = Tr:FindOldRanks({
		{ slot = 14, id = 133, name = "Boule de feu", rank = "Rang 1", best = 143, bestRank = "Rang 2" },
		{ slot = 9, id = 20589, name = "Maître de l'évasion", rank = "Raciale", best = 20590, bestRank = "Raciale" },
		{ slot = 1, id = 116, name = "Éclair de givre", rank = "Rang 1", best = 116, bestRank = "Rang 1" },
	})
	eq(#old, 1, "seule la boule de feu (raciale et même rang : non)")
	eq(old[1].old, 1, "ancien rang")
	eq(old[1].new, 2, "nouveau rang")
	local bar, case = Tr:SlotPlace(14)
	eq(bar, 2, "case 14 : barre 2")
	eq(case, 2, "case 14 : case 2")
end)

test("marteau des sacs : qui se sert d'un composant (0.7.180)", function()
	local H = load()
	local R = H.SavoirFaire.Recipes
	local chars = {
		["b-"] = { class = "PALADIN", professions = { Couture = {}, Secourisme = {} } },
		["a-"] = { class = "HUNTER", professions = { Couture = {} } },
		["c-"] = { class = "SHAMAN", professions = { Cuisine = {} } },
	}
	local uses = { Couture = 12, Secourisme = 4, Alchimie = 2 }
	local list = R:CraftUsers(uses, chars, "c-", false)
	eq(#list, 2, "Alchimie : personne sur le compte")
	eq(list[1].prof .. ":" .. list[1].key, "Couture:a-", "premier perso par clé")
	eq(list[2].prof .. ":" .. list[2].key, "Secourisme:b-", "puis par nom de métier")
	eq(list[1].n, 12, "nombre de recettes")
	list = R:CraftUsers(uses, chars, "b-", false)
	eq(list[1].key, "b-", "le perso en jeu d'abord")
	eq(list[1].mine, true, "le mien")
	eq(#R:CraftUsers(uses, chars, "c-", true), 0, "seulement mes métiers : rien pour le cuisinier")
	eq(#R:CraftUsers({ Cuisine = 3 }, chars, "c-", true), 1, "seulement mes métiers : la cuisine")
end)

test("savoir-faire : recettes, qui les connaît, filtres, paliers", function()
	local H = load()
	local R = H.SavoirFaire.Recipes
	local db = { catalog = {}, known = {} }
	R:Record(db, "bb", { prof = "Forge", rank = 96, max = 150, recipes = {
		{ id = 1, name = "Barre de bronze", learned = true, diff = 2, trivial = 85 },
		{ id = 2, name = "Grande hache en bronze", learned = true, diff = 0, trivial = 135 },
		{ id = 3, name = "Marteau en sulfuron", learned = false, diff = 0, trivial = 300 },
		{ id = 4, name = "Meule à aiguiser", learned = true, diff = 3, trivial = 20 },
	} }, 1000, function(id) return 100 + id end)
	eq(db.catalog.Forge[3].name, "Marteau en sulfuron", "recette non apprise gardée au catalogue")
	eq(db.catalog.Forge[1].out, 101, "objet fabriqué")
	eq(db.known.bb.Forge.recipes[3], nil, "non apprise : pas connue du perso")
	local chars = { bb = { class = "PALADIN" } }
	local rows = R:Rows(db, chars, "Forge", "all", "", "Autres")
	eq(#rows, 4, "recettes connues du compte, sous un seul titre (pas de catégorie relevée)")
	eq(rows[1].header, "Autres", "titre des recettes sans catégorie")
	eq(rows[2].name, "Grande hache en bronze", "la plus haute d'abord")
	local up = R:Rows(db, chars, "Forge", "skillup", "")
	eq(#up, 2, "font monter : pas les grises")
	eq(up[1].header, nil, "font monter : pas de catégories")
	eq(#R:Rows(db, chars, "Forge", "all", "BRONZE", "Autres"), 3, "recherche sans majuscules (titre compris)")
	R:Record(db, "bb", { prof = "Forge", rank = 96, max = 150,
		cats = { [10] = { name = "Armes", order = 1 }, [20] = { name = "Matériaux", order = 2 } }, recipes = {
		{ id = 1, name = "Barre de bronze", learned = true, diff = 2, trivial = 85, cat = 20 },
		{ id = 2, name = "Grande hache en bronze", learned = true, diff = 0, trivial = 135, cat = 10 },
		{ id = 4, name = "Meule à aiguiser", learned = true, diff = 3, trivial = 20, cat = 20 },
	} }, 1001)
	rows = R:Rows(db, chars, "Forge", "all", "", "Autres")
	eq(#rows, 5, "deux catégories, trois recettes")
	eq(rows[1].header, "Armes", "catégories dans l'ordre du jeu")
	eq(rows[3].header, "Matériaux", "deuxième catégorie")
	eq(rows[4].name, "Barre de bronze", "dans une catégorie : la plus haute d'abord")
	eq(R:AccountCount(db, "Forge"), 3, "recettes connues sur le compte")
	-- fabricables : barre de bronze (cuivre 1 + étain 1), hache (barre de bronze 4)
	db.catalog.Forge[1].reag = { { id = 501, n = 1 }, { id = 502, n = 1 } }
	db.catalog.Forge[2].reag = { { id = 101, n = 4 } }
	local chars2 = { bb = { class = "PALADIN" }, la = { class = "MAGE" } }
	local stock = { bb = { [501] = 24 }, la = { [502] = 12, [101] = 2 } }
	local craft = R:Rows(db, chars2, "Forge", "craft", "", nil, function(c, id)
		for key, cc in pairs(chars2) do
			if cc == c then return stock[key][id] or 0 end
		end
		return 0
	end)
	eq(#craft, 2, "fabricables : les deux recettes (la hache : 1 composant manque)")
	eq(craft[1].name, "Barre de bronze", "celle qu'on peut faire d'abord")
	eq(craft[1].can, 12, "12 possibles (étain)")
	eq(craft[1].crafter.key, "bb", "le perso qui connaît la recette")
	eq(craft[1].reags[1].state, "own", "cuivre : chez lui")
	eq(craft[1].reags[2].state, "account", "étain : chez un autre perso")
	eq(craft[2].can, 0, "hache : 0")
	eq(craft[2].missing, 1, "hache : il manque 1 composant")
	eq(craft[2].reags[1].state, "missing", "barres : 2 sur 4")
	eq(R:Tier(150), 2, "compagnon")
	eq(R:NextTierAt(150), 125, "expert dès 125")
	eq(R:NextTierAt(300), nil, "dernier palier")
end)

test("savoir-faire : objet « recette » retenu sous le nom de la recette (0.7.150)", function()
	local H = load()
	local R = H.SavoirFaire.Recipes
	local db = {}
	eq(R:LearnItem(db, 12232, "Recette : Sagerelle fumée", true), true, "retenue")
	eq(R:ItemFor(db, "Sagerelle fumée"), 12232, "trouvée par le nom de la recette")
	eq(R:LearnItem(db, 12232, "Recette : Sagerelle fumée", true), false, "déjà connue")
	eq(R:LearnItem(db, 3770, "Sagerelle fumée", false), false, "pas un objet « recette »")
	eq(R:LearnItem(db, 7978, "Plans : Bottes en bronze", true), true, "autre préfixe (Forge)")
	eq(R:ItemFor(db, "Bottes en bronze"), 7978, "Plans :")
	eq(R:ItemFor(db, "Inconnue"), nil, "pas vue")
end)

test("Auctionator : prix et liste d'achat, sans en dépendre (0.7.149)", function()
	local H = load()
	eq(H.AH:Available(), false, "sans Auctionator : rien")
	eq(H.AH:Price(2589), nil, "pas de prix")
	local made
	_G.Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function(_, id) return id == 2589 and 23 or nil end,
		ConvertToSearchString = function(_, t) return '"' .. t.searchString .. '";' .. tostring(t.isExact) .. ";" .. t.quantity end,
		CreateShoppingList = function(_, name, list) made = { name = name, list = list } end,
	} } }
	eq(H.AH:Available(), true, "Auctionator là")
	eq(H.AH:Price(2589), 23, "prix lu")
	local names = { [2589] = "Etoffe de lin" }
	local terms, missing = H.AH:Terms({ { id = 2589, n = 20 }, { id = 9999, n = 3 }, { name = "Sagerelle fumée", n = 1, exact = false },
		{ id = 2589, n = 0 } }, function(id) return names[id] end)
	eq(#terms, 2, "deux recherches")
	eq(missing, 1, "un nom pas encore connu")
	eq(terms[1].isExact, true, "objet : recherche exacte")
	eq(terms[2].isExact, false, "recette : recherche large")
	_G.C_Item = _G.C_Item or {}
	local old = _G.C_Item.GetItemNameByID
	_G.C_Item.GetItemNameByID = function(id) return names[id] end
	H.AH:SetList("Hydre · Cuisine · Nestor", { { id = 2589, n = 20 } })
	eq(made and made.name, "Hydre · Cuisine · Nestor", "liste créée")
	eq(made and made.list[1], '"Etoffe de lin";true;20', "recherche avec la quantité")
	_G.C_Item.GetItemNameByID = old
	_G.Auctionator = nil
end)

test("inventaire : prix d'Auctionator et vente estimée dans la carte de l'objet (0.7.157)", function()
	local H = load()
	H.Personnages = H.Personnages or {}
	local okLoad = pcall(function() assert(loadfile(ROOT .. "/Hydre/Modules/Personnages/Inventory.lua"))("Hydre", {}) end)
	local card = okLoad and H.Personnages.Inventory and H.Personnages.Inventory.CardFor
	assert(card, "carte de l'Inventaire chargée")
	H.FormatMoney = function(_, c) return tostring(c) .. "c" end
	local item = { id = 2589, total = 20, owners = {} }
	local function find(extra, label)
		for _, r in ipairs(extra) do if r[1] == label then return r end end
	end
	eq(find(card(item, 0), H.L.INV_AH_PRICE), nil, "sans Auctionator : pas de prix")
	_G.Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function(_, id) return id == 2589 and 23 or nil end,
		CreateShoppingList = function() end,
	} } }
	local extra = card(item, 0)
	eq(find(extra, H.L.INV_AH_PRICE).right, "23c", "prix à l'unité")
	eq(find(extra, H.L.INV_AH_VALUE).right, "460c", "vente estimée : prix x quantité du compte")
	eq(find(card({ id = 2589, total = 1, owners = {} }, 0), H.L.INV_AH_VALUE), nil, "un seul : pas de total")
	local none = card({ id = 1, total = 5, owners = {} }, 0)
	eq(find(none, H.L.INV_AH_PRICE).right, H.L.INV_AH_NOPRICE, "objet sans prix")
	eq(find(none, H.L.INV_AH_VALUE), nil, "sans prix : pas d'estimation")
	_G.Auctionator = nil
end)

test("désenchanter : vendre ou désenchanter, au prix d'Auctionator (0.7.172)", function()
	local H = load()
	local DE = H.SavoirFaire.Disenchant
	local best, net = DE:Best(4000, 1100, 400, false)
	eq(best, "hv", "l'hôtel des ventes rapporte plus")
	eq(net, 3800, "commission de 5 % déduite")
	eq(DE:Best(1200, 1100, 400, false), "de", "presque pareil : désenchanter")
	eq(DE:Best(4000, 392, 275, true), "de", "objet lié : pas d'hôtel des ventes")
	eq(select(2, DE:Best(4000, 392, 275, true)), nil, "objet lié : pas de prix à l'hôtel des ventes")
	eq(DE:Best(nil, 392, 900, true), "vendor", "objet lié, mieux payé par le marchand")
	eq(DE:Best(nil, 392, 275, false), nil, "pas de prix : rien de conseillé")
	eq(DE:Best(4000, nil, 275, false), nil, "valeur désenchantée inconnue : rien de conseillé")
	local list, n = DE:SellLast({ { id = 1, best = "hv" }, { id = 2, best = "de" }, { id = 3 }, { id = 4, best = "hv", kept = true } })
	eq(n, 1, "un objet à vendre plutôt (celui à garder ne compte pas)")
	eq(list[1].id .. list[2].id .. list[3].id .. list[4].id, "2314", "à vendre plutôt après les autres, à garder à la fin")
	eq(H.AH:DisenchantPrice("[x]", 5), nil, "sans Auctionator : rien")
	_G.Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function() return 500 end,
		GetAuctionPriceByItemLink = function(_, link) return link == "[de l'ours]" and 900 or nil end,
		GetDisenchantPriceByItemID = function() return 392 end,
		GetDisenchantPriceByItemLink = function() error("refusé") end,
		CreateShoppingList = function() end,
	} } }
	eq(H.AH:LinkPrice("[de l'ours]", 5), 900, "prix de la variante, par son lien")
	eq(H.AH:LinkPrice("[autre]", 5), 500, "sinon par son numéro")
	eq(H.AH:DisenchantPrice("[x]", 5), 392, "lien refusé : par son numéro")
	_G.Auctionator = nil
end)

test("essai /hydre deprix : prix de vente et valeur désenchantée des objets des sacs (0.7.171)", function()
	local H = load()
	assert(loadfile(ROOT .. "/Hydre/Core/Dev.lua"))("Hydre", {})
	slash("deprix")
	assert(table.concat(H.db.probe.deprix, "\n"):find("pas d'Auctionator", 1, true), "sans Auctionator : dit, sans erreur")
	local oldUI = H.SavoirFaire.DisenchantUI
	H.SavoirFaire.DisenchantUI = { ReadBags = function()
		return { { id = 5000, link = "[Épée d'essai]", quality = 2, ilvl = 20, weapon = true, price = 300, bound = false } }
	end }
	_G.Auctionator = { API = { v1 = {
		GetAuctionPriceByItemID = function(_, id) return id == 5000 and 1200 or 100 end,
		GetAuctionPriceByItemLink = function() error("lien refusé") end,
		GetDisenchantPriceByItemID = function() return 777 end,
		CreateShoppingList = function() end,
	} } }
	slash("deprix")
	_G.Auctionator = nil
	H.SavoirFaire.DisenchantUI = oldUI
	local text = table.concat(H.db.probe.deprix, "\n")
	assert(text:find("par n° 1200", 1, true), "prix à l'hôtel des ventes")
	assert(text:find("désenchanté, Auctionator : par n° 777 · par lien absente", 1, true), "fonction absente dite")
	assert(text:find("par lien erreur", 1, true), "erreur d'Auctionator notée, pas lancée")
	assert(text:find("= 150", 1, true), "estimation d'Hydre : 1 à 2 essences à 100")
end)

test("bandeau : valeur des composants du compte au prix de l'HV (0.7.156)", function()
	local H = load()
	local Calc = H.Personnages.Calc
	local chars = {
		a = { inv = { bags = { [2589] = 20, [6948] = 1 }, bank = { [2770] = 10 }, worn = { [2589] = 5 } } },
		b = { inv = { mail = { [2589] = 30, [4306] = 4 } } },
	}
	local comp = { [2589] = true, [2770] = true, [4306] = true } -- 6948 (pierre de foyer) : pas un composant
	local price = { [2589] = 100, [2770] = 50 } -- 4306 : pas de prix
	local d = Calc:Components(chars, function(id) return comp[id] end, function(id) return price[id] end)
	eq(d.total, 50 * 100 + 10 * 50, "valeur : sacs, banque, courrier ; porté non compté")
	eq(d.count, 64, "nombre d'objets, avec ceux sans prix")
	eq(d.noPrice, 1, "une sorte d'objet sans prix")
	eq(d.top[1].id, 2589, "le plus cher en premier")
	eq(d.top[1].n, 50, "quantité sur le compte")
	eq(#d.top, 2, "objets sans prix pas dans les plus chers")
	eq(d.chars[1].key, "b", "le perso le plus riche en premier")
	eq(d.chars[1].value, 3000, "valeur du perso")
	eq(Calc:Components({}, function() return true end, function() return 1 end).total, 0, "sans persos : 0")
end)

test("savoir-faire : étapes du guide jusqu'à 300, paliers du maître intercalés (0.7.146)", function()
	local H = load()
	local Pl = H.SavoirFaire.Plan
	local db = { catalog = { Cuisine = {
		[10] = { name = "Sagerelle", trivial = 150, out = 1, reag = {} },
		[11] = { name = "Ragoût", trivial = 300, out = 2, reag = {} },
	} }, known = {} }
	local path = { { 104, 125, 10, 22 }, { 125, 200, 11, 80 }, { 200, 300, 11, 100 } }
	local plan = Pl:FromGuide(path, db, "bb", "Cuisine", 104, 300, { max = 150 })
	local kinds = {}
	for _, s in ipairs(plan.steps) do kinds[#kinds + 1] = s.kind .. (s.kind == "tier" and (":" .. s.at) or "") end
	eq(table.concat(kinds, ","), "learn,craft,tier:125,learn,craft,tier:200,craft", "paliers à 125 et 200")
	eq(plan.steps[3].tier, 3, "Expert")
	eq(plan.steps[3].max, 225, "jusqu'à 225")
	eq(plan.steps[6].tier, 4, "Artisan")
	eq(plan.stuck, nil, "jusqu'à 300")
	local short = Pl:FromGuide(path, db, "bb", "Cuisine", 104, 125, {})
	eq(#short.steps, 2, "sans max : pas de palier (Composants, Fabrication)")
end)

test("savoir-faire : couleurs apprises et plan pour monter", function()
	local H = load()
	local Pl = H.SavoirFaire.Plan
	-- couleurs : vu orange à 64, jaune à 65 : jaune exact à 65 ; chance au milieu du jaune
	local e = { trivial = 115 }
	Pl:Observe(e, 64, 0)
	Pl:Observe(e, 65, 1)
	local y, exact = Pl:Yellow(e)
	eq(y, 65, "jaune à 65")
	eq(exact, true, "exact")
	eq(Pl:Chance(e, 90, nil), 0.5, "chance (115 - 90) / (115 - 65)")
	eq(Pl:Diff(e, 95, nil), 2, "vert à partir de 90")
	local e2 = { trivial = 100 }
	local y2, exact2 = Pl:Yellow(e2)
	eq(y2, 60, "sans relevé : jaune estimé 40 sous le gris")
	eq(exact2, false, "estimé")
	-- achat par lots (0.7.100) : 7 fioles vendues par 5 à 20 pc le lot : deux lots, 10 fioles, 40 pc
	local got, cost = Pl:LotBuy(20 / 5, 5, 7)
	eq(got, 10, "lots entiers achetés")
	eq(cost, 40, "coût de deux lots")
	got, cost = Pl:LotBuy(10 / 3, 3, 3)
	eq(cost, 10, "un lot au prix rond (pas d'arrondi qui dérive)")
	got, cost = Pl:LotBuy(15, 1, 4)
	eq(got .. "/" .. cost, "4/60", "vendu à l'unité : inchangé")
	-- plan : 96 » 110. Pierre : orange jusqu'à 105 (pierre lourde) ; masse (maître, dès 100) : orange, utilise une pierre
	local db = { catalog = { Forge = {
		[1] = { name = "Pierre de lest", trivial = 150, out = 900, reag = { { id = 800, n = 1 } }, ob = { o = 105, y = 106 } },
		[2] = { name = "Masse", trivial = 160, out = 901, reag = { { id = 900, n = 1 }, { id = 802, n = 2 } }, ob = { o = 130 } },
		[3] = { name = "Hache chère", trivial = 160, out = 902, reag = { { id = 803, n = 5 } }, ob = { o = 130 } },
	} }, known = { bb = { Forge = { recipes = { [1] = 0, [3] = 0 } } } },
		train = { Masse = { learn = 100, price = 100 } } }
	local plan = Pl:Build(db, "bb", "Forge", 96, 110, { stock = { [800] = 30, [802] = 40 } })
	eq(#plan.steps, 1, "assez de pierre lourde : la pierre tout du long")
	eq(plan.steps[1].e.name, "Pierre de lest", "la pierre (composants sur le compte)")
	eq(plan.exact, true, "couleurs connues : exact")
	eq(plan.stuck, nil, "pas bloqué")
	local plan2 = Pl:Build(db, "bb", "Forge", 96, 110, { stock = { [800] = 10, [802] = 40 } })
	local kinds = {}
	for _, s in ipairs(plan2.steps) do kinds[#kinds + 1] = s.kind .. ":" .. s.e.name end
	eq(table.concat(kinds, ","), "craft:Pierre de lest,learn:Masse,craft:Masse",
		"10 pierres lourdes : 10 pierres, puis apprendre la masse, qui les utilise")
	eq(plan2.steps[1].crafts, 10, "10 pierres (orange)")
	eq(plan2.steps[1].keep[1] and plan2.steps[1].keep[1].step, 3, "garder des pierres pour l'étape 3")
	eq(plan2.steps[3].reag[1].fromStep, 1, "la masse prend les pierres de l'étape 1")
	eq(plan2.crafts, 14, "14 fabrications")
	-- composants : 4 pierres lourdes manquent (10 sur le compte, 14 pierres) ; achetables à 5 pc ou fabriquées par
	-- un autre perso
	local comp = Pl:Components(plan2, { stock = { [800] = 10, [802] = 40 } })
	eq(#comp.learn, 1, "la masse à apprendre")
	eq(comp.cost, 100, "prix du maître")
	eq(#comp.account, 2, "pierre lourde et barres sur le compte")
	local bought = Pl:Components(plan2, { price = function(id) return id == 802 and 5 or nil end,
		stock = { [800] = 10, [802] = 40 } })
	eq(bought.cost, 100, "rien à acheter : tout est sur le compte")
	local t2 = Pl:Build(db, "bb", "Forge", 96, 110, { stock = { [800] = 10, [802] = 2 }, price = function(id)
		return id == 802 and 5 or nil end })
	local c2 = Pl:Components(t2, { price = function(id) return id == 802 and 5 or nil end, stock = { [800] = 10, [802] = 2 } })
	eq(c2.buy[1] and c2.buy[1].id, 802, "barres manquantes : chez un marchand")
	eq(c2.cost, 100 + 5 * c2.buy[1].n, "prix total : maître et marchand")
	-- recette du maître dès son niveau (100), pas 10 niveaux plus loin
	local db3 = { catalog = { Forge = {
		[1] = { name = "Jambières", trivial = 150, out = 910, reag = { { id = 810, n = 6 } }, ob = { o = 130 } },
		[2] = { name = "Silex", trivial = 150, out = 911, reag = { { id = 811, n = 1 } }, ob = { o = 130 } },
	} }, known = { bb = { Forge = { recipes = { [1] = 0 } } } }, train = { Silex = { learn = 100, price = 900 } } }
	local plan3 = Pl:Build(db3, "bb", "Forge", 98, 110, { stock = { [811] = 50 } })
	eq(plan3.steps[2] and plan3.steps[2].kind, "learn", "apprendre le silex")
	eq(plan3.steps[2] and plan3.steps[2].at, 100, "dès 100")
	-- guide de wowtbc.gg : son parcours, à partir du niveau du perso
	H.SavoirFaire.GuideData = { profs = { [164] = { name = "Blacksmithing",
		leveling = { { 1, 28, 2660, 31 }, { 28, 70, 3320, 75, true }, { 70, 75, 3324, 5 } },
		recipes = {
			[2660] = { 15, 35, 55, 1, "t", 2862, 1, { 2835, 1 } },
			[3320] = { 45, 55, 70, 25, "t", 3470, 1, { 2835, 2 } },
			[3324] = { 75, 80, 85, 70, "r", 3473, 1, { 2840, 8, 3470, 3 } },
		} } } }
	local dbg = { catalog = { Forge = { [2660] = { name = "Pierre à aiguiser grossière", trivial = 55, out = 2862,
		reag = { { id = 2835, n = 1 } } } } }, known = { bb = { Forge = { recipes = { [2660] = 0 } } } }, train = {} }
	local pg = Pl:Build(dbg, "bb", "Forge", 20, 75, { stock = { [2835] = 200, [2840] = 40 } })
	local kk = {}
	for _, s in ipairs(pg.steps) do kk[#kk + 1] = s.kind .. ":" .. s.id end
	eq(table.concat(kk, ","), "craft:2660,learn:3320,craft:3320,learn:3324,craft:3324", "parcours du guide, recettes à apprendre")
	eq(pg.steps[1].crafts, 10, "tranche commencée : 31 x 8 / 27, arrondi")
	eq(pg.steps[4].find, true, "recette à trouver (pas chez le maître)")
	eq(pg.steps[3].keep[1] and pg.steps[3].keep[1].n, 15, "garder 15 pierres pour la dernière étape")
	eq(Pl:Yellow(dbg.catalog.Forge[2660]), 15, "jaune exact d'après le guide")
	-- file de fabrication : recettes connues, dans l'ordre ; ce que les sacs permettent
	local q, nq = Pl:Queue(pg, { [2660] = 0, [3320] = 0 }, function(id) return id == 2660 and 4 or 30 end)
	eq(#q, 2, "deux recettes connues dans la file")
	eq(q[1].n, 4, "4 possibles sur 10")
	eq(nq and nq.id, 2660, "la première à lancer")
	H.SavoirFaire.GuideData = nil
	-- marchands : relevé du joueur d'abord, sinon les objets fournis avec l'addon
	H.SavoirFaire.VendorData = { [2880] = { 90, "Thurgrum", "Forgefer" } }
	eq(Pl:Vendor({ vendor = {} }, 2880).price, 90, "objet fourni avec l'addon")
	eq(Pl:Vendor({ vendor = { [2880] = { price = 100 } } }, 2880).price, 100, "relevé du joueur d'abord")
	eq(Pl:Vendor({ vendor = {} }, 1), nil, "inconnu")
	H.SavoirFaire.VendorData = nil
	local t, kind = Pl:Target(96, 150)
	eq(t, 125, "but : palier à 125")
	eq(kind, "tier", "palier")
	eq(Pl:Target(300, 300), nil, "au maximum : rien")
end)

test("savoir-faire : métiers de récolte, où monter", function()
	local H = load()
	local G = H.SavoirFaire.Gather
	eq(G:Kind("Minage", "Minage,Herboristerie,Dépeçage,Pêche"), "mining", "minage")
	eq(G:Kind("Forge", "Minage,Herboristerie,Dépeçage,Pêche"), nil, "forge : pas de récolte")
	eq(G:Diff(65, 70), 0, "étain à 70 : orange")
	eq(G:Diff(1, 115), 3, "cuivre à 115 : gris")
	eq(G:Diff(125, 115), nil, "fer à 115 : pas encore")
	eq(G:SkinReq(15), 50, "bête niveau 15 : 50")
	eq(G:SkinReq(30), 150, "bête niveau 30 : 150")
	local data = { zones = { [1] = { 20, 30 }, [2] = { 1, 10 } },
		mining = { { 2770, 1, { 1, 2 } }, { 2771, 65, { 1 } }, { 2775, 75, { 1 } }, { 2772, 125, { 1 } } } }
	local zones, nextRes = G:Zones("mining", 115, data, {})
	eq(#zones, 1, "zone de départ : seulement du cuivre gris, écartée")
	eq(zones[1].map, 1, "Les Paluns")
	eq(nextRes and nextRes.id, 2772, "prochain : fer")
	eq(nextRes and nextRes.req, 125, "dès 125")
	eq(zones[1].confirmed, false, "à confirmer")
	local db = {}
	G:Record(db, "mining", 1, { [2771] = 2 }, 115, "la", 1000)
	eq(db.gathered.mining[1].items[2771], 2, "relevé : étain")
	zones = G:Zones("mining", 115, data, db.gathered.mining)
	eq(zones[1].confirmed, true, "confirmé par le relevé")
	eq(G:KindOfLoot({ [2771] = 1 }, data, false), "mining", "butin : minerai")
	eq(G:KindOfLoot({ [999] = 1 }, data, true), "fish", "butin de pêche")
	local skin = G:Zones("skin", 100, data, {})
	eq(skin[1] and skin[1].beasts[2], 20, "dépeçage 100 : bêtes jusqu'au niveau 20")
end)

test("savoir-faire : désenchantement (résultats, niveau requis, liste)", function()
	local H = load()
	local D = H.SavoirFaire.Disenchant
	local r = D:Result(21, 2, false)
	eq(r.id, 10940, "vert niv. 21, armure : poussière étrange (essai en jeu)")
	eq(r.min .. "-" .. r.max, "4-6", "4 à 6")
	eq(D:Result(21, 2, true).id, 10998, "arme : essence astrale inférieure")
	eq(D:Result(28, 3, false).id, 11084, "bleu niv. 28 : grand éclat scintillant")
	eq(D:Result(60, 4, false).id, 20725, "violet niv. 60 : cristal du Néant")
	eq(D:Required(21), 25, "niv. 21 : 25")
	eq(D:Required(38), 100, "niv. 38 : 100")
	local items = {
		{ bag = 0, slot = 1, id = 1, quality = 2, ilvl = 21, weapon = false, price = 35 },
		{ bag = 0, slot = 2, id = 2, quality = 2, ilvl = 38, weapon = true, price = 204 },
		{ bag = 0, slot = 3, id = 3, quality = 3, ilvl = 28, weapon = false, price = 112 },
		{ bag = 0, slot = 4, id = 4, quality = 2, ilvl = 21, weapon = false, price = 47 },
	}
	local list, total = D:List(items, 54, { [4] = true }, false)
	eq(#list, 3, "bleu écarté (interrupteur coupé), le gardé à la fin")
	eq(list[1].id, 1, "faisable d'abord")
	eq(list[2].ok, false, "niv. 38 : trop haut pour 54")
	eq(list[3].kept, true, "à garder, en dernier")
	eq(total[10940], 5, "total : poussière étrange env. 5")
	local db = {}
	D:Record(db, 21, 2, false, { [10940] = 4 })
	eq(db.deSeen["3:2:a"].items[10940], 4, "relevé du butin")
	local best = D:BestEnchanter({ a = { professions = { Enchantement = { rank = 120 } } },
		b = { professions = {} } }, "Enchantement", "b")
	eq(best and best.key, "a", "meilleur enchanteur du compte")
end)

test("récupérer : trajet perso par perso (sacs, courrier, banque, autres persos)", function()
	local H = load()
	local F = H.Fetch
	local chars = {
		["Ronce-R"] = { name = "Ronce", inv = { bags = { [1] = 46, [3] = 4 }, bank = { [1] = 41 }, mail = { [2] = 2 } } },
		["Sauge-R"] = { name = "Sauge", inv = { bags = {}, bank = { [2] = 10 } } },
		["Basile-R"] = { name = "Basile", inv = { bags = { [2] = 5, [4] = 1 }, bank = { [2] = 1 }, worn = { [2] = 9 } } },
	}
	-- 1 : cuir léger (sacs puis banque), 2 : cuir moyen (courrier, puis Sauge, puis Basile), 3 : dans les sacs,
	-- 4 : un seul chez Basile, il en manque 2
	local r = F:Route("Ronce-R", { { id = 1, n = 87 }, { id = 2, n = 20 }, { id = 3, n = 4 }, { id = 4, n = 3 } }, chars)
	eq(#r.receiver.bank, 1, "une chose à sortir de sa banque")
	eq(r.receiver.bank[1].id == 1 and r.receiver.bank[1].n, 41, "cuir léger : 41 de la banque")
	eq(r.receiver.mail[1].n, 2, "cuir moyen : 2 au courrier")
	eq(#r.senders, 2, "deux persos envoient")
	eq(r.senders[1].key, "Sauge-R", "celui qui en a le plus d'abord")
	eq(r.senders[1].bank[1].n, 10, "Sauge sort 10 de sa banque")
	eq(r.senders[1].send[1].n, 10, "et les envoie")
	local b = r.senders[2]
	eq(b.key, "Basile-R", "puis Basile")
	eq(b.send[1].id == 2 and b.send[1].n, 6, "Basile envoie 6 cuirs moyens : 5 des sacs, 1 de la banque")
	eq(b.bank[1].n, 1, "dont 1 sorti de sa banque (les objets portés ne comptent pas)")
	eq(b.send[2].id == 4 and b.send[2].n, 1, "et l'objet 4")
	eq(#r.receiver.incoming, 2, "deux objets arrivent par courrier")
	eq(#r.missing, 2, "deux objets manquent")
	eq(r.missing[1].id == 2 and r.missing[1].n, 2, "cuir moyen : 2 + 10 + 6 sur 20, il en manque 2")
	eq(r.missing[2].id == 4 and r.missing[2].n, 2, "objet 4 : il en manque 2")
	eq(F:HasWork(r), true, "quelque chose à faire")
	local none = F:Route("Ronce-R", { { id = 3, n = 4 } }, chars)
	eq(F:HasWork(none), false, "tout est déjà dans les sacs : rien à faire")
	H.db.chars = chars
	eq(F:Set("Ronce-R", "Travail du cuir", 75, { { id = 3, n = 4 } }), nil, "rien à faire : rien de gardé")
	eq(F:Get(), nil, "pas de trajet")
	local kept = F:Set("Ronce-R", "Travail du cuir", 75, { { id = 2, n = 20 } })
	eq(H.db.fetch.route == kept and H.db.fetch.to, "Ronce-R", "trajet gardé dans les sauvegardes du compte")
	eq(F:Names(kept), "Sauge, Basile, puis Ronce", "persos du trajet dans l'ordre")
	F:Clear()
	eq(F:Get(), nil, "annulé")
end)

test("récupérer : ce qui sort de la banque, pile par pile", function()
	local H = load()
	local F = H.Fetch
	local c = { inv = { bags = { [1] = 46 }, bank = { [1] = 60, [2] = 3 } } }
	local fetch = { items = { { id = 1, n = 87 }, { id = 2, n = 5 }, { id = 3, n = 2 } } }
	local take = F:BankTake(fetch, c)
	eq(#take, 2, "deux objets à sortir (le troisième n'est pas en banque)")
	eq(take[1].n, 41, "cuir léger : 87 - 46 dans les sacs = 41")
	eq(take[2].n, 3, "objet 2 : seulement 3 en banque")
	local stacks = {
		{ bag = 6, slot = 1, id = 1, count = 20 }, { bag = 6, slot = 2, id = 1, count = 20 },
		{ bag = 7, slot = 1, id = 1, count = 20 }, { bag = 6, slot = 3, id = 2, count = 3 },
	}
	local w = F:Withdrawals(stacks, take)
	eq(#w, 4, "trois piles de cuir et une de l'objet 2")
	eq(w[1].n == 20 and not w[1].split, true, "pile entière")
	eq(w[3].n == 1 and w[3].split, true, "la dernière pile est coupée : 1 sur 20")
	eq(w[4].stack.id == 2 and w[4].n, 3, "objet 2 : pile entière")
	eq(#F:BankTake(fetch, { inv = { bags = { [1] = 90, [2] = 5 }, bank = { [1] = 10 } } }), 0,
		"tout est dans les sacs : rien à sortir")
end)

test("récupérer : avancement du trajet, coché d'après les relevés", function()
	local H = load()
	local F = H.Fetch
	local chars = {
		["Ronce-R"] = { name = "Ronce", inv = { bags = { [1] = 46 }, bank = { [1] = 41 }, mail = {} } },
		["Sauge-R"] = { name = "Sauge", inv = { bags = {}, bank = { [2] = 14 } } },
	}
	H.db.chars = chars
	local items = { { id = 1, n = 87 }, { id = 2, n = 14 } }
	F:Set("Ronce-R", "Travail du cuir", 75, items, { buy = { { id = 9, n = 21 } }, find = {} })
	local fetch = F:Get()
	eq(fetch.shown, true, "fenêtre affichée dès le clic")
	local p = F:Progress(fetch, chars, "Sauge-R")
	eq(#p.blocks, 2, "Sauge puis Ronce")
	eq(p.total, 4, "sortir, envoyer (Sauge) ; relever, sortir (Ronce)")
	eq(p.done, 0, "rien de fait")
	eq(p.blocks[1].ingame, true, "Sauge est en jeu")
	eq(p.blocks[1].lines[1].state, "now", "Sauge : sortir de la banque d'abord")
	eq(p.blocks[1].lines[2].state, "todo", "puis envoyer")
	eq(p.blocks[2].lines[1].state, "todo", "Ronce : pas en jeu, rien « maintenant »")
	-- Sauge sort de sa banque
	chars["Sauge-R"].inv = { bags = { [2] = 14 }, bank = {} }
	p = F:Progress(fetch, chars, "Sauge-R")
	eq(p.blocks[1].lines[1].state, "done", "sortie de la banque cochée")
	eq(p.blocks[1].lines[2].state, "now", "envoyer : maintenant")
	-- Sauge envoie (le courrier arrive chez Ronce)
	chars["Sauge-R"].inv = { bags = {}, bank = {} }
	chars["Ronce-R"].inv.mail = { [2] = 14 }
	p = F:Progress(fetch, chars, "Ronce-R")
	eq(p.blocks[1].done, true, "Sauge : fait")
	eq(p.blocks[2].ingame, true, "Ronce en jeu")
	eq(p.blocks[2].lines[1].kind == "mail" and p.blocks[2].lines[1].state, "now", "Ronce : relever le courrier")
	eq(p.done, 2, "2 / 4")
	-- Ronce relève le courrier puis sort de sa banque
	chars["Ronce-R"].inv = { bags = { [1] = 46, [2] = 14 }, bank = { [1] = 41 }, mail = {} }
	p = F:Progress(fetch, chars, "Ronce-R")
	eq(p.blocks[2].lines[1].state, "done", "courrier relevé")
	eq(p.blocks[2].lines[2].state, "now", "sortir de la banque")
	eq(p.complete, false, "pas encore tout dans les sacs")
	chars["Ronce-R"].inv = { bags = { [1] = 87, [2] = 14 }, bank = {}, mail = {} }
	p = F:Progress(fetch, chars, "Ronce-R")
	eq(p.complete, true, "tout est dans les sacs")
	eq(p.done, p.total, "toutes les étapes cochées")
	eq(p.blocks[2].lines[3].kind == "craft" and p.blocks[2].lines[3].state, "now", "reste : monter le métier")
end)

test("récupérer : ce qu'un perso doit encore envoyer, et sortir de sa banque d'abord", function()
	local H = load()
	local F = H.Fetch
	local chars = {
		["Ronce-R"] = { name = "Ronce", inv = { bags = {}, bank = {} } },
		["Sauge-R"] = { name = "Sauge", inv = { bags = { [2] = 5 }, bank = { [2] = 20 } } },
		["Basile-R"] = { name = "Basile", inv = { bags = {}, bank = {} } },
	}
	H.db.chars = chars
	F:Set("Ronce-R", "Travail du cuir", 75, { { id = 2, n = 14 } })
	local fetch = F:Get()
	eq(F:RoleOf(fetch, "Sauge-R"), "sender", "Sauge envoie")
	eq(F:RoleOf(fetch, "Ronce-R"), "receiver", "Ronce reçoit")
	eq(F:RoleOf(fetch, "Basile-R"), nil, "Basile n'a rien à faire")
	local send = F:ToSend(fetch, "Sauge-R", chars)
	eq(send[1].n, 14, "14 à envoyer")
	local take = F:BankTakeFor(fetch, "Sauge-R", chars)
	eq(take[1].n, 9, "5 dans les sacs : 9 à sortir de la banque")
	chars["Sauge-R"].inv = { bags = { [2] = 14 }, bank = { [2] = 11 } }
	eq(#F:BankTakeFor(fetch, "Sauge-R", chars), 0, "sorti : plus rien à sortir")
	eq(F:ToSend(fetch, "Sauge-R", chars)[1].n, 14, "toujours 14 à envoyer")
	chars["Sauge-R"].inv = { bags = { [2] = 4 }, bank = { [2] = 11 } }
	eq(F:ToSend(fetch, "Sauge-R", chars)[1].n, 4, "10 partis : encore 4")
	chars["Sauge-R"].inv = { bags = {}, bank = { [2] = 11 } }
	eq(#F:ToSend(fetch, "Sauge-R", chars), 0, "tout est parti")
	eq(#F:ToSend(fetch, "Basile-R", chars), 0, "Basile : rien")
end)

test("récupérer : trajet refait après le courrier relevé, étapes faites gardées", function()
	local H = load()
	local F = H.Fetch
	local chars = {
		["Ronce-R"] = { name = "Ronce", inv = { bags = {}, bank = {}, mail = {} } },
		["Sauge-R"] = { name = "Sauge", inv = { bags = {}, bank = { [1] = 10 }, mail = {} } },
		["Basile-R"] = { name = "Basile", inv = { bags = { [1] = 30 }, bank = {}, mail = {} } },
		["Lise-R"] = { name = "Lise", inv = { bags = { [2] = 5 }, bank = {}, mail = {} } },
	}
	H.db.chars = chars
	F:Set("Ronce-R", "Travail du cuir", 75, { { id = 1, n = 40 }, { id = 2, n = 5 } })
	local fetch = F:Get()
	eq(F:RoleOf(fetch, "Basile-R"), "sender", "Basile envoie 30")
	eq(F:ToSend(fetch, "Sauge-R", chars)[1].n, 10, "Sauge envoie 10")
	-- Lise envoie (arrive au courrier de Ronce), Sauge sort de sa banque puis relève 50 au courrier
	chars["Lise-R"].inv.bags = {}
	chars["Ronce-R"].inv.mail = { [2] = 5 }
	chars["Sauge-R"].inv = { bags = { [1] = 60 }, bank = {}, mail = {} }
	F:Recompute(fetch, chars)
	eq(F:RoleOf(fetch, "Basile-R"), nil, "Basile n'a plus rien à faire")
	eq(F:ToSend(fetch, "Sauge-R", chars)[1].n, 40, "Sauge envoie les 40")
	eq(#fetch.log, 2, "gardées : sortie de banque (Sauge), envoi (Lise)")
	local p = F:Progress(fetch, chars, "Sauge-R")
	eq(#p.blocks, 3, "Sauge, Lise (fait), Ronce")
	eq(p.blocks[1].key, "Sauge-R", "Sauge d'abord")
	eq(p.blocks[1].lines[1].kind == "bank" and p.blocks[1].lines[1].state, "done", "sortie de banque toujours cochée")
	eq(p.blocks[1].lines[2].kind == "send" and p.blocks[1].lines[2].state, "now", "envoyer : maintenant")
	eq(p.blocks[2].key == "Lise-R" and p.blocks[2].done, true, "Lise : fait, gardée avant Ronce")
	eq(p.blocks[3].receiver, true, "Ronce en dernier")
	eq(p.done, 2, "2 faites")
	eq(p.total, 4, "sortir + envoyer (Sauge), envoyer (Lise), relever (Ronce)")
	F:Recompute(fetch, chars)
	eq(#fetch.log, 2, "pas de doublon au recalcul suivant")
end)

test("récupérer : lettres à relever (composants seuls, contre remboursement jamais)", function()
	local H = load()
	local F = H.Fetch
	local fetch = { items = { { id = 1, n = 40 }, { id = 2, n = 5 } } }
	local list, others = F:InboxPick({
		{ index = 1, sender = "Sauge", items = { { a = 1, id = 1, n = 20 } } },
		{ index = 2, sender = "Basile", items = { { a = 1, id = 9, n = 1 }, { a = 2, id = 2, n = 5 } } },
		{ index = 3, sender = "Marchand", items = {} },
		{ index = 4, sender = "Inconnu", cod = true, items = { { a = 1, id = 1, n = 20 } } },
		{ index = 5, sender = "Lise", items = { { a = 1, id = 9, n = 3 } } },
	}, fetch)
	eq(#list, 2, "deux lettres à relever")
	eq(list[1].index, 1, "Sauge")
	eq(#list[2].take, 1, "Basile : le composant seulement")
	eq(list[2].take[1].a, 2, "pièce jointe 2")
	eq(list[2].other, 1, "l'autre objet reste dans la lettre")
	eq(others, 3, "pas touchées : sans composant (2) et contre remboursement (1)")
end)

test("infobulles : couleurs du jeu ramenées à la palette", function()
	local H = load()
	H.Theme = { RGB = function(_, name) return name end }
	assert(loadfile(ROOT .. "/Hydre/Core/Widgets.lua"))("Hydre", {})
	local soften = H.Widgets.SoftenColor
	eq(soften(1, 1, 1), "text", "blanc » texte")
	eq(soften(0.5, 0.5, 0.5), "text2", "gris » secondaire")
	eq(soften(0.1, 1, 0.1), "gain", "vert » gains")
	eq(soften(1, 0.82, 0), "gold", "jaune » or")
	eq(soften(1, 0.13, 0.13), "loss", "rouge » pertes")
	local r, g, b = soften(0, 0.44, 0.87)
	eq(r == 0 and g == 0.44 and b == 0.87, true, "bleu (qualité rare) gardé")
	eq(soften(nil), nil, "sans couleur")
	eq(soften(1, nil, nil), nil, "couleur incomplète : rien (erreur 0.7.13 sur les talents)")
	-- bouton protégé caché par le jeu à l'entrée en combat (0.7.89)
	local attrs, driver = {}, nil
	local btn = { SetAttribute = function(_, k, v) attrs[k] = v end }
	local saved = _G.RegisterStateDriver
	_G.RegisterStateDriver = function(f, state, cond) driver = (f == btn) and (state .. " = " .. cond) end
	H.Widgets:HideInCombat(btn)
	_G.RegisterStateDriver = saved
	eq(driver, "hydrecombat = [combat] on; off", "pilote d'état posé sur le bouton")
	eq(attrs["_onstate-hydrecombat"] ~= nil and attrs["_onstate-hydrecombat"]:find("self:Hide%(%)") ~= nil, true,
		"caché à l'entrée en combat, jamais remontré")
	eq(H.Widgets.SECURE_TEMPLATE:find("SecureHandlerStateTemplate", 1, true) ~= nil, true, "modèle avec le pilote d'état")
end)

test("repaire : centraliser l'or (réserve, envoi, journal)", function()
	local H = load()
	local G = H.Repaire.Gold
	local chars = {
		ba = { name = "Basile", money = 1184000, faction = "Alliance" },
		oc = { name = "Octave", money = 231200, faction = "Alliance" },
		sa = { name = "Sauge", money = 148000, faction = "Alliance" },
		li = { name = "Lise", money = 23000, faction = "Alliance" },
		ho = { name = "Horde", money = 900000, faction = "Horde" },
	}
	local db = { goldReserveBy = { sa = 100000 } }
	eq(G:Reserve(db, "oc"), 50000, "réserve par défaut : 5 po")
	eq(G:Reserve(db, "sa"), 100000, "réserve propre à un perso")
	eq(G:Excess(231200, 50000, 30), 181170, "au-delà de la réserve, frais payés")
	eq(G:Excess(55000, 50000, 30), nil, "moins d'1 po : rien")
	local rows, total, n = G:Plan(chars, db)
	eq(total + n, 0, "sans perso central : rien à envoyer")
	db.goldChar = "ba"
	rows, total, n = G:Plan(chars, db)
	eq(rows[1].key, "ba", "le perso central en premier")
	eq(#rows, 4, "l'autre faction n'est pas comptée")
	eq(n, 2, "deux persos envoient (Octave, Sauge)")
	eq(total, 181170 + 47970, "total à centraliser")
	G:Log(db, "sa", "ba", 47970, 30 * 86400) -- 70 jours plus tôt : oublié au prochain envoi
	G:Log(db, "oc", "ba", 181170, 100 * 86400)
	local sum, letters = G:Received(db, "ba", 100 * 86400, 30)
	eq(sum, 181170, "reçu sur 30 jours")
	eq(letters, 1, "une lettre")
	eq(#db.goldLog, 1, "journal : 60 jours gardés")
end)

test("repaire : besoins des persos (or renvoyé par le perso central)", function()
	local H = load()
	local G = H.Repaire.Gold
	local chars = {
		ba = { name = "Basile", money = 1184000 },
		oc = { name = "Octave", money = 231200 },
		li = { name = "Lise", money = 23000 },
		ro = { name = "Ronce", money = 37500, mail = { money = 10000 } },
	}
	local db = { goldChar = "ba" }
	eq(G:Missing(87000, 23000, 50000), 114000, "sous sa réserve : réserve complétée, plus le besoin")
	eq(G:Missing(24500, 37500 + 10000, 50000), 27000, "or au courrier compté")
	eq(G:Missing(24500, 90000, 50000), nil, "a de quoi")
	eq(G:Missing(0, 0, 50000), nil, "sans besoin : rien")
	local needs = { oc = 41000, li = 87000, ro = 24500, ba = 500000 }
	local rows, total, n, give, ng = G:Plan(chars, db, needs)
	local by = {}
	for _, r in ipairs(rows) do by[r.key] = r end
	eq(by.oc.send, 231200 - 50000 - 41000 - 30, "le besoin s'ajoute à la réserve")
	eq(by.li.get, 114000, "Lise reçoit de quoi avoir sa réserve et son besoin")
	eq(by.ro.get, 27000, "Ronce : l'or au courrier compté")
	eq(by.ba.need, 0, "le perso central n'a pas de besoin compté")
	eq(n, 1, "un perso envoie")
	eq(total, by.oc.send, "total à centraliser")
	eq(give, 114000 + 27000, "or renvoyé pour les besoins")
	eq(ng, 2, "deux persos reçoivent")
	-- l'or déjà envoyé attend au courrier : pas renvoyé
	chars.li.mail = { money = 114000 }
	rows, total, n, give, ng = G:Plan(chars, db, needs)
	eq(ng, 1, "or déjà envoyé à Lise : plus rien à lui envoyer")
	db.goldCover = false
	rows, total, n, give, ng = G:Plan(chars, db, needs)
	eq(give + ng, 0, "couvrir les besoins coupé : rien de renvoyé")
	G:Log(db, "oc", "ba", 140000, 100 * 86400)
	G:Log(db, "ba", "li", 87000, 100 * 86400)
	local sum, letters, back = G:Received(db, "ba", 100 * 86400, 30)
	eq(sum, 140000, "reçu")
	eq(letters, 1, "une lettre reçue")
	eq(back, 87000, "renvoyé aux persos")
	-- besoins déclarés par les modules, par le noyau
	H:SetGoldNeedSource("b", function(key) return key == "li" and { { title = "liste", n = 2500 } } or nil end)
	H:SetGoldNeedSource("a", function(key, opts)
		return { { title = opts.next and "palier" or "maintenant", n = key == "li" and 6000 or 0 } }
	end)
	local list, n2 = H:GoldNeeds("li", { next = true })
	eq(#list, 2, "deux besoins (montant nul ignoré)")
	eq(list[1].title, "palier", "dans l'ordre des modules")
	eq(n2, 8500, "total des besoins")
	local t = G:Needs(chars, db)
	eq(t.li, 8500, "besoins de chaque perso")
	eq(t.oc, nil, "sans besoin : absent")
	-- jusqu'où couvrir : réglage de tous, niveau propre à un perso oublié quand il l'atteint
	eq(G:Ahead({}), 2, "d'avance : 2 niveaux par défaut")
	eq(G:Ahead({ goldNext = false }), 0, "ancien réglage « prochain palier » coupé : 0")
	local d2 = { goldAhead = 4, goldUpTo = { li = 34, ro = 30 } }
	eq(G:UpTo(d2, "oc", 28), 32, "niveau + 4")
	eq(G:UpTo(d2, "oc", 58), 60, "jamais au-delà de 60")
	local up, own = G:UpTo(d2, "li", 28)
	eq(up, 34, "niveau propre")
	eq(own, true, "signalé comme propre")
	up, own = G:UpTo(d2, "ro", 30)
	eq(up .. tostring(own), "34false", "atteint : revient au réglage de tous")
	eq(d2.goldUpTo.ro, nil, "niveau atteint oublié")
	H:SetGoldNeedSource("a", nil)
	eq(select(2, H:GoldNeeds("li")), 2500, "source enlevée")
end)

test("progression : besoins d'or chez le maître (maintenant, prochain palier)", function()
	local H = load()
	local Tr = H.Progression.Trainer
	local summary = { levels = {
		{ spells = { { name = "Soins", rank = 2, cost = 1000, level = 28, state = "buy" },
			{ name = "Bouclier", rank = 5, cost = 1400, level = 28, state = "skip" } } },
		{ spells = { { name = "Renvoi", rank = 2, cost = 10000, level = 30, state = "buy" },
			{ name = "Prière", rank = 2, cost = 12000, level = 30, state = "buy" } } },
		{ spells = { { name = "Dissipation", rank = 2, cost = 8000, level = 32, state = "buy" } } },
	} }
	local now, ahead = Tr:GoldNeed(summary, 29, 31)
	eq(now.cost, 1000, "sorts de maintenant (sauté : pas compté)")
	eq(ahead.from .. "-" .. ahead.to, "30-30", "palier suivant")
	eq(ahead.cost, 22000, "coût du palier")
	eq(ahead.spells[1].name, "Prière", "triés par nom")
	now, ahead = Tr:GoldNeed(summary, 29, 34)
	eq(ahead.from .. "-" .. ahead.to, "30-32", "paliers regroupés jusqu'au niveau choisi")
	eq(ahead.cost, 30000, "coût des paliers")
	now, ahead = Tr:GoldNeed(summary, 29, 29)
	eq(ahead, nil, "rien d'avance")
end)

test("repaire : place des sacs et banques du compte", function()
	local H = load()
	local S = H.Repaire.Stock
	local now = 100 * 24 * 3600
	local chars = {
		a = { slots = { bags = { free = 4, total = 62 }, bank = { free = 10, total = 28 } }, bankAt = now - 7200 },
		b = { slots = { bags = { free = 29, total = 70 }, bank = { free = 8, total = 28 } }, bankAt = now - 41 * 86400 },
		c = { slots = { bags = { free = 34, total = 46 } } },
	}
	local sum = S:Summary(chars, now)
	eq(sum.free, 67, "cases libres du compte")
	eq(sum.total, 178, "cases du compte")
	eq(sum.fullest.key, "a", "le plus plein")
	eq(sum.stale, 2, "banques à revoir : 41 jours et jamais")
	eq(sum.rows[1].key, "a", "le plus plein d'abord")
	eq(sum.rows[3].bank, nil, "banque jamais ouverte : rien")
end)

test("repaire : où va chaque composant (receveur choisi, tissu partagé, banque / HV)", function()
	local H = load()
	local S = H.Repaire.Stash
	local chars = {
		me = { professions = { Forge = { rank = 96 }, Minage = { rank = 115 } } },
		la = { professions = { ["Travail du cuir"] = { rank = 54 }, Minage = { rank = 60 } } },
		pr = { professions = { Couture = { rank = 75 } } },
		ma = { professions = { Secourisme = { rank = 85 } } },
		ar = { professions = {} },
	}
	local uses = { [2770] = { Minage = true }, [2318] = { ["Travail du cuir"] = true },
		[2589] = { Couture = true, Secourisme = true } }
	local holdings = { me = { [2770] = 20, [2318] = 24, [2589] = 31, [1206] = 3 }, la = { [2770] = 5 }, pr = {}, ma = {},
		ar = {} }
	local opts = { uses = function(id) return uses[id] end, trade = { [1206] = true }, keep = {}, chosen = {},
		hv = "ar", need = function(key, prof, id) return (key == "pr" and id == 2589) and 20 or 0 end,
		tailor = "Couture", firstAid = "Secourisme" }
	local moves, keepers = S:Allocate(chars, holdings, { 1206, 2318, 2589, 2770 }, opts)
	local function moved(id, to)
		local n = 0
		for _, m in ipairs(moves) do if m.id == id and m.to == to then n = n + m.n end end
		return n
	end
	eq(moved(2770, "me"), 5, "minerai : Lapine envoie au plus haut (Bière 115)")
	eq(moved(2318, "la"), 24, "cuir : à Lapine")
	eq(moved(2589, "pr"), 20, "lin : 20 au couturier (son plan)")
	eq(moved(2589, "ma"), 11, "lin : le surplus au secouriste")
	eq(moved(1206, "ar"), 3, "personne ne s'en sert : au perso banque / HV")
	-- cuir : 1 recette de couture, 12 de travail du cuir : au travail du cuir
	uses[2319] = { Couture = 1, ["Travail du cuir"] = 12 }
	holdings.me[2319] = 10
	local m2 = S:Allocate(chars, holdings, { 2319 }, opts)
	eq(m2[1] and m2[1].to, "la", "cuir moyen : au métier qui s'en sert le plus")
	eq(keepers[2770].me, true, "Bière garde son minerai")
	eq(S:Recipient(chars, "Alchimie", "ar"), "ar", "receveur choisi même sans le métier (pas encore appris)")
	eq(S:Recipient(chars, "Alchimie", nil), nil, "métier que personne n'a : personne")
	local saved = opts.chosen
	opts.chosen = nil
	eq(type(S:Allocate(chars, holdings, { 2770 }, opts)), "table", "sans receveurs choisis (onglet jamais ouvert) : pas d'erreur")
	opts.chosen = saved
	opts.chosen = { Minage = "la" }
	moves = S:Allocate(chars, holdings, { 2770 }, opts)
	eq(moved(2770, "la"), 20, "minage reçu par Lapine (choix du joueur)")
	-- panneau de la banque de Bière : ce qu'elle range, ce qu'elle envoie
	moves, keepers = S:Allocate(chars, holdings, { 1206, 2318, 2589, 2770 }, { uses = opts.uses, trade = opts.trade,
		keep = {}, chosen = {}, hv = "ar", need = opts.need, tailor = "Couture", firstAid = "Secourisme" })
	local stacks = { { bag = 0, slot = 1, id = 2770, count = 20 }, { bag = 0, slot = 2, id = 2318, count = 24 } }
	local res = S:ForMe("me", stacks, moves, keepers)
	eq(#res.bank, 1, "minerai : dans sa banque")
	eq(res.send.la and #res.send.la.items, 1, "cuir : à envoyer à Lapine")
	-- une partie seulement d'une pile part : la pile est rendue coupée (0.7.88) ; les petites piles partent entières
	local part = { { from = "me", to = "hv", id = 2589, n = 5 } }
	local big = { bag = 0, slot = 3, id = 2589, count = 25 }
	res = S:ForMe("me", { big }, part, { [2589] = { me = true } })
	local it = res.send.hv and res.send.hv.items[1]
	eq(it and (it.count .. (it.split and " coupée" or "") .. " " .. it.bag .. ":" .. it.slot), "5 coupée 0:3", "5 sur 25 : pile coupée")
	eq(#res.bank, 0, "pile coupée : pas rangée en banque cette fois")
	res = S:ForMe("me", { big, { bag = 0, slot = 4, id = 2589, count = 5 } },
		{ { from = "me", to = "hv", id = 2589, n = 5 } }, { [2589] = { me = true } })
	it = res.send.hv.items[1]
	eq(#res.send.hv.items .. " " .. it.slot .. (it.split and " coupée" or ""), "1 4", "après la coupe : la pile de 5 part, entière")
	eq(#res.bank, 1, "le reste : rangé en banque")
	res = S:ForMe("me", { { bag = 0, slot = 1, id = 2589, count = 3 }, { bag = 0, slot = 2, id = 2589, count = 20 } },
		{ { from = "me", to = "hv", id = 2589, n = 5 } }, {})
	local got = {}
	for _, x in ipairs(res.send.hv.items) do got[#got + 1] = x.count .. (x.split and "c" or "") end
	eq(table.concat(got, " "), "3 2c", "3 entières, puis 2 coupées de la pile de 20")
	-- objet réservé à une classe : au perso de cette classe le plus haut, même si un métier s'en sert
	chars.ma.class, chars.ma.level = "MAGE", 20
	chars.pr.class, chars.pr.level = "MAGE", 12
	chars.me.class = "PALADIN"
	holdings.me[999001] = 1
	uses[999001] = { Forge = 3 }
	moves = S:Allocate(chars, holdings, { 999001 }, { uses = opts.uses, trade = opts.trade, keep = {}, chosen = {},
		hv = "ar", need = opts.need, tailor = "Couture", firstAid = "Secourisme",
		classOf = function(id) return id == 999001 and { MAGE = true } or nil end, classLine = "Objets de classe" })
	eq(moved(999001, "ma"), 1, "parchemin de mage : au mage le plus haut")
	eq(moves[1] and moves[1].prof, "Objets de classe", "parchemin de mage : ligne « Objets de classe »")
	eq(S:ClassRecipient(chars, { DRUID = true }), nil, "classe absente du compte : personne")
	-- herbe : à l'alchimiste ; sans alchimiste, à l'herboriste (0.7.22)
	chars.ar.professions = { Herboristerie = { rank = 40 } }
	uses[765] = { Alchimie = 4 }
	holdings.me[765] = 12
	local herbOpts = { uses = opts.uses, trade = { [765] = true }, keep = {}, chosen = {}, hv = "la", need = opts.need,
		tailor = "Couture", firstAid = "Secourisme",
		gatherOf = function(id) return id == 765 and "Herboristerie" or nil end }
	moves, keepers = S:Allocate(chars, holdings, { 765 }, herbOpts)
	eq(moved(765, "ar"), 12, "herbe sans alchimiste : à l'herboriste")
	eq(keepers[765] and keepers[765].ar, true, "l'herboriste la garde")
	chars.pr.professions.Alchimie = { rank = 30 }
	moves = S:Allocate(chars, holdings, { 765 }, herbOpts)
	eq(moved(765, "pr"), 12, "avec un alchimiste : à l'alchimiste")
	-- servie surtout par l'Alchimie (personne), un peu par la Couture (Prêt) : à l'herboriste quand même (Mage royal)
	chars.pr.professions.Alchimie = nil
	uses[765] = { Alchimie = 10, Couture = 1 }
	moves = S:Allocate(chars, holdings, { 765 }, herbOpts)
	eq(moved(765, "ar"), 12, "herbe d'abord alchimique, sans alchimiste : à l'herboriste, pas au couturier")
	chars.pr.professions.Alchimie = { rank = 30 }
	chars.pr.professions.Alchimie = nil
	uses[765] = nil
	moves = S:Allocate(chars, holdings, { 765 }, herbOpts)
	eq(moved(765, "ar"), 12, "herbe dont personne ne se sert : à l'herboriste, pas au perso banque / HV")
	local R2 = H.SavoirFaire
	if R2 then
		local idx = R2.Recipes:ReagentIndex({ catalog = { Forge = { [1] = { reag = { { id = 2840, n = 2 } } } } } }, nil)
		eq(idx[2840] and idx[2840].Forge, 1, "index des composants : barre de cuivre, forge (1 recette)")
	end
end)

test("rangement : perso Banque, perso HV et objets désignés (0.7.25)", function()
	local H = load()
	local S = H.Repaire.Stash
	local chars = {
		la = { professions = { ["Travail du cuir"] = { rank = 54 } } },
		ba = { professions = {} },
		hv = { professions = {} },
	}
	local uses = { [2318] = { ["Travail du cuir"] = 12 } }
	local holdings = { la = {}, ba = {}, hv = {}, me = { [2318] = 10, [1206] = 2, [5500] = 1, [7000] = 4 } }
	chars.me = { professions = {} }
	local dest = { [5500] = "hv", [7000] = "keep" }
	local moves, keepers = S:Allocate(chars, holdings, { 1206, 2318, 5500, 7000 }, {
		uses = function(id) return uses[id] end, trade = { [1206] = true, [2318] = true }, keep = {}, chosen = {},
		bank = "ba", ah = "hv", dest = function(id) return dest[id] end, tailor = "Couture", firstAid = "Secourisme" })
	local function to(id)
		for _, m in ipairs(moves) do if m.id == id then return m.to, m.role, m.prof end end
	end
	local t, role = to(1206)
	eq(t, "ba", "personne ne s'en sert : au perso Banque")
	eq(role, "bank", "rôle Banque")
	eq(keepers[1206] and keepers[1206].ba, true, "le perso Banque le range dans sa banque")
	t, role = to(5500)
	eq(t, "hv", "désigné à vendre : au perso HV")
	eq(role, "hv", "rôle HV")
	eq(keepers[5500], nil, "le perso HV le garde dans ses sacs (pas rangé en banque)")
	eq(to(7000), nil, "gardé sur moi : ne bouge pas")
	eq(to(2318), "la", "cuir : toujours au travail du cuir")
	-- désigné « banque » alors qu'un métier s'en sert : le choix du joueur passe avant
	dest[2318] = "bank"
	moves = S:Allocate(chars, holdings, { 2318 }, {
		uses = function(id) return uses[id] end, trade = { [2318] = true }, keep = {}, chosen = {},
		bank = "ba", ah = "hv", dest = function(id) return dest[id] end, tailor = "Couture", firstAid = "Secourisme" })
	eq(to(2318), "ba", "désigné : au perso Banque, même si un métier s'en sert")
end)

test("rangement : outils de métier (0.7.25)", function()
	local H = load()
	local S = H.Repaire.Stash
	local chars = {
		pr = { professions = { Enchantement = { rank = 76 }, Cuisine = { rank = 1 } } },
		bb = { professions = { Cuisine = { rank = 69 } } },
		ba = { professions = {} },
	}
	-- bâtonnet chez l'enchanteur et chez le perso Banque ; silex et amadou chez deux cuisiniers ; marteau : pas de forgeron
	local holdings = { pr = { [6218] = 1, [4471] = 1 }, bb = { [4471] = 1 }, ba = { [6218] = 1, [5956] = 1 } }
	local tools = { [6218] = "Enchantement", [4471] = "Cuisine", [5956] = "Forge" }
	local moves, keepers = S:Allocate(chars, holdings, { 4471, 5956, 6218 }, {
		uses = function() return nil end, trade = { [4471] = true, [5956] = true, [6218] = true }, keep = {},
		chosen = { Cuisine = "pr" }, bank = "ba", toolOf = function(id) return tools[id] end,
		tailor = "Couture", firstAid = "Secourisme" })
	local function list(id)
		local out = {}
		for _, m in ipairs(moves) do if m.id == id then out[#out + 1] = m end end
		return out
	end
	eq(#list(6218), 1, "bâtonnet : seul celui du perso Banque bouge")
	eq(list(6218)[1] and list(6218)[1].to, "pr", "bâtonnet : à l'enchanteur")
	eq(list(6218)[1] and list(6218)[1].prof, "Enchantement", "bâtonnet : ligne Enchantement")
	eq(#list(4471), 0, "silex et amadou : chaque cuisinier garde le sien")
	eq(#list(5956), 0, "marteau sans forgeron : ne part pas au perso Banque")
	eq(keepers[6218], nil, "outil : pas rangé en banque (dans les sacs)")
	eq(keepers[4471], nil, "outil : pas rangé en banque")
end)

test("rangement : perso HV, équipement et surplus (0.7.26)", function()
	local H = load()
	local S = H.Repaire.Stash
	local chars = {
		la = { professions = { ["Travail du cuir"] = { rank = 54 } } },
		en = { professions = { Enchantement = { rank = 50 } } },
		hv = { professions = {} },
		me = { professions = {} },
	}
	local uses = { [2318] = { ["Travail du cuir"] = 12 }, [9000] = { Enchantement = 1 } }
	local gear = { [9000] = true }
	local function run(holdings, opts)
		local o = { uses = function(id) return uses[id] end, trade = { [2318] = true }, keep = {}, chosen = {},
			ah = "hv", gear = function(id) return gear[id] end, tailor = "Couture", firstAid = "Secourisme" }
		for k, v in pairs(opts) do o[k] = v end
		return S:Allocate(chars, holdings, { 2318, 9000 }, o)
	end
	local function sum(moves, id, to)
		local n = 0
		for _, m in ipairs(moves) do if m.id == id and m.to == to then n = n + m.n end end
		return n
	end
	-- règles coupées : comme avant
	local holdings = { la = { [2318] = 40 }, en = {}, hv = {}, me = { [2318] = 100, [9000] = 1 } }
	local moves = run(holdings, {})
	eq(sum(moves, 2318, "la"), 100, "sans seuil : tout le cuir au travail du cuir")
	eq(sum(moves, 9000, "en"), 1, "équipement : à l'enchanteur")
	-- équipement au perso HV
	local forSale
	moves, _, forSale = run(holdings, { hvGear = true })
	eq(sum(moves, 9000, "hv"), 1, "équipement : au perso HV")
	eq(sum(moves, 9000, "en"), 0, "plus à l'enchanteur")
	eq(forSale[9000] and forSale[9000].why, "gear", "à vendre : équipement")
	-- surplus : 140 sur le compte, seuil 100 » 40 au perso HV, pris dans ce qui partait au travail du cuir
	moves, _, forSale = run(holdings, { surplus = 100 })
	eq(sum(moves, 2318, "hv"), 40, "surplus au-delà de 100 : 40 au perso HV")
	eq(sum(moves, 2318, "la"), 60, "le reste au travail du cuir")
	eq(forSale[2318] and forSale[2318].n, 40, "à vendre : 40")
	-- le perso HV en a déjà 30 : il les garde, 10 de plus seulement
	holdings = { la = { [2318] = 40 }, en = {}, hv = { [2318] = 30 }, me = { [2318] = 70 } }
	moves = run(holdings, { surplus = 100 })
	eq(sum(moves, 2318, "hv"), 10, "le perso HV garde les siens, en reçoit 10")
	eq(sum(moves, 2318, "la"), 60, "le reste au travail du cuir (il en a 40 : 100 en tout)")
	-- tout est déjà chez le receveur : le surplus part de chez lui
	holdings = { la = { [2318] = 150 }, en = {}, hv = {}, me = {} }
	moves = run(holdings, { surplus = 100 })
	eq(sum(moves, 2318, "hv"), 50, "surplus pris chez le receveur")
	-- désigné « gardé sur moi » : pas de surplus
	moves = run(holdings, { surplus = 100, dest = function(id) return id == 2318 and "keep" or nil end })
	eq(sum(moves, 2318, "hv"), 0, "gardé sur moi : rien au perso HV")
end)

test("rangement : prix à 1 pc sous la vente la moins chère (0.7.26)", function()
	local H = load()
	local S = H.Repaire.Stash
	eq(S:Undercut({ { price = 120 }, { price = 150 } }, 1), 119, "1 pc de moins")
	eq(S:Undercut({ { price = 120, mine = true }, { price = 150 } }, 1), 120, "la moins chère est à moi : même prix")
	eq(S:Undercut({ { price = 150 }, { price = 120, mine = true }, { price = 120 } }, 1), 120, "à égalité avec la mienne : même prix")
	eq(S:Undercut({ { price = 12050 } }, 100), 12000, "sans cuivre : à l'argent en dessous")
	eq(S:Undercut({ { price = 1 } }, 1), 1, "jamais sous 1 pc")
	eq(S:Undercut({}, 1), nil, "aucune vente : pas de prix")
end)

test("rangement : ranger tout le compte, trajet (0.7.27)", function()
	local H = load()
	local S = H.Repaire.Stash
	-- sa (en jeu) envoie du tissu à li (sacs 20, banque 11) ; ga envoie à ba (perso Banque) ; sa garde son cuir
	local moves = {
		{ id = 2589, from = "sa", to = "li", n = 31, prof = "Couture" },
		{ id = 1206, from = "ga", to = "ba", n = 6, role = "bank" },
	}
	local keepers = { [2589] = { li = true }, [1206] = { ba = true }, [2318] = { sa = true } }
	local places = {
		sa = { [2589] = { bags = 20, bank = 11 }, [2318] = { bags = 40 } },
		ga = { [1206] = { bags = 6 } },
		li = {}, ba = {},
	}
	local plan = S:TidyPlan(moves, keepers, places, "sa", { bank = "ba" })
	local order = {}
	for i, b in ipairs(plan.blocks) do order[i] = b.key end
	eq(table.concat(order, ","), "sa,ga,li,ba", "ordre : en jeu, envoie, reçoit, perso Banque")
	local kinds = {}
	for i, l in ipairs(plan.blocks[1].lines) do kinds[i] = l.kind .. (l.to and (">" .. l.to) or "") end
	eq(table.concat(kinds, ","), "out,stash,send>li", "sa : sortir, ranger, envoyer")
	eq(plan.blocks[1].lines[1].items[1].n, 11, "sortir de la banque : 11")
	local liKinds = {}
	for i, l in ipairs(plan.blocks[3].lines) do liKinds[i] = l.kind end
	eq(table.concat(liKinds, ","), "mail,stash", "li : relever, ranger")
	eq(plan.blocks[4].tags[1], "bank", "ba : perso Banque")
	local total, done = S:TidyProgress(plan, moves, keepers, places, "sa")
	eq(total, 8, "8 étapes")
	eq(done, 0, "rien de fait")
	eq(plan.blocks[1].lines[1].state, "now", "première étape du perso en jeu")
	-- sa a tout sorti, rangé son cuir et envoyé : le tissu est dans le courrier de li
	places.sa = { [2318] = { bank = 40 } }
	places.li = { [2589] = { mail = 31 } }
	moves = { { id = 1206, from = "ga", to = "ba", n = 6, role = "bank" } }
	total, done = S:TidyProgress(plan, moves, keepers, places, "sa")
	eq(done, 3, "sa : 3 étapes faites")
	eq(plan.blocks[3].lines[1].done, false, "li : courrier pas encore relevé")
	-- li relève et range
	places.li = { [2589] = { bank = 31 } }
	S:TidyProgress(plan, moves, keepers, places, "li")
	eq(plan.blocks[3].lines[1].done and plan.blocks[3].lines[2].done, true, "li : relevé et rangé")
	eq(plan.blocks[4].lines[1].done, false, "ba : attend encore l'envoi de ga")
end)

test("rangement : trajet malin, le moins de connexions (0.7.27)", function()
	local H = load()
	local S = H.Repaire.Stash
	-- me (en jeu) envoie à bb et attend de fz ; fz envoie à me et à bb ; bb ne fait que recevoir
	local moves = {
		{ id = 1, from = "me", to = "bb", n = 2 },
		{ id = 2, from = "fz", to = "me", n = 3 },
		{ id = 3, from = "fz", to = "bb", n = 1 },
	}
	local keepers = { [1] = { bb = true }, [2] = { me = true }, [3] = { bb = true } }
	local places = { me = { [1] = { bags = 2 } }, fz = { [2] = { bags = 3 }, [3] = { mail = 1 } }, bb = { [3] = { mail = 4 } } }
	local plan = S:TidyPlan(moves, keepers, places, "me", {})
	local order = {}
	for i, b in ipairs(plan.blocks) do order[i] = b.key .. ":" .. b.part end
	eq(table.concat(order, ","), "me:send,fz:all,bb:all,me:recv", "en jeu : envoie d'abord, revient après fz ; bb une seule fois")
	local fzKinds = {}
	for i, l in ipairs(plan.blocks[2].lines) do fzKinds[i] = l.kind end
	eq(table.concat(fzKinds, ","), "mail,send,send", "fz : relever ce qui part (dans son courrier), puis envoyer")
	local bbMail = plan.blocks[3].lines[1]
	eq(bbMail.kind, "mail", "bb : relever")
	local m3
	for _, it in ipairs(bbMail.items) do if it.id == 3 then m3 = it end end
	eq(m3 and m3.n, 5, "bb : 4 déjà au courrier + 1 de fz")
	eq(m3 and m3.from.mail, 4, "origine : courrier")
	eq(m3 and m3.from.fz, 1, "origine : fz")
	eq(plan.blocks[4].tags[1], "back", "me revient")
	-- envois croisés : a envoie à b, b à a » l'un passe deux fois, pas les deux
	moves = { { id = 1, from = "a", to = "b", n = 1 }, { id = 2, from = "b", to = "a", n = 1 } }
	keepers = { [1] = { b = true }, [2] = { a = true } }
	places = { a = { [1] = { bags = 1 } }, b = { [2] = { bags = 1 } } }
	plan = S:TidyPlan(moves, keepers, places, "zz", {})
	order = {}
	for i, b in ipairs(plan.blocks) do order[i] = b.key .. ":" .. b.part end
	eq(table.concat(order, ","), "a:send,b:all,a:recv", "envois croisés : trois passages")
end)

test("quêtes : race et classe, couleur, zones, état", function()
	local H = load()
	local Q = H.Quetes.Quests
	local index = {
		[7] = { lvl = 2, req = 1, zone = 12, races = 77, classes = 0 },     -- Alliance
		[8] = { lvl = 5, req = 1, zone = 12, races = 178, classes = 0 },    -- Horde
		[9] = { lvl = 9, req = 5, zone = 12, races = 0, classes = 0 },
		[10] = { lvl = 18, req = 15, zone = 12, races = 0, classes = 0 },
		[11] = { lvl = 30, req = 20, zone = 331, races = 0, classes = 0 },
		[12] = { lvl = 10, req = 10, zone = -262, races = 0, classes = 16 }, -- prêtre
		[13] = { lvl = 10, req = 10, zone = -161, races = 0, classes = 128 }, -- mage
		[14] = { lvl = 20, req = 15, zone = -24, races = 0, classes = 0 },    -- herboristerie
	}
	local c = { race = "Human", class = "PRIEST", level = 12 }
	eq(Q:Allowed(index[7], c), true, "humain : quête de l'Alliance")
	eq(Q:Allowed(index[8], c), false, "humain : pas de quête de la Horde")
	eq(Q:Allowed(index[13], c), false, "prêtre : pas de quête de mage")
	eq(Q:Allowed(index[8], { race = "Inconnue", class = "PRIEST" }), true, "race inconnue : oui")
	eq(Q:Difficulty(9, 12), "gain", "niv. 9 pour un 12 : vert")
	eq(Q:Difficulty(5, 12), "text3", "niv. 5 pour un 12 : gris")
	eq(Q:Difficulty(13, 12), "gold", "niv. 13 pour un 12 : jaune")
	eq(Q:Difficulty(15, 12), "diff0", "niv. 15 pour un 12 : orange")
	eq(Q:Difficulty(18, 12), "diff4", "niv. 18 pour un 12 : rouge")
	eq(Q:GrayLevel(60), 51, "gris sous 52 au niveau 60")
	local done, log = { [7] = true }, { [9] = true }
	eq(Q:State(7, index[7], c, done, log), "done", "faite")
	eq(Q:State(9, index[9], c, done, log), "prog", "en cours")
	eq(Q:State(10, index[10], c, done, log), "high", "niveau requis pas atteint")
	eq(Q:State(11, index[11], { level = 25 }, done, log), "todo", "à faire")
	local zones = Q:Zones(index, c, done)
	eq(#zones, 4, "zones : Elwynn, Orneval, classe, autres")
	eq(zones[1].key, 12, "zones : la plus basse d'abord")
	eq(zones[1].total, 3, "Elwynn : 3 quêtes pour un humain")
	eq(zones[1].done, 1, "Elwynn : 1 faite")
	eq(zones[3].key, "class", "catégorie de classe après les zones")
	eq(zones[4].key, "other", "autres quêtes en dernier")
	local list = Q:ZoneQuests(index, 12, c, done, log, true)
	eq(#list, 2, "Elwynn sans les faites : 2")
	eq(list[1].id, 9, "triées par niveau")
	local d, p, n = Q:Summary(index, c, done, log)
	eq(d .. "/" .. p .. "/" .. n, "1/1/6", "résumé : faites, en cours, possibles")
	local by = Q:DoneBy(7, { a = { [7] = true }, b = {}, me = { [7] = true } }, "me")
	eq(#by, 1, "faite par les autres persos seulement")
	eq(Q:Set({ 3, 5 })[5], true, "liste » ensemble")
	eq(Q:SideRaces(0, "H"), 178, "donneur de la Horde : races de la Horde")
	eq(Q:SideRaces(0, "AH"), 0, "donneur des deux camps : toutes les races")
	eq(Q:SideRaces(77, "H"), 77, "races déjà données : gardées")
	eq(Q:Allowed({ races = Q:SideRaces(0, "H") }, c), false, "humain : pas la version Horde")
end)

test("marchand : composants lus dans l'infobulle, suggestions, ce qui manque", function()
	local H = load()
	local M = H.Marchand.Calc
	-- ligne du jeu (essai /hydre composants, 04/12/2026)
	local names = M:ReagentNames("Composants : |n|cffff2020Symbole de divinité|r")
	eq(#names, 1, "un composant")
	eq(names[1], "Symbole de divinité", "nom sans couleur ni préfixe")
	names = M:ReagentNames("Composants : Poudre des arcanes (2), Bougie sacrée")
	eq(#names, 2, "deux composants")
	eq(names[1], "Poudre des arcanes", "quantité retirée")
	eq(names[2], "Bougie sacrée", "second composant")
	eq(#M:ReagentNames(nil), 0, "rien")
	-- suggestions : moins ce qui est suivi ou refusé, quantité de départ
	local found = { [21177] = "Bénédiction des rois supérieure", [17033] = "Intervention divine", [17030] = "Réincarnation" }
	local sug = M:Suggestions(found, { [17033] = { keep = 5 } }, { [17030] = true })
	eq(#sug, 1, "une suggestion (une suivie, une refusée)")
	eq(sug[1].id, 21177, "Symbole des rois")
	eq(sug[1].keep, 100, "100 proposés")
	-- ce qui manque : garder 200, il en a 46 » 154 ; prix connu » coût
	local rows, total, missing = M:Plan({ [2515] = { keep = 200 }, [17033] = { keep = 5 } },
		function(id) return id == 2515 and 46 or 5 end, { [2515] = 10 })
	eq(#rows, 2, "deux objets suivis")
	eq(missing, 1, "un seul manque")
	local arrows
	for _, r in ipairs(rows) do if r.id == 2515 then arrows = r end end
	eq(arrows.buy, 154, "154 à acheter")
	eq(arrows.cost, 1540, "coût")
	eq(total, 1540, "total (prix connus)")
	eq(M:Keep("0"), nil, "0 : plus suivi")
	eq(M:Keep(5000), 1000, "1000 au plus")
end)

test("marchand : achat chez le marchand (lots, piles, plafond, or)", function()
	local H = load()
	local M = H.Marchand.Calc
	local rows = {
		{ id = 2515, buy = 154, have = 46, keep = 200 }, -- flèches : vendues par 200, 10 pc le lot
		{ id = 17033, buy = 3, have = 2, keep = 5 },     -- symboles : à l'unité, 25 pc
		{ id = 999, buy = 4, have = 0, keep = 4 },       -- pas vendu ici
		{ id = 17020, buy = 0, have = 20, keep = 20 },   -- rien à acheter
	}
	local offers = { [2515] = { index = 3, lot = 10, stack = 200 }, [17033] = { index = 5, lot = 25, stack = 1 } }
	local stacks = function(id) return id == 2515 and 200 or 20 end
	local p = M:BuyPlan(rows, offers, 100000, false, stacks)
	eq(#p.here, 2, "deux objets vendus ici")
	eq(#p.other, 1, "un ailleurs")
	eq(p.here[1].qty, 200, "un lot entier de flèches")
	eq(#p.here[1].calls, 1, "un appel par lot")
	eq(p.here[2].qty, 3, "trois symboles")
	eq(p.here[2].calls[1], 3, "en un appel")
	eq(p.cost, 10 + 75, "coût")
	eq(p.slots, 1, "flèches : 46 + 200 sur deux piles de 200 ; symboles : même pile")
	eq(p.cut, nil, "tout passe")
	-- plafond : 50 pc » le lot de flèches (10), puis 1 symbole (25) sur 3
	p = M:BuyPlan(rows, offers, 50, false, stacks)
	eq(p.here[2].qty, 1, "un seul symbole")
	eq(p.here[2].cut, "cap", "coupé par le plafond")
	eq(p.cut, "cap", "plan coupé")
	eq(p.cost, 35, "coût dans le plafond")
	p = M:BuyPlan(rows, offers, 5, true, stacks)
	eq(p.here[1].qty, 0, "pas assez d'or pour un lot")
	eq(p.cut, "money", "coupé par l'or")
	-- à l'unité, plus d'une pile : un appel par pile
	p = M:BuyPlan({ { id = 1, buy = 45, have = 0, keep = 45 } }, { [1] = { index = 1, lot = 1, stack = 1 } }, 1000, false,
		function() return 20 end)
	eq(#p.here[1].calls, 3, "20 + 20 + 5")
	eq(p.slots, 3, "trois cases")
end)

test("marchand : vente (gris, liste à vendre, jamais vendre) et gains sur 30 jours", function()
	local H = load()
	local M = H.Marchand.Calc
	local slots = {
		{ bag = 0, slot = 1, id = 10, quality = 0, count = 5, price = 9 },   -- gris
		{ bag = 0, slot = 2, id = 10, quality = 0, count = 2, price = 9 },   -- gris, même objet
		{ bag = 0, slot = 3, id = 11, quality = 0, count = 1, price = 4 },   -- gris, jamais vendre
		{ bag = 1, slot = 1, id = 20, quality = 2, count = 1, price = 102 }, -- marqué à vendre
		{ bag = 1, slot = 2, id = 21, quality = 1, count = 3, price = 50 },  -- rien
		{ bag = 1, slot = 3, id = 12, quality = 0, count = 1, price = 0, noValue = true }, -- gris sans valeur
		{ bag = 1, slot = 4, id = 13, quality = 0, count = 1, price = 7, locked = true },  -- verrouillé
	}
	local opts = { grey = true, marked = true, sell = { [20] = true }, keep = { [11] = true } }
	local p = M:SellPlan(slots, opts)
	eq(p.n, 3, "trois cases")
	eq(#p.items, 2, "deux objets")
	eq(p.items[1].id, 20, "le plus cher d'abord")
	eq(p.items[2].count, 7, "gris regroupés")
	eq(p.total, 102 + 63, "total")
	opts.grey = false
	eq(M:SellPlan(slots, opts).n, 1, "gris coupés : la liste seulement")
	opts.grey, opts.marked = true, false
	eq(M:SellPlan(slots, opts).n, 2, "liste coupée : les gris seulement")
	-- gains : les vieilles ventes sont retirées
	local now = 100 * 86400
	local log = { { t = now - 40 * 86400, key = "a", copper = 999, n = 9 }, { t = now - 86400, key = "a", copper = 50, n = 2 },
		{ t = now, key = "b", copper = 80, n = 1 } }
	local total, n, by = M:Earned(log, now, 30)
	eq(total, 130, "30 jours")
	eq(n, 3, "objets")
	eq(by[1].key, "b", "le plus gros d'abord")
	eq(#log, 2, "vieille vente retirée")
end)

test("curseur : texture d'anneau, secousse de la souris", function()
	local H = load()
	local C = H.Interface.Calc
	eq(C.RING_RATIOS[C:RingIndex(48, 4)], 0.085, "4 px sur 48 : trait de 0.085")
	eq(C:RingIndex(128, 1), 1, "très fin")
	eq(C:RingIndex(24, 10), #C.RING_RATIOS, "très épais : le dernier")
	-- souris qui avance tout droit : pas de secousse
	local st, shook = {}, false
	for i = 0, 20 do shook = C:Shake(st, i * 60, 0, i * 0.016) or shook end
	eq(shook, false, "ligne droite")
	-- va-et-vient rapide : secousse
	st, shook = {}, false
	for i = 0, 20 do shook = C:Shake(st, (i % 2 == 0) and 0 or 150, 0, 1 + i * 0.016) or shook end
	eq(shook, true, "va-et-vient")
	-- petits tremblements : pas assez de chemin
	st, shook = {}, false
	for i = 0, 20 do shook = C:Shake(st, (i % 2 == 0) and 0 or 5, 0, 2 + i * 0.016) or shook end
	eq(shook, false, "tremblement")
end)

test("curseur : traînée (historique, points, souris immobile)", function()
	local H = load()
	local C = H.Interface.Calc
	eq(math.floor(C:TrailLife(10) * 100 + 0.5), 60, "10 : 0,6 s")
	local hist = {}
	for i = 0, 40 do C:TrailPush(hist, i * 10, 0, i * 0.02, 0.6) end -- 500 px/s vers la droite
	local x = C:TrailAt(hist, 0.8, 0.1)
	eq(math.floor(x + 0.5), 350, "il y a 0,1 s : 50 px plus tôt")
	eq(C:TrailAt(hist, 0.8, 5), nil, "trop vieux")
	local pts = C:TrailPoints(hist, 0.8, "dots", 10, 400, 0)
	eq(#pts, 10, "dix ronds")
	eq(pts[1].t < pts[10].t, true, "du curseur vers le bout")
	eq(#C:TrailPoints(hist, 0.8, "line", 10, 400, 0), 30, "trait : trois fois plus de points")
	eq(#C:TrailPoints(hist, 0.8, "none", 10, 400, 0), 0, "aucune")
	-- souris immobile : rien
	hist = {}
	for i = 0, 40 do C:TrailPush(hist, 100, 100, i * 0.02, 0.6) end
	eq(#C:TrailPoints(hist, 0.8, "dots", 10, 100, 100), 0, "immobile")
end)

test("lfg : place pour mes rôles, tri des résultats, échelle des donjons", function()
	local H = load()
	local M = H.LFG.Calc
	local dps, tank = { dps = true }, { tank = true }
	local g1 = { id = 1, members = 2, counts = { tank = 1, heal = 1, dps = 0 }, activity = 10, age = 300 }
	local g2 = { id = 2, members = 4, counts = { tank = 0, heal = 1, dps = 3 }, activity = 10, age = 60 }
	local g3 = { id = 3, members = 5, counts = { tank = 1, heal = 1, dps = 3 }, activity = 11, age = 900 }
	local g4 = { id = 4, members = 3 } -- comptes illisibles : place supposée
	local s1 = { id = 5, members = 1, solo = true, activity = 10 }
	local gone = { id = 6, members = 2, delisted = true, activity = 10 }
	eq(M:FitRole(g1, dps), "dps", "dégâts : trois places")
	eq(M:FitRole(g2, dps), nil, "dégâts pleins")
	eq(M:FitRole(g2, tank), "tank", "il manque le tank")
	eq(M:FitRole(g3, dps), nil, "complet")
	eq(M:FitRole(g4, dps), "dps", "illisible : place supposée")
	eq(#M:Missing(g1), 3, "trois places de dégâts")
	-- places rangées tank, soins, dégâts (rôles inconnus : d'après la classe)
	local g5 = { members = 3, counts = { tank = 1, heal = 1, dps = 1 }, list = {
		{ class = "MAGE" }, { class = "PRIEST", role = "heal" }, { class = "WARRIOR" } } }
	local lay = M:Layout(g5)
	eq(#lay, 5, "cinq places")
	eq(lay[1].member.class, "WARRIOR", "tank d'abord")
	eq(lay[2].member.class, "PRIEST", "puis soins")
	eq(lay[3].member.class, "MAGE", "puis dégâts")
	eq(lay[4].empty and lay[4].role, "dps", "places de dégâts libres à la fin")
	lay = M:Layout({ members = 2, counts = { tank = 0, heal = 0, dps = 2 }, list = { { class = "ROGUE" }, { class = "MAGE" } } })
	eq(lay[1].empty and lay[1].role, "tank", "tank libre en premier")
	eq(lay[2].empty and lay[2].role, "heal", "soins libre ensuite")
	eq(lay[3].member.class, "ROGUE", "dégâts après")
	eq(M:Missing(g4)[1], "any", "illisible : places sans rôle")
	local sp = M:Split({ g1, g2, g3, g4, s1, gone }, dps)
	eq(#sp.fit, 2, "deux groupes avec une place")
	eq(#sp.other, 2, "deux sans place")
	eq(#sp.solo, 1, "un joueur seul")
	eq(sp.other[1].id, 2, "le plus récent d'abord")
	eq(#M:Split({ g1, g2, g3, s1 }, dps, 11).other, 1, "un seul donjon")
	eq(M:CountByActivity({ g1, g2, s1, gone })[10], 3, "annonce retirée pas comptée")
	local multi = { id = 50, members = 2, activities = { 10, 11, 10 }, activity = 10 }
	local cm = M:CountByActivity({ multi })
	eq((cm[10] or 0) .. "," .. (cm[11] or 0), "1,1", "annonce pour deux donjons : comptée pour chacun, une fois")
	eq(M:CountByActivity({ g1, g2, s1, gone }, function(r) return not r.solo end)[10], 2, "seulement ceux gardés")
	-- messages reçus pendant que l'annonce est en ligne (0.7.75)
	eq(M:GuessRole("salut, tank dispo pour mortemines ?"), "tank", "tank deviné")
	eq(M:GuessRole("Heal ici si besoin"), "heal", "soins devinés (majuscule)")
	eq(M:GuessRole("dps dispo"), "dps", "dégâts devinés")
	eq(M:GuessRole("je suis soigneur"), "heal", "en français")
	eq(M:GuessRole("dégâts !"), "dps", "accents gardés")
	eq(M:GuessRole("inv"), nil, "rien deviné")
	eq(M:GuessRole("tankette"), nil, "mots entiers seulement")
	local inbox = {}
	M:InboxAdd(inbox, "Chêne Rude", "tank ?", 100)
	M:InboxAdd(inbox, "Lys Ardent", "heal", 200)
	inbox[1].new = false
	M:InboxAdd(inbox, "Chêne Rude-Royaume", "toujours là", 300)
	eq(#inbox, 1 + 1, "une ligne par joueur")
	eq(inbox[1].text .. "," .. tostring(inbox[1].new), "toujours là,true", "dernier message, nouveau à nouveau")
	eq(M:InboxSorted(inbox)[1].name, "Chêne Rude", "le plus récent d'abord")
	local p2 = M:Party({ { name = "A", class = "PRIEST", role = "heal", me = true }, { name = "B", class = "MAGE", role = "dps" } })
	eq(M:InboxFit("tank", p2), "need", "tank qui manque")
	eq(M:InboxFit("heal", p2), "have", "soins déjà là")
	eq(M:InboxFit(nil, p2), nil, "rôle inconnu")
	eq(#M:Split({ multi }, { dps = true }, 11).other + #M:Split({ multi }, { dps = true }, 11).fit, 1, "montrée sous son 2e donjon")
	eq(multi.activity, 11, "donjon regardé gardé pour le message")
	-- rôles : seulement ceux de la classe
	eq(M:Roles({ tank = true }, "MAGE").dps, true, "mage : dégâts")
	eq(M:Roles({ tank = true }, "MAGE").tank, nil, "mage : pas tank")
	eq(M:Roles({ heal = true }, "PRIEST").heal, true, "prêtre : soins")
	-- échelle
	local acts = {
		{ id = 1, name = "Mortemines", min = 17, max = 26 },
		{ id = 2, name = "Cimetière", min = 26, max = 36 },
		{ id = 3, name = "Uldaman", min = 37, max = 45 },
		{ id = 4, name = "Gouffre", min = 13, max = 18 },
	}
	local lad = M:Ladder(acts, 27)
	eq(#lad.mine, 1, "pour toi")
	eq(lad.soon[1].id, 3, "bientôt")
	eq(lad.easy[1].id, 1, "trop faciles : le plus proche d'abord")
	eq(M:Short("Monastère écarlate - Cimetière"), "Monastère écarlate · Cimetière", "nom court")
	eq(M:Short("Excavations : les Fosses"), "Excavations · les Fosses", "deux-points à la française")
end)

test("lfg : message en anglais, buffs, demandes, joueurs croisés", function()
	local H = load()
	local M = H.LFG.Calc
	eq(M:English("Monastère écarlate - Cimetière"), "Scarlet Monastery Graveyard", "aile")
	eq(M:English("Les Mortemines"), "The Deadmines", "donjon")
	eq(M:English("Pic Rochenoire supérieur"), "Upper Blackrock Spire", "supérieur avant inférieur")
	eq(M:English("Excavations : les Paluns"), "Excavation Site: Wetlands", "donjon de Forever : préfixe et zone")
	eq(M:English("Prison d'Alcaz"), "Alcaz Prison", "Alcaz avant la Prison")
	eq(M:English("Quêtes : Hautes-terres Arathies"), "Questing: Arathi Highlands", "zone de quêtes")
	eq(M:English("Les Paluns"), "Wetlands", "zone seule")
	eq(M:English("Truc inconnu"), "Truc inconnu", "inconnu : tel quel")
	eq(M:English("Monastère écarlate - Cathédrale"), "Scarlet Monastery Cathedral", "accent dans le motif")
	eq(M:English("Cœur du Magma"), "Molten Core", "œ dans le motif")
	eq(M:English("Deadmines"), "Deadmines", "déjà anglais")
	eq(M:Message("", "HUNTER", 27, "dps", "Kraal de Tranchebauge"),
		"Hi! Hunter 27, dps, available for Razorfen Kraul.", "modèle d'Hydre")
	eq(M:Message("LF {dungeon}, {role}", "PRIEST", 30, "heal", nil), "LF a group, healer", "modèle du joueur")
	-- seul le français cherché : message en français
	eq(M:FrenchOnly({ frFR = true }), true, "français seul")
	eq(M:FrenchOnly({ frFR = true, enUS = true }), false, "français et anglais")
	eq(M:FrenchOnly({}), false, "aucune cochée : toutes les langues")
	-- langue du jeu toujours comprise (sauf « toutes ») ; inviter : chef, assistant en raid, groupe pas plein
	local w = M:WithOwnLanguage({ enUS = true }, "frFR")
	eq(w.frFR and w.enUS and true, true, "langue du jeu ajoutée")
	eq(next(M:WithOwnLanguage({}, "frFR")), nil, "vide : toutes les langues")
	eq(M:CanInvite(false), true, "seul : invite")
	eq(select(2, M:CanInvite(true, false, false, false, 2)), "leader", "pas chef")
	eq(select(2, M:CanInvite(true, false, true, false, 5)), "full", "groupe plein")
	eq(M:CanInvite(true, true, false, true, 12), true, "assistant en raid")
	-- en groupe : rôles devinés, ce qui manque, groupes qui nous prennent tous, joueurs seuls utiles
	local party = M:Party({
		{ name = "Moi", class = "HUNTER", level = 27, me = true, leader = true },
		{ name = "Lin Clair", class = "PRIEST", level = 28 },
		{ name = "Bastien Roc", class = "MAGE", level = 26, role = "dps" },
	}, { dps = true })
	eq(party.size, 3, "groupe de 3")
	eq(party.list[1].name, "Lin Clair", "rangé tank, soins, dégâts : prêtre deviné soigneur")
	eq(party.list[1].guessed, true, "rôle deviné")
	eq(table.concat(party.need, ","), "tank,dps", "manque : tank, 1 dégâts")
	eq(party.min .. "-" .. party.max, "26-28", "niveaux du groupe")
	local paladin = M:Party({ { name = "A", class = "PALADIN", me = true }, { name = "B", class = "WARRIOR" } }, { heal = true })
	eq(paladin.list[1].role .. "," .. paladin.list[2].role, "tank,heal", "guerrier tank, paladin soins (son choix)")
	eq(M:Party({ { name = "A", me = true, unit = "player", role = "heal" }, { name = "B", unit = "party1", role = "dps" } }).list[2].unit,
		"party1", "unité gardée (rôles donnés au jeu)")
	eq(M:FitsParty({ members = 2, counts = { tank = 1, heal = 0, dps = 1 } }, party), true, "3 places : soins et 2 dégâts")
	eq(select(2, M:FitsParty({ members = 3, counts = { tank = 1, heal = 1, dps = 1 } }, party)), "size", "2 places pour 3")
	eq(select(2, M:FitsParty({ members = 2, counts = { tank = 0, heal = 0, dps = 2 } }, party)), "dps", "dégâts en trop")
	eq(select(2, M:FitsParty({ members = 5 }, party)), "full", "complet")
	eq(M:FitsParty({ members = 1 }, party), true, "comptes illisibles : seules les places comptent")
	eq(M:SoloFor({ level = 28, roles = { tank = true, dps = true } }, party, 26), "need", "tank qui manque")
	eq(select(2, M:SoloFor({ level = 28, roles = { heal = true } }, party, 26)), "heal", "soins déjà là : rôle rendu")
	eq(M:SoloFor({ level = 28, roles = { heal = true } }, party, 26), "have", "soins déjà là")
	eq(M:SoloFor({ level = 21, roles = { tank = true } }, party, 26), "low", "trop bas")
	eq(M:SoloFor({ level = 28 }, party, 26), nil, "rôles inconnus")
	local sp = M:SplitParty({
		{ id = 1, solo = true, level = 28, roles = { heal = true } },
		{ id = 2, solo = true, level = 28, roles = { tank = true } },
		{ id = 3, members = 3, counts = { tank = 1, heal = 1, dps = 1 } },
	}, party, nil, function() return 26 end)
	eq(sp.solo[1].id, 2, "le tank qui manque d'abord")
	eq(#sp.other, 1, "groupe trop petit dans les autres")
	eq(sp.other[1].why, "size", "raison gardée")
	local ladder = M:Ladder({ { id = 1, name = "a", min = 22, max = 30 }, { id = 2, name = "b", min = 17, max = 26 } }, 21, 28)
	eq(#ladder.soon .. "," .. #ladder.easy, "1,1", "échelle du groupe : le plus bas et le plus haut")
	eq(M:Message("", "WARLOCK", 27, "dps", "Kraal de Tranchebauge", true),
		"Salut ! Démoniste 27, DPS, dispo pour Kraal de Tranchebauge.", "message en français")
	eq(M:Message("", "PRIEST", 30, "heal", nil, true), "Salut ! Prêtre 30, soigneur, dispo pour un groupe.", "sans donjon")
	-- 255 octets au plus : coupé sur un espace, jamais au milieu d'une lettre accentuée
	eq(M:Fit("court"), "court", "message court gardé")
	local long = string.rep("mot ", 100)
	local fit = M:Fit(long)
	eq(#fit <= 255, true, "255 octets au plus")
	eq(fit:sub(-3), "mot", "coupé sur un espace")
	local acc = string.rep("é", 200) -- 400 octets, sans espace
	local fa = M:Fit(acc)
	eq(#fa, 254, "pas de lettre coupée en deux")
	-- buffs
	eq(#M:BuffsBrought("PALADIN", 20, { { class = "WARRIOR" } }), 3, "paladin 20 : trois")
	eq(#M:BuffsBrought("PALADIN", 20, { { class = "PALADIN" } }), 0, "déjà un paladin")
	eq(#M:BuffsBrought("ROGUE", 60, {}), 0, "voleur : rien")
	-- demandes : réponse d'un chef (nom en deux parties, royaume retiré), vieilles retirées
	local now = 10000
	local req = { ["Brume Ardente"] = { t = now - 60, state = "sent" }, ["Vieux Chef"] = { t = now - 4 * 3600 } }
	eq(M:Reply(req, "Brume Ardente-Forever", "on t'invite", now), true, "réponse reconnue")
	eq(req["Brume Ardente"].state, "replied", "a répondu")
	eq(M:Reply(req, "Brume", "?", now), false, "jamais un bout de nom")
	M:Prune(req, now)
	eq(req["Vieux Chef"], nil, "plus de 3 h")
	-- joueurs croisés : une étoile prévenue quand il revient
	local met = {}
	eq(M:Meet(met, "Corbin Lame", "ROGUE", 30, "Mortemines", now, true), false, "inconnu")
	met["Corbin Lame"].stars = 1
	eq(M:Meet(met, "Corbin Lame", "ROGUE", 31, nil, now + 5, true), true, "une étoile : prévenu")
	eq(met["Corbin Lame"].where, "Mortemines", "lieu gardé")
	eq(M:Meet(met, "Corbin Lame", "ROGUE", 31, nil, now + 6, false), false, "déjà là : rien")
	for i = 1, 45 do M:Meet(met, "Joueur " .. i, "MAGE", 20, nil, now + 10 + i, false) end
	M:Trim(met)
	eq(met["Corbin Lame"] ~= nil, true, "noté : gardé")
	eq(met["Joueur 1"], nil, "le plus ancien oublié")
end)

test("buffs : meilleur rang pour la cible, file cible / toi / groupe", function()
	local H = load()
	local M = H.Buffs.Calc
	local knownIds = { [1243] = true, [1244] = true, [1245] = true, [2791] = true, [588] = true, [7128] = true }
	local function known(id) return knownIds[id] == true end
	local fort = M:Spells("PRIEST")[1]
	eq(M:BestRank(fort, known), 2791, "sur soi : le meilleur connu")
	eq(M:BestRank(fort, known, 20), 1245, "cible niv. 20 : rang du niv. 24 au plus 30")
	eq(M:BestRank(fort, known, 5), 1244, "cible niv. 5 : rang du niv. 12")
	eq(M:Remaining({ [21562] = 600 }, fort), 600, "la version de groupe compte")
	local units = {
		{ unit = "target", name = "Brume Ardente", class = "WARRIOR", level = 40, kind = "target", auras = {} },
		{ unit = "player", name = "Tilleul Doux", class = "PRIEST", level = 42, kind = "self",
			auras = { [2791] = 60, [7128] = math.huge } },
		{ unit = "party1", name = "Gaspard Noirval", class = "MAGE", level = 41, kind = "group", auras = { [2791] = 1700 } },
	}
	local q = M:Queue({ class = "PRIEST", units = units, known = known, warn = 120, scopes = {} })
	eq(#q, 2, "cible sans rien, toi qui finit ; le mage est couvert ; Feu intérieur sans fin")
	eq(q[1].unit, "target", "la cible d'abord")
	eq(q[1].id, 2791, "rang pour un niv. 40")
	eq(q[2].remaining, 60, "finit dans 1 min")
	-- portée coupée : la cible n'est plus regardée pour Robustesse
	q = M:Queue({ class = "PRIEST", units = units, known = known, warn = 120,
		scopes = { fort = { target = false, self = true, group = true } } })
	eq(q[1].unit, "player", "sans la cible")
end)

test("buffs : joueurs croisés (sorts de la cible, absents seulement, macro)", function()
	local H = load()
	local M = H.Buffs.Calc
	local knownIds = { [1243] = true, [1244] = true, [1245] = true, [2791] = true, [588] = true, [7128] = true }
	local function known(id) return knownIds[id] == true end
	local units = {
		{ unit = "player", name = "Tilleul Doux", class = "PRIEST", level = 42, kind = "self",
			auras = { [2791] = 1700, [7128] = math.huge } },
		{ unit = "nameplate3", name = "Ronce Vive", class = "ROGUE", level = 20, kind = "around", auras = {} },
		{ unit = "nameplate5", name = "Lin Calme", class = "HUNTER", level = 40, kind = "around", auras = { [2791] = 60 } },
	}
	local q = M:Queue({ class = "PRIEST", units = units, known = known, warn = 120, scopes = {} })
	eq(#q, 1, "le joueur qui finit bientôt n'est pas rebuffé (buff d'un autre peut-être) ; pas de Feu intérieur")
	eq(q[1].unit, "nameplate3", "le joueur sans buff")
	eq(q[1].kind, "around", "joueur croisé")
	eq(q[1].id, 1245, "rang pour un niv. 20")
	q = M:Queue({ class = "PRIEST", units = units, known = known, warn = 120,
		scopes = { fort = { target = false, self = true, group = true } } })
	eq(#q, 0, "Robustesse décochée pour la cible : pas pour les joueurs croisés non plus")
	eq(M:AroundMacro("Ronce Vive", "Robustesse", true),
		"/targetexact Ronce Vive\n/cast [@target,help,nodead] Robustesse\n/targetlasttarget",
		"nom complet, sort, cible rendue")
	eq(M:AroundMacro("Ronce Vive", "Robustesse", false):sub(-12), "/cleartarget", "sans cible avant : aucune après")
end)

test("buffs : remercier qui te buffe (émote au hasard, une fois toutes les 2 min)", function()
	local H = load()
	local M = H.Buffs.Calc
	local thanked = {}
	eq(M:ThankEmote(thanked, "Ronce Vive", 100, function() return 2 end), "BOW", "tirage au hasard")
	eq(M:ThankEmote(thanked, "Ronce Vive", 150, function() return 1 end), nil, "pas deux fois en 2 min")
	eq(M:ThankEmote(thanked, "Lin Calme", 150, function() return 1 end), "THANK", "un autre joueur : oui")
	eq(M:ThankEmote(thanked, "Ronce Vive", 221, function() return 4 end), "CHEER", "après 2 min : de nouveau")
end)

test("buffs : enchantements d'arme du chaman (un seul choisi, lu sur l'arme)", function()
	local H = load()
	local M = H.Buffs.Calc
	local knownIds = { [324] = true, [325] = true, [8017] = true, [8018] = true, [8024] = true, [8027] = true }
	local function known(id) return knownIds[id] == true end
	local me = { { unit = "player", name = "Galet Sage", class = "SHAMAN", level = 20, kind = "self",
		auras = { [325] = math.huge } } }
	local q = M:Queue({ class = "SHAMAN", units = me, known = known, warn = 120, scopes = {},
		imbue = "flametongue", weapon = { has = false } })
	eq(#q, 1, "seulement l'enchantement choisi")
	eq(q[1].id, 8027, "meilleur rang appris de Langue de feu")
	eq(q[1].weapon, true, "marqué arme")
	q = M:Queue({ class = "SHAMAN", units = me, known = known, warn = 120, scopes = {},
		imbue = "flametongue", weapon = { has = true, remaining = 60 } })
	eq(#q, 1, "finit dans 1 min : proposé")
	q = M:Queue({ class = "SHAMAN", units = me, known = known, warn = 120, scopes = {},
		imbue = "flametongue", weapon = { has = true, remaining = 280 } })
	eq(#q, 0, "encore 4 min : rien")
	q = M:Queue({ class = "SHAMAN", units = me, known = known, warn = 120, scopes = {}, imbue = "flametongue" })
	eq(#q, 0, "sans arme : rien")
	q = M:Queue({ class = "SHAMAN", units = me, known = known, warn = 120, scopes = {}, imbue = "none",
		weapon = { has = false } })
	eq(#q, 0, "aucun choisi : rien")
	q = M:Queue({ class = "SHAMAN", units = me, known = known, warn = 120, scopes = {}, imbue = "windfury",
		weapon = { has = false } })
	eq(#q, 0, "pas encore appris : rien")
end)

test("buffs : bouton protégé jamais créé en combat (/reload en combat, 0.7.90)", function()
	local H = load()
	local saved, combat = _G.InCombatLockdown, true
	_G.InCombatLockdown = function() return combat end
	assert(loadfile(ROOT .. "/Hydre/Modules/Buffs/Button.lua"))("Hydre", {})
	local queued = {}
	H.AfterCombat = function(_, fn) queued[#queued + 1] = fn end
	local before = #W.frames
	H.Buffs.Button:ApplyKey()
	H.Buffs.Button:ApplyKey()
	_G.InCombatLockdown = saved
	eq(#W.frames, before, "touche posée en combat : aucun cadre créé, tout attend la fin du combat")
	eq(#queued, 1, "une seule attente, même appelée deux fois")
end)

test("buffs : icônes au-dessus des alliés", function()
	local H = load()
	local M = H.Buffs.Calc
	local q = {
		{ unit = "player", kind = "self", key = "fort" },
		{ unit = "party1", kind = "group", key = "fort" },
		{ unit = "party2", kind = "group", key = "spirit" },
		{ unit = "party1", kind = "group", key = "spirit" },
		{ unit = "party1", kind = "group", key = "fort" },
		{ unit = "party1", kind = "group", key = "shadow" },
	}
	local by, order = M:AllyIcons(q, 2)
	eq(by.player, nil, "pas d'icône au-dessus de soi")
	eq(#order, 2, "deux alliés")
	eq(order[1], "party1", "dans l'ordre de la file")
	eq(#by.party1, 2, "au plus deux, sans doublon")
	eq(by.party1[2].key, "spirit", "le second sort")
	eq(#by.party2, 1, "un seul pour le second")
	by, order = M:AllyIcons({}, 3)
	eq(#order, 0, "file vide")
end)

test("buffs : paladin (plan par classe, aura, bénédiction suivante)", function()
	local H = load()
	local M = H.Buffs.Calc
	local knownIds = { [19740] = true, [19834] = true, [19742] = true, [465] = true, [10290] = true }
	local function known(id) return knownIds[id] == true end
	local units = {
		{ unit = "player", name = "Bière Bénite", class = "PALADIN", level = 34, kind = "self", auras = {} },
		{ unit = "party1", name = "Brume Ardente", class = "WARRIOR", level = 33, kind = "group", auras = {} },
		{ unit = "party2", name = "Tilleul Doux", class = "PRIEST", level = 30, kind = "group", auras = { [19742] = 3000 } },
		{ unit = "pet", name = "Croc", class = "PET", level = 30, kind = "group", auras = {} },
	}
	local q = M:Queue({ class = "PALADIN", units = units, known = known, warn = 120, plan = {}, aura = "devotion",
		selfAuras = {}, selfName = "Bière Bénite" })
	eq(q[1].key, "devotion", "aura d'abord, s'il n'y en a aucune")
	eq(q[1].id, 10290, "meilleur rang d'aura connu")
	eq(q[2].key, "wisdom", "paladin : sagesse au départ")
	eq(q[3].key, "might", "guerrier : puissance")
	eq(q[4].unit, "pet", "le prêtre est couvert ; familier : puissance")
	eq(#q, 4, "quatre")
	q = M:Queue({ class = "PALADIN", units = units, known = known, warn = 120, plan = {}, aura = "devotion",
		selfAuras = { [7294] = math.huge } })
	eq(q[1].key ~= "devotion", true, "une autre aura active : rien à rappeler")
	-- bénédiction plus forte déjà posée (autre paladin, ou supérieure) : pas proposée, même quand elle finit bientôt
	local strong = {
		{ unit = "party1", name = "Brume Ardente", class = "WARRIOR", level = 33, kind = "group", auras = { [19836] = 60 } },
		{ unit = "party2", name = "Tilleul Doux", class = "WARRIOR", level = 33, kind = "group", auras = { [25782] = 60 } },
		{ unit = "party3", name = "Ronce Vive", class = "WARRIOR", level = 33, kind = "group", auras = { [19740] = 60 } },
	}
	q = M:Queue({ class = "PALADIN", units = strong, known = known, warn = 120, plan = {} })
	eq(#q, 1, "rang 4 et supérieure laissés")
	eq(q[1].unit, "party3", "rang 1 qui finit : remplacé par notre rang 2")
	eq(q[1].id, 19834, "notre meilleur rang")
	-- même règle pour les autres classes : Robustesse d'un prêtre plus haut niveau laissée
	local pk = { [1243] = true, [1244] = true }
	local tough = {
		{ unit = "party1", name = "Brume Ardente", class = "WARRIOR", level = 33, kind = "group", auras = { [1245] = 60 } },
		{ unit = "party2", name = "Ronce Vive", class = "WARRIOR", level = 33, kind = "group", auras = { [1243] = 60 } },
	}
	q = M:Queue({ class = "PRIEST", units = tough, known = function(id) return pk[id] == true end, warn = 120 })
	local fortFor = {}
	for _, e in ipairs(q) do if e.key == "fort" then fortFor[e.unit] = e.id end end
	eq(fortFor.party1, nil, "rang 3 d'un autre prêtre : laissé")
	eq(fortFor.party2, 1244, "rang 1 qui finit : remplacé")
	eq(M:NextBlessing("might", known), "wisdom", "suivante connue")
	eq(M:NextBlessing("wisdom", known), "might", "on revient au début")
	-- chasseur : aspect rappelé ; guépard actif compte, jamais proposé
	local hk = { [13165] = true, [14318] = true, [13163] = true, [5118] = true }
	local function hknown(id) return hk[id] == true end
	local me = { { unit = "player", name = "Sauge Vivace", class = "HUNTER", level = 27, kind = "self", auras = {} } }
	q = M:Queue({ class = "HUNTER", units = me, known = hknown, aura = "hawk", selfAuras = {} })
	eq(q[1] and q[1].id, 14318, "aspect du faucon, meilleur rang")
	q = M:Queue({ class = "HUNTER", units = me, known = hknown, aura = "hawk", selfAuras = { [5118] = math.huge } })
	eq(#q, 0, "guépard actif : rien")
	eq(M:NextAura("hawk", hknown, "HUNTER"), "monkey", "suivant connu")
	eq(M:NextAura("monkey", hknown, "HUNTER"), "hawk", "guépard sauté")
	-- touches : courtes sur l'icône, lisibles dans la page
	eq(M:KeyText("BUTTON3", true, H.L), "S3", "souris 3, court")
	eq(M:KeyText("SHIFT-BUTTON3", false, H.L), "Maj-Souris 3", "souris 3, lisible")
	eq(M:KeyText("CTRL-F", true, H.L), "cF", "Ctrl-F, court")
	eq(M:KeyText(nil, false, H.L), "-", "aucune")
end)

test("Buffs : plusieurs paladins, répartition, doublons, messages", function()
	local H = load()
	local M = H.Buffs.Calc
	local all = { might = true, wisdom = true, light = true, salvation = true }
	local pals = {
		{ name = "Aube Claire", known = { might = true, wisdom = true, kings = true, light = true, salvation = true },
			auras = { devotion = true, concentration = true } },
		{ name = "Roc Dur", known = all, auras = { devotion = true } },
	}
	local sp = M:Split(pals)
	-- Rois chez le seul qui l'a ; l'autre donne la suivante de la classe
	eq(sp["Aube Claire"].plan.WARRIOR, "kings", "guerrier : rois")
	eq(sp["Roc Dur"].plan.WARRIOR, "might", "guerrier : puissance")
	eq(sp["Roc Dur"].plan.MAGE, "wisdom", "mage : sagesse")
	eq(sp["Roc Dur"].plan.PET, "might", "familiers : puissance")
	-- auras : dévotion à qui n'a qu'elle, concentration à l'autre
	eq(sp["Roc Dur"].aura, "devotion", "aura : dévotion")
	eq(sp["Aube Claire"].aura, "concentration", "aura : concentration")
	-- trois paladins sans rois : puissance, lumière, salut pour le voleur
	local three = { { name = "A", known = all }, { name = "B", known = all }, { name = "C", known = all } }
	local s3 = M:Split(three)
	local got = {}
	for _, p in ipairs(three) do got[s3[p.name].plan.ROGUE] = true end
	eq(got.might and got.salvation and got.light and true or false, true, "voleur : trois différentes")
	-- doublons
	local d = M:Duplicates({ { name = "A", plan = { PRIEST = "wisdom", MAGE = "wisdom" } },
		{ name = "B", plan = { PRIEST = "wisdom", MAGE = "kings" } } })
	eq(#d, 1, "un doublon")
	eq(d[1].class, "PRIEST", "doublon : prêtre")
	eq(d[1].key, "wisdom", "doublon : sagesse")
	-- messages
	local msg = M:EncodeMe({ known = { might = true, kings = true }, auras = { devotion = true },
		plan = { WARRIOR = "might", MAGE = "kings" }, aura = "devotion" })
	eq(msg, "ME:mk:d:m--k------:d", "ME écrit")
	local kind, me = M:Decode(msg)
	eq(kind, "ME", "ME lu")
	eq(me.known.kings, true, "ME : rois connue")
	eq(me.plan.MAGE, "kings", "ME : mage rois")
	eq(me.aura, "devotion", "ME : aura")
	local set = M:EncodeSet(sp, { "Aube Claire", "Roc Dur" })
	local k2, got2 = M:Decode(set)
	eq(k2, "SET", "SET lu")
	eq(got2["Aube Claire"].plan.WARRIOR, "kings", "SET : nom à deux mots gardé")
	eq(got2["Roc Dur"].aura, "devotion", "SET : aura")
	eq(M:Decode("bidule"), nil, "message inconnu")
	-- PallyPower (format Forever) : classes 1 à 9, bénédictions et auras par numéro
	eq(M:PPEncodeSelf({ ranks = { wisdom = 3, might = 4, kings = 1 }, plan = { WARRIOR = "might", PRIEST = "wisdom",
		SHAMAN = "kings" } }), "SELF 304010nnnnnn@2n1nnnnn3", "SELF écrit")
	local pk, pself = M:PPDecode("SELF 7090a010n0n0@3241n1n2n")
	eq(pk, "SELF", "SELF lu")
	eq(pself.known.salvation, true, "SELF : salut connu (rang 1)")
	eq(pself.known.light, nil, "SELF : lumière pas connue (n)")
	eq(pself.plan.WARRIOR, "kings", "SELF : guerrier rois")
	eq(pself.plan.PALADIN, nil, "SELF : paladin rien")
	local ak, asg = M:PPDecode("ASSIGN Roc Dur 6 2")
	eq(ak, "ASSIGN", "ASSIGN lu")
	eq(asg.name, "Roc Dur", "ASSIGN : nom à deux mots")
	eq(asg.plan.HUNTER, "might", "ASSIGN : chasseur puissance")
	local _, pa = M:PPDecode("PASSIGN Roc Dur@3241n1n2n")
	eq(pa.plan.PRIEST, "salvation", "PASSIGN : prêtre salut")
	eq(pa.plan.PALADIN, false, "PASSIGN : paladin vidé")
	eq(M:PPEncodePAssign("Roc Dur", { WARRIOR = "kings" }), "PASSIGN Roc Dur@3nnnnnnnn", "PASSIGN écrit")
	eq(M:PPEncodeAAssign("Roc Dur", "concentration"), "AASSIGN Roc Dur 3", "AASSIGN écrit")
	local _, aa = M:PPDecode("ASELF 1000nnnnnnnnnn@1")
	eq(aa.auras.devotion, true, "ASELF : dévotion connue")
	eq(aa.aura, "devotion", "ASELF : aura dévotion")
end)

test("désenchantement : objet que le jeu dit non désenchantable écarté", function()
	local H = load()
	local tips = {
		[11288] = { "Baguette magique supérieure", "Lié", "Ne peut pas être désenchanté" },
		[247883] = { "Effigie en cire rudimentaire", "Peut être désenchantée" },
		[2589] = { "Étoffe de lin", "Artisanat" },
	}
	local was = _G.C_TooltipInfo
	_G.C_TooltipInfo = { GetItemByID = function(id)
		local out = { lines = {} }
		for k, t in ipairs(tips[id] or {}) do out.lines[k] = { leftText = t } end
		return out
	end }
	eq(H:NotDisenchantable(11288), true, "baguette fabriquée")
	eq(H:OtherDisenchantable(11288), false, "pas désenchantable pour autant")
	eq(H:NotDisenchantable(247883), false, "effigie")
	eq(H:NotDisenchantable(2589), false, "étoffe")
	eq(H:OtherDisenchantable(2589), false, "étoffe pas désenchantable")
	_G.C_TooltipInfo = was
end)

test("objets à ouvrir : regroupés, ignorés et coffres fermés à clé retirés (0.7.181)", function()
	local H = load()
	assert(loadfile(ROOT .. "/Hydre/Modules/Repaire/OpenUI.lua"))("Hydre", {}) -- fichier d'interface : chargé ici seulement
	local UI = H.Repaire.OpenUI
	UI:SetModule({ running = true, db = { openShow = true, openIgnore = { [20] = true } } })
	W.bags[0].size, W.bags[1].size = 6, 4
	W.bags[0][1] = { 2589, 12, "Étoffe de lin" }
	W.bags[0][2] = { 5523, 3, "Palourde", nil, true }
	W.bags[0][3] = { 20, 1, "Sac ignoré", nil, true }
	W.bags[0][4] = { 30, 1, "Coffre fermé", nil, true }
	W.bags[0][5] = { 5523, 2, "Palourde", nil, true }
	W.bags[1][2] = { 40, 1, "Sac de butin", nil, true }
	local was, wasLocked = _G.C_TooltipInfo, _G.LOCKED
	_G.LOCKED = "Verrouillé"
	_G.C_TooltipInfo = { GetBagItem = function(bag, slot)
		return { lines = { { leftText = "?" }, { leftText = (bag == 0 and slot == 4) and "Verrouillé" or "Clic droit" } } }
	end }
	local list = UI:Read()
	_G.C_TooltipInfo, _G.LOCKED = was, wasLocked
	eq(#list, 2, "palourdes et sac de butin")
	eq(list[1].id .. ":" .. list[1].count .. ":" .. list[1].bag .. ":" .. list[1].slot, "5523:5:0:2", "palourdes regroupées")
	eq(list[2].id, 40, "puis le sac de butin")
	eq(list[1].name, "Palourde", "nom")
end)

test("barre des consommables : ajout au bout, retrait, remise, annulation, ordre (0.7.183)", function()
	local H = load()
	assert(loadfile(ROOT .. "/Hydre/Modules/Repaire/ConsoUI.lua"))("Hydre", {}) -- fichier d'interface : chargé ici seulement
	local UI = H.Repaire.ConsoUI
	-- lecture des sacs : consommables avec un effet, ni « à ouvrir » ni autre classe
	W.bags[0].size = 6
	W.bags[0][1] = { 118, 3, "Potion" }
	W.bags[0][2] = { 2589, 12, "Étoffe de lin" }
	W.bags[0][3] = { 118, 2, "Potion" }
	W.bags[0][4] = { 5523, 1, "Palourde", nil, true }
	W.bags[0][5] = { 4540, 10, "Pain" }
	W.bags[0][6] = { 6948, 1, "Pierre de foyer" }
	local was = _G.C_Item
	local class = { [118] = 0, [2589] = 7, [5523] = 0, [4540] = 0, [6948] = 15 }
	_G.C_Item = {
		GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, class[id] end,
		GetItemSpell = function(id) return (id ~= 2589) and "Effet" or nil end,
	}
	local have = UI:ReadBags()
	_G.C_Item = was
	eq(have[118], 5, "potions regroupées")
	eq(have[4540], 10, "pain")
	eq(have[2589] == nil and have[5523] == nil and have[6948] == nil, true, "ni étoffe, ni palourde, ni foyer")
	-- ordre : nouveaux au bout (par n°), retrait, remise à sa place, annulation, glisser
	local d = { consoOrder = { 4540 }, consoRemoved = {} }
	local shown = UI:Sync(d, { [118] = 5, [4540] = 10, [159] = 4 })
	eq(table.concat(shown, ","), "4540,118,159", "le connu d'abord, les nouveaux au bout")
	UI:Remove(d, 118)
	UI:Remove(d, 159)
	eq(table.concat(UI:Sync(d, { [118] = 5, [4540] = 10, [159] = 4 }), ","), "4540", "retirés")
	UI:Undo(d)
	eq(table.concat(UI:Sync(d, { [118] = 5, [4540] = 10, [159] = 4 }), ","), "4540,159", "le dernier retrait annulé")
	UI:Restore(d, 118)
	eq(table.concat(UI:Sync(d, { [118] = 5, [4540] = 10, [159] = 4 }), ","), "4540,118,159", "remis à sa place")
	UI:Move(d, 159, 4540)
	eq(table.concat(UI:Sync(d, { [118] = 5, [4540] = 10, [159] = 4 }), ","), "159,4540,118", "glissé devant")
	UI:Move(d, 159, nil)
	eq(table.concat(UI:Sync(d, { [118] = 5, [4540] = 10, [159] = 4 }), ","), "4540,118,159", "glissé au bout")
	eq(table.concat(UI:Sync(d, { [118] = 5, [159] = 4 }), ","), "118,159", "plus de pain : il garde sa place, caché")
	d.consoAuto = false
	UI:Sync(d, { [118] = 5, [2287] = 1 })
	eq(d.consoRemoved[#d.consoRemoved], 2287, "sans ajout automatique : dans les retirés")
	UI:RestoreAll(d)
	eq(#d.consoRemoved, 0, "tout remis")
	-- glissé sur la barre : ajouté devant, épinglé (reste à 0), retiré : plus épinglé
	d = { consoOrder = { 118, 4540 }, consoRemoved = { 159 } }
	UI:Add(d, 159, 4540)
	eq(table.concat(UI:Sync(d, { [118] = 5, [4540] = 10 }), ","), "118,159,4540", "ajouté devant le pain, reste à 0")
	UI:Add(d, 6948, nil)
	eq(table.concat(UI:Sync(d, { [118] = 5, [4540] = 10 }), ","), "118,159,4540,6948", "au bout")
	UI:Remove(d, 159)
	eq(table.concat(UI:Sync(d, { [118] = 5, [4540] = 10 }), ","), "118,4540,6948", "retiré")
	UI:Restore(d, 159)
	eq(table.concat(UI:Sync(d, { [118] = 5, [4540] = 10 }), ","), "118,4540,6948", "remis mais plus épinglé : caché à 0")
end)

test("carnet du courrier : persos, amis, récents, favoris, recherche (0.7.184)", function()
	local H = load()
	assert(loadfile(ROOT .. "/Hydre/Modules/Repaire/BookUI.lua"))("Hydre", {}) -- fichier d'interface : chargé ici seulement
	local UI = H.Repaire.BookUI
	local chars = {
		["moi-"] = { fullName = "Moi Même", class = "MAGE", level = 30 },
		["ronce-"] = { fullName = "Ronce Sauvage", class = "DRUID", level = 60, professions = { Alchimie = {}, Herboristerie = {} } },
		["sauge-"] = { fullName = "Sauge Vivace", class = "ROGUE", level = 42 },
	}
	local friends = { { name = "Torvik", class = "HUNTER", level = 47, online = false },
		{ name = "Grimbald", class = "WARRIOR", level = 60, online = true, area = "Forge-Fer" } }
	local now = 100 * 86400
	local log = {
		{ t = now - 2 * 86400, dir = "out", toName = "Mirelle", items = { { id = 2589, n = 20 } } },
		{ t = now - 3600, dir = "out", to = "sauge-", toName = "Sauge Vivace" },
		{ t = now - 86400, dir = "out", toName = "Grimbald", money = 1200 },
		{ t = now - 5 * 86400, dir = "out", toName = "Mirelle" },
		{ t = now - 86400, dir = "in", fromName = "Zed" },
	}
	local d = { bankChar = "ronce-", mailFav = {}, mailHide = {} }
	local function names(list)
		local out = {}
		for _, e in ipairs(list) do out[#out + 1] = e.head and ("[" .. e.head .. "]") or e.name end
		return table.concat(out, ",")
	end
	local e = UI:Entries(chars, "moi-", friends, log, d, now, "")
	eq(names(e), "[" .. H.L.REP_BOOK_ALTS:format(2) .. "],Ronce Sauvage,Sauge Vivace,[" .. H.L.REP_BOOK_FRIENDS:format(1)
		.. "],Grimbald,Torvik,[" .. H.L.REP_BOOK_RECENT .. "],Mirelle", "sections, tri, récents sans persos ni amis")
	eq(e[2].role, H.L.REP_BOOK_BANK, "rôle Banque")
	eq(e[2].sub, "Alchimie · Herboristerie", "métiers")
	eq(e[#e].right, H.L.REP_BOOK_DAYS:format(2), "dernier envoi à Mirelle")
	d.mailFav["Grimbald"] = true
	d.mailHide["Mirelle"] = true
	e = UI:Entries(chars, "moi-", friends, log, d, now, "")
	eq(names(e), "[" .. H.L.REP_BOOK_FAVS .. "],Grimbald,[" .. H.L.REP_BOOK_ALTS:format(2) .. "],Ronce Sauvage,Sauge Vivace,["
		.. H.L.REP_BOOK_FRIENDS:format(1) .. "],Torvik", "favori en haut, récent retiré")
	e = UI:Entries(chars, "moi-", friends, log, d, now, "sau")
	eq(names(e), "[" .. H.L.REP_BOOK_ALTS:format(2) .. "],Ronce Sauvage,Sauge Vivace", "recherche")
	eq(UI:Ago(now - 86400, now), H.L.REP_BOOK_YESTERDAY, "hier")
end)

---------------------------------------------------------------------------
-- Lancement
---------------------------------------------------------------------------
for _, t in ipairs(tests) do
	W.Reset()
	local ok, err = pcall(t.fn)
	if ok then
		print("  ok      " .. t.name)
	else
		failures = failures + 1
		print("  ÉCHEC   " .. t.name .. "\n          " .. tostring(err))
	end
end
print(("%d test(s), %d échec(s)."):format(#tests, failures))
os.exit(failures == 0 and 0 or 1)
