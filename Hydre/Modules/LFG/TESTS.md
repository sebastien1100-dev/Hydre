# Module LFG : tests en jeu

## Rubrique « LFG » (0.7.47, docs/maquette-lfg.png)

1. Redémarrer le jeu (nouveaux fichiers et textures). Écran Modules : « LFG » activé ; la rubrique « LFG » est dans
   le menu, sous Quêtes. Couper le module : la rubrique disparaît ; le rallumer : elle revient.
2. Haut : « LFG » et sa phrase ; « Je joue » : Tank, Soins, Dégâts avec leur icône. Les rôles que la classe ne tient
   pas sont pâles et ne changent pas. Clic sur un rôle possible : liseré blanc (choisi) ou gris. Changer de perso :
   chacun garde ses rôles.
3. « Je cherche » : la liste des catégories du jeu, « Donjons » au départ. « Affiner » : menu des donjons de la
   catégorie avec leurs niveaux ; cocher deux donjons (le menu reste ouvert) : le bouton dit « Affiner · 2 » ;
   « Tous » : plus rien de coché.
4. Gauche : « Pour toi » (en vert), le trait « toi · niv. N » en couleur de classe, « Bientôt » (or), « Trop
   faciles ». Survol : nom complet, niveaux, nombre trouvé.
5. « Actualiser » : « recherche... » puis « actualisé à l'instant » ; les pastilles vertes donnent le nombre de groupes
   par donjon. Aucune erreur « action bloquée ».
6. Milieu : « Une place pour toi » : cartes des groupes (chef en couleur de classe, « il y a N min », membres,
   places libres avec l'icône du rôle attendu, annonce, « +N buff(s) avec toi » quand ta classe en apporte). Survol
   d'une carte : membres, annonce, buffs. Puis « Groupes » (grisés, « complet » ou « pas de place pour toi »), puis
   « Joueurs seuls » avec leurs rôles et « Inviter ». La molette fait défiler la colonne.
7. Clic sur un donjon à gauche : fond plus clair, seuls ses groupes au milieu, son nom dans les titres ; reclic :
   tous.
8. « Demander » : le chef reçoit le chuchotement (« Hi! Hunter 27, dps, available for Scarlet Monastery
   Graveyard. ») ; le bouton devient « Demandé » ; à droite « en attente · 0 min » en or. Le chef répond en
   chuchotant : « a répondu » en vert, sa réponse sous le nom. « vider » : plus de demandes.
9. « Mon message » : montre le message du premier donjon pour toi (ou du donjon choisi). Clic : le modèle avec
   {class} {level} {role} {dungeon} ; le changer, Entrée : gardé ; tout effacer puis Entrée : celui d'Hydre.
10. « Inviter » un joueur seul : il reçoit l'invitation ; la ligne dit « invité ». En entrant dans un groupe, « Mes
    demandes » se vide.
11. En groupe : les membres apparaissent dans « Joueurs croisés » (lieu : le donjon une fois dedans). Clic sur une
    étoile : note ; reclic sur la même : note retirée. Noter un joueur une étoile, le réinviter : message dans le
    chat.
12. « Langues » : la liste montre les langues du jeu, cochées comme sa recherche de groupe. Décocher l'anglais, puis
    « Actualiser » : plus de groupes anglais ; le bouton montre « Langues · FR ». « aucun » (en haut) : aucune case, toutes les langues cherchées ; « tout » : toutes cochées.
13. Joueurs seuls : plus de « ? » à la place d'un nom (ou presque : un « ? » restant n'a pas de bouton Inviter) ; un
   joueur dont le nom est en alphabet non latin s'affiche (carrés possibles selon la police) avec son bouton Inviter.
14. En donjon, pendant un boss, fenêtre LFG ouverte : la liste relevée avant reste juste (rien ne passe dans « Pour toi »
    avec un « ? ») ; Actualiser pendant le boss : « Annonces cachées par le jeu... » ; après le combat, Actualiser : tout revient.
15. « Demander » : le chef reçoit le message et la demande passe dans Mes demandes ; avec un modèle de message très long,
    le message part coupé proprement ; si le jeu n'envoie rien (combat de boss), message dans le chat, fenêtre de
    chuchotement ouverte vers le chef, et rien dans Mes demandes.
16. LFG ouvert juste après la connexion : catégories et donjons présents (sans /reload) ; après un niveau gagné, la
    liste des donjons suit ; aucune catégorie vide dans le menu.
17. Langues : seul le français coché : le message (aperçu et chuchotement) est en français, « en français » dessous ;
    son modèle se change à part ; une autre langue cochée en plus : retour au message anglais.
18. Nouveaux groupes : première recherche, rien de « nouveau » ; Actualiser un peu plus tard : un groupe apparu
    entre-temps pulse trois fois (halo turquoise), garde liseré et « nouveau », nombre de nouveaux à côté d'Actualiser
    et dans « Une place pour toi » ; un nouveau joueur seul a sa ligne éclairée ; Actualiser encore : plus de marque
    sur ceux déjà vus.
19. /hydre lfgauto : dans le chat, au bout de quelques secondes, « BLOQUÉE » ou « ACCEPTÉE ».
20. Double clic rapide sur « Demander » : un seul chuchotement part. En groupe sans être chef, « Inviter » : message
    « invitation impossible » dans le chat, joueur pas noté « invité » ; pareil avec un groupe de 5 plein.
21. Langues : la langue du jeu est cochée, grisée, « · toujours » ; un clic dessus ne la décoche pas ; « aucun » :
    toutes les langues ; une autre langue cochée : le bouton montre les deux codes.
22. En groupe (pas en raid) : « Ton groupe · 3 / 5 · tu es chef » à la place de « Je joue », icônes des membres avec
    leur rôle, point turquoise sous toi, places libres et « manque : ... » ; clic sur un membre : rôle suivant, clic
    droit : rôle d'origine ; pas chef : « chef : Nom » et aucun bouton « Inviter ».
23. En groupe, Actualiser : « Une place pour vous » n'a que des groupes avec assez de places et de la place pour vos
    rôles ; « Les autres » en lignes grisées avec la raison ; « Pour compléter ton groupe » : rôle manquant d'abord,
    trait vert, autres grisés (rôle déjà là, trop bas). Quitter le groupe : retour à l'affichage seul.
24. En groupe : « ton rôle : ... » sous « manque » ; clic : menu des rôles de ta classe (le tien coché) ; un autre
    choisi : ta pastille, ce qui manque et les groupes proposés suivent ; le cadre du groupe du jeu montre le nouveau
    rôle (si le jeu le permet).
25. Ton annonce : aucun donjon choisi à gauche : « Inscrire » grisé (infobulle : choisis un donjon) ; un donjon
    choisi : « Inscrire · Nom » ; clic : « en ligne », le nom du donjon dessous, bouton « Retirer » ; ton annonce
    visible dans la fenêtre de recherche du jeu ; « Retirer » : « pas en ligne ».
    En groupe sans être chef : « c'est le chef qui inscrit », sans bouton ; « Je cherche » ne chevauche pas le bloc.
26. Messages reçus : annonce en ligne, un joueur te chuchote : la fenêtre « Messages reçus · 1 » s'ouvre (donjon,
    « en ligne · X », ton groupe et ce qui manque) ; sa ligne : trait et « nouveau » (partis au survol), classe et
    niveau s'il est dans ta dernière recherche (sinon « classe inconnue » et « ? »), rôle deviné (« tank », « heal »,
    « dps »...) en vert s'il manque, son message. Il réécrit : une seule ligne, nouveau message. « Répondre » ouvre le
    chuchotement ; « Inviter » l'invite, ligne grisée « invité » ; il entre dans le groupe : la ligne part ;
    « Ignorer » retire la ligne. Mode édition : la fenêtre se déplace. « Retirer l'annonce » : la fenêtre se ferme ;
    aucun message reçu sans annonce en ligne.

## Infobulle « Inscrire » (0.7.91)

1. Page LFG ouverte quelques minutes (mises à jour toutes les 20 s), sans être inscrit : survoler « Inscrire ».
   Une seule infobulle, avec le donjon choisi ; sans donjon choisi, l'infobulle dit d'en choisir un. Changer de
   donjon : l'infobulle suit. Aucune erreur Lua.

## Rôle du druide à l'invitation (0.7.185)

1. Druide, dégâts seul coché dans LFG : « Demander à rejoindre » un groupe ; invité : il arrive en dégâts (pas en
   tank), dans le cadre du groupe et dans « Ton groupe ».
2. Cocher tank et dégâts dans LFG, puis ouvrir la recherche de groupe du jeu : les mêmes rôles y sont cochés.
3. Une classe sans tank (mage) : rien ne change. Aucune erreur Lua, aucun message « action bloquée ».

## Icônes de rôle des joueurs seuls (0.7.191, /reload)

1. En groupe, « Pour compléter ton groupe » : icônes de rôle à droite du nom, alignées d'une ligne à l'autre ; « il vous
   manque : soins », « tank déjà là » et « trop bas pour... » lisibles dessous, sans rien toucher.
2. Chef du groupe ou seul : le texte s'arrête avant « Inviter », « invité » et « nouveau ».
3. Hors groupe, « Joueurs seuls » : même présentation. Aucune erreur Lua.
4. Chef au nom long : « Ton groupe · 3 / 5 · chef : ... » coupé par des points, « Je cherche » lisible ; son nom entier
   au survol de son icône.
5. « Joueurs croisés » : quatre lignes entières à la hauteur de départ, plus si la fenêtre est allongée, jamais coupées
   en bas ; trois demandes affichées ne touchent pas « Mon message ».

## Clic droit : écrire à un joueur (0.7.192, /reload)

1. Clic droit sur une carte de groupe, une ligne grisée, un joueur seul, une demande, un joueur croisé : la ligne de
   discussion s'ouvre vers lui, rien n'est envoyé. L'infobulle dit « Clic droit : lui écrire en privé. ».
2. Nom en deux parties (« Prénom Nom ») : le nom entier est le destinataire, aucun morceau dans le message. Saisie déjà ouverte avec
   un texte commencé : elle se vide et passe à ce joueur.
3. Icônes de ton groupe : clic droit sur un autre, message ; Maj + clic, rôle du jeu ou deviné ; clic droit sur toi,
   rôle comme avant.
4. « Répondre » des messages reçus : même chose, nom entier. Ensuite, /dire, /groupe et un /lancer tapés à la main
   marchent toujours, sans message d'action bloquée.
5. Étoiles, « Inviter », « Demander à rejoindre » : toujours pareils. Aucune erreur Lua.
