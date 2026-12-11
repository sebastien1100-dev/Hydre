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

-- Mots surveillés (étape 5) : « Mortemines, LFG tank , » » { "mortemines", "lfg tank" } (sans majuscules, sans vide)
function CL.Words(text)
	local out = {}
	if type(text) ~= "string" then return out end
	for part in text:gmatch("[^,]+") do
		part = part:gsub("^%s+", ""):gsub("%s+$", ""):lower()
		if part ~= "" then out[#out + 1] = part end
	end
	return out
end

-- Morceaux à ne jamais toucher : liens, textures, couleurs déjà posées
local SKIP = { "|H.-|h.-|h", "|T.-|t", "|A.-|a", "|K.-|k" }
local function skipped(msg)
	local r = {}
	local i = 1
	while true do
		local s = msg:find("|c%x%x%x%x%x%x%x%x", i)
		if not s then break end
		local e = msg:find("|r", s, true)
		e = e and e + 1 or #msg
		r[#r + 1] = { s, e }
		i = e + 1
	end
	for _, pat in ipairs(SKIP) do
		i = 1
		while true do
			local s, e = msg:find(pat, i)
			if not s then break end
			r[#r + 1] = { s, e }
			i = e + 1
		end
	end
	return r
end

local function overlaps(list, s, e)
	for _, r in ipairs(list) do
		if s <= r[2] and e >= r[1] then return true end
	end
	return false
end

local function boundary(c) return c == "" or not c:find("[%w\128-\255]") end

-- Mots trouvés (mots entiers, sans majuscules) mis à la couleur donnée ; rend le texte changé, ou nil si aucun.
function CL.Highlight(msg, words, hex)
	if type(msg) ~= "string" or not words or #words == 0 then return nil end
	local lower = msg:lower()
	local skip, marks = skipped(msg), {}
	local sorted = {}
	for _, w in ipairs(words) do sorted[#sorted + 1] = w end
	table.sort(sorted, function(a, b) return #a > #b end)
	for _, w in ipairs(sorted) do
		local from = 1
		while true do
			local s, e = lower:find(w, from, true)
			if not s then break end
			if boundary(lower:sub(s - 1, s - 1)) and boundary(lower:sub(e + 1, e + 1))
				and not overlaps(skip, s, e) and not overlaps(marks, s, e) then
				marks[#marks + 1] = { s, e }
			end
			from = e + 1
		end
	end
	if #marks == 0 then return nil end
	table.sort(marks, function(a, b) return a[1] < b[1] end)
	local out, pos = {}, 1
	for _, m in ipairs(marks) do
		out[#out + 1] = msg:sub(pos, m[1] - 1)
		out[#out + 1] = "|cff" .. hex .. msg:sub(m[1], m[2]) .. "|r"
		pos = m[2] + 1
	end
	out[#out + 1] = msg:sub(pos)
	return table.concat(out)
end

-- Spam masqué (étape 6) : même joueur, même message (sans majuscules ni espaces en trop) revu avant la fin du délai
-- » masqué. Le jeu passe chaque message une fois par fenêtre : son n° de ligne (lineID) garde la même décision.
function CL.SpamKey(author, msg)
	if type(author) ~= "string" or type(msg) ~= "string" then return nil end
	local text = msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
	return author .. "\1" .. text
end

function CL.IsSpam(state, key, lineID, now, window)
	if not key then return false end
	state.lines = state.lines or {}
	state.seen = state.seen or {}
	if lineID ~= nil and state.lines[lineID] ~= nil then return state.lines[lineID] end
	local last = state.seen[key]
	local hide = last ~= nil and now - last < window
	if not hide then state.seen[key] = now end
	if lineID ~= nil then
		state.lines[lineID] = hide
		state.count = (state.count or 0) + 1
		if state.count > 1000 then -- ménage : vieux n° de ligne et messages plus vus depuis le délai
			state.lines, state.count = {}, 0
			for k, t in pairs(state.seen) do
				if now - t >= window then state.seen[k] = nil end
			end
		end
	end
	return hide
end
