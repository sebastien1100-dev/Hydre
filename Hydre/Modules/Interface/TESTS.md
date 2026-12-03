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
