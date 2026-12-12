-- HydreUI : registre des éléments retouchés (un élément = une partie de l'interface du jeu : barres d'action,
-- cadre du joueur, minicarte...).
--
-- Contrat d'un élément (Elements/<Nom>/<Nom>.lua) :
--   HydreUI.Elements:Register({
--     key = "minicarte",          -- clé interne (sauvegardes), jamais changée
--     name = L.X, desc = L.Y,     -- nom et description affichés
--     default = false,            -- allumé par défaut ou non
--     reload = false,             -- true : le couper demande un /reload pour tout rendre au jeu
--     settings = { ... },         -- réglages par défaut (HydreUI.db.settings[clé])
--     order = 10,                 -- place dans l'écran « Éléments » et dans le menu de la fenêtre
--     page = {                    -- facultatif : rubrique de réglages dans le menu de la fenêtre (élément allumé)
--       build = function(frame, el) end, onShow = function(frame, el) end,
--     },
--     pages = {                   -- ou des sous-rubriques (0.7, docs/maquette-ui-cadres-sous-rubriques.png) : en
--       { key = "general", label = L.X, desc = L.Y,   -- retrait sous l'élément dans le menu quand l'une est ouverte
--         build = function(frame, el) end, onShow = function(frame, el) end },
--     },
--     parent = "cadres",          -- facultatif : rangé sous un autre élément (HydreUI 0.38) : pas de ligne à lui
--                                 -- dans l'écran « Éléments » ni dans le menu ; sa page devient une sous-rubrique
--                                 -- de l'élément parent (label = subLabel), avec son interrupteur en tête ;
--                                 -- allumé seulement si le parent l'est aussi ; extraPages = { { key, label, desc,
--                                 -- build, onShow } } : d'autres sous-rubriques à lui, juste après la sienne
--     Enable = function(el) end,  -- retouche l'interface du jeu
--     Disable = function(el) end, -- rend au jeu tout ce qui a été changé
--   })
-- Règles (CLAUDE.md) : cacher, habiller ou remplacer un cadre du jeu, jamais réécrire une fonction du jeu
-- (hooksecurefunc seulement) ; rien de protégé touché en combat : Enable et Disable passent toujours par la file
-- « après le combat » ; une CVar changée passe par el:SetCVar, elle est rendue quand l'élément est coupé.
local UI = _G.HydreUI
local L = UI.L

local Elements = { list = {}, byKey = {} }
UI.Elements = Elements

local CallErrorHandler = _G.CallErrorHandler

local function getCVar(name)
	local C = _G.C_CVar
	local ok, v = pcall(C and C.GetCVar or _G.GetCVar, name)
	if ok then return v end
end

local function setCVar(name, value)
	local C = _G.C_CVar
	pcall(C and C.SetCVar or _G.SetCVar, name, value)
end

-- Méthodes données à chaque élément
local Proto = {}
Proto.__index = Proto

function Proto:Settings()
	return UI.db.settings[self.key]
end

-- Change une CVar ; la valeur d'avant est notée (une seule fois, dans la sauvegarde) pour être rendue.
function Proto:SetCVar(name, value)
	local saved = UI.db.cvars[self.key]
	if not saved then
		saved = {}
		UI.db.cvars[self.key] = saved
	end
	if saved[name] == nil then saved[name] = getCVar(name) or false end
	setCVar(name, value)
end

function Proto:RestoreCVars()
	local saved = UI.db.cvars[self.key]
	if not saved then return end
	for name, value in pairs(saved) do
		if value ~= false then setCVar(name, value) end
	end
	UI.db.cvars[self.key] = nil
end

function Elements:Register(def)
	assert(type(def) == "table" and type(def.key) == "string", "HydreUI.Elements:Register({ key = ... })")
	assert(not self.byKey[def.key], "HydreUI : élément déclaré deux fois : " .. def.key)
	local el = setmetatable(def, Proto)
	el.on = false
	self.list[#self.list + 1] = el
	self.byKey[el.key] = el
	return el
end

function Elements:Get(key)
	return self.byKey[key]
end

-- Allumé dans les réglages (pas forcément déjà en place : en combat, il attend la fin du combat).
function Elements:IsWanted(key)
	local el = self.byKey[key]
	if not el then return false end
	if el.parent and not self:IsWanted(el.parent) then return false end
	local v = UI.db.elements[key]
	if v == nil then return el.default == true end
	return v == true
end

-- Fenêtre prévenue d'un changement (menu, écran « Éléments », point « /reload » ; absente des tests hors du jeu).
local function changed()
	local W = UI.Window
	if W and W.ElementsChanged then W:ElementsChanged() end
end

local function run(el, on)
	if el.on == on then return end
	local fn = on and el.Enable or el.Disable
	el.on = on
	if fn then
		local ok, err = pcall(fn, el)
		if not ok then CallErrorHandler(err) end
	end
	if not on then
		el:RestoreCVars()
		UI:OffAll(el)
	end
end

local function apply(el)
	UI:AfterCombat(function()
		run(el, Elements:IsWanted(el.key))
		changed()
	end)
end

-- Au chargement : réglages par défaut complétés, éléments allumés mis en place ; une CVar restée notée d'un
-- élément coupé (jeu arrêté brutalement) est rendue.
function Elements:Start()
	for _, el in ipairs(self.list) do
		if type(el.settings) == "table" then
			local s = UI.db.settings[el.key]
			if type(s) ~= "table" then
				s = {}
				UI.db.settings[el.key] = s
			end
			for k, v in pairs(el.settings) do
				if s[k] == nil then s[k] = v end
			end
		end
		if self:IsWanted(el.key) then
			apply(el)
		else
			el:RestoreCVars()
		end
	end
end

-- Allume ou coupe un élément. Rend true s'il faut un /reload pour que tout soit rendu au jeu.
function Elements:Set(key, on)
	local el = self.byKey[key]
	if not el then return end
	UI.db.elements[key] = on and true or false
	if not UI.ready then return end
	local reload = false
	-- l'élément, puis ceux rangés sous lui (ils suivent le parent)
	for _, e in ipairs(self.list) do
		if e == el or e.parent == key then
			if e.reload and e.on and not self:IsWanted(e.key) then
				e:RestoreCVars()
				reload = true
			else
				apply(e)
			end
		end
	end
	changed() -- en combat, mis en place après le combat ; le menu et l'écran suivent tout de suite le réglage
	return reload
end

-- Éléments rangés sous un autre (champ parent), dans l'ordre.
function Elements:Children(key)
	local list = {}
	for _, el in ipairs(self:Sorted()) do
		if el.parent == key then list[#list + 1] = el end
	end
	return list
end

-- Éléments dans l'ordre (champ order, puis clé).
function Elements:Sorted()
	local list = {}
	for i, el in ipairs(self.list) do list[i] = el end
	table.sort(list, function(a, b)
		local oa, ob = a.order or 50, b.order or 50
		if oa ~= ob then return oa < ob end
		return a.key < b.key
	end)
	return list
end

-- Coupé dans les réglages mais encore en place : attend un /reload (élément marqué reload).
function Elements:IsPending(key)
	local el = self.byKey[key]
	return el and el.reload and el.on and not self:IsWanted(key) or false
end

function Elements:AnyPending()
	for _, el in ipairs(self.list) do
		if self:IsPending(el.key) then return true end
	end
	return false
end

-- Rubriques du menu de la fenêtre : les éléments allumés qui ont des réglages (un élément coupé disparaît du menu).
function Elements:MenuList()
	local list = {}
	for _, el in ipairs(self:Sorted()) do
		if (el.page or el.pages) and not el.parent and self:IsWanted(el.key) then list[#list + 1] = el end
	end
	return list
end

-- Texte d'état pour /hui : « Activé » / « Désactivé ».
function Elements:StateText(key)
	return self:IsWanted(key) and L.STATE_ON or L.STATE_OFF
end
