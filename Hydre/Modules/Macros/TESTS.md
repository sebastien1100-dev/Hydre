# Macros : tests en jeu

1. Rubrique « Macros » dans la section Interface, sous « Buffs et auras » ; titre « Macros de <perso> · N / 18 ».
2. À gauche : les sorts du grimoire (pas les passifs), un par nom, rang et « ami » / « ennemi » dessous ; la
   recherche filtre ; molette pour défiler ; survol : infobulle du sort.
3. Clic sur un sort de soin : au milieu son icône, « sort d'ami », les cibles Survol, Cible, Focus (coupé), Soi-même ;
   l'aperçu montre « /cast [@mouseover,help,nodead][help,nodead][@player] Sort ». Couper une cible, changer l'ordre
   (flèches) : les numéros et l'aperçu suivent. Sort d'attaque : pas de ligne « Soi-même ».
4. Nom proposé (« Soins rapides survol » coupé à 16) ; on peut le changer. « Créer la macro » : message dans le chat,
   la macro est dans la fenêtre des macros du jeu (onglet du perso), avec l'icône du sort ; elle marche (survol d'un
   allié, sinon la cible, sinon toi).
5. À droite : la macro créée, ses cibles ; « modifier » la recharge au milieu (bouton « Enregistrer », lien
   « nouvelle ») ; enregistrer change la macro du jeu. « supprimer » puis « sûr ? » : supprimée du jeu et de la liste.
6. En combat : bouton grisé (infobulle : pas en combat). 18 macros prises : bouton grisé. Nom déjà pris : message.
7. Macro supprimée dans la fenêtre du jeu : elle disparaît de la liste d'Hydre. Module coupé : rubrique partie.
8. Plusieurs sorts (0.7.86) : un sort choisi, Maj + clic sur un autre (ou « + ajouter un sort » puis clic) : il
   s'ajoute avant le sort principal, le grand en-tête devient une liste ; ^ / v changent l'ordre, « retirer » l'enlève.
   Aperçu : « #showtooltip <sort principal> », une ligne /cast par sort (mêmes cibles pour un sort du même genre, sans
   condition pour un sort sans cible). Trois sorts au plus. Créer : un appui lance la transe puis le sort (exemple :
   Focalisation intérieure + Soins rapides) ; à droite « + 1 sort(s) » ; « modifier » recharge les sorts dans l'ordre.
9. Améliorer (0.7.87) : à droite, « Autres macros » (celles du perso pas créées par Hydre), « N idée(s) » ou « rien à
   améliorer ». « améliorer » : au milieu, le titre devient « Améliorer », texte actuel, propositions (interrupteurs),
   texte après. Une macro « /cast Charge(Rang 2) » d'un guerrier : icône, survol puis cible, attaque auto proposés,
   meilleur rang coupé. Écrire dans la case : « texte écrit à la main », erreurs dessous (essayer « /cats », un sort
   mal écrit, « [hram] », un crochet oublié). « Enregistrer » : la macro du jeu change, même nom, même icône.
   Clic sur un sort à gauche ou « annuler » : retour à « Nouvelle macro ».

## Même nom qu'une macro du compte (0.7.93)

1. Dans le jeu (/macro, onglet du compte), créer une macro générale portant le même nom qu'une macro créée par
   Hydre (ex. « Soins+ »), avec un autre texte. Dans Hydre, modifier la macro puis l'enregistrer : seule la macro
   du perso change, celle du compte garde son texte. Glisser la macro de la liste : c'est celle du perso.
   Supprimer : la macro du compte reste.

## Garder les macros dans Hydre, case « dans le jeu » (0.7.95, docs/maquette-macros-garder-a.png)

1. En haut de « Créées par Hydre » : « Dans le jeu N / M places » (M = 18 moins les autres macros du perso). Toutes
   les macros d'Hydre sont cochées.
2. Une macro posée sur une barre : la décocher. Message « retirée du jeu » ; elle disparaît de /macro et de la barre ;
   son nom passe en gris, elle reste dans la liste. On ne peut plus la glisser (infobulle).
3. La recocher : recréée avec le même texte et la même icône (vérifier dans /macro) ; la reposer sur la barre.
4. Remplir les 18 places, puis créer une nouvelle macro : « gardée dans Hydre, décochée ». Les cases décochées sont
   grisées ; un clic dit qu'il n'y a plus de place.
5. Modifier une macro décochée puis « Enregistrer » : changée dans Hydre seulement ; la recocher : la nouvelle
   version est créée. Supprimer une macro décochée : elle quitte la liste.
6. Plus de 11 macros : « molette · N de plus » ; la molette sur la liste fait défiler. En combat : rien ne change
   (message). Aucune erreur Lua.
