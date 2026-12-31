-- Hydre : commande /hydre (raccourci /hy).
local Hydre = _G.Hydre
local L = Hydre.L

local strtrim, strlower = _G.strtrim, _G.strlower

local function printHelp()
	Hydre:Print(L.SLASH_HELP_TITLE)
	Hydre:Print(L.SLASH_HELP_TOGGLE)
	Hydre:Print(L.SLASH_HELP_EDIT)
	Hydre:Print(L.SLASH_HELP_VERSION)
	Hydre:Print(L.SLASH_HELP_DATA)
	Hydre:Print(L.SLASH_HELP_NAME)
	Hydre:Print(L.SLASH_HELP_ITEM)
	Hydre:Print(L.SLASH_HELP_PROBE)
	Hydre:Print(L.SLASH_HELP_DEV)
	Hydre:Print(L.SLASH_HELP_DEMO)
	Hydre:Print(L.SLASH_HELP_SHOTS)
	if Hydre.db.dev then Hydre:Print(L.SLASH_HELP_PREVIEW) end
	Hydre:Print(L.SLASH_HELP_HELP)
end

local COMMANDS = {
	[""] = function()
		Hydre:ToggleWindow()
	end,
	edit = function()
		Hydre.Edit:Toggle()
	end,
	version = function()
		Hydre:Print(L.SLASH_VERSION, Hydre.version)
	end,
	dev = function()
		Hydre.db.dev = not Hydre.db.dev
		Hydre:Print(Hydre.db.dev and L.DEV_ON or L.DEV_OFF)
		Hydre:Fire("HYDRE_DEV_CHANGED", Hydre.db.dev)
	end,
	demo = function()
		Hydre.Data:SetDemo(not Hydre.Data:Demo())
		Hydre:Print(Hydre.Data:Demo() and L.DEMO_ON or L.DEMO_OFF)
		local W = Hydre.Window -- rubrique ouverte : redessinée tout de suite
		if W and W.frame and W.frame:IsShown() and W.current then W:Select(W.current) end
	end,
	captures = function()
		Hydre.Dev:Captures()
	end,
	donnees = function()
		Hydre.Data:PrintSummary()
	end,
	nom = function()
		Hydre.Data:PrintNames()
	end,
	objet = function(text)
		Hydre.Inventory:PrintSearch(text)
	end,
	apercu = function()
		if not Hydre.db.dev then
			Hydre:Print(L.DEV_ONLY)
			return
		end
		Hydre.Dev:TogglePreview()
	end,
	talents = function()
		Hydre.Dev:ProbeTalents()
	end,
	metier = function()
		Hydre.Dev:ProbeTradeSkill()
	end,
	fabriquer = function()
		Hydre.Dev:ProbeCraft()
	end,
	desenchanter = function()
		Hydre.Dev:ProbeDisenchant()
	end,
	cadre = function()
		Hydre.Dev:ProbeFrame()
	end,
	tri = function()
		Hydre.Dev:ProbeSort()
	end,
	ranger = function()
		Hydre.Dev:ProbeStash()
	end,
	courrier = function()
		Hydre.Dev:ProbeMail()
	end,
	quetes = function()
		Hydre.Dev:ProbeQuests()
	end,
	carte = function()
		Hydre.Dev:ProbeMap()
	end,
	journalieres = function()
		Hydre.Dev:ProbeDaily()
	end,
	composants = function()
		Hydre.Dev:ProbeReagents()
	end,
	familier = function()
		Hydre.Dev:ProbePet()
	end,
	dressage = function()
		Hydre.Dev:ProbeBeastTraining()
	end,
	barres = function()
		Hydre.Dev:ProbeBars()
	end,
	marchand = function()
		Hydre.Dev:ProbeMerchant()
	end,
	grimoire = function()
		Hydre.Dev:ProbeSpellbook()
	end,
	arbres = function()
		Hydre.Dev:ProbeTrees()
	end,
	maitre = function()
		Hydre.Dev:ProbeTrainer()
	end,
	allies = function()
		Hydre.Dev:ProbeAllies()
	end,
	roles = function()
		Hydre.Dev:ProbeRoles()
	end,
	lfgauto = function()
		Hydre.Dev:ProbeLFGAuto()
	end,
	lfgliste = function()
		Hydre.Dev:ProbeLFGListing()
	end,
	buffsgroupe = function()
		Hydre.Dev:ProbeBuffsGroup()
	end,
	deliste = function()
		Hydre.Dev:ProbeDisenchantList()
	end,
	candidats = function()
		Hydre.Dev:ProbeApplicants()
	end,
	bouclier = function()
		Hydre.Dev:ProbeShield()
	end,
	heritage = function()
		Hydre.Dev:ProbeHeritage()
	end,
	plaques = function() Hydre.Dev:ProbePlates() end,
	auctionator = function() Hydre.Dev:ProbeAuctionator() end,
	deprix = function() Hydre.Dev:ProbeDisenchantPrice() end,
	marteau = function()
		local P = Hydre.SavoirFaire
		if P and P.CraftMarks then P.CraftMarks:Probe() end
	end,
	reparation = function()
		Hydre.Dev:ProbeRepair()
	end,
	-- mode pêche (module Pêche, 0.7.186)
	peche = function()
		local sc = Hydre:Shortcut("peche")
		if sc then sc.run() else Hydre:Print(L.FISH_MODULE_OFF) end
	end,
	aide = printHelp,
	help = printHelp,
}
COMMANDS.preview = COMMANDS.apercu
COMMANDS.data = COMMANDS.donnees
COMMANDS.name = COMMANDS.nom
COMMANDS.item = COMMANDS.objet
COMMANDS.trainer = COMMANDS.maitre
COMMANDS.fish = COMMANDS.peche

_G.SLASH_HYDRE1 = "/hydre"
_G.SLASH_HYDRE2 = "/hy"
_G.SlashCmdList.HYDRE = function(msg)
	-- premier mot : la commande ; le reste : son texte (« /hydre objet pierre de foyer »)
	local word, rest = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
	local cmd = strlower(word or "")
	local fn = COMMANDS[cmd]
	if fn then
		fn(rest)
	else
		Hydre:Print(L.SLASH_UNKNOWN, cmd)
	end
end
