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

## Réglages et Scaling (0.5.0)

1. Bas du menu de la fenêtre : pièce de puzzle et roue dentée, turquoise (blanches au survol, infobulle) ; un clic
   ouvre « Éléments » ou « Réglages », l'icône devient blanche avec un point dessous.
2. « Éléments » ne montre plus « Échelle de l'interface » ; ton Scaling d'avant est repris dans Réglages (allumé ou
   non, même valeur).
3. Réglages » Scaling : interrupteur ; coupé, les lignes dessous sont plus discrètes et l'interface reprend sa
   taille d'avant ; allumé, elle prend la valeur choisie.
4. « Ton écran » : ta résolution ; « pixel parfait · 0,53 » puis 0,53, 0,63, 0,64, 0,71 : un clic, l'interface
   change aussitôt ; l'explication n'est plus cachée.
5. Curseur : l'interface change au lâcher, pas pendant le glissé.
6. Échelle changée dans les options du jeu : la nôtre est remise. /reload : le réglage est gardé.

## Cadres d'unité, sous-étape 3 (0.6.0, docs/maquette-ui-cadres.png)

1. Rubrique « Cadres d'unité » : tout tient dans la fenêtre ; à droite, sous l'aperçu, la liste des 8 textures à la
   couleur de ton perso, la texture choisie sur fond plus clair.
2. Place de la ressource « B incrustée » : fine barre de ressource dans le bas de la vie (fond sombre pour la partie
   vide) ; « C languette » : barre plus épaisse sous la vie, côté extérieur (à droite sur toi, à gauche sur la cible).
3. Place des points : « C à gauche » grisé (infobulle qui dit pourquoi) tant que la ressource n'est pas en languette ;
   avec la languette : les 5 points à côté d'elle (côté icône) ; sur la cible, de l'autre côté.
4. « D rangée » : les points sous le bloc, un peu détachés ; « A soudés » : dans le bloc, comme avant.
5. Texture : chacune des 8, par le menu ou un clic dans la liste ; vie et ressource changent sur l'aperçu et les
   cadres ; « Bord liquide » : bout de la partie remplie plus clair, rien quand la barre est vide (rage à 0).
6. Texture de la ressource : une autre que la vie ; « comme la vie » : la suit.
7. Druide en forme avec la languette : fine ligne de mana sous la languette.
8. En combat : barres, textures et points suivent comme avant ; /reload : tout est gardé.

## Relevé /hui focus (0.6.2)

1. Sans focalisation : `/hui focus` » lignes dans le chat, « focus : personne » ; rien ne change à l'écran.
2. Une cible, `/focus`, puis `/hui focus` : « focus : nom ... », cadre FocusFrame là ou absent.
3. Macro `/cast <un sort avec incantation>` puis `/hui focus` sur la ligne suivante : « UnitCastingInfo : ... » sur
   player ; idem quand la cible ou la focalisation incante (lignes target / focus).

## Sous-rubriques des cadres d'unité (0.7.0, docs/maquette-ui-cadres-sous-rubriques.png)

1. `/hui` : la fenêtre ouvre « Général » ; sous « Cadres d'unité » (texte normal), en retrait et plus petits :
   Général (blanc, point turquoise), Cible, Ressources (gris) ; les autres rubriques glissent dessous.
2. Titre « Général », sous-titre « Cadres d'unité · réglages communs à tous les cadres » ; texture, fond, chiffres,
   dégâts récents, aperçu et liste des textures ; tout tient dans la fenêtre.
3. « Cible » : seuil, aperçu en miroir avec le trait du seuil. « Ressources » : place de la ressource, sa texture,
   place des points (« C à gauche » grisé sans la languette), montrer les points, mana du druide ; aperçu.
4. Clic sur « Cadres d'unité » : ouvre la dernière sous-rubrique ouverte ; Éléments ou Réglages (icônes du bas) :
   les sous-rubriques se replient. Fermer puis rouvrir : la dernière sous-rubrique revient.
5. Couper l'élément « Cadres d'unité » : la rubrique et ses sous-rubriques disparaissent, « Éléments » s'ouvre.

## Soins prévisionnels (0.7.1)

1. « Général » : ligne « Soins prévisionnels » (activée), sous « Fond des barres ».
2. Blessé, un soigneur te lance un soin (ou toi sur ta cible) : pendant l'incantation, partie vert pâle au bout de
   ta vie, qui disparaît quand le soin arrive ; en combat aussi ; sur la cible : du côté où sa vie se vide.
3. Presque toute ta vie et un gros soin en route : le vert s'arrête au bout de la barre, sans dépasser.
4. Coupé : plus de vert.
