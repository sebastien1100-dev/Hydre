-- HydreUI : rubrique « Éléments » de la fenêtre : chaque partie de l'interface du jeu retouchée, avec son
-- interrupteur (même écran que « Modules » dans Hydre, docs/maquette-modules.png). La liste défile à la molette
-- sous l'en-tête des colonnes (0.47.4 : elle dépassait sous la fenêtre).
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local Elements = UI.Elements

local CreateFrame = _G.CreateFrame

local ROW_H = 53
local LIST_TOP = 26 -- trait sous l'en-tête des colonnes

local screen

-- Petite étiquette encadrée « /RELOAD » à droite du nom d'un élément qu'il faut recharger pour couper.
local function reloadTag(parent)
	local f = CreateFrame("Frame", nil, parent)
	local text = Widgets:Label(f, L.RELOAD_TAG)
	text:SetPoint("CENTER", 0, 0)
	f:SetSize(text:GetStringWidth() + 14, 15)
	Widgets:Border(f, "line2")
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
		Elements:Set(row.key, checked)
	end)
	row.switch:SetPoint("RIGHT", 0, 2)
	local line = Widgets:Line(row, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	return row
end

local function refresh()
	if not (screen and screen:IsVisible()) then return end
	local all = Elements:Sorted()
	local list = {} -- un élément rangé sous un autre (parent) s'allume dans la sous-rubrique de celui-ci
	for _, el in ipairs(all) do
		if not el.parent then list[#list + 1] = el end
	end
	local holder = screen.scroll.child
	for _, row in ipairs(screen.rows) do row:Hide() end
	for _, ln in ipairs(screen.pending) do ln:Hide() end

	screen.empty:SetShown(#list == 0)
	local y = 0
	for i, el in ipairs(list) do
		local row = screen.rows[i]
		if not row then
			row = makeRow(holder)
			screen.rows[i] = row
		end
		row.key = el.key
		local wanted = Elements:IsWanted(el.key)
		row.name:SetText(el.name or el.key)
		row.desc:SetText(el.desc or "")
		row.name:SetTextColor(T:RGB(wanted and "text" or "text2"))
		row.desc:SetTextColor(T:RGB(wanted and "text2" or "text3"))
		row.tag:SetShown(el.reload and true or false)
		row.switch:SetChecked(wanted)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 0, -y)
		row:SetPoint("TOPRIGHT", 0, -y)
		row:Show()
		y = y + ROW_H
	end

	-- éléments coupés qui attendent un /reload pour être tout à fait rendus au jeu
	y = y + 22
	local n = 0
	for _, el in ipairs(all) do
		if Elements:IsPending(el.key) then
			n = n + 1
			local ln = screen.pending[n]
			if not ln then
				ln = CreateFrame("Frame", nil, holder)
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
			ln.text:SetText(L.PENDING_OFF:format(el.name or el.key))
			ln:ClearAllPoints()
			ln:SetPoint("TOPLEFT", 0, -y)
			ln:Show()
			y = y + 20
		end
	end
	screen.scroll:SetContentHeight(y + 10)
end

local function build(frame)
	screen = frame
	frame.rows, frame.pending = {}, {}

	local colName = Widgets:Label(frame, L.ELEMENTS_COL_NAME)
	colName:SetPoint("TOPLEFT", 0, -(LIST_TOP - 14))
	local colState = Widgets:Label(frame, L.ELEMENTS_COL_STATE)
	colState:SetPoint("TOPRIGHT", 0, -(LIST_TOP - 14))
	local line = Widgets:Line(frame, "line")
	line:SetPoint("TOPLEFT", 0, -LIST_TOP)
	line:SetPoint("TOPRIGHT", 0, -LIST_TOP)

	frame.empty = Widgets:Text(frame, "small", "text3", L.ELEMENTS_EMPTY)
	frame.empty:SetPoint("TOPLEFT", 0, -(LIST_TOP + 20))

	frame.scroll = Widgets:Scroll(frame)
	frame.scroll:SetPoint("TOPLEFT", 0, -(LIST_TOP + 1))
	frame.scroll:SetPoint("BOTTOMRIGHT", 0, 18)
end

UI.Window:AddPage({
	key = "elements",
	label = L.PAGE_ELEMENTS,
	tooltip = L.PAGE_ELEMENTS_TIP,
	title = L.PAGE_ELEMENTS,
	subtitle = L.PAGE_ELEMENTS_SUB,
	order = 1,
	icon = T.tex.puzzle, -- en bas du menu, comme Modules dans Hydre
	build = build,
	onShow = refresh,
})
