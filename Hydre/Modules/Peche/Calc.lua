-- Hydre, module Pêche : calculs du mode pêche, sans interface (testés hors du jeu : tools/tests/run.lua).
local Hydre = _G.Hydre

local C = {}
Hydre.Peche = Hydre.Peche or {}
Hydre.Peche.Calc = C

C.SPELL = 7620         -- Pêche (le nom lance le plus haut rang connu)
C.DOUBLE = 0.4         -- deux clics droits en moins de 0,4 s : un double-clic
C.WARN = 30            -- rappel de l'appât, secondes avant la fin
C.IDLE = 300           -- éteint seul après 5 min sans lancer (si réglé)
C.TOP = 375            -- plafond du dernier rang de la Pêche

-- Appâts connus : n° d'objet et bonus à la Pêche ; le meilleur des sacs est proposé.
C.LURES = {
	{ 6529, 25 },  -- Babiole brillante
	{ 6530, 50 },  -- Vers de terre
	{ 6811, 50 },  -- Lentille aquadynamique
	{ 6532, 75 },  -- Babioles brillantes
	{ 7307, 75 },  -- Ver mangeur de chair
	{ 6533, 100 }, -- Attire-poissons aquadynamique
	{ 34861, 100 }, -- Hameçon aiguisé
}

-- Meilleur appât parmi ceux des sacs (counts[n°] = nombre) : n°, bonus ; nil s'il n'y en a aucun.
function C:BestLure(counts)
	local best, bonus = nil, -1
	for _, l in ipairs(self.LURES) do
		if (counts[l[1]] or 0) > 0 and l[2] > bonus then best, bonus = l[1], l[2] end
	end
	return best, best and bonus or nil
end

function C:LureBonus(id)
	for _, l in ipairs(self.LURES) do
		if l[1] == id then return l[2] end
	end
	return nil
end

-- Canne à pêche : arme (classe 2), sous-classe 20.
function C:IsPole(classID, subClassID)
	return classID == 2 and subClassID == 20
end

-- Ligne sous le niveau : « left » et le nombre de points avant le plafond, « cap » (plafond atteint, rang suivant à
-- apprendre) ou « max » (dernier rang plein) ; nil si la Pêche n'est pas connue.
function C:Skill(rank, max)
	if not rank or not max or max <= 0 then return nil end
	if rank >= max then return max >= self.TOP and "max" or "cap" end
	return "left", max - rank
end

-- Deuxième clic droit assez près du premier ?
function C:IsDouble(last, now)
	return last ~= nil and now - last >= 0 and now - last <= self.DOUBLE
end

-- Temps restant écrit « m:ss ».
function C:Clock(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

-- Rappel de l'appât entre deux relevés du temps restant (secondes, 0 sans appât) : « soon » en passant sous 30 s,
-- « gone » quand il vient de finir, nil sinon.
function C:LureAlert(before, now)
	before, now = before or 0, now or 0
	if before > self.WARN and now > 0 and now <= self.WARN then return "soon" end
	if before > 0 and now <= 0 then return "gone" end
	return nil
end

-- Appât à poser : il y en a dans les sacs, la canne est en main et n'en porte pas (l'icône clignote).
function C:LureMissing(best, left, pole)
	return best ~= nil and (left or 0) <= 0 and pole == true
end

-- Assez longtemps sans lancer pour éteindre le mode ?
function C:Idle(lastCast, now)
	return lastCast ~= nil and now - lastCast >= self.IDLE
end

-- Réglages du jeu changés pendant la pêche, selon les réglages du module (rendus en éteignant).
function C:CVars(db)
	local out = {}
	if db.sound ~= false then
		out.Sound_EnableAllSound = "1"
		out.Sound_EnableSFX = "1"
		-- le volume général plafonne tous les autres : c'est lui que règle le curseur, effets à fond (0.7.189 ; avant,
		-- un volume général à 30 % étouffait le bouchon)
		out.Sound_MasterVolume = ("%.2f"):format(math.max(0, math.min(100, db.volume or 100)) / 100)
		out.Sound_SFXVolume = "1"
		out.Sound_MusicVolume = "0"
		out.Sound_AmbienceVolume = "0"
		out.Sound_EnableSoundWhenGameIsInBG = "1"
	end
	if db.loot ~= false then out.autoLootDefault = "1" end
	-- touche unique (0.7.189) : « Interagir avec la cible » du jeu vise tout seul le bouchon, sans la souris
	if db.key or db.mark ~= false then
		out.SoftTargetInteract = "3"      -- toujours, pas seulement à la manette
		out.SoftTargetInteractArc = "1"   -- devant soi (le bouchon l'est toujours)
		out.SoftTargetInteractRange = "30"
	end
	if db.mark ~= false then -- repère au-dessus du bouchon : icône du jeu, et sa plaque où accrocher la nôtre
		out.SoftTargetIconGameObject = "1"
		out.SoftTargetNameplateInteract = "1"
	end
	return out
end
