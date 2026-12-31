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
-- Relevé des familiers (plaques de nom) : ce que le jeu laisse lire sur ta cible et sur ton familier.
local function probePet()
	local lines = {}
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.familier = lines
	local function out(line)
		lines[#lines + 1] = line
		UI:Print(line)
	end
	local C = _G.C_CVar
	local getCVar = C and C.GetCVar or _G.GetCVar
	UI:Print(L.PROBE_PET)
	for _, cvar in ipairs({ "nameplateShowFriendlyPets", "nameplateShowEnemyPets", "nameplateShowFriendlyGuardians",
		"nameplateShowFriendlyTotems", "nameplateShowFriendlyMinions", "nameplateShowEnemyMinions",
		"UnitNameFriendlyPetName", "UnitNameEnemyPetName", "UnitNameFriendlyGuardianName", "UnitNameFriendlyTotemName" }) do
		out(("   CVar %s : %s"):format(cvar, show(try(getCVar, cvar))))
	end
	for _, cvar in ipairs({ "nameplateMotion", "nameplateMaxDistance", "nameplateShowAll", "nameplateShowFriendlyNPCs",
		"nameplateShowFriendlyPlayers", "nameplateShowEnemies" }) do
		out(("   CVar %s : %s"):format(cvar, show(try(getCVar, cvar))))
	end
	-- PNJ amis : HydreUI a-t-il changé la CVar (valeur d'avant notée) ? essai d'écriture, puis relecture
	local saved = UI.db.cvars and UI.db.cvars.plaques
	out(("   notée par HydreUI : %s"):format(show(saved and saved.nameplateShowFriendlyNPCs)))
	local set = C and C.SetCVar or _G.SetCVar
	local ok, err = pcall(set, "nameplateShowFriendlyNPCs", "1")
	out(("   essai nameplateShowFriendlyNPCs = 1 : %s %s · relu %s · en combat %s"):format(show(ok), show(err),
		show(try(getCVar, "nameplateShowFriendlyNPCs")), show(_G.InCombatLockdown() and true or false)))
	for _, unit in ipairs({ "target", "pet" }) do
		out(("%s · existe %s · joueur %s · UnitIsUnit(pet) %s · UnitIsOtherPlayersPet %s · UnitPlayerControlled %s"):format(
			unit, show(try(_G.UnitExists, unit)), show(try(_G.UnitIsPlayer, unit)), show(try(_G.UnitIsUnit, unit, "pet")),
			show(try(_G.UnitIsOtherPlayersPet, unit)), show(try(_G.UnitPlayerControlled, unit))))
		out(("   UnitIsBattlePetCompanion %s · UnitIsBattlePet %s · famille %s · classification %s"):format(
			show(try(_G.UnitIsBattlePetCompanion, unit)), show(try(_G.UnitIsBattlePet, unit)),
			show(try(_G.UnitCreatureFamily, unit)), show(try(_G.UnitClassification, unit))))
		out(("   type %s · GUID %s · plaque %s"):format(show(try(_G.UnitCreatureType, unit)), show(try(_G.UnitGUID, unit)),
			show(_G.C_NamePlate and try(_G.C_NamePlate.GetNamePlateForUnit, unit) and true or false)))
	end
end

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

-- Relevé des effets (avant l'élément Buffs et débuffs) : ce que le jeu laisse lire et afficher des effets de toi et
-- de ta cible, hors combat puis en combat ; quelles pièces d'interface acceptent les valeurs secrètes.
local auraWatch, auraTest
local AURA_FIELDS = { "auraInstanceID", "spellId", "name", "icon", "duration", "expirationTime", "applications",
	"dispelName", "isFromPlayerOrPlayerPet", "sourceUnit", "isHelpful", "isHarmful" }
local function probeAuras()
	local lines = {}
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.effets = lines
	local function out(line)
		lines[#lines + 1] = line
		UI:Print(line)
	end
	local A = _G.C_UnitAuras or {}
	local function fields(a)
		if isSecret(a) then return "effet SECRET" end
		if type(a) ~= "table" then return "effet " .. show(a) end
		local parts = {}
		for _, k in ipairs(AURA_FIELDS) do
			local ok, v = pcall(function() return a[k] end)
			parts[#parts + 1] = k .. "=" .. (ok and show(v) or "erreur")
		end
		return table.concat(parts, " ")
	end
	-- pièces d'interface : acceptent-elles ce que le jeu rend ?
	local function widgets(unit, a, id)
		if not auraTest then
			auraTest = _G.CreateFrame("Frame", nil, _G.UIParent)
			auraTest:SetSize(1, 1)
			auraTest.tex = auraTest:CreateTexture()
			auraTest.text = auraTest:CreateFontString(nil, "OVERLAY", "GameFontNormal")
			auraTest.cd = _G.CreateFrame("Cooldown", nil, auraTest, "CooldownFrameTemplate")
		end
		local icon = type(a) == "table" and not isSecret(a) and select(2, pcall(function() return a.icon end)) or nil
		local okT = pcall(auraTest.tex.SetTexture, auraTest.tex, icon)
		local okD, dur = pcall(A.GetAuraDuration, unit, id)
		local okC = okD and pcall(auraTest.cd.SetCooldownFromDurationObject, auraTest.cd, dur)
		local okN, cnt = pcall(A.GetAuraApplicationDisplayCount, unit, id, 2)
		local okS = okN and pcall(auraTest.text.SetText, auraTest.text, cnt)
		local okE, has = pcall(A.DoesAuraHaveExpirationTime, unit, id)
		out(("      icône » texture %s · durée %s (%s) » recharge %s · charges « %s » » texte %s · a une fin %s"):format(
			okT and "oui" or "non", okD and show(type(dur)) or "erreur", okD and show(dur) or "-",
			okC and "oui" or "non", okN and show(cnt) or "erreur", okS and "oui" or "non", okE and show(has) or "erreur"))
	end
	-- boutons des cadres du jeu (remplis par le jeu, même en combat) : ce qu'on en lit
	local function button(b)
		local function txt(fs)
			if not (fs and fs.GetText) then return "-" end
			local ok, v = pcall(fs.GetText, fs)
			return ok and show(v) or "erreur"
		end
		local okI, icon = pcall(function() return b.Icon:GetTexture() end)
		local okC, cd = pcall(function() return b.Cooldown and b.Cooldown:IsShown() end)
		local info = b.buttonInfo
		local infoText = "-"
		if isSecret(info) then
			infoText = "SECRET"
		elseif type(info) == "table" then
			infoText = ("n° %s · icône %s · charges %s · fin %s"):format(show(info.auraInstanceID), show(info.texture),
				show(info.count), show(info.expirationTime))
		end
		out(("      bouton : icône %s · durée « %s » · charges « %s » · recharge %s · infos %s"):format(
			okI and show(icon) or "erreur", txt(b.Duration), txt(b.Count), okC and show(cd) or "erreur", infoText))
	end
	local function gameFrames()
		local hooks = UI.probeAuraHooks or {}
		for _, name in ipairs({ "BuffFrame", "DebuffFrame" }) do
			local fr = _G[name]
			if not fr then
				out("   " .. name .. " : absent")
			else
				local shown, list = 0, {}
				for _, b in ipairs(fr.auraFrames or {}) do
					if b.Icon and b.Icon.GetTexture and b:IsShown() then
						shown = shown + 1
						if #list < 3 then list[#list + 1] = b end
					end
				end
				out(("   %s : visible %s · boutons montrés %d · mises à jour %d"):format(name, show(fr:IsVisible()), shown,
					hooks[name] or 0))
				for _, b in ipairs(list) do button(b) end
			end
		end
		local tf = _G.TargetFrame
		if tf then
			-- où le cadre de cible du jeu range ses effets (champs « aura », « buff », « debuff »)
			local keys = {}
			for k, v in pairs(tf) do
				if type(k) == "string" and (k:lower():find("aura") or k:lower():find("buff")) then
					keys[#keys + 1] = k .. "=" .. type(v)
				end
			end
			table.sort(keys)
			out("   TargetFrame, champs : " .. (#keys > 0 and table.concat(keys, " ") or "aucun"))
		end
		-- conteneur des effets du cadre de cible du jeu (rangé par HydreUI) : rempli quand même ?
		local okG, box = pcall(function() return tf and tf.GetAuraContainer and tf:GetAuraContainer() end)
		if tf and okG and box then
			local kids, shown, list = { box:GetChildren() }, 0, {}
			for _, b in ipairs(kids) do
				if b:IsShown() and b.Icon then
					shown = shown + 1
					if #list < 2 then list[#list + 1] = b end
				end
			end
			local okP, protected = pcall(box.IsProtected, box)
			out(("   TargetFrame, conteneur : enfants %d · montrés %d · visible %s · protégé %s · parent %s · mises à jour %d"):format(
				#kids, shown, show(box:IsVisible()), okP and show(protected) or "erreur",
				show(box:GetParent() and box:GetParent():GetName()), hooks.TargetFrame or 0))
			for _, b in ipairs(list) do button(b) end
		elseif tf then
			out("   TargetFrame, conteneur : " .. (okG and "aucun" or "erreur"))
		end
		-- toutes les icônes montrées dans le cadre de cible du jeu, où qu'elles soient rangées (4 niveaux)
		if tf then
			local found, where = 0, {}
			local function scan(fr, path, depth)
				if depth > 4 then return end
				for _, c in ipairs({ fr:GetChildren() }) do
					local key
					for k, v in pairs(fr) do
						if type(k) == "string" and not isSecret(v) and v == c then key = k break end
					end
					local here = path .. "." .. (key or c:GetObjectType())
					if c.Icon and c:IsShown() then
						found = found + 1
						if #where < 3 then where[#where + 1] = c end
						if found == 1 then out("   TargetFrame, première icône : " .. here) end
					end
					scan(c, here, depth + 1)
				end
			end
			pcall(scan, tf, "TargetFrame", 1)
			out(("   TargetFrame, icônes montrées : %d · mises à jour %d"):format(found, hooks.TargetFrame or 0))
			for _, b in ipairs(where) do button(b) end
		end
		if tf and tf.auraPools then
			out(("   TargetFrame : montré %s · visible %s · mises à jour %d"):format(show(tf:IsShown()), show(tf:IsVisible()),
				hooks.TargetFrame or 0))
			for _, tpl in ipairs({ "TargetBuffFrameTemplate", "TargetDebuffFrameTemplate" }) do
				local okP, pool = pcall(tf.auraPools.GetPool, tf.auraPools, tpl)
				if okP and pool then
					local n, first = 0, nil
					for fr in pool:EnumerateActive() do
						n = n + 1
						first = first or fr
					end
					out(("   %s : actifs %d"):format(tpl, n))
					if first then button(first) end
				end
			end
		end
	end
	local function read(why)
		out(("%s · en combat %s · cible %s"):format(why, show(_G.InCombatLockdown() and true or false),
			show(try(_G.UnitExists, "target"))))
		local okE, err = pcall(A.GetUnitAuras, "player", "HELPFUL")
		if not okE then out("   message : " .. tostring(err):sub(1, 160)) end
		gameFrames()
		for _, unit in ipairs({ "player", "target" }) do
			if try(_G.UnitExists, unit) == true then
				for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
					local okI, ids = pcall(A.GetUnitAuraInstanceIDs, unit, filter)
					local nIds = okI and type(ids) == "table" and not isSecret(ids) and #ids or nil
					local okU, list = pcall(A.GetUnitAuras, unit, filter)
					local nList = okU and type(list) == "table" and not isSecret(list) and #list or nil
					local okX, first = pcall(A.GetAuraDataByIndex, unit, 1, filter)
					out(("   %s %s : identifiants %s (%s) · GetUnitAuras %s (%s) · GetAuraDataByIndex(1) %s"):format(unit,
						filter, okI and show(nIds or ids) or "erreur", okI and (isSecret(ids) and "SECRET" or type(ids)) or "-",
						okU and show(nList or list) or "erreur", okU and (isSecret(list) and "SECRET" or type(list)) or "-",
						okX and (isSecret(first) and "SECRET" or type(first)) or "erreur"))
					if nList and nList > 0 then
						for i = 1, math.min(2, nList) do out("      " .. i .. ". " .. fields(list[i])) end
					elseif okX and (isSecret(first) or first ~= nil) then
						out("      1. " .. fields(first))
					end
					if nIds and nIds > 0 then
						local id = ids[1]
						local okB, byId = pcall(A.GetAuraDataByAuraInstanceID, unit, id)
						out(("      par identifiant (%s) : %s"):format(show(id), okB and fields(byId) or "erreur"))
						widgets(unit, okB and byId or nil, id)
					end
				end
			end
		end
	end
	UI:Print(L.PROBE_AURAS)
	if not UI.probeAuraHooks then
		local hooks = {}
		UI.probeAuraHooks = hooks
		local function count(key) return function() hooks[key] = (hooks[key] or 0) + 1 end end
		if _G.BuffFrame and _G.BuffFrame.Update then _G.hooksecurefunc(_G.BuffFrame, "Update", count("BuffFrame")) end
		if _G.DebuffFrame and _G.DebuffFrame.Update then _G.hooksecurefunc(_G.DebuffFrame, "Update", count("DebuffFrame")) end
		if _G.TargetFrame and _G.TargetFrame.UpdateAuras then
			_G.hooksecurefunc(_G.TargetFrame, "UpdateAuras", count("TargetFrame"))
		end
	end
	out(("relevé n° 4 · version %s · GetUnitAuraInstanceIDs %s · GetUnitAuras %s · GetAuraDuration %s"):format(UI.version,
		show(A.GetUnitAuraInstanceIDs ~= nil), show(A.GetUnitAuras ~= nil), show(A.GetAuraDuration ~= nil)))
	read(_G.InCombatLockdown() and "au départ (déjà en combat)" or "hors combat")
	auraWatch = auraWatch or _G.CreateFrame("Frame")
	local events, combatReads = 0, 0
	if _G.InCombatLockdown() then -- lancé en combat : les lectures à 2 s et 8 s partent tout de suite
		combatReads = 1
		_G.C_Timer.After(2, function() read("en combat (2 s)") end)
		_G.C_Timer.After(8, function() read("en combat (8 s)") end)
	end
	auraWatch:UnregisterAllEvents()
	auraWatch:RegisterEvent("PLAYER_REGEN_DISABLED")
	auraWatch:RegisterUnitEvent("UNIT_AURA", "player", "target")
	auraWatch:SetScript("OnEvent", function(_, event, unit, info)
		if event == "PLAYER_REGEN_DISABLED" then
			if combatReads > 0 then return end
			combatReads = 1
			_G.C_Timer.After(2, function() read("en combat (2 s)") end)
			_G.C_Timer.After(8, function() read("en combat (8 s)") end)
			return
		end
		if events >= 4 or not _G.InCombatLockdown() then return end
		events = events + 1
		if isSecret(info) or type(info) ~= "table" then
			out(("UNIT_AURA (%s) en combat : infos %s"):format(show(unit), isSecret(info) and "SECRET" or show(info)))
			return
		end
		local added = info.addedAuras
		-- listes du jeu : secrètes en combat (leur longueur aussi)
		local function size(v)
			if isSecret(v) then return "SECRET" end
			return show(type(v) == "table" and #v or v)
		end
		out(("UNIT_AURA (%s) en combat : complet %s · ajoutés %s · changés %s · retirés %s"):format(show(unit),
			show(info.isFullUpdate), size(added), size(info.updatedAuraInstanceIDs), size(info.removedAuraInstanceIDs)))
		local a1 = type(added) == "table" and not isSecret(added) and added[1] or nil
		if isSecret(a1) or a1 ~= nil then out("      ajouté : " .. fields(a1)) end
	end)
	local token = {}
	auraWatch.token = token
	_G.C_Timer.After(180, function()
		if auraWatch.token ~= token then return end
		auraWatch:UnregisterAllEvents()
		UI:Print(L.PROBE_FOCUS_END)
	end)
	UI:Print(L.PROBE_AURAS_WATCH)
end

-- Essai du conteneur d'effets du jeu (AuraContainer, idée vue dans EllesmereUI ; rien de copié) : le jeu y dessine
-- lui-même les effets d'une unité, même en combat. Trois rangées au milieu de l'écran : buffs et débuffs de ta cible,
-- tes débuffs. /hui conteneur de nouveau : les retire. Ce qui marche ou non est noté dans le relevé.
local auraTry
local function probeContainer()
	if auraTry then -- deuxième appel : retire les rangées, garde le relevé
		for _, c in ipairs(auraTry) do c:Hide() end
		auraTry = nil
		UI:Print(L.PROBE_CONTAINER_OFF)
		return
	end
	local lines = {}
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.conteneur = lines
	local function out(line)
		lines[#lines + 1] = line
		UI:Print(line)
	end
	local C = _G.C_AddOns
	local okL = C and (C.IsAddOnLoaded("Blizzard_AuraContainer") or select(1, pcall(C.LoadAddOn, "Blizzard_AuraContainer")))
	out(("essai n° 1 · version %s · en combat %s · Blizzard_AuraContainer %s"):format(UI.version,
		show(_G.InCombatLockdown() and true or false), show(okL and C.IsAddOnLoaded("Blizzard_AuraContainer"))))
	auraTry = {}
	local made = 0
	local function init(button)
		made = made + 1
		button:SetSize(30, 30)
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		local cd = _G.CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
		cd:SetAllPoints()
		cd:SetHideCountdownNumbers(true)
		local count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
		count:SetPoint("BOTTOMRIGHT", -1, 1)
		local dur = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		dur:SetPoint("TOP", button, "BOTTOM", 0, -2)
		local steps = {}
		steps[#steps + 1] = "icône " .. (pcall(button.SetIcon, button, icon) and "oui" or "non")
		steps[#steps + 1] = "recharge " .. (pcall(button.SetDurationCooldown, button, cd) and "oui" or "non")
		steps[#steps + 1] = "charges " .. (pcall(button.SetApplicationCount, button, count, {}) and "oui" or "non")
		steps[#steps + 1] = "durée " .. (pcall(button.SetDurationText, button, dur, {}) and "oui" or "non")
		if button.AddDispelTypeTexture then
			local border = button:CreateTexture(nil, "BACKGROUND")
			border:SetPoint("TOPLEFT", -2, 2)
			border:SetPoint("BOTTOMRIGHT", 2, -2)
			border:SetColorTexture(1, 1, 1)
			steps[#steps + 1] = "couleur du type " .. (pcall(button.AddDispelTypeTexture, button, border) and "oui" or "non")
		end
		if made == 1 then out("   premier bouton : " .. table.concat(steps, " · ")) end
	end
	local function make(unit, filter, y, label)
		local ok, c = pcall(_G.CreateFrame, "AuraContainer", nil, _G.UIParent, "CustomAuraContainerTemplate")
		if not ok then
			out(("   %s : création refusée (%s)"):format(label, tostring(c):sub(1, 120)))
			return
		end
		c:SetPoint("TOP", _G.UIParent, "TOP", 0, y)
		c:SetSize(1, 1)
		local f = c.SetFlowLayoutGrowthDirection or c.SetAuraLayoutGrowthDirection
		local okA = pcall(c.AddAuraGroup, c, label, filter, { maxFrameCount = 12, initializeFrame = init,
			layout = { elementWidth = 30, elementHeight = 30, elementSpacing = 4 } })
		local okU = pcall(c.SetUnit, c, unit)
		pcall(c.UpdateAllAuras, c)
		out(("   %s : groupe %s · unité %s · sens %s"):format(label, okA and "oui" or "non", okU and "oui" or "non",
			f and "oui" or "absent"))
		auraTry[#auraTry + 1] = c
	end
	make("target", "HARMFUL", -160, "débuffs de la cible")
	make("target", "HELPFUL", -210, "buffs de la cible")
	make("player", "HARMFUL", -260, "tes débuffs")
	UI:Print(L.PROBE_CONTAINER_WATCH)
end

-- Relevé des débuffs « importants » (0.40.0, débuffs du groupe) : quatre rangées sur ta cible (un allié qui a des
-- débuffs, ou un monstre) : tous, prioritaires (isPriorityAura), de boss (isBossAura), filtre RAID du jeu ; et,
-- hors combat, ce que le jeu dit de chacun. Gardé dans la sauvegarde (HydreUIDB.probe.debuffs).
local debuffTry
local function probeDebuffs()
	if debuffTry then
		for _, c in ipairs(debuffTry) do c:Hide() end
		debuffTry = nil
		UI:Print(L.PROBE_CONTAINER_OFF)
		return
	end
	local lines = {}
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.debuffs = lines
	local function out(line)
		lines[#lines + 1] = line
		UI:Print(line)
	end
	local C = _G.C_AddOns
	if C and not C.IsAddOnLoaded("Blizzard_AuraContainer") then pcall(C.LoadAddOn, "Blizzard_AuraContainer") end
	out(("relevé débuffs · version %s · en combat %s · cible %s"):format(UI.version,
		show(_G.InCombatLockdown() and true or false), show(try(_G.UnitName, "target"))))
	local F = _G.AuraUtil and _G.AuraUtil.AuraFilters or {}
	local names = {}
	for k, v in pairs(F) do names[#names + 1] = tostring(k) .. "=" .. tostring(v) end
	table.sort(names)
	out("   AuraUtil.AuraFilters : " .. (#names > 0 and table.concat(names, " ") or "absent"))
	-- hors combat : chaque débuff de la cible, champs lus
	local A = _G.C_UnitAuras or {}
	for i = 1, 10 do
		local ok, a = pcall(A.GetAuraDataByIndex, "target", i, "HARMFUL")
		if not ok or a == nil then break end
		if isSecret(a) or type(a) ~= "table" then
			out(("   débuff %d : %s"):format(i, isSecret(a) and "SECRET" or show(a)))
		else
			local keys = {}
			for k, v in pairs(a) do
				if type(v) == "boolean" and v then keys[#keys + 1] = tostring(k) end
			end
			table.sort(keys)
			out(("   débuff %d : %s · type %s · vrai : %s"):format(i, show(a.name), show(a.dispelName),
				table.concat(keys, " ")))
		end
	end
	debuffTry = {}
	local function init(button)
		button:SetSize(26, 26)
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		pcall(button.SetIcon, button, icon)
	end
	local function make(label, filter, cand, y)
		local ok, c = pcall(_G.CreateFrame, "AuraContainer", nil, _G.UIParent, "CustomAuraContainerTemplate")
		if not ok then return out(("   %s : création refusée"):format(label)) end
		c:SetPoint("TOP", _G.UIParent, "TOP", 0, y)
		c:SetSize(1, 1)
		local t = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		t:SetPoint("RIGHT", c, "LEFT", -8, -13)
		t:SetText(label)
		local opts = { maxFrameCount = 10, initializeFrame = init,
			layout = { elementWidth = 26, elementHeight = 26, elementSpacing = 4 } }
		if cand then opts.candidateFilters = cand end
		local okA, err = pcall(c.AddAuraGroup, c, label, filter, opts)
		pcall(c.SetUnit, c, "target")
		pcall(c.UpdateAllAuras, c)
		out(("   rangée %s : %s"):format(label, okA and "oui" or ("refusée " .. tostring(err):sub(1, 100))))
		debuffTry[#debuffTry + 1] = c
	end
	make("1 tous", "HARMFUL", nil, -150)
	make("2 prioritaires", "HARMFUL", { isPriorityAura = true }, -190)
	make("3 boss", "HARMFUL", { isBossAura = true }, -230)
	make("4 RAID", "HARMFUL|RAID", nil, -270)
	UI:Print(L.PROBE_DEBUFFS_WATCH)
end

-- Relevé des défensifs et soins sur la durée (0.41.2, maquette maquette-ui-groupe-soins) : six rangées sur ta cible
-- (toi sans cible) : tous ses buffs, gros défensifs, défensifs reçus d'un autre, importants, filtre RAID, les tiens ;
-- et, hors combat, les noms que chaque filtre garde. Gardé dans la sauvegarde (HydreUIDB.probe.defensifs).
local defTry, defUnit, defOut
local function defensiveRows()
	local F = _G.AuraUtil and _G.AuraUtil.AuraFilters or {}
	return {
		{ "1 tous", "HELPFUL" },
		{ "2 gros défensifs", "HELPFUL|" .. tostring(F.BigDefensive or "BIG_DEFENSIVE") },
		{ "3 défensifs reçus", "HELPFUL|" .. tostring(F.ExternalDefensive or "EXTERNAL_DEFENSIVE") },
		{ "4 importants", "HELPFUL|" .. tostring(F.Important or "IMPORTANT") },
		{ "5 RAID", "HELPFUL|" .. tostring(F.Raid or "RAID") },
		{ "6 les tiens", "HELPFUL|" .. tostring(F.Player or "PLAYER") },
	}
end
-- ce que chaque filtre garde, par nom, avec la durée (rien de lisible en combat) ; à l'ouverture et à la fermeture
local function defensiveDump(when)
	defOut(("%s · version %s · en combat %s · unité %s · %s"):format(when, UI.version,
		show(_G.InCombatLockdown() and true or false), defUnit, show(try(_G.UnitName, defUnit))))
	local A = _G.C_UnitAuras or {}
	for _, r in ipairs(defensiveRows()) do
		local found = {}
		for i = 1, 40 do
			local ok, a = pcall(A.GetAuraDataByIndex, defUnit, i, r[2])
			if not ok or a == nil then break end
			if isSecret(a) or type(a) ~= "table" then
				found[#found + 1] = "SECRET"
				break
			end
			found[#found + 1] = ("%s (%s s, n° %s)"):format(show(a.name), show(a.duration), show(a.spellId))
		end
		defOut(("   %s [%s] : %s"):format(r[1], r[2], #found > 0 and table.concat(found, ", ") or "rien"))
	end
end
local function probeDefensives()
	if defTry then
		defensiveDump("relevé défensifs, à la fermeture")
		for _, c in ipairs(defTry) do c:Hide() end
		defTry = nil
		UI:Print(L.PROBE_CONTAINER_OFF)
		return
	end
	local lines = {}
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.defensifs = lines
	defOut = function(line)
		lines[#lines + 1] = line
		UI:Print(line)
	end
	local C = _G.C_AddOns
	if C and not C.IsAddOnLoaded("Blizzard_AuraContainer") then pcall(C.LoadAddOn, "Blizzard_AuraContainer") end
	defUnit = _G.UnitExists("target") and "target" or "player"
	defensiveDump("relevé défensifs, à l'ouverture")
	local rows, out = defensiveRows(), defOut
	-- 7 : notre propre liste (le jeu ne marque aucun défensif sur Forever) : bouclier divin, protection divine,
	-- bénédiction de protection, mot de pouvoir : bouclier, rénovation, récupération, rétablissement (tous rangs)
	local ids = {}
	for _, id in ipairs({ 642, 1020, 498, 5573, 1022, 5599, 10278, 17, 592, 600, 3747, 6065, 6066, 10898, 10899,
		10900, 10901, 139, 6074, 6075, 6076, 6077, 6078, 10927, 10928, 10929, 25315, 774, 1058, 1430, 2090, 2091,
		3627, 8910, 9839, 9840, 9841, 25299, 8936, 8938, 8939, 8940, 8941, 9750, 9856, 9857, 9858 }) do
		ids[id] = true
	end
	rows[#rows + 1] = { "7 notre liste", "HELPFUL", ids }
	defTry = {}
	local function init(button)
		button:SetSize(26, 26)
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetAllPoints()
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		pcall(button.SetIcon, button, icon)
	end
	for n, r in ipairs(rows) do
		local ok, c = pcall(_G.CreateFrame, "AuraContainer", nil, _G.UIParent, "CustomAuraContainerTemplate")
		if not ok then
			out(("   %s : création refusée"):format(r[1]))
		else
			c:SetPoint("TOP", _G.UIParent, "TOP", 0, -110 - n * 40)
			c:SetSize(1, 1)
			local t = c:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			t:SetPoint("RIGHT", c, "LEFT", -8, -13)
			t:SetText(r[1])
			local opts = { maxFrameCount = 12, initializeFrame = init,
				layout = { elementWidth = 26, elementHeight = 26, elementSpacing = 4 } }
			if r[3] then opts.candidateFilters = { includeSpellIDs = r[3] } end
			local okA, err = pcall(c.AddAuraGroup, c, r[1], r[2], opts)
			pcall(c.SetUnit, c, defUnit)
			pcall(c.UpdateAllAuras, c)
			if not okA then out(("   rangée %s : refusée %s"):format(r[1], tostring(err):sub(1, 100))) end
			defTry[#defTry + 1] = c
		end
	end
	UI:Print(L.PROBE_DEFENSIVES_WATCH)
end

-- Relevé des rangées de buffs et débuffs (0.15.0 : débuffs invisibles chez le joueur) ; à lancer mode test allumé
-- ou non. Gardé dans la sauvegarde (HydreUIDB.probe.rangees).
local function probeRows()
	if not UI.AurasReport then return UI:Print(L.PROBE_ROWS_NONE) end
	local lines = {}
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.rangees = lines
	UI.AurasReport(function(line)
		lines[#lines + 1] = line
		UI:Print(line)
	end)
	table.insert(lines, 1, "relevé n° 2 · version " .. UI.version)
	UI:Print(L.PROBE_ROWS_SAVE)
end

---------------------------------------------------------------------------
-- /hui carte : plan de la carte du monde ouverte (WorldMapFrame et ses enfants, 5 niveaux) : nom ou clé, type,
-- montré, taille, premier point d'ancrage, textures (fichier ou atlas, transparence) et textes. Rien n'est changé.
-- Gardé dans la sauvegarde (HydreUIDB.probe.carte), pour habiller la carte (0.49.0).
---------------------------------------------------------------------------
local function probeMap()
	local map = _G.WorldMapFrame
	if not map then
		UI:Print(L.PROBE_MAP_NONE)
		return
	end
	local lines = { "relevé carte · version " .. UI.version }
	local function keyOf(parent, child)
		if parent then
			for k, v in pairs(parent) do
				if v == child and type(k) == "string" then return k end
			end
		end
		local ok, n = pcall(child.GetName, child)
		return ok and n or "?"
	end
	local function num(v) return type(v) == "number" and not isSecret(v) and math.floor(v + 0.5) or "?" end
	local function anchor(r)
		local ok, p, rel, rp, x, y = pcall(r.GetPoint, r, 1)
		if not ok or not p then return "-" end
		local relName = "écran"
		if rel then
			relName = rel == r:GetParent() and "parent" or keyOf(rel.GetParent and rel:GetParent(), rel)
		end
		return ("%s>%s.%s %s,%s"):format(p, tostring(relName), tostring(rp), num(x), num(y))
	end
	local function walk(f, parent, depth, path)
		if depth > 8 or (f.IsForbidden and f:IsForbidden()) then return end
		local name = path .. "." .. keyOf(parent, f)
		lines[#lines + 1] = ("%s%s [%s] %s %sx%s %s lvl%s"):format(("  "):rep(depth), name, f:GetObjectType(),
			f:IsShown() and "montré" or "caché", num(f:GetWidth()), num(f:GetHeight()), anchor(f), num(f:GetFrameLevel()))
		for _, r in ipairs({ f:GetRegions() }) do
			local t = r:GetObjectType()
			local what
			if t == "Texture" then
				local atlas = r.GetAtlas and r:GetAtlas()
				what = atlas and ("atlas " .. atlas) or ("tex " .. tostring(r:GetTexture()))
			elseif t == "FontString" then
				local s = r:GetText()
				what = "texte « " .. (isSecret(s) and "SECRET" or tostring(s)) .. " »"
			end
			if what then
				lines[#lines + 1] = ("%s  - %s %s %s a%.2f %sx%s %s"):format(("  "):rep(depth), keyOf(f, r), t, what,
					r:GetAlpha() or 0, num(r:GetWidth()), num(r:GetHeight()), anchor(r))
			end
		end
		-- repères sur la carte (des centaines) : pas détaillés
		if parent == map.ScrollContainer then return end
		for _, c in ipairs({ f:GetChildren() }) do walk(c, f, depth + 1, name) end
	end
	walk(map, nil, 0, "")
	-- le cadre sous la souris (tape la commande la souris posée dessus) : ses parents, puis lui en détail
	local foci = _G.GetMouseFoci and _G.GetMouseFoci()
	local focus = type(foci) == "table" and foci[1] or (_G.GetMouseFocus and _G.GetMouseFocus())
	if focus and focus.GetObjectType then
		lines[#lines + 1] = "--- sous la souris"
		local chain, f = {}, focus
		while f and #chain < 12 do
			local ok, n = pcall(f.GetName, f)
			chain[#chain + 1] = (ok and n or "?") .. "[" .. f:GetObjectType() .. "]"
			f = f.GetParent and f:GetParent()
		end
		lines[#lines + 1] = table.concat(chain, " < ")
		pcall(walk, focus, focus:GetParent(), 0, "souris") -- un cadre (une simple texture : rien de plus)
	end
	UI.db.probe = type(UI.db.probe) == "table" and UI.db.probe or {}
	UI.db.probe.carte = lines
	UI:Print(L.PROBE_MAP_SAVE, #lines)
end

local COMMANDS = {
	carte = probeMap,
	map = probeMap,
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
	familier = probePet,
	plaques = probePet,
	nameplates = probePet,
	pet = probePet,
	etat = probeState,
	effets = probeAuras,
	conteneur = probeContainer,
	debuffs = probeDebuffs,
	defensifs = probeDefensives,
	defensives = probeDefensives,
	rangees = probeRows,
	rows = probeRows,
	container = probeContainer,
	auras = probeAuras,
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
