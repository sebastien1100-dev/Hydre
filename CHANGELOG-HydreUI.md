# HydreUI : notes de version

La plus récente en premier. Phrases courtes, du point de vue du joueur.

## 0.49.0 · 13/12/2026

- Nouvelle « Carte du monde », rangée dans « Habillage » (coupée au départ) : la carte du jeu dans un cadre sombre à
  liseré fin, le nom de la zone en petites capitales et le chemin cliquable (Azeroth › ...) en haut, nos icônes
  fermer et agrandir, tes coordonnées et celles de la souris en bas. Réglages : taille, coordonnées, plus
  transparente quand tu bouges (avec son opacité). Le journal des quêtes collé à la carte prend le même habillage
  (sans parchemin ni cadre doré), le bouton des filtres de la carte passe dans l'en-tête.
- Nouvelle commande /hui carte : relève le plan de la carte ouverte dans la sauvegarde.

## 0.48.1 · 13/12/2026

- La Fenêtre des marchands est rangée aussi dans « Habillage », avec sa page (« Montrer »).

## 0.48.0 · 13/12/2026

- Nouveau tiroir « Habillage » dans le menu de gauche : Minimap, Durabilité, Infobulles, Jets de butin et Fenêtre de
  butin y sont rangés ; chacun s'allume en tête de sa page (« Montrer »). Couper « Habillage » dans « Éléments »
  les coupe tous.

## 0.47.4 · 13/12/2026

- Fenêtre d'HydreUI : la liste « Éléments » dépassait sous la fenêtre ; elle défile maintenant à la molette. Le menu
  de gauche ne passe plus sur les icônes du bas : la fenêtre s'allonge quand il est trop long.

## 0.47.3 · 13/12/2026

- Fenêtre de butin : celle du jeu se voyait encore ; elle est maintenant mise hors de l'écran (toujours ouverte pour
  le jeu), la nôtre prend la place qu'elle aurait eue.

## 0.47.2 · 13/12/2026

- Fenêtre de butin : plus de fenêtre qui s'ouvre et se ferme. Avec le ramassage automatique du jeu, elle ne s'ouvre
  que si quelque chose reste (sac plein : aussitôt ; objet en jet de groupe).
- Nouveau réglage « Ramasser tout de suite » (allumé) : dès que le butin est prêt, tout est pris en un instant ;
  Maj : la fenêtre, pour choisir.
- Nouvelle place « Comme le jeu » (par défaut) : là où le jeu aurait mis sa fenêtre (il suit ton réglage « butin
  sous la souris »).

## 0.47.1 · 13/12/2026

- Fenêtre de butin : celle du jeu se voyait encore derrière la nôtre (son fondu d'ouverture la faisait réapparaître) ;
  elle reste maintenant invisible et ne prend plus la souris.

## 0.47.0 · 13/12/2026

- Nouvel élément « Fenêtre des marchands » : à la place de celle du jeu, à la même place et de la même taille (les
  panneaux d'Hydre restent collés à côté), au style des sacs. Onglets Acheter et Racheter ; liste en deux colonnes
  qui défile : case carrée au liseré de qualité, nom, prix en pièces (trop cher : en rouge ; inutilisable : en rouge
  pâle), « x5 » pour un lot, stock limité.
- Clic droit : acheter ; Maj + clic droit : combien ; clic gauche : prendre l'objet ; objet des sacs posé sur la
  fenêtre : vendu. En bas : ton or et « Réparer » avec son coût. Achat payé en jetons : confirmation. La couper
  demande un /reload.

## 0.46.2 · 13/12/2026

- Effets sur les plaques de nom, et tes buffs et débuffs quand la durée est écrite sur l'icône : plus de voile sombre
  sur l'image ; la durée garde son contour épais.

## 0.46.1 · 13/12/2026

- Barres d'action : le bouton pour descendre d'un véhicule ou arrêter le vol a une icône fine à nous (flèche qui
  descend sur un trait) à la place de celle du jeu, rouge sur bois.

## 0.46.0 · 13/12/2026

- Nouvel élément « Fenêtre de butin » : à la place de celle du jeu, une fenêtre au style des sacs ; l'argent en tête
  (clic : ramassé), les objets en cases carrées au liseré de leur qualité (or : quête), le nom au survol. Clic :
  ramasser ; Maj + clic : lien ; bouton « Tout prendre ».
- S'ouvre sous la souris (la première case sous le pointeur) ou à une place fixe (mode édition). Objets gris en
  dernier, plus pâles ; taille des icônes et opacité du fond réglables. Sac plein : la case rougit un instant.
  Ramassage automatique du jeu inchangé. La couper demande un /reload.

## 0.45.1 · 13/12/2026

- Icônes en carrés nets partout : buffs et débuffs, portraits des cadres d'unité, icône d'incantation, boutons du
  tiroir de la minicarte (comme les barres d'action, les sacs et les groupes).

## 0.45.0 · 12/12/2026

- Nouvel élément « Durabilité » : à la place du bonhomme du jeu, une silhouette à plat à nos couleurs, armes
  comprises ; pièce grise si bonne, or si abîmée, rouge si cassée ; le % de la pire pièce dessous.
- Montrée quand une pièce s'abîme (ou toujours) ; seuil « abîmée » réglable (25 % par défaut), taille réglable ;
  survol : chaque pièce, son objet et son %. Se place au mode édition ; coupée, le bonhomme du jeu revient.

## 0.44.0 · 12/12/2026

- « Groupes » : nouvel onglet « Filtres ». Pour les soins sur la durée, les défensifs et les débuffs : des sorts
  ajoutés (montrés en plus ; débuffs : toujours, même « importants ») et retirés (jamais montrés), tapés par leur nom ou leur n°
  (le n° donne le nom, puis tous ses rangs). Un sort n'est que dans une colonne : ajouté d'un côté, il quitte
  l'autre. Chaque ligne a un interrupteur pour couper le sort sans l'enlever (ligne estompée).
- Tous les rangs d'un sort sont gardés : HydreUI les cherche une fois dans le jeu, hors combat, en quelques
  secondes (barre de progression), et s'en souvient. Nom introuvable : écrit en rouge. Groupe et raid suivent
  aussitôt.

## 0.43.0 · 12/12/2026

- Cadres d'unité : Groupe, Raid, Débuffs et Soins réunis dans une seule sous-rubrique « Groupes », avec des onglets
  5 joueurs, 20 joueurs et 40 joueurs ; chacun a ses barres (ou tuiles), ses débuffs, ses soins et défensifs ; la
  page défile à la molette.
- Raid : deux jeux de réglages, l'un jusqu'à 20 joueurs, l'autre au-delà ; le bon est pris selon la taille du raid
  (hors combat). Chacun s'allume à part, les deux ensemble aussi : jusqu'à 20 joueurs la disposition 20, à
  partir de 21 la 40 ; « 20 » seul : on s'arrête aux 20 premiers (groupes 1 à 4) ; « 40 » seul : tous les raids.
  Les deux coupés : cadres du jeu (/reload). Tes réglages d'avant sont repris dans les deux. Mode test : le raid montré est celui de l'onglet
  ouvert (20 ou 40 tuiles).

## 0.42.0 · 12/12/2026

- Cadres de groupe et de raid : tes soins sur la durée et boucliers (rénovation, mot de pouvoir : bouclier,
  récupération, rétablissement...) en petites icônes à liseré gris ; le défensif d'un membre (bouclier divin,
  bénédiction de protection, mur protecteur, évasion...) en icône à liseré d'or. Groupe : défensif collé à gauche
  de la barre, soins collés à droite ; raid : soins en bas à gauche, défensif en haut à gauche. En combat aussi.
- Nouvelle sous-rubrique « Soins » (Groupe et Raid) : montrer, ceux des autres soigneurs, nombre, défensifs,
  taille, durée. Mode test : de faux soins et défensifs.

## 0.41.2 · 12/12/2026

- Suivi des quêtes, réglages : textes raccourcis (« Objets », « Dedans », « au-delà : molette »), qui passaient sous
  les curseurs et les boutons.
- Relevé `/hui defensifs` : ce que le jeu reconnaît comme défensifs et soins sur la durée, avant leur affichage dans
  les cadres de groupe et de raid.

## 0.41.1 · 12/12/2026

- Réglages : textes d'aide raccourcis sous « Empilement » (jets de butin) et « Lesquels » (débuffs), qui passaient
  sous les boutons.

## 0.41.0 · 12/12/2026

- Cadres d'unité : ton cadre et celui de la cible ont aussi le contour des affaiblissements que tu peux dissiper
  (contour, voile léger de sa couleur, pulsation), aussi en combat ; réglage dans « Joueur » et dans « Cible ».
- Cadres de groupe et de raid : contour seulement pour ce que toi tu peux dissiper (avant : ce que quelqu'un
  pouvait dissiper).

## 0.40.0 · 12/12/2026

- Cadres de groupe et de raid : débuffs des membres (docs/maquette-ui-groupe-debuffs.png), en petites icônes
  carrées au liseré de la couleur du type, aussi en combat : dans la barre avant le % (groupe, 3 au plus), en bas à
  droite de la tuile (raid, 2 au plus) ; durée en bas de l'icône, charges en haut à droite. « Importants » par
  défaut (contrôles, débuffs de boss, ceux que le jeu met en avant ; un débuff ordinaire n'y est pas), ou « Tous ».
  Nouvelle sous-rubrique « Débuffs » dans « Cadres d'unité » : le groupe à gauche, le raid à droite (montrer,
  lesquels, nombre, taille, durée, charges). Mode test : faux débuffs. Relevé /hui debuffs (filtres du jeu).

## 0.39.1 · 11/12/2026

- Cadres de groupe et de raid : soins prévisionnels, en vert pâle au bout de la vie (comme les cadres d'unité),
  aussi en combat ; réglage « Soins prévisionnels » dans « Groupe » et dans « Raid ».

## 0.39.0 · 11/12/2026

- Cadres de groupe, étape 2 : le raid (docs/maquette-ui-groupe.png, partie 2), rangé dans « Cadres d'unité »,
  sous-rubrique « Raid ». Des tuiles à la place des cadres de raid du jeu : vie en fond à la couleur de classe
  assombrie, nom au milieu, vie manquante dessous (rien à vie pleine), tank et soigneur en petite icône, marque de
  raid ; une colonne par groupe (ou une ligne) ; affaiblissement à dissiper bien visible ; ta cible en contour
  blanc ; hors de portée : estompé ; mort, déconnecté : écrit dessous. Clic : cibler ; clic droit : le menu du jeu.
  Réglages : largeur, hauteur, sous le nom (vie manquante, %, rien), colonnes ou lignes, contour, estomper,
  opacité du fond. Place : mode édition, huit faux groupes animés en mode test (un raid de 40).

## 0.38.1 · 11/12/2026

- Jets de butin : réglage « Empilement » : la liste grandit vers le bas (sous l'en-tête) ou vers le haut (au-dessus
  de l'en-tête, qui reste à sa place).
- Jets de butin : « LQR » (lié quand ramassé) et « LQE » (lié quand équipé) sous le nom de l'objet ; nom et
  ligne du dessous coupés avant les choix et les comptes, jamais dessous.
- Jets de butin : plus de bouton « Désenchanter » (ce choix n'existe pas sur WoW Forever) ; liseré de l'icône
  entier (celui du haut disparaissait selon l'échelle de l'interface).

## 0.38.0 · 11/12/2026

- Cadres de groupe, étape 1 : le groupe (docs/maquette-ui-groupe.png), rangés dans « Cadres d'unité », sous-rubrique
  « Groupe » (s'y allument, interrupteur en tête). Une barre simple par membre, à la place des cadres de groupe du jeu : vie en fond à la couleur de classe assombrie, nom, vie en %,
  icône de rôle, chef, marque de raid, ressource en trait fin ; familiers sous tous les joueurs (barre plus basse,
  couleur de classe du maître) ; affaiblissement que tu peux dissiper bien visible
  (contour épais et voile léger de sa couleur, qui pulsent) ; ta cible en contour blanc ; hors de portée : estompé ; mort, déconnecté : gris. Clic : cibler ;
  clic droit : le menu du jeu. Rangés par rôle (tank, soigneur, dégâts), en colonne ou en ligne. Réglages : largeur,
  hauteur, vie écrite, disposition, me montrer, familiers, ressource, contour, estomper, opacité du fond. Place : mode
  édition, faux membres en mode test, animés (vie, ressource, portée, affaiblissement). Le raid, en tuiles, viendra ensuite.

## 0.37.0 · 11/12/2026

- Nouvel élément « Jets de butin » (docs/maquette-ui-butin.png) : une seule liste à la place des fenêtres de jet du
  jeu. Une ligne par objet (liseré de sa qualité, niveau, « lié quand ramassé »), tes choix à droite (Besoin,
  Cupidité, Désenchanter, Passer ; ceux que le jeu refuse : grisés) et une barre fine du temps restant ; après ton
  choix, combien ont choisi quoi ; à la fin, le gagnant et son dé. Au survol : qui a choisi quoi et son dé, le
  gagnant surligné d'or. Historique des derniers objets (clic : l'objet en lien dans la discussion). Réglages :
  largeur, taille des icônes, résultat gardé, opacité du fond, objets gardés, annoncer le gagnant. Place : mode
  édition, faux jets en mode test.

## 0.36.0 · 11/12/2026

- Discussion, étape 6 : spam masqué. Le même message du même joueur, revu avant la fin du délai (60 s), n'apparaît
  plus du tout ; dans les canaux publics seulement (Général, Commerce, Recherche de groupe) ou partout. Tes messages
  et les murmures ne sont jamais masqués. Réglages dans « Mots surveillés », à droite.

## 0.35.0 · 11/12/2026

- Discussion, étape 5 : mots surveillés. Les mots choisis (séparés par des virgules) et ton prénom passent en or
  dans les messages, la ligne est surlignée d'or avec un liseré à gauche, et un son au choix prévient (Clochette,
  Alerte, Signal ou aucun). Tes propres messages ne sont jamais surlignés.
- Discussion : réglages en trois sous-rubriques (Fenêtre, Messages, Mots surveillés) ; la page dépassait de la
  fenêtre.

## 0.34.0 · 11/12/2026

- Discussion, étape 4 : historique gardé. Après un /reload ou une reconnexion, les derniers messages de chaque
  fenêtre reviennent en gris au-dessus des nouveaux, sous un trait daté (« repris · /reload à 21:04 ») ; gardés par
  perso. Réglages : garder l'historique, messages gardés par fenêtre (200), murmures compris.

## 0.33.0 · 11/12/2026

- Barres d'action : la barre des sacs du jeu (sacs, sac à dos, trousseau) et son micro-menu, au choix : cachés
  (invisibles et sans souris, par défaut) ou montrés au survol, habillés (fond des barres d'HydreUI, cases de sacs
  carrées) ; les raccourcis du micro-menu d'Hydre marchent toujours. Réglages dans la page « Boutons
  spéciaux », section « Barres du jeu ».

## 0.32.1 · 11/12/2026

- Minimap : le tiroir des addons est collé sous la carte, à côté de son bouton (toute la largeur si le bouton a été
  déplacé), et suit toujours la largeur de la carte ; plus d'infobulle sur le bouton du tiroir.

## 0.32.0 · 11/12/2026

- Sacs : le trousseau de clés est en bas de la fenêtre des sacs (« Trousseau de clés », le nombre de clés à droite),
  ses clés seulement, sans ses places vides ; rien quand il est vide. Un clic sur son en-tête (chevron) le replie
  ou le déplie. Recherche comprise ; sa touche du jeu ouvre nos sacs. Réglage « Trousseau de clés » (page Sacs).

## 0.31.0 · 11/12/2026

- Discussion, étape 3 (docs/maquette-ui-discussion-suite.png) : les bulles au-dessus des personnages prennent le
  style des infobulles d'HydreUI (fond sombre, liseré gris fin, angles nets, pointe au même style).
- Réglages, section « Bulles » : bulles habillées, taille du texte, opacité du fond, couleur du canal (sinon gris
  clair). En donjon et en raid, le jeu verrouille ses bulles : elles restent les siennes.

## 0.30.0 · 11/12/2026

- Suivi des quêtes, étape 3 : distance de chaque quête en cours à droite de son titre (« 120 m »), mise à jour en
  marchant ; rien quand le jeu ne la connaît pas.
- Clic sur la pastille d'une quête : elle est suivie sur la carte (anneau blanc) ; second clic : plus aucune.
- Deux réglages : « Distance » et « Quête suivie sur la carte ».
- Objets de quête hors de la liste, à gauche (par défaut) ou à droite, en face de leur quête ; ou dans la liste comme
  avant (réglage « Place des objets ») : titres et objectifs gardent toute la largeur.

## 0.29.0 · 11/12/2026

- Suivi des quêtes, étape 2 : l'objet d'une quête (à utiliser sur une cible, un lieu...) est à droite de sa quête,
  avec ses charges et sa recharge ; un clic l'utilise, même en combat ; survol : son infobulle.
- En combat, les objets restent à leur place (le jeu interdit de les déplacer) : ils suivent la liste à la fin du
  combat. « Replier en combat » : ils se cachent en même temps que la liste.
- Nouveau réglage : taille des objets.

## 0.28.0 · 11/12/2026

- Nouvel élément « Suivi des quêtes » (docs/maquette-ui-suivi-quetes.png), première étape : notre liste des quêtes
  suivies, à la place de celles du suivi du jeu. Rangées par zone, la tienne en premier (« ici ») et dépliée, les
  autres repliées (un clic les ouvre) ; les quêtes à rendre en premier.
- Titre « [niveau] » à la couleur de la difficulté, étoile pour une élite ; pastille « ! » en cours, « ? » à
  rendre ; objectifs avec l'avancée en début de ligne (« 3/8 Gnoll »), de rouge à vert ; faits : coche verte.
- Clic : la quête dans le journal ; Maj-clic : son lien dans la discussion ; clic droit : ouvrir, ne plus suivre,
  partager, lien dans la discussion, message « LFG [quête] » prêt dans la discussion, lien Wowhead (adresse prête à
  copier), abandonner.
- En-tête « Quêtes · suivies / journal », le trait replie tout ; la liste défile à la molette au-delà de la hauteur
  réglée ; repliée en donjon et en raid (et en combat, réglage).
- Le suivi du jeu est éteint (invisible, sans souris) : il ne remontait plus sous notre liste.
- Place au mode édition (« Suivi des quêtes ») ; réglages : largeur, hauteur, opacité, tailles des textes, rangement,
  repli. Couper l'élément demande un /reload.
- Écran « Éléments » allégé : des descriptions courtes, qui ne débordent plus.
- Redémarrer le jeu (nouveaux fichiers, nouvelle icône).

## 0.27.1 · 11/12/2026

- Barres d'action : les barres d'XP et de réputation du jeu restent cachées (elles revenaient) et quitter le mode
  édition du jeu ne fait plus d'erreur (« StatusTrackingManager.lua: attempt to call a nil value ») : elles sont
  maintenant cachées (de nouveau dès que le jeu les montre), et leur gestionnaire n'écoute plus le jeu (idée vue
  dans EllesmereUI), au lieu d'être rangées dans un cadre à nous.
- Discussion : les icônes copier et revenir en bas, plus grandes, dans une colonne à droite des messages, en bas
  (copier juste au-dessus de revenir en bas) ; les messages ne passent plus dessous.
- Un /reload suffit.

## 0.27.0 · 11/12/2026

- Discussion, deuxième étape : les messages. Canaux raccourcis ([G], [Gr], [R], [1. Général] sans le nom de la zone),
  l'heure entre crochets devant chaque message, à la couleur du canal ([21:05], ou [21:05:30], ou rien), les noms en couleur de
  classe.
- Les adresses web sont soulignées en bleu clair : un clic ouvre une petite fenêtre, l'adresse prête à copier.
- Les vieux messages s'effacent au bout du temps réglé (2 min d'office) et reviennent quand la souris arrive sur la
  discussion.
- Chaque point a son réglage (colonne « Messages ») ; coupés, l'heure et les couleurs reprennent les réglages du jeu.
- Onglets plus grands, posés sur le fond de la discussion (une bande au-dessus des messages, séparée d'un trait
  fin) : lisibles sur tous les décors, le texte toujours devant le fond ; les icônes copier et revenir en bas y
  sont aussi. Le fond reste quand on ouvre un autre onglet que Général.
- Fenêtres de murmures, fenêtres ouvertes par d'autres addons et boutons qu'un addon ajoute dans la rangée des
  onglets (« Curator »...) : habillés comme les autres onglets (leur petite icône gardée).
- Un /reload suffit.

## 0.26.0 · 11/12/2026

- Nouvel élément « Discussion » (docs/maquette-ui-discussion.png), première étape : les fenêtres de discussion du jeu
  habillées. Fond sombre léger au liseré fin (opacité réglable), plus de décor du jeu ; onglets en petites
  capitales, l'ouvert en blanc souligné de turquoise, un point turquoise sur un onglet qui reçoit un message.
- La saisie est collée sous la fenêtre, de sa largeur : le fond de la discussion au repos, une case pleine quand on
  tape.
- Boutons du jeu retirés (amis, canaux, menu, défilement) ; deux icônes au-dessus à droite : copier la discussion
  (les derniers messages en texte, prêts à copier) et revenir aux derniers messages.
- Place et taille au mode édition (« Discussion ») ; réglages : opacité du fond, taille du texte, largeur, hauteur,
  point des nouveaux messages. Couper l'élément demande un /reload.
- Les éléments « Plaques de nom » et « Minicarte » s'appellent maintenant « Nameplates » et « Minimap ».
- Redémarrer le jeu (nouveau fichier, nouvelles icônes).

## 0.25.0 · 11/12/2026

- Sacs, deuxième étape : la banque, au même style, chez le banquier (les sacs s'ouvrent avec elle). Sa propre place
  (glisser sa barre de titre, ou mode édition) ; réglage « Collée aux sacs » : à leur gauche, elle les suit. Mêmes catégories ou en vrac (bouton à elle), recherche commune aux deux fenêtres, bouton « Trier la
  banque ».
- En bas : les emplacements de la banque ; ceux à acheter ont un cadenas, le premier s'achète d'un clic (hors combat).
- La banque du jeu reste ouverte mais invisible : clic droit d'un objet des sacs vers la banque, et l'inverse.
- L'élément s'appelle « Sacs et banque » ; deux sous-rubriques, « Sacs » et « Banque », chacune avec ses propres
  réglages (rangement, sacs spéciaux, cases par rangée, taille, niveau, liseré, nouveaux, quête) ; « Banque
  d'HydreUI » dans la sienne (coupé : celle du jeu, après un /reload).

## 0.24.2 · 11/12/2026

- Plaques de nom : « PNJ amis » marche dès le démarrage du jeu (le jeu recoupait leurs plaques après HydreUI ; plus
  besoin de couper et rallumer le réglage).

## 0.24.1 · 11/12/2026

- Sacs : bouton « Trier » dans la barre de titre (le tri du jeu, pas en combat).
- Survol de l'argent : l'or de chaque perso du compte, du plus riche au moins riche, et le total. Un perso compte dès
  qu'il s'est connecté avec les sacs d'HydreUI allumés. Un léger trait sépare le total des persos.

## 0.24.0 · 11/12/2026

- Nouvel élément « Sacs » (docs/maquette-ui-sacs.png), première étape : une fenêtre pour tous tes sacs, à la place de
  ceux du jeu (touche B, clic sur un sac, chez un marchand). Par catégories (Équipement, Consommables, Artisanat,
  Quêtes, Divers, Camelote, Places libres) ou en vrac ; bouton dans la barre de titre.
- Carquois et sacs de composants à part, en bas, avec leurs places libres. Recherche en haut : le reste s'assombrit.
- Cases carrées comme les boutons d'action : liseré de la qualité, niveau d'objet, nombre, pastille sur un nouvel
  objet, liseré jaune et « ! » pour les objets de quête, camelote éteinte. Clics, glisser, infobulle : ceux du jeu.
- En bas : tes sacs équipés (bouton tiroir pour les cacher), places libres, argent. Déplacée en glissant sa barre de
  titre, ou au mode édition.
- La banque reste celle du jeu (étape 2). Vente de la camelote et tri : à Hydre.

## 0.23.0 · 11/12/2026

- Plaques de nom, troisième étape (docs/maquette-ui-plaques-3.png) : points de combo sous la plaque de ta cible
  ennemie (voleur, druide en félin), l'incantation passe dessous.
- Quand tu as une cible, les autres plaques ennemies sont estompées (opacité réglable).
- Rôle pour la couleur de la menace : selon la spécialisation, tank, ou soins et dégâts.
- Placement des plaques (réglages du jeu, rendus quand l'élément est coupé) : empilées ou superposées, distance
  d'affichage, ennemis toujours montrés ; un réglage absent du jeu n'est pas montré.
- Nouvelle sous-rubrique « Général ». Côté Amis, « PNJ amis » : les PNJ ont leur plaque, plutôt que le nom écrit par
  le jeu au-dessus d'eux ; leur fonction dessous, comme le jeu (« <Maître des écuries> », réglage « Fonction des PNJ »).
- Relevé /hui plaques : réglages des plaques du jeu.

## 0.22.0 · 11/12/2026

- Plaques de nom, deuxième étape : les amis. Le nom seul, vert adouci pour un PNJ, couleur de sa classe pour un
  joueur ; une barre très fine dessous quand l'allié est blessé (aussi en combat) ; marque de raid après le nom.
- Nouvelle sous-rubrique « Amis » : habiller ou non (coupé : plaques amies du jeu), barre si blessé, taille du nom,
  largeur et hauteur de la barre.
- En donjon et en raid, le jeu garde les plaques amies pour lui : elles restent les siennes. Ta propre plaque aussi.
- Réglage « Familiers », côté amis et côté ennemis : coupé, les plaques des familiers (totems compris) ne sont plus
  montrées, ton familier comme ceux des autres ; le nom écrit au-dessus d'eux non plus.
- Plaques des ennemis : la barre de vie ne reste plus vide par moment (plaque d'un ami reprise pour un ennemi).

## 0.21.0 · 10/12/2026

- Nouvel élément « Plaques de nom » (docs/maquette-ui-plaques.png), première étape : les ennemis. Barre de vie fine
  dans une case sombre, nom au-dessus avec le niveau en gris et le rang en icône (élite, rare, boss), pourcentage à
  droite, marque de raid après.
- Couleur : hostile rouge adouci, neutre or, pris par un autre joueur gris, joueur adverse couleur de sa classe.
- Ta cible : plus grande (125 %, réglable).
- Monstres de tes quêtes : couleur de quête (au choix) et avancement à gauche, comme le journal.
- Menace sur le liseré, comme ton portrait (or, orange, rouge ; à l'envers en tank).
- Incantation sous la vie : nom du sort et temps ; grise si on ne peut pas l'interrompre ; rouge un instant si elle
  l'est.
- Tes affaiblissements au-dessus du nom, carrés au liseré de leur type, durée au milieu de l'icône, même en combat.
- Plaques amies et ta propre plaque : celles du jeu pour l'instant. Couper l'élément demande un /reload.
- Redémarrer le jeu (nouveaux fichiers).

## 0.20.2 · 10/12/2026

- Infobulles : la classe d'un joueur n'est plus écrite deux fois ; quand le jeu la met seule sur sa ligne, elle
  y reste, en couleur de classe, et la ligne du niveau devient « Niveau 21 · Gnome ».

## 0.20.1 · 10/12/2026

- Cadres d'unité : l'infobulle du joueur, de la cible, de la cible de la cible et de la focalisation s'ouvre de
  nouveau au survol de leur cadre.

## 0.20.0 · 10/12/2026

- Nouvel élément « Infobulles » (docs/maquette-ui-infobulles.png) : toutes les infobulles, du jeu et des addons, au
  fond et au liseré d'HydreUI, angles nets, police d'HydreUI ; leur contenu et ses couleurs restent ceux du jeu.
- Unités : nom en couleur de classe adoucie (joueur) ou d'attitude (monstre), marque de raid, guilde entre < >,
  « Niveau 60 · Humain · Paladin », sa cible (« cible : toi » en blanc) ; plus de barre de vie dessous.
- N° du sort, de l'effet ou de l'objet en bas (réglage, coupé au départ) ; taille du texte réglable.
- Survol du monde ou d'un cadre : l'infobulle s'ouvre à une place fixe (en bas à droite), réglée au mode édition.
- Menus du jeu (clic droit, menus déroulants) habillés pareil : coches blanches, cases grises, ligne survolée claire.
- Barres d'action : temps de recharge en chiffres au milieu des boutons (le jeu ne les écrivait pas sans son
  option) ; réglage « Temps de recharge » par barre, familier et postures compris.

## 0.19.0 · 10/12/2026

- Barres d'action, étape 3 (la dernière) : barre de réputation de la faction suivie, fine, sous la barre 1, avec
  « Hurlevent 35 % » à sa droite, ou dedans quand elle est assez épaisse (12 et plus) ; au survol : rang, points dans le rang, rang suivant.
- Les barres d'XP et de réputation du jeu sont cachées (l'XP reste à la barre d'Hydre) ; un réglage les rend.
- Nouvelle sous-rubrique « Réputation » : montrer, largeur, épaisseur, texte, barres du jeu ; la barre se place et
  se redimensionne au mode édition (une fausse faction en mode test).

## 0.18.0 · 10/12/2026

- Barres d'action, étape 2 : barre du familier (montrée avec un familier) et barre des postures ou des formes
  (montrée si le perso en a), habillées comme les barres 1 à 8 ; la posture active a un liseré blanc.
- Boutons spéciaux : l'action en plus (donnée par le jeu dans certaines quêtes ou combats) et « Quitter le véhicule »
  (case carrée, flèche du jeu), à la taille voulue.
- Nouvelles sous-rubriques « Familier et postures » (mêmes réglages que les barres, sans le nombre de boutons) et
  « Boutons spéciaux » (taille) ; tout se place au mode édition.
- Nom des macros : il s'affiche enfin quand il est activé (le jeu cachait le sien), en bas du bouton.

## 0.17.0 · 10/12/2026

- Nouvel élément « Barres d'action » (docs/maquette-ui-barres-action.png), étape 1 : barres 1 à 8. Les boutons du jeu,
  rangés dans les barres d'HydreUI et habillés : carrés nets, liseré gris fin ; recharge en voile sombre, hors de
  portée en rouge adouci, sort mis en avant par le jeu en liseré or.
- Réglages (« Barres 1 à 8 », un menu choisit la barre) : montrer, boutons, par ligne, taille, espacement, fond de
  barre ; toujours, au survol, en combat ou jamais, opacité hors survol ; raccourci, nom des macros, charges.
- Fond de barre par défaut, exactement celui de la fenêtre d'HydreUI (liseré fin) ; cases vides du même fond.
- Mode édition : chaque barre se place. Rien ne bouge en combat. Couper l'élément : /reload.

## 0.16.1 · 10/12/2026

- Cible de la cible : plus d'erreur en combat quand le jeu cache son nom (« attempt to compare... secret string ») ;
  le cadre est alors relu en entier à chaque passage.
- Cadres d'unité : plus d'erreur en combat quand le jeu cache la classe, l'humeur, le niveau ou le rang d'une unité
  (« secret keys »), ou son nom (largeur du nom) ; ce qui est caché est laissé de côté (couleur et infos par
  défaut).

## 0.16.0 · 10/12/2026

- Nouvel élément « Minicarte » (docs/maquette-ui-minicarte.png, A) : carte carrée, angles nets, taille réglable (120 à 400) ; plus
  de bordure ronde, de boussole, de boutons + / -, d'heure ni de calendrier ; zoom à la molette.
- Nom de la zone en haut de la carte, centré, sur un voile sombre, contour noir (lisible sur le terrain), à la couleur
  de la zone (sous-zone en petit dessous) ; coordonnées en bas, au milieu.
- Boutons du jeu redessinés aux coins : suivi (toujours), courrier (en attente, avec une pastille), file d'attente
  (en file) ; leurs clics et infobulles restent ceux du jeu.
- Boutons des addons rangés dans un tiroir : il s'ouvre sous la carte, de sa largeur.
- Mode édition : la carte se place et se règle par ses coins ; nom de la zone, coordonnées, suivi, courrier, file
  d'attente et bouton du tiroir se déplacent chacun, et suivent la carte quand elle bouge. Couper l'élément : /reload.

## 0.15.1 · 10/12/2026

- Mode édition : cases « Débuffs de la cible » et « Buffs de la cible », indépendantes ; chacune garde son écart avec
  le cadre de la cible et le suit quand il bouge. « Remettre à sa place » : au-dessus de sa barre.
- Effets de la cible : cachés quand tu te cibles (les tiens sont déjà en haut de l'écran et sur ton cadre) ; buffs de
  la cible, réglage « Seulement à dissiper » (magie, enrager).
- Durée « Sur l'icône » plus lisible : contour épais, ombre, icône un peu assombrie dessous ; centrée, et sa taille
  plafonnée pour tenir dans l'icône (« 24m » ne déborde plus).
- Débuffs de la cible : 4 par ligne par défaut (puis une ligne au-dessus), réglage « Par ligne » (2 à 12) ;
  buffs de la cible : 2 par ligne, même réglage (1 à 12).
- Cumuls (stacks) des buffs et débuffs : au milieu du bord bas de l'icône ; la durée dessous se décale d'autant ;
  les lignes s'écartent pour que le chiffre ne touche pas la ligne suivante (durée sur l'icône aussi).
- Buffs de la cible : liseré bleu sur ceux de magie (à dissiper) ; mode test : 3 faux buffs à dissiper sur 4.
- Réglages des buffs et débuffs plus aérés : lignes plus hautes et plus larges, les explications ne passent plus sous
  les interrupteurs et les curseurs.
- Effets de la cible : durée serrée, « 25m », « 2h » (sans espace : tient sous les petites icônes comme les secondes).
- Mode test : la cible garde sa vraie taille (elle rapetissait à 80 % quand sa cible s'affichait dessous).

## 0.15.0 · 10/12/2026

- Nouvel élément « Buffs et débuffs » (docs/maquette-ui-effets.png, A) : tes buffs en haut de l'écran (icônes
  arrondies, liseré gris, violet pour l'enchantement d'arme, durée sous l'icône, clic droit pour enlever), tes
  débuffs au-dessus de ta barre de vie à droite du nom (liseré de la couleur du type), les effets de ta cible
  au-dessus de son cadre (ses débuffs, puis ses buffs plus petits). Tout suit en combat.
- Réglages en tiroir, quatre sous-rubriques : Buffs du joueur, Débuffs du joueur, Buffs de la cible, Débuffs de la
  cible (montrer, taille des icônes ; buffs par ligne pour les tiens) ; la place de tes buffs dans le mode édition.
- Tes débuffs, réglage « Place » : sur ton cadre (au-dessus de ta barre) ou sous tes buffs, à côté de la minicarte,
  avec leur case « Tes débuffs » dans le mode édition (même nombre par ligne que tes buffs).
- Durée, dans chaque sous-rubrique : sa place (sous l'icône, sur l'icône, au-dessus), la taille du texte, montrée
  seulement sous un seuil (pratique pour les longs buffs de groupe), clignotante en rouge dans les dernières
  secondes. Le jeu s'en charge lui-même, en combat aussi.
- Mode test dans le mode édition (docs/maquette-ui-mode-test.png) : une quatrième tête « Mode test » sur la barre ;
  allumée, toute l'interface se remplit de fausses données, ensemble : la cible (Défias pillard, élite) et sa cible
  collée dessous, la focalisation, le familier, ta barre d'incantation qui lance un faux sort en boucle, tes buffs et
  débuffs et ceux de la cible, dont les durées défilent (seuil et clignotement visibles). La grille, les cases des
  éléments et le voile sombre s'effacent : l'interface comme en jeu. Tout revient à la fin du mode édition (un combat le ferme).
- Les buffs et débuffs du jeu sont cachés tant que les tiens sont là, rendus quand l'élément est coupé.
- `/hui effets` (ce que le jeu laisse lire des effets) et `/hui conteneur` (essai du conteneur d'effets du jeu).

## 0.14.0 · 10/12/2026

- Joueur déconnecté, mort ou fantôme (docs/maquette-ui-etats.png, B) : portrait gris presque effacé avec l'icône de
  l'état au milieu (prise barrée, crâne, fantôme ; infobulle « Déconnecté », « Mort », « Fantôme »), barre vide,
  le mot à la place des chiffres (« hors ligne », « mort », « fantôme »).
- Un joueur déconnecté n'a plus l'air d'être là : cible, focalisation, cible de la cible ; tout revient à la
  reconnexion.
- Le trait de seuil de la cible (20 %...) est caché tant que le joueur est déconnecté, mort ou fantôme.
- `/hui etat` : relevé de l'état des joueurs de ta cible et de ton groupe.

## 0.13.0 · 10/12/2026

- Menace (docs/maquette-ui-menace.png, A) : le liseré et la lueur de ton portrait prennent la couleur de ta menace
  (or : tu vas la prendre, orange : tu l'as de justesse, rouge : le monstre te tape).
- Ton pourcentage de menace sur la cible, sous son portrait, de la même couleur ; infobulle « Menace : 87 % · tu vas
  la prendre ».
- Réglages dans Général : « Menace » et « Seulement en groupe » (activés au départ : seul, tu as toujours toute la
  menace).
- `/hui menace` : relevé de ce que le jeu laisse lire de la menace (tout, même en combat).

## 0.12.1 · 10/12/2026

- Marque de raid montée de 3 px : sur un boss, elle ne frôle plus la couronne de la pastille de rang.

## 0.12.0 · 10/12/2026

- Icônes de groupe sur le portrait (docs/maquette-ui-icones-groupe.png, A) : chef du groupe (drapeau d'or, coin
  haut côté barre), rôle (tank, soigneur, dégâts, coin bas extérieur), JcJ activé (blason rouge, coin bas côté
  barre), et la marque de raid du jeu au-dessus du portrait ; ton cadre, la cible et la focalisation.
- Infobulle sur chaque icône (« Chef du groupe », « Rôle : soigneur », « JcJ activé », « Marque : crâne »).
- Réglage « Icônes de groupe » dans Général (activé au départ).
- La marque de raid est secrète pour les addons, même hors combat : le jeu la dessine lui-même, mais son infobulle
  dit seulement « Marque de raid ».
- JcJ coupé par /pvp : le jeu te garde JcJ 5 minutes ; le blason reste, estompé, avec le temps restant dans son
  infobulle, puis disparaît.
- `/hui groupe` : relevé de la marque, du chef, du rôle et du JcJ pour toi et ta cible.

## 0.11.0 · 10/12/2026

- Ressource (docs/maquette-ui-ressource-texte.png) : pendant que tu lances un sort, ce qu'il va dépenser passe en
  gris au bout de ta ressource (ton cadre et la barre détachée ; réglage « Coût en gris » dans Ressources).
- Texte de la ressource, cadre par cadre dans Textes (à droite, sous l'aperçu) : montrer, chiffres (820,
  820 / 1 000, 82 %), place (dans la barre, au bout, dessous), taille ; montré sur toi et ta cible au départ.
- Barre d'incantation de la cible : centrée entre les barres de la cible et la cible de la cible (autant de place
  dessus que dessous).

## 0.10.1 · 10/12/2026

- Barre d'incantation de la cible : juste sous la cible ; la cible de la cible collée dessous passe sous la barre
  (sa place est gardée même sans sort : elle ne bouge pas en combat). Barre coupée : la cible de la cible remonte.
- Barres d'incantation de la cible et de la focalisation : un peu plus haut, à la largeur de la barre de vie, icône
  comprise (elle ne dépasse plus à gauche).

## 0.10.0 · 09/12/2026

- Mode édition (docs/maquette-ui-mode-edition.png) : icône à quatre flèches dans le coin de la fenêtre, ou `/hui edit`.
  Le même que celui d'Hydre : grille, aimant, tout remettre, flèches au pixel, panneau du cadre choisi (position,
  taille de la barre, remettre à sa place, ses réglages).
- On y place ton cadre, la cible, le familier, la focalisation, la cible de la cible (en place « libre »), la
  ressource détachée et ta barre d'incantation (au centre de l'écran : sa place se choisit maintenant). Un cadre
  caché (pas de cible...) y est montré en pâle, à sa taille. Glisser un coin : largeur et hauteur de la barre.
- X et Y du panneau : le milieu de l'écran est le 0 ; un cadre à gauche se mesure par son coin haut droit, un cadre
  à droite par son coin haut gauche, Y par son haut (deux cadres alignés : X = -500 et X = 500, Y = 0). Ressource
  détachée et barre d'incantation : par le milieu de leur haut (X = 0 : centrées). Un cadre à gauche grandit
  vers la gauche.
- Barre d'incantation de la cible : sous la cible de la cible quand elle est collée dessous (elle passait
  dessus).
- Aperçu des réglages : la barre détachée tient dans sa case, à la largeur de la barre de vie au plus ; plus
  de barre détachée sur l'aperçu de la cible.
- Hors combat seulement ; un combat le ferme. Maj + glisser marche toujours. Nouveau fichier et nouvelles textures :
  redémarrer le jeu.

## 0.9.13 · 09/12/2026

- Général : réglage « Vie basse en rouge » (sous 25 %, barre et chiffre en rouge adouci) ; coupé, la vie garde sa
  couleur jusqu'au bout.

## 0.9.12 · 09/12/2026

- Cadres d'unité moins plats (docs/maquette-ui-contour.png, A + D) : fin contour noir et ombre douce sous les barres,
  le portrait, les barres d'incantation (et leur icône) et la barre détachée. Nouvelle texture : redémarrer le jeu.

## 0.9.11 · 09/12/2026

- Mana : bleu roi, plus foncé que toutes les couleurs de classe, visible à côté de chacune (sur ton cadre, la
  cible, la barre détachée et le mana du druide en forme).

## 0.9.10 · 09/12/2026

- Ressources : « Détacher » met ta ressource, le mana du druide et tes points de combo dans une barre à part, hors
  de ton cadre (Maj + glisser pour la placer, place gardée), avec sa largeur (80 à 400) et sa hauteur (2 à 20).

## 0.9.9 · 09/12/2026

- Barre d'incantation : réglages propres à chaque barre (toi, cible, focalisation), choisie en haut : montrer,
  hauteur (4 à 20), icône du sort ou non ; place, largeur et latence restent pour la tienne. Réglages d'avant repris.

## 0.9.8 · 09/12/2026

- Cadres d'unité : barres d'incantation (docs/maquette-ui-cadres-sous-pages.png) : icône du sort, barre fine, nom
  du sort et temps restant. La tienne remplace celle du jeu (couleur de ta classe, latence au bout en rouge sombre),
  au centre de l'écran ou sous ton cadre ; celles de la cible et de la focalisation sous leur cadre : or si le sort
  s'interrompt, gris « non interruptible » sinon ; interrompue : rouge adouci un instant. Canalisation : la barre se
  vide.
- Nouvelle sous-rubrique Barre d'incantation : les tiennes, cible et focalisation, place de la tienne, largeur,
  latence ; aperçu des quatre états.

## 0.9.7 · 09/12/2026

- Menu de gauche : « Cadres d'unité » devient un tiroir. Un clic l'ouvre (« – ») et montre ses sous-rubriques, un
  autre le ferme (« + ») ; la rubrique ouverte reste affichée.

## 0.9.6 · 09/12/2026

- Cadres d'unité : cadre de la focalisation (/focus), comme la cible de la cible : sans portrait, nom et
  « Mage lvl. 8 », vie et fine ressource ; Maj + glisser pour le placer.
- Nouvelle sous-rubrique Focalisation : montrer (coupé : celui du jeu revient), largeur, hauteur, vie en chiffres
  (rien, %, montant), ressource. Textes : nouveau choix « Focus ».

## 0.9.5 · 09/12/2026

- Cible de la cible « sous la cible » : alignée sous ta cible, sur le bout droit de sa barre de vie (pas sur le
  portrait).
- Cible de la cible : hauteur de la vie réglable (4 à 30).
- Aperçu de la cible de la cible : plus de trait du seuil (il n'existe que sur la cible).
- Cible de la cible : vie en chiffres au choix (rien, %, montant) ; place et taille dans Textes » Sa cible.

## 0.9.4 · 09/12/2026

- Cible de la cible, plus simple : plus de portrait ; le nom et « Mage lvl. 8 » (classe et niveau).
- Nouvelle sous-rubrique Cible de la cible : montrer (coupé : celle du jeu revient), place (sous la cible, à côté,
  libre avec Maj + glisser), largeur, ressource (fine barre sous la vie), « C'est toi » (nom en turquoise quand ta
  cible te regarde).
- Textes » Sa cible : la ligne d'infos se règle aussi (place, taille).

## 0.9.3 · 09/12/2026

- Cible : le rang devient une petite pastille au coin haut du portrait (docs/maquette-ui-cible-rang.png, B) :
  étoile d'or (élite), losange d'argent (rare), étoile d'argent (rare élite), couronne d'or (boss) ; le mot dans
  l'infobulle. La ligne d'infos garde le type du monstre. Nouvelles textures : redémarrer le jeu.

## 0.9.2 · 09/12/2026

- Cible : bouton « Copier » (Réglages du joueur) : la cible prend la largeur, la hauteur, l'icône et les textes de
  ton cadre ; le reste (montrer, seuil, rang, miroir) ne change pas.

## 0.9.1 · 09/12/2026

- Cible : le trait du seuil se voit mieux (blanc, plus épais, dans un liseré sombre), sur une barre claire comme vide.

## 0.9.0 · 09/12/2026

- Cadres d'unité, sous-rubrique Cible, comme Joueur : montrer (coupé : le cadre de cible du jeu revient), largeur,
  hauteur de la vie (jusqu'à 50), icône (auto : classe d'un joueur, portrait d'un monstre ; portrait ; aucune).
- Cible : « Élite, rare, boss » dans la ligne d'infos (coupé : le type du monstre à la place) et « En miroir »
  (coupé : icône à gauche, comme ton cadre) ; le seuil reste là.

## 0.8.12 · 09/12/2026

- Textes plus lisibles : ombre sombre sur tous les textes des cadres (posés sur le monde du jeu) ; dans la barre,
  contour sombre en plus ; ligne d'infos plus claire.

## 0.8.11 · 09/12/2026

- Textes : liste déroulante « Police », cadre par cadre : Inter (normale, fine, grasse) ou une police du jeu
  (Friz Quadrata, Arial étroite, Skurri, Morpheus). Nom, infos, « repos » et chiffres la prennent.

## 0.8.10 · 09/12/2026

- Portrait : garde sa taille d'avant au moins, et grandit avec la barre de vie quand tu la rends plus haute que lui.

## 0.8.9 · 09/12/2026

- Ligne d'infos : « Mage lvl. 8 » (classe puis niveau) ; monstres : « Bête lvl. 33 », « Élite lvl. 35 ».
- Infos déplaçables, cadre par cadre : au-dessus, dans la barre, dessous ou cachées. À la même place que le nom,
  elles le suivent ; ailleurs, elles se posent au bord, côté nom. « repos » suit les infos.

## 0.8.8 · 09/12/2026

- Chiffres dans la barre : bien centrés en hauteur (« 100 % » seul n'est plus remonté dans le haut de la barre).
- Textes : plus d'explication sous « Cadre » (elle passait sous les choix).

## 0.8.7 · 09/12/2026

- Textes : chaque cadre a ses propres réglages (toi, ta cible, sa cible, familier), choisis en haut de la
  sous-rubrique ; l'aperçu montre le cadre choisi. Tes réglages d'avant sont repris pour chacun.
- Sa cible et familier : seulement le nom (ces petits cadres n'ont ni infos ni chiffres).
- Chiffres « au centre » : plus d'erreur à l'affichage sur ton cadre.

## 0.8.6 · 09/12/2026

- Chiffres de la vie : nouvelle place « au centre », au milieu de la barre de vie, sur une seule ligne.
- Le portrait reste centré sur la barre de vie, où que soient les textes.

## 0.8.5 · 09/12/2026

- Textes « dessous » : juste sous les barres (ou sous la languette, les points en rangée), plus en bas du cadre.
- Le nom n'est plus raccourci pour rien : la place gardée pour les chiffres suit leur forme (« 100 % » est court),
  et celle de « repos » n'est gardée que quand tu te reposes.

## 0.8.4 · 09/12/2026

- Cadres d'unité : nouvelle sous-rubrique « Textes », après Général. Place du nom et des chiffres de la vie :
  au-dessus des barres, dans la barre de vie ou dessous (sur la cible, en miroir) ; ligne d'infos après le nom ou
  cachée ; les tailles des textes (avant dans Général) y sont aussi.
- La place au-dessus ou sous les barres n'est gardée que si un texte y est : le cadre se resserre.

## 0.8.3 · 09/12/2026

- Cadres d'unité, « Joueur » : hauteur de la vie jusqu'à 50.
- En combat : deux épées croisées rouges sur la gauche de ta barre de vie, à la place du petit point après les
  infos ; « repos » reste après les infos.

## 0.8.2 · 09/12/2026

- Cadres d'unité, « Général » : section « Textes », taille du nom, de la ligne d'infos (« niveau · classe »,
  « repos ») et des chiffres de la vie, chacune à part ; le haut des cadres s'agrandit avec le nom.

## 0.8.1 · 09/12/2026

- Cadres d'unité, « Général » : couleur des barres de vie de tous les cadres, « classe » (comme avant : classe d'un
  joueur, humeur d'un monstre), « sombre » (gris foncé) ou « Hydre » (turquoise) ; toujours rouge adouci sous 25 %.
  Les noms gardent leur couleur ; la liste des textures suit la couleur choisie.

## 0.8.0 · 09/12/2026

- Cadres d'unité : nouvelle sous-rubrique « Joueur » (docs/maquette-ui-cadres-sous-pages.png), entre Général et
  Cible.
- Ton cadre : le montrer ou non (coupé : celui du jeu revient), largeur de la barre de vie (180 à 400), hauteur de
  la vie (6 à 20), icône (classe, portrait ou aucune), « repos » et point rouge en combat.
- Familier : le montrer ou non (coupé : celui du jeu revient), largeur de sa barre de vie (100 à 250).
- Changés en combat, taille et cadres montrés attendent la fin du combat ; l'aperçu suit tout de suite.

## 0.7.4 · 09/12/2026

- Textures des barres redessinées au plus près de la maquette : effets discrets, motifs fins (hachures claires,
  grain d'un point, petites écailles), à l'échelle d'une barre de vie (0.7.3 : trop marquées).

## 0.7.3 · 09/12/2026

- Textures des barres redessinées, bien plus marquées : on ne les distinguait pas. Dégradé et Verre nettement plus
  sombres en bas, Satin avec une bande claire, Hachures, Grain et Écailles à l'échelle d'une barre de vie ; Bord
  liquide plus lumineux.
- La liste des textures les montre à la même échelle que sur les cadres (avant, tassées et illisibles).

## 0.7.2 · 09/12/2026

- Choix sans les lettres de la maquette : « collée · incrustée · languette », « soudés · à gauche · rangée ».
- L'infobulle d'un choix (« à gauche » grisé) disparaît quand la souris s'en va.

## 0.7.1 · 09/12/2026

- Cadres d'unité, « Général » : soins prévisionnels (allumés par défaut) ; les soins en route sur toi, ta cible, sa
  cible ou ton familier se voient en vert pâle au bout de la vie, aussi en combat ; jamais au-delà de la barre.

## 0.7.0 · 09/12/2026

- Cadres d'unité : sous-rubriques dans le menu de gauche (docs/maquette-ui-cadres-sous-rubriques.png) ; elles
  apparaissent en retrait sous « Cadres d'unité » quand on l'ouvre, la sous-rubrique ouverte en blanc avec le point.
- Les réglages actuels y sont rangés : « Général » (texture, fond des barres, chiffres, dégâts récents, liste des
  textures), « Cible » (seuil), « Ressources » (place de la ressource et sa texture, points de combo, mana du
  druide). Chaque sous-rubrique a son aperçu ; celui de « Cible » est en miroir.
- La fenêtre se rouvre sur la dernière sous-rubrique ouverte.

## 0.6.3 · 09/12/2026

- Relevé `/hui focus` : pendant 2 minutes, chaque sort qui commence (toi, ta cible, ta focalisation) est relevé à
  son début ; lancé dans une macro juste après `/cast`, le sort n'était pas encore commencé.

## 0.6.2 · 09/12/2026

- Relevé `/hui focus` : ce que le jeu donne de la focalisation (cadre, unité, évènement) et des barres d'incantation
  (toi, ta cible, ta focalisation), avant de faire ces deux sous-rubriques. Rien n'est changé.

## 0.6.1 · 09/12/2026

- Fenêtre un peu plus haute : la rubrique « Cadres d'unité » ne dépasse plus en bas (« Seuil » coupé).
- « Place des points » : l'explication n'est plus cachée sous les choix ; elle passe dans l'infobulle de
  « C à gauche » grisé. Titres et explications des lignes centrés dans leur ligne.

## 0.6.0 · 09/12/2026

- Cadres d'unité, sous-étape 3 : trois places pour la ressource, « A collée » sous la vie, « B incrustée » dans le
  bas de la vie, « C languette » dessous, plus épaisse, côté extérieur.
- Trois places pour les points de combo : « A soudés » au bloc, « C à gauche » de la languette (seulement avec elle),
  « D rangée » séparée sous le bloc.
- Huit textures pour la vie et la ressource : Plate, Dégradé, Verre, Satin, Hachures, Grain, Écailles, Bord liquide ;
  la ressource peut avoir la sienne. Liste des textures dans la rubrique, à la couleur de ton perso : un clic choisit.

## 0.4.3 · 09/12/2026

- Échelle de l'interface : les lignes prennent toute la largeur ; les choix « pixel parfait · 0,53 ... 0,71 » ne
  cachent plus l'explication.

## 0.5.0 · 09/12/2026

- Deux icônes en bas du menu de la fenêtre, comme dans Hydre : pièce de puzzle pour « Éléments », roue dentée pour
  « Réglages » ; la fenêtre s'ouvre sur la première rubrique du menu.
- L'échelle de l'interface n'est plus un élément : c'est le « Scaling » des Réglages (interrupteur, ton écran,
  valeurs courantes, curseur). Ton réglage d'avant est repris (allumé ou non, valeur).
- Ses lignes prennent toute la largeur : les choix « pixel parfait · 0,53 ... 0,71 » ne cachent plus l'explication.

## 0.4.2 · 09/12/2026

- Échelle de l'interface : quand le jeu ne donnait pas la taille de l'écran, l'interface passait à 1 et la barre
  d'XP sortait de l'écran. La taille de l'écran est maintenant lue de trois façons ; inconnue, l'échelle n'est
  plus touchée du tout.

## 0.4.1 · 09/12/2026

- Nouvel élément « Échelle de l'interface » (demande du joueur) : taille de toute l'interface du jeu, plus petite
  que son propre réglage (qui s'arrête à 0,64) si besoin. « Pixel parfait » pour ton écran (768 / hauteur de
  l'écran : 0,71 en 1080p, 0,53 en 1440p, 0,36 en 4K), valeurs courantes 0,53, 0,63, 0,64, 0,71, ou au curseur
  de 0,30 à 1,15. Jamais changée en combat ; l'échelle d'avant est rendue quand on coupe l'élément.

## 0.4.0 · 09/12/2026

- Cadres d'unité : cible de la cible (sous la cible, en miroir) et familier (sous ton cadre), plus petits : nom et
  barres ; ceux du jeu sont cachés à leur tour, et rendus quand on coupe l'élément.
- Rubrique « Cadres d'unité » dans la fenêtre d'HydreUI (docs/maquette-ui-cadres-reglages.png), avec l'aperçu de
  ton propre cadre, en direct :
  - fond des barres : opacité, de 0 à 100 % ;
  - montrer les points de combo sur ton cadre, sur la cible, ou les deux ;
  - mana du druide en forme : fine ligne sous l'énergie ou la rage ;
  - chiffres : « 2 480 / 2 900 », « 85 % » ou les deux (même en combat, calculés par le jeu) ;
  - dégâts récents : le dernier coup reste un instant en plus clair, puis la barre glisse ;
  - seuil : trait fin sur la barre de la cible (0 : pas de trait).

## 0.3.1 · 09/12/2026

- Cadres d'unité : barres plus longues et texte un peu plus petit, aux proportions de la maquette ; un nom trop long
  est raccourci au lieu de passer, avec « 12 · Chaman », sous les chiffres de la vie.

## 0.3.0 · 08/12/2026

- Premier élément : « Cadres d'unité » (docs/maquette-ui-cadres.png), à allumer dans la rubrique « Éléments ».
  Cadres du joueur et de la cible dans le style d'Hydre ; ceux du jeu sont cachés, et rendus tels quels quand on
  coupe l'élément.
- Icône de classe pour un joueur, portrait du jeu pour un monstre, avec une lueur douce de sa couleur ; nom en
  couleur de classe, ou selon l'humeur du monstre (hostile, neutre, amical, déjà pris par un autre).
- « 34 · Paladin », « Élite · 35 », « 33 · Bête » à côté du nom ; « 2 480 / 2 900 » au-dessus de la barre.
- Barre de vie, ressource collée dessous (mana, rage, énergie), points de combo dessous (voleur, druide en félin).
- Vie basse (moins de 25 %) : barre et chiffre en rouge adouci, même en combat (couleur choisie par le jeu).
- Point rouge en combat, « repos » en turquoise ; « mort » ou « fantôme », cadre grisé.
- Clic : cibler ; clic droit : le menu du jeu ; Maj + glisser : déplacer (hors combat), la place est gardée.
- Le cadre du familier et celui de la cible de la cible restent ceux du jeu pour l'instant.

## 0.2.2 · 08/12/2026

- Relevé /hui vie complété : pourcentage et couleur de vie basse calculés par le jeu lui-même (en combat, la vie
  est secrète pour les addons), barre glissée en douceur, nombres avec espaces.

## 0.2.1 · 08/12/2026

- Relevé /hui vie : ce que le jeu laisse lire de la vie et de la ressource (toi, ta cible, sa cible), hors combat
  et en combat, avant les cadres d'unité. Rien n'est changé ; le relevé est gardé dans la sauvegarde.

## 0.2.0 · 08/12/2026

- Fenêtre de réglages d'HydreUI, dans le style d'Hydre (docs/maquette-ui-cadres-reglages.png) : /hui l'ouvre ou la
  ferme, Échap la ferme, elle se déplace à la souris et garde sa place.
- Menu de gauche : logo, « HYDRE UI », la rubrique « Éléments », puis une rubrique par élément allumé qui a des
  réglages (un élément coupé sort du menu).
- Rubrique « Éléments » : chaque partie retouchée avec son interrupteur ; un élément qu'il faut recharger pour couper
  porte l'étiquette « /reload », et la flèche du coin haut droit a alors un point turquoise.
- Commandes : /hui liste (l'ancienne liste dans le chat), /hui centrer (fenêtre remise au milieu de l'écran).

## 0.1.0 · 06/12/2026

- Naissance d'HydreUI, second addon à côté d'Hydre : il retouchera l'interface du jeu (barres d'action, cadres de
  vie, minicarte...), un élément à la fois, chacun activé ou coupé à part et tout rendu au jeu quand on le coupe.
  Il marche avec ou sans Hydre.
- Commande /hydreui (raccourci /hui) : liste des éléments retouchés, /hui on et /hui off, /hui version, /hui aide.
  Aucun élément pour l'instant.
