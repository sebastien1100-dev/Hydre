# Hydre : consignes du projet

Addon World of Warcraft pour **WoW Forever** (`## Interface: 16001`, API moderne : `C_Item`, `C_Container`, `C_AddOns`,
`TooltipDataProcessor`…) : **gestion de compte**, tous les personnages du compte vus et gérés d'un seul endroit, découpée
en modules qu'on active ou coupe un par un, plus un client PC pour les mises à jour. Interface et textes en **français**,
avec **systématiquement une traduction anglaise** : tout texte affiché a sa clé dans `Locales/frFR.lua` (langue de base)
et sa traduction dans `Locales/enUS.lua` (chargé sur les clients non français), dans le même changement ;
`tools/check_texts.py` refuse une clé sans traduction. Réponses au joueur en français.

## Nom et identité

- Nom affiché : **Hydre** (un compte, plusieurs personnages, comme une hydre a plusieurs têtes sur un seul corps).
- Noms internes : dossier de l'addon `Hydre`, table globale `Hydre`, sauvegardes `HydreDB` (compte) et `HydreCharDB`
  (perso), cadres nommés `Hydre…`, commande `/hydre` (raccourci `/hy`).
- On parle de **personnages** (« persos »), jamais de « têtes ».

## Direction artistique (validée, référence : `docs/maquette-reference.png`)

Dans la maquette, les carrés vides à liseré coloré marquent l'emplacement des icônes de classe officielles du jeu.

- **Style** : moderne minimaliste, fond presque noir, beaucoup d'air, traits fins, pas de cadre autour de chaque bloc
  (des lignes très fines séparent les éléments). Il doit s'intégrer à l'interface sombre et plate du joueur.
- **Logo** : trois têtes de serpent stylisées sortant d'un seul corps, au trait épais, dans une tuile sombre à coins
  arrondis et liseré de la couleur d'accent ; aux petites tailles (32 px et moins, bouton de minicarte) : les trois cous
  seuls. Vectoriel (`docs/logo.svg`), textures du jeu en TGA 128 / 64 / 32 générées par un script de `tools/`.
- **Couleur d'accent : turquoise d'eau `#8fdcd2`**, réservée au logo, à la rubrique active, aux états « prêt / plein »
  et aux boutons principaux. Jamais ailleurs, pour qu'on la repère tout de suite (exception voulue par le joueur, 0.7.45 : couleur au choix du
  cercle autour du curseur ; icône survolée du micro-menu ; HydreUI 0.8.1 : barres de vie « Hydre », au choix). Depuis 0.7.132 (demande du joueur), l'accent est
  **la couleur de classe du perso en jeu, pour tous** (`T:ApplyAccent`, au chargement ; turquoise si la classe n'est pas
  connue ; l'ancien réglage « Couleur d'Hydre » est retiré), le logo aussi (`T:SetLogo`, textures `LogoTint*` blanches
  teintées). Fenêtres en « vieux parchemin foncé » (`Widgets:Parchment`, 0.7.119 à 0.7.131).
- **Palette pastel** : fond `#1a1b1d` (fenêtre ; la maquette de référence, plus sombre, avait `#0e0f11`, éclairci de
  5 % à la demande du joueur, avec tous les gris) et `#060607` (autour), traits `#242427` / `#292a2e`, fond d'icône
  `#252629`, texte `#d9dbe0`, texte secondaire `#8e9097` / `#7a7c83`, gris `#696b72` (liseré des infobulles, piste de l'interrupteur coupé et du curseur) (éclaircis en 0.2.6 à la demande du joueur : on les distinguait mal) ; or `#f3d98b`, argent `#d5d9df`, gains `#a8e0b4`, pertes `#f19a9a`,
  journalières `#c6b8f5`.
- **Couleurs de classe adoucies** : guerrier `#e8cfae`, paladin `#f6b8d1`, chasseur `#c7e3a3`, voleur `#f4eca0`,
  prêtre `#ece9e2`, chaman `#9cc8f5`, mage `#a6e3e9`, démoniste `#c6b8f5`, druide `#ffa95e` (plus orange depuis 0.6.4, demande du joueur).
- **Écriture** : fine et petite (police type Inter, fournie dans l'addon si sa licence le permet, avec les accents
  français) ; étiquettes en petites capitales espacées (« TRÉSOR · 7 J »), **toujours en gris clair `#8e9097`** (comme le texte secondaire : plus sombres, le joueur les lit mal ; couleur par défaut de `Widgets:Label`) ; grands chiffres en trait fin, sauf ceux du bandeau du haut, en gras (Inter Medium, demande du joueur en 0.3.18). Un réglage de
  taille du texte, avec un minimum, pour rester lisible quand l'interface du jeu est réduite.
- **Menu de gauche** : logo + « HYDRE » en lettres espacées, rubriques en texte simple, la rubrique active en blanc avec
  un point d'accent ; les groupes sont séparés par un **trait fin estompé sur les côtés**, sans titre de catégorie.
- **Bandeau du haut** : à gauche le perso **EN JEU** (icône de classe avec une lueur douce de sa couleur, nom en couleur
  de classe, classe · niveau · lieu · depuis combien de temps) ; à droite quatre repères : trésor sur 7 jours (avec
  petite courbe), temps de jeu de la semaine, journalières faites, repos plein (et le prochain perso reposé).
- **Icônes de classe** : les icônes officielles du jeu, lues dans le client (`Interface\Icons\ClassIcon_<CLASSE>`,
  validé en jeu ; jamais copiées dans l'addon), bords rongés sur une ombre noire rongée comme le bouton des buffs
  (0.7.143, `docs/maquette-icones-rongees.png`, C : plus de liseré, la couleur reste sur le nom), couleurs légèrement
  désaturées avec un voile pastel.
- **Objets** : icône du jeu habillée comme les icônes de classe, nom de la couleur de qualité adoucie
  (palette `q0` à `q7` de `Core/Theme.lua`).
- **Or** : montant suivi d'une petite pièce de couleur (or, argent, cuivre `#e6b596`) : une vraie pièce (texture `Coin64`, rebord plus foncé, cercle gravé), jamais un simple rond qu'on prendrait pour un point.
- **Écrans validés** : `docs/maquette-modules.png`, `docs/maquette-reglages.png`, `docs/maquette-personnages.png`, `docs/maquette-tresor.png`, `docs/maquette-inventaire.png`, `docs/maquette-inventaire-pastilles.png`, `docs/maquette-progression-talents.png`, `docs/maquette-progression-maitre.png`, `docs/maquette-progression-maitre-panneau.png`, `docs/maquette-progression-xp.png`, `docs/maquette-progression-xp-compte.png`, `docs/maquette-progression-demons.png`, `docs/maquette-progression-dressage.png`, `docs/maquette-metiers.png`, `docs/maquette-metiers-fabricables.png`, `docs/maquette-progression-barres.png`, `docs/maquette-metiers-monter.png`, `docs/maquette-metiers-achats.png`, `docs/maquette-metiers-recolte.png`, `docs/maquette-menu-icones.png`, `docs/maquette-desenchanter.png`, `docs/maquette-desenchanter-compact.png`, `docs/maquette-repaire.png`, `docs/maquette-repaire-ranger.png`, `docs/maquette-repaire-recevoir.png`, `docs/maquette-repaire-courrier.png`, `docs/maquette-quetes.png`, `docs/maquette-chaque-jour.png`, `docs/maquette-client.png`, `docs/maquette-client-questiedb.png`, `docs/maquette-site.png`, `docs/maquette-infobulles.png`, `docs/maquette-metiers-recuperer.png`, `docs/maquette-metiers-trajet.png`, `docs/maquette-metiers-relever.png`, `docs/maquette-rangement-roles.png`, `docs/maquette-inventaire-destination.png`, `docs/maquette-rangement-hv.png`, `docs/maquette-rangement-trajet.png`, `docs/maquette-progression-barre-xp.png`, `docs/maquette-progression-barre-xp-jeu.png`, `docs/maquette-mode-edition.png`, `docs/maquette-progression-talents-panneau.png`, `docs/maquette-micro-menu.png`, `docs/maquette-micro-menu-reglages.png`, `docs/maquette-rangement-or.png`, `docs/maquette-rangement-or-courrier.png`, `docs/maquette-rangement-or-besoins.png`, `docs/maquette-tresor-centralise.png`, `docs/maquette-rangement-or-niveau-b.png`, `docs/maquette-mode-edition-pixel.png` (C), `docs/maquette-marchand-reassort.png`, `docs/maquette-marchand-vente.png`, `docs/maquette-marchand-panneau.png`, `docs/maquette-curseur.png`, `docs/maquette-curseur-trainee.png`, `docs/maquette-lfg.png`, `docs/maquette-buffs.png`, `docs/maquette-buffs-paladin.png`, `docs/maquette-buffs-repartir.png`, `docs/maquette-buffs-allies.png`, `docs/maquette-buffs-croises.png`, `docs/maquette-buffs-merci.png`, `docs/maquette-buffs-chaman.png`, `docs/maquette-progression-talents-curseur.png`, `docs/maquette-lfg-nouveau.png`, `docs/maquette-lfg-groupe.png`, `docs/maquette-lfg-inscrire.png`, `docs/maquette-lfg-inscrit.png`, `docs/maquette-lfg-candidats.png`, `docs/maquette-desenchanter-garder.png`, `docs/maquette-lfg-messages.png`, `docs/maquette-liste-a-vendre.png`, `docs/maquette-macros.png`, `docs/maquette-macros-plusieurs.png`, `docs/maquette-macros-ameliorer.png`, `docs/maquette-rangement-journal.png`, `docs/maquette-macros-garder-a.png`, `docs/maquette-micro-menu-hydreui.png` (C), `docs/maquette-buffs-bouton-style.png` (A : bouton des buffs aux bords rongés, touche bleue en haut à droite ; validée le 14/12/2026), `docs/maquette-fenetres-parchemin.png` (B : fenêtres en « vieux parchemin foncé », couleur de classe du perso en jeu, or pour « à vendre » et les cases cochées ; validée le 14/12/2026, d'abord sur Désenchanter : `Widgets:Parchment`, `Widgets:Header(..., "parchment")`, `Widgets:ParchmentButton`, `Widgets:Check`, `Widgets:GrungeIcon`), `docs/maquette-fenetre-principale-parchemin.png` (fenêtre principale en parchemin, couleur de classe pour tout, cases à cocher dorées à la place des interrupteurs ; validée le 14/12/2026), `docs/maquette-client-parchemin.png` (client PC en parchemin, couleur de classe du dernier perso joué, cases dorées ; validée le 15/12/2026), `docs/maquette-micro-menu-parchemin.png` (B : micro-menu en parchemin, icônes en couleur de classe, survol blanc ; validée le 15/12/2026 ; en jeu d'un seul bloc aux bords rongés, 0.7.131), `docs/maquette-micro-menu-lfg.png` (A : icône LFG du micro-menu, loupe avec une tête dedans ; validée le 15/12/2026), `docs/maquette-micro-menu-heritage.png` (D : icône Héritage du micro-menu, écu couronné, fenêtre « Suivi de la progression » du jeu ; validée le 15/12/2026), `docs/maquette-micro-menu-curator.png` (B avec le losange de A : raccourci Curator du micro-menu, trois cartes en éventail, si l'addon est installé ; validée le 20/12/2026), `docs/maquette-micro-menu-metiers.png` (C : icône Métiers du micro-menu, enclume pleine et marteau ; validée le 31/12/2026), `docs/maquette-mode-edition-test.png` (tête « Mode test » du mode édition d'Hydre : chaque élément montre un exemple ; validée le 17/12/2026), `docs/maquette-progression-barre-xp-parchemin.png` (C : barre d'XP aux bords rongés sur une bande fine de parchemin, repos rayé ; réglage « Fond en parchemin » : la bande large de A ; validée le 17/12/2026), `docs/maquette-icones-rongees.png` (C : toutes les icônes d'Hydre aux bords rongés, couleur sur le nom ; validée le 17/12/2026), `docs/maquette-reparations.png` (A : colonne « Réparations » des Personnages, coût et objet le plus abîmé ; validée le 17/12/2026), `docs/maquette-metiers-hv.png` (prix d'Auctionator dans « À trouver », marteau qui crée la liste d'achat dans Auctionator ; validée le 17/12/2026), `docs/maquette-bandeau-composants.png` (A : repère « Composants » dans le bandeau, à côté du Trésor, valeur des objets d'artisanat du compte au prix d'Auctionator ; validée le 17/12/2026), `docs/maquette-bandeau-rappels.png` (B : cloche des rappels du compte à côté du perso en jeu, nombre en pastille, infobulle par sorte, réglages ; validée le 28/12/2026), `docs/maquette-sacs-artisanat.png` (A : petit marteau sur les objets des sacs qui servent à l'artisanat du compte, couleur de classe du perso qui s'en sert, ligne dans l'infobulle ; validée le 29/12/2026), `docs/maquette-objets-a-ouvrir.png` (A : un seul bouton à l'écran, le prochain objet des sacs à ouvrir et son nombre, un clic en ouvre un ; module Rangement ; validée le 29/12/2026), `docs/maquette-consommables.png` (A : barre des consommables en une ligne, ajoutés tout seuls au bout, clic pour utiliser, clic droit pour retirer, liste des retirés pour annuler, ordre glissé au mode édition ; module Rangement ; validée le 29/12/2026), `docs/maquette-courrier-carnet.png` (A : onglet « Carnet » du panneau Courrier, mes persos avec rôles et métiers, amis, envois récents, clic : le nom dans « À : » ; validée le 29/12/2026), `docs/maquette-mode-peche.png` (A : mode pêche, petite barre (canne pour lancer, niveau, appât), double-clic droit, son du bouchon, raccourci du micro-menu ; module Pêche ; validée le 30/12/2026), `docs/maquette-desenchanter-valeur.png` (A : pièce sur les objets qu'il vaut mieux vendre à l'hôtel des ventes, infobulle qui compare les trois valeurs ; validée le 17/12/2026), `docs/maquette-fenetres-style.png` (B : fenêtres d'Hydre au style des sacs d'HydreUI, avec le petit logo ; validée le 11/12/2026), HydreUI : `docs/maquette-ui-cadres.png`, `docs/maquette-ui-cadres-reglages.png` (cadres d'unité et fenêtre d'HydreUI, validées le 08/12/2026), `docs/maquette-ui-cadres-sous-rubriques.png` (B : sous-rubriques dans le menu de gauche) et `docs/maquette-ui-cadres-sous-pages.png` (contenu des sept sous-rubriques ; validées le 09/12/2026), `docs/maquette-ui-cible-rang.png` (B : pastille de rang sur le portrait de la cible), `docs/maquette-ui-contour.png` (A + D : contour noir et ombre portée), `docs/maquette-ui-mode-edition.png` (mode édition d'HydreUI, validée le 09/12/2026), `docs/maquette-ui-ressource-texte.png` (coût du sort en gris et texte de la ressource, validée le 10/12/2026), `docs/maquette-ui-icones-groupe.png` (A : icônes de groupe aux coins du portrait, marque de raid au-dessus, validée le 10/12/2026), `docs/maquette-ui-menace.png` (A : couleur de la menace sur ton portrait ; pourcentage sous le portrait de la cible, validée le 10/12/2026), `docs/maquette-ui-etats.png` (B : déconnecté, mort, fantôme, icône au milieu du portrait, validée le 10/12/2026), `docs/maquette-ui-effets.png` (A : durée sous l'icône ; débuffs au-dessus de ta barre à droite du nom, effets de la cible au-dessus de son cadre, en combat aussi ; validée le 10/12/2026), `docs/maquette-ui-mode-test.png` (tête « Mode test » du mode édition : toute l'interface en fausses données, validée le 10/12/2026), `docs/maquette-ui-minicarte.png` (A : minicarte carrée, nom de la zone au-dessus (mis dans la carte, en haut, à la demande du joueur), coins redessinés, tiroir des addons sous la carte de sa largeur ; validée le 10/12/2026), `docs/maquette-ui-barres-action.png` (barres d'action : boutons du jeu habillés comme les icônes d'effets (carrés nets à la demande du joueur), fond de barre comme le micro-menu d'Hydre, réglages par barre ; validée le 10/12/2026, en trois étapes ; l'XP reste à Hydre), `docs/maquette-ui-infobulles.png` (infobulles et menus du jeu habillés, unités enrichies, n° en bas, place fixe réglable ; validée le 10/12/2026), `docs/maquette-ui-plaques.png` (plaques de nom : ennemis puis amis, rang en icône, menace sur le liseré, quêtes, affaiblissements ; validée le 10/12/2026), `docs/maquette-ui-plaques-3.png` (plaques, étape 3 : points de combo, autres estompées, rôle de menace, placement ; validée le 11/12/2026), `docs/maquette-ui-sacs.png` (sacs : une fenêtre, par catégories ou en vrac, cases carrées, recherche ; validée le 11/12/2026), `docs/maquette-ui-discussion.png` (discussion : fenêtres du jeu habillées, onglets en petites capitales, saisie dessous, messages plus lisibles, heure entre crochets ; validée le 11/12/2026), `docs/maquette-ui-suivi-quetes.png` (suivi des quêtes : notre liste par zone, avancée en couleur, objets, distance, clic droit ; validée le 11/12/2026), `docs/maquette-ui-discussion-suite.png` (discussion, suite : bulles, historique gardé, mots surveillés, spam masqué ; validée le 11/12/2026), `docs/maquette-ui-butin.png` (jets de butin : une liste à la place des fenêtres de jet, qui a choisi quoi, le gagnant, historique ; validée le 11/12/2026, avec l'opacité du fond), `docs/maquette-ui-groupe.png` (cadres de groupe : barre simple par membre, nom, % de vie, rôle, contour des affaiblissements à dissiper ; raid en tuiles plus tard ; validée le 11/12/2026, 2e essai), `docs/maquette-ui-groupe-debuffs.png` (A : débuffs en
  petites icônes dans la barre avant le %, 3 au plus ; 2 en bas à droite de la tuile de raid ; « importants » par
  défaut ; validée le 11/12/2026), `docs/maquette-ui-groupe-soins.png` (soins sur la durée et défensif : groupe,
  défensif collé à gauche de la barre et soins collés à droite ; raid, soins en bas à gauche et défensif en haut à
  gauche ; validée le 12/12/2026), `docs/maquette-ui-groupes-onglets.png` (A : une sous-rubrique « Groupes », onglets
  5 joueurs, 20 joueurs, 40 joueurs, Filtres ; chaque taille a ses barres, débuffs, soins ; validée le 12/12/2026),
  `docs/maquette-ui-groupe-filtres.png` (filtres : par sorte d'effet, ajoutés et retirés par nom de sort, tous les
  rangs ; dans l'onglet « Filtres » de « Groupes » ; validée le 12/12/2026), `docs/maquette-ui-durabilite.png` (A :
  silhouette à plat à la place du bonhomme de durabilité du jeu ; validée le 12/12/2026),
  `docs/maquette-ui-fenetre-butin.png` (B : fenêtre de butin en grille de cases carrées, nom au survol, argent en
  tête, « Tout prendre » ; validée le 13/12/2026), `docs/maquette-ui-marchand.png` (A : fenêtre des marchands en
  liste à deux colonnes qui défile, à la place et à la taille de celle du jeu ; validée le 13/12/2026),
  `docs/maquette-ui-carte.png` (A : carte du monde habillée, en-tête et chemin, coordonnées en bas ; validée le
  13/12/2026) (dessinées par `tools/make_mockups.py`,
  à réutiliser pour les maquettes suivantes).
- **Coin haut droit de la fenêtre** : icône mode édition (quatre flèches, 0.7.28), icône recharger puis icône fermer, en turquoise (blanches au survol) ; un point
  turquoise sur la flèche quand un changement attend un /reload ; la flèche est grisée en combat.
- **Case à cocher** (à la place de l'interrupteur depuis 0.7.123, `Widgets:Switch` = `Widgets:Check`) : cochée = case
  dorée, coche sombre ; vide = case sombre au liseré doré ; pas d'état écrit à côté.
- **Curseur** : piste fine grise, partie remplie turquoise, bouton rond blanc ; valeur dans une case encadrée à droite (fond `#252629`),
  où l'on peut aussi taper la valeur (remise dans les bornes).
- Vocabulaire du menu (à confirmer à chaque module) : Personnages, Trésor, Inventaire (recherche d'objets sur le
  compte, module Personnages), Leveling, Métiers, Rangement (sacs, banques, courrier, tri ; noms affichés depuis
  0.7.23, demande du joueur 03/12/2026 : avant Progression, Savoir-faire, Repaire ; noms internes inchangés : dossiers
  `Progression`, `SavoirFaire`, `Repaire`, clés des modules), Quêtes (toutes les quêtes, dans sa propre section du menu, demande du joueur 02/12/2026), Chaque jour (journalières),
  Micro-menu (module Interface, `Modules/Interface`, dans une nouvelle section du menu, 03/12/2026), Curseur (module
  Interface, sous Micro-menu : cercle autour de la souris, 04/12/2026), Marchand (module
  Marchand, `Modules/Marchand`, sous Rangement : réassort et vente, 04/12/2026), LFG (module LFG, `Modules/LFG`, sous Quêtes dans sa section :
  recherche de groupe du jeu, 04/12/2026), Buffs et auras (module Buffs, `Modules/Buffs`, section Interface sous Curseur :
  buffs à la volée, aura du paladin, aspect du chasseur, 05/12/2026), Macros (module Macros, `Modules/Macros`, section
  Interface sous Buffs et auras : macros « sort + cibles » du perso, 07/12/2026) ; l'infobulle donne toujours le mot clair.
  Un module peut déclarer plusieurs rubriques (Trésor est une rubrique du module Personnages). Un module coupé
  disparaît du menu. Modules et Réglages : deux icônes en bas du menu, à droite du nombre de persos (pièce de puzzle,
  roue dentée ; validé le 01/12/2026, `docs/maquette-menu-icones.png`).
- **Bandeau du haut** : fourni vide par le noyau, rempli par le module Personnages.
- **Pas de légende ni de phrase d'aide en bas des écrans** (règle du joueur, 0.3.31) : l'aide va dans les
  infobulles.
- **Fenêtres du jeu** (maître de classe, banque, courrier, talents…) : **jamais modifiées**, rien n'y est ajouté
  (ni bouton, ni texte, ni cadre). Toujours une fenêtre Hydre à nous, **collée sur le côté** de celle du jeu
  (règle du joueur, 30/11/2026 ; exemple : panneau « Hydre · à apprendre ici » à droite du maître de classe).
  Le panneau se ferme toujours en même temps que la fenêtre du jeu (`Widgets:Follow`, règle du joueur, 01/12/2026).
- **Échelle de la fenêtre** : 60 à 140 %, pas de 5 %. À la souris aussi (0.7.190) : le coin change l'échelle de tout, le bord
  du bas allonge la fenêtre (plus de lignes ; une page calcule ses lignes d'après sa hauteur, ou `Hydre.Window:ExtraRows`).
- **Mode édition** (noyau, `Core/EditMode.lua`, 0.7.28) : tout élément déplaçable d'Hydre s'y déclare
  (`Hydre.Edit:Register`) et s'y place (position, taille si elle se règle). Une fenêtre ancrée sur une autre
  (panneaux collés aux fenêtres du jeu, Désenchanter près des sacs) ne se déplace jamais (règle du joueur, 03/12/2026).

## Structure du dépôt

```
Hydre/        l'addon (ce que le jeu charge) : Hydre.toc, Core/, Modules/<Nom>/, Media/, Locales/
client/       client PC de mises à jour (Python + Tkinter, exe Windows)
tools/        outils : zip et notes de publication, génération des textures (logo), tests
.github/      publication automatique (Release GitHub à chaque nouvelle version du .toc)
docs/         maquette de référence, logo
site/         page de présentation (GitHub Pages) ; images par tools/make_site.py, persos INVENTÉS (jamais ceux du joueur)
CLAUDE.md     ce fichier
ROADMAP.md    plan, « Plus tard »
CHANGELOG.md  notes de version
```

Sur le PC du joueur, le dossier `Hydre/` du dépôt est relié au dossier `Interface\AddOns\Hydre` du jeu par une jonction
(`mklink /J`) : une modification est en jeu après un simple **/reload**. Ne jamais proposer de copier l'addon à la main.

## Architecture : un noyau, des modules indépendants

**Le noyau** (`Hydre/Core/`) ne fait presque rien de visible et bouge peu :
- chargement, répartiteur d'évènements, minuteries communes ;
- sauvegarde et réglages (valeurs par défaut, migration de version) ;
- registre des modules (déclaration, activation, désactivation) et écran « Modules » ;
- **données du compte** : relevé à la connexion et à chaque changement de chaque perso (nom, royaume, classe, niveau, XP,
  or, repos, lieu, temps de jeu, métiers, sacs, banque, courrier), lues par tous les modules ;
- pièces d'interface communes, aux couleurs ci-dessus : fenêtre, menu, bandeau, étiquette, gros chiffre, barre fine,
  bouton, interrupteur, curseur, menu déroulant, infobulle, icône de classe habillée, montant en pièces.

**Un module** (`Hydre/Modules/<Nom>/`), déclaré par `Hydre:RegisterModule({...})` (contrat détaillé en tête de
`Hydre/Core/Modules.lua`) :
- se déclare au noyau : clé, nom, description, actif par défaut ou non, s'il faut un /reload pour le couper, réglages ;
- ne crée rien et ne s'inscrit à rien tant qu'il n'est pas activé ;
- ne dépend que du noyau, jamais d'un autre module ;
- porte ses propres réglages, dans son propre panneau (un seul endroit par réglage) ;
- rend au jeu ce qu'il a changé quand on le coupe.

Un nouveau fichier `.lua` ou une nouvelle texture demande un **redémarrage complet du jeu** (pas seulement /reload).

## HydreUI : second addon, même dépôt (décidé par le joueur le 05/12/2026)

**Archivé le 31/12/2026** (décision du joueur ; en pause depuis le 17/12/2026) : on se concentre sur Hydre, HydreUI ne
sera peut-être jamais fini. Le code reste dans le dépôt tel quel (0.49.0, carte du monde pas testée en jeu), jamais
publié : ne rien y proposer, coder ni tester, sauf si le joueur relance le projet.

- **Partage des rôles** : Hydre **ajoute des fonctions** et ne modifie toujours aucune fenêtre du jeu (règle
  inchangée) ; **HydreUI ne fait que modifier l'interface existante** du jeu (barres d'action, cadres de vie,
  minicarte...). Une idée qui ajoute une fonction va dans Hydre ; une idée qui retouche un élément du jeu, dans
  HydreUI.
- Dossier `HydreUI/` à côté de `Hydre/`, dans ce dépôt ; même direction artistique, mêmes règles de travail, mêmes
  vérifications, même client PC et même publication (à adapter le moment venu). Relié au jeu par sa propre jonction.
- Modifier une fenêtre du jeu (HydreUI seulement) : cacher, habiller ou remplacer, jamais réécrire une fonction du jeu
  (`hooksecurefunc`) ; rien de protégé touché en combat ; coupé = tout rendu au jeu.
- Indépendant d'Hydre (aucun des deux n'a besoin de l'autre) : table globale `HydreUI`, sauvegarde `HydreUIDB`,
  commande `/hydreui` (raccourci `/hui`), notes de version dans `CHANGELOG-HydreUI.md`, version dans `HydreUI/HydreUI.toc`,
  tests en jeu dans `HydreUI/TESTS.md`, tests hors du jeu dans `tools/tests/run_ui.lua`. Chaque élément retouché
  (`HydreUI/Elements/<Nom>/`) se déclare par `HydreUI.Elements:Register({...})` (contrat en tête de
  `HydreUI/Core/Elements.lua`) ; ses CVars passent par `el:SetCVar`, rendues quand il est coupé.
- Idées à reprendre de `sebastien1100-dev/CoeurUI` (projet du joueur, en pause : barres d'action, cadres d'unité,
  minicarte, infobulles, plaques, sacs, discussion, suivi des quêtes...) quand elles sont bonnes, en simplifiant.

## Plan (un module à la fois, dans cet ordre)

0. Noyau : fenêtre, menu, thème, réglages, écran Modules, `/hydre`.
1. Données du compte (dans le noyau).
2. **Personnages** : liste des persos (icône, nom, classe, niveau, Progression), or du compte et évolution, inventaire du compte
   avec recherche, repos, métiers ; bandeau du haut.
3. **Progression** (leveling ; affiché « Leveling »).
4. **Savoir-faire** (métiers ; affiché « Métiers »).
5. **Repaire** : tri automatique des sacs et des banques (affiché « Rangement »).
6. **Quêtes** : toutes les quêtes du jeu, faites ou non, par perso (nouvelle section du menu).
7. **Chaque jour** : quêtes journalières.

## Règles de travail

1. **Un seul module ou une seule correction à la fois.** Terminé, testé en jeu, validé par le joueur, puis le suivant.
2. Les idées qui arrivent en cours de route vont dans `ROADMAP.md` (« Plus tard »), sans être codées.
3. Avant un écran nouveau : maquette validée par le joueur, puis le code. La maquette de référence fixe le style.
4. Chaque module a sa courte liste de tests en jeu : `Hydre/Modules/<Nom>/TESTS.md`.
5. Changer seulement ce qui est demandé ; signaler le reste sans le faire.
6. Chaque changement est noté dans `CHANGELOG.md` (version, date `JJ/MM/AAAA`, phrases courtes du point de vue du joueur)
   et la version est montée dans `Hydre/Hydre.toc`.
7. Après chaque changement, dire au joueur s'il suffit d'un /reload ou s'il faut redémarrer le jeu.
8. Avant de rendre un changement, quatre vérifications doivent passer :
   `python tools/check_texts.py` (textes), `python tools/check_lua.py` (LuaJIT : fautes d'écriture, globales créées
   sans `local`), `python tools/check_luals.py` (Lua Language Server avec les annotations WoW de l'extension VS Code
   ketho.wow-api) et `python tools/run_tests.py` (tests hors du jeu, imitation du jeu dans `tools/tests/wow.lua` ;
   chaque nouveau relevé ou calcul y gagne son test). Installation : `winget install DEVCOM.LuaJIT` et
   `winget install LuaLS.lua-language-server`. Ces tests ne remplacent jamais les tests en jeu.
9. Dépôt GitHub public `sebastien1100-dev/Hydre` (branche `main`). Accord du joueur : à chaque sous-étape ou correction
   validée en jeu (« tests ok »), faire un commit (message en français : version et ce qui change) puis `git push`,
   sans redemander. Jamais de commit d'un travail pas encore validé.

## Pièges connus de WoW Forever (appris sur les projets précédents)

- **Polices du jeu : Windows-1252 seulement.** Pas de « → », « ≈ », « ✓ », emoji… ; utiliser « » », « · », « • ».
  Une estimation s'écrit « env. 12 min ». « Œ » / « œ » passent. Une police fournie par l'addon doit couvrir les accents.
- **`ReloadUI()` est bloqué** pour les addons : proposer un /reload par un bouton protégé (`SecureActionButtonTemplate`,
  macro `/reload`) posé sous notre bouton, jamais en combat.
- **Combat** : aucun cadre protégé créé, déplacé, montré ou caché en combat ; attendre `PLAYER_REGEN_ENABLED`. Ne jamais
  ancrer un bouton protégé à un cadre qu'on montre ou cache en combat.
- **Journal de combat** (`COMBAT_LOG_EVENT_UNFILTERED`) : réservé au jeu, s'y inscrire déclenche ADDON_ACTION_FORBIDDEN.
- **Valeurs « secrètes »** (GUID, noms d'effets, textes d'infobulle, effets en combat) : tester `issecretvalue(v)` avant
  tout usage ; lire les effets (`C_UnitAuras.GetAuraDataByIndex`) dans un `pcall`, pas en combat. En combat, `C_UnitAuras`
  ne rend plus aucun effet, même sur soi (relevé `/hydre bouclier`, 0.7.55) : rien à estomper ni compter ; en combat, le bouton des
  buffs ne propose donc rien de neuf (choix du joueur).
  Vie et ressource en combat (relevé `/hui vie`, HydreUI 0.2.1) : `UnitHealth`, `UnitPower`, `UnitHealthPercent`
  secrets pour tous, même soi ; vie et ressource maximales secrètes pour la cible (lisibles pour soi) ; aucun calcul
  ni comparaison possible, mais `StatusBar:SetMinMaxValues` / `SetValue`, `SetText` et `SetFormattedText` les
  acceptent. Points de combo lisibles. Le jeu calcule pour nous (HydreUI 0.2.2) : `UnitHealthPercent(unité, true,
  CurveConstants.ScaleTo100)` » pourcentage pour `SetFormattedText("%d %%")` ; avec une courbe de
  `C_CurveUtil.CreateColorCurve()` (`Enum.LuaCurveType.Step`) » couleur dont `GetRGB()` passe à
  `texture:SetVertexColor` (refusée par `StatusBar:SetStatusBarColor` : teinter la texture de la barre) ;
  `SetValue(v, Enum.StatusBarInterpolation.ExponentialEaseOut)` glisse en douceur ; `BreakUpLargeNumbers` accepte
  une valeur secrète.
  Relevé `/hui cout` (HydreUI 0.11.0) : `UnitPower("player")` secret même hors combat ; `C_Spell.GetSpellPowerCost(n°)`
  lisible (`cost`, `type`...) ; une `StatusBar` qui a reçu une valeur secrète rend des bornes secrètes
  (`GetMinMaxValues`) : relire `UnitPowerMax` (lisible pour soi). `UnitPowerPercent` existe.
  Relevé `/hui groupe` (HydreUI 0.12.0) : `GetRaidTargetIndex` secret même hors combat ; `texture:SetSpriteSheetCell(n°,
  4, 4)` l'accepte (texture `UI-RaidTargetingIcons`). `UnitIsGroupLeader`, `UnitGroupRolesAssigned`, `UnitIsPVP` lisibles.
  Relevé `/hui menace` (HydreUI 0.12.1) : menace lisible, même en combat : `UnitThreatSituation` (0 à 3),
  `UnitDetailedThreatSituation("player", "target")` » attaqué, niveau, % ajusté, % brut, valeur ; seul : toujours 3.
  Relevé `/hui etat` (HydreUI 0.13.0) : `UnitIsConnected` lisible (false dès la déconnexion, `UNIT_CONNECTION`
  pour « party1 »..., pas pour « target ») ; mort, fantôme, feinte, ABS lisibles.
  Relevé `/hui effets` (HydreUI 0.14.0) : hors combat, `C_UnitAuras.GetUnitAuras` / `GetUnitAuraInstanceIDs` lisibles
  (`GetAuraDuration` » objet accepté par `Cooldown:SetCooldownFromDurationObject`) ; en combat, toute lecture d'effet
  refusée (« Auras cannot be accessed when secret while tainted ») et `UNIT_AURA` secret. `BuffFrame` / `DebuffFrame`
  du jeu restent remplis en combat (contenu secret pour nous). Cadre de cible du jeu caché par HydreUI : aucune icône
  d'effet (conteneur `GetAuraContainer()` vide).
  Solution (essai `/hui conteneur`, idée vue dans EllesmereUI) : `CreateFrame("AuraContainer", nil, parent,
  "CustomAuraContainerTemplate")` (addon `Blizzard_AuraContainer`), `AddAuraGroup(clé, "HARMFUL", { maxFrameCount,
  initializeFrame, layout })`, `SetUnit`, `UpdateAllAuras` : le jeu y dessine les effets, même en combat ; chaque bouton
  préparé dans `initializeFrame` (`SetIcon`, `SetApplicationCount`, `SetDurationText`, `AddDispelTypeTexture`),
  plus rien d'accepté ensuite en combat.
  `SetDurationText(texte, { textFormatter = ... })` : sans formateur, le jeu n'écrit aucune durée (vu en 0.15.0) ;
  `C_StringUtil.CreateNumericRuleFormatter` (tranches « %d », « %d m », « %d h »). Seuil et clignotement :
  `textColor = { curve, property = RemainingDuration }` (courbe de couleur en escalier, transparente au-dessus du
  seuil). Le conteneur rend même sa place et « montré ? » secrets : ne rien lui demander (ni calcul ni test).
  Relevé `/hui defensifs` (HydreUI 0.41.2) : sur Forever, le jeu ne marque aucun défensif (filtres `BIG_DEFENSIVE`,
  `EXTERNAL_DEFENSIVE`, `IMPORTANT` acceptés mais vides, même avec bénédiction de protection) ; `RAID` garde les
  buffs que tu peux lancer. Notre liste de n° de sorts passe au conteneur (`candidateFilters = { includeSpellIDs =
  { [n°] = true } }`, idée vue dans EllesmereUI) : suivie aussi en combat.
- **Focalisation** (relevé `/hui focus`, HydreUI 0.6.3) : unités `focus` et `focustarget`, `PLAYER_FOCUS_CHANGED`,
  cadres `FocusFrame`, `FocusFrameToT` : tout existe, aussi en combat ; vie et ressource secrètes comme la cible.
  Barres d'incantation du jeu : `PlayerCastingBarFrame` (parent `BottomManagedFrameContainer`), `TargetFrameSpellBar`,
  `FocusFrameSpellBar`. `UnitCastingInfo("player")` lisible même en combat (nom, icône, début et fin en ms,
  ininterruptible, n° du sort), mais seulement après `UNIT_SPELLCAST_START` (la ligne suivante d'une macro `/cast`
  arrive trop tôt). Sort d'un monstre : pas encore relevé.
- **Fonctions absentes** (`GetMerchantItemInfo`, `GetItemInfo` global, `GetContainerItemInfo` global, `Frame:IsDescendantOf` (0.7.182 : remonter les `GetParent`)…) : passer par
  `C_Item`, `C_Container`, `C_MerchantFrame`, avec de petites fonctions d'accès dans le noyau.
- **`SendChatMessage` vers un canal public** est protégé : préparer le message, le joueur appuie sur Entrée.
- **Ne jamais remplacer une fonction du jeu** (`SetItemRef`…) : `hooksecurefunc` ou `EventRegistry` seulement.
- **Cadres interdits** (boutique…) : `IsForbidden()` avant de lire un cadre inconnu, lecture dans un `pcall`.
- **Noms de persos en deux parties** (« Prénom Nom ») : ne jamais découper un nom sur les espaces. `UnitName` ne rend
  que le prénom ; le nom complet vient de `GetUnitName("player", true)` (ou du cadre du perso). `GetRealmName()` est vide.
- **À la déconnexion** (`PLAYER_LOGOUT`), le jeu rend de fausses valeurs (or, XP, repos à 0, niveau - 1) : ne rien y relire.
- `C_LFGList.Search` : seulement dans un clic du joueur, jamais différée (vérifié en jeu, `/hydre lfgauto`, 0.7.59 :
  lancée par une minuterie, ADDON_ACTION_BLOCKED ; pas d'actualisation automatique possible du LFG).
- `C_LFGList.CreateListing` / `RemoveListing` : pareil, seulement dans un clic du joueur (`/hydre lfgliste`, 0.7.62 :
  inscription acceptée dans la commande tapée ; inscription et retrait lancés par une minuterie, ADDON_ACTION_BLOCKED).
- **Fabriquer** : `C_TradeSkillUI.CraftRecipe` appelé par un addon est bloqué, même dans un clic ; un bouton protégé
  (`SecureActionButtonTemplate`, macro `/run C_TradeSkillUI.CraftRecipe(n°, nombre)`) marche. `C_TradeSkillUI.OpenTradeSkill`
  est bloqué aussi (pas d'ouverture d'un métier par Hydre).
- **Dressage des bêtes** : `BuyTrainerService` est bloqué pour un addon, même par une macro `/run` (« ForceTaint »).
  Un bouton protégé clique les boutons du jeu : `/click HydreTeachRow` (type « click » vers la ligne de la liste, sans nom,
  repérée par son `GetID()` = n° du service) puis `/click ClassTrainerTrainButton` (0.7.52).
- CVars : `nameplateShowFriends` n'existe pas sur Forever (`nameplateShowFriendlyPlayers` / `nameplateShowFriendlyNPCs`).
  Toute CVar changée par un module est notée et rendue quand le module est coupé.
- **Pas de banque de compte** (banque de bataillon) sur Forever : banque de perso seulement.
- Inventaire relevé en **quantités par objet et par endroit** (sacs, banque, porté, courrier), sans l'emplacement exact.
- Globales du jeu lues par `_G.X` (`_G.CreateFrame`, `_G.C_Timer`…), pour les outils d'analyse.

## Code tiers, données, images

- Jamais de code copié d'un autre addon : idées seulement. PallyPower (tous droits réservés) : Hydre n'en reprend que
  le format de ses messages d'addon (préfixe `PLPWR`, version Forever), pour échanger les plans de bénédictions. Bibliothèques tierces seulement sous licence libre compatible
  (MIT…), dans `Hydre/Libs/`, non modifiées, licence gardée et citée.
- Images et icônes : les icônes du jeu sont lues dans le client, jamais copiées ; aucune image d'un autre auteur sans son
  accord ou une licence qui le permet.
- Données d'autres sites : seulement avec une licence qui le permet, source citée là où elles sont montrées.
  Accord obtenu (par le joueur, noté le 30/11/2026) : guide des métiers de wowtbc.gg (Warcraft Forever), repris une
  fois par `tools/export_guide.py` dans `Hydre/Modules/SavoirFaire/GuideData.lua`, source citée dans l'infobulle de
  l'onglet Étapes. Prix de l'hôtel des ventes du site : pas repris pour l'instant (`--prices` prêt).
- Relevés faits en jeu par Hydre et livrés avec l'addon (lancés avant une publication) : marchands
  (`tools/export_vendor.py`), parties de carte découvertes (`tools/export_explored.py`, module Quêtes). Base des
  quêtes : l'addon QuestieDB installé à côté, lu en jeu, jamais copié (ses auteurs la réservent). Prix de l'hôtel des
  ventes et listes d'achat : Auctionator s'il est installé, par ses fonctions publiques (`Auctionator.API.v1`, lien dans
  `Core/Auctionator.lua`, 0.7.149) ; sans lui, rien ne s'affiche.
- Ne jamais exécuter du code téléchargé. Aucun secret (jeton, clé) dans le dépôt ni dans le client.

## Client PC (client/)

Au départ : mises à jour seulement (détecter WoW Forever, lire les Releases GitHub, installer le zip dans
`Interface\AddOns` après une sauvegarde des SavedVariables, garder la version précédente, se mettre à jour lui-même).
Sur le PC de développement (jonction vers le dépôt), l'installation automatique doit être coupée.
Fait (0.7.2) : `client/core.py` (logique, testée par `tools/tests/test_client.py`), `client/hydre_client.py`
(Tkinter, icône près de l'horloge par pystray, licence LGPL citée dans `client/README.md`), exe construit par la
publication. Monter `CLIENT_VERSION` à chaque changement du client ; ses textes ont leur traduction anglaise.
Fait (0.7.9, client 0.3.0) : QuestieDB installée et tenue à jour par le client, prise directement dans les
publications officielles de `Questie/QuestieDB` (zip Forever), jamais mise dans le zip d'Hydre.

## Projets précédents (références, ne pas reprendre leurs lourdeurs)

- `sebastien1100-dev/WarbandKeeper` : gestion de compte très complète mais partie dans tous les sens ; à lire quand une
  fonction en existe déjà (relevé des persos, or, inventaire, métiers, quêtes, client PC), en la simplifiant.
- `sebastien1100-dev/CoeurUI` : en pause ; ses idées serviront à HydreUI (voir plus haut).
