# HydreUI : tests en jeu

## Noyau

1. Au lancement du jeu, HydreUI est dans la liste des addons ; aucune erreur à la connexion.
2. `/hui liste` : « aucun élément retouché pour l'instant. »
3. `/hui version` : « version 0.2.0 ».
4. `/hui aide` : la liste des commandes ; `/hui on minicarte` : « élément inconnu ».
5. Hydre coupé dans la liste des addons : HydreUI se charge seul, sans erreur (et inversement).

## Fenêtre (0.2.0, docs/maquette-ui-cadres-reglages.png)

1. `/hui` (ou `/hydreui`) ouvre la fenêtre ; `/hui` de nouveau, Échap ou la croix du coin haut droit la ferment.
2. Menu de gauche : logo turquoise, « H Y D R E  U I » (UI en gris), « Éléments » en blanc avec le point turquoise.
3. Titre « Éléments » et sa phrase dessous ; colonnes « ÉLÉMENT » / « ÉTAT » ; phrase « Aucun élément pour
   l'instant... ».
4. Survol de « Éléments » dans le menu : infobulle. Survol de la flèche recharger : infobulle ; clic : /reload.
5. Fenêtre glissée ailleurs, /reload, `/hui` : elle revient à la même place. `/hui centrer` : au milieu.
6. En combat : `/hui` ouvre et ferme la fenêtre sans erreur ; la flèche recharger est grisée.
7. Textes en police Inter (pas la police du jeu) ; Hydre ouvert en même temps : les deux fenêtres marchent.

## Relevé /hui vie (0.2.1)

1. Hors combat, une cible choisie : `/hui vie` écrit dans le chat toi, ta cible et sa cible (vie, ressource,
   calculs, barre), puis « fin du relevé ».
2. En combat contre un monstre ciblé : `/hui vie` de nouveau, sans erreur.
