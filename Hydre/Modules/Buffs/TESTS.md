# Module Buffs et auras : tests en jeu

## Étape 1 · bouton, mes buffs, groupe, plan d'un paladin (0.7.49, docs/maquette-buffs.png)

1. Redémarrer le jeu (nouveaux fichiers). Écran Modules : « Buffs et auras » activé ; la rubrique « Buffs et auras » est dans le menu,
   sous Curseur. Couper le module : la rubrique et le bouton disparaissent ; le rallumer : ils reviennent.
2. Prêtre (ou mage, druide) sans Robustesse : 2 s après la connexion, le bouton flottant apparaît : icône du sort,
   « rang N · absent », « » toi », « toi ». Clic : le sort part sur toi ; le bouton passe au suivant ou s'efface.
3. Cibler un joueur de bas niveau sans le buff : le bouton propose la cible, avec un rang plus bas (rang que la cible
   peut recevoir, sans message « cible de niveau trop bas »). Clic : le sort part sur la cible.
4. Buff qui finit dans moins de 2 min : « finit dans 1 min » en or. « Prévenir avant la fin » à 0 : plus proposé.
5. Rubrique Buffs, « Mes buffs » : les sorts connus, rang et niveau ; décocher « cible » pour Robustesse : la cible
   n'est plus proposée pour ce sort. Feu intérieur : seulement « toi ». Survol d'une ligne : infobulle du sort.
6. En groupe : « Groupe » montre chaque membre, en vert ce qu'il a, en or ce qui manque ; « N sur M couverts ».
   Le bouton propose les membres sans le buff (pas ceux trop loin, morts ou déconnectés).
7. « Dans l'ordre : cible, toi, groupe » coupé : toi d'abord.
8. Touche : clic sur la case, appuyer sur une touche (ex. Maj-F) : elle lance le buff proposé ; Échap annule ; clic
   droit : plus de touche.
9. Combat : avec « Hors combat seulement », le bouton se cache en entrant en combat et revient après ; sans, il reste
   mais ne change plus. Aucune erreur « action bloquée ».
10. Mode édition (quatre flèches) : « Buffs à la volée » se déplace ; gardé après /reload. « Taille du bouton » :
    l'icône grossit.
11. Paladin : à droite « Bénédictions par classe » (une liste par classe, familiers compris) : seulement
    les bénédictions connues. En groupe, le bouton propose la bénédiction prévue
    pour la classe de chaque membre (et de son familier). Aucune aura : « Aura de dévotion » proposée sur toi ; liste
    de l'aura : celles connues ; interrupteur coupé : plus de rappel.
12. Chasseur sans aspect : le bouton propose l'Aspect du faucon (meilleur rang) sur toi ; à droite, bloc « Aspect » :
    liste : aspects connus (jamais guépard ni meute) ; en guépard : rien n'est proposé.
    Aura de précision (talent) : dans « Mes buffs ».
13. Rien ne manque : l'aperçu montre le bouton en exemple, pâle (« exemple · rien ne manque »), avec un sort connu.
14. Mode réduit : le bouton (et l'aperçu) n'est plus que l'icône avec sa pastille de touche ; liseré à la couleur
    de qui reçoit le buff (la tienne pour toi). Coupé : le bouton complet revient.

Étape 2 : plusieurs paladins (docs/maquette-buffs-repartir.png ; deux persos paladins du compte, ou un ami)
15. Seul paladin : une seule colonne, ni « Répartir » ni « Suivre le plan reçu ».
16. Deux paladins avec Hydre : la colonne de l'autre apparaît (nom, « Hydre », bénédictions connues en couleur),
    avec ses choix ; changer un de ses choix chez lui le change chez toi en quelques secondes.
17. Même bénédiction sur une classe chez les deux : cases en rouge, « 1 doublon : … » en bas, détail au survol.
18. « Répartir » : plus de doublon ; Rois chez qui l'a ; chez l'autre, le plan arrive (« plan de X appliqué »).
    « Suivre le plan reçu » coupé chez lui : il garde ses choix (« plan de X reçu, pas suivi »).
19. Auras : une colonne chacun ; « Répartir » donne une aura différente à chacun.
20. Un paladin avec PallyPower : colonne « PallyPower » avec son plan ; après « Répartir », PallyPower montre le
    nouveau plan chez lui (s'il accepte les plans des autres, ou si tu es chef du groupe).
21. Un paladin sans addon : colonne « sans addon », des « ? » ; « Répartir » ne compte pas sur lui.
22. Le bouton flottant propose toujours ta bénédiction (celle de ta colonne).


Étape 3 : au-dessus des alliés (docs/maquette-buffs-allies.png ; redémarrer le jeu : nouveau fichier)
23. Page : partie « Au-dessus des alliés » en bas à droite, avec le petit aperçu (une seule ligne s'il manque de
    place, chez le paladin). Coupé au départ.
24. L'activer : les barres de nom alliées s'allument ; au-dessus d'un allié du groupe à qui il manque ton buff,
    son icône ; plus rien dès qu'il l'a reçu. Rien au-dessus de ceux qui ont tout.
25. Plusieurs buffs qui manquent : plusieurs icônes côte à côte (trois au plus). « Taille » les agrandit.
26. En combat : les icônes restent (figées), suivent toujours les alliés ; remises à jour après le combat.
27. Le couper (ou couper le module) : icônes parties, barres de nom alliées remises comme avant.
28. En donjon : icônes si le jeu le permet ; sinon rien, sans erreur.

Joueurs croisés (0.7.53, docs/maquette-buffs-croises.png ; /reload suffit)
29. Page : interrupteur « Les joueurs croisés » sous « Dans l'ordre » (infobulle), coupé au départ ; la colonne de
    gauche tient sans déborder (aussi avec « Mode réduit »).
30. L'activer en monde ouvert, près d'un joueur ami sans ton buff : barres de nom des joueurs amis allumées, celles
    des PNJ amis coupées ; le bouton le
    propose (« joueur croisé ») après la cible, toi et le groupe ; « Ensuite » écrit « croisé ».
31. Clic (ou touche) : le joueur est ciblé, reçoit le buff (bon rang pour son niveau), ta cible d'avant revient
    (aucune s'il n'y en avait pas). Le bouton passe au suivant.
32. Hors de vue : le jeu refuse ; le joueur est passé 2 min, le bouton propose le suivant. Sort pas prêt ou pas de
    mana : le même joueur reste proposé. Clic à la souris et touche : un seul sort par appui.
32b. En combat (bouton gardé ou non) : la touche ne change jamais ta cible.
33. Rien proposé : en ville ou à l'auberge, à cheval ou en vol, sur un joueur en combat, sur un joueur JcJ (toi pas JcJ),
    sur un joueur qui a déjà le buff (même d'un autre lanceur, même s'il finit bientôt).
33b. En donjon : les joueurs croisés hors de ton groupe sont proposés aussi (après le groupe).
34. Paladin : la bénédiction prévue pour sa classe. Icônes « au-dessus des alliés » : aussi sur les joueurs croisés.
35. Le couper : plus de joueurs croisés ; barres de nom (joueurs et PNJ amis) remises comme avant (sauf si « Au-dessus des alliés » est
    activé).

Remercier qui te buffe (0.7.54, docs/maquette-buffs-merci.png ; /reload suffit)
36. Page : la touche se règle dans l'en-tête de l'aperçu (case à droite de « TOUCHE » : clic puis la touche, clic
    droit pour l'enlever, infobulle) ; plus de ligne « Touche » en bas ; la colonne de gauche tient.
37. « Remercier qui te buffe » activé, seul hors donjon : un joueur te buffe » ton perso lui fait une émote (merci,
    révérence, salut ou acclamer, au hasard).
38. Le même joueur te rebuffe dans les 2 min : pas de seconde émote. Un autre joueur : oui.
39. Rien : en groupe, en donjon, en combat, coupé (coupé au départ), ou un buff que tu te poses toi-même.


Enchantements d'arme du chaman (0.7.55, docs/maquette-buffs-chaman.png ; /reload suffit)
40. Chaman : dans « Mes buffs », une ligne par enchantement d'arme appris, bouton rond dans « Toi » ; Croque-roc
    choisi au départ ; cliquer un autre le choisit ; recliquer celui choisi : aucun (infobulle).
41. Partie « Arme » sous les sorts : ton arme en main droite (icône, nom à la couleur de qualité), « aucun
    enchantement » ou « enchantée · finit dans 4 min », et « prévu : Arme Langue de feu ». Sans arme : « pas d'arme
    en main droite ».
42. Arme sans enchantement : le bouton propose l'enchantement choisi (« arme · main droite »), clic : posé, le bouton
    passe au suivant (ou se cache).
43. L'enchantement finit bientôt (moins que « Prévenir avant la fin ») : proposé de nouveau ; arme changée : relu.
44. Aucun choisi, pas d'arme, ou une pierre à aiguiser posée : rien proposé pour l'arme. Autres classes : rien de
    changé.

PNJ alliés (0.7.55)
48. Paladin, un PNJ allié en cible (garde, marchand...) : rien proposé pour lui ; un familier de joueur en cible : sa
    bénédiction proposée comme avant. Autres classes : un PNJ en cible, rien (comme avant).
49. Paladin : un joueur béni par un paladin plus haut niveau (même bénédiction, rang plus fort) ou d'une bénédiction
    supérieure : rien n'est proposé pour lui, même dans les dernières minutes ; avec un rang plus faible que le tien,
    ta bénédiction est proposée quand elle finit bientôt.
50. Prêtre (ou druide, mage) : un joueur qui porte la Robustesse d'un prêtre plus haut niveau, ou la Prière de
    robustesse : rien n'est proposé pour lui, même quand elle finit bientôt.
51. (0.7.66) En donjon, groupé : un membre loin (hors de vue) n'est pas proposé, le bouton propose le suivant à
   portée ; revenu près de toi, il est proposé. /hydre buffsgroupe : aucun membre du groupe en « around ».

## /reload en combat (0.7.90)

1. Une touche attachée au bouton des buffs. En combat (mannequin d'entraînement), taper /reload. Aucune erreur Lua,
   aucun « action bloquée ». À la fin du combat, le bouton apparaît et la touche marche.

## Cadre du bouton (0.7.101)

1. Buffs et auras, réglages d'affichage : « Cadre du bouton » activé par défaut, le bouton comme avant.
2. Le couper : à l'écran, plus de fond sombre ni de liseré autour du bouton (mode réduit ou non) ; l'aperçu pareil.
   Le clic lance toujours le buff ; le survol éclaire toujours la place du bouton.
3. Le rallumer : le cadre revient. /reload : le réglage est gardé. Aucune erreur Lua.

## Bords rongés (0.7.115, redémarrer le jeu)

1. Le bouton des buffs à la volée et l'aperçu de Buffs et auras : icône aux bords rongés sur une ombre noire un peu
   plus grande, touche en bleu avec un contour noir en haut à droite (plus de pastille).
2. Changer la taille du bouton : ombre et touche suivent. Mode réduit et mode complet : rien ne se chevauche.
3. Clic : le buff part comme avant. Aucune erreur Lua.

## Cadre en parchemin (0.7.137)

1. Bouton des buffs à la volée avec « Cadre du bouton » : fond de parchemin foncé au contour usé, plus de cadre gris ;
   survol, clic et infobulle du sort comme avant.
2. « Cadre du bouton » coupé : plus de fond du tout. Aperçu de la page Buffs et auras : pareil.
3. Bouton des buffs (0.7.158) : toujours l'icône seule avec sa touche, sans cadre ; liseré de la couleur de qui reçoit
   le buff (sur soi : ta classe). Réglages « Mode réduit » et « Cadre du bouton » absents. Aperçu de la page : pareil.
4. Page Buffs et auras (0.7.159) : le trait après « APERÇU » s'arrête avant « TOUCHE », sans passer dessous.
5. Au-dessus des alliés (0.7.160) : l'icône du buff qui manque est à droite du nom de l'allié, avec Platynator comme
   avec les barres du jeu ; elle clignote trois fois quand elle arrive, puis reste pleine ; le buff donné puis
   retombé : elle clignote de nouveau.
