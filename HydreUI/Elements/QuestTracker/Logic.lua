-- HydreUI · Suivi des quêtes : calculs sans interface (avancée en début de ligne, couleurs, rangement par zone),
-- testés hors du jeu (tools/tests/run_ui.lua).
local UI = _G.HydreUI

local QL = {}
UI.QuestLogic = QL

-- « Glande à venin : 0/12 » » « 0/12 Glande à venin » ; « Malandrin : 0/10 personnages tués » » « 0/10 Malandrin »
-- (kills : « personnages tués » tel que le jeu l'écrit, retiré où qu'il soit) ; une autre précision reste entre
-- parenthèses. Un texte sans « nom : n/m » est rendu tel quel.
function QL.CountFirst(s, kills)
	if type(s) ~= "string" then return s end
	if kills and kills ~= "" then
		local first, last = s:lower():find(kills:lower(), 1, true)
		if first then
			s = s:sub(1, first - 1) .. s:sub(last + 1)
			s = s:gsub("%(%s*%)", ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+:", " :")
		end
	end
	local name, count, rest = s:match("^(.-)%s*:%s*(%d+%s*/%s*%d+)%s*(.-)$")
	if not name or name == "" then return s end
	count = count:gsub("%s", "")
	if rest ~= "" and not rest:match("^%(.*%)$") then rest = "(" .. rest .. ")" end
	return count .. " " .. name .. (rest ~= "" and (" " .. rest) or "")
end

-- Distance arrondie, d'après le carré que donne le jeu (C_QuestLog.GetDistanceSqToQuest) ; nil : rien à montrer
-- (inconnue, nulle, ou sur un autre continent).
function QL.Distance(sq, onContinent)
	if type(sq) ~= "number" or sq <= 0 or onContinent == false then return nil end
	return math.floor(math.sqrt(sq) + 0.5)
end

-- Couleur (nom de la palette) d'un objectif : fait » vert ; sinon rouge (rien), orange (moins de la moitié),
-- jaune (la moitié ou plus), vert (tout).
function QL.Progress(have, need, done)
	if done then return "gain" end
	if not (have and need) or need <= 0 then return "text" end
	local r = have / need
	if r <= 0 then return "loss" end
	if r < 0.5 then return "threat" end
	if r < 1 then return "gold" end
	return "gain"
end

-- Couleur de difficulté d'une quête (adoucie), comme le jeu : 5 niveaux de plus que toi ou plus » rouge, 3 ou 4 »
-- orange, de -2 à +2 » jaune, jusqu'à la limite des quêtes grises (green : écart du jeu) » vert, au-delà » gris.
function QL.Difficulty(level, player, green)
	if not (level and player) or level <= 0 then return "text" end
	local d = level - player
	if d >= 5 then return "loss" end
	if d >= 3 then return "threat" end
	if d >= -2 then return "gold" end
	if -d <= (green or 8) then return "gain" end
	return "text3"
end

-- Range les quêtes suivies par zone. entries : le journal dans l'ordre, { header = nom } ou
-- { id, complete, ... } (seulement les suivies) ; here : nom de la zone où tu es.
-- Rend { { zone, here, quests = { ... } } } : ta zone en premier, puis l'ordre du journal ; dans une zone, les quêtes
-- à rendre d'abord (si completeFirst), puis l'ordre du journal. Une quête sans titre de zone : zone nil.
function QL.Arrange(entries, here, completeFirst)
	local zones, byName = {}, {}
	local header
	for i, e in ipairs(entries) do
		if e.header then
			header = e.header
		else
			local zone = byName[header or ""]
			if not zone then
				zone = { zone = header, here = header ~= nil and header == here, quests = {} }
				byName[header or ""] = zone
				zones[#zones + 1] = zone
			end
			e.order = i
			zone.quests[#zone.quests + 1] = e
		end
	end
	for i, zone in ipairs(zones) do
		if zone.here and i > 1 then
			table.remove(zones, i)
			table.insert(zones, 1, zone)
			break
		end
	end
	for _, zone in ipairs(zones) do
		table.sort(zone.quests, function(a, b)
			if completeFirst and (a.complete and true or false) ~= (b.complete and true or false) then
				return a.complete and true or false
			end
			return a.order < b.order
		end)
	end
	return zones
end
