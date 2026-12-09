-- Hydre, module Repaire : onglet « Relever les composants » du panneau courrier (MailUI.lua), sur le perso qui reçoit
-- une récupération (Core/Fetch.lua). Maquette validée : docs/maquette-metiers-relever.png.
-- Une ligne par lettre qui contient des composants de la récupération, chacune avec son bouton « Relever » ; seuls
-- ces composants sont pris (TakeInboxItem, une pièce jointe à la fois), le reste reste dans la lettre. Les lettres
-- contre remboursement ne sont jamais ouvertes. Une seule action à la fois avec l'envoi (MailUI:Busy).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Widgets = Hydre.Widgets
local Data = Hydre.Data
local Fetch = Hydre.Fetch

local CreateFrame = _G.CreateFrame

local R = Hydre.Repaire

local IN = {}
R.InboxUI = IN

local MAX_IN = _G.ATTACHMENTS_MAX_RECEIVE or 16
local W = 380 - 28 -- largeur utile du panneau (MailUI.lua)
local module, box
local busy, stop = false, false
-- n° du relevé en cours : un relevé arrêté (boîte fermée puis rouverte vite) ne reprend jamais
local run = 0
local rows = {}

function IN:SetModule(m) module = m end
function IN:Busy() return busy end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

local function itemName(id)
	local name = Hydre.db.itemNames and Hydre.db.itemNames[id]
	if name then return name end
	local ok, n = call(_G.C_Item and _G.C_Item.GetItemNameByID, id)
	n = ok and safe(n)
	return type(n) == "string" and n or "?"
end

-- Pièces jointes d'une lettre : { { a, id, n } }, et si elle est contre remboursement.
local function readLetter(i)
	local ok, _, _, sender, _, _, cod, _, itemCount = call(_G.GetInboxHeaderInfo, i)
	if not ok then return nil end
	local lt = { index = i, sender = safe(sender), cod = (safe(cod) or 0) > 0, items = {} }
	if (safe(itemCount) or 0) > 0 then
		for a = 1, MAX_IN do
			local okI, _, id, _, n = call(_G.GetInboxItem, i, a)
			id = okI and safe(id) or nil
			if id then lt.items[#lt.items + 1] = { a = a, id = id, n = safe(n) or 1 } end
		end
	end
	return lt
end

-- Lettres à relever maintenant (vide si ce perso ne reçoit pas de récupération) et nombre de lettres pas touchées.
function IN:Letters()
	local F = Fetch:Get()
	if not (F and Fetch:RoleOf(F, Data:Key()) == "receiver") then return {}, 0 end
	local ok, shown = call(_G.GetInboxNumItems)
	shown = ok and safe(shown) or 0
	local letters = {}
	for i = 1, shown do
		local lt = readLetter(i)
		if lt then letters[#letters + 1] = lt end
	end
	return Fetch:InboxPick(letters, F)
end

-- Le perso du compte qui a envoyé la lettre (nom affiché « Prénom Nom » ou prénom seul), pour sa couleur de classe.
local function senderChar(sender)
	if not sender then return nil end
	for _, c in pairs(Hydre.db.chars) do
		if c.fullName == sender or c.name == sender then return c end
	end
end

local function freeSlots()
	local C, n = _G.C_Container, 0
	for _, bag in ipairs(Hydre.Inventory:BagContainers()) do
		local ok, f = call(C and C.GetContainerNumFreeSlots, bag)
		n = n + (ok and safe(f) or 0)
	end
	return n
end

---------------------------------------------------------------------------
-- Relever : lettre par lettre (de la dernière à la première : une lettre vidée disparaît et décale les suivantes),
-- une pièce jointe à la fois, la boîte relue entre deux.
---------------------------------------------------------------------------
function IN:Take(indices, auto)
	if busy or R.MailUI:Busy() or not R.MailUI:IsOpen() then return end
	local F = Fetch:Get()
	if not F or #indices == 0 then
		if not auto then Hydre:Print(L.REP_INBOX_NONE) end
		return
	end
	local want = {}
	for _, it in ipairs(F.items or {}) do want[it.id] = true end
	table.sort(indices, function(a, b) return a > b end)
	busy, stop = true, false
	run = run + 1
	local me = run
	R.MailUI:Refresh()
	local taken, li, last, tries = 0, 1, nil, 0
	local function finish(msg)
		busy = false
		if msg then Hydre:Print(msg) end
		if taken > 0 then Hydre:Print(L.REP_INBOX_DONE, taken) end
		R.MailUI:Refresh()
	end
	local function step()
		if me ~= run then return end -- relevé arrêté, ou remplacé par un plus récent
		if stop or not R.MailUI:IsOpen() then return finish() end
		local i = indices[li]
		if not i then return finish() end
		local lt = readLetter(i)
		local pick
		if lt and not lt.cod then
			for _, it in ipairs(lt.items) do
				if want[it.id] then
					pick = it
					break
				end
			end
		end
		if not pick then
			li, last, tries = li + 1, nil, 0
			return step()
		end
		-- la même pièce jointe toujours là après deux essais : le jeu la refuse
		local id = i .. ":" .. pick.a .. ":" .. pick.id
		if id == last then
			tries = tries + 1
			if tries >= 2 then return finish(L.REP_INBOX_FAILED) end
		else
			last, tries = id, 0
		end
		if freeSlots() == 0 then return finish(L.REP_INBOX_FULL) end
		Hydre.Mail:ByHydre(_G.TakeInboxItem, i, pick.a) -- journal des courriers : « par Hydre »
		taken = taken + pick.n
		Hydre:After(0.7, step)
	end
	step()
end

function IN:TakeAll(auto)
	local list = self:Letters()
	local indices = {}
	for _, lt in ipairs(list) do indices[#indices + 1] = lt.index end
	self:Take(indices, auto)
end

-- Boîte fermée, module coupé : le relevé s'arrête.
function IN:Stop()
	stop, busy = true, false
	run = run + 1
end

---------------------------------------------------------------------------
-- Contenu de l'onglet (box : cadre fourni par MailUI, sous la barre d'onglets)
---------------------------------------------------------------------------
local function row(i)
	local r = rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, box.list)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", 0, -4)
	r.name:SetWidth(W - 96)
	r.items = Widgets:Text(r, "small", "text2")
	r.items:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
	r.items:SetWidth(W - 96)
	r.items:SetWordWrap(true)
	r.other = Widgets:Text(r, "small", "text3")
	r.other:SetPoint("TOPLEFT", r.items, "BOTTOMLEFT", 0, -2)
	r.other:SetWidth(W - 96)
	r.btn = Widgets:Button(r, L.REP_INBOX_ROW_BTN, false, function(self)
		if self.index then IN:Take({ self.index }) end
	end)
	r.btn:SetHeight(24)
	r.btn:SetPoint("TOPRIGHT", 0, -6)
	r.btn:HookScript("OnEnter", function(self) Widgets:ShowTooltip(self, L.REP_INBOX_ROW_BTN, L.REP_INBOX_ROW_TIP) end)
	r.btn:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	r.sep = Widgets:Line(r, "line")
	r.sep:SetPoint("BOTTOMLEFT", 0, 0)
	r.sep:SetPoint("BOTTOMRIGHT", 0, 0)
	rows[i] = r
	return r
end

function IN:Build(frame)
	box = frame
	box.head = Widgets:Text(box, "text", "text")
	box.head:SetPoint("TOPLEFT", 14, -46)
	box.head:SetWidth(W - 80)
	box.count = Widgets:Text(box, "small", "text2")
	box.count:SetPoint("TOPRIGHT", -14, -47)
	local l1 = Widgets:Line(box, "line")
	l1:SetPoint("TOPLEFT", 14, -66)
	l1:SetPoint("TOPRIGHT", -14, -66)
	box.list = CreateFrame("Frame", nil, box)
	box.list:SetPoint("TOPLEFT", 14, -70)
	box.list:SetPoint("BOTTOMRIGHT", -14, 96)
	box.list:EnableMouseWheel(true)
	box.list:SetScript("OnMouseWheel", function(_, delta)
		box.offset = math.max(0, (box.offset or 0) - delta)
		R.MailUI:Refresh()
	end)
	box.offset = 0
	box.leftLabel = Widgets:Label(box.list, L.REP_INBOX_UNTOUCHED)
	box.leftText = Widgets:Text(box.list, "small", "text3")
	box.btn = Widgets:Button(box, L.REP_INBOX_BTN, true, function() IN:TakeAll(false) end)
	box.btn:SetHeight(28)
	box.btn:SetPoint("BOTTOMLEFT", 14, 50)
	box.btn:SetPoint("BOTTOMRIGHT", -14, 50)
	box.btn:HookScript("OnEnter", function(self)
		Widgets:ShowTooltip(self, L.REP_INBOX_BTN_TITLE, self.why or L.REP_INBOX_BTN_TIP)
	end)
	box.btn:HookScript("OnLeave", function(self) Widgets:HideTooltip(self) end)
	local al = Widgets:Text(box, "small", "text2", L.REP_INBOX_AUTO)
	al:SetPoint("BOTTOMLEFT", 14, 18)
	box.auto = Widgets:Switch(box, function(checked) module.db.autoTake = checked end)
	box.auto:SetPoint("BOTTOMRIGHT", -14, 14)
end

-- list, others : IN:Letters() (déjà lus par MailUI pour le chiffre de l'onglet).
function IN:Refresh(list, others)
	if not box then return end
	local F = Fetch:Get()
	box.head:SetText(L.REP_INBOX_FOR:format(F and F.what or "?"))
	box.count:SetText(L.REP_MAIL_LETTERS:format(#list))
	for _, r in ipairs(rows) do r:Hide() end
	local height = box.list:GetHeight() or 300
	box.offset = math.max(0, math.min(box.offset or 0, #list - 1))
	local y, shown = 0, 0
	for k = box.offset + 1, #list do
		local lt = list[k]
		local r = row(k - box.offset)
		local c = senderChar(lt.sender)
		r.name:SetText(c and Data:DisplayName(c) or lt.sender or "?")
		r.name:SetTextColor(T:RGB(c and c.class or "text"))
		local parts = {}
		for _, it in ipairs(lt.take) do parts[#parts + 1] = ("%s %d"):format(itemName(it.id), it.n) end
		r.items:SetText(table.concat(parts, " · "))
		r.other:SetText(lt.other > 0 and L.REP_INBOX_OTHER:format(lt.other) or "")
		r.other:SetShown(lt.other > 0)
		r.btn.index = lt.index
		r.btn:SetEnabled(not busy and not R.MailUI:Busy())
		r.btn:SetAlpha((busy or R.MailUI:Busy()) and 0.4 or 1)
		local h = 4 + r.name:GetStringHeight() + 3 + r.items:GetStringHeight() + 10
		if lt.other > 0 then h = h + 2 + r.other:GetStringHeight() end
		h = math.max(36, math.ceil(h))
		if y + h > height - 40 and shown > 0 then break end
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 0, -y)
		r:SetPoint("TOPRIGHT", 0, -y)
		r:SetHeight(h)
		r:Show()
		y, shown = y + h + 6, shown + 1
	end
	if others > 0 then
		box.leftLabel:ClearAllPoints()
		box.leftLabel:SetPoint("TOPLEFT", 0, -(y + 6))
		box.leftText:ClearAllPoints()
		box.leftText:SetPoint("TOPLEFT", 0, -(y + 24))
		box.leftText:SetText(L.REP_INBOX_UNTOUCHED_N:format(others))
		box.leftLabel:Show()
		box.leftText:Show()
	else
		box.leftLabel:Hide()
		box.leftText:Hide()
	end
	local why
	if #list == 0 then
		why = L.REP_INBOX_NONE
	elseif busy then
		why = L.REP_INBOX_BUSY
	elseif R.MailUI:Busy() then
		why = L.REP_MAIL_BUSY
	end
	box.btn.why = why
	box.btn.label:SetText(#list > 0 and L.REP_INBOX_BTN_N:format(#list) or L.REP_INBOX_BTN)
	box.btn:SetEnabled(not why)
	box.btn:SetAlpha(why and 0.4 or 1)
	box.auto:SetChecked(module.db.autoTake)
end
