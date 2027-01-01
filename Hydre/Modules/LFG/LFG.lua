-- Hydre, module LFG (0.7.47) : la recherche de groupe du jeu vue depuis le perso en jeu (maquette validée :
-- docs/maquette-lfg.png ; nom « LFG » choisi par le joueur). Rubrique dans la section de Quêtes.
-- À gauche les donjons rangés par niveau (pour toi, bientôt, trop faciles) avec le nombre de groupes trouvés ; au
-- milieu les groupes où il y a une place pour mes rôles, les autres groupes, les joueurs seuls ; à droite mes
-- demandes, mon message (en anglais) et les joueurs croisés, notés de 1 à 3 étoiles. Ne dépend que du noyau.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local M = Hydre.LFG.Calc
local S = Hydre.LFG.Search

local module, page
local LW, CX, CW, RX = 200, 225, 395, 645 -- colonne de gauche ; colonne du milieu (début, largeur) ; colonne de droite
local COL_Y = 128                         -- étiquettes des colonnes
local CARD_H, SOLO_H, ROW_H, SIDE_H, OTHER_H = 82, 42, 22, 34, 26
local TILE, TILE_STEP = 28, 33 -- membres et places libres des cartes (agrandis à la demande du joueur)
local MAX_REQ = 3
-- cartes montrées au plus (le titre garde le nombre total) : des centaines de groupes avec plusieurs langues
local MAX_FIT, MAX_OTHER, MAX_SOLO = 30, 20, 30
local ROLE_TEX = { tank = "roleTank", heal = "roleHeal", dps = "roleDps" }

---------------------------------------------------------------------------
-- Réglages du perso en jeu
---------------------------------------------------------------------------
local function me() return Data:Get(Data:Key()) or {} end

-- En groupe (pas en raid) : rôles de chacun et ce qui manque (M:Party) ; nil si seul.
local function readParty()
	local members = S:PartyMembers(module.db.partyRoles)
	return members and M:Party(members, M:Roles(Data:Key() and module.db.roles[Data:Key()], me().class)) or nil
end

-- Mon groupe, ou moi seul (un membre) : pour la fenêtre des messages reçus (Inbox.lua).
function Hydre.LFG.PartyOrMe()
	if not module then return nil end
	local party = readParty()
	if party then return party end
	local c = me()
	local mine = M:Roles(Data:Key() and module.db.roles[Data:Key()], c.class)
	return M:Party({ { name = Data:Key(), class = c.class, level = c.level, me = true } }, mine)
end

-- Mon rôle dans le groupe (nil : seul).
local function partyRole(party)
	for _, e in ipairs(party and party.list or {}) do
		if e.me then return e.role end
	end
	return nil
end

local function partyLead(party)
	for _, e in ipairs(party and party.list or {}) do
		if e.leader then return e end
	end
	return nil
end

-- « tank, 2 dégâts »
local function rolesText(roles)
	local out = {}
	for _, x in ipairs(M:Count(roles)) do
		local name = L["LFG_ROLE_LOW_" .. x.role:upper()]
		out[#out + 1] = x.n > 1 and (x.n .. " " .. name) or name
	end
	return table.concat(out, ", ")
end
Hydre.LFG.RolesText = rolesText

local function myRoles()
	local key = Data:Key()
	return M:Roles(key and module.db.roles[key], me().class)
end

local function category()
	local cats = S:Categories()
	for _, c in ipairs(cats) do
		if c.id == module.db.category then return c.id end
	end
	for _, c in ipairs(cats) do
		if c.id == 2 then return 2 end -- donjons
	end
	return cats[1] and cats[1].id or nil
end

local function chosen(cat)
	module.db.only[cat] = module.db.only[cat] or {}
	return module.db.only[cat]
end

local function ago(sec)
	if not sec or sec < 60 then return L.LFG_NOW end
	return L.LFG_AGO:format(Hydre:FormatDuration(sec))
end

local function roleIcon(parent, size)
	local t = parent:CreateTexture(nil, "ARTWORK")
	t:SetSize(size, size)
	return t
end

local function setRole(t, role, color)
	if ROLE_TEX[role] then
		t:SetTexture(T.tex[ROLE_TEX[role]])
		t:SetVertexColor(T:RGB(color or "text2"))
		t:Show()
	else
		t:Hide()
	end
end

local function fit(fs, w)
	fs:SetWidth(w)
	fs:SetWordWrap(false)
	if fs.SetMaxLines then fs:SetMaxLines(1) end
end

---------------------------------------------------------------------------
-- Haut : titre, Actualiser ; je joue (rôles), je cherche (catégorie, affiner)
---------------------------------------------------------------------------
local function chip(parent, role, text)
	local b = CreateFrame("Button", nil, parent)
	b.bg = b:CreateTexture(nil, "BACKGROUND")
	b.bg:SetAllPoints()
	b.bg:SetColorTexture(0, 0, 0, 0.25) -- léger creux sur le parchemin (0.7.136)
	Widgets:Border(b, "line2")
	b.icon = roleIcon(b, 11)
	b.icon:SetPoint("LEFT", 9, 0)
	b.text = Widgets:Text(b, "text", "text3", text)
	b.text:SetPoint("LEFT", 25, 0)
	b:SetSize(math.ceil(b.text:GetStringWidth()) + 36, 23)
	b.role = role
	b:SetScript("OnClick", function(self)
		local c = me()
		if not M:CanPlay(c.class, self.role) then return end
		local key = Data:Key()
		if not key then return end
		local r = myRoles()
		r[self.role] = not r[self.role] or nil
		module.db.roles[key] = r
		S:SetMyLFGRoles(myRoles()) -- les mêmes dans la recherche de groupe du jeu (0.7.185)
		Hydre.LFG.Refresh()
	end)
	b:SetScript("OnEnter", function(self)
		local c = me()
		Widgets:ShowTooltip(self, text, M:CanPlay(c.class, self.role) and L.LFG_ROLE_TIP or L.LFG_ROLE_NO)
	end)
	b:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	return b
end

local function refineMenu(owner)
	local cat = category()
	if not cat then return end
	local list = {}
	local only = chosen(cat)
	list[1] = { "all", L.LFG_REFINE_ALL, nil, on = next(only) == nil }
	for _, a in ipairs(S:Activities(cat)) do
		local lv = (a.min > 0) and (a.min .. "-" .. a.max) or nil
		list[#list + 1] = { a.id, a.name, lv, on = only[a.id] == true }
	end
	Widgets:Menu(owner, L.LFG_REFINE_TITLE, list, nil, function(v)
		if v == "all" then
			module.db.only[cat] = {}
		else
			only[v] = not only[v] or nil
		end
		Hydre.LFG.Refresh()
		refineMenu(owner) -- reste ouvert : on coche plusieurs donjons
	end)
end

-- Langues cherchées : celles choisies dans Hydre (aucune cochée : toutes), sinon au départ le filtre du jeu.
-- Langue du jeu (« enGB » compte comme « enUS ») : le jeu la renvoie toujours, cochée ou non.
local function ownLang()
	local loc = _G.GetLocale and _G.GetLocale()
	if loc == "enGB" then loc = "enUS" end
	for _, code in ipairs(S:Languages()) do
		if code == loc then return loc end
	end
	return nil
end

local function chosenLangs()
	return M:WithOwnLanguage(module.db.langs or S:GameLanguages(), ownLang())
end

-- Seul le français est cherché : message en français.
local function french() return M:FrenchOnly(chosenLangs()) end

local function langName(code)
	local k = "LFG_LANG_" .. code
	return L[k] ~= k and L[k] or code
end

local function langMenu(owner)
	local langs = chosenLangs()
	local codes = S:Languages()
	if #codes == 0 then return end
	local list = { width = 190, row = 20, actions = { { "*all", L.LFG_LANG_ALL }, { "*none", L.LFG_LANG_NONE } } }
	local own = ownLang()
	for _, code in ipairs(codes) do
		if code == own then -- toujours cherchée par le jeu : cochée, verrouillée
			list[#list + 1] = { code, langName(code) .. " · " .. L.LFG_LANG_ALWAYS, check = true, disabled = true }
		else
			list[#list + 1] = { code, langName(code), check = langs[code] == true }
		end
	end
	Widgets:Menu(owner, L.LFG_LANG_TITLE, list, nil, function(v)
		local set = {}
		if v == "*all" then
			for _, code in ipairs(codes) do set[code] = true end
		elseif v ~= "*none" and v ~= own then
			for code, on in pairs(langs) do set[code] = on or nil end
			set[v] = not set[v] or nil
		end
		module.db.langs = M:WithOwnLanguage(set, own) -- aucune cochée : toutes les langues
		Hydre.LFG.Refresh()
		langMenu(owner) -- reste ouvert : on coche plusieurs langues
	end)
end

-- Recherche : seulement dans un clic du joueur (bouton « Actualiser »), jamais lancée par une minuterie (bloquée par
-- le jeu, vérifié en jeu par /hydre lfgauto, 0.7.59).
local function search()
	local cat = category()
	local ids = {}
	for id in pairs(cat and chosen(cat) or {}) do ids[#ids + 1] = id end
	table.sort(ids)
	S:Search(cat, ids, chosenLangs()) -- dans le clic du joueur, jamais différée
end

---------------------------------------------------------------------------
-- En groupe : bandeau « Ton groupe » à la place de « Je joue » (maquette : docs/maquette-lfg-groupe.png)
---------------------------------------------------------------------------
local PARTY_TILE, PARTY_STEP, PARTY_W = 28, 33, 300 -- bandeau : laisse la place à « Ton annonce »

-- Mon rôle dans le groupe : gardé dans Hydre et donné au jeu (S:GiveRoles), qui le montre au groupe et dans l'annonce.
local function myRoleMenu(owner)
	local party = readParty()
	local mine
	for _, e in ipairs(party and party.list or {}) do
		if e.me then mine = e end
	end
	if not (mine and mine.name) then return end
	local list = { width = 150, row = 20 }
	for _, role in ipairs(M.ROLES) do
		if M:CanPlay(mine.class, role) then
			list[#list + 1] = { role, L["LFG_ROLE_" .. role:upper()], check = mine.role == role }
		end
	end
	Widgets:Menu(owner, L.LFG_PARTY_MYROLE_T, list, nil, function(role)
		module.db.partyRoles[mine.name] = role
		mine.role = role
		S:GiveRoles({ mine }, mine.leader)
		Hydre.LFG.Refresh()
	end)
end

local function buildParty(root)
	local band = CreateFrame("Frame", nil, root)
	band:SetPoint("TOPLEFT", 0, -60)
	band:SetSize(PARTY_W, 48)
	band.label = Widgets:Label(band, "")
	band.label:SetPoint("TOPLEFT", 0, 0)
	fit(band.label, PARTY_W) -- nom du chef trop long : coupé avant « Je cherche » (0.7.191)
	band.tiles, band.slots = {}, {}
	band.need = Widgets:Text(band, "text", "text")
	-- ton rôle dans le groupe : clic, menu des rôles de ta classe
	band.mine = CreateFrame("Button", nil, band)
	band.mine.text = Widgets:Text(band.mine, "small", "text2")
	band.mine.text:SetPoint("LEFT")
	band.mine:SetHeight(16)
	band.mine:SetScript("OnClick", function(self) myRoleMenu(self) end)
	band.mine:SetScript("OnEnter", function(self)
		self.text:SetTextColor(T:RGB("white"))
		Widgets:ShowTooltip(self, L.LFG_PARTY_MYROLE_T, L.LFG_PARTY_MYROLE_TIP)
	end)
	band.mine:SetScript("OnLeave", function(self)
		self.text:SetTextColor(T:RGB("text2"))
		Widgets:HideTooltip(self)
	end)
	band:Hide()
	root.party = band
end

local function buildTop(root)
	local title = Widgets:Text(root, "hero", "text", L.LFG_TITLE)
	title:SetPoint("TOPLEFT", 0, -20)
	local sub = Widgets:Text(root, "text", "text2", L.LFG_SUB)
	sub:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 10, 1)
	root.sub = sub
	root.refresh = Widgets:Button(root, L.LFG_REFRESH, true, function()
		if S.searching then return end
		search()
	end)
	root.refresh:SetPoint("TOPRIGHT", 0, -16)
	Widgets:SetTooltip(root.refresh, L.LFG_REFRESH, L.LFG_REFRESH_TIP)
	root.status = Widgets:Text(root, "small", "text3")
	root.status:SetPoint("RIGHT", root.refresh, "LEFT", -10, 0)

	local play = Widgets:Label(root, L.LFG_PLAY)
	play:SetPoint("TOPLEFT", 0, -60)
	root.play = play
	root.chips = {}
	local x = 0
	for _, r in ipairs({ { "tank", L.LFG_ROLE_TANK }, { "heal", L.LFG_ROLE_HEAL }, { "dps", L.LFG_ROLE_DPS } }) do
		local b = chip(root, r[1], r[2])
		b:SetPoint("TOPLEFT", x, -76)
		x = x + b:GetWidth() + 6
		root.chips[#root.chips + 1] = b
	end

	local look = Widgets:Label(root, L.LFG_LOOK)
	look:SetPoint("TOPLEFT", 280, -60)
	root.look = look
	root.cat = Widgets:Dropdown(root, 150, function()
		local list = {}
		for _, c in ipairs(S:Categories()) do list[#list + 1] = { c.id, c.name } end
		return list
	end, function(id)
		module.db.category = id
		root.focus = nil
		Hydre.LFG.Refresh()
	end)
	root.cat:SetPoint("TOPLEFT", 280, -75)
	root.refine = Widgets:Button(root, L.LFG_REFINE, false, function(self) refineMenu(self) end)
	root.refine:SetPoint("TOPLEFT", 438, -74)
	Widgets:SetTooltip(root.refine, L.LFG_REFINE, L.LFG_REFINE_TIP)
	root.langs = Widgets:Button(root, L.LFG_LANGS, false, function(self) langMenu(self) end)
	root.langs:SetPoint("LEFT", root.refine, "RIGHT", 6, 0)
	Widgets:SetTooltip(root.langs, L.LFG_LANGS, L.LFG_LANGS_TIP)

	local line = Widgets:Line(root, "line")
	line:SetPoint("TOPLEFT", 0, -110)
	line:SetPoint("TOPRIGHT", 0, -110)
	buildParty(root)
end

-- « Je cherche » : plus à droite en groupe, à côté du bandeau « Ton groupe ».
local function placeLook(x)
	if page.lookX == x then return end
	page.lookX = x
	page.look:SetPoint("TOPLEFT", x, -60)
	page.cat:SetPoint("TOPLEFT", x, -75)
	page.refine:SetPoint("TOPLEFT", x + 158, -74)
end

---------------------------------------------------------------------------
-- Gauche : donjons par niveau
---------------------------------------------------------------------------
local function dungeonRow(i)
	local rows = page.dungeons
	if rows[i] then return rows[i] end
	local r = CreateFrame("Button", nil, page)
	r:SetSize(LW + 12, ROW_H)
	r.sel = r:CreateTexture(nil, "BACKGROUND")
	r.sel:SetAllPoints()
	r.sel:SetColorTexture(T:Hollow())
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("LEFT", 6, 0)
	fit(r.name, 126) -- un vrai écart avant les niveaux (nom entier dans l'infobulle)
	r.lv = Widgets:Text(r, "small", "text3")
	r.lv:SetPoint("RIGHT", -34, 0)
	r.lv:SetJustifyH("RIGHT")
	r.pill = r:CreateTexture(nil, "ARTWORK")
	r.pill:SetTexture(T.tex.pill)
	r.pill:SetSize(20, 13)
	r.pill:SetPoint("RIGHT", -4, 0)
	r.n = Widgets:Text(r, "small", "bg")
	r.n:SetPoint("CENTER", r.pill, "CENTER", 0, 0)
	r.dash = Widgets:Text(r, "small", "text3", "-")
	r.dash:SetPoint("CENTER", r.pill, "CENTER", 0, 0)
	r:SetScript("OnClick", function(self)
		page.focus = (page.focus ~= self.id) and self.id or nil
		Hydre.LFG.Refresh()
	end)
	r:SetScript("OnEnter", function(self)
		local a = S:Activity(self.id)
		local lv = (a and a.min and a.min > 0) and L.LFG_LEVELS:format(a.min, a.max) or ""
		Widgets:ShowTooltip(self, a and a.full or "?", lv .. L.LFG_DUNGEON_TIP:format(self.count or 0))
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	rows[i] = r
	return r
end

local function sectionLabel(i, text, color)
	local list = page.ladderLabels
	local s = list[i]
	if not s then
		s = Widgets:Label(page, "")
		list[i] = s
	end
	s:SetText(T:SmallCaps(text))
	s:SetTextColor(T:RGB(color))
	return s
end

local function refreshLeft(counts, party)
	local c = me()
	local level = party and party.min or c.level or 1
	local top = party and party.max or level
	local cat = category()
	local ladder = M:Ladder(S:Activities(cat), level, top)
	for _, r in ipairs(page.dungeons) do r:Hide() end
	for _, s in ipairs(page.ladderLabels) do s:Hide() end
	page.youText:Hide()
	page.youLine:Hide()
	local y, n, k = COL_Y + 26, 0, 0
	local function rows(list, dim)
		for _, a in ipairs(list) do
			if y + ROW_H > 520 then return end
			n = n + 1
			local r = dungeonRow(n)
			r.id, r.count = a.id, counts[a.id] or 0
			local sel = page.focus == a.id
			r.sel:SetShown(sel)
			r.name:SetText(a.name)
			r.name:SetTextColor(T:RGB(sel and "white" or (dim and "text3" or "text")))
			r.lv:SetText(a.min > 0 and (a.min .. "-" .. a.max) or "")
			r.pill:SetShown(r.count > 0)
			r.n:SetShown(r.count > 0)
			r.dash:SetShown(r.count == 0)
			r.n:SetText(r.count)
			r.pill:SetVertexColor(T:RGB(dim and "label" or "gain"))
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", -6, -y)
			r:Show()
			y = y + ROW_H
		end
	end
	local function section(text, color, list, dim)
		if #list == 0 or y + 40 > 520 then return end
		k = k + 1
		local s = sectionLabel(k, text, color)
		s:ClearAllPoints()
		s:SetPoint("TOPLEFT", 0, -y)
		s:Show()
		y = y + 16
		rows(list, dim)
		y = y + 8
	end
	section(party and L.LFG_FOR_US or L.LFG_FOR_YOU, "gain", ladder.mine, false)
	-- repère « toi · niv. 27 » entre ce qui est pour toi et ce qui vient
	if #ladder.soon > 0 or #ladder.easy > 0 then
		page.youText:SetText(not party and L.LFG_YOU:format(level)
			or (level == top and L.LFG_US:format(level) or L.LFG_US_RANGE:format(level, top)))
		page.youText:SetTextColor(T:RGB(c.class or "text"))
		page.youText:ClearAllPoints()
		page.youText:SetPoint("TOPLEFT", 0, -y)
		page.youText:Show()
		page.youLine:SetColorTexture(T:RGB(c.class or "text"))
		page.youLine:ClearAllPoints()
		local tw = math.ceil(page.youText:GetStringWidth()) + 8
		page.youLine:SetPoint("TOPLEFT", page, "TOPLEFT", tw, -(y + 6))
		page.youLine:SetPoint("TOPRIGHT", page, "TOPLEFT", LW, -(y + 6))
		page.youLine:Show()
		y = y + 20
	end
	section(L.LFG_SOON, "gold", ladder.soon, true)
	section(L.LFG_EASY, "text3", ladder.easy, true)
	page.leftNone:SetShown(n == 0)
end

---------------------------------------------------------------------------
-- Milieu : groupes avec une place, autres groupes, joueurs seuls (défile à la molette)
---------------------------------------------------------------------------
local function header(i)
	local h = page.heads[i]
	if h then return h end
	local child = page.child
	h = {}
	h.label = Widgets:Section(child, "")
	h.right = Widgets:Text(child, "small", "text2")
	h.right:SetJustifyH("RIGHT")
	h.label:LineTo(h.right)
	page.heads[i] = h
	return h
end

local function placeHeader(i, y, text, right)
	local h = header(i)
	h.label:SetText(text)
	h.label:ClearAllPoints()
	h.label:SetPoint("TOPLEFT", 0, -y)
	h.label:SetPoint("TOPRIGHT", 0, -y)
	h.right:SetText(right or "")
	h.right:ClearAllPoints()
	h.right:SetPoint("TOPRIGHT", 0, -(y + 1))
	-- jamais sur l'étiquette : coupé (« ... ») s'il est trop long
	fit(h.right, math.min(math.ceil(h.right:GetUnboundedStringWidth()) + 2, CW - math.ceil(h.label.title:GetStringWidth()) - 40))
	h.label:Show()
	h.right:Show()
	return y + 26
end

local function slot(card, i, size)
	local s = card.slots[i]
	if s then return s end
	s = CreateFrame("Frame", nil, card)
	s:SetSize(size or TILE, size or TILE)
	-- même liseré arrondi que les icônes de classe
	s.border = s:CreateTexture(nil, "BORDER")
	s.border:SetAllPoints()
	s.border:SetTexture(T.tex.roundBorder)
	s.border:SetVertexColor(T:RGB("label"))
	if s.border.SetSnapToPixelGrid then
		s.border:SetSnapToPixelGrid(false)
		s.border:SetTexelSnappingBias(0)
	end
	s.icon = roleIcon(s, size and 10 or 14)
	s.icon:SetPoint("CENTER")
	card.slots[i] = s
	return s
end

local function tile(card, i, size)
	local t = card.tiles[i]
	if t then return t end
	t = Widgets:ClassIcon(card, size or TILE)
	card.tiles[i] = t
	return t
end

-- Clic droit : message privé vers le joueur de la ligne (0.7.192). frame.tell = son nom, remis à chaque remplissage ;
-- nil quand le jeu ne le donne pas (le clic ne fait rien et l'infobulle n'en parle pas).
local function tellOnRightClick(frame)
	frame:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" and self.tell and self:IsMouseOver() then
			Widgets:HideTooltip(self)
			S:Tell(self.tell)
		end
	end)
end

-- Texte d'infobulle suivi de « Clic droit : lui écrire », si c'est possible.
local function withTellHint(self, text)
	if not self.tell then return text end
	return (text and text ~= "") and (text .. "\n\n" .. L.LFG_TELL_TIP) or L.LFG_TELL_TIP
end

local function partyTip(self)
	local e = self.e
	if not e then return end
	local cls = e.class and (_G.LOCALIZED_CLASS_NAMES_MALE or {})[e.class] or "?"
	local role = L["LFG_ROLE_" .. e.role:upper()] .. (e.guessed and (" " .. L.LFG_PARTY_GUESSED) or "")
	Widgets:ShowTooltip(self, T:Wrap(e.name or L.LFG_UNKNOWN, e.class or "text"),
		L.LFG_PARTY_TIP:format(cls, e.level or 0, role)
		.. (e.name and ("\n\n" .. (e.me and L.LFG_PARTY_CLICK_ME or L.LFG_PARTY_CLICK)) or ""))
end

local function partyTile(band, i)
	local b = band.tiles[i]
	if b then return b end
	b = CreateFrame("Button", nil, band)
	b:SetSize(PARTY_TILE, PARTY_TILE)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b.icon = Widgets:ClassIcon(b, PARTY_TILE)
	b.icon:SetPoint("CENTER")
	-- pastille et point au-dessus de l'icône (cadre enfant : sinon cachés dessous)
	b.over = CreateFrame("Frame", nil, b)
	b.over:SetAllPoints()
	b.over:SetFrameLevel(b.icon:GetFrameLevel() + 2)
	-- rôle en pastille dans le coin
	b.badgeBg = b.over:CreateTexture(nil, "OVERLAY")
	b.badgeBg:SetSize(13, 13)
	b.badgeBg:SetPoint("BOTTOMRIGHT", 4, -4)
	b.badgeBg:SetColorTexture(T:RGB("bg"))
	b.badge = b.over:CreateTexture(nil, "OVERLAY", nil, 1)
	b.badge:SetSize(9, 9)
	b.badge:SetPoint("CENTER", b.badgeBg, "CENTER")
	-- toi : petit point de la couleur d'Hydre dessous
	b.dot = b.over:CreateTexture(nil, "OVERLAY")
	b.dot:SetSize(4, 4)
	b.dot:SetPoint("TOP", b, "BOTTOM", -3, -1)
	b.dot:SetColorTexture(T:RGB("accent"))
	-- clic : rôle suivant que sa classe peut tenir ; Maj + clic (clic droit sur toi) : rôle du jeu ou deviné ;
	-- clic droit sur un autre : message privé (0.7.192)
	b:SetScript("OnClick", function(self, button)
		local e = self.e
		if not (e and e.name) then return end
		if button == "RightButton" and not e.me then
			Widgets:HideTooltip(self)
			S:Tell(e.name)
			return
		end
		if button == "RightButton" or _G.IsShiftKeyDown() then
			module.db.partyRoles[e.name] = nil
		else
			local k = M.ORDER[e.role] or 0
			for step = 1, 3 do
				local role = M.ROLES[(k + step - 1) % 3 + 1]
				if M:CanPlay(e.class, role) then
					module.db.partyRoles[e.name] = role
					S:GiveRoles({ { role = role, unit = e.unit, me = e.me } }, e.me and e.leader)
					break
				end
			end
		end
		Hydre.LFG.Refresh()
		partyTip(self)
	end)
	b:SetScript("OnEnter", partyTip)
	b:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	band.tiles[i] = b
	return b
end

local function refreshParty(party)
	local band = page.party
	page.play:SetShown(not party)
	for _, b in ipairs(page.chips) do b:SetShown(not party) end
	band:SetShown(party ~= nil)
	page.sub:SetText(party and L.LFG_SUB_US or L.LFG_SUB)
	placeLook(party and PARTY_W + 10 or 280)
	if not party then return end
	local lead = partyLead(party)
	band.label:SetText(T:SmallCaps(L.LFG_PARTY:format(party.size) .. " · "
		.. ((lead and lead.me) and L.LFG_PARTY_LEAD or L.LFG_PARTY_CHIEF:format(lead and lead.name or "?"))))
	for _, b in ipairs(band.tiles) do b:Hide() end
	for _, s in ipairs(band.slots) do s:Hide() end
	local x, mine = 0, nil
	for i, e in ipairs(party.list) do
		local b = partyTile(band, i)
		b.e = e
		b.icon:SetClass(e.class)
		setRole(b.badge, e.role, e.guessed and "text2" or "text")
		b.dot:SetShown(e.me == true)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", x, -16)
		b:Show()
		x = x + PARTY_STEP
		if e.me then mine = e end
	end
	for i, role in ipairs(party.need) do
		local s = slot(band, i)
		setRole(s.icon, role, "text2")
		s:ClearAllPoints()
		s:SetPoint("TOPLEFT", x, -16)
		s:Show()
		x = x + PARTY_STEP
	end
	band.need:ClearAllPoints()
	band.need:SetPoint("TOPLEFT", x + 6, -17)
	fit(band.need, PARTY_W - x - 6)
	band.need:SetText(#party.need > 0 and L.LFG_PARTY_NEED:format(rolesText(party.need)) or L.LFG_PARTY_COMPLETE)
	band.mine:ClearAllPoints()
	band.mine:SetPoint("TOPLEFT", x + 6, -31)
	band.mine.text:SetText(L.LFG_PARTY_MYROLE:format(mine and L["LFG_ROLE_LOW_" .. mine.role:upper()] or "?"))
	band.mine:SetWidth(math.ceil(band.mine.text:GetStringWidth()) + 4)
end

local function cardTip(self)
	local r = self.r
	if not r then return end
	local lines = {}
	for _, m in ipairs(r.list or {}) do
		local cls = m.class and (_G.LOCALIZED_CLASS_NAMES_MALE or {})[m.class] or "?"
		local role = m.role and L["LFG_ROLE_" .. m.role:upper()] or nil
		lines[#lines + 1] = T:Wrap(m.name or "?", m.class or "text") .. "  " .. cls .. (m.level and (" " .. m.level) or "")
			.. (role and (" · " .. role) or "") .. (m.leader and (" · " .. L.LFG_LEADER) or "")
	end
	if r.comment and r.comment ~= "" then lines[#lines + 1] = "\n" .. r.comment end
	if self.buffList and #self.buffList > 0 then
		local names = {}
		for _, k in ipairs(self.buffList) do names[#names + 1] = L["LFG_B_" .. k] end
		lines[#lines + 1] = "\n" .. T:Wrap(L.LFG_BUFFS_TIP:format(table.concat(names, ", ")), "gain")
	end
	local a = S:Activity(r.activity)
	Widgets:ShowTooltip(self, a and a.full or L.LFG_TITLE, withTellHint(self, table.concat(lines, "\n")))
end

local function card(i)
	local list = page.cards
	if list[i] then return list[i] end
	local c = CreateFrame("Frame", nil, page.child)
	c:SetHeight(CARD_H)
	c.bg = c:CreateTexture(nil, "BACKGROUND")
	c.bg:SetAllPoints()
	Widgets:Border(c, "line2")
	c.leader = Widgets:Text(c, "text", "text")
	c.leader:SetPoint("TOPLEFT", 12, -9)
	c.chief = Widgets:Text(c, "small", "text3", L.LFG_CHIEF)
	c.chief:SetPoint("BOTTOMLEFT", c.leader, "BOTTOMRIGHT", 4, 0)
	c.age = Widgets:Text(c, "small", "text3")
	c.age:SetPoint("TOPRIGHT", -12, -10)
	c.note = Widgets:Text(c, "small", "text2")
	c.buffs = Widgets:Text(c, "small", "gain")
	c.buffs:SetPoint("BOTTOMLEFT", 12, 7)
	c.tiles, c.slots = {}, {}
	c.ask = Widgets:Button(c, L.LFG_ASK, true, function(self)
		local cd = self:GetParent()
		if cd.r then S:Ask(cd.r, cd.role, french()) end
	end)
	c.ask:SetPoint("BOTTOMRIGHT", -12, 8)
	c.asked = Widgets:Button(c, L.LFG_ASKED, false)
	c.asked:SetPoint("BOTTOMRIGHT", -12, 8)
	c.state = Widgets:Text(c, "small", "text3")
	c.state:SetPoint("BOTTOMRIGHT", -12, 10)
	-- nouveau groupe (absent de la recherche précédente) : « nouveau » près de l'âge, liseré de la couleur d'Hydre et
	-- halo qui pulse trois fois à son arrivée
	c.newTag = Widgets:Label(c, L.LFG_NEW, "accent")
	c.newTag:SetPoint("RIGHT", c.age, "LEFT", -8, 0)
	c.glow = CreateFrame("Frame", nil, c)
	c.glow:SetPoint("TOPLEFT", -3, 3)
	c.glow:SetPoint("BOTTOMRIGHT", 3, -3)
	Widgets:Border(c.glow, "accent")
	c.glow:SetAlpha(0)
	local pulse = c.glow:CreateAnimationGroup()
	pulse:SetLooping("BOUNCE")
	local fade = pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(0)
	fade:SetToAlpha(1)
	fade:SetDuration(0.45)
	c.pulse = pulse
	c:EnableMouse(true)
	tellOnRightClick(c)
	c:SetScript("OnEnter", cardTip)
	c:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	Widgets:SetTooltip(c.ask, L.LFG_ASK, L.LFG_ASK_TIP)
	list[i] = c
	return c
end

-- Halo d'un nouveau groupe : trois pulsations, une seule fois par groupe.
local function flash(c, r)
	if r.flashed then return end
	r.flashed = true
	c.pulse:Play()
	Hydre:After(2.7, function()
		c.pulse:Stop()
		c.glow:SetAlpha(0)
	end)
end

local function fillCard(c, r, roles, dim, requests)
	c.r, c.tell = r, r.leader
	local new = r.new and not dim
	c:SetBorderColor(new and "accent" or "line2")
	c.newTag:SetShown(new)
	if new then flash(c, r) end
	c.role = not dim and M:FitRole(r, roles) or nil
	c.bg:SetColorTexture(0, 0, 0, dim and 0.12 or 0.25) -- léger creux sur le parchemin (0.7.136)
	c.leader:SetText(r.leader or r.leaderSecret or L.LFG_UNKNOWN)
	c.leader:SetTextColor(T:RGB(dim and "text3" or (r.leaderClass or "text")))
	c.age:SetText(ago(r.age))
	-- places dans l'ordre tank, soins, dégâts : membres (icône de classe) et places libres (rôle attendu)
	for _, t in ipairs(c.tiles) do t:Hide() end
	for _, s in ipairs(c.slots) do s:Hide() end
	local x, nt, ns = 12, 0, 0
	local members = r.list or {}
	for i, p in ipairs(M:Layout(r)) do
		if i > 5 then break end
		local f
		if p.empty then
			ns = ns + 1
			f = slot(c, ns)
			setRole(f.icon, p.role, "text2")
		else
			nt = nt + 1
			f = tile(c, nt)
			f:SetClass(p.member and p.member.class or nil) -- aussi dans les groupes grisés (demande du joueur)
		end
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", x, -29)
		f:Show()
		x = x + TILE_STEP
	end
	c.note:ClearAllPoints()
	c.note:SetPoint("TOPLEFT", x + 6, -38)
	fit(c.note, CW - x - 110)
	c.note:SetText(r.comment or "")
	c.note:SetTextColor(T:RGB(dim and "text3" or "text2"))
	local c0 = me()
	c.buffList = dim and {} or M:BuffsBrought(c0.class, c0.level, members)
	c.buffs:SetText(#c.buffList > 0 and L.LFG_BUFFS_N:format(#c.buffList) or "")
	-- bouton
	local asked = r.leader and requests[r.leader]
	c.ask:SetShown(not dim and r.leader ~= nil and not asked)
	c.asked:SetShown(not dim and asked ~= nil)
	c.state:SetShown(dim or r.leader == nil)
	c.state:SetText(dim and (M:Full(r) and L.LFG_FULL or L.LFG_NO_PLACE) or L.LFG_NO_LEADER)
end

-- En groupe, un groupe qui ne nous prend pas tous : ligne courte grisée, la raison à droite.
local function whyText(r, party)
	if r.why == "full" then return L.LFG_FULL end
	if r.why == "size" then return L.LFG_WHY_SIZE:format(r.whyN or 0, party.size) end
	if r.why and L["LFG_ROLE_LOW_" .. r.why:upper()] then return L.LFG_WHY_ROLE:format(L["LFG_ROLE_LOW_" .. r.why:upper()]) end
	return L.LFG_NO_PLACE
end

local function otherRow(i)
	local list = page.others
	if list[i] then return list[i] end
	local o = CreateFrame("Frame", nil, page.child)
	o:SetHeight(OTHER_H)
	o.leader = Widgets:Text(o, "text", "text3")
	o.leader:SetPoint("LEFT", 0, 0)
	fit(o.leader, 110)
	o.tiles, o.slots = {}, {}
	o.why = Widgets:Text(o, "small", "text3")
	o.why:SetPoint("RIGHT", 0, 0)
	o.why:SetJustifyH("RIGHT")
	o.line = Widgets:Line(o, "line")
	o.line:SetPoint("BOTTOMLEFT")
	o.line:SetPoint("BOTTOMRIGHT")
	o:EnableMouse(true)
	tellOnRightClick(o)
	o:SetScript("OnEnter", cardTip)
	o:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	list[i] = o
	return o
end

local function fillOther(o, r, party)
	o.r, o.buffList, o.tell = r, nil, r.leader
	o.leader:SetText(r.leader or r.leaderSecret or L.LFG_UNKNOWN)
	for _, t in ipairs(o.tiles) do t:Hide() end
	for _, s in ipairs(o.slots) do s:Hide() end
	local x, nt, ns = 116, 0, 0
	for i, p in ipairs(M:Layout(r)) do
		if i > 5 then break end
		local f
		if p.empty then
			ns = ns + 1
			f = slot(o, ns, 18)
			setRole(f.icon, p.role, "text3")
		else
			nt = nt + 1
			f = tile(o, nt, 18)
			f:SetClass(p.member and p.member.class or nil)
			f:SetAlpha(0.5)
		end
		f:ClearAllPoints()
		f:SetPoint("LEFT", x, 0)
		f:Show()
		x = x + 22
	end
	fit(o.why, CW - x - 8)
	o.why:SetText(whyText(r, party))
end

local function soloRow(i)
	local list = page.solos
	if list[i] then return list[i] end
	local r = CreateFrame("Frame", nil, page.child)
	r:SetHeight(SOLO_H)
	r.icon = Widgets:ClassIcon(r, 24)
	r.icon:SetPoint("LEFT", 0, 0)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 32, -5)
	fit(r.name, 160)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	r.roles = {} -- sur la ligne du nom : le texte du dessous peut passer sous les icônes (0.7.191)
	for k = 1, 3 do
		r.roles[k] = roleIcon(r, 11)
		r.roles[k]:SetPoint("LEFT", r, "TOPLEFT", 200 + (k - 1) * 16, -12)
	end
	r.invite = Widgets:Button(r, L.LFG_INVITE, false, function(self)
		local row = self:GetParent()
		if row.r then S:Invite(row.r) end
	end)
	r.invite:SetPoint("RIGHT", 0, 0)
	r.invited = Widgets:Text(r, "small", "text3", L.LFG_INVITED)
	r.invited:SetPoint("RIGHT", -12, 0)
	-- nouveau joueur seul : fond légèrement éclairé, trait à gauche, « nouveau »
	r.hl = r:CreateTexture(nil, "BACKGROUND")
	r.hl:SetPoint("TOPLEFT", -6, 2)
	r.hl:SetPoint("BOTTOMRIGHT", 6, -2)
	r.hl:SetColorTexture(T:RGB("accent"))
	r.hl:SetAlpha(0.1)
	r.bar = r:CreateTexture(nil, "ARTWORK")
	r.bar:SetPoint("TOPLEFT", -6, 2)
	r.bar:SetPoint("BOTTOMLEFT", -6, -2)
	r.bar:SetWidth(2)
	r.bar:SetColorTexture(T:RGB("accent"))
	r.newTag = Widgets:Label(r, L.LFG_NEW, "accent")
	r.newTag:SetPoint("LEFT", 260, 0)
	r.line = Widgets:Line(r, "line")
	r.line:SetPoint("BOTTOMLEFT")
	r.line:SetPoint("BOTTOMRIGHT")
	r:EnableMouse(true)
	tellOnRightClick(r)
	r:SetScript("OnEnter", function(self)
		if not self.r then return end
		local text = withTellHint(self, self.r.comment)
		if text and text ~= "" then Widgets:ShowTooltip(self, self.r.leader or "?", text) end
	end)
	r:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	list[i] = r
	return r
end

local function minLevel(id)
	local a = S:Activity(id)
	return a and a.min or nil
end

local function refreshCentre(roles, requests, party)
	local child = page.child
	for _, h in ipairs(page.heads) do
		h.label:Hide()
		h.right:Hide()
	end
	for _, c in ipairs(page.cards) do c:Hide() end
	for _, r in ipairs(page.solos) do r:Hide() end
	for _, o in ipairs(page.others) do o:Hide() end
	local split = party and M:SplitParty(S.results, party, page.focus, minLevel) or M:Split(S.results, roles, page.focus)
	local lead = partyLead(party)
	local canInvite = not party or (lead ~= nil and lead.me == true)
	local focus = page.focus and S:Activity(page.focus)
	local where = focus and (" · " .. focus.name) or ""
	local wanted = {}
	for _, role in ipairs(M.ROLES) do
		if roles[role] then wanted[#wanted + 1] = L["LFG_ROLE_LOW_" .. role:upper()] end
	end
	local y, nc = 0, 0
	local fresh = 0
	for _, r in ipairs(split.fit) do
		if r.new then fresh = fresh + 1 end
	end
	local fitText = party and L.LFG_FIT_US_N:format(#split.fit, rolesText((function()
		local list = {}
		for _, e in ipairs(party.list) do list[#list + 1] = e.role end
		return list
	end)())) or L.LFG_FIT_N:format(#split.fit, table.concat(wanted, " / "))
	y = placeHeader(1, y, party and L.LFG_FIT_US or L.LFG_FIT, fitText .. where
		.. (fresh > 0 and (" · " .. (fresh == 1 and L.LFG_NEW_1 or L.LFG_NEW_N:format(fresh))) or ""))
	for k, r in ipairs(split.fit) do
		if k > MAX_FIT then break end
		nc = nc + 1
		local c = card(nc)
		fillCard(c, r, roles, false, requests)
		c:ClearAllPoints()
		c:SetPoint("TOPLEFT", 0, -y)
		c:SetPoint("TOPRIGHT", 0, -y)
		c:Show()
		y = y + CARD_H + 8
	end
	if #split.fit == 0 then y = y + 4 end
	if #split.other > 0 and party then
		y = placeHeader(2, y + 14, L.LFG_OTHERS_US, L.LFG_OTHERS_US_N:format(#split.other))
		for k, r in ipairs(split.other) do
			if k > MAX_OTHER then break end
			local o = otherRow(k)
			fillOther(o, r, party)
			o:ClearAllPoints()
			o:SetPoint("TOPLEFT", 0, -y)
			o:SetPoint("TOPRIGHT", 0, -y)
			o:Show()
			y = y + OTHER_H + 2
		end
	elseif #split.other > 0 then
		y = placeHeader(2, y + 14, L.LFG_OTHERS, L.LFG_OTHERS_N:format(#split.other))
		for k, r in ipairs(split.other) do
			if k > MAX_OTHER then break end
			nc = nc + 1
			local c = card(nc)
			fillCard(c, r, roles, true, requests)
			c:ClearAllPoints()
			c:SetPoint("TOPLEFT", 0, -y)
			c:SetPoint("TOPRIGHT", 0, -y)
			c:Show()
			y = y + CARD_H + 8
		end
	end
	if #split.solo > 0 then
		if party then
			y = placeHeader(3, y + 14, L.LFG_SOLO_US, #party.need > 0 and L.LFG_PARTY_NEED:format(rolesText(party.need))
				or L.LFG_PARTY_COMPLETE)
		else
			y = placeHeader(3, y + 14, L.LFG_SOLO, L.LFG_SOLO_N:format(#split.solo) .. where)
		end
		for i, r in ipairs(split.solo) do
			if i > MAX_SOLO then break end
			local row = soloRow(i)
			row.r, row.tell = r, r.leader
			-- en groupe : trait vert s'il comble un rôle qui manque, grisé si ses rôles sont pris ou s'il est trop bas
			local good = party and r.forUs == "need"
			local dimmed = party and (r.forUs == "have" or r.forUs == "low")
			row.hl:SetShown(r.new == true)
			row.bar:SetShown(r.new == true or good == true)
			row.bar:SetColorTexture(T:RGB(r.new and "accent" or "gain"))
			row.icon:SetClass(r.class)
			row.icon:SetAlpha(dimmed and 0.5 or 1)
			row.name:SetText(r.leader or r.leaderSecret or L.LFG_UNKNOWN)
			row.name:SetTextColor(T:RGB(dimmed and "text3" or (r.class or "text")))
			local cls = r.class and (_G.LOCALIZED_CLASS_NAMES_MALE or {})[r.class] or "?"
			if party then
				local tag
				if good then
					tag = T:Wrap(L.LFG_SOLO_NEED:format(L["LFG_ROLE_LOW_" .. r.forRole:upper()]), "gain")
				elseif r.forUs == "have" then
					tag = L.LFG_SOLO_HAVE:format(L["LFG_ROLE_LOW_" .. r.forRole:upper()])
				elseif r.forUs == "low" then
					local a = S:Activity(r.activity)
					tag = L.LFG_SOLO_LOW:format(a and a.name or "?")
				end
				row.sub:SetText(L.LFG_LEVEL_N:format(r.level or 0) .. (tag and (" · " .. tag) or ""))
			else
				row.sub:SetText(L.LFG_SOLO_SUB:format(cls:lower(), r.level or 0))
			end
			local k = 0
			for _, t in ipairs(row.roles) do t:Hide() end
			for _, role in ipairs(M.ROLES) do
				if r.roles and r.roles[role] then
					k = k + 1
					setRole(row.roles[k], role, "text2")
				end
			end
			local done = r.leader and requests[r.leader]
			row.invite:SetShown(canInvite and r.leader ~= nil and not done)
			row.invited:SetShown(done ~= nil)
			-- texte coupé avant « nouveau », « Inviter » ou « invité », jamais dessous (0.7.191)
			local right = CW
			if row.invite:IsShown() then
				row.invite:SetWidth(math.ceil(row.invite.label:GetStringWidth()) + 28) -- la taille du texte a pu changer
				right = right - row.invite:GetWidth()
			end
			if done then right = right - 12 - row.invited:GetStringWidth() end
			-- grands textes : « nouveau » caché s'il n'a pas la place (le fond éclairé et le trait restent)
			local tag = r.new == true and 260 + row.newTag:GetStringWidth() + 8 <= right
			row.newTag:SetShown(tag)
			if tag then right = 260 end
			fit(row.sub, right - 32 - 8)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", 0, -y)
			row:SetPoint("TOPRIGHT", 0, -y)
			row:Show()
			y = y + SOLO_H + 4
		end
	end
	-- rien trouvé : pourquoi
	local none = #split.fit + #split.other + #split.solo == 0
	page.centreNone:SetShown(none)
	if none then
		page.centreNone:SetText(not S:Available() and L.LFG_UNAVAILABLE
			or (S.searching and L.LFG_SEARCHING) or (S.hidden and L.LFG_HIDDEN) or (S.last and L.LFG_NONE) or L.LFG_FIRST)
		page.centreNone:ClearAllPoints()
		page.centreNone:SetPoint("TOPLEFT", 0, -(y + 6))
	end
	child:SetHeight(y + 30)
	local range = page.scroll:GetVerticalScrollRange()
	if page.scroll:GetVerticalScroll() > range then page.scroll:SetVerticalScroll(range) end
end

---------------------------------------------------------------------------
-- Droite : mes demandes, mon message, joueurs croisés
---------------------------------------------------------------------------
local function sideRow(list, i)
	if list[i] then return list[i] end
	local r = CreateFrame("Frame", nil, page)
	r:SetHeight(SIDE_H)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 0, -2)
	fit(r.name, 140)
	r.right = Widgets:Text(r, "small", "text3")
	r.right:SetPoint("TOPRIGHT", 0, -4)
	r.right:SetJustifyH("RIGHT")
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
	fit(r.sub, 220)
	local line = Widgets:Line(r, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	r:EnableMouse(true)
	tellOnRightClick(r)
	r:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	list[i] = r
	return r
end

local function preview()
	local roles = myRoles()
	local role = partyRole(readParty())
	for _, k in ipairs(M.ROLES) do
		if roles[k] and not role then role = k end
	end
	local act = page.focus
	if not act then
		local ladder = M:Ladder(S:Activities(category()), me().level or 1)
		act = ladder.mine[1] and ladder.mine[1].id
	end
	return S:Message(act, role, french())
end

local function refreshRight()
	local now = _G.time()
	local req = M:SortedRequests(S:Requests())
	for _, r in ipairs(page.reqRows) do r:Hide() end
	local y = COL_Y + 26
	for i, e in ipairs(req) do
		if i > MAX_REQ then break end
		local r = sideRow(page.reqRows, i)
		local q = e.r
		r.tell = e.name
		r.name:SetText(e.name)
		r.name:SetTextColor(T:RGB(q.class or "text"))
		local since = Hydre:FormatDuration(now - (q.t or now))
		if q.state == "replied" then
			r.right:SetText(L.LFG_REQ_REPLIED)
			r.right:SetTextColor(T:RGB("gain"))
		elseif q.state == "invited" then
			r.right:SetText(L.LFG_REQ_INVITED:format(since))
			r.right:SetTextColor(T:RGB("text2"))
		else
			r.right:SetText(L.LFG_REQ_WAIT:format(since))
			r.right:SetTextColor(T:RGB("gold"))
		end
		local a = S:Activity(q.activity)
		local where = a and a.name or ""
		r.sub:SetText(q.reply and (where .. (where ~= "" and " · " or "") .. L.LFG_QUOTE:format(q.reply)) or where)
		r:SetScript("OnEnter", function(self)
			Widgets:ShowTooltip(self, e.name, withTellHint(self, q.reply))
		end)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", RX, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r:Show()
		-- nom coupé avant l'état à droite (« en attente · 0 min »), jamais par-dessus (0.7.51)
		local w = r:GetWidth() or 0
		if w > 0 then fit(r.name, math.max(40, math.min(140, w - r.right:GetStringWidth() - 12))) end
		y = y + SIDE_H + 2
	end
	page.reqNone:SetShown(#req == 0)
	page.clear:SetShown(#req > 0)
	-- message
	if not page.msg:HasFocus() then page.msg:SetText(preview()) end
	page.msgLang:SetText(french() and L.LFG_FRENCH or L.LFG_ENGLISH)
	-- joueurs croisés
	for _, r in ipairs(page.metRows) do r:Hide() end
	y = page.metY + 26
	local met = M:SortedMet(module.db.met)
	-- autant de lignes entières que la page en contient, 8 de marge en bas (0.7.191 : la dernière était coupée)
	local height = page:GetHeight() or 0
	if height < 100 then height = 547 end -- tout premier affichage : taille pas encore calculée
	local maxMet = math.max(1, math.floor((height - y - 8 + 2) / (SIDE_H + 2)))
	for i, x in ipairs(met) do
		if i > maxMet then break end
		local r = sideRow(page.metRows, i)
		if not r.stars then
			r.stars = {}
			for k = 1, 3 do
				local b = CreateFrame("Button", nil, r)
				b:SetSize(14, 14)
				b:SetPoint("RIGHT", -(3 - k) * 16, 0)
				b.tex = b:CreateTexture(nil, "ARTWORK")
				b.tex:SetAllPoints()
				b:SetScript("OnClick", function(self) S:Rate(self:GetParent().who, k) end)
				b:SetScript("OnEnter", function(self) Widgets:ShowTooltip(self, L["LFG_STARS_" .. k], L.LFG_STARS_TIP) end)
				b:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
				r.stars[k] = b
			end
		end
		local e = x.e
		r.who, r.tell = x.name, x.name
		r.name:SetText(x.name)
		r.name:SetTextColor(T:RGB(e.class or "text"))
		r.right:SetText("")
		local when = (now - (e.t or now) < 86400) and L.LFG_TODAY or L.LFG_DAYS:format(math.floor((now - e.t) / 86400))
		r.sub:SetText((e.where and (e.where .. " · ") or "") .. when)
		for k, b in ipairs(r.stars) do
			local on = (e.stars or 0) >= k
			b.tex:SetTexture(on and T.tex.star or T.tex.starLine)
			b.tex:SetVertexColor(T:RGB(on and "gold" or "label"))
		end
		local full = r.sub:GetText()
		r:SetScript("OnEnter", function(self) Widgets:ShowTooltip(self, x.name, withTellHint(self, full)) end)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", RX, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r:Show()
		-- nom et lieu coupés avant les étoiles, jamais dessous (0.7.51) ; le texte entier au survol
		local w = r:GetWidth() or 0
		if w > 0 then
			fit(r.name, math.max(40, math.min(140, w - 58)))
			fit(r.sub, math.max(40, w - 58))
		end
		y = y + SIDE_H + 2
	end
	page.metNone:SetShown(#met == 0)
end

local function buildRight(root)
	local function head(text, y)
		local l = Widgets:Section(root, text)
		l:SetPoint("TOPLEFT", RX, -y)
		l:SetPoint("TOPRIGHT", 0, -y)
		return l
	end
	local req = head(L.LFG_REQUESTS, COL_Y)
	root.clear = CreateFrame("Button", nil, root)
	root.clear.text = Widgets:Text(root.clear, "small", "text3", L.LFG_CLEAR)
	root.clear.text:SetPoint("RIGHT")
	root.clear:SetSize(math.ceil(root.clear.text:GetStringWidth()) + 4, 16)
	root.clear:SetPoint("TOPRIGHT", 0, -COL_Y)
	root.clear:SetScript("OnClick", function() S:ClearRequests() end)
	root.clear:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("white")) end)
	root.clear:SetScript("OnLeave", function(self) self.text:SetTextColor(T:RGB("text3")) end)
	req:LineTo(root.clear)
	root.reqRows = {}
	root.reqNone = Widgets:Text(root, "small", "text3", L.LFG_REQ_NONE)
	root.reqNone:SetPoint("TOPLEFT", RX, -(COL_Y + 28))
	-- mon message
	local my = COL_Y + 26 + MAX_REQ * (SIDE_H + 2) + 6
	head(L.LFG_MESSAGE, my)
	local box = CreateFrame("Frame", nil, root)
	box:SetPoint("TOPLEFT", RX, -(my + 26))
	box:SetPoint("TOPRIGHT", 0, -(my + 26))
	box:SetHeight(58)
	local bg = box:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.25) -- léger creux sur le parchemin (0.7.136)
	Widgets:Border(box, "line2")
	local msg = CreateFrame("EditBox", nil, box)
	msg:SetPoint("TOPLEFT", 9, -8)
	msg:SetPoint("BOTTOMRIGHT", -9, 14)
	msg:SetMultiLine(true)
	msg:SetAutoFocus(false)
	msg:SetMaxLetters(200)
	T:Apply(msg, "small", "text")
	local function save(self)
		local t = (self:GetText() or ""):gsub("[\r\n]+", " ")
		-- un modèle par langue : celui du français quand seul le français est cherché
		if french() then
			module.db.messageFr = (t ~= "" and t ~= M.TEMPLATE_FR) and t or ""
		else
			module.db.message = (t ~= "" and t ~= M.TEMPLATE) and t or ""
		end
		self:ClearFocus()
	end
	msg:SetScript("OnEditFocusGained", function(self)
		box:SetBorderColor("accent")
		if french() then
			self:SetText(module.db.messageFr ~= "" and module.db.messageFr or M.TEMPLATE_FR)
		else
			self:SetText(module.db.message ~= "" and module.db.message or M.TEMPLATE)
		end
	end)
	msg:SetScript("OnEditFocusLost", function(self)
		box:SetBorderColor("line2")
		self:SetText(preview())
	end)
	msg:SetScript("OnEnterPressed", save)
	msg:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	msg:SetScript("OnEnter", function(self) Widgets:ShowTooltip(self, L.LFG_MESSAGE_T, L.LFG_MESSAGE_TIP) end)
	msg:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	root.msg = msg
	root.msgLang = Widgets:Text(box, "small", "text3", L.LFG_ENGLISH)
	root.msgLang:SetPoint("BOTTOMRIGHT", -8, 4)
	-- joueurs croisés
	root.metY = my + 26 + 58 + 14
	head(L.LFG_MET, root.metY)
	root.metRows = {}
	root.metNone = Widgets:Text(root, "small", "text3", L.LFG_MET_NONE)
	root.metNone:SetPoint("TOPLEFT", RX, -(root.metY + 28))
end

---------------------------------------------------------------------------
-- Ton annonce (0.7.65, maquettes : docs/maquette-lfg-inscrire.png, maquette-lfg-inscrit.png) : inscrire le groupe
-- (ou toi seul) pour le donjon choisi à gauche, la retirer ; dans un clic seulement (le jeu bloque sinon).
---------------------------------------------------------------------------
local function buildListing(root)
	local l = Widgets:Label(root, L.LFG_LISTING)
	l:SetPoint("TOPLEFT", RX, -60)
	root.listOn = Widgets:Button(root, L.LFG_LIST, true, function()
		local a = page.focus
		if not a then return end
		local party = readParty()
		if party then
			local lead = false
			for _, e in ipairs(party.list) do
				if e.me then lead = e.leader end
			end
			S:GiveRoles(party.list, lead) -- rôles d'Hydre (choisis ou devinés) montrés dans l'annonce
		end
		if not S:List(a) then Hydre:Print(L.LFG_LIST_FAILED) end
	end)
	root.listOn:SetPoint("TOPRIGHT", 0, -74)
	-- infobulle posée une fois : son texte (tipTitle, tipText) suit le donjon choisi (0.7.91 : avant, deux crochets de
	-- plus à chaque mise à jour de la page)
	root.listOn:HookScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, self.tipTitle or L.LFG_LIST, self.tipText or L.LFG_LIST_PICK)
	end)
	root.listOn:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	root.listOff = Widgets:Button(root, L.LFG_UNLIST, false, function() S:Unlist() end)
	root.listOff:SetPoint("TOPRIGHT", 0, -74)
	Widgets:SetTooltip(root.listOff, L.LFG_UNLIST, L.LFG_UNLIST_TIP)
	-- état, aligné à droite contre le bouton (« Je cherche » occupe la gauche de la ligne)
	root.listState = Widgets:Text(root, "small", "text3")
	root.listState:SetJustifyH("RIGHT")
	root.listSub = Widgets:Text(root, "text", "text")
	root.listDot = root:CreateTexture(nil, "ARTWORK")
	root.listDot:SetSize(6, 6)
	root.listDot:SetColorTexture(T:RGB("accent"))
end

local function refreshListing(party)
	local info = S:Listing()
	local lead = partyLead(party)
	local can = not party or (lead ~= nil and lead.me == true) -- en groupe : le chef inscrit
	local a = page.focus and S:Activity(page.focus)
	local on, off = page.listOn, page.listOff
	local colW = math.max(120, (page:GetWidth() or 870) - RX) -- largeur de la colonne de droite
	on:SetShown(not info.active and can)
	off:SetShown(info.active and can)
	-- ligne de l'étiquette : l'état, à droite (point de la couleur d'Hydre quand l'annonce est en ligne)
	page.listState:ClearAllPoints()
	page.listState:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -60)
	fit(page.listState, colW - 90)
	page.listDot:SetShown(info.active)
	page.listSub:ClearAllPoints()
	page.listSub:SetShown(info.active)
	if info.active then
		local since = info.since and (_G.time() - info.since) or nil
		page.listState:SetText(since and since >= 60 and L.LFG_ON_LINE_FOR:format(Hydre:FormatDuration(since))
			or L.LFG_ON_LINE)
		page.listState:SetTextColor(T:RGB("accent"))
		page.listDot:ClearAllPoints()
		page.listDot:SetPoint("RIGHT", page.listState, "RIGHT", -(math.ceil(page.listState:GetStringWidth()) + 6), 0)
		-- sous l'étiquette, à gauche : le donjon ; « Retirer » à droite (pas de candidatures sur Forever : on chuchote)
		local room = colW - (can and (math.ceil(off:GetWidth()) + 10) or 0)
		local act = info.activity and S:Activity(info.activity)
		page.listSub:SetPoint("TOPLEFT", page, "TOPLEFT", RX, -77)
		fit(page.listSub, room)
		page.listSub:SetText(act and act.name or "?")
	else
		page.listState:SetText(can and L.LFG_NOT_LISTED or L.LFG_LEADER_LISTS)
		page.listState:SetTextColor(T:RGB("text3"))
		-- bouton : toute la largeur de la colonne au plus, nom du donjon coupé s'il est trop long
		on.label:SetWidth(0)
		on.label:SetText(a and L.LFG_LIST_N:format(a.name) or L.LFG_LIST)
		local w = math.min(colW, math.ceil(on.label:GetStringWidth()) + 28)
		fit(on.label, w - 28)
		on:SetWidth(w)
		on:SetEnabled(a ~= nil)
		on:SetAlpha(a and 1 or 0.45)
		on.tipTitle, on.tipText = a and a.full or L.LFG_LIST, a and L.LFG_LIST_TIP or L.LFG_LIST_PICK
	end
end

---------------------------------------------------------------------------
-- Page
---------------------------------------------------------------------------
-- Jamais deux fois l'une dans l'autre (0.7.72) : un évènement envoyé par le jeu pendant le dessin (rôles, annonce,
-- candidats) relançait le dessin sans fin (« C stack overflow », en groupe) ; il est redessiné juste après.
-- Une seule reprise : si le dessin repris relance encore un évènement, on s'arrête là (pas de boucle lente).
local drawing, again, retry = false, false, false
local function refresh()
	if not (page and page:IsVisible() and module) then return end
	if drawing then
		again = true
		return
	end
	drawing = true
	local ok, err = xpcall(Hydre.LFG.Draw, function(e) -- erreur rendue avec son chemin, pour la lire
		return tostring(e) .. "\n" .. (_G.debugstack and _G.debugstack(2, 12, 4) or "")
	end)
	drawing = false
	if again and not retry then
		Hydre:After(0.1, function()
			retry = true
			Hydre.LFG.Refresh()
			retry = false
		end)
	end
	again = false
	if not ok then error(err, 0) end
end

function Hydre.LFG.Draw()
	local cat = category()
	-- haut
	local party = readParty()
	refreshParty(party)
	local roles = myRoles()
	if party then roles = { [partyRole(party)] = true } end -- mon rôle dans le groupe
	local c = me()
	for _, b in ipairs(page.chips) do
		local can, on = M:CanPlay(c.class, b.role), roles[b.role] == true
		-- rôle choisi : couleur d'Hydre (demande du joueur, 0.7.57)
		b:SetBorderColor(on and "accent" or "line2")
		b.text:SetTextColor(T:RGB(on and "accent" or "text3"))
		setRole(b.icon, b.role, on and "accent" or "text3")
		b:SetAlpha(can and 1 or 0.45)
	end
	local catName = cat and S:CategoryName(cat)
	page.cat:SetValue(cat, catName or L.LFG_NO_CAT)
	page.leftTitle:SetText(catName or L.LFG_DUNGEONS)
	local n = 0
	for _ in pairs(cat and chosen(cat) or {}) do n = n + 1 end
	page.refine.label:SetText(n > 0 and L.LFG_REFINE_N:format(n) or L.LFG_REFINE)
	page.refine:SetWidth(math.ceil(page.refine.label:GetStringWidth()) + 28)
	-- langues : les codes choisis sur le bouton (« Langues · FR EN »)
	local codes = {}
	for code in pairs(chosenLangs()) do codes[#codes + 1] = code:sub(1, 2):upper() end
	table.sort(codes)
	-- trois langues au plus sur le bouton, sinon leur nombre
	page.langs.label:SetText(#codes == 0 and L.LFG_LANGS or (#codes <= 3 and L.LFG_LANGS_N:format(table.concat(codes, " "))
		or L.LFG_LANGS_N:format(#codes)))
	page.langs:SetWidth(math.ceil(page.langs.label:GetStringWidth()) + 28)
	if S.searching then
		page.status:SetText(L.LFG_SEARCHING)
	elseif S.failed then
		page.status:SetText(L.LFG_FAILED)
	elseif S.last then
		local n = S.newCount or 0
		page.status:SetText(L.LFG_UPDATED:format(ago(_G.time() - S.last))
			.. (n > 0 and (" · " .. (n == 1 and L.LFG_NEW_1 or L.LFG_NEW_N:format(n))) or ""))
	else
		page.status:SetText("")
	end
	-- les groupes d'une autre catégorie (recherche faite dans la fenêtre du jeu) ne sont pas les nôtres
	-- à gauche, par donjon : les groupes où l'on peut aller (toi, ou tout ton groupe), pas les joueurs seuls
	local counts = M:CountByActivity(S.results, function(r)
		if party then return M:FitsParty(r, party) == true end
		return M:FitRole(r, roles) ~= nil
	end)
	refreshListing(party)
	refreshLeft(counts, party)
	refreshCentre(roles, S:Requests(), party)
	refreshRight()
end

Hydre.LFG.Refresh = refresh

local function build(root)
	page = root
	root.dungeons, root.ladderLabels, root.heads, root.cards, root.solos, root.others = {}, {}, {}, {}, {}, {}
	buildTop(root)
	-- colonne de gauche
	-- titre de la colonne : la catégorie cherchée (« Donjons », « Quêtes et zones »...)
	root.leftTitle = Widgets:Section(root, L.LFG_DUNGEONS, L.LFG_GROUPS)
	root.leftTitle:SetPoint("TOPLEFT", 0, -COL_Y)
	root.leftTitle:SetWidth(LW)
	root.youText = Widgets:Text(root, "small", "text")
	root.youLine = root:CreateTexture(nil, "ARTWORK")
	root.youLine:SetHeight(1)
	root.leftNone = Widgets:Text(root, "small", "text3", L.LFG_NO_DUNGEON)
	root.leftNone:SetPoint("TOPLEFT", 0, -(COL_Y + 28))
	-- colonne du milieu : défile à la molette
	local scroll = CreateFrame("ScrollFrame", nil, root)
	scroll:SetPoint("TOPLEFT", CX, -COL_Y)
	scroll:SetPoint("BOTTOMLEFT", CX, 16)
	scroll:SetWidth(CW)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetSize(CW, 1)
	scroll:SetScrollChild(child)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		local range = self:GetVerticalScrollRange()
		self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * 40)))
	end)
	root.scroll, root.child = scroll, child
	root.centreNone = Widgets:Text(child, "small", "text3")
	root.centreNone:SetWidth(CW)
	root.centreNone:SetJustifyH("LEFT")
	buildRight(root)
	buildListing(root)
	-- âges et « actualisé il y a » remis à jour tant que la page est ouverte
	local acc = 0
	root:SetScript("OnUpdate", function(_, elapsed)
		acc = acc + elapsed
		if acc > 20 then
			acc = 0
			refresh()
		end
	end)
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
module = Hydre:RegisterModule({
	key = "lfg",
	name = L.MOD_LFG,
	desc = L.MOD_LFG_DESC,
	defaultOn = true,
	order = 55,
	defaults = {
		roles = {},    -- [clé du perso] = { tank, heal, dps } : rôles choisis (« Je joue »)
		category = nil, -- catégorie cherchée (donjons par défaut)
		only = {},     -- [catégorie] = { [n° d'activité] = true } : « Affiner »
		langs = nil,   -- { [code] = true } : « Langues » (nil : le filtre du jeu ; vide : toutes)
		requests = {}, -- [clé du perso] = { [nom du chef] = { t, activity, class, state, reply } } (3 h)
		met = {},      -- [nom] = { class, level, t, where, stars } : joueurs croisés en groupe
		message = "",  -- modèle du message ; vide : celui d'Hydre (M.TEMPLATE)
		messageFr = "", -- modèle en français, quand seul le français est cherché ; vide : M.TEMPLATE_FR
		partyRoles = {}, -- [nom] = rôle : rôle d'un membre du groupe corrigé dans « Ton groupe »
	},
	pages = {
		{
			key = "lfg",
			label = L.PAGE_LFG,
			tooltip = L.PAGE_LFG_TIP,
			group = 3,
			order = 2,
			build = build,
			onShow = refresh,
		},
	},
	OnEnable = function(self)
		self.db.roles = self.db.roles or {}
		self.db.only = self.db.only or {}
		self.db.requests = self.db.requests or {}
		self.db.met = self.db.met or {}
		self.db.message = self.db.message or ""
		self.db.messageFr = self.db.messageFr or ""
		self.db.partyRoles = self.db.partyRoles or {}
		S:SetModule(self)
		self:On("LFG_LIST_SEARCH_RESULTS_RECEIVED", function() S:Read() end)
		self:On("LFG_LIST_AVAILABILITY_UPDATE", function() S:ResetCatalog() end) -- liste des donjons changée
		self:On("PLAYER_LEVEL_UP", function() S:ResetCatalog() end)
		self:On("LFG_LIST_SEARCH_RESULT_UPDATED", function(id) S:Update(id) end)
		self:On("LFG_LIST_SEARCH_FAILED", function() S:Failed() end)
		self:On("CHAT_MSG_WHISPER", function(text, sender) S:OnWhisper(text, sender) end)
		self:On("GROUP_ROSTER_UPDATE", function() S:Roster() end)
		self:On("ZONE_CHANGED_NEW_AREA", function()
			if _G.IsInGroup and _G.IsInGroup() then S:Roster() end
		end)
		self:On("HYDRE_DATA_CHANGED", refresh)
		self:On("PLAYER_ROLES_ASSIGNED", refresh)
		self:On("PARTY_LEADER_CHANGED", refresh)
		self:On("LFG_LIST_ACTIVE_ENTRY_UPDATE", function(created)
			if created == true and not S.listedAt then S.listedAt = _G.time() end
			refresh()
			Hydre.LFG.InboxRefresh() -- annonce retirée : la fenêtre des messages se ferme
		end)
		self:On("LFG_LIST_APPLICANT_LIST_UPDATED", refresh)
		Hydre:After(3, function() if self.running then S:Roster() end end)
		-- raccourci du micro-menu (module Interface, par le noyau) : ouvrir cette page
		Hydre:SetShortcut("lfg", { run = function() Hydre:OpenPage("lfg") end })
		Hydre.LFG.InboxEnable()
	end,
	OnDisable = function()
		Hydre:SetShortcut("lfg", nil)
		Hydre.LFG.InboxDisable()
	end,
})
