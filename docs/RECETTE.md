# Hydre : recette complète (avant un nouveau module)

Une seule liste, dans l'ordre où on la fait en jouant. Cocher ce qui marche ; noter le reste (capture, message
d'erreur collé). Version : 0.5.34. Redémarrer le jeu une fois avant de commencer.

Les listes détaillées par module restent dans `Hydre/Core/TESTS.md` et `Hydre/Modules/<Nom>/TESTS.md`.

## A. À la connexion, fenêtre Hydre

- [x] Aucune erreur Lua à la connexion ni après un /reload.
- [x] `/hydre` (et `/hy`) ouvre et ferme la fenêtre ; Échap la ferme ; elle garde sa place et son échelle.
- [x] Bouton de la minicarte : ouvre la fenêtre.
- [x] Bandeau du haut : perso en jeu (icône, nom en couleur de classe, niveau, lieu, depuis), trésor 7 jours avec
      courbe, temps de jeu de la semaine, repos plein ; chiffres en gras.
- [x] Menu : Personnages, Trésor, Inventaire · Progression, Savoir-faire, Repaire ; survol en turquoise ; rubrique
      active en blanc avec un point. En bas : « N persos », pièce de puzzle (Modules) et roue (Réglages), turquoise,
      blanches au survol, blanches avec un point quand ouvertes.
- [x] Coin haut droit : recharger et fermer ; point turquoise quand un changement attend un /reload.
- [x] Modules : couper puis rallumer un module (Repaire par exemple) : sa rubrique disparaît puis revient.
- [x] Réglages : taille du texte et échelle de la fenêtre (60 à 140 %) prises en compte.
- [x] Tous les montants sont en pièces d'Hydre (or, argent, cuivre), sans pièce à zéro.

## B. Personnages, Trésor, Inventaire

- [x] Personnages : un perso par ligne (icône, nom, classe, niveau, barre d'XP avec le repos, « +1 niv. »),
      infobulle détaillée ; persos jamais revus : « il y a ... ».
- [x] Trésor : or du compte, évolution sur 7 jours, liste par perso.
- [x] Inventaire : recherche (accents et majuscules ignorés), pastilles d'endroits (sacs, banque, porté, courrier),
      « +N » ; survol : infobulle de l'objet puis le détail chez qui.
- [x] Après un passage à la banque : quantités en banque justes (le sac de composants n'est pas compté en banque).

## C. Progression

- [x] Talents : arbres du perso (et des autres classes), plans, rangs visibles, 51 points au plus, prérequis justes,
      infobulles des sorts dès le premier survol.
- [x] XP : par heure, temps avant le niveau, historique ; icône « Tout le compte » seulement dans l'onglet XP.
- [x] Onglet Maître : sorts par niveau, coût, économie ; clic : sauter / reprendre ; les trois interrupteurs en bas.
- [x] Chez le maître de classe (même à bas niveau) : panneau « à apprendre ici » collé à droite, textes visibles,
      bouton « Apprendre N sort(s) · prix », confirmation au-delà de 1 pièce d'or ; fermer le maître : le panneau
      se ferme.
- [x] Barres d'action : ancien rang listé, « Remplacer sur les barres », remplacement tout seul si activé.
- [x] Démoniste au maître des démons (grimoires) ; chasseur au dressage (familier, points, plan) : panneaux justes.

## D. Savoir-faire

- [x] Page : métiers du compte à gauche ; fiche (qui pratique, palier) ; recettes par catégorie (« Toutes »),
      « Font monter », « Fabricables » (stock du compte, composants « a / il faut »).
- [x] Métiers de récolte : « Où monter » (zones, pastilles, « confirmé » après une récolte).
- [x] Fenêtre d'un métier ouverte : panneau « monter le métier » collé à droite (étapes du guide pour les 8 métiers
      du guide, composants, fabrication) ; « Fabriquer » marche (un clic par recette) ; fermer le métier : le
      panneau se ferme.
- [x] Chez le maître de métier : message « recette(s) du maître relevée(s) ».
- [x] Liste d'achat (panier) puis chez un marchand qui en vend : panneau collé, « Tout acheter » ; se ferme avec
      le marchand.
- [x] Sacs ouverts avec un enchanteur et un objet désenchantable : petit panneau « désenchanter » collé à gauche
      des sacs (grille d'icônes, infobulle avec les composants espérés), « Désenchanter », confirmation pour bleu /
      violet, clic pour choisir, clic droit « à garder » ; rien à désenchanter : pas de panneau ; sans enchanteur : la
      ligne discrète « N objet(s) à désenchanter : à envoyer à ... » ; tout se ferme avec les sacs.

## E. Repaire

- [x] Onglet Place : sacs et banques de chaque perso (« libres »), banque à revoir, « Trier mes sacs », « Trier la
      banque » (banque ouverte seulement).
- [x] Onglet À recevoir : tous les métiers, menu « Reçu par » (niveau ou petit trait à droite, survol lisible),
      perso banque / HV, détail par objet avec chez qui (noms en couleur de classe).
- [x] À la banque : panneau « ranger en banque » collé à gauche, textes visibles ; « Ranger N pile(s), puis
      trier » ; rangement tout seul si activé ; clic droit : gardé sur moi ; se ferme avec la banque.
- [x] À la boîte aux lettres : panneau « envoyer » collé à droite ; lettres par destinataire (équipement vert / bleu
      / violet non lié chez l'enchanteur) ; « Envoyer N lettre(s), puis trier » ; envoi tout seul si activé ; les
      objets arrivent chez les autres persos ; se ferme avec la boîte.

## F. Partout

- [x] En combat : aucun bouton protégé ne bouge, aucun message « action bloquée ».
- [x] Aucune erreur Lua pendant toute la recette.
- [x] Rien n'est ajouté dans les fenêtres du jeu (tout est dans des panneaux Hydre collés à côté).
