-- HydreUI · Durabilité : calculs (testés hors du jeu, tools/tests/run_ui.lua).
local UI = _G.HydreUI

local DL = {}
UI.DurabilityLogic = DL

-- Pièces de la silhouette et leurs emplacements d'équipement (n° du jeu) ; dans l'ordre de l'infobulle
DL.PARTS = {
	{ key = "head", slot = 1 }, { key = "shoulder", slot = 3 }, { key = "chest", slot = 5 },
	{ key = "wrist", slot = 9 }, { key = "hands", slot = 10 }, { key = "waist", slot = 6 },
	{ key = "legs", slot = 7 }, { key = "feet", slot = 8 }, { key = "main", slot = 16 },
	{ key = "off", slot = 17 }, { key = "ranged", slot = 18 },
}

-- État d'une pièce : nil (rien de porté ou sans durabilité), "ok", "worn" (au seuil ou en dessous), "broken" (0)
function DL.State(cur, max, threshold)
	if type(cur) ~= "number" or type(max) ~= "number" or max <= 0 then return nil end
	if cur <= 0 then return "broken" end
	if cur / max * 100 <= threshold then return "worn" end
	return "ok"
end

-- read(slot) » cur, max ; threshold : % (25 = abîmée à 25 % ou moins)
-- » { parts = { [clé] = état }, list = { { key, slot, pct, state } } (de la pire à la meilleure), worst = % ou nil,
--     average = % ou nil (somme des points sur somme des maximums), alert = au moins une pièce abîmée ou cassée }
function DL.Compute(read, threshold)
	local out = { parts = {}, list = {}, alert = false }
	local sumCur, sumMax = 0, 0
	for _, p in ipairs(DL.PARTS) do
		local cur, max = read(p.slot)
		local st = DL.State(cur, max, threshold)
		if st then
			out.parts[p.key] = st
			local pct = math.floor(cur / max * 100)
			out.list[#out.list + 1] = { key = p.key, slot = p.slot, pct = pct, state = st }
			sumCur, sumMax = sumCur + cur, sumMax + max
			if st ~= "ok" then out.alert = true end
			if not out.worst or pct < out.worst then out.worst = pct end
		end
	end
	table.sort(out.list, function(a, b)
		if a.pct ~= b.pct then return a.pct < b.pct end
		return a.slot < b.slot
	end)
	if sumMax > 0 then out.average = math.floor(sumCur / sumMax * 100) end
	return out
end
