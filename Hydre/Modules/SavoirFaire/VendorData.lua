-- Hydre, module Savoir-faire : objets vendus par les marchands (prix à l'unité en cuivre, marchand, lieu).
-- Fichier GÉNÉRÉ par tools/export_vendor.py à partir des relevés faits en jeu (sauvegarde d'Hydre du
-- mainteneur) : ne pas modifier à la main. Sert tant qu'aucun perso du joueur n'a ouvert le marchand ; un relevé
-- fait en jeu le remplace.
-- [n° d'objet] = { prix, marchand, lieu }
local Hydre = _G.Hydre
local P = Hydre.SavoirFaire or {}
Hydre.SavoirFaire = P

P.VendorData = {
	[2880] = { 90, "Thurgrum Deepforge", "Forgefer" },
	[2901] = { 9, "Thurgrum Deepforge", "Forgefer" },
	[3466] = { 1800, "Thurgrum Deepforge", "Forgefer" },
	[3857] = { 450, "Thurgrum Deepforge", "Forgefer" },
	[5956] = { 17, "Thurgrum Deepforge", "Forgefer" },
	[18567] = { 135000, "Thurgrum Deepforge", "Forgefer" },
}
