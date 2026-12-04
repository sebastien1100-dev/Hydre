-- Hydre : chargement, répartiteur d'évènements, minuteries, file « après le combat ».
local ADDON = ...

local CreateFrame = _G.CreateFrame
local C_Timer = _G.C_Timer
local C_AddOns = _G.C_AddOns
local InCombatLockdown = _G.InCombatLockdown
local CallErrorHandler = _G.CallErrorHandler
local DEFAULT_CHAT_FRAME = _G.DEFAULT_CHAT_FRAME

local Hydre = _G.Hydre or {}
_G.Hydre = Hydre

Hydre.name = ADDON
Hydre.version = (C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "?"

---------------------------------------------------------------------------
-- Messages dans le chat
---------------------------------------------------------------------------
local PREFIX = "|cff8fdcd2Hydre|r : "

function Hydre:Print(msg, ...)
	if select("#", ...) > 0 then
		msg = msg:format(...)
	end
	DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. tostring(msg))
end

---------------------------------------------------------------------------
-- Répartiteur d'évènements
-- Hydre:On(evenement, proprietaire, fonction) / Hydre:Off(evenement, proprietaire)
-- Les messages internes commencent par « HYDRE_ » et passent par Hydre:Fire().
---------------------------------------------------------------------------
local FORBIDDEN = {
	COMBAT_LOG_EVENT_UNFILTERED = true, -- réservé au jeu sur Forever (ADDON_ACTION_FORBIDDEN)
}

local eventFrame = CreateFrame("Frame")
local handlers = {} -- [evenement] = { [proprietaire] = fonction }

local function isInternal(event)
	return event:sub(1, 6) == "HYDRE_"
end

local function dispatch(event, ...)
	local list = handlers[event]
	if not list then return end
	-- copie : un gestionnaire peut s'inscrire ou se désinscrire pendant l'appel
	local snapshot, n = {}, 0
	for owner, fn in pairs(list) do
		n = n + 1
		snapshot[n] = fn
	end
	for i = 1, n do
		local ok, err = pcall(snapshot[i], ...)
		if not ok then CallErrorHandler(err) end
	end
end

function Hydre:On(event, owner, fn)
	assert(type(event) == "string" and owner ~= nil and type(fn) == "function", "Hydre:On(evenement, proprietaire, fonction)")
	if FORBIDDEN[event] then
		error("Hydre : l'évènement " .. event .. " est interdit sur WoW Forever", 2)
	end
	local list = handlers[event]
	if not list then
		list = {}
		handlers[event] = list
		if not isInternal(event) then
			eventFrame:RegisterEvent(event)
		end
	end
	list[owner] = fn
end

function Hydre:Off(event, owner)
	local list = handlers[event]
	if not list then return end
	list[owner] = nil
	if next(list) == nil then
		handlers[event] = nil
		if not isInternal(event) then
			eventFrame:UnregisterEvent(event)
		end
	end
end

-- Coupe tout ce qu'un propriétaire (un module) a inscrit.
function Hydre:OffAll(owner)
	for event in pairs(handlers) do
		self:Off(event, owner)
	end
end

function Hydre:Fire(message, ...)
	dispatch(message, ...)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
	dispatch(event, ...)
end)

---------------------------------------------------------------------------
-- Minuteries communes
---------------------------------------------------------------------------
function Hydre:After(seconds, fn)
	C_Timer.After(seconds, fn)
end

function Hydre:Ticker(seconds, fn, iterations)
	return C_Timer.NewTicker(seconds, fn, iterations) -- :Cancel() pour l'arrêter
end

---------------------------------------------------------------------------
-- File « après le combat » : pour tout ce qui touche à un cadre protégé
---------------------------------------------------------------------------
local afterCombat = {}

function Hydre:AfterCombat(fn)
	if InCombatLockdown() then
		afterCombat[#afterCombat + 1] = fn
	else
		fn()
	end
end

Hydre:On("PLAYER_REGEN_ENABLED", "Hydre.AfterCombat", function()
	local queue = afterCombat
	afterCombat = {}
	for i = 1, #queue do
		local ok, err = pcall(queue[i])
		if not ok then CallErrorHandler(err) end
	end
end)

---------------------------------------------------------------------------
-- Cycle de vie
--   HYDRE_LOADED : sauvegardes prêtes (ADDON_LOADED)
--   HYDRE_READY  : le perso est en jeu (PLAYER_LOGIN), les modules peuvent démarrer
---------------------------------------------------------------------------
Hydre:On("ADDON_LOADED", "Hydre", function(name)
	if name ~= ADDON then return end
	Hydre:Off("ADDON_LOADED", "Hydre")
	Hydre.DB:Init()
	if Hydre.Theme and Hydre.Theme.ApplyAccent then Hydre.Theme:ApplyAccent(Hydre.db.settings.accentClass) end
	Hydre:Fire("HYDRE_LOADED")
end)

Hydre:On("PLAYER_LOGIN", "Hydre", function()
	Hydre:Off("PLAYER_LOGIN", "Hydre")
	Hydre.ready = true
	if Hydre.Theme and Hydre.Theme.ApplyAccent then Hydre.Theme:ApplyAccent(Hydre.db.settings.accentClass) end -- classe sûre ici
	-- fiche du perso connecté, avant le démarrage des modules (une erreur ici ne les bloque pas)
	local ok, err = pcall(Hydre.Data.Init, Hydre.Data)
	if not ok then CallErrorHandler(err) end
	Hydre:Fire("HYDRE_READY")
end)
