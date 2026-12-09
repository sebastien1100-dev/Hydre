-- Hydre, module Macros (0.7.81, maquette validée : docs/maquette-macros.png ; idée 19, choix du joueur 07/12/2026).
-- Rubrique « Macros » dans la section Interface. Macros du perso (18 au plus), créées par « sort + cibles » : un sort
-- du grimoire à gauche, les cibles dans l'ordre au milieu (survol, cible, focus, soi-même ; ami ou ennemi selon le
-- sort), aperçu, nom, « Créer la macro » (icône du sort ; jamais en combat). À droite, les macros créées par Hydre :
-- modifier, supprimer. Le joueur les pose lui-même sur ses barres. Ne dépend que du noyau.
-- Plusieurs sorts d'un seul appui (0.7.86, docs/maquette-macros-plusieurs.png) : Maj + clic (ou « + ajouter un sort »)
-- ajoute un sort à la macro, avant le sort principal ; ordre changé par ^ / v.
-- Améliorer (0.7.87, docs/maquette-macros-ameliorer.png) : à droite, les autres macros du perso ; « améliorer » ouvre
-- au milieu le texte actuel, les propositions et le texte après, qu'on peut aussi écrire à la main (erreurs dessous).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local M = Hydre.Macros.Calc

local module, page
local AW, BX, BW, CX = 230, 260, 360, 650 -- colonnes : sorts (largeur), nouvelle macro (début, largeur), créées (début)
local TOP = 57                           -- étiquettes des colonnes
local SPELL_H, MAX_SPELLS = 32, 13
local TARGET_H = 40
local MADE_H, MAX_MADE = 40, 11 -- 11 lignes visibles, la molette fait défiler (0.7.95)
local SEQ_H, MAX_SEQ = 32, 3              -- sorts d'une macro à plusieurs sorts

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function readable(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function inCombat() return _G.InCombatLockdown and _G.InCombatLockdown() end

local WORDS -- [cible] = mot court (« survol »)
local function words()
	WORDS = WORDS or { mouseover = L.MAC_W_MOUSEOVER, target = L.MAC_W_TARGET, focus = L.MAC_W_FOCUS,
		player = L.MAC_W_PLAYER }
	return WORDS
end

---------------------------------------------------------------------------
-- Lecture du jeu
---------------------------------------------------------------------------
-- Sorts du grimoire (pas les passifs), un par nom (le dernier rang lu) :
-- { { id, name, sub (rang), icon, kind = "help" / "harm" / "any" } }, rangés par nom.
local function readSpells()
	local S = _G.C_Spell
	local byName, order = {}, {}
	local function add(id, name)
		name = readable(name)
		if type(id) ~= "number" or type(name) ~= "string" or name == "" then return end
		local okP, passive = call(S and S.IsSpellPassive, id)
		if not okP then okP, passive = call(_G.IsPassiveSpell, id) end
		if okP and readable(passive) == true then return end
		if not byName[name] then order[#order + 1] = name end
		byName[name] = id
	end
	local SB = _G.C_SpellBook
	local bank = _G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Player or 0
	local types = {}
	for k, v in pairs(_G.Enum and _G.Enum.SpellBookItemType or {}) do types[v] = k end
	local okL, n = call(SB and SB.GetNumSpellBookSkillLines)
	for i = 1, okL and type(n) == "number" and n or 0 do
		local okI, info = call(SB.GetSpellBookSkillLineInfo, i)
		if okI and type(info) == "table" then
			local offset, count = info.itemIndexOffset or 0, info.numSpellBookItems or 0
			for idx = offset + 1, offset + count do
				local okB, item = call(SB.GetSpellBookItemInfo, idx, bank)
				if okB and type(item) == "table" and types[item.itemType] == "Spell" then add(item.spellID, item.name) end
			end
		end
	end
	if #order == 0 then -- ancien grimoire
		local okT, tabs = call(_G.GetNumSpellTabs)
		for t = 1, okT and type(tabs) == "number" and tabs or 0 do
			local okA, _, _, offset, count = call(_G.GetSpellTabInfo, t)
			for idx = (okA and offset or 0) + 1, (okA and offset or 0) + (okA and count or 0) do
				local okB, kind, id = call(_G.GetSpellBookItemInfo, idx, "spell")
				if okB and kind == "SPELL" then
					local okN, name = call(_G.GetSpellBookItemName, idx, "spell")
					add(id, okN and name or nil)
				end
			end
		end
	end
	local out = {}
	for _, name in ipairs(order) do
		local id = byName[name]
		local okH, help = call(S and S.IsSpellHelpful, id)
		if not okH then okH, help = call(_G.IsHelpfulSpell, name) end
		local okX, harm = call(S and S.IsSpellHarmful, id)
		if not okX then okX, harm = call(_G.IsHarmfulSpell, name) end
		local okS, sub = call(S and S.GetSpellSubtext, id)
		local okT, icon = call(S and S.GetSpellTexture, id)
		out[#out + 1] = { id = id, name = name, sub = okS and readable(sub) or nil, icon = okT and readable(icon) or nil,
			kind = M:Kind(readable(help) == true, readable(harm) == true) }
	end
	table.sort(out, function(a, b) return a.name < b.name end)
	return out
end

local function charMacros()
	local ok, _, n = call(_G.GetNumMacros)
	return ok and tonumber(readable(n)) or 0
end

-- N° d'une macro du perso par son nom, 0 si absente. Cherchée parmi les macros du perso seulement (0.7.93) :
-- GetMacroIndexByName rend la première du nom, et celles du compte passent avant (une macro du compte du même nom
-- était modifiée ou supprimée à la place).
local function macroIndex(name)
	if type(name) ~= "string" then return 0 end
	local first = (_G.MAX_ACCOUNT_MACROS or 120) + 1
	for idx = first, first + M.CHAR_MAX - 1 do
		local ok, n = call(_G.GetMacroInfo, idx)
		if ok and readable(n) == name then return idx end
	end
	return 0
end

-- Macros créées par Hydre pour le perso en jeu ; celles supprimées dans le jeu sont oubliées, sauf celles gardées dans
-- Hydre (off = true, décochées : 0.7.95, docs/maquette-macros-garder-a.png ; leur texte et leur icône : body, icon).
local function made()
	local key = Data:Key()
	if not (module and key) then return {} end
	module.db.made[key] = module.db.made[key] or {}
	-- nettoyée sur place (0.7.82) : le jeu redessine la page pendant CreateMacro (UPDATE_MACROS) ; une nouvelle table
	-- ici faisait perdre la macro ajoutée juste après à l'ancienne
	local list = module.db.made[key]
	local known = {}
	-- oubliées si supprimées dans le jeu ; en double (0.7.82) : une seule gardée
	for i = #list, 1, -1 do
		local n = list[i].name
		if (not list[i].off and macroIndex(n) == 0) or known[n] then table.remove(list, i) else known[n] = true end
	end
	-- macros du perso écrites comme Hydre les écrit, pour un sort du grimoire, absentes de la liste : reprises
	local spells = {}
	for _, sp in ipairs(page and page.spells or {}) do spells[sp.name] = sp end
	local okN, acc = call(_G.GetNumMacros)
	local first = (_G.MAX_ACCOUNT_MACROS or 120) + 1
	for idx = first, first + M.CHAR_MAX - 1 do
		local okI, name, _, body = call(_G.GetMacroInfo, idx)
		name, body = okI and readable(name), okI and readable(body)
		if okN and acc and type(name) == "string" and not known[name] then
			local spell, targets, kind, opts, seq = M:Parse(body)
			local sp = spell and spells[spell]
			if sp then
				list[#list + 1] = { name = name, spell = spell, spellID = sp.id, targets = targets, kind = kind, opts = opts,
					seq = seq }
				known[name] = true
			end
		end
	end
	return list
end

-- Places du jeu pour les macros d'Hydre : 18 moins les autres macros du perso. Rend places, macros d'Hydre en jeu,
-- autres macros.
local function places(list)
	local mine = 0
	for _, e in ipairs(list) do
		if not e.off then mine = mine + 1 end
	end
	local others = math.max(0, charMacros() - mine)
	return M.CHAR_MAX - others, mine, others
end

-- Nom déjà pris : par une macro du jeu ou par une macro gardée dans Hydre (sauf except).
local function nameTaken(list, name, except)
	if name ~= except and macroIndex(name) > 0 then return true end
	for _, e in ipairs(list) do
		if e.name == name and e.name ~= except then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- Nouvelle macro : état de l'écran
---------------------------------------------------------------------------
local state = {
	spell = nil,         -- sort choisi (ligne de readSpells)
	order = { "mouseover", "target", "focus", "player" },
	on = { mouseover = true, target = true, focus = false, player = true },
	opts = {},           -- { start, pet } : /startattack, /petattack (sort d'ennemi, certaines classes ; 0.7.85)
	seq = nil,           -- plusieurs sorts (0.7.86) : lignes de readSpells dans l'ordre, sort principal compris
	adding = false,      -- « + ajouter un sort » cliqué : le prochain sort choisi à gauche est ajouté
	editing = nil,       -- nom de la macro en cours de modification
	named = false,       -- nom tapé par le joueur (sinon proposé)
	filter = "",
	offset = 0,
	confirm = nil,       -- nom de la macro dont on confirme la suppression
	imp = nil,           -- macro qu'on améliore : { name, icon, body, a (M:Analyze), chosen, typed } (0.7.87)
}

-- Options retenues pour le sort choisi et la classe du perso : { start, pet } ou nil.
local OPTS = { { key = "start", classes = M.START_CLASSES }, { key = "pet", classes = M.PET_CLASSES } }
local function offered(key)
	local sp, c = state.spell, Data:Current() or {}
	if not (sp and sp.kind == "harm" and c.class) then return false end
	for _, o in ipairs(OPTS) do
		if o.key == key then return o.classes[c.class] == true end
	end
	return false
end

local function myOpts()
	local out = {}
	for _, o in ipairs(OPTS) do
		if offered(o.key) and state.opts[o.key] then out[o.key] = true end
	end
	return next(out) and out or nil
end

local function chosenTargets()
	local out = {}
	for _, t in ipairs(state.order) do
		if state.on[t] then out[#out + 1] = t end
	end
	return out
end

local refresh

-- Sorts de la macro, dans l'ordre (le principal seul s'il n'y en a qu'un).
local function seqOf()
	return state.seq or { state.spell }
end

-- Liste donnée à M:Body : { { name, kind } }, ou nil pour un seul sort.
local function bodySeq()
	if not (state.seq and #state.seq > 1) then return nil end
	local out = {}
	for _, s in ipairs(state.seq) do out[#out + 1] = { name = s.name, kind = s.kind } end
	return out
end

local function seqNames()
	if not (state.seq and #state.seq > 1) then return nil end
	local out = {}
	for _, s in ipairs(state.seq) do out[#out + 1] = s.name end
	return out
end

local function currentBody(targets)
	local sp = state.spell
	return M:Body(sp.name, targets or M:Usable(chosenTargets(), sp.kind), sp.kind, myOpts(), bodySeq())
end

local function findSpell(name)
	for _, s in ipairs(page and page.spells or {}) do
		if s.name == name then return s end
	end
	return nil
end

-- Ajoute un sort, juste avant le sort principal (un sort sans recharge globale part d'abord).
local function addSpell(sp)
	state.adding = false
	local seq = seqOf()
	for _, s in ipairs(seq) do
		if s.name == sp.name then
			refresh()
			return
		end
	end
	if #seq >= MAX_SEQ then
		Hydre:Print(L.MAC_SEQ_MAX:format(MAX_SEQ))
		refresh()
		return
	end
	local new = {}
	for _, s in ipairs(seq) do
		if s == state.spell then new[#new + 1] = sp end
		new[#new + 1] = s
	end
	local before = state.seq
	state.seq = new
	if #currentBody() > M.BODY_MAX then
		state.seq = before
		Hydre:Print(L.MAC_TOO_LONG)
	end
	refresh()
end

local function pickSpell(sp)
	local shift = _G.IsShiftKeyDown and _G.IsShiftKeyDown()
	if state.spell and (shift or state.adding) then
		addSpell(sp)
		return
	end
	state.spell = sp
	state.imp = nil
	state.seq = nil
	state.adding = false
	state.editing = nil
	state.named = false
	refresh()
end

local function save()
	local sp = state.spell
	if not sp then return end
	if inCombat() then
		Hydre:Print(L.MAC_COMBAT)
		return
	end
	local targets = M:Usable(chosenTargets(), sp.kind)
	local opts = myOpts()
	local body = currentBody(targets)
	local seq = seqNames()
	if #body > M.BODY_MAX then
		Hydre:Print(L.MAC_TOO_LONG)
		return
	end
	local name = M:FitName(page.nameBox:GetText() or "")
	if name == "" then name = M:DefaultName(sp.name, targets, words()) end
	local icon = sp.icon or 134400 -- point d'interrogation du jeu
	local list = made()
	if state.editing then
		-- macro gardée dans Hydre (0.7.95) : modifiée dans Hydre seulement
		local kept
		for _, e in ipairs(list) do
			if e.name == state.editing and e.off then kept = e end
		end
		if kept then
			if nameTaken(list, name, state.editing) then
				Hydre:Print(L.MAC_NAME_TAKEN:format(name))
				return
			end
			kept.name, kept.spell, kept.spellID, kept.targets, kept.kind, kept.opts = name, sp.name, sp.id, targets, sp.kind, opts
			kept.seq, kept.body, kept.icon = seq, body, icon
			Hydre:Print(L.MAC_SAVED:format(name))
			state.editing = name
			refresh()
			return
		end
		local idx = macroIndex(state.editing)
		if idx > 0 then
			if name ~= state.editing and macroIndex(name) > 0 then
				Hydre:Print(L.MAC_NAME_TAKEN:format(name))
				return
			end
			call(_G.EditMacro, idx, name, icon, body)
			for _, e in ipairs(list) do
				if e.name == state.editing then
					e.name, e.spell, e.spellID, e.targets, e.kind, e.opts = name, sp.name, sp.id, targets, sp.kind, opts
					e.seq, e.body, e.icon = seq, body, icon
				end
			end
			Hydre:Print(L.MAC_SAVED:format(name))
			state.editing = name
			refresh()
			return
		end
		state.editing = nil -- supprimée entre-temps : recréée
	end
	if nameTaken(list, name) then
		Hydre:Print(L.MAC_NAME_TAKEN:format(name))
		return
	end
	-- plus de place dans le jeu : gardée dans Hydre, décochée (0.7.95)
	if charMacros() >= M.CHAR_MAX then
		list[#list + 1] = { name = name, spell = sp.name, spellID = sp.id, targets = targets, kind = sp.kind, opts = opts,
			seq = seq, body = body, icon = icon, off = true }
		Hydre:Print(L.MAC_KEPT:format(name))
		state.editing = name
		refresh()
		return
	end
	local ok = call(_G.CreateMacro, name, icon, body, true)
	if not ok or macroIndex(name) == 0 then
		Hydre:Print(L.MAC_FAILED)
		return
	end
	-- déjà reprise pendant la création (le jeu redessine la page dans CreateMacro) : pas en double (0.7.83)
	local found
	for _, e in ipairs(list) do
		if e.name == name then found = e end
	end
	if found then
		found.spell, found.spellID, found.targets, found.kind, found.opts = sp.name, sp.id, targets, sp.kind, opts
		found.seq, found.body, found.icon = seq, body, icon
	else
		list[#list + 1] = { name = name, spell = sp.name, spellID = sp.id, targets = targets, kind = sp.kind, opts = opts,
			seq = seq, body = body, icon = icon }
	end
	Hydre:Print(L.MAC_CREATED:format(name))
	state.editing = name
	refresh()
end

local function edit(e)
	local sp
	for _, s in ipairs(page.spells or {}) do
		if s.name == e.spell then sp = s end
	end
	sp = sp or { id = e.spellID, name = e.spell, kind = e.kind or "any" }
	state.spell = sp
	state.imp = nil
	state.seq, state.adding = nil, false
	if type(e.seq) == "table" and #e.seq > 1 then
		local seq = {}
		for _, n in ipairs(e.seq) do seq[#seq + 1] = n == sp.name and sp or findSpell(n) or { name = n, kind = "any" } end
		state.seq = seq
	end
	-- ordre : les cibles de la macro d'abord, puis les autres (coupées)
	local order, on, seen = {}, {}, {}
	for _, t in ipairs(e.targets or {}) do
		order[#order + 1], on[t], seen[t] = t, true, true
	end
	for _, t in ipairs(M.TARGETS) do
		if not seen[t] then order[#order + 1] = t end
	end
	state.order, state.on = order, on
	state.opts = { start = e.opts and e.opts.start or nil, pet = e.opts and e.opts.pet or nil }
	state.editing, state.named = e.name, true
	page.nameBox:SetText(e.name)
	refresh()
end

local function remove(e)
	if inCombat() then
		Hydre:Print(L.MAC_COMBAT)
		return
	end
	if state.confirm ~= e.name then
		state.confirm = e.name
		refresh()
		return
	end
	state.confirm = nil
	if e.off then
		-- gardée dans Hydre : seulement oubliée (0.7.95)
		local list = made()
		for i = #list, 1, -1 do
			if list[i] == e then table.remove(list, i) end
		end
	else
		local idx = macroIndex(e.name)
		if idx > 0 then call(_G.DeleteMacro, idx) end
	end
	if state.editing == e.name then state.editing = nil end
	Hydre:Print(L.MAC_DELETED:format(e.name))
	refresh()
end

-- Case « dans le jeu » (0.7.95) : décochée, la macro quitte le jeu (et les barres) et Hydre garde son texte et son
-- icône ; recochée, elle est recréée à l'identique s'il reste une place.
local function toggle(e)
	if inCombat() then
		Hydre:Print(L.MAC_COMBAT)
		return
	end
	if e.off then
		if charMacros() >= M.CHAR_MAX then
			Hydre:Print(L.MAC_CHECK_FULL)
			return
		end
		if macroIndex(e.name) > 0 then
			Hydre:Print(L.MAC_NAME_TAKEN:format(e.name))
			return
		end
		local ok = type(e.body) == "string" and call(_G.CreateMacro, e.name, e.icon or 134400, e.body, true)
		if not ok or macroIndex(e.name) == 0 then
			Hydre:Print(L.MAC_FAILED)
			return
		end
		e.off = nil
		Hydre:Print(L.MAC_ON:format(e.name))
	else
		local idx = macroIndex(e.name)
		if idx > 0 then
			local ok, _, icon, body = call(_G.GetMacroInfo, idx)
			if ok and type(readable(body)) == "string" then e.icon, e.body = readable(icon), readable(body) end
		end
		if type(e.body) ~= "string" then
			Hydre:Print(L.MAC_FAILED)
			return
		end
		e.off = true -- avant la suppression : le jeu redessine la page pendant DeleteMacro (UPDATE_MACROS)
		if idx > 0 then call(_G.DeleteMacro, idx) end
		Hydre:Print(L.MAC_OFF:format(e.name))
	end
	refresh()
end

---------------------------------------------------------------------------
-- Améliorer une macro du perso (0.7.87)
---------------------------------------------------------------------------
local function kindOf(name)
	local sp = findSpell(name)
	return sp and sp.kind or nil
end

-- Commandes connues du jeu (« /cast », « /lancer », émotes...), lues une fois dans les textes du jeu.
local CMDS, CMDS_N
local function knownCommand(cmd)
	if not CMDS then
		CMDS, CMDS_N = {}, 0
		pcall(function()
			for k, v in pairs(_G) do
				if type(k) == "string" and type(v) == "string" and (k:find("^SLASH_") or k:find("^EMOTE%d+_CMD%d+$")) then
					CMDS[v:lower()] = true
					CMDS_N = CMDS_N + 1
				end
			end
		end)
	end
	if CMDS_N < 50 then return nil end -- liste pas lue : pas de vérification
	return CMDS[cmd] == true
end

local function knownSpell(name)
	if findSpell(name) then return true end
	local okS, info = call(_G.C_Spell and _G.C_Spell.GetSpellInfo, name)
	if okS and info ~= nil then return true end
	local okI, id = call(_G.C_Item and _G.C_Item.GetItemInfoInstant, name)
	if okI and id ~= nil then return true end
	return false
end

local KNOWN = { command = knownCommand, spell = knownSpell }

-- Autres macros du perso (pas dans la liste d'Hydre) : { { name, icon, body, a, ideas } }.
local function others(list)
	local mine = {}
	for _, e in ipairs(list) do mine[e.name] = true end
	local c = Data:Current() or {}
	local out = {}
	local first = (_G.MAX_ACCOUNT_MACROS or 120) + 1
	for idx = first, first + M.CHAR_MAX - 1 do
		local okI, name, icon, body = call(_G.GetMacroInfo, idx)
		name, icon, body = okI and readable(name), okI and readable(icon), okI and readable(body)
		if type(name) == "string" and not mine[name] then
			local a = M:Analyze(body, kindOf, c.class)
			out[#out + 1] = { name = name, icon = icon, body = body or "", a = a, ideas = a and #a.props or 0 }
		end
	end
	return out
end

local function chosenDefaults(a)
	local chosen = {}
	for _, p in ipairs(a and a.props or {}) do chosen[p.key] = p.on or nil end
	return chosen
end

local function openImprove(o)
	state.imp = { name = o.name, icon = o.icon, body = o.body, a = o.a, chosen = chosenDefaults(o.a) }
	state.editing, state.confirm = nil, nil
	refresh()
end

local function improvedText()
	local im = state.imp or {}
	if im.typed then return im.typed end
	if im.a and #im.a.props > 0 then return M:Improve(im.a, im.chosen) end
	return ((im.body or ""):gsub("\r", ""))
end

local function saveImprove()
	local im = state.imp
	if not im then return end
	if inCombat() then
		Hydre:Print(L.MAC_COMBAT)
		return
	end
	local text = improvedText()
	if #text > M.BODY_MAX then
		Hydre:Print(L.MAC_TOO_LONG)
		return
	end
	local idx = macroIndex(im.name)
	if idx == 0 then
		Hydre:Print(L.MAC_FAILED)
		return
	end
	call(_G.EditMacro, idx, im.name, im.icon, text)
	Hydre:Print(L.MAC_SAVED:format(im.name))
	local c = Data:Current() or {}
	im.body, im.typed = text, nil
	im.a = M:Analyze(text, kindOf, c.class)
	im.chosen = chosenDefaults(im.a)
	refresh()
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
local function fit(fs, w)
	fs:SetWidth(w)
	fs:SetWordWrap(false)
	if fs.SetMaxLines then fs:SetMaxLines(1) end
end

local function column(root, x, w, text)
	local l = Widgets:Label(root, text)
	l:SetPoint("TOPLEFT", x, -TOP)
	local r = Widgets:Text(root, "small", "text3")
	r:SetPoint("TOPRIGHT", root, "TOPLEFT", x + w, -TOP + 1)
	r:SetJustifyH("RIGHT")
	local line = Widgets:Line(root, "line")
	line:SetPoint("TOPLEFT", x, -(TOP + 16))
	line:SetSize(w, 1)
	return l, r
end

local function spellRow(i)
	local r = page.spellRows[i]
	if r then return r end
	r = CreateFrame("Button", nil, page)
	r:SetSize(AW, SPELL_H - 2)
	r.sel = r:CreateTexture(nil, "BACKGROUND")
	r.sel:SetAllPoints()
	r.sel:SetColorTexture(T:RGB("tile"))
	r.bar = r:CreateTexture(nil, "ARTWORK")
	r.bar:SetColorTexture(T:RGB("accent"))
	r.bar:SetPoint("TOPLEFT", -5, -2)
	r.bar:SetPoint("BOTTOMLEFT", -5, 2)
	r.bar:SetWidth(2)
	r.icon = Widgets:ClassIcon(r, 22)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 30, -1)
	fit(r.name, AW - 32)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 30, -16)
	fit(r.sub, AW - 32)
	r:SetScript("OnClick", function(self) if self.sp then pickSpell(self.sp) end end)
	r:SetScript("OnEnter", function(self)
		if self.sp and self.sp.id then Widgets:ShowGameTip(self, "spell", self.sp.id, { "TOPLEFT", self, "TOPRIGHT", 8, 0 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	r:EnableMouseWheel(true)
	r:SetScript("OnMouseWheel", function(_, delta)
		state.offset = math.max(0, state.offset - delta)
		refresh()
	end)
	page.spellRows[i] = r
	return r
end

local function arrow(parent, text, onClick)
	local b = CreateFrame("Button", nil, parent)
	b.text = Widgets:Text(b, "text", "text2", text)
	b.text:SetPoint("CENTER")
	b:SetSize(18, 18)
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self) if self:IsEnabled() then self.text:SetTextColor(T:RGB("white")) end end)
	b:SetScript("OnLeave", function(self) self.text:SetTextColor(T:RGB(self:IsEnabled() and "text2" or "line2")) end)
	return b
end

local function targetRow(i)
	local r = page.targetRows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, page)
	r:SetSize(BW, TARGET_H)
	r.num = Widgets:Text(r, "text", "accent")
	r.num:SetPoint("LEFT", 4, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 24, -5)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 24, -21)
	fit(r.sub, BW - 24 - 120)
	r.switch = Widgets:Switch(r, function(checked)
		state.on[r.key] = checked or nil
		refresh()
	end)
	r.switch.state:Hide()
	r.switch:SetPoint("RIGHT", 0, 0)
	r.down = arrow(r, "v", function()
		state.order = M:Move(state.order, r.i, 1)
		refresh()
	end)
	r.down:SetPoint("RIGHT", r.switch, "LEFT", -12, 0)
	r.up = arrow(r, "^", function()
		state.order = M:Move(state.order, r.i, -1)
		refresh()
	end)
	r.up:SetPoint("RIGHT", r.down, "LEFT", -4, 0)
	r.line = Widgets:Line(r, "line")
	r.line:SetPoint("BOTTOMLEFT", 0, 0)
	r.line:SetPoint("BOTTOMRIGHT", 0, 0)
	page.targetRows[i] = r
	return r
end

-- Ligne d'option (attaque auto, familier) : nom, phrase, interrupteur.
local function optRow(i)
	local r = page.optRows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, page)
	r:SetSize(BW, TARGET_H)
	r.plus = Widgets:Text(r, "text", "text3", "+")
	r.plus:SetPoint("LEFT", 4, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 24, -5)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 24, -21)
	fit(r.sub, BW - 24 - 60)
	r.switch = Widgets:Switch(r, function(checked)
		state.opts[r.key] = checked or nil
		refresh()
	end)
	r.switch.state:Hide()
	r.switch:SetPoint("RIGHT", 0, 0)
	r.line = Widgets:Line(r, "line")
	r.line:SetPoint("BOTTOMLEFT", 0, 0)
	r.line:SetPoint("BOTTOMRIGHT", 0, 0)
	page.optRows[i] = r
	return r
end

local textLink

-- Ligne d'un sort de la macro (plusieurs sorts) : icône, nom, phrase, ^ / v, retirer.
local function seqRow(i)
	local r = page.seqRows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, page)
	r:SetSize(BW, SEQ_H)
	r.icon = Widgets:ClassIcon(r, 22)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 30, -2)
	fit(r.name, BW - 30 - 110)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 30, -17)
	fit(r.sub, BW - 30 - 110)
	r.del = textLink(r, L.MAC_REMOVE, "text3", function()
		if not state.seq then return end
		table.remove(state.seq, r.i)
		if #state.seq <= 1 then state.seq = nil end
		refresh()
	end)
	r.del:SetPoint("RIGHT", 0, 0)
	r.down = arrow(r, "v", function()
		state.seq = M:Move(state.seq, r.i, 1)
		refresh()
	end)
	r.down:SetPoint("RIGHT", r, "RIGHT", -60, 0)
	r.up = arrow(r, "^", function()
		state.seq = M:Move(state.seq, r.i, -1)
		refresh()
	end)
	r.up:SetPoint("RIGHT", r.down, "LEFT", -4, 0)
	r.line = Widgets:Line(r, "line")
	r.line:SetPoint("BOTTOMLEFT", 0, 0)
	r.line:SetPoint("BOTTOMRIGHT", 0, 0)
	page.seqRows[i] = r
	return r
end

textLink = function(parent, text, color, onClick)
	local b = CreateFrame("Button", nil, parent)
	b.text = Widgets:Text(b, "small", color, text)
	b.text:SetPoint("RIGHT")
	b.color = color
	b:SetSize(math.ceil(b.text:GetStringWidth()) + 4, 14)
	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("white")) end)
	b:SetScript("OnLeave", function(self) self.text:SetTextColor(T:RGB(self.color)) end)
	return b
end

local function madeRow(i)
	local r = page.madeRows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, page)
	r:SetHeight(MADE_H)
	r:EnableMouseWheel(true)
	r:SetScript("OnMouseWheel", function(_, delta)
		page.madeOffset = math.max(0, (page.madeOffset or 0) - delta)
		refresh()
	end)
	-- case « dans le jeu » (0.7.95)
	local c = CreateFrame("Button", nil, r)
	c:SetSize(15, 15)
	c:SetPoint("TOPLEFT", 0, -8)
	c.bg = c:CreateTexture(nil, "BACKGROUND")
	c.bg:SetAllPoints()
	Widgets:Border(c, "line2")
	c.mark = c:CreateTexture(nil, "ARTWORK")
	c.mark:SetTexture(T.tex.check)
	c.mark:SetSize(12, 12)
	c.mark:SetPoint("CENTER")
	c.mark:SetVertexColor(T:RGB("bg"))
	c:SetScript("OnClick", function() if r.e then toggle(r.e) end end)
	c:SetScript("OnEnter", function(self)
		local p, _, others = places(made())
		local tip = L.MAC_CHECK_TIP:format(p, M.CHAR_MAX, others)
		if r.e and r.e.off and charMacros() >= M.CHAR_MAX then tip = L.MAC_CHECK_FULL .. "\n\n" .. tip end
		Widgets:ShowTooltip(self, r.e and r.e.name or "", tip)
	end)
	c:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	r.check = c
	r.icon = Widgets:ClassIcon(r, 22)
	r.icon:SetPoint("TOPLEFT", 24, -4)
	-- glisser (ou cliquer) l'icône ou le nom : la macro en main, à poser sur une barre d'action (0.7.84, demande du
	-- joueur) ; PickupMacro n'est pas protégé, mais rien en combat
	r.grab = CreateFrame("Button", nil, r)
	r.grab:SetPoint("TOPLEFT", 24, 0)
	r.grab:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -80, 0)
	r.grab:RegisterForDrag("LeftButton")
	r.grab:RegisterForClicks("LeftButtonUp")
	local function pickup()
		if inCombat() then
			Hydre:Print(L.MAC_COMBAT)
			return
		end
		if r.e and r.e.off then return end -- gardée dans Hydre : pas dans le jeu
		local idx = r.e and macroIndex(r.e.name) or 0
		if idx > 0 then call(_G.PickupMacro, idx) end
	end
	r.grab:SetScript("OnDragStart", pickup)
	r.grab:SetScript("OnClick", pickup)
	r.grab:SetScript("OnEnter", function(self)
		r.name:SetTextColor(T:RGB("white"))
		Widgets:ShowTooltip(self, r.e and r.e.name or "", r.e and r.e.off and L.MAC_OFF_DRAG or L.MAC_DRAG_TIP)
	end)
	r.grab:SetScript("OnLeave", function(self)
		local off = r.e and r.e.off
		r.name:SetTextColor(T:RGB(state.editing == (r.e and r.e.name) and "white" or (off and "text2" or "text")))
		Widgets:HideTooltip(self)
	end)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 54, -3)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 54, -18)
	r.edit = textLink(r, L.MAC_EDIT, "accent", function() edit(r.e) end)
	r.edit:SetPoint("TOPRIGHT", 0, -3)
	r.del = textLink(r, L.MAC_DELETE, "text3", function() remove(r.e) end)
	r.del:SetPoint("TOPRIGHT", 0, -19)
	r.line = Widgets:Line(r, "line")
	r.line:SetPoint("BOTTOMLEFT", 0, 0)
	r.line:SetPoint("BOTTOMRIGHT", 0, 0)
	page.madeRows[i] = r
	return r
end

-- Autre macro du perso (0.7.87) : icône, nom, idées, « améliorer » (ou « modifier ») ; glisser comme les autres.
local function otherRow(i)
	local r = page.otherRows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, page)
	r:SetHeight(MADE_H)
	r.sel = r:CreateTexture(nil, "BACKGROUND")
	r.sel:SetPoint("TOPLEFT", -4, 0)
	r.sel:SetPoint("BOTTOMRIGHT", 4, 1)
	r.sel:SetColorTexture(T:RGB("tile"))
	r.bar = r:CreateTexture(nil, "ARTWORK")
	r.bar:SetColorTexture(T:RGB("accent"))
	r.bar:SetPoint("TOPLEFT", -5, -2)
	r.bar:SetPoint("BOTTOMLEFT", -5, 3)
	r.bar:SetWidth(2)
	r.icon = Widgets:ClassIcon(r, 22)
	r.icon:SetPoint("TOPLEFT", 0, -4)
	r.grab = CreateFrame("Button", nil, r)
	r.grab:SetPoint("TOPLEFT", 0, 0)
	r.grab:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -80, 0)
	r.grab:RegisterForDrag("LeftButton")
	r.grab:RegisterForClicks("LeftButtonUp")
	local function pickup()
		if inCombat() then
			Hydre:Print(L.MAC_COMBAT)
			return
		end
		local idx = r.o and macroIndex(r.o.name) or 0
		if idx > 0 then call(_G.PickupMacro, idx) end
	end
	r.grab:SetScript("OnDragStart", pickup)
	r.grab:SetScript("OnClick", pickup)
	r.grab:SetScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, r.o and r.o.name or "", ((r.o and r.o.body or ""):gsub("\r", "")) .. "\n\n" .. L.MAC_DRAG_TIP)
	end)
	r.grab:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 30, -3)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 30, -18)
	r.go = textLink(r, L.MAC_IMPROVE, "accent", function() if r.o then openImprove(r.o) end end)
	r.go:SetPoint("RIGHT", 0, 2)
	r.line = Widgets:Line(r, "line")
	r.line:SetPoint("BOTTOMLEFT", 0, 0)
	r.line:SetPoint("BOTTOMRIGHT", 0, 0)
	page.otherRows[i] = r
	return r
end

-- Proposition (interrupteur) de la vue « Améliorer ».
local function propRow(i)
	local imp = page.imp
	local r = imp.rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, imp)
	r:SetSize(BW, 34)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 0, -3)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 0, -18)
	fit(r.sub, BW - 60)
	r.switch = Widgets:Switch(r, function(checked)
		local im = state.imp
		if not im then return end
		im.chosen[r.key] = checked or nil
		im.typed = nil -- un interrupteur repart des propositions
		refresh()
	end)
	r.switch.state:Hide()
	r.switch:SetPoint("RIGHT", 0, 0)
	r.line = Widgets:Line(r, "line")
	r.line:SetPoint("BOTTOMLEFT", 0, 0)
	r.line:SetPoint("BOTTOMRIGHT", 0, 0)
	imp.rows[i] = r
	return r
end

local function textBox(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetWidth(BW)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(f, "line2")
	return f
end

local updateErrors

-- Vue « Améliorer » : au milieu, à la place de « Nouvelle macro ».
local function buildImprove(root)
	local imp = CreateFrame("Frame", nil, root)
	imp:SetPoint("TOPLEFT", 0, 0)
	imp:SetPoint("BOTTOMRIGHT", 0, 0)
	imp.rows = {}
	root.imp = imp
	local function at(region, y)
		region:ClearAllPoints()
		region:SetPoint("TOPLEFT", imp, "TOPLEFT", BX, -y)
	end
	imp.at = at
	imp.icon = Widgets:ClassIcon(imp, 30)
	at(imp.icon, TOP + 26)
	imp.name = Widgets:Text(imp, "name", "text")
	imp.name:SetPoint("TOPLEFT", imp.icon, "TOPRIGHT", 10, 0)
	fit(imp.name, BW - 40)
	imp.sub = Widgets:Text(imp, "small", "text3", L.MAC_IMP_SUB)
	imp.sub:SetPoint("TOPLEFT", imp.icon, "TOPRIGHT", 10, -18)
	imp.nowLabel = Widgets:Label(imp, L.MAC_IMP_NOW)
	imp.nowLine = Widgets:Line(imp, "line")
	imp.nowLine:SetSize(BW, 1)
	imp.now = textBox(imp)
	imp.nowText = Widgets:Text(imp.now, "small", "text2")
	imp.nowText:SetPoint("TOPLEFT", 10, -8)
	imp.nowText:SetWidth(BW - 20)
	imp.nowText:SetJustifyH("LEFT")
	imp.nowText:SetWordWrap(true)
	imp.propLabel = Widgets:Label(imp, L.MAC_IMP_PROPS)
	imp.propNote = Widgets:Text(imp, "small", "text3")
	imp.propNote:SetJustifyH("RIGHT")
	imp.propLine = Widgets:Line(imp, "line")
	imp.propLine:SetSize(BW, 1)
	imp.propNone = Widgets:Text(imp, "small", "text3", L.MAC_IMP_NONE)
	imp.afterLabel = Widgets:Label(imp, L.MAC_IMP_AFTER)
	imp.afterNote = Widgets:Text(imp, "small", "text3", L.MAC_IMP_WRITE)
	imp.afterNote:SetJustifyH("RIGHT")
	imp.afterLine = Widgets:Line(imp, "line")
	imp.afterLine:SetSize(BW, 1)
	imp.after = textBox(imp)
	local box = CreateFrame("EditBox", nil, imp.after)
	box:SetPoint("TOPLEFT", 10, -8)
	box:SetPoint("BOTTOMRIGHT", -10, 6)
	box:SetMultiLine(true)
	box:SetAutoFocus(false)
	box:SetMaxBytes(1024)
	T:Apply(box, "small", "text")
	box:SetScript("OnTextChanged", function(self, user)
		if not (user and state.imp) then return end
		state.imp.typed = (self:GetText() or ""):gsub("\r", "")
		updateErrors()
	end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEditFocusGained", function() imp.after:SetBorderColor("accent") end)
	box:SetScript("OnEditFocusLost", function()
		imp.after:SetBorderColor("line2")
		refresh()
	end)
	-- un clic n'importe où dans la case met le curseur dedans
	imp.after:EnableMouse(true)
	imp.after:SetScript("OnMouseDown", function() box:SetFocus() end)
	imp.edit = box
	imp.errors = Widgets:Text(imp, "small", "loss")
	imp.errors:SetWidth(BW)
	imp.errors:SetJustifyH("LEFT")
	imp.errors:SetWordWrap(true)
	imp.save = Widgets:Button(imp, L.MAC_SAVE, true, saveImprove)
	imp.save:HookScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, self.label:GetText(), self.why or L.MAC_IMP_SAVE_TIP)
	end)
	imp.save:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	imp.cancel = textLink(imp, L.MAC_IMP_CANCEL, "text3", function()
		state.imp = nil
		refresh()
	end)
	imp.cancel:SetPoint("RIGHT", imp.save, "LEFT", -14, 0)
	imp:Hide()
end

-- Erreurs du texte « Après » et état du bouton (sans redessiner la case pendant qu'on écrit).
updateErrors = function()
	local imp, im = page and page.imp, state.imp
	if not (imp and im) then return end
	local text = improvedText()
	local found = M:Check(text, KNOWN)
	local lines = {}
	for k, e in ipairs(found) do
		if k > 4 then
			lines[#lines + 1] = L.MAC_ERR_MORE:format(#found - 4)
			break
		end
		local msg = L["MAC_ERR_" .. e.what:upper()]
		msg = e.arg ~= nil and msg:format(e.arg) or msg
		lines[#lines + 1] = e.line > 0 and L.MAC_ERR_LINE:format(e.line, msg) or msg
	end
	imp.errors:SetText(#lines > 0 and table.concat(lines, "\n") or L.MAC_ERR_NONE)
	imp.errors:SetTextColor(T:RGB(#lines > 0 and "loss" or "text3"))
	local why = inCombat() and L.MAC_COMBAT or (#text > M.BODY_MAX and L.MAC_TOO_LONG) or nil
	imp.save.why = why
	imp.save:SetAlpha(why and 0.4 or 1)
	imp.save:SetEnabled(why == nil)
	imp.propNote:SetText(im.typed and L.MAC_IMP_TYPED or imp.propNote.count or "")
	-- la case grandit avec le texte
	local n = select(2, text:gsub("\n", "")) + 1
	imp.after:SetHeight(math.max(48, n * 14 + 16))
	imp.save:ClearAllPoints()
	imp.save:SetPoint("TOPRIGHT", imp.errors, "BOTTOMLEFT", BW, -14)
end

-- Dessin de la vue « Améliorer ».
local function drawImprove(c)
	local imp, im = page.imp, state.imp or {}
	imp:Show()
	imp.name:SetText(im.name)
	imp.icon:SetItem(im.icon, c.class or "line2")
	local y = TOP + 72
	imp.at(imp.nowLabel, y)
	imp.at(imp.nowLine, y + 16)
	imp.at(imp.now, y + 24)
	local body = (im.body or ""):gsub("\r", "")
	imp.nowText:SetText(body ~= "" and body or "-")
	imp.now:SetHeight(math.ceil(imp.nowText:GetStringHeight()) + 16)
	y = y + 24 + imp.now:GetHeight() + 18
	imp.at(imp.propLabel, y)
	imp.propNote:ClearAllPoints()
	imp.propNote:SetPoint("TOPRIGHT", imp, "TOPLEFT", BX + BW, -(y - 1))
	imp.at(imp.propLine, y + 16)
	y = y + 22
	for _, r in ipairs(imp.rows) do r:Hide() end
	local props = im.a and im.a.props or {}
	local on = 0
	for i, p in ipairs(props) do
		local r = propRow(i)
		r.key = p.key
		local checked = im.chosen[p.key] == true
		if checked then on = on + 1 end
		r.name:SetText(L["MAC_P_" .. p.key:upper()])
		r.name:SetTextColor(T:RGB(checked and "text" or "text3"))
		r.sub:SetText(L["MAC_P_" .. p.key:upper() .. "_SUB"])
		r.switch:SetChecked(checked)
		imp.at(r, y)
		r:Show()
		y = y + 34
	end
	imp.propNone:SetShown(#props == 0)
	if #props == 0 then
		imp.at(imp.propNone, y + 4)
		y = y + 24
	end
	imp.propNote.count = #props > 0 and L.MAC_IMP_COUNT:format(on, #props) or ""
	y = y + 16
	imp.at(imp.afterLabel, y)
	imp.afterNote:ClearAllPoints()
	imp.afterNote:SetPoint("TOPRIGHT", imp, "TOPLEFT", BX + BW, -(y - 1))
	imp.at(imp.afterLine, y + 16)
	imp.at(imp.after, y + 24)
	if not imp.edit:HasFocus() then imp.edit:SetText(improvedText()) end
	imp.errors:ClearAllPoints()
	imp.errors:SetPoint("TOPLEFT", imp.after, "BOTTOMLEFT", 0, -8)
	updateErrors()
end

local function buildSearch(root)
	local f = CreateFrame("Frame", nil, root)
	f:SetPoint("TOPLEFT", 0, -(TOP + 26))
	f:SetSize(AW, 24)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(f, "line2")
	local glass = f:CreateTexture(nil, "ARTWORK")
	glass:SetTexture(T.tex.search)
	glass:SetSize(14, 14)
	glass:SetPoint("LEFT", 7, 0)
	glass:SetVertexColor(T:RGB("text3"))
	local box = CreateFrame("EditBox", nil, f)
	box:SetPoint("TOPLEFT", 26, 0)
	box:SetPoint("BOTTOMRIGHT", -6, 0)
	box:SetAutoFocus(false)
	box:SetMaxLetters(40)
	T:Apply(box, "small", "text")
	local hint = Widgets:Text(f, "small", "text3", L.MAC_SEARCH)
	hint:SetPoint("LEFT", box, "LEFT", 0, 0)
	box:SetScript("OnTextChanged", function(self)
		state.filter = (self:GetText() or ""):lower()
		state.offset = 0
		hint:SetShown(state.filter == "" and not self:HasFocus())
		refresh()
	end)
	box:SetScript("OnEditFocusGained", function() hint:Hide() end)
	box:SetScript("OnEditFocusLost", function(self) hint:SetShown((self:GetText() or "") == "") end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
end

local function build(root)
	page = root
	root.spellRows, root.targetRows, root.madeRows, root.optRows, root.seqRows = {}, {}, {}, {}, {}
	root.otherRows = {}
	local title = Widgets:Text(root, "hero", "text", L.MAC_TITLE)
	title:SetPoint("TOPLEFT", 0, -20)
	root.sub = Widgets:Text(root, "text", "text3")
	root.sub:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 10, 1)
	-- colonnes
	local _
	_, root.spellCount = column(root, 0, AW, L.MAC_SPELLS)
	root.newLabel = column(root, BX, BW, L.MAC_NEW)
	_, root.madeCount = column(root, CX, 870 - CX, L.MAC_MADE)
	buildSearch(root)
	-- nouvelle macro : sort choisi
	root.bigIcon = Widgets:ClassIcon(root, 36)
	root.bigIcon:SetPoint("TOPLEFT", BX, -(TOP + 28))
	root.spellName = Widgets:Text(root, "name", "text")
	root.spellName:SetPoint("TOPLEFT", BX + 46, -(TOP + 28))
	fit(root.spellName, BW - 46)
	root.spellSub = Widgets:Text(root, "small", "text3")
	root.spellSub:SetPoint("TOPLEFT", BX + 46, -(TOP + 48))
	fit(root.spellSub, BW - 46)
	root.none = Widgets:Text(root, "text", "text3", L.MAC_PICK)
	root.none:SetPoint("TOPLEFT", BX, -(TOP + 34))
	-- « + ajouter un sort » (0.7.86) : le prochain sort choisi à gauche est ajouté ; Maj + clic aussi
	root.add = textLink(root, L.MAC_ADD, "accent", function()
		state.adding = not state.adding
		refresh()
	end)
	root.add.text:ClearAllPoints()
	root.add.text:SetPoint("LEFT")
	root.add:HookScript("OnEnter", function(self) Widgets:ShowTooltip(self, L.MAC_ADD, L.MAC_ADD_TIP) end)
	root.add:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	root.addHint = Widgets:Text(root, "small", "text3")
	root.addHint:SetPoint("LEFT", root.add, "RIGHT", 8, 0)
	-- cibles (placées par refresh)
	root.targetsLabel = Widgets:Label(root, L.MAC_TARGETS)
	root.targetsNote = Widgets:Text(root, "small", "text3")
	root.targetsNote:SetJustifyH("RIGHT")
	root.targetsLine = Widgets:Line(root, "line")
	root.targetsLine:SetSize(BW, 1)
	-- aperçu, nom, bouton (placés par refresh)
	root.previewLabel = Widgets:Label(root, L.MAC_PREVIEW)
	root.previewLine = Widgets:Line(root, "line")
	root.previewLine:SetSize(BW, 1)
	root.preview = CreateFrame("Frame", nil, root)
	root.preview:SetSize(BW, 52)
	local pbg = root.preview:CreateTexture(nil, "BACKGROUND")
	pbg:SetAllPoints()
	pbg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(root.preview, "line2")
	root.previewText = Widgets:Text(root.preview, "small", "text")
	root.previewText:SetPoint("TOPLEFT", 10, -9)
	root.previewText:SetWidth(BW - 20)
	root.previewText:SetJustifyH("LEFT")
	root.previewText:SetWordWrap(true)
	root.nameLabel = Widgets:Text(root, "text", "text", L.MAC_NAME)
	local nf = CreateFrame("Frame", nil, root)
	nf:SetSize(180, 24)
	local nbg = nf:CreateTexture(nil, "BACKGROUND")
	nbg:SetAllPoints()
	nbg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(nf, "line2")
	root.nameFrame = nf
	local box = CreateFrame("EditBox", nil, nf)
	box:SetPoint("TOPLEFT", 8, 0)
	box:SetPoint("BOTTOMRIGHT", -6, 0)
	box:SetAutoFocus(false)
	box:SetMaxBytes(M.NAME_MAX + 1)
	T:Apply(box, "text", "text")
	box:SetScript("OnTextChanged", function(_, user) if user then state.named = true end end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEditFocusGained", function() nf:SetBorderColor("accent") end)
	box:SetScript("OnEditFocusLost", function() nf:SetBorderColor("line2") end)
	root.nameBox = box
	root.nameMax = Widgets:Text(root, "small", "text3", L.MAC_NAME_MAX:format(M.NAME_MAX))
	root.save = Widgets:Button(root, L.MAC_CREATE, true, save)
	root.save:HookScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, self.label:GetText(), self.why or L.MAC_CREATE_TIP)
	end)
	root.save:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	root.cancel = textLink(root, L.MAC_NEW_ONE, "text3", function()
		state.editing, state.named, state.seq, state.adding = nil, false, nil, false
		refresh()
	end)
	root.madeNone = Widgets:Text(root, "small", "text3", L.MAC_MADE_NONE)
	root.madeNone:SetPoint("TOPLEFT", CX, -(TOP + 28))
	-- « Dans le jeu 9 / 11 places » (0.7.95)
	root.inGame = Widgets:Text(root, "small", "text2", L.MAC_INGAME)
	root.inGame:SetPoint("TOPLEFT", CX, -(TOP + 28))
	root.places = Widgets:Text(root, "small", "accent")
	root.places:SetPoint("LEFT", root.inGame, "RIGHT", 6, 0)
	root.offHint = Widgets:Text(root, "small", "text3", L.MAC_OFF_HINT)
	root.offHint:SetPoint("TOPRIGHT", root, "TOPLEFT", 870, -(TOP + 28))
	root.madeMore = Widgets:Text(root, "small", "text3")
	root.madeMore:SetJustifyH("CENTER")
	-- autres macros du perso (0.7.87)
	root.othersLabel = Widgets:Label(root, L.MAC_OTHERS)
	root.othersCount = Widgets:Text(root, "small", "text3")
	root.othersCount:SetJustifyH("RIGHT")
	root.othersLine = Widgets:Line(root, "line")
	root.othersLine:SetSize(870 - CX, 1)
	buildImprove(root)
end

refresh = function()
	if not (page and page:IsVisible() and module) then return end
	local c = Data:Current() or {}
	page.sub:SetText(L.MAC_SUB:format(Data:DisplayName(c), charMacros(), M.CHAR_MAX))
	-- sorts
	page.spells = page.spells or readSpells()
	local shown = {}
	for _, sp in ipairs(page.spells) do
		if state.filter == "" or sp.name:lower():find(state.filter, 1, true) then shown[#shown + 1] = sp end
	end
	local cls = _G.LOCALIZED_CLASS_NAMES_MALE and c.class and _G.LOCALIZED_CLASS_NAMES_MALE[c.class] or ""
	page.spellCount:SetText(L.MAC_SPELL_COUNT:format(cls, #page.spells))
	state.offset = math.max(0, math.min(state.offset, #shown - MAX_SPELLS))
	for _, r in ipairs(page.spellRows) do r:Hide() end
	for k = 1, math.min(MAX_SPELLS, #shown - state.offset) do
		local sp = shown[state.offset + k]
		local r = spellRow(k)
		r.sp = sp
		local sel = not state.imp and state.spell ~= nil and state.spell.name == sp.name
		local inSeq = false
		for _, s in ipairs((state.spell and not state.imp) and seqOf() or {}) do
			if s.name == sp.name then inSeq = true end
		end
		r.sel:SetShown(sel or inSeq)
		r.bar:SetShown(sel)
		r.icon:SetItem(sp.icon, c.class or "line2")
		r.name:SetText(sp.name)
		r.name:SetTextColor(T:RGB(sel and "white" or "text"))
		local kind = sp.kind == "help" and L.MAC_KIND_HELP or (sp.kind == "harm" and L.MAC_KIND_HARM or nil)
		r.sub:SetText((sp.sub and sp.sub ~= "" and kind) and (sp.sub .. " · " .. kind) or (sp.sub ~= "" and sp.sub or kind or ""))
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -(TOP + 58 + (k - 1) * SPELL_H))
		r:Show()
	end
	-- nouvelle macro
	local sp = (not state.imp) and state.spell or nil
	page.none:SetShown(sp == nil and not state.imp)
	for _, k in ipairs({ "bigIcon", "spellName", "spellSub", "targetsLabel", "targetsNote", "targetsLine",
		"previewLabel", "previewLine", "preview", "nameLabel", "nameFrame", "nameMax", "save", "add", "addHint" }) do
		page[k]:SetShown(sp ~= nil)
	end
	for _, r in ipairs(page.seqRows) do r:Hide() end
	for _, r in ipairs(page.targetRows) do r:Hide() end
	for _, r in ipairs(page.optRows) do r:Hide() end
	page.cancel:SetShown(sp ~= nil and state.editing ~= nil)
	if sp then
		page.bigIcon:SetItem(sp.icon, c.class or "line2")
		page.spellName:SetText(sp.name)
		local kindText = sp.kind == "help" and L.MAC_KIND_HELP_LONG or (sp.kind == "harm" and L.MAC_KIND_HARM_LONG
			or L.MAC_KIND_ANY_LONG)
		page.spellSub:SetText(kindText .. " · " .. L.MAC_BEST_RANK)
		page.targetsNote:SetText(sp.kind == "help" and L.MAC_FIRST_HELP or L.MAC_FIRST)
		-- plusieurs sorts : une ligne par sort à la place du grand en-tête
		local seq = seqOf()
		local multi = #seq > 1
		for _, k in ipairs({ "bigIcon", "spellName", "spellSub" }) do page[k]:SetShown(not multi) end
		local y = TOP + 68
		if multi then
			y = TOP + 24
			for i, s in ipairs(seq) do
				local r = seqRow(i)
				r.i = i
				local main = s == sp
				r.icon:SetItem(s.icon, c.class or "line2")
				r.name:SetText(s.name)
				local sub
				if main then
					sub = L.MAC_SEQ_MAIN
				else
					sub = (M:SameTargets(s.kind, sp.kind) and L.MAC_SEQ_SAME or (s.kind == "any" and L.MAC_SEQ_FREE
						or L.MAC_SEQ_OWN)) .. " · " .. (i == 1 and L.MAC_SEQ_FIRST or L.MAC_SEQ_AFTER)
				end
				r.sub:SetText(sub)
				r.del:SetShown(not main)
				r.up:SetEnabled(i > 1)
				r.down:SetEnabled(i < #seq)
				r.up.text:SetTextColor(T:RGB(i > 1 and "text2" or "line2"))
				r.down.text:SetTextColor(T:RGB(i < #seq and "text2" or "line2"))
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", BX, -y)
				r:Show()
				y = y + SEQ_H
			end
			y = y + 8
		end
		page.add:SetShown(#seq < MAX_SEQ)
		page.addHint:SetShown(#seq < MAX_SEQ)
		page.add:ClearAllPoints()
		page.add:SetPoint("TOPLEFT", BX, -y)
		page.add.text:SetText(state.adding and L.MAC_ADD_PICK or L.MAC_ADD)
		page.add:SetWidth(math.ceil(page.add.text:GetStringWidth()) + 4)
		page.addHint:SetText(state.adding and "" or L.MAC_ADD_HINT)
		y = y + 24
		page.targetsLabel:ClearAllPoints()
		page.targetsLabel:SetPoint("TOPLEFT", BX, -y)
		page.targetsNote:ClearAllPoints()
		page.targetsNote:SetPoint("TOPRIGHT", page, "TOPLEFT", BX + BW, -(y - 1))
		page.targetsLine:ClearAllPoints()
		page.targetsLine:SetPoint("TOPLEFT", BX, -(y + 16))
		y = y + 22
		local rowH = multi and 34 or TARGET_H
		local n = 0
		for i, t in ipairs(state.order) do
			-- un sort d'ennemi ne vise jamais soi-même : la ligne n'est pas proposée
			if #M:Usable({ t }, sp.kind) > 0 then
				local r = targetRow(i)
				r.key, r.i = t, i
				local on = state.on[t] == true
				if on then n = n + 1 end
				r.num:SetText(on and tostring(n) or "-")
				r.num:SetTextColor(T:RGB(on and "accent" or "text3"))
				r.name:SetText(L["MAC_T_" .. t:upper()])
				r.name:SetTextColor(T:RGB(on and "text" or "text3"))
				r.sub:SetText(L["MAC_T_" .. t:upper() .. "_SUB_" .. (sp.kind == "harm" and "HARM" or (sp.kind == "help" and "HELP" or "ANY"))])
				r.switch:SetChecked(on)
				r.up:SetEnabled(i > 1)
				r.down:SetEnabled(i < #state.order)
				r.up.text:SetTextColor(T:RGB(i > 1 and "text2" or "line2"))
				r.down.text:SetTextColor(T:RGB(i < #state.order and "text2" or "line2"))
				r:SetHeight(rowH)
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", BX, -y)
				r:Show()
				y = y + rowH
			end
		end
		-- attaque auto, familier (sort d'ennemi, classes concernées)
		for _, r in ipairs(page.optRows) do r:Hide() end
		for k, o in ipairs(OPTS) do
			if offered(o.key) then
				local r = optRow(k)
				r.key = o.key
				local on = state.opts[o.key] == true
				r.name:SetText(L["MAC_O_" .. o.key:upper()])
				r.name:SetTextColor(T:RGB(on and "text" or "text3"))
				r.sub:SetText(L["MAC_O_" .. o.key:upper() .. "_SUB"])
				r.switch:SetChecked(on)
				r:SetHeight(rowH)
				r:ClearAllPoints()
				r:SetPoint("TOPLEFT", BX, -y)
				r:Show()
				y = y + rowH
			end
		end
		-- aperçu
		local targets = M:Usable(chosenTargets(), sp.kind)
		page.previewLabel:ClearAllPoints()
		page.previewLabel:SetPoint("TOPLEFT", BX, -(y + 18))
		page.previewLine:ClearAllPoints()
		page.previewLine:SetPoint("TOPLEFT", BX, -(y + 34))
		page.preview:ClearAllPoints()
		page.preview:SetPoint("TOPLEFT", BX, -(y + 42))
		page.previewText:SetText(currentBody(targets))
		page.preview:SetHeight(math.ceil(page.previewText:GetStringHeight()) + 18)
		y = y + 42 + page.preview:GetHeight() + 18
		-- nom : proposé tant que le joueur n'en a pas tapé un
		if not state.named then page.nameBox:SetText(M:DefaultName(sp.name, targets, words())) end
		page.nameLabel:ClearAllPoints()
		page.nameLabel:SetPoint("TOPLEFT", BX, -(y + 5))
		page.nameFrame:ClearAllPoints()
		page.nameFrame:SetPoint("TOPLEFT", BX + 50, -y)
		page.nameMax:ClearAllPoints()
		page.nameMax:SetPoint("LEFT", page.nameFrame, "RIGHT", 8, 0)
		y = y + 44
		-- bouton : créer, ou enregistrer la macro qu'on modifie ; grisé en combat
		page.save.label:SetText(state.editing and L.MAC_SAVE or L.MAC_CREATE)
		page.save:SetWidth(math.ceil(page.save.label:GetStringWidth()) + 28)
		page.save:ClearAllPoints()
		page.save:SetPoint("TOPRIGHT", page, "TOPLEFT", BX + BW, -y)
		-- plus de place dans le jeu : la macro est gardée dans Hydre (0.7.95), le bouton reste
		local why = inCombat() and L.MAC_COMBAT or nil
		page.save.why = why
		page.save:SetAlpha(why and 0.4 or 1)
		page.save:SetEnabled(why == nil)
		page.cancel:ClearAllPoints()
		page.cancel:SetPoint("RIGHT", page.save, "LEFT", -14, 0)
	end
	-- créées par Hydre
	local list = made()
	local nPlaces, mine = places(list)
	page.madeCount:SetText(L.MAC_MADE_N:format(#list, mine))
	page.madeNone:SetShown(#list == 0)
	for _, f in ipairs({ page.inGame, page.places, page.offHint }) do f:SetShown(#list > 0) end
	page.places:SetText(L.MAC_PLACES:format(mine, nPlaces))
	local first = TOP + 26 + 24
	page.madeOffset = math.max(0, math.min(page.madeOffset or 0, #list - MAX_MADE))
	for _, r in ipairs(page.madeRows) do r:Hide() end
	local shownMade = math.min(#list - page.madeOffset, MAX_MADE)
	for i = 1, shownMade do
		local e = list[page.madeOffset + i]
		local r = madeRow(i)
		r.e = e
		local off = e.off == true
		r.check.mark:SetShown(not off)
		r.check.bg:SetColorTexture(T:RGB(off and "tile" or "accent"))
		r.check:SetBorderColor(off and "line2" or "accent")
		r.check:SetAlpha(off and charMacros() >= M.CHAR_MAX and 0.4 or 1)
		local okT, icon = call(_G.C_Spell and _G.C_Spell.GetSpellTexture, e.spellID)
		r.icon:SetItem(okT and readable(icon) or e.icon, c.class or "line2")
		r.icon:SetAlpha(off and 0.5 or 1)
		r.name:SetText(e.name)
		r.name:SetTextColor(T:RGB(state.editing == e.name and "white" or (off and "text2" or "text")))
		local sub = #(e.targets or {}) > 0 and M:Summary(e.targets, words()) or e.spell
		if type(e.seq) == "table" and #e.seq > 1 then sub = sub .. " · " .. L.MAC_MULTI_N:format(#e.seq - 1) end
		r.sub:SetText(sub)
		fit(r.sub, 870 - CX - 124)
		local confirm = state.confirm == e.name
		r.del.text:SetText(confirm and L.MAC_DELETE_SURE or L.MAC_DELETE)
		r.del.color = confirm and "loss" or "text3"
		r.del.text:SetTextColor(T:RGB(r.del.color))
		r.del:SetWidth(math.ceil(r.del.text:GetStringWidth()) + 4)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", CX, -(first + (i - 1) * MADE_H))
		r:SetPoint("TOPRIGHT", page, "TOPLEFT", 870, -(first + (i - 1) * MADE_H))
		r:Show()
	end
	local hidden = #list - shownMade
	page.madeMore:SetShown(hidden > 0)
	page.madeMore:SetText(L.MAC_MORE:format(hidden))
	page.madeMore:ClearAllPoints()
	page.madeMore:SetPoint("TOP", page, "TOPLEFT", (CX + 870) / 2, -(first + shownMade * MADE_H + 4))
	-- vue « Améliorer »
	if state.imp and macroIndex(state.imp.name) == 0 then state.imp = nil end -- supprimée dans le jeu entre-temps
	if state.imp then drawImprove(c) else page.imp:Hide() end
	page.newLabel:SetText(T:SmallCaps(state.imp and L.MAC_IMP_TITLE or L.MAC_NEW))
	-- autres macros du perso (0.7.87)
	local y = first + math.max(shownMade, 1) * MADE_H + (hidden > 0 and 40 or 22)
	local rest = others(list)
	page.othersLabel:ClearAllPoints()
	page.othersLabel:SetPoint("TOPLEFT", CX, -y)
	page.othersCount:ClearAllPoints()
	page.othersCount:SetPoint("TOPRIGHT", page, "TOPLEFT", 870, -(y - 1))
	page.othersCount:SetText(tostring(#rest))
	page.othersLine:ClearAllPoints()
	page.othersLine:SetPoint("TOPLEFT", CX, -(y + 16))
	local show = #rest > 0
	page.othersLabel:SetShown(show)
	page.othersCount:SetShown(show)
	page.othersLine:SetShown(show)
	y = y + 26
	local bottom = page:GetHeight() > 0 and page:GetHeight() or 520
	for _, r in ipairs(page.otherRows) do r:Hide() end
	for i, o in ipairs(rest) do
		if y + MADE_H > bottom then break end
		local r = otherRow(i)
		r.o = o
		local sel = state.imp ~= nil and state.imp.name == o.name
		r.sel:SetShown(sel)
		r.bar:SetShown(sel)
		r.icon:SetItem(o.icon, c.class or "line2")
		r.name:SetText(o.name)
		r.name:SetTextColor(T:RGB(sel and "white" or "text"))
		r.sub:SetText(o.ideas > 0 and L.MAC_IDEAS:format(o.ideas) or L.MAC_IDEAS_NONE)
		fit(r.sub, 870 - CX - 100)
		r.go.text:SetText(o.ideas > 0 and L.MAC_IMPROVE or L.MAC_EDIT)
		r.go.color = o.ideas > 0 and "accent" or "text3"
		r.go.text:SetTextColor(T:RGB(r.go.color))
		r.go:SetWidth(math.ceil(r.go.text:GetStringWidth()) + 4)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", CX, -y)
		r:SetPoint("TOPRIGHT", page, "TOPLEFT", 870, -y)
		r:Show()
		y = y + MADE_H
	end
end

module = Hydre:RegisterModule({
	key = "macros",
	name = L.MOD_MACROS,
	desc = L.MOD_MACROS_DESC,
	defaultOn = true,
	order = 63,
	defaults = {
		made = {}, -- [clé du perso] = { { name, spell, spellID, targets = { clés }, kind, opts, seq = { noms }, body, icon,
		-- off } } : macros créées par Hydre (seq : plusieurs sorts, 0.7.86 ; off : gardée dans Hydre, hors du jeu, 0.7.95)
	},
	pages = {
		{
			key = "macros",
			label = L.PAGE_MACROS,
			tooltip = L.PAGE_MACROS_TIP,
			group = 4,
			order = 4,
			build = build,
			onShow = function()
				page.spells = nil -- grimoire relu à chaque ouverture
				state.confirm = nil
				refresh()
			end,
		},
	},
	OnEnable = function(self)
		self.db.made = self.db.made or {}
		self:On("UPDATE_MACROS", function() refresh() end)
		self:On("PLAYER_REGEN_DISABLED", function() refresh() end)
		self:On("PLAYER_REGEN_ENABLED", function() refresh() end)
		self:On("SPELLS_CHANGED", function()
			if page then page.spells = nil end
			refresh()
		end)
	end,
})
