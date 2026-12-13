-- HydreUI · Fenêtre de butin : calculs (testés hors du jeu, tools/tests/run_ui.lua).
local UI = _G.HydreUI

local LW = {}
UI.LootWindowLogic = LW

-- Argent du butin : le jeu le donne en texte (« 2 Or\n37 Argent\n14 Cuivre », une ligne par pièce, d'après
-- GOLD_AMOUNT, SILVER_AMOUNT, COPPER_AMOUNT) » cuivre, ou nil si le texte ne se lit pas
function LW.ParseMoney(text, goldFmt, silverFmt, copperFmt)
	if type(text) ~= "string" or text == "" then return nil end
	local total, found = 0, false
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		line = line:gsub("^%s+", ""):gsub("%s+$", "")
		for _, f in ipairs({ { goldFmt, 10000 }, { silverFmt, 100 }, { copperFmt, 1 } }) do
			local fmt = f[1]
			if type(fmt) == "string" and fmt:find("%%d") then
				local pat = "^" .. fmt:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%d", "(%%d+)") .. "$"
				local n = line:match(pat)
				if n then
					total = total + tonumber(n) * f[2]
					found = true
					break
				end
			end
		end
	end
	return found and total or nil
end

-- Ordre des cases : celui du jeu ; objets gris (qualité 0) en dernier si greyLast
-- slots : { { slot = n°, quality = q }, ... } » nouvelle liste
function LW.Order(slots, greyLast)
	local out = {}
	for i, s in ipairs(slots) do out[i] = s end
	if greyLast then
		table.sort(out, function(a, b)
			local ga, gb = a.quality == 0, b.quality == 0
			if ga ~= gb then return gb end
			return a.slot < b.slot
		end)
	end
	return out
end

-- Taille de la grille : n cases, per par ligne » colonnes, lignes
function LW.Grid(n, per)
	if n <= 0 then return 0, 0 end
	return math.min(n, per), math.ceil(n / per)
end
