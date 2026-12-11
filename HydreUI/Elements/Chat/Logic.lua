-- HydreUI · Discussion : calculs sans interface (historique gardé), testés hors du jeu (tools/tests/run_ui.lua).
local UI = _G.HydreUI

local CL = {}
UI.ChatLogic = CL

-- Ajoute une ligne à l'historique d'une fenêtre ; au-delà de max, les plus vieilles partent (et un trait daté
-- resté seul en tête aussi).
function CL.Push(buf, entry, max)
	buf[#buf + 1] = entry
	while #buf > max or (#buf > 0 and buf[1].sep) do
		table.remove(buf, 1)
	end
	return buf
end

-- Raccourcit un historique au nombre de lignes voulu (réglage baissé).
function CL.Trim(buf, max)
	while #buf > max or (#buf > 0 and buf[1].sep) do
		table.remove(buf, 1)
	end
	return buf
end

-- Texte sans ses couleurs (repris en gris) ; les liens (objets, joueurs...) restent cliquables.
function CL.Plain(text)
	if type(text) ~= "string" then return text end
	return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Trait daté : « repris · /reload à 21:04 », ou la date en plus si ce n'était pas aujourd'hui.
function CL.Label(saved, now, reload, date)
	date = date or _G.date
	local L = UI.L
	if type(saved) ~= "number" then return reload and L.CH_HIST_RELOAD_NOW or L.CH_HIST_LOGIN_NOW end
	local when = date("%H:%M", saved)
	if date("%d/%m/%Y", saved) ~= date("%d/%m/%Y", now or saved) then
		when = date("%d/%m", saved) .. " " .. when
	end
	return (reload and L.CH_HIST_RELOAD or L.CH_HIST_LOGIN):format(when)
end

-- Lignes à reprendre : celles d'avant, sans les murmures si on n'en veut pas.
function CL.ToRestore(buf, whispers)
	local out = {}
	for _, e in ipairs(buf or {}) do
		if e.sep or (e.t and (whispers or not e.w)) then out[#out + 1] = e end
	end
	while #out > 0 and out[#out].sep do out[#out] = nil end -- un trait sans rien dessous : inutile
	return out
end

-- Historique d'avant + trait daté + lignes arrivées depuis le chargement, dans l'ordre.
function CL.Merge(old, label, new, max)
	local out = {}
	for _, e in ipairs(old or {}) do out[#out + 1] = e end
	if #out > 0 then out[#out + 1] = { sep = label } end
	for _, e in ipairs(new or {}) do out[#out + 1] = e end
	return CL.Trim(out, max)
end
