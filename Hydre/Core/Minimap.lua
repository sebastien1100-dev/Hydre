-- Hydre : bouton de minicarte (les trois cous). Clic : ouvrir ou fermer la fenêtre. Glisser : le déplacer autour
-- de la minicarte (angle gardé dans HydreDB.settings.minimap.angle). Se coupe dans Réglages.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local GetCursorPosition = _G.GetCursorPosition

local MM = {}
Hydre.Minimap = MM

local SIZE = 31

local function place(btn)
	local minimap = _G.Minimap
	local angle = math.rad(Hydre.db.settings.minimap.angle or 200)
	local r = minimap:GetWidth() / 2 + 6
	btn:ClearAllPoints()
	btn:SetPoint("CENTER", minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function onDragUpdate(btn)
	local minimap = _G.Minimap
	local mx, my = minimap:GetCenter()
	local scale = minimap:GetEffectiveScale()
	local px, py = GetCursorPosition()
	px, py = px / scale, py / scale
	Hydre.db.settings.minimap.angle = math.deg(math.atan2(py - my, px - mx)) % 360
	place(btn)
end

local function create()
	local minimap = _G.Minimap
	if MM.button or not minimap then return end
	local b = CreateFrame("Button", "HydreMinimapButton", minimap)
	MM.button = b
	b:SetSize(SIZE, SIZE)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(minimap:GetFrameLevel() + 8)
	b:RegisterForClicks("LeftButtonUp")
	b:RegisterForDrag("LeftButton")

	local ring = b:CreateTexture(nil, "BACKGROUND")
	ring:SetTexture(T.tex.dot)
	ring:SetSize(26, 26)
	ring:SetPoint("CENTER")
	ring:SetVertexColor(T:RGB("accent"))
	ring:SetAlpha(0.55)
	local bg = b:CreateTexture(nil, "BORDER")
	bg:SetTexture(T.tex.dot)
	bg:SetSize(24, 24)
	bg:SetPoint("CENTER")
	bg:SetVertexColor(T:RGB("bg"))
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(T.tex.necks)
	icon:SetSize(17, 17)
	icon:SetPoint("CENTER", 0, 0)

	b:SetScript("OnClick", function() Hydre:ToggleWindow() end)
	b:SetScript("OnDragStart", function(self)
		Widgets:HideTooltip(self)
		self:SetScript("OnUpdate", onDragUpdate)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	b:SetScript("OnEnter", function(self)
		ring:SetAlpha(1)
		Widgets:ShowTooltip(self, "Hydre", L.MINIMAP_TIP, "ANCHOR_BOTTOMLEFT")
	end)
	b:SetScript("OnLeave", function(self)
		ring:SetAlpha(0.55)
		Widgets:HideTooltip(self)
	end)
	place(b)
end

function MM:Refresh()
	local show = Hydre.db.settings.minimap.show
	if show then create() end
	if self.button then self.button:SetShown(show) end
end

Hydre:On("HYDRE_READY", "Hydre.Minimap", function() MM:Refresh() end)
