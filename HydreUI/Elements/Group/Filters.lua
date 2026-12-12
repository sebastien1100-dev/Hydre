-- HydreUI · Cadres de groupe et de raid : filtres du joueur (docs/maquette-ui-groupe-filtres.png, validée le
-- 12/12/2026), onglet « Filtres » de la page « Groupes ». Par sorte d'effet (soins sur la durée, défensifs, débuffs),
-- des sorts ajoutés (montrés en plus) et retirés (jamais montrés), tapés par leur nom ou leur n° ; un sort est
-- dans une seule colonne ; un interrupteur le coupe sans l'enlever. Un nom a un n° par rang :
-- tous gardés ; HydreUI parcourt une fois les n° de sorts du jeu, hors combat, un peu à chaque image, et garde le
-- résultat dans la sauvegarde (HydreUIDB.spellNames). Les conteneurs d'effets du jeu reçoivent ces n°
-- (includeSpellIDs, excludeSpellIDs : GL.BuffGroups, GL.DebuffGroups) ; groupe et raid suivent aussitôt (hors
-- combat). Commun au groupe et au raid ; rangé dans les réglages de l'élément « groupe ».
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local GL = UI.GroupLogic

local CreateFrame = _G.CreateFrame
local InCombatLockdown = _G.InCombatLockdown

local FL = { version = 0 }
UI.GroupFilters = FL

local KINDS = { "hots", "def", "deb" }
local SCAN_MAX = 1500000 -- n° de sorts parcourus (ceux de Forever vont au-delà de 1 300 000)
local BUDGET_MS = 6      -- temps pris à chaque image

local function spellName(id)
	local CS = _G.C_Spell
	local ok, n = pcall(CS and CS.GetSpellName or _G.GetSpellInfo, id)
	if ok and type(n) == "string" then return n end
end

local function spellIcon(id)
	local CS = _G.C_Spell
	local ok, t = pcall(CS and CS.GetSpellTexture, id)
	if ok then return t end
end

---------------------------------------------------------------------------
-- Données : listes (réglages de l'élément « groupe ») et n° trouvés (sauvegarde, par nom)
---------------------------------------------------------------------------
local function data()
	local s = UI.db.settings.groupe
	if type(s) ~= "table" then
		s = {}
		UI.db.settings.groupe = s
	end
	if type(s.filters) ~= "table" then s.filters = {} end
	for _, k in ipairs(KINDS) do
		local f = s.filters[k]
		if type(f) ~= "table" then
			f = {}
			s.filters[k] = f
		end
		f.add = type(f.add) == "table" and f.add or {}
		f.del = type(f.del) == "table" and f.del or {}
		-- coupés sans être enlevés : { add = { [nom] = true }, del = { ... } }
		f.off = type(f.off) == "table" and f.off or {}
		f.off.add = type(f.off.add) == "table" and f.off.add or {}
		f.off.del = type(f.off.del) == "table" and f.off.del or {}
	end
	return s.filters
end

local function cache()
	UI.db.spellNames = type(UI.db.spellNames) == "table" and UI.db.spellNames or {}
	return UI.db.spellNames
end

local listeners = {}
-- fn() : appelée quand les n° filtrés changent (le groupe et le raid refont leurs conteneurs, hors combat)
function FL.OnChange(fn) listeners[#listeners + 1] = fn end

local pageRefresh -- la page, si elle est montrée
local function changed(ids)
	if ids then
		FL.version = FL.version + 1
		for _, fn in ipairs(listeners) do pcall(fn) end
	end
	if pageRefresh then pageRefresh() end
end

-- n° filtrés d'une sorte : { add = { [n°] = true }, del = { [n°] = true } } (noms pas encore trouvés ou coupés :
-- rien)
function FL.Sets(kind)
	local f = data()[kind]
	local c = cache()
	local out = { add = {}, del = {} }
	for side, names in pairs({ add = f.add, del = f.del }) do
		for _, n in ipairs(names) do
			local e = not f.off[side][n] and c[n]
			for _, id in ipairs(e and e.ids or {}) do out[side][id] = true end
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Recherche des rangs : un tour de tous les n°, pour tous les noms en attente à la fois
---------------------------------------------------------------------------
local pending, found, canon = {}, {}, {}
local cursor = 1
local ticker = CreateFrame("Frame")
ticker:Hide()

local function finish()
	local c = cache()
	for n in pairs(pending) do
		c[n] = { name = canon[n], ids = found[n] or {} }
	end
	pending, found, canon = {}, {}, {}
	ticker:Hide()
	changed(true)
end

local lastDraw = 0
ticker:SetScript("OnUpdate", function()
	if InCombatLockdown() then return end -- en combat : en pause
	local stop = _G.debugprofilestop() + BUDGET_MS
	local norm, lower, find = GL.NormName, string.lower, string.find
	while cursor <= SCAN_MAX do
		for id = cursor, math.min(cursor + 499, SCAN_MAX) do
			local name = spellName(id)
			if name then
				-- vite : minuscules ; majuscule accentuée ou espace insécable possibles (octets 194, 195) : la vraie
				-- comparaison
				local n = lower(name)
				if not pending[n] and find(name, "[\194\195]") then n = norm(name) end
				if pending[n] then
					found[n] = found[n] or {}
					found[n][#found[n] + 1] = id
					canon[n] = canon[n] or name
				end
			end
		end
		cursor = cursor + 500
		if _G.debugprofilestop() > stop then break end
	end
	if cursor > SCAN_MAX then
		finish()
	elseif pageRefresh and _G.GetTime() - lastDraw > 0.25 then
		lastDraw = _G.GetTime()
		pageRefresh()
	end
end)

local function search(n)
	if pending[n] then return end
	pending[n] = true
	cursor = 1 -- un nom de plus : le tour reprend du début (les autres aussi)
	found, canon = {}, {}
	ticker:Show()
end

-- Au chargement : les noms d'une liste jamais trouvés (jeu fermé pendant la recherche) sont recherchés
function FL.Resume()
	local c = cache()
	for _, k in ipairs(KINDS) do
		for _, side in ipairs({ "add", "del" }) do
			for _, n in ipairs(data()[k][side]) do
				if not c[n] then search(n) end
			end
		end
	end
end

function FL.Add(kind, side, text)
	-- un n° de sort : son nom (tous les rangs suivent) ; n° inconnu : gardé tel quel, « introuvable »
	local id = tonumber(tostring(text or ""):match("^%s*(%d+)%s*$"))
	local n = GL.NormName(id and spellName(id) or text)
	if n == "" then return end
	local f = data()[kind]
	local list = f[side]
	for _, v in ipairs(list) do
		if v == n then return end
	end
	-- un sort dans une seule colonne : ajouté d'un côté, il quitte l'autre
	local other = side == "add" and "del" or "add"
	for i, v in ipairs(f[other]) do
		if v == n then
			table.remove(f[other], i)
			f.off[other][n] = nil
			break
		end
	end
	list[#list + 1] = n
	if not cache()[n] then search(n) end
	changed(cache()[n] ~= nil)
end

function FL.Remove(kind, side, n)
	local list = data()[kind][side]
	for i, v in ipairs(list) do
		if v == n then
			table.remove(list, i)
			break
		end
	end
	data()[kind].off[side][n] = nil
	changed(true)
end

function FL.IsOn(kind, side, n) return not data()[kind].off[side][n] end

-- coupe ou rallume un sort sans l'enlever de la liste
function FL.SetOn(kind, side, n, on)
	data()[kind].off[side][n] = (not on) and true or nil
	changed(true)
end

---------------------------------------------------------------------------
-- Onglet « Filtres » (UI.GroupFilters.Build, appelé par la page « Groupes »)
---------------------------------------------------------------------------
local COL_W, COL_GAP, ROW = 350, 40, 46
local EDGE = { hots = "label", def = "gold", deb = "loss" }
local BASE = {
	hots = { 139, 17, 41635, 774, 8936, 33763, 974 },
	def = { 642, 498, 1022, 871, 12976, 5277, 31224, 11958, 22812, 19263, 33206 },
}

local function baseIds(kind)
	if kind == "deb" then return {} end
	return GL.SpellSet(kind == "def" and GL.DEFENSIVES or GL.HOTS)
end

local function baseText(kind)
	if kind == "deb" then return L.FL_BASE_DEB end
	local names, seen = {}, {}
	for _, id in ipairs(BASE[kind]) do
		local n = spellName(id)
		if n and not seen[n] then
			seen[n] = true
			names[#names + 1] = n
		end
	end
	return table.concat(names, ", ")
end

-- Une ligne : icône à liseré, nom, d'où viennent ses rangs (ou la recherche), croix pour l'enlever
local function newRow(parent)
	local r = CreateFrame("Frame", nil, parent)
	r:SetSize(COL_W, ROW)
	r.edge = r:CreateTexture(nil, "BACKGROUND")
	r.edge:SetSize(28, 28)
	r.edge:SetPoint("LEFT", 0, 0)
	r.edge:SetColorTexture(1, 1, 1)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetPoint("TOPLEFT", r.edge, "TOPLEFT", 2, -2)
	r.icon:SetPoint("BOTTOMRIGHT", r.edge, "BOTTOMRIGHT", -2, 2)
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.name = Widgets:Text(r, "name", "text")
	r.name:SetPoint("TOPLEFT", r.edge, "TOPRIGHT", 12, 1)
	r.name:SetPoint("RIGHT", -96, 0)
	r.sub = Widgets:Text(r, "small", "text2")
	r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
	r.bar = r:CreateTexture(nil, "ARTWORK")
	r.bar:SetColorTexture(T:RGB("accent"))
	r.bar:SetHeight(2)
	r.track = r:CreateTexture(nil, "BORDER")
	r.track:SetColorTexture(T:RGB("label"))
	r.track:SetSize(90, 2)
	r.bar:SetPoint("LEFT", r.track, "LEFT")
	r.del = Widgets:IconButton(r, T.tex.close, 11, "text2")
	r.del.hoverColor = "white"
	r.del:SetPoint("RIGHT", 0, 0)
	r.on = Widgets:Switch(r)
	r.on:SetPoint("RIGHT", r.del, "LEFT", -14, 0)
	r.on.state:Hide() -- pas de « Activé » écrit : la ligne s'estompe quand il est coupé
	Widgets:SetTooltip(r.on, L.FL_ON, L.FL_ON_TIP)
	r.track:SetPoint("RIGHT", r.on, "LEFT", -12, 0)
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	return r
end

local function fillRow(r, kind, side, n)
	local e = cache()[n]
	r.edge:SetVertexColor(T:RGB(EDGE[kind]))
	r.name:SetText(e and e.name or n)
	r.track:Hide()
	r.bar:Hide()
	r.icon:SetColorTexture(T:RGB("tile"))
	if not e then
		r.sub:SetTextColor(T:RGB("accent"))
		if InCombatLockdown() then
			r.sub:SetText(L.FL_WAIT)
		else
			local pct = math.floor(math.min(1, cursor / SCAN_MAX) * 100)
			r.sub:SetFormattedText(L.FL_BUSY, pct)
			r.track:Show()
			r.bar:SetWidth(math.max(1, 90 * pct / 100))
			r.bar:Show()
		end
	elseif #e.ids == 0 then
		r.sub:SetTextColor(T:RGB("loss"))
		r.sub:SetText(L.FL_NONE)
	else
		local icon = spellIcon(e.ids[1])
		if icon then r.icon:SetTexture(icon) end
		r.sub:SetTextColor(T:RGB("text2"))
		local base, mine = false, false
		local b = baseIds(kind)
		local SB = _G.C_SpellBook
		local isKnown = SB and SB.IsSpellKnown or rawget(_G, "IsPlayerSpell")
		for _, id in ipairs(e.ids) do
			if b[id] then base = true end
			local ok, known = pcall(isKnown, id)
			if ok and known then mine = true end
		end
		local fmt = (side == "del" and base) and L.FL_BASE_N or (mine and L.FL_MINE or L.FL_GAME)
		r.sub:SetFormattedText(fmt, #e.ids)
	end
	local on = FL.IsOn(kind, side, n)
	r.on:SetChecked(on)
	r.on.onChange = function(v) FL.SetOn(kind, side, n, v) end
	local a = on and 1 or 0.4
	r.edge:SetAlpha(a)
	r.icon:SetAlpha(a)
	r.name:SetAlpha(a)
	r.sub:SetAlpha(a)
	r.del:SetScript("OnClick", function() FL.Remove(kind, side, n) end)
	r:Show()
end

-- Une colonne : titre, saisie et bouton « Ajouter », puis la liste
local function column(parent, x, side, kindOf)
	local col = CreateFrame("Frame", nil, parent)
	col:SetPoint("TOPLEFT", parent, "TOPLEFT", x, 0)
	col:SetSize(COL_W, 10)
	col.title = Widgets:Label(col, side == "add" and L.FL_ADDED or L.FL_REMOVED)
	col.title:SetPoint("TOPLEFT", 0, 0)
	col.desc = Widgets:Text(col, "small", "text3")
	col.desc:SetPoint("LEFT", col.title, "RIGHT", 10, 0)
	local line = Widgets:Line(col, "line")
	line:SetPoint("TOPLEFT", 0, -14)
	line:SetWidth(COL_W)
	local box = CreateFrame("EditBox", nil, col)
	box:SetAutoFocus(false)
	box:SetSize(COL_W - 96, 28)
	box:SetPoint("TOPLEFT", 0, -26)
	box:SetTextInsets(8, 8, 0, 0)
	T:Apply(box, "text")
	box:SetTextColor(T:RGB("text"))
	local bg = box:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("tile"))
	Widgets:Border(box, "line2")
	local hint = Widgets:Text(box, "text", "text3", L.FL_PLACEHOLDER)
	hint:SetPoint("LEFT", 8, 0)
	box:SetScript("OnEditFocusGained", function(self) self:SetBorderColor("accent") end)
	box:SetScript("OnEditFocusLost", function(self) self:SetBorderColor("line2") end)
	box:SetScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == "") end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	local function add()
		FL.Add(kindOf(), side, box:GetText())
		box:SetText("")
		box:ClearFocus()
	end
	box:SetScript("OnEnterPressed", add)
	local btn = Widgets:Button(col, L.FL_ADD, true, add)
	btn:SetPoint("TOPRIGHT", 0, -27)
	col.rows = {}
	col.side = side
	return col
end

local function fillColumn(col, kind)
	col.desc:SetText(col.side == "del" and L.FL_REMOVED_DESC or (kind == "deb" and L.FL_ADDED_DEB or L.FL_ADDED_DESC))
	for _, r in ipairs(col.rows) do r:Hide() end
	local y = 66
	for i, n in ipairs(data()[kind][col.side]) do
		local r = col.rows[i] or newRow(col)
		col.rows[i] = r
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", col, "TOPLEFT", 0, -y)
		fillRow(r, kind, col.side, n)
		y = y + ROW
	end
	return y
end

-- frame : le contenu de l'onglet (zone qui défile) ; frame.onHeight(h) : sa hauteur a changé
function FL.Build(frame)
	frame.kind = "hots"
	local choice
	local top = 0
	local base = Widgets:Label(frame, L.FL_BASE)
	local baseText_ = Widgets:Text(frame, "small", "text2")
	baseText_:SetWordWrap(true)
	baseText_:SetJustifyH("LEFT")
	local cols = {}
	local function refresh()
		local h1 = fillColumn(cols[1], frame.kind)
		local h2 = fillColumn(cols[2], frame.kind)
		baseText_:SetText(baseText(frame.kind))
		frame.height = top + math.max(h1, h2) + 12
		if frame.onHeight then frame.onHeight(frame.height) end
	end
	choice = Widgets:Choice(frame, { { "hots", L.HT_SHOW }, { "def", L.HT_DEF }, { "deb", L.DB_SUB } }, function(v)
		frame.kind = v
		refresh()
	end)
	choice:SetPoint("TOPLEFT", 0, -4)
	base:SetPoint("TOPLEFT", 0, -50)
	baseText_:SetPoint("TOPLEFT", 70, -49)
	baseText_:SetWidth(COL_W * 2 + COL_GAP - 70)
	top = 96
	local body = CreateFrame("Frame", nil, frame)
	body:SetPoint("TOPLEFT", 0, -top)
	body:SetSize(COL_W * 2 + COL_GAP, 10)
	local function kindOf() return frame.kind end
	cols[1] = column(body, 0, "add", kindOf)
	cols[2] = column(body, COL_W + COL_GAP, "del", kindOf)
	frame.Refresh = function()
		choice:SetValue(frame.kind)
		pageRefresh = function() if frame:IsVisible() then refresh() end end
		refresh()
	end
	frame:HookScript("OnHide", function() pageRefresh = nil end)
end
