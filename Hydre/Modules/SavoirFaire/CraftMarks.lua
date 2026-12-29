-- Hydre, module Savoir-faire (Métiers) : petit marteau sur les objets des sacs (et de la banque, 0.7.180) qui servent
-- à l'artisanat du compte,
-- et une ligne dans l'infobulle des objets (docs/maquette-sacs-artisanat.png, A, validée le 29/12/2026 ; 0.7.180).
-- Les fenêtres de sacs (jeu, NaowhForever, EllesmereUI) ne sont jamais modifiées : chaque marteau est un cadre
-- d'Hydre posé par-dessus la case, l'objet lu dans le jeu (C_Container) d'après le sac et la case du bouton.
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme
local Data = Hydre.Data
local Widgets = Hydre.Widgets

local CreateFrame = _G.CreateFrame

local P = Hydre.SavoirFaire
local UI = {}
P.CraftMarks = UI

local MARK = 0.46      -- taille du marteau, en part de la largeur de la case (comme la maquette)
local MARK_MIN, MARK_MAX = 14, 26
local EVERY = 0.25     -- secondes entre deux relevés complets des cases, sacs ouverts (le reste : chaque image)
local DEPTH = 7        -- profondeur de recherche des cases dans la fenêtre des sacs

local module, holder
local marks, used = {}, 0
local seenBags, seenBank -- fenêtres du dernier relevé
local dirty -- un sac a changé : relevé à la prochaine image
-- Couche juste au-dessus de celle de la case : dans la même, EllesmereUI recouvre le marteau (relevé /hydre marteau,
-- 0.7.180) ; jamais au-dessus des infobulles.
local ABOVE = { BACKGROUND = "LOW", LOW = "MEDIUM", MEDIUM = "HIGH", HIGH = "DIALOG", DIALOG = "FULLSCREEN",
	FULLSCREEN = "FULLSCREEN_DIALOG" }

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function safe(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return nil end
	return v
end

function UI:SetModule(m)
	module = m
end

local function on()
	return module and module.running and module.db.craftMark ~= false
end

-- Persos qui se servent de l'objet : { { prof, n, key, c, mine } } ou nil.
function UI:Users(id)
	local uses = Hydre:ReagentProfessions(id)
	if not uses then return nil end
	local list = P.Recipes:CraftUsers(uses, Hydre.db.chars, Data:Key(), module.db.craftMine)
	return #list > 0 and list or nil
end

---------------------------------------------------------------------------
-- Cases des sacs
---------------------------------------------------------------------------
-- Sac et case d'un bouton de sac (modèle du jeu, repris par NaowhForever et EllesmereUI) ; nil sinon.
local function slotOf(btn)
	local okB, bag = call(btn.GetBagID, btn)
	local okS, slot = call(btn.GetID, btn)
	bag, slot = okB and safe(bag), okS and safe(slot)
	if type(bag) ~= "number" or type(slot) ~= "number" or slot < 1 then
		local okN, name = call(btn.GetName, btn) -- NaowhForever : « NaowhForeverBagsSlot<sac>_<case> »
		local b, s = (okN and type(name) == "string" and name or ""):match("^NaowhForeverBagsSlot(%-?%d+)_(%d+)$")
		bag, slot = tonumber(b), tonumber(s)
	end
	if type(bag) == "number" and type(slot) == "number" and slot >= 1 then return bag, slot end
end

-- Boutons des cases affichés dans la fenêtre des sacs.
local function collect(f, out, depth)
	if depth > DEPTH then return end
	local ok, kids = pcall(function() return { f:GetChildren() } end)
	for _, ch in ipairs(ok and kids or {}) do
		local okV, shown = pcall(function() return not (ch.IsForbidden and ch:IsForbidden()) and ch:IsVisible() end)
		if okV and shown then
			if type(ch.GetBagID) == "function" or (ch.GetName and (ch:GetName() or ""):find("^NaowhForeverBagsSlot")) then
				out[#out + 1] = ch
			else
				collect(ch, out, depth + 1)
			end
		end
	end
end

-- Fenêtre de banque affichée : Baganator, NaowhForever, EllesmereUI, HydreUI, puis celle du jeu (même ordre que les
-- panneaux de Rangement ; NaowhForever et HydreUI gardent celle du jeu ouverte en coulisses).
local function bankFrame()
	local bg = Widgets:BaganatorFrame("Bank")
	if bg then return bg end
	local nw = Widgets:NaowhFrame("Bank")
	if nw and nw:IsShown() then return nw end
	for _, name in ipairs({ "EUI_BankFrame", "HydreUIBank", "BankFrame" }) do
		local f = _G[name]
		if f and f.IsShown and f:IsShown() then return f end
	end
end

local function mark(i)
	local m = marks[i]
	if m then return m end
	m = CreateFrame("Frame", nil, holder)
	m:EnableMouse(false)
	m.bg = m:CreateTexture(nil, "ARTWORK")
	m.bg:SetTexture(T.tex.dot)
	m.bg:SetAllPoints()
	m.bg:SetVertexColor(0.055, 0.05, 0.04, 0.92)
	m.icon = m:CreateTexture(nil, "OVERLAY")
	m.icon:SetTexture(T.tex.gavel)
	m.icon:SetPoint("CENTER")
	marks[i] = m
	return m
end

local function hideFrom(n)
	for i = n + 1, used do marks[i]:Hide() end
	used = n
end

-- Le bouton est-il dans cette fenêtre ? (pas de IsDescendantOf sur Forever : on remonte les parents)
local function within(f, win)
	for _ = 1, 20 do
		if not f then return false end
		if f == win then return true end
		local ok, p = pcall(f.GetParent, f)
		f = ok and p or nil
	end
	return false
end

-- Case hors de la fenêtre (défilée hors de vue) : son marteau ne déborde pas.
local function inside(btn, win)
	local okB, x, y = pcall(btn.GetCenter, btn)
	if not (okB and x) or not win then return okB and x ~= nil end
	local okL, l, b, w, h = pcall(win.GetRect, win)
	if not (okL and l) then return true end
	local sb, sw = btn:GetEffectiveScale(), win:GetEffectiveScale()
	x, y, l, b, w, h = x * sb, y * sb, l * sw, b * sw, w * sw, h * sw
	return x >= l and x <= l + w and y >= b and y <= b + h
end

function UI:Refresh()
	if not holder then return end
	local bags = on() and P.BagFrame and P.BagFrame() or nil
	local bank = on() and bankFrame() or nil
	seenBags, seenBank = bags, bank
	if not (bags or bank) then
		holder:Hide()
		return hideFrom(0)
	end
	holder:Show()
	local buttons = {}
	if bags then collect(bags, buttons, 1) end
	if bank and bank ~= bags then collect(bank, buttons, 1) end
	local C = _G.C_Container
	local n = 0
	for _, btn in ipairs(buttons) do
		local bag, slot = slotOf(btn)
		local okI, info = call(C and C.GetContainerItemInfo, bag, slot)
		local id = okI and type(info) == "table" and safe(info.itemID) or nil
		local users = type(id) == "number" and self:Users(id)
		if users then
			n = n + 1
			local m = mark(n)
			m.btn, m.win = btn, (bank and within(btn, bank)) and bank or bags
			local okW, w = pcall(btn.GetWidth, btn)
			local size = math.max(MARK_MIN, math.min(MARK_MAX, math.floor((okW and w or 37) * MARK + 0.5)))
			if m.size ~= size then
				m.size = size
				m:SetSize(size, size)
				m.icon:SetSize(size * 0.74, size * 0.74)
			end
			m:ClearAllPoints()
			m:SetPoint("CENTER", btn, "BOTTOMLEFT", size * 0.55, size * 0.55)
			m:SetFrameStrata(ABOVE[btn:GetFrameStrata()] or "FULLSCREEN_DIALOG")
			m:SetFrameLevel(btn:GetFrameLevel() + 8)
			m.icon:SetVertexColor(T:RGB(users[1].c.class or "gold"))
			m:SetShown(inside(btn, m.win))
		end
	end
	hideFrom(n)
end

-- Chaque image, une vérification légère : marteaux cachés avec leur case ou leur fenêtre, relevé tout de suite
-- quand une fenêtre de sacs s'ouvre ou se ferme, ou qu'un sac change ; relevé complet de fond toutes les EVERY s.
local function tick(elapsed)
	if not on() and used == 0 then return end
	holder.t = holder.t + elapsed
	local bags = on() and P.BagFrame and P.BagFrame() or nil
	local bank = on() and bankFrame() or nil
	if dirty or holder.t >= EVERY or bags ~= seenBags or bank ~= seenBank then
		dirty, holder.t = false, 0
		return UI:Refresh()
	end
	for i = 1, used do
		local m = marks[i]
		m:SetShown(m.btn:IsVisible() and inside(m.btn, m.win))
	end
end

-- Relevé tant que les sacs sont ouverts (tri, objets déplacés, fenêtre redessinée par son addon).
function UI:Start()
	if not holder then
		holder = CreateFrame("Frame", nil, _G.UIParent)
		holder:SetAllPoints()
		holder:EnableMouse(false)
		holder.t = 0
		local ticker = CreateFrame("Frame", nil, _G.UIParent)
		ticker:SetScript("OnUpdate", function(_, elapsed) tick(elapsed) end)
		for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE" }) do
			pcall(ticker.RegisterEvent, ticker, ev)
		end
		ticker:SetScript("OnEvent", function() dirty = true end)
	end
	self:Refresh()
end

function UI:Stop()
	if holder then
		holder:Hide()
		hideFrom(0)
	end
end

-- Relevé /hydre marteau (0.7.180) : fenêtre trouvée, cases relevées, objets lus, marteaux posés ; gardé dans
-- HydreDB.probe.marteau.
function UI:Probe()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.marteau = lines
	local function out(s)
		lines[#lines + 1] = s
		Hydre:Print(s)
	end
	local function nm(f)
		if not f then return "aucune" end
		local ok, n = call(f.GetName, f)
		return (ok and n) or tostring(f)
	end
	out(("module %s · marteau %s · source des composants %s"):format(tostring(module and module.running),
		tostring(module and module.db.craftMark), tostring(Hydre:HasReagentSource())))
	local bags = P.BagFrame and P.BagFrame() or nil
	local bank = bankFrame()
	out(("sacs : %s · banque : %s"):format(nm(bags), nm(bank)))
	local buttons = {}
	if bags then collect(bags, buttons, 1) end
	if bank and bank ~= bags then collect(bank, buttons, 1) end
	out(("cases relevées : %d"):format(#buttons))
	local C = _G.C_Container
	local withItem, withUse = 0, 0
	for i, btn in ipairs(buttons) do
		local bag, slot = slotOf(btn)
		local okI, info = call(C and C.GetContainerItemInfo, bag, slot)
		local id = okI and type(info) == "table" and safe(info.itemID) or nil
		local uses = type(id) == "number" and Hydre:ReagentProfessions(id)
		local users = type(id) == "number" and self:Users(id)
		if id then withItem = withItem + 1 end
		if users then withUse = withUse + 1 end
		if i <= 6 or (uses and withUse <= 3) then
			local profs = {}
			for p in pairs(uses or {}) do profs[#profs + 1] = p end
			out(("  %s · sac %s case %s · objet %s · métiers %s · persos %d"):format(nm(btn), tostring(bag),
				tostring(slot), tostring(id), #profs > 0 and table.concat(profs, ", ") or "-", users and #users or 0))
		end
	end
	out(("objets : %d · qui servent : %d · marteaux affichés : %d · calque %s"):format(withItem, withUse, used,
		tostring(holder and holder:IsShown())))
	local m = marks[1]
	if m and used > 0 then
		local okP, _, rel = pcall(m.GetPoint, m, 1)
		out(("  1er marteau : montré %s · visible %s · strate %s niveau %s · ancré à %s"):format(tostring(m:IsShown()),
			tostring(m:IsVisible()), tostring(m:GetFrameStrata()), tostring(m:GetFrameLevel()), okP and nm(rel) or "?"))
		local function at(f)
			local ok, x, y = pcall(f.GetCenter, f)
			local okW, w = pcall(f.GetWidth, f)
			return ok and x and ("%.0f,%.0f l%.0f e%.2f a%.2f"):format(x * f:GetEffectiveScale(), y * f:GetEffectiveScale(),
				okW and w or 0, f:GetEffectiveScale(), f:GetEffectiveAlpha()) or "?"
		end
		out(("  marteau %s · case %s · calque %s"):format(at(m), okP and rel and at(rel) or "?", at(holder)))
		out(("  case : strate %s niveau %s · textures %s / %s"):format(okP and rel and tostring(rel:GetFrameStrata()) or "?",
			okP and rel and tostring(rel:GetFrameLevel()) or "?", tostring(m.bg:GetTexture()), tostring(m.icon:GetTexture())))
	end
	-- Sans cases trouvées : enfants de la fenêtre des sacs, deux niveaux
	if bags and #buttons == 0 then
		local function walk(f, depth, pad)
			if depth > 3 or #lines > 60 then return end
			for _, ch in ipairs({ f:GetChildren() }) do
				out(("%s%s · %s · montré %s · GetBagID %s"):format(pad, nm(ch), tostring(ch.GetObjectType and
					ch:GetObjectType()), tostring(ch:IsShown()), tostring(type(ch.GetBagID) == "function")))
				walk(ch, depth + 1, pad .. "  ")
			end
		end
		walk(bags, 1, "  ")
	end
end

---------------------------------------------------------------------------
-- Infobulle : « Sert à l'artisanat du compte », un métier par ligne, puis le total sur le compte
---------------------------------------------------------------------------
function UI:AddTooltip(tip, id)
	if not on() or not (tip and tip.AddLine) then return end
	local users = self:Users(id)
	if not users then return end
	local icon = ("|T%s:14:14:0:0:32:32:0:32:0:32:%d:%d:%d|t"):format(T.tex.gavel,
		math.floor(T:Color("gold").r * 255), math.floor(T:Color("gold").g * 255), math.floor(T:Color("gold").b * 255))
	tip:AddLine(" ")
	tip:AddLine(icon .. " " .. T:Wrap(L.SF_CM_TIP_HEAD, "text"))
	for _, u in ipairs(users) do
		local right = L.SF_CM_TIP_RECIPES:format(u.n)
		if u.mine then right = L.SF_CM_TIP_YOU .. " · " .. right end
		tip:AddDoubleLine("    " .. T:Wrap(u.prof, "text") .. "  " .. T:Wrap(Data:DisplayName(u.c), u.c.class or "text"),
			T:Wrap(right, "text3"))
	end
	local bags, bank, total = 0, 0, 0
	for _, c in pairs(Hydre.db.chars) do
		local n, by = Hydre.Inventory:Count(c, id)
		total = total + n
		bags, bank = bags + (by.bags or 0), bank + (by.bank or 0)
	end
	if total > 0 then
		tip:AddLine("    " .. T:Wrap(L.SF_CM_TIP_TOTAL:format(total, bags, bank), "text3"))
	end
	tip:Show()
end
