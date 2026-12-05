# Module Buffs et auras : tests en jeu

## Étape 1 · bouton, mes buffs, groupe, plan d'un paladin (0.7.49, docs/maquette-buffs.png)

1. Redémarrer le jeu (nouveaux fichiers). Écran Modules : « Buffs et auras » activé ; la rubrique « Buffs et auras » est dans le menu,
   sous Curseur. Couper le module : la rubrique et le bouton disparaissent ; le rallumer : ils reviennent.
2. Prêtre (ou mage, druide) sans Robustesse : 2 s après la connexion, le bouton flottant apparaît : icône du sort,
   « rang N · absent », « » toi », « toi ». Clic : le sort part sur toi ; le bouton passe au suivant ou s'efface.
3. Cibler un joueur de bas niveau sans le buff : le bouton propose la cible, avec un rang plus bas (rang que la cible
   peut recevoir, sans message « cible de niveau trop bas »). Clic : le sort part sur la cible.
4. Buff qui finit dans moins de 2 min : « finit dans 1 min » en or. « Prévenir avant la fin » à 0 : plus proposé.
5. Rubrique Buffs, « Mes buffs » : les sorts connus, rang et niveau ; décocher « cible » pour Robustesse : la cible
   n'est plus proposée pour ce sort. Feu intérieur : seulement « toi ». Survol d'une ligne : infobulle du sort.
6. En groupe : « Groupe » montre chaque membre, en vert ce qu'il a, en or ce qui manque ; « N sur M couverts ».
   Le bouton propose les membres sans le buff (pas ceux trop loin, morts ou déconnectés).
7. « Dans l'ordre : cible, toi, groupe » coupé : toi d'abord.
8. Touche : clic sur la case, appuyer sur une touche (ex. Maj-F) : elle lance le buff proposé ; Échap annule ; clic
   droit : plus de touche.
9. Combat : avec « Hors combat seulement », le bouton se cache en entrant en combat et revient après ; sans, il reste
   mais ne change plus. Aucune erreur « action bloquée ».
10. Mode édition (quatre flèches) : « Buffs à la volée » se déplace ; gardé après /reload. « Taille du bouton » :
    l'icône grossit.
11. Paladin : à droite « Bénédictions par classe » (une liste par classe, familiers compris) : seulement
    les bénédictions connues. En groupe, le bouton propose la bénédiction prévue
    pour la classe de chaque membre (et de son familier). Aucune aura : « Aura de dévotion » proposée sur toi ; liste
    de l'aura : celles connues ; interrupteur coupé : plus de rappel.
12. Chasseur sans aspect : le bouton propose l'Aspect du faucon (meilleur rang) sur toi ; à droite, bloc « Aspect » :
    liste : aspects connus (jamais guépard ni meute) ; en guépard : rien n'est proposé.
    Aura de précision (talent) : dans « Mes buffs ».
13. Rien ne manque : l'aperçu montre le bouton en exemple, pâle (« exemple · rien ne manque »), avec un sort connu.
14. Mode réduit : le bouton (et l'aperçu) n'est plus que l'icône avec sa pastille de touche ; liseré à la couleur
    de qui reçoit le buff (la tienne pour toi). Coupé : le bouton complet revient.

Étape 2 : plusieurs paladins (docs/maquette-buffs-repartir.png ; deux persos paladins du compte, ou un ami)
15. Seul paladin : une seule colonne, ni « Répartir » ni « Suivre le plan reçu ».
16. Deux paladins avec Hydre : la colonne de l'autre apparaît (nom, « Hydre », bénédictions connues en couleur),
    avec ses choix ; changer un de ses choix chez lui le change chez toi en quelques secondes.
17. Même bénédiction sur une classe chez les deux : cases en rouge, « 1 doublon : … » en bas, détail au survol.
18. « Répartir » : plus de doublon ; Rois chez qui l'a ; chez l'autre, le plan arrive (« plan de X appliqué »).
    « Suivre le plan reçu » coupé chez lui : il garde ses choix (« plan de X reçu, pas suivi »).
19. Auras : une colonne chacun ; « Répartir » donne une aura différente à chacun.
20. Un paladin avec PallyPower : colonne « PallyPower » avec son plan ; après « Répartir », PallyPower montre le
    nouveau plan chez lui (s'il accepte les plans des autres, ou si tu es chef du groupe).
21. Un paladin sans addon : colonne « sans addon », des « ? » ; « Répartir » ne compte pas sur lui.
22. Le bouton flottant propose toujours ta bénédiction (celle de ta colonne).


Étape 3 : au-dessus des alliés (docs/maquette-buffs-allies.png ; redémarrer le jeu : nouveau fichier)
23. Page : partie « Au-dessus des alliés » en bas à droite, avec le petit aperçu (une seule ligne s'il manque de
    place, chez le paladin). Coupé au départ.
24. L'activer : les barres de nom alliées s'allument ; au-dessus d'un allié du groupe à qui il manque ton buff,
    son icône ; plus rien dès qu'il l'a reçu. Rien au-dessus de ceux qui ont tout.
25. Plusieurs buffs qui manquent : plusieurs icônes côte à côte (trois au plus). « Taille » les agrandit.
26. En combat : les icônes restent (figées), suivent toujours les alliés ; remises à jour après le combat.
27. Le couper (ou couper le module) : icônes parties, barres de nom alliées remises comme avant.
28. En donjon : icônes si le jeu le permet ; sinon rien, sans erreur.
