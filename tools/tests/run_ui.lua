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
	"HydreUI/Core/Theme.lua",
	"HydreUI/Core/ScaleLogic.lua",
	"HydreUI/Core/Elements.lua",
	"HydreUI/Core/EditMode.lua", -- calculs du mode édition (les cadres ne sont créés qu'à l'ouverture)
	"HydreUI/Core/Slash.lua",
	"HydreUI/Elements/UnitFrames/Logic.lua", -- calculs des cadres d'unité (le reste crée des cadres du jeu)
	"HydreUI/Elements/Auras/Logic.lua", -- calculs des buffs et débuffs
	"HydreUI/Elements/Tooltips/Logic.lua", -- calculs des infobulles
	"HydreUI/Elements/Nameplates/Logic.lua", -- calculs des plaques de nom
	"HydreUI/Elements/Bags/Logic.lua", -- calculs des sacs
	"HydreUI/Elements/QuestTracker/Logic.lua", -- calculs du suivi des quêtes
	"HydreUI/Elements/Chat/Logic.lua", -- calculs de la discussion (historique gardé)
	"HydreUI/Elements/Loot/Logic.lua", -- calculs des jets de butin
	"HydreUI/Elements/Group/Logic.lua", -- calculs des cadres de groupe
	"HydreUI/Elements/Durability/Logic.lua", -- calculs de la durabilité
	"HydreUI/Elements/LootWindow/Logic.lua", -- calculs de la fenêtre de butin
	"HydreUI/Elements/Merchant/Logic.lua", -- calculs de la fenêtre des marchands
	"HydreUI/Elements/WorldMap/Logic.lua", -- calculs de la carte du monde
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
	-- fenêtre de réglages (Core/Window.lua, pas chargée ici : cadres du jeu) remplacée par un témoin
	local win = { toggles = 0, changes = 0, centered = 0 }
	function win:Toggle() self.toggles = self.toggles + 1 end
	function win:ResetPosition() self.centered = self.centered + 1 end
	function win:ElementsChanged() self.changes = self.changes + 1 end
	_G.HydreUI.Window = win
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
	eq(UI.db.schema, 2, "schéma de la sauvegarde")
	eq(UI.db.scale.on, false, "Scaling coupé par défaut")
	eq(UI.db.scale.value, "pixel", "pixel parfait par défaut")
	has(slash("liste"), "aucun élément")
	eq(slash(""), "", "/hui seule : rien dans le chat")
	eq(UI.Window.toggles, 1, "/hui seule ouvre la fenêtre")
	has(slash("centrer"), "milieu")
	eq(UI.Window.centered, 1, "fenêtre recentrée")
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
	has(slash("liste"), "Essai essai (essai) : Désactivé")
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

test("menu de la fenêtre : éléments allumés qui ont des réglages, dans l'ordre", function()
	local page = { build = function() end }
	local UI = load(function(UI)
		UI.Elements:Register({ key = "zeta", order = 20, page = page, default = true })
		UI.Elements:Register({ key = "alpha", order = 10, page = page, default = true })
		UI.Elements:Register({ key = "sansPage", order = 5, default = true })
		UI.Elements:Register({ key = "sous", order = 30, default = true,
			pages = { { key = "general", label = "Général", build = function() end } } })
		UI.Elements:Register({ key = "coupe", order = 1, page = page })
	end)
	local keys = {}
	for _, el in ipairs(UI.Elements:MenuList()) do keys[#keys + 1] = el.key end
	eq(table.concat(keys, ","), "alpha,zeta,sous", "rubriques du menu (sous-rubriques comprises)")
	eq(UI.Elements:Sorted()[1].key, "coupe", "écran Éléments : tous, dans l'ordre")
	local before = UI.Window.changes
	UI.Elements:Set("coupe", true)
	eq(UI.Window.changes > before, true, "fenêtre prévenue")
	eq(UI.Elements:MenuList()[1].key, "coupe", "allumé : dans le menu")
	UI.Elements:Set("alpha", false)
	eq(#UI.Elements:MenuList(), 3, "coupé : sorti du menu")
end)

test("élément à recharger : en attente jusqu'au /reload, plus s'il est rallumé", function()
	local def = probe("lourd", { default = true, reload = true })
	local UI = load(function(UI) UI.Elements:Register(def) end)
	eq(UI.Elements:AnyPending(), false, "rien en attente")
	UI.Elements:Set("lourd", false)
	eq(UI.Elements:IsPending("lourd"), true, "coupé, encore en place : attend un /reload")
	eq(UI.Elements:AnyPending(), true, "point sur l'icône recharger")
	UI.Elements:Set("lourd", true)
	eq(UI.Elements:IsPending("lourd"), false, "rallumé : plus rien à attendre")
end)

test("/hui vie : relevé de la vie, gardé à part hors combat et en combat", function()
	local UI = load()
	-- faux jeu : toi seul (pas de cible), vie secrète en combat
	local secret = {}
	local saved = { _G.UnitExists, _G.UnitHealth, _G.UnitHealthMax, _G.issecretvalue, _G.CreateFrame }
	_G.UnitExists = function(u) return u == "player" end
	_G.UnitHealth = function() return combat and secret or 80 end
	_G.UnitHealthMax = function() return 100 end
	_G.issecretvalue = function(v) return v == secret end
	local bar = {}
	function bar:Hide() end
	function bar:SetMinMaxValues() end
	function bar:SetValue() end
	function bar:CreateFontString()
		return { SetText = function() end, SetFormattedText = function() end }
	end
	_G.CreateFrame = function() return bar end
	local out = slash("vie")
	has(out, "player : nom", "toi")
	has(out, "vie 80 / 100", "vie lisible hors combat")
	has(out, "pourcentage possible (0.8)", "calcul hors combat")
	has(out, "target : absent", "pas de cible")
	combat = true
	out = slash("vie")
	has(out, "vie SECRET / 100", "vie secrète en combat")
	has(out, "pourcentage refusé", "pas de calcul sur une valeur secrète")
	has(out, "valeur acceptée", "la barre l'accepte quand même")
	eq(#UI.db.probe.vie.horsCombat > 0 and #UI.db.probe.vie.combat > 0, true, "deux relevés gardés")
	_G.UnitExists, _G.UnitHealth, _G.UnitHealthMax, _G.issecretvalue, _G.CreateFrame =
		saved[1], saved[2], saved[3], saved[4], saved[5]
end)

test("/hui focus : relevé de la focalisation et des barres d'incantation", function()
	local UI = load()
	local saved = { _G.UnitExists, _G.UnitCastingInfo, _G.CreateFrame, _G.GetNetStats }
	_G.UnitExists = function(u)
		if u == "focustarget" then error("unité inconnue") end
		return u == "player" or u == "focus"
	end
	_G.UnitCastingInfo = function(u) if u == "player" then return "Soins inférieurs", "Soins", 1, 1000, 2500 end end
	_G.GetNetStats = function() return 0, 0, 42, 60 end
	local fake = {}
	function fake:RegisterEvent(ev) if ev == "UNIT_SPELLCAST_EMPOWER_START" then error("inconnu") end end
	function fake:UnregisterAllEvents() end
	function fake:SetScript(_, fn) self.onEvent = fn end
	_G.CreateFrame = function() return fake end
	local out = slash("focus")
	has(out, "pendant 2 minutes", "relevé des sorts qui commencent")
	local n = #UI.db.probe.focus
	fake.onEvent(fake, "UNIT_SPELLCAST_START", "player")
	fake.onEvent(fake, "UNIT_SPELLCAST_START", "party1") -- pas relevé
	eq(#UI.db.probe.focus, n + 3, "sort relevé à son début (titre et deux lignes)")
	has(UI.db.probe.focus[n + 1], "UNIT_SPELLCAST_START · player", "évènement noté")
	has(out, "focus : nom", "focalisation lue")
	has(out, "focustarget : unité refusée", "unité inconnue du jeu")
	has(out, "UnitCastingInfo : Soins inférieurs", "sort en cours")
	has(out, "PLAYER_FOCUS_CHANGED oui", "évènement connu")
	has(out, "UNIT_SPELLCAST_EMPOWER_START non", "évènement inconnu")
	has(out, "latence : 42 ms / 60 ms", "latence")
	eq(#UI.db.probe.focus > 0, true, "relevé gardé")
	_G.UnitExists, _G.UnitCastingInfo, _G.CreateFrame, _G.GetNetStats = saved[1], saved[2], saved[3], saved[4]
end)

test("cadres d'unité : nombres, couleurs, ligne d'infos", function()
	local UI = load()
	local F = UI.UnitFramesLogic
	eq(F.Number(2480), "2 480", "milliers")
	eq(F.Number(480), "480", "moins de mille")
	eq(F.Number(1234567), "1 234 567", "millions")
	eq(F.Number(0), "0", "zéro")
	eq(F.Number(nil), "", "rien")
	local secret = {}
	local savedS, savedB = _G.issecretvalue, _G.BreakUpLargeNumbers
	_G.issecretvalue = function(v) return v == secret end
	_G.BreakUpLargeNumbers = function(v) return v == secret and "SECRET" or "?" end
	eq(F.Number(secret), "SECRET", "valeur secrète : mise en forme par le jeu")
	_G.issecretvalue, _G.BreakUpLargeNumbers = savedS, savedB

	eq(F.UnitColor(true, "PALADIN", 5, false), "PALADIN", "joueur : couleur de classe")
	eq(F.UnitColor(false, "WARRIOR", 2, false), "loss", "monstre hostile")
	eq(F.UnitColor(false, nil, 4, false), "gold", "neutre")
	eq(F.UnitColor(false, nil, 5, false), "gain", "amical")
	eq(F.UnitColor(false, nil, 2, true), "text3", "déjà pris par un autre")
	eq(F.PowerColor(0), "mana", "mana")
	eq(F.PowerColor(1), "rage", "rage")
	eq(F.PowerColor(3), "energy", "énergie")

	eq(F.Info(true, 34, "Paladin"), "Paladin lvl. 34", "joueur")
	eq(F.Info(false, 33, nil, "normal", "Bête"), "Bête lvl. 33", "monstre normal")
	has(F.Info(false, 35, nil, "elite", "Humanoïde"), "Élite|r lvl. 35", "élite : rang, sans le type")
	eq(F.Info(false, -1, nil, "normal", nil), "lvl. ??", "niveau inconnu")
	eq(F.Info(false, 35, nil, "elite", "Humanoïde", true), "Humanoïde lvl. 35", "rang coupé : le type")
	local icon, color, word = F.Rank("worldboss")
	eq(icon, "crown", "boss : couronne")
	eq(color, "gold", "boss : or")
	eq(word, "Boss", "boss : le mot")
	eq(F.Rank("rare"), "diamond", "rare : losange")
	eq(F.Rank("rareelite"), "star", "rare élite : étoile")
	eq(F.Rank("normal"), nil, "monstre normal : pas de pastille")
	local rk, rw = F.Role("HEALER")
	eq(rk, "roleHeal", "rôle soigneur : sa texture")
	eq(rw, "Rôle : soigneur", "rôle : le mot de l'infobulle")
	eq(F.Role("TANK"), "roleTank", "tank")
	eq(F.Role("NONE"), nil, "sans rôle : pas de pastille")
	local ml, mr, mt, mb, mw = F.RaidMark(8)
	eq(ml, 0.75, "crâne : 4e colonne")
	eq(mr, 1, "crâne : bord droit")
	eq(mt, 0.25, "crâne : 2e ligne")
	eq(mb, 0.5, "crâne : bas de la 2e ligne")
	eq(mw, "Marque : crâne", "crâne : le mot")
	eq(F.RaidMark(1), 0, "étoile : 1re colonne")
	eq(F.RaidMark(0), nil, "pas de marque")
	eq(F.RaidMark(9), nil, "hors de 1 à 8")
	local tc, tw = F.Threat(3)
	eq(tc, "loss", "menace 3 : rouge adouci")
	eq(tw, "le monstre te tape", "menace 3 : le mot")
	eq(F.Threat(1), "gold", "menace 1 : or")
	eq(F.Threat(2), "threat", "menace 2 : orange")
	eq(F.Threat(0), nil, "menace 0 : rien")
	eq(F.Threat(nil), nil, "pas de menace : rien")
	eq(F.ThreatPercent(87.6), "87 %", "pourcentage arrondi en dessous")
	eq(F.ThreatPercent(255), "100 %", "jamais plus de 100 %")
	eq(F.CastTime(1.44, true), "1,4 s", "temps d'incantation : virgule en français")
	eq(F.CastTime(0.95, false), "0.9 s", "anglais : point") -- (arrondi de %.1f)
	eq(F.CastTime(-0.2, true), "0,0 s", "jamais négatif")
	local old = { castPlayer = true, castUnits = false }
	eq(F.CastSet(old, "player").show, true, "barre du joueur reprise")
	eq(F.CastSet(old, "focus").show, false, "focalisation : « Cible et focalisation » repris")
	F.CastSet(old, "target").height = 14
	eq(F.CastSet(old, "focus").height, 8, "chaque barre a sa hauteur")
	eq(F.CastSet({}, "target").icon, true, "nouveau : icône montrée")
	for _, k in ipairs({ "star", "diamond", "crown" }) do eq(type(UI.Theme.tex[k]), "string", "texture " .. k) end
	eq(F.HasCombo("ROGUE", 3), true, "voleur")
	eq(F.HasCombo("DRUID", 3), true, "druide en félin")
	eq(F.HasCombo("DRUID", 0), false, "druide sans énergie")
	eq(F.HasCombo("PALADIN", 0), false, "paladin")
end)

test("échelle de l'interface : pixel parfait selon l'écran", function()
	local UI = load()
	local S = UI.ScaleLogic
	eq(S.PixelPerfect(1080), 0.71, "1080p")
	eq(S.PixelPerfect(1200), 0.64, "1200p")
	eq(S.PixelPerfect(1440), 0.53, "1440p")
	eq(S.PixelPerfect(2160), 0.36, "4K")
	eq(S.PixelPerfect(4320), 0.3, "8K : bornée à 0,30")
	eq(S.PixelPerfect(nil), nil, "écran inconnu : on ne touche à rien (jamais 1 par défaut)")
	local w, h = S.ParseResolution("2560x1440")
	eq(w == 2560 and h == 1440, true, "résolution lue dans une CVar")
	eq(S.ParseResolution("auto"), nil, "résolution « auto »")
	eq(S.Format(0.53), "0,53", "virgule en français")
	eq(S.Format(1), "1,00", "deux chiffres")
end)

test("sauvegarde d'avant 0.5.0 : l'élément « Échelle » devient le Scaling des Réglages", function()
	_G.HydreUIDB = { schema = 1, elements = { echelle = true, cadres = true }, settings = { echelle = { scale = 0.63 } } }
	local UI = load(nil, true)
	eq(UI.db.scale.on, true, "état repris")
	eq(UI.db.scale.value, 0.63, "valeur reprise")
	eq(UI.db.elements.echelle, nil, "plus d'élément « echelle »")
	eq(UI.db.settings.echelle, nil, "plus de réglages d'élément")
	eq(UI.db.elements.cadres, true, "les autres éléments gardés")
end)

test("textures des barres : 8, chacune nommée, inconnue = plate", function()
	local UI = load()
	local T = UI.Theme
	eq(#T.barTextures, 8, "huit textures")
	eq(T.barTextures[1].key, "flat", "« Plate » en premier")
	for _, tx in ipairs(T.barTextures) do
		eq(type(UI.L["UF_TEX_" .. tx.key:upper()]), "string", "nom de la texture " .. tx.key)
		eq(type(tx.file), "string", "fichier de la texture " .. tx.key)
	end
	eq(T:BarTexture("scales").key, "scales", "texture trouvée")
	eq(T:BarTexture("inconnue").key, "flat", "texture inconnue : plate")
	eq(T:BarTexture("liquid").edge, true, "bord liquide : lueur au bout")
end)

test("textes par cadre : repris des réglages communs d'avant, puis propres à chaque cadre", function()
	local UI = load()
	local F = UI.UnitFramesLogic
	local s = { nameSize = 9, namePos = "inside", valuePos = "center", valueSize = 13 }
	local p = F.TextSet(s, "player")
	eq(p.nameSize, 9, "taille du nom reprise")
	eq(p.namePos, "inside", "place du nom reprise")
	eq(p.valuePos, "center", "place des chiffres reprise")
	eq(p.infoPos, "inside", "infos « après le nom » : à la place du nom")
	eq(F.TextSet(s, "pet").nameSize, 8, "petit cadre : 2 de moins, 8 au moins")
	eq(F.TextSet({ nameSize = 12 }, "focus").nameSize, 10, "focalisation : petit cadre")
	p.namePos = "below"
	eq(F.TextSet(s, "target").namePos, "inside", "la cible garde son réglage")
	eq(F.TextSet(s, "player").namePos, "below", "réglage du joueur gardé")
	local new = F.TextSet({}, "targettarget")
	eq(new.nameSize, 10, "nouveau : nom à 12, petit cadre 10")
	eq(new.valuePos, "above", "nouveau : chiffres au-dessus")
	eq(new.font, "inter", "nouveau : police Inter")
	local T = UI.Theme
	for _, ft in ipairs(T.fontChoices) do
		eq(type(UI.L["UF_FONT_" .. ft.key:upper()]), "string", "nom de la police " .. ft.key)
		eq(T:FontFile(ft.key), ft.file, "fichier de la police " .. ft.key)
	end
	eq(T:FontFile("inconnue"), nil, "police inconnue : celle du rôle")
	-- texte de la ressource (0.11.0) : montré sur toi et ta cible, au bout de la barre, valeur seule
	local pt = F.TextSet({}, "player")
	eq(pt.powerShow == true and pt.powerFormat == "value" and pt.powerPos == "end" and pt.powerSize == 10, true,
		"ressource : réglages par défaut")
	eq(F.TextSet({}, "targettarget").powerShow, false, "ressource : cachée sur les petits cadres")
	local old = { texts = { player = { namePos = "above", nameSize = 12, infoPos = "after", infoSize = 10,
		valuePos = "above", valueSize = 10 } } }
	eq(F.TextSet(old, "player").powerShow, true, "ressource : ajoutée aux réglages d'avant")
	pt.powerShow = false
	eq(F.TextSet({ texts = { player = pt } }, "player").powerShow, false, "ressource cachée : gardé")
end)

test("mode édition : places, accroche, taille par un coin, /hui edit", function()
	local UI = load()
	local E = UI.Edit
	local sw, sh = 1920, 1080
	-- cadre de 300 x 60 posé par TOPLEFT à (30, -30) du coin haut gauche de l'écran
	local l, b = E.RectFromPoint("TOPLEFT", "TOPLEFT", 30, -30, 300, 60, sw, sh)
	eq(l, 30, "gauche")
	eq(b, 1080 - 30 - 60, "bas")
	-- même cadre, décalage de son coin haut gauche depuis le centre de l'écran, puis retour
	local x, y = E.AnchorOf("TOPLEFT", l, b, 300, 60, sw, sh)
	eq(x, 30 - 960, "x depuis le centre")
	eq(y, 540 - 30, "y depuis le centre")
	local l2, b2 = E.RectOf("TOPLEFT", x, y, 300, 60, sw, sh)
	eq(l2 == l and b2 == b, true, "RectOf : l'inverse d'AnchorOf")
	-- place rangée par Maj + glisser (relPoint différent) : même rectangle
	local l3, b3 = E.RectFromPoint("BOTTOMRIGHT", "CENTER", 10, -100, 200, 40, sw, sh)
	eq(l3, 960 + 10 - 200, "BOTTOMRIGHT depuis le centre : gauche")
	eq(b3, 540 - 100, "BOTTOMRIGHT depuis le centre : bas")
	-- accroche : bord à moins de 8 d'une cible, sinon la grille
	local d, hit = E.Snap({ 103, 150, 197 }, { 0, 100, 960 }, 8, 16, 0)
	eq(d, -3, "accroché à 100")
	eq(hit, 100, "cible atteinte")
	d, hit = E.Snap({ 130, 180, 230 }, { 0, 960 }, 8, 16, 0)
	eq(d, -2, "sur la grille de 16 : 130 » 128")
	eq(hit, nil, "grille : pas de trait")
	-- taille par un coin : bornée ; coin gauche : vers la gauche agrandit ; hauteur fixe sans minH
	local rz = { minW = 180, maxW = 400, minH = 6, maxH = 50 }
	local w, h = E.Resized("BOTTOMRIGHT", 280, 11, 40, -5, rz)
	eq(w == 320 and h == 16, true, "coin bas droit : plus large, plus haute")
	w = E.Resized("TOPLEFT", 280, 11, 40, 0, rz)
	eq(w, 240, "coin gauche vers la droite : plus étroite")
	w = E.Resized("BOTTOMRIGHT", 280, 11, 500, 0, rz)
	eq(w, 400, "bornée à 400")
	w, h = E.Resized("BOTTOMRIGHT", 150, 7, 20, -30, { minW = 100, maxW = 250 })
	eq(w == 170 and h == 7, true, "largeur seule (familier)")
	eq(E.Where(-700, -400, sw, sh), "à gauche, en bas de l'écran", "en mots")
	-- repère : à gauche, coin haut droit ; à droite, coin haut gauche ; centré de nature : milieu du haut
	local p, rx, ry = E.Ref("TOPLEFT", 960 - 500 - 300, 540 - 60, 300, 60, sw, sh)
	eq(p == "TOPRIGHT" and rx == -500 and ry == 0, true, "cadre à gauche : x = -500, y = 0")
	p, rx, ry = E.Ref("TOPLEFT", 960 + 500, 540 - 60, 300, 60, sw, sh)
	eq(p == "TOPLEFT" and rx == 500 and ry == 0, true, "cadre à droite : x = 500, y = 0")
	p, rx = E.Ref("CENTER", 960 - 120, 300, 240, 20, sw, sh)
	eq(p == "TOP" and rx == 0, true, "barre centrée : x = 0")
	eq(UI.db.edit.grid == true and UI.db.edit.gridSize == 16 and UI.db.edit.snap == true, true, "réglages par défaut")
	-- /hui edit : rien à placer (aucun cadre déclaré), en combat : attendre
	eq(slash("edit"):find(UI.L.EDIT_NOTHING, 1, true) ~= nil, true, "rien à placer")
	combat = true
	eq(slash("edit"):find(UI.L.EDIT_COMBAT, 1, true) ~= nil, true, "en combat")
	combat = false
	eq(E:IsActive(), false, "pas ouvert")
end)

test("mode test du mode édition : branché, coupé, fermé au départ", function()
	local UI = load()
	local E = UI.Edit
	local calls = {}
	E:OnTest("essai", function(on) calls[#calls + 1] = on end)
	eq(E:IsTesting(), false, "coupé au départ")
	E:OffTest("essai")
	eq(#calls, 0, "débranché sans être allumé : rien à rendre")
	E:OffTest("inconnu")
	eq(#calls, 0, "clé inconnue : rien")
end)

test("buffs et débuffs : durée (seuil, clignotement), courbe, écriture, grille", function()
	local UI = load()
	local A = UI.AurasLogic
	eq(A.Look(1700, 0, 0, 0.25), "normal", "sans seuil : toujours montrée")
	eq(A.Look(1700, 60, 0, 0.25), nil, "au-dessus du seuil : cachée")
	eq(A.Look(59, 60, 0, 0.25), "normal", "sous le seuil : montrée")
	eq(A.Look(4.1, 60, 5, 0.25), "on", "fin : allumée")
	eq(A.Look(4.3, 60, 5, 0.25), "off", "puis éteinte")
	eq(A.Look(6.3, 3, 10, 0.25), "off", "seuil plus court que le clignotement : clignote quand même")
	eq(A.Look(12, 3, 10, 0.25), nil, "puis cachée")
	local pts = A.CurvePoints(60, 1, 0.25)
	eq(#pts, 6, "4 bascules, montrée, cachée")
	eq(pts[1][2], "on", "commence allumée")
	eq(pts[5][1], 1, "montrée à partir de la fin du clignotement")
	eq(pts[6][1], 60, "cachée à partir du seuil")
	eq(#A.CurvePoints(0, 0, 0.25), 1, "rien : montrée")
	pts = A.CurvePoints(0.5, 1, 0.25)
	eq(pts[#pts][1], 1, "seuil plus court : cachée après le clignotement")
	eq(pts[#pts][2], nil, "cachée")
	-- la courbe et le mode test disent la même chose
	for _, r in ipairs({ 0.1, 0.3, 0.9, 2, 59, 61 }) do
		local look
		for _, p in ipairs(A.CurvePoints(60, 1, 0.25)) do
			if r >= p[1] then look = p[2] end
		end
		eq(look, A.Look(r, 60, 1, 0.25), "courbe = mode test à " .. r)
	end
	eq(A.Format(7200), "2 h", "heures")
	eq(A.Format(1500), "25 m", "minutes")
	eq(A.Format(61), "2 m", "minute entamée")
	eq(A.Format(4.2), "5", "secondes, arrondies au-dessus")
	eq(A.Format(1500, true), "25m", "minutes serrées (cible)")
	eq(A.Format(7200, true), "2h", "heures serrées (cible)")
	eq(A.Format(42, true), "42", "secondes serrées : pareil")
	eq(A.InsideSize(14, 28), 13, "sur l'icône : plafonnée par l'icône")
	eq(A.InsideSize(10, 40), 10, "sur l'icône : la taille choisie si elle tient")
	eq(A.InsideSize(14, 12), 8, "sur l'icône : 8 au moins")
	eq(A.PerLine(12 * 34 - 4, 30, 4), 12, "12 par ligne")
	eq(A.PerLine(10, 30, 4), 1, "au moins 1")
	local c, r = A.Cell(13, 12)
	eq(c, 0, "13e : première colonne")
	eq(r, 1, "13e : deuxième ligne")
	eq(A.CornerX("TOPLEFT", 976, 520), 1496, "coin gauche » coin droit : + largeur")
	eq(A.CornerX("TOPRIGHT", -230, 520), -230, "déjà le coin droit")
	eq(A.CornerX("TOP", 100, 520), 360, "milieu : + demi-largeur")
	eq(A.CornerY("BOTTOMRIGHT", -100, 55), -45, "bas » haut : + hauteur")
	eq(A.CornerY("TOPLEFT", 711, 55), 711, "déjà en haut")
end)

test("infobulles : couleur, ligne d'infos, coin", function()
	local UI = load()
	local TL = UI.TooltipsLogic
	eq(TL.Color(true, "PALADIN", 5), "PALADIN", "joueur : couleur de classe")
	eq(TL.Color(false, nil, 2), "loss", "hostile")
	eq(TL.Color(false, nil, 4), "gold", "neutre")
	eq(TL.Color(false, nil, 5, true), "text3", "déjà pris")
	eq(TL.Color(false, nil, nil), "text", "attitude inconnue")
	eq(TL.UnitLine(true, 60, "Humain", "Paladin"), "Niveau 60 · Humain · Paladin", "joueur")
	eq(TL.UnitLine(false, 58, nil, nil, "elite", "Élémentaire"), "Niveau 58 · Élite · Élémentaire", "monstre élite")
	eq(TL.UnitLine(false, -1, nil, nil, "normal", "Bête"), "Niveau ?? · Bête", "niveau inconnu, sans rang")
	eq(TL.UnitLine(true, 12, nil, "Mage"), "Niveau 12 · Mage", "race inconnue : laissée de côté")
	eq(TL.Corner(1800, 200, 1920, 1080), "BOTTOMRIGHT", "en bas à droite")
	eq(TL.Corner(100, 900, 1920, 1080), "TOPLEFT", "en haut à gauche")
end)

test("plaques de nom : couleur, menace, niveau, quête", function()
	local UI = load()
	local NL = UI.NameplatesLogic
	eq(NL.Color(false, nil, 2), "loss", "hostile")
	eq(NL.Color(false, nil, 4), "gold", "neutre")
	eq(NL.Color(false, nil, 2, true), "text3", "pris par un autre")
	eq(NL.Color(true, "MAGE", 2), "MAGE", "joueur adverse : sa classe")
	eq(NL.Color(false, nil, 2, false, true, "gain"), "gain", "monstre de quête : couleur choisie")
	eq(NL.Color(false, nil, 2, true, true, "gain"), "text3", "monstre de quête pris par un autre : gris")
	eq(NL.Threat(nil), nil, "menace inconnue")
	eq(NL.Threat(0), nil, "calme")
	eq(NL.Threat(1), "gold", "tu vas la prendre")
	eq(NL.Threat(3), "loss", "il te tape")
	eq(NL.Threat(3, true, true), nil, "tank qui l'a : calme")
	eq(NL.Threat(2, true, true), "threat", "tank qui va la perdre")
	eq(NL.Threat(0, true, true), "loss", "tank : il tape un autre")
	eq(NL.Threat(0, true, false), nil, "tank hors combat : calme")
	eq(NL.Level(58), "58", "niveau")
	eq(NL.Level(-1), "??", "crâne")
	eq(NL.Level(nil), nil, "inconnu")
	local OBJ, PL = 8, 9
	local a, b = NL.Quest({ { type = 1, leftText = "Gnoll" }, { type = OBJ, leftText = "Gnoll tué : 3/8" } }, OBJ, PL, "Raz")
	eq(a, true, "quête en cours")
	eq(b, "3/8", "avancement comme le journal")
	eq(NL.Quest({ { type = OBJ, leftText = "Gnoll tué : 8/8", completed = true } }, OBJ, PL, "Raz"), false, "finie")
	eq(NL.Quest({ { type = OBJ, leftText = "Gnoll tué : 8/8" } }, OBJ, PL, "Raz"), false, "8/8 : finie")
	a, b = NL.Quest({ { type = OBJ, leftText = "Explorer 45 %" } }, OBJ, PL, "Raz")
	eq(b, "45 %", "pourcentage")
	a, b = NL.Quest({ { type = PL, leftText = "Aube" }, { type = OBJ, leftText = "1/5" },
		{ type = PL, leftText = "Raz Moqet" }, { type = OBJ, leftText = "2/5" } }, OBJ, PL, "Raz")
	eq(b, "2/5", "en groupe : seulement tes objectifs")
	eq(NL.Quest({ { type = PL, leftText = "Aube" }, { type = OBJ, leftText = "1/5" } }, OBJ, PL, "Raz"), false,
		"objectif d'un autre membre : rien")
	a, b = NL.Quest({ { type = OBJ, leftText = "Tuer le chef" } }, OBJ, PL, "Raz")
	eq(b, "", "objectif sans chiffre")
	eq(NL.Title({ { leftText = "Kirk Maxwell" }, { leftText = "Maître des écuries" } }), "Maître des écuries", "fonction")
	eq(NL.Title({ { leftText = "Garde" }, { leftText = "Niveau 30 Humanoïde" } }), nil, "ligne du niveau")
	eq(NL.Title({ { leftText = "Boss" }, { leftText = "Niveau ?? Élite" } }), nil, "niveau crâne")
	eq(NL.Title({ { leftText = "Seul" } }), nil, "une seule ligne")
end)

test("sacs : catégorie, niveau, ordre, argent, recherche", function()
	local BL = load().BagsLogic
	eq(BL.Category(nil), "free", "place libre")
	eq(BL.Category({ quality = 2, classID = 2, equipLoc = "INVTYPE_WEAPON" }), "equip", "arme")
	eq(BL.Category({ quality = 1, classID = 4, equipLoc = "" }), "misc", "armure qu'on ne porte pas")
	eq(BL.Category({ quality = 0, classID = 4, equipLoc = "INVTYPE_CHEST" }), "junk", "gris : camelote")
	eq(BL.Category({ quality = 1, classID = 12, isQuest = true }), "quest", "quête")
	eq(BL.Category({ quality = 0, classID = 15, isQuest = true }), "quest", "quête avant camelote")
	eq(BL.Category({ quality = 1, classID = 7 }), "craft", "artisanat")
	eq(BL.Category({ quality = 1, classID = 0 }), "consum", "consommable")
	eq(BL.Category({ quality = 1, classID = 15 }), "misc", "divers")
	eq(BL.ShowLevel(4, "INVTYPE_CHEST", 27), "27", "niveau d'objet")
	eq(BL.ShowLevel(1, "INVTYPE_BAG", 30), nil, "sac : pas de niveau")
	eq(BL.ShowLevel(2, "INVTYPE_WEAPON", 1), nil, "niveau 1 : rien")
	eq(BL.Before({ quality = 3, itemID = 9, bag = 1, slot = 1 }, { quality = 2, itemID = 1, bag = 0, slot = 1 }), true,
		"meilleure qualité d'abord")
	eq(BL.Before({ quality = 1, itemID = 5, bag = 2, slot = 1 }, { quality = 1, itemID = 5, bag = 0, slot = 3 }), false,
		"même objet : ordre des sacs")
	local m = BL.Money(1243712)
	eq(#m, 3, "or, argent, cuivre")
	eq(m[1][1], 124, "or")
	eq(BL.Money(0)[1][2], "copper", "rien : 0 cuivre")
	eq(#BL.Money(10000), 1, "pièces à zéro omises")
	eq(BL.Match("Potion de soins", "potion"), true, "recherche sans majuscules")
	eq(BL.Match("Pain", "potion"), false, "pas trouvé")
	eq(BL.Match(nil, ""), true, "recherche vide : tout")
end)

test("discussion : historique gardé", function()
	local CL = load().ChatLogic
	local buf = {}
	for n = 1, 5 do CL.Push(buf, { t = "l" .. n }, 3) end
	eq(#buf, 3, "trois lignes au plus")
	eq(buf[1].t, "l3", "les plus vieilles parties")
	local b2 = { { sep = "x" }, { t = "a" } }
	CL.Trim(b2, 5)
	eq(b2[1].t, "a", "trait seul en tête retiré")
	eq(CL.Plain("|cff40c0ff[G]|r |cffffffff|Hplayer:Bob|h[Bob]|h|r : salut"), "[G] |Hplayer:Bob|h[Bob]|h : salut",
		"couleurs retirées, lien gardé")
	local function date(fmt, t) return os.date("!" .. fmt, t) end
	local saved = 1765400000 -- 10/12/2025 21:33 UTC
	eq(CL.Label(saved, saved + 60, true, date), "repris · /reload à " .. date("%H:%M", saved), "/reload, même jour")
	eq(CL.Label(saved, saved + 86400, false, date), "repris · reconnexion à " .. date("%d/%m", saved) .. " "
		.. date("%H:%M", saved), "autre jour : la date")
	eq(CL.Label(nil, saved, true, date), "repris · /reload", "heure inconnue")
	local r = CL.ToRestore({ { t = "a" }, { t = "m", w = true }, { sep = "s" } }, false)
	eq(#r, 1, "sans murmures, sans trait final")
	eq(#CL.ToRestore({ { t = "a" }, { t = "m", w = true } }, true), 2, "avec murmures")
	local m = CL.Merge({ { t = "a" } }, "lab", { { t = "b" } }, 10)
	eq(#m, 3, "avant, trait, après")
	eq(m[2].sep, "lab", "trait au milieu")
	eq(#CL.Merge({}, "lab", { { t = "b" } }, 10), 1, "rien avant : pas de trait")
end)

test("discussion : mots surveillés", function()
	local CL = load().ChatLogic
	local w = CL.Words(" Mortemines, LFG tank ,, Lupink ")
	eq(#w, 3, "trois mots, vides retirés")
	eq(w[2], "lfg tank", "sans majuscules ni espaces autour")
	eq(CL.Highlight("LFG Mortemines, il manque un soigneur", w, "f3d98b"),
		"LFG |cfff3d98bMortemines|r, il manque un soigneur", "mot en or")
	eq(CL.Highlight("on cherche un LFG TANK", w, "f3d98b"), "on cherche un |cfff3d98bLFG TANK|r", "expression")
	eq(CL.Highlight("lupinkette", w, "f3d98b"), nil, "mot entier seulement")
	eq(CL.Highlight("|cff1eff00|Hitem:1|h[Mortemines]|h|r", w, "f3d98b"), nil, "lien jamais touché")
	eq(CL.Highlight("rien ici", w, "f3d98b"), nil, "rien trouvé")
	eq(CL.Highlight("x", {}, "f3d98b"), nil, "aucun mot")
end)

test("discussion : spam masqué", function()
	local CL = load().ChatLogic
	eq(CL.SpamKey("Gros", "WTS  |cff1eff00[Tissu]|r pas cher "), CL.SpamKey("Gros", "wts [tissu] pas cher"),
		"majuscules, couleurs et espaces ignorés")
	local st = {}
	local k = CL.SpamKey("Gros", "WTS soie")
	eq(CL.IsSpam(st, k, 1, 0, 60), false, "premier : montré")
	eq(CL.IsSpam(st, k, 1, 0, 60), false, "même ligne dans une autre fenêtre : même décision")
	eq(CL.IsSpam(st, k, 2, 30, 60), true, "répété dans le délai : masqué")
	eq(CL.IsSpam(st, k, 2, 30, 60), true, "masqué dans toutes les fenêtres")
	eq(CL.IsSpam(st, k, 3, 61, 60), false, "après le délai : montré")
	eq(CL.IsSpam(st, CL.SpamKey("Autre", "WTS soie"), 4, 62, 60), false, "autre joueur : montré")
	eq(CL.IsSpam(st, nil, 5, 62, 60), false, "sans clé : montré")
end)

test("jets de butin : choix, ordre, barre, historique", function()
	local LL = load().LootLogic
	local kinds = LL.StateKinds({ NeedMainSpec = 0, NeedOffSpec = 1, Transmog = 2, Greed = 3, NoRoll = 4, Pass = 5 })
	eq(kinds[0], "need", "besoin")
	eq(kinds[3], "greed", "cupidité")
	eq(kinds[4], "wait", "pas encore choisi")
	eq(kinds[5], "pass", "passé")
	local rollers = { { name = "B", kind = "pass" }, { name = "A", kind = "need", roll = 41 },
		{ name = "C", kind = "greed", roll = 93 }, { name = "D", kind = "need", roll = 87, won = true },
		{ name = "E", kind = "wait" } }
	local c = LL.Counts(rollers)
	eq(c.need, 2, "deux besoins")
	eq(c.pass, 1, "un passé")
	LL.Sort(rollers)
	eq(rollers[1].name, "D", "le gagnant d'abord")
	eq(rollers[2].name, "A", "puis besoin")
	eq(rollers[3].name, "C", "puis cupidité")
	eq(rollers[5].name, "E", "pas encore choisi en dernier")
	eq(LL.BarColor(0.8), "accent", "beaucoup de temps")
	eq(LL.BarColor(0.4), "gold", "moins de la moitié")
	eq(LL.BarColor(0.1), "loss", "presque fini")
	local h = {}
	for n = 1, 4 do LL.Push(h, { n = n }, 3) end
	eq(#h, 3, "trois objets au plus")
	eq(h[1].n, 4, "le plus récent en tête")
	eq(LL.ItemID("|cff1eff00|Hitem:6087:0:0|h[Bottes]|h|r"), 6087, "n° d'objet du lien")
	eq(LL.ItemID(nil), nil, "sans lien")
	eq(LL.TYPE_OF_KIND.need, 1, "Besoin : 1")
	eq(LL.KIND_OF_TYPE[0], "pass", "0 : passer")
end)

test("cadres de groupe : couleurs, rôle, place", function()
	local GL = load().GroupLogic
	eq(GL.PowerColor(0), "mana", "mana")
	eq(GL.PowerColor(1), "rage", "rage")
	eq(GL.PowerColor(3), "energy", "énergie")
	eq(GL.PowerColor(nil), "mana", "inconnue : mana")
	eq(GL.RoleTexture("TANK"), "roleTank", "tank")
	eq(GL.RoleTexture("NONE"), nil, "sans rôle")
	local r = GL.Dark(1, 0.5, 0)
	eq(r, 0.42, "couleur assombrie")
	local w, h = GL.Size(5, 260, 38, 6, false)
	eq(w, 260, "colonne : largeur d'une barre")
	eq(h, 5 * 38 + 4 * 6, "colonne : hauteur de cinq barres")
	w, h = GL.Size(5, 190, 34, 6, true)
	eq(w, 5 * 190 + 4 * 6, "ligne : largeur de cinq barres")
	eq(h, 34, "ligne : hauteur d'une barre")
	local point, x, y = GL.Flow(false, 6)
	eq(point, "TOP", "colonne : vers le bas")
	eq(y, -6, "colonne : écart")
	point, x = GL.Flow(true, 6)
	eq(point, "LEFT", "ligne : vers la droite")
	eq(x, 6, "ligne : écart")
	eq(GL.Owner("pet"), "player", "ton familier : toi")
	eq(GL.Owner("partypet3"), "party3", "familier d'un membre")
	eq(GL.Owner("raidpet12"), "raid12", "familier en raid")
	eq(GL.Owner("party2"), "party2", "un joueur reste lui-même")
	w, h = GL.RaidSize(8, 110, 46, 6, false)
	eq(w, 8 * 110 + 7 * 6, "raid en colonnes : huit groupes côte à côte")
	eq(h, 5 * 46 + 4 * 6, "raid en colonnes : cinq tuiles de haut")
	w, h = GL.RaidSize(8, 110, 46, 6, true)
	eq(w, 5 * 110 + 4 * 6, "raid en lignes : cinq tuiles de large")
	eq(h, 8 * 46 + 7 * 6, "raid en lignes : huit groupes l'un sous l'autre")
	x, y = GL.RaidGroupOffset(3, 110, 46, 6, false)
	eq(x, 2 * 116, "3e groupe en colonnes : à droite des deux premiers")
	eq(y, 0, "3e groupe en colonnes : en haut")
	x, y = GL.RaidGroupOffset(3, 110, 46, 6, true)
	eq(y, -2 * 52, "3e groupe en lignes : sous les deux premiers")
	eq(GL.MissingText(1440), "-1440", "vie manquante")
	eq(GL.MissingText(0), "", "vie pleine : rien")
	eq(GL.MissingText(nil), "", "inconnue : rien")
	local F = { Harmful = "HARMFUL", CrowdControl = "CROWD_CONTROL" }
	local all = GL.DebuffGroups("all", F)
	eq(#all, 1, "tous : un seul groupe")
	eq(all[1].filter, "HARMFUL", "tous : filtre HARMFUL")
	local imp = GL.DebuffGroups("important", F)
	eq(#imp, 3, "importants : contrôles, boss, prioritaires")
	eq(imp[1].filter, "HARMFUL|CROWD_CONTROL", "contrôles d'abord")
	eq(imp[2].filter, "HARMFUL|!CROWD_CONTROL", "boss : sans les contrôles")
	eq(imp[2].cand.isBossAura, true, "boss")
	eq(imp[3].cand.isBossAura, false, "prioritaires : sans ceux de boss")
	eq(imp[3].cand.isPriorityAura, true, "prioritaires")
	eq(#GL.DebuffGroups("important", { Harmful = "HARMFUL" }), 2, "sans mot des contrôles : boss et prioritaires")
	local mine = GL.BuffGroups("hots", false, { Helpful = "HELPFUL", Player = "PLAYER" })
	eq(mine[1].filter, "HELPFUL|PLAYER", "soins : les tiens seulement")
	eq(mine[1].cand.includeSpellIDs[139], true, "soins : rénovation dans la liste")
	eq(mine[1].cand.includeSpellIDs[642], nil, "soins : pas le bouclier divin")
	eq(GL.BuffGroups("hots", true, {})[1].filter, "HELPFUL", "soins des autres soigneurs aussi")
	local def = GL.BuffGroups("def", false, {})
	eq(def[1].filter, "HELPFUL", "défensifs : de tous")
	eq(def[1].cand.includeSpellIDs[5599], true, "défensifs : bénédiction de protection (relevée en jeu)")
	eq(def[1].cand.includeSpellIDs[139], nil, "défensifs : pas la rénovation")
	local flt = { add = { [11] = true, [12] = true }, del = { [12] = true, [139] = true } }
	local h = GL.BuffGroups("hots", false, {}, flt)[1].cand.includeSpellIDs
	eq(h[11], true, "filtre : ajouté")
	eq(h[12], nil, "filtre : ajouté puis retiré, pas montré")
	eq(h[139], nil, "filtre : sort de base retiré")
	eq(h[774], true, "filtre : le reste de la base gardé")
	local dg = GL.DebuffGroups("important", { Harmful = "HARMFUL", CrowdControl = "CC" }, flt)
	eq(dg[1].key, "added", "débuffs : les ajoutés d'abord")
	eq(dg[1].cand.includeSpellIDs[11], true, "débuffs : ajouté dans son groupe")
	eq(dg[1].cand.includeSpellIDs[12], nil, "débuffs : retiré pas dans les ajoutés")
	eq(dg[3].cand.isBossAura, true, "débuffs : boss garde son filtre")
	eq(dg[3].cand.excludeSpellIDs[11], true, "débuffs : ajouté pas deux fois")
	eq(dg[3].cand.excludeSpellIDs[12], true, "débuffs : retiré écarté")
	local da = GL.DebuffGroups("all", {}, { del = { [5] = true } })
	eq(#da, 1, "tous, sans ajouté : un groupe")
	eq(da[1].cand.excludeSpellIDs[5], true, "tous : retiré écarté")
	eq(GL.DebuffGroups("all", {})[1].cand, nil, "sans filtre : rien d'écarté")
	eq(GL.NormName("  Écorce  "), "écorce", "nom : majuscule accentuée")
	eq(GL.NormName("Mot de  pouvoir : Bouclier"), "mot de pouvoir : bouclier", "nom : espaces et minuscules")
	eq(GL.NormName("Mot de pouvoir\194\160: Bouclier"), "mot de pouvoir : bouclier", "nom : espace insécable")
	local seen = {}
	for _, id in ipairs(GL.HOTS) do seen[id] = true end
	for _, id in ipairs(GL.DEFENSIVES) do eq(seen[id], nil, "aucun sort dans les deux listes : " .. id) end
end)

test("suivi des quêtes : avancée, couleurs, rangement", function()
	local QL = load().QuestLogic
	eq(QL.CountFirst("Glande à venin : 0/12"), "0/12 Glande à venin", "avancée en début de ligne")
	eq(QL.CountFirst("Malandrin : 3/10 personnages tués", "personnages tués"), "3/10 Malandrin", "tués retiré")
	eq(QL.CountFirst("Vermine kobold (personnages tués) : 2/8", "personnages tués"), "2/8 Vermine kobold",
		"parenthèses vides retirées")
	eq(QL.CountFirst("Pierre : 1 / 4 (dans la mine)"), "1/4 Pierre (dans la mine)", "précision gardée")
	eq(QL.Distance(14400, true), 120, "distance : racine du carré")
	eq(QL.Distance(14400.4), 120, "distance arrondie")
	eq(QL.Distance(0, true), nil, "distance nulle : rien")
	eq(QL.Distance(14400, false), nil, "autre continent : rien")
	eq(QL.Distance(nil), nil, "distance inconnue : rien")
	eq(QL.CountFirst("Os : 2/6 au sol"), "2/6 Os (au sol)", "précision mise entre parenthèses")
	eq(QL.CountFirst("Parle à Gryan"), "Parle à Gryan", "sans avancée : tel quel")
	eq(QL.Progress(0, 8), "loss", "rien")
	eq(QL.Progress(3, 8), "threat", "moins de la moitié")
	eq(QL.Progress(6, 8), "gold", "plus de la moitié")
	eq(QL.Progress(8, 8), "gain", "tout")
	eq(QL.Progress(2, 8, true), "gain", "fait")
	eq(QL.Difficulty(18, 12), "loss", "bien plus haut")
	eq(QL.Difficulty(15, 12), "threat", "plus haut")
	eq(QL.Difficulty(11, 12), "gold", "à ton niveau")
	eq(QL.Difficulty(6, 12, 8), "gain", "facile")
	eq(QL.Difficulty(2, 12, 8), "text3", "grise")
	local zones = QL.Arrange({
		{ header = "Elwynn" }, { id = 1 }, { id = 2, complete = true },
		{ header = "Marche de l'Ouest" }, { id = 3 }, { id = 4 },
	}, "Marche de l'Ouest", true)
	eq(#zones, 2, "deux zones")
	eq(zones[1].zone, "Marche de l'Ouest", "ta zone en premier")
	eq(zones[1].here, true, "ici")
	eq(zones[2].quests[1].id, 2, "à rendre en premier")
	eq(zones[2].quests[2].id, 1, "puis l'ordre du journal")
	eq(QL.Arrange({ { id = 5 } }, nil, true)[1].zone, nil, "sans titre de zone")
end)

test("durabilité : états, pire pièce, moyenne, tri", function()
	local UI = load()
	local DL = UI.DurabilityLogic
	eq(DL.State(nil, nil, 25), nil, "rien de porté")
	eq(DL.State(0, 100, 25), "broken", "cassée")
	eq(DL.State(25, 100, 25), "worn", "au seuil : abîmée")
	eq(DL.State(26, 100, 25), "ok", "au-dessus : bonne")
	local slots = { [1] = { 88, 100 }, [5] = { 14, 100 }, [10] = { 0, 50 }, [16] = { 24, 100 } }
	local d = DL.Compute(function(s) local v = slots[s]; if v then return v[1], v[2] end end, 25)
	eq(d.alert, true, "alerte")
	eq(d.worst, 0, "pire pièce")
	eq(d.average, math.floor(126 / 350 * 100), "moyenne des points")
	eq(d.list[1].key, "hands", "la pire en premier")
	eq(d.list[4].key, "head", "la meilleure en dernier")
	eq(d.parts.chest, "worn", "torse abîmé")
	eq(d.parts.legs, nil, "jambes : rien")
	local fine = DL.Compute(function(s) if s == 1 then return 90, 100 end end, 25)
	eq(fine.alert, false, "tout va bien")
	eq(DL.Compute(function() end, 25).worst, nil, "rien de porté : pas de %")
end)

test("fenêtre de butin : argent, ordre, grille", function()
	local UI = load()
	local LW = UI.LootWindowLogic
	eq(LW.ParseMoney("2 Or\n37 Argent\n14 Cuivre", "%d Or", "%d Argent", "%d Cuivre"), 23714, "or, argent, cuivre")
	eq(LW.ParseMoney("45 Copper", "%d Gold", "%d Silver", "%d Copper"), 45, "cuivre seul")
	eq(LW.ParseMoney("1 Silver\n", "%d Gold", "%d Silver", "%d Copper"), 100, "ligne vide en fin")
	eq(LW.ParseMoney("beaucoup d'or", "%d Gold", "%d Silver", "%d Copper"), nil, "texte illisible")
	eq(LW.ParseMoney(nil, "%d Gold"), nil, "rien")
	local o = LW.Order({ { slot = 1, quality = 0 }, { slot = 2, quality = 3 }, { slot = 3, quality = 1 } }, true)
	eq(o[1].slot, 2, "gris en dernier : 1er")
	eq(o[3].slot, 1, "gris en dernier : dernier")
	eq(LW.Order({ { slot = 1, quality = 0 }, { slot = 2, quality = 3 } }, false)[1].slot, 1, "ordre du jeu")
	local c, r = LW.Grid(6, 5)
	eq(c, 5, "colonnes")
	eq(r, 2, "lignes")
	eq(select(1, LW.Grid(0, 5)), 0, "vide")
end)

test("fenêtre des marchands : lot, stock, trop cher, cases", function()
	local UI = load()
	local ML = UI.MerchantLogic
	eq(ML.Extra(5, -1, "%d en stock"), "x5", "par lot")
	eq(ML.Extra(1, 3, "%d en stock"), "3 en stock", "stock limité")
	eq(ML.Extra(5, 2, "%d en stock"), "x5  2 en stock", "les deux")
	eq(ML.Extra(1, nil, "%d en stock"), "", "rien")
	eq(ML.TooExpensive(500, 400), true, "trop cher")
	eq(ML.TooExpensive(400, 400), false, "juste assez")
	eq(ML.TooExpensive(0, 0), false, "payé en jetons")
	local r, c = ML.Cell(1, 2)
	eq(r, 0, "1re rangée")
	eq(c, 0, "1re colonne")
	r, c = ML.Cell(4, 2)
	eq(r, 1, "2e rangée")
	eq(c, 1, "2e colonne")
end)

test("carte du monde : coordonnées, chemin, fondu", function()
	local UI = load()
	local WM = UI.WorldMapLogic
	eq(WM.Coords(0.426, 0.653), "42.6 · 65.3", "coordonnées")
	eq(WM.Coords(0, 0), nil, "instance")
	eq(WM.Coords(1.2, 0.5), nil, "hors de la carte")
	eq(WM.Coords(nil, 0.5), nil, "rien")
	local maps = { [1] = { name = "Azeroth" }, [2] = { name = "Royaumes de l'Est", parentMapID = 1 },
		[3] = { name = "Elwynn", parentMapID = 2 }, [4] = { name = "Boucle", parentMapID = 5 },
		[5] = { name = "Boucle 2", parentMapID = 4 } }
	local chain = WM.Chain(function(id) return maps[id] end, 3)
	eq(#chain, 2, "deux parents")
	eq(chain[1].name, "Azeroth", "le plus large d'abord")
	eq(chain[2].id, 2, "puis le plus proche")
	eq(#WM.Chain(function(id) return maps[id] end, 1), 0, "sans parent")
	eq(#WM.Chain(function(id) return maps[id] end, 4) <= 2, true, "boucle arrêtée")
	eq(WM.Step(1, 0.5, 0.1, 4), 0.6, "pas vers la cible")
	eq(WM.Step(0.55, 0.5, 0.1, 4), 0.5, "cible atteinte")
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
