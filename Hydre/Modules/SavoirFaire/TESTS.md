# Savoir-faire : tests en jeu

## 4.1 Page des métiers (0.4.6)

**Redémarrer le jeu** (nouveaux fichiers), pas seulement /reload.

1. Écran Modules : « Savoir-faire » (activé). Menu : « Savoir-faire » sous « Progression ».
2. À gauche, « Métiers du compte » : les métiers pratiqués d'abord (« N perso(s) · meilleur niveau »), puis les
   autres en gris (« aucun »). Clic : le métier devient blanc avec un point turquoise.
3. Fiche : icône, nom, « N recette(s) connue(s) sur le compte ». « Qui pratique » : chaque perso (couleur de classe),
   barre et « 96 / 150 », palier (Compagnon...) ; dessous « palier suivant : Expert dès 125 » (turquoise quand il est
   disponible).
4. Avant toute ouverture du métier : « Recettes pas encore relevées... ». Ouvrir la fenêtre du métier avec un perso :
   les recettes apprises apparaissent, avec « gris à N » et les persos qui les connaissent (point orange / jaune /
   vert / gris selon la difficulté pour ce perso).
5. Recherche : taper « bronze » : la liste se réduit. « Font monter » : seulement les recettes encore orange, jaunes
   ou vertes pour au moins un perso. Molette : la liste défile.
6. Survol d'une recette : infobulle de l'objet fabriqué.
7. Ouvrir le métier d'un autre joueur par un lien : rien n'est enregistré pour vos persos.
8. Couper le module : la rubrique disparaît ; le rallumer : les recettes relevées sont gardées.
9. Aucune erreur Lua (ouverture des métiers, recherche, filtres, changement de métier).

## 4.1b Catégories (0.4.11)

1. Ouvrir la fenêtre d'un métier, puis Hydre : dans « Toutes », un titre gris par catégorie (dans l'ordre de la
   fenêtre du métier), les recettes de la plus haute à la plus basse dans chaque catégorie.
2. Un métier pas rouvert depuis 0.4.11 : ses recettes sont sous « Autres ».
3. « Font monter » : pas de titres, de la plus haute à la plus basse.
4. Recherche dans « Toutes » : seuls les titres des catégories qui gardent une recette restent.

## 4.2 Fabricables (0.4.13)

1. Avant de rouvrir le métier : « Fabricables » dit « Composants pas encore relevés... ».
2. Ouvrir la fenêtre du métier (Forge), puis Hydre, onglet « Fabricables » : d'abord les recettes possibles
   (« N possible(s) » en turquoise), puis celles où il manque 1 ou 2 composants (en gris).
3. Sous chaque recette, ses composants « a / il faut » : blanc (assez chez le perso), or (sur le compte, chez un
   autre perso), gris (il en manque). Vérifier un nombre avec l'Inventaire.
4. Survol d'un composant : infobulle de l'objet, puis la phrase d'état et chez qui il est.
5. Survol de l'onglet « Fabricables » : explication des couleurs.
6. Déplacer un composant (sac » banque, courrier) : les nombres suivent.
7. Recherche dans « Fabricables » ; molette ; retour à « Toutes » : lignes normales, sans composants.
