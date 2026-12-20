-- Hydre : outils du mode développeur (/hydre dev).
-- /hydre apercu : petite fenêtre qui montre le thème (polices, textures, couleurs, icône de classe).
local Hydre = _G.Hydre
local L = Hydre.L
local T = Hydre.Theme

local CreateFrame = _G.CreateFrame
local UIParent = _G.UIParent
local UnitClass = _G.UnitClass
local UISpecialFrames = _G.UISpecialFrames

local Dev = {}
Hydre.Dev = Dev

local CLASS_SHEET = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"

local function text(parent, role, color, str)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	T:Apply(fs, role, color)
	fs:SetText(str)
	return fs
end

-- Icône de classe habillée : lueur, coins arrondis, désaturation légère, voile pastel, liseré.
local function classIcon(parent, size, classFile, setTexture)
	local c = T:Color(classFile)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)

	local glow = f:CreateTexture(nil, "BACKGROUND")
	glow:SetTexture(T.tex.glow)
	glow:SetPoint("CENTER")
	glow:SetSize(size * 2.2, size * 2.2)
	glow:SetVertexColor(c.r, c.g, c.b, 0.35)

	local mask = f:CreateMaskTexture()
	mask:SetTexture(T.tex.roundMask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints()

	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints()
	setTexture(icon)
	icon:AddMaskTexture(mask)
	if icon.SetDesaturation then icon:SetDesaturation(0.3) end

	local veil = f:CreateTexture(nil, "ARTWORK", nil, 1)
	veil:SetAllPoints()
	veil:SetColorTexture(c.r, c.g, c.b, 0.12)
	veil:AddMaskTexture(mask)

	local border = f:CreateTexture(nil, "OVERLAY")
	border:SetAllPoints()
	border:SetTexture(T.tex.roundBorder)
	border:SetVertexColor(c.r, c.g, c.b)
	return f
end

local function coinDot(parent, anchor, color)
	local d = parent:CreateTexture(nil, "OVERLAY")
	d:SetTexture(T.tex.coin)
	d:SetSize(9, 9)
	d:SetPoint("LEFT", anchor, "RIGHT", 5, 0)
	d:SetVertexColor(T:RGB(color))
	return d
end

local function build()
	local f = CreateFrame("Frame", "HydreDevPreview", UIParent)
	f:SetSize(600, 430)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:EnableMouse(true)
	f:SetMovable(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:SetClampedToScreen(true)
	UISpecialFrames[#UISpecialFrames + 1] = "HydreDevPreview" -- Échap ferme

	local edge = f:CreateTexture(nil, "BACKGROUND", nil, -1)
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(T:RGB("line2"))
	local bg = f:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(T:RGB("bg"))

	local title = text(f, "label", "text2", T:SmallCaps(L.PREVIEW_TITLE))
	title:SetPoint("TOPLEFT", 20, -18)

	local close = CreateFrame("Button", nil, f)
	local closeText = text(close, "small", "text2", L.PREVIEW_CLOSE)
	closeText:SetPoint("CENTER")
	close:SetSize(closeText:GetStringWidth() + 12, 20)
	close:SetPoint("TOPRIGHT", -14, -12)
	close:SetScript("OnClick", function() f:Hide() end)
	close:SetScript("OnEnter", function() closeText:SetTextColor(T:RGB("text")) end)
	close:SetScript("OnLeave", function() closeText:SetTextColor(T:RGB("text2")) end)

	-- Logos à leur taille réelle
	local logos = {
		{ T.tex.logo128, 96 }, { T.tex.logo64, 64 }, { T.tex.logo32, 32 }, { T.tex.necks, 24 },
	}
	local x = 20
	for _, l in ipairs(logos) do
		local t = f:CreateTexture(nil, "ARTWORK")
		t:SetTexture(l[1])
		t:SetSize(l[2], l[2])
		t:SetPoint("TOPLEFT", x, -44)
		x = x + l[2] + 18
	end
	local brand = text(f, "menu", "text", T:SmallCaps("Hydre"))
	brand:SetPoint("LEFT", f, "TOPLEFT", x + 4, -44 - 16)

	-- Icône de classe du perso : A = fichier ClassIcon du jeu, B = planche des classes
	local _, classFile = UnitClass("player")
	classFile = classFile or "WARRIOR"
	local iconA = classIcon(f, 44, classFile, function(tex)
		tex:SetTexture("Interface\\Icons\\ClassIcon_" .. classFile)
	end)
	iconA:SetPoint("TOPLEFT", 30, -168)
	local capA = text(f, "small", "text2", L.PREVIEW_ICON_A)
	capA:SetPoint("TOP", iconA, "BOTTOM", 0, -10)

	local iconB = classIcon(f, 44, classFile, function(tex)
		tex:SetTexture(CLASS_SHEET)
		local tc = _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[classFile]
		if tc then
			local inset = 0.012 -- rogne le bord de la case pour éviter les filets voisins
			tex:SetTexCoord(tc[1] + inset, tc[2] - inset, tc[3] + inset, tc[4] - inset)
		end
	end)
	iconB:SetPoint("LEFT", iconA, "RIGHT", 110, 0)
	local capB = text(f, "small", "text2", L.PREVIEW_ICON_B)
	capB:SetPoint("TOP", iconB, "BOTTOM", 0, -10)

	-- Textes : un exemple par rôle
	local col = 330
	local enjeu = text(f, "label", "text2", T:SmallCaps(L.PREVIEW_INGAME))
	enjeu:SetPoint("TOPLEFT", col, -160)
	local name = text(f, "name", classFile, L.PREVIEW_NAME)
	name:SetPoint("TOPLEFT", enjeu, "BOTTOMLEFT", 0, -6)
	local sub = text(f, "small", "text2", L.PREVIEW_SECONDARY)
	sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)

	local treasure = text(f, "label", "text2", T:SmallCaps(L.PREVIEW_LABEL))
	treasure:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, -18)
	local big = text(f, "big", "text", "1 284")
	big:SetPoint("TOPLEFT", treasure, "BOTTOMLEFT", 0, -6)
	coinDot(f, big, "gold")
	local gain = text(f, "small", "gain", "+22")
	gain:SetPoint("TOPLEFT", big, "BOTTOMLEFT", 0, -4)

	local sample = text(f, "text", "text", L.PREVIEW_SAMPLE)
	sample:SetPoint("TOPLEFT", 20, -290)
	local strong = text(f, "strong", "text", L.PREVIEW_STRONG)
	strong:SetPoint("TOPLEFT", sample, "BOTTOMLEFT", 0, -8)

	-- Pièces
	local coins = text(f, "text", "text", "12")
	coins:SetPoint("TOPLEFT", strong, "BOTTOMLEFT", 0, -10)
	local d1 = coinDot(f, coins, "gold")
	local s = text(f, "text", "text", "34")
	s:SetPoint("LEFT", d1, "RIGHT", 8, 0)
	local d2 = coinDot(f, s, "silver")
	local c = text(f, "text", "text", "56")
	c:SetPoint("LEFT", d2, "RIGHT", 8, 0)
	coinDot(f, c, "copper")

	-- Palette et couleurs de classe
	local order = { "accent", "gold", "silver", "copper", "gain", "daily", "text", "text2", "text3", "label" }
	local px = 20
	for _, key in ipairs(order) do
		local sw = f:CreateTexture(nil, "ARTWORK")
		sw:SetTexture(T.tex.dot)
		sw:SetSize(12, 12)
		sw:SetPoint("BOTTOMLEFT", px, 46)
		sw:SetVertexColor(T:RGB(key))
		px = px + 20
	end
	local classes = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
	local prev
	for _, cls in ipairs(classes) do
		local localized = (_G.LOCALIZED_CLASS_NAMES_MALE and _G.LOCALIZED_CLASS_NAMES_MALE[cls]) or cls
		local fs = text(f, "small", cls, localized)
		if prev then
			fs:SetPoint("LEFT", prev, "RIGHT", 12, 0)
		else
			fs:SetPoint("BOTTOMLEFT", 20, 20)
		end
		prev = fs
	end

	if not T.fontOK then
		local warn = text(f, "small", "gold", L.FONT_MISSING)
		warn:SetPoint("TOPRIGHT", -20, -40)
	end
	return f
end

function Dev:TogglePreview()
	if not self.preview then
		self.preview = build()
		return
	end
	self.preview:SetShown(not self.preview:IsShown())
end

---------------------------------------------------------------------------
-- Commandes d'essai pour le module Progression (étape 3) : ce que Forever renvoie pour les talents et le maître de classe.
-- /hydre talents : arbre(s), nœuds, rangs, points libres. /hydre maitre : sorts proposés par le maître ouvert.
-- Résultat dans le chat et dans HydreDB.probe. À retirer quand Progression lira ces données lui-même.
---------------------------------------------------------------------------
local function show(v)
	if _G.issecretvalue and _G.issecretvalue(v) then return "<secret>" end
	if type(v) == "table" then return "{table}" end
	return tostring(v)
end

local function call(fn, ...)
	if type(fn) ~= "function" then return false end
	return pcall(fn, ...)
end

local function out(list, line)
	list[#list + 1] = line
	Hydre:Print(line)
end

local function nodeName(TR, cfg, n)
	local entry = n.activeEntry and n.activeEntry.entryID or (n.entryIDs and n.entryIDs[1])
	local okE, e = call(TR.GetEntryInfo, cfg, entry)
	if not (okE and e and e.definitionID) then return "?" end
	local okF, d = call(TR.GetDefinitionInfo, e.definitionID)
	if not (okF and d) then return "?" end
	local name = d.overrideName
	if (not name or name == "") and d.spellID then
		local S = _G.C_Spell
		local okS, sn = call(S and S.GetSpellName, d.spellID)
		name = okS and sn or ("sort " .. show(d.spellID))
	end
	return show(name)
end

local function probeTree(lines, TR, cfg, tree)
	local okC, cur = call(TR.GetTreeCurrencyInfo, cfg, tree, false)
	if okC and cur then
		for _, c in ipairs(cur) do
			out(lines, ("arbre %s : monnaie %s, quantité %s, dépensé %s"):format(show(tree), show(c.traitCurrencyID),
				show(c.quantity), show(c.spent)))
		end
	end
	local okN, nodes = call(TR.GetTreeNodes, tree)
	nodes = okN and nodes or {}
	local list = {}
	for _, node in ipairs(nodes) do
		local okD, n = call(TR.GetNodeInfo, cfg, node)
		if okD and n and n.isVisible ~= false then
			local edges = {}
			for _, ed in ipairs(n.visibleEdges or {}) do edges[#edges + 1] = show(ed.targetNode) end
			list[#list + 1] = {
				x = tonumber(show(n.posX)) or 0,
				y = tonumber(show(n.posY)) or 0,
				text = ("[%s,%s] n%s %s %s/%s%s%s"):format(show(n.posX), show(n.posY), show(node), nodeName(TR, cfg, n),
					show(n.activeRank), show(n.maxRanks),
					n.subTreeID and (" sous-arbre " .. show(n.subTreeID)) or "",
					#edges > 0 and (" > " .. table.concat(edges, ",")) or ""),
			}
		end
	end
	table.sort(list, function(a, b)
		if a.y ~= b.y then return a.y < b.y end
		return a.x < b.x
	end)
	out(lines, ("arbre %s : %d noeuds, %d visibles"):format(show(tree), #nodes, #list))
	for _, item in ipairs(list) do out(lines, item.text) end
end

function Dev:ProbeTalents()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.talents = lines
	Hydre:Print(L.PROBE_TALENTS)
	local CT, TR = _G.C_ClassTalents, _G.C_Traits
	local ok, cfg = call(CT and CT.GetActiveConfigID)
	out(lines, "C_ClassTalents.GetActiveConfigID : " .. show(ok and cfg))
	if ok and cfg and TR then
		local okI, info = call(TR.GetConfigInfo, cfg)
		local trees = okI and info and info.treeIDs or {}
		local ids = {}
		for i, id in ipairs(trees) do ids[i] = show(id) end
		out(lines, ("treeIDs : %d (%s)"):format(#trees, table.concat(ids, ", ")))
		for _, tree in ipairs(trees) do probeTree(lines, TR, cfg, tree) end
	end
	-- ancien système (secours)
	local okT, tabs = call(_G.GetNumTalentTabs)
	out(lines, "GetNumTalentTabs : " .. show(okT and tabs))
	if okT and type(tabs) == "number" and tabs > 0 then
		local okA, a, b, c, d = call(_G.GetTalentTabInfo, 1)
		out(lines, ("GetTalentTabInfo(1) : %s, %s, %s, %s"):format(show(okA and a), show(b), show(c), show(d)))
		local okG, n1, n2, n3, n4, n5, n6 = call(_G.GetTalentInfo, 1, 1)
		out(lines, ("GetTalentInfo(1,1) : %s, %s, %s, %s, %s, %s"):format(show(okG and n1), show(n2), show(n3),
			show(n4), show(n5), show(n6)))
	end
	local okU, free = call(_G.UnitCharacterPoints, "player")
	out(lines, "UnitCharacterPoints : " .. show(okU and free))
	local okP, unspent = call(_G.GetUnspentTalentPoints)
	out(lines, "GetUnspentTalentPoints : " .. show(okP and unspent))
	Hydre:Print(L.PROBE_SAVED)
end

function Dev:ProbeTrainer()
	local okN, n = call(_G.GetNumTrainerServices)
	if not (okN and type(n) == "number" and n > 0) then
		Hydre:Print(L.PROBE_NO_TRAINER)
		return
	end
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.trainer = lines
	Hydre:Print(L.PROBE_TRAINER)
	local okS, skill = call(_G.IsTradeskillTrainer)
	out(lines, ("services : %d, métier : %s"):format(n, show(okS and skill)))
	for _, f in ipairs({ "available", "unavailable", "used" }) do
		local okF, v = call(_G.GetTrainerServiceTypeFilter, f)
		out(lines, ("filtre %s : %s"):format(f, show(okF and v)))
	end
	for i = 1, n do
		local ok, a, b, c, d, e = call(_G.GetTrainerServiceInfo, i)
		local okC, cost, cost2 = call(_G.GetTrainerServiceCost, i)
		local okL, lvl = call(_G.GetTrainerServiceLevelReq, i)
		local okK, sk, skr = call(_G.GetTrainerServiceSkillReq, i)
		out(lines, ("%d : %s | %s | %s | %s | %s · prix %s %s · niv. %s · compétence %s %s"):format(i,
			show(ok and a), show(b), show(c), show(d), show(e), show(okC and cost), show(cost2), show(okL and lvl),
			show(okK and sk), show(skr)))
	end
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre arbres : le jeu donne-t-il les arbres des autres classes ? Parcourt les numéros d'arbre 1 à 3000 et liste
-- ceux qui ont des nœuds (nombre de nœuds, nom des deux premiers talents s'il les donne).
function Dev:ProbeTrees()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.trees = lines
	Hydre:Print(L.PROBE_TREES)
	local CT, TR = _G.C_ClassTalents, _G.C_Traits
	local ok, cfg = call(CT and CT.GetActiveConfigID)
	cfg = ok and cfg or nil
	out(lines, "config active : " .. show(cfg))
	if not (TR and TR.GetTreeNodes) then
		out(lines, "C_Traits.GetTreeNodes absent")
		return
	end
	local found = 0
	for tree = 1, 3000 do
		local okN, nodes = call(TR.GetTreeNodes, tree)
		if okN and type(nodes) == "table" and #nodes > 0 then
			found = found + 1
			local names = {}
			for i = 1, math.min(2, #nodes) do
				local okD, n = call(TR.GetNodeInfo, cfg, nodes[i])
				if okD and n then
					names[#names + 1] = ("%s [%s,%s] max %s"):format(nodeName(TR, cfg, n), show(n.posX), show(n.posY),
						show(n.maxRanks))
				else
					names[#names + 1] = "n" .. show(nodes[i]) .. " (illisible)"
				end
			end
			out(lines, ("arbre %d : %d nœuds · %s"):format(tree, #nodes, table.concat(names, " · ")))
		end
	end
	out(lines, ("%d arbre(s) trouvé(s)"):format(found))
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre grimoire : le grimoire donne-t-il les sorts pas encore appris (avec le niveau) ? Système récent
-- (C_SpellBook) puis ancien (GetSpellBookItemInfo « FUTURESPELL »). Liste les sorts futurs et compte les appris.
function Dev:ProbeSpellbook()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.spellbook = lines
	Hydre:Print(L.PROBE_SPELLBOOK)
	local SB, S = _G.C_SpellBook, _G.C_Spell
	local bank = _G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Player or 0
	local types = {}
	for k, v in pairs(_G.Enum and _G.Enum.SpellBookItemType or {}) do types[v] = k end
	local okL, nLines = call(SB and SB.GetNumSpellBookSkillLines)
	out(lines, "C_SpellBook.GetNumSpellBookSkillLines : " .. show(okL and nLines))
	if okL and type(nLines) == "number" then
		for i = 1, nLines do
			local okI, info = call(SB.GetSpellBookSkillLineInfo, i)
			if okI and type(info) == "table" then
				local offset, count = info.itemIndexOffset or 0, info.numSpellBookItems or 0
				local known, future = 0, 0
				out(lines, ("ligne %d : %s, %s objets"):format(i, show(info.name), show(count)))
				for idx = offset + 1, offset + count do
					local okB, item = call(SB.GetSpellBookItemInfo, idx, bank)
					if okB and type(item) == "table" then
						local kind = types[item.itemType] or show(item.itemType)
						if kind == "FutureSpell" then
							future = future + 1
							local okV, lvl = call(SB.GetSpellBookItemLevelLearned, idx, bank)
							if not (okV and lvl) and S and item.spellID then okV, lvl = call(S.GetSpellLevelLearned, item.spellID) end
							out(lines, ("  futur : %s (sort %s) niv. %s"):format(show(item.name), show(item.spellID),
								show(okV and lvl)))
						else
							known = known + 1
						end
					end
				end
				out(lines, ("  » %d connu(s), %d futur(s)"):format(known, future))
			end
		end
	end
	-- ancien système
	local okT, tabs = call(_G.GetNumSpellTabs)
	out(lines, "GetNumSpellTabs : " .. show(okT and tabs))
	if okT and type(tabs) == "number" then
		local future = 0
		for t = 1, tabs do
			local okA, name, _, offset, count = call(_G.GetSpellTabInfo, t)
			if okA and type(offset) == "number" and type(count) == "number" then
				for idx = offset + 1, offset + count do
					local okB, kind, id = call(_G.GetSpellBookItemInfo, idx, "spell")
					if okB and kind == "FUTURESPELL" then
						future = future + 1
						if future <= 5 then
							local okN, sname = call(_G.GetSpellBookItemName, idx, "spell")
							out(lines, ("  ancien, futur : %s (sort %s)"):format(show(okN and sname), show(id)))
						end
					end
				end
				out(lines, ("onglet %d : %s, %d objets"):format(t, show(name), count))
			end
		end
		out(lines, ("ancien système : %d sort(s) futur(s)"):format(future))
	end
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre marchand : ce que le jeu donne sur les objets d'un marchand ouvert (maître des démons : grimoires) :
-- nom, prix, numéro, niveau requis, utilisable, et les premières lignes de l'infobulle (démon concerné ?).
function Dev:ProbeMerchant()
	local MF = _G.C_MerchantFrame
	local okN, n = call(_G.GetMerchantNumItems)
	if not (okN and type(n) == "number" and n > 0) then
		Hydre:Print(L.PROBE_NO_MERCHANT)
		return
	end
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.merchant = lines
	Hydre:Print(L.PROBE_MERCHANT)
	out(lines, ("objets : %d · C_MerchantFrame.GetItemInfo : %s"):format(n, show(MF and MF.GetItemInfo ~= nil)))
	local TI = _G.C_TooltipInfo
	for i = 1, math.min(n, 12) do
		local info
		if MF and MF.GetItemInfo then
			local ok, v = call(MF.GetItemInfo, i)
			info = ok and type(v) == "table" and v or nil
		end
		local okI, id = call(_G.GetMerchantItemID, i)
		local okL, link = call(_G.GetMerchantItemLink, i)
		local minLevel
		local CI = _G.C_Item
		if okI and id and CI and CI.GetItemInfo then
			local ok, _, _, _, _, ml = call(CI.GetItemInfo, id)
			minLevel = ok and ml or nil
		end
		out(lines, ("%d : %s · prix %s · objet %s · niv. %s · utilisable %s · lien %s"):format(i,
			show(info and info.name), show(info and info.price), show(okI and id), show(minLevel),
			show(info and info.isUsable), show(okL and link ~= nil)))
		if TI and TI.GetMerchantItem then
			local okT, data = call(TI.GetMerchantItem, i)
			if okT and type(data) == "table" and type(data.lines) == "table" then
				local texts = {}
				for k = 2, math.min(#data.lines, 6) do texts[#texts + 1] = show(data.lines[k].leftText) end
				out(lines, "   infobulle : " .. table.concat(texts, " | "))
			end
		end
	end
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre barres : sur les barres d'action, quel rang de chaque sort est posé, et le jeu connaît-il un rang plus haut ?
-- (Forever met-il à jour les barres tout seul quand on apprend un rang supérieur ?)
function Dev:ProbeBars()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.bars = lines
	Hydre:Print(L.PROBE_BARS)
	local S = _G.C_Spell
	local function rankOf(id)
		local ok, sub = call(S and S.GetSpellSubtext, id)
		return ok and show(sub) or "?"
	end
	local spells, old = 0, 0
	for slot = 1, 120 do
		local ok, kind, id = call(_G.GetActionInfo, slot)
		if ok and kind == "spell" and id then
			spells = spells + 1
			local okN, name = call(S and S.GetSpellName, id)
			name = okN and name or nil
			local best
			if name and S and S.GetSpellInfo then
				local okB, info = call(S.GetSpellInfo, name)
				best = okB and type(info) == "table" and info.spellID or nil
			end
			local differs = best and best ~= id
			if differs then old = old + 1 end
			if differs or spells <= 6 then
				out(lines, ("case %d : %s (sort %s, %s) · meilleur connu : sort %s, %s%s"):format(slot, show(name), show(id),
					rankOf(id), show(best), best and rankOf(best) or "?", differs and " · ANCIEN RANG" or ""))
			end
		end
	end
	out(lines, ("%d sort(s) sur les barres, %d à un rang plus bas que le meilleur connu"):format(spells, old))
	out(lines, ("PickupSpell : %s · PlaceAction : %s · C_Spell.PickupSpell : %s"):format(show(_G.PickupSpell ~= nil),
		show(_G.PlaceAction ~= nil), show(S and S.PickupSpell ~= nil)))
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre dressage : fenêtre « Dressage des bêtes » ouverte (chasseur) : techniques que le chasseur peut enseigner,
-- rang, coût en points d'apprentissage, niveau requis ; points du familier ; loyauté. Fonctions de la version
-- classique du jeu (« Craft »), essayées une à une.
function Dev:ProbeBeastTraining()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.beast = lines
	Hydre:Print(L.PROBE_BEAST)
	local okT, total, spent = call(_G.GetPetTrainingPoints)
	out(lines, ("GetPetTrainingPoints : %s, %s"):format(show(okT and total), show(spent)))
	local okY, loyalty = call(_G.GetPetLoyalty)
	out(lines, "GetPetLoyalty : " .. show(okY and loyalty))
	local okE, pex, pexMax = call(_G.GetPetExperience)
	out(lines, ("GetPetExperience : %s / %s"):format(show(okE and pex), show(pexMax)))
	local okF, fam = call(_G.UnitCreatureFamily, "pet")
	local okL, plvl = call(_G.UnitLevel, "pet")
	out(lines, ("familier : %s, niveau %s"):format(show(okF and fam), show(okL and plvl)))
	local CT, PI = _G.C_Trainer, _G.C_PetInfo
	local okTy, ty = call(CT and CT.GetTrainerType)
	out(lines, "C_Trainer.GetTrainerType : " .. show(okTy and ty))
	local okP, p1, p2, p3 = call(PI and PI.GetPetTrainingPoints)
	out(lines, ("C_PetInfo.GetPetTrainingPoints : %s, %s, %s"):format(show(okP and p1), show(p2), show(p3)))
	local okLy, l1, l2, l3 = call(PI and PI.GetPetLoyalty)
	out(lines, ("C_PetInfo.GetPetLoyalty : %s, %s, %s"):format(show(okLy and l1), show(l2), show(l3)))
	local okH, h1, h2 = call(PI and PI.GetPetHappiness)
	out(lines, ("C_PetInfo.GetPetHappiness : %s, %s"):format(show(okH and h1), show(h2)))
	local label = _G.ClassTrainerFrameTrainingPointsLabel
	out(lines, "ClassTrainerFrameTrainingPointsLabel : " .. show(label and label:IsShown() and label.GetText and label:GetText()))
	local okS, ns = call(_G.GetNumTrainerServices)
	out(lines, "GetNumTrainerServices : " .. show(okS and ns))
	if okS and type(ns) == "number" then
		for i = 1, math.min(ns, 20) do
			local ok, a, b, c, d, e = call(_G.GetTrainerServiceInfo, i)
			local okC, cost, cost2, cost3 = call(_G.GetTrainerServiceCost, i)
			local okL, lvl = call(_G.GetTrainerServiceLevelReq, i)
			out(lines, ("%d : %s | %s | %s | %s | %s · coût %s %s %s · niv. %s"):format(i, show(ok and a), show(b),
				show(c), show(d), show(e), show(okC and cost), show(cost2), show(cost3), show(okL and lvl)))
		end
	end
	-- liste de la fenêtre du jeu (0.7.52) : ses enfants, et pour chaque ligne visible, ses données et ses textes
	local tf = _G.ClassTrainerFrame
	if tf then
		local okS2, sel = call(_G.GetTrainerSelectionIndex)
		out(lines, "GetTrainerSelectionIndex : " .. show(okS2 and sel))
		for k, v in pairs(tf) do
			if type(v) == "table" and type(k) == "string" and v.GetObjectType then
				local okT2, t = call(v.GetObjectType, v)
				out(lines, ("ClassTrainerFrame.%s : %s"):format(k, show(okT2 and t)))
			end
		end
		local box = tf.ScrollBox
		if not box then
			for _, c in ipairs({ tf:GetChildren() }) do
				if c.GetFrames or c.ScrollTarget then box = c end
			end
		end
		out(lines, "liste : " .. (box and "trouvée" or "introuvable"))
		local frames = {}
		if box then
			local okF, list = call(box.GetFrames, box)
			if okF and type(list) == "table" then
				frames = list
			elseif box.ScrollTarget then
				frames = { box.ScrollTarget:GetChildren() }
			end
		end
		for i, f in ipairs(frames) do
			if i > 12 then break end
			local okV, vis = call(f.IsVisible, f)
			local okI, id = call(f.GetID, f)
			local okD, d = call(f.GetElementData, f)
			local data = show(okD and d)
			if okD and type(d) == "table" then
				local parts = {}
				for k, v in pairs(d) do parts[#parts + 1] = tostring(k) .. "=" .. show(v) end
				table.sort(parts)
				data = "{" .. table.concat(parts, ", ") .. "}"
			end
			local texts = {}
			local function scan(fr)
				for _, r in ipairs({ fr:GetRegions() }) do
					if r.GetText then
						local okX, t = call(r.GetText, r)
						if okX and t and t ~= "" then texts[#texts + 1] = show(t) end
					end
				end
			end
			pcall(scan, f)
			for _, c in ipairs({ f:GetChildren() }) do pcall(scan, c) end
			local keys = {}
			for k, v in pairs(f) do
				if type(k) == "string" and type(v) ~= "function" and type(v) ~= "userdata" then
					keys[#keys + 1] = k .. "=" .. show(v)
				end
			end
			table.sort(keys)
			out(lines, ("ligne %d : visible %s · ID %s · données %s · textes %s · champs %s"):format(i,
				show(okV and vis), show(okI and id), data, table.concat(texts, " | "), table.concat(keys, ", ")))
		end
	end
	local okC, name = call(_G.GetCraftName)
	out(lines, "GetCraftName : " .. show(okC and name))
	local okN, n = call(_G.GetNumCrafts)
	out(lines, "GetNumCrafts : " .. show(okN and n))
	if okN and type(n) == "number" then
		for i = 1, math.min(n, 40) do
			local ok, a, b, c, d, e, f, g = call(_G.GetCraftInfo, i)
			out(lines, ("%d : %s | %s | %s | %s | %s | %s | %s"):format(i, show(ok and a), show(b), show(c), show(d),
				show(e), show(f), show(g)))
		end
	end
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre familier : grimoire du familier invoqué (sorts, rangs) et régime alimentaire, tels que le jeu les donne.
function Dev:ProbePet()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.pet = lines
	Hydre:Print(L.PROBE_PET)
	local SB, S, PI = _G.C_SpellBook, _G.C_Spell, _G.C_PetInfo
	local bank = _G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Pet
	out(lines, "Enum.SpellBookSpellBank.Pet : " .. show(bank))
	local okH, n, token = call(SB and SB.HasPetSpells)
	out(lines, ("C_SpellBook.HasPetSpells : %s, %s"):format(show(okH and n), show(token)))
	local okO, n2 = call(_G.HasPetSpells)
	out(lines, "HasPetSpells : " .. show(okO and n2))
	local count = (okH and type(n) == "number" and n) or (okO and type(n2) == "number" and n2) or 12
	for i = 1, math.min(count, 16) do
		local okI, info = call(SB and SB.GetSpellBookItemInfo, i, bank)
		if okI and type(info) == "table" then
			local okR, sub = call(S and S.GetSpellSubtext, info.spellID)
			out(lines, ("%d : %s · sort %s · %s · type %s"):format(i, show(info.name), show(info.spellID),
				show(okR and sub), show(info.itemType)))
		else
			out(lines, ("%d : %s"):format(i, show(okI and info)))
		end
	end
	local okF, a, b, c = call(PI and PI.GetPetFoodTypes)
	out(lines, ("C_PetInfo.GetPetFoodTypes : %s, %s, %s"):format(show(okF and (type(a) == "table" and
		table.concat(a, "/") or a)), show(b), show(c)))
	local okT, t1, t2 = call(PI and PI.GetPetTrainingPoints)
	out(lines, ("C_PetInfo.GetPetTrainingPoints : %s, %s"):format(show(okT and t1), show(t2)))
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre metier : fenêtre d'un métier ouverte, ce que le jeu donne (système récent C_TradeSkillUI, sinon ancien) :
-- nombre de recettes, nom, appris ou non, difficulté (couleur), niveau requis, objet fabriqué, composants.
function Dev:ProbeTradeSkill()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.tradeskill = lines
	Hydre:Print(L.PROBE_TRADESKILL)
	local TS = _G.C_TradeSkillUI
	out(lines, "C_TradeSkillUI : " .. show(TS ~= nil))
	if TS then
		local okL, linked = call(TS.IsTradeSkillLinked)
		out(lines, "IsTradeSkillLinked : " .. show(okL and linked))
		local okP, info = call(TS.GetBaseProfessionInfo)
		if okP and type(info) == "table" then
			out(lines, ("GetBaseProfessionInfo : %s, niveau %s / %s"):format(show(info.professionName), show(info.skillLevel),
				show(info.maxSkillLevel)))
		end
		local okI, ids = call(TS.GetAllRecipeIDs)
		out(lines, "GetAllRecipeIDs : " .. show(okI and type(ids) == "table" and #ids))
		if okI and type(ids) == "table" then
			for i = 1, math.min(#ids, 8) do
				local okR, r = call(TS.GetRecipeInfo, ids[i])
				if okR and type(r) == "table" then
					local okS, sch = call(TS.GetRecipeSchematic, ids[i], false)
					local reag = {}
					if okS and type(sch) == "table" then
						for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
							local it = slot.reagents and slot.reagents[1]
							reag[#reag + 1] = show(it and it.itemID) .. "x" .. show(slot.quantityRequired)
						end
					end
					out(lines, ("%d : %s · appris %s · difficulté %s · niv. %s · objet %s · %s"):format(ids[i], show(r.name),
						show(r.learned), show(r.relativeDifficulty), show(r.minSkillLevel or r.skillLineAbilityID),
						show(okS and sch and sch.outputItemID), table.concat(reag, ", ")))
				end
			end
		end
	end
	-- toutes les informations d'une recette apprise (niveau requis, points de compétence ?) : noms des champs et valeurs
	if TS and TS.GetAllRecipeIDs then
		local okI, ids = call(TS.GetAllRecipeIDs)
		for _, id in ipairs(okI and ids or {}) do
			local okR, r = call(TS.GetRecipeInfo, id)
			if okR and type(r) == "table" and r.learned then
				local keys = {}
				for k, v in pairs(r) do
					if type(v) ~= "table" and type(v) ~= "function" then keys[#keys + 1] = k .. "=" .. show(v) end
				end
				table.sort(keys)
				out(lines, "recette apprise " .. show(id) .. " : " .. table.concat(keys, " · "))
				break
			end
		end
	end
	local okN, n = call(_G.GetNumTradeSkills)
	out(lines, "GetNumTradeSkills (ancien) : " .. show(okN and n))
	if okN and type(n) == "number" then
		for i = 1, math.min(n, 8) do
			local ok, name, kind, avail = call(_G.GetTradeSkillInfo, i)
			local okLk, link = call(_G.GetTradeSkillItemLink, i)
			local okNr, nr = call(_G.GetTradeSkillNumReagents, i)
			out(lines, ("%d : %s | %s | %s · lien %s · composants %s"):format(i, show(ok and name), show(kind), show(avail),
				show(okLk and link ~= nil), show(okNr and nr)))
		end
	end
	local okT, tname, trank, tmax = call(_G.GetTradeSkillLine)
	out(lines, ("GetTradeSkillLine : %s, %s / %s"):format(show(okT and tname), show(trank), show(tmax)))
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre fabriquer : fenêtre de métier ouverte. CraftRecipe appelé par un addon est bloqué (0.4.23, « action
-- bloquée ») ; essai 2 : bouton protégé du jeu (SecureActionButtonTemplate) qui lance une macro
-- « /run C_TradeSkillUI.CraftRecipe(n°, 1) » : c'est le jeu qui l'exécute, comme le /reload d'Hydre. Un seul
-- exemplaire de la première recette faisable ; les évènements reçus pendant 15 secondes sont notés.
local craftBox
function Dev:ProbeCraft()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.craft = lines
	Hydre:Print(L.PROBE_CRAFT)
	if _G.InCombatLockdown and _G.InCombatLockdown() then
		out(lines, "en combat : réessayez après le combat")
		return
	end
	local TS = _G.C_TradeSkillUI
	local okI, ids = call(TS and TS.GetAllRecipeIDs)
	local pick, n = nil, 0
	for _, id in ipairs(okI and type(ids) == "table" and ids or {}) do
		local okR, r = call(TS.GetRecipeInfo, id)
		if okR and type(r) == "table" and r.learned then
			local okC, c1 = call(TS.GetCraftableCount, id)
			if okC and type(c1) == "number" and c1 > 0 then
				n = n + 1
				if n <= 5 then out(lines, ("faisable : %s (%s) · possible %s"):format(show(r.name), show(id), show(c1))) end
				pick = pick or { id = id, name = r.name }
			end
		end
	end
	if not pick then
		out(lines, "aucune recette faisable avec les composants dans les sacs : prenez-en, puis recommencez")
		return
	end
	if not craftBox then
		craftBox = CreateFrame("Frame", "HydreProbeCraft", UIParent)
		craftBox:SetSize(340, 56)
		craftBox:SetPoint("TOP", UIParent, "TOP", 0, -160)
		craftBox:SetFrameStrata("DIALOG")
		local bg = craftBox:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(T:RGB("bg"))
		Hydre.Widgets:Border(craftBox, "line2")
		craftBox.label = Hydre.Widgets:Text(craftBox, "text", "accent")
		craftBox.label:SetPoint("CENTER")
		-- bouton protégé (invisible) posé sur tout le cadre : un clic lance la macro
		local b = CreateFrame("Button", "HydreProbeCraftButton", craftBox, "SecureActionButtonTemplate")
		b:SetAllPoints()
		b:RegisterForClicks("AnyUp", "AnyDown")
		b:SetAttribute("type", "macro")
		craftBox.secure = b
	end
	craftBox.label:SetText(L.PROBE_CRAFT_BTN:format(pick.name or "?"))
	craftBox.secure:SetAttribute("macrotext", ("/run C_TradeSkillUI.CraftRecipe(%d, 1)"):format(pick.id))
	craftBox.secure:SetScript("PostClick", function()
		if craftBox.done then return end
		craftBox.done = true
		out(lines, ("clic : macro /run C_TradeSkillUI.CraftRecipe(%s, 1) lancée"):format(show(pick.id)))
		_G.C_Timer.After(0.1, function() if not _G.InCombatLockdown() then craftBox:Hide() end end)
	end)
	craftBox.done = false
	local events = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_STOP",
		"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "TRADE_SKILL_ITEM_CRAFTED_RESULT",
		"TRADE_SKILL_CRAFT_BEGIN", "UPDATE_TRADESKILL_CAST_COMPLETE", "UPDATE_TRADESKILL_RECAST",
		"BAG_UPDATE_DELAYED", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }
	local util = _G.C_EventUtils
	for _, ev in ipairs(events) do
		if not (util and util.IsEventValid) or util.IsEventValid(ev) then
			pcall(Hydre.On, Hydre, ev, "Hydre.Dev.Craft", function(...)
				local a = { ... }
				for k = 1, #a do a[k] = show(a[k]) end
				out(lines, ev .. " : " .. table.concat(a, ", "))
			end)
		end
	end
	_G.C_Timer.After(40, function()
		Hydre:OffAll("Hydre.Dev.Craft")
		if not _G.InCombatLockdown() then craftBox:Hide() end
		Hydre:Print(L.PROBE_SAVED)
	end)
	craftBox:Show()
	out(lines, "cliquez sur le bouton « Essai : fabriquer 1 » en haut de l'écran (40 secondes)")
end

-- /hydre desenchanter : le désenchantement par un bouton protégé (macro « /cast Désenchanter » puis « /use sac case »)
-- passe-t-il sur Forever ? Liste le sort, les objets désenchantables des sacs (vert, bleu, violet ; armes, armures)
-- et les cadres de sacs ouverts (pour y coller un panneau Hydre plus tard). Le bouton « Essai » désenchante le PREMIER
-- objet listé (son nom est écrit sur le bouton) ; les évènements reçus pendant 40 secondes sont notés.
local deBox
function Dev:ProbeDisenchant()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.disenchant = lines
	Hydre:Print(L.PROBE_DE)
	if _G.InCombatLockdown and _G.InCombatLockdown() then
		out(lines, "en combat : réessayez après le combat")
		return
	end
	local S, C, CI = _G.C_Spell, _G.C_Container, _G.C_Item
	local okN, spell = call(S and S.GetSpellName, 13262)
	spell = okN and spell or nil
	local SB = _G.C_SpellBook
	local okK, known = call(SB and SB.IsSpellKnown, 13262)
	out(lines, ("sort 13262 : %s · connu %s"):format(show(spell), show(okK and known)))
	for _, name in ipairs({ "ContainerFrameCombinedBags", "ContainerFrame1", "ContainerFrame2", "BagnonInventory1",
		"AdiBagsContainer1", "ElvUI_ContainerFrame" }) do
		local f = _G[name]
		if f and f.IsShown then out(lines, ("cadre %s : affiché %s"):format(name, show(f:IsShown()))) end
	end
	local pick, n = nil, 0
	for bag = 0, 4 do
		local okS, slots = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okS and slots or 0) do
			local okI, info = call(C.GetContainerItemInfo, bag, slot)
			if okI and type(info) == "table" and info.itemID and info.quality and info.quality >= 2 and info.quality <= 4 then
				local okT, _, _, _, _, _, classID = call(CI and CI.GetItemInfoInstant, info.itemID)
				if okT and (classID == 2 or classID == 4) then
					local okL, ilvl = call(CI and CI.GetDetailedItemLevelInfo, info.hyperlink or info.itemID)
					n = n + 1
					if n <= 5 then
						out(lines, ("désenchantable : %s · qualité %s · niv. d'objet %s · sac %d case %d · lié %s"):format(
							show(info.hyperlink), show(info.quality), show(okL and ilvl), bag, slot, show(info.isBound)))
					end
					pick = pick or { bag = bag, slot = slot, link = info.hyperlink, id = info.itemID }
				end
			end
		end
	end
	out(lines, ("%d objet(s) désenchantable(s) dans les sacs"):format(n))
	if not (spell and pick) then
		out(lines, not spell and "sort Désenchanter introuvable" or "aucun objet vert, bleu ou violet à désenchanter")
		return
	end
	if not deBox then
		deBox = CreateFrame("Frame", "HydreProbeDisenchant", UIParent)
		deBox:SetSize(380, 56)
		deBox:SetPoint("TOP", UIParent, "TOP", 0, -160)
		deBox:SetFrameStrata("DIALOG")
		local bg = deBox:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(T:RGB("bg"))
		Hydre.Widgets:Border(deBox, "line2")
		deBox.label = Hydre.Widgets:Text(deBox, "text", "accent")
		deBox.label:SetPoint("CENTER")
		local b = CreateFrame("Button", "HydreProbeDisenchantButton", deBox, "SecureActionButtonTemplate")
		b:SetAllPoints()
		b:RegisterForClicks("AnyUp", "AnyDown")
		b:SetAttribute("type", "macro")
		deBox.secure = b
	end
	local okName, itemName = call(CI and CI.GetItemNameByID, pick.id)
	deBox.label:SetText(L.PROBE_DE_BTN:format(okName and itemName or "?"))
	deBox.secure:SetAttribute("macrotext", ("/cast %s\n/use %d %d"):format(spell, pick.bag, pick.slot))
	deBox.secure:SetScript("PostClick", function()
		if deBox.done then return end
		deBox.done = true
		out(lines, ("clic : /cast %s puis /use %d %d"):format(show(spell), pick.bag, pick.slot))
		_G.C_Timer.After(0.1, function() if not _G.InCombatLockdown() then deBox:Hide() end end)
	end)
	deBox.done = false
	local events = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
		"UNIT_SPELLCAST_INTERRUPTED", "LOOT_OPENED", "LOOT_CLOSED", "BAG_UPDATE_DELAYED", "ADDON_ACTION_BLOCKED",
		"ADDON_ACTION_FORBIDDEN", "UI_ERROR_MESSAGE" }
	local util = _G.C_EventUtils
	for _, ev in ipairs(events) do
		if not (util and util.IsEventValid) or util.IsEventValid(ev) then
			pcall(Hydre.On, Hydre, ev, "Hydre.Dev.DE", function(...)
				local a = { ... }
				if (ev:find("SPELLCAST") and a[1] ~= "player") then return end -- seulement le perso
				for k = 1, #a do a[k] = show(a[k]) end
				if ev == "LOOT_OPENED" then
					local okC, cnt = call(_G.GetNumLootItems)
					for i = 1, okC and cnt or 0 do
						local okLk, link = call(_G.GetLootSlotLink, i)
						a[#a + 1] = show(okLk and link)
					end
				end
				out(lines, ev .. " : " .. table.concat(a, ", "))
			end)
		end
	end
	_G.C_Timer.After(40, function()
		Hydre:OffAll("Hydre.Dev.DE")
		if not _G.InCombatLockdown() then deBox:Hide() end
		Hydre:Print(L.PROBE_SAVED)
	end)
	deBox:Show()
	out(lines, "le bouton en haut de l'écran désenchante l'objet écrit dessus (40 secondes) : ne cliquez que si vous êtes d'accord")
end

-- /hydre cadre : nom du cadre sous la souris et de ses parents (pour s'accrocher à la fenêtre d'un autre addon, par
-- exemple les sacs d'EllesmereUI). Laisse 3 secondes pour mettre la souris sur la fenêtre voulue.
function Dev:ProbeFrame()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.frame = lines
	Hydre:Print(L.PROBE_FRAME)
	_G.C_Timer.After(3, function()
		local foci = {}
		if _G.GetMouseFoci then
			local ok, list = call(_G.GetMouseFoci)
			if ok and type(list) == "table" then foci = list end
		elseif _G.GetMouseFocus then
			local ok, f = call(_G.GetMouseFocus)
			if ok and f then foci = { f } end
		end
		if #foci == 0 then out(lines, "aucun cadre sous la souris") end
		for i, f in ipairs(foci) do
			if i > 2 then break end
			local chain, cur, depth = {}, f, 0
			while cur and depth < 12 do
				local okF, forbidden = call(cur.IsForbidden, cur)
				if okF and forbidden then
					chain[#chain + 1] = "<interdit>"
					break
				end
				local okN, name = call(cur.GetName, cur)
				local okW, w = call(cur.GetWidth, cur)
				local okH, h = call(cur.GetHeight, cur)
				chain[#chain + 1] = ("%s (%dx%d)"):format(show(okN and name or "sans nom"), math.floor(okW and w or 0),
					math.floor(okH and h or 0))
				local okP, parent = call(cur.GetParent, cur)
				cur = okP and parent or nil
				depth = depth + 1
				if cur == UIParent then
					chain[#chain + 1] = "UIParent"
					break
				end
			end
			out(lines, "cadre : " .. table.concat(chain, " » "))
		end
		Hydre:Print(L.PROBE_SAVED)
	end)
end

-- /hydre tri : les fonctions de tri du jeu existent-elles sur Forever, et un addon peut-il les appeler dans un clic
-- du joueur ? Boutons « Essai : trier les sacs » et, banque ouverte, « Essai : trier la banque » (le tri ne fait
-- que ranger, rien n'est perdu) ; les évènements reçus pendant 20 secondes sont notés.
local sortBox
function Dev:ProbeSort()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.sort = lines
	Hydre:Print(L.PROBE_SORT)
	local C = _G.C_Container
	for _, f in ipairs({ "SortBags", "SortBankBags", "SortReagentBankBags", "SortAccountBankBags",
		"GetSortBagsRightToLeft", "SetSortBagsRightToLeft", "GetBackpackAutosortDisabled" }) do
		out(lines, ("C_Container.%s : %s"):format(f, show(C and type(C[f]) == "function")))
	end
	out(lines, ("SortBags (ancien) : %s · SortBankBags (ancien) : %s"):format(show(type(_G.SortBags) == "function"),
		show(type(_G.SortBankBags) == "function")))
	for _, name in ipairs({ "BankFrame", "EUI_BankFrame", "EUI_MainBankFrame", "EUI_MainBagFrame" }) do
		local f = _G[name]
		if f and f.IsShown then out(lines, ("cadre %s : affiché %s"):format(name, show(f:IsShown()))) end
	end
	if not sortBox then
		sortBox = CreateFrame("Frame", "HydreProbeSort", UIParent)
		sortBox:SetSize(420, 56)
		sortBox:SetPoint("TOP", UIParent, "TOP", 0, -160)
		sortBox:SetFrameStrata("DIALOG")
		local bg = sortBox:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(T:RGB("bg"))
		Hydre.Widgets:Border(sortBox, "line2")
		local function try(label, fn)
			out(lines, "clic : " .. label)
			local ok, err = call(fn)
			out(lines, ("%s : %s %s"):format(label, show(ok), show(err)))
		end
		sortBox.bags = Hydre.Widgets:Button(sortBox, L.PROBE_SORT_BAGS, true, function()
			try("C_Container.SortBags()", C and C.SortBags or _G.SortBags)
		end)
		sortBox.bags:SetPoint("LEFT", 12, 0)
		sortBox.bank = Hydre.Widgets:Button(sortBox, L.PROBE_SORT_BANK, true, function()
			try("C_Container.SortBankBags()", C and C.SortBankBags or _G.SortBankBags)
		end)
		sortBox.bank:SetPoint("RIGHT", -12, 0)
	end
	local events = { "BAG_UPDATE_DELAYED", "BAG_UPDATE", "PLAYERBANKSLOTS_CHANGED", "ITEM_LOCK_CHANGED",
		"ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "UI_ERROR_MESSAGE" }
	local util = _G.C_EventUtils
	local seen = {}
	for _, ev in ipairs(events) do
		if not (util and util.IsEventValid) or util.IsEventValid(ev) then
			pcall(Hydre.On, Hydre, ev, "Hydre.Dev.Sort", function(...)
				seen[ev] = (seen[ev] or 0) + 1
				if seen[ev] > 3 then return end -- les sacs envoient beaucoup d'évènements : les 3 premiers
				local a = { ... }
				for k = 1, #a do a[k] = show(a[k]) end
				out(lines, ev .. " : " .. table.concat(a, ", "))
			end)
		end
	end
	_G.C_Timer.After(30, function()
		Hydre:OffAll("Hydre.Dev.Sort")
		sortBox:Hide()
		for ev, n in pairs(seen) do out(lines, ("%s : %d fois"):format(ev, n)) end
		Hydre:Print(L.PROBE_SAVED)
	end)
	sortBox:Show()
	out(lines, "boutons en haut de l'écran pendant 30 secondes : « trier les sacs », et « trier la banque » banque ouverte")
end

-- /hydre ranger : banque ouverte, le dépôt d'un objet en banque marche-t-il quand Hydre le lance ? Liste les sacs de
-- la banque et les objets à ranger (composants d'artisanat, recettes, gemmes, réactifs), puis deux boutons d'essai :
-- 1. C_Container.UseContainerItem (le « clic droit » du jeu, banque ouverte) ; 2. prendre l'objet et le poser dans
-- une case vide de la banque. Chaque bouton dépose UN objet (rien n'est perdu : il passe du sac à la banque).
local stashBox
function Dev:ProbeStash()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.stash = lines
	Hydre:Print(L.PROBE_STASH)
	local C, CI = _G.C_Container, _G.C_Item
	local BI = (_G.Enum and _G.Enum.BagIndex or {}) --[[@as table]]
	out(lines, ("Enum.BagIndex : Bank %s · BankBag_1 %s · CharacterBankTab_1 %s · ReagentBag %s"):format(show(BI.Bank),
		show(BI.BankBag_1), show(BI.CharacterBankTab_1), show(BI.ReagentBag)))
	for _, f in ipairs({ "UseContainerItem", "PickupContainerItem", "GetContainerNumFreeSlots" }) do
		out(lines, ("C_Container.%s : %s"):format(f, show(C and type(C[f]) == "function")))
	end
	for _, name in ipairs({ "BankFrame", "EUI_BankFrame" }) do
		local f = _G[name]
		if f and f.IsShown then out(lines, ("cadre %s : affiché %s"):format(name, show(f:IsShown()))) end
	end
	-- sacs de la banque : -1 (cases de base), puis les numéros suivant les sacs portés
	local bankBags = { BI.Bank or -1 }
	for i = 0, 7 do bankBags[#bankBags + 1] = (BI.BankBag_1 or 5) + i end
	local emptyBag, emptySlot
	for _, bag in ipairs(bankBags) do
		local okS, slots = call(C and C.GetContainerNumSlots, bag)
		local okF, free = call(C and C.GetContainerNumFreeSlots, bag)
		if okS and slots and slots > 0 then
			out(lines, ("banque, sac %d : %s cases, %s libres"):format(bag, show(slots), show(okF and free)))
			if not emptyBag then
				for slot = 1, slots do
					local okI, info = call(C.GetContainerItemInfo, bag, slot)
					if okI and info == nil then
						emptyBag, emptySlot = bag, slot
						break
					end
				end
			end
		end
	end
	local pick, n = nil, 0
	for bag = 0, 4 do
		local okS, slots = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okS and slots or 0) do
			local okI, info = call(C.GetContainerItemInfo, bag, slot)
			if okI and type(info) == "table" and info.itemID then
				local okT, _, _, _, _, _, classID = call(CI and CI.GetItemInfoInstant, info.itemID)
				if okT and (classID == 7 or classID == 9 or classID == 3 or classID == 5) then
					n = n + 1
					if n <= 5 then
						out(lines, ("à ranger : %s ×%s · classe %s · sac %d case %d"):format(show(info.hyperlink),
							show(info.stackCount), show(classID), bag, slot))
					end
					pick = pick or { bag = bag, slot = slot, link = info.hyperlink }
				end
			end
		end
	end
	out(lines, ("%d objet(s) à ranger dans les sacs ; case vide en banque : %s"):format(n,
		emptyBag and (emptyBag .. " / " .. emptySlot) or "aucune"))
	if not pick then return end
	if not stashBox then
		stashBox = CreateFrame("Frame", "HydreProbeStash", UIParent)
		stashBox:SetSize(460, 56)
		stashBox:SetPoint("TOP", UIParent, "TOP", 0, -160)
		stashBox:SetFrameStrata("DIALOG")
		local bg = stashBox:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(T:RGB("bg"))
		Hydre.Widgets:Border(stashBox, "line2")
	end
	if stashBox.use then stashBox.use:Hide() end
	if stashBox.move then stashBox.move:Hide() end
	stashBox.use = Hydre.Widgets:Button(stashBox, L.PROBE_STASH_USE, true, function()
		out(lines, ("clic 1 : UseContainerItem(%d, %d)"):format(pick.bag, pick.slot))
		local ok, err = call(C.UseContainerItem, pick.bag, pick.slot)
		out(lines, ("UseContainerItem : %s %s"):format(show(ok), show(err)))
	end)
	stashBox.use:SetPoint("LEFT", 12, 0)
	stashBox.move = Hydre.Widgets:Button(stashBox, L.PROBE_STASH_MOVE, true, function()
		if not emptyBag then
			out(lines, "clic 2 : pas de case vide en banque")
			return
		end
		out(lines, ("clic 2 : prendre %d/%d, poser en banque %d/%d"):format(pick.bag, pick.slot, emptyBag, emptySlot))
		call(_G.ClearCursor)
		local ok1, e1 = call(C.PickupContainerItem, pick.bag, pick.slot)
		local ok2, e2 = call(C.PickupContainerItem, emptyBag, emptySlot)
		call(_G.ClearCursor)
		out(lines, ("prendre : %s %s · poser : %s %s"):format(show(ok1), show(e1), show(ok2), show(e2)))
	end)
	stashBox.move:SetPoint("RIGHT", -12, 0)
	local util = _G.C_EventUtils
	for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED", "ADDON_ACTION_BLOCKED",
		"ADDON_ACTION_FORBIDDEN", "UI_ERROR_MESSAGE" }) do
		if not (util and util.IsEventValid) or util.IsEventValid(ev) then
			pcall(Hydre.On, Hydre, ev, "Hydre.Dev.Stash", function(...)
				local a = { ... }
				for k = 1, #a do a[k] = show(a[k]) end
				out(lines, ev .. " : " .. table.concat(a, ", "))
			end)
		end
	end
	_G.C_Timer.After(30, function()
		Hydre:OffAll("Hydre.Dev.Stash")
		stashBox:Hide()
		Hydre:Print(L.PROBE_SAVED)
	end)
	stashBox:Show()
	out(lines, "deux boutons en haut de l'écran pendant 30 secondes : chacun dépose UN objet en banque")
end

-- /hydre quetes : essai de la base de quêtes QuestieDB (étape 6, Quêtes). Hydre ne copie rien : il lit la base de
-- l'addon QuestieDB installé à côté, par l'interface prévue pour les autres addons (docs/api.md de QuestieDB).
-- Relève : l'addon (installé, chargé), ses tables (QuestDB, LibQuestieDB), le nom d'une quête dans la langue du jeu,
-- le nombre de quêtes connues, et les quêtes faites par ce perso (jeu : C_QuestLog).
function Dev:ProbeQuests()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.quests = lines
	Hydre:Print(L.PROBE_QUESTS)
	local A = _G.C_AddOns
	for _, name in ipairs({ "QuestieDB", "Questie", "Polestar_QuestDB" }) do
		local okI, _, title, _, loadable, reason = call(A and A.GetAddOnInfo, name)
		local okL, loaded = call(A and A.IsAddOnLoaded, name)
		local okD, lod = call(A and A.IsAddOnLoadOnDemand, name)
		out(lines, ("%s : %s · chargeable %s (%s) · chargé %s · à la demande %s"):format(name,
			show(okI and title), show(okI and loadable), show(okI and reason), show(okL and loaded), show(okD and lod)))
	end
	-- pas encore chargé : on le charge (addon installé par le joueur, chargé par le jeu)
	local okL, loaded = call(A and A.IsAddOnLoaded, "QuestieDB")
	if okL and not loaded then
		local okLoad, ok2, why = call(A and A.LoadAddOn, "QuestieDB")
		out(lines, ("LoadAddOn(QuestieDB) : %s %s %s"):format(show(okLoad), show(ok2), show(why)))
	end
	local QDB, Lib = _G.QuestDB, _G.LibQuestieDB
	out(lines, ("QuestDB : %s · LibQuestieDB : %s · NpcDB : %s · langue du jeu : %s"):format(type(QDB), type(Lib),
		type(_G.NpcDB), show(_G.GetLocale and _G.GetLocale())))
	if type(Lib) == "table" then
		local keys = {}
		for k in pairs(Lib) do keys[#keys + 1] = tostring(k) end
		table.sort(keys)
		out(lines, "LibQuestieDB : " .. table.concat(keys, ", "))
	end
	if type(QDB) == "table" then
		local keys = {}
		for k in pairs(QDB) do keys[#keys + 1] = tostring(k) end
		table.sort(keys)
		out(lines, "QuestDB : " .. table.concat(keys, ", "))
		for _, id in ipairs({ 2, 7, 783 }) do
			local okN, n = call(QDB.name, id)
			local okR, req = call(QDB.Get, id, "requiredLevel")
			local okQ, lvl = call(QDB.Get, id, "questLevel")
			local okZ, zone = call(QDB.Get, id, "zoneOrSort")
			out(lines, ("quête %d : %s · niveau %s · requis %s · zone %s"):format(id, show(okN and n), show(okQ and lvl),
				show(okR and req), show(okZ and zone)))
		end
		local okA, all = call(QDB.GetAllIds)
		local n = 0
		if okA and type(all) == "table" then
			for _ in pairs(all) do n = n + 1 end
		end
		out(lines, ("GetAllIds : %s · %d quête(s)"):format(show(okA), n))
	end
	local QL = _G.C_QuestLog
	local okC, done = call(QL and QL.GetAllCompletedQuestIDs)
	local nd = okC and type(done) == "table" and #done or 0
	out(lines, ("C_QuestLog.GetAllCompletedQuestIDs : %s · %d quête(s) faite(s) par ce perso"):format(show(okC), nd))
	if nd > 0 and type(QDB) == "table" then
		local id = done and done[nd]
		local okN, n = call(QDB.name, id)
		out(lines, ("dernière faite : %s · %s"):format(show(id), show(okN and n)))
	end
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre carte : essai de la carte de Quêtes (6.1, maquette docs/maquette-quetes.png). Le jeu laisse-t-il Hydre
-- dessiner la carte de la zone où l'on est (tuiles de la carte du monde, C_Map), et QuestieDB donne-t-il où sont les
-- donneurs des quêtes ? Relève les tables utiles de QuestieDB, puis ouvre une petite fenêtre d'essai : la carte de la
-- zone et un rond par donneur (or : à faire, vert : faite, bleu : en cours). Clic dans la fenêtre : la fermer.
local function dump(v, depth)
	depth = depth or 0
	if _G.issecretvalue and _G.issecretvalue(v) then return "<secret>" end
	if type(v) ~= "table" then return tostring(v) end
	if depth >= 3 then return "{...}" end
	local parts, n = {}, 0
	for k, x in pairs(v) do
		n = n + 1
		if n > 8 then
			parts[#parts + 1] = "..."
			break
		end
		parts[#parts + 1] = tostring(k) .. "=" .. dump(x, depth + 1)
	end
	return "{" .. table.concat(parts, ", ") .. "}"
end

local function keys(t)
	local list = {}
	if type(t) ~= "table" then return tostring(t) end
	for k in pairs(t) do list[#list + 1] = tostring(k) end
	table.sort(list)
	return table.concat(list, ", ")
end

local mapBox
function Dev:ProbeMap()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.map = lines
	Hydre:Print(L.PROBE_MAP)
	local QDB, NDB, Lib, M = _G.QuestDB, _G.NpcDB, _G.LibQuestieDB, _G.C_Map
	out(lines, ("QuestDB %s · NpcDB %s · ZoneDB %s"):format(type(QDB), type(NDB), type(_G.ZoneDB)))
	if type(Lib) == "table" then
		out(lines, "Lib.Support : " .. keys(Lib.Support))
		out(lines, "Lib.shared : " .. keys(Lib.shared))
		out(lines, "Lib.EraToForeverByUiMapId : " .. type(Lib.EraToForeverByUiMapId))
	end
	if type(NDB) == "table" then out(lines, "NpcDB : " .. keys(NDB)) end
	if type(QDB) == "table" then
		for _, id in ipairs({ 7, 783 }) do
			local okS, s = call(QDB.startedBy, id)
			local okF, f = call(QDB.finishedBy, id)
			out(lines, ("quête %d · startedBy %s · finishedBy %s"):format(id, dump(okS and s), dump(okF and f)))
		end
	end
	if type(NDB) == "table" then
		local okS, s = call(NDB.spawns, 197)
		local okN, n = call(NDB.name, 197)
		out(lines, ("PNJ 197 %s · spawns %s"):format(show(okN and n), dump(okS and s)))
	end
	-- carte de la zone où l'on est
	for _, f in ipairs({ "GetBestMapForUnit", "GetMapInfo", "GetMapArtLayers", "GetMapArtLayerTextures", "GetAreaInfo" }) do
		out(lines, ("C_Map.%s : %s"):format(f, show(M and type(M[f]) == "function")))
	end
	local okB, mapID = call(M and M.GetBestMapForUnit, "player")
	mapID = okB and mapID or nil
	local okI, info = call(M and M.GetMapInfo, mapID)
	local mapName = okI and type(info) == "table" and info.name or nil
	out(lines, ("carte du perso : %s · %s"):format(show(mapID), show(mapName)))
	local okL, layers = call(M and M.GetMapArtLayers, mapID)
	local layer = okL and type(layers) == "table" and layers[1] or nil
	out(lines, ("couches : %s"):format(dump(okL and layers)))
	local okT, tex = call(M and M.GetMapArtLayerTextures, mapID, 1)
	out(lines, ("tuiles : %s"):format(okT and type(tex) == "table" and #tex or show(tex)))
	-- zone d'une quête (n° de la table des zones du jeu) et carte : correspondance à trouver (0.6.2)
	for _, area in ipairs({ 12, 148, 331 }) do
		local okA, an = call(M and M.GetAreaInfo, area)
		out(lines, ("C_Map.GetAreaInfo(%d) : %s"):format(area, dump(okA and an)))
	end
	if type(Lib) == "table" then
		local okE, e = call(Lib.EraToForeverByUiMapId, mapID)
		out(lines, ("EraToForeverByUiMapId(%s) : %s"):format(show(mapID), dump(okE and e)))
		local okM, mods = call(Lib.Support and Lib.Support.GetAll)
		out(lines, "Support.GetAll : " .. dump(okM and mods))
		out(lines, "Support.modules : " .. keys(Lib.Support and Lib.Support.modules))
	end
	if type(NDB) == "table" then
		local okZ, z = call(NDB.zoneID, 197)
		out(lines, ("NpcDB.zoneID(197) : %s"):format(dump(okZ and z)))
	end
	-- quêtes de cette zone (zone de la quête = nom de la carte) et leurs donneurs
	local marks = {}
	if type(QDB) == "table" and type(NDB) == "table" and mapName then
		local okA, all = call(QDB.GetAllIds)
		local seen = 0
		for _, qid in pairs(okA and all or {}) do
			local okZ, zone = call(QDB.Get, qid, "zoneOrSort")
			if okZ and type(zone) == "number" and zone > 0 then
				local okN, zname = call(M.GetAreaInfo, zone)
				-- le jeu ajoute parfois le nom anglais : « Sombrivage (Darkshore) » (0.6.3)
				zname = okN and type(zname) == "string" and zname:gsub("%s*%b()%s*$", "") or nil
				if zname == mapName then
					seen = seen + 1
					local okS, s = call(QDB.startedBy, qid)
					local npcs = okS and type(s) == "table" and s[1]
					for _, npc in ipairs(type(npcs) == "table" and npcs or {}) do
						local okP, sp = call(NDB.spawns, npc)
						local pts = okP and type(sp) == "table" and sp[zone]
						local p = type(pts) == "table" and pts[1]
						if type(p) == "table" and p[1] then
							local QL = _G.C_QuestLog
							local okD, done = call(QL and QL.IsQuestFlaggedCompleted, qid)
							local okG, idx = call(QL and QL.GetLogIndexForQuestID, qid)
							marks[#marks + 1] = { x = p[1], y = p[2],
								state = (okD and done) and "done" or ((okG and idx) and "prog" or "todo") }
						end
					end
				end
			end
		end
		out(lines, ("quêtes de %s : %d · donneurs placés : %d"):format(mapName, seen, #marks))
	end
	-- fenêtre d'essai : la carte et les donneurs
	if layer and okT and type(tex) == "table" and #tex > 0 then
		if mapBox then mapBox:Hide() end
		local W = 600
		local k = W / layer.layerWidth
		mapBox = CreateFrame("Button", "HydreProbeMap", _G.UIParent)
		mapBox:SetSize(W, layer.layerHeight * k)
		mapBox:SetPoint("CENTER")
		mapBox:SetFrameStrata("DIALOG")
		mapBox:SetScript("OnClick", function(self) self:Hide() end)
		local cols = math.ceil(layer.layerWidth / layer.tileWidth)
		for i, fid in ipairs(tex) do
			local t = mapBox:CreateTexture(nil, "ARTWORK")
			t:SetTexture(fid)
			t:SetSize(layer.tileWidth * k, layer.tileHeight * k)
			t:SetPoint("TOPLEFT", ((i - 1) % cols) * layer.tileWidth * k, -math.floor((i - 1) / cols) * layer.tileHeight * k)
		end
		local col = { todo = { 0.95, 0.85, 0.55 }, done = { 0.66, 0.88, 0.71 }, prog = { 0.61, 0.78, 0.96 } }
		for _, m in ipairs(marks) do
			local d = mapBox:CreateTexture(nil, "OVERLAY")
			d:SetTexture(Hydre.Theme.tex.dot)
			d:SetSize(10, 10)
			d:SetVertexColor(unpack(col[m.state]))
			d:SetPoint("CENTER", mapBox, "TOPLEFT", m.x / 100 * W, -m.y / 100 * layer.layerHeight * k)
		end
		mapBox:Show()
		out(lines, L.PROBE_MAP_SHOWN)
	end
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre courrier : boîte aux lettres ouverte. Le jeu laisse-t-il Hydre joindre un objet et envoyer une lettre à un
-- autre perso du compte ? Liste les fonctions et les fenêtres, puis un bouton d'essai : UN composant d'artisanat
-- (le premier des sacs) envoyé au premier autre perso du compte (son nom complet, « Prénom Nom »). Rien n'est perdu :
-- l'objet arrive dans la boîte de ce perso. Frais de port : ceux du jeu (quelques pièces de cuivre).
local mailBox
function Dev:ProbeMail()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.mail = lines
	Hydre:Print(L.PROBE_MAIL)
	for _, f in ipairs({ "SendMail", "ClickSendMailItemButton", "GetSendMailPrice", "SetSendMailMoney",
		"GetSendMailItem", "ClearSendMail" }) do
		out(lines, ("%s : %s"):format(f, show(type(_G[f]) == "function")))
	end
	local C_Mail = _G.C_Mail
	out(lines, ("C_Mail : %s"):format(show(C_Mail ~= nil)))
	for _, name in ipairs({ "MailFrame", "SendMailFrame", "InboxFrame", "EUI_MailFrame" }) do
		local f = _G[name]
		if f and f.IsShown then out(lines, ("cadre %s : affiché %s"):format(name, show(f:IsShown()))) end
	end
	local me = Hydre.Data:Key()
	local to
	for key, c in pairs(Hydre.db.chars) do
		if key ~= me and not to then to = c end
	end
	if not to then
		out(lines, "aucun autre perso du compte")
		return
	end
	out(lines, ("destinataire : nom complet « %s » · prénom « %s »"):format(show(to.fullName), show(to.name)))
	local C, CI = _G.C_Container, _G.C_Item
	local pick
	for bag = 0, 4 do
		local okS, slots = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okS and slots or 0) do
			local okI, info = call(C.GetContainerItemInfo, bag, slot)
			if not pick and okI and type(info) == "table" and info.itemID and not info.isBound then
				local okT, _, _, _, _, _, classID = call(CI and CI.GetItemInfoInstant, info.itemID)
				if okT and classID == 7 then pick = { bag = bag, slot = slot, link = info.hyperlink } end
			end
		end
	end
	if not pick then
		out(lines, "aucun composant d'artisanat (non lié) dans les sacs")
		return
	end
	out(lines, ("objet d'essai : %s (sac %d case %d)"):format(show(pick.link), pick.bag, pick.slot))
	if not mailBox then
		mailBox = CreateFrame("Frame", "HydreProbeMail", UIParent)
		mailBox:SetSize(460, 56)
		mailBox:SetPoint("TOP", UIParent, "TOP", 0, -160)
		mailBox:SetFrameStrata("DIALOG")
		local bg = mailBox:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(T:RGB("bg"))
		Hydre.Widgets:Border(mailBox, "line2")
	end
	if mailBox.btn then mailBox.btn:Hide() end
	local name = to.fullName or to.name
	mailBox.btn = Hydre.Widgets:Button(mailBox, L.PROBE_MAIL_BTN:format(name), true, function()
		out(lines, "clic : joindre l'objet, puis envoyer")
		call(_G.ClearCursor)
		local ok1, e1 = call(C.PickupContainerItem, pick.bag, pick.slot)
		local ok2, e2 = call(_G.ClickSendMailItemButton, 1)
		local okP, price = call(_G.GetSendMailPrice)
		out(lines, ("prendre : %s %s · joindre : %s %s · frais : %s"):format(show(ok1), show(e1), show(ok2), show(e2),
			show(okP and price)))
		local ok3, e3 = call(_G.SendMail, name, "Hydre : essai", "")
		out(lines, ("SendMail(« %s ») : %s %s"):format(name, show(ok3), show(e3)))
		mailBox:Hide()
	end)
	mailBox.btn:SetPoint("CENTER")
	local util = _G.C_EventUtils
	for _, ev in ipairs({ "MAIL_SEND_SUCCESS", "MAIL_FAILED", "MAIL_SEND_INFO_UPDATE", "UI_ERROR_MESSAGE",
		"ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "BAG_UPDATE_DELAYED" }) do
		if not (util and util.IsEventValid) or util.IsEventValid(ev) then
			pcall(Hydre.On, Hydre, ev, "Hydre.Dev.Mail", function(...)
				local a = { ... }
				for k = 1, #a do a[k] = show(a[k]) end
				out(lines, ev .. " : " .. table.concat(a, ", "))
			end)
		end
	end
	_G.C_Timer.After(30, function()
		Hydre:OffAll("Hydre.Dev.Mail")
		mailBox:Hide()
		Hydre:Print(L.PROBE_SAVED)
	end)
	mailBox:Show()
	out(lines, "bouton en haut de l'écran pendant 30 secondes : il envoie UN objet à ce perso")
end

-- /hydre journalieres : essai pour Chaque jour (étape 7, maquette docs/maquette-chaque-jour.png). Combien de
-- journalières (et d'hebdomadaires) la base QuestieDB connaît-elle sur Forever, lesquelles, et le jeu donne-t-il le
-- temps avant la remise à zéro ? Le détail (une ligne par journalière) va seulement dans la sauvegarde, le chat ne
-- montre que le résumé.
local DAILY_FLAG, WEEKLY_FLAG = 4096, 32768
function Dev:ProbeDaily()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.daily = lines
	Hydre:Print(L.PROBE_DAILY)
	local band = _G.bit and _G.bit.band
	local QDB, NDB = _G.QuestDB, _G.NpcDB
	local D, QL, M = _G.C_DateAndTime, _G.C_QuestLog, _G.C_Map
	local okR, reset = call(D and D.GetSecondsUntilDailyReset)
	local okW, wreset = call(D and D.GetSecondsUntilWeeklyReset)
	local okG, greset = call(_G.GetQuestResetTime)
	out(lines, ("remise à zéro dans : journalière %s s · hebdomadaire %s s · GetQuestResetTime %s s"):format(
		show(okR and reset), show(okW and wreset), show(okG and greset)))
	-- quêtes faites par ce perso (les journalières du jour y sont-elles ?)
	local okC, done = call(QL and QL.GetAllCompletedQuestIDs)
	local doneSet = {}
	for _, id in ipairs(okC and type(done) == "table" and done or {}) do doneSet[id] = true end
	-- journal : le jeu dit-il qu'une quête est journalière (frequency) ?
	local okN, nlog = call(QL and QL.GetNumQuestLogEntries)
	for i = 1, okN and nlog or 0 do
		local okI, info = call(QL.GetInfo, i)
		if okI and type(info) == "table" and not info.isHeader then
			out(lines, ("journal : %s · %s · frequency %s · repeatable %s"):format(show(info.questID), show(info.title),
				show(info.frequency), show(info.isRepeatable)))
		end
	end
	if type(QDB) ~= "table" or not band then
		out(lines, ("QuestDB %s · bit %s : rien d'autre à lire (QuestieDB installé et activé ?)"):format(type(QDB),
			type(band)))
		Hydre:Print(L.PROBE_SAVED)
		return
	end
	local okA, all = call(QDB.GetAllIds)
	local ids = {}
	for _, id in pairs(okA and type(all) == "table" and all or {}) do ids[#ids + 1] = id end
	table.sort(ids)
	local nd, nw, nr, ndone = 0, 0, 0, 0
	for _, id in ipairs(ids) do
		local okF, flags = call(QDB.questFlags, id)
		local okS, special = call(QDB.specialFlags, id)
		flags = okF and type(flags) == "number" and flags or 0
		special = okS and type(special) == "number" and special or 0
		local daily, weekly = band(flags, DAILY_FLAG) ~= 0, band(flags, WEEKLY_FLAG) ~= 0
		if band(special, 1) ~= 0 then nr = nr + 1 end
		if daily or weekly then
			if daily then nd = nd + 1 else nw = nw + 1 end
			if doneSet[id] then ndone = ndone + 1 end
			local _, name = call(QDB.name, id)
			local _, lvl = call(QDB.questLevel, id)
			local _, req = call(QDB.requiredLevel, id)
			local _, zone = call(QDB.zoneOrSort, id)
			local zname = ""
			if type(zone) == "number" and zone > 0 then
				local okZ, zn = call(M and M.GetAreaInfo, zone)
				zname = okZ and show(zn) or ""
			end
			local giver = ""
			local okB, by = call(QDB.startedBy, id)
			local npc = okB and type(by) == "table" and type(by[1]) == "table" and by[1][1]
			if npc and type(NDB) == "table" then
				local _, nn = call(NDB.name, npc)
				local _, side = call(NDB.friendlyToFaction, npc)
				giver = ("%s (%s)"):format(show(nn), show(side))
			end
			lines[#lines + 1] = ("%s %d · %s · niv. %s · requis %s · zone %s %s · donneur %s · faite %s"):format(
				daily and "J" or "H", id, show(name), show(lvl), show(req), show(zone), zname, giver,
				show(doneSet[id] or false))
		end
	end
	out(lines, ("QuestieDB : %d quête(s) · %d journalière(s) · %d hebdomadaire(s) · %d répétable(s) · %d faite(s) par ce perso (journalières et hebdomadaires)")
		:format(#ids, nd, nw, nr, ndone))
	Hydre:Print(L.PROBE_SAVED)
end

---------------------------------------------------------------------------
-- /hydre composants : essai pour le module Marchand (réassort, section « Suggéré », maquette
-- docs/maquette-marchand-reassort.png). Pour le perso en jeu : chaque sort connu du grimoire dont l'infobulle a une
-- ligne « Composants », et ce qu'elle dit ; puis les objets que Hydre pense proposer (numéros de Classic), leur vrai
-- nom sur Forever et combien le perso en a. Les noms d'objets pas encore connus du client sont relus 2 s plus tard.
---------------------------------------------------------------------------
local REAGENT_ITEMS = {
	{ 17033, "Symbole de divinité (paladin)" }, { 21177, "Symbole des rois (paladin)" },
	{ 17028, "Chandelle sacrée (prêtre)" }, { 17029, "Chandelle bénie (prêtre)" }, { 17056, "Plume légère (prêtre, mage)" },
	{ 17020, "Poudre des arcanes (mage)" }, { 17031, "Rune de téléportation (mage)" }, { 17032, "Rune de portail (mage)" },
	{ 17021, "Baies sauvages (druide)" }, { 17026, "Épineracine (druide)" }, { 17034, "Graine d'érable (druide)" },
	{ 17035, "Graine de Strangleronce (druide)" }, { 17036, "Graine de frêne (druide)" }, { 17037, "Graine de charme (druide)" },
	{ 17038, "Graine de bois de fer (druide)" }, { 17030, "Ankh (chaman)" },
	{ 5140, "Poudre éclipsante (voleur)" }, { 5530, "Poudre aveuglante (voleur)" }, { 3371, "Fiole vide (voleur)" },
	{ 3372, "Fiole plombée (voleur)" }, { 8925, "Fiole de cristal (voleur)" }, { 2928, "Poudre de décomposition (voleur)" },
	{ 8923, "Essence d'agonie (voleur)" }, { 8924, "Poudre de détérioration (voleur)" }, { 5173, "Mortèle (voleur)" },
	{ 2930, "Essence de douleur (voleur)" },
	{ 5565, "Pierre infernale (démoniste)" }, { 16583, "Figurine démoniaque (démoniste)" }, { 6265, "Fragment d'âme (démoniste)" },
	{ 2512, "Flèche brute (chasseur)" }, { 2515, "Flèche aiguisée (chasseur)" }, { 3030, "Flèche rasoir (chasseur)" },
	{ 2516, "Balle légère (chasseur)" }, { 2519, "Balle lourde (chasseur)" }, { 3033, "Balle pleine (chasseur)" },
}

-- Sorts à composants de Classic (numéro, nom attendu, classe) : leur infobulle est lue même s'ils ne sont pas appris.
local REAGENT_SPELLS = {
	{ 19752, "Intervention divine", "PALADIN" }, { 25898, "Bénédiction des rois supérieure", "PALADIN" },
	{ 25782, "Bénédiction de puissance supérieure", "PALADIN" },
	{ 21562, "Prière de robustesse", "PRIEST" }, { 1706, "Lévitation", "PRIEST" },
	{ 23028, "Illumination des arcanes", "MAGE" }, { 3561, "Téléportation : Hurlevent", "MAGE" }, { 10059, "Portail : Hurlevent", "MAGE" },
	{ 21849, "Don du fauve", "DRUID" }, { 20484, "Renaissance", "DRUID" },
	{ 20608, "Réincarnation", "SHAMAN" },
	{ 1856, "Disparition", "ROGUE" }, { 2094, "Cécité", "ROGUE" },
	{ 1122, "Inferno", "WARLOCK" }, { 18540, "Rituel funeste", "WARLOCK" }, { 698, "Rituel d'invocation", "WARLOCK" },
}

-- Ligne « Composants » d'une infobulle de sort (préfixe du jeu SPELL_REAGENTS, sinon le mot).
local function reagentLine(spellID)
	local TI = _G.C_TooltipInfo
	local ok, data = call(TI and TI.GetSpellByID, spellID)
	if not (ok and type(data) == "table" and type(data.lines) == "table") then return nil end
	local prefix = type(_G.SPELL_REAGENTS) == "string" and _G.SPELL_REAGENTS:gsub("|c%x%x%x%x%x%x%x%x", "")
		:gsub("|r", ""):gsub("%%s", ""):gsub("%s+$", "") or nil
	for _, line in ipairs(data.lines) do
		local t = line.leftText
		if type(t) == "string" and not (_G.issecretvalue and _G.issecretvalue(t)) then
			local plain = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			if (prefix and prefix ~= "" and plain:find(prefix, 1, true)) or plain:find("Composant") or plain:find("Reagent") then
				return plain
			end
		end
	end
end

function Dev:ProbeReagents()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.reagents = lines
	Hydre:Print(L.PROBE_REAGENTS)
	local _, class = _G.UnitClass("player")
	out(lines, ("perso : %s · %s · niv. %s · SPELL_REAGENTS = %s"):format(show(_G.GetUnitName("player", true)),
		show(class), show(_G.UnitLevel("player")), show(_G.SPELL_REAGENTS)))
	local SB, S = _G.C_SpellBook, _G.C_Spell
	local bank = _G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Player or 0
	local types = {}
	for k, v in pairs(_G.Enum and _G.Enum.SpellBookItemType or {}) do types[v] = k end
	local seen, nSpells, nReag = {}, 0, 0
	local okL, nLines = call(SB and SB.GetNumSpellBookSkillLines)
	for i = 1, okL and type(nLines) == "number" and nLines or 0 do
		local okI, info = call(SB.GetSpellBookSkillLineInfo, i)
		if okI and type(info) == "table" then
			local offset, count = info.itemIndexOffset or 0, info.numSpellBookItems or 0
			for idx = offset + 1, offset + count do
				local okB, item = call(SB.GetSpellBookItemInfo, idx, bank)
				if okB and type(item) == "table" and item.spellID and types[item.itemType] == "Spell"
					and not seen[item.spellID] then
					seen[item.spellID] = true
					nSpells = nSpells + 1
					local r = reagentLine(item.spellID)
					if r then
						nReag = nReag + 1
						local okR, rank = call(S and S.GetSpellSubtext, item.spellID)
						out(lines, ("  %s %s (sort %d) » %s"):format(show(item.name), okR and show(rank) or "",
							item.spellID, r))
					end
				end
			end
		end
	end
	-- ancien système, si le nouveau n'a rien rendu
	if nSpells == 0 then
		local okT, tabs = call(_G.GetNumSpellTabs)
		for t = 1, okT and type(tabs) == "number" and tabs or 0 do
			local okA, _, _, offset, count = call(_G.GetSpellTabInfo, t)
			for idx = (okA and offset or 0) + 1, (okA and offset or 0) + (okA and count or 0) do
				local okB, kind, id = call(_G.GetSpellBookItemInfo, idx, "spell")
				if okB and kind == "SPELL" and id and not seen[id] then
					seen[id] = true
					nSpells = nSpells + 1
					local r = reagentLine(id)
					if r then
						nReag = nReag + 1
						local okN, sname, srank = call(_G.GetSpellBookItemName, idx, "spell")
						out(lines, ("  %s %s (sort %d, ancien) » %s"):format(show(okN and sname), okN and show(srank) or "", id, r))
					end
				end
			end
		end
	end
	out(lines, ("grimoire : %d sort(s) connu(s) lu(s), %d avec composants"):format(nSpells, nReag))
	-- sorts à composants de Classic, connus ou non : nom, connu, et toutes les lignes de l'infobulle (sauvegarde)
	local TI = _G.C_TooltipInfo
	for _, sp in ipairs(REAGENT_SPELLS) do
		local okK, known = call(SB and SB.IsSpellKnown, sp[1])
		local okI, si = call(S and S.GetSpellInfo, sp[1])
		local r = reagentLine(sp[1])
		local msg = ("sort %d (%s) · jeu : %s · connu %s · composants : %s"):format(sp[1], sp[2],
			show(okI and type(si) == "table" and si.name), show(okK and known), show(r))
		if sp[3] == class then out(lines, msg) else lines[#lines + 1] = msg end
		local okT, data = call(TI and TI.GetSpellByID, sp[1])
		for i, line in ipairs(okT and type(data) == "table" and type(data.lines) == "table" and data.lines or {}) do
			lines[#lines + 1] = ("    ligne %d : %s | %s"):format(i, show(line.leftText), show(line.rightText))
		end
	end
	-- objets connus de Classic : vrai nom sur Forever, combien le perso en a (sacs ; banque comprise)
	local I = _G.C_Item
	for _, it in ipairs(REAGENT_ITEMS) do call(I and I.RequestLoadItemDataByID, it[1]) end
	_G.C_Timer.After(2, function()
		local have = 0
		for _, it in ipairs(REAGENT_ITEMS) do
			local okN, name = call(I and I.GetItemNameByID, it[1])
			local okC, n = call(I and I.GetItemCount, it[1], true)
			n = okC and tonumber(n) or 0
			if n > 0 then have = have + 1 end
			lines[#lines + 1] = ("objet %d · attendu %s · jeu : %s · a %d"):format(it[1], it[2], show(okN and name), n)
		end
		out(lines, ("%d objet(s) de la liste relus (détail dans la sauvegarde), %d présent(s) sur ce perso"):format(
			#REAGENT_ITEMS, have))
		Hydre:Print(L.PROBE_SAVED)
	end)
end

---------------------------------------------------------------------------
-- /hydre captures : mode « captures » (persos inventés), puis chaque rubrique du menu ouverte à son tour et prise en
-- capture d'écran (Screenshot, fichier du jeu dans _forever_\Screenshots, format TGA le temps de la série, rendu
-- ensuite). Le cadre de la fenêtre, en pixels de l'écran, est gardé dans HydreDB.shots : après un /reload,
-- tools/export_shots.py découpe la fenêtre Hydre dans chaque capture (site/img). Jamais en combat.
---------------------------------------------------------------------------
local SHOT_WAIT, SHOT_GAP = 1.5, 3.5 -- avant la capture (rubrique dessinée) ; après (message du jeu effacé)

local function getCVar(name)
	local C = _G.C_CVar
	local ok, v = pcall(C and C.GetCVar or _G.GetCVar, name)
	return ok and v or nil
end

local function setCVar(name, value)
	local C = _G.C_CVar
	pcall(C and C.SetCVar or _G.SetCVar, name, value)
end

-- Cadre de la fenêtre en pixels de l'écran (origine en haut à gauche).
local function windowRect(f)
	local _, ph = _G.GetPhysicalScreenSize()
	local units = _G.GetScreenHeight() * UIParent:GetEffectiveScale() -- hauteur de l'écran à l'échelle 1
	local k = f:GetEffectiveScale() * ph / units
	return {
		left = math.floor(f:GetLeft() * k + 0.5), right = math.floor(f:GetRight() * k + 0.5),
		top = math.floor(ph - f:GetTop() * k + 0.5), bottom = math.floor(ph - f:GetBottom() * k + 0.5), height = ph,
	}
end

function Dev:Captures()
	if self.shooting then return end
	if _G.InCombatLockdown() then
		Hydre:Print(L.SHOTS_COMBAT)
		return
	end
	local W, Data = Hydre.Window, Hydre.Data
	W:Create()
	if not W.frame:IsShown() then W:Toggle() end
	local pages, back = W:PageList(), W.current
	local wasDemo, format = Data:Demo(), getCVar("screenshotFormat")
	if not wasDemo then Data:SetDemo(true) end
	if format then setCVar("screenshotFormat", "tga") end
	self.shooting = true
	local shots = {}
	Hydre.db.shots = shots
	Hydre:Print(L.SHOTS_START, #pages)

	local function finish(stopped)
		self.shooting = nil
		if format then setCVar("screenshotFormat", format) end
		if not wasDemo then Data:SetDemo(false) end
		if back and W.pages[back] then W:Select(back) end
		Hydre:Print(stopped and L.SHOTS_STOPPED or L.SHOTS_DONE, #shots)
	end
	local function step(i)
		if i > #pages then return finish(false) end
		if _G.InCombatLockdown() or not W.frame:IsShown() then return finish(true) end
		W:Select(pages[i].key)
		Hydre:After(SHOT_WAIT, function()
			if _G.InCombatLockdown() or not W.frame:IsShown() then return finish(true) end
			if _G.GameTooltip then _G.GameTooltip:Hide() end
			shots[#shots + 1] = { key = pages[i].key, label = pages[i].label, at = _G.time(), rect = windowRect(W.frame) }
			_G.Screenshot()
			Hydre:After(SHOT_GAP, function() step(i + 1) end)
		end)
	end
	step(1)
end

-- /hydre allies : essai de l'étape 3 des buffs (icône du buff manquant au-dessus des alliés, ROADMAP idée 10).
-- Pour chaque membre du groupe (et la cible, si c'est un joueur ami) : sa barre de nom (trouvée ? interdite ?) et
-- les cadres de groupe qui le montrent (ceux du jeu ou d'un autre addon). Puis, pendant 20 s, une icône d'exemple
-- posée au-dessus de chaque barre de nom et à droite de chaque cadre trouvé (cadres d'Hydre, jamais dans ceux du
-- jeu). Les barres de nom alliées sont allumées le temps de l'essai (réglage du jeu rendu ensuite). Rien n'est lancé.
local ALLY_TEST = 20
local ALLY_ICON = "Interface\\Icons\\Spell_Holy_WordFortitude"
local allyMarks = {}

local function allyMark(anchor, point, rel, x, y)
	local m = CreateFrame("Frame", nil, UIParent)
	m:SetSize(22, 22)
	m:SetFrameStrata("HIGH")
	if not pcall(m.SetPoint, m, point, anchor, rel, x, y) then
		m:Hide()
		return false
	end
	local t = m:CreateTexture(nil, "ARTWORK")
	t:SetAllPoints()
	t:SetTexture(ALLY_ICON)
	t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local b = m:CreateTexture(nil, "OVERLAY")
	b:SetPoint("TOPLEFT", -1, 1)
	b:SetPoint("BOTTOMRIGHT", 1, -1)
	b:SetColorTexture(T:RGB("accent"))
	b:SetDrawLayer("BACKGROUND")
	allyMarks[#allyMarks + 1] = m
	return true
end

local function clearAllyMarks()
	for _, m in ipairs(allyMarks) do
		m:ClearAllPoints()
		m:Hide()
	end
	allyMarks = {}
end

-- Cadres visibles qui montrent une unité (champ unit ou attribut « unit ») : le plus haut seulement (pas ses
-- morceaux qui portent la même unité). Rend { [unité] = { { frame, name } } }.
local function unitFrames()
	local out = {}
	local enum = _G.EnumerateFrames
	if type(enum) ~= "function" then return out end
	local function unitOf(f)
		local ok, u = pcall(function()
			return f.unit or (f.GetAttribute and f:GetAttribute("unit")) or nil
		end)
		if ok and type(u) == "string" and not (_G.issecretvalue and _G.issecretvalue(u)) then return u end
		return nil
	end
	local f, n = enum(), 0
	while f and n < 30000 do
		n = n + 1
		local okF, forbidden = pcall(f.IsForbidden, f)
		if okF and not forbidden then
			local u = unitOf(f)
			local okV, vis = pcall(f.IsVisible, f)
			if u and okV and vis then
				local okP, parent = pcall(f.GetParent, f)
				local pu = okP and parent and unitOf(parent)
				local okS, w, h = pcall(function() return f:GetWidth(), f:GetHeight() end)
				local okN, rawName = pcall(f.GetName, f)
				local name = okN and type(rawName) == "string" and rawName or nil
				-- ni les cadres d'Hydre, ni les barres de nom (vues à part)
				local skip = (name and name:find("^Hydre")) or u:find("^nameplate")
				if not skip and pu ~= u and okS and w > 30 and h > 12 then
					out[u] = out[u] or {}
					table.insert(out[u], { frame = f, name = name or "(sans nom)" })
				end
			end
		end
		f = enum(f)
	end
	return out
end

function Dev:ProbeAllies()
	if _G.InCombatLockdown() then
		Hydre:Print(L.PROBE_ALLIES_COMBAT)
		return
	end
	clearAllyMarks()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.allies = lines
	Hydre:Print(L.PROBE_ALLIES)
	local was = getCVar("nameplateShowFriendlyPlayers")
	if was ~= "1" then setCVar("nameplateShowFriendlyPlayers", "1") end
	local okI, inInstance, kind = call(_G.IsInInstance)
	out(lines, ("barres de nom alliées : %s (allumées pour l'essai) · instance : %s (%s)"):format(show(was),
		okI and show(inInstance) or "?", okI and show(kind) or "?"))
	-- membres : cible (joueur ami), toi, groupe
	local members = {}
	local function add(u)
		if not _G.UnitExists(u) then return end
		for _, m in ipairs(members) do
			local ok, same = call(_G.UnitIsUnit, m, u)
			if ok and same then return end
		end
		members[#members + 1] = u
	end
	local okT, friend = call(_G.UnitCanAssist, "player", "target")
	if _G.UnitExists("target") and _G.UnitIsPlayer("target") and okT and friend then add("target") end
	add("player")
	local raid = _G.IsInRaid and _G.IsInRaid()
	for i = 1, raid and 40 or 4 do add((raid and "raid" or "party") .. i) end
	if #members == 1 then out(lines, "pas de groupe : prends un joueur ami en cible pour voir sa barre de nom") end
	-- une seconde : le temps que les barres de nom alliées apparaissent
	Hydre:After(1, function()
		local frames = unitFrames()
		local NP = _G.C_NamePlate
		local placed = 0
		for _, u in ipairs(members) do
			local okN, name = call(_G.GetUnitName, u, true)
			local who = okN and show(name) or u
			-- barre de nom (pas la sienne : le jeu n'en montre pas au-dessus de soi)
			local plateText = "-"
			if u ~= "player" then
				local okP, plate = call(NP and NP.GetNamePlateForUnit, u)
				if not okP then
					plateText = "erreur"
				elseif not plate then
					plateText = "aucune (trop loin, cachée, ou pas permise ici)"
				else
					local okF, forbidden = pcall(plate.IsForbidden, plate)
					if okF and forbidden then
						plateText = "INTERDITE (le jeu la protège : rien ne peut s'y accrocher)"
					elseif allyMark(plate, "BOTTOM", "TOP", 0, 2) then
						plateText = "trouvée, icône posée au-dessus"
						placed = placed + 1
					else
						plateText = "trouvée, mais l'icône n'a pas pu s'y accrocher"
					end
				end
			end
			-- cadres de groupe : toutes les unités qui désignent ce membre
			local names = {}
			for unit, list in pairs(frames) do
				local okU, same = call(_G.UnitIsUnit, unit, u)
				if okU and same then
					for _, e in ipairs(list) do
						if allyMark(e.frame, "LEFT", "RIGHT", 4, 0) then placed = placed + 1 end
						names[#names + 1] = show(e.name) .. " (" .. unit .. ")"
					end
				end
			end
			out(lines, ("%s [%s] · barre de nom : %s · cadres : %s"):format(who, u, plateText,
				#names > 0 and table.concat(names, ", ") or "aucun"))
		end
		out(lines, ("%d icône(s) d'exemple posée(s), visibles %d s"):format(placed, ALLY_TEST))
		Hydre:After(ALLY_TEST, function()
			clearAllyMarks()
			if was and was ~= "1" then
				if _G.InCombatLockdown() then
					Hydre:AfterCombat(function() setCVar("nameplateShowFriendlyPlayers", was) end)
				else
					setCVar("nameplateShowFriendlyPlayers", was)
				end
			end
			Hydre:Print(L.PROBE_SAVED)
		end)
	end)
end

-- /hydre roles : essai de l'étape 4 des buffs (buffs selon le rôle, ROADMAP idée 10). Ce que Forever dit du rôle de
-- chaque membre du groupe : rôle choisi (UnitGroupRolesAssigned), tank principal / assistant désignés
-- (GetPartyAssignment), ligne du raid (GetRaidRosterInfo), tes rôles cochés dans la recherche de groupe. Rien changé.
function Dev:ProbeRoles()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.roles = lines
	Hydre:Print(L.PROBE_ROLES)
	local function has(name) return type(_G[name]) == "function" and "oui" or "non" end
	out(lines, ("fonctions : UnitGroupRolesAssigned %s · GetPartyAssignment %s · GetRaidRosterInfo %s · GetLFGRoles %s"
		.. " · UnitSetRole %s"):format(has("UnitGroupRolesAssigned"), has("GetPartyAssignment"),
		has("GetRaidRosterInfo"), has("GetLFGRoles"), has("UnitSetRole")))
	local okG, inGroup = call(_G.IsInGroup)
	local okR, inRaid = call(_G.IsInRaid)
	out(lines, ("en groupe : %s · en raid : %s · membres : %s"):format(okG and show(inGroup) or "?",
		okR and show(inRaid) or "?", show(select(2, call(_G.GetNumGroupMembers)))))
	local okL, leader, tank, healer, dps = call(_G.GetLFGRoles)
	if okL then
		out(lines, ("mes rôles (recherche de groupe) : chef %s · tank %s · soigneur %s · dégâts %s"):format(show(leader),
			show(tank), show(healer), show(dps)))
	end
	local okA, entry = call(_G.C_LFGList and _G.C_LFGList.GetActiveEntryInfo)
	if okA and type(entry) == "table" then
		out(lines, "ma demande LFG active : oui")
	end
	local units = { "player" }
	local raid = okR and inRaid == true
	if raid then
		for i = 1, 40 do units[#units + 1] = "raid" .. i end
	else
		for i = 1, 4 do units[#units + 1] = "party" .. i end
	end
	for i, u in ipairs(units) do
		if _G.UnitExists(u) then
			local okN, name = call(_G.GetUnitName, u, true)
			local _, cls = _G.UnitClass(u)
			local okRole, role = call(_G.UnitGroupRolesAssigned, u)
			local okT, mt = call(_G.GetPartyAssignment, "MAINTANK", u)
			local okM, ma = call(_G.GetPartyAssignment, "MAINASSIST", u)
			local okLd, lead = call(_G.UnitIsGroupLeader, u)
			local line = ("%s (%s) [%s] · rôle %s · tank principal %s · assistant %s · chef %s"):format(
				okN and show(name) or "?", show(cls), u, okRole and show(role) or "?", okT and show(mt) or "?",
				okM and show(ma) or "?", okLd and show(lead) or "?")
			if raid and u ~= "player" then
				local r = { call(_G.GetRaidRosterInfo, i - 1) }
				if r[1] then
					line = line .. (" · raid : groupe %s, rôle %s, rôle combat %s"):format(show(r[4]), show(r[11]),
						show(r[13]))
				end
			end
			out(lines, line)
		end
	end
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre bouclier : ce que le jeu laisse lire du Bouclier de foudre sur toi, hors combat et en combat (bouton des
-- buffs estompé quand il est là, 0.7.55). Lecture par n° de sort, par nom, puis tous les effets un par un. Rien changé.
local SHIELD_IDS = { 324, 325, 905, 945, 8134, 10431, 10432 }
function Dev:ProbeShield()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.shield = lines
	Hydre:Print(L.PROBE_SHIELD)
	local A = _G.C_UnitAuras
	local function sec(v) return _G.issecretvalue and _G.issecretvalue(v) and "secret" or "lisible" end
	out(lines, ("en combat : %s · GetPlayerAuraBySpellID %s · GetAuraDataBySpellName %s · GetAuraDataByIndex %s"):format(
		show(_G.InCombatLockdown()), show(A and A.GetPlayerAuraBySpellID ~= nil),
		show(A and A.GetAuraDataBySpellName ~= nil), show(A and A.GetAuraDataByIndex ~= nil)))
	for _, id in ipairs(SHIELD_IDS) do
		local ok, a = call(A and A.GetPlayerAuraBySpellID, id)
		if not ok then
			out(lines, ("  n° %d : erreur ou absent"):format(id))
		elseif a ~= nil then
			out(lines, ("  n° %d : %s (%s), charges %s (%s), fin %s"):format(id, show(type(a)), sec(a),
				type(a) == "table" and show(a.applications) or "?", type(a) == "table" and sec(a.applications) or "?",
				type(a) == "table" and show(a.expirationTime) or "?"))
		end
	end
	local okN, nameText = call(_G.C_Spell and _G.C_Spell.GetSpellName, 324)
	if okN and type(nameText) == "string" then
		local okB, b = call(A and A.GetAuraDataBySpellName, "player", nameText, "HELPFUL")
		out(lines, ("  par nom « %s » : %s (%s)"):format(nameText, okB and show(b ~= nil) or "erreur", okB and sec(b) or "?"))
	end
	local n = 0
	for i = 1, 40 do
		local ok, a = call(A and A.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not (ok and a ~= nil) then break end
		n = n + 1
		if i <= 8 then
			local t = type(a) == "table"
			out(lines, ("  effet %d : %s · n° %s (%s) · nom %s (%s)"):format(i, sec(a), t and show(a.spellId) or "?",
				t and sec(a.spellId) or "?", t and show(a.name) or "?", t and sec(a.name) or "?"))
		end
	end
	out(lines, ("effets lus : %d"):format(n))
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre candidats : ce que le jeu montre aux addons des candidatures à ton annonce (fenêtre des candidats, maquette
-- docs/maquette-lfg-candidats.png, 0.7.69). Pour chaque candidature : état, message, et pour chaque joueur nom, classe,
-- niveau, rôles ; « SECRET » quand le jeu le cache. Rien changé (ni invitation ni refus).
function Dev:ProbeApplicants()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.candidats = lines
	Hydre:Print(L.PROBE_CANDIDATS)
	local A = _G.C_LFGList
	local function has(name) return A and type(A[name]) == "function" and "oui" or "non" end
	local function sv(v)
		if _G.issecretvalue and _G.issecretvalue(v) then return "SECRET" end
		return show(v)
	end
	out(lines, ("fonctions : GetApplicants %s · GetApplicantInfo %s · GetApplicantMemberInfo %s · InviteApplicant %s"
		.. " · DeclineApplicant %s"):format(has("GetApplicants"), has("GetApplicantInfo"), has("GetApplicantMemberInfo"),
		has("InviteApplicant"), has("DeclineApplicant")))
	local okH, active = call(A and A.HasActiveEntryInfo)
	out(lines, ("annonce en ligne : %s"):format(okH and sv(active) or "?"))
	local okA, ids = call(A and A.GetApplicants)
	if not okA then
		out(lines, "GetApplicants : erreur")
		Hydre:Print(L.PROBE_SAVED)
		return
	end
	if _G.issecretvalue and _G.issecretvalue(ids) then
		out(lines, "liste des candidatures : SECRET")
		Hydre:Print(L.PROBE_SAVED)
		return
	end
	out(lines, ("candidatures : %d"):format(type(ids) == "table" and #ids or 0))
	for k, id in ipairs(type(ids) == "table" and ids or {}) do
		if k > 6 then break end
		local okI, raw = call(A.GetApplicantInfo, id)
		local t = okI and type(raw) == "table"
		local info = t and raw or {} --[[@as table]]
		out(lines, ("candidature %s : état %s · en attente %s · joueurs %s · nouvelle %s · message « %s »"):format(sv(id),
			t and sv(info.applicationStatus) or "?", t and sv(info.pendingApplicationStatus) or "?",
			t and sv(info.numMembers) or "?", t and sv(info.isNew) or "?", t and sv(info.comment) or "?"))
		local n = t and tonumber(info.numMembers) or 1
		for m = 1, math.min(n or 1, 5) do
			local r = { call(A.GetApplicantMemberInfo, id, m) }
			if r[1] then
				out(lines, ("   joueur %d : nom %s · classe %s · niv. %s · tank %s · soins %s · dégâts %s · rôle %s"):format(m,
					sv(r[2]), sv(r[3]), sv(r[5]), sv(r[8]), sv(r[9]), sv(r[10]), sv(r[11])))
			else
				out(lines, ("   joueur %d : erreur (%s)"):format(m, tostring(r[2])))
			end
		end
	end
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre deliste : pourquoi un objet n'est pas proposé dans le panneau Désenchanter (demande du joueur, 0.7.67 : objets
-- fabriqués, équipés puis rangés). Pour chaque objet vert, bleu ou violet des sacs : ce que le jeu en dit (qualité,
-- sorte, niveau, lié) et ce qu'en fait le panneau (gardé, niveau d'Enchantement requis, proposé). Rien changé.
function Dev:ProbeDisenchantList()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.deliste = lines
	Hydre:Print(L.PROBE_DELISTE)
	local C, CI = _G.C_Container, _G.C_Item
	local P = Hydre.SavoirFaire
	local UI, DE = P and P.DisenchantUI, P and P.Disenchant
	local c = Hydre.Data:Current()
	local prof = c and c.professions and c.professions[L.SF_ENCHANTING]
	out(lines, ("Enchantement : %s"):format(prof and show(prof.rank) or "non"))
	local n = 0
	for bag = 0, 5 do
		local okS, slots = call(C and C.GetContainerNumSlots, bag)
		for slot = 1, (okS and tonumber(slots) or 0) do
			local okI, info = call(C.GetContainerItemInfo, bag, slot)
			if okI and type(info) == "table" and info.itemID and (tonumber(info.quality) or 0) >= 2 then
				local okT, _, _, _, _, _, classID = call(CI and CI.GetItemInfoInstant, info.itemID)
				local okL, ilvl = call(CI and CI.GetDetailedItemLevelInfo, info.hyperlink or info.itemID)
				n = n + 1
				out(lines, ("sac %d case %d : %s · n° %s · qualité %s · sorte %s · niv. d'objet %s · lié %s"):format(bag, slot,
					show(info.hyperlink), show(info.itemID), show(info.quality), okT and show(classID) or "?",
					okL and show(ilvl) or "?", show(info.isBound)))
			end
		end
	end
	out(lines, ("%d objet(s) vert(s) ou mieux dans les sacs"):format(n))
	if UI and UI.ReadBags and DE then
		local db = Hydre.DB:ModuleSettings("savoirfaire") or {}
		local okR, items = pcall(UI.ReadBags)
		if not okR then
			out(lines, "lecture du panneau : erreur (" .. tostring(items) .. ")")
		else
			local list = DE:List(items, prof and prof.rank or nil, db.deKeep or {}, db.deRare)
			out(lines, ("panneau : %d objet(s) lus, %d gardé(s) dans la liste"):format(#items, #list))
			for i, it in ipairs(list) do
				if i > 20 then break end
				out(lines, ("  %d. %s · requis %s · faisable %s · à garder %s · lié %s"):format(i, show(it.link), show(it.req),
					show(it.ok), show(it.kept), show(it.bound)))
			end
		end
	else
		out(lines, "module Métiers coupé : pas de panneau")
	end
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre buffsgroupe : pourquoi le bouton des buffs ne propose que soi en donjon (demande du joueur, 0.7.66). Pour
-- chaque membre du groupe : ce que le jeu dit de lui (présent, mort, connecté, aidable, nom, classe, niveau, effets
-- lisibles, portée), puis la file calculée par le module Buffs (s'il est actif). Rien changé.
function Dev:ProbeBuffsGroup()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.buffsgroupe = lines
	Hydre:Print(L.PROBE_BUFFSGROUPE)
	local function sv(fn, ...)
		local ok, v = call(fn, ...)
		if not ok then return "erreur" end
		if _G.issecretvalue and _G.issecretvalue(v) then return "SECRET" end
		return show(v)
	end
	local okI, inInst, kind = call(_G.IsInInstance)
	out(lines, ("en instance : %s (%s) · en combat : %s · en raid : %s"):format(okI and show(inInst) or "?",
		okI and show(kind) or "?", show(_G.InCombatLockdown()), sv(_G.IsInRaid)))
	local raid = select(2, call(_G.IsInRaid)) == true
	local units = { "player" }
	for i = 1, raid and 40 or 4 do units[#units + 1] = (raid and "raid" or "party") .. i end
	local A = _G.C_UnitAuras
	for _, u in ipairs(units) do
		if select(2, call(_G.UnitExists, u)) then
			local nAuras, nSecret = 0, 0
			for i = 1, 40 do
				local ok, a = call(A and A.GetAuraDataByIndex, u, i, "HELPFUL")
				if not (ok and a ~= nil) then break end
				nAuras = nAuras + 1
				if (_G.issecretvalue and _G.issecretvalue(a)) or (type(a) == "table" and _G.issecretvalue
					and _G.issecretvalue(a.spellId)) then
					nSecret = nSecret + 1
				end
			end
			out(lines, ("%s : nom %s · classe %s · niv. %s · mort %s · connecté %s · aidable %s · visible %s"):format(u,
				sv(_G.GetUnitName, u, true), sv(function(x) return select(2, _G.UnitClass(x)) end, u), sv(_G.UnitLevel, u),
				sv(_G.UnitIsDeadOrGhost, u), sv(_G.UnitIsConnected, u), sv(_G.UnitCanAssist, "player", u),
				sv(_G.UnitIsVisible, u)))
			out(lines, ("   effets : %d (dont %d secrets) · portée (sort 1459, Intelligence) %s · portée (sort 1243, Mot de"
				.. " pouvoir : Robustesse) %s"):format(nAuras, nSecret,
				sv(_G.C_Spell and _G.C_Spell.IsSpellInRange, 1459, u), sv(_G.C_Spell and _G.C_Spell.IsSpellInRange, 1243, u)))
		end
	end
	local B = Hydre.Buffs and Hydre.Buffs.Button
	if B and B.Compute then
		local ok, q, us, all = pcall(B.Compute, B)
		if not ok then
			out(lines, "file des buffs : erreur (" .. tostring(q) .. ")")
		else
			out(lines, ("module Buffs : %d unité(s) gardée(s), %d buff(s) à donner, %d à portée"):format(#(us or {}),
				#(all or {}), #(q or {})))
			for _, x in ipairs(us or {}) do
				out(lines, ("   unité %s (%s) : %s, %s"):format(show(x.unit), show(x.kind), show(x.name), show(x.class)))
			end
			for i, e in ipairs(all or {}) do
				if i > 10 then break end
				out(lines, ("   buff %s sur %s (%s)"):format(show(e.key), show(e.name), show(e.unit)))
			end
		end
	else
		out(lines, "module Buffs coupé : pas de file")
	end
	Hydre:Print(L.PROBE_SAVED)
end

-- /hydre lfgliste : peut-on inscrire son groupe (ou soi seul) dans la recherche du jeu ? (ROADMAP idée 18, 0.7.62)
-- Deux essais, chacun retiré 3 s après : 1. dans la commande tapée (comme un clic) ; 2. lancé par une minuterie, sans
-- clic. Écrit pour chacun si l'annonce est apparue, si le jeu a bloqué l'appel, et si le retrait a marché. Rien
-- d'autre n'est changé ; si une annonce est déjà en cours, l'essai ne fait rien.
local LISTE_OWNER = "Hydre.Dev.lfgliste"
function Dev:ProbeLFGListing()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.lfgliste = lines
	Hydre:Print(L.PROBE_LFGLISTE)
	local A = _G.C_LFGList
	local function has(name) return A and type(A[name]) == "function" and "oui" or "non" end
	out(lines, ("fonctions : CreateListing %s · RemoveListing %s · UpdateListing %s · HasActiveEntryInfo %s"
		.. " · GetActiveEntryInfo %s"):format(has("CreateListing"), has("RemoveListing"), has("UpdateListing"),
		has("HasActiveEntryInfo"), has("GetActiveEntryInfo")))
	if has("CreateListing") == "non" then
		out(lines, "pas de CreateListing : inscription impossible")
		Hydre:Print(L.PROBE_SAVED)
		return
	end
	local function active()
		local ok, v = call(A.HasActiveEntryInfo)
		return ok and v == true
	end
	if active() then
		out(lines, "une annonce est déjà en cours : retire-la puis relance l'essai")
		Hydre:Print(L.PROBE_SAVED)
		return
	end
	local okG, inGroup = call(_G.IsInGroup)
	local okL, lead = call(_G.UnitIsGroupLeader, "player")
	out(lines, ("en groupe : %s · chef : %s"):format(okG and show(inGroup) or "?", okL and show(lead) or "?"))
	-- un donjon de la catégorie Donjons (2), sinon de la première catégorie
	local okC, cats = call(A.GetAvailableCategories)
	local cat
	for _, c in ipairs(okC and type(cats) == "table" and cats or {}) do
		if c == 2 or not cat then cat = c end
	end
	local okA, acts = call(A.GetAvailableActivities, cat)
	local act = okA and type(acts) == "table" and acts[1]
	if not act then
		out(lines, "aucun donjon disponible : inscription impossible")
		Hydre:Print(L.PROBE_SAVED)
		return
	end
	out(lines, ("donjon d'essai : n° %s (catégorie %s)"):format(show(act), show(cat)))
	local step = "?"
	Hydre:On("ADDON_ACTION_BLOCKED", LISTE_OWNER, function(addon, fn)
		out(lines, ("[%s] BLOQUÉE par le jeu (ADDON_ACTION_BLOCKED) : %s, %s"):format(step, show(addon), show(fn)))
	end)
	Hydre:On("ADDON_ACTION_FORBIDDEN", LISTE_OWNER, function(addon, fn)
		out(lines, ("[%s] INTERDITE par le jeu (ADDON_ACTION_FORBIDDEN) : %s, %s"):format(step, show(addon), show(fn)))
	end)
	Hydre:On("LFG_LIST_ACTIVE_ENTRY_UPDATE", LISTE_OWNER, function(created)
		out(lines, ("[%s] annonce mise à jour (LFG_LIST_ACTIVE_ENTRY_UPDATE, %s)"):format(step, show(created)))
	end)
	-- forme récente (une table) ; forme ancienne (n° du donjon, niveau d'objet...) si la première est refusée
	local function create()
		local ok, res = pcall(A.CreateListing, { activityIDs = { act } })
		if ok then return ("table : sans erreur Lua, rend %s"):format(show(res)) end
		local ok2, res2 = pcall(A.CreateListing, act, 0, 0, false, false)
		return ("table : erreur Lua (%s) ; forme ancienne : %s"):format(tostring(res),
			ok2 and ("sans erreur Lua, rend " .. show(res2)) or ("erreur Lua (" .. tostring(res2) .. ")"))
	end
	local function check(name, after)
		Hydre:After(3, function()
			step = name
			out(lines, ("[%s] annonce en cours : %s"):format(name, active() and "OUI (ACCEPTÉE)" or "non"))
			local ok, err = call(A.RemoveListing)
			out(lines, ("[%s] retrait : %s"):format(name, ok and "sans erreur Lua" or ("erreur Lua (" .. tostring(err) .. ")")))
			Hydre:After(2, function()
				out(lines, ("[%s] après le retrait, annonce en cours : %s"):format(name, active() and "OUI" or "non"))
				after()
			end)
		end)
	end
	-- 1. dans la commande tapée
	step = "commande"
	out(lines, "[commande] " .. create())
	check("commande", function()
		-- 2. par une minuterie, sans clic
		step = "minuterie"
		out(lines, "[minuterie] " .. create())
		check("minuterie", function()
			for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "LFG_LIST_ACTIVE_ENTRY_UPDATE" }) do
				Hydre:Off(e, LISTE_OWNER)
			end
			out(lines, "fin de l'essai")
			Hydre:Print(L.PROBE_SAVED)
		end)
	end)
end

-- /hydre lfgauto : une recherche de groupe lancée 3 s après la commande, sans clic (actualisation automatique du LFG,
-- demande du joueur, 0.7.59). Écrit si le jeu l'a acceptée (résultats reçus) ou bloquée (ADDON_ACTION_BLOCKED /
-- FORBIDDEN). Une seule recherche, première catégorie du jeu, tous ses donjons.
local PROBE_OWNER = "Hydre.Dev.lfgauto"
function Dev:ProbeLFGAuto()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.lfgauto = lines
	Hydre:Print(L.PROBE_LFGAUTO)
	local A = _G.C_LFGList
	local okC, cats = call(A and A.GetAvailableCategories)
	local cat = okC and type(cats) == "table" and cats[1]
	if not cat then
		out(lines, "aucune catégorie : recherche impossible")
		Hydre:Print(L.PROBE_SAVED)
		return
	end
	local okA, acts = call(A.GetAvailableActivities, cat)
	acts = okA and type(acts) == "table" and acts or {}
	out(lines, ("catégorie %s, %d donjon(s) ; recherche dans 3 s, sans clic..."):format(show(cat), #acts))
	local function stop()
		for _, e in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "LFG_LIST_SEARCH_RESULTS_RECEIVED",
			"LFG_LIST_SEARCH_FAILED" }) do
			Hydre:Off(e, PROBE_OWNER)
		end
	end
	Hydre:On("ADDON_ACTION_BLOCKED", PROBE_OWNER, function(addon, fn)
		out(lines, ("BLOQUÉE par le jeu (ADDON_ACTION_BLOCKED) : %s, %s"):format(show(addon), show(fn)))
	end)
	Hydre:On("ADDON_ACTION_FORBIDDEN", PROBE_OWNER, function(addon, fn)
		out(lines, ("INTERDITE par le jeu (ADDON_ACTION_FORBIDDEN) : %s, %s"):format(show(addon), show(fn)))
	end)
	Hydre:On("LFG_LIST_SEARCH_RESULTS_RECEIVED", PROBE_OWNER, function()
		local okR, n = call(A.GetSearchResults)
		out(lines, ("ACCEPTÉE : résultats reçus (%s)"):format(okR and show(n) or "?"))
	end)
	Hydre:On("LFG_LIST_SEARCH_FAILED", PROBE_OWNER, function(reason)
		out(lines, ("recherche ratée (LFG_LIST_SEARCH_FAILED) : %s"):format(show(reason)))
	end)
	Hydre:After(3, function()
		local ok, err = pcall(A.Search, cat, 0, 0, nil, false, nil, acts)
		out(lines, ("appel : %s%s"):format(ok and "sans erreur Lua" or "erreur Lua", ok and "" or (" (" .. tostring(err) .. ")")))
		Hydre:After(6, function()
			stop()
			out(lines, "fin de l'essai")
			Hydre:Print(L.PROBE_SAVED)
		end)
	end)
end


-- /hydre heritage : comment le jeu ouvre la fenêtre « Suivi de la progression » (points d'héritage, touche Y), pour un
-- raccourci du micro-menu (0.7.139) : action liée à Y, boutons du micro-menu du jeu, cadres dont le nom y fait penser ;
-- puis les cadres posés sur l'écran qui apparaissent quand le joueur appuie sur Y (8 s). Rien changé.
function Dev:ProbeHeritage()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.heritage = lines
	local okA, action = call(_G.GetBindingAction, "Y")
	out(lines, ("touche Y : %s"):format(okA and show(action) or "erreur"))
	local okK, k1, k2 = call(_G.GetBindingKey, okA and action or "")
	out(lines, ("touches de cette action : %s, %s"):format(okK and show(k1) or "?", okK and show(k2) or "?"))
	local micro, named = {}, {}
	for name, v in pairs(_G) do
		if type(name) == "string" and type(v) == "table" then
			if name:find("MicroButton$") then micro[#micro + 1] = name end
			local low = name:lower()
			if (low:find("legacy") or low:find("heritage") or low:find("progress") or low:find("heirloom"))
				and not low:find("bar") then
				named[#named + 1] = name
			end
		end
	end
	table.sort(micro)
	table.sort(named)
	out(lines, "boutons du micro-menu du jeu : " .. table.concat(micro, ", "))
	for i = 1, math.min(#named, 60) do
		local v = _G[named[i]]
		local ok, kind = pcall(function() return v.GetObjectType and v:GetObjectType() or type(v) end)
		out(lines, ("  nom : %s (%s)"):format(named[i], ok and show(kind) or "?"))
	end
	local function shownTop()
		local set = {}
		local ok, kids = pcall(function() return { _G.UIParent:GetChildren() } end)
		if ok then
			for _, f in ipairs(kids) do
				local okS, shown, name = pcall(function() return f:IsShown(), f:GetName() end)
				if okS and shown then set[f] = name or "?" end
			end
		end
		return set
	end
	local before = shownTop()
	Hydre:Print(L.PROBE_HERITAGE)
	Hydre:After(8, function()
		local after = shownTop()
		for f, name in pairs(after) do
			if not before[f] then out(lines, ("apparu après Y : %s"):format(show(name))) end
		end
		out(lines, "fin de l'essai")
		Hydre:Print(L.PROBE_SAVED)
	end)
end

-- /hydre reparation (0.7.144) : ce que Forever rend pour la durabilité et le coût des réparations : par emplacement
-- porté et dans les sacs (durabilité, coût lu dans les données d'infobulle), coût de « Tout réparer » chez un marchand.
-- À faire une fois n'importe où, puis une fois chez un marchand qui répare (fenêtre ouverte).
function Dev:ProbeRepair()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	local okShop, shop = call(_G.CanMerchantRepair)
	Hydre.db.probe[(okShop and shop) and "repairShop" or "repair"] = lines -- chez le marchand : relevé à part
	local TI = _G.C_TooltipInfo
	local function tipCost(fn, ...)
		local ok, data = call(TI and fn, ...)
		if not (ok and type(data) == "table") then return "pas de données" end
		local found = {}
		for k, v in pairs(data) do
			if type(k) == "string" and k:lower():find("repair") then found[#found + 1] = k .. "=" .. show(v) end
		end
		return #found > 0 and table.concat(found, ", ") or "aucun champ « repair »"
	end
	local sum, n = 0, 0
	out(lines, "-- porté")
	for slot = 1, 19 do
		local okD, cur, max = call(_G.GetInventoryItemDurability, slot)
		if okD and cur and max then
			local okL, link = call(_G.GetInventoryItemLink, "player", slot)
			out(lines, ("  emplacement %d : %s / %s · %s · %s"):format(slot, show(cur), show(max),
				okL and show(link) or "?", tipCost(TI and TI.GetInventoryItem, "player", slot)))
			if type(cur) == "number" and type(max) == "number" and max > 0 then
				sum, n = sum + cur / max, n + 1
			end
		end
	end
	out(lines, ("  moyenne : %s %% sur %d objets"):format(n > 0 and math.floor(sum / n * 100) or "?", n))
	out(lines, "-- sacs")
	local CC = _G.C_Container
	local seen = 0
	for bag = 0, 4 do
		local okN, slots = call(CC and CC.GetContainerNumSlots, bag)
		for slot = 1, (okN and tonumber(slots) or 0) do
			local okD, cur, max = call(CC.GetContainerItemDurability, bag, slot)
			if okD and cur and max and seen < 8 then
				seen = seen + 1
				out(lines, ("  sac %d/%d : %s / %s · %s"):format(bag, slot, show(cur), show(max),
					tipCost(TI and TI.GetBagItem, bag, slot)))
			end
		end
	end
	out(lines, "-- marchand")
	local okC, can = call(_G.CanMerchantRepair)
	out(lines, ("  CanMerchantRepair : %s"):format(okC and show(can) or "absente"))
	local okR, cost, need = call(_G.GetRepairAllCost)
	out(lines, ("  GetRepairAllCost : %s, %s"):format(okR and show(cost) or "absente", okR and show(need) or ""))
	out(lines, ("  évènement UPDATE_INVENTORY_DURABILITY : %s"):format(show(pcall(function()
		local f = _G.CreateFrame("Frame")
		f:RegisterEvent("UPDATE_INVENTORY_DURABILITY")
		f:UnregisterAllEvents()
	end))))
	Hydre:Print(L.PROBE_REPAIR)
end

-- /hydre auctionator : Auctionator est-il là, et que donne-t-il aux autres addons (Auctionator.API.v1) ? Liste ses
-- fonctions, lit le prix de quelques objets courants, crée une liste d'achat d'essai « Hydre · essai » (à regarder
-- à l'hôtel des ventes, onglet Achats d'Auctionator). Relevé gardé dans HydreDB.probe.auctionator (puis /reload).
-- Rien de copié d'Auctionator : ses fonctions publiques seulement, appelées en jeu.
function Dev:ProbeAuctionator()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.auctionator = lines
	local A = _G.Auctionator
	local loaded = _G.C_AddOns and _G.C_AddOns.IsAddOnLoaded and select(2, pcall(_G.C_AddOns.IsAddOnLoaded, "Auctionator"))
	out(lines, ("Auctionator chargé : %s · table globale : %s"):format(show(loaded), type(A)))
	local api = type(A) == "table" and type(A.API) == "table" and A.API.v1
	if type(api) ~= "table" then
		out(lines, "pas d'Auctionator.API.v1")
		Hydre:Print(L.PROBE_AUCTIONATOR)
		return
	end
	local names = {}
	for k, v in pairs(api) do names[#names + 1] = k .. (type(v) == "function" and "()" or (" = " .. show(v))) end
	table.sort(names)
	out(lines, "API v1 : " .. table.concat(names, ", "))
	local ME = "Hydre"
	-- prix connus d'Auctionator (son dernier relevé) : Étoffe de lin, Étoffe de laine, Minerai de cuivre, Viande de loup
	for _, id in ipairs({ 2589, 2592, 2770, 2672 }) do
		local name = select(2, call(_G.C_Item and _G.C_Item.GetItemNameByID, id))
		local okP, price = call(api.GetAuctionPriceByItemID, ME, id)
		local okA, age = call(api.GetAuctionAgeByItemID, ME, id)
		out(lines, ("  %d %s : prix %s%s · âge %s"):format(id, show(name), okP and show(price) or "erreur ",
			okP and "" or show(price), okA and show(age) or "?"))
	end
	-- liste d'achat d'essai : recherches exactes, avec la quantité voulue si Auctionator la prend. Les noms d'objets
	-- arrivent du serveur un peu plus tard (nil au premier essai) : demandés d'abord, liste faite une seconde après.
	local items = { { 2589, 20 }, { 2770, 10 }, { 2592, 5 } }
	for _, t in ipairs(items) do call(_G.C_Item and _G.C_Item.RequestLoadItemDataByID, t[1]) end
	Hydre:After(1.5, function()
		local terms = {}
		for _, t in ipairs(items) do
			local name = select(2, call(_G.C_Item and _G.C_Item.GetItemNameByID, t[1]))
			if type(name) == "string" then
				local okS, s = call(api.ConvertToSearchString, ME, { searchString = name, isExact = true, quantity = t[2] })
				terms[#terms + 1] = okS and type(s) == "string" and s or ('"' .. name .. '"')
				out(lines, ("  recherche : %s (%s)"):format(terms[#terms], okS and "ConvertToSearchString" or
					("à la main, " .. show(s))))
			else
				out(lines, ("  %d : nom toujours inconnu"):format(t[1]))
			end
		end
		local okL, err = call(api.CreateShoppingList, ME, "Hydre · essai", terms)
		out(lines, ("CreateShoppingList (%d recherches) : %s %s"):format(#terms, show(okL), okL and "" or show(err)))
		local okG, got = call(api.GetShoppingListItems, ME, "Hydre · essai")
		if okG and type(got) == "table" then
			local parts = {}
			for i, v in ipairs(got) do parts[i] = show(v) end
			out(lines, ("GetShoppingListItems : %d · %s"):format(#got, table.concat(parts, " | ")))
		else
			out(lines, "GetShoppingListItems : " .. show(got))
		end
		Hydre:Print(L.PROBE_AUCTIONATOR)
	end)
end

-- /hydre plaques : comment sont faites les barres de nom visibles (celles du jeu, ou d'un addon comme Platynator) :
-- pour chaque barre de nom d'un joueur allié, sa place à l'écran et ses cadres enfants (nom, taille, haut, montré).
-- Sert à poser les icônes du module Buffs au-dessus de la barre vraiment visible. Relevé : HydreDB.probe.plates.
function Dev:ProbePlates()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.plates = lines
	local P = _G.Platynator
	local keys = {}
	if type(P) == "table" then
		for k in pairs(P) do keys[#keys + 1] = tostring(k) end
		table.sort(keys)
	end
	out(lines, ("Platynator : %s %s"):format(type(P), table.concat(keys, ", ")))
	local NP = _G.C_NamePlate
	local okA, plates = call(NP and NP.GetNamePlates)
	out(lines, ("barres de nom visibles : %s"):format(okA and type(plates) == "table" and #plates or "?"))
	local function desc(f)
		local okN, name = pcall(f.GetName, f)
		local okT, typ = pcall(f.GetObjectType, f)
		local okS, shown = pcall(f.IsShown, f)
		local okW, w, h = pcall(f.GetSize, f)
		local okP, top = pcall(f.GetTop, f)
		local okB, bottom = pcall(f.GetBottom, f)
		local okC, cx = pcall(f.GetCenter, f)
		return ("%s %s montré %s · %s x %s · haut %s bas %s centre x %s"):format(okT and show(typ) or "?",
			okN and show(name) or "?", okS and show(shown) or "?", okW and show(w and math.floor(w)) or "?",
			okW and show(h and math.floor(h)) or "?", okP and show(top and math.floor(top)) or "?",
			okB and show(bottom and math.floor(bottom)) or "?", okC and show(cx and math.floor(cx)) or "?")
	end
	local seen = 0
	for idx, plate in ipairs(okA and type(plates) == "table" and plates or {}) do
		if seen >= 4 then break end
		seen = seen + 1
		local okF, forbidden = pcall(plate.IsForbidden, plate)
		local token = plate.namePlateUnitToken
		local uf = plate.UnitFrame
		local ufUnit = type(uf) == "table" and uf.unit or nil
		local unit = token or ufUnit
		out(lines, ("-- barre %d : interdite %s · namePlateUnitToken %s · UnitFrame.unit %s"):format(idx,
			okF and show(forbidden) or "?", show(token), show(ufUnit)))
		if unit then
			out(lines, ("  %s · ami %s · joueur %s"):format(show(select(2, call(_G.UnitName, unit))),
				show(select(2, call(_G.UnitIsFriend, "player", unit))), show(select(2, call(_G.UnitIsPlayer, unit)))))
		end
		if okF and not forbidden then
			out(lines, "  barre : " .. desc(plate))
			local okK, kids = pcall(function() return { plate:GetChildren() } end)
			for _, k in ipairs(okK and kids or {}) do
				out(lines, "    enfant : " .. desc(k))
				local okG, grand = pcall(function() return { k:GetChildren() } end)
				for i, g in ipairs(okG and grand or {}) do
					if i > 6 then break end
					out(lines, "      petit-enfant : " .. desc(g))
				end
			end
		end
	end
	local api = type(P) == "table" and type(P.API) == "table" and P.API
	if api then
		local names = {}
		for k, v in pairs(api) do names[#names + 1] = tostring(k) .. (type(v) == "function" and "()" or "") end
		table.sort(names)
		out(lines, "Platynator.API : " .. table.concat(names, ", "))
	end
	if seen == 0 then out(lines, "aucun joueur allié avec une barre de nom lisible : se mettre près d'autres joueurs") end
	Hydre:Print(L.PROBE_PLATES)
end

-- /hydre deprix : vendre ou désenchanter ? Essai avant la maquette (idée 11 de la ROADMAP). Avec Auctionator : prix des
-- poussières, essences et éclats ; puis, pour chaque objet que le panneau Désenchanter propose, son prix à l'hôtel
-- des ventes et sa valeur désenchantée selon Auctionator (par numéro et par lien : un objet « de l'ours » a le même
-- numéro que ses variantes), à côté de l'estimation d'Hydre et du prix du marchand. Rien lancé ni changé. Relevé :
-- HydreDB.probe.deprix.
function Dev:ProbeDisenchantPrice()
	local lines = {}
	Hydre.db.probe = Hydre.db.probe or {}
	Hydre.db.probe.deprix = lines
	local A = _G.Auctionator
	local api = type(A) == "table" and type(A.API) == "table" and A.API.v1
	if type(api) ~= "table" then
		out(lines, "pas d'Auctionator.API.v1")
		Hydre:Print(L.PROBE_DEPRIX)
		return
	end
	local function ask(name, arg)
		if type(api[name]) ~= "function" then return "absente" end
		if arg == nil then return "-" end
		local ok, v = call(api[name], "Hydre", arg)
		if not ok then return "erreur " .. show(v) end
		return show(v)
	end
	local CI = _G.C_Item
	out(lines, "-- matériaux : n° nom · prix HV · âge (jours)")
	for _, id in ipairs({ 10940, 11083, 11137, 11176, 16204, 10938, 10939, 10998, 11082, 11134, 11135, 11174, 11175,
		16202, 16203, 10978, 11084, 11138, 11139, 11177, 11178, 14343, 14344, 20725 }) do
		local okN, name = call(CI and CI.GetItemNameByID, id)
		out(lines, ("  %d %s · %s · %s"):format(id, okN and show(name) or "?", ask("GetAuctionPriceByItemID", id),
			ask("GetAuctionAgeByItemID", id)))
	end
	local S = Hydre.SavoirFaire
	local UI, DE = S and S.DisenchantUI, S and S.Disenchant
	if not (UI and UI.ReadBags and DE) then
		out(lines, "module Métiers coupé : pas d'objets lus")
		Hydre:Print(L.PROBE_DEPRIX)
		return
	end
	local okR, items = pcall(UI.ReadBags)
	if not okR then
		out(lines, "lecture des sacs : erreur (" .. tostring(items) .. ")")
		items = {}
	end
	-- estimation d'Hydre : résultat principal de sa table, quantité moyenne, au prix d'Auctionator
	local function estimate(r)
		local price = r and Hydre.AH:Price(r.id)
		return price and math.floor(price * DE:Avg(r) + 0.5) or nil
	end
	out(lines, ("-- objets des sacs : %d"):format(#items))
	for _, it in ipairs(items) do
		local main, second = DE:Result(it.ilvl, it.quality, it.weapon)
		out(lines, ("  %s · n° %d · qualité %s · niv. d'objet %s · arme %s · lié %s · marchand %s"):format(show(it.link), it.id,
			show(it.quality), show(it.ilvl), show(it.weapon), show(it.bound), show(it.price)))
		out(lines, ("    HV : par n° %s · par lien %s · âge %s"):format(ask("GetAuctionPriceByItemID", it.id),
			ask("GetAuctionPriceByItemLink", it.link), ask("GetAuctionAgeByItemID", it.id)))
		out(lines, ("    désenchanté, Auctionator : par n° %s · par lien %s"):format(ask("GetDisenchantPriceByItemID", it.id),
			ask("GetDisenchantPriceByItemLink", it.link)))
		out(lines, ("    désenchanté, Hydre : surtout %d x %s-%s = %s · sinon %s"):format(main.id, show(main.min), show(main.max),
			show(estimate(main)), second and ("%d x %s-%s = %s"):format(second.id, show(second.min), show(second.max),
				show(estimate(second))) or "-"))
	end
	if #items == 0 then out(lines, "aucun objet vert ou mieux à désenchanter dans les sacs") end
	Hydre:Print(L.PROBE_DEPRIX)
end
