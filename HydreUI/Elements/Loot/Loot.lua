-- HydreUI · Jets de butin (docs/maquette-ui-butin.png, validée le 11/12/2026, avec l'opacité du fond en plus ;
-- idée de CœurUI, projet du joueur). Une seule liste à la place des fenêtres de jet du jeu : une ligne par objet
-- (case carrée au liseré de sa qualité, niveau, « lié quand ramassé »), les choix à droite (Besoin, Cupidité,
-- Désenchanter, Passer ; ceux que le jeu refuse : grisés), une barre fine du temps restant ; après ton choix, combien
-- ont choisi quoi ; à la fin, le gagnant et son dé. Survol : qui a choisi quoi. Historique des derniers objets.
-- Le jeu tire les dés : nos boutons appellent RollOnLoot, comme ses fenêtres. Ses fenêtres (GroupLootFrame1..N)
-- restent en place, invisibles et sans souris, jamais modifiées autrement ; le jet « lié quand ramassé » garde sa
-- confirmation du jeu. Choix et dés : historique du butin du jeu (C_LootHistory, LOOT_HISTORY_UPDATE_DROP).
-- Couper l'élément demande un /reload (fenêtres du jeu rendues).
local UI = _G.HydreUI
local L = UI.L
local T = UI.Theme
local Widgets = UI.Widgets
local LL = UI.LootLogic

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local hooksecurefunc = _G.hooksecurefunc

local el
local function S() return el:Settings() end

local issecret = _G.issecretvalue or function() return false end
local function plain(v, kind)
	if v == nil or issecret(v) or type(v) ~= kind then return nil end
	return v
end

local DEFAULT_POS = { "TOP", 0, -200, "TOP" }
local HEAD_H, GAP, PAD, BTN = 26, 6, 6, 28
-- de gauche à droite ; pas de « Désenchanter » : ce choix n'existe pas sur WoW Forever (le jeu y montre une icône
-- de transmogrification)
local KINDS = { "need", "greed", "pass" }
local GLYPH = {
	need = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
	greed = "Interface\\Buttons\\UI-GroupLoot-Coin-Up",
	de = "Interface\\Buttons\\UI-GroupLoot-DE-Up",
	pass = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
}
local KIND_LABEL = { need = L.LT_NEED, greed = L.LT_GREED, de = L.LT_DE, pass = L.LT_PASS }

local built = false
local holder, head, tip, hist
local rows = {}     -- lignes montrées, dans l'ordre
local pool = {}     -- lignes libres
local stateKinds = {}
local testing = false

local function alpha() return (S().alpha or 90) / 100 end

local function paintBg(tex)
	local r, g, b = T:RGB("bg")
	tex:SetColorTexture(r, g, b, alpha())
end

local function qualityColor(q)
	return "q" .. (tonumber(q) or 1)
end

---------------------------------------------------------------------------
-- Fenêtres du jeu : invisibles et sans souris (jamais déplacées ni modifiées)
---------------------------------------------------------------------------
local muted = {}

local function noMouse(f, depth)
	if depth > 4 or not f or (f.IsForbidden and f:IsForbidden()) then return end
	if f.EnableMouse then pcall(f.EnableMouse, f, false) end
	for _, child in ipairs({ f:GetChildren() }) do noMouse(child, depth + 1) end
end

local function mute(f)
	if not f or (f.IsForbidden and f:IsForbidden()) then return end
	if not muted[f] then
		muted[f] = true
		hooksecurefunc(f, "SetAlpha", function(self, a) if a ~= 0 and el.on then self:SetAlpha(0) end end)
		f:HookScript("OnShow", function(self)
			if el.on then
				self:SetAlpha(0)
				noMouse(self, 0)
			end
		end)
	end
	f:SetAlpha(0)
	noMouse(f, 0)
end

local function muteGame()
	for i = 1, (_G.NUM_GROUP_LOOT_FRAMES or 4) do mute(_G["GroupLootFrame" .. i]) end
	-- fenêtres de jet rangées dans le conteneur du jeu (pas sa demande de jet bonus : sans n° de jet)
	local box = _G.GroupLootContainer
	if box and box.GetChildren and not (box.IsForbidden and box:IsForbidden()) then
		for _, child in ipairs({ box:GetChildren() }) do
			if rawget(child, "rollID") ~= nil then mute(child) end
		end
	end
end

---------------------------------------------------------------------------
-- Infobulle des jets : qui a choisi quoi, son dé ; le gagnant surligné d'or
---------------------------------------------------------------------------
local TIP_W, TIP_LINE = 300, 24

local function tipLine(i)
	local line = tip.lines[i]
	if line then return line end
	line = CreateFrame("Frame", nil, tip)
	line:SetHeight(TIP_LINE)
	line.win = line:CreateTexture(nil, "BACKGROUND")
	line.win:SetAllPoints()
	local g = T:Color("gold")
	line.win:SetColorTexture(g.r, g.g, g.b, 0.14)
	line.glyph = line:CreateTexture(nil, "ARTWORK")
	line.glyph:SetSize(16, 16)
	line.glyph:SetPoint("LEFT", 8, 0)
	line.name = Widgets:Text(line, "text", "text")
	line.name:SetPoint("LEFT", line.glyph, "RIGHT", 8, 0)
	line.roll = Widgets:Text(line, "text", "text2")
	line.roll:SetPoint("RIGHT", -10, 0)
	tip.lines[i] = line
	return line
end

local function showTip(row)
	local d = row.data
	if not (d and d.rollers and #d.rollers > 0) then return end
	if not tip then
		tip = CreateFrame("Frame", nil, UIParent)
		tip:SetFrameStrata("TOOLTIP")
		tip:SetWidth(TIP_W)
		tip.bg = tip:CreateTexture(nil, "BACKGROUND")
		tip.bg:SetAllPoints()
		tip.bg:SetColorTexture(T:RGB("bg"))
		Widgets:Border(tip, "label")
		tip.title = Widgets:Text(tip, "text", "text")
		tip.title:SetPoint("TOPLEFT", 12, -10)
		tip.title:SetPoint("RIGHT", -12, 0)
		tip.title:SetJustifyH("LEFT")
		tip.lines = {}
	end
	tip.title:SetText(d.name or "")
	tip.title:SetTextColor(T:RGB(qualityColor(d.quality)))
	local y = -34
	for i, r in ipairs(d.rollers) do
		local line = tipLine(i)
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", 4, y)
		line:SetPoint("TOPRIGHT", -4, y)
		line.win:SetShown(r.won and true or false)
		line.glyph:SetTexture(GLYPH[r.kind] or GLYPH.pass)
		line.glyph:SetShown(r.kind ~= "wait")
		line.glyph:SetDesaturated(r.kind == "pass")
		line.name:SetText(r.name or "?")
		line.name:SetTextColor(T:RGB(r.class or "text"))
		line.roll:SetText(r.roll and tostring(r.roll) or (r.kind == "wait" and "..." or "-"))
		line.roll:SetTextColor(T:RGB(r.won and "gold" or "text2"))
		line:Show()
		y = y - TIP_LINE
	end
	for i = #d.rollers + 1, #tip.lines do tip.lines[i]:Hide() end
	tip:SetHeight(-y + 8)
	tip:ClearAllPoints()
	local right = (row:GetRight() or 0) + TIP_W + 20 < UIParent:GetRight()
	if right then
		tip:SetPoint("TOPLEFT", row, "TOPRIGHT", 10, 0)
	else
		tip:SetPoint("TOPRIGHT", row, "TOPLEFT", -10, 0)
	end
	tip:Show()
end

local function hideTip()
	if tip then tip:Hide() end
end

---------------------------------------------------------------------------
-- Lignes
---------------------------------------------------------------------------
local layout, removeRow

local function itemTooltip(btn)
	local d = btn:GetParent().data
	if not d then return end
	_G.GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
	if d.rollID and not d.fake and _G.GameTooltip.SetLootRollItem then
		_G.GameTooltip:SetLootRollItem(d.rollID)
	elseif d.link then
		_G.GameTooltip:SetHyperlink(d.link)
	end
	_G.GameTooltip:Show()
end

local function choiceTooltip(btn)
	local d = btn:GetParent().data
	local text = d and d.reason and d.reason[btn.kind]
	Widgets:ShowTooltip(btn, KIND_LABEL[btn.kind], text)
end

local function roll(btn)
	local d = btn:GetParent().data
	if not d or d.fake or d.mine or not btn.allowed then return end
	pcall(_G.RollOnLoot, d.rollID, LL.TYPE_OF_KIND[btn.kind])
end

local function newRow()
	local f = CreateFrame("Frame", nil, holder)
	f:EnableMouse(true)
	f.bg = f:CreateTexture(nil, "BACKGROUND")
	f.bg:SetAllPoints()
	Widgets:Border(f, "line2")
	-- objet
	local icon = CreateFrame("Button", nil, f)
	icon:SetPoint("TOPLEFT", PAD, -PAD)
	icon.edge = icon:CreateTexture(nil, "BACKGROUND")
	icon.edge:SetAllPoints()
	icon.fill = icon:CreateTexture(nil, "BORDER")
	-- liseré d'un vrai pixel de l'écran (1 point arrondi à 0 selon l'échelle : liseré du haut perdu)
	local PU = _G.PixelUtil
	if PU and PU.SetPoint then
		PU.SetPoint(icon.fill, "TOPLEFT", icon, "TOPLEFT", 1, -1)
		PU.SetPoint(icon.fill, "BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
	else
		icon.fill:SetPoint("TOPLEFT", 1, -1)
		icon.fill:SetPoint("BOTTOMRIGHT", -1, 1)
	end
	icon.fill:SetColorTexture(T:RGB("tile"))
	icon.tex = icon:CreateTexture(nil, "ARTWORK")
	icon.tex:SetPoint("TOPLEFT", 2, -2)
	icon.tex:SetPoint("BOTTOMRIGHT", -2, 2)
	icon.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon.count = Widgets:Text(icon, "small", "white")
	icon.count:SetPoint("BOTTOMRIGHT", -3, 3)
	icon:SetScript("OnEnter", itemTooltip)
	icon:SetScript("OnLeave", function() _G.GameTooltip:Hide() end)
	icon:SetScript("OnClick", function(self)
		local d = self:GetParent().data
		if d and d.link and _G.HandleModifiedItemClick then _G.HandleModifiedItemClick(d.link) end
	end)
	f.icon = icon
	f.name = Widgets:Text(f, "text", "text")
	f.name:SetJustifyH("LEFT")
	f.name:SetWordWrap(false)
	f.sub = Widgets:Text(f, "small", "text3")
	f.sub:SetJustifyH("LEFT")
	f.sub:SetWordWrap(false)
	-- choix
	f.buttons = {}
	for _, kind in ipairs(KINDS) do
		local b = CreateFrame("Button", nil, f)
		b:SetSize(BTN, BTN)
		b.kind = kind
		local bg = b:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(T:RGB("tile"))
		Widgets:Border(b, "label")
		b.glyph = b:CreateTexture(nil, "ARTWORK")
		b.glyph:SetSize(BTN - 8, BTN - 8)
		b.glyph:SetPoint("CENTER")
		b.glyph:SetTexture(GLYPH[kind])
		b:SetScript("OnEnter", function(self)
			if self.allowed then self:SetBorderColor("text") end
			choiceTooltip(self)
		end)
		b:SetScript("OnLeave", function(self)
			self:SetBorderColor("label")
			Widgets:HideTooltip(self)
		end)
		b:SetScript("OnClick", roll)
		f.buttons[kind] = b
	end
	-- comptes (après ton choix)
	f.counts = {}
	for _, kind in ipairs(KINDS) do
		local g = f:CreateTexture(nil, "ARTWORK")
		g:SetSize(16, 16)
		g:SetTexture(GLYPH[kind])
		local n = Widgets:Text(f, "text", "text2")
		f.counts[kind] = { glyph = g, num = n }
	end
	-- résultat
	f.rGlyph = f:CreateTexture(nil, "ARTWORK")
	f.rGlyph:SetSize(16, 16)
	f.rWho = Widgets:Text(f, "text", "text")
	f.rWho:SetJustifyH("RIGHT")
	f.rWho:SetWordWrap(false)
	f.rRoll = Widgets:Text(f, "text", "gold")
	-- barre du temps
	f.track = f:CreateTexture(nil, "ARTWORK")
	f.track:SetColorTexture(T:RGB("label"))
	f.fill = f:CreateTexture(nil, "OVERLAY")
	f.fill:SetPoint("TOPLEFT", f.track, "TOPLEFT")
	f.fill:SetPoint("BOTTOMLEFT", f.track, "BOTTOMLEFT")
	f:SetScript("OnEnter", showTip)
	f:SetScript("OnLeave", hideTip)
	f:SetScript("OnUpdate", function(self, elapsed)
		self.wait = (self.wait or 0) - elapsed
		if self.wait > 0 then return end
		self.wait = 0.05
		local d = self.data
		if not d or d.done then return end
		local left
		if d.fake then
			left = d.fakeLeft
		elseif _G.GetLootRollTimeLeft then
			local ok, v = pcall(_G.GetLootRollTimeLeft, d.rollID)
			left = ok and plain(v, "number") or nil
		end
		if left and d.total and d.total > 0 then
			local frac = math.max(0, math.min(1, left / d.total))
			local w = self.track:GetWidth() or 0
			self.fill:SetWidth(math.max(0.01, w * frac))
			self.fill:SetColorTexture(T:RGB(LL.BarColor(frac)))
		end
	end)
	return f
end

-- Place des morceaux d'une ligne et ce qu'elle montre (choix, comptes ou résultat)
local function paintRow(f)
	local d = f.data
	local s = S().iconSize or 44
	local w = S().width or 540
	f:SetSize(w, s + PAD * 2 + 6)
	paintBg(f.bg)
	f.icon:SetSize(s, s)
	f.icon.edge:SetColorTexture(T:RGB(qualityColor(d.quality)))
	f.icon.tex:SetTexture(d.texture)
	f.icon.count:SetText((d.count and d.count > 1) and d.count or "")
	f.name:ClearAllPoints()
	f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 10, -4)
	f.name:SetText(d.name or "")
	f.name:SetTextColor(T:RGB(qualityColor(d.quality)))
	f.sub:ClearAllPoints()
	f.sub:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -4)
	local sub = d.ilvl and L.LT_ILVL:format(d.ilvl) or ""
	if d.bop then
		sub = sub .. (sub ~= "" and "  ·  " or "") .. L.LT_BOP
	elseif d.boe then
		sub = sub .. (sub ~= "" and "  ·  " or "") .. L.LT_BOE
	end
	f.sub:SetText(sub)
	local state = d.done and "won" or (d.mine and "wait" or "open")
	-- choix
	local x = -PAD
	for i = #KINDS, 1, -1 do
		local kind = KINDS[i]
		local b = f.buttons[kind]
		b:SetShown(state == "open")
		b:ClearAllPoints()
		b:SetPoint("TOPRIGHT", f, "TOPRIGHT", x, -(PAD + (s - BTN) / 2))
		b.allowed = d.can and d.can[kind] and true or false
		b.glyph:SetDesaturated(not b.allowed)
		b:SetAlpha(b.allowed and 1 or 0.35)
		x = x - BTN - 6
	end
	-- comptes
	local counts = LL.Counts(d.rollers)
	local reserve = PAD + #KINDS * (BTN + 6) -- place gardée à droite (choix, comptes ou résultat)
	x = -PAD - 4
	for i = #KINDS, 1, -1 do
		local kind = KINDS[i]
		local c = f.counts[kind]
		local show = state == "wait" and (kind ~= "de" or (d.can and d.can.de) or counts.de > 0)
		c.glyph:SetShown(show)
		c.num:SetShown(show)
		if show then
			c.num:ClearAllPoints()
			c.num:SetPoint("RIGHT", f, "TOPRIGHT", x, -(PAD + s / 2))
			c.num:SetText(counts[kind])
			c.num:SetTextColor(T:RGB(kind == d.mine and "white" or "text2"))
			c.glyph:ClearAllPoints()
			c.glyph:SetPoint("RIGHT", c.num, "LEFT", -5, 0)
			c.glyph:SetVertexColor(T:RGB(kind == d.mine and "accent" or "white"))
			c.glyph:SetDesaturated(kind ~= d.mine)
			reserve = -x + c.num:GetStringWidth() + 5 + c.glyph:GetWidth()
			x = -reserve - 12 -- compte suivant collé au précédent (petit écart)
		end
	end
	-- résultat
	local won = state == "won"
	f.rGlyph:SetShown(won and d.winner ~= nil)
	f.rWho:SetShown(won)
	f.rRoll:SetShown(won and d.winner ~= nil)
	if won then
		f.rRoll:ClearAllPoints()
		f.rRoll:SetPoint("RIGHT", f, "TOPRIGHT", -PAD - 6, -(PAD + s / 2))
		f.rWho:ClearAllPoints()
		if d.winner then
			f.rRoll:SetText(d.winner.roll or "")
			f.rWho:SetPoint("RIGHT", f.rRoll, "LEFT", -12, 0)
			f.rWho:SetText(d.winner.name or "?")
			f.rWho:SetTextColor(T:RGB(d.winner.class or "text"))
			f.rGlyph:ClearAllPoints()
			f.rGlyph:SetPoint("RIGHT", f.rWho, "LEFT", -6, 0)
			f.rGlyph:SetTexture(GLYPH[d.winner.kind] or GLYPH.need)
			reserve = PAD + 6 + f.rRoll:GetStringWidth() + 12 + f.rWho:GetStringWidth() + 6 + f.rGlyph:GetWidth()
		else
			f.rWho:SetPoint("RIGHT", f, "TOPRIGHT", -PAD - 6, -(PAD + s / 2))
			f.rWho:SetText(d.allPassed and L.LT_ALL_PASSED or L.LT_ENDED)
			f.rWho:SetTextColor(T:RGB("text3"))
			reserve = PAD + 6 + f.rWho:GetStringWidth()
		end
	end
	-- nom et ligne du dessous coupés avant ce qui est à droite (jamais dessous)
	f.name:SetPoint("RIGHT", f, "RIGHT", -(reserve + 10), 0)
	f.sub:SetPoint("RIGHT", f, "RIGHT", -(reserve + 10), 0)
	-- barre
	f.track:ClearAllPoints()
	f.track:SetPoint("BOTTOMLEFT", PAD, 4)
	f.track:SetPoint("BOTTOMRIGHT", -PAD, 4)
	f.track:SetHeight(3)
	if won then
		f.fill:SetWidth(math.max(0.01, w - PAD * 2))
		f.fill:SetColorTexture(T:RGB(d.winner and "gold" or "label"))
	end
end

layout = function()
	if not holder then return end
	local w = S().width or 540
	holder:SetWidth(w)
	head:SetWidth(w)
	paintBg(head.bg)
	head.title:SetText(T:SmallCaps(L.LT_HEAD:format(#rows)))
	head:SetShown(#rows > 0)
	if S().grow == "up" then
		-- vers le haut : l'en-tête reste à sa place, les jets s'empilent au-dessus (le premier tout contre)
		local y = 4
		for _, f in ipairs(rows) do
			paintRow(f)
			f:ClearAllPoints()
			f:SetPoint("BOTTOMLEFT", holder, "TOPLEFT", 0, y)
			f:Show()
			y = y + f:GetHeight() + GAP
		end
		holder:SetHeight(HEAD_H)
		return
	end
	local y = -(HEAD_H + 4)
	for _, f in ipairs(rows) do
		paintRow(f)
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, y)
		f:Show()
		y = y - f:GetHeight() - GAP
	end
	holder:SetHeight(-y)
end

local function addRow(data)
	local f = table.remove(pool) or newRow()
	f.data = data
	f.wait = 0
	rows[#rows + 1] = f
	layout()
	return f
end

removeRow = function(f)
	for i, r in ipairs(rows) do
		if r == f then
			table.remove(rows, i)
			break
		end
	end
	f:Hide()
	f.data = nil
	pool[#pool + 1] = f
	hideTip()
	layout()
end

local function rowOf(rollID)
	for _, f in ipairs(rows) do
		if f.data and f.data.rollID == rollID and not f.data.fake then return f end
	end
end

---------------------------------------------------------------------------
-- Historique des derniers objets (sauvegarde du compte)
---------------------------------------------------------------------------
local function histList()
	UI.db.lootHistory = UI.db.lootHistory or {}
	return UI.db.lootHistory
end

local HIST_W, HIST_ROW = 460, 46
local refreshHist

local function histRow(i)
	local r = hist.rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, hist)
	r:SetHeight(HIST_ROW)
	r.hover = r:CreateTexture(nil, "BACKGROUND")
	r.hover:SetAllPoints()
	r.hover:SetColorTexture(1, 1, 1, 0.04)
	r.hover:Hide()
	r.edge = r:CreateTexture(nil, "BORDER")
	r.edge:SetSize(34, 34)
	r.edge:SetPoint("LEFT", 10, 0)
	r.icon = r:CreateTexture(nil, "ARTWORK")
	r.icon:SetPoint("TOPLEFT", r.edge, "TOPLEFT", 2, -2)
	r.icon:SetPoint("BOTTOMRIGHT", r.edge, "BOTTOMRIGHT", -2, 2)
	r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	r.name = Widgets:Text(r, "text", "text")
	r.name:SetPoint("TOPLEFT", r.edge, "TOPRIGHT", 10, -1)
	r.name:SetPoint("RIGHT", -50, 0)
	r.name:SetJustifyH("LEFT")
	r.name:SetWordWrap(false)
	r.glyph = r:CreateTexture(nil, "ARTWORK")
	r.glyph:SetSize(13, 13)
	r.glyph:SetPoint("BOTTOMLEFT", r.edge, "BOTTOMRIGHT", 10, 1)
	r.who = Widgets:Text(r, "small", "text")
	r.who:SetPoint("LEFT", r.glyph, "RIGHT", 5, 0)
	r.roll = Widgets:Text(r, "text", "gold")
	r.roll:SetPoint("RIGHT", -14, 0)
	r:SetScript("OnEnter", function(self)
		self.hover:Show()
		if self.link then
			_G.GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			_G.GameTooltip:SetHyperlink(self.link)
			_G.GameTooltip:Show()
		end
	end)
	r:SetScript("OnLeave", function(self)
		self.hover:Hide()
		_G.GameTooltip:Hide()
	end)
	-- clic : l'objet en lien dans la discussion
	r:SetScript("OnClick", function(self)
		if not self.link then return end
		if not (_G.ChatEdit_InsertLink and _G.ChatEdit_InsertLink(self.link)) and _G.ChatFrame_OpenChat then
			_G.ChatFrame_OpenChat(self.link)
		end
	end)
	hist.rows[i] = r
	return r
end

refreshHist = function()
	if not (hist and hist:IsShown()) then return end
	paintBg(hist.bg)
	local list = histList()
	local zone = list[1] and list[1].zone
	hist.title:SetText(T:SmallCaps(zone and (L.LT_HISTORY .. " · " .. zone) or L.LT_HISTORY))
	local y = -46
	for i, e in ipairs(list) do
		local r = histRow(i)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", 4, y)
		r:SetPoint("TOPRIGHT", -4, y)
		r.link = e.link
		r.edge:SetColorTexture(T:RGB(qualityColor(e.quality)))
		r.icon:SetTexture(e.texture)
		r.name:SetText(e.name or "")
		r.name:SetTextColor(T:RGB(qualityColor(e.quality)))
		r.glyph:SetTexture(GLYPH[e.kind or "pass"])
		r.who:SetText(e.who or L.LT_ALL_PASSED)
		r.who:SetTextColor(T:RGB(e.class or "text3"))
		r.roll:SetText(e.roll or "")
		r:Show()
		y = y - HIST_ROW
	end
	for i = #list + 1, #hist.rows do hist.rows[i]:Hide() end
	hist.empty:SetShown(#list == 0)
	if #list == 0 then y = y - 30 end
	hist:SetHeight(-y + 8)
end

local function toggleHistory()
	if not hist then
		hist = CreateFrame("Frame", "HydreUILootHistory", UIParent)
		hist:SetFrameStrata("MEDIUM")
		hist:SetWidth(HIST_W)
		hist:SetClampedToScreen(true)
		hist:SetMovable(true)
		hist:EnableMouse(true)
		hist:RegisterForDrag("LeftButton")
		hist:SetScript("OnDragStart", hist.StartMoving)
		hist:SetScript("OnDragStop", function(self)
			self:StopMovingOrSizing()
			local point, _, rel, x, y = self:GetPoint()
			S().histPos = { point, x, y, rel }
		end)
		hist.bg = hist:CreateTexture(nil, "BACKGROUND")
		hist.bg:SetAllPoints()
		Widgets:Border(hist, "line2")
		hist.title = Widgets:Label(hist, "")
		hist.title:SetPoint("TOPLEFT", 14, -14)
		local close = Widgets:IconButton(hist, T.tex.close, 12, "accent")
		close.hoverColor = "white"
		close:SetPoint("TOPRIGHT", -6, -6)
		close:SetScript("OnClick", function() hist:Hide() end)
		local line = Widgets:Line(hist, "line2")
		line:SetPoint("TOPLEFT", 10, -36)
		line:SetPoint("TOPRIGHT", -10, -36)
		hist.empty = Widgets:Text(hist, "text", "text3", L.LT_HISTORY_EMPTY)
		hist.empty:SetPoint("TOPLEFT", 14, -52)
		hist.rows = {}
		table.insert(_G.UISpecialFrames, "HydreUILootHistory") -- Échap la ferme
		hist:Hide()
	end
	if hist:IsShown() then return hist:Hide() end
	hist:ClearAllPoints()
	local p = S().histPos
	if p then
		hist:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
	else
		hist:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
	end
	hist:Show()
	refreshHist()
end

local function remember(d)
	if d.fake or d.remembered then return end
	d.remembered = true
	local w = d.winner
	LL.Push(histList(), {
		link = d.link, name = d.name, quality = d.quality, texture = d.texture,
		who = w and w.name or (not d.allPassed and L.LT_ENDED or nil), class = w and w.class or nil,
		kind = w and w.kind or "pass",
		roll = w and w.roll and tostring(w.roll) or nil, zone = plain(_G.GetRealZoneText(), "string"),
		time = _G.time(),
	}, S().historyMax or 30)
	refreshHist()
	if S().announce and w and d.link then
		local text = L.LT_ANNOUNCE:format(d.link, w.name or "?", KIND_LABEL[w.kind] or "", w.roll or "")
		_G.DEFAULT_CHAT_FRAME:AddMessage(T:Wrap(L.LT_NAME, "accent") .. " : " .. text)
	end
end

---------------------------------------------------------------------------
-- Jets du jeu
---------------------------------------------------------------------------
local function itemLevel(link)
	local C_Item = _G.C_Item
	if not (link and C_Item) then return nil end
	local ok, raw = pcall(C_Item.GetDetailedItemLevelInfo, link)
	local lvl = ok and plain(raw, "number") or nil
	return lvl and lvl > 1 and lvl or nil
end

-- Lié quand équipé ? (bindType 2 de C_Item.GetItemInfo, 14e valeur rendue)
local function bindsOnEquip(link)
	local C_Item = _G.C_Item
	if not (link and C_Item and C_Item.GetItemInfo) then return false end
	local ok, bind = pcall(function() return select(14, C_Item.GetItemInfo(link)) end)
	return ok and plain(bind, "number") == 2
end

local function reason(code)
	code = plain(code, "number")
	if not code or code == 0 then return nil end
	return plain(_G["LOOT_ROLL_INELIGIBLE_REASON" .. code], "string")
end

local function onStart(rollID, rollTime)
	rollID = plain(rollID, "number")
	if not rollID or rowOf(rollID) then return end
	local ok, texture, name, count, quality, bop, canNeed, canGreed, canDE, rNeed, rGreed, rDE =
		pcall(_G.GetLootRollItemInfo, rollID)
	if not ok or not plain(name, "string") then return end
	local lok, rawLink = pcall(_G.GetLootRollItemLink, rollID)
	local link = lok and plain(rawLink, "string") or nil
	addRow({
		rollID = rollID, link = link, name = name, texture = texture, count = plain(count, "number"),
		quality = plain(quality, "number"), bop = bop and true or false, boe = not bop and bindsOnEquip(link),
		ilvl = itemLevel(link),
		can = { need = canNeed and true or false, greed = canGreed and true or false, de = canDE and true or false,
			pass = true },
		reason = { need = reason(rNeed), greed = reason(rGreed), de = reason(rDE) },
		total = plain(rollTime, "number"), rollers = {},
	})
	muteGame()
end

-- Ton choix (nos boutons, un autre addon ou la fenêtre du jeu) ; « lié quand ramassé » : à la confirmation
local function picked(rollID, rollType, confirmed)
	local f = rowOf(rollID)
	if not f or f.data.mine then return end
	local kind = LL.KIND_OF_TYPE[rollType]
	if not kind then return end
	if kind ~= "pass" and f.data.bop and not confirmed then return end
	f.data.mine = kind
	layout()
end

local function onCancel(rollID)
	local f = rowOf(plain(rollID, "number"))
	if not f then return end
	-- l'historique peut encore donner le gagnant ; sans lui, la ligne part après le délai
	if not f.data.done then
		f.data.cancelled = true
		f.data.doneAt = _G.GetTime()
		f.data.done = true
		layout()
	end
end

local function readDrop(f, drop)
	local d = f.data
	local list = {}
	if type(drop.rollInfos) == "table" then
		for _, info in ipairs(drop.rollInfos) do
			list[#list + 1] = {
				name = plain(info.playerName, "string") or "?",
				class = plain(info.playerClass, "string"),
				kind = stateKinds[plain(info.state, "number") or -1] or "wait",
				roll = plain(info.roll, "number"),
				won = plain(info.isWinner, "boolean") and true or false,
			}
		end
	end
	d.rollers = LL.Sort(list)
	local w = type(drop.winner) == "table" and drop.winner or nil
	if w then
		local name = plain(w.playerName, "string")
		for _, r in ipairs(list) do
			if r.name == name then
				r.won = true
				d.winner = r
			end
		end
		d.winner = d.winner or { name = name, class = plain(w.playerClass, "string"),
			kind = stateKinds[plain(w.state, "number") or -1], roll = plain(w.roll, "number") }
		LL.Sort(list)
	end
	d.allPassed = plain(drop.allPassed, "boolean") and true or false
	if (d.winner or d.allPassed) and not d.remembered then
		-- fini : le résultat reste le délai voulu, compté d'ici (même si le jeu a fermé le jet avant)
		d.done = true
		d.doneAt = _G.GetTime()
		remember(d)
	end
	layout()
end

local function onDrop(encounterID, lootListID)
	local H = _G.C_LootHistory
	encounterID, lootListID = plain(encounterID, "number"), plain(lootListID, "number")
	if not (H and H.GetSortedInfoForDrop and encounterID and lootListID) then return end
	local ok, drop = pcall(H.GetSortedInfoForDrop, encounterID, lootListID)
	if not ok or type(drop) ~= "table" then return end
	local key = encounterID .. ":" .. lootListID
	local target
	for _, f in ipairs(rows) do
		if f.data and f.data.dropKey == key then target = f end
	end
	if not target then
		local id = LL.ItemID(plain(drop.itemHyperlink, "string"))
		for _, f in ipairs(rows) do
			local d = f.data
			if d and not d.fake and not d.dropKey and id and LL.ItemID(d.link) == id then
				d.dropKey = key
				target = f
				break
			end
		end
	end
	if target then readDrop(target, drop) end
end

-- Lignes finies : parties après le délai (la souris dessus : elles restent)
local function sweep()
	if not built then return end
	local now, keep = _G.GetTime(), S().keep or 8
	for i = #rows, 1, -1 do
		local f = rows[i]
		local d = f.data
		if d and d.done and d.doneAt and not d.fake and now - d.doneAt >= keep and not f:IsMouseOver() then
			if d.cancelled and not d.remembered then remember(d) end
			removeRow(f)
		end
	end
end

---------------------------------------------------------------------------
-- Mode test : trois faux jets (ouvert, choisi, fini)
---------------------------------------------------------------------------
local function fakeRows(on)
	testing = on
	for i = #rows, 1, -1 do
		if rows[i].data.fake then removeRow(rows[i]) end
	end
	if not on then return end
	local tex = "Interface\\Icons\\INV_Misc_QuestionMark"
	addRow({ fake = true, name = L.LT_FAKE_1, quality = 3, ilvl = 24, bop = true, texture = tex, total = 60,
		fakeLeft = 43, can = { need = true, greed = true, de = false, pass = true }, reason = {}, rollers = {} })
	addRow({ fake = true, name = L.LT_FAKE_2, quality = 3, ilvl = 25, boe = true, texture = tex, total = 60,
		fakeLeft = 21, mine = "greed", can = { need = true, greed = true, pass = true }, reason = {},
		rollers = LL.Sort({ { name = "Brindille", class = "MAGE", kind = "need" },
			{ name = "Morne Plume", class = "WARRIOR", kind = "need" }, { name = _G.UnitName("player"),
			class = select(2, _G.UnitClass("player")), kind = "greed" }, { name = "Gros Sous", class = "HUNTER",
			kind = "pass" }, { name = "Arsène Lupink", class = "ROGUE", kind = "pass" } }) })
	local rollers = LL.Sort({ { name = "Brindille", class = "MAGE", kind = "need", roll = 87, won = true },
		{ name = "Prêt Asoigner", class = "PRIEST", kind = "need", roll = 41 },
		{ name = "Morne Plume", class = "WARRIOR", kind = "greed", roll = 93 },
		{ name = "Arsène Lupink", class = "ROGUE", kind = "pass" }, { name = "Gros Sous", class = "HUNTER", kind = "pass" } })
	addRow({ fake = true, name = L.LT_FAKE_3, quality = 2, ilvl = 22, texture = tex, done = true, rollers = rollers,
		winner = rollers[1], can = {}, reason = {} })
end

---------------------------------------------------------------------------
-- Construction, place, mode édition
---------------------------------------------------------------------------
local function place()
	if not holder then return end
	local p = S().pos or DEFAULT_POS
	holder:ClearAllPoints()
	holder:SetPoint(p[1], UIParent, p[4] or p[1], p[2], p[3])
end

local function build()
	if built then return end
	built = true
	stateKinds = LL.StateKinds(_G.Enum and _G.Enum.EncounterLootDropRollState)
	holder = CreateFrame("Frame", "HydreUILoot", UIParent)
	holder:SetFrameStrata("MEDIUM")
	holder:SetSize(S().width or 540, HEAD_H)
	head = CreateFrame("Frame", nil, holder)
	head:SetPoint("TOPLEFT")
	head:SetHeight(HEAD_H)
	head.bg = head:CreateTexture(nil, "BACKGROUND")
	head.bg:SetAllPoints()
	Widgets:Border(head, "line2")
	head.title = Widgets:Label(head, "")
	head.title:SetPoint("LEFT", 12, 0)
	local open = CreateFrame("Button", nil, head)
	open.text = Widgets:Text(open, "small", "accent", L.LT_HISTORY_OPEN)
	open.text:SetPoint("RIGHT")
	open:SetSize(open.text:GetStringWidth() + 4, HEAD_H)
	open:SetPoint("RIGHT", -10, 0)
	open:SetScript("OnEnter", function(self) self.text:SetTextColor(T:RGB("white")) end)
	open:SetScript("OnLeave", function(self) self.text:SetTextColor(T:RGB("accent")) end)
	open:SetScript("OnClick", toggleHistory)
	place()
	layout()
	if type(_G.RollOnLoot) == "function" then
		hooksecurefunc("RollOnLoot", function(rollID, rollType) if el.on then picked(rollID, rollType, false) end end)
	end
	if type(_G.ConfirmLootRoll) == "function" then
		hooksecurefunc("ConfirmLootRoll", function(rollID, rollType) if el.on then picked(rollID, rollType, true) end end)
	end
	_G.C_Timer.NewTicker(0.25, sweep)
	muteGame()
	-- jets déjà ouverts (un /reload pendant un jet)
	if _G.GetActiveLootRollIDs then
		local ok, ids = pcall(_G.GetActiveLootRollIDs)
		if ok and type(ids) == "table" then
			for _, id in ipairs(ids) do
				local tok, left = pcall(_G.GetLootRollTimeLeft, id)
				onStart(id, tok and left or nil)
			end
		end
	end
end

local function registerEdit()
	local E = UI.Edit
	if not E then return end
	E:Register({
		key = "loot.list", name = L.LT_NAME, owner = L.LT_NAME, point = "TOP",
		get = function() return holder end,
		hidden = L.LT_HIDDEN,
		getPos = function()
			local p = S().pos or DEFAULT_POS
			return p[1], p[2], p[3], p[4] or p[1]
		end,
		setPos = function(point, x, y)
			S().pos = point and { point, x, y, "CENTER" } or nil
			place()
		end,
		resize = { label = L.LT_WIDTH, minW = 300, maxW = 800,
			get = function() return S().width or 540, holder and holder:GetHeight() or HEAD_H end,
			apply = function(w)
				S().width = math.floor(w + 0.5)
				layout()
			end },
		settings = function() UI.Window:Open("el:butin") end,
	})
	E:OnTest("loot.list", function(on) if built then fakeRows(on) end end)
end

---------------------------------------------------------------------------
-- Réglages
---------------------------------------------------------------------------
local COL_W, COL_GAP, ROW_H, GAP_ROWS, SLIDER_W = 350, 40, 44, 22, 120

local function buildPage(frame)
	local c = {}
	-- rangé sous « Habillage » : l'élément s'allume en tête de sa page
	local top = Widgets:Rows(frame, COL_W * 2 + COL_GAP, ROW_H, GAP_ROWS)
	c.on = Widgets:Switch(frame, function(v)
		if UI.Elements:Set("butin", v) then UI:Print(L.RELOAD_NEEDED) end
	end)
	top:Row(L.UF_SHOW, el.desc, c.on)
	local body = CreateFrame("Frame", nil, frame)
	body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -(ROW_H + GAP_ROWS))
	body:SetSize(COL_W * 2 + COL_GAP, 10)
	local rows1 = Widgets:Rows(body, COL_W, ROW_H, GAP_ROWS)
	local right = CreateFrame("Frame", nil, body)
	right:SetPoint("TOPLEFT", body, "TOPLEFT", COL_W + COL_GAP, 0)
	right:SetSize(COL_W, 10)
	local rows2 = Widgets:Rows(right, COL_W, ROW_H, GAP_ROWS)
	local function apply()
		if built then layout() end
		refreshHist()
	end
	local function slider(key, min, max, step, fmt)
		c[key] = Widgets:Slider(frame, { min = min, max = max, step = step, width = SLIDER_W, value = S()[key],
			format = fmt, onChange = function(v)
				S()[key] = v
				apply()
			end })
		return c[key]
	end
	rows1:Section(L.LT_SEC_LIST)
	rows1:Row(L.LT_WIDTH, nil, slider("width", 300, 800, 10))
	rows1:Row(L.LT_ICON, nil, slider("iconSize", 28, 64, 2))
	rows1:Row(L.LT_KEEP, L.LT_KEEP_DESC, slider("keep", 0, 30, 1, function(v) return ("%d s"):format(v) end))
	rows1:Row(L.LT_ALPHA, nil, slider("alpha", 30, 100, 5, function(v) return ("%d %%"):format(v) end))
	c.grow = Widgets:Choice(frame, { { "down", L.LT_GROW_DOWN }, { "up", L.LT_GROW_UP } }, function(v)
		S().grow = v
		apply()
	end)
	rows1:Row(L.LT_GROW, L.LT_GROW_DESC, c.grow)
	rows2:Section(L.LT_SEC_HISTORY)
	rows2:Row(L.LT_HISTORY_MAX, nil, slider("historyMax", 10, 100, 5))
	c.announce = Widgets:Switch(frame, function(v) S().announce = v end)
	rows2:Row(L.LT_ANNOUNCE_ROW, L.LT_ANNOUNCE_DESC, c.announce)
	c.open = Widgets:Button(frame, L.LT_HISTORY_OPEN_BTN, false, function() if built then toggleHistory() end end)
	rows2:Row(L.LT_HISTORY, nil, c.open)
	frame.controls = c
end

local function showPage(frame)
	local c = frame.controls
	c.on:SetChecked(UI.Elements:IsWanted("butin"))
	for _, key in ipairs({ "width", "iconSize", "keep", "alpha", "historyMax" }) do c[key]:SetValue(S()[key]) end
	c.announce:SetChecked(S().announce and true or false)
	c.grow:SetValue(S().grow)
end

---------------------------------------------------------------------------
-- Déclaration
---------------------------------------------------------------------------
el = UI.Elements:Register({
	key = "butin",
	name = L.LT_NAME,
	desc = L.LT_DESC,
	order = 48,
	parent = "habillage", -- rangé sous « Habillage » (0.48.0)
	default = false,
	reload = true, -- fenêtres de jet du jeu rendues après un /reload
	settings = { width = 540, iconSize = 44, keep = 8, alpha = 90, historyMax = 30, announce = false,
		grow = "down" }, -- sens d'empilement : down (sous l'en-tête) ou up (au-dessus)
		-- et pos = { point, x, y, relPoint }, histPos
	page = { build = buildPage, onShow = showPage },
	Enable = function()
		build()
		holder:Show()
		UI:On("START_LOOT_ROLL", el, onStart)
		UI:On("CANCEL_LOOT_ROLL", el, onCancel)
		pcall(UI.On, UI, "CANCEL_ALL_LOOT_ROLLS", el, function()
			for _, f in ipairs(rows) do
				if f.data and not f.data.fake then onCancel(f.data.rollID) end
			end
		end)
		if _G.C_LootHistory then pcall(UI.On, UI, "LOOT_HISTORY_UPDATE_DROP", el, onDrop) end
		registerEdit()
	end,
	Disable = function()
		UI:OffAll(el)
		if holder then holder:Hide() end
		if hist then hist:Hide() end
		if UI.Edit then
			UI.Edit:OffTest("loot.list")
			UI.Edit:Unregister("loot.list")
		end
	end,
})
