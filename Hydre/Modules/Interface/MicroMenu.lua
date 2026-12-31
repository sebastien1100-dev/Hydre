-- Hydre, module Interface : le micro-menu (0.7.32, maquettes validées : docs/maquette-micro-menu.png et
-- docs/maquette-micro-menu-reglages.png). L'heure au centre ; de chaque côté, une tuile sombre de raccourcis vers les
-- fenêtres du jeu, montrés au survol de l'heure (ou toujours). Le micro-menu du jeu n'est ni modifié ni caché.
--
-- Ouvrir une fenêtre du jeu depuis le code d'un addon la « contamine » : le jeu bloque ensuite ses parties protégées
-- en combat. Chaque raccourci passe donc par un bouton protégé (SecureActionButtonTemplate) qui clique le bouton du
-- micro-menu du jeu (« click »), utilise un objet (pierre de foyer) ou lance une macro (/reload). Ces boutons ne
-- sont créés, déplacés, montrés ou cachés qu'en dehors du combat. Place de la barre : mode édition (« micromenu »).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame
local InCombatLockdown = _G.InCombatLockdown
local date = _G.date

local C = Hydre.Interface.Calc
local MM = {}
Hydre.Interface.MicroMenu = MM

local STEP, ICON, H = 26, 16, 26 -- case d'un raccourci, icône, hauteur des tuiles
local CLOCK_W, GAP, PAD = 54, 4, 4
local HEARTH = 6948
local MAX_LINES = 15

local module, root, clock, ticker
-- en marche : le noyau ne marque le module « running » qu'après OnEnable (et le démarque après OnDisable)
local active = false
local sides, buttons = {}, {}
local back, placeBack -- bloc de parchemin derrière la barre (0.7.131)
local opened = false

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function num(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return type(v) == "number" and v or nil
end

local function str(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return type(v) == "string" and v ~= "" and v or nil -- vide : rien (ami pas encore lu, 0.7.51)
end

local function combat() return InCombatLockdown and InCombatLockdown() end

---------------------------------------------------------------------------
-- Relevés (repères et infobulles)
---------------------------------------------------------------------------
local function freeTalents()
	local CT, TR = _G.C_ClassTalents, _G.C_Traits
	local ok, cfg = call(CT and CT.GetActiveConfigID)
	cfg = ok and num(cfg)
	if cfg and TR then
		local okI, info = call(TR.GetConfigInfo, cfg)
		local n = 0
		for _, tree in ipairs(okI and type(info) == "table" and info.treeIDs or {}) do
			local okC, cur = call(TR.GetTreeCurrencyInfo, cfg, tree, false)
			for _, c in ipairs(okC and type(cur) == "table" and cur or {}) do n = n + (num(c.quantity) or 0) end
		end
		return n
	end
	local okP, pts = call(_G.UnitCharacterPoints, "player")
	return okP and num(pts) or 0
end

-- Quêtes du journal : en tout, finies (à rendre).
local function questCounts()
	local QL = _G.C_QuestLog
	local total, done = 0, 0
	local okN, count = call(QL and QL.GetNumQuestLogEntries)
	for i = 1, (okN and tonumber(count) or 0) do
		local okI, info = call(QL.GetInfo, i)
		if okI and type(info) == "table" and not info.isHeader and type(info.questID) == "number" then
			total = total + 1
			local okC, d = call(QL.IsComplete, info.questID)
			if not (okC and d == true) then okC, d = call(QL.ReadyForTurnIn, info.questID) end
			if okC and d == true then done = done + 1 end
		end
	end
	return total, done
end

local function bagSlots()
	local CC = _G.C_Container
	local free, total = 0, 0
	for bag = 0, (_G.NUM_BAG_SLOTS or 4) do
		local okF, f = call(CC and CC.GetContainerNumFreeSlots, bag)
		local okT, t = call(CC and CC.GetContainerNumSlots, bag)
		free = free + (okF and num(f) or 0)
		total = total + (okT and num(t) or 0)
	end
	return free, total
end

-- Classe (CLASSE) d'après son nom affiché (liste d'amis) : couleurs adoucies d'Hydre.
local classByName
local function classOf(display)
	if not classByName then
		classByName = {}
		for _, t in ipairs({ _G.LOCALIZED_CLASS_NAMES_MALE or {}, _G.LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
			for k, v in pairs(t) do classByName[v] = k end
		end
	end
	return display and classByName[display]
end

local function shortName(n)
	n = str(n) or "?"
	local ok, s = call(_G.Ambiguate, n, "short")
	return ok and str(s) or (n:gsub("%-.*$", ""))
end

-- Amis en ligne : amis du perso (liste du jeu) et amis Battle.net (en jeu sur WoW : leur perso ; sinon leur nom
-- Battle.net et ce qu'ils font). Un même perso n'est compté qu'une fois.
local function friends()
	local FL = _G.C_FriendList
	local out, seen = {}, {}
	local okN, n = call(FL and FL.GetNumFriends)
	for i = 1, (okN and num(n) or 0) do
		local ok, f = call(FL.GetFriendInfoByIndex, i)
		if ok and type(f) == "table" and f.connected then
			local name = shortName(f.name)
			seen[name] = true
			local lvl = num(f.level)
			out[#out + 1] = { wow = true, name = name, level = lvl and lvl > 0 and lvl or nil, class = classOf(str(f.className)),
				zone = str(f.area), afk = f.afk, dnd = f.dnd }
		end
	end
	local BN = _G.C_BattleNet
	local okB, total = call(_G.BNGetNumFriends)
	for i = 1, (okB and num(total) or 0) do
		local ok, info = call(BN and BN.GetFriendAccountInfo, i)
		local a = (ok and type(info) == "table") and info or {} ---@type table
		local g = a.gameAccountInfo
		-- plusieurs comptes de jeu (appli Battle.net, WoW...) : celui qui a un perso de WoW, s'il y en a un
		if type(g) == "table" and g.isOnline and not str(g.characterName) then
			local okC, nAcc = call(BN and BN.GetFriendNumGameAccounts, i)
			for j = 1, (okC and num(nAcc) or 0) do
				local okG, gj = call(BN.GetFriendGameAccountInfo, i, j)
				if okG and type(gj) == "table" and gj.isOnline and str(gj.characterName)
					and gj.clientProgram == (_G.BNET_CLIENT_WOW or "WoW") then
					g = gj
					break
				end
			end
		end
		if type(g) == "table" and g.isOnline then
			-- dans WoW mais perso pas lu (autre version du jeu, ou pas encore chargé) : son nom Battle.net, sans niveau
			local inWow = g.clientProgram == (_G.BNET_CLIENT_WOW or "WoW")
			local wow = inWow and str(g.characterName)
			local tag = str(a.battleTag)
			local name = wow and shortName(g.characterName)
				or str(a.accountName) or (tag and tag:gsub("#.*$", "")) or "?"
			local lvl = wow and num(g.characterLevel)
			if not seen[name] then
				seen[name] = true
				out[#out + 1] = { wow = inWow, name = name, level = lvl and lvl > 0 and lvl or nil,
					class = inWow and classOf(str(g.className)) or nil,
					zone = inWow and str(g.areaName) or str(g.richPresence), afk = a.isAFK or g.isGameAFK,
					dnd = a.isDND or g.isGameBusy }
			end
		end
	end
	return C:SortFriends(out)
end

local function guild()
	if not (_G.IsInGuild and _G.IsInGuild()) then return nil end
	local out = {}
	local okN, total = call(_G.GetNumGuildMembers)
	for i = 1, (okN and num(total) or 0) do
		local ok, name, _, rankIndex, level, _, zone, _, _, online, status, classFile = call(_G.GetGuildRosterInfo, i)
		if ok and online then
			out[#out + 1] = { name = shortName(name), rank = num(rankIndex) or 99, level = num(level), class = str(classFile),
				zone = str(zone), afk = status == 1, dnd = status == 2 }
		end
	end
	table.sort(out, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		return a.name < b.name
	end)
	return out
end

-- Petit point d'état devant le nom : vert en ligne, or absent, rouge occupé.
local function stateDot(p)
	local c = T:Color(p.dnd and "loss" or p.afk and "gold" or "gain")
	return ("|T%s:7:7:0:0:32:32:0:32:0:32:%d:%d:%d|t  "):format(T.tex.dot, math.floor(c.r * 255), math.floor(c.g * 255),
		math.floor(c.b * 255))
end

-- Liste de persos en ligne : niveau à droite d'une colonne étroite, point d'état, nom en couleur de classe, zone au
-- bord droit. sections = true (amis) : « Dans WoW » puis « Battle.net », séparés par un trait.
local function personRows(list, sections)
	local rows, n, lastWow = {}, 0, nil
	local hasOther = false
	for _, p in ipairs(list) do if not p.wow then hasOther = true end end
	for _, p in ipairs(list) do
		if n >= MAX_LINES then
			rows[#rows + 1] = { nil, L.MM_MORE:format(#list - n), "text3" }
			break
		end
		if sections and hasOther and p.wow ~= lastWow then
			if lastWow ~= nil then rows[#rows + 1] = { false } end
			rows[#rows + 1] = { nil, T:SmallCaps(p.wow and L.MM_FR_WOW or L.MM_FR_BNET), "text3" }
			lastWow = p.wow
		end
		local state = p.dnd and L.MM_DND or p.afk and L.MM_AFK
		-- sans étiquette (une étiquette s'écrit en petites capitales espacées : « 2 7 »)
		-- colonne de droite : la zone (perso dans WoW), puis l'état s'il y en a un
		local zone = p.wow and p.zone or nil
		local right = state and T:Wrap(state, p.dnd and "loss" or "gold") or nil
		if zone then right = right and (T:Wrap(zone, "text3") .. "  " .. right) or zone end
		rows[#rows + 1] = { nil, stateDot(p) .. T:Wrap(p.name, p.class or (p.wow and "text" or "text2")),
			pre = p.level and tostring(p.level) or nil, right = right }
		n = n + 1
	end
	return rows
end

local function hearthInfo()
	local okC, n = call(_G.C_Item and _G.C_Item.GetItemCount, HEARTH)
	if not (okC and (num(n) or 0) > 0) then return nil end
	local okB, bind = call(_G.GetBindLocation)
	local okD, start, duration = call(_G.C_Container and _G.C_Container.GetItemCooldown, HEARTH)
	start, duration = okD and num(start) or 0, okD and num(duration) or 0
	local left = (start > 0 and duration > 0) and math.max(0, start + duration - (_G.GetTime and _G.GetTime() or 0)) or 0
	return okB and str(bind) or "?", left
end

---------------------------------------------------------------------------
-- Les raccourcis
---------------------------------------------------------------------------
local function microButton(names)
	for _, n in ipairs(names) do
		local b = _G[n]
		if b and b.Click then return b end
	end
end

local function settings() return module.db end

-- Repère de chaque raccourci : { texte ou "dot", couleur } (nil : rien).
local SC
SC = {
	hydre = { name = L.MM_HYDRE, icon = T.tex.microHydre, tip = L.MM_HYDRE_TIP, -- le dessin du logo, sans tuile (0.7.36)
		func = function() Hydre:ToggleWindow() end },
	-- la fenêtre d'HydreUI (second addon, 0.7.98) : absent quand HydreUI n'est pas chargé ; Hydre n'en dépend pas
	hydreui = { name = L.MM_HYDREUI, icon = T.tex.microHydreUI, tip = L.MM_HYDREUI_TIP, hydreui = true,
		func = function()
			local W = _G.HydreUI and _G.HydreUI.Window
			if W and W.Toggle then pcall(W.Toggle, W) end
		end },
	char = { name = L.MM_CHAR, icon = T.tex.microChar, micro = { "CharacterMicroButton" }, bind = "TOGGLECHARACTER0" },
	book = { name = L.MM_BOOK, icon = T.tex.microBook, micro = { "SpellbookMicroButton", "PlayerSpellsMicroButton" },
		bind = "TOGGLESPELLBOOK" },
	talents = { name = L.MM_TALENTS, icon = T.tex.microTalents, micro = { "TalentMicroButton", "PlayerSpellsMicroButton" },
		bind = "TOGGLETALENTS",
		mark = function() return freeTalents() > 0 and { "dot", "accent" } or nil end,
		rows = function()
			local n = freeTalents()
			return { { L.MM_FREE_POINTS, tostring(n), n > 0 and "accent" or "text2" } }
		end },
	quests = { name = L.MM_QUESTS, icon = T.tex.microQuests, micro = { "QuestLogMicroButton" }, bind = "TOGGLEQUESTLOG",
		mark = function()
			local _, done = questCounts()
			return done > 0 and { tostring(done), "gold" } or nil
		end,
		rows = function()
			local total, done = questCounts()
			return { { L.MM_QUESTS_LOG, tostring(total) }, { L.MM_QUESTS_DONE, tostring(done), done > 0 and "gold" or "text2" } }
		end },
	map = { name = L.MM_MAP, icon = T.tex.microMap, micro = { "WorldMapMicroButton", "MiniMapWorldMapButton" },
		bind = "TOGGLEWORLDMAP" },
	mail = { name = L.MM_MAIL, icon = T.tex.microMail,
		mark = function() return (_G.HasNewMail and _G.HasNewMail()) and { "dot", "accent" } or nil end,
		rows = function()
			if not (_G.HasNewMail and _G.HasNewMail()) then return { { nil, L.MM_MAIL_NONE, "text2" } } end
			local rows = { { nil, L.MM_MAIL_NEW, "accent" } }
			local ok, a, b, c = call(_G.GetLatestThreeSenders)
			for _, who in ipairs(ok and { a, b, c } or {}) do
				if str(who) then rows[#rows + 1] = { L.MM_MAIL_FROM, shortName(who) } end
			end
			return rows
		end },
	hearth = { name = L.MM_HEARTH, icon = T.tex.microHearth, item = HEARTH,
		rows = function()
			local bind, left = hearthInfo()
			if not bind then return { { nil, L.MM_HEARTH_NONE, "text2" } } end
			return { { L.MM_HEARTH_BIND, bind },
				{ L.MM_HEARTH_STATE, left > 0 and L.MM_HEARTH_CD:format(Hydre:FormatDuration(left)) or L.MM_HEARTH_READY,
					left > 0 and "text2" or "gain" } }
		end },
	social = { name = L.MM_SOCIAL, icon = T.tex.microSocial, micro = { "SocialsMicroButton", "FriendsMicroButton", "QuickJoinToastButton" },
		-- pas de bouton Social dans le micro-menu du jeu (Forever) : la fenêtre des amis, ouverte directement
		func = function() call(_G.ToggleFriendsFrame, 1) end,
		bind = "TOGGLESOCIAL",
		mark = function()
			local n = #friends()
			return n > 0 and { tostring(n), "accent", true } or nil -- true : en pastille (0.7.40), couleur d'Hydre (0.7.49)
		end,
		list = function()
			local l = friends()
			return L.MM_ONLINE:format(#l), personRows(l, true)
		end },
	guild = { name = L.MM_GUILD, icon = T.tex.microGuild, micro = { "GuildMicroButton", "SocialsMicroButton" },
		bind = "TOGGLEGUILDTAB",
		mark = function()
			local g = guild()
			return g and #g > 0 and { tostring(#g), "accent", true } or nil
		end,
		list = function()
			local g = guild()
			if not g then return L.MM_NO_GUILD, {} end
			local okN, gname = call(_G.GetGuildInfo, "player")
			return (okN and str(gname) and (gname .. " · ") or "") .. L.MM_ONLINE:format(#g), personRows(g)
		end },
	bags = { name = L.MM_BAGS, icon = T.tex.microBags, bind = "OPENALLBAGS",
		func = function() call(_G.ToggleAllBags) end,
		mark = function()
			local free = bagSlots()
			return { tostring(free), free == 0 and "loss" or "text2" }
		end,
		rows = function()
			local free, total = bagSlots()
			return { { L.MM_BAGS_FREE, L.MM_BAGS_FREE_V:format(free, total), free == 0 and "loss" or "text" } }
		end },
	reload = { name = L.MM_RELOAD, icon = T.tex.reload, macro = "/reload", tip = L.MM_RELOAD_TIP },
	menu = { name = L.MM_MENU, icon = T.tex.microMenu, micro = { "MainMenuMicroButton", "GameMenuMicroButton" },
		bind = "TOGGLEGAMEMENU" },
	group = { name = L.MM_GROUP, icon = T.tex.search, micro = { "LFGMicroButton", "LFDMicroButton" },
		bind = "TOGGLELFGPARENT" },
	prof = { name = L.MM_PROF, icon = T.tex.microProf, micro = { "ProfessionMicroButton" },
		bind = "TOGGLEPROFESSIONBOOK" },
	help = { name = L.MM_HELP, icon = T.tex.microHelp, micro = { "HelpMicroButton" }, bind = "TOGGLEHELP" },
	-- fenêtre « Suivi de la progression » du jeu (points d'héritage, touche Y ; relevé /hydre heritage, 0.7.139)
	heritage = { name = L.MM_HERITAGE, icon = T.tex.microHeritage, micro = { "LegacyMicroButton" },
		bind = "TOGGLELEGACYSYSTEM", tip = L.MM_HERITAGE_TIP },
	-- addon Curator (cartes des créatures, 0.7.167, docs/maquette-micro-menu-curator.png) : son album, par la fonction
	-- qu'il donne au menu des addons de la minicarte ; absent quand Curator n'est pas chargé
	curator = { name = L.MM_CURATOR, icon = T.tex.microCurator, addon = "Curator", tip = L.MM_CURATOR_TIP,
		func = function() call(_G.Curator_OnAddonCompartmentClick) end },
	-- offert par Rangement, par le noyau (Hydre:SetShortcut) : absent quand Rangement est coupé
	tidy = { name = L.MM_TIDY, icon = T.tex.microTidy, shortcut = "tidy",
		func = function()
			local sc = Hydre:Shortcut("tidy")
			if sc then sc.run() end
		end,
		tip = function()
			local sc = Hydre:Shortcut("tidy")
			local ok, t = pcall(sc and sc.tip or function() end)
			return ok and t or nil
		end },
	-- offert par le module Pêche (0.7.186) : allume ou éteint le mode pêche ; point quand il est allumé
	fish = { name = L.MM_FISH, icon = T.tex.microFish, shortcut = "peche",
		func = function()
			local sc = Hydre:Shortcut("peche")
			if sc then sc.run() end
		end,
		mark = function()
			local sc = Hydre:Shortcut("peche")
			return sc and sc.on and sc.on() and { "dot", "accent" } or nil
		end,
		tip = function()
			local sc = Hydre:Shortcut("peche")
			local ok, t = pcall(sc and sc.tip or function() end)
			return ok and t or nil
		end },
	-- offert par le module LFG, par le noyau : sa page dans la fenêtre d'Hydre ; absent quand LFG est coupé
	lfg = { name = L.MM_LFG, icon = T.tex.microLfg, shortcut = "lfg", tip = L.MM_LFG_TIP,
		func = function()
			local sc = Hydre:Shortcut("lfg")
			if sc then sc.run() end
		end },
}
MM.SHORTCUTS = SC

-- Le raccourci existe-t-il sur ce client ? (bouton du micro-menu du jeu trouvé)
function MM.Available(key)
	local s = SC[key]
	if not s then return false end
	if s.shortcut then return Hydre:Shortcut(s.shortcut) ~= nil end
	if s.hydreui then return type(_G.HydreUI) == "table" and _G.HydreUI.Window ~= nil end
	if s.addon then
		local A = _G.C_AddOns
		local ok, loaded = pcall(A and A.IsAddOnLoaded, s.addon)
		return ok and loaded == true and type(_G.Curator_OnAddonCompartmentClick) == "function"
	end
	if s.micro then return microButton(s.micro) ~= nil or s.func ~= nil end
	return true
end

---------------------------------------------------------------------------
-- Infobulles
---------------------------------------------------------------------------
local function below()
	local _, y = root:GetCenter()
	return not y or y > _G.UIParent:GetHeight() / 2
end

local function keyText(bind)
	if not bind then return nil end
	local ok, k = call(_G.GetBindingKey, bind)
	k = ok and str(k)
	if not k then return nil end
	local okT, t = call(_G.GetBindingText, k)
	return okT and str(t) or k
end

local function showTip(b)
	local s = SC[b.key]
	local d = { title = s.name, anchor = below() and "BELOW" or "ABOVE", labelW = 120, rows = {}, parchment = true }
	local key = keyText(s.bind)
	if key then d.subtitle = L.MM_KEY:format(key) end
	if s.tip then d.footer = type(s.tip) == "function" and s.tip() or s.tip end
	if s.list and settings().lists then
		local sub, rows = s.list()
		d.subtitle = (d.subtitle and (d.subtitle .. " · ") or "") .. sub
		d.rows, d.labelW, d.preW, d.rightCol = rows, 0, 26, true -- colonnes : niveau, nom, état, zone
	elseif s.rows then
		d.rows = s.rows()
	end
	if d.anchor == "ABOVE" then d.y = 6 end
	Widgets:ShowDetail(b, d)
end

local function showClockTip()
	local s = settings()
	local okG, h, m = call(_G.GetGameTime)
	local realm = C:Clock(okG and num(h), okG and num(m)) or "?"
	local here = date("%H:%M")
	-- en grand l'heure de la barre ; dessous de laquelle il s'agit ; en ligne l'autre heure
	local shown = s.realm and okG
	local rows = { { shown and L.MM_LOCAL_SHORT or L.MM_REALM_SHORT, shown and here or realm, "text2" } }
	if s.perf then
		rows[#rows + 1] = { false } -- trait de séparation (une ligne { false }, pas false seul)
		local okF, fps = call(_G.GetFramerate)
		fps = math.floor((okF and num(fps) or 0) + 0.5)
		rows[#rows + 1] = { L.MM_FPS, tostring(fps), C:FpsColor(okF and fps or nil) }
		local okN, _, _, home, world = call(_G.GetNetStats)
		local ms = okN and math.max(num(home) or 0, num(world) or 0) or nil
		rows[#rows + 1] = { L.MM_LATENCY, ms and L.MM_LATENCY_V:format(ms) or "?", C:LatencyColor(ms) }
	end
	Widgets:ShowDetail(clock, { title = shown and realm or here, titleRole = "big", center = true, parchment = true,
		subtitle = shown and L.MM_REALM_TIME or L.MM_LOCAL_TIME, anchor = below() and "BELOW_CENTER" or "ABOVE_CENTER",
		y = 6, labelW = 90, valuesRight = true, rows = rows, footer = L.MM_CLOCK_TIP })
end

---------------------------------------------------------------------------
-- Ouverture au survol de l'heure (jamais en combat : les raccourcis sont des boutons protégés)
---------------------------------------------------------------------------
local function applyOpen()
	if combat() then return end
	local show = opened or settings().open
	for _, side in pairs(sides) do side:SetShown(show and side.count > 0) end
	placeBack()
end

local closing = false
local function scheduleClose()
	if closing then return end
	closing = true
	Hydre:After(0.4, function()
		closing = false
		if not root or root:IsMouseOver(6, -6, -6, 6) then return end
		opened = false
		applyOpen()
	end)
end

local function hoverIn()
	if not opened then
		opened = true
		applyOpen()
	end
end

---------------------------------------------------------------------------
-- Construction (hors combat)
---------------------------------------------------------------------------
-- Un seul bloc de parchemin aux bords rongés derrière l'heure et les raccourcis (0.7.131, demande du joueur) : les
-- tuiles n'ont plus de fond à elles.
local function tile(parent)
	return CreateFrame("Frame", nil, parent)
end

-- le bloc va de la tuile la plus à gauche montrée à la plus à droite
placeBack = function()
	if not back then return end
	local l = sides.left and sides.left:IsShown() and sides.left or clock
	local r = sides.right and sides.right:IsShown() and sides.right or clock
	back:ClearAllPoints()
	back:SetPoint("TOPLEFT", l, "TOPLEFT", -2, 0)
	back:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 2, 0)
end

local function makeButton(key)
	local s = SC[key]
	local micro = s.micro and microButton(s.micro)
	local secure = micro or s.item or s.macro
	local b = CreateFrame("Button", "HydreMicro_" .. key, sides.left, secure and "SecureActionButtonTemplate" or nil)
	b.key = key
	b:SetSize(STEP, STEP)
	b:RegisterForClicks("AnyUp", "AnyDown")
	if micro then
		b:SetAttribute("type", "click")
		b:SetAttribute("clickbutton", micro)
	elseif s.item then
		b:SetAttribute("type", "item")
		b:SetAttribute("item", "item:" .. s.item)
	elseif s.macro then
		b:SetAttribute("type", "macro")
		b:SetAttribute("macrotext", s.macro)
	elseif s.func then
		b:RegisterForClicks("AnyUp")
		b:SetScript("OnClick", function() s.func() end)
	end
	-- survol : petit trait de la couleur de classe sous l'icône (0.7.125, docs/maquette-micro-menu-parchemin.png B)
	b.hover = b:CreateTexture(nil, "OVERLAY")
	b.hover:SetSize(10, 2)
	b.hover:SetPoint("TOP", b, "CENTER", 0, -(ICON / 2 + 3))
	b.hover:SetColorTexture(T:RGB("pclass"))
	b.hover:Hide()
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexture(s.icon)
	b.icon:SetSize(ICON, ICON)
	b.icon:SetPoint("CENTER")
	if s.color ~= false then b.icon:SetVertexColor(T:RGB("pclass")) end -- couleur de classe (0.7.125)
	b.dot = b:CreateTexture(nil, "OVERLAY")
	b.dot:SetTexture(T.tex.dot)
	b.dot:SetSize(5, 5)
	b.dot:SetPoint("CENTER", b, "CENTER", 7, 6)
	b.dot:Hide()
	-- nombre (sacs, quêtes) : police Medium et ombre sombre, lisible sur l'icône (0.7.38) ; amis et guilde : dans une
	-- pastille de leur couleur, chiffre sombre (0.7.40, demande du joueur)
	-- pastille : un rond à chaque bout et un rectangle entre les deux, jamais déformée (0.7.49 : l'ancienne image
	-- étirée donnait un carré mal arrondi)
	b.pill = b:CreateTexture(nil, "OVERLAY", nil, 1)
	b.pill:SetColorTexture(1, 1, 1)
	b.pill:Hide()
	b.pillL = b:CreateTexture(nil, "OVERLAY", nil, 1)
	b.pillL:SetTexture(T.tex.dot)
	b.pillL:SetPoint("CENTER", b.pill, "LEFT", 0, 0)
	b.pillL:Hide()
	b.pillR = b:CreateTexture(nil, "OVERLAY", nil, 1)
	b.pillR:SetTexture(T.tex.dot)
	b.pillR:SetPoint("CENTER", b.pill, "RIGHT", 0, 0)
	b.pillR:Hide()
	b.count = Widgets:Text(b, "badge", "text2")
	b.count:SetDrawLayer("OVERLAY", 7)
	b.count:SetShadowColor(0, 0, 0, 1)
	b.count:SetShadowOffset(1, -1)
	b.count:SetPoint("BOTTOMLEFT", b, "CENTER", 5, 3)
	b:HookScript("OnEnter", function(self)
		self.hover:Show()
		-- survol : blanc (0.7.125 ; avant, la couleur d'Hydre)
		if SC[self.key].color ~= false then self.icon:SetVertexColor(T:RGB("white")) end
		hoverIn()
		showTip(self)
	end)
	b:HookScript("OnLeave", function(self)
		self.hover:Hide()
		if SC[self.key].color ~= false then self.icon:SetVertexColor(T:RGB("pclass")) end
		Widgets:HideDetail(self)
		scheduleClose()
	end)
	buttons[key] = b
	return b
end

local function build()
	root = CreateFrame("Frame", "HydreMicroMenu", _G.UIParent)
	root:SetFrameStrata("MEDIUM")
	root:SetSize(400, H)
	root:SetClampedToScreen(true)

	-- clic sur l'heure : le calendrier du jeu (0.7.187), par son bouton de la minicarte (cliqué même caché)
	local cal = microButton({ "GameTimeFrame" })
	clock = CreateFrame("Button", "HydreMicroClock", root, cal and "SecureActionButtonTemplate" or nil)
	if cal then
		clock:RegisterForClicks("AnyUp", "AnyDown")
		clock:SetAttribute("type", "click")
		clock:SetAttribute("clickbutton", cal)
	else
		clock:SetScript("OnClick", function() call(_G.ToggleCalendar) end)
	end
	clock:SetSize(CLOCK_W, H)
	clock:SetPoint("CENTER")
	back = CreateFrame("Frame", nil, root)
	back:SetFrameLevel(root:GetFrameLevel())
	Widgets:Parchment(back, "bar")
	clock.text = Widgets:Text(clock, "strong", "text")
	clock.text:SetPoint("CENTER", 0, 0)
	clock:SetScript("OnEnter", function(self)
		self.text:SetTextColor(T:RGB("pclass")) -- survol : l'heure à la couleur de classe
		hoverIn()
		showClockTip()
	end)
	clock:SetScript("OnLeave", function(self)
		self.text:SetTextColor(T:RGB("text"))
		Widgets:HideDetail(self)
		scheduleClose()
	end)

	for _, side in ipairs({ "left", "right" }) do
		local f = tile(root)
		f:SetHeight(H)
		f:EnableMouse(true) -- le survol passe d'une icône à l'autre sans refermer
		f:SetScript("OnLeave", scheduleClose)
		f:Hide()
		f.count = 0
		sides[side] = f
	end
	for _, key in ipairs(C.ALL) do
		if MM.Available(key) then makeButton(key) end
	end
end

-- Chiffres de l'heure à la taille voulue (clock.want). Juste après la connexion, le jeu peut refuser la police tant
-- qu'elle n'est pas chargée (SetFont rend faux) : l'heure gardait alors sa petite taille. Vérifiée et reprise à
-- chaque tic de l'horloge (0.7.40).
local function applyClockFont()
	if not (clock and clock.want) then return end
	local _, h = clock.text:GetFont()
	if h and math.abs(h - clock.want) < 0.5 then return end
	if not clock.text:SetFont(T.fonts.medium, clock.want, "") then
		clock.text:SetFont(_G.STANDARD_TEXT_FONT, clock.want, "")
	end
end

-- Place les raccourcis de chaque côté de l'heure (hors combat).
local function layout()
	if combat() then
		Hydre:AfterCombat(layout)
		return
	end
	local db = C:Normalize(settings())
	-- raccourci offert après coup par un module (Hydre:SetShortcut) : son bouton est créé maintenant
	for _, side in ipairs({ "left", "right" }) do
		for _, key in ipairs(C:Shown(db[side], MM.Available)) do
			if not buttons[key] then makeButton(key) end
		end
	end
	-- taille des raccourcis (curseur de la rubrique) ; l'heure garde la sienne
	local step = C:Size(db.btn)
	local icon = C:IconSize(step)
	for key, b in pairs(buttons) do
		b:Hide()
		b:SetSize(step, step)
		b.icon:SetSize(icon, icon)
		b.dot:SetPoint("CENTER", b, "CENTER", icon / 2 - 1, icon / 2 - 2)
		b.count:SetPoint("BOTTOMLEFT", b, "CENTER", icon / 2 - 2, icon / 2 - 6)
		b.pill:ClearAllPoints()
		b.pill:SetPoint("CENTER", b, "CENTER", icon / 2 + 2, icon / 2 - 1)
		b.badgeAt = icon
	end
	-- l'heure suit la taille des raccourcis (case, texte), pour une barre homogène
	local k = step / H
	local clockW = math.floor(CLOCK_W * k + 0.5)
	clock:SetSize(clockW, step)
	-- chiffres à la taille de la case : un peu plus de la moitié de sa hauteur, sans déborder en largeur. Calculée,
	-- pas mesurée : la mesure du jeu varie (police pas encore chargée, barre cachée) et rapetissait l'heure (0.7.35).
	clock.want = C:ClockFont(step, clockW)
	applyClockFont()
	root:SetHeight(step)
	local widths = {}
	for _, side in ipairs({ "left", "right" }) do
		local f = sides[side]
		local list = C:Shown(db[side], MM.Available)
		f.count = #list
		local w = #list * step + PAD * 2
		widths[side] = w
		f:SetSize(math.max(1, w), step)
		f:ClearAllPoints()
		if side == "left" then
			f:SetPoint("RIGHT", clock, "LEFT", -GAP, 0)
		else
			f:SetPoint("LEFT", clock, "RIGHT", GAP, 0)
		end
		for i, key in ipairs(list) do
			local b = buttons[key]
			b:SetParent(f)
			b:ClearAllPoints()
			-- de l'heure vers l'extérieur
			if side == "left" then
				b:SetPoint("RIGHT", f, "RIGHT", -(PAD + (i - 1) * step), 0)
			else
				b:SetPoint("LEFT", f, "LEFT", PAD + (i - 1) * step, 0)
			end
			b:Show()
		end
	end
	-- l'heure reste au centre de la barre : largeur du plus grand côté, de chaque côté
	local half = math.max(widths.left, widths.right) + GAP
	root:SetWidth(clockW + half * 2)
	applyOpen()
end

---------------------------------------------------------------------------
-- Mise à jour (heure, repères)
---------------------------------------------------------------------------
local function refreshClock()
	if not clock then return end
	local t
	if settings().realm then
		local ok, h, m = call(_G.GetGameTime)
		t = C:Clock(ok and num(h), ok and num(m))
	end
	clock.text:SetText(t or date("%H:%M"))
	applyClockFont()
end

local function refreshMarks()
	local marks = settings().marks
	for key, b in pairs(buttons) do
		local s = SC[key]
		local ok, m = false, nil
		if marks and s.mark then ok, m = pcall(s.mark) end
		m = ok and m or nil
		b.dot:SetShown(m and m[1] == "dot" or false)
		if m and m[1] == "dot" then b.dot:SetVertexColor(T:RGB(m[2])) end
		local n = m and m[1] ~= "dot" and m[1] or ""
		b.count:SetText(n)
		local pill = n ~= "" and m[3] == true
		b.pill:SetShown(pill)
		b.pillL:SetShown(pill)
		b.pillR:SetShown(pill)
		b.count:ClearAllPoints()
		if pill then
			-- pastille : hauteur du chiffre + 4, largeur selon le nombre de chiffres (calculée : la mesure du jeu
			-- vaut 0 tant que la police n'est pas chargée)
			local fh = T:Size("badge")
			local h = fh + 5
			local w = math.max(h, math.floor(#n * fh * 0.62 + 9))
			b.pill:SetSize(math.max(0.01, w - h), h)
			b.pillL:SetSize(h, h)
			b.pillR:SetSize(h, h)
			for _, t in ipairs({ b.pill, b.pillL, b.pillR }) do t:SetVertexColor(T:RGB(m[2])) end
			b.count:SetPoint("CENTER", b.pill, "CENTER", 0, 0)
			b.count:SetTextColor(T:RGB("bg"))
			b.count:SetShadowOffset(0, 0)
		else
			local icon = b.badgeAt or ICON
			b.count:SetPoint("BOTTOMLEFT", b, "CENTER", icon / 2 - 2, icon / 2 - 6)
			b.count:SetShadowOffset(1, -1)
			if m and m[1] ~= "dot" then b.count:SetTextColor(T:RGB(m[2])) end
		end
	end
end

local queued = false
function MM:Refresh()
	if queued then return end
	queued = true
	Hydre:After(0.3, function()
		queued = false
		if not (active and root) then return end
		refreshClock()
		refreshMarks()
	end)
end

-- Réglages changés : place, montrée ou non, ouverte ou non.
function MM:Apply()
	if not root then return end
	Hydre:AfterCombat(function()
		if not active then return end
		layout()
		Hydre.Edit:Place("micromenu") -- même place à l'écran quand la taille change
		root:SetShown(settings().show and true or false)
		applyOpen()
		refreshClock()
		refreshMarks()
	end)
end

---------------------------------------------------------------------------
-- Marche et arrêt
---------------------------------------------------------------------------
local EVENTS = { "BAG_UPDATE_DELAYED", "UPDATE_PENDING_MAIL", "MAIL_INBOX_UPDATE", "QUEST_LOG_UPDATE",
	"FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE", "GUILD_ROSTER_UPDATE", "TRAIT_CONFIG_UPDATED", "CHARACTER_POINTS_CHANGED", "PLAYER_LEVEL_UP",
	"PLAYER_ENTERING_WORLD" }

function MM:Start(mod)
	module, active = mod, true
	Hydre:AfterCombat(function()
		if not active then return end
		if not root then build() end
		Hydre.Edit:Register({
			key = "micromenu", name = L.PAGE_MM, owner = L.MM_EDIT_OWNER, hidden = L.MM_EDIT_WHEN,
			point = "TOP", x = 0, y = function() return _G.UIParent:GetHeight() / 2 - 6 end,
			get = function() return root end,
			settings = function()
				local W = Hydre.Window
				W:Create()
				W.frame:Show()
				W:Select("micromenu")
			end,
		})
		layout()
		Hydre.Edit:Place("micromenu")
		root:SetShown(settings().show and true or false)
		local util = _G.C_EventUtils
		for _, event in ipairs(EVENTS) do
			if not (util and util.IsEventValid) or util.IsEventValid(event) then
				pcall(module.On, module, event, function() MM:Refresh() end)
			end
		end
		module:On("PLAYER_REGEN_ENABLED", function() applyOpen() end)
		module:On("HYDRE_SHORTCUTS_CHANGED", function() MM:Apply() end) -- un module offre ou retire un raccourci
		module:On("HYDRE_THEME_CHANGED", function() MM:Apply() end) -- taille du texte : l'heure suit la barre
		-- liste de guilde : le jeu ne la donne qu'à la demande (une fois par minute au plus)
		local function roster()
			if settings().show and _G.IsInGuild and _G.IsInGuild() then
				call(_G.C_GuildInfo and _G.C_GuildInfo.GuildRoster or _G.GuildRoster)
			end
			-- liste d'amis : demandée au serveur aussi (sinon vide tant que la fenêtre Social n'a pas été ouverte)
			if settings().show then call(_G.C_FriendList and _G.C_FriendList.ShowFriends) end
		end
		roster()
		ticker = Hydre:Ticker(5, function()
			refreshClock()
			MM.tick = (MM.tick or 0) + 1
			if MM.tick % 12 == 0 then roster() end
		end)
		MM:Refresh()
	end)
end

function MM:Stop()
	active = false
	if ticker then ticker:Cancel() end
	ticker = nil
	Hydre.Edit:Unregister("micromenu")
	if root then
		Hydre:AfterCombat(function()
			if not active then root:Hide() end
		end)
	end
end
