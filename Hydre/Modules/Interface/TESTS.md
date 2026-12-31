# Interface : tests en jeu

## Micro-menu (0.7.32)

**Redémarrer le jeu** (nouveaux fichiers et nouvelles textures), pas seulement /reload.

1. En haut au centre de l'écran : l'heure seule, dans une petite tuile sombre. Le micro-menu du jeu est inchangé.
2. Survol de l'heure : à gauche Hydre, Personnage, Grimoire, Talents, Quêtes, Carte ; à droite Courrier, Pierre de
   foyer, Amis, Guilde, Sacs, Recharger, Menu du jeu. La souris partie : ils se replient (après un court instant).
3. Infobulle de l'heure : heure du royaume, de l'ordinateur, images par seconde, latence (vert, or ou rouge).
4. Chaque raccourci ouvre la bonne fenêtre du jeu (Personnage, Grimoire, Talents, Quêtes, Carte, Amis, Guilde,
   Menu) ; Hydre ouvre ou ferme la fenêtre d'Hydre ; Sacs ouvre les sacs ; Pierre de foyer lance la pierre ;
   Recharger fait un /reload. Le raccourci clavier du jeu est rappelé dans l'infobulle.
5. Repères : point turquoise sur Talents (point libre) et Courrier (courrier arrivé) ; nombre or sur Quêtes (finies
   à rendre) ; nombre vert sur Amis et Guilde (en ligne) ; places libres sur Sacs.
6. Infobulles Amis et Guilde : une ligne par personne en ligne (niveau, nom en couleur de classe, zone, absent).
7. Après un combat (entrer en combat avec les raccourcis ouverts ou fermés) : les fenêtres s'ouvrent toujours
   pendant et après le combat, aucune « action bloquée », rien ne bouge pendant le combat.
8. Fenêtre d'Hydre, rubrique « Micro-menu » (nouvelle section du menu, sous Quêtes) : chaque interrupteur change la barre
   (afficher, toujours ouverts, heure du royaume, repères, latence, listes).
8b. Raccourcis : la barre de la rubrique est celle de l'écran ; « N sur la barre · N possibles ». Glisser une
   icône de la ligne « Raccourcis possibles » vers la barre : le trait blanc marque la place, elle y est ajoutée ;
   glisser une icône de la barre vers la ligne : retirée ; d'un côté à l'autre de l'heure : déplacée. Lâchée
   ailleurs : rien ne change. La barre en jeu suit, gardée après /reload.
8c. Taille des raccourcis : le curseur va de 20 à 50 px (pas de 2) ; les icônes et l'heure (case et chiffres) changent
    ensemble, tout de suite ; gardée après /reload.
8d. Raccourci « Ranger le compte » (ligne des possibles, à glisser sur la barre) : au survol, « N étapes chez
    N persos » (ou « Rien à ranger ») ; clic : la fenêtre du trajet s'ouvre. Rangement coupé : le raccourci disparaît.
9. Mode édition : cadre « Micro-menu » ; le glisser, la place est gardée après /reload ; « Réglages » ouvre la
   rubrique Micro-menu.
10. Modules : couper « Interface » : la barre et la rubrique disparaissent. Aucune erreur Lua.

## Cercle autour du curseur (0.7.45, docs/maquette-curseur.png)

1. Redémarrer le jeu (nouveau fichier, nouvelles textures). Un anneau de la couleur de classe suit la souris, au-dessus
   de tout (fenêtres, infobulles), sans gêner les clics.
2. Rubrique « Curseur » sous « Micro-menu » : aperçu des trois styles ; clic sur « Anneau et point » puis « Halo doux » :
   le choix s'encadre, le cercle à l'écran change tout de suite.
3. Couleurs : chaque pastille change le cercle et l'aperçu (Hydre = turquoise) ; la choisie est entourée.
4. Taille, Épaisseur, Opacité : le cercle suit le curseur ; taper une valeur dans la case marche aussi.
5. « Seulement en combat » : le cercle disparaît hors combat, revient en combat.
6. Secouer la souris vite de gauche à droite : le cercle grossit un instant puis revient (aussi hors combat si
   « Seulement en combat » est activé). Couper « Grossir... » : plus rien.
7. Clic droit maintenu pour tourner la caméra : le cercle disparaît, revient au relâchement.
8. « Afficher le cercle » coupé : plus de cercle. /reload : tous les réglages restent.
9. Couper le module Interface : le cercle disparaît. Aucune erreur Lua.

## Traînée du curseur (0.7.46, docs/maquette-curseur-trainee.png)

1. Redémarrer le jeu (nouvelle texture : étincelle). Rubrique Curseur : bandes « Cercle » et « Traînée » ; « Aucune » est choisie, pas de traînée à l'écran.
2. Dans la bande Traînée, chaque case montre son exemple (ronds, trait, étincelles, comète) avec le cercle choisi ;
   changer la couleur ou le style du cercle : les exemples suivent.
3. Choisir « Ronds » : en bougeant la souris, des ronds suivent le cercle et s'effacent ; souris immobile : rien.
   « Trait » : une ligne continue qui s'affine ; « Étincelles » : petites étoiles (une sur trois blanche),
   éparpillées ; « Comète » : queue lumineuse. Les quatre se distinguent nettement.
4. « Longueur de la traînée » de 4 à 30 : la traînée raccourcit ou s'allonge (0,6 s à 10, près de 2 s à 30).
5. Opacité du cercle baissée : la traînée pâlit aussi. Caméra tournée (clic droit) ou « Seulement en combat » hors
   combat : pas de traînée.
6. Pas de baisse d'images par seconde visible en bougeant la souris vite. /reload : le choix reste. Aucune erreur Lua.

## Raccourci « LFG d'Hydre » (0.7.52)

1. Redémarrer le jeu (nouvelle texture). Réglages du micro-menu : « LFG d'Hydre » (trois silhouettes) dans les
   raccourcis possibles ; l'ajouter à un côté.
2. Clic : la fenêtre d'Hydre s'ouvre sur la page LFG (aussi si elle était ouverte sur une autre rubrique) ; second
   clic : elle se ferme. Infobulle : ce qu'il fait, et que « Groupe » ouvre celle du jeu.
3. Couper le module LFG : le raccourci disparaît de la barre ; le rallumer : il revient. Aucune erreur Lua.

## Raccourci HydreUI (0.7.98, docs/maquette-micro-menu-hydreui.png)

1. Redémarrer le jeu (nouvelle texture). Le raccourci « HydreUI » (dessin d'Hydre, pastille « UI » au coin) est
   sur la barre, juste après celui d'Hydre ; infobulle : « Clic : ouvrir ou fermer la fenêtre d'HydreUI (/hui). »
2. Clic : la fenêtre d'HydreUI s'ouvre ; second clic : elle se ferme.
3. Le retirer de la barre (réglages du micro-menu), /reload : il reste dans les raccourcis possibles, pas remis.
4. HydreUI coupé dans la liste des addons du jeu : le raccourci n'apparaît nulle part. Aucune erreur Lua.

## Micro-menu en parchemin (0.7.125)

1. Barres et heure sur du parchemin foncé, au contour à peine usé ; rien ne déborde sur l'écran de façon gênante.
2. Icônes (logo d'Hydre compris) dans la couleur de classe du perso en jeu ; survol : icône blanche, petit trait de
   cette couleur dessous ; repères (point, nombres, pastilles) comme avant.
3. Survol de l'heure : l'heure prend la couleur de classe ; infobulles (heure, amis, quêtes...) sur parchemin, titre
   en couleur de classe ; les autres infobulles d'Hydre ne changent pas.
4. Réglages » Micro-menu : la barre montrée a le même style ; glisser un raccourci marche comme avant.
5. Aucune erreur Lua, aussi en combat (rien de protégé touché).

## Icône LFG (0.7.134)

1. Micro-menu avec le raccourci LFG : une loupe avec une tête dedans, dans la couleur de classe, blanche au survol ;
   on ne la confond plus avec les amis. Clic : la page LFG d'Hydre s'ouvre comme avant.

## Raccourci Héritage (0.7.139)

1. Réglages du micro-menu : « Héritage » (écu couronné) dans les raccourcis possibles ; l'ajouter à la barre.
2. Clic : la fenêtre « Suivi de la progression » du jeu s'ouvre (comme Y) ; nouveau clic : elle se ferme.
3. Survol : « Héritage », « touche Y », la phrase d'aide ; icône en couleur de classe, blanche au survol. Aucune
   erreur Lua, aussi en combat.

## Icône des Métiers (0.7.188)

1. Raccourci Métiers du micro-menu : une enclume et son marteau, couleur de classe, blanche au survol ; lisible à 20 px comme
   à 50 px. Clic : la fenêtre des métiers du jeu s'ouvre toujours.

## Calendrier au clic sur l'heure (0.7.187)

1. /reload, survol de l'heure : « Clic : le calendrier » en bas de l'infobulle.
2. Clic : le calendrier du jeu s'ouvre ; nouveau clic : il se ferme. Aucune erreur Lua.
3. Pareil en combat (aucune « action bloquée »), et avec la minicarte d'HydreUI allumée puis coupée.

## Raccourci Curator (0.7.167)

1. Curator installé : trois cartes en éventail, losange sur celle de devant, au bout de la barre à gauche ; couleur de
   classe, blanche au survol. Survol : « Curator » et la phrase d'aide.
2. Clic : l'album de Curator s'ouvre (comme /curator) ; nouveau clic : il se ferme. Aucune erreur Lua.
3. Retiré de la barre puis /reload : il n'y revient pas. Curator coupé (liste des addons) : le raccourci disparaît,
   de la barre et des raccourcis possibles.

## Héritage sur la barre (0.7.140)

1. /reload : « Héritage » apparaît au bout de la barre, à gauche ; clic : la fenêtre du jeu s'ouvre.
2. Le retirer dans les réglages, /reload : il ne revient pas.
