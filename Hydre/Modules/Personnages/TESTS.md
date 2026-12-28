# Personnages : tests en jeu

Maquette : `docs/maquette-personnages.png`.

## 2.1 Liste des persos et bandeau (0.2.0 à 0.2.12)

**Redémarrer le jeu** (nouveaux fichiers), pas seulement /reload.

1. `/hydre` : la fenêtre s'ouvre sur « Personnages » (première rubrique du menu). En bas du menu :
   « 4 persos » ; la version « v 0 . 2 . 12 » est sous « HYDRE », en haut du menu ; pas de légende en bas de la liste.
2. Liste : le perso en jeu en haut (étiquette « E N  J E U »), les autres par niveau. Chaque ligne : icône de classe
   (coins arrondis, liseré de la couleur de classe), nom en couleur de classe, « classe · niveau · lieu · il y a… ».
3. Colonne « Niveau · XP » : la barre et le % suivent l'XP du niveau en cours (comparer avec la barre d'XP du jeu
   pour le perso en jeu ; gagner un peu d'XP : la barre avance, fenêtre ouverte).
4. Colonne « Métiers » : les deux principaux avec leur niveau, ou « aucun connu ». Colonne « Repos » : en %, « plein »
   en turquoise pour un perso reposé à 150 %. Colonne « Or » : pièces d'or (pièce jaune), ou d'argent sous 1 po.
5. Survol d'une ligne : fond légèrement éclairé et infobulle sous la ligne : or complet, joué, niveau / XP / repos,
   sacs, banque, courrier, tous les métiers ; « Clic droit : oublier ce perso » (pas pour le perso en jeu).
6. Clic droit sur un autre perso : demande de confirmation. « Non » : rien ne change. (Ne dire « Oui » que pour un perso
   supprimé ou pour essayer : il revient à sa prochaine connexion.) Clic droit sur le perso en jeu : rien.
7. Bandeau : à gauche l'icône du perso en jeu avec une lueur de sa couleur, son nom, « classe · niveau · lieu · depuis
   … ». À droite : « Trésor · 7 j » (or du compte en po, écart sur 7 jours, petite courbe), « Cette semaine » (temps
   de jeu, nombre de persos), « Repos plein » (persos pleins / persos, et le prochain : « Bière dans … »). Survol de
   chaque repère : son explication.
8. Gagner ou dépenser de l'or fenêtre ouverte : l'or du perso et le trésor suivent.
9. Écran Modules : une ligne « Personnages » (activé). La couper : la rubrique et le bandeau disparaissent tout de
   suite, la fenêtre passe à la rubrique suivante. La rallumer : tout revient.
10. Réglages : taille du texte au maximum puis au minimum : la liste et le bandeau restent lisibles.
11. (0.2.1) Infobulles (rubrique du menu, repère du bandeau, ligne d'un perso) : un fin liseré gris visible autour.
12. (0.2.3) La pièce à côté de l'or (bandeau, colonne Or) se lit comme une pièce, pas comme un point.
13. (0.2.6) Les textes gris (sous les noms, %, métiers, étiquettes des colonnes et du bandeau) se lisent sans effort.
14. (0.2.7) Sous le nom (liste et bandeau) : « niv. 12 · lieu · il y a… » (0.2.8), sans la classe ; « Marche de l'Ouest »
    sans « (Westfall) » ; l'infobulle garde la classe.
15. (0.2.9, 0.2.11) Titres du bandeau et des colonnes de la liste (« E N  J E U », « T R É S O R · 7 J »...) bien lisibles, du même gris ; (0.2.12) pareil pour les étiquettes de l'infobulle d'un perso,
    des colonnes de l'écran Modules et des sections de Réglages.
16. (0.2.10) Jouer quelques minutes, /reload : le bandeau dit toujours « depuis » le temps écoulé depuis la connexion,
    pas « depuis 0 min ».
17. Aucune erreur Lua (ouvrir, survoler, changer de rubrique, couper / rallumer le module).

## 2.2 Trésor (0.2.13)

**Redémarrer le jeu** (nouveau fichier et nouvelle texture), pas seulement /reload.

1. Menu : « Trésor » sous « Personnages » ; infobulle : « Trésor : l'or du compte... ».
2. En haut : « Or du compte » en pièces (or, argent, cuivre : vraies pièces avec un rebord, pas des points) ;
   comparer avec `/hydre donnees`. « Sur 30 jours » : l'écart (vert si gain) ou « sans changement ».
   « Au courrier » : l'or joint aux lettres pas retirées, « chez N perso(s) », ou « aucun or à retirer ».
3. Période : cliquer « 7 j », « 30 j », « 60 j » : la choisie passe en blanc soulignée ; le titre « Sur N jours »,
   la courbe et la colonne de l'écart suivent. /reload : la période choisie est gardée.
4. Courbe : repères en pièces d'or à gauche, dates en bas (début, milieu, « aujourd'hui »), léger voile vert dessous.
   L'historique ne commence qu'avec Hydre : une phrase sous la courbe dit depuis quel jour l'or est relevé.
5. Survol de la courbe : un trait vertical et un point suivent la souris ; infobulle « mer. 19/11 » avec l'or ce
   jour-là et l'écart sur la veille.
6. Par personnage : du plus riche au plus pauvre ; part du compte (barre dorée et %), écart sur la période, or.
7. Gagner ou dépenser de l'or, rubrique ouverte : l'or du compte, la courbe (aujourd'hui) et la ligne du perso suivent.
8. Colonne Or de la rubrique Personnages et bandeau du haut : les pièces sont les nouvelles pièces.
9. Couper le module Personnages : les deux rubriques disparaissent ; le rallumer : elles reviennent.
10. Aucune erreur Lua (changer de période, survoler la courbe, changer de rubrique).

## 2.3 Inventaire (0.2.15)

**Redémarrer le jeu** (nouveau fichier et nouvelle texture), pas seulement /reload.

1. Menu : « Inventaire » sous « Trésor » ; infobulle : « Inventaire : chercher un objet sur tout le compte... ».
2. Sans texte : « N objets », tous les objets du compte par nom ; icône du jeu avec un liseré de la couleur de sa
   qualité (blanc, vert, bleu...), nom dans cette couleur, « Chez qui » (perso en couleur de classe et sa quantité),
   « Où » (pastilles « sacs », « banque », « porté », « courrier », à la suite, la première toujours au même
   endroit), total à droite. Objet chez beaucoup de persos : les noms qui tiennent en entier, puis « +N » gris
   (jamais de nom coupé) ; l'infobulle les donne tous. La molette fait défiler la liste.
3. Champ de recherche : loupe et « Chercher un objet sur tout le compte » en gris ; un clic : liseré turquoise.
   Taper « cuir » : la liste se réduit à chaque lettre, « N objets · « cuir » ». « CUIR » ou « etoffe » (sans
   accent) trouvent aussi. La croix efface ; Échap ou Entrée quittent le champ (les touches du jeu reviennent).
4. Un texte qui ne trouve rien : « Aucun objet connu ne contient « xyz ». ».
5. Où : « Tout », « Sacs », « Banque », « Porté », « Courrier » : le choix passe en blanc souligné, la liste et
   les quantités suivent. /reload : le choix est gardé.
6. Comparer un objet avec `/hydre objet <nom>` : mêmes persos, mêmes quantités.
7. Survol d'un objet : infobulle Hydre (chez qui, détail par endroit, « Compte » total ; « Banque de X relevée il y a
   ... » si la banque d'un perso qui l'a n'a pas été ouverte depuis plus d'une heure), et à sa droite l'infobulle du
   jeu (caractéristiques). Les deux disparaissent quand la souris part.
8. Ramasser, vendre ou détruire un objet, rubrique ouverte : la ligne suit.
9. Couper le module Personnages : les trois rubriques disparaissent ; le rallumer : elles reviennent.
10. Aucune erreur Lua (taper vite, effacer, changer d'endroit, faire défiler, survoler).
11. /hydre demo, fenêtre ouverte : bandeau, liste, Trésor, Inventaire montrent des persos inventés (même classe,
    toujours les mêmes noms) ; les autres rubriques aussi ; /hydre demo encore : vos persos reviennent.
12. /hydre captures, souris hors de la fenêtre : chaque rubrique s'ouvre à son tour, une capture par rubrique (dans
    _forever_\Screenshots), puis retour à la rubrique de départ et à vos persos. /reload, puis
    python tools/export_shots.py "<...>\SavedVariables\Hydre.lua" : la fenêtre seule dans captures/.
13. Inventaire : glisser un objet d'un sac dans le champ de recherche : il retourne dans le sac, une pastille
    (icône, nom à la couleur de qualité, petite croix) apparaît et la liste ne montre que lui. En glisser deux
    autres : trois pastilles, trois objets. Glisser le même deux fois : une seule pastille.
14. Croix d'une pastille (infobulle « Retirer de la recherche ») : la pastille part, la liste suit. Taper du texte
    après les pastilles : les objets qui le contiennent s'ajoutent. Retour arrière sur un champ vide : la dernière
    pastille part. Grande croix à droite : tout est effacé.
15. Beaucoup d'objets glissés : « +N » à la fin, son infobulle nomme les autres ; il reste de la place pour taper.
16. Survoler un objet de l'Inventaire : une seule carte sous son nom (docs/maquette-infobulles.png) : icône, nom à la
    couleur de qualité, ligne courte (pièce d'équipement : « type · emplacement · niveau N », sans répéter la ligne
    « Pieds  Cuir » du jeu) ; lignes du jeu aux couleurs adoucies (effets en vert pastel) ; prix de vente en pièces ;
    sous un trait : « CHEZ QUI », un perso par ligne avec ses endroits à droite, « Compte » et le total, l'âge de la
    banque. Plus de deuxième infobulle à côté.
17. Même carte ailleurs (maître de classe, Repaire, Savoir-faire) : en-tête avec icône, lignes d'Hydre sous un trait.
18. Ouvrir Trésor ou une autre rubrique, fermer Hydre (croix, Échap, /hydre, bouton de minicarte) puis la rouvrir :
    on arrive sur Personnages (0.7.15). Pareil après un /reload.
19. Survoler des objets de qualités différentes (blanc, vert, bleu) : le contour de la carte a la couleur adoucie
    de la qualité (0.7.16). Un talent (Progression) : contour gris.
20. Trésor, avec un perso qui garde l'or (Rangement) : 4e repère « Centralisé » (+ montant reçu sur la période,
    « chez X · N renvoyés ») ; il suit la période (7 j, 30 j, 60 j) ; absent sans perso central ou Rangement coupé
    (0.7.35).
21. Colonne « Réparations » (0.7.144) : le perso en jeu montre le coût en pièces et la durabilité de son objet le plus
    abîmé ; abîmer l'équipement (mort, combat) : la valeur suit dans la seconde. Chez un marchand qui répare, tout
    réparer : « rien à réparer ». Moins de 50 % : en or ; moins de 25 % : en rouge. Deux persos à réparer : le plus
    abîmé porte « LE PLUS ABÎMÉ » à côté du nom (pas avec un seul). Un perso pas encore relevé : « - ». Infobulle du perso : ligne « Réparations ».
22. Bandeau « Composants » (0.7.156, avec Auctionator) : repère entre Trésor et Cette semaine : valeur en or et
    nombre d'objets d'artisanat du compte (sacs, banque, courrier) ; rien ne se chevauche, nom du perso en jeu coupé
    avant le Trésor s'il est long. Survol : les plus chers (quantité, valeur), par perso, objets sans prix, âge du
    relevé. Auctionator coupé (et /reload) : trois repères comme avant.
23. Inventaire et Auctionator (0.7.157) : survoler un objet vendable (Étoffe de lin) : lignes « Prix HV (Auctionator) »
    et « Vente estimée » (prix x total du compte, en or) ; un objet lié ou jamais vu à l'HV : « pas de prix », pas
    d'estimation ; un seul exemplaire : pas de « Vente estimée ». Auctionator coupé : aucune de ces lignes.
24. Barre de niveau (0.7.163) : la part de repos est en bleu hachuré, après l'XP faite ; bien visible sur un
    chaman (barre bleue) comme sur les autres classes.
25. Repos en bleu (0.7.164) : « plein » dans la colonne Repos et « +1 niv. » sous la barre de niveau en bleu.

## Rappels du compte, cloche du bandeau (0.7.177, redémarrer le jeu : nouvelle texture)

1. Ouvrir Hydre : une cloche après le nom du perso en jeu, avec le nombre de rappels dans une pastille (rouge si
   un courrier expire dans moins d'un jour ou si des sacs sont pleins, or sinon). Aucun rappel : pas de cloche.
2. Survol : les rappels rangés par sorte (courrier, sacs, talent, repos, métier), le perso en couleur de classe et
   le détail à droite.
3. Clic : un panneau sous la cloche. Clic sur une ligne : la rubrique qui va avec (Rangement, Leveling,
   Personnages, Métiers) ; rubrique d'un module coupé : rien ne s'ouvre. La croix ou un 2e clic le ferment.
4. Réglages du panneau : décocher une sorte la retire ; seuils du courrier (1 à 7 j) et des sacs (1 à 10 cases) ;
   « Seulement le perso en jeu » ; le nombre de la pastille suit.
5. Un perso avec des points de talent à placer : se connecter avec lui, puis avec un autre : il apparaît dans
   « Talent à placer ». Placer les points : le rappel disparaît.
6. Arrivée en jeu (pas un /reload) : quelques secondes après, une ligne « Hydre : 5 rappel(s), ... » dans le chat
   (coupée par « Le dire dans le chat à la connexion »). Aucune erreur Lua.
