-- HydreUI · Carte du monde : calculs (testés hors du jeu, tools/tests/run_ui.lua).
local UI = _G.HydreUI

local WM = {}
UI.WorldMapLogic = WM

-- Coordonnées 0..1 » « 42.6 · 65.3 » ; rien si hors de la carte (le jeu rend 0, 0 dans une instance).
function WM.Coords(x, y)
	if type(x) ~= "number" or type(y) ~= "number" then return nil end
	if x <= 0 and y <= 0 then return nil end
	if x < 0 or y < 0 or x > 1 or y > 1 then return nil end
	return ("%.1f · %.1f"):format(x * 100, y * 100)
end

-- Chemin d'une carte : ses cartes parentes, de la plus large à la plus proche (sans elle-même).
-- getInfo(n°) » { name, parentMapID } (C_Map.GetMapInfo) ; 8 niveaux au plus, s'arrête sur une boucle.
function WM.Chain(getInfo, mapID)
	local out, seen = {}, {}
	local info = mapID and getInfo(mapID)
	local id = info and info.parentMapID
	while type(id) == "number" and id > 0 and not seen[id] and #out < 8 do
		seen[id] = true
		local p = getInfo(id)
		if not p then break end
		if p.name and p.name ~= "" then table.insert(out, 1, { id = id, name = p.name }) end
		id = p.parentMapID
	end
	return out
end

-- Transparence vers laquelle aller : `fade` en mouvement (souris hors de la carte), sinon 1 ; pas de pas vers elle.
function WM.Step(cur, target, dt, speed)
	local d = target - cur
	local s = (speed or 4) * dt
	if math.abs(d) <= s then return target end
	return cur + (d > 0 and s or -s)
end
