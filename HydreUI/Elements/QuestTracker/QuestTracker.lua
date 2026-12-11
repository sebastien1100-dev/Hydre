-- HydreUI · Suivi des quêtes (docs/maquette-ui-suivi-quetes.png, validée le 11/12/2026). Étape 1 : notre liste des
-- quêtes suivies, à la place de celles du suivi du jeu (qui impose son ordre et ne défile pas) :
-- * rangées par zone, ta zone en premier (« ici »), dépliée ; les autres repliées (« Ne déplier que ma zone »), un
--   clic les ouvre ; quêtes à rendre en premier, puis l'ordre du journal ;
-- * titre « [niveau] » à la couleur de la difficulté, étoile pour une élite, sorte (Donjon...) en gris ; pastille
--   « ! » en cours, « ? » à rendre ; objectifs avec l'avancée en début de ligne, rouge » orange » jaune » vert,
--   faits : coche verte ;
-- * clic : la quête dans le journal ; Maj-clic : son lien dans la discussion ; clic droit : ouvrir, ne plus suivre,
--   partager, lien dans la discussion, message LFG, lien Wowhead, abandonner ;
-- * en-tête « Quêtes · suivies / journal », le trait replie tout ; molette au-delà de la hauteur réglée ; repli
--   en donjon et en raid (et en combat, réglage) ;
-- * le suivi du jeu éteint : invisible et sans souris.
-- Étape 2 : objet de quête à droite de sa quête (bouton protégé, utilisable en combat).
-- Étape 3 : distance à droite du titre (relue chaque seconde) ; clic sur la pastille : quête suivie sur la carte
-- (anneau blanc).
-- Idées reprises de CœurUI (module Suivi des quêtes, projet du joueur), simplifiées ; ses pièges évités :
-- * les quêtes du suivi du jeu : son module retiré s'il le permet, sinon invisible (jamais rangé dans un cadre à
--   nous : le suivi du jeu est une pièce de son mode édition, qui appelle des fonctions de son parent) ;
-- * le suivi du jeu contient des boutons protégés : placé seulement hors combat ;
-- * rien n'est envoyé par l'addon : lien et message LFG préparés dans la discussion (le joueur appuie sur Entrée) ;
--   abandonner passe par la confirmation du jeu ;
-- * textes « secrets » jamais lus.
-- Couper l'élément demande un /reload.
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local QL = UI.QuestLogic

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent

local el
local function S() return el:Settings() end

local issecret = _G.issecretvalue or function() return false end
local function known(v) return v ~= nil and not issecret(v) end

local PAD = 10        -- marge intérieure du fond
local HEAD = 26       -- en-tête « Quêtes · 12 / 25 »
local INDENT = 22     -- retrait du titre d'une quête (place de la pastille)
local DEFAULT_POS = { "TOPRIGHT", -40, -260, "TOPRIGHT" }

local built = false
local holder, back, head, scroll, content
local zoneRows, questRows, lineRows = {}, {}, {}
local allCollapsed = false   -- le trait de l'en-tête : tout replié
local autoCollapsed = false  -- repli automatique (donjon, raid, combat)
local zoneOverride = {}      -- zone » ouverte / fermée à la main (jusqu'au prochain changement de zone)
local sessionClosed = {}     -- « Ne déplier que ma zone » coupé : zones repliées à la main
local lastHere
local requestRefresh

---------------------------------------------------------------------------
-- Données
---------------------------------------------------------------------------
local function zoneHere()
	local z = _G.GetRealZoneText and _G.GetRealZoneText() or (_G.GetZoneText and _G.GetZoneText())
	return known(z) and z ~= "" and z or nil
end

local function greenRange()
	if type(_G.GetQuestGreenRange) == "function" then
		local ok, v = pcall(_G.GetQuestGreenRange)
		if ok and known(v) and type(v) == "number" then return v end
	end
	return 8
end

local function completionText(logIndex)
	if type(_G.GetQuestLogCompletionText) == "function" then
		local ok, t = pcall(_G.GetQuestLogCompletionText, logIndex)
		if ok and known(t) and type(t) == "string" and t ~= "" then return t end
	end
	return L.QT_TURN_IN
end

-- Quêtes suivies du journal, rangées par zone (UI.QuestLogic.Arrange).
local function collect()
	local Q = _G.C_QuestLog
	if not (Q and Q.GetNumQuestWatches and Q.GetQuestIDForQuestWatchIndex and Q.GetInfo and Q.GetNumQuestLogEntries) then
		return {}, 0, 0
	end
	local watched, nWatched = {}, 0
	for i = 1, Q.GetNumQuestWatches() do
		local id = Q.GetQuestIDForQuestWatchIndex(i)
		if known(id) and id then
			watched[id] = true
			nWatched = nWatched + 1
		end
	end
	local entries, inLog = {}, 0
	local total = Q.GetNumQuestLogEntries()
	for i = 1, (known(total) and total or 0) do
		local info = Q.GetInfo(i)
		if info then
			if info.isHeader then
				if known(info.title) then entries[#entries + 1] = { header = info.title } end
			elseif known(info.questID) and not info.isHidden then
				inLog = inLog + 1
				local id = info.questID
				if watched[id] then
					local complete = Q.IsComplete and Q.IsComplete(id)
					local q = { id = id, title = known(info.title) and info.title or "", logIndex = i,
						level = known(info.level) and info.level or 0, complete = known(complete) and complete or false,
						objectives = {} }
					if Q.GetQuestTagInfo then
						local ok, t = pcall(Q.GetQuestTagInfo, id)
						if ok and type(t) == "table" then
							q.elite = known(t.isElite) and t.isElite or false
							if not q.elite and known(t.tagName) and t.tagName ~= "" then q.tag = t.tagName end
						end
					end
					local objectives = Q.GetQuestObjectives and Q.GetQuestObjectives(id)
					if type(objectives) == "table" then
						for _, o in ipairs(objectives) do
							if known(o.text) and type(o.text) == "string" and o.text ~= "" then
								q.objectives[#q.objectives + 1] = { text = o.text,
									have = known(o.numFulfilled) and o.numFulfilled or nil,
									need = known(o.numRequired) and o.numRequired or nil,
									done = known(o.finished) and o.finished or false }
							end
						end
					end
					if type(_G.GetQuestLogSpecialItemInfo) == "function" then
						local ok, link, texture, charges, showComplete = pcall(_G.GetQuestLogSpecialItemInfo, i)
						if ok and known(link) and link and (not q.complete or (known(showComplete) and showComplete)) then
							q.item = { link = link, texture = known(texture) and texture or nil,
								charges = known(charges) and charges or 0 }
						end
					end
					entries[#entries + 1] = q
				end
			end
		end
	end
	return QL.Arrange(entries, zoneHere(), S().completeFirst), nWatched, inLog
end

---------------------------------------------------------------------------
-- Liens et menu
---------------------------------------------------------------------------
local function questLink(id)
	local link = _G.GetQuestLink and _G.GetQuestLink(id)
	if known(link) then return link end
end

local function questTitle(id)
	local Q = _G.C_QuestLog
	local t = Q and Q.GetTitleForQuestID and Q.GetTitleForQuestID(id)
	return known(t) and t or ""
end

-- Texte préparé dans la saisie de la discussion (jamais envoyé : le joueur appuie sur Entrée).
local function prepareChat(text)
	if not text then return end
	local util = _G.ChatFrameUtil
	local active = (_G.ChatEdit_GetActiveWindow or (util and util.GetActiveWindow))
	local insert = (_G.ChatEdit_InsertLink or (util and util.InsertLink))
	local open = (_G.ChatFrame_OpenChat or (util and util.OpenChat))
	if active and insert and active() then
		pcall(insert, text)
	elseif open then
		pcall(open, text)
	end
end

local function openQuest(id)
	if _G.InCombatLockdown() then return end -- la carte du monde : pas en combat
	if type(_G.QuestMapFrame_OpenToQuestDetails) == "function" then
		pcall(_G.QuestMapFrame_OpenToQuestDetails, id)
	elseif type(_G.ToggleQuestLog) == "function" then
		pcall(_G.ToggleQuestLog)
	end
end

-- Quête suivie sur la carte (flèche et repère du jeu) ; clic sur la pastille : celle-ci, ou plus aucune.
local function superTracked()
	local ST = _G.C_SuperTrack
	if not (ST and ST.GetSuperTrackedQuestID) then return nil end
	local ok, id = pcall(ST.GetSuperTrackedQuestID)
	return ok and known(id) and id ~= 0 and id or nil
end

local function toggleSuperTrack(id)
	local ST = _G.C_SuperTrack
	if not (ST and ST.SetSuperTrackedQuestID) then return end
	pcall(ST.SetSuperTrackedQuestID, superTracked() == id and 0 or id)
	requestRefresh()
end

-- « 120 m » ; vide quand le jeu ne la donne pas.
local function distanceText(id)
	local Q = _G.C_QuestLog
	if not (Q and Q.GetDistanceSqToQuest) then return "" end
	local ok, sq, onContinent = pcall(Q.GetDistanceSqToQuest, id)
	if not ok or not known(sq) then return "" end
	local d = QL.Distance(sq, known(onContinent) and onContinent or nil)
	return d and L.QT_DISTANCE:format(d) or ""
end

local function selectQuest(id, logIndex)
	local Q = _G.C_QuestLog
	if Q.SetSelectedQuest then pcall(Q.SetSelectedQuest, id) end
	if logIndex and type(_G.SelectQuestLogEntry) == "function" then pcall(_G.SelectQuestLogEntry, logIndex) end
end

local function abandon(id, logIndex)
	local Q = _G.C_QuestLog
	if not (Q.SetAbandonQuest and _G.StaticPopup_Show) then return end
	selectQuest(id, logIndex)
	Q.SetAbandonQuest()
	_G.StaticPopup_Show("ABANDON_QUEST", questTitle(id))
end

local function openMenu(owner, id, logIndex)
	local MU = _G.MenuUtil
	if not (MU and MU.CreateContextMenu) then return end
	MU.CreateContextMenu(owner, function(_, root)
		local Q = _G.C_QuestLog
		root:CreateTitle(questTitle(id))
		root:CreateButton(L.QT_MENU_OPEN, function() openQuest(id) end)
		root:CreateButton(L.QT_MENU_UNTRACK, function() if Q.RemoveQuestWatch then Q.RemoveQuestWatch(id) end end)
		local pushable = Q.IsPushableQuest and Q.IsPushableQuest(id)
		if known(pushable) and pushable and _G.IsInGroup and _G.IsInGroup() then
			root:CreateButton(L.QT_MENU_SHARE, function()
				selectQuest(id, logIndex)
				if type(_G.QuestLogPushQuest) == "function" then pcall(_G.QuestLogPushQuest) end
			end)
		end
		if root.CreateDivider then root:CreateDivider() end
		root:CreateButton(L.QT_MENU_LINK, function() prepareChat(questLink(id)) end)
		root:CreateButton(L.QT_MENU_LFG, function()
			local link = questLink(id)
			if link then prepareChat(L.QT_LFG_TEXT:format(link)) end
		end)
		root:CreateButton(L.QT_MENU_WOWHEAD, function()
			Widgets:ShowCopy(L.QT_WOWHEAD_TITLE:format(questTitle(id)), L.QT_WOWHEAD_URL:format(id), false)
		end)
		if root.CreateDivider then root:CreateDivider() end
		root:CreateButton(T:Wrap(L.QT_MENU_ABANDON, "loss"), function() abandon(id, logIndex) end)
	end)
end

---------------------------------------------------------------------------
-- Lignes de la liste (réutilisées)
---------------------------------------------------------------------------
local function newText(parent, role, color)
	local fs = Widgets:Text(parent, role or "text", color or "text")
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.9)
	fs:SetJustifyV("TOP")
	return fs
end

local function isOpen(zone)
	if zone.zone == nil then return true end
	if S().onlyMyZone then
		local o = zoneOverride[zone.zone]
		if o ~= nil then return o end
		return zone.here
	end
	return not sessionClosed[zone.zone]
end

local function zoneRow(i)
	local row = zoneRows[i]
	if row then return row end
	row = CreateFrame("Button", nil, content)
	row.chevron = row:CreateTexture(nil, "OVERLAY")
	row.chevron:SetTexture(T.tex.chevron)
	row.chevron:SetSize(12, 12)
	row.chevron:SetPoint("LEFT", 0, 0)
	row.name = newText(row, "name")
	row.name:SetPoint("LEFT", row.chevron, "RIGHT", 6, 0)
	row.name:SetJustifyV("MIDDLE")
	row.here = Widgets:Label(row, L.QT_HERE, "accent")
	row.here:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
	row.count = newText(row, "small", "text3")
	row.count:SetPoint("RIGHT", 0, 0)
	row.count:SetJustifyV("MIDDLE")
	row.line = Widgets:Line(row, "line2")
	row.line:SetPoint("BOTTOMLEFT", 0, -2)
	row.line:SetPoint("BOTTOMRIGHT", -30, -2)
	row:SetScript("OnClick", function(self)
		local name = self.zoneName
		if not name then return end
		if S().onlyMyZone then
			zoneOverride[name] = not self.isOpen
		else
			sessionClosed[name] = self.isOpen or nil
		end
		requestRefresh()
	end)
	zoneRows[i] = row
	return row
end

local function questRow(i)
	local row = questRows[i]
	if row then return row end
	row = CreateFrame("Button", nil, content)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.hover = row:CreateTexture(nil, "BACKGROUND")
	row.hover:SetPoint("TOPLEFT", -4, 3)
	row.hover:SetPoint("BOTTOMRIGHT", 4, -3)
	row.hover:SetColorTexture(T:Color("tile").r, T:Color("tile").g, T:Color("tile").b, 0.7)
	row.hover:Hide()
	row.badge = row:CreateTexture(nil, "ARTWORK")
	row.badge:SetTexture(T.tex.dot)
	row.badge:SetSize(15, 15)
	row.badge:SetPoint("TOPLEFT", 0, 1)
	-- anneau blanc : quête suivie sur la carte
	row.ring = row:CreateTexture(nil, "ARTWORK", nil, 1)
	row.ring:SetTexture(T.tex.ring)
	row.ring:SetSize(21, 21)
	row.ring:SetPoint("CENTER", row.badge, "CENTER", 0, 0)
	row.ring:SetVertexColor(T:RGB("white"))
	row.ring:Hide()
	-- clic sur la pastille : suivre sur la carte (réglage)
	row.badgeButton = CreateFrame("Button", nil, row)
	row.badgeButton:SetSize(19, 19)
	row.badgeButton:SetPoint("CENTER", row.badge, "CENTER", 0, 0)
	row.badgeButton:SetScript("OnClick", function()
		if row.questID and S().superTrack then toggleSuperTrack(row.questID) end
	end)
	row.badgeButton:SetScript("OnEnter", function(self)
		row.hover:Show()
		if S().superTrack then
			Widgets:ShowTooltip(self, superTracked() == row.questID and L.QT_SUPER_TIP_OFF or L.QT_SUPER_TIP)
		end
	end)
	row.badgeButton:SetScript("OnLeave", function(self)
		row.hover:Hide()
		Widgets:HideTooltip(self)
	end)
	row.badgeText = row:CreateFontString(nil, "OVERLAY")
	T:SetFontSize(row.badgeText, "strong", 10)
	row.badgeText:SetTextColor(T:RGB("bg"))
	row.badgeText:SetPoint("CENTER", row.badge, "CENTER", 0, 0)
	row.title = newText(row, "text")
	row.title:SetPoint("TOPLEFT", INDENT, 0)
	row.title:SetWordWrap(true)
	row.right = newText(row, "small", "gain")
	row.right:SetPoint("TOPRIGHT", 0, -1)
	row.right:SetJustifyH("RIGHT")
	row:SetScript("OnClick", function(self, button)
		if not self.questID then return end
		if button == "RightButton" then
			openMenu(self, self.questID, self.logIndex)
		elseif _G.IsShiftKeyDown() then
			prepareChat(questLink(self.questID))
		else
			openQuest(self.questID)
		end
	end)
	row:SetScript("OnEnter", function(self) self.hover:Show() end)
	row:SetScript("OnLeave", function(self) self.hover:Hide() end)
	questRows[i] = row
	return row
end

local function lineRow(i)
	local row = lineRows[i]
	if row then return row end
	row = CreateFrame("Frame", nil, content)
	row.check = row:CreateTexture(nil, "OVERLAY")
	row.check:SetTexture(T.tex.check)
	row.check:SetVertexColor(T:RGB("gain"))
	row.check:SetPoint("TOPLEFT", 0, 0)
	row.text = newText(row, "text")
	row.text:SetWordWrap(true)
	lineRows[i] = row
	return row
end

local function hideFrom(list, first)
	for i = first, #list do list[i]:Hide() end
end

-- Étoile d'une quête élite, dans le texte du titre (gris clair).
local function starIcon(size)
	local c = T:Color("text2")
	return ("|T%s:%d:%d:0:0:32:32:0:32:0:32:%d:%d:%d|t"):format(T.tex.star, size, size, math.floor(c.r * 255),
		math.floor(c.g * 255), math.floor(c.b * 255))
end

---------------------------------------------------------------------------
-- Suivi du jeu : invisible et sans souris (notre liste le remplace)
-- Le jeu remet son module de quêtes à chaque mise à jour : on ne retire rien,
-- on ne le déplace pas (mode édition du jeu), on l'éteint seulement (idée d'EllesmereUI).
---------------------------------------------------------------------------
local muted = false

local function gameTracker()
	local t = _G.ObjectiveTrackerFrame
	if t and not (t.IsForbidden and t:IsForbidden()) then return t end
end

-- Souris coupée sur le suivi et ses enfants (hors combat : il y a des boutons protégés).
local function mouseOff(frame, depth)
	if depth > 8 or not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
	if frame.EnableMouse and frame.IsMouseEnabled and frame:IsMouseEnabled() then pcall(frame.EnableMouse, frame, false) end
	if frame.EnableMouseWheel then pcall(frame.EnableMouseWheel, frame, false) end
	for _, child in ipairs({ frame:GetChildren() }) do mouseOff(child, depth + 1) end
end

local function sweepGame()
	if not el.on or _G.InCombatLockdown() then return end
	local t = gameTracker()
	if t then mouseOff(t, 0) end
	local old = _G.QuestWatchFrame -- ancien suivi (sans modules)
	if old and not (old.IsForbidden and old:IsForbidden()) then mouseOff(old, 0) end
end

local function muteGame()
	if muted then return end
	muted = true
	for _, name in ipairs({ "ObjectiveTrackerFrame", "QuestWatchFrame" }) do
		local f = _G[name]
		if f and not (f.IsForbidden and f:IsForbidden()) then
			f:SetAlpha(0)
			-- le jeu (mode édition, cadres gérés) remet l'opacité : on la remet à zéro
			_G.hooksecurefunc(f, "SetAlpha", function(self, a) if a ~= 0 and el.on then self:SetAlpha(0) end end)
			if f.Update then
				_G.hooksecurefunc(f, "Update", function() if el.on then UI:AfterCombat(sweepGame) end end)
			end
		end
	end
	sweepGame()
end

local function updateBack()
	if not back then return end
	local c = T:Color("bg")
	local a = (S().alpha or 75) / 100
	back.fill:SetColorTexture(c.r, c.g, c.b, a)
	back:SetShown(a > 0)
end

---------------------------------------------------------------------------
-- Objets de quête (étape 2) : un bouton protégé par objet, posé sur l'écran à la place réservée dans la ligne de
-- la quête (jamais accroché à notre liste, qui bouge en combat). Créé, placé, montré, caché hors combat seulement ;
-- en combat, il reste où il était, avec son objet, et s'utilise toujours. Il dessine lui-même l'icône.
---------------------------------------------------------------------------
local itemButtons = {}
local itemSlots = {}      -- n » { row = ligne de la quête, link, texture, charges, logIndex }
local itemsPending = false

local function refreshCooldown(b)
	if not (b.logIndex and type(_G.GetQuestLogSpecialItemCooldown) == "function") then return end
	local ok, start, duration, enable = pcall(_G.GetQuestLogSpecialItemCooldown, b.logIndex)
	if ok and known(start) and known(duration) and start and duration and duration > 0 and _G.CooldownFrame_Set then
		_G.CooldownFrame_Set(b.cd, start, duration, known(enable) and enable or 1)
	else
		b.cd:Clear()
	end
end

local function itemButton(n)
	local b = itemButtons[n]
	if b or _G.InCombatLockdown() then return b end
	b = CreateFrame("Button", "HydreUIQuestItem" .. n, UIParent, "SecureActionButtonTemplate")
	b:SetFrameStrata("MEDIUM")
	b:RegisterForClicks("AnyUp", "AnyDown")
	b:SetAttribute("type", "item")
	b.fill = b:CreateTexture(nil, "BACKGROUND")
	b.fill:SetAllPoints()
	b.fill:SetColorTexture(T:RGB("tile"))
	Widgets:Border(b, "label")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("TOPLEFT", 2, -2)
	b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
	b.cd:SetAllPoints(b.icon)
	b.count = b:CreateFontString(nil, "OVERLAY")
	b.count:SetPoint("BOTTOMRIGHT", -2, 2)
	b:HookScript("OnEnter", function(self)
		self:SetBorderColor("accent")
		local tip = _G.GameTooltip
		tip:SetOwner(self, "ANCHOR_LEFT")
		if not (self.logIndex and tip.SetQuestLogSpecialItem and pcall(tip.SetQuestLogSpecialItem, tip, self.logIndex))
			and self.link then
			pcall(tip.SetHyperlink, tip, self.link)
		end
		tip:Show()
	end)
	b:HookScript("OnLeave", function(self)
		self:SetBorderColor("label")
		_G.GameTooltip:Hide()
	end)
	b:Hide()
	itemButtons[n] = b
	return b
end

-- La ligne entière dans la partie visible de la liste ?
local function inView(row, size)
	local top, vt, vb = row:GetTop(), scroll:GetTop(), scroll:GetBottom()
	if not (top and vt and vb) then return false end
	return top <= vt + 0.5 and top - size >= vb - 0.5
end

local function placeItems()
	itemsPending = false
	if not built or _G.InCombatLockdown() then return end
	local size = S().itemSize
	local ratio = content:GetEffectiveScale() / UIParent:GetEffectiveScale()
	for n, slot in pairs(itemSlots) do
		local b = itemButton(n)
		local row = slot.row
		if b and el.on and holder:IsShown() and row:IsShown() and inView(row, size) then
			b:SetSize(size, size)
			b:ClearAllPoints()
			local side, top = S().itemSide, row:GetTop() * ratio
			if side == "left" then -- hors de la liste, à gauche
				b:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", holder:GetLeft() * ratio - 4, top)
			elseif side == "right" then -- hors de la liste, à droite
				b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", holder:GetRight() * ratio + 4, top)
			else -- dans la ligne de la quête
				b:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", row:GetRight() * ratio, top)
			end
			b:SetAttribute("item", slot.link)
			b.link, b.logIndex = slot.link, slot.logIndex
			b.icon:SetTexture(slot.texture or 134400) -- point d'interrogation si le jeu ne la donne pas
			T:SetFontSize(b.count, "strong", math.max(9, math.floor(size * 0.38)), nil, "OUTLINE")
			b.count:SetText(slot.charges > 1 and slot.charges or "")
			refreshCooldown(b)
			b:Show()
		elseif b then
			b:Hide()
		end
	end
	for n, b in pairs(itemButtons) do
		if not itemSlots[n] then
			b:Hide()
			b.link, b.logIndex = nil, nil
		end
	end
end

-- Après chaque dessin, défilement ou déplacement : boutons replacés (en combat : à la fin du combat).
local function requestItems()
	if itemsPending then return end
	itemsPending = true
	UI:AfterCombat(placeItems)
end

local function refreshCooldowns()
	for _, b in pairs(itemButtons) do
		if b:IsShown() then refreshCooldown(b) end
	end
end

-- Entrée en combat (dernier moment où l'on peut cacher un bouton protégé) : la liste se replie, ses objets aussi.
local function hideItemsForCombat()
	if _G.InCombatLockdown() then return end
	for _, b in pairs(itemButtons) do b:Hide() end
	itemsPending = false
	requestItems()
end

---------------------------------------------------------------------------
-- Dessin de la liste
---------------------------------------------------------------------------
local function maxScroll()
	return math.max(0, (content:GetHeight() or 0) - (scroll:GetHeight() or 0))
end

local function layout()
	if not built then return end
	local s = S()
	local width = s.width - 2 * PAD
	content:SetWidth(width)
	local zones, nWatched, inLog = collect()
	local here = zoneHere()
	if here ~= lastHere then -- nouvelle zone : les zones ouvertes ou fermées à la main sont oubliées
		lastHere = here
		_G.wipe(zoneOverride)
	end
	local titleSize, lineSize = s.titleSize, s.lineSize
	local player = _G.UnitLevel("player")
	player = known(player) and player or 0
	local green = greenRange()
	local y, zi, qi, li, ni = 0, 0, 0, 0, 0
	local itemSize = s.itemSize
	local tracked = s.superTrack and superTracked() or nil
	_G.wipe(itemSlots)

	local function drawQuest(q)
		qi = qi + 1
		local row = questRow(qi)
		row.questID, row.logIndex = q.id, q.logIndex
		-- place de l'objet à droite (le bouton protégé s'y pose)
		local itemRoom = 0
		if q.item then
			ni = ni + 1
			itemSlots[ni] = { row = row, link = q.item.link, texture = q.item.texture, charges = q.item.charges,
				logIndex = q.logIndex }
			if s.itemSide == "inside" then itemRoom = itemSize + 6 end
		end
		row.right:ClearAllPoints()
		row.right:SetPoint("TOPRIGHT", -itemRoom, -1)
		row.badge:SetVertexColor(T:RGB(q.complete and "gold" or "label"))
		row.badgeText:SetText(q.complete and "?" or "!")
		T:SetFontSize(row.title, "text", titleSize)
		T:SetFontSize(row.right, "small", math.max(8, lineSize - 1))
		-- à droite du titre : « à rendre », sinon la distance (place fixe : elle change en marchant)
		local rightRoom = 0
		row.showDist = not q.complete and s.distance
		if q.complete then
			row.right:SetText(L.QT_TURN_IN_SHORT)
			row.right:SetTextColor(T:RGB("gain"))
			rightRoom = row.right:GetStringWidth() + 8
		else
			row.right:SetText(row.showDist and distanceText(q.id) or "")
			row.right:SetTextColor(T:RGB("text3"))
			if row.showDist then rightRoom = math.max(9, lineSize - 1) * 4 + 8 end
		end
		row.ring:SetShown(tracked ~= nil and tracked == q.id)
		row.title:SetWidth(width - INDENT - rightRoom - itemRoom)
		local title = (q.level > 0 and ("[" .. q.level .. "] ") or "") .. q.title
		if q.elite then title = title .. " " .. starIcon(titleSize) end
		if q.tag then title = title .. " " .. T:Wrap("(" .. q.tag .. ")", "text2") end
		row.title:SetText(title)
		row.title:SetTextColor(T:RGB(QL.Difficulty(q.level, player, green)))
		local top = y
		y = y + row.title:GetStringHeight() + 3
		local lines = q.objectives
		if q.complete then lines = { { text = completionText(q.logIndex), done = true, raw = true } } end
		for _, o in ipairs(lines) do
			li = li + 1
			local line = lineRow(li)
			line:ClearAllPoints()
			line:SetPoint("TOPLEFT", content, "TOPLEFT", INDENT, -y)
			line:SetWidth(width - INDENT - itemRoom)
			line.check:SetSize(lineSize, lineSize)
			line.check:SetShown(o.done and true or false)
			T:SetFontSize(line.text, "text", lineSize)
			line.text:ClearAllPoints()
			line.text:SetPoint("TOPLEFT", line, "TOPLEFT", o.done and (lineSize + 4) or 0, 0)
			line.text:SetWidth(width - INDENT - itemRoom - (o.done and (lineSize + 4) or 0))
			local text = o.raw and o.text or QL.CountFirst(o.text, L.QT_KILLS)
			local color = QL.Progress(o.have, o.need, o.done)
			-- l'avancée en couleur, le nom en clair (un objectif fait : tout en vert)
			local count, rest = text:match("^(%d+/%d+)( .*)$")
			if count and not o.done then
				line.text:SetText(T:Wrap(count, color) .. rest)
				line.text:SetTextColor(T:RGB("text"))
			else
				line.text:SetText(text)
				line.text:SetTextColor(T:RGB(o.done and "gain" or color))
			end
			local h = line.text:GetStringHeight()
			line:SetHeight(h)
			line:Show()
			y = y + h + 2
		end
		if q.item and s.itemSide == "inside" then y = math.max(y, top + itemSize) end
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -top)
		row:SetSize(width, math.max(16, y - top))
		row:Show()
		y = y + 8
	end

	for _, zone in ipairs(zones) do
		local open = not autoCollapsed and not allCollapsed and isOpen(zone)
		if zone.zone then
			zi = zi + 1
			local row = zoneRow(zi)
			row.zoneName, row.isOpen = zone.zone, open
			row:SetSize(width, titleSize + 10)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
			T:SetFontSize(row.name, "name", titleSize + 1)
			row.name:SetText(zone.zone)
			row.name:SetTextColor(T:RGB(zone.here and "white" or "text2"))
			row.here:SetShown(zone.here)
			row.count:SetText(#zone.quests)
			row.chevron:SetVertexColor(T:RGB(zone.here and "text" or "text2"))
			row.chevron:SetRotation(open and -math.pi / 2 or 0)
			row.line:SetShown(open)
			row:Show()
			y = y + row:GetHeight() + 8
		end
		if open then
			for _, q in ipairs(zone.quests) do drawQuest(q) end
		end
		y = y + 2
	end
	hideFrom(zoneRows, zi + 1)
	hideFrom(questRows, qi + 1)
	hideFrom(lineRows, li + 1)
	content:SetHeight(math.max(1, y))

	-- en-tête : « Quêtes · suivies / journal », le trait replie tout (« + » déplie)
	head.text:SetText(T:SmallCaps(L.QT_HEAD:format(nWatched, inLog)))
	head.toggle:SetText(allCollapsed and "+" or "–")
	-- le cadre suit sa liste jusqu'à la hauteur maximale (il grandit vers le bas), puis défile
	local visible = math.min(y, s.height)
	holder:SetSize(s.width, HEAD + PAD + math.max(0, visible) + PAD)
	if scroll:GetVerticalScroll() > maxScroll() then scroll:SetVerticalScroll(maxScroll()) end
	updateBack()
	requestItems()
end

local pending = false
requestRefresh = function()
	if pending or not built then return end
	pending = true
	_G.C_Timer.After(0.1, function()
		pending = false
		if el.on then layout() end
	end)
end

---------------------------------------------------------------------------
-- Repli automatique
---------------------------------------------------------------------------
local function inGroupInstance()
	local inside, kind = _G.IsInInstance()
	return inside and (kind == "party" or kind == "raid")
end

local function updateAutoCollapse(inCombat)
	local want = (S().collapseCombat and inCombat) or (S().collapseInstance and inGroupInstance())
	want = want and true or false
	if want ~= autoCollapsed then
		autoCollapsed = want
		requestRefresh()
	end
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------
-- Distance relue chaque seconde, sans redessiner la liste.
local function refreshDistances()
	if not (built and S().distance and holder:IsShown()) then return end
	for _, row in ipairs(questRows) do
		if row:IsShown() and row.questID and row.showDist then row.right:SetText(distanceText(row.questID)) end
	end
end

local function placeHolder()
	if not holder then return end
	local p = S().pos or DEFAULT_POS
	holder:ClearAllPoints()
	holder:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
end

local function build()
	if built then return end
	built = true
	holder = CreateFrame("Frame", "HydreUIQuestTracker", UIParent)
	holder:SetSize(S().width, 100)
	holder:SetFrameStrata("LOW")
	holder:SetClampedToScreen(true)

	-- fond : notre liste et le reste du suivi du jeu dessous, dans la couche la plus basse
	back = CreateFrame("Frame", nil, holder)
	back:SetFrameStrata("BACKGROUND")
	back:SetFrameLevel(0)
	back.fill = back:CreateTexture(nil, "BACKGROUND", nil, -8)
	back.fill:SetAllPoints()
	Widgets:Border(back, "line2")
	back:SetAllPoints(holder)

	head = CreateFrame("Frame", nil, holder)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(HEAD)
	head.text = Widgets:Text(head, "label", "text2")
	head.text:SetPoint("LEFT", PAD, 0)
	local line = Widgets:Line(head, "line2")
	line:SetPoint("BOTTOMLEFT", 1, 0)
	line:SetPoint("BOTTOMRIGHT", -1, 0)
	local toggle = CreateFrame("Button", nil, head)
	toggle:SetSize(22, 22)
	toggle:SetPoint("RIGHT", -PAD + 4, 0)
	head.toggle = toggle:CreateFontString(nil, "OVERLAY")
	T:SetFontSize(head.toggle, "strong", 15)
	head.toggle:SetPoint("CENTER")
	head.toggle:SetTextColor(T:RGB("accent"))
	toggle:SetScript("OnClick", function()
		allCollapsed = not allCollapsed
		requestRefresh()
	end)
	toggle:SetScript("OnEnter", function(self)
		head.toggle:SetTextColor(T:RGB("white"))
		Widgets:ShowTooltip(self, allCollapsed and L.QT_EXPAND or L.QT_COLLAPSE)
	end)
	toggle:SetScript("OnLeave", function(self)
		head.toggle:SetTextColor(T:RGB("accent"))
		Widgets:HideTooltip(self)
	end)

	scroll = CreateFrame("ScrollFrame", nil, holder)
	scroll:SetPoint("TOPLEFT", PAD, -(HEAD + PAD))
	scroll:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	content = CreateFrame("Frame", nil, scroll)
	content:SetSize(S().width - 2 * PAD, 10)
	scroll:SetScrollChild(content)
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		self:SetVerticalScroll(math.min(maxScroll(), math.max(0, self:GetVerticalScroll() - delta * 40)))
		requestItems()
	end)

	placeHolder()
	muteGame()
	layout()
end

local function registerEdit()
	local E = UI.Edit
	if not E then return end
	E:Register({
		key = "qt.window", name = L.QT_NAME, owner = L.QT_NAME, point = "TOPRIGHT",
		get = function() return holder end,
		getPos = function()
			local p = S().pos or DEFAULT_POS
			return p[1], p[2], p[3], p[4] or p[1]
		end,
		setPos = function(point, x, y)
			S().pos = point and { point, x, y, "CENTER" } or nil
			placeHolder()
			requestItems()
		end,
		resize = { label = L.QT_WIDTH, minW = 200, maxW = 420,
			get = function() return S().width, holder and holder:GetHeight() or 100 end,
			apply = function(w)
				S().width = math.floor(w + 0.5)
				layout()
			end },
		settings = function() UI.Window:Open("el:suivi") end,
	})
end

---------------------------------------------------------------------------
-- Rubrique de réglages (deux colonnes)
---------------------------------------------------------------------------
local COL_W, COL_GAP, ROW_H, GAP_ROWS, SLIDER_W = 350, 40, 44, 22, 120

local function buildPage(frame)
	local c = {}
	local rows = Widgets:Rows(frame, COL_W, ROW_H, GAP_ROWS)
	local right = CreateFrame("Frame", nil, frame)
	right:SetPoint("TOPLEFT", frame, "TOPLEFT", COL_W + COL_GAP, 0)
	right:SetSize(COL_W, 10)
	local rows2 = Widgets:Rows(right, COL_W, ROW_H, GAP_ROWS)
	local function apply()
		if not built then return end
		layout()
	end
	local function slider(key, min, max, step, fmt)
		c[key] = Widgets:Slider(frame, { min = min, max = max, step = step, width = SLIDER_W, value = S()[key],
			format = fmt, onChange = function(v)
				S()[key] = v
				apply()
			end })
		return c[key]
	end
	local function switch(key, after)
		c[key] = Widgets:Switch(frame, function(v)
			S()[key] = v
			if after then after() end
			requestRefresh()
		end)
		return c[key]
	end
	rows:Section(L.QT_SEC_LIST)
	rows:Row(L.QT_WIDTH, nil, slider("width", 200, 420, 10))
	rows:Row(L.QT_HEIGHT, L.QT_HEIGHT_DESC, slider("height", 150, 900, 10))
	rows:Row(L.QT_ALPHA, nil, slider("alpha", 0, 100, 5, function(v) return ("%d %%"):format(v) end))
	rows:Row(L.QT_TITLE_SIZE, nil, slider("titleSize", 10, 18, 1))
	rows:Row(L.QT_LINE_SIZE, nil, slider("lineSize", 9, 16, 1))
	rows:Row(L.QT_ITEM_SIZE, nil, slider("itemSize", 20, 40, 2))
	c.itemSide = Widgets:Choice(frame, { { "left", L.QT_SIDE_LEFT }, { "inside", L.QT_SIDE_INSIDE },
		{ "right", L.QT_SIDE_RIGHT } }, function(v)
		S().itemSide = v
		apply()
	end)
	rows:Row(L.QT_ITEM_SIDE, nil, c.itemSide)
	rows2:Section(L.QT_SEC_ORDER)
	rows2:Row(L.QT_ONLY_MY_ZONE, L.QT_ONLY_MY_ZONE_DESC, switch("onlyMyZone", function() _G.wipe(zoneOverride) end))
	rows2:Row(L.QT_COMPLETE_FIRST, nil, switch("completeFirst"))
	rows2:Row(L.QT_SHOW_DISTANCE, L.QT_SHOW_DISTANCE_DESC, switch("distance"))
	rows2:Row(L.QT_SUPER, L.QT_SUPER_DESC, switch("superTrack"))
	rows2:Gap()
	rows2:Section(L.QT_SEC_COLLAPSE)
	rows2:Row(L.QT_COLLAPSE_COMBAT, nil, switch("collapseCombat",
		function() updateAutoCollapse(_G.InCombatLockdown()) end))
	rows2:Row(L.QT_COLLAPSE_INSTANCE, nil, switch("collapseInstance",
		function() updateAutoCollapse(_G.InCombatLockdown()) end))
	frame.controls = c
end

local function showPage(frame)
	local c = frame.controls
	for _, key in ipairs({ "width", "height", "alpha", "titleSize", "lineSize", "itemSize" }) do c[key]:SetValue(S()[key]) end
	c.itemSide:SetValue(S().itemSide)
	for _, key in ipairs({ "onlyMyZone", "completeFirst", "distance", "superTrack", "collapseCombat", "collapseInstance" }) do
		c[key]:SetChecked(S()[key] and true or false)
	end
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
local distTicker

el = UI.Elements:Register({
	key = "suivi",
	name = L.QT_NAME,
	desc = L.QT_DESC,
	order = 50,
	default = false,
	reload = true, -- le suivi du jeu ne revient tel quel qu'après un /reload
	settings = { width = 280, height = 500, alpha = 75, titleSize = 13, lineSize = 12, itemSize = 28, itemSide = "left",
		onlyMyZone = true, completeFirst = true, distance = true, superTrack = true, collapseCombat = false,
		collapseInstance = true },
		-- et pos = { point, x, y, relPoint }
	page = { build = buildPage, onShow = showPage },
	Enable = function()
		UI:AfterCombat(build) -- le suivi du jeu (boutons protégés) : éteint hors combat
		for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED",
			"QUEST_TURNED_IN", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "UNIT_QUEST_LOG_CHANGED" }) do
			pcall(UI.On, UI, event, el, requestRefresh)
		end
		UI:On("PLAYER_ENTERING_WORLD", el, function()
			requestRefresh()
			_G.C_Timer.After(1, function() if el.on then updateAutoCollapse(false) end end)
		end)
		UI:On("PLAYER_REGEN_DISABLED", el, function()
			if S().collapseCombat then hideItemsForCombat() end
			updateAutoCollapse(true)
		end)
		pcall(UI.On, UI, "BAG_UPDATE_COOLDOWN", el, refreshCooldowns)
		pcall(UI.On, UI, "SUPER_TRACKING_CHANGED", el, requestRefresh)
		if not distTicker then distTicker = _G.C_Timer.NewTicker(1, refreshDistances) end
		UI:On("PLAYER_REGEN_ENABLED", el, function()
			updateAutoCollapse(false)
			if built then sweepGame() end
		end)
		registerEdit()
	end,
	Disable = function()
		UI:OffAll(el)
		if UI.Edit then UI.Edit:Unregister("qt.window") end
		if distTicker then
			distTicker:Cancel()
			distTicker = nil
		end
		if holder then holder:Hide() end
		UI:AfterCombat(function() for _, b in pairs(itemButtons) do b:Hide() end end)
	end,
})
