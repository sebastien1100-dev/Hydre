# HydreUI : tests en jeu

## Noyau

1. Au lancement du jeu, HydreUI est dans la liste des addons ; aucune erreur à la connexion.
2. `/hui liste` : « aucun élément retouché pour l'instant. »
3. `/hui version` : « version 0.2.0 ».
4. `/hui aide` : la liste des commandes ; `/hui on xyz` : « élément inconnu ».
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

## Sous-rubrique Joueur (0.8.0, docs/maquette-ui-cadres-sous-pages.png)

1. Menu : Général, Joueur, Cible, Ressources ; « Joueur » : section Joueur (5 lignes), section Familier (2 lignes),
   aperçu de ton cadre.
2. Largeur 400 puis 180 : ton cadre et l'aperçu s'allongent puis raccourcissent (l'aperçu rapetisse pour tenir dans
   sa case) ; nom, chiffres, ressource, points, seuil restent à leur place.
3. Hauteur de la vie 20 puis 6 : la barre de vie grossit puis s'affine ; ressource incrustée encore visible à 6.
4. Icône « portrait » : ton visage du jeu ; « aucune » : plus d'icône, les barres prennent sa place ; « classe ».
5. Repos et combat coupé : plus de « repos » à l'auberge, plus de point rouge en combat.
6. Montrer coupé : ton cadre disparaît, celui du jeu revient ; rallumé : l'inverse. Pareil pour le familier
   (démoniste, chasseur) ; largeur du familier 250 puis 100.
7. En combat : changer la largeur » rien sur ton cadre (l'aperçu change) ; à la fin du combat, il prend la taille.
8. /reload : tout est gardé.

## Couleur de la vie (0.8.1)

1. « Général » » Couleur de la vie : « sombre » : toutes les barres de vie (toi, cible, sa cible, familier) en gris
   foncé ; noms toujours en couleur de classe ou d'humeur ; liste des textures en gris foncé.
2. « Hydre » : barres de vie turquoise ; « classe » : comme avant (classe d'un joueur, humeur d'un monstre).
3. Sous 25 % de vie : rouge adouci dans les trois cas, en combat aussi.

## Tailles des textes (0.8.2)

1. « Général » » Textes : Nom, Infos, Chiffres ; chacun change seulement son texte (cadres et aperçu).
2. Nom à 20 : le haut des cadres s'agrandit, le nom ne chevauche rien ; petits cadres (sa cible, familier) : 18.
3. Chiffres à 16 : le nom se raccourcit (« ... ») plus tôt pour ne pas passer sous les chiffres.
4. En combat : attend la fin du combat (cadres) ; /reload : gardé.

## Hauteur de vie et épées du combat (0.8.3)

1. « Joueur » » Hauteur de la vie : jusqu'à 50 ; ton cadre et l'aperçu grandissent, rien ne se chevauche.
2. En combat : épées croisées rouges sur la gauche de ta barre de vie, lisibles aussi à 6 et à 50 ; hors combat : rien.
3. À l'auberge : « repos » après « niveau · classe », en combat aussi. Repos et combat coupé : ni l'un ni l'autre.

## Sous-rubrique Textes (0.8.4)

1. Menu : Général, Textes, Joueur, Cible, Ressources ; Textes : Nom (place, taille), Infos (place, taille), Chiffres
   de la vie (place, taille) ; Général n'a plus les tailles.
2. Nom « dans la barre » : nom en blanc ombré dans ta barre de vie, à gauche (après les épées en combat) ; sur la
   cible, à droite ; infos et « repos » le suivent. « dessous » : sous les barres (et sous les points en rangée).
3. Chiffres « dans la barre » : à droite de ta barre (à gauche sur la cible), lisibles aussi sur la partie vide ;
   « dessous » : sous les barres.
4. Nom et chiffres tous deux dans la barre ou dessous : la place au-dessus disparaît, le cadre se resserre.
5. Infos « cachées » : plus de « niveau · classe » ; « repos » reste après le nom.
6. Petits cadres (sa cible, familier) : le nom suit la place choisie.
7. (0.8.5) « dessous » : textes juste sous les barres, collés (ressource en languette : sous la languette).
8. (0.8.5) Nom long, chiffres en « pourcentage » : le nom n'est plus coupé tôt ; hors de l'auberge, pas de place
   gardée pour « repos » (entrer ou sortir de l'auberge remet le nom à jour).
9. (0.8.6) Chiffres « au centre » : au milieu de la barre de vie, une seule ligne (valeurs, pourcentage ou les deux),
   en rouge adouci sous 25 % ; nom « dans la barre » en même temps : il se raccourcit avant le centre.
10. (0.8.6) Portrait : centré sur la barre de vie, quelles que soient la hauteur de la barre et la place des textes.
11. (0.8.7) En haut de Textes : Cadre (Joueur, Cible, Sa cible, Familier) ; chaque choix montre ses propres
    réglages et son aperçu ; un changement ne touche que ce cadre. Sa cible et Familier : Nom seulement.
12. (0.8.7) Après la mise à jour : tes réglages de textes d'avant sont repris sur chaque cadre.
13. (0.8.7) Chiffres « au centre » sur ton cadre : plus d'erreur Lua.
14. (0.8.8) Chiffres « dans la barre », en pourcentage, barre haute (40) : « 100 % » centré en hauteur ; pareil
    « au centre », « Mort », et en valeurs.
15. (0.8.9) Infos : « Mage lvl. 8 » sur ton cadre ; cible monstre : « Bête lvl. 33 », élite : « Élite lvl. 35 ».
16. (0.8.9) Infos, Place : au-dessus, dans la barre, dessous, cachées. Même place que le nom : juste après lui ;
    autre place : au bord côté nom (à droite sur la cible) ; « repos » juste après les infos. Réglages d'avant
    « après le nom » : les infos restent après le nom.
17. (0.8.10) Joueur, hauteur 11 à 34 : portrait à sa taille d'avant ; 35 à 50 : il grandit avec la barre, reste
    centré dessus, la barre se décale d'autant (cadre et aperçu).
18. (0.8.11) Textes » Police : chaque police change nom, infos, « repos » et chiffres du cadre choisi seulement ;
    accents français lisibles (« Élite ») avec chacune ; polices du jeu bien trouvées (pas de texte vide).
19. (0.8.12) Textes lisibles sur un sol clair (neige) comme sombre : ombre sur tous ; dans la barre (« 100 % » sur
    barre pleine et claire) : contour sombre ; infos claires.

## Sous-rubrique Cible (0.9.0)

1. Cible : Montrer, Largeur, Hauteur de la vie, Icône, Seuil, Élite rare boss, En miroir ; l'aperçu suit chacun.
2. Montrer coupé : le cadre de cible du jeu revient (points de combo du jeu aussi) ; rallumé : le nôtre. En combat :
   attend la fin du combat.
3. Largeur 180 à 400, hauteur 6 à 50 : ton cadre de cible suit, portrait centré et qui grandit avec la barre.
4. Icône auto : joueur » icône de classe, monstre » portrait ; portrait : toujours ; aucune : barres collées à gauche.
5. Élite rare boss coupé, sur une élite : « Humanoïde lvl. 35 » au lieu de « Élite lvl. 35 ».
6. En miroir coupé : icône à gauche, vie qui se vide vers la gauche, nom à gauche, chiffres à droite (cadre, aperçu
   de Cible et de Textes) ; rallumé : comme avant.
7. (0.9.1) Seuil à 20 % : trait blanc bien visible dans un liseré sombre, sur la vie pleine (couleur claire) comme
   sur la partie vide ; seuil à 0 : plus de trait du tout.
8. (0.9.2) Cible » Réglages du joueur » Copier : largeur, hauteur, icône (classe » auto) et textes (places, tailles,
   police) de ton cadre passent sur la cible ; réglages de Cible et Textes (Cible) à jour ; le reste inchangé.
9. (0.9.3, après redémarrage du jeu) Cible élite : étoile d'or dans une pastille au coin haut du portrait (côté
   extérieur) ; rare : losange d'argent ; rare élite : étoile d'argent ; boss : couronne d'or ; monstre normal,
   joueur : rien. Survol : le mot ; clic sur la pastille : cible et menu comme le reste du cadre.
10. (0.9.3) Ligne d'infos : « Humanoïde lvl. 35 » (plus le mot du rang). Élite rare boss coupé ou icône « aucune » :
    pas de pastille. Aperçu de Cible : pastille d'exemple (élite) ; en miroir coupé, elle passe à gauche.

## Sous-rubrique Cible de la cible (0.9.4)

1. Menu : Général, Textes, Joueur, Cible, Cible de la cible, Ressources. Cadre : sans portrait, nom et « Mage lvl. 8 »
   (monstre : « Bête lvl. 33 »), vie et fine ressource.
2. Place : sous la cible (collée dessous, suit la cible), à côté (à droite de la cible), libre (Maj + glisser ;
   collée : Maj + glisser sans effet). Cible du jeu (Cible » Montrer coupé) : place libre.
3. Largeur 100 à 250 ; Ressource coupée : plus de fine barre, cadre plus court.
4. C'est toi : un monstre te cible » sa cible de la cible porte ton nom en turquoise ; coupé : couleur de classe.
5. Montrer coupé : notre cadre disparaît (avec la cible du jeu montrée, sa petite cible de la cible revient).
6. Textes » Sa cible : Nom et Infos réglables, pas de Chiffres ; Familier : Nom seulement.
7. (0.9.5) Sous la cible : alignée sur le bout droit de la barre de vie de ta cible (en miroir : pas sur le portrait). Hauteur de la vie 4 à 30 : le
   petit cadre suit, toujours collé sous la cible.
8. (0.9.5) Vie : rien » pas de chiffres ; % » « 85 % » ; montant » « 2 480 / 2 900 » ; Textes » Sa cible montre
   alors Chiffres de la vie (place, taille), le nom se raccourcit s'il le faut.
9. (0.9.5) Aperçus de Cible de la cible et de Textes » Sa cible : pas de trait du seuil (seulement sur la cible).

## Sous-rubrique Focalisation (0.9.6)

1. /focus sur un monstre : notre petit cadre (nom, « Bête lvl. 33 », vie, ressource), sans portrait ; le cadre de
   focalisation du jeu caché ; /clearfocus : il disparaît. En combat : vie et ressource suivent.
2. Maj + glisser : il se déplace, place gardée après /reload.
3. Montrer coupé : celui du jeu revient ; Largeur, Hauteur, Vie (rien, %, montant), Ressource : le cadre et l'aperçu
   suivent.
4. Textes » Focus : nom, infos (et chiffres si Vie en montre) réglables.
5. Élément coupé : le cadre de focalisation du jeu revient.

## Menu en tiroir (0.9.7)

1. « Cadres d'unité » avec « + » à droite ; clic : sous-rubriques montrées, « – », la dernière ouverte s'affiche.
2. Clic de nouveau : sous-rubriques cachées, « + », la rubrique affichée ne change pas ; rouvert : elles reviennent.
3. Depuis Réglages ou un autre élément : clic sur le tiroir fermé » il s'ouvre sur la dernière sous-rubrique.

## Sous-rubrique Barre d'incantation (0.9.8)

1. Un sort à incantation : notre barre au centre de l'écran (icône, nom, « 1,4 s » qui descend, couleur de ta classe,
   bout rouge sombre = latence) ; celle du jeu invisible. Fin du sort : la barre disparaît.
2. Bouger pendant l'incantation : « Interrompu » en rouge adouci un instant, puis plus rien.
3. Canalisation (Évocation, Drain de vie...) : la barre se vide de droite à gauche.
4. Cible ou focalisation qui lance un sort : barre sous son cadre, alignée sur la vie ; or (interruptible) ou gris
   « non interruptible » ; en combat aussi (temps caché si le jeu le garde secret).
5. Place de la tienne : sous ton cadre ; largeur 150 à 400 ; Latence coupée : plus de bout rouge.
6. Les tiennes coupé : la barre du jeu revient ; Cible et focalisation coupé : plus de barre sous leurs cadres.
7. Aperçu : quatre états figés (toi, or, gris, interrompu), latence suivant le réglage.
8. Élément coupé : la barre du jeu revient.
9. (0.9.9) En haut : Barre (Toi, Cible, Focus) ; chacune : Montrer, Hauteur (4 à 20), Icône du sort ; Toi en plus :
   place, largeur, latence. Un changement ne touche que la barre choisie (en jeu et dans l'aperçu).
10. (0.9.9) Sans icône : la barre commence au bord (cible, focus : alignée sur leur vie) ; hauteur 20 : icône plus
    grande, texte toujours au-dessus.

## Ressource détachée (0.9.10)

1. Ressources » Détacher : ta ressource (et mana du druide, points de combo) quitte ton cadre pour une barre à part
   sous le centre de l'écran ; ton cadre ne garde que la vie. Aperçu : la barre sous le cadre.
2. Maj + glisser : elle se déplace, place gardée après /reload. Largeur 80 à 400, hauteur 2 à 20 : elle suit (points
   un peu plus fins que la ressource).
3. Voleur (ou druide en félin) : 5 points sous la barre détachée, remplis comme avant ; mana du druide en forme dessous.
4. Détacher coupé : tout revient dans ton cadre, à la place choisie (collée, incrustée, languette).
5. Joueur » Montrer coupé ou élément coupé : la barre détachée disparaît aussi.
6. (0.9.11) Mana : bleu roi, bien visible sous la vie d'un chaman, d'un mage et d'un voleur.

## Contour et ombre (0.9.12, après redémarrage du jeu)

1. Tous les cadres (toi, cible, sa cible, familier, focalisation) : trait noir d'1 px autour des barres, ombre douce
   dessous ; portrait : liseré noir arrondi autour de son liseré de couleur, ombre dessous.
2. Barres d'incantation (barre et icône) et barre détachée : même contour, même ombre.
3. Ombre régulière sur toute la longueur d'une barre de 400 px (pas plus forte au milieu) ; sur fond clair (neige) les
   cadres se détachent nettement.

## Vie basse en rouge (0.9.13)

1. Général : « Vie basse en rouge » allumé ; une cible sous 25 % : barre et chiffre en rouge adouci (en combat aussi).
2. Coupé : sous 25 %, la barre garde sa couleur (classe, sombre ou Hydre) et le chiffre reste clair.

## Mode édition (0.10.0, docs/maquette-ui-mode-edition.png)

1. Fenêtre ouverte : quatre flèches turquoise avant recharger et fermer ; survol : infobulle ; en combat : grisées.
2. Clic (ou `/hui edit`) : la fenêtre se cache, l'écran s'assombrit, grille et axes, barre « hydre » en haut
   (Grille · 16, Aimant, Tout remettre, Terminer).
3. Cases turquoise à leur nom au-dessus : Joueur, Cible, Familier, Focalisation ; sans cible (familier,
   focalisation) : aperçu pâle à la taille du cadre. Cible de la cible : pas de case en place « sous la cible » ;
   en place « libre » : sa case.
4. Ressource détachée (Ressources » détacher) : sa case ; attachée : pas de case. Ta barre d'incantation au centre :
   sa case avec un sort figé ; sous ton cadre : pas de case.
5. Glisser Joueur : il suit, s'accroche à la grille, au centre et aux autres cases (trait turquoise). Terminer : il
   reste à sa place ; /reload : toujours là. Maj + glisser hors du mode édition : marche encore.
6. Clic sur une case : coins blancs, petites flèches, cou de l'hydre jusqu'à elle, panneau (X, Y, « Barre de vie »
   L et H). Taper 300 dans L, Entrée : la barre s'élargit. Glisser un coin : largeur et hauteur changent, le coin
   opposé ne bouge pas. Familier : L seulement.
   Repère : Joueur à gauche, taper X = -500, Y = 0 : son bord droit à 500 du milieu, son haut sur l'axe ; Cible à
   droite, X = 500, Y = 0 : en face, alignée. Ta barre d'incantation, X = 0 : centrée. Élargir le Joueur : il
   grandit vers la gauche, son bord droit ne bouge pas.
7. Flèches du clavier : 1 pixel ; Maj : 10. « Remettre à sa place » : place d'origine. « Ses réglages » : la
   fenêtre s'ouvre sur sa sous-rubrique.
8. Tout remettre » Oui : chaque cadre à sa place d'origine. Échap ou Terminer : sortie, la fenêtre revient.
9. Entrer en combat dans le mode édition : il se ferme, sans erreur. `/hui edit` en combat : « attend la fin du
   combat ».

## Barre d'incantation de la cible sous la cible (0.10.1)

1. Cible de la cible « sous la cible » : un monstre ciblé lance un sort : sa barre juste sous la cible, la cible de
   la cible dessous, rien ne se chevauche ; sans sort : la place reste vide.
2. Barre d'incantation » Cible : hauteur 16, icône coupée : la cible de la cible suit ; barre coupée : elle remonte
   sous la cible.

## Ressource : coût du sort et texte (0.11.0, docs/maquette-ui-ressource-texte.png)

1. Ton cadre : « 820 » au bout de ta ressource ; la cible aussi (à gauche de sa barre, en miroir).
2. Lancer un sort qui coûte du mana (Vague de soins) : la fin de la partie remplie passe en gris pendant le sort ; le
   sort fini : le gris part, la barre a baissé d'autant. Sort interrompu : le gris part, rien n'est dépensé. Sort
   instantané ou canalisé : pas de gris. Barre détachée : pareil.
3. Ressources » « Coût en gris » coupé : plus de gris.
4. Textes » Toi : Chiffres « 820 / 1 000 », puis « 82 % » ; Place « dans la barre », « dessous » ; Taille 14 : le
   texte suit, sur ton cadre et l'aperçu. Cible de la cible : caché au départ, à montrer.
5. En combat : le texte bouge avec la ressource, sans erreur ; « 82 % » en combat : dis-moi s'il reste en % ou
   passe en valeur (le jeu donne-t-il le pourcentage ?).

## Icônes de groupe (0.12.0, après redémarrage du jeu, docs/maquette-ui-icones-groupe.png)

- [ ] Général : l'aperçu montre un drapeau d'or (coin haut côté barre), un rôle soigneur (coin bas extérieur) et
      une étoile au-dessus du portrait ; « Icônes de groupe » coupé : tout disparaît.
- [ ] En groupe, chef : le drapeau sur ton cadre ; le chef passe à un autre : il quitte ton cadre, va sur le sien
      quand tu le cibles.
- [ ] Rôles posés (recherche de groupe) : la bonne icône sur ton cadre et sur la cible.
- [ ] JcJ activé (/pvp) : le blason rouge apparaît sur ton cadre ; un joueur JcJ ciblé : sur la cible.
- [ ] /pvp de nouveau : le blason s'estompe, infobulle « se coupe dans 5 min » ; il disparaît au bout du minuteur.
- [ ] Marque de raid posée sur toi, sur la cible : la bonne icône au-dessus du portrait, change et disparaît avec
      elle (infobulle « Marque de raid »).
- [ ] Boss marqué (0.12.1) : la marque au-dessus du portrait, un espace net avec la couronne.
- [ ] Survol de chaque icône : son infobulle ; le clic sur l'icône cible toujours le cadre.
- [ ] Cible de la cible et familier : aucune icône de groupe.

## Menace (0.13.0, docs/maquette-ui-menace.png)

- [ ] Général : l'aperçu montre ton portrait cerclé d'or ; l'aperçu de la cible, « 87 % » en or sous son portrait.
- [ ] Seul (« Seulement en groupe » activé) : rien, même en combat.
- [ ] « Seulement en groupe » coupé, seul en combat : portrait rouge, « 100 % » rouge sous la cible.
- [ ] En groupe : un autre tient le monstre : rien ou or quand tu t'approches de sa menace, orange, puis rouge quand
      le monstre te tape ; le pourcentage suit sous la cible.
- [ ] Fin du combat : le portrait reprend sa couleur, le pourcentage disparaît.
- [ ] Survol du pourcentage : « Menace : 87 % · tu vas la prendre » ; le clic cible toujours la cible.
- [ ] Le pourcentage ne touche ni les pastilles du bas du portrait ni la cible de la cible.

## Déconnecté, mort, fantôme (0.14.0, après redémarrage du jeu, docs/maquette-ui-etats.png)

- [ ] Un joueur du groupe ciblé se déconnecte : portrait gris presque effacé, prise barrée au milieu, barre vide,
      « hors ligne » à la place des chiffres, nom gris ; il se reconnecte : tout revient.
- [ ] Un joueur mort ciblé : crâne au milieu du portrait, « mort » ; en fantôme : le fantôme, « fantôme ».
- [ ] Toi mort puis fantôme : la même chose sur ton cadre ; à la résurrection, tout revient.
- [ ] La même chose en focalisation et en cible de la cible.
- [ ] Survol de l'icône : « Déconnecté », « Mort », « Fantôme » ; le clic cible toujours le cadre.

## Buffs et débuffs (0.15.0, après redémarrage du jeu, docs/maquette-ui-effets.png)

- [ ] Éléments : « Buffs et débuffs » activé ; les buffs du jeu en haut à droite disparaissent, les tiens les
      remplacent (coins arrondis, liseré gris, durée dessous) ; l'enchantement d'arme a un liseré violet.
- [ ] Clic droit sur un buff (hors combat) : il s'enlève ; survol : l'infobulle du jeu.
- [ ] Un débuff sur toi : au-dessus de ta barre, à droite du nom, liseré de la couleur de son type.
- [ ] Ta cible : ses débuffs au-dessus de son cadre (à gauche), puis ses buffs plus petits ; en combat, tout suit
      (nouveaux débuffs, fin, charges).
- [ ] Changer de cible : la rangée suit tout de suite ; sans cible : rien.
- [ ] Réglages : tiroir à quatre sous-rubriques (Buffs du joueur, Débuffs du joueur, Buffs de la cible, Débuffs
      de la cible) ; montrer, taille des icônes, par ligne (tes buffs) ; le changement se fait après le combat.
- [ ] Débuffs de la cible coupés : ses buffs prennent leur place.
- [ ] Taille des icônes ou « Par ligne » de tes buffs changés : la rangée garde son bord droit, elle ne glisse plus
      à gauche et à droite (même chose pour tes débuffs sous tes buffs).
- [ ] Débuffs du joueur, Place « Sous tes buffs » : la rangée va sous tes buffs, près de la minicarte ; mode
      édition : case « Tes débuffs », qui se déplace ; « Sur ton cadre » : elle revient au-dessus de ta barre.
- [ ] Durée (chaque sous-rubrique) : « Sur l'icône » puis « Au-dessus » : le texte suit, les rangées ne se
      chevauchent pas ; la taille du texte change.
- [ ] « Montrer sous » à 60 s : un buff de 30 min n'a plus de durée, elle revient à 1 min de la fin.
- [ ] « Clignoter » à 10 s : la durée clignote en rouge dans les 10 dernières secondes, en combat aussi.
- [ ] Mode édition : quatre têtes (Grille, Aimant, Mode test, Tout remettre) ; « Mode test » : tête turquoise, de
      faux effets dans les quatre rangées, durées qui défilent ; recliquer : les vrais reviennent.
- [ ] Mode test : voile sombre, grille, axes et cases des éléments (cadre, nom, coins) effacés, panneau de l'élément fermé ; les
      éléments ne se prennent plus à la souris ; recliquer : tout revient.
- [ ] Mode test sans cible : la cible pleine (Défias pillard, élite, vie au tiers) et sa cible (toi) collée dessous
      (ou à côté), focalisation (Gueule-de-pierre) et familier (Loup gris) pleins, sans icônes de groupe ; ta barre
      d'incantation lance « Soins inférieurs » en boucle (aussi sous ton cadre).
- [ ] Mode test puis « Terminer » (ou un combat) : tout revient, aperçus pâles au prochain mode édition, barre
      d'incantation cachée.
- [ ] Mode édition : « Tes buffs » se déplace ; remettre à sa place : en haut à droite.
- [ ] (0.15.1) Mode édition : cases « Débuffs de la cible » et « Buffs de la cible » ; chacune se déplace seule (avec
      et sans cible) ; déplacer ensuite le cadre de la cible : les deux le suivent ; « Remettre à sa place » :
      au-dessus de sa barre (buffs juste après une ligne de débuffs).
- [ ] (0.15.1) Durée « Sur l'icône » : chiffre lisible (contour épais, icône assombrie) ; « Sous l'icône » : comme
      avant, sans voile.
- [ ] (0.15.1) Te cibler : ses buffs et débuffs (les tiens) n'apparaissent pas ; cibler un autre : ils reviennent, en combat
      aussi.
- [ ] (0.15.1) Buffs de la cible, « Seulement à dissiper » : sur un monstre avec un buff de magie et un autre, seul
      celui de magie reste ; mode test : 3 faux buffs sur 4 (liseré bleu).
- [ ] (0.15.1) Débuffs de la cible : 4 par ligne (mode test aussi), le 5e au-dessus ; « Par ligne » à 6 : 6 par ligne,
      les buffs de la cible se décalent d'autant ; buffs de la cible : 2 par ligne, le 3e au-dessus (mode test aussi).
- [ ] (0.15.1) Cumuls : chiffre au milieu du bord bas de l'icône, la durée dessous ne le chevauche pas (buffs à 3, débuff
      à 5 du mode test) ; buffs de la cible : magie en bleu, les autres en gris (pas de rouge).
- [ ] (0.15.1) Effets de la cible : durée « 25m », « 2h » (sans espace) ; les tiens gardent « 25 m ».
- [ ] Élément coupé : les buffs et débuffs du jeu reviennent.

## Minicarte (0.16.0, après redémarrage du jeu, docs/maquette-ui-minicarte.png)

Avant : couper tout autre addon qui change la minicarte (EllesmereUIMinimap, CœurUI...).

- [ ] Redémarrer le jeu (nouveaux fichiers, nouvelles textures) ; aucune erreur. Éléments : « Minicarte » activé.
- [ ] La carte devient un carré de 200 en haut à droite, liseré fin ; plus de bordure ronde, de boussole, de boutons
      + / -, d'heure ni de calendrier.
- [ ] Nom de la zone dans la carte, en haut, centré, sur un voile sombre, lisible ; coloré (vert amicale, rouge
      hostile, orange contestée, bleu sanctuaire) ; la sous-zone en petit dessous ; il change en marchant.
- [ ] Coordonnées en bas, au milieu (« 42.6 · 65.3 »), sur un voile ; elles bougent en marchant ; en donjon : rien.
- [ ] Molette sur la carte : zoom ; « Zoom à la molette » coupé : plus de zoom.
- [ ] Suivi (loupe) en haut à droite ; clic : le menu de suivi du jeu ; survol : icône blanche.
- [ ] Courrier en haut à gauche, seulement avec du courrier en attente, pastille turquoise ; survol : expéditeurs.
- [ ] File d'attente (œil turquoise) en bas à gauche, seulement en file ; clic : l'état de la file.
- [ ] Tiroir (4 carrés) sous la carte à droite ; clic : grille sous la carte, de sa largeur, avec les boutons des
      addons (Hydre compris) ; chaque bouton marche comme avant (clic, infobulle) ; clic ailleurs : il se ferme ;
      plus aucun bouton d'addon autour de la carte.
- [ ] Réglage « Taille » à 300 : carte de 300, le tiroir s'élargit (plus de boutons par ligne).
- [ ] Mode édition : la carte se déplace et se règle par ses coins (reste carrée) ; nom, coins et tiroir suivent ;
      /reload : rien n'a bougé ; remettre à sa place : en haut à droite.
- [ ] Mode édition : cases « Nom de la zone », « Coordonnées », « Suivi », « Courrier », « File d'attente », « Addons » ;
      chacune se déplace seule ; déplacer ensuite la carte : elles la suivent ; courrier et file sans courrier ni
      file : case pâle « montré seulement... » ; remettre à sa place : sa place d'origine.
- [ ] « Nom de la zone », « Coordonnées », « Boutons des addons » coupés : chacun disparaît.
- [ ] Élément coupé, puis /reload : la minicarte du jeu revient telle quelle.

## Cible de la cible en combat (0.16.1)

- [ ] En combat, cible un monstre qui attaque un joueur (ou toi) : aucune erreur « secret string » ; le cadre de la
      cible de la cible suit (nom, vie) ; elle change : le cadre aussi.

## Suivi des quêtes, étape 1 (0.28.0, après redémarrage du jeu : nouveaux fichiers, docs/maquette-ui-suivi-quetes.png)

Avant : couper tout autre addon qui change le suivi des quêtes (CœurUI, EllesmereUIQuestTracker...).

- [ ] Redémarrer le jeu ; aucune erreur. Éléments : « Suivi des quêtes » activé (il demande un /reload pour être coupé).
- [ ] En haut à droite : « QUÊTES · suivies / journal », fond sombre léger ; plus les quêtes du suivi du jeu.
- [ ] Ta zone en premier, en blanc, « ICI » en turquoise, dépliée ; les autres en gris, repliées ; clic : elles
      s'ouvrent ou se ferment ; changer de zone : la nouvelle est dépliée.
- [ ] Quête à rendre en premier : pastille or « ? », « à rendre » à droite, la ligne de fin en vert avec une coche.
- [ ] Titres « [niveau] » : rouge (bien plus haut), orange, jaune (ton niveau), vert, gris (trop facile) ; élite :
      petite étoile.
- [ ] Objectifs : « 3/8 Gnoll » (l'avancée devant, en couleur : rouge à 0, orange, jaune, vert) ; « personnages
      tués » retiré ; fait : tout en vert avec une coche.
- [ ] Clic sur une quête : la carte s'ouvre sur sa fiche (pas en combat) ; Maj-clic : son lien dans la saisie.
- [ ] Clic droit : menu au style d'HydreUI. « Ne plus suivre » : elle part de la liste. « Partager » (en groupe).
      « Lien dans la discussion ». « Chercher un groupe (LFG) » : « LFG [quête] » prêt dans la saisie, rien
      d'envoyé. « Lien Wowhead » : petite fenêtre, l'adresse sélectionnée, Ctrl+C. « Abandonner » : la
      confirmation du jeu.
- [ ] Le trait de l'en-tête replie tout (« + » déplie) ; beaucoup de quêtes : la liste s'arrête à la hauteur réglée
      et défile à la molette.
- [ ] Entrer dans un donjon : la liste se replie (zones seulement) ; en sortir : elle se déplie. « Replier en combat » :
      pareil en combat.
- [ ] Le suivi du jeu n'apparaît plus du tout (ni ses quêtes, ni « Tous les objectifs »), même après avoir suivi une
      quête, fini un objectif ou un combat ; on peut cliquer à sa place (rien d'invisible ne bloque la souris).
- [ ] Mode édition : « Suivi des quêtes » se déplace (il grandit vers le bas), largeur par le coin ; /reload : rien
      n'a bougé ; « Réglages » ouvre la bonne page. Mode édition du jeu ouvert puis fermé : aucune erreur.
- [ ] Réglages : largeur, hauteur, opacité (0 : plus de fond), tailles, « Ne déplier que ma zone », « à rendre en
      premier », replis.
- [ ] En combat : la liste se met à jour (objectif tué), aucune erreur.
- [ ] Élément coupé, puis /reload : le suivi du jeu revient tel quel.

## Suivi des quêtes, étape 2 (0.29.0)

- [ ] Quête avec un objet à utiliser, suivie : son icône à droite de la quête, titre et objectifs ne passent pas
      dessous ; charges en bas à droite s'il y en a plus d'une.
- [ ] Survol : liseré turquoise et infobulle de l'objet ; clic : l'objet est utilisé ; recharge affichée sur l'icône.
- [ ] En combat : clic sur l'objet, il est utilisé ; aucune erreur (ADDON_ACTION_BLOCKED).
- [ ] La liste défile (molette) : l'objet suit sa quête ; une quête hors de la partie visible : pas d'objet.
- [ ] Zone repliée, tout replié, donjon : plus d'objet ; « Replier en combat » : l'objet disparaît en entrant en combat
      et revient à la fin.
- [ ] Mode édition : la liste déplacée ou élargie, l'objet suit ; réglage « Taille des objets » : l'icône change.
- [ ] Quête rendue ou plus suivie : son objet disparaît.

## Suivi des quêtes, étape 3 (0.30.0)

- [ ] Quête en cours : distance en gris à droite du titre (« 120 m »), à gauche de l'objet s'il y en a ; elle change en
      marchant ; quête à rendre : « à rendre » à la place ; quête sur un autre continent : rien.
- [ ] Clic sur la pastille : anneau blanc, la quête suivie sur la carte (flèche, repère) ; clic sur une autre : l'anneau
      passe dessus ; second clic : plus d'anneau. Survol de la pastille : infobulle.
- [ ] Quête suivie choisie depuis la carte ou le journal du jeu : l'anneau suit.
- [ ] Réglages : « Distance » coupé : plus de distance, le titre reprend la place ; « Quête suivie sur la carte »
      coupé : plus d'anneau, le clic sur la pastille ne fait rien.
- [ ] « Place des objets » : à gauche, l'objet est collé à gauche de la liste, en face de sa quête ; à droite, collé
      à droite ; dans la liste, comme avant. Hors de la liste : le texte prend toute la largeur. Liste déplacée ou
      défilée : l'objet suit.

## Barres du jeu d'XP et de réputation (0.27.1, /reload)

- [ ] Barres d'action allumées, « Cacher les barres du jeu » activé : plus de barre d'XP du jeu en bas, ni au
      démarrage, ni après un /reload, ni après un passage de niveau ; la souris à sa place : aucune infobulle.
- [ ] Échap » Mode édition du jeu, puis le quitter (Échap) : aucune erreur ; la barre ne revient pas.
- [ ] Discussion : icônes plus grandes dans une colonne à droite (en bas : copier juste au-dessus de revenir en bas) ; les
      messages s'arrêtent avant elle ; la saisie garde toute la largeur du fond ; infobulles au survol.

## Discussion, étape 2 : les messages (0.27.0, /reload)

- [ ] Messages de guilde, groupe, raid : « [G] », « [Gr] », « [R] » ; canal général : « [1. Général] [Nom] : ... »
      sans la zone ; « [2. Commerce] » ; murmures inchangés. Réglage « Canaux raccourcis » coupé : les noms longs
      reviennent pour les nouveaux messages.
- [ ] Heure « [21:05] » devant chaque message, à la couleur de son canal (vert en guilde, jaune pour le système...) ;
      après un changement de zone, toujours entre crochets. « [21:05:30] » : les secondes ; « Non » : plus d'heure.
- [ ] Noms des joueurs dans la couleur de leur classe ; réglage coupé : le réglage du jeu revient.
- [ ] Message avec une adresse web (https://... ou www....) : soulignée en bleu clair ; clic : petite fenêtre
      « Lien », l'adresse sélectionnée ; Ctrl+C, coller dans le navigateur ; Échap la ferme.
- [ ] Clic sur un nom (menu), un objet (infobulle), une quête : toujours comme avant.
- [ ] Sans toucher pendant le temps réglé (régler 10 s pour essayer) : les vieux messages s'effacent ; la souris
      arrive sur la discussion : ils reviennent ; on peut cliquer sur un nom tout de suite. Réglage coupé : plus
      d'effacement.
- [ ] En combat, en donjon : messages normaux (canaux raccourcis, heure), aucune erreur.
- [ ] Onglets plus grands, texte entier (JOURNAL DE COMBAT pas coupé), sur une bande du fond de la discussion,
      séparée des messages d'un trait fin ; lisibles même sur un décor clair ; icônes copier et revenir en bas dans
      la bande, à droite. Texte des onglets net, devant le fond.
- [ ] Ouvrir l'onglet Journal de combat (ou un autre) : le fond et la bande restent, les messages dessus.
- [ ] Murmure reçu dans sa propre fenêtre, ou onglet créé par un autre addon : onglet habillé comme les autres
      (petites capitales, sans cadre doré).
- [ ] Élément coupé, puis /reload : noms des canaux, heure et couleurs du jeu revenus comme avant.

## Discussion, étape 1 (0.26.0, après redémarrage du jeu : nouveau fichier, nouvelles icônes, docs/maquette-ui-discussion.png)

Avant : couper tout autre addon qui change la discussion (CœurUI...).

- [ ] Redémarrer le jeu ; aucune erreur. Éléments : « Discussion » activé (il demande un /reload pour être coupé).
- [ ] La discussion en bas à gauche, sur un fond sombre léger au liseré fin ; plus de décor ni de bords du jeu.
- [ ] Plus de boutons du jeu (amis, canaux, menu, flèches, barre de défilement, coin de taille) ; la molette fait
      toujours défiler.
- [ ] Onglets en petites capitales grises (GÉNÉRAL, JOURNAL DE COMBAT...) ; l'ouvert en blanc, souligné de
      turquoise ; changer d'onglet : le trait suit. Souris loin de la discussion : les onglets restent nets.
- [ ] Murmure reçu (ou message de guilde dans un onglet à part) pendant qu'on est sur un autre onglet : point
      turquoise sur l'onglet ; l'ouvrir : il disparaît.
- [ ] Entrée : la saisie, juste sous la fenêtre, de sa largeur, devient une case pleine au liseré plus clair ; Échap :
      elle reprend le fond de la discussion. Le canal (« Dire : », « Guilde : ») est écrit dans la même police.
- [ ] Icône « revenir en bas » (au-dessus à droite) : après avoir remonté à la molette, revient aux derniers messages.
- [ ] Icône « copier » : fenêtre avec les derniers messages de l'onglet ouvert, tout sélectionné, la fin visible ;
      Ctrl+C puis coller ailleurs : le texte, sans codes de couleur ; molette pour remonter ; Échap ou la croix la
      ferment ; on ne peut pas modifier le texte.
- [ ] Journal de combat : même fond ; la barre « Mes actions... » sans fond noir.
- [ ] Onglet glissé hors de la discussion (fenêtre détachée) : elle a aussi son fond, sa saisie sous elle.
- [ ] Réglages : opacité 0 : plus de fond ni de liseré ; 100 : plein. Taille du texte : messages et saisie changent.
      Largeur, hauteur : la fenêtre change ; point des nouveaux messages coupé : plus de point.
- [ ] Mode édition : « Discussion » se déplace et se redimensionne par le coin ; /reload : rien n'a bougé ;
      « Réglages » ouvre la bonne page.
- [ ] Clic sur un nom, un objet, un lien de quête dans la discussion : comme avant (menu, infobulle).
- [ ] En combat, en donjon : messages normaux, aucune erreur.
- [ ] Élément coupé, puis /reload : la discussion du jeu revient telle quelle.
- [ ] Éléments, menu de gauche et mode édition : « Nameplates » et « Minimap » à la place de « Plaques de nom » et
      « Minicarte ».

## Sacs, étape 2 : la banque (0.25.0, /reload)

- [ ] Parler au banquier : « Banque » s'ouvre en haut à gauche, à sa place (les sacs s'ouvrent aussi) ; glisser sa
      barre de titre : elle bouge, /reload : elle est restée ; mode édition : « Banque » se place. Réglage « Collée
      aux sacs » : à gauche des sacs, elle les suit et ne se déplace plus seule ; plus rien de la banque
      du jeu à l'écran, aucune zone invisible qui capte la souris.
- [ ] Mêmes sections que les sacs (ou en vrac : bouton grille de la banque, sans changer les sacs) ; cases au même
      style ; la page principale et les onglets achetés.
- [ ] Clic droit sur un objet des sacs : il va dans la banque ; clic droit dans la banque : il revient. Glisser entre
      les deux fenêtres ; infobulle au survol.
- [ ] Recherche : « potion » dans l'une : les deux filtrent, le champ de l'autre suit ; Échap : tout revient.
- [ ] Bouton « Trier la banque » : la banque se range ; en combat : message.
- [ ] Bas : emplacements de la banque ; cadenas sur ceux à acheter ; survol du premier : « Acheter un emplacement ·
      prix » ; clic : le jeu demande confirmation, il se débloque ; tiroir de la banque : cache ou montre (sans
      toucher aux sacs).
- [ ] Croix de la banque ou Échap : on quitte le banquier, les sacs restent ouverts ; s'éloigner : la banque se ferme.
- [ ] Menu : « Sacs et banque », sous-rubriques « Sacs » et « Banque » ; changer les cases par rangée ou la taille
      dans l'une ne change que sa fenêtre ; pareil pour les autres réglages. Banque » « Banque d'HydreUI » coupé,
      /reload : banque du jeu.

## Plaques : PNJ amis au démarrage (0.24.2, redémarrer le jeu)

- [ ] « PNJ amis » allumé, redémarrer le jeu : les PNJ amis (maître des écuries...) ont leur plaque tout de suite,
      sans toucher au réglage ; /reload : pareil. Réglage coupé : le nom du jeu revient.

## Sacs : trier, or du compte (0.24.1, après redémarrage du jeu : nouvelle texture)

- [ ] Barre de titre : icône « Trier » (infobulle) ; clic : les sacs se rangent (tri du jeu) ; en combat : message,
      rien ne bouge.
- [ ] Survol de l'argent : « Or du compte » et le total, puis chaque perso (nom complet, couleur de classe), du plus
      riche au moins riche. Se connecter sur un autre perso : il s'ajoute ; dépenser de l'or : le montant suit.

## Sacs, étape 1 (0.24.0, après redémarrage du jeu, docs/maquette-ui-sacs.png)

Avant : couper tout autre addon qui remplace les sacs (CœurUI, EllesmereUI...).

- [ ] Redémarrer le jeu (nouveaux fichiers) ; aucune erreur. Éléments : « Sacs » (coupé) ; l'allumer, /reload.
- [ ] B : la fenêtre « Sacs » s'ouvre, plus aucun sac du jeu ; B de nouveau ou Échap ou la croix : elle se ferme.
      Clic sur le sac à dos (barre du jeu) : pareil. Chez un marchand : elle s'ouvre seule, se ferme avec lui.
- [ ] Par catégories : sections avec leur nombre, seules celles qui ont des objets ; meilleure qualité d'abord.
      Bouton grille : tout en vrac dans l'ordre des sacs ; de nouveau : catégories (l'infobulle dit ce que fera le clic).
- [ ] Carquois ou sac d'herbes : à part en bas, son nom et « x libres sur y ».
- [ ] Cases carrées : liseré vert / bleu / violet, gris sinon ; niveau d'objet sur l'équipement ; nombre en bas à
      droite ; camelote éteinte ; objet de quête au liseré jaune, « ! » s'il commence une quête.
- [ ] Ramasser un objet : pastille turquoise ; survol : elle part.
- [ ] Clic droit : utiliser (potion, parchemin, nourriture), équiper ; chez un marchand : vendre ; glisser une case sur
      une autre ; Maj-clic : lien ; infobulle. **En combat** : potion utilisée, aucune erreur (BugSack vide).
- [ ] Recharge (pierre de foyer, potion) : le temps tourne sur la case.
- [ ] Recherche : taper « potion » : le reste s'assombrit ; Échap dans le champ : tout revient ; fermer : remise à zéro.
- [ ] Bas : 4 sacs équipés (survol : infobulle ; cliquer : le prendre ; poser un sac dessus), places libres, argent
      avec les pièces ; tiroir de la barre de titre : les sacs du bas disparaissent ou reviennent.
- [ ] Réglages » Sacs : par catégories, sacs spéciaux à part, cases par rangée, taille, niveau, liseré, nouveaux,
      quête : appliqués tout de suite (sacs ouverts).
- [ ] Glisser la barre de titre (« Sacs ») : la fenêtre suit ; lâchée, elle reste là, même après /reload ; les
      boutons de la barre ne déplacent rien. Mode édition : « Sacs » se place aussi. Banque (banquier) : encore celle du jeu, ses sacs aussi.

## Plaques de nom, étape 3 (0.23.0, /reload, docs/maquette-ui-plaques-3.png)

- [ ] /hui plaques : noter les CVars (nameplateMotion, nameplateMaxDistance, nameplateShowAll...) ; Réglages »
      Plaques de nom » Général : seules celles qui existent sont montrées, avec la valeur du jeu.
- [ ] Voleur (ou druide en félin) : 5 points sous la plaque de la cible ennemie, pleins orange, vides visibles ;
      une incantation passe dessous ; changer de cible : les points suivent ; autre classe : aucun point.
- [ ] Avec une cible : les autres plaques ennemies à 50 % ; sans cible : toutes pleines ; amies jamais estompées.
      Opacité changée : tout de suite ; « Estomper » coupé : toutes pleines.
- [ ] Rôle « Tank » : couleurs de menace inversées ; « Soins ou dégâts » : normales.
- [ ] Empilées / superposées, distance, toujours montrer : appliqués tout de suite ; couper l'élément puis /reload :
      réglages du jeu d'avant rendus.
- [ ] Amis » « PNJ amis » : un PNJ (maître des écuries...) a sa plaque, nom vert, même après un /reload ; coupé :
      nom du jeu de nouveau. « <Maître des écuries> » sous le nom (gris) ; garde, sans fonction : rien dessous.

## Plaques de nom, étape 2 : amis (0.22.0, /reload)

Avant : montrer les plaques amies (touche du jeu, Maj + V par défaut, ou réglages du jeu).

- [ ] /reload ; aucune erreur. En ville : PNJ avec le nom seul en vert adouci ; joueurs avec le nom seul en couleur
      de leur classe (en entier, deux parties) ; plus rien du dessin du jeu.
- [ ] Allié blessé : barre très fine sous son nom ; soigné à fond : elle disparaît. En combat aussi (groupe).
- [ ] Marque de raid sur un allié : à droite de son nom. Clic sur une plaque amie : cible l'allié.
- [ ] Ta propre plaque (si elle est montrée) : celle du jeu. En donjon : plaques amies du jeu, aucune erreur.
- [ ] Un PNJ qui devient hostile (ou l'inverse) : sa plaque change de style.
- [ ] Réglages » Plaques de nom » Amis : « Habiller » coupé » plaques amies du jeu tout de suite ; barre si blessé,
      taille du nom, largeur, hauteur : appliqués tout de suite.
- [ ] « Familiers » coupé (Amis) : plus de plaque sur ton familier ni sur ceux des alliés, plaques des joueurs
      intactes ; rallumé : elles reviennent. Pareil côté Ennemis (familier d'un joueur adverse, totem).
      Couper l'élément : réglage des familiers du jeu rendu.

## Plaques de nom, étape 1 : ennemis (0.21.0, après redémarrage du jeu, docs/maquette-ui-plaques.png)

Avant : couper tout autre addon qui change les plaques de nom (CœurUI, EllesmereUI...).

- [ ] Redémarrer le jeu ; aucune erreur. Éléments : « Plaques de nom » activé, puis /reload.
- [ ] Près de monstres hostiles : barre fine dans une case sombre au liseré gris, nom au-dessus, niveau en gris
      devant, « 84 % » à droite ; plus rien du dessin du jeu dessous. Clic sur une plaque : cible le monstre.
- [ ] Monstre neutre : barre or ; pris par un autre joueur : grise ; élite : étoile d'or devant le niveau (rare :
      losange, rare élite : étoile d'argent, boss : couronne).
- [ ] Cibler un monstre : sa plaque grandit ; en cibler un autre : la première redevient normale.
- [ ] Marque de raid sur un ennemi : à droite de la plaque, après le pourcentage ; l'enlever : elle part.
- [ ] Quête « tuer 8 ... » en cours : ces monstres en lavande, « 0/8 » à gauche, puis « 1/8 » ; quête finie : plus
      rien. En combat, l'avancement garde la dernière valeur lue.
- [ ] Ennemi qui incante : barre or sous la vie, nom du sort à gauche, temps à droite ; canalisation : elle se vide ;
      sort qu'on ne peut pas interrompre : grise, « non interruptible » ; interrompu : rouge un instant.
- [ ] Poser un affaiblissement : carré au-dessus du nom (à gauche), liseré de la couleur de son type, durée au
      milieu de l'icône ; il part à la fin. En combat aussi. « Taille » à 32 : carrés de 32.
- [ ] En groupe (ou avec un familier qui tient la menace) : liseré or, orange, puis rouge quand le monstre te tape.
- [ ] Joueur adverse (JcJ) : barre de la couleur de sa classe, nom en entier (deux parties).
- [ ] Plaques amies, ta propre plaque : celles du jeu, inchangées.
- [ ] Réglages » Plaques de nom » Ennemis : chaque réglage s'applique tout de suite (largeur, hauteur, taille de la
      cible, du nom ; affaiblissements, niveau et %, incantation, menace, quêtes et leur couleur).
- [ ] En combat avec plusieurs ennemis : aucune erreur.
- [ ] Couper « Plaques de nom » puis /reload : plaques du jeu revenues telles quelles.

## Infobulles (0.20.0, après redémarrage du jeu, docs/maquette-ui-infobulles.png)

Avant : couper tout autre addon qui change les infobulles (CœurUI, EllesmereUI...).

- [ ] Redémarrer le jeu ; aucune erreur. Éléments : « Infobulles » activé, puis /reload.
- [ ] Survol d'un sort, d'un objet (sacs), d'un bouton de la minicarte : fond sombre d'HydreUI, liseré gris fin,
      angles nets ; couleurs du jeu gardées (qualité de l'objet, lignes vertes et jaunes).
- [ ] Survol d'un joueur : nom en couleur de classe, guilde entre < >, « Niveau 60 · Humain · Paladin », sa cible ;
      aucune barre de vie sous l'infobulle. Marque de raid posée sur lui : icône après le nom.
- [ ] Survol d'un monstre : nom rouge (hostile), or (neutre) ou vert (amical) ; « Niveau 58 · Élite · Élémentaire » ;
      « cible : toi » en blanc quand il te vise.
- [ ] Survol du monde ou d'un cadre d'unité : l'infobulle s'ouvre en bas à droite ; survol d'un bouton d'action :
      à côté du bouton.
- [ ] Mode édition : « Infobulle » se déplace ; ensuite, l'infobulle s'ouvre à la nouvelle place (et grandit vers
      le milieu de l'écran).
- [ ] Réglages : « Identifiants » activé » « n° sort 19943 » ou « n° objet 19019 » en bas ; « Taille du texte » à
      130 % : texte plus grand ; « Unités enrichies » coupé : lignes du jeu telles quelles.
- [ ] Clic droit sur ton cadre, menu déroulant des réglages du jeu : fond d'HydreUI, coches blanches, ligne
      survolée plus claire ; sous-menus aussi.
- [ ] En combat : survol de monstres et de joueurs, aucune erreur.
- [ ] (0.20.2) Survol d'un joueur : sa classe écrite une seule fois.
- [ ] (0.20.1) Survol du cadre du joueur, de la cible, de sa cible, de la focalisation : infobulle de l'unité.
- [ ] Couper « Infobulles » puis /reload : infobulles et menus du jeu revenus tels quels.

## Barres d'action, étape 3 : réputation (0.19.0, /reload)

- [ ] /reload ; aucune erreur. Les barres d'XP et de réputation du jeu ont disparu (la barre d'XP d'Hydre reste).
- [ ] Suivre une faction (fenêtre de réputation du jeu, « Afficher comme barre d'expérience ») : barre fine verte
      sous la barre 1, « Faction 35 % » à droite ; ne plus la suivre : la barre disparaît.
- [ ] Gagner de la réputation (quête, monstre) : la barre avance, aussi en combat.
- [ ] Survol : nom de la faction, rang, points dans le rang, rang suivant.
- [ ] Éléments » Barres d'action » « Réputation » : montrer, largeur, épaisseur, texte : la barre suit tout de suite.
- [ ] Couper « Cacher les barres du jeu » puis /reload : les barres du jeu reviennent ; la rallumer : cachées aussitôt.
- [ ] Mode édition : « Réputation » se déplace et se redimensionne (largeur et épaisseur) ; mode test : « Hurlevent ».

## Barres d'action, étape 2 : familier, postures, boutons spéciaux (0.18.0, /reload)

- [ ] /reload ; aucune erreur. Les barres du familier et des postures du jeu ont disparu.
- [ ] Perso à familier (chasseur, démoniste) : barre du familier au-dessus de la barre 2 à gauche, boutons carrés ;
      elle disparaît quand le familier est renvoyé, revient quand il est appelé (aussi en combat).
- [ ] Perso à postures ou formes (guerrier, druide, paladin aura...) : une case par posture, la posture active au
      liseré blanc ; changer de posture déplace le liseré. Perso sans posture : aucune barre.
- [ ] Apprendre une posture (ou une forme) : la barre gagne une case (après le combat s'il y en a un).
- [ ] Éléments » Barres d'action » « Familier et postures » : changer de barre au menu ; par ligne, taille,
      espacement, fond, visibilité (« En combat » : familier seulement en combat), opacité, raccourci.
- [ ] « Boutons spéciaux » : taille de l'action en plus et de « Quitter le véhicule ».
- [ ] Action en plus (quête qui en donne une) : bouton à l'endroit choisi, à la taille choisie, sans le grand cadre
      décoré du jeu ; il marche en combat.
- [ ] Véhicule ou monture à deux : case carrée avec la flèche ; clic = on descend ; la case disparaît ensuite.
- [ ] Mode édition : « Familier », « Postures », « Action en plus », « Quitter le véhicule » se déplacent (case pâle
      quand on ne les voit pas) ; taille des boutons spéciaux par la poignée ; « Réglages » ouvre la bonne page.
- [ ] Couper « Barres d'action » puis /reload : barres du familier et des postures du jeu revenues.

## Barres d'action, étape 1 : barres 1 à 8 (0.17.0, après redémarrage du jeu, docs/maquette-ui-barres-action.png)

Avant : couper tout autre addon qui change les barres d'action (EllesmereUIActionBars, CœurUI...).

- [ ] Redémarrer le jeu ; aucune erreur. Éléments : « Barres d'action » activé, puis /reload.
- [ ] Barres 1 et 2 en bas au milieu, 3 et 4 verticales à droite ; les barres du jeu ont disparu.
- [ ] Boutons carrés (angles nets), liseré gris fin (plus clair au survol, blanc à l'appui) ; raccourci en petit en haut à droite.
- [ ] Recharge : voile sombre et temps au milieu ; en combat aussi.
- [ ] Hors de portée : voile rouge adouci ; pas assez de mana : icône bleue (le jeu).
- [ ] Sort mis en avant par le jeu (proc) : liseré or, sans l'alerte du jeu ; il revient gris quand c'est fini.
- [ ] Touches 1 à = et raccourcis des barres 2 à 8 : chaque bouton se lance.
- [ ] Forme (druide : ours, chat), posture (guerrier), furtivité : la barre 1 change de page ; véhicule : ses actions.
- [ ] Glisser un sort sur une case vide : il y reste ; le retirer.
- [ ] Réglages, « Barre » : choisir la barre 2 ; ses réglages s'affichent. Boutons 6, par ligne 3 : 2 lignes de 3.
      Taille 48, espacement 8 ; fond de barre (activé par défaut, comme le micro-menu d'Hydre) coupé : boutons seuls.
- [ ] Visibilité « En combat » : la barre n'apparaît qu'en combat ; « Au survol » : invisible, pleine au survol ;
      « Jamais » : cachée ; opacité 40 % : pâle, pleine au survol.
- [ ] Raccourci, nom des macros, charges : chacun se cache et revient.
- [ ] Barres 5 à 8 : « Montrer » les fait apparaître (bas de l'écran, empilées).
- [ ] Changer un réglage en combat : appliqué à la sortie du combat, sans erreur.
- [ ] Mode édition : chaque barre montrée a sa case et se déplace ; /reload : rien n'a bougé ; « Réglages » ouvre
      la barre choisie.
- [ ] Élément coupé, puis /reload : les barres du jeu reviennent.

## Discussion, étape 3 : bulles (0.31.0, redémarrer le jeu : deux textures nouvelles)

- [ ] Un joueur (ou toi) dit quelque chose avec /dire : bulle au fond sombre, liseré gris fin, angles nets, pointe
      en V au même liseré ; plus rien du dessin du jeu (bords dorés, pointe du jeu).
- [ ] /crier, un PNJ qui parle, le groupe : pareil ; texte à la couleur du canal.
- [ ] Réglages « Bulles » : taille du texte et opacité du fond changent la bulle suivante ; « Couleur du canal »
      coupé : texte gris clair.
- [ ] « Bulles habillées » coupé : les bulles du jeu reviennent ; rallumé : habillées de nouveau.
- [ ] En donjon : les bulles du jeu, aucune erreur.

## Sacs : trousseau de clés (0.32.0)

- [ ] Perso avec des clés : en bas des sacs, trait puis chevron, « Trousseau de clés » et le nombre de clés à droite,
      ses clés dessous, sans places vides (infobulle, clic droit, glisser comme le jeu).
- [ ] Clic sur l'en-tête : replié (chevron vers la droite, plus de clés, la fenêtre raccourcit) ; second clic :
      déplié ; /reload : l'état est gardé.
- [ ] Trousseau vide : aucune section.
- [ ] Recherche d'une clé : elle reste claire, le reste est estompé.
- [ ] Touche du trousseau du jeu (ou son bouton) : nos sacs s'ouvrent, pas la fenêtre du jeu.
- [ ] Réglage « Trousseau de clés » coupé : plus de section ; la touche ouvre le trousseau du jeu.
- [ ] Perso sans trousseau : aucune section, aucune erreur.

## Minimap : tiroir (0.32.1)

- [ ] Bouton du tiroir survolé : il s'éclaire, aucune infobulle.
- [ ] Tiroir ouvert : collé sous la carte, à gauche de son bouton, à la même hauteur ; de la largeur de la carte
      moins le bouton.
- [ ] Carte agrandie ou réduite (mode édition ou réglage), tiroir ouvert : il suit la largeur.
- [ ] Bouton du tiroir déplacé au mode édition (dans la carte) : le tiroir se colle sous la carte.

## Barres d'action : barre des sacs et micro-menu du jeu (0.33.0)

- [ ] Après le /reload : plus de barre des sacs du jeu (sacs, sac à dos, trousseau) ni de micro-menu du jeu ; on
      clique au travers à leur place.
- [ ] Micro-menu d'Hydre : chaque raccourci (perso, grimoire, talents, quêtes, menu...) ouvre toujours sa fenêtre.
- [ ] Touche B, touche du trousseau : nos sacs s'ouvrent.
- [ ] Page « Boutons spéciaux », « Barre des sacs » sur « Au survol » : invisible ; la souris dessus, elle apparaît
      (aussi en combat) sur un fond sombre à liseré fin, cases carrées à liseré gris (blanc au survol), trousseau et
      flèche gardent leur image ; on clique un sac.
- [ ] « Caché » : de nouveau invisible et on clique au travers ; pareil pour « Micro-menu » (fond sombre derrière
      les boutons du jeu, qui gardent leur image et restent bien visibles devant).
- [ ] Mode édition du jeu ouvert puis fermé : aucune erreur, les deux restent cachés.

## Discussion : historique gardé (0.34.0)

- [ ] Quelques messages (dire, guilde, un murmure), puis /reload : ils reviennent en gris en haut de leur fenêtre,
      liens d'objets et noms toujours cliquables, sous le trait « repris · /reload à HH:MM » ; les nouveaux dessous.
- [ ] Déconnexion puis reconnexion du même perso : « repris · reconnexion à HH:MM ».
- [ ] Un autre perso : pas l'historique du premier (le sien seulement).
- [ ] Deux /reload de suite : les deux traits datés, dans l'ordre.
- [ ] « Murmures compris » coupé, /reload : les murmures ne reviennent pas.
- [ ] « Messages gardés » à 50 : pas plus de 50 lignes reprises par fenêtre.
- [ ] « Garder l'historique » coupé, /reload : rien n'est repris ; rallumé : de nouveau noté.
- [ ] Journal de combat : rien n'y est repris ; aucune erreur en combat.

## Discussion : mots surveillés (0.35.0)

- [ ] Menu : « Discussion » a trois sous-rubriques (Fenêtre, Messages, Mots surveillés) ; chaque page tient dans
      la fenêtre, chaque réglage garde sa valeur.
- [ ] Réglages, « Mots surveillés » : taper « Mortemines, LFG tank », Entrée ; un message en Général qui contient
      « mortemines » : le mot en or, la ligne surlignée d'or avec un liseré à gauche, le son joue une fois.
- [ ] Le surlignage suit la ligne quand on fait défiler, et s'efface avec elle.
- [ ] « Ton nom » : un message de guilde avec ton prénom : surligné ; coupé : plus rien.
- [ ] Ton propre message contenant le mot : jamais surligné ; ton murmure envoyé non plus.
- [ ] « lupinkette » ne déclenche pas « Lupink » (mot entier) ; un lien d'objet [Mortemines] reste un lien intact.
- [ ] Son : chaque choix se fait entendre en le choisissant ; « Aucun » : silence.
- [ ] /reload : la ligne revient en gris (historique), sans surlignage ni or.

## Discussion : spam masqué (0.36.0)

- [ ] « Mots surveillés », colonne de droite : section « Spam masqué » (Masquer les répétitions, Pendant 60 s,
      Canaux publics seulement), tout tient dans la fenêtre.
- [ ] Commerce : une annonce répétée par le même joueur avant 60 s n'apparaît pas ; après 60 s, elle revient.
- [ ] Le même message affiché dans deux fenêtres (Général sur deux onglets) : montré dans les deux la première fois.
- [ ] Un autre joueur qui dit la même chose : montré.
- [ ] « Canaux publics seulement » activé : en /dire, deux fois la même phrase d'un autre joueur : montrée ;
      coupé : masquée la 2e fois. Tes propres messages et les murmures : jamais masqués.
- [ ] « Masquer les répétitions » coupé : tout s'affiche.

## Jets de butin (0.37.0, 0.38.1)

- [ ] (0.38.1) Réglage « Empilement » : vers le haut, l'en-tête ne bouge pas et les jets s'empilent au-dessus ;
      vers le bas, comme avant. Mode test et mode édition : le bloc se déplace avec ses jets.
- [ ] (0.38.1) Sous le nom : « LQR » (lié quand ramassé) ou « LQE » (lié quand équipé ; mode test : le bâton) ;
      largeur réduite : nom et ligne du dessous finissent par « ... » avant les choix et les comptes.
- [ ] (0.38.1) Trois choix seulement (Besoin, Cupidité, Passer) ; liseré de l'icône entier, aussi en haut.
- [ ] Redémarrage du jeu (nouveaux fichiers), puis « Éléments » : allumer « Jets de butin », /reload.
- [ ] Mode édition, « Mode test » : trois faux jets (ouvert avec ses choix, choisi avec les comptes, fini avec
      Brindille 87) ; survol du dernier : la liste de qui a choisi quoi, Brindille surligné d'or. Déplacer la liste,
      changer sa largeur.
- [ ] En donjon, en groupe : un objet à tirer » plus de fenêtre de jet du jeu ; notre ligne avec la barre qui
      descend (turquoise, or, rouge). Survol de l'icône : l'infobulle de l'objet ; Maj-clic : son lien.
- [ ] Besoin sur un objet « lié quand ramassé » : la confirmation du jeu ; acceptée, la ligne montre les comptes,
      ton choix en turquoise. Passer : pareil, sans confirmation.
- [ ] Fin du jet : le gagnant, son choix et son dé ; la ligne part après 8 s (survolée : elle reste).
- [ ] « historique » : la fenêtre des derniers objets avec leur gagnant ; clic : le lien dans la saisie ; Échap
      la ferme ; on la déplace.
- [ ] Réglages : largeur, taille des icônes, opacité du fond, garder le résultat ; « Annoncer le gagnant » : une
      ligne dans la discussion à la fin du jet.
- [ ] /reload pendant un jet : la ligne revient. Aucune erreur (BugSack).

## Carte du monde (0.49.0)

- [ ] Redémarrage complet du jeu (nouveaux fichiers). « Habillage » : « Carte du monde », « Montrer » coupé au départ ;
      allumée : /reload demandé.
- [ ] Carte ouverte (M) : fond sombre à liseré fin, plus de cadre ni de portrait du jeu ; nom de la zone en haut à
      gauche, chemin (Azeroth › ...) à côté, clic sur un morceau : la carte y va. Fermer et agrandir en turquoise
      (blancs au survol), marchent.
- [ ] Bas : « TOI » et tes coordonnées, « SOURIS » et celles de la souris sur la carte (« - » hors de la carte, en
      instance). Coordonnées coupées : la ligne disparaît.
- [ ] Taille : la carte grandit et rapetisse en direct ; agrandie (plein écran) : taille du jeu, ligne du bas dans la
      carte.
- [ ] En marchant, souris hors de la carte : elle devient transparente (opacité réglée), redevient pleine à
      l'arrêt ou au survol. Coupée : plus de fondu. Clic droit, repères, quêtes : comme avant.
- [ ] Plus de barre de navigation du jeu ni de « Personnage : x, y » du jeu en bas. Filtres de la carte : un œil dans
      l'en-tête, à gauche d'agrandir ; ses choix marchent ; filtre changé : petite croix pour revenir.
- [ ] Journal des quêtes à droite : fond sombre, plus de parchemin ni de cadre doré ; zones sans barre dorée, un trait
      fin dessous (aussi après avoir replié, déplié, accepté une quête) ; recherche et compteur dans une case à
      liseré ; onglets de droite en cases sombres. Fiche d'une quête : lisible.

## Habillage : marchands (0.48.1)

- [ ] /reload. « Habillage » ouvert : « Fenêtre des marchands » en sous-rubrique, « Montrer » en tête, état juste ;
      coupée : /reload demandé, puis la fenêtre du jeu revient. Plus de ligne à elle dans « Éléments ».

## Habillage (0.48.0)

- [ ] Redémarrage complet du jeu (nouveau fichier). Menu de gauche : « Habillage » (avec « + ») à la place de
      Minimap, Durabilité, Infobulles, Jets de butin, Fenêtre de butin ; ouvert : ces cinq sous-rubriques.
- [ ] Chaque sous-rubrique : « Montrer » en tête, état juste ; coupé puis rallumé : l'élément suit (/reload demandé
      pour ceux qui en ont besoin). Les réglages en dessous marchent comme avant.
- [ ] « Éléments » : une ligne « Habillage » (les cinq n'y sont plus) ; coupée : les cinq se coupent ; rallumée :
      ils reviennent comme avant.

## Fenêtre d'HydreUI : Éléments et menu (0.47.4)

- [ ] /reload, /hui. « Éléments » : la liste s'arrête au bas de la fenêtre, la molette la fait défiler (trait fin à
      droite) ; le dernier élément et « /reload en attente » se voient en bas. Interrupteurs : marchent.
- [ ] Ouvrir « Cadres d'unité » dans le menu : la fenêtre s'allonge, « Suivi des quêtes » reste au-dessus des
      icônes ; refermé : la fenêtre reprend sa taille.

## Fenêtre de butin : ouverture (0.47.1 et 0.47.2)

- [ ] /reload. Fouiller un corps : la fenêtre du jeu ne se voit plus du tout (ni en fondu) ; tout est ramassé en un
      instant, aucune fenêtre ne s'ouvre ni ne clignote.
- [ ] Maj en fouillant : notre fenêtre s'ouvre, là où le jeu met la sienne ; clic : ramassé.
- [ ] Sac plein : notre fenêtre s'ouvre avec ce qui reste. Corps vide (rien à prendre) : rien ne reste ouvert.
- [ ] « Ramasser tout de suite » coupé : la fenêtre s'ouvre à chaque corps. Place « Au curseur », « Fixe » : suivent.

## Fenêtre des marchands (0.47.0)

- [ ] Redémarrage complet du jeu (nouveaux fichiers). « Éléments » : « Fenêtre des marchands », allumée.
- [ ] Parler à un marchand : la fenêtre du jeu ne se voit plus ; la nôtre à sa place, nom du marchand en tête ;
      onglets Acheter / Racheter ; liste en deux colonnes, la molette la fait défiler (trait fin à droite).
- [ ] Prix en pièces ; trop cher : en rouge ; objet inutilisable : case et nom rouge pâle ; « x5 », « 3 en stock ».
- [ ] Survol : l'infobulle de l'objet. Clic droit : acheté (or retiré). Maj + clic droit : la fenêtre « combien »
      du jeu, puis acheté. Clic gauche : l'objet suit la souris, posé dans un sac : acheté. Maj + clic : lien.
- [ ] Vendre : clic droit sur un objet des sacs (comme avant) ; objet glissé sur notre fenêtre : vendu.
      Racheter : la vente y apparaît ; clic : rachetée.
- [ ] Équipement abîmé chez un marchand qui répare : « Réparer · coût » en bas ; clic : réparé, le bouton disparaît.
- [ ] Panneau Marchand d'Hydre (réassort, vente) : toujours collé à droite. Croix ou Échap : tout se ferme.
- [ ] Coupée puis /reload : la fenêtre du jeu revient. Aucune erreur.

## Icônes sans voile (0.46.2)

- [ ] /reload. Débuffs au-dessus des plaques de nom : icônes aux couleurs franches, sans voile ; la durée se lit
      encore (contour épais). Pareil pour tes buffs et débuffs, durée « sur l'icône ».

## Icône « arrêter le vol » (0.46.1)

- [ ] /reload. En vol (maître de vol) : le bouton pour arrêter le vol montre une flèche fine qui descend sur un
      trait, gris clair (blanche au survol), dans sa case carrée ; clic : le vol s'arrête. Pareil dans un véhicule.

## Fenêtre de butin (0.46.0)

- [ ] Redémarrage complet du jeu (nouveaux fichiers). « Éléments » : « Fenêtre de butin », allumée.
- [ ] Fouiller un corps : la fenêtre du jeu ne se voit plus ; la nôtre s'ouvre, la première case sous la souris ;
      en-tête au nom du monstre, croix ; l'argent en tête avec ses pièces ; cases au liseré de qualité, quête en or.
- [ ] Survol d'une case : l'infobulle de l'objet. Clic : ramassé, la case disparaît. Clic sur l'argent : ramassé.
      Maj + clic : lien dans la discussion.
- [ ] « Tout prendre » : tout ramassé, la fenêtre se ferme. Croix ou Échap : fermée, le corps reste à fouiller.
- [ ] Sac plein : la case rougit un instant. Objet « lié quand ramassé » : la confirmation du jeu.
- [ ] Ramassage automatique (Maj ou réglage du jeu) : rien ne s'ouvre, ou seulement ce qui reste (sac plein).
- [ ] Réglages : place « Fixe » » mode édition, la case « Fenêtre de butin » se déplace ; mode test : fenêtre
      remplie d'exemples. Taille des icônes, fond, « Tout prendre », objets gris : suivent aussitôt.
- [ ] Coupée puis /reload : la fenêtre du jeu revient. Aucune erreur.

## Icônes carrées (0.45.1)

- [ ] /reload. Buffs et débuffs en haut de l'écran, effets au-dessus des cadres, portraits du joueur et de la cible,
      icône d'incantation, tiroir de la minicarte : carrés nets, liseré fin, sans coins arrondis. Aucune erreur.

## Durabilité (0.45.0)

- [ ] Redémarrage complet du jeu (nouveaux fichiers). « Éléments » : « Durabilité » ; allumée : le bonhomme du jeu
      ne se voit plus.
- [ ] Équipement en bon état : rien ne s'affiche ; réglage « Toujours » : la silhouette grise, le % dessous.
- [ ] Une pièce à 25 % ou moins (mourir quelques fois, ou seuil monté à 75 %) : la silhouette apparaît sous la
      minicarte, la pièce en or ; pièce à 0 % : en rouge, le % en rouge. Armes : à gauche et à droite.
- [ ] Survol : « Durabilité · N % », chaque pièce (nom de l'emplacement, objet, %), de la pire à la meilleure.
- [ ] Réparer chez un marchand : la silhouette disparaît (réglage « Pièce abîmée »).
- [ ] Taille et « Pourcentage » suivent aussitôt. Mode édition : la case « Durabilité » se déplace ; mode test :
      silhouette remplie (mains cassées, torse, jambes, arme abîmés).
- [ ] Élément coupé : la silhouette disparaît, le bonhomme du jeu revient (sans /reload). Aucune erreur.

## Cadres de groupe et de raid : filtres (0.44.0)

- [ ] Redémarrage complet du jeu (nouveau fichier). « Groupes » : 4e onglet « Filtres » ; boutons Soins sur la
      durée, Défensifs, Débuffs ; ligne « De base » (noms des sorts dans la langue du jeu) ; colonnes Ajoutés et
      Retirés, une case « nom ou n° du sort » et « Ajouter » chacune.
- [ ] Taper « Régénération » (ou un sort de ta classe) puis Entrée : la ligne apparaît, « recherche des rangs... »
      avec la barre qui avance, quelques secondes, sans saccade gênante ; puis l'icône et « rangs : N ».
- [ ] Taper un n° (ex. 774) : la ligne prend le nom du sort (« Récupération ») et tous ses rangs.
- [ ] Un sort dans « Ajoutés » puis tapé dans « Retirés » : il passe dans « Retirés » et quitte « Ajoutés ».
- [ ] L'interrupteur d'une ligne coupé : la ligne s'estompe, le sort ne compte plus (sur les barres aussi) ;
      rallumé : il revient. Gardé après /reload.
- [ ] Un nom inventé : « introuvable dans le jeu » en rouge. La croix enlève une ligne.
- [ ] Soins, « Retirés » : « Rénovation » ; prêtre : ta Rénovation ne s'affiche plus sur les barres (en combat
      aussi) ; enlevée de la liste : elle revient.
- [ ] Défensifs, « Ajoutés » : un buff de ta classe (ex. « Bouclier de mana ») : il s'affiche à gauche de la barre,
      liseré d'or.
- [ ] Débuffs, « Retirés » : un débuff ordinaire avec le réglage « Tous » : il ne s'affiche plus ; « Ajoutés » avec
      « Importants » : il s'affiche.
- [ ] Combat pendant une recherche : « recherche en pause (combat) », reprend après. /reload : listes gardées, pas
      de nouvelle recherche. Aucune erreur.

## Cadres de groupe et de raid : page « Groupes » à onglets (0.43.0)

- [ ] « Cadres d'unité » : une seule sous-rubrique « Groupes » (plus de Groupe, Raid, Débuffs, Soins) ; onglets
      5 joueurs, 20 joueurs, 40 joueurs ; l'actif en blanc souligné de turquoise.
- [ ] Chaque onglet : interrupteur en tête, à gauche les barres ou tuiles, à droite débuffs puis soins et
      défensifs ; la molette fait défiler, un fin trait gris à droite montre où l'on est ; rien ne dépasse.
- [ ] Tes réglages d'avant (groupe, raid, débuffs, soins) sont toujours là ; ceux du raid dans 20 et dans 40.
- [ ] Mode test : onglet 20 joueurs ouvert, 20 tuiles avec ses réglages ; onglet 40, 40 tuiles avec les siens ;
      changer un réglage : suivi aussitôt sur le bon raid.
- [ ] Mode édition, roue dentée du groupe : la page s'ouvre sur « 5 joueurs » ; celle du raid : sur l'onglet de
      la taille montrée.
- [ ] En raid : moins de 21 joueurs, les réglages « 20 » ; plus, ceux de « 40 » (hors combat) ; aucune erreur.
- [ ] Les deux allumés : jusqu'à 20 joueurs la disposition 20, dès 21 la 40 (hors combat). « 20 » seul : au-delà
      de 20, toujours la disposition 20, groupes 1 à 4 seulement. « 40 » seul : la disposition 40 pour tous les
      raids. Couper les deux : message /reload.

## Cadres de groupe et de raid : soins sur la durée et défensifs (0.42.0)

- [ ] « Cadres d'unité » : sous-rubrique « Soins » après « Débuffs » ; deux colonnes (Groupe, Raid) ; la page
      tient dans la fenêtre.
- [ ] Mode test, groupe : défensif à liseré d'or collé à gauche de la barre (Nestor, Arsène), de sa hauteur ;
      soins à liseré gris collés à droite (Nestor 2, Prêt 1, Brindille 3), avec la durée ; le cadre du mode
      édition les englobe. Disposition « en ligne » : rien ne se chevauche.
- [ ] Mode test, raid : soins en bas à gauche (Nestor, Brindille, Arsène, Céleste, Valérien), défensif en haut à
      gauche par-dessus le rôle (Nestor, Lame) ; débuffs toujours en bas à droite.
- [ ] Prêtre : Rénovation et Mot de pouvoir : Bouclier sur un membre (ou toi, « Me montrer ») : deux icônes à
      droite de sa barre, durée qui défile, en combat aussi ; parties : plus rien. Celles d'un autre prêtre :
      seulement avec « Ceux des autres soigneurs ».
- [ ] Paladin : Bouclier divin ou Bénédiction de protection : icône à liseré d'or à gauche, en combat aussi.
- [ ] Réglages suivis aussitôt (montrer, nombre, taille, durée) ; coupés : plus rien, ni place prise ; aucune
      erreur.

## Cadres d'unité : contour des affaiblissements (0.41.0)

- [ ] Un affaiblissement que tu peux dissiper sur toi (prêtre : magie, maladie ; mage : malédiction ; druide :
      malédiction, poison...) : contour et voile de sa couleur autour de tes barres, qui pulsent ; parti : plus rien.
- [ ] Un allié ciblé qui a un affaiblissement que tu peux dissiper : pareil sur le cadre de la cible ; changer de
      cible : le contour suit ; un monstre : rien.
- [ ] Un affaiblissement que tu ne peux pas dissiper (poison pour un prêtre) : aucun contour, ni ici ni sur les
      cadres de groupe.
- [ ] « Joueur » et « Cible » : ligne « Contour des affaiblissements » ; coupée : plus de contour ; en combat
      aussi ; aucune erreur.

## Cadres de groupe et de raid : débuffs (0.40.0)

- [ ] « Cadres d'unité » : sous-rubrique « Débuffs » après « Raid » ; deux colonnes (Groupe, Raid) qui se règlent
      chacune ; la page tient dans la fenêtre.
- [ ] Mode test : débuffs de Nestor (2, avec charges), Prêt Asoigner (malédiction violette), Arsène (3) dans les
      barres avant le % ; dans le raid : Nestor, Arsène, Ombre, Givre en bas à droite. Réglages suivis aussitôt
      (nombre, taille, durée, charges, montrer).
- [ ] Seul (toi dans le groupe ou cadre « Me montrer ») ou en groupe, réglage « Tous » : un débuff d'un monstre
      ordinaire (poison...) apparaît dans ta barre, liseré de sa couleur, durée qui défile, en combat aussi.
- [ ] Réglage « Importants » : ce débuff ordinaire n'apparaît plus ; un étourdissement, une peur, un débuff de boss
      (donjon) apparaissent.
- [ ] Plus de débuffs que la place : ceux en trop sont coupés au bord de la barre, rien ne dépasse ; aucune erreur.

## Cadres de groupe et de raid : soins prévisionnels (0.39.1)

- [ ] Mode test : vert pâle au bout de la vie de Prêt Asoigner et Brindille (groupe), d'Arsène, Céleste et Ombre
      (raid), qui suit la vie ; coupé ce qui dépasserait la barre.
- [ ] En groupe ou en raid, un soin en cours d'incantation sur un membre : le vert pâle apparaît, puis disparaît à
      l'arrivée du soin ; en combat aussi ; aucune erreur.
- [ ] Réglage « Soins prévisionnels » coupé (Groupe, Raid) : plus de vert pâle.

## Cadres de groupe, étape 2 : le raid (0.39.0)

- [ ] Redémarrage du jeu (nouveau fichier). « Cadres d'unité », sous-rubrique « Raid » (sous « Groupe ») :
      interrupteur « Montrer » ; l'allumer ; le couper : /reload demandé.
- [ ] Mode édition, « Mode test » : huit groupes de cinq tuiles (un raid de 40 ; les quatre premiers : ceux de la
      maquette), animés (vie qui bouge, vie
      manquante dessous, Tisane qui s'éloigne, contour bleu de Ronce qui va et vient, Pic-Vert « mort », Silex
      « déco. ») ; déplacer le bloc ; « Réglages » ouvre la sous-rubrique « Raid ».
- [ ] En raid : plus de cadres de raid du jeu (son gestionnaire, sur le côté, reste) ; nos barres de groupe
      disparaissent ; une colonne par groupe du raid ; nom en couleur de classe ; tank et soigneur en icône.
- [ ] Vie manquante sous le nom (« -1440 »), rien à vie pleine, aussi en combat ; réglage « % » et « Rien ».
- [ ] Clic : cible ; clic droit : menu du jeu ; survol : infobulle ; en combat aussi. Ta cible : contour blanc.
- [ ] Affaiblissement à dissiper : contour et voile de sa couleur ; hors de portée : estompé ; marque de raid en
      haut à droite.
- [ ] Réglages : largeur, hauteur, sous le nom, colonnes / lignes, contour, estomper, opacité.
- [ ] Raid de 40 : huit colonnes (ou huit lignes), chacune à sa place même si un groupe est vide.
- [ ] Changement de groupe dans le raid en combat : les tuiles se rangent quand même ; aucune erreur (BugSack).

## Cadres de groupe, étape 1 : le groupe (0.38.0)

- [ ] Redémarrage du jeu (nouveaux fichiers). « Éléments » : plus de ligne « Cadres de groupe ». « Cadres
      d'unité », sous-rubrique « Groupe » : interrupteur « Montrer » en tête ; l'allumer ; le couper : /reload demandé.
- [ ] Le bouton « Réglages » du mode édition sur le groupe ouvre la sous-rubrique « Groupe ».
- [ ] Mode édition, « Mode test » : les cinq faux membres de la maquette (tank chef, soigneur au contour violet,
      Brindille contour blanc et étoile, Arsène estompé, Morne mort) ; déplacer le bloc ; en ligne / en colonne.
- [ ] Mode test animé : vie et ressource qui montent et descendent, Arsène qui s'éloigne et revient, contour
      bleu (magie) du soigneur, épais et pulsant, qui va et vient ; Morne reste mort ; mode test coupé : plus rien ne bouge.
- [ ] En groupe : plus de cadres de groupe du jeu ; nos barres rangées tank, soigneur, dégâts ; nom en couleur de
      classe, % de vie, rôle, drapeau du chef, ressource en bas.
- [ ] Clic : cible le membre (contour blanc) ; clic droit : le menu du jeu ; survol : son infobulle. En combat aussi.
- [ ] Vie qui baisse en combat : la barre et le % suivent ; aucune erreur (BugSack).
- [ ] Un membre s'éloigne : sa barre s'estompe ; mort : « Mort » en rouge ; déconnecté : « Déconnecté ».
- [ ] Un affaiblissement que tu peux dissiper (magie, malédiction, poison, maladie selon ta classe) : contour
      épais et voile léger de sa couleur, qui pulsent, aussi en combat ; parti : plus rien.
- [ ] Marque de raid posée sur un membre : elle apparaît à droite de sa barre.
- [ ] Familiers (le tien, ceux du groupe) : sous tous les joueurs, barre plus basse, couleur de classe du maître,
      sans rôle ; réglage « Familiers » coupé : ils disparaissent ; mode test : le faux familier « Croc ».
- [ ] Réglages : largeur, hauteur, vie écrite (rien / %), me montrer, familiers, ressource, contour, estomper, opacité.
- [ ] Un membre rejoint ou quitte le groupe en combat : les barres se rangent quand même.
