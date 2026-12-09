-- HydreUI · Échelle de l'interface (demande du joueur, 09/12/2026) : taille de toute l'interface du jeu, au-delà des
-- bornes de son propre réglage (0,64 à 1,15) : « pixel parfait » (768 / hauteur de l'écran) ou une valeur choisie.
-- L'échelle d'avant est rendue quand l'élément est coupé. Jamais en combat (cadres protégés redimensionnés).
local UI = _G.HydreUI
local L = UI.L
local Widgets = UI.Widgets
local Logic = UI.UIScaleLogic

local UIParent = _G.UIParent

local el -- l'élément déclaré plus bas
local original -- échelle du jeu avant la nôtre, rendue quand l'élément est coupé

local function S() return el:Settings() end

-- Taille de l'écran en pixels : par la fonction du jeu, sinon ses CVars de résolution, sinon la taille de
-- l'interface multipliée par son échelle. Inconnue : nil (rien n'est changé).
local function screenSize()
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
local function wanted()
	local v = S().scale
	if v == "pixel" then
		local _, h = screenSize()
		return Logic.PixelPerfect(h)
	end
	v = tonumber(v) or 1
	return math.max(Logic.MIN, math.min(Logic.MAX, v))
end

local function apply()
	if not el.on then return end
	if not original then original = UIParent:GetScale() end
	local v = wanted()
	if v and math.abs(UIParent:GetScale() - v) > 0.001 then UIParent:SetScale(v) end
end

-- Le jeu remet sa propre échelle quand on change la sienne ou la taille de la fenêtre : la nôtre est reposée.
local function reapply()
	UI:AfterCombat(apply)
end

---------------------------------------------------------------------------
-- Rubrique « Échelle de l'interface »
---------------------------------------------------------------------------
local ROW_W = 560

local function showPage(frame)
	local c = frame.c
	local w, h = screenSize()
	c.screen:SetText(w and L.SCALE_SCREEN_FMT:format(w, h) or "?")
	c.presets:SetValue(S().scale)
	c.slider:SetValue((wanted() or UIParent:GetScale()) * 100)
end

local function buildPage(frame)
	local rows = Widgets:Rows(frame, ROW_W)
	local c = {}
	frame.c = c
	local function changed(v)
		S().scale = v
		reapply()
		showPage(frame)
	end

	rows:Section(L.SCALE_SEC)
	local screenRow = rows:Row(L.SCALE_SCREEN, L.SCALE_SCREEN_DESC, _G.CreateFrame("Frame", nil, frame))
	c.screen = Widgets:Text(screenRow, "text", "text")
	c.screen:SetPoint("RIGHT", 0, 0)

	-- premier choix : « pixel parfait · 0,53 », calculé pour cet écran
	local _, h = screenSize()
	local pp = Logic.PixelPerfect(h)
	local items = { { "pixel", L.SCALE_PIXEL:format(pp and Logic.Format(pp) or "?") } }
	for _, v in ipairs(Logic.PRESETS) do items[#items + 1] = { v, Logic.Format(v) } end
	c.presets = Widgets:Choice(frame, items, changed)
	rows:Row(L.SCALE_PRESETS, L.SCALE_PRESETS_DESC, c.presets)

	c.slider = Widgets:Slider(frame, {
		min = Logic.MIN * 100, max = Logic.MAX * 100, step = 1, width = 170,
		format = function(v) return Logic.Format(v / 100) end,
		-- posée au lâcher : l'interface changerait de taille sous la souris pendant le glissé
		onChange = function(v, final)
			if final then changed(Logic.Round(v / 100)) end
		end,
	})
	rows:Row(L.SCALE_VALUE, L.SCALE_VALUE_DESC, c.slider)
end

el = UI.Elements:Register({
	key = "echelle",
	name = L.SCALE_NAME,
	desc = L.SCALE_DESC,
	order = 5,
	default = false,
	settings = { scale = "pixel" },
	page = { build = buildPage, onShow = showPage },
	Enable = function()
		original = nil
		apply()
		UI:On("UI_SCALE_CHANGED", el, reapply)
		UI:On("DISPLAY_SIZE_CHANGED", el, reapply)
	end,
	Disable = function()
		if original then UIParent:SetScale(original) end
		original = nil
	end,
})
