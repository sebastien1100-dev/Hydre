# Noyau : tests en jeu

## 0.1 Squelette

1. Redémarrer le jeu. Dans la liste des addons (écran de sélection des persos), « Hydre » apparaît, sans mention « périmé ».
2. En jeu : aucune erreur Lua au chargement.
3. `/hydre` : la fenêtre s'ouvre (voir 0.4).
4. `/hy` : même chose.
5. `/hydre version` : « Hydre : version 0.1.13 ».
6. `/hydre aide` : la liste des commandes, accents corrects, aucun carré à la place d'un caractère.
7. `/hydre truc` : « commande inconnue : « truc ». Tapez /hydre aide. »
8. `/hydre dev` : « mode développeur activé. », puis `/reload`, puis `/hydre dev` : « mode développeur coupé. » (le réglage est bien gardé).
9. `/dump HydreDB.schema` : affiche 1. `/dump HydreDB.settings.textSize` : affiche 12.
10. Hors jeu : `python tools/check_texts.py` affiche « Textes OK ». (Sur un jeu en anglais seulement : `/hydre aide`
    s'affiche en anglais.)

## 0.2 Thème et médias

1. Redémarrer le jeu. Dans la liste des addons, Hydre a son logo (tuile sombre, trois têtes turquoise).
2. `/hydre apercu` sans le mode développeur : « réservé au mode développeur (/hydre dev). ».
3. `/hydre dev` puis `/hydre apercu` : la fenêtre d'aperçu s'ouvre, déplaçable à la souris ; Échap et « Fermer » la
   ferment ; `/hydre apercu` la rouvre.
4. Logos : quatre tailles nettes, bords lisses, sans liseré blanc ni carré noir autour ; à côté, « H Y D R E ».
5. Police : les textes sont en Inter (fins, ronds), pas dans la police du jeu ; aucune ligne dorée « Police Inter
   introuvable ». La ligne d'accents s'affiche entière, sans carré.
6. Étiquettes en petites capitales espacées : « E N   J E U », « T R É S O R   ·   7   J » (É bien en majuscule).
7. Icône de classe de ton perso, deux versions A et B : coins arrondis, fin liseré et lueur douce de la couleur de
   classe. Dire laquelle est la plus belle (ou si A est vide : le jeu n'a pas ce fichier).
8. « 1 284 » en chiffres fins avec une pièce or ; « 12 / 34 / 56 » avec pièces or, argent, cuivre ; « +22 » vert pâle.
9. En bas : dix pastilles de la palette, puis les neuf classes écrites dans leur couleur adoucie.

## 0.4 Fenêtre et menu

1. Redémarrer le jeu (nouvelles textures). `/hydre` ouvre la fenêtre : fond gris très sombre (`#1a1b1d`), fin liseré, à gauche le
   logo et « H Y D R E », les rubriques « Modules » et « Réglages », en bas « v 0 . 1 . 4 » bien lisible (gris
   moyen). En haut, le bandeau vide souligné d'un trait fin ; dans le coin haut droit, la flèche circulaire puis la
   croix, en turquoise, blanches au survol.
2. Fermer de trois façons : `/hydre`, Échap, la croix (infobulle « Fermer »).
3. Menu : survol = texte plus clair + infobulle en clair ; clic sur « Réglages » : en blanc avec un point turquoise.
4. Déplacer la fenêtre en la tirant ; elle ne sort pas de l'écran. `/reload` : elle revient au même endroit et sur la
   même rubrique.
5. Survol de la flèche circulaire : elle devient blanche, infobulle « Recharger l'interface (/reload) ». Clic : l'interface
   se recharge. Recommencer après avoir déplacé la fenêtre : le clic marche toujours au bon endroit.
6. En combat (contre un monstre) : `/hydre` ouvre et ferme la fenêtre sans erreur ; la flèche est grisée, son infobulle
   dit « Impossible pendant un combat » et un clic ne fait rien. Fin du combat : la flèche redevient normale et marche.
7. Aucune erreur Lua, aucun message « action bloquée » ou « interface action failed », du début à la fin.
8. Infobulles (menu, croix, flèche) : style Hydre, police Inter, fond sombre et fin liseré ; titre clair, explication
   en dessous, coupée en lignes si elle est longue. Fermer la fenêtre avec Échap pendant un survol : l'infobulle
   disparaît aussi. Les infobulles du jeu (objets, sorts) gardent leur aspect habituel.

## 0.5 Modules

Un /reload suffit pour passer de 0.0.5 à 0.0.6.
Les modules d'essai ont été retirés en 0.2.0 (premier vrai module : Personnages) : les tests 2 à 8 ne se refont plus
tels quels ; l'écran Modules se vérifie maintenant avec Personnages (Modules/Personnages/TESTS.md).

1. Mode développeur coupé (`/hydre dev` jusqu'à lire « coupé ») : l'écran Modules montre les colonnes « M O D U L E »
   et « É T A T » et « Aucun module pour l'instant… » ; en bas, la phrase sur les modules coupés.
2. `/hydre dev` (activé) : sans /reload, deux lignes apparaissent : « Essai » (activé) et « Essai /reload » (désactivé,
   avec l'étiquette « / R E L O A D », dont l'infobulle explique le rechargement). La rubrique « Essai » apparaît en
   haut du menu, séparée de Modules / Réglages par un trait estompé.
3. Interrupteurs : activé = piste turquoise, coche, bouton blanc à droite, « Activé » ; désactivé = piste grise, petit
   trait, bouton à gauche, « Désactivé » ; petit son au clic ; un module désactivé passe en gris.
4. Rubrique « Essai » : changer plusieurs fois de cible, le compteur monte.
5. Couper « Essai » : sa rubrique disparaît tout de suite du menu ; changer de cible ne fait rien. Le rallumer : la
   rubrique revient, compteur à 0, il remonte.
6. Allumer « Essai /reload » : un petit point turquoise apparaît en haut à droite de la flèche, sous la liste « Essai /reload sera activé au prochain
   rechargement… » et l'astuce. Le recouper : tout redevient normal (rien en attente).
7. Le rallumer, cliquer sur la flèche : après le rechargement, le chat dit « module « Essai /reload » chargé. »,
   plus de point sur la flèche, rien en attente.
8. `/hydre dev` (coupé) : les deux lignes et la rubrique Essai disparaissent, pas de point sur la flèche. Après un /reload,
   le message « Essai /reload » chargé n'apparaît plus.
9. Aucune erreur Lua tout du long.

## 0.6 Réglages et minicarte

Un /reload suffit pour passer de 0.0.9 à 0.1.3.

1. Écran Réglages : trois groupes « A F F I C H A G E », « F E N Ê T R E », « M I N I C A R T E », chaque ligne avec
   son titre, son explication et son réglage à droite ; en bas, la phrase sur les réglages des modules.
2. Taille du texte : glisser le curseur, tout le texte d'Hydre (menu, écrans, infobulles) change de taille en direct ;
   la case affiche la valeur ; bornes 10 et 18. Cliquer dans la case, taper 25, Entrée : la valeur revient à 18.
   /reload : la taille est gardée.
3. Échelle : la case (fond gris foncé, pas noir) affiche « 100 % » en entier (aussi juste après un /reload). Glisser jusqu'à 80 %, lâcher : la fenêtre rapetisse au lâcher (pas pendant le glissé). Taper 200 dans la
   case : 140 %. Revenir à 100 %. La flèche du coin recharge toujours au bon endroit après un changement d'échelle.
4. Verrouiller la position : activé, la fenêtre ne se déplace plus ; désactivé, à nouveau. Gardé après /reload.
5. « Recentrer » (bouton discret, gris ; au survol, texte et cadre turquoise) : la fenêtre revient au centre de l'écran.
6. Bouton de minicarte : une pastille ronde au bord de la minicarte avec les trois cous turquoise ; survol =
   infobulle Hydre ; clic = ouvre / ferme la fenêtre ; glisser = il tourne autour de la minicarte et garde sa place
   après /reload.
7. Interrupteur « Bouton de minicarte » coupé : le bouton disparaît tout de suite ; rallumé : il revient.
8. Aucune erreur Lua, y compris en combat (ouvrir la fenêtre, changer un réglage, cliquer le bouton de minicarte).

## 1.1 Données du compte : fiche des persos

1. Redémarrer le jeu (nouveaux fichiers). Taper `/played` : le message du jeu s'affiche normalement, tout de suite
   et encore après un /reload.
2. `/hydre donnees` : une ligne « 1 personnage(s) · or du compte : … » puis le perso en couleur de classe, son royaume,
   sa classe, son niveau, son or (po / pa / pc), sa zone, son temps de jeu (celui du dernier `/played`), son % d'XP et
   de repos, « en jeu ».
3. Gagner ou dépenser de l'or, changer de zone, gagner de l'XP, puis `/hydre donnees` : les valeurs ont suivi.
4. Sur un perso jamais passé par `/played` : temps de jeu « ? » ; après `/played`, il s'affiche.
5. Se connecter sur un deuxième perso (un nom en deux parties si possible), `/hydre donnees` : les deux persos, l'or du
   compte est la somme, l'autre perso affiche « vu il y a … ».
6. Revenir sur le premier : aucun doublon dans la liste.
7. Aucune erreur Lua.
8. `/hydre nom` : une ligne par source (UnitName, GetUnitName, UnitFullName, PlayerName...) et le royaume.
9. Sur un perso au nom en deux parties : `/hydre donnees` l'affiche en entier (si une des sources de `/hydre nom` le
   donne avec l'espace) ; pas de « () » après le nom.
10. Après le /reload : `/hydre donnees` affiche « Arsène Lupink », un seul perso (l'ancienne fiche « Arsène » est reprise,
    avec son or et son temps de jeu).
11. Noter l'or, le niveau et l'XP du perso, changer de perso, `/hydre donnees` : l'ancien perso garde exactement ces
    valeurs (pas de 0 po, pas de niveau en moins).

## 1.2 Données du compte : sacs, banque, porté

1. /reload. `/hydre donnees` : la ligne du perso connecté finit par « sacs N / M libres » (comparer avec les sacs).
2. `/hydre objet pierre de foyer` : « Pierre de foyer : 1 · <perso> 1 en sacs » (et l'autre perso s'il en a une).
3. `/hydre objet` + le nom d'une pièce portée : « 1 porté(s) ». L'enlever, refaire la commande : « 1 en sacs ».
4. Ramasser, vendre ou détruire un objet empilable : la quantité suit tout de suite.
5. Ouvrir la banque : `/hydre donnees` affiche « banque N / M libres ». Y déposer un objet, fermer la banque,
   `/hydre objet <nom>` : « n en banque ».
6. Changer de perso : les objets de l'autre perso (sacs et banque) sont toujours trouvés par `/hydre objet`.
7. `/hydre objet ` puis Maj-clic sur un objet des sacs (lien dans le chat), Entrée : le même résultat qu'avec son nom.
8. `/hydre objet zzz` : « aucun objet connu ne contient « zzz » ». `/hydre objet` seul : l'aide de la commande.
9. Aucune erreur Lua, y compris en combat et en ouvrant la banque.

## 1.3 Données du compte : courrier

1. /reload. Ouvrir la boîte aux lettres (avec au moins une lettre), la fermer. `/hydre donnees` : « courrier N
   lettre(s) », l'or joint s'il y en a, « expire dans … ».
2. `/hydre objet <objet joint à une lettre>` : « n au courrier ».
3. `/hydre donnees` (noter la partie « courrier »), prendre l'objet ou l'or d'une lettre, fermer la boîte,
   `/hydre donnees` : le nombre de lettres ou l'or a baissé ; `/hydre objet <objet pris>` : « en sacs ».
   Boîte entièrement vidée : la partie « courrier » disparaît de la ligne (rien n'est écrit, c'est voulu).
4. Envoyer un objet et un peu d'or à l'autre perso : `/hydre objet <objet>` le montre tout de suite « au courrier » chez
   lui, `/hydre donnees` lui compte une lettre de plus.
5. Se connecter sur ce perso, ouvrir sa boîte : les chiffres sont ceux de la vraie boîte (pas de lettre comptée deux fois).
6. Envoi raté (nom inconnu) : rien n'est ajouté.
7. Aucune erreur Lua.
8. `/hydre objet etoffe` (sans accent) trouve « Étoffe de lin » (ou tout objet au nom commençant par É, Œ...).

## 1.4 Données du compte : métiers

1. /reload. `/hydre donnees` : la ligne du perso finit par ses métiers, principaux d'abord, par exemple
   « Couture 120 / 150, Cuisine 75 / 75 » (comparer avec la fenêtre des métiers ou des compétences).
2. Gagner un point dans un métier (fabriquer, cueillir, pêcher...), `/hydre donnees` : le niveau a suivi.
3. Changer de perso : les métiers de l'autre perso restent affichés.
4. Fenêtre des compétences (si elle existe sur Forever) : replier la section « Métiers », `/reload`,
   `/hydre donnees` : les métiers sont toujours là.
5. Aucune erreur Lua.

## Icônes Modules et Réglages en bas du menu (0.4.32)

**Redémarrer le jeu** (nouvelles images Gear32 et Puzzle32).

1. Le menu de gauche n'a plus « Modules » ni « Réglages » ; en bas, à droite de « N persos » : une pièce de puzzle
   puis une roue dentée, turquoise (comme recharger et fermer).
2. Survol : l'icône devient blanche, l'infobulle donne « Modules » ou « Réglages » et sa phrase. Survol d'une
   rubrique du menu : son nom en turquoise.
3. Clic : la rubrique s'ouvre ; son icône est blanche avec un petit point turquoise dessous ; les rubriques du menu
   ne sont plus actives.
4. Couper puis rallumer un module : les icônes restent en bas, le menu se refait sans trou.

## Mode édition (0.7.28)

**Redémarrer le jeu** (nouveau fichier Core/EditMode.lua).

1. Icône à quatre flèches en haut à droite de la fenêtre : la fenêtre d'Hydre se cache, l'écran s'assombrit, grille et axes du
   centre ; en haut, la barre « hydre » : logo au centre, trois têtes (Grille · 16, Aimant, Tout remettre) au bout
   de leur cou (turquoise si activé, gris sinon), « Terminer » dessous.
2. Deux cadres : « Réunir les composants » et « Trajet du rangement » (pâles s'ils sont cachés, avec « montrée
   seulement pendant... »). Le panneau Désenchanter n'y est pas.
3. Glisser un cadre : il suit la souris ; près du centre ou d'un autre cadre, il s'accroche (fin trait turquoise) ;
   sinon sur la grille. Couper le magnétisme : il ne s'accroche plus.
4. Molette sur la tête Grille : « Grille · 18 », « Grille · 20 »... (de 2 à 64), la grille se redessine. Clic sur
   la tête Grille : grille et axes disparaissent, son cou devient gris. Clic sur l'Aimant : cou gris, les cadres ne
   s'accrochent plus. Survol d'une tête : blanche, infobulle.
5. Clic sur un cadre : panneau à côté (nom, X / Y, « au centre, en bas de l'écran »...) ; taper X ou Y puis Entrée :
   le cadre bouge. « Remettre à sa place » : il revient à sa place d'origine.
6. Terminer (ou Échap) : la fenêtre d'Hydre revient ; lancer un rangement : la fenêtre du trajet est à la place
   choisie, et y revient après /reload. Glisser la fenêtre elle-même par son titre garde aussi sa place.
5b. Choisir un élément : un cou sort du contour turquoise du logo (base évasée, sans fente), s'épaissit en arc et finit
   par une tête d'hydre dont la pointe touche le haut du cadre de l'élément choisi (près de son nom) ; il suit
   quand on glisse la barre ou l'élément (élément à gauche du logo : la base part du côté gauche). Panneau de
   position compact (X / Y lisibles, rien ne déborde). Glisser la barre (par le
   logo) puis le panneau d'un élément : ils restent où on les pose,
   aussi pour un autre élément et après Terminer puis réouverture. « Tout remettre » : la barre revient en haut au
   centre, le panneau à côté de l'élément.
5d. « Remettre à sa place » sur « Réunir les composants » : il va à gauche du « Trajet du rangement », sans le
   recouvrir.
5c. Clic droit sur le logo : la barre revient en haut au centre, le panneau à côté de son élément. Clic sur
   « Tout remettre » : bulle « Remettre chaque élément à sa place d'origine ? » ; Non : rien ne bouge ; Oui : tout
   revient.
6b. En haut à droite de la fenêtre, à gauche de recharger : icône à quatre flèches (turquoise, blanche au survol,
   infobulle « Mode édition ») ; clic : le mode édition s'ouvre.
7. `/hydre edit` ouvre et ferme le mode. En combat : il se ferme ; pendant un combat il ne s'ouvre pas.
8. Ouvrir les sacs (perso pas enchanteur ou enchanteur) : le panneau Désenchanter est collé à gauche des sacs et ne
   se déplace plus.
9. Aucune erreur Lua.

## Mode édition : déplacer au pixel (0.7.39)

1. Cliquer un élément : quatre petites flèches turquoise au milieu de ses bords ; au survol, la flèche devient
   blanche, infobulle « Déplacer de 1 pixel ».
2. Clic sur une flèche : l'élément bouge de 1 (X ou Y du panneau change de 1) ; Maj-clic : de 10.
3. Flèches du clavier : pareil (Maj : 10) ; le perso ne bouge pas. Clic dans le vide (rien de choisi) : les flèches
   du clavier refont avancer le perso.
4. Élément collé en haut de l'écran (micro-menu) : la flèche du haut reste visible, sur le cadre.
5. Glisser l'élément : les flèches le suivent. Terminer puis /reload : la place est gardée.
6. Aucune erreur Lua.

## Couleur d'Hydre : couleur de classe (0.7.46)

1. Réglages : ligne « Couleur d'Hydre : couleur de classe » (Désactivé). L'activer : point turquoise sur la flèche de
   rechargement ; /reload.
2. Après le /reload : rubrique active, boutons principaux, interrupteurs, curseurs, survol du micro-menu dans la
   couleur de classe du perso en jeu ; le logo reste turquoise.
3. Se connecter avec un perso d'une autre classe : sa couleur à lui.
4. Couper le réglage, /reload : tout redevient turquoise. Aucune erreur Lua.

## Point « /reload en attente » et couleur d'Hydre (0.7.112)

1. Changer « Couleur d'Hydre » : point sur la flèche. Dans Modules, couper puis réactiver un module qui n'a pas besoin
   d'un /reload : le point reste.
2. Remettre « Couleur d'Hydre » comme avant : le point s'en va (si aucun module n'attend de /reload). Aucune erreur Lua.

## Sac de composants porté (0.7.114)

1. Avec un sac de composants équipé : `/hydre objet <nom du sac>` le trouve « 1 porté(s) » chez le perso en jeu.
   Aucune erreur Lua.

## Métier oublié (0.7.118)

1. Avec un perso qui a un métier dont il peut se passer : l'oublier (livre des sorts, onglet du métier), attendre
   quelques secondes : `/hydre donnees` ne le cite plus ; Personnages et Métiers non plus.
2. Même essai avec la section « Compétences secondaires » repliée dans la fenêtre des compétences : le métier oublié
   part, la cuisine ou la pêche restent. Aucune erreur Lua.

## Couleur de classe pour tout (0.7.132)

1. Sur un perso de chaque classe : rubrique active, curseurs, boutons principaux, « Repos plein », logo, micro-menu :
   tout dans la couleur de classe du perso en jeu ; plus aucun turquoise.
2. Réglages : la ligne « Couleur d'Hydre : couleur de classe » n'existe plus ; rien d'autre ne bouge.
3. Aucune erreur Lua au chargement ni en ouvrant Réglages.

## Qualité des objets dans les fenêtres collées (0.7.126)

1. Boîte aux lettres » Envoyer aux persos : chaque objet a son nom et son liseré à la couleur de sa qualité
   (blanc, vert, bleu, violet ; gris pour la camelote).
2. Banque » Ranger et Récupérer, marchand » liste d'achat des métiers et réassort : pareil ; objet gardé sur soi ou
   pas vendu ici : toujours grisé.
3. Aucune erreur Lua.

## Cases dorées partout (0.7.123)

1. Modules, Réglages, et les réglages de chaque module (Leveling, Métiers, Rangement, Marchand, LFG, Micro-menu,
   Curseur, Buffs et auras, Macros, barre d'XP, Or) : cases à cocher dorées au lieu des interrupteurs, au même endroit
   à droite ; cochée = case dorée avec une coche sombre, vide = case sombre au liseré doré.
2. Un clic coche ou décoche, le réglage change comme avant (son du jeu) ; rien ne chevauche la case.
3. Aucune erreur Lua.

## Fenêtre principale en parchemin (0.7.121)

1. /hydre : fond de parchemin foncé au contour à peine usé, rien ne dépasse ni ne se chevauche.
2. Logo et « HYDRE » dans la couleur de classe du perso en jeu ; rubrique active en blanc avec un point de cette
   couleur ; survol d'une rubrique dans cette couleur.
3. Icônes du bas du menu (modules, réglages) et du coin haut droit (édition, recharger, fermer) dans cette couleur,
   blanches au survol ; recharger grisée en combat, point quand un changement attend un /reload.
4. Changer de perso : la couleur suit la classe. Aucune erreur Lua.

## Fenêtres collées en parchemin (0.7.120)

1. Ouvrir chacune : maître de classe (panneau à apprendre), talents, marchand (réassort, liste d'achat des métiers),
   montée d'un métier, banque (Ranger, Récupérer), boîte aux lettres (courrier), hôtel des ventes, Trier, trajet de
   récupération, messages du LFG : fond de parchemin foncé au contour à peine usé ; logo, point, titre en capitales
   et trait fin dans la couleur de classe du perso en jeu ; boutons du coin (fermer...) dans cette couleur.
2. Le titre ne chevauche rien ; dans les messages du LFG, le trait s'arrête avant l'état à droite.
3. Chaque fenêtre marche comme avant. Aucune erreur Lua.

## Infobulles en parchemin (0.7.133)

1. Survoler une rubrique du menu, un bouton, un réglage : petite infobulle sur le parchemin foncé au contour usé.
2. Survoler un perso (Personnages) : fiche détaillée sur le même parchemin, nom dans la couleur de sa classe, rien
   ne dépasse.
3. Survoler une icône du micro-menu : titre dans la couleur de classe du perso en jeu. Aucune erreur Lua.

## Titres de section en parchemin (0.7.135)

1. Réglages, micro-menu, curseur, buffs et auras, macros, LFG, marchand (panneau et vente), leveling (talents,
   maître, dressage, XP), rangement (recevoir, or), métiers (liste d'achats) : chaque titre de section a un point, le
   titre en petites capitales et un trait fin, dans la couleur de classe du perso en jeu.
2. Une note à droite (nombre de raccourcis, « n objets », journal des talents...) : le trait s'arrête avant, rien ne
   se chevauche. Métiers : « Recettes » et « Où monter » gardent leur trait sous la barre de recherche.
3. Leveling, Talents : titres des trois arbres (points à droite), « Points dépensés » (le trait s'arrête avant
   « tout » quand il est montré), « Plans · classe » (avant le bouton vider), « Prochain talent », « Journal ».
   Quêtes : titre de la carte.
4. Survoler un talent, un sort du maître, un objet : infobulle sur le parchemin foncé, nom d'un objet dans sa
   couleur de qualité.
5. Les en-têtes de colonnes des listes (Perso, Or, Repos...) ne changent pas. Aucune erreur Lua.

## Menus et LFG en parchemin (0.7.136)

1. LFG : ouvrir « Je cherche », les donjons cherchés (Affiner), « Langues » : liste sur le parchemin foncé, titre
   dans la couleur de classe, survol d'une ligne visible ; « tout · aucun » marchent.
2. Cases de rôle, choix de la recherche, ton message, cartes des groupes : léger creux sombre, plus de gris plein ;
   un rôle choisi reste bien visible.
3. « Une place pour toi » : le trait va jusqu'au « n groupe(s) cherché(s) » à droite, sans le chevaucher.

## Plus de gris plein (0.7.138)

1. Parcourir chaque rubrique et les fenêtres collées : plus de bloc gris plein ; cases, aperçus et cartes en léger
   creux sombre ; survol d'une ligne toujours visible ; ligne choisie (LFG, macros, marchand) bien repérable.
2. Rangement » Or : bulle de réglage en parchemin, titre en couleur de classe. Leveling » dressage d'un familier :
   le volet couvre bien la page, même parchemin, rien ne transparaît dessous.
3. Mode édition : panneau, cadres des éléments (liseré de couleur), bulle « tout remettre » en parchemin.
4. Curseur, barre d'XP : aperçu lisible sur fond sombre léger. Aucune erreur Lua.

## Mode test du mode édition (0.7.141, redémarrage du jeu : nouvelle texture)

1. /hydre edit : quatre têtes (Grille, Aimant, Mode test au triangle, Tout remettre), noms lisibles, rien ne déborde.
2. Clic sur « Mode test » : cou et tête en couleur de classe ; le voile sombre part ; les cadres des éléments deviennent
   transparents, leur nom passe au-dessus.
3. Exemples : bouton des buffs (premier buff de ta classe, sur un guerrier inventé, ta touche), messages du LFG (deux
   joueurs, « Mortemines · exemple »), réunir les composants, trajet du rangement (deux persos inventés), barre d'XP
   (niveau 34, repos, quêtes ; même au niveau maximum). Glisser un élément : l'exemple suit ; la barre d'XP se
   redimensionne par un coin.
4. Pendant le mode test, la touche des buffs ne lance rien ; aucun message dans le chat.
5. Recouper « Mode test », puis « Terminer » (ou Échap, ou un combat) : chaque élément revient comme avant (vrai trajet
   s'il y en avait un, sinon caché ; bouton des buffs seulement s'il manque un buff ; vraie barre d'XP). Aucune erreur Lua.

## Icônes aux bords rongés (0.7.143, /reload)

1. Bandeau du haut : icône du perso en jeu aux bords rongés, ombre sombre, lueur de sa couleur toujours là.
2. Personnages, Inventaire, Trésor, trajets (réunir, rangement), LFG, talents, macros, marchand : toutes les icônes
   (classes, objets, sorts) aux bords rongés, plus de liseré ; noms toujours colorés (classe, qualité).
3. Petites icônes (trajets, 20 à 22 px) : lisibles. Classe inconnue (LFG « ? ») : case sombre aux bords rongés.
4. Aucune erreur Lua.

## Taille de la fenêtre à la souris (0.7.190, /reload)

1. Six petits points dans le coin en bas à droite, un petit trait au milieu du bord du bas ; blancs au survol, avec
   leur infobulle.
2. Glisser le coin : toute la fenêtre grandit ou rétrécit sans à-coups (60 à 140 %, arrondi aux 5 %
   au relâchement), le coin haut gauche ne bouge
   pas et elle s'arrête au bord de l'écran. Réglages » Échelle montre la même valeur.
3. Glisser le bord du bas : la fenêtre s'allonge, jamais plus courte qu'au départ, et s'arrête au bas de l'écran
   (le haut ne bouge pas). Un simple clic sur une poignée ne change rien.
4. Fenêtre allongée, ouvrir chaque rubrique : plus de lignes dans l'Inventaire, Métiers, Quêtes, Rangement (ses
   onglets), Macros, LFG, journal des talents ; rien ne se chevauche, la molette va jusqu'au bout.
5. Double-clic sur le coin : 100 %. Double-clic sur le bord : hauteur de départ.
6. /reload : taille et place gardées. L'icône recharger marche toujours après un changement de taille.
7. Réglages » Verrouiller la fenêtre : les deux poignées disparaissent ; décoché, elles reviennent.
8. Entrer en combat pendant un glissé : il s'arrête, aucune erreur Lua.
