-- Hydre, module Quêtes : parties de carte découvertes (comme sur la carte du monde du jeu), livrées avec l'addon
-- pour qu'une nouvelle installation montre déjà les cartes découvertes. Fichier GÉNÉRÉ par
-- tools/export_explored.py à partir des relevés faits en jeu (sauvegarde d'Hydre du mainteneur) : ne pas modifier
-- à la main. S'ajoute à ce que les persos du joueur découvrent eux-mêmes.
-- [n° de carte] = { { décalage x, décalage y, largeur, hauteur, { n° des fichiers d'image } }, ... }
local Hydre = _G.Hydre
local Q = Hydre.Quetes or {}
Hydre.Quetes = Q

Q.ExploredData = {
	[2521] = {
		{ 248, 192, 302, 257, { 8124662, 8124663, 8124664, 8124665 } },
		{ 250, 22, 325, 267, { 8124667, 8124668, 8124669, 8124670 } },
	},
}
