-- HydreUI · Durabilité (docs/maquette-ui-durabilite.png, A, validée le 12/12/2026). À la place du bonhomme du jeu
-- (DurabilityFrame : rendu invisible, jamais modifié autrement, rendu tel quel quand l'élément est coupé) : une
-- silhouette à plat, une pièce par emplacement (armes comprises), grise si bonne, or si abîmée (au seuil réglé ou en
-- dessous), rouge si cassée ; le % de la pire pièce dessous. Montrée quand une pièce s'abîme (ou toujours) ; survol :
-- chaque pièce, son objet et son %. Se place au mode édition.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local DL = UI.DurabilityLogic

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent

local el
local function S() return el:Settings() end

local DEFAULT_POS = { "TOPRIGHT", -70, -270, "TOPRIGHT" }
local BASE_W, BASE_H, PCT_H, PAD = 72, 88, 20, 6
-- pièces de la silhouette, en unités (largeur 72, hauteur 88), comme la maquette
local SHAPES = {
	{ "head", 26, 0, 42, 16 },
	{ "shoulder", 12, 18, 24, 28 }, { "shoulder", 44, 18, 56, 28 },
	{ "chest", 25, 18, 43, 44 },
	{ "wrist", 12, 30, 22, 44 }, { "wrist", 46, 30, 56, 44 },
	{ "hands", 11, 46, 22, 56 }, { "hands", 46, 46, 57, 56 },
	{ "waist", 25, 46, 43, 51 },
	{ "legs", 25, 53, 33, 78 }, { "legs", 35, 53, 43, 78 },
	{ "feet", 22, 80, 33, 88 }, { "feet", 35, 80, 46, 88 },
	{ "main", 0, 8, 7, 58 },
	{ "off", 61, 22, 72, 50 },
	{ "ranged", 62, 56, 70, 84 },
}
local COLOR = { worn = "gold", broken = "loss" }
local OK_RGB = { 0.227, 0.235, 0.259 } -- #3a3c42, pièce bonne (plus claire que les traits)
local SLOT_NAME = {
	head = L.DU_HEAD, shoulder = L.DU_SHOULDER, chest = L.DU_CHEST, wrist = L.DU_WRIST, hands = L.DU_HANDS,
	waist = L.DU_WAIST, legs = L.DU_LEGS, feet = L.DU_FEET, main = L.DU_MAIN, off = L.DU_OFF, ranged = L.DU_RANGED,
}

local built = false
local holder, pct
local pieces = {}
local testing = false
local current -- dernier calcul (DL.Compute)

local FAKE = {
	parts = { head = "ok", shoulder = "ok", chest = "worn", wrist = "ok", hands = "broken", waist = "ok",
		legs = "worn", feet = "ok", main = "worn", off = "ok", ranged = "ok" },
	list = {
		{ key = "hands", slot = 10, pct = 0, state = "broken" }, { key = "chest", slot = 5, pct = 14, state = "worn" },
		{ key = "legs", slot = 7, pct = 21, state = "worn" }, { key = "main", slot = 16, pct = 24, state = "worn" },
		{ key = "head", slot = 1, pct = 88, state = "ok" },
	},
	worst = 0, average = 64, alert = true,
}

local function readSlot(slot)
	local ok, cur, max = pcall(_G.GetInventoryItemDurability, slot)
	if ok then return cur, max end
end

local function scale() return (S().size or 100) / 100 end

local function layout()
	if not built then return end
	local k = scale()
	local showPct = S().percent ~= false
	holder:SetSize(math.ceil(BASE_W * k) + PAD * 2, math.ceil(BASE_H * k) + PAD * 2 + (showPct and PCT_H or 0))
	for i, s in ipairs(SHAPES) do
		local t = pieces[i]
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", holder, "TOPLEFT", PAD + s[2] * k, -(PAD + s[3] * k))
		t:SetSize(math.max(1, (s[4] - s[2]) * k), math.max(1, (s[5] - s[3]) * k))
	end
	T:SetFontSize(pct, "name", math.max(10, math.floor(14 * math.sqrt(k) + 0.5)))
	pct:SetShown(showPct)
end

local function paint()
	if not built then return end
	local d = testing and FAKE or current
	if not d then return end
	for i, s in ipairs(SHAPES) do
		local t = pieces[i]
		local st = d.parts[s[1]]
		if st == "ok" then
			t:SetColorTexture(OK_RGB[1], OK_RGB[2], OK_RGB[3])
			t:Show()
		elseif st then
			t:SetColorTexture(T:RGB(COLOR[st]))
			t:Show()
		else
			t:SetColorTexture(T:RGB("line"))
			t:Show()
		end
	end
	if d.worst then
		pct:SetText(("%d %%"):format(d.worst))
		pct:SetTextColor(T:RGB(d.worst <= 0 and "loss" or (d.alert and "gold" or "text2")))
	else
		pct:SetText("")
	end
	holder:SetShown(testing or (d.worst ~= nil and (d.alert or S().show == "always")))
end

local function update()
	current = DL.Compute(readSlot, S().threshold or 25)
	paint()
end

local function showTip(self)
	local d = testing and FAKE or current
	if not d or not d.average then return end
	local tip = _G.GameTooltip
	tip:SetOwner(self, "ANCHOR_LEFT")
	tip:AddLine(L.DU_TIP_TITLE:format(d.average), T:RGB("text"))
	local broken = false
	for _, e in ipairs(d.list) do
		local name = SLOT_NAME[e.key]
		if not testing then
			local ok, link = pcall(_G.GetInventoryItemLink, "player", e.slot)
			if ok and type(link) == "string" then name = name .. "  " .. link end
		end
		local c = e.state == "broken" and "loss" or (e.state == "worn" and "gold" or "text2")
		local r, g, b = T:RGB(c)
		local lr, lg, lb = T:RGB("text2")
		tip:AddDoubleLine(name, ("%d %%"):format(e.pct), lr, lg, lb, r, g, b)
		if e.state == "broken" then broken = true end
	end
	if broken then tip:AddLine(L.DU_TIP_BROKEN, T:RGB("text3")) end
	tip:AddLine(L.DU_TIP_REPAIR, T:RGB("text3"))
	tip:Show()
end

local function place()
	if not holder then return end
	local p = S().pos or DEFAULT_POS
	holder:ClearAllPoints()
	holder:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
end

local function muteGame(mute)
	local f = _G.DurabilityFrame
	if f and f.SetAlpha then pcall(f.SetAlpha, f, mute and 0 or 1) end
end

local function build()
	if built then return end
	built = true
	holder = CreateFrame("Frame", "HydreUIDurability", UIParent)
	holder:SetFrameStrata("LOW")
	holder:EnableMouse(true)
	holder:SetScript("OnEnter", showTip)
	holder:SetScript("OnLeave", function() _G.GameTooltip:Hide() end)
	for i in ipairs(SHAPES) do
		pieces[i] = holder:CreateTexture(nil, "ARTWORK")
	end
	pct = Widgets:Text(holder, "name", "text2")
	pct:SetPoint("BOTTOM", holder, "BOTTOM", 0, PAD)
	place()
	layout()
end

local function registerEdit()
	local E = UI.Edit
	if not E then return end
	E:Register({
		key = "durability", name = L.DU_NAME, owner = L.DU_NAME, point = "TOPRIGHT",
		get = function() return holder end,
		hidden = L.DU_HIDDEN,
		getPos = function()
			local p = S().pos or DEFAULT_POS
			return p[1], p[2], p[3], p[4] or p[1]
		end,
		setPos = function(point, x, y)
			S().pos = point and { point, x, y, "CENTER" } or nil
			place()
		end,
		settings = function() UI.Window:Open("el:durabilite") end,
	})
	E:OnTest("durability", function(on)
		testing = on and true or false
		paint()
	end)
end

---------------------------------------------------------------------------
-- Réglages
---------------------------------------------------------------------------
local COL_W, ROW_H, GAP_ROWS, SLIDER_W = 450, 44, 22, 140

local function buildPage(frame)
	local c = {}
	local rows = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
	-- rangé sous « Habillage » : l'élément s'allume en tête de sa page
	c.on = Widgets:Switch(frame, function(v)
		if UI.Elements:Set("durabilite", v) then UI:Print(L.RELOAD_NEEDED) end
	end)
	rows:Row(L.UF_SHOW, nil, c.on)
	rows:Gap()
	rows:Section(L.DU_NAME)
	c.show = Widgets:Choice(frame, { { "worn", L.DU_SHOW_WORN }, { "always", L.DU_SHOW_ALWAYS } }, function(v)
		S().show = v
		paint()
	end)
	rows:Row(L.DU_SHOW, nil, c.show)
	c.threshold = Widgets:Slider(frame, { min = 5, max = 75, step = 5, width = SLIDER_W, value = S().threshold,
		format = function(v) return ("%d %%"):format(v) end,
		onChange = function(v)
			S().threshold = v
			if built then update() end
		end })
	rows:Row(L.DU_THRESHOLD, L.DU_THRESHOLD_DESC, c.threshold)
	c.size = Widgets:Slider(frame, { min = 60, max = 200, step = 10, width = SLIDER_W, value = S().size,
		format = function(v) return ("%d %%"):format(v) end,
		onChange = function(v)
			S().size = v
			layout()
		end })
	rows:Row(L.DU_SIZE, nil, c.size)
	c.percent = Widgets:Switch(frame, function(v)
		S().percent = v
		layout()
	end)
	rows:Row(L.DU_PERCENT, L.DU_PERCENT_DESC, c.percent)
	frame.controls = c
end

local function showPage(frame)
	local c = frame.controls
	c.on:SetChecked(UI.Elements:IsWanted("durabilite"))
	c.show:SetValue(S().show)
	c.threshold:SetValue(S().threshold)
	c.size:SetValue(S().size)
	c.percent:SetChecked(S().percent ~= false)
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
el = UI.Elements:Register({
	key = "durabilite",
	name = L.DU_NAME,
	desc = L.DU_DESC,
	order = 32,
	parent = "habillage", -- rangé sous « Habillage » (0.48.0)
	default = false,
	reload = false,
	settings = { show = "worn", threshold = 25, size = 100, percent = true }, -- et pos = { point, x, y, relPoint }
	page = { build = buildPage, onShow = showPage },
	Enable = function()
		build()
		muteGame(true)
		UI:On("UPDATE_INVENTORY_DURABILITY", el, update)
		UI:On("PLAYER_EQUIPMENT_CHANGED", el, update)
		UI:On("PLAYER_ENTERING_WORLD", el, update)
		update()
		registerEdit()
	end,
	Disable = function()
		UI:OffAll(el)
		if holder then holder:Hide() end
		muteGame(false)
		testing = false
		if UI.Edit then
			UI.Edit:OffTest("durability")
			UI.Edit:Unregister("durability")
		end
	end,
})
