---@diagnostic disable: undefined-global, lowercase-global -- outil hors du jeu (LuaJIT) : os, require, loadfile...
-- Imitation minimale du jeu pour faire tourner les fichiers de données d'Hydre hors de WoW (LuaJIT).
-- Seulement ce que les fichiers testés utilisent ; l'état du « jeu » se règle par W.state, W.bags, W.inbox...
-- Ne remplace pas les tests en jeu : les vraies fonctions de Forever peuvent se comporter autrement.
local W = {}

W.clock = 1764400000 -- 29/11/2025, heure fixe : les tests ne dépendent pas de l'heure réelle
W.timers = {}        -- C_Timer.After en attente (lancées par W.Flush)
W.chat = {}          -- messages écrits dans le chat
W.frames = {}        -- cadres créés (les évènements leur sont envoyés par W.Fire)
W.hooks = {}         -- hooksecurefunc : [nom] = { fonctions }

function W.Reset()
	W.state = {
		name = "Arsène", fullName = "Arsène Lupink", realm = "", guid = "Player-1-0001",
		class = "ROGUE", race = "Human", sex = 2, faction = "Alliance",
		level = 16, xp = 280, xpMax = 1000, rested = 0, resting = false,
		money = 19387, zone = "Les Carmines", subzone = "",
	}
	W.bags = { [0] = {}, [1] = {}, [2] = {}, [3] = {}, [4] = {} } -- [sac] = { size = n, [case] = { id, count, name } }
	for bag = 0, 4 do W.bags[bag].size = (bag == 0) and 16 or 0 end
	W.bank = nil       -- même forme que bags, nil : banque pas lisible (fermée)
	W.worn = {}        -- [emplacement] = { id, name }
	W.inbox = {}       -- { { money, daysLeft, items = { { id, count, name } } } }
	W.send = nil       -- { items = { { id, count, name } }, money }
	-- métiers, façon moderne : { { name, rank, max, primary } } ; façon classique : W.skillLines
	W.modern = nil     -- nil : GetProfessions absent (client classique)
	W.skillLines = {}  -- { { name, isHeader, isExpanded, rank, max } }
	W.timers = {}
	W.chat = {}
end
W.Reset()

local function link(id, name)
	return ("|cffffffff|Hitem:%d::::::::16:::::|h[%s]|h|r"):format(id, name or ("Objet " .. id))
end
W.Link = link

---------------------------------------------------------------------------
-- Cadres et évènements
---------------------------------------------------------------------------
local Frame = {}
Frame.__index = Frame
function Frame:RegisterEvent(e) self.events[e] = true end
function Frame:UnregisterEvent(e) self.events[e] = nil end
function Frame:IsEventRegistered(e) return self.events[e] == true end
function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:GetScript(name) return self.scripts[name] end

_G.CreateFrame = function()
	local f = setmetatable({ events = {}, scripts = {} }, Frame)
	W.frames[#W.frames + 1] = f
	return f
end

function W.Fire(event, ...)
	for _, f in ipairs(W.frames) do
		if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end

_G.C_Timer = {
	After = function(_, fn) W.timers[#W.timers + 1] = fn end,
	NewTicker = function() return { Cancel = function() end } end,
}

-- Lance les minuteries en attente (et celles qu'elles créent).
function W.Flush()
	for _ = 1, 20 do
		if #W.timers == 0 then return end
		local list = W.timers
		W.timers = {}
		for _, fn in ipairs(list) do fn() end
	end
end

_G.hooksecurefunc = function(a, b, c)
	local name, fn = a, b
	if type(a) == "table" then name, fn = b, c end
	W.hooks[name] = W.hooks[name] or {}
	table.insert(W.hooks[name], fn)
end

-- Imite un appel du joueur à une fonction du jeu « accrochée » (SendMail...).
function W.Call(name, ...)
	for _, fn in ipairs(W.hooks[name] or {}) do fn(...) end
end

_G.CallErrorHandler = function(err) error(err, 0) end
_G.InCombatLockdown = function() return false end
_G.issecretvalue = function() return false end
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) W.chat[#W.chat + 1] = msg end }
_G.C_AddOns = { GetAddOnMetadata = function() return "test" end }
_G.GetLocale = function() return W.locale or "frFR" end
_G.time = function() return W.clock end
_G.date = os.date
_G.strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
_G.strlower = string.lower
_G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end

---------------------------------------------------------------------------
-- Perso
---------------------------------------------------------------------------
_G.UnitName = function() return W.state.name end
_G.GetUnitName = function() return W.state.fullName end
_G.UnitFullName = function() return W.state.name, W.state.realm end
_G.GetRealmName = function() return W.state.realm end
_G.UnitClass = function() return "Voleur", W.state.class end
_G.UnitRace = function() return "Humain", W.state.race end
_G.UnitSex = function() return W.state.sex end
_G.UnitFactionGroup = function() return W.state.faction end
_G.UnitGUID = function() return W.state.guid end
_G.UnitLevel = function() return W.state.level end
_G.UnitXP = function() return W.state.xp end
_G.UnitXPMax = function() return W.state.xpMax end
_G.GetXPExhaustion = function() return W.state.rested end
_G.IsResting = function() return W.state.resting end
_G.GetMoney = function() return W.state.money end
_G.GetRealZoneText = function() return W.state.zone end
_G.GetSubZoneText = function() return W.state.subzone end
_G.GetMaxPlayerLevel = function() return 60 end
_G.LOCALIZED_CLASS_NAMES_MALE = { ROGUE = "Voleur", PALADIN = "Paladin" }
_G.LOCALIZED_CLASS_NAMES_FEMALE = { ROGUE = "Voleuse", PALADIN = "Paladin" }

---------------------------------------------------------------------------
-- Sacs, banque, équipement
---------------------------------------------------------------------------
local function container(bag)
	if bag == -1 then return W.bank and W.bank[-1] end
	if bag >= 5 then return W.bags[bag] or (W.bank and W.bank[bag]) end -- sac de composants (5) : porté
	return W.bags[bag]
end

_G.C_Container = {
	GetContainerNumSlots = function(bag)
		local c = container(bag)
		return c and c.size or 0
	end,
	GetContainerItemInfo = function(bag, slot)
		local c = container(bag)
		local item = c and c[slot]
		if not item then return nil end
		return { itemID = item[1], stackCount = item[2] or 1, hyperlink = link(item[1], item[3]), isBound = item[4],
			itemName = item[3], hasLoot = item[5] } -- item[5] : objet à ouvrir
	end,
	ContainerIDToInventoryID = function(bag) return 19 + bag end, -- sacs 1 à 4 : emplacements 20 à 23
}

_G.GetInventoryItemID = function(_, slot) return W.worn[slot] and W.worn[slot][1] end
_G.GetInventoryItemLink = function(_, slot) return W.worn[slot] and link(W.worn[slot][1], W.worn[slot][2]) end

---------------------------------------------------------------------------
-- Courrier
---------------------------------------------------------------------------
_G.GetInboxNumItems = function() return #W.inbox, W.inboxTotal or #W.inbox end
_G.GetInboxHeaderInfo = function(i)
	local m = W.inbox[i]
	return nil, nil, m.sender or "Expéditeur", m.subject or "Sujet", m.money or 0, 0, m.daysLeft or 30,
		#(m.items or {}), false
end
-- prises dans une lettre : le test retire lui-même ce que le jeu a donné (W.inbox)
_G.TakeInboxItem = function() end
_G.TakeInboxMoney = function() end
_G.AutoLootMailItem = function() end
_G.GetInboxItem = function(i, a)
	local item = W.inbox[i].items and W.inbox[i].items[a]
	if not item then return nil end
	return item[3], item[1], nil, item[2] or 1
end
_G.GetInboxItemLink = function(i, a)
	local item = W.inbox[i].items and W.inbox[i].items[a]
	return item and link(item[1], item[3])
end
_G.GetSendMailItem = function(a)
	local item = W.send and W.send.items[a]
	if not item then return nil end
	return item[3], item[1], nil, item[2] or 1
end
_G.GetSendMailItemLink = function(a)
	local item = W.send and W.send.items[a]
	return item and link(item[1], item[3])
end
_G.GetSendMailMoney = function() return W.send and W.send.money or 0 end
_G.SendMail = function() end

---------------------------------------------------------------------------
-- Métiers
---------------------------------------------------------------------------
_G.TRADE_SKILLS = "Métiers"
_G.SECONDARY_SKILLS = "Compétences secondaires"
_G.GetProfessions = function()
	if not W.modern then return nil end
	local slots = {}
	for i, p in ipairs(W.modern) do slots[p.slot or i] = i end
	return slots[1], slots[2], slots[3], slots[4], slots[5]
end
_G.GetProfessionInfo = function(i)
	local p = W.modern[i]
	return p.name, 136240, p.rank, p.max, 0, 0, p.skillLine or 100 + i
end
_G.GetNumSkillLines = function() return #W.skillLines end
_G.GetSkillLineInfo = function(i)
	local s = W.skillLines[i]
	return s[1], s[2], s[3], s[4], 0, 0, s[5]
end

return W
