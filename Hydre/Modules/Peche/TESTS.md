# Pêche : tests en jeu

## Mode pêche (0.7.186)

**Redémarrer le jeu** (nouveaux fichiers : Peche/Calc.lua, Peche/Peche.lua, Bindings.xml, texture MicroFish32).

1. Écran Modules : « Pêche » (activé). Menu : rubrique « Pêche » sous Métiers, avec le bouton « Allumer le mode
   pêche » et les réglages (cases cochées sauf « Éteindre seul après 5 min », volume 100 %).
2. Micro-menu : icône canne et hameçon au bout de gauche ; infobulle « Mode pêche ». Un clic : « mode pêche allumé. »,
   point sur l'icône, la barre apparaît.
3. Barre : canne (icône du sort Pêche), « Pêche  N / M », fine barre, « N points avant le plafond » ; appât à droite
   (le meilleur des sacs, grisé s'il n'y en a pas), temps doré quand un appât est posé.
4. Canne : sans canne en main, la canne des sacs est mise (sinon « aucune canne à pêche dans les sacs. »).
5. Clic sur la canne : lance la pêche. Double-clic droit sur l'eau : lance aussi. Double-clic droit sur un PNJ :
   rien de plus que d'habitude. Un seul clic droit : la caméra et les clics droits restent normaux.
6. Clic sur l'appât : posé sur la canne, le temps s'affiche (rouge sous 30 s, message doré « Appât : 30 s restantes »,
   puis « Appât terminé »).
7. Son : musique et ambiance coupées, effets au volume réglé ; bouchon bien audible. Butin pris tout seul.
8. Éteindre (icône, /hydre peche ou le bouton) : musique, ambiance, volume, butin auto comme avant ; arme(s)
   d'avant remise(s).
9. /reload pendant la pêche : le mode reste allumé, rien de perdu ; l'éteindre rend bien les réglages d'avant.
10. Touche : Échap > Raccourcis > rubrique Hydre > « Mode pêche : allumer ou éteindre » ; la touche bascule le mode.
11. Combat : la barre disparaît, le double-clic ne lance rien, allumer ou éteindre est refusé ; à la fin, la barre
    revient.
12. Mode édition : élément « Mode pêche » à placer ; mode test : la barre avec un exemple (142 / 225, 6:12).
13. « Éteindre seul après 5 min » coché : 5 min sans lancer, « mode pêche éteint : 5 min sans lancer. »
14. Couper le module : mode éteint et tout rendu, icône du micro-menu et rubrique disparues.
15. Aucune erreur Lua.

## Clic sur l'appât et sur la canne (0.7.189)

1. /reload, mode pêche allumé, canne en main, un appât dans les sacs : un clic sur l'appât le pose sur la canne
   (courte incantation, puis le temps en or). Un clic sur la canne lance la pêche ; double-clic droit sur l'eau aussi.
2. Options du jeu, « Lancer en appuyant sur la touche » coché puis décoché : pareil dans les deux cas.
3. Volume général du jeu bas (30 %), mode allumé : bouchon bien fort ; le curseur « Volume du jeu pendant la pêche »
   le change tout de suite. Mode éteint : volumes général, effets, musique et ambiance comme avant.

## Touche lancer / relever (0.7.189)

1. Rubrique Pêche, à droite du bouton : « Touche lancer / relever », « aucune ». Clic, puis une touche : elle s'écrit.
   Clic droit : « aucune ». Échap pendant l'attente : rien ne change. Gardée après /reload.
2. Mode allumé : la touche lance ; quand ça mord, la même touche relève, souris n'importe où ; le butin est pris.
   Touche gardée enfoncée en relevant : la canne n'est pas relancée. Nouvel appui : relance.
3. Un PNJ ou un autre joueur à côté : c'est bien le bouchon qui est relevé.
4. En combat et mode éteint : la touche fait ce qu'elle faisait avant. Aucune erreur, aucune « action bloquée ».

## Repère au-dessus du bouchon (0.7.189)

1. Canne lancée : une grande icône de pêche au-dessus du bouchon, qui couvre la roue dentée du jeu ; elle part quand il est relevé ou perdu.
2. « Repère au-dessus du bouchon » décoché : plus d'icône. Rubrique Pêche : toutes les lignes tiennent dans la page.
3. Mode éteint : plus d'icône du jeu sur les objets visés s'il n'y en avait pas avant. Aucune erreur Lua.

## Appât à poser (0.7.189)

1. Canne en main, appât dans les sacs, rien de posé : l'icône de l'appât bat en doré. Clic : posé, elle s'arrête ;
   appât fini : elle reprend. Sans appât dans les sacs, ou réglage des rappels décoché : jamais.
