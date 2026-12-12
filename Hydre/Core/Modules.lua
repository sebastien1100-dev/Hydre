-- Hydre : registre des modules et écran « Modules » (docs/maquette-modules.png).
--
-- Un module se déclare ainsi (fichier Modules/<Nom>/<Nom>.lua) :
--   Hydre:RegisterModule({
--     key = "personnages", name = L.X, desc = L.Y,   -- clé unique, nom et phrase affichés
--     defaultOn = true,          -- actif à la première connexion
--     needsReload = false,       -- true : un changement ne s'applique qu'après un /reload
--     devOnly = false,           -- true : visible seulement en mode développeur
--     order = 10,                -- place dans l'écran Modules
--     defaults = { … },          -- réglages du module (self.db), rangés dans HydreDB.moduleSettings[key]
--     pages = { { key, label, tooltip, group, order, build, onShow }, … },  -- rubriques du menu
--     OnEnable = function(self) end,   -- crée ses cadres, s'inscrit : self:On("EVENEMENT", fonction)
--     OnDisable = function(self) end,  -- rend au jeu ce qu'il a changé
--   })
-- Un module coupé ne crée rien, ne s'inscrit à rien et ses rubriques disparaissent du menu.
-- Ses inscriptions (self:On) sont toutes retirées automatiquement quand il est coupé.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local CallErrorHandler = _G.CallErrorHandler

local Modules = {}
Hydre.Modules = Modules

local list, byKey = {}, {}

---------------------------------------------------------------------------
-- Méthodes offertes à chaque module
---------------------------------------------------------------------------
local Proto = {}
Proto.__index = Proto

function Proto:On(event, fn) Hydre:On(event, self, fn) end
function Proto:Off(event) Hydre:Off(event, self) end
function Proto:Print(...) Hydre:Print(...) end
function Proto:IsRunning() return self.running end

---------------------------------------------------------------------------
-- Registre
---------------------------------------------------------------------------
function Hydre:RegisterModule(def)
	assert(type(def) == "table" and def.key and def.name, "Hydre:RegisterModule : key, name")
	assert(not byKey[def.key], "Hydre:RegisterModule : clé déjà prise : " .. tostring(def.key))
	local m = setmetatable(def, Proto)
	m.running = false
	byKey[m.key] = m
	list[#list + 1] = m
	if Hydre.ready then Modules:Start(m) end -- déclaré après la connexion
	return m
end

function Modules:Get(key) return byKey[key] end

-- Modules montrés dans l'écran (ceux du mode développeur seulement s'il est actif), dans l'ordre.
function Modules:List()
	local out = {}
	for _, m in ipairs(list) do
		if not m.devOnly or Hydre.db.dev then out[#out + 1] = m end
	end
	table.sort(out, function(a, b)
		local oa, ob = a.order or 50, b.order or 50
		if oa ~= ob then return oa < ob end
		return a.key < b.key
	end)
	return out
end

-- Ce que le joueur a choisi (interrupteur).
function Modules:IsWanted(m)
	local v = Hydre.db.modules[m.key]
	if v == nil then v = m.defaultOn and true or false end
	return v
end

-- Ce qui doit tourner : le choix du joueur, sauf module de développement hors mode développeur.
function Modules:ShouldRun(m)
	if m.devOnly and not Hydre.db.dev then return false end
	return self:IsWanted(m)
end

-- Module « /reload » dont le choix diffère de ce qui a été chargé.
-- Un module de développement caché (mode développeur coupé) n'est jamais « en attente » : il ne se voit pas
-- dans l'écran, il serait impossible de comprendre pourquoi la flèche est turquoise.
function Modules:IsPending(m)
	if m.devOnly and not Hydre.db.dev then return false end
	return m.needsReload and self:ShouldRun(m) ~= m.loadedOn
end

---------------------------------------------------------------------------
-- Activation
---------------------------------------------------------------------------
local function addPages(m)
	for _, p in ipairs(m.pages or {}) do
		p.module = m
		Hydre.Window:AddPage(p)
	end
end

local function removePages(m)
	for _, p in ipairs(m.pages or {}) do
		Hydre.Window:RemovePage(p.key)
	end
end

function Modules:Enable(m)
	if m.running then return true end
	m.db = Hydre.DB:ModuleSettings(m.key, m.defaults)
	if m.OnEnable then
		local ok, err = pcall(m.OnEnable, m)
		if not ok then
			-- 0.7.113 : ce qui a été posé avant l'erreur est rendu (OnDisable, ses propres erreurs tues :
			-- le module n'est qu'à moitié prêt)
			if m.OnDisable then pcall(m.OnDisable, m) end
			Hydre:OffAll(m)
			m.failed = true
			Hydre:Print(L.MODULE_ERROR, m.name, tostring(err))
			return false
		end
	end
	m.running, m.failed = true, nil
	addPages(m)
	return true
end

function Modules:Disable(m)
	if not m.running then return end
	removePages(m)
	if m.OnDisable then
		local ok, err = pcall(m.OnDisable, m)
		if not ok then CallErrorHandler(err) end
	end
	Hydre:OffAll(m)
	m.running = false
end

function Modules:Start(m)
	m.loadedOn = self:ShouldRun(m)
	if m.loadedOn then self:Enable(m) end
end

function Modules:UpdatePending()
	local any = Hydre.Window.accentPending and true or false
	for _, m in ipairs(list) do
		if self:IsPending(m) then any = true break end
	end
	Hydre.Window:SetReloadPending(any)
end

-- Applique les choix sans /reload pour les modules qui le permettent.
function Modules:Apply()
	for _, m in ipairs(list) do
		if not m.needsReload then
			if not self:ShouldRun(m) then
				m.failed = nil -- coupé : on pourra retenter au prochain allumage
				self:Disable(m)
			elseif not m.failed then
				self:Enable(m)
			end
		end
	end
	self:UpdatePending()
	Hydre:Fire("HYDRE_MODULES_CHANGED")
end

function Modules:SetWanted(key, on)
	if not byKey[key] then return end
	Hydre.db.modules[key] = on and true or false
	self:Apply()
end

Hydre:On("HYDRE_READY", "Hydre.Modules", function()
	for _, m in ipairs(list) do Modules:Start(m) end
	Modules:UpdatePending()
	Hydre:Fire("HYDRE_MODULES_CHANGED")
end)

Hydre:On("HYDRE_DEV_CHANGED", "Hydre.Modules", function()
	Modules:Apply()
end)

---------------------------------------------------------------------------
-- Écran « Modules »
---------------------------------------------------------------------------
local ROW_H = 53
local LIST_TOP = 40 -- trait sous l'en-tête des colonnes

local screen

local function reloadTag(parent)
	local f = CreateFrame("Frame", nil, parent)
	local text = Widgets:Label(f, L.RELOAD_TAG)
	text:SetPoint("CENTER", 0, 0)
	f:SetSize(text:GetStringWidth() + 14, 15)
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local t = f:CreateTexture(nil, "BORDER")
		t:SetColorTexture(T:RGB("line2"))
		if side == "TOP" or side == "BOTTOM" then
			t:SetHeight(1)
			t:SetPoint(side .. "LEFT")
			t:SetPoint(side .. "RIGHT")
		else
			t:SetWidth(1)
			t:SetPoint("TOP" .. side)
			t:SetPoint("BOTTOM" .. side)
		end
	end
	return f
end

local function makeRow(parent)
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(ROW_H)
	row.name = Widgets:Text(row, "name", "text")
	row.name:SetPoint("TOPLEFT", 0, -10)
	row.desc = Widgets:Text(row, "small", "text2")
	row.desc:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
	row.tag = reloadTag(row)
	row.tag:SetPoint("LEFT", row.name, "RIGHT", 11, 0)
	Widgets:SetTooltip(row.tag, L.RELOAD_TAG_TITLE, L.RELOAD_TAG_TEXT, "ANCHOR_BOTTOM")
	row.switch = Widgets:Switch(row, function(checked)
		Modules:SetWanted(row.key, checked)
	end)
	row.switch:SetPoint("RIGHT", 0, 2)
	local line = Widgets:Line(row, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	return row
end

local function refresh()
	if not (screen and screen:IsVisible()) then return end
	local mods = Modules:List()
	for _, row in ipairs(screen.rows) do row:Hide() end
	for _, ln in ipairs(screen.pending) do ln:Hide() end

	screen.empty:SetShown(#mods == 0)
	local y = LIST_TOP
	for i, m in ipairs(mods) do
		local row = screen.rows[i]
		if not row then
			row = makeRow(screen)
			screen.rows[i] = row
		end
		row.key = m.key
		local wanted = Modules:IsWanted(m)
		row.name:SetText(m.name)
		row.desc:SetText(m.desc or "")
		row.name:SetTextColor(T:RGB(wanted and "text" or "text2"))
		row.desc:SetTextColor(T:RGB(wanted and "text2" or "text3"))
		row.tag:SetShown(m.needsReload and true or false)
		row.switch:SetChecked(wanted)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -y)
		row:SetPoint("TOPRIGHT", 0, -y)
		row:Show()
		y = y + ROW_H
	end

	-- changements en attente d'un /reload
	y = y + 22
	local n = 0
	for _, m in ipairs(mods) do
		if Modules:IsPending(m) then
			n = n + 1
			local ln = screen.pending[n]
			if not ln then
				ln = CreateFrame("Frame", nil, screen)
				ln:SetSize(10, 16)
				ln.dot = ln:CreateTexture(nil, "OVERLAY")
				ln.dot:SetTexture(T.tex.dot)
				ln.dot:SetSize(5, 5)
				ln.dot:SetPoint("LEFT", 0, 0)
				ln.dot:SetVertexColor(T:RGB("accent"))
				ln.text = Widgets:Text(ln, "text", "text")
				ln.text:SetPoint("LEFT", 13, 0)
				screen.pending[n] = ln
			end
			ln.text:SetText((Modules:ShouldRun(m) and L.PENDING_ON or L.PENDING_OFF):format(m.name))
			ln:ClearAllPoints()
			ln:SetPoint("TOPLEFT", 0, -y)
			ln:Show()
			y = y + 20
		end
	end
	screen.hint:ClearAllPoints()
	screen.hint:SetPoint("TOPLEFT", 13, -(y + 2))
	screen.hint:SetShown(n > 0)
end

local function build(frame)
	screen = frame
	frame.rows, frame.pending = {}, {}

	local colName = Widgets:Label(frame, L.MODULES_COL_NAME)
	colName:SetPoint("TOPLEFT", 0, -26)
	local colState = Widgets:Label(frame, L.MODULES_COL_STATE)
	colState:SetPoint("TOPRIGHT", 0, -26)
	local line = Widgets:Line(frame, "line")
	line:SetPoint("TOPLEFT", 0, -LIST_TOP)
	line:SetPoint("TOPRIGHT", 0, -LIST_TOP)

	frame.empty = Widgets:Text(frame, "small", "text3", L.MODULES_EMPTY)
	frame.empty:SetPoint("TOPLEFT", 0, -(LIST_TOP + 20))

	frame.hint = Widgets:Text(frame, "small", "text3", L.PENDING_HINT)

end

Hydre:On("HYDRE_MODULES_CHANGED", "Hydre.Modules.Screen", refresh)
Hydre:On("HYDRE_DEV_CHANGED", "Hydre.Modules.Screen", refresh)

Hydre.Window:AddPage({
	key = "modules",
	label = L.PAGE_MODULES,
	tooltip = L.PAGE_MODULES_TIP,
	group = 100,
	order = 1,
	icon = Hydre.Theme.tex.puzzle, -- en bas du menu, en icône (maquette docs/maquette-menu-icones.png)
	build = build,
	onShow = refresh,
})
