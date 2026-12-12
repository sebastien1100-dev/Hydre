-- Hydre : écran « Réglages » (docs/maquette-reglages.png) : texte, fenêtre, minicarte.
-- Les réglages propres à un module sont dans son propre écran, jamais ici.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame

local ROW_H = 53
local SLIDER_W = 250

local function build(frame)
	local s = Hydre.db.settings
	local y = 26

	local function section(title)
		local label = Widgets:Label(frame, title)
		label:SetPoint("TOPLEFT", 0, -y)
		local line = Widgets:Line(frame, "line")
		line:SetPoint("TOPLEFT", 0, -(y + 14))
		line:SetPoint("TOPRIGHT", 0, -(y + 14))
		y = y + 14
	end

	-- Ligne : titre + explication à gauche, réglage à droite.
	local function row(title, desc, control)
		local r = CreateFrame("Frame", nil, frame)
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r:SetHeight(ROW_H)
		local name = Widgets:Text(r, "name", "text", title)
		name:SetPoint("TOPLEFT", 0, -10)
		local text = Widgets:Text(r, "small", "text2", desc)
		text:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
		local line = Widgets:Line(r, "line")
		line:SetPoint("BOTTOMLEFT")
		line:SetPoint("BOTTOMRIGHT")
		control:SetParent(r)
		control:ClearAllPoints()
		control:SetPoint("RIGHT", 0, 2)
		y = y + ROW_H
	end

	local function gap() y = y + 34 end

	-- Affichage
	section(L.SET_DISPLAY)
	local textSize = Widgets:Slider(frame, {
		min = T.TEXT_MIN, max = T.TEXT_MAX, step = 1, width = SLIDER_W,
		value = T:BaseSize(),
		onChange = function(v) T:SetTextSize(v) end,
	})
	row(L.SET_TEXT_SIZE, L.SET_TEXT_SIZE_DESC, textSize)

	local scale = Widgets:Slider(frame, {
		min = 60, max = 140, step = 5, width = SLIDER_W,
		value = math.floor((s.scale or 1) * 100 + 0.5),
		format = function(v) return L.PERCENT:format(v) end,
		-- appliquée au lâcher : la fenêtre changerait de taille sous la souris pendant le glissé
		onChange = function(v, final)
			if not final then return end
			s.scale = v / 100
			Hydre.Window:ApplyScale()
		end,
	})
	row(L.SET_SCALE, L.SET_SCALE_DESC, scale)

	-- couleur d'Hydre (0.7.46) : turquoise ou couleur de classe ; prise en compte après un /reload
	-- 0.7.112 : le point « /reload en attente » est noté à part, pour qu'un module coupé ou activé ne l'efface pas
	local accentLoaded = s.accentClass and true or false
	local accent = Widgets:Switch(frame, function(checked)
		s.accentClass = checked
		Hydre.Window.accentPending = (checked and true or false) ~= accentLoaded
		Hydre.Modules:UpdatePending()
	end)
	accent:SetChecked(s.accentClass)
	row(L.SET_ACCENT, L.SET_ACCENT_DESC, accent)

	-- Fenêtre
	gap()
	section(L.SET_WINDOW)
	local lock = Widgets:Switch(frame, function(checked) s.locked = checked end)
	lock:SetChecked(s.locked)
	row(L.SET_LOCK, L.SET_LOCK_DESC, lock)

	local center = Widgets:Button(frame, L.SET_CENTER_BTN, false, function() Hydre.Window:ResetPosition() end)
	row(L.SET_CENTER, L.SET_CENTER_DESC, center)

	-- Minicarte
	gap()
	section(L.SET_MINIMAP)
	local minimap = Widgets:Switch(frame, function(checked)
		s.minimap.show = checked
		Hydre.Minimap:Refresh()
	end)
	minimap:SetChecked(s.minimap.show)
	row(L.SET_MINIMAP_BTN, L.SET_MINIMAP_DESC, minimap)


	frame.textSize, frame.scale, frame.lock, frame.minimap, frame.accent = textSize, scale, lock, minimap, accent
end

-- Remet les réglages affichés à jour (ils ont pu changer ailleurs, par exemple en glissant le bouton de minicarte).
local function onShow(frame)
	local s = Hydre.db.settings
	frame.textSize:SetValue(T:BaseSize())
	frame.scale:SetValue(math.floor((s.scale or 1) * 100 + 0.5))
	frame.lock:SetChecked(s.locked)
	frame.minimap:SetChecked(s.minimap.show)
	frame.accent:SetChecked(s.accentClass)
end

Hydre.Window:AddPage({
	key = "settings",
	label = L.PAGE_SETTINGS,
	tooltip = L.PAGE_SETTINGS_TIP,
	group = 100,
	order = 2,
	icon = Hydre.Theme.tex.gear, -- en bas du menu, en icône (maquette docs/maquette-menu-icones.png)
	build = build,
	onShow = onShow,
})
