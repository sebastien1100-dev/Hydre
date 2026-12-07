# Module Marchand : tests en jeu

## Étape 1 · onglet « Réassort » (0.7.42, docs/maquette-marchand-reassort.png)

1. Redémarrer le jeu (nouveaux fichiers). Écran Modules : « Marchand » activé ; la rubrique « Marchand » est dans le
   menu, sous Rangement. Couper le module : la rubrique disparaît ; le rallumer : elle revient.
2. Rubrique Marchand : à gauche tous les persos (celui en jeu en premier), icône, nom en couleur de classe, « N
   objet(s) · M suggéré(s) » ; à droite la liste du perso choisi (clic sur un autre perso : sa liste).
3. Paladin qui connaît Intervention divine (Bière Bénite) : 5 s après la connexion, section « Suggéré · paladin »
   avec Symbole de divinité « pour Intervention divine », 5 proposés. Changer la quantité (taper puis Entrée), puis
   « Ajouter » : la ligne passe dans la liste avec cette quantité.
4. « Non » sur une suggestion : elle disparaît, « 1 refusée(s) · revoir » à droite du titre ; clic dessus : elle
   revient.
5. Ligne suivie : « A » = ce qu'il a dans ses sacs ; « Acheter » = ce qui manque (en or) ou « - » ; « Prix » : « - »
   (les prix viendront avec l'étape 2). À gauche, « Manque » montre le premier objet qui manque (« 3 Symbole de
   divinité ») ou « ok ».
6. Quantité 0 puis Entrée, ou clic droit sur la ligne : l'objet n'est plus suivi.
7. « Ajouter un objet » : taper au moins 2 lettres d'un objet déjà vu sur le compte (« flèche ») : un petit menu
   propose les objets ; clic : ajouté avec 10. Glisser un objet des sacs sur le champ ou sur la liste : ajouté.
8. Survol d'une ligne : infobulle de l'objet. Survol de la case « Garder » : son aide.
9. Mage, prêtre, druide, voleur, chaman, démoniste (si disponibles) : leurs composants sont proposés (Poudre des
   arcanes, Bougie sanctifiée, Baies sauvages, Poudre éclipsante, Ankh, Pierre infernale...) ; jamais le Fragment
   d'âme. Un perso sans sort à composant : pas de section « Suggéré ».
10. Beaucoup d'objets : la molette fait défiler la liste de droite.
11. Aucune erreur Lua.

## Étape 2 · panneau chez le marchand et achats (0.7.43, docs/maquette-marchand-panneau.png)

1. Redémarrer le jeu (nouveau fichier). En bas de l'onglet Réassort : « Acheter tout seul à l'ouverture d'un
   marchand » (Désactivé) et « Ne jamais dépenser plus de » (5 po) ; changer le curseur, /reload : la valeur reste.
2. Perso avec un objet suivi qui manque (ex. Symbole de divinité, garder 5, en avoir 2), chez un marchand qui le
   vend : le panneau se colle à droite de la fenêtre du marchand. Nom du perso en couleur de classe, nom du
   marchand à droite ; ligne « Symbole de divinité · 2 sur 5 · ×3 » et son prix ; « Achat » en rouge ; « Place dans
   les sacs : N cases libres · M à prendre ».
3. Un objet suivi que ce marchand ne vend pas : ligne grisée « pas ici » (ou « pas ici · vendu par X (zone) » si
   Hydre a déjà vu un marchand qui le vend).
4. « Acheter » : les objets arrivent dans les sacs, message « Réassort acheté : ... » ; le panneau se met à jour
   (ou se ferme s'il ne manque plus rien).
5. Plafond à 1 po et un réassort plus cher : seule une partie est achetée, « plafond atteint » sous la ligne ;
   bouton grisé ensuite, son infobulle le dit. Fermer et rouvrir le marchand : le plafond repart de zéro.
6. Objet vendu par lot (flèches par 200) : achat par lots entiers.
7. Sacs pleins : bouton grisé, infobulle « Il manque N case(s) dans les sacs ».
8. « Acheter tout seul » activé : en ouvrant le marchand, l'achat se fait sans clic (dans le plafond).
9. Onglet Réassort : la colonne « Prix » montre le prix des objets vus chez un marchand.
10. Fermer la fenêtre du marchand : le panneau se ferme. Chez un marchand où rien ne manque, ou qui ne
    vend aucun des objets qui manquent : pas de panneau.
11. Liste d'achat du module Métiers en même temps : les deux panneaux côte à côte, sans se chevaucher.
12. Aucune erreur Lua.

## Étape 3 · vente (0.7.44, docs/maquette-marchand-vente.png)

1. Redémarrer le jeu (nouveau fichier). Rubrique Marchand : onglets « Réassort » et « Vente » en haut à droite ;
   clic : on passe de l'un à l'autre (l'onglet choisi en blanc, souligné).
2. Onglet Vente, à gauche : « Vendre les objets gris » (Activé), « Vendre aussi les objets marqués « à vendre » »
   (Activé), « Vendre tout seul » (Désactivé). Changer, /reload : les choix restent.
3. À droite, « À vendre » : « Ajouter un objet » (nom ou objet glissé) ; l'objet apparaît, nom en couleur de
   qualité ; « retirer » l'enlève. Pareil pour « Jamais vendre » ; un gris y montre « gris, mais gardé ». Un objet
   ajouté à une liste quitte l'autre.
4. Chez un marchand avec des gris dans les sacs : le panneau s'ouvre (même si rien ne manque), section « À vendre »
   (gris en gris, objets marqués avec « marqué « à vendre » »), « Vente » en vert au bilan, « N cases libérées ».
5. « Vendre » : les objets partent, message « Vendu : N objet(s), ... » ; le panneau se met à jour ou se ferme.
   Un objet de « Jamais vendre » reste dans les sacs. Infobulle de « Vendre » : rappelle l'onglet Rachat.
6. Onglet Vente : « Gagné · 30 j » montre la somme, « N objets vendus », et le perso dans la liste avec ce qu'il a
   gagné.
7. Gris coupé : les gris ne sont plus proposés ; liste coupée : les objets marqués non plus.
8. « Vendre tout seul » activé (et « Acheter tout seul » aussi) : à l'ouverture, Hydre vend puis achète, sans clic.
9. Objets à vendre et réassort en même temps : boutons « Vendre » à gauche, « Acheter » à droite.
10. Aucune erreur Lua (et aucun message « action bloquée » en vendant).
11. (0.7.77) Ta liste « à vendre » d'avant est toujours là (onglet Vente). Un objet mis à vendre depuis
    Désenchanter : « depuis Désenchanter » sous son nom (onglet Vente) ; chez un marchand, « à vendre · depuis
    Désenchanter » et un trait turquoise, parti à la réouverture du marchand ; il est vendu. « retirer » l'enlève.
