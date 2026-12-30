# Repaire : tests en jeu

## 5.1 Trier (0.5.1)

**Redémarrer le jeu** (nouveaux fichiers), pas seulement /reload.

1. Écran Modules : « Repaire » (activé). Menu : « Repaire » sous « Savoir-faire ».
2. En haut : « Sacs · tout le compte » (cases libres / total), « Le plus plein » (en or à 5 cases ou moins),
   « Banque à revoir » (persos dont la banque n'a pas été ouverte depuis 30 jours ou jamais).
3. Par perso (le plus plein d'abord) : barre et « N libre(s) / total » des sacs et de la banque, dernière visite
   à la banque (« il y a 3 j ») ou « jamais ouverte » en or. Molette si beaucoup de persos.
4. « Trier mes sacs » : les sacs se rangent (pas d'action bloquée).
5. « Trier la banque » : grisé sans banque ouverte (infobulle) ; chez le banquier : la banque se range.
6. En combat : boutons grisés.
7. Couper le module : la rubrique disparaît.
8. Aucune erreur Lua.

## 5.2 Ranger en banque (0.5.11)

**Redémarrer le jeu** (nouveaux fichiers Stash.lua et StashUI.lua).

1. Rubrique Repaire : « Perso banque / HV » (menu déroulant : aucun, persos du compte) ; choisir un perso.
2. Ouvrir la banque : panneau « Hydre · ranger en banque » collé à gauche de la banque (EllesmereUI ou jeu).
3. « En banque · vos métiers : Forge, Minage » : seulement les composants de ces métiers ; « À envoyer » : groupes par
   perso (son métier), et le perso banque / HV pour ce dont personne ne se sert.
4. « Ranger N pile(s), puis trier » : dépôt en banque (pas d'action bloquée), puis banque et sacs triés ; message.
5. Interrupteur « Ranger tout seul... » : à la prochaine ouverture de la banque, tout se fait seul.
6. Clic droit sur un objet : gardé sur moi ; il n'est plus rangé ; clic droit à nouveau : rangé de nouveau.
7. Banque pleine : le rangement s'arrête, message.
8. Fermer la banque : le panneau se ferme. Aucune erreur Lua.

## 5.2b À recevoir (0.5.12)

1. Rubrique Repaire : onglets « Place » et « À recevoir » en haut à droite ; « Place » : l'écran d'avant (sans le
   perso banque / HV).
2. À recevoir : une ligne par métier du compte, « Reçu par » (menu : persos qui pratiquent ce métier, avec leur
   niveau ; le plus haut par défaut), « N objet(s) · M » ou « rien ». Dernière ligne : « Personne ne s'en sert » et le
   perso banque / HV.
3. Changer le receveur d'un métier : les nombres changent ; le panneau « ranger en banque » suit (ouvrir la banque).
4. Clic sur une ligne : à droite, ses objets, quantité, et chez qui (« Bière (sacs 20) »).
5. Secourisme : « le tissu dont la Couture n'a plus besoin » ; le tissu va au couturier selon son plan, le surplus
   au secouriste (vérifier avec un couturier qui a déjà ouvert sa fenêtre de métier).
6. Aucune erreur Lua.

## 5.3 Envoyer au courrier (0.5.22)

**Redémarrer le jeu** (nouveau fichier MailUI.lua).

1. Ouvrir une boîte aux lettres avec des composants à envoyer : panneau « Hydre · envoyer » collé à droite (rien
   dans la fenêtre du jeu). Rien à envoyer : pas de panneau.
2. Une partie par destinataire (couleur de classe, métiers ou « banque / HV », nombre de lettres), ses objets ;
   frais de port, votre or.
3. « Envoyer N lettre(s), puis trier » : les lettres partent (message), les sacs se trient ; les objets arrivent
   dans la boîte des autres persos.
4. Plus de 12 piles pour un perso : plusieurs lettres.
5. Interrupteur « Envoyer tout seul » : à la prochaine ouverture, tout part seul.
6. Objets gardés sur moi (clic droit dans le panneau de la banque) et objets liés : jamais envoyés.
7. Aucune erreur Lua.

## 5.4 Récupérer : panneau de la banque (0.7.18)

**Redémarrer le jeu** (nouveau fichier Modules/Repaire/FetchUI.lua), pas seulement /reload.

1. Préparer une récupération (métier ouvert, onglet Composants, icône « récupérer ») sur un perso qui a de ces
   composants dans sa banque. Ouvrir sa banque : panneau « HYDRE · À RÉCUPÉRER » collé à DROITE de la banque
   (« Ranger en banque » reste à gauche) : « Pour Travail du cuir (monter à 75) », les objets à sortir avec leur
   nombre, « AILLEURS » (ce qu'un autre perso enverra, ce qui attend au courrier), la place dans les sacs.
2. « Tout sortir » : les piles passent dans les sacs une à une ; une pile plus grosse que ce qu'il faut est coupée
   (le reste reste en banque) ; message « N pile(s) sortie(s) de la banque. » ; le panneau dit ensuite « Tout ce
   qu'il faut est sorti de la banque. », bouton grisé.
3. « Ranger, puis trier » (ou rangement tout seul) : ces composants ne retournent pas en banque.
4. Sacs pleins : message « Sacs pleins... » ; faire de la place, « Tout sortir » reprend.
5. Banque d'un perso sans récupération, ou rien à sortir : pas de panneau. Fermer la banque : le panneau se ferme.
6. Clic droit sur l'icône « récupérer » (annuler), banque ouverte : le panneau disparaît.
7. Aucune erreur Lua, pas d'« action bloquée ».

## 5.5 Récupérer : envoi par courrier (0.7.21)

/reload suffit.

1. Préparer une récupération où un autre perso doit envoyer des composants (fenêtre du trajet : son bloc « Envoyer
   à X »). Se connecter sur ce perso.
2. Composants dans sa banque : à la banque, panneau « À RÉCUPÉRER » à droite, « À envoyer à X (Travail du cuir) » ;
   « Tout sortir » ne sort que ce qu'il faut envoyer. La ligne « Sortir de la banque » de la fenêtre se coche.
3. À la boîte aux lettres : panneau d'envoi, un titre « X · récupérer pour Travail du cuir · 1 lettre(s) » avec les
   objets et leur nombre exact. « Envoyer » : une pile plus grosse que ce qu'il faut est d'abord coupée dans une case
   libre des sacs (on la voit apparaître), puis la lettre part avec le nombre EXACT (56, pas 60) ; le reste reste
   dans les sacs. Sans case libre : message, rien ne part. La ligne « Envoyer à X » de la fenêtre se coche.
4. « Ranger, puis trier » sur ce perso avant l'envoi : ces composants restent dans les sacs ; ils ne partent pas non
   plus vers un autre perso dans les lettres de Repaire.
5. Sur le perso qui reçoit : relever le courrier, la ligne se coche.
6. Aucune erreur Lua, pas d'« action bloquée », pas d'objet resté collé au curseur.
7. Fenêtre du trajet : une étape faite passe en vert (rond coché, « fait » à droite), message « Récupération :
   « Envoyer à X » fait (...). » dans le chat ; le bloc du perso qui a tout envoyé : « FAIT » en vert.
8. Sur un perso de la récupération, relever un courrier qui contient des composants : le trajet se refait dans la
   seconde (ce perso envoie davantage si besoin, un autre qui n'a plus rien à faire passe à « FAIT » ou disparaît) ;
   les étapes déjà faites restent cochées, sans nouveau message dans le chat.
9. Ouvrir ses sacs (touche B ou un sac seul) sur un perso de la récupération : le trajet se refait aussi, une seule
   fois ; pas d'erreur, pas d'« action bloquée », même en combat.
10. Ouvrir la banque sur un perso de la récupération : le trajet se refait une fois, juste après l'ouverture (pas
    à chaque objet sorti) ; « Tout sortir » va jusqu'au bout.

## 5.6 Récupérer : relever le courrier (0.7.22)

Redémarrer le jeu (nouveau fichier).

1. Récupération en cours, des persos ont envoyé des composants. Sur le perso qui reçoit, ouvrir la boîte aux lettres :
   panneau « Hydre · courrier » à droite, ouvert sur l'onglet « Relever les composants N » (chiffre turquoise).
2. Une ligne par lettre qui contient des composants : expéditeur en couleur de classe, composants ; « et N autre(s)
   objet(s), laissé(s) dans la lettre » si la lettre contient autre chose. « Pas touchées : N autre(s) lettre(s) ».
3. « Relever » sur une ligne : seuls ses composants arrivent dans les sacs, l'autre objet reste dans la lettre. La
   ligne disparaît ; la fenêtre du trajet se recalcule et coche « Relever le courrier ».
4. « Relever les N lettres » : tout est pris, une pièce jointe à la fois ; message « N composant(s) relevé(s) » ;
   l'onglet disparaît, le panneau passe sur « Envoyer aux persos » (ou se ferme s'il n'y a rien à envoyer).
5. Sacs pleins : message, le relevé s'arrête, rien n'est perdu. Lettre contre remboursement : jamais ouverte.
6. Pendant un envoi, les boutons « Relever » sont grisés, et l'inverse.
7. Interrupteur « Relever tout seul à l'ouverture » : à la prochaine ouverture, les composants sont pris sans clic.
   Avec « Envoyer tout seul » aussi : l'envoi d'abord, puis le relevé.
8. Sur un perso sans récupération : seulement l'onglet « Envoyer aux persos », comme avant.
9. Aucune erreur Lua, pas d'« action bloquée ».
10. À la banque, panneau « à récupérer » : après « Tout sortir », la banque se trie toute seule (message « ... ;
    banque triée. »). Sacs pleins : la banque est triée aussi, avec ce qui est sorti.
11. Compte sans alchimiste, un herboriste : sur un autre perso, les herbes (Sang-royal, Mage royal, Chardonnier...)
    partent à l'herboriste (panneau d'envoi, ligne « Herboristerie » de l'onglet « À recevoir ») ; sur l'herboriste,
    « Ranger » les met dans sa banque. Pareil pour le minerai (au mineur, sans forgeron ni ingénieur) et le cuir (au
    dépeceur, sans travailleur du cuir).
12. Panneau « ranger en banque » : clic gauche sur un objet de « En banque » : ses piles seulement sont rangées
    (message « N pile(s) rangée(s) en banque. »), sans tri. Clic droit : l'objet passe dans « Gardés sur moi » (en
    bas, avec son nombre dans les sacs) ; clic droit dessus : il revient (à ranger ou à envoyer).
13. Boîte aux lettres, onglet « Envoyer aux persos » : clic gauche sur un objet : une lettre part avec cet objet
    seulement (message « 1 lettre(s) envoyée(s). »), le reste attend. Composant d'une récupération : le nombre exact.
    Clic droit : gardé sur moi (pas sur un composant de récupération) ; il apparaît dans « Gardés sur moi » à la banque.

## 5.7 Perso Banque, perso HV, objets désignés (0.7.25)

/reload suffit.

1. Rangement, onglet « À recevoir » : sous les métiers, « RÔLES DU COMPTE », puis « Perso Banque » (le perso qui
   était « banque / HV ») et « Perso HV » (aucun) avec leur menu déroulant. Choisir un perso HV.
2. Inventaire : clic droit sur un objet : menu « NOM · OÙ ? » : Comme d'habitude (point turquoise), Au perso Banque
   (son nom), Au perso HV (son nom), Garder sur moi. Choisir « Au perso HV » : pastille « HV » après le nom.
   L'infobulle de l'objet rappelle le clic droit. Le menu se ferme au choix ou quand la souris s'en éloigne.
3. Sur un perso qui a cet objet : panneau de la banque, l'objet est dans « À envoyer », sous le perso HV (« perso
   HV ») ; panneau du courrier : il part au perso HV. Sur le perso HV : « Ranger » ne le met pas en banque.
4. « Au perso Banque » sur un composant d'un métier : il part au perso Banque (le choix passe avant la règle).
5. « Garder sur moi » dans l'Inventaire : l'objet est dans « Gardés sur moi » du panneau de la banque ; clic droit
   là-bas : la pastille « gardé » disparaît de l'Inventaire. Les objets gardés avant la 0.7.25 y sont toujours.
6. Module Rangement coupé : pas de menu au clic droit, pas de pastille.
7. Outils de métier : le Bâtonnet runique en cuivre et le Silex et amadou de Prêt n'ont plus de pastille « perso
   Banque » et ne sont pas proposés au rangement ni à l'envoi ; un bâtonnet chez un autre perso part à l'enchanteur.
8. Aucune erreur Lua.

## 5.8 Perso HV : règles et panneau de l'hôtel des ventes (0.7.26)

1. Rangement, « À recevoir », ligne « Perso HV » : à droite, « Désignés dans l'Inventaire » (nombre), « Équipement
   que personne ne porte » (interrupteur), « Surplus de composants » (curseur 0 à 500), « Vaut plus de 5 po »
   grisé, puis « LUI PARTIRA ». Rien n'est coupé ni tronqué.
2. Activer « Équipement » : l'équipement vert ou mieux, pas lié, quitte la ligne Enchantement et apparaît sous
   « Lui partira » (« équipement · chez qui »). Le couper : il revient à l'enchanteur.
3. Surplus à 100 sur un composant dont le compte a plus de 100 : la différence apparaît sous « Lui partira »
   (« surplus au-delà de 100 ») ; panneaux banque et courrier : elle part au perso HV.
4. Sur le perso HV, ouvrir l'hôtel des ventes : panneau « Hydre · à vendre » collé à droite ; « Dans mes sacs »
   (avec la raison), « En route » (chez qui, où). Il se ferme avec l'hôtel des ventes. Sur un autre perso : rien.
5. Clic gauche sur un composant (Cuir léger...) : il est dans la case de vente du jeu ; « recherche... » puis
   « moins chère, l'unité » et « mis à » (1 pc de moins) ; le prix du jeu est bien celui-là. Quantité : changer
   le curseur, la quantité du jeu suit ; elle est retenue la fois suivante. Durée : cliquer « 24 h » : le menu du
   jeu suit.
6. Même chose sur un équipement (pas de curseur de quantité pour un objet seul).
7. Mettre en vente avec le bouton du jeu : l'objet quitte « Dans mes sacs ».
8. Clic droit sur un objet du panneau : il n'est plus à vendre.
9. Couper « Ouvrir avec l'hôtel des ventes », rouvrir l'HV : pas de panneau ; clic droit sur un objet de ses sacs
   (il va dans la case de vente du jeu) : le panneau s'ouvre.
10. Aucune erreur Lua.

## 5.9 Ranger tout le compte (0.7.27)

1. Rangement : en haut à gauche, « Ranger tout le compte » et « N étapes sur M persos » (ou « Tout est rangé. »),
   sur les deux onglets ; rien ne chevauche les onglets.
2. Clic : fenêtre « Hydre · ranger le compte », déplaçable ; le perso en jeu en premier (« En jeu », fond clair),
   les autres « À connecter » ; le perso Banque et le perso HV à la fin. Survol d'une ligne : tous ses objets.
3. Sur le perso en jeu, à la banque : le panneau « ranger » montre « Sortir de la banque » ; « Ranger, puis
   trier » sort ces piles, puis range le reste. Les lignes « Sortir » et « Ranger en banque » se cochent (vert),
   avec un message dans le chat.
4. Boîte aux lettres : envoyer avec le panneau du courrier ; chaque ligne « Envoyer à ... » se coche.
5. /reload puis changement de perso : la fenêtre revient, à la même place ; le bloc du nouveau perso est
   « En jeu ». Relever le courrier (bouton du jeu) : « Relever le courrier » se coche, puis ranger à la banque.
6. Croix : la fenêtre se ferme et ne revient pas à la connexion ; le bouton la refait.
7. Tout fait : message « Compte rangé » et la fenêtre se ferme.
7b. Ordre : un perso qui reçoit passe après tous ceux qui lui envoient ; le perso en jeu qui attend des envois a
   un second bloc « revient » en fin de trajet. En haut : « connecter : X » ou « ensuite : X ».
7g. Une étape faite disparaît de la fenêtre (message dans la discussion) ; un perso fini disparaît, le suivant
   remonte ; « x / y faites » continue de compter.
7f. Trait en haut à droite : la fenêtre se réduit au titre et à l'avancement ; un second clic la rouvre ; reste
   réduite après /reload.
7e. Objet lié (équipement porté une fois) dans les sacs : jamais dans un « Envoyer à », ni dans la ligne
   « à désenchanter » d'un perso qui n'est pas enchanteur.
7d. Croix, puis reconnexion (ou autre perso) : la fenêtre revient. Cercle barré : « Rangement du compte annulé »,
   la fenêtre ne revient plus à la connexion.
7c. Survol d'une ligne « Relever » ou « Ranger » : chaque objet avec son origine (courrier, sacs, de tel perso).
8. Aucune erreur Lua.

## Centraliser l'or (0.7.34, docs/maquette-rangement-or.png, docs/maquette-rangement-or-courrier.png)

1. Rangement, onglet « Or » (à droite de « À recevoir ») : « Perso qui garde l'or » sur Personne : aucun mouvement,
   « À centraliser » vide.
2. Choisir un perso central : il passe en tête (« garde l'or ») ; chaque perso au-delà de sa réserve « envoie N »,
   en vert ; « À centraliser » donne le total et le nombre de persos. Les persos de l'autre faction n'apparaissent pas.
3. Curseur « Réserve de chaque perso » : les montants suivent. Clic sur la réserve d'un perso : petite fenêtre
   avec un curseur (0 à 200 po, valeur tapée aussi) et « Comme les autres » ; une réserve propre a un petit point ;
   la fenêtre se ferme quand la souris s'en éloigne.
4. Un autre perso, à la boîte aux lettres : le panneau « Envoyer aux persos » montre le perso central (« garde
   l'or ») et la ligne « Or » (pièce, « réserve de 5 po gardée », montant) ; s'il a aussi des objets pour lui, l'or
   part dans la même lettre. « Envoyer » : la lettre arrive avec l'or, la réserve reste sur le perso.
5. Interrupteur « Envoyer l'or tout seul au courrier » : à l'ouverture de la boîte aux lettres, seule la lettre d'or
   part (les objets restent, sauf si « Envoyer tout seul » des objets est activé : tout part).
6. Sur le perso central : rien d'or à envoyer (le total reçu est dans le Trésor, repère « Centralisé », 0.7.35).
7. Moins d'1 po au-delà de la réserve : pas de ligne « Or ». Aucune erreur Lua.

## Besoins des persos (0.7.35, docs/maquette-rangement-or-besoins.png)

1. Onglet « Or », à droite : « Besoins des persos » et leur total (en or). Chaque perso qui a un besoin : son nom,
   « reçoit N » (or) ou « a de quoi » ; sous lui, ses besoins (LEVELING : « Maître de classe, maintenant · N
   sort(s) » ou « au niveau X » ; MÉTIERS : la liste d'achat). Sans perso central : « choisir d'abord... ».
2. Survoler un besoin : la ligne s'éclaire, l'infobulle à gauche donne le détail (sorts et rangs, ou objets ×N) avec
   les prix.
3. « Couvrir d'avance » à 0 : seulement « Maître, maintenant » ; à 6 : « Maître, niveaux X à Y », les montants suivent.
   Colonne « Jusqu'au » (docs/maquette-rangement-or-niveau-b.png) : clic, petite fenêtre (curseur de son niveau + 1
   à 60, « Comme les autres (+2 niv.) ») ; un niveau propre a un petit point et compte pour ce perso seulement.
4. Un perso avec un besoin et assez d'or : il envoie moins (sa réserve plus son besoin restent). Un perso pauvre :
   « reçoit N » en or dans la colonne Mouvement ; en bas, « Besoins » donne le total renvoyé.
5. Sur le perso central, à la boîte aux lettres : une lettre « Or · pour ses besoins » par perso qui reçoit ;
   « Envoyer » : l'or part. Rouvrir l'onglet « Or » : ce perso n'est plus à envoyer (l'or l'attend au courrier).
6. « Couvrir les besoins depuis... » coupé : plus de « reçoit », plus de lettre d'or du perso central.
7. Démoniste (démons relevés chez le maître) : ligne « Grimoires ». Leveling ou Métiers coupé : ses besoins
   disparaissent. Aucune erreur Lua.

## Envoi d'une partie de pile (0.7.88)

1. Un objet en une seule pile dont une partie seulement doit partir (ex. 25 Lin, le seuil en garde 20) : la ligne
   d'envoi dit 5. À la boîte aux lettres, « Envoyer » : la pile est coupée dans une case libre, puis 5 partent.
   Les 20 restent dans les sacs. Aucune erreur Lua.
2. Sacs pleins (aucune case libre) : message « Il faut une case libre dans les sacs pour couper une pile... », rien ne part.

## Journal des courriers (0.7.94, docs/maquette-rangement-journal.png)

1. Redémarrer le jeu (nouveau fichier). Rangement, onglet « Journal » : « Aucune lettre. »
2. À la boîte aux lettres, « Envoyer » d'Hydre : une ligne par lettre, « Hydre », objets et or justes.
3. Envoyer une lettre à la main (fenêtre du jeu), à un perso du compte puis à quelqu'un d'autre : lignes
   « à la main » ; le nom hors du compte en blanc. Une lettre refusée (nom faux) : pas de ligne.
4. Sur le perso qui reçoit : prendre une pièce jointe à la main, puis « Ouvrir tout » : lignes « reçue · à la main »
   avec ce qui a été pris. Sacs pleins : rien de noté pour l'objet resté dans la lettre. Relever des composants
   par Hydre : « reçue · Hydre ».
5. Recherche « lin » : seulement les lettres avec de l'étoffe de lin ; un prénom : ses lettres. Envoyées / Reçues
   filtrent. Survol d'une ligne : le détail complet. Molette : défile. Aucune erreur Lua.

## Envoi tout seul interrompu (0.7.96)

1. « Envoyer tout seul » et « Relever tout seul » activés, sacs pleins (aucune case libre) et une pile à couper :
   ouvrir la boîte aux lettres. Message « Il faut une case libre... », puis le relevé des composants se lance.
2. Faire de la place, puis cliquer « Envoyer » : les lettres partent ; rien n'est relevé ensuite, tout seul.
3. Cas normal (place, assez d'or) : envoi puis relevé, comme avant. Aucune erreur Lua.

## Fermer puis rouvrir pendant un relevé (0.7.97)

1. Plusieurs lettres avec des composants : cliquer « Relever », puis fermer la boîte aux lettres et la rouvrir
   aussitôt (moins d'une seconde). Relancer « Relever » : un seul relevé tourne (une pièce jointe toutes les
   0,7 s environ, pas deux à la fois), un seul message « N composant(s) relevé(s)... » à la fin.
2. Avec « Relever tout seul » activé : fermer et rouvrir vite pendant le relevé tout seul : même chose. Aucune erreur Lua.

## Panneaux collés à la banque d'HydreUI (0.7.107)

1. HydreUI avec sa banque activée : ouvrir la banque. Le panneau « ranger dans la banque » est collé à gauche de la
   banque d'HydreUI, visible à l'écran ; récupération en cours : son panneau aussi.
2. Fermer la banque (croix d'HydreUI ou en s'éloignant) : les panneaux se ferment.
3. Banque d'HydreUI coupée : les panneaux se collent à la banque du jeu, comme avant. Aucune erreur Lua.

## Avec Baganator (0.7.116)

1. Baganator activé : ouvrir la banque : les panneaux Ranger et Récupérer se collent à la fenêtre de banque de
   Baganator.
2. Fermer la banque : les panneaux se ferment aussi. Aucune erreur Lua.

## Avec la banque de NaowhForever (0.7.178)

1. NaowhForever_Bags actif (sa banque aussi) : parler au banquier : le panneau « ranger en banque » est collé à
   gauche de la fenêtre de banque de NaowhForever, aligné en haut ; il suit la fenêtre et se ferme avec elle.
2. Une récupération en cours (« à récupérer ») : son panneau se colle aussi à la banque de NaowhForever.
3. Dès la première visite au banquier après le démarrage. Aucune erreur Lua.

## Objets à ouvrir (0.7.181)

1. Redémarrer le jeu (nouveau fichier). Avec une palourde, un sac ou un coffre dans les sacs : le bouton apparaît,
   avec l'icône, le nombre, le nom dessous et « puis N autres objets » s'il y en a d'autres.
2. Clic : un objet s'ouvre (butin du jeu) ; le nombre baisse ; le dernier ouvert, le bouton passe au suivant, puis
   disparaît.
3. Survol : infobulle (nom, nombre dans les sacs, Clic, Clic droit, Ensuite).
4. Clic droit : message « ne sera plus proposé » ; l'objet disparaît du bouton. Rangement, onglet Place : « 1 objets
   ignorés · tout remettre » ; clic : il revient.
5. Entrer en combat : le bouton disparaît ; il revient après le combat. Pas d'erreur Lua.
6. Coffre fermé à clé : pas proposé ; une fois crocheté : proposé.
7. Mode édition : « Objets à ouvrir » se place ; mode test : une palourde en exemple, le clic n'ouvre rien.
8. Décocher « Bouton des objets à ouvrir » : le bouton disparaît ; recocher : il revient.

## Barre des consommables (0.7.183)

1. Redémarrer le jeu (nouveau fichier). Avec des potions, de la nourriture ou des bandages dans les sacs : la barre
   apparaît, chaque consommable avec son nombre ; ni étoffe, ni palourde, ni pierre de foyer.
2. Clic sur une potion ou une nourriture : elle s'utilise ; le nombre baisse ; la recharge s'affiche.
3. En combat : clic sur une potion : elle s'utilise. Le nombre suit. Pas d'erreur Lua.
4. Clic droit : le consommable quitte la barre. Rangement, onglet Consommables : il est dans « Retirés de la
   barre » ; « remettre » le remet à sa place d'avant ; « annuler le dernier retrait », « tout remettre ».
5. Nouveau consommable dans les sacs (acheté, ramassé) : il s'ajoute au bout de la barre. Décocher « Ajouter tout
   seul » : un nouveau va dans les retirés.
6. Mode édition : la barre se déplace par son bord ; glisser un consommable sur un autre : il prend sa place, et
   l'ordre est gardé après un /reload. Mode test : exemples, rien ne s'utilise.
7. Glisser un objet des sacs sur la barre (entre deux consommables) : il s'y ajoute à cet endroit. Depuis la banque :
   il s'ajoute, grisé à 0 tant qu'il n'est pas dans les sacs. Le nombre est lisible sur chaque icône.
8. « Cachée en combat » cochée : la barre disparaît en combat et revient après. « Montrer la barre » décochée : plus
   de barre.

## Carnet du courrier (0.7.184)

1. Redémarrer le jeu (nouveau fichier). Ouvrir une boîte aux lettres sans rien à envoyer : le panneau Hydre s'ouvre
   sur « Carnet ». Onglets : Relever (s'il y a à relever), Envoyer aux persos, Carnet.
2. Mes persos : tous sauf celui en jeu, du plus haut niveau au plus bas, couleur de classe, badge Banque / HV,
   métiers dessous. Amis : en ligne d'abord (point vert, zone). Envois récents : derniers noms écrits hors persos et
   amis, avec la date et ce qui est parti.
3. Clic sur un nom : la boîte du jeu passe sur « Envoyer », le nom est dans « À : », le curseur dans « Objet ».
4. Clic droit : le nom monte dans « Favoris » ; encore : il redescend. Maj + clic droit sur un récent : il disparaît.
5. Recherche : « sau » ne garde que les noms qui le contiennent.
6. Survol d'un perso : places libres dans ses sacs, piles qu'Hydre a à lui envoyer, métiers.
7. Avec quelque chose à envoyer : le panneau s'ouvre sur « Envoyer aux persos » comme avant. Pas d'erreur Lua.
