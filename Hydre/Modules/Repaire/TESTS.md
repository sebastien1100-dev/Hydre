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
