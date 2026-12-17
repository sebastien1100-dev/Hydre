-- Hydre, module LFG : messages reçus pendant que ton annonce est en ligne (0.7.75, maquette validée :
-- docs/maquette-lfg-messages.png). Sur Forever, on ne postule pas à un groupe : on chuchote au chef. Petite fenêtre
-- d'Hydre à l'écran (mode édition), montrée tant que l'annonce est en ligne et qu'un joueur t'a écrit. Une ligne par
-- joueur : classe et niveau s'il est dans la dernière recherche, rôle deviné du message, le message ; Inviter (dans
-- le clic), Répondre (ouvre le chuchotement), Ignorer. « Nouveau » jusqu'au survol de la ligne.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame

local M = Hydre.LFG.Calc
local S = Hydre.LFG.Search

local W, PAD, ROW_H, TOP, MAX_ROWS = 440, 14, 70, 70, 6
local ROLE_TEX = { tank = "roleTank", heal = "roleHeal", dps = "roleDps" }
local win
local enabled = false
local testing = false -- mode test du mode édition (0.7.141)

local function fit(fs, w)
	fs:SetWidth(w)
	fs:SetWordWrap(false)
	if fs.SetMaxLines then fs:SetMaxLines(1) end
end

local function build()
	win = CreateFrame("Frame", "HydreLFGMessages", _G.UIParent)
	win:SetSize(W, 200)
	win:SetFrameStrata("HIGH")
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", function(self) self:StartMoving() end)
	win:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		Hydre.Edit:Save("lfgmsg")
	end)
	Widgets:Parchment(win) -- vieux parchemin foncé, couleur de classe (0.7.120)
	-- en-tête commun (docs/maquette-fenetres-style.png, B, 0.7.106)
	local head = Widgets:Header(win, L.LFG_MSG_TITLE_N:format(0), "parchment")
	win.title = head.title
	win.head = head
	win.state = Widgets:Text(win, "small", "accent")
	win.state:SetPoint("RIGHT", head.right, "RIGHT", 0, 0)
	head.line:SetPoint("RIGHT", win.state, "LEFT", -10, 0)
	win.state:SetJustifyH("RIGHT")
	win.party = Widgets:Text(win, "small", "text2")
	win.party:SetPoint("TOPLEFT", PAD, -46)
	fit(win.party, W - PAD * 2)
	win.rows = {}
	win.unlist = Widgets:Button(win, L.LFG_MSG_UNLIST, false, function() S:Unlist() end)
	win.unlist:SetPoint("BOTTOMRIGHT", -PAD, 10)
	Widgets:SetTooltip(win.unlist, L.LFG_UNLIST, L.LFG_UNLIST_TIP)
	win:Hide()
end

local function row(i)
	local r = win.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, win)
	r:SetHeight(ROW_H)
	r:SetPoint("TOPLEFT", 0, -(TOP + (i - 1) * ROW_H))
	r:SetPoint("TOPRIGHT", 0, -(TOP + (i - 1) * ROW_H))
	r.bar = r:CreateTexture(nil, "ARTWORK")
	r.bar:SetColorTexture(T:RGB("accent"))
	r.bar:SetPoint("TOPLEFT", 4, -4)
	r.bar:SetPoint("BOTTOMLEFT", 4, 8)
	r.bar:SetWidth(2)
	r.icon = Widgets:ClassIcon(r, 22)
	r.icon:SetPoint("TOPLEFT", PAD, -6)
	r.unknown = Widgets:Text(r.icon, "small", "text3", "?")
	r.unknown:SetPoint("CENTER")
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", PAD + 32, -5)
	r.newTag = Widgets:Label(r, L.LFG_NEW, "accent")
	r.newTag:SetPoint("LEFT", r.name, "RIGHT", 8, 0)
	r.sub = Widgets:Text(r, "small", "text3")
	r.sub:SetPoint("TOPLEFT", PAD + 32, -21)
	r.role = r:CreateTexture(nil, "ARTWORK")
	r.role:SetSize(10, 10)
	r.role:SetPoint("TOPLEFT", PAD + 32, -36)
	r.fitText = Widgets:Text(r, "small", "text3")
	r.msg = Widgets:Text(r, "small", "text2")
	r.msg:SetPoint("TOPLEFT", PAD + 32, -51)
	fit(r.msg, W - PAD * 2 - 32)
	r.invite = Widgets:Button(r, L.LFG_INVITE, true, function(self) S:InboxInvite(self:GetParent().e) end)
	r.invite:SetPoint("TOPRIGHT", -PAD, -5)
	r.reply = Widgets:Button(r, L.LFG_MSG_REPLY, false, function(self) S:InboxReply(self:GetParent().e) end)
	r.reply:SetPoint("RIGHT", r.invite, "LEFT", -6, 0)
	Widgets:SetTooltip(r.reply, L.LFG_MSG_REPLY, L.LFG_MSG_REPLY_TIP)
	r.ignore = CreateFrame("Button", nil, r)
	r.ignore.text = Widgets:Text(r.ignore, "small", "text3", L.LFG_MSG_IGNORE)
	r.ignore.text:SetPoint("RIGHT")
	r.ignore:SetSize(math.ceil(r.ignore.text:GetStringWidth()) + 4, 14)
	r.ignore:SetPoint("TOPRIGHT", -PAD, -36)
	r.ignore:SetScript("OnClick", function(self) S:InboxIgnore(self:GetParent().e) end)
	r.ignore:SetScript("OnEnter", function(self)
		self.text:SetTextColor(T:RGB("white"))
		Widgets:ShowTooltip(self, L.LFG_MSG_IGNORE, L.LFG_MSG_IGNORE_TIP)
	end)
	r.ignore:SetScript("OnLeave", function(self)
		self.text:SetTextColor(T:RGB("text3"))
		Widgets:HideTooltip(self)
	end)
	r.invited = Widgets:Text(r, "small", "text3", L.LFG_INVITED)
	r.invited:SetPoint("TOPRIGHT", -PAD, -10)
	r.sep = Widgets:Line(r, "line")
	r.sep:SetPoint("BOTTOMLEFT", PAD, 2)
	r.sep:SetPoint("BOTTOMRIGHT", -PAD, 2)
	-- survol : le message est vu, plus « nouveau »
	r:SetScript("OnEnter", function(self)
		if self.e and self.e.new then
			self.e.new = false
			Hydre.LFG.InboxRefresh()
		end
	end)
	win.rows[i] = r
	return r
end

local function fill(r, e, party, now)
	r.e = e
	local dim = e.state == "invited"
	local class, level = e.class, e.level -- exemple du mode test : classe et niveau donnés
	if not class then class, level = S:WhoIs(e.name) end
	r.bar:SetShown(e.new == true and not dim)
	r.icon:SetClass(class)
	r.icon:SetAlpha(dim and 0.5 or 1)
	r.unknown:SetShown(class == nil)
	r.name:SetText(e.name)
	r.name:SetTextColor(T:RGB(dim and "text3" or (class or "text")))
	fit(r.name, 190)
	r.name:SetWidth(math.min(190, math.ceil(r.name:GetStringWidth()) + 2))
	r.newTag:SetShown(e.new == true and not dim)
	local who = class and ((_G.LOCALIZED_CLASS_NAMES_MALE or {})[class] or class):lower() or L.LFG_MSG_NO_CLASS
	if class and level then who = who .. " · " .. L.LFG_LEVEL_N:format(level) end
	r.sub:SetText(who .. " · " .. L.LFG_AGO:format(Hydre:FormatDuration(math.max(60, now - (e.t or now)))))
	fit(r.sub, 220)
	-- rôle deviné des mots du message, vu depuis mon groupe
	local role = M:GuessRole(e.text)
	local fitWhat = M:InboxFit(role, party)
	r.fitText:ClearAllPoints()
	if role then
		r.role:SetTexture(T.tex[ROLE_TEX[role]])
		r.role:SetVertexColor(T:RGB(dim and "text3" or "text"))
		r.role:Show()
		r.fitText:SetPoint("LEFT", r.role, "RIGHT", 5, 0)
		local what = fitWhat == "need" and L["LFG_MSG_NEED_" .. role:upper()]
			or (fitWhat == "have" and L.LFG_MSG_HAVE:format(L["LFG_ROLE_LOW_" .. role:upper()]))
			or L["LFG_ROLE_" .. role:upper()]
		r.fitText:SetText(what .. " " .. L.LFG_MSG_GUESSED)
		r.fitText:SetTextColor(T:RGB((fitWhat == "need" and not dim) and "gain" or "text3"))
	else
		r.role:Hide()
		r.fitText:SetPoint("TOPLEFT", r, "TOPLEFT", PAD + 32, -35)
		r.fitText:SetText(L.LFG_MSG_NO_ROLE)
		r.fitText:SetTextColor(T:RGB("text3"))
	end
	fit(r.fitText, 260)
	r.msg:SetText(L.LFG_MSG_QUOTE:format(e.text or ""))
	r.msg:SetTextColor(T:RGB(dim and "text3" or "text2"))
	r.invite:SetShown(not dim)
	r.reply:SetShown(not dim)
	r.ignore:SetShown(not dim)
	r.invited:SetShown(dim)
	r:Show()
end

local function refresh()
	if testing then return end -- l'exemple reste jusqu'à la fin du mode test
	if not enabled then
		if win then win:Hide() end
		return
	end
	local list = S:Inbox()
	if #list == 0 then
		if win then win:Hide() end
		return
	end
	if not win then
		build()
		Hydre.Edit:Place("lfgmsg")
	end
	local now = _G.time()
	local info = S:Listing()
	local a = info.activity and S:Activity(info.activity)
	local since = info.since and (now - info.since) or nil
	local state = since and since >= 60 and L.LFG_ON_LINE_FOR:format(Hydre:FormatDuration(since)) or L.LFG_ON_LINE
	win.state:SetText((a and (a.name .. " · ") or "") .. state)
	fit(win.state, W - PAD * 2 - 170)
	win.head:SetTitle(L.LFG_MSG_TITLE_N:format(#list))
	local party = Hydre.LFG.PartyOrMe and Hydre.LFG.PartyOrMe() or nil
	if party then
		local need = {}
		for _, role in ipairs(party.need or {}) do need[#need + 1] = role end
		win.party:SetText(L.LFG_MSG_PARTY:format(party.size or 1,
			#need > 0 and L.LFG_PARTY_NEED:format(Hydre.LFG.RolesText(need)) or L.LFG_PARTY_COMPLETE))
	else
		win.party:SetText("")
	end
	local n = math.min(#list, MAX_ROWS)
	for i = 1, n do fill(row(i), list[i], party, now) end
	for i = n + 1, #win.rows do win.rows[i]:Hide() end
	win:SetHeight(TOP + n * ROW_H + 46)
	win:Show()
end

Hydre.LFG.InboxRefresh = refresh

-- Mode test du mode édition (0.7.141) : deux messages d'exemple (joueurs inventés), sans annonce en ligne ;
-- les boutons ne font rien (les clics restent au mode édition). Coupé : la vraie fenêtre revient (ou se cache).
local function test(on)
	testing = on and true or false
	if not testing then return refresh() end
	if not win then
		build()
		Hydre.Edit:Place("lfgmsg")
	end
	local now = _G.time()
	local names = Hydre.Data.DEMO_NAMES or {}
	local function pick(class, i) return names[class] and names[class][i] and names[class][i][1] or "?" end
	local list = {
		{ name = pick("WARRIOR", 2), class = "WARRIOR", level = 19, text = L.EDIT_EX_LFG_1, t = now - 60, new = true },
		{ name = pick("PRIEST", 3), text = L.EDIT_EX_LFG_2, t = now - 180 },
	}
	local party = { size = 3, need = { "tank", "dps" }, have = { tank = 0, heal = 1, dps = 2 } }
	win.state:SetText(L.EDIT_EX_LFG_STATE)
	fit(win.state, W - PAD * 2 - 170)
	win.head:SetTitle(L.LFG_MSG_TITLE_N:format(#list))
	win.party:SetText(L.LFG_MSG_PARTY:format(party.size, L.LFG_PARTY_NEED:format(Hydre.LFG.RolesText(party.need))))
	for i, e in ipairs(list) do fill(row(i), e, party, now) end
	for i = #list + 1, #win.rows do win.rows[i]:Hide() end
	win:SetHeight(TOP + #list * ROW_H + 46)
	win:Show()
end

-- Appelé par le module : à l'activation (place dans le mode édition, minuterie de « il y a ») et à l'arrêt.
local ticker
function Hydre.LFG.InboxEnable()
	enabled = true
	Hydre.Edit:Register({
		key = "lfgmsg", name = L.LFG_MSG_EDIT, owner = L.LFG_MSG_OWNER, hidden = L.LFG_MSG_WHEN,
		point = "TOPRIGHT", w = W, h = 260,
		x = function() return _G.UIParent:GetWidth() / 2 - 80 end, y = 100,
		get = function() return win end,
		test = test,
	})
	ticker = ticker or Hydre:Ticker(30, function() if win and win:IsShown() then refresh() end end)
	refresh()
end

function Hydre.LFG.InboxDisable()
	enabled = false
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	Hydre.Edit:Unregister("lfgmsg")
	if win then win:Hide() end
end
