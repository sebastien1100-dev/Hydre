-- Hydre, module Savoir-faire (étape 4) : une seule page organisée par métier. Maquette validée : docs/maquette-metiers.png.
-- À gauche les métiers du compte (persos qui les pratiquent, meilleur niveau) ; à droite la fiche du métier choisi :
-- qui pratique (niveau, palier, palier suivant), recettes du compte avec « qui la connaît » et sa difficulté pour
-- chaque perso, recherche, filtres « Font monter » et « Fabricables » (avec le stock du compte, maquette
-- docs/maquette-metiers-fabricables.png). Les recettes se relèvent à l'ouverture de la fenêtre du métier.
-- Ne dépend que du noyau (métiers des persos : Core/DataProfessions.lua).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame
local time = _G.time

local P = Hydre.SavoirFaire
local Recipes = P.Recipes
local Gather = P.Gather

local LEFT_W, LIST_Y, ROW = 230, 26, 32
local R0 = 270
local WHO_Y, WHO_ROW = 74, 30
local REC_ROW = 28
local CRAFT_ROW = 52 -- « Fabricables » : recette, puis ses composants sur une deuxième ligne
local REAG_COLOR = { own = "text", account = "gold", missing = "text3" }
local DIFF = { [0] = "diff0", [1] = "gold", [2] = "gain", [3] = "text3" } -- orange, jaune, vert, gris

local module, page

-- Outils de métier : n° d'objet » métier (n° du métier dans L.SF_GUIDE_PROFS, ou « g1 » / « g3 » : Minage et Dépeçage,
-- dans L.SF_GATHER). Ils restent dans les sacs de qui pratique le métier (Repaire, par le noyau).
local TOOLS = {
	[6218] = 333, [6339] = 333, [11130] = 333, [11145] = 333, [16207] = 333, -- bâtonnets runiques (Enchantement)
	[4471] = 185, -- Silex et amadou (Cuisine)
	[5956] = 164, -- Marteau de forgeron (Forge)
	[6219] = 202, [10498] = 202, -- Clé plate, Micro-ajusteur gyromatique (Ingénierie)
	[2901] = "g1", -- Pioche de mineur (Minage)
	[7005] = "g3", -- Couteau à dépecer (Dépeçage)
}

---------------------------------------------------------------------------
-- Données
---------------------------------------------------------------------------
-- Métiers à lister : ceux du compte (meilleur niveau, nombre de persos), puis les autres du jeu (« aucun »).
local function professions()
	local byName = {}
	for key, c in pairs(Hydre.db.chars) do
		for name, p in pairs(c.professions or {}) do
			local e = byName[name] or { name = name, n = 0, best = 0, icon = p.icon, chars = {} }
			byName[name] = e
			e.n = e.n + 1
			e.best = math.max(e.best, p.rank or 0)
			e.icon = e.icon or p.icon
			e.chars[#e.chars + 1] = { key = key, c = c, p = p }
		end
	end
	for w in (L.SF_ALL or ""):gmatch("[^,]+") do
		byName[w] = byName[w] or { name = w, n = 0, best = 0, chars = {} }
	end
	local list = {}
	for _, e in pairs(byName) do list[#list + 1] = e end
	table.sort(list, function(a, b)
		if (a.n > 0) ~= (b.n > 0) then return a.n > 0 end
		if a.best ~= b.best then return a.best > b.best end
		return a.name < b.name
	end)
	return list
end

-- Icône d'un métier : celle relevée par le noyau, sinon celle d'une de ses recettes.
local function profIcon(e)
	if e.icon then return e.icon end
	for _, r in pairs(module.db.catalog[e.name] or {}) do
		if r.icon then return r.icon end
	end
end

-- Données d'objet demandées au jeu une seule fois par objet (sinon : demande, réponse, mise à jour, nouvelle demande...).
local asked = {}
local function askItem(id)
	if asked[id] then return end
	asked[id] = true
	local C = _G.C_Item
	if C and C.RequestLoadItemDataByID then pcall(C.RequestLoadItemDataByID, id) end
end

local function itemColor(id)
	local C = _G.C_Item
	local q = id and C and C.GetItemQualityByID and C.GetItemQualityByID(id)
	if q == nil and id then askItem(id) end
	if _G.issecretvalue and _G.issecretvalue(q) then q = nil end
	return "q" .. tostring(q or 1)
end

---------------------------------------------------------------------------
-- Colonne de gauche : les métiers
---------------------------------------------------------------------------
local function leftRow(i)
	local r = page.left[i]
	if r then return r end
	r = CreateFrame("Button", nil, page)
	r:SetSize(LEFT_W, ROW)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -6, 0)
	r.hover:SetPoint("BOTTOMRIGHT", 6, 0)
	r.hover:SetColorTexture(T:Hollow())
	r.icon = Widgets:ClassIcon(r, 20)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 28, 0)
	r.dot = r:CreateTexture(nil, "ARTWORK")
	r.dot:SetTexture(T.tex.dot)
	r.dot:SetSize(4, 4)
	r.dot:SetVertexColor(T:RGB("accent"))
	r.dot:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
	r.sub = Widgets:Text(r, "small", "text2")
	r.sub:SetPoint("RIGHT", 0, 0)
	r:SetScript("OnClick", function(self)
		page.prof = self.prof
		page.offset = 0
		P.Refresh()
	end)
	page.left[i] = r
	return r
end

---------------------------------------------------------------------------
-- Fiche du métier : qui pratique
---------------------------------------------------------------------------
local function whoRow(i)
	local r = page.who[i]
	if r then return r end
	r = {}
	r.icon = Widgets:ClassIcon(page, 20)
	r.name = Widgets:Text(page, "text", "text")
	r.sub = Widgets:Text(page, "small", "text2")
	r.bar = Widgets:Bar(page, 210, 3)
	r.level = Widgets:Text(page, "text", "text")
	r.tier = Widgets:Text(page, "small", "text2")
	r.hover = page:CreateTexture(nil, "BACKGROUND")
	r.hover:SetColorTexture(T:Hollow())
	r.sel = page:CreateTexture(nil, "ARTWORK")
	r.sel:SetTexture(T.tex.dot)
	r.sel:SetSize(4, 4)
	r.sel:SetVertexColor(T:RGB("accent"))
	r.hit = CreateFrame("Button", nil, page)
	r.hit:SetScript("OnClick", function(self)
		page.pick[self.prof] = self.key
		page.gOffset = 0
		P.Refresh()
	end)
	page.who[i] = r
	return r
end

---------------------------------------------------------------------------
-- Métiers de récolte : « Où monter » (4.5, maquette docs/maquette-metiers-recolte.png)
---------------------------------------------------------------------------
local GATHER_ROW, PILL_H = 34, 20

-- Pastille : capsule sombre à fin liseré (bouts arrondis, milieu étiré), point de couleur et texte.
local function capsule(f, layer, inset, color)
	local h = PILL_H - inset * 2
	local parts = {}
	for i, tc in ipairs({ { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }) do
		local t = f:CreateTexture(nil, layer)
		t:SetTexture(T.tex.pill)
		t:SetTexCoord(tc[1], tc[2], 0, 1)
		t:SetVertexColor(T:RGB(color))
		t:SetHeight(h)
		parts[i] = t
	end
	parts[1]:SetWidth(h / 2)
	parts[1]:SetPoint("LEFT", inset, 0)
	parts[3]:SetWidth(h / 2)
	parts[3]:SetPoint("RIGHT", -inset, 0)
	parts[2]:SetPoint("LEFT", parts[1], "RIGHT")
	parts[2]:SetPoint("RIGHT", parts[3], "LEFT")
end

local function pill(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetHeight(PILL_H)
	capsule(f, "BORDER", 0, "line2")
	capsule(f, "ARTWORK", 1, "tile")
	f.dot = f:CreateTexture(nil, "OVERLAY")
	f.dot:SetTexture(T.tex.dot)
	f.dot:SetSize(6, 6)
	f.dot:SetPoint("LEFT", 9, 0)
	f.text = Widgets:Text(f, "small", "text")
	f.text:SetPoint("LEFT", 19, 0)
	function f:Set(text, diff)
		self.text:SetText(text)
		self.text:SetTextColor(T:RGB(diff == 3 and "text3" or "text"))
		self.dot:SetVertexColor(T:RGB(DIFF[diff] or "text3"))
		self:SetWidth(math.ceil(self.text:GetStringWidth()) + 30)
	end
	return f
end

local function zoneName(map)
	local ok, info = pcall(_G.C_Map and _G.C_Map.GetMapInfo, map)
	local n = ok and type(info) == "table" and info.name
	if type(n) == "string" and not (_G.issecretvalue and _G.issecretvalue(n)) then return n end
	return "?"
end

local function itemName(id)
	local name = Hydre.db.itemNames and Hydre.db.itemNames[id]
	if name then return name end
	local ok, n = pcall(_G.C_Item and _G.C_Item.GetItemNameByID, id)
	if ok and type(n) == "string" and not (_G.issecretvalue and _G.issecretvalue(n)) then return n end
	askItem(id)
	return "?"
end

-- Nom court d'un minerai pour les pastilles : « Minerai d'argent » » « Argent » (mots retirés : L.SF_ORE_STRIP,
-- séparés par « | » ; en anglais, « Silver Ore » » « Silver »). Le nom complet reste dans l'infobulle.
local function shortName(name)
	for w in (L.SF_ORE_STRIP or ""):gmatch("[^|]+") do
		local a, b = name:find(w, 1, true)
		if a then
			name = name:sub(1, a - 1) .. name:sub(b + 1)
			break
		end
	end
	name = name:gsub("^%s+", ""):gsub("%s+$", "")
	if name:sub(1, 2) == "\195\169" then return "\195\137" .. name:sub(3) end -- é » É
	return (name:gsub("^%l", string.upper))
end

local function gatherRow(i)
	local r = page.gRows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, page.gList)
	r:SetHeight(GATHER_ROW)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 0, 0)
	r.name:SetWidth(200)
	r.lvl = Widgets:Text(r, "small", "text3")
	r.lvl:SetPoint("LEFT", 205, 0)
	r.state = Widgets:Text(r, "small", "text3")
	r.state:SetPoint("RIGHT", 0, 0)
	r.pills = {}
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self) Widgets:ShowTooltip(self, self.tipTitle, self.tipText) end)
	r:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	page.gRows[i] = r
	return r
end

-- Partie « Où monter » sous « Qui pratique » (à partir de y), pour le perso choisi.
local function showGather(kind, y, who)
	local db = module.db
	page.gLabel:ClearAllPoints()
	page.gLabel:SetPoint("TOPLEFT", R0, -(y + 4))
	page.gFor:ClearAllPoints()
	page.gFor:SetPoint("LEFT", page.gLabel.title, "RIGHT", 14, 0)
	page.gNext:ClearAllPoints()
	page.gNext:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -(y + 2))
	page.gLine:ClearAllPoints()
	page.gLine:SetPoint("TOPLEFT", R0, -(y + 20))
	page.gLine:SetPoint("TOPRIGHT", 0, -(y + 20))
	page.gList:ClearAllPoints()
	page.gList:SetPoint("TOPLEFT", R0, -(y + 24))
	page.gList:SetPoint("BOTTOMRIGHT", 0, 4)
	for _, r in ipairs(page.gRows) do r:Hide() end
	page.gNone:Hide()
	if not who then
		page.gFor:SetText("")
		page.gNext:SetText("")
		page.gNone:SetText(L.SF_WHO_NONE)
		page.gNone:Show()
		return
	end
	local skill = who.p.rank or 0
	page.gFor:SetText(L.SF_GATHER_FOR:format(Data:DisplayName(who.c), page.prof or "", skill))
	local gathered = db.gathered and db.gathered[kind] or {}
	local zones, nextRes = Gather:Zones(kind, skill, P.GatherData or { zones = {} }, gathered)
	if not nextRes then
		page.gNext:SetText("")
	elseif nextRes.id then
		page.gNext:SetText(L.SF_GATHER_NEXT:format(itemName(nextRes.id), nextRes.req))
	elseif kind == "fish" then
		page.gNext:SetText(L.SF_GATHER_NEXT:format(zoneName(nextRes.map), nextRes.req))
	else
		page.gNext:SetText(L.SF_GATHER_NEXT_SKIN:format(nextRes.req))
	end
	if #zones == 0 then
		page.gNone:SetText(L.SF_GATHER_NONE)
		page.gNone:Show()
		return
	end
	local fit = math.max(1, math.floor((page.gList:GetHeight() or 200) / GATHER_ROW))
	page.gOffset = math.max(0, math.min(page.gOffset or 0, #zones - fit))
	for i = 1, math.min(fit, #zones - page.gOffset) do
		local z = zones[page.gOffset + i]
		local r = gatherRow(i)
		r.name:SetText(zoneName(z.map))
		r.lvl:SetText(L.SF_GATHER_ZONE:format(z.lvl[1], z.lvl[2]))
		for _, pl in ipairs(r.pills) do pl:Hide() end
		local tips = {}
		local x = 280
		-- place des pastilles : jusqu'à « confirmé / à confirmer » (le reste est dans l'infobulle)
		r.state:SetText(z.confirmed and L.SF_GATHER_OK or L.SF_GATHER_TODO)
		local limit = (page.gList:GetWidth() or 600) - math.ceil(r.state:GetStringWidth()) - 12
		local full = false
		local function add(text, diff)
			if full then return end
			local k = 0
			for _, pl in ipairs(r.pills) do
				if pl:IsShown() then k = k + 1 end
			end
			if k >= 4 then return end
			local pl = r.pills[k + 1] or pill(r)
			r.pills[k + 1] = pl
			pl:Set(text, diff)
			if x + pl:GetWidth() > limit then
				pl:Hide()
				full = true -- plus de place : les suivantes ne sont pas montrées (elles sont dans l'infobulle)
				return
			end
			pl:ClearAllPoints()
			pl:SetPoint("LEFT", x, 0)
			pl:Show()
			x = x + pl:GetWidth() + 6
		end
		if kind == "skin" then
			add(L.SF_GATHER_BEASTS:format(z.beasts[1], z.beasts[2]), z.res[1].diff)
			tips[#tips + 1] = L.SF_GATHER_TIP_SKIN:format(z.beasts[2], z.res[1].req)
		elseif kind == "fish" then
			add(L.SF_GATHER_FISH:format(z.fish), 0)
			tips[#tips + 1] = L.SF_GATHER_TIP_FISH:format(z.fish)
		else
			for _, res in ipairs(z.res) do
				if res.diff then
					add(kind == "mining" and shortName(itemName(res.id)) or itemName(res.id), res.diff)
					tips[#tips + 1] = L.SF_GATHER_TIP_RES:format(itemName(res.id), res.req)
						.. (res.seen and (" · " .. L.SF_GATHER_TIP_SEEN) or "")
				end
			end
		end
		local g = gathered[z.map]
		if g then
			local c = g.who and Hydre.db.chars[g.who]
			tips[#tips + 1] = L.SF_GATHER_TIP_BY:format(c and Data:DisplayName(c) or "?", g.at and _G.date(L.DATE_SHORT, g.at) or "?")
		else
			tips[#tips + 1] = L.SF_GATHER_TIP_TABLE
		end
		r.tipTitle, r.tipText = zoneName(z.map), table.concat(tips, "\n")
		r.state:SetText(z.confirmed and L.SF_GATHER_OK or L.SF_GATHER_TODO)
		r.state:SetTextColor(T:RGB(z.confirmed and "gain" or "text3"))
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -((i - 1) * GATHER_ROW))
		r:SetPoint("TOPRIGHT", 0, -((i - 1) * GATHER_ROW))
		r:Show()
	end
end

---------------------------------------------------------------------------
-- Recettes
---------------------------------------------------------------------------
local function recRow(i)
	local r = page.recs[i]
	if r then return r end
	r = CreateFrame("Frame", nil, page.list)
	r:SetHeight(REC_ROW)
	r.top = CreateFrame("Frame", nil, r)
	r.top:SetPoint("TOPLEFT")
	r.top:SetPoint("TOPRIGHT")
	r.top:SetHeight(REC_ROW)
	r.icon = Widgets:ClassIcon(r, 18)
	r.icon:SetPoint("LEFT", r.top, "LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", r.top, "LEFT", 26, 0)
	r.name:SetWidth(270)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.level = Widgets:Text(r, "small", "text3")
	r.level:SetPoint("LEFT", r.top, "LEFT", 300, 0)
	r.who = Widgets:Text(r, "small", "text")
	r.who:SetJustifyH("LEFT")
	r.can = Widgets:Text(r, "small", "accent")
	r.can:SetPoint("RIGHT", r.top, "RIGHT", 0, 0)
	r.can:SetJustifyH("RIGHT")
	r.reags = {}
	r.who:SetWordWrap(false)
	r.head = Widgets:Label(r, "")
	r.head:SetPoint("BOTTOMLEFT", 0, 6)
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	r:EnableMouse(true)
	r:SetScript("OnEnter", function(self)
		if self.out then Widgets:ShowGameTip(self, "item", self.out, { "TOPLEFT", self, "BOTTOMLEFT", 26, -4 }) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	page.recs[i] = r
	return r
end

-- Composant d'une recette (« Fabricables ») : icône, nom, « a / il faut » ; au survol, l'objet et chez qui il est.
local function reagent(r, j)
	local f = r.reags[j]
	if f then return f end
	f = CreateFrame("Frame", nil, r)
	f:SetHeight(18)
	f.icon = Widgets:ClassIcon(f, 14)
	f.icon:SetPoint("LEFT", 0, 0)
	f.name = Widgets:Text(f, "small", "text2")
	f.name:SetPoint("LEFT", 20, 0)
	f.cnt = Widgets:Text(f, "small", "text")
	f.cnt:SetPoint("LEFT", f.name, "RIGHT", 6, 0)
	f:EnableMouse(true)
	f:SetScript("OnEnter", function(self)
		local rg = self.rg
		if not rg then return end
		local extra = {}
		if rg.state == "own" then
			extra[1] = { L.SF_REAG_OWN:format(self.crafter), "text" }
		elseif rg.state == "account" then
			extra[1] = { L.SF_REAG_ACCOUNT, "gold" }
		else
			extra[1] = { L.SF_REAG_MISSING:format(rg.n - rg.total), "text3" }
		end
		local keys = {}
		for key in pairs(rg.by) do keys[#keys + 1] = key end
		table.sort(keys, function(a, b) return rg.by[a] > rg.by[b] end)
		for _, key in ipairs(keys) do
			local c = Hydre.db.chars[key]
			if c then extra[#extra + 1] = { L.SF_REAG_LINE:format(Data:DisplayName(c), rg.by[key]), c.class or "text" } end
		end
		Widgets:ShowGameTip(self, "item", rg.id, { "TOPLEFT", self, "BOTTOMLEFT", 0, -4 }, extra)
	end)
	f:SetScript("OnLeave", function(self) Widgets:HideGameTip(self) end)
	r.reags[j] = f
	return f
end

local function itemIcon(id)
	local C = _G.C_Item
	local ok, icon = pcall(C and C.GetItemIconByID, id)
	if ok and not (_G.issecretvalue and _G.issecretvalue(icon)) then return icon end
end

local function itemName(id)
	local name = Hydre.db.itemNames and Hydre.db.itemNames[id]
	if name then return name end
	local C = _G.C_Item
	local ok, n = pcall(C and C.GetItemNameByID, id)
	if ok and type(n) == "string" and not (_G.issecretvalue and _G.issecretvalue(n)) then return n end
	return "?"
end

local function searchBox(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(300, 22)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:Hollow())
	Widgets:Border(f, "line2")
	local box = CreateFrame("EditBox", nil, f)
	box:SetPoint("TOPLEFT", 8, 0)
	box:SetPoint("BOTTOMRIGHT", -8, 0)
	box:SetAutoFocus(false)
	box:SetMaxLetters(60)
	T:Apply(box, "small", "text")
	local hint = Widgets:Text(f, "small", "text3", L.SF_SEARCH)
	hint:SetPoint("LEFT", box, "LEFT", 0, 0)
	local function look() hint:SetShown((box:GetText() or "") == "" and not box:HasFocus()) end
	box:SetScript("OnTextChanged", function(self)
		look()
		page.text = self:GetText() or ""
		page.offset = 0
		P.Refresh()
	end)
	box:SetScript("OnEditFocusGained", function()
		f:SetBorderColor("accent")
		look()
	end)
	box:SetScript("OnEditFocusLost", function()
		f:SetBorderColor("line2")
		look()
	end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	f:EnableMouse(true)
	f:SetScript("OnMouseDown", function() box:SetFocus() end)
	f.box = box
	look()
	return f
end

local function filterButton(parent, key, label)
	local b = CreateFrame("Button", nil, parent)
	b.text = Widgets:Text(b, "text", "text2", label)
	b.text:SetPoint("LEFT")
	b.line = Widgets:Line(b, "text", "ARTWORK")
	b.line:SetPoint("BOTTOMLEFT", 0, -2)
	b.line:SetPoint("BOTTOMRIGHT", 0, -2)
	b:SetSize(math.ceil(b.text:GetStringWidth()) + 2, 18)
	b.key = key
	b:SetScript("OnClick", function(self)
		page.filter = self.key
		page.offset = 0
		P.Refresh()
	end)
	return b
end

---------------------------------------------------------------------------
-- Écran
---------------------------------------------------------------------------
local function build(frame)
	page = frame
	frame.left, frame.who, frame.recs = {}, {}, {}
	frame.filter, frame.text, frame.offset = "all", "", 0

	local ll = Widgets:Section(frame, L.SF_ACCOUNT)
	ll:SetPoint("TOPLEFT", 0, -LIST_Y + 18)
	ll:SetWidth(LEFT_W)

	frame.icon = Widgets:ClassIcon(frame, 32)
	frame.icon:SetPoint("TOPLEFT", R0, -4)
	frame.title = Widgets:Text(frame, "name", "text")
	frame.title:SetPoint("TOPLEFT", R0 + 42, -4)
	frame.titleSub = Widgets:Text(frame, "small", "text2")
	frame.titleSub:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -3)

	frame.whoLabel = Widgets:Section(frame, L.SF_WHO)
	frame.whoLabel:SetPoint("TOPLEFT", R0, -WHO_Y + 18)
	frame.whoLabel:SetPoint("TOPRIGHT", 0, -WHO_Y + 18)
	frame.whoNone = Widgets:Text(frame, "small", "text3", L.SF_WHO_NONE)

	frame.recLabel = Widgets:Section(frame, L.SF_RECIPES) -- titre seul : le trait reste sous la barre d'outils
	frame.recLabel:SetWidth(76)
	frame.recLabel.line:Hide()
	frame.search = searchBox(frame)
	frame.fAll = filterButton(frame, "all", L.SF_ALL_RECIPES)
	frame.fUp = filterButton(frame, "skillup", L.SF_SKILLUP)
	frame.fCraft = filterButton(frame, "craft", L.SF_CRAFT)
	Widgets:SetTooltip(frame.fCraft, L.SF_CRAFT, L.SF_CRAFT_TIP)
	frame.recLine = Widgets:Line(frame, "line")
	frame.list = CreateFrame("Frame", nil, frame)
	frame.list:EnableMouseWheel(true)
	frame.list:SetScript("OnMouseWheel", function(_, delta)
		page.offset = math.max(0, (page.offset or 0) - delta * 3)
		P.Refresh()
	end)
	frame.recNone = Widgets:Text(frame.list, "small", "text3")
	frame.recNone:SetPoint("TOPLEFT", 0, -6)
	frame.recNone:SetPoint("TOPRIGHT", 0, -6)
	frame.recNone:SetJustifyH("LEFT")
	frame.pick = {} -- [métier de récolte] = clé du perso choisi
	frame.gLabel = Widgets:Section(frame, L.SF_GATHER_TITLE)
	frame.gLabel:SetWidth(200)
	frame.gLabel.line:Hide()
	frame.gFor = Widgets:Text(frame, "small", "text2")
	frame.gNext = Widgets:Text(frame, "small", "text2")
	frame.gLine = Widgets:Line(frame, "line")
	frame.gList = CreateFrame("Frame", nil, frame)
	frame.gList:EnableMouseWheel(true)
	frame.gList:SetScript("OnMouseWheel", function(_, delta)
		page.gOffset = math.max(0, (page.gOffset or 0) - delta * 2)
		P.Refresh()
	end)
	frame.gRows = {}
	frame.gNone = Widgets:Text(frame.gList, "small", "text3")
	frame.gNone:SetPoint("TOPLEFT", 0, -8)
	frame:HookScript("OnHide", function() frame.search.box:ClearFocus() end)
	frame:SetScript("OnSizeChanged", function() P.Refresh() end)

	-- marteau sur les objets d'artisanat dans les sacs (0.7.180) : en bas de la colonne de gauche
	local cm = Widgets:Section(frame, L.SF_CM_SECTION)
	cm:SetPoint("BOTTOMLEFT", 0, 62)
	cm:SetWidth(LEFT_W)
	local function check(key, text, tip, y)
		local c = Widgets:Check(frame, function(on)
			module.db[key] = on
			P.CraftMarks:Refresh()
		end)
		c:SetPoint("BOTTOMLEFT", 0, y)
		local t = Widgets:Text(frame, "small", "text", text)
		t:SetPoint("LEFT", c, "RIGHT", 8, 0)
		Widgets:SetTooltip(c, text, tip)
		return c
	end
	frame.cmShow = check("craftMark", L.SF_CM_SHOW, L.SF_CM_SHOW_TIP, 30)
	frame.cmMine = check("craftMine", L.SF_CM_MINE, L.SF_CM_MINE_TIP, 4)
end

function P.Refresh()
	if not (page and page:IsVisible()) then return end
	local db = module.db
	page.cmShow:SetChecked(db.craftMark ~= false)
	page.cmMine:SetChecked(db.craftMine == true)
	local profs = professions()
	if not page.prof then page.prof = profs[1] and profs[1].name end
	local current
	-- gauche
	for _, r in ipairs(page.left) do r:Hide() end
	for i, e in ipairs(profs) do
		local r = leftRow(i)
		r.prof = e.name
		local on = e.name == page.prof
		if on then current = e end
		r.hover:SetAlpha(on and 0.6 or 0)
		r.icon:SetItem(profIcon(e), e.n > 0 and "text2" or "line2")
		r.icon:SetAlpha(e.n > 0 and 1 or 0.4)
		r.name:SetText(e.name)
		r.name:SetTextColor(T:RGB(on and "white" or (e.n > 0 and "text" or "text3")))
		r.dot:SetShown(on)
		r.sub:SetText(e.n > 0 and L.SF_COUNT:format(e.n, e.best) or L.SF_NONE)
		r.sub:SetTextColor(T:RGB(e.n > 0 and "text2" or "text3"))
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -(LIST_Y + 12 + (i - 1) * ROW))
		r:Show()
	end
	if not current then return end

	-- en-tête
	page.icon:SetItem(profIcon(current), "text2")
	page.title:SetText(current.name)
	local kind = Gather:Kind(current.name, L.SF_GATHER)
	if kind then
		page.titleSub:SetText(L.SF_GATHER_SUB:format(current.n))
	else
		page.titleSub:SetText(L.SF_TITLE_SUB:format(Recipes:AccountCount(db, current.name)))
	end

	-- qui pratique
	for _, r in ipairs(page.who) do
		for _, w in pairs(r) do w:Hide() end
	end
	table.sort(current.chars, function(a, b) return (a.p.rank or 0) > (b.p.rank or 0) end)
	-- métier de récolte : perso choisi (clic sur sa ligne), le plus haut par défaut
	local picked
	if kind then
		for _, it in ipairs(current.chars) do
			if it.key == page.pick[current.name] then picked = it end
		end
		picked = picked or current.chars[1]
	end
	local y = WHO_Y + 14
	for i, it in ipairs(current.chars) do
		local r = whoRow(i)
		local p = it.p
		r.icon:SetClass(it.c.class)
		r.icon:ClearAllPoints()
		r.icon:SetPoint("TOPLEFT", R0, -y)
		r.name:SetText(Data:DisplayName(it.c))
		r.name:SetTextColor(T:RGB(it.c.class or "text"))
		r.name:ClearAllPoints()
		r.name:SetPoint("TOPLEFT", R0 + 28, -(y - 1))
		local nextAt = Recipes:NextTierAt(p.max)
		local tiers = {}
		for w in (L.SF_TIERS or ""):gmatch("[^,]+") do tiers[#tiers + 1] = w end
		local tier = Recipes:Tier(p.max)
		if nextAt then
			local ready = (p.rank or 0) >= nextAt
			r.sub:SetText((ready and L.SF_NEXT_READY or L.SF_NEXT):format(tiers[tier + 1] or "", nextAt))
			r.sub:SetTextColor(T:RGB(ready and "accent" or "text2"))
		else
			r.sub:SetText(L.SF_TOP)
			r.sub:SetTextColor(T:RGB("text2"))
		end
		r.sub:ClearAllPoints()
		r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
		-- de droite à gauche : palier (90), niveau « 96 / 150 » (64), barre sur la place qui reste
		r.bar:ClearAllPoints()
		r.bar:SetPoint("TOPLEFT", R0 + 300, -(y + 8))
		r.bar:SetWidth(math.max(40, (page:GetWidth() or 0) - R0 - 300 - 90 - 64 - 12))
		r.bar:SetValue((p.max and p.max > 0) and (p.rank or 0) / p.max or 0, it.c.class or "text")
		r.level:SetText(("%d / %d"):format(p.rank or 0, p.max or 0))
		r.level:ClearAllPoints()
		r.level:SetPoint("RIGHT", page, "TOPRIGHT", -90, -(y + 9))
		r.level:SetWidth(64)
		r.level:SetJustifyH("RIGHT")
		r.tier:SetText(tiers[tier] or "")
		r.tier:ClearAllPoints()
		r.tier:SetPoint("RIGHT", page, "TOPRIGHT", 0, -(y + 9))
		r.tier:SetWidth(84)
		r.tier:SetJustifyH("RIGHT")
		for _, w in pairs(r) do w:Show() end
		local on = picked ~= nil and picked.key == it.key
		r.hover:ClearAllPoints()
		r.hover:SetPoint("TOPLEFT", page, "TOPLEFT", R0 - 7, -(y - 6))
		r.hover:SetPoint("BOTTOMRIGHT", page, "TOPRIGHT", 7, -(y + WHO_ROW + 2))
		r.hover:SetShown(on)
		r.sel:ClearAllPoints()
		r.sel:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
		r.sel:SetShown(on)
		r.hit:ClearAllPoints()
		r.hit:SetPoint("TOPLEFT", page, "TOPLEFT", R0 - 7, -(y - 6))
		r.hit:SetPoint("BOTTOMRIGHT", page, "TOPRIGHT", 7, -(y + WHO_ROW + 2))
		r.hit.key, r.hit.prof = it.key, current.name
		r.hit:SetShown(kind ~= nil)
		y = y + WHO_ROW + 6
	end
	page.whoNone:SetShown(#current.chars == 0)
	page.whoNone:ClearAllPoints()
	page.whoNone:SetPoint("TOPLEFT", R0, -(WHO_Y + 16))
	if #current.chars == 0 then y = y + 24 end

	-- métier de récolte : « Où monter » à la place des recettes
	local recipeParts = { page.recLabel, page.search, page.fAll, page.fUp, page.fCraft, page.recLine, page.list }
	local gatherParts = { page.gLabel, page.gFor, page.gNext, page.gLine, page.gList }
	for _, w in ipairs(recipeParts) do w:SetShown(not kind) end
	for _, w in ipairs(gatherParts) do w:SetShown(kind ~= nil) end
	if kind then return showGather(kind, y + 16, picked) end

	-- recettes : titre, recherche, filtres
	local ry = y + 16
	page.recLabel:ClearAllPoints()
	page.recLabel:SetPoint("TOPLEFT", R0, -(ry + 4))
	page.search:ClearAllPoints()
	-- après le titre, mesuré (point 5 + 6, texte, 14 d'air) : à 80 fixes, « RECETTES » touchait la case (0.7.145)
	local titleW = 11 + math.ceil(page.recLabel.title:GetStringWidth())
	page.recLabel:SetWidth(titleW)
	page.search:SetPoint("TOPLEFT", R0 + titleW + 14, -ry)
	page.fCraft:ClearAllPoints()
	page.fCraft:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -(ry + 2))
	page.fUp:ClearAllPoints()
	page.fUp:SetPoint("RIGHT", page.fCraft, "LEFT", -16, 0)
	page.fAll:ClearAllPoints()
	page.fAll:SetPoint("RIGHT", page.fUp, "LEFT", -16, 0)
	-- recherche : de « Recettes » jusqu'au premier filtre (largeur selon la place)
	page.search:SetPoint("TOPRIGHT", page.fAll, "TOPLEFT", -20, 2)
	for _, b in ipairs({ page.fAll, page.fUp, page.fCraft }) do
		local on = b.key == page.filter
		b.text:SetTextColor(T:RGB(on and "white" or "text2"))
		b.line:SetShown(on)
	end
	page.recLine:ClearAllPoints()
	page.recLine:SetPoint("TOPLEFT", R0, -(ry + 28))
	page.recLine:SetPoint("TOPRIGHT", 0, -(ry + 28))
	page.list:ClearAllPoints()
	page.list:SetPoint("TOPLEFT", R0, -(ry + 30))
	page.list:SetPoint("BOTTOMRIGHT", 0, 4)

	-- liste des recettes (virtuelle : autant de lignes que de place)
	local craft = page.filter == "craft"
	local rowH = craft and CRAFT_ROW or REC_ROW
	local rows = Recipes:Rows(db, Hydre.db.chars, current.name, page.filter, page.text, L.SF_OTHER,
		function(c, id) return (Hydre.Inventory:Count(c, id)) end)
	local fit = math.max(1, math.floor((page.list:GetHeight() or 200) / rowH))
	page.offset = math.max(0, math.min(page.offset or 0, #rows - fit))
	for _, r in ipairs(page.recs) do r:Hide() end
	for i = 1, math.min(fit, #rows - page.offset) do
		local rec = rows[page.offset + i]
		local r = recRow(i)
		local head = rec.header ~= nil
		r.icon:SetShown(not head)
		r.name:SetShown(not head)
		r.level:SetShown(not head and not craft)
		r.who:SetShown(not head)
		r.can:SetShown(craft)
		r:SetHeight(rowH)
		r.who:ClearAllPoints()
		r.who:SetPoint("LEFT", r.top, "LEFT", craft and 300 or 370, 0)
		r.who:SetPoint("RIGHT", r.top, "RIGHT", craft and -150 or 0, 0)
		r.head:SetShown(head)
		if head then r.head:SetText(T:SmallCaps(rec.header)) end
		local q = itemColor(rec.out)
		r.out = rec.out
		r.icon:SetItem(rec.icon, q)
		r.name:SetText(rec.name)
		r.name:SetTextColor(T:RGB(q))
		r.level:SetText(rec.trivial and L.SF_GREY_AT:format(rec.trivial) or "")
		local parts = {}
		for k, w in ipairs(craft and { rec.crafter } or rec.who or {}) do -- titre de catégorie : pas de persos
			local dot = T:Wrap("•", DIFF[w.diff] or "text3")
			parts[k] = dot .. " " .. T:Wrap(Data:DisplayName(w.c), w.c.class or "text")
		end
		r.who:SetText(table.concat(parts, "   "))
		-- « Fabricables » : combien, puis les composants
		for _, f in ipairs(r.reags) do f:Hide() end
		if craft then
			r.can:SetText(rec.can > 0 and L.SF_CAN:format(rec.can) or L.SF_MISSING:format(rec.missing))
			r.can:SetTextColor(T:RGB(rec.can > 0 and "accent" or "text3"))
			local x = 26
			for j, rg in ipairs(rec.reags) do
				local f = reagent(r, j)
				f.rg, f.crafter = rg, Data:DisplayName(rec.crafter.c)
				f.icon:SetItem(itemIcon(rg.id), itemColor(rg.id))
				f.name:SetText(itemName(rg.id))
				f.cnt:SetText(("%d / %d"):format(rg.total, rg.n))
				f.cnt:SetTextColor(T:RGB(REAG_COLOR[rg.state]))
				local w = 20 + math.ceil(f.name:GetStringWidth()) + 6 + math.ceil(f.cnt:GetStringWidth())
				f:SetWidth(w)
				f:ClearAllPoints()
				f:SetPoint("TOPLEFT", r, "TOPLEFT", x, -(REC_ROW + 1))
				f:Show()
				x = x + w + 22
			end
		end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -((i - 1) * rowH))
		r:SetPoint("TOPRIGHT", 0, -((i - 1) * rowH))
		r:Show()
	end
	local scanned = false
	for _, profs2 in pairs(db.known) do
		if profs2[current.name] then scanned = true end
	end
	local none = L.SF_NO_RECIPE
	if not scanned then
		none = L.SF_NOT_SEEN
	elseif craft then
		none = Recipes:HasReagents(db, current.name) and L.SF_NO_CRAFT or L.SF_NO_REAG
	end
	page.recNone:SetText(none)
	page.recNone:SetShown(#rows == 0)
end

---------------------------------------------------------------------------
-- Relevé à l'ouverture de la fenêtre d'un métier (regroupé : la liste arrive en rafales)
---------------------------------------------------------------------------
local queued = false
local told = {} -- métiers déjà annoncés dans le chat pendant cette séance
local function scan()
	if queued then return end
	queued = true
	Hydre:After(1, function()
		queued = false
		if not (module and module.running) then return end
		local key = Data:Key()
		local data = key and Recipes:Read()
		if not data then return end
		Recipes:Record(module.db, key, data, time(), function(id) return Recipes:Output(id) end)
		Hydre:Fire("HYDRE_RECIPES_SCANNED", data.prof)
		P.LevelUI:Show(key, Data:Current(), data)
		if not told[data.prof] then
			told[data.prof] = true
			local n = 0
			for _, r in ipairs(data.recipes) do
				if r.learned then n = n + 1 end
			end
			Hydre:Print(L.SF_SCANNED, data.prof, n, #data.recipes)
		end
		P.Refresh()
	end)
end

-- Maître de métier : niveau de métier requis et prix de chaque recette (pour le plan « monter le métier »).
local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local trainerTold = {}
local function readTrainer()
	if not (module and module.running) then return end
	local okS, skill = call(_G.IsTradeskillTrainer)
	if not (okS and safe(skill)) then return end
	local okN, n = call(_G.GetNumTrainerServices)
	n = okN and safe(n) or 0
	local db, seen, prof = module.db, 0, nil
	db.train = db.train or {}
	for i = 1, n do
		local ok, name, category = call(_G.GetTrainerServiceInfo, i)
		name, category = ok and safe(name), ok and safe(category)
		local okK, skName, skRank = call(_G.GetTrainerServiceSkillReq, i)
		skName, skRank = okK and safe(skName), okK and safe(skRank)
		if type(name) == "string" and category ~= "header" and type(skRank) == "number" then
			local okC, cost = call(_G.GetTrainerServiceCost, i)
			db.train[name] = { learn = skRank, price = okC and safe(cost) or 0, prof = type(skName) == "string" and skName or nil }
			seen, prof = seen + 1, prof or skName
		end
	end
	if seen > 0 and not trainerTold[prof or "?"] then
		trainerTold[prof or "?"] = true
		Hydre:Print(L.SF_TRAINER_SEEN, prof or "?", seen)
	end
end

-- Récolte : à l'ouverture d'un butin, minerai, herbe, cuir ou poisson (pêche) : sorte, zone, niveau du métier.
-- Lu dès LOOT_READY (0.7.173) : avec un ramassage rapide (HydreUI, autre addon, celui du jeu), tout est déjà pris
-- à LOOT_OPENED et rien n'était relevé. LOOT_OPENED reste en secours ; un butin n'est lu qu'une fois (lootRead : heure de la lecture,
-- oubliée à LOOT_CLOSED ou au bout de 2 s si le jeu ne l'envoie pas).
local lootRead
local function readLoot()
	if not (module and module.running) then return end
	if lootRead and _G.GetTime() - lootRead < 2 then return end
	local okN, n = call(_G.GetNumLootItems)
	n = okN and safe(n) or 0
	local items = {}
	for i = 1, n do
		local okL, link = call(_G.GetLootSlotLink, i)
		link = okL and safe(link)
		local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
		if id then
			local okI, _, _, qty = call(_G.GetLootSlotInfo, i)
			qty = okI and safe(qty)
			items[id] = (items[id] or 0) + (type(qty) == "number" and qty or 1)
		end
	end
	if not next(items) then return end
	lootRead = _G.GetTime()
	P.DisenchantUI:Loot(items) -- juste après un désenchantement : relevé de ce qu'il a donné
	local okF, fishing = call(_G.IsFishingLoot)
	local kind = Gather:KindOfLoot(items, P.GatherData or {}, okF and safe(fishing))
	if not kind then return end
	local okM, map = call(_G.C_Map and _G.C_Map.GetBestMapForUnit, "player")
	map = okM and safe(map)
	if type(map) ~= "number" then return end
	local c, key = Data:Current(), Data:Key()
	local i, profName = 0, nil
	for w in (L.SF_GATHER or ""):gmatch("[^,]+") do
		i = i + 1
		if Gather.KINDS[i] == kind then profName = w end
	end
	local p = c and c.professions and profName and c.professions[profName]
	Gather:Record(module.db, kind, map, items, p and p.rank, key, time())
end

-- Objet « recette » vu en jeu : retenu sous le nom de la recette qu'il apprend (Recipes:LearnItem, 0.7.150).
local RECIPE_CLASS = 9 -- classe d'objet « recette » du jeu (Enum.ItemClass.Recipe)
function P.LearnRecipeItem(id)
	if not (module and module.db) then return end
	local CI = _G.C_Item
	local okI, _, _, _, _, _, classID = pcall(CI and CI.GetItemInfoInstant, id)
	if not (okI and classID == RECIPE_CLASS) then return end
	local okN, name = pcall(CI.GetItemNameByID, id)
	if not okN or type(name) ~= "string" or (_G.issecretvalue and _G.issecretvalue(name)) then
		name = Hydre.db.itemNames and Hydre.db.itemNames[id]
	end
	Recipes:LearnItem(module.db, id, name, true)
end

-- Recettes déjà connues d'Hydre sans infobulle : objets des sacs, banques et courrier du compte, marchands relevés.
function P.ScanRecipeItems()
	if not (module and module.db) then return end
	for id in pairs(Hydre.db.itemNames or {}) do P.LearnRecipeItem(id) end
	for id in pairs(module.db.vendor or {}) do P.LearnRecipeItem(id) end
	for id in pairs(P.VendorData or {}) do P.LearnRecipeItem(id) end
end

local function on(self, event, fn)
	local util = _G.C_EventUtils
	if util and util.IsEventValid and not util.IsEventValid(event) then return end
	pcall(self.On, self, event, fn)
end

module = Hydre:RegisterModule({
	key = "savoirfaire",
	name = L.MOD_SF,
	desc = L.MOD_SF_DESC,
	defaultOn = true,
	order = 30,
	defaults = {
		catalog = {}, -- [métier] = toutes les recettes vues (Modules/SavoirFaire/Recipes.lua)
		known = {},   -- [clé du perso][métier] = recettes apprises, difficulté
		cats = {},    -- [métier] = catégories du jeu (nom, ordre dans la fenêtre du métier)
		train = {},   -- [nom de la recette] = { learn, price, prof } : relevé chez le maître de métier
		vendor = {},  -- [n° d'objet] = { price (à l'unité), who, zone } : relevé chez les marchands (ShopUI.lua)
		gathered = {}, -- [sorte][n° de carte] = récoltes des persos du compte (Gather.lua)
		deKeep = {},   -- [n° d'objet] = true : « à garder », jamais proposé au désenchantement (DisenchantUI.lua)
		deRare = true, -- proposer aussi les objets bleus et violets au désenchantement
		deSeen = {},   -- [« tranche:qualité:sorte »] = ce que les désenchantements ont vraiment donné
		recipeItems = {}, -- [nom de la recette] = n° de l'objet « recette » vu en jeu (Recipes:LearnItem, 0.7.150)
		craftMark = true,  -- marteau sur les objets des sacs qui servent à l'artisanat, ligne d'infobulle (0.7.180)
		craftMine = false, -- seulement les métiers du perso en jeu
		-- shop = { key, prof, items = { [n° d'objet] = quantité } } : liste d'achat (créée à la demande)
	},
	pages = {
		{
			key = "savoirfaire",
			label = L.PAGE_SF,
			tooltip = L.PAGE_SF_TIP,
			group = 2,
			order = 2,
			build = build,
			onShow = function() P.Refresh() end,
		},
	},
	OnEnable = function(self)
		for _, event in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED" }) do
			on(self, event, scan)
		end
		on(self, "TRADE_SKILL_CLOSE", function() P.LevelUI:Hide() end)
		on(self, "TRAINER_SHOW", function() Hydre:After(0.3, readTrainer) end)
		on(self, "TRAINER_UPDATE", readTrainer)
		P.LevelUI:SetModule(self)
		-- objets « recette » vus dans une infobulle (hôtel des ventes, Auctionator, butin, marchand...) : retenus pour
		-- leur prix. Le crochet du jeu ne se retire pas : il ne fait rien quand le module est coupé.
		local TDP, Enum = _G.TooltipDataProcessor, _G.Enum
		if TDP and TDP.AddTooltipPostCall and Enum and Enum.TooltipDataType and not P.tipHooked then
			P.tipHooked = true
			TDP.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
				if not (module and module.running and type(data) == "table") then return end
				local id = data.id
				if type(id) ~= "number" or (_G.issecretvalue and _G.issecretvalue(id)) then return end
				P.LearnRecipeItem(id)
				P.CraftMarks:AddTooltip(tip, id)
			end)
		end
		-- pour Repaire (par le noyau) : quels métiers se servent d'un objet ; index refait à chaque relevé de métier
		local idx
		Hydre:SetReagentSource("savoirfaire", function(id)
			if not idx then
				local names = {}
				for pid, name in (L.SF_GUIDE_PROFS or ""):gmatch("(%d+)=([^,]+)") do names[tonumber(pid)] = name end
				idx = Recipes:ReagentIndex(self.db, P.GuideData, names)
			end
			return idx[id]
		end)
		-- pour Repaire : métier de récolte d'un objet (minerais, herbes, cuirs de la table de récolte), nom du jeu
		local gatherOf
		Hydre:SetGatherSource("savoirfaire", function(id)
			if not gatherOf then
				gatherOf = {}
				local names = {}
				for w in (L.SF_GATHER or ""):gmatch("[^,]+") do names[#names + 1] = w end
				local GD = P.GatherData or {}
				for _, it in ipairs(GD.mining or {}) do gatherOf[it[1]] = names[1] end
				for _, it in ipairs(GD.herb or {}) do gatherOf[it[1]] = names[2] end
				for _, id2 in ipairs(GD.leather or {}) do gatherOf[id2] = names[3] end
			end
			return gatherOf[id]
		end)
		-- pour Repaire : métier d'un outil (nom du jeu)
		local toolOf
		Hydre:SetToolSource("savoirfaire", function(id)
			if not toolOf then
				toolOf = {}
				local names = {}
				for pid, name in (L.SF_GUIDE_PROFS or ""):gmatch("(%d+)=([^,]+)") do names[tonumber(pid)] = name end
				local i = 0
				for w in (L.SF_GATHER or ""):gmatch("[^,]+") do
					i = i + 1
					names["g" .. i] = w
				end
				for id2, p in pairs(TOOLS) do toolOf[id2] = names[p] end
			end
			return toolOf[id]
		end)
		-- pour Repaire : ce que le plan de montée d'un perso demande encore d'un composant (jusqu'à 300)
		local needs = {}
		Hydre:SetReagentNeed("savoirfaire", function(key, prof, id)
			local cacheKey = key .. "|" .. prof
			if not needs[cacheKey] then
				local c = Hydre.db.chars[key]
				local p = c and c.professions and c.professions[prof]
				local list = {}
				if p and p.rank and p.rank < 300 and self.db.catalog[prof] then
					local plan = P.Plan:Build(self.db, key, prof, p.rank, 300, { stock = {} })
					for _, s in ipairs(plan.steps) do
						for _, rg in ipairs(s.reag or {}) do list[rg.id] = (list[rg.id] or 0) + (rg.need or 0) end
					end
				end
				needs[cacheKey] = list
			end
			return needs[cacheKey][id] or 0
		end)
		self:On("HYDRE_RECIPES_SCANNED", function()
			idx = nil
			needs = {}
		end)
		P.ShopUI:SetModule(self)
		-- pour Rangement (centraliser l'or, 0.7.35) : ce que coûte la liste d'achat du perso
		Hydre:SetGoldNeedSource("savoirfaire", function(key)
			local e = P.ShopUI:GoldNeed(key)
			return e and { e } or nil
		end)
		on(self, "MERCHANT_SHOW", function() P.ShopUI:MerchantShown() end)
		on(self, "LOOT_READY", readLoot)
		on(self, "LOOT_OPENED", readLoot)
		on(self, "LOOT_CLOSED", function() lootRead = nil end)
		-- fabrication lancée par le bouton « Fabriquer la suite » (ou le jeu) : début, fin
		on(self, "TRADE_SKILL_CRAFT_BEGIN", function(id) P.LevelUI:CraftBegin(id) end)
		for _, ev in ipairs({ "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
			on(self, ev, function(unit) if unit == "player" then P.LevelUI:CraftStopped() end end)
		end
		on(self, "PLAYER_REGEN_ENABLED", function()
			P.LevelUI:CombatEnded()
			P.DisenchantUI:CombatEnded()
		end)
		-- désenchantement : panneau collé aux sacs (ouverts et fermés par le jeu)
		P.DisenchantUI:SetModule(self)
		P.CraftMarks:SetModule(self)
		P.CraftMarks:Start()
		P.DisenchantUI:HookBags()
		-- un addon de sacs (Baganator) crée ses fenêtres après nous : on les suit un peu plus tard (0.7.117)
		Hydre:After(5, function() if self.running then P.DisenchantUI:HookBags() end end)
		on(self, "BAG_UPDATE_DELAYED", function() P.DisenchantUI:BagsChanged() end)
		on(self, "MERCHANT_UPDATE", function() P.ShopUI:MerchantUpdated() end)
		on(self, "MERCHANT_CLOSED", function() P.ShopUI:MerchantClosed() end)
		self:On("HYDRE_WINDOW_SHOWN", function() P.Refresh() end)
		self:On("HYDRE_DATA_CHANGED", function(_, part)
			-- niveau d'un métier changé : le besoin des plans (pour Repaire) est recalculé
			if part == "professions" then needs = {} end
			P.Refresh()
			P.LevelUI:Refresh()
			P.ShopUI:Refresh()
		end)
		-- objets chargés par le jeu : une seule mise à jour pour une rafale de réponses
		local itemsQueued = false
		on(self, "ITEM_DATA_LOAD_RESULT", function()
			if itemsQueued then return end
			itemsQueued = true
			Hydre:After(0.3, function()
				itemsQueued = false
				P.Refresh()
			end)
		end)
	end,
	OnDisable = function()
		Hydre:SetReagentSource("savoirfaire", nil)
		Hydre:SetGatherSource("savoirfaire", nil)
		Hydre:SetToolSource("savoirfaire", nil)
		Hydre:SetReagentNeed("savoirfaire", nil)
		Hydre:SetGoldNeedSource("savoirfaire", nil)
		P.LevelUI:Hide()
		P.DisenchantUI:Hide()
		P.CraftMarks:Stop()
		P.ShopUI:MerchantClosed()
	end,
})
