# Savoir-faire : tests en jeu

## 4.1 Page des métiers (0.4.6)

**Redémarrer le jeu** (nouveaux fichiers), pas seulement /reload.

1. Écran Modules : « Savoir-faire » (activé). Menu : « Savoir-faire » sous « Progression ».
2. À gauche, « Métiers du compte » : les métiers pratiqués d'abord (« N perso(s) · meilleur niveau »), puis les
   autres en gris (« aucun »). Clic : le métier devient blanc avec un point turquoise.
3. Fiche : icône, nom, « N recette(s) connue(s) sur le compte ». « Qui pratique » : chaque perso (couleur de classe),
   barre et « 96 / 150 », palier (Compagnon...) ; dessous « palier suivant : Expert dès 125 » (turquoise quand il est
   disponible).
4. Avant toute ouverture du métier : « Recettes pas encore relevées... ». Ouvrir la fenêtre du métier avec un perso :
   les recettes apprises apparaissent, avec « gris à N » et les persos qui les connaissent (point orange / jaune /
   vert / gris selon la difficulté pour ce perso).
5. Recherche : taper « bronze » : la liste se réduit. « Font monter » : seulement les recettes encore orange, jaunes
   ou vertes pour au moins un perso. Molette : la liste défile.
6. Survol d'une recette : infobulle de l'objet fabriqué.
7. Ouvrir le métier d'un autre joueur par un lien : rien n'est enregistré pour vos persos.
8. Couper le module : la rubrique disparaît ; le rallumer : les recettes relevées sont gardées.
9. Aucune erreur Lua (ouverture des métiers, recherche, filtres, changement de métier).

## 4.1b Catégories (0.4.11)

1. Ouvrir la fenêtre d'un métier, puis Hydre : dans « Toutes », un titre gris par catégorie (dans l'ordre de la
   fenêtre du métier), les recettes de la plus haute à la plus basse dans chaque catégorie.
2. Un métier pas rouvert depuis 0.4.11 : ses recettes sont sous « Autres ».
3. « Font monter » : pas de titres, de la plus haute à la plus basse.
4. Recherche dans « Toutes » : seuls les titres des catégories qui gardent une recette restent.

## 4.2 Fabricables (0.4.13)

1. Avant de rouvrir le métier : « Fabricables » dit « Composants pas encore relevés... ».
2. Ouvrir la fenêtre du métier (Forge), puis Hydre, onglet « Fabricables » : d'abord les recettes possibles
   (« N possible(s) » en turquoise), puis celles où il manque 1 ou 2 composants (en gris).
3. Sous chaque recette, ses composants « a / il faut » : blanc (assez chez le perso), or (sur le compte, chez un
   autre perso), gris (il en manque). Vérifier un nombre avec l'Inventaire.
4. Survol d'un composant : infobulle de l'objet, puis la phrase d'état et chez qui il est.
5. Survol de l'onglet « Fabricables » : explication des couleurs.
6. Déplacer un composant (sac » banque, courrier) : les nombres suivent.
7. Recherche dans « Fabricables » ; molette ; retour à « Toutes » : lignes normales, sans composants.

## 4.3a Monter le métier : étapes (0.4.16)

**Redémarrer le jeu** (nouveaux fichiers), pas seulement /reload.

1. Ouvrir un métier pas au maximum : panneau « Hydre · monter le métier » collé à droite de la fenêtre du métier
   (rien d'ajouté dans la fenêtre du jeu). Fermer le métier : le panneau se ferme.
2. En haut : perso (couleur de classe), « 96 / 150 », barre, « Prochain but : 125, palier Expert chez le maître »,
   nombre de fabrications à droite (« env. 34 » tant que les couleurs ne sont pas connues).
3. Étapes : tranche de niveaux, recette conseillée (point de couleur), « ×N », composants « a / il faut »
   (blanc : sur le perso ; or : sur le compte ; gris : il manque), « tout sur le compte » quand rien ne manque,
   « en garder N pour l'étape K » quand une étape sert à une autre. L'étape en cours est surlignée.
4. Survol d'une étape : infobulle de l'objet fabriqué. Molette : la liste défile.
4b. Étape à plusieurs composants (0.7.14) : aucun texte coupé par « ... » ; un composant qui ne tient plus passe à la
    ligne suivante, entier ; « tout sur le compte » et « en garder N... » sous les composants, l'étape suivante
    en dessous sans chevauchement.
5. Chez le maître de métier : message « Forge : N recette(s) du maître relevée(s) » ; en rouvrant le métier, des
   étapes « Apprendre : ... » avec leur prix peuvent apparaître.
6. Faire quelques fabrications, rouvrir le métier : les « env. » disparaissent peu à peu.
7. Métier au maximum (300) ou métier d'un autre joueur par un lien : pas de panneau.
8. Aucune erreur Lua.

## 4.3b Composants et liste d'achat (0.4.18)

**Redémarrer le jeu** (nouveau fichier ShopUI.lua et nouvelle image du panier), pas seulement /reload.

1. Panneau « monter le métier » : deux onglets, « Étapes » et « Composants » ; clic : l'onglet passe en blanc souligné.
2. Composants : « À acheter » (objets vendus par un marchand déjà visité, recettes du maître, prix total), « Par un
   autre perso » (« Lapine peut les fabriquer (Minage 115) »), « À trouver », « Déjà sur le compte » (« ×8 · chez
   Lapine » en or quand ce n'est pas sur ce perso). Survol : infobulle de l'objet. Molette : défilement.
3. Visiter un marchand de composants (fil, flux...) puis rouvrir le métier : ses objets passent dans « À acheter ».
4. Icône panier (à côté de « À acheter ») : message « Liste d'achat créée : N objet(s) ».
5. Chez un marchand qui vend un objet de la liste : panneau « Hydre · liste d'achat » à droite de sa fenêtre
   (rien dans la fenêtre du jeu) ; ce qu'il vend (quantité, prix), ce qu'il ne vend pas (« vendu par ... »), total,
   or, place dans les sacs. Chez un marchand qui n'en vend aucun : pas de panneau.
6. « Tout acheter » : achats faits, message, les objets achetés sortent de la liste ; sans assez d'or ou de place :
   bouton grisé, l'infobulle dit pourquoi. « vider la liste » : le panneau se ferme.
7. Aucune erreur Lua.

## 4.3b' Étapes du guide de wowtbc.gg (0.4.20)

**Redémarrer le jeu** (nouveau fichier GuideData.lua).

1. Ouvrir la Forge : les étapes suivent le guide (ex. Pierre à aiguiser grossière, Pierre de lest grossière...),
   à partir du niveau du perso jusqu'au but ; une tranche commencée a moins de fabrications.
2. Recettes pas connues : « Apprendre : ... » (chez le maître, avec le prix s'il a été relevé) ou « Recette à
   trouver : ... » (pas chez le maître).
3. Plus d'« env. » sur ce métier ; « en garder N pour l'étape K » sur les étapes « tout fabriquer ».
4. Survol de l'onglet Étapes : la source (wowtbc.gg, avec l'accord de son auteur).
5. Un métier hors du guide (ex. Minage) : Hydre choisit lui-même comme avant.

## 4.3c Fabrication (0.4.25)

1. Panneau « monter le métier » : trois onglets, Étapes, Fabrication, Composants.
2. Fabrication : la file (recettes connues des étapes, dans l'ordre), « ×N », « composants pour X sur N » quand les
   sacs n'en ont pas assez, « à lancer » sur la suivante ; place dans les sacs en haut à droite.
3. « Fabriquer : recette ×N » : la recette est fabriquée N fois (sans « action bloquée ») ; la ligne passe « en
   cours », puis la file se met à jour (niveau, composants).
4. Sans composants ou sans place : bouton grisé, l'infobulle dit pourquoi ; un clic ne fait rien.
5. Changer d'onglet, fermer le métier : le bouton n'est plus cliquable ailleurs à l'écran.
6. En combat : rien ne bouge ; après le combat, le bouton revient.
7. Aucune erreur Lua.

## 4.4 Marchands livrés avec l'addon (0.4.28)

**Redémarrer le jeu** (nouveau fichier VendorData.lua).

1. Les objets déjà relevés (catalyseurs, charbon...) sont « À acheter » avec leur prix, même avec un perso qui n'a
   jamais ouvert ce marchand.
2. Liste d'achat : un objet fourni mais pas vendu par le marchand ouvert : « vendu par Thurgrum Deepforge (Forgefer) ».
3. Ouvrir un marchand dont un prix a changé : le prix relevé remplace celui fourni.

## 4.5 Métiers de récolte (0.4.29)

**Redémarrer le jeu** (nouveaux fichiers GatherData.lua et Gather.lua).

1. Savoir-faire, Minage : sous le titre « Métier de récolte · N perso(s) » ; à la place des recettes, « Où monter ».
2. Qui pratique : clic sur un perso : sa ligne surlignée avec un point turquoise ; « pour Lapine Desbois · Minage 115 »,
   « prochain : Minerai de fer dès 125 ».
3. Zones : nom (français), « zone 20-30 », pastilles des ressources avec leur point (orange, jaune, vert, gris), « à
   confirmer » ; survol : détail (niveau requis de chaque ressource). Molette : défilement.
4. Herboristerie, Dépeçage (« bêtes 20-25 »), Pêche (« pêche dès N ») : même chose.
5. Miner un filon (ou cueillir, dépecer, pêcher), puis rouvrir la page : la zone passe « confirmé » ; survol : qui y a
   récolté et quand.
6. Un métier de fabrication (Forge...) : les recettes comme avant.
7. Aucune erreur Lua.

## 4.6 Désenchanter (0.4.35)

**Redémarrer le jeu** (nouveaux fichiers Disenchant.lua et DisenchantUI.lua).

1. Enchanteur, ouvrir les sacs : panneau « Hydre · désenchanter » collé à gauche des sacs (rien dans la fenêtre du
   jeu) ; fermer les sacs : il se ferme.
2. Liste : objets verts (et bleus, violets si l'interrupteur est activé), niveau d'objet, résultat probable
   (« Poussière étrange ×4-6 »), prix chez le marchand ; trop hauts : gris, « requis 100 ». Molette.
3. « Désenchanter : objet » : l'objet surligné est désenchanté (pas d'action bloquée), la liste passe au suivant.
4. Objet bleu : le bouton dit « Confirmer : désenchanter ... » ; premier clic : confirmation ; deuxième : désenchanté.
5. Clic droit sur un objet : « à garder », en fin de liste ; clic droit à nouveau : proposé de nouveau.
6. Total « Tout désenchanter donnerait env. » cohérent.
7. Perso pas enchanteur : pas de bouton ; « À envoyer à Lapine, qui peut les désenchanter (Enchantement 120) ».
8. En combat : rien ne bouge ; aucune erreur Lua.

## 4.6b Désenchanter, panneau discret (0.5.30)

/reload suffit. Maquette : docs/maquette-desenchanter-compact.png.

1. Enchanteur, sacs ouverts sans arme ni armure verte (ou bleue / violette si l'interrupteur est activé) : aucun
   panneau.
2. Un objet désenchantable dans les sacs : petit panneau à gauche des sacs, « DÉSENCHANTER · N », « Ench. 75 ».
3. Icônes avec un liseré de leur qualité, 5 par ligne ; plus de 10 : molette. Trop hautes pour vous : estompées.
4. Survol : infobulle de l'objet, puis « Désenchanter donnera env. », le résultat, « ou ... (moins souvent) »,
   niveau, requis, prix.
5. Clic sur une icône : elle est surlignée ; « Désenchanter » la désenchante. Bleu / violet : « Confirmer » d'abord.
6. Clic droit : à garder (estompée) ; à nouveau : rendue.
7. Dernier objet désenchanté : le panneau disparaît. Il revient dès qu'un objet désenchantable arrive (sacs ouverts).
8. Pas enchanteur : la ligne discrète sous les sacs ; « voir » : le même panneau, avec à qui envoyer, « replier ».
9. Fermer les sacs : tout se ferme. Aucune erreur Lua.

## 4.7 Récupérer les composants, étape 1 (0.7.17)

**Redémarrer le jeu** (nouveau fichier Core/Fetch.lua, nouvelle texture), pas seulement /reload.

1. Ouvrir un métier, onglet Composants : sous chaque objet « Déjà sur le compte », où il est (« N dans vos sacs ·
   N en banque », « N au courrier ») ; s'il en manque chez ce perso, « chez X (banque) » en or.
2. Repaire activé : icône turquoise (sac et flèche) à côté de « DÉJÀ SUR LE COMPTE », infobulle « Récupérer ces
   composants ». Repaire coupé : pas d'icône.
3. Clic : message « Récupérer pour Travail du cuir : X, Y, puis ce perso. » (ou « Rien à faire venir » si tout est
   dans les sacs) ; « trajet en cours » s'écrit à droite de l'étiquette. /reload ou autre perso : toujours là.
4. Clic droit : « Récupération annulée. », « trajet en cours » disparaît.
5. Aucune erreur Lua.
6. (0.7.19) Ordre de l'onglet : « À acheter », « Déjà sur le compte » (avec l'icône), puis « Par un autre perso »,
   « À trouver ». Un composant en partie sur le compte : sous lui, « encore N à trouver · M sur le compte (à
   récupérer) », M étant le nombre montré dans « Déjà sur le compte ».

## 4.8 Récupérer : fenêtre du trajet (0.7.20)

**Redémarrer le jeu** (nouveau fichier Core/FetchWindow.lua), pas seulement /reload.

1. Clic sur l'icône « récupérer » : la fenêtre « HYDRE · RÉUNIR LES COMPOSANTS » s'ouvre tout de suite
   (docs/maquette-metiers-trajet.png) : « Travail du cuir de X · monter à N », « N persos · 0 / N faites », barre.
2. Un bloc par perso : numéro, icône de classe, nom, « Classe · niv. N » (« · fabrique » pour le dernier), à droite
   « EN JEU » (turquoise, bloc surligné), « À CONNECTER » ou « FAIT ». Lignes : rond turquoise = à faire maintenant
   (sur le perso en jeu), rond vide = plus tard, coche = fait. En bas : « ENCORE À ACHETER OU TROUVER ».
3. Glisser la fenêtre ailleurs, /reload : elle revient à la même place. Se connecter sur un autre perso : elle est
   là aussi, ce perso « EN JEU ».
4. Faire une étape (sortir de la banque, envoyer par courrier à la main, relever le courrier) : la ligne se coche,
   le compteur avance. Tout dans les sacs : message « Récupération terminée... », la fenêtre se ferme.
5. La croix : la fenêtre se ferme et ne revient plus à la connexion ; l'icône « récupérer » la rouvre. Clic droit
   sur l'icône : trajet annulé, fenêtre fermée.
6. Aucune erreur Lua.
7. (0.7.20) Croix en haut à droite du panneau « monter le métier » : il se ferme et ne revient pas tant que le
   métier reste ouvert ; fermer puis rouvrir le métier : il revient.
8. (0.7.64) Liste d'achat faite pour un perso : chez un marchand qui vend un de ses objets, le panneau s'affiche sur ce
   perso, jamais sur un autre ; « Place dans les sacs » et sa valeur ne se chevauchent pas.
9. (0.7.68) Enchanteur, seulement des objets « à garder » dans les sacs : le panneau Désenchanter s'ouvre,
   « DÉSENCHANTER · 0 », objets grisés, « 1 objet à garder », bouton grisé ; infobulle « À garder... » ; clic droit :
   l'objet redevient normal et le bouton s'active.
10. (0.7.68) Baguette magique supérieure (« Ne peut pas être désenchanté ») dans les sacs : jamais dans le panneau,
    ni normale ni « à garder ».
11. (0.7.77, Marchand activé) Survol d'un objet du panneau : l'infobulle finit par « Maj + clic droit : à vendre »
    (en or). Maj + clic droit : l'objet quitte le panneau, une case « à vendre » avec une pièce reste 3 s. Baguette
    « Ne peut pas être désenchanté » dans les sacs : ligne « 1 objet impossible à désenchanter · Mettre à vendre » ;
    clic : la ligne part. Marchand coupé : ni la ligne, ni la phrase de l'infobulle, Maj + clic droit = à garder.

## Boutons protégés cachés en combat (0.7.89)

1. Sacs ouverts, panneau Désenchanter affiché : entrer en combat, fermer les sacs. Cliquer là où était le bouton
   « Désenchanter » : rien ne se passe (aucun sort, le clic va au jeu). Après le combat, rouvrir les sacs : le bouton
   désenchante comme avant.
2. Pareil avec « Fabriquer la suite » (panneau d'un métier ouvert, puis combat). Aucune erreur Lua, aucun
   « action bloquée ».

## Achat d'un objet vendu par lots (0.7.100)

1. Liste d'achats avec un objet vendu par lots (fioles, par 5), en quantité qui ne tombe pas juste (7) : chez le
   marchand, la ligne et le total donnent le prix de deux lots ; la place dans les sacs compte 10 objets.
2. « Tout acheter » : deux lots achetés, le reste de la liste comme avant. Aucune erreur Lua.

## Désenchanter collé aux sacs d'HydreUI (0.7.103)

1. HydreUI avec ses sacs activés, enchanteur : ouvrir les sacs (touche ou bouton). Le panneau Désenchanter est collé
   à gauche de la fenêtre des sacs d'HydreUI (barre réduite : dessous, de sa largeur).
2. Déplacer la fenêtre des sacs : le panneau suit. Fermer les sacs (touche ou croix) : le panneau se ferme aussi.
3. Sacs d'HydreUI coupés : le panneau se colle de nouveau aux sacs du jeu, comme avant. Aucune erreur Lua.

## Avec Baganator (0.7.116)

1. Baganator activé, un objet désenchantable en sac : ouvrir les sacs : le panneau (ou la ligne) Désenchanter se
   colle sous la fenêtre de Baganator, vue par catégories comme vue unique.
2. Fermer les sacs (touche ou croix de Baganator) : le panneau se ferme aussi. Aucune erreur Lua.
3. (0.7.117) Perso non enchanteur, une arme verte en sac : ouvrir les sacs de Baganator juste après la connexion
   comme plus tard : la ligne « n objets à désenchanter » apparaît sous la fenêtre.

## Parchemin (0.7.119, redémarrer le jeu)

1. Ouvrir les sacs avec un objet désenchantable : panneau (ou ligne) sur fond de parchemin foncé, contour à peine
   usé ; logo, point, titre en capitales et trait fin dans la couleur de classe du perso en jeu.
2. Cases des objets aux bords rongés, petit trait de la couleur de qualité dessous ; l'objet suivant légèrement
   éclairé. Survol, clic, clic droit (à garder), Maj + clic droit (à vendre) : comme avant.
3. Bouton « Désenchanter » au liseré de couleur de classe ; « Tout mettre à vendre » en or ; case dorée « Proposer
   aussi les bleus et violets » : la cocher, la décocher.
4. Perso non enchanteur : la ligne sous les sacs a le même fond, son logo et « ouvrir » en couleur de classe.
5. Le bouton des buffs à la volée est inchangé. Aucune erreur Lua.
12. Étapes jusqu'à 300 (0.7.146) : ouvrir un métier couvert par le guide (Cuisine, Forge...) sous 300 :
    l'onglet Étapes va jusqu'à 300, molette pour descendre ; « Palier Expert chez le maître (jusqu'à 225) » à 125,
    « Palier Artisan » à 200 (seulement ceux pas encore achetés). Plus de ligne « Puis : palier... » en bas.
    Fabrication : toujours jusqu'au prochain but. Composants (0.7.147) : jusqu'à 300 (à acheter, déjà sur le compte,
    à trouver) ; panier chez le marchand : la même liste. Au maximum d'un palier : étapes et composants toujours là.
13. Désenchanter (0.7.151) : l'objet choisi a quatre coins dorés autour de sa case, plus de carré gris ; un clic sur un autre
    objet déplace les coins.
14. Auctionator (0.7.149) : onglet Composants, « À trouver » : prix et total (« pas de prix » si Auctionator ne
    connaît pas l'objet) ; marteau à côté du titre : message « liste ... prête » ; à l'hôtel des ventes, onglet Achats
    d'Auctionator : liste « Hydre · Cuisine · Nestor » avec les quantités ; nouveau clic : liste remise à jour. Auctionator
    coupé (et /reload) : ni prix ni marteau, le reste inchangé.
15. Recettes à trouver (0.7.150) : plus de légende dessous ; recette vue une fois (survol dans les résultats
    d'Auctionator, les sacs ou chez un marchand) : son nom d'objet et son prix ; la liste d'achat la cherche exactement.
16. Vendre ou désenchanter (0.7.172, avec Auctionator) : une pièce sur les objets verts non liés qui rapportent plus à
    l'hôtel des ventes, rangés après les autres ; « Désenchanter » ne les prend pas, sauf clic dessus. Infobulle : hôtel
    des ventes, désenchanté, marchand, le meilleur en or ; objet lié : « lié : impossible ». « Les envoyer à l'HV »
    (perso HV choisi dans Rangement) : ils quittent le panneau et portent « HV » dans l'Inventaire. « Tout mettre à
    vendre » ne les prend pas. Que des objets à pièce : bouton grisé. Auctionator coupé : panneau comme avant.

## Récolte relevée avec le ramassage rapide (0.7.173)

1. Ramassage rapide actif (HydreUI « ramasser tout de suite » ou autre) : dépecer une bête, Métiers, Dépeçage, « Où
   monter » : la zone où l'on est passe à « confirmé » (vert). Pareil en minant ou en cueillant. Aucune erreur Lua.

## Monter le métier à gauche (0.7.176)

1. Ouvrir un métier pas encore au maximum : le panneau « Monter le métier » est collé à gauche de la fenêtre du métier,
   alignée en haut ; il suit la fenêtre et se ferme avec elle.

## Avec les sacs de NaowhForever (0.7.178)

1. NaowhForever_Bags actif, perso enchanteur, un objet désenchantable dans les sacs : ouvrir les sacs (touche B) :
   le panneau Désenchanter est collé à gauche de la fenêtre de NaowhForever, aligné en haut ; déplacer la fenêtre :
   il suit ; fermer les sacs : il se ferme.
2. Perso sans enchanteur : la ligne « à envoyer » est sous la fenêtre de NaowhForever.
3. Dès la première ouverture après le démarrage, le panneau apparaît (pas seulement à la deuxième). Aucune erreur Lua.

## Marteau des objets d'artisanat (0.7.180, redémarrer le jeu : nouveau fichier)

1. Ouvrir les sacs (du jeu, puis NaowhForever, puis EllesmereUI si on les essaie) : un petit marteau en bas à gauche
   des composants d'un métier du compte (tissu, minerai, herbes...), dans la couleur de classe du perso qui s'en
   sert (le perso en jeu s'il a ce métier). Rien sur les autres objets.
2. Trier les sacs, déplacer un composant : le marteau le suit (une demi-seconde au plus). Fermer les sacs : plus
   aucun marteau à l'écran. Les clics sur les cases marchent comme avant.
3. Survol d'un composant (sacs, banque, hôtel des ventes) : « Sert à l'artisanat du compte », un métier par ligne
   (métier, perso en couleur de classe, « toi » pour le perso en jeu, nombre de recettes), puis le total du compte.
4. Page Métiers, en bas à gauche : décocher « Montrer le marteau » : marteaux et ligne disparaissent ; « Seulement
   mes métiers » : seuls les composants du perso en jeu restent marqués. Aucune erreur Lua, même en combat.
5. Parler au banquier (banque du jeu, de NaowhForever...) : les composants de la banque ont aussi leur marteau ;
   fermer la banque : ses marteaux disparaissent, ceux des sacs restent si les sacs sont ouverts.
