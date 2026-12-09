# HydreUI : tests en jeu

## Noyau

1. Au lancement du jeu, HydreUI est dans la liste des addons ; aucune erreur à la connexion.
2. `/hui liste` : « aucun élément retouché pour l'instant. »
3. `/hui version` : « version 0.2.0 ».
4. `/hui aide` : la liste des commandes ; `/hui on minicarte` : « élément inconnu ».
5. Hydre coupé dans la liste des addons : HydreUI se charge seul, sans erreur (et inversement).

## Fenêtre (0.2.0, docs/maquette-ui-cadres-reglages.png)

1. `/hui` (ou `/hydreui`) ouvre la fenêtre ; `/hui` de nouveau, Échap ou la croix du coin haut droit la ferment.
2. Menu de gauche : logo turquoise, « H Y D R E  U I » (UI en gris), « Éléments » en blanc avec le point turquoise.
3. Titre « Éléments » et sa phrase dessous ; colonnes « ÉLÉMENT » / « ÉTAT » ; phrase « Aucun élément pour
   l'instant... ».
4. Survol de « Éléments » dans le menu : infobulle. Survol de la flèche recharger : infobulle ; clic : /reload.
5. Fenêtre glissée ailleurs, /reload, `/hui` : elle revient à la même place. `/hui centrer` : au milieu.
6. En combat : `/hui` ouvre et ferme la fenêtre sans erreur ; la flèche recharger est grisée.
7. Textes en police Inter (pas la police du jeu) ; Hydre ouvert en même temps : les deux fenêtres marchent.

## Relevé /hui vie (0.2.1)

1. Hors combat, une cible choisie : `/hui vie` écrit dans le chat toi, ta cible et sa cible (vie, ressource,
   calculs, barre), puis « fin du relevé ».
2. En combat contre un monstre ciblé : `/hui vie` de nouveau, sans erreur.

## Cadres d'unité, sous-étape 1 (0.3.0, docs/maquette-ui-cadres.png)

1. `/hui` » Éléments : « Cadres d'unité » coupé ; on l'allume : les cadres du joueur et de la cible du jeu
   disparaissent, celui d'HydreUI apparaît en haut à gauche (pas encore de rubrique dans le menu : ses réglages
   arrivent à la sous-étape 2).
2. Cadre du joueur : icône de classe à liseré et lueur de la couleur de classe, nom en couleur de classe,
   « 36 · Paladin », « 2 406 / 2 406 » à droite, barre de vie, mana fine collée dessous.
3. Cibler un monstre hostile : cadre à droite du tien, en miroir (icône à droite, portrait du jeu), nom et barre
   rouge adouci, barre remplie depuis la droite. Neutre : or ; amical : vert ; élite : « Élite · 35 » en or.
4. Cibler un joueur : son icône de classe. Plus de cible : le cadre disparaît (aussi en combat).
5. En combat : point rouge après « 36 · Paladin » ; la vie bouge, les chiffres aussi (avec l'espace des milliers).
6. Vie sous 25 % : barre et chiffre de la vie en rouge adouci, en combat aussi.
7. En ville ou auberge : « repos » en turquoise.
8. Voleur (ou druide en félin) : 5 points sous l'énergie, ils se remplissent sur la cible.
9. Clic sur un cadre : cible ; clic droit : menu du jeu. Maj + glisser hors combat : le cadre bouge, /reload : il
   reste à sa place.
10. Mort : « mort », cadre grisé ; en fantôme : « fantôme ».
11. Couper l'élément : les cadres du jeu reviennent tels quels (familier et cible de la cible aussi).

## Cadres d'unité, sous-étape 2 (0.4.0, docs/maquette-ui-cadres-reglages.png)

1. Cible de la cible : petit cadre sous celui de la cible (nom, barres) ; il suit quand elle change, aussi en combat.
2. Familier (démoniste, chasseur...) : petit cadre sous le tien ; il disparaît quand le familier est renvoyé.
3. `/hui` : « Cadres d'unité » dans le menu, sous « Éléments » ; titre, sous-titre, réglages à gauche, aperçu de ton
   cadre à droite.
4. Fond des barres à 0 puis 100 % : le fond sombre des barres disparaît, puis devient opaque (aperçu et cadres).
5. Chiffres « 85 % », puis « les deux » : en combat aussi ; vie basse : chiffre en rouge adouci.
6. Dégâts récents : un coup reçu laisse un instant une partie plus claire, qui se vide en glissant ; coupé : non.
7. Seuil 20 % : trait fin sur la barre de la cible, à 20 % depuis son bord droit ; 0 : plus de trait.
8. Voleur : « cible » » les 5 points sous la barre de la cible ; « les deux » » sur les deux.
9. Druide en ours ou en félin : fine ligne de mana sous la rage ou l'énergie ; coupé : non.
10. Couper l'élément : les cadres du jeu reviennent tous (joueur, cible, cible de la cible, familier).

## Échelle de l'interface (0.4.1)

1. `/hui` » Éléments : « Échelle de l'interface » ; allumé : toute l'interface prend l'échelle « pixel parfait »
   de ton écran ; la rubrique « Échelle de l'interface » apparaît dans le menu.
2. Rubrique : « Ton écran » donne ta résolution ; premier choix « pixel parfait · 0,53 » (en 1440p).
3. Choisir 0,63, puis 0,71 : l'interface change de taille aussitôt ; le curseur suit.
4. Curseur : glisser puis lâcher sur 0,45 : l'interface change au lâcher, pas pendant le glissé.
5. Échelle du jeu changée dans ses options (Système > Interface) : la nôtre est remise.
6. /reload : l'échelle choisie est gardée. Couper l'élément : l'interface reprend sa taille d'avant.
