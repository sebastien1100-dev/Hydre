-- HydreUI : chargement, répartiteur d'évènements, file « après le combat ».
-- Second addon du dépôt d'Hydre : il ne fait que retoucher l'interface du jeu (barres d'action, cadres de vie,
-- minicarte...). Hydre, lui, ajoute des fonctions et ne touche à aucune fenêtre du jeu. Aucun des deux n'a besoin
-- de l'autre.
local ADDON = ...

local CreateFrame = _G.CreateFrame
local C_AddOns = _G.C_AddOns
local InCombatLockdown = _G.InCombatLockdown
local CallErrorHandler = _G.CallErrorHandler
local DEFAULT_CHAT_FRAME = _G.DEFAULT_CHAT_FRAME

local UI = _G.HydreUI or {}
_G.HydreUI = UI

UI.name = ADDON
UI.version = (C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "?"

---------------------------------------------------------------------------
-- Messages dans le chat
---------------------------------------------------------------------------
local PREFIX = "|cff8fdcd2HydreUI|r : "

function UI:Print(msg, ...)
	if select("#", ...) > 0 then
		msg = msg:format(...)
	end
	DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. tostring(msg))
end

---------------------------------------------------------------------------
-- Répartiteur d'évènements
-- UI:On(evenement, proprietaire, fonction) / UI:Off(evenement, proprietaire) / UI:OffAll(proprietaire)
-- Un seul gestionnaire par évènement et par propriétaire (le second remplace le premier).
---------------------------------------------------------------------------
local FORBIDDEN = {
	COMBAT_LOG_EVENT_UNFILTERED = true, -- réservé au jeu sur Forever (ADDON_ACTION_FORBIDDEN)
}

local eventFrame = CreateFrame("Frame")
local handlers = {} -- [evenement] = { [proprietaire] = fonction }

local function dispatch(event, ...)
	local list = handlers[event]
	if not list then return end
	local snapshot, n = {}, 0 -- copie : un gestionnaire peut s'inscrire ou se désinscrire pendant l'appel
	for _, fn in pairs(list) do
		n = n + 1
		snapshot[n] = fn
	end
	for i = 1, n do
		local ok, err = pcall(snapshot[i], ...)
		if not ok then CallErrorHandler(err) end
	end
end

function UI:On(event, owner, fn)
	assert(type(event) == "string" and owner ~= nil and type(fn) == "function", "HydreUI:On(evenement, proprietaire, fonction)")
	if FORBIDDEN[event] then
		error("HydreUI : l'évènement " .. event .. " est interdit sur WoW Forever", 2)
	end
	local list = handlers[event]
	if not list then
		list = {}
		handlers[event] = list
		eventFrame:RegisterEvent(event)
	end
	list[owner] = fn
end

function UI:Off(event, owner)
	local list = handlers[event]
	if not list then return end
	list[owner] = nil
	if next(list) == nil then
		handlers[event] = nil
		eventFrame:UnregisterEvent(event)
	end
end

function UI:OffAll(owner)
	for event in pairs(handlers) do
		self:Off(event, owner)
	end
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
	dispatch(event, ...)
end)

---------------------------------------------------------------------------
-- File « après le combat » : tout ce qui touche à un cadre protégé du jeu y passe
---------------------------------------------------------------------------
local afterCombat = {}

function UI:AfterCombat(fn)
	if InCombatLockdown() then
		afterCombat[#afterCombat + 1] = fn
	else
		fn()
	end
end

UI:On("PLAYER_REGEN_ENABLED", "HydreUI.AfterCombat", function()
	local queue = afterCombat
	afterCombat = {}
	for i = 1, #queue do
		local ok, err = pcall(queue[i])
		if not ok then CallErrorHandler(err) end
	end
end)

---------------------------------------------------------------------------
-- Cycle de vie : sauvegardes prêtes (ADDON_LOADED), puis éléments allumés une fois le perso en jeu (PLAYER_LOGIN)
---------------------------------------------------------------------------
UI:On("ADDON_LOADED", "HydreUI", function(name)
	if name ~= ADDON then return end
	UI:Off("ADDON_LOADED", "HydreUI")
	UI.DB:Init()
end)

UI:On("PLAYER_LOGIN", "HydreUI", function()
	UI:Off("PLAYER_LOGIN", "HydreUI")
	UI.ready = true
	UI.Elements:Start()
end)
