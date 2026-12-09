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
