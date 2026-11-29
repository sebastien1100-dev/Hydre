# Hydre : notes de version

La plus récente en premier. Phrases courtes, du point de vue du joueur.

## 0.2.19 · 29/11/2026

- Inventaire : quand trop de persos ont le même objet, « Chez qui » montre ceux qui tiennent en entier puis « +N »
  pour les autres (tous dans l'infobulle), au lieu de couper un nom.

## 0.2.18 · 29/11/2026

- Inventaire : « Chez qui » ne montre plus que les persos et leur quantité ; une nouvelle colonne « Où » montre
  des pastilles « sacs », « banque », « porté », « courrier », à la suite les unes des autres.

## 0.2.17 · 29/11/2026

- Inventaire : l'infobulle de l'objet est maintenant celle d'Hydre (même aspect que celle du jeu), qu'une autre
  extension ne peut plus envoyer en haut à droite de l'écran ; elle s'ouvre à droite du détail d'Hydre.

## 0.2.16 · 29/11/2026

- Inventaire : l'infobulle du jeu s'ouvre à droite de celle d'Hydre, et non plus en haut à droite de l'écran.

## 0.2.15 · 29/11/2026

- Nouvelle rubrique « Inventaire » : chercher un objet sur tout le compte, en tapant une partie de son nom
  (majuscules et accents ignorés) ; sans texte, tous les objets du compte.
- Pour chaque objet : chez quel perso, combien et où (sacs, banque, porté, courrier), et le total du compte.
- Choix de l'endroit : tout, sacs, banque, porté ou courrier (gardé d'une fois sur l'autre).
- Au survol : le détail par perso, l'âge du relevé de la banque, et l'infobulle du jeu avec les caractéristiques.

## 0.2.14 · 29/11/2026

- Trésor : le pourcentage de la part du compte ne touche plus « sans changement » (barre plus courte, colonne
  de l'écart décalée à droite).
- Trésor : les repères de la courbe s'écrivent « 22,5 » au lieu de « 22.5 ».

## 0.2.13 · 29/11/2026

- Nouvelle rubrique « Trésor » : l'or du compte en pièces d'or, d'argent et de cuivre, ce qu'il a gagné ou perdu
  sur 7, 30 ou 60 jours, et l'or qui attend au courrier.
- Une courbe montre l'or du compte jour après jour ; au survol, le jour, l'or et l'écart sur la veille.
- Pour chaque perso : sa part de l'or du compte, son gain ou sa perte sur la période, son or.
- Les montants sont suivis de vraies petites pièces (avec un rebord) au lieu de ronds, partout dans Hydre.

## 0.2.12 · 29/11/2026

- Toutes les étiquettes d'Hydre sont plus claires : colonnes et sections des écrans Modules et Réglages, étiquettes de
  l'infobulle d'un perso.

## 0.2.11 · 29/11/2026

- Titres des colonnes de la liste des persos plus clairs, comme ceux du bandeau.

## 0.2.10 · 29/11/2026

- Correction : après un /reload, le bandeau affichait « depuis 0 min ». Le temps compte maintenant depuis la vraie
  connexion du perso.

## 0.2.9 · 29/11/2026

- Titres du bandeau du haut (« En jeu », « Trésor · 7 j »...) plus clairs, pour mieux les lire.

## 0.2.8 · 29/11/2026

- Sous le nom d'un perso : « niv. 12 » au lieu de « niveau 12 ».

## 0.2.7 · 29/11/2026

- Sous le nom d'un perso (liste et bandeau), la classe n'est plus écrite : l'icône la montre déjà. La ligne se lit
  « niveau 18 · Hurlevent · il y a 2 h ».
- Le lieu n'a plus sa partie entre parenthèses : « Marche de l'Ouest » au lieu de « Marche de l'Ouest (Westfall) ».

## 0.2.6 · 29/11/2026

- Textes gris plus clairs (texte secondaire, texte discret, étiquettes) : ils se lisent mieux sur le fond sombre.

## 0.2.5 · 29/11/2026

- La version d'Hydre est affichée sous le titre, en haut du menu ; le bas du menu garde le nombre de persos.

## 0.2.4 · 29/11/2026

- Bas du menu : « 4 persos » au lieu de « 4 personnages », qui touchait le trait du menu.

## 0.2.3 · 29/11/2026

- La pièce à côté des montants (bandeau, colonne Or) est plus grosse et centrée sur le chiffre : on ne la prend plus
  pour un point.

## 0.2.2 · 29/11/2026

- La légende en bas de la rubrique « Personnages » est retirée : la liste prend la place.

## 0.2.1 · 29/11/2026

- Les infobulles d'Hydre ont un fin liseré gris bien visible autour.

## 0.2.0 · 29/11/2026

Premier module : Personnages.

- Nouvelle rubrique « Personnages » : tous vos persos sur une ligne chacun, le perso en jeu en haut. Pour chacun :
  icône de classe, niveau et XP du niveau en cours, métiers principaux, repos, or.
- Au survol d'un perso : tout ce qu'Hydre sait de lui (or, temps joué, sacs, banque, courrier, tous les métiers).
- Clic droit sur un perso : l'oublier (après confirmation), par exemple s'il a été supprimé.
- Le bandeau du haut montre le perso en jeu, l'or du compte et son évolution sur 7 jours, le temps de jeu de la
  semaine, et combien de persos sont au repos plein (avec le prochain à l'être).
- Le bas du menu indique le nombre de persos du compte.
- Les modules d'essai du mode développeur sont retirés.

## 0.1.13 · 29/11/2026

- Hydre retient les métiers de chaque perso et leur niveau (principaux et secondaires) ; `/hydre donnees` les affiche.

## 0.1.12 · 29/11/2026

- `/hydre objet` ne tient plus compte des accents ni des majuscules : « etoffe » trouve « Étoffe de lin ».

## 0.1.11 · 29/11/2026

- Hydre retient le courrier de chaque perso (à chaque passage à la boîte aux lettres) : objets, or, lettre qui
  expire le plus tôt. `/hydre donnees` l'affiche, `/hydre objet` trouve aussi les objets au courrier.
- Un courrier envoyé à un autre de vos persos lui est compté tout de suite, sans attendre qu'il ouvre sa boîte.

## 0.1.10 · 29/11/2026

- `/hydre objet` accepte aussi un objet glissé dans le chat (Maj-clic sur l'objet).

## 0.1.9 · 29/11/2026

- Hydre retient le contenu des sacs, de la banque (à chaque passage à la banque) et l'équipement de chaque perso.
- `/hydre objet <nom>` : combien vous en avez, sur quels persos et où (sacs, banque, porté).
- `/hydre donnees` indique les places libres des sacs et de la banque.

## 0.1.8 · 29/11/2026

- Correction : en quittant un perso, son or, son XP et son repos étaient remis à 0 (et son niveau baissé d'un). Ils
  restent maintenant tels qu'ils étaient en jeu.

## 0.1.7 · 29/11/2026

- Chaque perso est rangé sous son nom complet : deux persos au même prénom ne se mélangent plus. La fiche déjà
  enregistrée sous le prénom seul est reprise automatiquement.

## 0.1.6 · 29/11/2026

- Le nom complet du perso (« Prénom Nom ») est retenu et affiché quand le jeu le donne.
- `/hydre donnees` n'affiche plus « () » quand le royaume est vide.
- Nouvelle commande `/hydre nom` : les noms et le royaume que le jeu donne pour le perso connecté.

## 0.1.5 · 29/11/2026

- Correction : `/played` ne s'affichait plus. Hydre ne demande plus le temps de jeu tout seul : il retient celui du
  dernier `/played` que vous tapez.

## 0.1.4 · 29/11/2026

- Hydre retient maintenant chacun de vos persos : niveau, expérience, repos, or (jour après jour), lieu, temps de jeu.
- `/hydre donnees` affiche ce résumé dans le chat.

## 0.1.3 · 29/11/2026

- Case de valeur des curseurs : fond gris foncé au lieu de noir ; nouvelle correction de l'affichage du nombre de l'échelle.

## 0.1.2 · 29/11/2026

- Correction : la case de l'échelle affichait seulement « % » sans le nombre.

## 0.1.1 · 29/11/2026

- Les boutons discrets (« Recentrer ») passent à la couleur d'Hydre au survol.

## 0.1.0 · 29/11/2026

Le noyau d'Hydre est complet.

- Écran « Réglages » : taille du texte (10 à 18, en direct), échelle de la fenêtre (60 à 140 %), position verrouillée,
  bouton « Recentrer », bouton de minicarte.
- Curseurs : on peut glisser ou taper la valeur dans la case.
- Bouton de minicarte aux trois cous : clic pour ouvrir ou fermer, glisser pour le déplacer.

## 0.0.9 · 29/11/2026

- Fond ramené à 5 % plus clair que l'original (10 % faisait trop gris).

## 0.0.8 · 29/11/2026

- Fond de la fenêtre et des infobulles 10 % plus clair ; traits et textes gris éclaircis d'autant pour rester lisibles.

## 0.0.7 · 29/11/2026

- Les icônes du coin (recharger, fermer) passent à la couleur d'Hydre, blanches au survol.
- Un changement qui attend un rechargement est signalé par un petit point sur la flèche.
- La version, en bas du menu, est plus lisible.

## 0.0.6 · 29/11/2026

- Écran « Modules » : chaque module avec sa description et un interrupteur Activé / Désactivé.
- Un module coupé ne charge rien et sa rubrique quitte le menu, tout de suite.
- Un module qui demande un rechargement porte l'étiquette « /reload » ; tant que le changement attend, la flèche du
  coin est turquoise et l'écran dit ce qui va changer.
- En mode développeur, deux modules d'essai permettent de tout vérifier.

## 0.0.5 · 29/11/2026

- Les infobulles d'Hydre prennent le style Hydre : police Inter, fond sombre, fin liseré. Celles du jeu ne changent pas.

## 0.0.4 · 29/11/2026

- La fenêtre Hydre s'ouvre avec `/hydre` : menu à gauche, bandeau en haut (rempli plus tard), au style de la maquette.
- Rubriques « Modules » et « Réglages » (leurs écrans arrivent bientôt), avec une infobulle en clair.
- Fermer : Échap, `/hydre` ou la croix en haut à droite. Recharger l'interface : la flèche circulaire à côté (grisée
  pendant un combat).
- La fenêtre se déplace à la souris et retrouve sa place et sa dernière rubrique à la connexion suivante.

## 0.0.3 · 29/11/2026

- Hydre a son logo, visible dans la liste des addons.
- Thème Hydre en place : couleurs pastel, police Inter (fine, avec tous les accents), icônes de classe à coins arrondis.
  Pas encore de fenêtre : un aperçu du thème est disponible en mode développeur (`/hydre dev`, puis `/hydre apercu`).
- Police Inter : © The Inter Project Authors, licence SIL Open Font License 1.1 (fichier `Media/Fonts/OFL.txt`).

## 0.0.2 · 29/11/2026

- Hydre parle aussi anglais : sur un jeu en anglais (ou toute autre langue que le français), les textes s'affichent en
  anglais.

## 0.0.1 · 29/11/2026

- Première pierre : Hydre se charge en jeu.
- Commande `/hydre` (ou `/hy`) : `aide`, `version`, `dev`. La fenêtre arrive bientôt.
- Les réglages du compte et du perso sont gardés d'une session à l'autre.
