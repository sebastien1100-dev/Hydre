-- HydreUI : rubrique « Réglages » (roue dentée en bas du menu, comme dans Hydre) et Scaling : taille de toute
-- l'interface du jeu, au-delà des bornes de son propre réglage (0,64 à 1,15) : « pixel parfait » (768 / hauteur de
-- l'écran) ou une valeur choisie (demande du joueur, 09/12/2026 ; élément « Échelle de l'interface » en 0.4.1 à
-- 0.4.3, passé dans les Réglages en 0.5.0). Réglage dans HydreUIDB.scale = { on, value } ; l'échelle d'avant est
-- rendue quand on le coupe. Jamais changée en combat (cadres protégés redimensionnés).
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local Logic = UI.ScaleLogic

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent

local Scale = {}
UI.Scale = Scale

local original -- échelle du jeu avant la nôtre, rendue quand le Scaling est coupé

local function db() return UI.db.scale end

-- Taille de l'écran en pixels : par la fonction du jeu, sinon ses CVars de résolution, sinon la taille de
-- l'interface multipliée par son échelle. Inconnue : nil (rien n'est changé ; avant 0.4.2, 1 par défaut sortait la
-- barre d'XP de l'écran).
function Scale:ScreenSize()
	local fn = _G.GetPhysicalScreenSize
	if fn then
		local ok, w, h = pcall(fn)
		if ok and type(w) == "number" and type(h) == "number" and h > 0 then return w, h end
	end
	local C = _G.C_CVar
	for _, name in ipairs({ "gxFullscreenResolution", "gxWindowedResolution" }) do
		local ok, v = pcall(C and C.GetCVar or _G.GetCVar, name)
		local w, h = Logic.ParseResolution(ok and v or nil)
		if w then return w, h end
	end
	local ok, w, h, s = pcall(function()
		return _G.GetScreenWidth(), _G.GetScreenHeight(), UIParent:GetEffectiveScale()
	end)
	if ok and type(h) == "number" and h > 0 and type(s) == "number" and s > 0 then
		return math.floor(w * s + 0.5), math.floor(h * s + 0.5)
	end
	return nil, nil
end

-- Échelle voulue : « pixel » (pixel parfait pour cet écran) ou un nombre ; nil : écran inconnu, rien à changer.
function Scale:Wanted()
	local v = db().value
	if v == "pixel" then
		local _, h = self:ScreenSize()
		return Logic.PixelPerfect(h)
	end
	v = tonumber(v) or 1
	return math.max(Logic.MIN, math.min(Logic.MAX, v))
end

local function apply()
	if db().on then
		if not original then original = UIParent:GetScale() end
		local v = Scale:Wanted()
		if v and math.abs(UIParent:GetScale() - v) > 0.001 then UIParent:SetScale(v) end
	elseif original then
		UIParent:SetScale(original) -- coupé : l'échelle d'avant est rendue
		original = nil
	end
end

function Scale:Apply()
	UI:AfterCombat(apply)
end

-- Le jeu remet sa propre échelle quand on change la sienne ou la taille de la fenêtre : la nôtre est reposée.
UI:On("UI_SCALE_CHANGED", "HydreUI.Scale", function() if db().on then Scale:Apply() end end)
UI:On("DISPLAY_SIZE_CHANGED", "HydreUI.Scale", function() if db().on then Scale:Apply() end end)
UI:On("PLAYER_LOGIN", "HydreUI.Scale", function()
	UI:Off("PLAYER_LOGIN", "HydreUI.Scale")
	if db().on then Scale:Apply() end
end)

---------------------------------------------------------------------------
-- Rubrique « Réglages »
---------------------------------------------------------------------------
local ROW_W = 700 -- toute la largeur : les cinq choix ne cachent pas l'explication (capture du joueur, 0.4.3)

local function showPage(frame)
	local c, s = frame.c, db()
	local w, h = Scale:ScreenSize()
	c.on:SetChecked(s.on)
	c.screen:SetText(w and L.SCALE_SCREEN_FMT:format(w, h) or "?")
	c.presets:SetValue(s.value)
	c.slider:SetValue((Scale:Wanted() or UIParent:GetScale()) * 100)
	-- coupé : les valeurs restent réglables, en plus discret
	for _, r in ipairs(c.rows) do r:SetAlpha(s.on and 1 or 0.5) end
end

local function buildPage(frame)
	local rows = Widgets:Rows(frame, ROW_W)
	local c = { rows = {} }
	frame.c = c
	local function changed(v)
		db().value = v
		Scale:Apply()
		showPage(frame)
	end

	rows:Section(L.SCALE_SEC)
	c.on = Widgets:Switch(frame, function(checked)
		db().on = checked
		Scale:Apply()
		showPage(frame)
	end)
	rows:Row(L.SCALE_ON, L.SCALE_ON_DESC, c.on)

	local screenRow = rows:Row(L.SCALE_SCREEN, L.SCALE_SCREEN_DESC, CreateFrame("Frame", nil, frame))
	c.screen = Widgets:Text(screenRow, "text", "text")
	c.screen:SetPoint("RIGHT", 0, 0)
	c.rows[#c.rows + 1] = screenRow

	-- premier choix : « pixel parfait · 0,53 », calculé pour cet écran
	local _, h = Scale:ScreenSize()
	local pp = Logic.PixelPerfect(h)
	local items = { { "pixel", L.SCALE_PIXEL:format(pp and Logic.Format(pp) or "?") } }
	for _, v in ipairs(Logic.PRESETS) do items[#items + 1] = { v, Logic.Format(v) } end
	c.presets = Widgets:Choice(frame, items, changed)
	c.rows[#c.rows + 1] = rows:Row(L.SCALE_PRESETS, L.SCALE_PRESETS_DESC, c.presets)

	c.slider = Widgets:Slider(frame, {
		min = Logic.MIN * 100, max = Logic.MAX * 100, step = 1, width = 170,
		format = function(v) return Logic.Format(v / 100) end,
		-- posée au lâcher : l'interface changerait de taille sous la souris pendant le glissé
		onChange = function(v, final)
			if final then changed(Logic.Round(v / 100)) end
		end,
	})
	c.rows[#c.rows + 1] = rows:Row(L.SCALE_VALUE, L.SCALE_VALUE_DESC, c.slider)
end

UI.Window:AddPage({
	key = "settings",
	label = L.PAGE_SETTINGS,
	tooltip = L.PAGE_SETTINGS_TIP,
	title = L.PAGE_SETTINGS,
	subtitle = L.PAGE_SETTINGS_SUB,
	order = 2,
	icon = T.tex.gear, -- en bas du menu, comme dans Hydre
	build = buildPage,
	onShow = showPage,
})
