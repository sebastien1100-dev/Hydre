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
