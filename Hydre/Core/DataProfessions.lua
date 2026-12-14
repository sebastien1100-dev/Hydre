-- Hydre : données du compte, métiers (sous-étape 1.4) : niveau de chaque métier, principal ou secondaire.
-- Les recettes connues seront lues par le module Savoir-faire (fenêtre du métier), pas ici.
--
-- Deux façons de lire, selon ce que le client donne :
--   moderne : GetProfessions() + GetProfessionInfo() (deux métiers principaux, puis archéologie, pêche, cuisine) ;
--   classique : la liste des compétences (GetSkillLineInfo), sections « Métiers » et « Compétences secondaires ».
--
-- Dans la fiche du perso (Core/Data.lua) :
--   professions = { ["Couture"] = { rank = 120, max = 150, primary = true, icon = n (moderne), skillLine = n (moderne) } }
--   professionsAt = time() du dernier relevé
-- Messages : HYDRE_DATA_CHANGED (clé du perso, "professions")
local Hydre = _G.Hydre
local L = Hydre.L
local Data = Hydre.Data

local time = _G.time

local OWNER = "Hydre.DataProfessions"

local Prof = {}
Hydre.Professions = Prof

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

---------------------------------------------------------------------------
-- Lecture
---------------------------------------------------------------------------
-- Client moderne : rend la liste lue, ou nil si cette façon n'existe pas.
local function readModern()
	local GetProfessions, GetProfessionInfo = _G.GetProfessions, _G.GetProfessionInfo
	if not (GetProfessions and GetProfessionInfo) then return nil end
	local ok, p1, p2, arch, fish, cook = pcall(GetProfessions)
	if not ok then return nil end
	-- aucun métier rendu : sur certains clients la fonction existe mais reste vide, la liste classique est essayée
	-- (« empty » : sans liste classique, cette liste vide est la bonne, 0.7.118)
	if not (safe(p1) or safe(p2) or safe(arch) or safe(fish) or safe(cook)) then return nil, false, true end
	local list = {}
	local slots = { { p1, true }, { p2, true }, { arch, false }, { fish, false }, { cook, false } }
	for _, s in ipairs(slots) do
		local index = safe(s[1])
		if index then
			local okInfo, rawName, icon, rank, max, _, _, skillLine = pcall(GetProfessionInfo, index)
			local name = okInfo and safe(rawName) or nil
			if name then
				list[name] = { rank = safe(rank) or 0, max = safe(max) or 0, primary = s[2], icon = safe(icon),
					skillLine = safe(skillLine) }
			end
		end
	end
	return list, false
end

-- Titres des sections de la liste des compétences (textes du jeu, sinon les mots français et anglais connus).
local function sectionKind(name)
	if name == _G.TRADE_SKILLS or name == "Métiers" or name == "Professions" then return true end
	if name == _G.SECONDARY_SKILLS or name == "Compétences secondaires" or name == "Secondary Skills" then return false end
	return nil
end

-- Client classique : rend la liste lue et les sections repliées (leurs métiers n'ont pas pu être lus) :
-- folded = { [true] = principaux repliés, [false] = secondaires repliés }, ou false.
local function readClassic()
	local GetNumSkillLines, GetSkillLineInfo = _G.GetNumSkillLines, _G.GetSkillLineInfo
	if not (GetNumSkillLines and GetSkillLineInfo) then return nil end
	local list = {}
	local partial = false ---@type table|false
	local kind = nil -- nil : hors des sections métiers ; true : principaux ; false : secondaires
	for i = 1, safe(GetNumSkillLines()) or 0 do
		local ok, rawName, isHeader, isExpanded, rank, _, _, max = pcall(GetSkillLineInfo, i)
		local name = ok and safe(rawName) or nil
		if name then
			if isHeader then
				kind = sectionKind(name)
				if kind ~= nil and isExpanded == false then
					partial = partial or {}
					partial[kind] = true
				end
			elseif kind ~= nil then
				list[name] = { rank = safe(rank) or 0, max = safe(max) or 0, primary = kind }
			end
		end
	end
	return list, partial
end

-- trusted : la lecture fait suite à un changement des compétences (SKILL_LINES_CHANGED), longtemps après la connexion :
-- une liste vide est alors vraie (dernier métier oublié) et remplace l'ancien relevé.
local readyAt
function Prof:Scan(trusted)
	local c = Data:Current()
	if not c then return end
	local list, partial, empty = readModern() ---@type table|nil, table|false|nil, boolean|nil
	if not list then list, partial = readClassic() end
	if not list and empty then list, partial = {}, false end -- lecture moderne vide, pas de liste classique
	if not list then return end
	local old = c.professions or {}
	-- lecture vide alors qu'on connaît des métiers : le jeu n'a pas encore ses données, on garde l'ancien relevé
	if next(list) == nil and next(old) ~= nil and not (trusted and readyAt and time() - readyAt > 10) then return end
	-- lecture partielle : les métiers des sections repliées sont gardés (au lieu de disparaître de la fiche) ; un
	-- métier d'une section dépliée qui n'y est plus a été oublié (0.7.118 : avant, il revenait)
	if partial then
		for name, p in pairs(old) do
			if list[name] == nil and partial[p.primary and true or false] then list[name] = p end
		end
	end
	c.professions = list
	c.professionsAt = time()
	Hydre:Fire("HYDRE_DATA_CHANGED", Data.key, "professions")
end

local queued, trustedNext = false, false
local function request(trusted)
	if trusted == true then trustedNext = true end
	if queued then return end
	queued = true
	Hydre:After(0.5, function()
		queued = false
		local t = trustedNext
		trustedNext = false
		Prof:Scan(t)
	end)
end

---------------------------------------------------------------------------
-- Évènements
---------------------------------------------------------------------------
local function on(event, fn)
	local util = _G.C_EventUtils
	if util and util.IsEventValid and not util.IsEventValid(event) then return end
	local ok, err = pcall(Hydre.On, Hydre, event, OWNER, fn)
	if not ok and Hydre.db and Hydre.db.dev then Hydre:Print(tostring(err)) end
end

Hydre:On("HYDRE_READY", OWNER, function()
	readyAt = time()
	request()
	Hydre:After(3, request) -- au tout début, la liste n'est pas toujours prête
	on("SKILL_LINES_CHANGED", function() request(true) end) -- métier appris, oublié, niveau gagné
	on("TRADE_SKILL_LIST_UPDATE", request)   -- fenêtre d'un métier ouverte
end)

---------------------------------------------------------------------------
-- Résumé pour /hydre donnees : « Couture 120 / 150, Cuisine 75 / 75 » (principaux d'abord)
---------------------------------------------------------------------------
function Prof:SummaryText(c)
	local list = c and c.professions
	if not (list and next(list)) then return nil end
	local names = {}
	for name in pairs(list) do names[#names + 1] = name end
	table.sort(names, function(a, b)
		local pa, pb = list[a].primary and 0 or 1, list[b].primary and 0 or 1
		if pa ~= pb then return pa < pb end
		return a < b
	end)
	local parts = {}
	for _, name in ipairs(names) do
		parts[#parts + 1] = L.PROF_LEVEL:format(name, list[name].rank or 0, list[name].max or 0)
	end
	return table.concat(parts, ", ")
end
