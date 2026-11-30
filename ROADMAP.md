# Hydre : feuille de route

Un module à la fois, dans cet ordre. On ne passe au suivant qu'une fois le précédent testé et validé en jeu.

## Fait

0. Noyau : fenêtre, menu, thème Hydre, réglages, écran « Modules », commande `/hydre` (0.1.0 à 0.1.3, 29/11/2026).
1. Données du compte (dans le noyau) : relevé de chaque perso à la connexion et à chaque changement (0.1.4 à 0.1.13,
   29/11/2026) : 1.1 identité, niveau, XP, repos, or, lieu, temps de jeu ; 1.2 sacs, banque, porté ; 1.3 courrier ;
   1.4 métiers.

## En cours

2. Personnages : liste des persos, or du compte et évolution, inventaire du compte avec recherche, repos, métiers ; bandeau.
   2.1 liste des persos, infobulle, bandeau (fait, 0.2.0 à 0.2.12 ; maquette docs/maquette-personnages.png) ;
   2.2 Trésor (or du compte et évolution ; maquette docs/maquette-tresor.png ; fait, 0.2.13 à 0.2.14) ; 2.3 Inventaire (recherche sur tout le compte ;
   maquette docs/maquette-inventaire.png ; fait, 0.2.15 à 0.2.19).

## Ensuite

3. Progression (leveling) : 3.1 talents (journal automatique : quel talent, quel rang, à quel niveau, quand ; plan par
   classe suivi par ses persos ; rappel du prochain talent) ; 3.2 maître de classe (relevé des sorts et des vrais
   prix, à acheter / à sauter par classe, coût et économie, « Apprendre la sélection ») ; 3.3 XP (par heure, temps
   avant le niveau, historique des niveaux). Idées reprises de WarbandKeeper « Montée en niveau », simplifiées.
   Essais en jeu faits (0.3.0 : /hydre talents, /hydre maitre).
   3.1 : maquette docs/maquette-progression-talents.png ; fait, 0.3.0 à 0.3.19. 3.2 : ajouter l'achat automatique des sorts
   choisis chez le maître (demandé par le joueur).
4. Savoir-faire (métiers).
5. Repaire : tri automatique des sacs et des banques.
6. Traques : toutes les quêtes du jeu, faites ou non, par perso.
7. Chaque jour : quêtes journalières.
8. Client PC minimal : mises à jour de l'addon.

## Plus tard

Idées notées pendant le travail, pas encore commencées.

- Fenêtre redimensionnable à la souris (pour l'instant : taille fixe et échelle réglable).
- Infobulles d'objet (Inventaire) et de talent (Progression) : fonctionnelles mais « pas super jolies » (joueur,
  30/11/2026). Repenser la mise en page avec une maquette, par exemple une seule carte (icône et nom en tête,
  caractéristiques, puis « Chez qui » sous un trait) au lieu de deux infobulles côte à côte.
- (fait en 0.2.0) Retirer le module « Essai » (outil de test de l'écran Modules).
- Réglage « Langue » dans Réglages (Automatique / Français / English) : choisir la langue d'Hydre sans changer celle du
  jeu, par exemple pour vérifier les textes anglais sur un jeu en français.
