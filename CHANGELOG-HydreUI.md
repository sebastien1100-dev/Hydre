# HydreUI : notes de version

La plus récente en premier. Phrases courtes, du point de vue du joueur.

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
