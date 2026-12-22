# Progression : tests en jeu

## 3.1 Talents (0.3.2)

**Redémarrer le jeu** (nouveaux fichiers), pas seulement /reload.

1. Écran Modules : « Progression » (activé). Menu : « Progression » dans son propre groupe, sous l'Inventaire.
2. Rubrique Progression, avec un perso de niveau 10 ou plus : en haut, une icône de classe par perso (survol : nom,
   niveau, lieu ; le choisi souligné), puis son nom en couleur de classe et « niv. N · X points, Y libre(s) » ;
   à droite « Talents » (blanc), « Maître » et « XP » en gris (infobulle « Bientôt. »).
3. Les trois arbres côte à côte, avec leurs noms (paladin : Sacré, Protection, Vindicte) et les points dans chacun ;
   icônes du jeu ; talents pris : liseré de la couleur de classe et rang (« 3/3 » doré au maximum).
4. Journal au premier passage : « Avant Hydre : N point(s), pris avant le JJ/MM » (aucune étape : leur date est
   inconnue).
5. Plan : cliquer des talents ; « Plan 1 » est créé ; chaque clic ajoute un point (« 0 » 2 » sur le talent, liseré
   gris) ; le prochain talent a un liseré blanc ; clic droit : retire la dernière étape. Infobulle d'un talent : rang,
   points prévus, aide.
6. Liste « Plans · Paladin » sous les arbres : « + nouveau plan » ajoute « Plan 2 » ; chaque ligne : nom, « N étape(s)
   · niv. 10 à M » ; le plan suivi en blanc avec un point turquoise et « suivi par ... » ; clic sur une ligne : ce plan
   devient suivi ; au survol seulement : « renommer » (fenêtre, Entrée valide) et « supprimer » (confirmation) ;
   plus de 3 plans : la molette fait défiler. Un autre perso de la même classe voit les mêmes plans.
7. Prochain talent : nom et rang, « niv. N · arbre » ; journal (deux lignes par étape) : les 2 prochaines étapes
   (« prévu » en gris, « prochain » en blanc) au-dessus du trait ; en haut à droite « N à venir ».
8. Prendre un talent (fenêtre des talents du jeu) : une étape apparaît en haut du journal (niveau, nom, rang,
   « JJ/MM · temps de jeu », si /played a été tapé une fois). Le plan avance.
9. Point libre et plan : bouton « Placer ce point » : le point est placé, message dans le chat, journal à jour.
10. Rappel (interrupteur activé) : au passage de niveau, « prochain talent : X (r/max). » dans le chat.
11. Placement automatique (interrupteur activé) : au passage de niveau, le point du plan est placé tout seul, avec un
    message ; talent impossible (rangée fermée) : un seul message d'erreur.
12. Choisir un autre perso : ses talents (relevés à sa dernière connexion) et son journal ; perso jamais relevé : la
    phrase « Talents pas encore relevés... ».
13. Couper le module : la rubrique disparaît ; le rallumer : plans et journal sont gardés.
13b. Survoler un talent (0.7.13) : une carte avec l'icône (liseré de classe), le nom, « arbre · rang r / max », des
    points à droite (pleins : appris, cerclés : prévus au plan, gris : libres) ; la description du jeu ; « PLAN »
    (appris, prévu, raison si on ne peut pas l'ajouter) ; l'aide des clics sous un trait.
14. Aucune erreur Lua (clics, plans, changement de perso, passage de niveau, combat).

## 3.2 Maître de classe (0.3.20)

**Redémarrer le jeu** (nouveaux fichiers), pas seulement /reload.

1. Rubrique Progression : les onglets « Talents » et « Maître » se cliquent (le choisi en blanc souligné) ; « XP »
   reste gris (« Bientôt. »). Onglet Maître avant toute visite : la phrase « Sorts du maître pas encore relevés... ».
2. Ouvrir le maître de classe (filtres « disponible » et « indisponible » cochés) : le panneau « Hydre · à apprendre
   ici » s'ouvre à droite de sa fenêtre : sorts apprenables maintenant (case cochée, icône, nom, rang, prix),
   sélection, votre or, « Apprendre la sélection », « Plus tard : N sort(s)... », interrupteur « Acheter tout seul ».
   Fermer le maître : le panneau disparaît. Un maître de métier ou d'armes : pas de panneau.
3. Décocher un sort dans le panneau : il passe en gris, la sélection baisse ; l'onglet Maître le montre barré.
4. « Apprendre la sélection » : les sorts cochés sont appris un par un, message « N sort(s) appris chez le maître
   (prix) », la liste se met à jour. Pas assez d'or : « N sort(s) attendent : pas assez d'or. »
5. Onglet Maître : « Maintenant · niv. N » (coût, « N sort(s) à apprendre ») , « Jusqu'au niv. 60 », « Économie »
   (vert) ; par niveau les sorts en pastilles et le coût à droite ; le niveau actuel en blanc avec un point turquoise.
   Molette : la liste défile par niveau.
6. Clic sur une pastille : sautée (barrée, grise) avec ses rangs suivants ; re-clic : reprise avec les rangs
   précédents ; Maj-clic : ce rang seul. Économie et coûts suivent. Survol : prix, état, aide.
7. Sorts de talent (Bouclier sacré, Horion sacré...) : gris, non comptés tant que le talent n'est ni appris ni dans le
   plan ; ajouter le talent au plan : ils deviennent choisis.
8. Achat automatique (interrupteur activé, onglet ou panneau) : à l'ouverture du maître, les sorts choisis sont
   appris tout seuls.
9. Rappel (activé) : au passage de niveau, « niveau N : X sort(s) à apprendre chez le maître (prix). » s'il y en a.
10. Un autre perso de la même classe : mêmes sorts sautés ; avant sa propre visite, Hydre suppose appris les sorts
    sous son niveau.
11. Aucune erreur Lua (ouvrir / fermer le maître, acheter, changer d'onglet, de perso).

## 3.3 XP (0.3.27)

**Redémarrer le jeu** (nouveaux fichiers), pas seulement /reload.

1. Rubrique Progression : l'onglet « XP » se clique ; à côté du nom du perso, « niv. N · X % du niveau ».
2. Repères : « XP par heure » (« - » et « pas encore assez de jeu relevé » au début), « Niveau N+1 dans »
   (« env. 1 h 20 » ou « ? », XP à faire), « Cette séance » (+XP en vert, depuis combien de temps), « Repos » (XP
   doublées encore, en turquoise). Barre du niveau : XP faite en couleur de classe, part reposée en turquoise.
3. Tuer un monstre : « Cette séance » et la barre d'aujourd'hui (blanche) montent ; /reload : la séance est gardée.
4. Rendre une quête : « D'où vient l'XP » : la part des quêtes (doré) monte.
5. Passer un niveau : point turquoise avec le niveau au-dessus de la barre du jour ; ligne « niv. N · JJ/MM »
   en haut de « Niveaux » avec le temps de jeu passé au niveau d'avant (« ? » si inconnu) ; moyenne.
6. Survol d'une barre : date, XP, temps de jeu, XP par heure, niveau atteint.
7. Perso au niveau maximum : « - », « niveau maximum », barre pleine.
8. Autre perso (icône en haut) : son XP à lui.
9. Aucune erreur Lua (gains d'XP, quêtes, passage de niveau, changement d'onglet).
10. Icône « Tout le compte » (trois cous turquoise, avant les persos, séparée par un trait ; infobulle) : onglet XP
    du compte ; « Talents » et « Maître » ramènent au perso en jeu. Repères : XP par heure (tous les persos), « XP · 7 j »
    (« sur N perso(s) »), « Niveaux · 7 j », « Repos plein » (N / M). Pas de barre du niveau.
11. XP par jour du compte : chaque barre découpée par perso, couleur de sa classe ; survol : date, XP du jour, une
    ligne par perso (nom en couleur de classe, XP). Liste des niveaux : perso, niveau, date, temps de jeu.
12. Cliquer l'icône d'un perso : retour à son XP ; Talents et Maître de nouveau cliquables.

## 3.3b Barre d'XP (0.7.29)

**Redémarrer le jeu** (nouveau fichier), pas seulement /reload.

1. Perso sous le niveau maximum : une barre fine au-dessus des barres d'action, XP faite en couleur de classe,
   repos en turquoise à la suite, un repère tous les 10 %. La barre du jeu est inchangée.
2. Au-dessus : « niv. N   X %   Y XP à faire » à gauche, « niv. N+1 dans env. ... » à droite. En dessous :
   « repos ... » (turquoise) et « N quête(s) à rendre +... » (or) à gauche, « ... XP/h » à droite. Seulement ce
   qui a une valeur ; rien ne se chevauche, même sur une barre étroite ; textes lisibles sur un décor clair.
3. Finir une quête sans la rendre : la part or et le texte apparaissent ; la rendre : ils disparaissent, la part de
   classe avance.
4. Survol : infobulle au-dessus, nom et niveau en couleur de classe, sept lignes (XP du niveau, à faire, repos,
   quêtes, XP par heure « séance » ou « 7 j », niveau suivant dans, cette séance).
5. Leveling, onglet « Barre » (entre XP et Maître) : pas d'icônes de persos, « Barre d'XP · réglages du compte... »,
   aperçu conforme à la barre en jeu ; chaque interrupteur change la barre en jeu tout de suite.
6. « Textes au survol seulement » activé : textes cachés, montrés au survol de la barre. « XP de la séance » activé : « +N XP en ... ».
7. Afficher la barre coupé : plus de barre. Au niveau maximum (autre perso) : barre cachée ; « Cacher au niveau
   maximum » coupé : barre pleine, « niv. 60 » seul.
8. Mode édition : cadre « Barre d'XP » ; glisser, coins pour la taille, largeur et hauteur tapées ; « Réglages »
   ouvre l'onglet Barre. Place et taille gardées après /reload et sur un autre perso.
9. Couper le module Leveling : la barre disparaît, plus de cadre dans le mode édition. Aucune erreur Lua.

## 3.1b Panneau des talents (0.7.30)

**Redémarrer le jeu** (nouveau fichier), pas seulement /reload.

1. Ouvrir la fenêtre des talents du jeu : le panneau « Hydre · plan de talents » se colle à sa droite ; rien
   n'a changé dans la fenêtre du jeu.
2. En-tête : perso et niveau en couleur de classe ; à droite, le plan suivi et les points libres.
3. Prochain talent : icône, « Nom r/max », « niv. N · arbre » ; sans plan : « Aucun plan ».
4. Un point libre : « Placer le point » le place (message dans le chat), le journal avance. Sans point libre :
   « Aucun point à placer », grisé ; en combat : grisé.
5. Journal identique à celui de l'onglet Talents (prévus, prochain, pris), « N à venir » à droite.
6. « Placer les points tout seul » : même état que dans l'onglet Talents ; le changer ici le change là-bas.
7. Fermer la fenêtre des talents (ou passer à l'onglet du grimoire, s'il y en a un) : le panneau se ferme.
   Aucune erreur Lua.

## 3.2b Démons et familier (0.3.36)

**Un /reload suffit** (aucun nouveau fichier).

1. Démoniste, onglet Maître : choix « Sorts du démoniste / Démons » au-dessus des repères. Avant toute visite :
   « Grimoires pas encore relevés... ».
2. Ouvrir le maître des démons (fenêtre de marchand) : panneau « Hydre · à apprendre ici » à droite, grimoires
   utilisables maintenant (pas appris, pas déjà dans les sacs), « Acheter la sélection ». Un autre marchand : pas de
   panneau.
3. « Démons » : à droite « Grimoires du maître des démons · relevés le JJ/MM » ; « Par démon » : Diablotin, Marcheur du
   Vide, Succube, Chasseur corrompu (Autres si un sort n'est pas reconnu) ; pastilles sort, rang, « niv. N » ;
   coût par démon ; clic : sauter / reprendre.
4. « Acheter la sélection » : grimoires achetés un par un, message « N grimoire(s) acheté(s)... utilisez-les » ; ils
   disparaissent du panneau (dans les sacs).
5. Démon invoqué : ses sorts sont notés appris (le grimoire de ce rang et ceux d'avant ne sont plus proposés).
6. Chasseur, maître des familiers : panneau avec ses techniques ; onglet Maître, « Familier » : techniques par niveau ;
   « Sorts du chasseur » ne les contient pas.
7. Aucune erreur Lua (marchands, maître des démons, des familiers, achats).

## 3.2d Dressage du familier (0.3.48)

**Redémarrer le jeu** (nouveaux fichiers), pas seulement /reload.

1. Chasseur, onglet Maître, « Familier » : avant tout relevé, « Dressage pas encore relevé... ».
2. Familier invoqué, ouvrir Dressage des bêtes : pas de panneau Hydre ; l'onglet montre le familier (famille, niveau,
   loyauté), « Dressage relevé le JJ/MM », les techniques et leurs rangs (« rang N · X pt »).
3. Clic sur un rang : « Plan 1 » est créé, le rang est visé ; re-clic : le rang d'avant. « + nouveau » : Plan 2.
   Points du plan sur les points du familier, « actives N / 4 », barre.
4. Liserés : couleur de classe = appris par le familier ; blanc = à enseigner ; doré = à acheter ; gris souligné =
   à apprivoiser ; éteint = hors du plan. Survol : description (si connue), état, niveau requis.
5. « À faire pour ce plan » : Apprivoiser (avec « Voir dans Forever Bestiary » si l'addon est installé : ouvre sa
   fenêtre), Enseigner (total de points), Acheter (niveau, prix).
6. Sorts du chasseur : ne contiennent ni le dressage ni les techniques du familier.
7. Aucune erreur Lua (dressage, plans, changement de perso).

## 3.2c Barres d'action (0.4.15)

1. Apprendre un rang supérieur chez le maître (ex. Boule de feu rang 2) sans toucher aux barres : dans le panneau
   Hydre, partie « Barres d'action » : « 1 ancien rang », « Boule de feu rang 1 » rang 2 », « barre 1, case 2 ».
2. « Remplacer sur les barres » : la case montre le rang 2 (infobulle du sort), rien d'autre ne bouge, le curseur est
   vide, message dans la discussion ; la partie disparaît.
3. Raciales et sorts sans rang : jamais listés.
4. Interrupteur « Remplacer tout seul les anciens rangs » (panneau et bas de l'onglet Maître, même réglage) : activé,
   le prochain rang appris est posé tout seul.
5. En combat : bouton grisé, rien ne bouge ; remplacement tout seul fait à la sortie du combat.
6. Aucune erreur Lua, pas de « action bloquée ».

## Enseigner au familier par un bouton protégé (0.7.52)

1. Redémarrer le jeu. Dressage des bêtes ouvert, panneau Hydre à côté, deux rangs cochés : « Enseigner la
   sélection » au survol comme avant.
2. Un clic : le premier rang est enseigné (points du familier en moins), sans « action bloquée » ni erreur Lua ;
   la ligne de la technique se sélectionne dans la fenêtre du jeu ; la liste se met à jour et le clic suivant
   enseigne le rang suivant.
2b. Rang coché dont la ligne est hors de la liste visible du jeu : un clic écrit jusqu'où faire défiler ; après
   défilement, le clic l'enseigne.
3. Décocher un rang : il n'est pas enseigné. Fermer le Dressage : panneau et bouton partis (plus rien de cliquable
   à cet endroit).
15. Talents, curseur « Points dépensés » : glisser vers la gauche fait disparaître les points du plan niveau par
    niveau (« 1 » 3 » sur les talents montés plus tard), « aperçu au niv. N · x points sur y » sous le nom, journal grisé
    après le repère « au niv. N » ; clic sur un talent sans effet ; « tout le plan » remet tout ; la liste des plans
    reste entière dans la fenêtre (rien de coupé en bas).

## Bouton « Enseigner » caché en combat (0.7.89)

1. Chez le dresseur de familiers, panneau ouvert : entrer en combat, fermer le dresseur. Cliquer là où était
   « Enseigner » : rien ne se passe. Après le combat, rouvrir le dresseur : « Enseigner » marche comme avant.

## Grimoires pas encore chargés (0.7.102)

1. Démoniste, juste après la connexion (objets pas encore chargés) : ouvrir le maître des démons. Panneau des
   grimoires : aucun « niv. 0 » ; au plus une ou deux secondes après, chaque grimoire a son vrai niveau.
2. Achat des grimoires : seuls ceux de ton niveau ou en dessous sont achetés, jamais un d'un niveau plus haut.
3. Page Leveling, démons : les niveaux des grimoires sont justes. Aucune erreur Lua.

## Durée de la séance d'un autre perso (0.7.108)

1. Page Leveling, XP : choisir un perso pas connecté. « Dernière séance » : « XP en » la durée de cette séance
   (quelques minutes ou heures), jamais des jours.
2. Le perso connecté : « Cette séance », la durée grandit pendant qu'on joue, comme avant. Aucune erreur Lua.

## Barre d'XP au style d'Hydre (0.7.142, redémarrage du jeu : nouvelles textures)

1. La barre a des bords rongés, posée sur une fine bande de parchemin ; XP faite en couleur de classe, repos en couleur
   de classe pâle et rayée (bien distinct), quêtes à rendre en or pâle, piste sombre, dixièmes visibles.
2. Leveling » Barre : « Fond en parchemin » coché : une bande plus large passe sous la barre et ses textes (en jeu et
   dans l'aperçu) ; décoché : la bande fine revient. Gardé après /reload.
3. Mode édition : changer la largeur et la hauteur (2 à 24) : les bords rongés et les rayures suivent, rien ne déborde.
4. Survol : infobulle comme avant. Aucune erreur Lua.
5. Couleurs (0.7.161) : après l'XP faite, l'XP des quêtes à rendre en jaune, puis le repos en bleu rayé ; texte
   « repos » en bleu ; beaucoup de repos : les quêtes restent visibles, le repos est rogné au bout de la barre.
6. Page Leveling (0.7.162) : part reposée de la barre du niveau en bleu, texte sous « Repos » en bleu ; vue du
   compte : texte sous « Repos plein » en bleu.

## Description au premier survol (0.7.170)

1. Après un redémarrage du jeu, Leveling, Talents : survoler un talent jamais survolé (ex. « Vague de soins améliorée »)
   : la description apparaît dans l'infobulle sans repasser dessus (au plus un court instant après). Idem dans les
   autres arbres et avec un objet jamais vu dans l'Inventaire.

## Taille de la barre d'XP dans l'onglet Barre (0.7.174)

1. Leveling, Barre : « Largeur » (150 à 2400 px) et « Hauteur » (2 à 24 px) changent la barre en jeu tout de suite,
   centrée à sa place ; l'aperçu suit la hauteur. Taille gardée après /reload ; le mode édition montre la même.
2. Taille changée au mode édition : les curseurs la reprennent en revenant dans l'onglet.

## Textes de la barre d'XP au démarrage (0.7.175)

1. Redémarrer le jeu : sur la barre d'XP, la ligne du haut (niveau, pourcentage, XP à faire) est là dès l'arrivée
   en jeu (au plus quelques secondes après), comme la ligne du bas. Après /reload aussi.
