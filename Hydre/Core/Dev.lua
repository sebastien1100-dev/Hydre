-- Hydre : outils du mode développeur (/hydre dev).
-- /hydre apercu : petite fenêtre qui montre le thème (polices, textures, couleurs, icône de classe).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local UnitClass = _G.UnitClass
local UISpecialFrames = _G.UISpecialFrames

local Dev = {}
Hydre.Dev = Dev

local CLASS_SHEET = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"

local function text(parent, role, color, str)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	T:Apply(fs, role, color)
	fs:SetText(str)
	return fs
end

-- Icône de classe habillée : lueur, coins arrondis, désaturation légère, voile pastel, liseré.
local function classIcon(parent, size, classFile, setTexture)
	local c = T:Color(classFile)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)

	local glow = f:CreateTexture(nil, "BACKGROUND")
	glow:SetTexture(T.tex.glow)
	glow:SetPoint("CENTER")
	glow:SetSize(size * 2.2, size * 2.2)
	glow:SetVertexColor(c.r, c.g, c.b, 0.35)

	local mask = f:CreateMaskTexture()
	mask:SetTexture(T.tex.roundMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints()

	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	setTexture(icon)
	icon:AddMaskTexture(mask)
	if icon.SetDesaturation then icon:SetDesaturation(0.3) end

	local veil = f:CreateTexture(nil, "ARTWORK", nil, 1)
	veil:SetAllPoints()
	veil:SetColorTexture(c.r, c.g, c.b, 0.12)
	veil:AddMaskTexture(mask)

	local border = f:CreateTexture(nil, "OVERLAY")
	border:SetAllPoints()
	border:SetTexture(T.tex.roundBorder)
	border:SetVertexColor(c.r, c.g, c.b)
	return f
end

local function coinDot(parent, anchor, color)
	local d = parent:CreateTexture(nil, "OVERLAY")
	d:SetTexture(T.tex.coin)
	d:SetSize(9, 9)
	d:SetPoint("LEFT", anchor, "RIGHT", 5, 0)
	d:SetVertexColor(T:RGB(color))
	return d
end

local function build()
	local f = CreateFrame("Frame", "HydreDevPreview", UIParent)
	f:SetSize(600, 430)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:SetClampedToScreen(true)
	UISpecialFrames[#UISpecialFrames + 1] = "HydreDevPreview" -- Échap ferme

	local edge = f:CreateTexture(nil, "BACKGROUND", nil, -1)
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(T:RGB("line2"))
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))

	local title = text(f, "label", "text2", T:SmallCaps(L.PREVIEW_TITLE))
	title:SetPoint("TOPLEFT", 20, -18)

	local close = CreateFrame("Button", nil, f)
	local closeText = text(close, "small", "text2", L.PREVIEW_CLOSE)
	closeText:SetPoint("CENTER")
	close:SetSize(closeText:GetStringWidth() + 12, 20)
	close:SetPoint("TOPRIGHT", -14, -12)
	close:SetScript("OnClick", function() f:Hide() end)
	close:SetScript("OnEnter", function() closeText:SetTextColor(T:RGB("text")) end)
	close:SetScript("OnLeave", function() closeText:SetTextColor(T:RGB("text2")) end)

	-- Logos à leur taille réelle
	local logos = {
		{ T.tex.logo128, 96 }, { T.tex.logo64, 64 }, { T.tex.logo32, 32 }, { T.tex.necks, 24 },
	}
	local x = 20
	for _, l in ipairs(logos) do
		local t = f:CreateTexture(nil, "ARTWORK")
		t:SetTexture(l[1])
		t:SetSize(l[2], l[2])
		t:SetPoint("TOPLEFT", x, -44)
		x = x + l[2] + 18
	end
	local brand = text(f, "menu", "text", T:SmallCaps("Hydre"))
	brand:SetPoint("LEFT", f, "TOPLEFT", x + 4, -44 - 16)

	-- Icône de classe du perso : A = fichier ClassIcon du jeu, B = planche des classes
	local _, classFile = UnitClass("player")
	classFile = classFile or "WARRIOR"
	local iconA = classIcon(f, 44, classFile, function(tex)
		tex:SetTexture("Interface\\Icons\\ClassIcon_" .. classFile)
	end)
	iconA:SetPoint("TOPLEFT", 30, -168)
	local capA = text(f, "small", "text2", L.PREVIEW_ICON_A)
	capA:SetPoint("TOP", iconA, "BOTTOM", 0, -10)

	local iconB = classIcon(f, 44, classFile, function(tex)
		tex:SetTexture(CLASS_SHEET)
		local tc = _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[classFile]
		if tc then
			local inset = 0.012 -- rogne le bord de la case pour éviter les filets voisins
			tex:SetTexCoord(tc[1] + inset, tc[2] - inset, tc[3] + inset, tc[4] - inset)
		end
	end)
	iconB:SetPoint("LEFT", iconA, "RIGHT", 110, 0)
	local capB = text(f, "small", "text2", L.PREVIEW_ICON_B)
	capB:SetPoint("TOP", iconB, "BOTTOM", 0, -10)

	-- Textes : un exemple par rôle
	local col = 330
	local enjeu = text(f, "label", "text2", T:SmallCaps(L.PREVIEW_INGAME))
	enjeu:SetPoint("TOPLEFT", col, -160)
	local name = text(f, "name", classFile, L.PREVIEW_NAME)
	name:SetPoint("TOPLEFT", enjeu, "BOTTOMLEFT", 0, -6)
	local sub = text(f, "small", "text2", L.PREVIEW_SECONDARY)
	sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)

	local treasure = text(f, "label", "text2", T:SmallCaps(L.PREVIEW_LABEL))
	treasure:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -18)
	local big = text(f, "big", "text", "1 284")
	big:SetPoint("TOPLEFT", treasure, "BOTTOMLEFT", 0, -6)
	coinDot(f, big, "gold")
	local gain = text(f, "small", "gain", "+22")
	gain:SetPoint("TOPLEFT", big, "BOTTOMLEFT", 0, -4)

	local sample = text(f, "text", "text", L.PREVIEW_SAMPLE)
	sample:SetPoint("TOPLEFT", 20, -290)
	local strong = text(f, "strong", "text", L.PREVIEW_STRONG)
	strong:SetPoint("TOPLEFT", sample, "BOTTOMLEFT", 0, -8)

	-- Pièces
	local coins = text(f, "text", "text", "12")
	coins:SetPoint("TOPLEFT", strong, "BOTTOMLEFT", 0, -10)
	local d1 = coinDot(f, coins, "gold")
	local s = text(f, "text", "text", "34")
	s:SetPoint("LEFT", d1, "RIGHT", 8, 0)
	local d2 = coinDot(f, s, "silver")
	local c = text(f, "text", "text", "56")
	c:SetPoint("LEFT", d2, "RIGHT", 8, 0)
	coinDot(f, c, "copper")

	-- Palette et couleurs de classe
	local order = { "accent", "gold", "silver", "copper", "gain", "daily", "text", "text2", "text3", "label" }
	local px = 20
	for _, key in ipairs(order) do
		local sw = f:CreateTexture(nil, "ARTWORK")
		sw:SetTexture(T.tex.dot)
		sw:SetSize(12, 12)
		sw:SetPoint("BOTTOMLEFT", px, 46)
		sw:SetVertexColor(T:RGB(key))
		px = px + 20
	end
	local classes = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
	local prev
	for _, cls in ipairs(classes) do
		local localized = (_G.LOCALIZED_CLASS_NAMES_MALE and _G.LOCALIZED_CLASS_NAMES_MALE[cls]) or cls
		local fs = text(f, "small", cls, localized)
		if prev then
			fs:SetPoint("LEFT", prev, "RIGHT", 12, 0)
		else
			fs:SetPoint("BOTTOMLEFT", 20, 20)
		end
		prev = fs
	end

	if not T.fontOK then
		local warn = text(f, "small", "gold", L.FONT_MISSING)
		warn:SetPoint("TOPRIGHT", -20, -40)
	end
	return f
end

function Dev:TogglePreview()
	if not self.preview then
		self.preview = build()
		return
	end
	self.preview:SetShown(not self.preview:IsShown())
end
