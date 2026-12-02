-- Lit la sauvegarde d'Hydre (HydreDB.shots, série de /hydre captures) et écrit une ligne par capture :
-- clé, heure, gauche, haut, droite, bas, hauteur de l'écran (séparés par des tabulations). Lancé par
-- tools/export_shots.py (LuaJIT).
local saved = arg[1]
assert(saved, "usage : luajit export_shots.lua <Hydre.lua sauvegardé>")
assert(loadfile(saved))()
local shots = _G.HydreDB and _G.HydreDB.shots or {}
for _, s in ipairs(shots) do
	local r = s.rect or {}
	print(table.concat({ s.key or "?", s.at or 0, r.left or 0, r.top or 0, r.right or 0, r.bottom or 0, r.height or 0 }, "\t"))
end
