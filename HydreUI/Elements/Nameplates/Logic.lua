-- HydreUI · Plaques de nom : calculs sans cadre (testés hors du jeu, tools/tests/run_ui.lua) : couleur d'une plaque,
-- couleur de la menace, avancement d'une quête lu dans l'infobulle du monstre, niveau.
local UI = _G.HydreUI

local NL = {}
UI.NameplatesLogic = NL

-- Couleur de la barre de vie (nom de la palette ou de classe) : monstre de ta quête » couleur de quête (gris s'il est
-- pris par un autre : il ne compterait pas pour toi) ; joueur » couleur de classe ; pris par un autre » gris ; sinon
-- selon son attitude : hostile rouge adouci, neutre or, amical vert.
function NL.Color(isPlayer, classFile, reaction, tapped, quest, questColor)
	if quest then return tapped and "text3" or (questColor or "daily") end
	if isPlayer and classFile and UI.Theme.classColors[classFile] then return classFile end
	if tapped then return "text3" end
	if type(reaction) ~= "number" then return "loss" end
	if reaction <= 3 then return "loss" end
	if reaction == 4 then return "gold" end
	return "gain"
end

-- Couleur du liseré selon la menace (UnitThreatSituation : 0 à 3), comme ton portrait : or (tu vas la prendre), orange
-- (tu l'as, de justesse), rouge (il te tape) ; nil : calme. Tank : à l'envers, orange quand tu vas la perdre (2),
-- rouge quand il tape un autre (0 ou 1, en combat).
function NL.Threat(status, tank, inCombat)
	if type(status) ~= "number" then return nil end
	if tank then
		if status == 2 then return "threat" end
		if status <= 1 and inCombat then return "loss" end
		return nil
	end
	if status == 1 then return "gold" end
	if status == 2 then return "threat" end
	if status == 3 then return "loss" end
	return nil
end

-- Niveau écrit sur la plaque : « 58 » ; inconnu (crâne, -1) » « ?? ».
function NL.Level(level)
	if type(level) ~= "number" then return nil end
	return level > 0 and tostring(level) or "??"
end

-- Fonction d'un PNJ (« Maître des écuries ») : la deuxième ligne de son infobulle, sauf si c'est celle du niveau
-- (chiffres ou « ?? ») ; nil : pas de fonction.
function NL.Title(lines)
	local second = type(lines) == "table" and lines[2]
	local s = type(second) == "table" and second.leftText
	if type(s) ~= "string" or s == "" or s:find("%d") or s:find("??", 1, true) then return nil end
	return s
end

-- Monstre de quête : lignes de l'infobulle du jeu (C_TooltipInfo.GetUnit(...).lines : { type, leftText, completed }).
-- objType, playerType : types de ligne « objectif » et « nom d'un joueur » (en groupe, les objectifs sont rangés sous
-- le nom de chaque joueur : seuls ceux d'avant le premier nom, ou sous le tien, comptent). me : ton nom.
-- Rend false (rien à faire ici), ou true et l'avancement comme le journal (« 3/8 », « 45 % » ou « »).
function NL.Quest(lines, objType, playerType, me)
	if type(lines) ~= "table" or objType == nil then return false end
	local mine = true
	for _, line in ipairs(lines) do
		if playerType ~= nil and line.type == playerType then
			local who = line.leftText
			mine = type(who) == "string" and type(me) == "string" and who:find(me, 1, true) ~= nil
		elseif mine and line.type == objType and not line.completed and type(line.leftText) == "string" then
			local text = line.leftText
			local done, total = text:match("(%d+)%s*/%s*(%d+)")
			done, total = tonumber(done), tonumber(total)
			if done and total then
				if done < total then return true, done .. "/" .. total end
			else
				local pct = tonumber(text:match("(%d+)%s*%%"))
				if pct then
					if pct < 100 then return true, pct .. " %" end
				else
					return true, ""
				end
			end
		end
	end
	return false
end
