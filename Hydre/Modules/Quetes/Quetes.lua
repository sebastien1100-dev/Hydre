-- Hydre, module Quêtes (étape 6) : toutes les quêtes du jeu, faites ou non, par perso. Maquette validée :
-- docs/maquette-quetes.png (carte de la zone à gauche, onglets Zones / Quêtes à droite, niveau coloré).
-- Base des quêtes : l'addon QuestieDB installé à côté, lu en jeu par son interface pour les autres addons (rien n'est
-- copié dans Hydre ; essais 0.6.0 à 0.6.3). Quêtes faites et en cours : relevées par le jeu pour chaque perso
-- (C_QuestLog), gardées dans les réglages du module. Carte : tuiles de la carte du monde lues dans le client (C_Map).
-- Ne dépend que du noyau.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data

local CreateFrame = _G.CreateFrame

local Q = Hydre.Quetes.Quests

local MAP_W, COL_X = 520, 544      -- largeur de la carte, début de la colonne de droite
local TOP_Y, LIST_Y = 40, 70       -- titre de la carte et onglets ; début des listes
local ZONE_ROW, QUEST_ROW = 36, 40
local module, page
local index, names, plainNames     -- base résumée (Quests:Index), noms des quêtes (langue du jeu)
local areaMap                      -- [nom de zone] = n° de carte du jeu
local state = { tab = "zones", offset = 0 }

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function QDB() return type(_G.QuestDB) == "table" and _G.QuestDB or nil end
local function NDB() return type(_G.NpcDB) == "table" and _G.NpcDB or nil end

-- Champ d'une quête (fonction directe de QuestieDB, sinon Get) ; les nombres absents valent 0.
local function field(db, id, name)
	local f = db[name]
	local ok, v
	if type(f) == "function" then ok, v = pcall(f, id) else ok, v = call(db.Get, id, name) end
	return ok and v or nil
end

---------------------------------------------------------------------------
-- Base : index, noms, zones
---------------------------------------------------------------------------
local function buildIndex()
	if index then return index end
	local db = QDB()
	if not db then return nil end
	local ok, all = call(db.GetAllIds)
	if not (ok and type(all) == "table") then return nil end
	-- QuestieDB pas encore prête (liste vide) : rien n'est gardé, relu à la mise à jour suivante de la page (0.7.92)
	local any = false
	index = {}
	for _, id in pairs(all) do
		if type(id) == "number" then
			any = true
			index[id] = {
				lvl = tonumber(field(db, id, "questLevel")) or 0,
				req = tonumber(field(db, id, "requiredLevel")) or 0,
				zone = tonumber(field(db, id, "zoneOrSort")) or 0,
				races = tonumber(field(db, id, "requiredRaces")) or 0,
				classes = tonumber(field(db, id, "requiredClasses")) or 0,
			}
			-- ouverte à tous mais donnée par un PNJ d'un seul camp : réservée à ce camp (doublons Alliance / Horde)
			local q = index[id]
			local ndb = NDB()
			if q.races == 0 and ndb then
				local s = field(db, id, "startedBy")
				local npc = type(s) == "table" and type(s[1]) == "table" and s[1][1]
				local side = npc and field(ndb, npc, "friendlyToFaction")
				q.races = Q:SideRaces(q.races, side)
			end
		end
	end
	if not any then
		index = nil
		return nil
	end
	names = {}
	return index
end

local function questName(id)
	local n = names and names[id]
	if n then return n end
	local db = QDB()
	n = db and field(db, id, "name")
	n = type(n) == "string" and n or ("#" .. id)
	if names then names[id] = n end
	return n
end

-- Nom d'une zone sans le nom anglais que le jeu ajoute parfois (« Sombrivage (Darkshore) »).
local function stripName(s)
	return type(s) == "string" and (s:gsub("%s*%b()%s*$", "")) or nil
end

local areaNames = {}
local function zoneName(key)
	if key == "class" then
		local c = Data:Get(state.sel or "")
		local cls = c and c.class
		local n = cls and _G.LOCALIZED_CLASS_NAMES_MALE and _G.LOCALIZED_CLASS_NAMES_MALE[cls]
		return L.QST_CLASS:format(n or "?")
	end
	if key == nil or key == "other" then return L.QST_OTHER end
	if areaNames[key] == nil then
		local M = _G.C_Map
		local ok, n = call(M and M.GetAreaInfo, key)
		areaNames[key] = stripName(ok and safe(n)) or ("#" .. tostring(key))
	end
	return areaNames[key]
end

-- Cartes du jeu par nom de zone : toutes les cartes sous le cosmos, Azeroth et les deux continents (zones, villes,
-- donjons, îles de Forever...), puis toutes les cartes du jeu (champs de bataille), noms comparés sans accents ni majuscules ni nom anglais entre parenthèses (0.6.4 :
-- avant, seulement les cartes de type « zone », et certaines zones restaient sans carte). En cas de doublon, la carte
-- de type « zone » gagne.
local function plainName(s)
	s = stripName(s)
	if not s then return nil end
	local plain = Hydre.Inventory and Hydre.Inventory.Plain or string.lower
	return plain(s)
end

local function mapFor(key)
	if type(key) ~= "number" then return nil end
	local M = _G.C_Map
	if not areaMap then
		areaMap = {}
		local zoneType = _G.Enum and _G.Enum.UIMapType and _G.Enum.UIMapType.Zone or 3
		local function add(info)
			local n = type(info) == "table" and plainName(info.name)
			local cur = n and areaMap[n]
			if n and (not cur or (info.mapType == zoneType and cur.type ~= zoneType)) then
				areaMap[n] = { id = info.mapID, type = info.mapType }
			end
		end
		for _, root in ipairs({ 946, 947, 1414, 1415 }) do
			local ok, list = call(M and M.GetMapChildrenInfo, root, nil, true)
			for _, info in ipairs(ok and type(list) == "table" and list or {}) do add(info) end
		end
		-- cartes hors de l'arbre du monde (champs de bataille : Bassin Arathi...) : toutes les cartes du jeu, une fois
		for id = 1, 3000 do
			local ok, info = call(M and M.GetMapInfo, id)
			if ok and type(info) == "table" and info.mapID then
				local n = plainName(info.name)
				if n and not areaMap[n] then add(info) end
			end
		end
	end
	local m = areaMap[plainName(zoneName(key)) or ""]
	return m and m.id or nil
end

---------------------------------------------------------------------------
-- Parties de carte découvertes : le jeu ne les donne que pour le perso connecté ; chacun note les siennes, la carte
-- montre celles de tout le compte. explored[n° de carte][« x:y:l:h »] = { offsetX, offsetY, textureWidth,
-- textureHeight, fileDataIDs }.
---------------------------------------------------------------------------
function Hydre.Quetes.RecordExplored(mapID)
	if not (module and mapID) then return end
	local E = _G.C_MapExplorationInfo
	local ok, list = call(E and E.GetExploredMapTextures, mapID)
	if not (ok and type(list) == "table") then return end
	local db = module.db.explored
	for _, info in ipairs(list) do
		if type(info) == "table" and not info.isShownByMouseOver and type(info.fileDataIDs) == "table" then
			local key = ("%d:%d:%d:%d"):format(info.offsetX or 0, info.offsetY or 0, info.textureWidth or 0,
				info.textureHeight or 0)
			db[mapID] = db[mapID] or {}
			if not db[mapID][key] then
				local ids = {}
				for i, fid in ipairs(info.fileDataIDs) do ids[i] = fid end
				db[mapID][key] = { offsetX = info.offsetX, offsetY = info.offsetY, textureWidth = info.textureWidth,
					textureHeight = info.textureHeight, fileDataIDs = ids }
			end
		end
	end
end

-- Toutes les zones du jeu, à chaque connexion : ce que ce perso a découvert partout.
local function recordAllExplored()
	local M = _G.C_Map
	local zoneType = _G.Enum and _G.Enum.UIMapType and _G.Enum.UIMapType.Zone or 3
	local ok, list = call(M and M.GetMapChildrenInfo, 946, zoneType, true)
	for _, info in ipairs(ok and type(list) == "table" and list or {}) do Hydre.Quetes.RecordExplored(info.mapID) end
end

---------------------------------------------------------------------------
-- Relevé des quêtes du perso connecté
---------------------------------------------------------------------------
local function readDone()
	local key = Data:Key()
	local QL = _G.C_QuestLog
	local ok, list = call(QL and QL.GetAllCompletedQuestIDs)
	if key and ok and type(list) == "table" and #list > 0 then module.db.done[key] = Q:Set(list) end
end

local function readLog()
	local key = Data:Key()
	local QL = _G.C_QuestLog
	if not (key and QL) then return end
	local okN, n = call(QL.GetNumQuestLogEntries)
	local set = {}
	for i = 1, (okN and tonumber(n) or 0) do
		local okI, info = call(QL.GetInfo, i)
		if okI and type(info) == "table" and not info.isHeader and type(info.questID) == "number" then
			set[info.questID] = true
		end
	end
	module.db.log[key] = set
end

---------------------------------------------------------------------------
-- Interface
---------------------------------------------------------------------------
local function charSel()
	local key = state.sel or Data:Key()
	return key, Data:Get(key)
end

-- Carte : tuiles et repères (donneurs de quêtes)
local function showMap(key, quests)
	local mf = page.map
	for _, t in ipairs(mf.tiles) do t:Hide() end
	for _, m in ipairs(mf.marks) do m:Hide() end
	for _, o in ipairs(mf.overlays) do o:Hide() end
	mf.byQuest = {}
	local M = _G.C_Map
	local id = mapFor(key)
	local okL, layers = call(M and M.GetMapArtLayers, id)
	local layer = okL and type(layers) == "table" and layers[1] or nil
	local okT, tex = call(M and M.GetMapArtLayerTextures, id, 1)
	if not (layer and okT and type(tex) == "table" and #tex > 0) then
		mf:SetHeight(MAP_W * 2 / 3)
		mf.none:Show()
		return
	end
	mf.none:Hide()
	local k = MAP_W / layer.layerWidth
	local h = layer.layerHeight * k
	mf:SetHeight(h)
	local cols = math.ceil(layer.layerWidth / layer.tileWidth)
	for i, fid in ipairs(tex) do
		local t = mf.tiles[i]
		if not t then
			t = mf:CreateTexture(nil, "ARTWORK")
			mf.tiles[i] = t
		end
		t:SetTexture(fid)
		t:SetSize(layer.tileWidth * k, layer.tileHeight * k)
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", ((i - 1) % cols) * layer.tileWidth * k, -math.floor((i - 1) / cols) * layer.tileHeight * k)
		t:Show()
	end
	-- parties découvertes par tout le compte (relevées par chaque perso, choix du joueur 02/12/2026), par-dessus la
	-- carte de base, comme la carte du monde du jeu : chaque partie est découpée en tuiles de 256 (la dernière rognée
	-- dans son image, en puissance de 2)
	for _, o in ipairs(mf.overlays) do o:Hide() end
	Hydre.Quetes.RecordExplored(id)
	-- parties livrées avec l'addon (ExploredData.lua, tools/export_explored.py) et parties relevées par le compte
	local parts = {}
	for _, v in ipairs(Hydre.Quetes.ExploredData and Hydre.Quetes.ExploredData[id] or {}) do
		parts[("%d:%d:%d:%d"):format(v[1], v[2], v[3], v[4])] = { offsetX = v[1], offsetY = v[2], textureWidth = v[3],
			textureHeight = v[4], fileDataIDs = v[5] }
	end
	for key, info in pairs(module.db.explored[id] or {}) do parts[key] = info end
	local n = 0
	for _, info in pairs(parts) do
		if type(info) == "table" and type(info.fileDataIDs) == "table" then
			local wide = math.ceil(info.textureWidth / 256)
			local tall = math.ceil(info.textureHeight / 256)
			local f = 0
			for j = 1, tall do
				local ph = j < tall and 256 or info.textureHeight - 256 * (tall - 1)
				local fh = 1
				while fh < ph do fh = fh * 2 end
				for i = 1, wide do
					f = f + 1
					local fid = info.fileDataIDs[f]
					if fid then
						local pw = i < wide and 256 or info.textureWidth - 256 * (wide - 1)
						local fw = 1
						while fw < pw do fw = fw * 2 end
						n = n + 1
						local o = mf.overlays[n]
						if not o then
							o = mf:CreateTexture(nil, "ARTWORK", nil, 1)
							mf.overlays[n] = o
						end
						o:SetTexture(fid, nil, nil, "TRILINEAR")
						o:SetTexCoord(0, pw / fw, 0, ph / fh)
						o:SetSize(pw * k, ph * k)
						o:ClearAllPoints()
						o:SetPoint("TOPLEFT", (info.offsetX + 256 * (i - 1)) * k, -(info.offsetY + 256 * (j - 1)) * k)
						o:Show()
					end
				end
			end
		end
	end
	-- donneurs : un repère par PNJ, l'état le plus utile de ses quêtes (en cours, à faire, trop haute, faite)
	local db, ndb = QDB(), NDB()
	if not (db and ndb) then return end
	local rank = { prog = 1, todo = 2, high = 3, done = 4 }
	local byNpc, order = {}, {}
	for _, e in ipairs(quests) do
		local s = field(db, e.id, "startedBy")
		local npcs = type(s) == "table" and s[1]
		for _, npc in ipairs(type(npcs) == "table" and npcs or {}) do
			local m = byNpc[npc]
			if not m then
				local sp = field(ndb, npc, "spawns")
				local pts = type(sp) == "table" and sp[key]
				local p = type(pts) == "table" and pts[1]
				if type(p) == "table" and p[1] then
					m = { npc = npc, x = p[1], y = p[2], quests = {}, state = e.state }
					byNpc[npc] = m
					order[#order + 1] = m
				end
			end
			if m then
				m.quests[#m.quests + 1] = e
				if rank[e.state] < rank[m.state] then m.state = e.state end
			end
		end
	end
	local colors = { prog = "gold", todo = "gold", high = "text3", done = "gain" }
	for i, m in ipairs(order) do
		local b = mf.marks[i]
		if not b then
			b = CreateFrame("Button", nil, mf)
			b:SetSize(14, 14)
			b.ring = b:CreateTexture(nil, "BACKGROUND")
			b.ring:SetTexture(T.tex.dot)
			b.ring:SetSize(19, 19)
			b.ring:SetPoint("CENTER")
			b.ring:SetVertexColor(1, 1, 1, 0.45)
			b.dot = b:CreateTexture(nil, "ARTWORK")
			b.dot:SetTexture(T.tex.dot)
			b.dot:SetAllPoints()
			b.mark = Widgets:Text(b, "small", "bg", "!")
			b.mark:SetPoint("CENTER", 0, 0)
			b.mark:SetScale(0.75)
			b:SetScript("OnEnter", function(self)
				local lines = {}
				for _, e in ipairs(self.m.quests) do
					lines[#lines + 1] = T:Wrap(("[%d] %s"):format(e.q.lvl or 0, questName(e.id)),
						e.state == "done" and "text3" or Q:Difficulty(e.q.lvl, page.level))
				end
				local okN, n = call(ndb.name, self.m.npc)
				Widgets:ShowTooltip(self, okN and type(n) == "string" and n or "?", table.concat(lines, "\n"))
			end)
			b:SetScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
			mf.marks[i] = b
		end
		b.m = m
		b.ring:Hide()
		local done = m.state == "done"
		b:SetSize(done and 6 or 11, done and 6 or 11) -- 0.6.4 : plus petits (demande du joueur)
		b.dot:SetVertexColor(T:RGB(colors[m.state]))
		b.mark:SetText(done and "" or (m.state == "prog" and "?" or "!"))
		b:ClearAllPoints()
		b:SetPoint("CENTER", mf, "TOPLEFT", m.x / 100 * MAP_W, -m.y / 100 * h)
		b:Show()
		for _, e in ipairs(m.quests) do mf.byQuest[e.id] = b end
	end
end

local function zoneRow(i)
	local r = page.zoneRows[i]
	if r then return r end
	r = CreateFrame("Button", nil, page.right)
	r:SetHeight(ZONE_ROW)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -7, 1)
	r.hover:SetPoint("BOTTOMRIGHT", 7, -1)
	r.hover:SetColorTexture(T:Hollow())
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 0, -7)
	r.name:SetWidth(170)
	r.dot = r:CreateTexture(nil, "OVERLAY")
	r.dot:SetTexture(T.tex.dot)
	r.dot:SetSize(4, 4)
	r.dot:SetVertexColor(T:RGB("accent"))
	r.lvl = Widgets:Text(r, "small", "text3")
	r.lvl:SetPoint("TOPLEFT", 190, -8)
	r.n = Widgets:Text(r, "small", "text")
	r.n:SetPoint("TOPRIGHT", 0, -8)
	r.bar = Widgets:Bar(r, 300, 2)
	r.bar:SetPoint("BOTTOMLEFT", 0, 5)
	r.bar:SetPoint("BOTTOMRIGHT", 0, 5)
	r:SetScript("OnClick", function(self)
		state.zone, state.tab, state.offset = self.key, "quests", 0
		state.search = nil
		page.search.box:SetText("")
		Hydre.Quetes.Refresh()
	end)
	r:SetScript("OnEnter", function(self) if state.zone ~= self.key then self.hover:SetAlpha(0.6) self.hover:Show() end end)
	r:SetScript("OnLeave", function(self) if state.zone ~= self.key then self.hover:Hide() end end)
	page.zoneRows[i] = r
	return r
end

local function questTip(self)
	local e = self.e
	if not e then return end
	local db, ndb = QDB(), NDB()
	local lines = { L.QST_TIP_LEVEL:format(e.q.lvl or 0, e.q.req or 0) }
	local function npcName(list)
		local npc = type(list) == "table" and type(list[1]) == "table" and list[1][1]
		local ok, n = call(ndb and ndb.name, npc)
		return ok and type(n) == "string" and n or nil
	end
	local giver = db and npcName(field(db, e.id, "startedBy"))
	local ender = db and npcName(field(db, e.id, "finishedBy"))
	if giver then lines[#lines + 1] = L.QST_TIP_GIVER:format(giver) end
	if ender then lines[#lines + 1] = L.QST_TIP_ENDER:format(ender) end
	local nxt = db and tonumber(field(db, e.id, "nextQuestInChain")) or 0
	if nxt > 0 then lines[#lines + 1] = L.QST_TIP_NEXT:format(questName(nxt)) end
	local others = {}
	for _, key in ipairs(Q:DoneBy(e.id, module.db.done, state.sel)) do
		local c = Data:Get(key)
		if c then others[#others + 1] = T:Wrap(Data:DisplayName(c), c.class or "text") end
	end
	if #others > 0 then lines[#lines + 1] = L.QST_TIP_DONE_BY:format(table.concat(others, ", ")) end
	Widgets:ShowTooltip(self, questName(e.id), table.concat(lines, "\n"))
	-- son donneur entouré sur la carte
	local b = page.map.byQuest and page.map.byQuest[e.id]
	if b then b.ring:Show() end
end

local function questRow(i)
	local r = page.questRows[i]
	if r then return r end
	r = CreateFrame("Button", nil, page.right)
	r:SetHeight(QUEST_ROW)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetPoint("TOPLEFT", -7, 1)
	r.hover:SetPoint("BOTTOMRIGHT", 7, -1)
	r.hover:SetColorTexture(T:Hollow())
	r.hover:Hide()
	r.state = r:CreateTexture(nil, "ARTWORK")
	r.state:SetPoint("TOPLEFT", 1, -8)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 18, -5)
	r.name:SetPoint("RIGHT", 0, 0)
	r.name:SetWordWrap(false)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", 18, -22)
	r.sub:SetPoint("RIGHT", 0, 0)
	r.sub:SetWordWrap(false)
	r:SetScript("OnEnter", function(self)
		self.hover:Show()
		questTip(self)
	end)
	r:SetScript("OnLeave", function(self)
		self.hover:Hide()
		Widgets:HideTooltip(self)
		for _, b in ipairs(page.map.marks) do b.ring:Hide() end
	end)
	r:SetScript("OnClick", function(self)
		-- résultat de recherche : sa zone s'ouvre (carte et quêtes)
		if state.search and self.e then
			state.zone, state.search, state.offset = Q:ZoneKey(self.e.q), nil, 0
			page.search.box:SetText("")
			Hydre.Quetes.Refresh()
		end
	end)
	page.questRows[i] = r
	return r
end

local STATE_TEX = { done = "check", prog = "dot", todo = "dot", high = "dot" }
local STATE_COL = { done = "gain", prog = "gold", todo = "text2", high = "line2" }

local function fillQuest(r, e, lvl, key)
	r.e = e
	local st = e.state
	r.state:SetTexture(T.tex[STATE_TEX[st]])
	r.state:SetSize(st == "done" and 12 or (st == "prog" and 8 or 6), st == "done" and 12 or (st == "prog" and 8 or 6))
	r.state:SetVertexColor(T:RGB(STATE_COL[st]))
	local col = st == "done" and "text3" or Q:Difficulty(e.q.lvl, lvl)
	r.name:SetText(("[%d] %s"):format(e.q.lvl or 0, questName(e.id)))
	r.name:SetTextColor(T:RGB(col))
	local sub
	if st == "done" then
		sub = L.QST_DONE
	elseif st == "prog" then
		sub = L.QST_PROG
	elseif st == "high" then
		sub = L.QST_REQ:format(e.q.req or 0)
	else
		local others = Q:DoneBy(e.id, module.db.done, key)
		local list = {}
		for _, k in ipairs(others) do
			local c = Data:Get(k)
			if c then list[#list + 1] = Data:ShortName(c) end
		end
		sub = #list > 0 and L.QST_DONE_BY:format(table.concat(list, ", ")) or ""
	end
	if state.search then sub = zoneName(Q:ZoneKey(e.q)) .. (sub ~= "" and (" · " .. sub) or "") end
	r.sub:SetText(sub)
end

local function searchBox(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(190, 24)
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:Hollow())
	Widgets:Border(f, "line2")
	local glass = f:CreateTexture(nil, "ARTWORK")
	glass:SetTexture(T.tex.search)
	glass:SetSize(14, 14)
	glass:SetPoint("LEFT", 7, 0)
	glass:SetVertexColor(T:RGB("text2"))
	local box = CreateFrame("EditBox", nil, f)
	box:SetPoint("TOPLEFT", 27, 0)
	box:SetPoint("BOTTOMRIGHT", -6, 0)
	box:SetAutoFocus(false)
	box:SetMaxLetters(40)
	T:Apply(box, "small", "text")
	local hint = Widgets:Text(f, "small", "text3", L.QST_SEARCH_HINT)
	hint:SetPoint("LEFT", box, "LEFT", 0, 0)
	local function look()
		hint:SetShown((box:GetText() or "") == "" and not box:HasFocus())
	end
	box:SetScript("OnTextChanged", function(self, user)
		look()
		if not user then return end
		local text = self:GetText() or ""
		state.search = text ~= "" and text or nil
		state.offset = 0
		Hydre.Quetes.Refresh()
	end)
	box:SetScript("OnEditFocusGained", function() f:SetBorderColor("accent") look() end)
	box:SetScript("OnEditFocusLost", function() f:SetBorderColor("line2") look() end)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	f.box = box
	return f
end

local function build(root)
	page = root
	root.zoneRows, root.questRows = {}, {}
	-- ligne du haut : perso regardé, résumé, recherche
	root.who = Widgets:Dropdown(root, 200, function()
		local list = {}
		for key, c in pairs(Hydre.db.chars) do
			list[#list + 1] = { key, Data:DisplayName(c), c.class, L.QST_LEVEL:format(c.level or 0), c.level or 0 }
		end
		table.sort(list, function(a, b)
			if a[5] ~= b[5] then return a[5] > b[5] end
			return a[2] < b[2]
		end)
		return list
	end, function(value)
		state.sel, state.offset = value, 0
		Hydre.Quetes.Refresh()
	end)
	root.who:SetPoint("TOPLEFT", 0, 0)
	root.summary = Widgets:Text(root, "small", "text2")
	root.summary:SetPoint("LEFT", root.who, "RIGHT", 14, 0)
	root.search = searchBox(root)
	root.search:SetPoint("TOPRIGHT", 0, 0)
	-- carte
	root.mapTitle = Widgets:Section(root, "")
	root.mapTitle:SetPoint("TOPLEFT", 0, -TOP_Y)
	root.mapTitle:SetWidth(MAP_W)
	local mf = CreateFrame("Frame", nil, root)
	mf:SetPoint("TOPLEFT", 0, -(TOP_Y + 18))
	mf:SetSize(MAP_W, MAP_W * 2 / 3)
	local mbg = mf:CreateTexture(nil, "BACKGROUND")
	mbg:SetAllPoints()
	mbg:SetColorTexture(T:Hollow())
	Widgets:Border(mf, "line2")
	mf.none = Widgets:Text(mf, "small", "text3", L.QST_NO_MAP)
	mf.none:SetPoint("CENTER")
	mf.tiles, mf.marks, mf.overlays = {}, {}, {}
	root.map = mf
	-- colonne de droite : onglets, listes
	local right = CreateFrame("Frame", nil, root)
	right:SetPoint("TOPLEFT", COL_X, -TOP_Y)
	right:SetPoint("BOTTOMRIGHT", 0, 0)
	root.right = right
	root.tabs = {}
	for i, key in ipairs({ "zones", "quests" }) do
		local tb = CreateFrame("Button", nil, right)
		tb.text = Widgets:Text(tb, "text", "text2", "")
		tb.text:SetPoint("LEFT")
		tb.text:SetWordWrap(false)
		tb.line = Widgets:Line(tb, "text", "ARTWORK")
		tb.line:SetPoint("BOTTOMLEFT", 0, -3)
		tb.line:SetPoint("BOTTOMRIGHT", 0, -3)
		tb:SetHeight(18)
		tb.key = key
		tb:SetScript("OnClick", function(self)
			state.tab, state.offset = self.key, 0
			-- Zones pendant une recherche : la recherche est effacée (0.7.110 : avant, l'onglet restait sur la recherche)
			if self.key == "zones" and state.search then
				state.search = nil
				root.search.box:SetText("")
			end
			Hydre.Quetes.Refresh()
		end)
		root.tabs[i] = tb
	end
	root.tabs[1]:SetPoint("TOPLEFT", 0, 0)
	root.tabs[2]:SetPoint("LEFT", root.tabs[1], "RIGHT", 24, 0)
	local l = Widgets:Line(right, "line")
	l:SetPoint("TOPLEFT", 0, -(LIST_Y - TOP_Y - 8))
	l:SetPoint("TOPRIGHT", 0, -(LIST_Y - TOP_Y - 8))
	right:EnableMouseWheel(true)
	right:SetScript("OnMouseWheel", function(_, delta)
		state.offset = math.max(0, state.offset - delta)
		Hydre.Quetes.Refresh()
	end)
	root.none = Widgets:Text(right, "small", "text3", L.QST_NONE)
	root.none:SetPoint("TOPLEFT", 0, -(LIST_Y - TOP_Y + 8))
	-- « Pas faites seulement »
	root.notDoneText = Widgets:Text(right, "small", "text2", L.QST_NOT_DONE)
	root.notDoneText:SetPoint("BOTTOMLEFT", 0, 22)
	root.notDone = Widgets:Switch(right, function(checked)
		module.db.notDone = checked
		state.offset = 0
		Hydre.Quetes.Refresh()
	end)
	root.notDone:SetPoint("BOTTOMRIGHT", 0, 18)
	-- sans QuestieDB
	root.needDB = Widgets:Text(root, "text", "text2", L.QST_NEED_DB)
	root.needDB:SetPoint("TOPLEFT", 0, -TOP_Y)
	root.needDB:SetWidth(600)
	root.needDB:SetJustifyH("LEFT")
end

function Hydre.Quetes.Refresh()
	if not (page and page:IsVisible()) then return end
	local ok = buildIndex() ~= nil
	page.needDB:SetShown(not ok)
	for _, f in ipairs({ page.who, page.summary, page.search, page.mapTitle, page.map, page.right }) do f:SetShown(ok) end
	if not ok then return end
	local key, c = charSel()
	-- perso choisi oublié entre-temps : retour au perso en jeu (0.7.111 : avant, la page restait figée)
	if not c and key ~= Data:Key() then
		key = Data:Key()
		c = Data:Get(key)
		state.zone, state.offset = nil, 0
	end
	state.sel = key
	if not c then return end
	page.level = c.level or 1
	local db = module.db
	local done, log = db.done[key] or {}, db.log[key] or {}
	page.who:SetValue(key, Data:DisplayName(c), c.class or "text", L.QST_LEVEL:format(c.level or 0))
	local d, p, n = Q:Summary(index, c, done, log)
	page.summary:SetText(L.QST_SUMMARY:format(d, p, n))
	-- zones : par défaut celle où l'on est
	local zones = Q:Zones(index, c, done, zoneName)
	if state.zone == nil then
		local here = stripName(_G.GetRealZoneText and _G.GetRealZoneText())
		for _, z in ipairs(zones) do
			if zoneName(z.key) == here then state.zone = z.key end
		end
		state.zone = state.zone or (zones[1] and zones[1].key)
	end
	local zone
	for _, z in ipairs(zones) do if z.key == state.zone then zone = z end end
	-- carte et titre
	local all = Q:ZoneQuests(index, state.zone, c, done, log, false)
	showMap(state.zone, all)
	page.mapTitle:SetText(L.QST_MAP_TITLE:format(zoneName(state.zone), zone and zone.done or 0,
		zone and zone.total or 0))
	-- onglets
	local tabText = {
		zones = L.QST_TAB_ZONES,
		quests = state.search and L.QST_TAB_SEARCH or L.QST_TAB_QUESTS:format(zoneName(state.zone)),
	}
	if state.search then state.tab = "quests" end
	for _, tb in ipairs(page.tabs) do
		local on = tb.key == state.tab
		tb.text:SetText(tabText[tb.key])
		tb.text:SetTextColor(T:RGB(on and "white" or "text2"))
		tb:SetWidth(math.min(230, math.ceil(tb.text:GetStringWidth()) + 2))
		tb.text:SetWidth(tb:GetWidth())
		tb.line:SetShown(on)
	end
	for _, r in ipairs(page.zoneRows) do r:Hide() end
	for _, r in ipairs(page.questRows) do r:Hide() end
	local rh = page.right:GetHeight() or 0
	if rh < 100 then rh = 440 end -- pas encore mesurée (premier affichage)
	local height = rh - (LIST_Y - TOP_Y) - 50
	local y = LIST_Y - TOP_Y
	page.notDone:SetChecked(db.notDone and true or false)
	if state.tab == "zones" then
		local fit = math.max(1, math.floor(height / ZONE_ROW))
		state.offset = math.max(0, math.min(state.offset, #zones - fit))
		for i = 1, math.min(fit, #zones - state.offset) do
			local z = zones[state.offset + i]
			local r = zoneRow(i)
			r.key = z.key
			local on = z.key == state.zone
			r.hover:SetShown(on)
			r.hover:SetAlpha(1)
			r.name:SetText(zoneName(z.key))
			r.name:SetTextColor(T:RGB(on and "white" or "text"))
			r.dot:ClearAllPoints()
			r.dot:SetPoint("LEFT", r.name, "LEFT", math.min(165, math.ceil(r.name:GetStringWidth())) + 6, 0)
			r.dot:SetShown(on)
			r.lvl:SetText(z.min and (z.min == z.max and tostring(z.min) or (z.min .. "-" .. z.max)) or "")
			r.n:SetText(("%d / %d"):format(z.done, z.total))
			r.n:SetTextColor(T:RGB(z.done == z.total and "accent" or "text"))
			r.bar:SetValue(z.total > 0 and z.done / z.total or 0, c.class or "text")
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -y)
			r:SetPoint("TOPRIGHT", 0, -y)
			r:Show()
			y = y + ZONE_ROW
		end
		page.none:SetShown(#zones == 0)
	else
		local list
		if state.search then
			-- recherche dans toutes les quêtes que ce perso peut prendre (majuscules et accents ignorés)
			local plain = Hydre.Inventory and Hydre.Inventory.Plain or string.lower
			local want = plain(state.search)
			plainNames = plainNames or {}
			list = {}
			for id, q in pairs(index) do
				if Q:Allowed(q, c) then
					plainNames[id] = plainNames[id] or plain(questName(id))
					if plainNames[id]:find(want, 1, true) then
						local st = Q:State(id, q, c, done, log)
						if not (db.notDone and st == "done") then list[#list + 1] = { id = id, q = q, state = st } end
					end
				end
			end
			table.sort(list, function(a, b)
				if (a.q.lvl or 0) ~= (b.q.lvl or 0) then return (a.q.lvl or 0) < (b.q.lvl or 0) end
				return a.id < b.id
			end)
			page.tabs[2].text:SetText(L.QST_TAB_SEARCH:format(#list))
		else
			list = Q:ZoneQuests(index, state.zone, c, done, log, db.notDone)
		end
		local fit = math.max(1, math.floor(height / QUEST_ROW))
		state.offset = math.max(0, math.min(state.offset, #list - fit))
		for i = 1, math.min(fit, #list - state.offset) do
			local r = questRow(i)
			fillQuest(r, list[state.offset + i], c.level or 1, key)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", 0, -y)
			r:SetPoint("TOPRIGHT", 0, -y)
			r:Show()
			y = y + QUEST_ROW
		end
		page.none:SetShown(#list == 0)
	end
	_G.C_Timer.After(0, function() if page:IsVisible() then Widgets:Redraw(page) end end)
end

module = Hydre:RegisterModule({
	key = "quetes",
	name = L.MOD_QST,
	desc = L.MOD_QST_DESC,
	defaultOn = true,
	order = 50,
	defaults = {
		done = {},       -- [clé du perso] = { [n° de quête] = true } : quêtes faites (relevées par le jeu)
		log = {},        -- [clé du perso] = { [n° de quête] = true } : quêtes en cours (journal de quêtes)
		notDone = false, -- « Pas faites seulement »
		explored = {},   -- [n° de carte] = parties découvertes par tout le compte (RecordExplored)
	},
	pages = {
		{
			key = "quetes",
			label = L.PAGE_QST,
			tooltip = L.PAGE_QST_TIP,
			group = 3,
			order = 1,
			build = build,
			-- liste des quêtes faites relue à chaque ouverture de la page (0.7.109 : avant, une seule fois par séance)
			onShow = function()
				readDone()
				Hydre.Quetes.Refresh()
			end,
			onResize = function() Hydre.Quetes.Refresh() end,
		},
	},
	OnEnable = function(self)
		self.db.done = self.db.done or {}
		self.db.log = self.db.log or {}
		self.db.explored = self.db.explored or {}
		readDone()
		readLog()
		-- à la connexion, le serveur peut ne pas avoir encore envoyé la liste : relue un peu plus tard (0.7.109)
		Hydre:After(10, readDone)
		Hydre:After(5, recordAllExplored)
		-- zone découverte en jouant : notée à chaque changement de zone
		local function here()
			local M = _G.C_Map
			local ok, id = call(M and M.GetBestMapForUnit, "player")
			if ok and id then Hydre.Quetes.RecordExplored(id) end
		end
		self:On("ZONE_CHANGED_NEW_AREA", here)
		self:On("ZONE_CHANGED", here)
		local pending = false
		local function logChanged()
			if pending then return end
			pending = true
			Hydre:After(1, function()
				pending = false
				readLog()
				Hydre.Quetes.Refresh()
			end)
		end
		self:On("QUEST_LOG_UPDATE", logChanged)
		self:On("QUEST_ACCEPTED", logChanged)
		self:On("QUEST_REMOVED", logChanged)
		self:On("QUEST_TURNED_IN", function(id)
			local key = Data:Key()
			if key and type(id) == "number" then
				self.db.done[key] = self.db.done[key] or {}
				self.db.done[key][id] = true
			end
			-- quêtes liées terminées en même temps (cachées, de suivi) : liste entière relue un peu après (0.7.109)
			Hydre:After(2, readDone)
			logChanged()
		end)
		self:On("HYDRE_WINDOW_SHOWN", function() Hydre.Quetes.Refresh() end)
	end,
	OnDisable = function() end,
})
