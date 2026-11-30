-- Hydre, module Progression : sorts des maîtres de classe fournis avec l'addon (3.2).
-- FICHIER GÉNÉRÉ par tools/export_trainer.py à partir des relevés faits en jeu chez les maîtres de classe (sauvegarde
-- d'Hydre du mainteneur) : ne pas modifier à la main. Sert quand aucun perso du joueur n'a encore ouvert le maître de
-- sa classe ; un relevé fait chez le maître le remplace.
-- [CLASSE] = { at = date du relevé, spells = { { nom, rang, niveau, prix en cuivre, icône, description }, ... } }
local Hydre = _G.Hydre
local P = Hydre.Progression

P.TrainerData = {
}
