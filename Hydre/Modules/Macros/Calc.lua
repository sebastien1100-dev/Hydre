-- Hydre, module Macros : calculs sans interface (testés hors du jeu, tools/tests/run.lua). Texte d'une macro
-- « sort + cibles » (docs/maquette-macros.png) : la première cible valable dans l'ordre choisi.
local Hydre = _G.Hydre

Hydre.Macros = Hydre.Macros or {}
local M = {}
Hydre.Macros.Calc = M

M.NAME_MAX = 16  -- longueur d'un nom de macro dans le jeu
M.BODY_MAX = 255 -- longueur du texte d'une macro
M.CHAR_MAX = 18  -- macros par perso

-- Cibles proposées, dans l'ordre par défaut.
M.TARGETS = { "mouseover", "target", "focus", "player" }

-- Condition d'une cible selon le sort : kind = "help" (sort d'ami), "harm" (sort d'ennemi), autre (les deux, ou ni
-- l'un ni l'autre). Un sort d'ennemi ne vise jamais soi-même (nil).
local COND = {
	help = { mouseover = "@mouseover,help,nodead", target = "help,nodead", focus = "@focus,help,nodead", player = "@player" },
	harm = { mouseover = "@mouseover,harm,nodead", target = "harm,nodead", focus = "@focus,harm,nodead" },
	any = { mouseover = "@mouseover,exists,nodead", target = "exists,nodead", focus = "@focus,exists,nodead",
		player = "@player" },
}

-- Genre du sort depuis ce que dit le jeu (aide, attaque).
function M:Kind(helpful, harmful)
	if helpful and not harmful then return "help" end
	if harmful and not helpful then return "harm" end
	return "any"
end

-- Cibles retenues pour ce genre de sort, dans l'ordre (targets : liste de clés).
function M:Usable(targets, kind)
	local cond = COND[kind] or COND.any
	local out = {}
	for _, t in ipairs(targets or {}) do
		if cond[t] then out[#out + 1] = t end
	end
	return out
end

-- Texte de la macro : « #showtooltip » puis « /cast [cond1][cond2] Sort ». Sans cible : « /cast Sort » (le jeu prend
-- toujours le meilleur rang quand le nom est donné sans rang).
-- opts (sort d'ennemi seulement, 0.7.85) : { start = « /startattack » (attaque auto), pet = « /petattack » (le
-- familier attaque) }, sur les mêmes cibles que le sort, avant lui.
-- seq (plusieurs sorts lancés d'un seul appui, 0.7.86) : { { name, kind } } dans l'ordre, sort principal compris ;
-- l'icône est celle du sort principal (« #showtooltip Sort ») ; un sort du même genre (ami ou ennemi) que le principal
-- vise les mêmes cibles, les autres partent sans condition (« /cast Sort »).
function M:Body(spell, targets, kind, opts, seq)
	local cond = COND[kind] or COND.any
	local parts = {}
	for _, t in ipairs(self:Usable(targets, kind)) do parts[#parts + 1] = "[" .. cond[t] .. "]" end
	local where = #parts > 0 and (table.concat(parts) .. " ") or ""
	local multi = type(seq) == "table" and #seq > 1
	local lines = { multi and ("#showtooltip " .. spell) or "#showtooltip" }
	if kind == "harm" and opts then
		if opts.start then lines[#lines + 1] = ("/startattack " .. where):gsub("%s+$", "") end
		if opts.pet then lines[#lines + 1] = ("/petattack " .. where):gsub("%s+$", "") end
	end
	if not multi then seq = { { name = spell, kind = kind } } end
	for _, s in ipairs(seq) do
		local same = s.name == spell or M:SameTargets(s.kind, kind)
		lines[#lines + 1] = "/cast " .. (same and where or "") .. s.name
	end
	return table.concat(lines, "\n")
end

-- Un sort ajouté vise-t-il les mêmes cibles que le principal (même genre, ami ou ennemi) ?
function M:SameTargets(kind, mainKind)
	return kind == mainKind and kind ~= "any"
end

-- « [c1][c2] Sort » : conditions et sort, ou nil.
local function splitCast(rest)
	local conds, spell = {}, rest
	while true do
		local c, after = spell:match("^%[([^%]]*)%](.*)$")
		if not c then break end
		conds[#conds + 1] = c
		spell = after
	end
	spell = spell:gsub("^%s+", "")
	if spell == "" or spell:find("[%[%];]") then return nil end
	return conds, spell
end

-- Cibles et genre depuis les conditions écrites par M:Body, ou nil.
local function readConds(conds)
	for _, kind in ipairs({ "help", "harm", "any" }) do
		local back = {}
		for t, c in pairs(COND[kind]) do back[c] = t end
		local targets, ok = {}, true
		for _, c in ipairs(conds) do
			if back[c] then targets[#targets + 1] = back[c] else ok = false end
		end
		if ok and (#conds > 0 or kind == "any") then return targets, kind end
	end
	return nil
end

-- Classes qui gagnent à lancer l'attaque auto ou le familier avec un sort d'ennemi.
M.START_CLASSES = { WARRIOR = true, ROGUE = true, PALADIN = true, SHAMAN = true, DRUID = true, HUNTER = true }
M.PET_CLASSES = { HUNTER = true, WARLOCK = true }

-- Relit une macro écrite par M:Body : rend le sort, les cibles et le genre, ou nil si elle n'a pas cette forme
-- (0.7.82 : reprendre les macros créées par Hydre que sa liste a perdues). Plusieurs sorts (0.7.86) : rend aussi seq,
-- les noms des sorts dans l'ordre, sort principal compris.
function M:Parse(body)
	if type(body) ~= "string" then return nil end
	-- tolérant (0.7.83) : retours chariot, espaces et lignes vides en fin, espaces en fin de ligne
	body = body:gsub("\r", ""):gsub("[ \t]+\n", "\n"):gsub("%s+$", "")
	local opts = {}
	body = body:gsub("\n/startattack[^\n]*", function() opts.start = true return "" end)
	body = body:gsub("\n/petattack[^\n]*", function() opts.pet = true return "" end)
	local tip, rest = body:match("^#showtooltip ?([^\n]*)\n(.+)$")
	if not tip then return nil end
	local casts = {}
	for line in (rest .. "\n"):gmatch("([^\n]*)\n") do
		local c = line:match("^/cast (.+)$")
		if not c then return nil end
		local conds, spell = splitCast(c)
		if not conds then return nil end
		casts[#casts + 1] = { conds = conds, spell = spell }
	end
	if #casts == 1 then
		if tip ~= "" and tip ~= casts[1].spell then return nil end
		local targets, kind = readConds(casts[1].conds)
		if not targets then return nil end
		return casts[1].spell, targets, kind, opts
	end
	-- plusieurs sorts (0.7.86) : le principal est nommé par « #showtooltip » ; les autres ont ses conditions ou aucune
	local main
	for _, c in ipairs(casts) do
		if c.spell == tip then main = c end
	end
	if not main then return nil end
	local key = table.concat(main.conds, "|")
	local seq = {}
	for _, c in ipairs(casts) do
		if c ~= main and #c.conds > 0 and table.concat(c.conds, "|") ~= key then return nil end
		seq[#seq + 1] = c.spell
	end
	local targets, kind = readConds(main.conds)
	if not targets then return nil end
	return main.spell, targets, kind, opts, seq
end

-- Nom coupé à NAME_MAX octets, jamais au milieu d'une lettre accentuée.
function M:FitName(name)
	if type(name) ~= "string" then return "" end
	name = name:gsub("^%s+", ""):gsub("%s+$", "")
	if #name <= self.NAME_MAX then return name end
	local cut = self.NAME_MAX
	while cut > 0 and name:byte(cut + 1) and name:byte(cut + 1) >= 0x80 and name:byte(cut + 1) < 0xC0 do cut = cut - 1 end
	return (name:sub(1, cut):gsub("%s+$", ""))
end

-- Nom proposé : le sort et la première cible (« Soins rapides survol »), coupé.
function M:DefaultName(spell, targets, words)
	local first = targets and targets[1]
	local w = first and words and words[first]
	return self:FitName(w and (spell .. " " .. w) or spell)
end

-- « survol » cible » soi » (words : [clé] = mot court).
function M:Summary(targets, words, sep)
	local out = {}
	for _, t in ipairs(targets or {}) do out[#out + 1] = words and words[t] or t end
	return table.concat(out, sep or " » ")
end

-- Déplace la cible i d'un cran (dir = -1 : plus haut, 1 : plus bas) ; rend la nouvelle liste.
function M:Move(list, i, dir)
	local out = {}
	for k, v in ipairs(list) do out[k] = v end
	local j = i + dir
	if j < 1 or j > #out then return out end
	out[i], out[j] = out[j], out[i]
	return out
end
