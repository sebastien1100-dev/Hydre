# Progression : tests en jeu

## 3.1 Talents (0.3.2)

**Redémarrer le jeu** (nouveaux fichiers), pas seulement /reload.

1. Écran Modules : « Progression » (activé). Menu : « Progression » dans son propre groupe, sous l'Inventaire.
2. Rubrique Progression, avec un perso de niveau 10 ou plus : en haut, une icône de classe par perso (survol : nom,
   niveau, lieu ; le choisi souligné), puis son nom en couleur de classe et « niv. N · X points, Y libre(s) » ;
   à droite « Talents » (blanc), « Maître » et « XP » en gris (infobulle « Bientôt. »).
3. Les trois arbres côte à côte, avec leurs noms (paladin : Sacré, Protection, Vindicte) et les points dans chacun ;
   icônes du jeu ; talents pris : liseré de la couleur de classe et rang (« 3/3 » doré au maximum).
4. Journal au premier passage : « Avant Hydre : N point(s), pris avant le JJ/MM » (aucune étape : leur date est
   inconnue).
5. Plan : cliquer des talents ; « Plan 1 » est créé ; chaque clic ajoute un point (« 0 » 2 » sur le talent, liseré
   gris) ; le prochain talent a un liseré blanc ; clic droit : retire la dernière étape. Infobulle d'un talent : rang,
   points prévus, aide.
6. Liste « Plans · Paladin » sous les arbres : « + nouveau plan » ajoute « Plan 2 » ; chaque ligne : nom, « N étape(s)
   · niv. 10 à M » ; le plan suivi en blanc avec un point turquoise et « suivi par ... » ; clic sur une ligne : ce plan
   devient suivi ; au survol seulement : « renommer » (fenêtre, Entrée valide) et « supprimer » (confirmation) ;
   plus de 3 plans : la molette fait défiler. Un autre perso de la même classe voit les mêmes plans.
7. Prochain talent : nom et rang, « niv. N · arbre » ; journal (deux lignes par étape) : les 2 prochaines étapes
   (« prévu » en gris, « prochain » en blanc) au-dessus du trait ; en haut à droite « N à venir ».
8. Prendre un talent (fenêtre des talents du jeu) : une étape apparaît en haut du journal (niveau, nom, rang,
   « JJ/MM · temps de jeu », si /played a été tapé une fois). Le plan avance.
9. Point libre et plan : bouton « Placer ce point » : le point est placé, message dans le chat, journal à jour.
10. Rappel (interrupteur activé) : au passage de niveau, « prochain talent : X (r/max). » dans le chat.
11. Placement automatique (interrupteur activé) : au passage de niveau, le point du plan est placé tout seul, avec un
    message ; talent impossible (rangée fermée) : un seul message d'erreur.
12. Choisir un autre perso : ses talents (relevés à sa dernière connexion) et son journal ; perso jamais relevé : la
    phrase « Talents pas encore relevés... ».
13. Couper le module : la rubrique disparaît ; le rallumer : plans et journal sont gardés.
14. Aucune erreur Lua (clics, plans, changement de perso, passage de niveau, combat).
