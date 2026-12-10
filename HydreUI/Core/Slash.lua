-- HydreUI : commande /hydreui (raccourci /hui) : seule, ouvre ou ferme la fenêtre de réglages.
local UI = _G.HydreUI
local L = UI.L

local strtrim, strlower = _G.strtrim, _G.strlower

local function printList()
	local E = UI.Elements
	if #E.list == 0 then
		UI:Print(L.SLASH_NO_ELEMENT)
		return
	end
	UI:Print(L.SLASH_ELEMENTS)
	for _, el in ipairs(E.list) do
		UI:Print("%s (%s) : %s", el.name or el.key, el.key, E:StateText(el.key))
	end
end

local function printHelp()
	UI:Print(L.SLASH_HELP_TITLE)
	UI:Print(L.SLASH_HELP_WINDOW)
	UI:Print(L.SLASH_HELP_LIST)
	UI:Print(L.SLASH_HELP_CENTER)
	UI:Print(L.SLASH_HELP_EDIT)
	UI:Print(L.SLASH_HELP_ON)
	UI:Print(L.SLASH_HELP_OFF)
	UI:Print(L.SLASH_HELP_VERSION)
	UI:Print(L.SLASH_HELP_HELP)
end

local function switch(typed, on)
	local E = UI.Elements
	local key -- clé tapée sans tenir compte des majuscules
	for _, el in ipairs(E.list) do
		if strlower(el.key) == typed then key = el.key end
	end
	if not key then
		UI:Print(L.SLASH_UNKNOWN_ELEMENT, typed or "")
		return
	end
	local needReload = E:Set(key, on)
	UI:Print("%s : %s", E:Get(key).name or key, E:StateText(key))
	if needReload then UI:Print(L.RELOAD_NEEDED) end
end

---------------------------------------------------------------------------
-- /hui vie : ce que le jeu laisse lire de la vie et de la ressource (toi, ta cible, sa cible), hors combat et en
-- combat, avant de dessiner les cadres d'unité (docs/maquette-ui-cadres.png) : valeur lisible ou « secrète », calcul
-- possible (pourcentage, seuil des 25 %), barre et texte qui l'acceptent quand même. Rien n'est changé. Les lignes
-- sont gardées dans la sauvegarde (HydreUIDB.probe.vie, une liste hors combat et une en combat).
---------------------------------------------------------------------------
local function isSecret(v)
	return _G.issecretvalue and _G.issecretvalue(v) and true or false
end

local function show(v)
	if isSecret(v) then return "SECRET" end
	if type(v) == "table" then return "{table}" end
	return tostring(v)
end

-- Appel protégé : « absent », « erreur » ou la valeur.
local function try(fn, ...)
	if type(fn) ~= "function" then return "absent" end
	local ok, v = pcall(fn, ...)
	if not ok then return "erreur" end
	return v
end

local probeBar, probeText
local function probeLife()
	local combat = _G.InCombatLockdown() and true or false
	local lines = {}
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.vie = type(UI.db.probe.vie) == "table" and UI.db.probe.vie or {}
	UI.db.probe.vie[combat and "combat" or "horsCombat"] = lines
	local function out(line)
		lines[#lines + 1] = line
		UI:Print(line)
	end
	UI:Print(L.PROBE_LIFE)
	local function has(name) return type(_G[name]) == "function" and "oui" or "non" end
	out(("en combat : %s · version %s"):format(show(combat), UI.version))
	out(("fonctions : UnitHealthPercent %s · UnitHealthMissing %s · UnitGetIncomingHeals %s · GetComboPoints %s"
		.. " · issecretvalue %s · C_CurveUtil %s"):format(has("UnitHealthPercent"), has("UnitHealthMissing"),
		has("UnitGetIncomingHeals"), has("GetComboPoints"), has("issecretvalue"), show(_G.C_CurveUtil ~= nil)))

	if not probeBar then
		probeBar = _G.CreateFrame("StatusBar", nil, _G.UIParent) -- jamais montrés : seulement pour l'essai
		probeBar:Hide()
		probeText = probeBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	end

	for _, unit in ipairs({ "player", "target", "targettarget" }) do
		if not _G.UnitExists(unit) then
			out(("%s : absent"):format(unit))
		else
			local hp, hpMax = try(_G.UnitHealth, unit), try(_G.UnitHealthMax, unit)
			local pw, pwMax = try(_G.UnitPower, unit), try(_G.UnitPowerMax, unit)
			out(("%s : nom %s · niv. %s · classe %s · %s · combat %s · mort %s · réaction %s · joueur %s"):format(unit,
				show(try(_G.UnitName, unit)), show(try(_G.UnitLevel, unit)), show(select(3, pcall(_G.UnitClass, unit))),
				show(try(_G.UnitClassification, unit)), show(try(_G.UnitAffectingCombat, unit)),
				show(try(_G.UnitIsDeadOrGhost, unit)), show(try(_G.UnitReaction, unit, "player")),
				show(try(_G.UnitIsPlayer, unit))))
			out(("   vie %s / %s · pourcentage du jeu %s · manque %s · soins en route %s"):format(show(hp), show(hpMax),
				show(try(_G.UnitHealthPercent, unit)), show(try(_G.UnitHealthMissing, unit)),
				show(try(_G.UnitGetIncomingHeals, unit))))
			out(("   ressource %s / %s · type %s"):format(show(pw), show(pwMax), show(try(_G.UnitPowerType, unit))))
			-- calculs dont les cadres ont besoin : pourcentage, seuil des 25 %, dégâts récents (différence)
			local okDiv, pct = pcall(function() return hp / hpMax end)
			local okCmp = pcall(function() return hp < hpMax * 0.25 end)
			local okSub = pcall(function() return hpMax - hp end)
			out(("   calcul : pourcentage %s · seuil des 25 %% %s · différence %s"):format(
				okDiv and ("possible (" .. show(pct) .. ")") or "refusé", okCmp and "possible" or "refusé",
				okSub and "possible" or "refusé"))
			-- même secrète, la valeur passe-t-elle dans une barre et un texte ?
			local okRange = pcall(probeBar.SetMinMaxValues, probeBar, 0, hpMax)
			local okBar = pcall(probeBar.SetValue, probeBar, hp)
			local okText = pcall(probeText.SetText, probeText, hp)
			local okFmt = pcall(probeText.SetFormattedText, probeText, "%s / %s", hp, hpMax)
			out(("   barre : bornes %s · valeur %s · texte %s · texte « %%s / %%s » %s"):format(
				okRange and "acceptées" or "refusées", okBar and "acceptée" or "refusée", okText and "accepté" or "refusé",
				okFmt and "accepté" or "refusé"))
		end
	end
	-- 0.2.2 : courbes du jeu (C_CurveUtil) : le jeu calcule lui-même, sur une valeur secrète, un pourcentage (texte
	-- « 85 % ») ou une couleur (rouge sous 25 %) qu'un addon passe tel quel à une barre ou un texte.
	local CU, CC = _G.C_CurveUtil, _G.CurveConstants
	local keys = {}
	for k in pairs(type(CU) == "table" and CU or {}) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	out(("C_CurveUtil : %s"):format(#keys > 0 and table.concat(keys, ", ") or "vide"))
	keys = {}
	for k in pairs(type(CC) == "table" and CC or {}) do keys[#keys + 1] = tostring(k) end
	table.sort(keys)
	out(("CurveConstants : %s"):format(#keys > 0 and table.concat(keys, ", ") or "absent"))
	local E = _G.Enum or {}
	local function enumKeys(t)
		local list = {}
		for k in pairs(type(t) == "table" and t or {}) do list[#list + 1] = tostring(k) end
		table.sort(list)
		return #list > 0 and table.concat(list, ", ") or "absent"
	end
	out(("Enum.LuaCurveType : %s · Enum.StatusBarInterpolation : %s"):format(enumKeys(E.LuaCurveType),
		enumKeys(E.StatusBarInterpolation)))
	local unit = _G.UnitExists("target") and "target" or "player"
	-- pourcentage de 0 à 100 donné par le jeu
	local scale = type(CC) == "table" and CC.ScaleTo100
	local p100 = scale ~= nil and try(_G.UnitHealthPercent, unit, true, scale) or "pas de ScaleTo100"
	local okP = pcall(probeText.SetFormattedText, probeText, "%d %%", p100)
	out(("%s : pourcentage sur 100 %s · texte « %%d %%%% » %s"):format(unit, show(p100), okP and "accepté" or "refusé"))
	-- couleur : rouge sous 25 %, sinon blanc
	local okC, curve = pcall(function()
		local c = CU.CreateColorCurve()
		if c.SetType and E.LuaCurveType and E.LuaCurveType.Step then c:SetType(E.LuaCurveType.Step) end
		c:AddPoint(0, _G.CreateColor(1, 0.4, 0.4, 1))
		c:AddPoint(0.25, _G.CreateColor(1, 1, 1, 1))
		return c
	end)
	out(("courbe de couleur : %s"):format(okC and "créée" or ("refusée (" .. tostring(curve) .. ")")))
	if okC then
		local col = try(_G.UnitHealthPercent, unit, true, curve)
		out(("   couleur rendue : %s"):format(show(col)))
		if type(col) == "table" or isSecret(col) then
			local okRGB, r, g, b = pcall(function() return col:GetRGB() end)
			out(("   GetRGB %s (%s, %s, %s)"):format(okRGB and "possible" or "refusé", show(r), show(g), show(b)))
			if okRGB then
				local tex = probeBar:CreateTexture()
				local okV = pcall(tex.SetVertexColor, tex, r, g, b)
				local okS = pcall(probeBar.SetStatusBarColor, probeBar, r, g, b)
				out(("   couleur posée : texture %s · barre %s"):format(okV and "acceptée" or "refusée",
					okS and "acceptée" or "refusée"))
			end
		end
	end
	-- valeur glissée en douceur (dégâts récents) et nombres « 2 480 »
	local interp = E.StatusBarInterpolation and (E.StatusBarInterpolation.ExponentialEaseOut
		or E.StatusBarInterpolation.Immediate)
	local hp = try(_G.UnitHealth, unit)
	local okI = interp ~= nil and pcall(probeBar.SetValue, probeBar, hp, interp)
	out(("barre glissée en douceur : %s"):format(interp == nil and "absent" or (okI and "acceptée" or "refusée")))
	local big = try(_G.BreakUpLargeNumbers, hp)
	local abbr = try(_G.AbbreviateNumbers, hp)
	out(("nombres : BreakUpLargeNumbers %s · AbbreviateNumbers %s · texte %s"):format(show(big), show(abbr),
		pcall(probeText.SetText, probeText, big) and "accepté" or "refusé"))
	local combo = try(_G.GetComboPoints, "player", "target")
	local Enum = _G.Enum
	local comboPower = Enum and Enum.PowerType and try(_G.UnitPower, "player", Enum.PowerType.ComboPoints) or "absent"
	out(("points de combo : GetComboPoints %s · UnitPower %s"):format(show(combo), show(comboPower)))
	UI:Print(L.PROBE_SAVED)
end

---------------------------------------------------------------------------
-- /hui focus (HydreUI 0.6.2) : la focalisation existe-t-elle sur WoW Forever (unité « focus », cadre du jeu,
-- évènement), et que laisse lire le jeu des barres d'incantation (toi, ta cible, ta focalisation) ? Avant de dessiner
-- les sous-rubriques Focalisation et Barre d'incantation (docs/maquette-ui-cadres-sous-pages.png). Rien n'est
-- changé. Gardé dans la sauvegarde (HydreUIDB.probe.focus).
---------------------------------------------------------------------------
-- Sort en cours d'une unité : les 10 valeurs du jeu (nom, texte, icône, début, fin, métier, n°, ininterruptible, sort).
local function castLines(unit, out)
	for _, fn in ipairs({ "UnitCastingInfo", "UnitChannelInfo" }) do
		local res = { pcall(_G[fn] or error, unit) }
		if not res[1] then
			out(("   %s : erreur"):format(fn))
		elseif res[2] == nil then
			out(("   %s : rien en cours"):format(fn))
		else
			local vals = {}
			for i = 2, math.min(#res, 11) do vals[#vals + 1] = show(res[i]) end
			out(("   %s : %s"):format(fn, table.concat(vals, " | ")))
		end
	end
end

-- 0.6.3 : le sort n'est « en cours » qu'un instant après /cast (la ligne suivante d'une macro arrive trop tôt) ;
-- pendant 2 minutes après /hui focus, chaque sort qui commence (toi, ta cible, ta focalisation) est relevé à son début
-- (trois par unité au plus), puis le relevé s'arrête tout seul.
local CAST_UNITS = { player = true, target = true, focus = true }
local castWatch
local function watchCasts(out)
	castWatch = castWatch or _G.CreateFrame("Frame")
	local seen = {}
	castWatch:UnregisterAllEvents()
	for _, ev in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_INTERRUPTED",
		"UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }) do
		pcall(castWatch.RegisterEvent, castWatch, ev)
	end
	castWatch:SetScript("OnEvent", function(_, event, unit)
		if not CAST_UNITS[unit] then return end
		seen[unit] = (seen[unit] or 0) + 1
		if seen[unit] > 3 then return end
		out(("%s · %s · en combat %s"):format(event, unit, show(_G.InCombatLockdown() and true or false)))
		castLines(unit, out)
	end)
	local token = {}
	castWatch.token = token
	_G.C_Timer.After(120, function()
		if castWatch.token ~= token then return end
		castWatch:UnregisterAllEvents()
		UI:Print(L.PROBE_FOCUS_END)
	end)
end

local function probeFocus()
	local lines = {}
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.focus = lines
	local function out(line)
		lines[#lines + 1] = line
		UI:Print(line)
	end
	UI:Print(L.PROBE_FOCUS)
	local function has(name) return type(_G[name]) == "function" and "oui" or "non" end
	local function frame(name)
		local f = _G[name]
		if type(f) ~= "table" then return "absent" end
		local okS, shown = pcall(f.IsShown, f)
		local okP, parent = pcall(f.GetParent, f)
		local pName = okP and parent and parent.GetName and parent:GetName() or "?"
		return ("là (montré %s, parent %s)"):format(okS and show(shown) or "?", tostring(pName))
	end
	out(("version %s · en combat %s"):format(UI.version, show(_G.InCombatLockdown() and true or false)))
	out(("fonctions : FocusUnit %s · ClearFocus %s · UnitCastingInfo %s · UnitChannelInfo %s · GetNetStats %s"):format(
		has("FocusUnit"), has("ClearFocus"), has("UnitCastingInfo"), has("UnitChannelInfo"), has("GetNetStats")))
	out(("cadres du jeu : FocusFrame %s · FocusFrameToT %s"):format(frame("FocusFrame"), frame("FocusFrameToT")))
	out(("barres du jeu : PlayerCastingBarFrame %s · CastingBarFrame %s · TargetFrameSpellBar %s · FocusFrameSpellBar %s")
		:format(frame("PlayerCastingBarFrame"), frame("CastingBarFrame"), frame("TargetFrameSpellBar"),
		frame("FocusFrameSpellBar")))
	-- évènements : le jeu les connaît-il ? (inscription essayée sur un cadre à nous, puis retirée)
	local probe = _G.CreateFrame("Frame")
	local evs = {}
	for _, ev in ipairs({ "PLAYER_FOCUS_CHANGED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START",
		"UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "UNIT_SPELLCAST_DELAYED",
		"UNIT_SPELLCAST_EMPOWER_START" }) do
		local ok = pcall(probe.RegisterEvent, probe, ev)
		evs[#evs + 1] = ev .. " " .. (ok and "oui" or "non")
	end
	probe:UnregisterAllEvents()
	out("évènements : " .. table.concat(evs, " · "))
	for _, unit in ipairs({ "focus", "focustarget", "player", "target" }) do
		local okE, exists = pcall(_G.UnitExists, unit)
		if not okE then
			out(("%s : unité refusée par le jeu"):format(unit))
		elseif not exists then
			out(("%s : personne"):format(unit))
		else
			out(("%s : nom %s · niv. %s · vie %s / %s · ressource %s / %s"):format(unit,
				show(try(_G.GetUnitName, unit, true)), show(try(_G.UnitLevel, unit)), show(try(_G.UnitHealth, unit)),
				show(try(_G.UnitHealthMax, unit)), show(try(_G.UnitPower, unit)), show(try(_G.UnitPowerMax, unit))))
		end
		if okE and exists and unit ~= "focustarget" then castLines(unit, out) end
	end
	local okN, _, _, home, world = pcall(_G.GetNetStats or error)
	out(("latence : %s"):format(okN and (show(home) .. " ms / " .. show(world) .. " ms") or "absente"))
	UI:Print(L.PROBE_SAVED)
	watchCasts(out)
	UI:Print(L.PROBE_FOCUS_WATCH)
end

---------------------------------------------------------------------------
-- /hui cout (0.11.0) : pourquoi le coût du sort en gris ne se voit pas. Pendant 2 minutes, à chaque sort que tu
-- commences : le sort (UnitCastingInfo), ce que le jeu donne de son coût, ta ressource, et ce que ton cadre en a fait
-- (HydreUIPlayerFrame.costWhy). Gardé dans la sauvegarde (HydreUIDB.probe.cout). Rien n'est changé.
---------------------------------------------------------------------------
local costWatch
local function probeCost()
	local lines = {}
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.cout = lines
	local function out(line)
		lines[#lines + 1] = line
		UI:Print(line)
	end
	UI:Print(L.PROBE_COST)
	local C = _G.C_Spell
	out(("version %s · C_Spell.GetSpellPowerCost %s · GetSpellPowerCost %s · UnitPowerPercent %s"):format(UI.version,
		show(C and C.GetSpellPowerCost ~= nil), show(_G.GetSpellPowerCost ~= nil), show(_G.UnitPowerPercent ~= nil)))
	costWatch = costWatch or _G.CreateFrame("Frame")
	local seen = 0
	costWatch:UnregisterAllEvents()
	costWatch:RegisterEvent("UNIT_SPELLCAST_START")
	costWatch:SetScript("OnEvent", function(_, _, unit)
		if unit ~= "player" then return end
		seen = seen + 1
		if seen > 4 then return end
		local res = { pcall(_G.UnitCastingInfo, "player") }
		out(("sort : %s · n° %s · en combat %s"):format(show(res[2]), show(res[10]),
			show(_G.InCombatLockdown() and true or false)))
		local fn = (C and C.GetSpellPowerCost) or _G.GetSpellPowerCost
		local ok, costs = pcall(fn or error, res[10])
		if not ok then
			out("   coût : refusé")
		elseif type(costs) ~= "table" then
			out("   coût : " .. show(costs))
		else
			out(("   coût : %d entrée(s)"):format(#costs))
			for i, c in ipairs(costs) do
				local keys = {}
				for k, v in pairs(c) do keys[#keys + 1] = tostring(k) .. "=" .. show(v) end
				table.sort(keys)
				out(("   %d. %s"):format(i, table.concat(keys, " ")))
			end
		end
		out(("   ressource : type %s · %s / %s"):format(show(try(_G.UnitPowerType, "player")),
			show(try(_G.UnitPower, "player")), show(try(_G.UnitPowerMax, "player"))))
		-- ce que ton cadre en a fait (un instant plus tard : après son propre traitement de l'évènement)
		_G.C_Timer.After(0.05, function()
			local f = _G.HydreUIPlayerFrame
			out("   cadre : " .. tostring(f and f.costWhy or "pas de cadre HydreUI"))
		end)
	end)
	local token = {}
	costWatch.token = token
	_G.C_Timer.After(120, function()
		if costWatch.token ~= token then return end
		costWatch:UnregisterAllEvents()
		UI:Print(L.PROBE_FOCUS_END)
	end)
	UI:Print(L.PROBE_COST_WATCH)
end

-- Relevé des icônes de groupe (0.12.0) : ce que le jeu rend pour toi et ta cible, et ce qu'en font les cadres.
local function probeGroup()
	local lines = {}
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.groupe = lines
	local function out(line)
		lines[#lines + 1] = line
		UI:Print(line)
	end
	UI:Print(L.PROBE_GROUP)
	out(("version %s · en groupe %s · en raid %s · en combat %s"):format(UI.version, show(try(_G.IsInGroup)),
		show(try(_G.IsInRaid)), show(_G.InCombatLockdown() and true or false)))
	for _, unit in ipairs({ "player", "target" }) do
		out(("%s : existe %s · marque %s · chef %s · rôle %s · JcJ %s · JcJ libre %s"):format(unit,
			show(try(_G.UnitExists, unit)), show(try(_G.GetRaidTargetIndex, unit)),
			show(try(_G.UnitIsGroupLeader, unit)), show(try(_G.UnitGroupRolesAssigned, unit)),
			show(try(_G.UnitIsPVP, unit)), show(try(_G.UnitIsPVPFreeForAll, unit))))
	end
	for _, name in ipairs({ "HydreUIPlayerFrame", "HydreUITargetFrame" }) do
		local f = _G[name]
		local box = f and f.iconBox
		if not (box and box.raid) then
			out(name .. " : pas de pastilles")
		else
			local parts = {}
			for _, key in ipairs({ "rank", "leader", "role", "pvp", "raid" }) do
				local b = box[key]
				local w, h = b:GetSize()
				parts[#parts + 1] = ("%s %s %dx%d %s"):format(key, b:IsShown() and "montré" or "caché", w or 0, h or 0,
					tostring(b.icon:GetTexture()))
			end
			out(name .. " : " .. table.concat(parts, " · "))
		end
	end
end

-- Relevé de la menace (avant la maquette) : ce que le jeu laisse lire, hors combat puis à chaque changement de
-- menace en combat (six relevés au plus, pendant 3 minutes).
local threatWatch
local function probeThreat()
	local lines = {}
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.menace = lines
	local function out(line)
		lines[#lines + 1] = line
		UI:Print(line)
	end
	local function all(fn, ...)
		if type(fn) ~= "function" then return "absent" end
		local res = { pcall(fn, ...) }
		if not res[1] then return "erreur" end
		local parts = {}
		for i = 2, math.max(2, #res) do parts[#parts + 1] = show(res[i]) end
		return table.concat(parts, ", ")
	end
	local function read(why)
		out(("%s · en combat %s · cible %s · ennemie %s · la cible te vise %s"):format(why,
			show(_G.InCombatLockdown() and true or false), show(try(_G.UnitExists, "target")),
			show(try(_G.UnitCanAttack, "player", "target")), show(try(_G.UnitIsUnit, "targettarget", "player"))))
		out("   UnitThreatSituation(player) : " .. all(_G.UnitThreatSituation, "player"))
		out("   UnitThreatSituation(player, target) : " .. all(_G.UnitThreatSituation, "player", "target"))
		out("   UnitDetailedThreatSituation(player, target) : " .. all(_G.UnitDetailedThreatSituation, "player", "target"))
		out("   UnitThreatPercentageOfLead(player, target) : " .. all(_G.UnitThreatPercentageOfLead, "player", "target"))
		out("   UnitThreatSituation(pet, target) : " .. all(_G.UnitThreatSituation, "pet", "target"))
		out("   GetThreatStatusColor(3) : " .. all(_G.GetThreatStatusColor, 3))
	end
	UI:Print(L.PROBE_THREAT)
	out(("version %s · UnitThreatSituation %s · UnitDetailedThreatSituation %s · GetThreatStatusColor %s"):format(
		UI.version, show(_G.UnitThreatSituation ~= nil), show(_G.UnitDetailedThreatSituation ~= nil),
		show(_G.GetThreatStatusColor ~= nil)))
	read("maintenant")
	threatWatch = threatWatch or _G.CreateFrame("Frame")
	local seen = 0
	threatWatch:UnregisterAllEvents()
	for _, ev in ipairs({ "UNIT_THREAT_SITUATION_UPDATE", "UNIT_THREAT_LIST_UPDATE" }) do
		pcall(threatWatch.RegisterEvent, threatWatch, ev)
	end
	threatWatch:SetScript("OnEvent", function(_, event, unit)
		if seen >= 6 then return end
		seen = seen + 1
		read(("%s (%s)"):format(event, show(unit)))
	end)
	local token = {}
	threatWatch.token = token
	_G.C_Timer.After(180, function()
		if threatWatch.token ~= token then return end
		threatWatch:UnregisterAllEvents()
		UI:Print(L.PROBE_FOCUS_END)
	end)
	UI:Print(L.PROBE_THREAT_WATCH)
end

-- Relevé de l'état des joueurs (avant la maquette « déconnecté ou mort ») : connecté, mort, fantôme... pour ta
-- cible et ton groupe, maintenant puis à chaque changement (huit relevés au plus, pendant 5 minutes).
local stateWatch
local function probeState()
	local lines = {}
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.etat = lines
	local function out(line)
		lines[#lines + 1] = line
		UI:Print(line)
	end
	local function read(why)
		out(("%s · en combat %s · en groupe %s"):format(why, show(_G.InCombatLockdown() and true or false),
			show(try(_G.IsInGroup))))
		for _, unit in ipairs({ "target", "party1", "party2", "party3", "party4" }) do
			if try(_G.UnitExists, unit) == true then
				out(("   %s : joueur %s · connecté %s · mort %s · fantôme %s · mort ou fantôme %s · feinte %s · absent %s · vie %s")
					:format(unit, show(try(_G.UnitIsPlayer, unit)), show(try(_G.UnitIsConnected, unit)),
						show(try(_G.UnitIsDead, unit)), show(try(_G.UnitIsGhost, unit)),
						show(try(_G.UnitIsDeadOrGhost, unit)), show(try(_G.UnitIsFeignDeath, unit)),
						show(try(_G.UnitIsAFK, unit)), show(try(_G.UnitHealth, unit))))
			end
		end
	end
	UI:Print(L.PROBE_STATE)
	out(("version %s · UnitIsConnected %s · UnitIsGhost %s · UnitIsFeignDeath %s"):format(UI.version,
		show(_G.UnitIsConnected ~= nil), show(_G.UnitIsGhost ~= nil), show(_G.UnitIsFeignDeath ~= nil)))
	read("maintenant")
	stateWatch = stateWatch or _G.CreateFrame("Frame")
	local seen = 0
	stateWatch:UnregisterAllEvents()
	for _, ev in ipairs({ "UNIT_CONNECTION", "PLAYER_TARGET_CHANGED", "UNIT_FLAGS", "GROUP_ROSTER_UPDATE" }) do
		pcall(stateWatch.RegisterEvent, stateWatch, ev)
	end
	stateWatch:SetScript("OnEvent", function(_, event, unit)
		if event == "UNIT_FLAGS" and not (unit == "target" or (type(unit) == "string" and unit:find("^party"))) then
			return
		end
		if seen >= 8 then return end
		seen = seen + 1
		read(("%s (%s)"):format(event, show(unit)))
	end)
	local token = {}
	stateWatch.token = token
	_G.C_Timer.After(300, function()
		if stateWatch.token ~= token then return end
		stateWatch:UnregisterAllEvents()
		UI:Print(L.PROBE_FOCUS_END)
	end)
	UI:Print(L.PROBE_STATE_WATCH)
end

local COMMANDS = {
	[""] = function() UI.Window:Toggle() end,
	liste = printList,
	list = printList,
	centrer = function()
		UI.Window:ResetPosition()
		UI:Print(L.SLASH_CENTERED)
	end,
	center = function()
		UI.Window:ResetPosition()
		UI:Print(L.SLASH_CENTERED)
	end,
	version = function() UI:Print(L.SLASH_VERSION, UI.version) end,
	help = printHelp,
	aide = printHelp,
	vie = probeLife,
	life = probeLife,
	focus = probeFocus,
	focalisation = probeFocus,
	cout = probeCost,
	cost = probeCost,
	groupe = probeGroup,
	menace = probeThreat,
	etat = probeState,
	state = probeState,
	threat = probeThreat,
	group = probeGroup,
	edit = function() UI.Edit:Toggle() end,
	edition = function() UI.Edit:Toggle() end,
	on = function(arg) switch(arg, true) end,
	off = function(arg) switch(arg, false) end,
}

_G.SLASH_HYDREUI1 = "/hydreui"
_G.SLASH_HYDREUI2 = "/hui"
_G.SlashCmdList.HYDREUI = function(text)
	text = strtrim(text or "")
	local cmd, arg = text:match("^(%S*)%s*(.-)$")
	cmd = strlower(cmd or "")
	local fn = COMMANDS[cmd]
	if fn then
		fn(strlower(arg or ""))
	else
		printHelp()
	end
end
