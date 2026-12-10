-- HydreUI · Buffs et débuffs : calculs (testés hors du jeu, tools/tests/run_ui.lua). Mêmes règles pour la courbe
-- donnée au jeu (vrais effets, en combat aussi) et pour le mode test (faux effets, tenus par HydreUI).
local UI = _G.HydreUI

local A = {}
UI.AurasLogic = A

-- Ce que montre la durée, rem secondes avant la fin : under (0 : toujours montrée), flash (0 : pas de clignotement),
-- step (durée d'un allumé ou d'un éteint). « on » / « off » : clignote, allumée / éteinte ; « normal » ;
-- nil : cachée (au-dessus du seuil, et jamais pendant le clignotement).
function A.Look(rem, under, flash, step)
	if flash > 0 and rem < flash then
		return math.floor(rem / step) % 2 == 0 and "on" or "off"
	end
	if under > 0 and rem >= under then return nil end
	return "normal"
end

-- Points de la courbe en escalier (à partir de x, cette valeur) : { x, look }, look comme A.Look.
function A.CurvePoints(under, flash, step)
	local points, x, on = {}, 0, true
	if flash > 0 then
		while x < flash - 0.001 do
			points[#points + 1] = { x, on and "on" or "off" }
			on = not on
			x = x + step
		end
	end
	if under > 0 and under <= x then
		points[#points + 1] = { x, nil }
	else
		points[#points + 1] = { x, "normal" }
		if under > 0 then points[#points + 1] = { under, nil } end
	end
	return points
end

-- Durée écrite : « 2 h », « 25 m », « 42 », arrondie au-dessus. Mode test ; mêmes formats donnés au jeu pour les
-- vrais effets (Auras.lua).
A.MIN_FORMAT, A.HOUR_FORMAT = "%d m", "%d h"
-- serrées, sans espace (effets de la cible, petites icônes : « 25m » tient comme « 42 »)
A.MIN_SHORT, A.HOUR_SHORT = "%dm", "%dh"
function A.Format(rem, short)
	if rem >= 3600 then return (short and A.HOUR_SHORT or A.HOUR_FORMAT):format(math.ceil(rem / 3600)) end
	if rem >= 60 then return (short and A.MIN_SHORT or A.MIN_FORMAT):format(math.ceil(rem / 60)) end
	return ("%d"):format(math.ceil(rem))
end

-- Icônes par ligne : line (longueur d'une ligne, en points), size (icône), gap (écart)
function A.PerLine(line, size, gap)
	return math.max(1, math.floor((line + gap) / (size + gap)))
end

-- Taille de la durée écrite sur une icône : celle choisie, plafonnée pour que trois signes (« 24m ») tiennent dans
-- l'icône, contour compris ; 8 au moins
function A.InsideSize(chosen, icon)
	return math.max(8, math.min(chosen, math.floor((icon - 4) / 1.75)))
end

-- Place de l'icône n° i (1 et suivantes) depuis le coin fixe : colonne, ligne (0 et suivantes)
function A.Cell(i, per)
	return (i - 1) % per, math.floor((i - 1) / per)
end

-- Coin haut droit d'un cadre de largeur w (hauteur h) placé par son point point en x (y) : même repère
function A.CornerX(point, x, w)
	if point:find("LEFT") then return x + w end
	if point:find("RIGHT") then return x end
	return x + w / 2
end

function A.CornerY(point, y, h)
	if point:find("TOP") then return y end
	if point:find("BOTTOM") then return y + h end
	return y + h / 2
end
