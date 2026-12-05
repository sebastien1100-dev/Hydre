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
