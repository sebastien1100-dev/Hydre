# Module Quêtes : tests en jeu

## 6.1 Rubrique Quêtes (0.6.4)

**Redémarrer le jeu** (nouveaux fichiers). L'addon QuestieDB doit être installé.

1. Menu : « Quêtes » dans sa propre section, sous Repaire ; infobulle.
2. Ouverture : le perso en jeu choisi, résumé « N faites · N en cours · N pour ce perso », zone où l'on est ouverte.
3. Carte de la zone (celle du jeu) ; donneurs : « ! » or à faire, « ? » en cours, petit rond vert fait, gris trop
   haut ; survol d'un repère : le PNJ et ses quêtes.
4. Onglet Zones : nom, niveaux, faites / total, barre ; clic : la carte change, onglet Quêtes de cette zone.
5. Onglet Quêtes : « [niv.] nom » coloré (gris, vert, jaune, orange, rouge), état, « faite par ... » ; survol :
   infobulle (donneur, à rendre à, suite, faite par) et le donneur entouré sur la carte. Molette.
6. « Pas faites seulement » : les faites disparaissent (gardé après /reload).
7. Recherche (accents ignorés) : résultats de toutes les zones avec leur zone ; clic : sa zone s'ouvre.
8. Menu du perso : un autre perso du compte (déjà connecté depuis 0.6.4) : ses quêtes faites.
9. Rendre une quête : elle passe en « faite » ; en prendre une : « en cours ».
10. Sans QuestieDB : la rubrique dit de l'installer. Aucune erreur Lua.

## QuestieDB pas encore prête (0.7.92)

1. Juste après la connexion, ouvrir tout de suite la page Quêtes. Si elle dit qu'il faut QuestieDB, la fermer
   puis la rouvrir quelques secondes plus tard : les quêtes s'affichent, sans /reload. Aucune erreur Lua.

## Quêtes faites relues pendant la séance (0.7.109)

1. Rendre une quête, puis ouvrir la page Quêtes : elle est faite (coche), sans /reload.
2. Juste après la connexion, ouvrir la page Quêtes : les quêtes faites sont toutes là (pas celles de la séance
   précédente seulement).
3. Ouvrir et fermer la page plusieurs fois : pas de ralentissement visible. Aucune erreur Lua.

## Onglet Zones pendant une recherche (0.7.110)

1. Taper une recherche : la liste des résultats s'affiche. Cliquer « Zones » : la recherche est vidée, la liste des
   zones s'affiche ; choisir une zone : ses quêtes.
2. Sans recherche, les onglets marchent comme avant. Aucune erreur Lua.

## Perso oublié (0.7.111)

1. Dans Quêtes, choisir un autre perso que celui en jeu, puis l'oublier (Personnages) et revenir dans Quêtes : la
   page montre le perso en jeu, dans la zone où l'on est. Aucune erreur Lua.
