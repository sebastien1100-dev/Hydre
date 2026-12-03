-- Hydre, module Progression : panneau « Hydre · plan de talents » (0.7.30), collé à droite de la fenêtre des talents
-- du jeu (maquette validée : docs/maquette-progression-talents-panneau.png). Prochain talent du plan, bouton
-- « Placer le point », journal (le même que l'onglet Talents du Leveling), interrupteur « Placer les points tout seul »
-- (même réglage que l'onglet). La fenêtre du jeu n'est jamais modifiée ; le panneau se ferme avec elle.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local P = Hydre.Progression
local Talents = P.Talents

local UI = {}
P.TalentsPanel = UI

local W, PAD = 320, 14
local NEXT_Y, BTN_Y, JOURNAL_Y = 98, 150, 200
local ROOM = 7

local module, panel, active
local hooked = {}

-- Fenêtre des talents du jeu, selon la version du client : { cadre auquel se coller, cadre qui dit « ouverte » }.
local function gameFrame()
	local ps = _G.PlayerSpellsFrame
	if ps and ps.TalentsFrame then return ps, ps.TalentsFrame end
	for _, name in ipairs({ "ClassTalentFrame", "PlayerTalentFrame", "TalentFrame" }) do
		local f = _G[name]
		if f then return f, f end
	end
end

local function build()
	panel = CreateFrame("Frame", "HydreTalentsPanel", _G.UIParent)
	panel:SetSize(W, 420)
	panel:SetFrameStrata("HIGH")
	panel:Hide()
	local bg = panel:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))
	Widgets:Border(panel, "edge")
	local logo = panel:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(T.tex.logo32)
	logo:SetSize(20, 20)
	logo:SetPoint("TOPLEFT", PAD, -13)
	local title = Widgets:Label(panel, L.PROG_TPANEL_TITLE)
	title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
	panel.who = Widgets:Text(panel, "text", "text")
	panel.who:SetPoint("TOPLEFT", PAD, -44)
	-- plan et points libres sous le nom (à droite, ils chevauchaient un nom long : 0.7.31)
	panel.plan = Widgets:Text(panel, "small", "text2")
	panel.plan:SetPoint("TOPLEFT", panel.who, "BOTTOMLEFT", 0, -3)
	local l1 = Widgets:Line(panel, "line")
	l1:SetPoint("TOPLEFT", PAD, -80)
	l1:SetPoint("TOPRIGHT", -PAD, -80)

	-- prochain talent
	local nl = Widgets:Label(panel, L.PROG_NEXT)
	nl:SetPoint("TOPLEFT", PAD, -NEXT_Y)
	panel.icon = Widgets:ClassIcon(panel, 28)
	panel.icon:SetPoint("TOPLEFT", PAD, -(NEXT_Y + 14))
	panel.name = Widgets:Text(panel, "text", "text")
	panel.name:SetPoint("TOPLEFT", PAD + 37, -(NEXT_Y + 15))
	panel.sub = Widgets:Text(panel, "small", "text2")
	panel.sub:SetPoint("TOPLEFT", panel.name, "BOTTOMLEFT", 0, -3)
	panel.place = Widgets:Button(panel, L.PROG_TPANEL_PLACE, true, function()
		if panel.canPlace then P.PlaceNext(true) end
	end)
	panel.place:SetPoint("TOPLEFT", PAD, -BTN_Y)
	panel.place:SetPoint("TOPRIGHT", -PAD, -BTN_Y)

	-- journal
	local jl = Widgets:Label(panel, L.PROG_JOURNAL)
	jl:SetPoint("TOPLEFT", PAD, -JOURNAL_Y)
	local ahead = Widgets:Label(panel, "")
	ahead:SetPoint("TOPRIGHT", -PAD, -JOURNAL_Y)
	local jline = Widgets:Line(panel, "line")
	jline:SetPoint("TOPLEFT", PAD, -(JOURNAL_Y + 12))
	jline:SetPoint("TOPRIGHT", -PAD, -(JOURNAL_Y + 12))
	panel.host = {
		jrows = {}, rowParent = panel, sep = Widgets:Line(panel, "line2"), before = Widgets:Text(panel, "small", "text3"),
		ahead = ahead, x = PAD, right = PAD, y0 = JOURNAL_Y + 20, room = ROOM,
	}

	-- réglage (le même que dans l'onglet Talents du Leveling)
	panel.bottom = Widgets:Line(panel, "line")
	panel.bottom:SetPoint("BOTTOMLEFT", PAD, 44)
	panel.bottom:SetPoint("BOTTOMRIGHT", -PAD, 44)
	local autoLabel = Widgets:Text(panel, "small", "text2", L.PROG_AUTO)
	autoLabel:SetPoint("BOTTOMLEFT", PAD, 16)
	panel.auto = Widgets:Switch(panel, function(checked)
		module.db.auto = checked
		P.TalentsUI:Refresh()
		if checked then P.RequestScan() end
	end)
	panel.auto:SetPoint("BOTTOMRIGHT", -PAD, 12)
	panel.auto.state:Hide()
end

function UI:Refresh()
	if not (active and panel and panel:IsShown()) then return end
	local key, c = Data:Key(), Data:Current()
	if not (key and c and c.class) then return end
	local db = module.db
	local m = db.chars[key]
	local tree = db.trees[c.class]
	local plan = Talents:ActivePlan(db, c.class)
	local upcoming = Talents:Upcoming(plan, m and m.ranks)
	local free = m and m.free or 0

	panel.who:SetText(Data:DisplayName(c) .. " · " .. L.PROG_BAR_T_LEVEL:format(c.level or 0))
	panel.who:SetTextColor(T:RGB(c.class))
	panel.plan:SetText(L.PROG_TPANEL_PLAN:format(plan and plan.name or L.PROG_NO_PLAN, free))

	local icon, name, sub = P.TalentsUI:NextInfo(c, tree, upcoming[1])
	if name then
		panel.icon:SetItem(icon, "white")
		panel.name:SetText(name)
		panel.name:SetTextColor(T:RGB("text"))
		panel.sub:SetText(sub)
	else
		panel.icon:SetItem(nil, "line2")
		panel.name:SetText(plan and L.PROG_PLAN_DONE or L.PROG_NO_PLAN)
		panel.name:SetTextColor(T:RGB("text2"))
		panel.sub:SetText(plan and L.PROG_PLAN_SUB_DONE:format(plan.name) or L.PROG_NO_PLAN_SUB)
	end
	local combat = _G.InCombatLockdown and _G.InCombatLockdown()
	panel.canPlace = name and free > 0 and not combat
	panel.place.label:SetText(free > 0 and L.PROG_TPANEL_PLACE or L.PROG_TPANEL_NONE)
	panel.place:SetAlpha(panel.canPlace and 1 or 0.4)

	local y = P.TalentsUI:DrawJournal(panel.host, c, m, tree, upcoming)
	if panel.host.before:IsShown() then y = y + 20 end
	panel.auto:SetChecked(db.auto)
	panel:SetHeight(math.max(300, y + 70))
end

local function show()
	if not active then return end
	local anchor, target = gameFrame()
	if not (anchor and target and target:IsVisible()) then return end
	if not panel then build() end
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, 0)
	panel:Show()
	Widgets:Follow(panel, function() return target:IsVisible() and target end, function() panel:Hide() end)
	P.RequestScan() -- talents relus : journal et points libres à jour
	UI:Refresh()
	-- au premier affichage, le jeu n'affiche pas toujours les textes posés tout de suite : on les repose
	Hydre:After(0.3, function() if panel:IsShown() then Widgets:Redraw(panel) end end)
end

-- Accroche à l'ouverture de la fenêtre des talents (chargée à la demande par le jeu) : HookScript seulement.
local function hook()
	local _, target = gameFrame()
	if not target or hooked[target] then return end
	hooked[target] = true
	target:HookScript("OnShow", function() Hydre:After(0.05, show) end)
	target:HookScript("OnHide", function() if panel then panel:Hide() end end)
	if target:IsVisible() then show() end
end

function UI:Start(mod)
	module, active = mod, true
	hook()
	Hydre:On("ADDON_LOADED", "Hydre.TalentsPanel", function() hook() end)
	Hydre:On("PLAYER_REGEN_DISABLED", "Hydre.TalentsPanel", function() UI:Refresh() end)
	Hydre:On("PLAYER_REGEN_ENABLED", "Hydre.TalentsPanel", function() UI:Refresh() end)
end

function UI:Stop()
	active = false
	Hydre:OffAll("Hydre.TalentsPanel")
	if panel then panel:Hide() end
end
