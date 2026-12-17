-- Hydre, module Buffs, étape 3 (0.7.52) : l'icône du buff qui manque au-dessus des alliés qui ne l'ont pas
-- (docs/maquette-buffs-allies.png). Un cadre d'Hydre posé sur la barre de nom de l'allié, jamais dans le cadre du jeu.
-- Montrée seulement : aucun clic, le bouton flottant reste le seul à lancer un sort. Les barres de nom alliées sont
-- allumées (CVar nameplateShowFriendlyPlayers) tant que c'est activé, et remises comme avant ensuite. En combat les
-- effets ne se lisent plus : les icônes restent telles qu'avant le combat.
-- Depuis 0.7.160 (demande du joueur) : à droite du nom affiché sur la barre (celle du jeu ou d'un autre addon,
-- Platynator...), au-dessus de la barre si le nom n'est pas trouvé ; un petit clignotement quand le buff vient à manquer.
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
local seen = {} -- [nom du joueur:buff] = true : icônes déjà montrées (pas de nouveau clignotement)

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
		-- petit clignotement à l'arrivée : trois battements, puis l'icône reste pleine (0.7.160)
		-- six battements à la suite, sans boucle : le dernier finit toujours à pleine opacité (arrêter une boucle au
		-- milieu d'un battement laissait l'icône presque transparente, 0.7.160)
		local blink = icon:CreateAnimationGroup()
		for step = 1, 6 do
			local fade = blink:CreateAnimation("Alpha")
			fade:SetOrder(step)
			fade:SetFromAlpha(step % 2 == 1 and 1 or 0.15)
			fade:SetToAlpha(step % 2 == 1 and 0.15 or 1)
			fade:SetDuration(0.22)
		end
		blink:SetToFinalAlpha(true)
		local function full() icon:SetAlpha(1) end
		blink:SetScript("OnFinished", full)
		blink:SetScript("OnStop", full)
		icon.blink = blink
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

-- Texte du nom sur la barre (celle du jeu ou celle d'un autre addon, Platynator...) : la première écriture visible
-- qui porte le nom du joueur, cherchée dans les cadres de la barre (quatre niveaux au plus). nil si rien ou illisible.
local function isSecret(v) return _G.issecretvalue and _G.issecretvalue(v) or false end

local function nameText(plate, unit)
	local function read(fn, ...)
		local ok, v = pcall(fn, ...)
		if ok and type(v) == "string" and not isSecret(v) and v ~= "" then return v end
		return nil
	end
	local full = read(_G.GetUnitName, unit, true) -- nom complet (« Prénom Nom »)
	local short = read(_G.UnitName, unit)
	if not (full or short) then return nil end
	local function matches(text)
		if type(text) ~= "string" or isSecret(text) or text == "" then return false end
		return text == full or text == short or (short ~= nil and text:find(short, 1, true) == 1)
	end
	local function search(frame, depth)
		for _, r in ipairs({ frame:GetRegions() }) do
			if r:GetObjectType() == "FontString" and r:IsVisible() and matches(r:GetText()) then return r end
		end
		if depth < 4 then
			for _, k in ipairs({ frame:GetChildren() }) do
				if k:IsVisible() then
					local found = search(k, depth + 1)
					if found then return found end
				end
			end
		end
		return nil
	end
	local ok, fs = pcall(search, plate, 1)
	return ok and fs or nil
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
			-- à droite du nom affiché (0.7.160) ; au-dessus de la barre si le nom n'est pas trouvé
			local fs = nameText(plate, unit)
			local placed = fs and pcall(function()
				-- collée à la fin du nom écrit, pas au bord de son cadre (souvent plus large, texte centré) : suit la
				-- longueur du nom (0.7.160)
				local w = fs:GetStringWidth()
				if isSecret(w) or type(w) ~= "number" or w <= 0 then
					f:SetPoint("LEFT", fs, "RIGHT", 4, 0)
					return
				end
				-- largeur mesurée à l'échelle de la barre (Platynator l'agrandit) ; décalage compté à celle de l'icône
				local fsScale, fScale = fs:GetEffectiveScale(), f:GetEffectiveScale()
				if fScale > 0 then w = w * fsScale / fScale end
				local justify = fs:GetJustifyH()
				if justify == "LEFT" then
					f:SetPoint("LEFT", fs, "LEFT", w + 4, 0)
				elseif justify == "RIGHT" then
					f:SetPoint("LEFT", fs, "RIGHT", 4, 0)
				else
					f:SetPoint("LEFT", fs, "CENTER", w / 2 + 4, 0)
				end
			end)
			if not placed then
				f:ClearAllPoints()
				placed = pcall(f.SetPoint, f, "BOTTOM", plate, "TOP", 0, 2)
			end
			if placed then
				for k, icon in ipairs(h.icons) do
					local e = list[k]
					icon:SetShown(e ~= nil)
					if e then
						icon:SetSize(s, s)
						icon:ClearAllPoints()
						icon:SetPoint("LEFT", (k - 1) * (s + GAP), 0)
						icon:SetItem(B.SpellIcon(e.id), myClass or "text")
						-- buff qui vient de manquer : un petit clignotement, une seule fois
						local id = (e.name or unit) .. ":" .. tostring(e.key)
						if not seen[id] then
							seen[id] = true
							icon.blink:Play()
						end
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
		-- buff reçu : oublié, il clignotera de nouveau la prochaine fois qu'il manquera
		local now = {}
		for unit, list in pairs(self.by) do
			for _, e in ipairs(list) do now[(e.name or unit) .. ":" .. tostring(e.key)] = true end
		end
		for id in pairs(seen) do
			if not now[id] then seen[id] = nil end
		end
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
