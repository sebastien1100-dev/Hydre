-- Hydre, module Buffs, étape 3 (0.7.52) : l'icône du buff qui manque au-dessus des alliés qui ne l'ont pas
-- (docs/maquette-buffs-allies.png). Un cadre d'Hydre posé sur la barre de nom de l'allié, jamais dans le cadre du jeu.
-- Montrée seulement : aucun clic, le bouton flottant reste le seul à lancer un sort. Les barres de nom alliées sont
-- allumées (CVar nameplateShowFriendlyPlayers) tant que c'est activé, et remises comme avant ensuite. En combat les
-- effets ne se lisent plus : les icônes restent telles qu'avant le combat.
local Hydre = _G.Hydre
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local InCombatLockdown = _G.InCombatLockdown

local M = Hydre.Buffs.Calc
local B = Hydre.Buffs.Button
local A = { by = {}, order = {} }
Hydre.Buffs.Allies = A

local CVAR = "nameplateShowFriendlyPlayers"
local NPC_CVAR = "nameplateShowFriendlyNPCs" -- coupé le temps qu'Hydre s'en sert : seulement les joueurs
local MAX_ICONS = 3
local GAP = 3
local module
local holders = {} -- cadres d'Hydre, réutilisés : { frame, icons }
local used = 0
local on = false -- entre Start et Stop

function A:SetModule(m) module = m end

local function getCVar(name)
	local C = _G.C_CVar
	local ok, v = pcall(C and C.GetCVar or _G.GetCVar, name)
	return ok and v or nil
end

local function setCVar(name, value)
	local C = _G.C_CVar
	pcall(C and C.SetCVar or _G.SetCVar, name, value)
end

local function wanted()
	return on and module and module.db.allies and true or false
end

-- Barres de nom alliées voulues : pour les icônes, ou pour trouver les joueurs croisés (0.7.53).
local function platesWanted()
	return on and module and (module.db.allies or module.db.around) and true or false
end

-- Barres de nom alliées : allumées tant que c'est activé (icônes ou joueurs croisés) ; la valeur d'avant est notée (dans la sauvegarde : rendue
-- même après un arrêt brutal du jeu) puis rendue. Jamais en combat (la CVar y est bloquée).
function A:ApplyCVar()
	if not module then return end
	if InCombatLockdown() then
		Hydre:AfterCombat(function() A:ApplyCVar() end)
		return
	end
	local d = module.db
	if platesWanted() then
		if d.alliesWas == nil then d.alliesWas = getCVar(CVAR) or "0" end
		if getCVar(CVAR) ~= "1" then setCVar(CVAR, "1") end
		local npc = getCVar(NPC_CVAR)
		if npc ~= nil and npc ~= "0" then
			if d.alliesNpcWas == nil then d.alliesNpcWas = npc end
			setCVar(NPC_CVAR, "0")
		end
	else
		if d.alliesWas ~= nil then
			setCVar(CVAR, d.alliesWas)
			d.alliesWas = nil
		end
		if d.alliesNpcWas ~= nil then
			setCVar(NPC_CVAR, d.alliesNpcWas)
			d.alliesNpcWas = nil
		end
	end
end

local function size() return module and module.db.alliesSize or 24 end

local function holder(i)
	local h = holders[i]
	if h then return h end
	local f = CreateFrame("Frame", nil, _G.UIParent)
	f:SetFrameStrata("LOW")
	f:EnableMouse(false)
	f:Hide()
	h = { frame = f, icons = {} }
	for k = 1, MAX_ICONS do
		local icon = Widgets:ClassIcon(f, 24)
		icon:EnableMouse(false)
		h.icons[k] = icon
	end
	holders[i] = h
	return h
end

local function hideAll()
	for _, h in ipairs(holders) do
		h.frame:ClearAllPoints()
		h.frame:Hide()
		h.unit = nil
	end
	used = 0
end

-- Barre de nom de l'unité, si le jeu la laisse lire (dans les donjons, il peut la protéger).
local function plateOf(unit)
	local NP = _G.C_NamePlate
	if not (NP and NP.GetNamePlateForUnit) then return nil end
	local ok, plate = pcall(NP.GetNamePlateForUnit, unit)
	if not (ok and plate) then return nil end
	local okF, forbidden = pcall(plate.IsForbidden, plate)
	if not okF or forbidden then return nil end
	return plate
end

-- Pose les cadres sur les barres de nom (aussi en combat : de simples cadres, rien de protégé).
function A:Place()
	if not wanted() then
		hideAll()
		return
	end
	local s = size()
	local myClass = (Data:Get(Data:Key()) or {}).class
	local n = 0
	for _, unit in ipairs(self.order) do
		local list = self.by[unit]
		local plate = list and #list > 0 and plateOf(unit)
		if plate then
			n = n + 1
			local h = holder(n)
			local f = h.frame
			f:SetSize(#list * s + (#list - 1) * GAP, s)
			f:ClearAllPoints()
			if pcall(f.SetPoint, f, "BOTTOM", plate, "TOP", 0, 2) then
				for k, icon in ipairs(h.icons) do
					local e = list[k]
					icon:SetShown(e ~= nil)
					if e then
						icon:SetSize(s, s)
						icon:ClearAllPoints()
						icon:SetPoint("LEFT", (k - 1) * (s + GAP), 0)
						icon:SetItem(B.SpellIcon(e.id), myClass or "text")
					end
				end
				h.unit = unit
				f:Show()
			else
				f:Hide()
				n = n - 1
			end
		end
	end
	for i = n + 1, used do
		local h = holders[i]
		h.frame:ClearAllPoints()
		h.frame:Hide()
		h.unit = nil
	end
	used = n
end

-- Nouvelle file (hors combat seulement : en combat les effets ne se lisent plus, les icônes restent figées).
function A:Update(queue)
	if InCombatLockdown() then return end
	if wanted() then
		self.by, self.order = M:AllyIcons(queue, MAX_ICONS)
	else
		self.by, self.order = {}, {}
	end
	self:Place()
end

function A:Start()
	on = true
	self:ApplyCVar()
	self:Update(B.all or {})
end

function A:Stop()
	on = false
	self.by, self.order = {}, {}
	hideAll()
	self:ApplyCVar()
end
