-- Hydre, module Savoir-faire : objets vendus par les marchands (prix à l'unité en cuivre, marchand, lieu).
-- Fichier GÉNÉRÉ par tools/export_vendor.py à partir des relevés faits en jeu (sauvegarde d'Hydre du
-- mainteneur) : ne pas modifier à la main. Sert tant qu'aucun perso du joueur n'a ouvert le marchand ; un relevé
-- fait en jeu le remplace.
-- [n° d'objet] = { prix, marchand, lieu }
local Hydre = _G.Hydre
local P = Hydre.SavoirFaire or {}
Hydre.SavoirFaire = P

P.VendorData = {
	[792] = { 207, "Kurran Steele", "Forêt d'Elwynn" },
	[793] = { 139, "Kurran Steele", "Forêt d'Elwynn" },
	[794] = { 279, "Kurran Steele", "Forêt d'Elwynn" },
	[795] = { 280, "Kurran Steele", "Forêt d'Elwynn" },
	[796] = { 264, "Kurran Steele", "Forêt d'Elwynn" },
	[797] = { 176, "Kurran Steele", "Forêt d'Elwynn" },
	[798] = { 354, "Kurran Steele", "Forêt d'Elwynn" },
	[799] = { 355, "Kurran Steele", "Forêt d'Elwynn" },
	[1201] = { 473, "Andrew Krighton", "Forêt d'Elwynn" },
	[1839] = { 184, "Kurran Steele", "Forêt d'Elwynn" },
	[1840] = { 185, "Kurran Steele", "Forêt d'Elwynn" },
	[2392] = { 413, "Andrew Krighton", "Forêt d'Elwynn" },
	[2393] = { 206, "Andrew Krighton", "Forêt d'Elwynn" },
	[2394] = { 416, "Andrew Krighton", "Forêt d'Elwynn" },
	[2395] = { 322, "Andrew Krighton", "Forêt d'Elwynn" },
	[2396] = { 215, "Andrew Krighton", "Forêt d'Elwynn" },
	[2397] = { 215, "Andrew Krighton", "Forêt d'Elwynn" },
	[2488] = { 536, "Corina Steele", "Forêt d'Elwynn" },
	[2489] = { 342, "Corina Steele", "Forêt d'Elwynn" },
	[2490] = { 540, "Corina Steele", "Forêt d'Elwynn" },
	[2491] = { 484, "Corina Steele", "Forêt d'Elwynn" },
	[2492] = { 284, "Corina Steele", "Forêt d'Elwynn" },
	[2493] = { 701, "Corina Steele", "Forêt d'Elwynn" },
	[2494] = { 401, "Corina Steele", "Forêt d'Elwynn" },
	[2495] = { 504, "Corina Steele", "Forêt d'Elwynn" },
	[2880] = { 100, "Kaita Deepforge", "Hurlevent" },
	[2901] = { 10, "Kaita Deepforge", "Hurlevent" },
	[3466] = { 2000, "Kaita Deepforge", "Hurlevent" },
	[3602] = { 145, "Kurran Steele", "Forêt d'Elwynn" },
	[3603] = { 145, "Kurran Steele", "Forêt d'Elwynn" },
	[3857] = { 500, "Kaita Deepforge", "Hurlevent" },
	[5956] = { 18, "Kaita Deepforge", "Hurlevent" },
	[12162] = { 3000, "Kaita Deepforge", "Hurlevent" },
	[17186] = { 243, "Andrew Krighton", "Forêt d'Elwynn" },
	[18567] = { 150000, "Kaita Deepforge", "Hurlevent" },
}
