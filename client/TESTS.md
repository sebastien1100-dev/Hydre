# Client PC : tests à la main

## Sur le PC de développement (dossier de l'addon relié au dépôt)

1. `python client/hydre_client.py` : la fenêtre s'ouvre, « 0.x.y dans le jeu », « dernière publiée : … » en gris,
   pas de bouton « Mettre à jour ». L'icône d'Hydre est près de l'horloge.
2. Réglages (roue) : ligne « PC de développement » sous le dossier du jeu ; « Remettre » grisé dans la fenêtre.
3. Quoi de neuf (feuille) : les versions publiées, la vôtre marquée « dans le jeu » ; le point turquoise de la
   feuille disparaît.
4. Clic droit sur l'icône : Ouvrir Hydre, Chercher les mises à jour, Réglages, Fermer (pas de « Mettre à jour »).
   Clic gauche : la fenêtre revient.
5. Croix de la fenêtre : la fenêtre se réduit à l'icône (réglage « la croix réduit ») ; « Fermer » du menu quitte.
6. Lancer le client une deuxième fois : la première fenêtre revient, pas de deuxième icône.
7. Fenêtre sans barre de Windows : « réduire » (trait) la réduit à l'icône, la croix suit le réglage ; tirer
   n'importe où dans la fenêtre la déplace (un clic sur un bouton garde son effet), elle revient au même endroit au lancement suivant. Réglages : « toutes les 6 h ▾ » propose
   au démarrage seulement, 1, 3, 6, 12, 24 h.
8. « Lancer avec Windows » : activé, le client est dans le Gestionnaire des tâches » Démarrage ; coupé, il n'y est
   plus.

## Mise à jour du client (exe installé, une version plus récente publiée)

13. Bulle « Le client Hydre x.y.z est disponible » ; Réglages, ligne Client PC : « 0.2.0 · x.y.z disponible » et
    bouton « Mettre à jour » ; clic droit sur l'icône : « Mettre à jour le client (x.y.z) ».
14. « Mettre à jour » : le client se ferme et se relance tout seul en x.y.z (Réglages : « x.y.z · à jour »), au même
    endroit ; le fichier .old.exe à côté de l'exe disparaît au lancement suivant. « Lancer avec Windows » marche
    toujours.

## Chez un joueur (ou un autre dossier de jeu, sans jonction)

9. Addon pas installé : « — pas installé », bouton « Installer » : l'addon arrive dans `Interface\AddOns\Hydre`.
10. Version plus ancienne installée : point turquoise sur l'icône, bulle « Hydre x.y.z est disponible », bouton
   « Mettre à jour » : copie des réglages faite (Sauvegardes : 1 copie), version précédente gardée (« Remettre »).
11. « Restaurer » jeu ouvert : refusé (« Fermez d'abord le jeu ») ; jeu fermé : la copie choisie est remise.
12. « Remettre » : la version précédente revient, et l'autre devient la « version précédente ».

## QuestieDB (client 0.3.0)

15. Section « QuestieDB · pour le module Quêtes » : « 1.1.9 dans le jeu », « à jour · publiée le … » en gris.
16. Réglages » « S'occuper de QuestieDB » coupé : la section disparaît de la fenêtre ; rallumé : elle revient.
17. Sur un autre dossier de jeu sans QuestieDB : « pas installé », bouton « Installer » : QuestieDB arrive dans
    `Interface\AddOns\QuestieDB` ; message « redémarrez complètement le jeu » s'il est ouvert.
18. Version plus ancienne de QuestieDB installée : bulle « QuestieDB x.y.z est disponible », point sur l'icône,
    « Mettre à jour QuestieDB (x.y.z) » dans le clic droit ; après la mise à jour, l'ancienne est gardée.

## Parchemin (client 0.4.0)

19. Fenêtre en parchemin foncé au contour à peine usé, sans liseré ni tache de couleur autour des textes.
20. Logo (fenêtre, barre des tâches, près de l'horloge), icônes du haut, « nouvelle version », bouton principal : couleur
    de classe du dernier perso joué ; sans réglages d'Hydre : turquoise.
21. Réglages : cases dorées, un clic coche ou décoche (et le réglage change) ; plus d'« Activé / Désactivé ».
22. Clic sur un bouton ou un lien même entre deux lettres (là où le fond est transparent) : il répond ; tirer la
    fenêtre n'importe où la déplace, le parchemin suit ; réduire, rouvrir : le parchemin part et revient avec elle.
23. Quoi de neuf : le texte défile, le parchemin reste derrière.
