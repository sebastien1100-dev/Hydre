# Hydre : notes de version

La plus récente en premier. Phrases courtes, du point de vue du joueur.

## 0.7.192 · 01/01/2027

- LFG : clic droit sur un joueur (chef d'un groupe, joueur seul, tes demandes, joueurs croisés, membres de ton groupe)
  pour lui écrire en privé. La ligne de discussion s'ouvre à son nom, rien n'est envoyé tout seul.
- LFG, icônes de ton groupe : pour revenir au rôle du jeu ou deviné d'un autre membre, c'est maintenant Maj + clic
  (le clic droit sert à lui écrire).
- LFG, messages reçus : « Répondre » garde le nom entier d'un joueur au nom en deux parties.

## 0.7.191 · 01/01/2027

- LFG : dans les joueurs seuls, « il vous manque : soins » ne passe plus sous l'icône du rôle. Les icônes sont
  maintenant à droite du nom.
- LFG : un nom de chef trop long ne passe plus sur « Je cherche ».
- LFG : le dernier des joueurs croisés n'est plus coupé par le bas de la fenêtre.

## 0.7.190 · 01/01/2027

- La taille de la fenêtre se règle à la souris. Le coin en bas à droite agrandit ou réduit tout, textes compris
  (60 à 140 %, comme le curseur des Réglages). Le bord du bas allonge la fenêtre : les listes montrent plus de lignes,
  les textes gardent leur taille. Double-clic sur l'un ou l'autre : taille de départ.
- Réglages : « Verrouiller la fenêtre » bloque aussi sa taille.

## 0.7.189 · 31/12/2026

- Pêche : une seule touche, au choix, pour lancer puis relever sans viser le bouchon (rubrique Pêche, « Touche lancer /
  relever »). Elle garde son usage normal en combat et quand le mode est éteint.
- Pêche : une grande icône au-dessus du bouchon, pour le repérer tout de suite (réglage « Repère au-dessus du bouchon »).
- Pêche : l'icône de l'appât clignote quand il y en a dans tes sacs et qu'aucun n'est posé sur la canne.
- Pêche : barre un peu plus grande, textes plus gros et plus clairs, nombre d'appâts bien visible sur l'icône.
- Pêche : le clic sur l'appât (et sur la canne) ne faisait rien quand le jeu est réglé pour lancer les sorts dès
  l'appui sur la touche ; il marche maintenant avec les deux réglages.
- Pêche : le bouchon s'entend vraiment. Le curseur règle maintenant le volume général du jeu pendant la pêche (avant,
  seulement les effets, étouffés par un volume général bas) ; ton volume d'avant revient en éteignant le mode.

## 0.7.188 · 31/12/2026

- Micro-menu : l'icône des Métiers est maintenant une enclume et son marteau (le marteau seul se reconnaissait mal).

## 0.7.187 · 31/12/2026

- Micro-menu : un clic sur l'heure ouvre le calendrier du jeu, un nouveau clic le ferme (rappelé dans son infobulle).

## 0.7.186 · 30/12/2026

- Nouveau module « Pêche » (rubrique Pêche, sous Métiers) : un mode pêche qu'on allume par l'icône du micro-menu
  (canne et hameçon, ajoutée au bout de gauche), une touche (Raccourcis du jeu, rubrique Hydre), /hydre peche ou sa
  rubrique. Allumé : une petite barre (clic sur la canne pour lancer, niveau de Pêche et points avant le plafond,
  appât avec son temps ; clic sur l'appât pour le poser sur la canne), lancer d'un double-clic droit sur le monde,
  son du bouchon plus fort (musique et ambiance coupées), butin automatique, canne mise. Éteint : réglages du jeu et
  équipement d'avant rendus. Rappel 30 s avant la fin de l'appât ; arrêt tout seul après 5 min sans lancer (au
  choix). Barre cachée en combat, placée au mode édition. Ferrer reste à toi : le jeu ne laisse aucun addon cliquer
  le bouchon.

## 0.7.185 · 29/12/2026

- LFG : un druide qui demande à rejoindre un groupe en dégâts n'y arrive plus en tank. « Demander à rejoindre » donne
  au jeu le rôle de la demande (à l'invitation, le jeu prend le rôle coché dans sa propre recherche de groupe) ; les
  rôles cochés dans Hydre le sont aussi dans celle du jeu.

## 0.7.184 · 29/12/2026

- Courrier : nouvel onglet « Carnet » dans le panneau d'Hydre à côté de la boîte aux lettres. Mes persos (niveau,
  rôle Banque ou HV, métiers), mes amis (en ligne d'abord) et les derniers noms à qui j'ai écrit ; un clic écrit le
  nom dans « À : ». Clic droit : épingler en haut (favoris) ; Maj + clic droit : retirer un envoi récent. Recherche.
- Le panneau Courrier s'ouvre désormais toujours avec la boîte aux lettres (sur le carnet s'il n'y a rien à envoyer
  ni à relever) ; l'onglet « Relever les composants » s'appelle « Relever ».

## 0.7.183 · 29/12/2026

- Rangement : barre des consommables à l'écran. Les consommables des sacs (potions, nourriture, boissons, bandages,
  élixirs...) s'y ajoutent tout seuls, au bout ; clic : l'utiliser (aussi en combat), avec le nombre et la recharge ;
  clic droit : le retirer de la barre.
- Le nombre de chaque consommable s'affiche sur son icône. Un objet des sacs ou de la banque lâché sur la barre
  s'y ajoute, là où il est lâché ; il y reste, grisé à 0, quand il n'y en a plus dans les sacs.
- Mode édition : la barre se place, et ses consommables se glissent pour changer l'ordre.
- Nouvel onglet « Consommables » de Rangement : montrer la barre, ajouter tout seul les nouveaux, cachée en combat ;
  liste des retirés, avec « remettre », « annuler le dernier retrait » et « tout remettre ».

## 0.7.182 · 29/12/2026

- Métiers : plus d'erreur Lua avec le marteau quand la banque est ouverte (sacs et banque d'EllesmereUI).

## 0.7.181 · 29/12/2026

- Rangement : un bouton à l'écran montre le prochain objet des sacs à ouvrir (palourdes, sacs, coffres...) et son
  nombre ; un clic en ouvre un. Clic droit : l'objet n'est plus proposé. Caché en combat ; un coffre fermé à clé
  n'est proposé qu'une fois crocheté. Sa place : mode édition.
- Réglages en bas de l'onglet Place de Rangement : montrer le bouton ; objets ignorés, à remettre d'un clic.

## 0.7.180 · 29/12/2026

- Métiers : un petit marteau sur les objets des sacs et de la banque qui servent à l'artisanat du compte, dans la
  couleur de classe du perso qui s'en sert (fenêtres du jeu, de NaowhForever, d'EllesmereUI ou d'HydreUI ; rien n'est
  changé dans leurs fenêtres).
- Infobulle de ces objets : « Sert à l'artisanat du compte », chaque métier avec son perso et le nombre de recettes,
  puis ce qu'il y en a sur le compte (sacs, banque).
- Réglages en bas de la page Métiers : montrer le marteau, seulement mes métiers.
- `/hydre marteau` : relevé de ce que voit le marteau (fenêtre des sacs, cases, objets, marteaux posés).

## 0.7.178 · 28/12/2026

- Métiers, Désenchanter : le panneau (ou la ligne, sans enchanteur) se colle aux sacs de NaowhForever, s'ouvre et se
  ferme avec eux (avant : collé aux sacs du jeu, que NaowhForever garde ouverts en transparence).
- Rangement : les panneaux « ranger en banque » et « à récupérer » se collent à la banque de NaowhForever.

## 0.7.177 · 28/12/2026

- Personnages, bandeau du haut : une cloche à côté du perso en jeu, avec le nombre de rappels du compte (pastille
  rouge si l'un presse). Rappels : courrier qui expire, sacs presque pleins, talent à placer, repos plein, métier au
  bout de son palier (à monter chez le maître).
- Survol de la cloche : les rappels par sorte et par perso. Clic : la même liste, chaque ligne ouvre la rubrique qui
  va avec, et les réglages (sortes à suivre, seuils du courrier et des sacs, seulement le perso en jeu, une ligne dans
  le chat à l'arrivée en jeu).
- Le noyau relève les points de talent pas encore placés de chaque perso.

## 0.7.176 · 22/12/2026

- Métiers : le panneau « Monter le métier » se colle maintenant à gauche de la fenêtre du métier (avant : à droite).

## 0.7.175 · 22/12/2026

- Barre d'XP : la ligne du haut (niveau, pourcentage, XP à faire) s'affiche dès le démarrage du jeu (avant : vide
  jusqu'au prochain changement d'XP).

## 0.7.174 · 22/12/2026

- Leveling, onglet Barre : largeur et hauteur de la barre d'XP réglables par deux curseurs (la même taille que dans le
  mode édition).

## 0.7.173 · 20/12/2026

- Métiers de récolte : les récoltes sont de nouveau relevées avec un ramassage rapide (HydreUI ou un autre addon) ;
  « Où monter » passe une zone à « confirmé » dès qu'un perso du compte y récolte. Les récoltes d'avant ne sont pas
  connues : chaque zone se confirme à la prochaine récolte. Le relevé des désenchantements en profite aussi.

## 0.7.172 · 20/12/2026

- Désenchanter, avec Auctionator installé : une pièce marque les objets qui rapportent plus à l'hôtel des ventes que
  désenchantés (commission de 5 % déduite, au moins 10 % d'écart). Le bouton les laisse de côté ; un clic sur l'un
  d'eux permet de le désenchanter quand même. « Les envoyer à l'HV » les désigne pour ton perso HV (Rangement).
- Infobulle du panneau : ce que l'objet rapporte à l'hôtel des ventes, désenchanté et chez le marchand, le meilleur en
  or. Objet lié ou sans prix connu : dit, et rien n'est conseillé sans prix.
- « Tout mettre à vendre » laisse les objets marqués d'une pièce : le marchand les paierait moins.

## 0.7.171 · 20/12/2026

- `/hydre deprix` : essai pour « vendre ou désenchanter » (prix à l'hôtel des ventes et valeur désenchantée des objets
  des sacs, avec Auctionator).

## 0.7.170 · 20/12/2026

- Leveling, Talents : au premier survol d'un talent, l'infobulle attend que le jeu ait chargé sa description et se
  complète d'elle-même (avant : seulement « Passive », la description n'apparaissait qu'au survol suivant).

## 0.7.167 · 20/12/2026

- Micro-menu : raccourci « Curator » (trois cartes en éventail) quand l'addon Curator est installé : un clic ouvre son
  album, comme /curator. Posé d'office au bout de la barre, à gauche (une seule fois : retiré, il n'y revient pas).

## 0.7.164 · 17/12/2026

- Personnages : « plein » (colonne Repos) et « +1 niv. » (sous la barre de niveau) en bleu, comme le repos partout.

## 0.7.163 · 17/12/2026

- Personnages : dans la barre de niveau de chaque perso, l'XP de repos est en bleu hachuré (avant : la couleur de
  classe du perso en jeu, qu'on ne distinguait pas sur un chaman).

## 0.7.162 · 17/12/2026

- Leveling : le repos est en bleu aussi sur la page (part reposée de la barre du niveau, texte sous « Repos »,
  repos plein du compte), comme sur la barre d'XP.

## 0.7.161 · 17/12/2026

- Barre d'XP : l'XP de repos est en bleu rayé (barre et texte « repos »), comme dans le jeu ; l'XP des quêtes à
  rendre, en jaune, vient juste après l'XP faite, avant le repos : on la voit même quand le repos remplit la barre.

## 0.7.160 · 17/12/2026

- Buffs et auras, « Au-dessus des alliés » : l'icône du buff qui manque se met à droite du nom de l'allié (barre
  du jeu ou de Platynator ; au-dessus de la barre si le nom n'est pas trouvé) et clignote un instant quand le buff
  vient à manquer.

## 0.7.159 · 17/12/2026

- Buffs et auras : le trait de « APERÇU » s'arrête avant « TOUCHE ».

## 0.7.158 · 17/12/2026

- Buffs et auras : le bouton des buffs n'est plus que l'icône avec sa touche, sans cadre (liseré de la couleur de
  qui reçoit le buff) ; les réglages « Mode réduit » et « Cadre du bouton » sont retirés.

## 0.7.157 · 17/12/2026

- Inventaire, infobulle d'un objet, avec Auctionator installé : son prix à l'hôtel des ventes (dernier relevé
  d'Auctionator) et la vente estimée (ce prix fois la quantité sur tout le compte) ; « pas de prix » si Auctionator ne
  le connaît pas.

## 0.7.156 · 17/12/2026

- Bandeau du haut, avec Auctionator installé : nouveau repère « Composants », à côté du Trésor : ce que valent les
  objets d'artisanat de tout le compte (sacs, banque, courrier) au prix d'Auctionator, et leur nombre. Au survol :
  les plus chers, la valeur par perso, les objets sans prix. Sans Auctionator : le bandeau comme avant.

## 0.7.152 · 17/12/2026

- Métiers, onglet Composants, avec Auctionator installé : « À trouver » montre le prix de chaque objet (dernier
  relevé d'Auctionator) et le total. Nouvelle icône (marteau d'enchères) à côté de « À trouver » : crée ou remet à
  jour dans Auctionator la liste d'achat « Hydre · métier · perso » (recettes à trouver et composants, quantités qui
  manquent) ; à l'hôtel des ventes, onglet Achats d'Auctionator. Sans Auctionator : ni prix ni icône.
- `/hydre auctionator` : essai du lien avec Auctionator.
- Métiers, onglet Composants, « À trouver » : plus de légende sous les recettes ; à la place, leur prix d'Auctionator.
  Hydre retient le numéro de l'objet d'une recette dès qu'il l'a vu (infobulle : sacs, marchand, résultats
  d'Auctionator) : son vrai nom, son prix, et une recherche exacte dans la liste d'achat. Pas encore vue : « × 1 »
  et une recherche large par son nom.

## 0.7.151 · 17/12/2026

- Désenchanter : l'objet qui partira au prochain clic est marqué par quatre coins dorés autour de sa case, à la
  place du carré gris.

## 0.7.148 · 17/12/2026

- Métiers, onglet Composants : « À acheter » ne montre plus que les composants vendus par un marchand ; les recettes
  du maître ont leur section « Recettes » (avec leur prix) ; celles qu'on ne trouve pas chez le maître (butin,
  marchand, hôtel des ventes) vont dans « À trouver », avec les composants à trouver.
- L'icône « récupérer » ne flotte plus en bas de la liste quand sa section n'est pas encore visible.

## 0.7.147 · 17/12/2026

- Métiers, panneau « monter le métier », onglet Composants : tout ce qu'il faut jusqu'à 300 (à acheter chez le
  marchand, déjà sur le compte à récupérer, à trouver), et la liste d'achat du marchand avec. Au maximum d'un
  palier (150 / 150...), les étapes et composants jusqu'à 300 restent affichés.

## 0.7.146 · 17/12/2026

- Métiers, panneau « monter le métier », onglet Étapes : toutes les étapes jusqu'à 300 (quand le guide couvre le
  métier), avec une ligne « Palier ... chez le maître » à chaque palier à acheter (125, 200...). Fabrication,
  Composants et le nombre de fabrications restent sur le prochain but.

## 0.7.145 · 17/12/2026

- Métiers : la case « Chercher une recette » ne touche plus le titre « RECETTES » (placée d'après la largeur du
  titre).

## 0.7.144 · 17/12/2026

- Personnages : nouvelle colonne « Réparations » : ce que coûte la réparation de l'équipement porté de chaque perso
  (prix du jeu, sans remise de réputation) et, dessous, la durabilité de son objet le plus abîmé (en or sous 50 %, en
  rouge sous 25 %). Le perso le plus abîmé du compte porte l'étiquette « LE PLUS ABÎMÉ » à côté de son nom
  (quand au moins deux persos ont quelque chose à réparer).
- Relevé à chaque changement de durabilité ou d'équipement, gardé pour les persos qui ne sont pas en jeu ; l'infobulle
  du perso donne le coût et le nom de l'objet le plus abîmé.
- Personnages : les deux métiers principaux sur deux lignes (plus de nom coupé) ; tous les métiers restent dans
  l'infobulle du perso.
- `/hydre reparation` : relevé de diagnostic (durabilité et coût de chaque objet porté).

## 0.7.143 · 17/12/2026

- Toutes les icônes d'Hydre (persos, objets, sorts : listes, bandeau du haut, inventaire, trajets, LFG, talents...)
  ont maintenant les bords rongés du bouton des buffs, sur une ombre sombre ; plus de liseré de couleur, la couleur
  de classe ou de qualité reste sur le nom.

## 0.7.142 · 17/12/2026

- Barre d'XP au style d'Hydre : barre aux bords rongés sur une fine bande de vieux parchemin ; repos en couleur de
  classe pâle et rayée (il se confondait avec l'XP faite depuis que l'accent est la couleur de classe), quêtes à rendre
  en or pâle, piste en creux sombre.
- Leveling » Barre : nouveau réglage « Fond en parchemin » : une bande de parchemin plus large, sous la barre et ses
  textes.

## 0.7.141 · 17/12/2026

- Mode édition : nouvelle tête « Mode test » sur la barre. Allumée, chaque élément d'Hydre montre un exemple, comme en
  vrai, pour le placer : bouton des buffs (avec un buff qui manque et sa touche), messages du LFG, trajet du rangement,
  réunir les composants, barre d'XP (même au niveau maximum). Rien n'est lancé ni changé ; tout revient quand on la
  coupe ou à la fin du mode édition.

## 0.7.140 · 16/12/2026

- Micro-menu : le raccourci « Héritage » est posé d'office au bout de la barre, à gauche (une seule fois : retiré, il
  n'y revient pas).

## 0.7.139 · 15/12/2026

- Micro-menu : nouveau raccourci « Héritage » (écu couronné), qui ouvre la fenêtre « Suivi de la progression » du jeu
  (points d'héritage), comme la touche Y. À ajouter depuis « Raccourcis possibles » dans les réglages du micro-menu.

## 0.7.138 · 15/12/2026

- Plus aucun bloc gris plein dans les pages et les fenêtres collées : cases, aperçus, cartes, ligne survolée ou
  choisie deviennent un léger creux sombre qui laisse voir le parchemin (personnages, inventaire, leveling, métiers,
  rangement, marchand, quêtes, buffs, macros, LFG, réglages).
- En « vieux parchemin foncé » aussi : la bulle des réglages de l'onglet Or, le volet du dressage des familiers, et
  le mode édition (panneau de l'élément choisi, cadres des éléments, bulle « tout remettre »).
- Aperçus du curseur et de la barre d'XP : fond sombre léger au lieu du noir.

## 0.7.137 · 15/12/2026

- Buffs à la volée : le cadre du bouton (réglage « Cadre du bouton ») passe en « vieux parchemin foncé », comme les
  infobulles ; l'aperçu de la page Buffs et auras aussi.

## 0.7.136 · 15/12/2026

- Les listes déroulantes et les petits menus (« Je cherche », donjons cherchés, langues...) passent en « vieux
  parchemin foncé », titre dans la couleur de classe.
- LFG : les cases de rôle, le choix de la recherche, ton message et les groupes trouvés ne sont plus des blocs gris :
  un léger creux laisse voir le parchemin. Le trait de « Une place pour toi » va jusqu'au nombre de groupes.

## 0.7.135 · 15/12/2026

- Les titres de section des pages passent au style parchemin : un point, le titre en petites capitales et un trait
  fin, dans la couleur de classe du perso en jeu (Réglages, micro-menu, curseur, buffs, macros, LFG, marchand,
  leveling (talents, maître, barre, XP, dressage), rangement, métiers, carte des quêtes). Une note à droite (nombre,
  bouton) arrête le trait avant elle.
- Les infobulles des sorts, talents et objets passent elles aussi en « vieux parchemin foncé » (la qualité d'un objet
  reste dans la couleur de son nom et le liseré de son icône).

## 0.7.134 · 15/12/2026

- Micro-menu : nouvelle icône pour la recherche de groupe (LFG), une loupe avec une tête dedans ; l'ancienne
  ressemblait trop à celle des amis.

## 0.7.133 · 15/12/2026

- Toutes les infobulles d'Hydre passent en « vieux parchemin foncé », comme les fenêtres et le micro-menu (fiche d'un
  perso, rubriques, boutons, réglages...).

## 0.7.132 · 15/12/2026

- La couleur d'Hydre est maintenant la couleur de classe du perso en jeu, pour tout le monde : rubrique active,
  boutons principaux, curseurs, états « prêt / plein », logo... Le réglage « Couleur d'Hydre : couleur de classe »
  disparaît (il n'a plus de raison d'être).

## 0.7.131 · 15/12/2026

- Micro-menu d'un seul bloc : un seul parchemin derrière l'heure et les raccourcis (plus trois morceaux séparés), aux
  bords bien rongés, comme les cases vides des barres d'action ; heure seule au repos : le bloc se réduit à elle. La
  barre montrée dans les réglages du micro-menu fait pareil. Redémarrer le jeu (nouvelle texture).

## 0.7.130 · 15/12/2026

- Micro-menu : nouvelles textures de parchemin dessinées pour les petits cadres (une bande pour les barres et
  l'heure, un carré pour les infobulles), avec le grain et le bord usé bien visibles, à la place du morceau presque
  uni de 0.7.128. Les coins du parchemin n'ont plus de petites pointes. Redémarrer le jeu (nouvelles textures).

## 0.7.129 · 15/12/2026

- Réglages du micro-menu : quand il y a beaucoup de raccourcis possibles, ils passent à la ligne au lieu de déborder
  à droite de la fenêtre (deux rangées) ; la barre montrée au-dessus est un peu moins haute pour leur faire la place.

## 0.7.128 · 15/12/2026

- Micro-menu (barres, heure, infobulles, barre des réglages) : le fond est maintenant un vrai morceau du parchemin de
  la fenêtre d'Hydre, au même grain, avec un fin liseré ; avant, toute la texture était tassée dans la barre et
  donnait un fond sombre et brouillé.

## 0.7.127 · 15/12/2026

- Réglages du micro-menu : la barre et les raccourcis possibles ne sont plus sur des pavés noirs, mais dans un léger
  creux qui laisse voir le parchemin.

## 0.7.126 · 15/12/2026

- Fenêtres collées : les objets prennent la couleur de leur qualité (nom et trait sous l'icône) dans le courrier
  (envoyer aux persos), la banque (ranger, récupérer), la liste d'achat des métiers et le réassort du marchand. Un
  objet gardé sur soi ou absent chez ce marchand reste grisé.

## 0.7.125 · 15/12/2026

- Micro-menu en « vieux parchemin foncé » (maquette B) : barres et heure sur du parchemin ; icônes de la couleur de
  classe du perso en jeu, blanches au survol avec un petit trait dessous ; l'heure survolée prend cette couleur ;
  infobulles du micro-menu en parchemin, titre en couleur de classe. La barre des réglages du micro-menu suit.

## 0.7.124 · 15/12/2026

- Fenêtre principale : les icônes du coin haut droit (édition, recharger, fermer) s'écartent du bord usé du
  parchemin, un peu plus à gauche et plus bas.

## 0.7.123 · 15/12/2026

- Partout dans Hydre, les interrupteurs deviennent des cases à cocher dorées, comme dans Désenchanter (Modules,
  Réglages et les réglages de chaque module) ; plus d'« Activé / Désactivé » écrit à côté.

## 0.7.122 · 15/12/2026

- Client PC 0.4.0 : fenêtre en « vieux parchemin foncé », comme celles d'Hydre ; logo, icônes du haut, nouvelle
  version et bouton principal dans la couleur de classe du dernier perso joué (turquoise tant qu'aucun perso n'est
  connu) ; cases à cocher dorées à la place des interrupteurs dans les Réglages.

## 0.7.121 · 14/12/2026

- La fenêtre principale d'Hydre passe elle aussi en « vieux parchemin foncé » : fond texturé au contour à peine usé ;
  logo, nom « HYDRE », point et survol des rubriques, icônes du bas du menu et du coin haut droit dans la couleur de
  classe du perso en jeu.

## 0.7.120 · 14/12/2026

- Toutes les fenêtres collées d'Hydre passent en « vieux parchemin foncé », comme Désenchanter : fond texturé,
  logo, titre en capitales et trait fin en couleur de classe du perso en jeu (maître de classe, talents, réassort,
  liste d'achat et montée des métiers, banque : ranger et récupérer, courrier, hôtel des ventes, trier, trajet de
  récupération, messages du LFG).

## 0.7.119 · 14/12/2026

- Désenchanter : nouvelle allure « vieux parchemin foncé » (maquette B) : fond sombre texturé au contour à peine usé,
  logo, titre et trait en couleur de classe du perso en jeu, cases des objets aux bords rongés avec un petit trait de
  leur qualité, bouton au liseré de couleur de classe, liens « à vendre » en or, case à cocher dorée à la place de
  l'interrupteur ; la ligne des persos non enchanteurs aussi. Redémarrer le jeu (nouvelle texture).

## 0.7.118 · 14/12/2026

- Métiers relevés : un métier oublié disparaît bien de la fiche du perso, même quand une section de la liste des
  compétences est repliée (avant, il revenait) ; le dernier métier oublié aussi.

## 0.7.117 · 14/12/2026

- Avec Baganator : la ligne et le panneau Désenchanter apparaissent bien à l'ouverture de ses sacs, enchanteur ou
  non (avant, rien : Baganator ouvre les sacs à sa façon, Hydre ne voyait pas l'ouverture, et prenait un petit
  élément de sa fenêtre pour la fenêtre elle-même).
- Rangement, onglet Or : « aucun besoin... » passe à la ligne au lieu de sortir de la fenêtre, et le sous-titre de
  « Réserve de chaque perso » ne glisse plus sous le curseur.

## 0.7.116 · 14/12/2026

- Avec Baganator : le panneau Désenchanter se colle à sa fenêtre des sacs, et les panneaux Ranger et Récupérer à sa
  fenêtre de banque (avant, ils cherchaient les fenêtres du jeu, cachées par Baganator).

## 0.7.115 · 14/12/2026

- Buffs à la volée : nouvel habillage du bouton (maquette A) : icône aux bords rongés sur une ombre noire, touche en
  bleu en haut à droite (avant : icône à coins arrondis, liseré de couleur, pastille de la touche en bas à droite) ;
  dans l'aperçu des réglages aussi. Redémarrer le jeu (nouvelles textures).

## 0.7.114 · 12/12/2026

- Inventaire : le sac de composants équipé compte parmi les objets portés, comme les autres sacs (avant, il
  n'apparaissait nulle part).

## 0.7.113 · 12/12/2026

- Modules : un module qui tombe en erreur au démarrage rend ce qu'il avait déjà mis en place (avant, des morceaux
  pouvaient rester actifs alors que le module était marqué en erreur).

## 0.7.112 · 12/12/2026

- Réglages : après un changement de « Couleur d'Hydre », le point « /reload en attente » reste sur la flèche même si
  l'on active ou coupe ensuite un module (avant, il disparaissait) ; il s'en va si l'on remet le réglage comme avant.

## 0.7.111 · 12/12/2026

- Quêtes : si le perso choisi dans la page a été oublié entre-temps, la page revient au perso en jeu (avant, elle
  restait figée sur l'ancien affichage).

## 0.7.110 · 11/12/2026

- Quêtes : pendant une recherche, un clic sur l'onglet « Zones » efface la recherche et montre les zones (avant,
  l'onglet ne répondait pas tant que la recherche n'était pas effacée à la main).

## 0.7.109 · 11/12/2026

- Quêtes : la liste des quêtes faites du perso connecté est relue à chaque ouverture de la page, dix secondes après
  la connexion et juste après chaque quête rendue (avant : une seule fois, au chargement, parfois avant que le jeu
  l'ait envoyée ; les quêtes cachées terminées en jouant n'apparaissaient qu'à la connexion suivante).

## 0.7.108 · 11/12/2026

- Leveling, page XP : pour un perso qui n'est pas connecté, la case s'appelle « Dernière séance » et donne la durée
  de sa dernière séance (avant : « Cette séance », avec le temps écoulé depuis son début jusqu'à maintenant, « 3 j »
  pour un perso pas joué depuis trois jours).

## 0.7.107 · 11/12/2026

- Rangement : les panneaux de la banque (ranger dans la banque, récupérer) se collent à la banque d'HydreUI quand
  elle est utilisée (avant, ils se collaient à la banque du jeu, cachée hors de l'écran par HydreUI).

## 0.7.106 · 11/12/2026

- Toutes les fenêtres et panneaux d'Hydre prennent le nouvel en-tête (petit logo, titre, boutons-icônes à droite,
  trait sur toute la largeur) : maître de classe, talents, monter un métier, achats, marchand, courrier, banque,
  hôtel des ventes, récupérer, trajet de récupération, trajet de rangement, messages du LFG.

## 0.7.105 · 11/12/2026

- Métiers : panneau Désenchanter avec le nouvel en-tête des fenêtres d'Hydre (petit logo, titre, trait sur toute la
  largeur) ; « replier » devient une icône à droite. Les autres fenêtres suivront.

## 0.7.104 · 11/12/2026

- Toutes les fenêtres et panneaux d'Hydre (Désenchanter, maître de classe, talents, métiers, marchand, courrier,
  banque, hôtel des ventes, récupérer, trajet, LFG, mode édition) : liseré sombre, comme les sacs d'HydreUI, au lieu
  du liseré clair (première étape de docs/maquette-fenetres-style.png ; les en-têtes suivent).

## 0.7.103 · 11/12/2026

- Métiers : le panneau Désenchanter se colle aussi à la fenêtre des sacs d'HydreUI (à sa gauche, ou sa barre
  réduite dessous), et se ferme avec elle.

## 0.7.102 · 10/12/2026

- Leveling : chez le maître des démons, un grimoire que le jeu n'a pas encore chargé n'est plus noté « niv. 0 »
  (Hydre redemande l'objet et relit le marchand une seconde plus tard), et l'achat automatique ne le prend plus
  avant le bon niveau.

## 0.7.101 · 10/12/2026

- Buffs et auras : nouveau réglage « Cadre du bouton ». Coupé, le bouton des buffs n'a plus de fond sombre ni de
  liseré autour : l'icône seule (avec sa touche), à l'écran comme dans l'aperçu.

## 0.7.100 · 09/12/2026

- Métiers : liste d'achats chez le marchand, un objet vendu par lots (5 fioles pour un prix...) compte maintenant
  le prix des lots entiers achetés, et leur place dans les sacs ; avant, le total était trop bas et l'achat
  pouvait manquer d'or ou de place.

## 0.7.99 · 09/12/2026

- Rangement : fenêtre du trajet de rangement, un bouton « Annuler » en double, jamais affiché, n'est plus créé
  (nettoyage, rien ne change à l'écran).

## 0.7.98 · 09/12/2026

- Micro-menu : nouveau raccourci « HydreUI » (le dessin d'Hydre avec une pastille « UI »), juste après celui
  d'Hydre : un clic ouvre ou ferme la fenêtre d'HydreUI. Absent quand HydreUI n'est pas installé.

## 0.7.97 · 09/12/2026

- Rangement : boîte aux lettres fermée puis rouverte vite pendant un relevé des composants, l'ancien relevé ne
  reprend plus en même temps que le nouveau (il s'arrête vraiment à la fermeture).

## 0.7.96 · 09/12/2026

- Rangement : quand l'envoi tout seul à l'ouverture de la boîte aux lettres s'arrête avant la fin (pas de place
  pour couper une pile, pas assez d'or), les composants sont relevés tout de suite, comme prévu ; ils ne sont plus
  relevés plus tard, tout seuls, à la fin d'un envoi que tu lances toi-même.

## 0.7.95 · 09/12/2026

- Macros : Hydre garde toutes ses macros, même au-delà des places du jeu. Une case devant chaque macro choisit
  celles qui sont dans le jeu : décochée, la macro quitte le jeu (et tes barres) mais Hydre garde son texte et son
  icône ; recochée, elle est recréée à l'identique. En haut, « Dans le jeu 9 / 11 places » (18 moins tes autres
  macros). Une nouvelle macro sans place libre est gardée dans Hydre, décochée. Modifier et supprimer marchent
  aussi sur une macro gardée. La molette fait défiler la liste.

## 0.7.94 · 08/12/2026

- Rangement : nouvel onglet « Journal », toutes les lettres envoyées et reçues par les persos du compte, par Hydre
  ou à la main, sur 60 jours. Une ligne par lettre, par jour : heure, de qui à qui, objets, or ; le détail au survol.
  Recherche par perso ou par objet, et Tout / Envoyées / Reçues. Une lettre envoyée est notée quand le jeu confirme
  l'envoi ; une lettre reçue, quand on en prend le contenu (seulement ce qui a vraiment été pris).

## 0.7.93 · 08/12/2026

- Macros : une macro du compte qui porte le même nom qu'une macro du perso n'est plus modifiée, supprimée ou
  glissée sur les barres à sa place ; Hydre ne cherche que parmi les macros du perso.

## 0.7.92 · 08/12/2026

- Quêtes : la page ouverte avant que QuestieDB ait fini de charger ne reste plus vide jusqu'au /reload ; elle se
  remplit à la mise à jour suivante. Plus d'erreur « table index is nil » sur une zone inconnue.

## 0.7.91 · 08/12/2026

- LFG : l'infobulle du bouton « Inscrire » ne s'empile plus à chaque mise à jour de la page (le survol ne ralentit
  plus au fil de la séance) ; elle donne toujours le donjon choisi.

## 0.7.90 · 08/12/2026

- Buffs et auras : après un /reload en plein combat, le bouton des buffs attend la fin du combat pour se créer
  (avant, il pouvait être créé en combat et le jeu pouvait le bloquer).

## 0.7.89 · 08/12/2026

- Métiers et Leveling : les boutons invisibles posés sur « Désenchanter », « Fabriquer la suite » et « Enseigner »
  sont cachés par le jeu dès l'entrée en combat. Si les sacs, le métier ou le dresseur se ferment en combat, plus
  aucun clic perdu ni désenchantement par erreur à l'endroit où était le panneau. Ces trois boutons ne marchent plus
  en combat ; ils reviennent à la fin du combat.

## 0.7.88 · 08/12/2026

- Rangement : quand une partie seulement d'une pile doit partir par courrier, Hydre coupe la pile et n'envoie que
  cette partie (avant, toute la pile partait). Les petites piles partent d'abord, entières.

## 0.7.87 · 07/12/2026

- Macros : à droite, « Autres macros » : les macros du perso qu'Hydre n'a pas créées, avec leur nombre d'idées.
  « améliorer » ouvre au milieu le texte actuel, les propositions (icône et infobulle, survol puis cible, attaque
  auto, familier, meilleur rang) et le texte après, qu'on peut aussi écrire à la main. Les erreurs sont dites
  dessous (commande, sort, condition inconnus, crochets, trop longue...). « Enregistrer » garde le nom et l'icône.
  Une ligne qui ne contient que « / » est signalée comme commande inconnue, sans faire planter la vérification.

## 0.7.86 · 07/12/2026

- Macros : plusieurs sorts lancés d'un seul appui (trois au plus). Maj + clic sur un sort de la liste, ou
  « + ajouter un sort », l'ajoute avant le sort principal ; ^ / v pour l'ordre, « retirer » pour l'enlever. Le sort
  principal donne l'icône ; un sort du même genre vise les mêmes cibles, un sort sans cible part tel quel. Le jeu ne
  lance plusieurs sorts que si un seul déclenche le temps de recharge global (rappelé dans l'infobulle).

## 0.7.85 · 07/12/2026

- Macros : pour un sort d'ennemi, deux options sous les cibles : « Attaque auto » (/startattack : guerrier, voleur,
  paladin, chaman, druide, chasseur) et « Familier » (/petattack : chasseur, démoniste), sur les mêmes cibles que le
  sort.

## 0.7.84 · 07/12/2026

- Macros : une macro de la liste « Créées par Hydre » se glisse (ou se prend d'un clic) directement sur une barre
  d'action, comme depuis la fenêtre des macros du jeu.

## 0.7.83 · 07/12/2026

- Macros : une macro créée n'apparaît plus deux fois dans « Créées par Hydre » ; les anciennes sont mieux reprises
  (même ouvertes et enregistrées dans la fenêtre des macros du jeu).

## 0.7.82 · 07/12/2026

- Macros : une macro créée apparaît bien dans la liste « Créées par Hydre » ; celles créées avant (et les macros du
  perso écrites de la même façon, pour un sort du grimoire) y sont reprises.

## 0.7.81 · 07/12/2026

- Nouveau module Macros (rubrique « Macros », section Interface) : choisis un sort de ton grimoire, les cibles dans
  l'ordre (survol, cible, focus, soi-même ; ami ou ennemi selon le sort), vois la macro, donne-lui un nom et crée-la
  dans les macros du perso, avec l'icône du sort. Les macros créées par Hydre sont listées à droite : modifier,
  supprimer. Jamais en combat (le jeu l'interdit).

## 0.7.80 · 07/12/2026

- Métiers, Désenchanter : lien « Tout mettre à vendre » en bas du panneau : tous les objets du panneau passent dans
  la liste « à vendre », sauf ceux « à garder ». Seulement quand le module Marchand est activé.

## 0.7.79 · 07/12/2026

- Métiers, Désenchanter (perso pas enchanteur) : avec seulement des objets liés dans les sacs (qu'on ne peut pas
  envoyer à l'enchanteur), la ligne sous les sacs apparaît quand même (« 3 objets liés à vendre ou désenchanter »),
  pour ouvrir le panneau et les mettre à vendre. Seulement quand le module Marchand est activé.

## 0.7.78 · 07/12/2026

- Marchand, panneau chez le marchand : « Place dans les sacs » ne chevauche plus sa valeur (passée à la ligne quand
  elle est trop longue).

## 0.7.77 · 07/12/2026

- Liste « à vendre » partagée : elle passe dans Hydre lui-même (ta liste actuelle est reprise), Marchand la vend
  comme avant.
- Métiers, Désenchanter : Maj + clic droit sur un objet le met « à vendre » (il quitte le panneau, sa case montre
  « à vendre » un instant) ; ligne « N objets impossibles à désenchanter · Mettre à vendre » pour les objets que le
  jeu refuse de désenchanter. Seulement quand le module Marchand est activé.
- Marchand : sous chaque objet « à vendre », d'où il vient (depuis Désenchanter, ne peut pas être désenchanté) ; un
  trait turquoise marque ceux tout juste ajoutés, jusqu'à la fermeture du marchand.

## 0.7.76 · 07/12/2026

- Buffs et auras : en groupe, un membre trop loin n'est plus proposé, même quand il est ta cible ; la portée est
  revue chaque seconde en groupe (avant : toutes les 5 s), le bouton suit quand on s'éloigne ou se rapproche.

## 0.7.75 · 07/12/2026

- LFG : fenêtre « Messages reçus » (nouvelle, à placer en mode édition), montrée tant que ton annonce est en ligne et
  qu'un joueur t'a chuchoté : une ligne par joueur, avec sa classe et son niveau quand il est dans ta dernière
  recherche, le rôle deviné de son message (en vert s'il comble ce qui manque) et son message ; « Inviter »,
  « Répondre » (ouvre le chuchotement), « Ignorer ». Se ferme quand tu retires l'annonce.

## 0.7.74 · 07/12/2026

- LFG, « Ton annonce » : plus de ligne « 0 candidat » (sur Forever, on ne postule pas à un groupe, on chuchote au
  chef) ; l'infobulle d'« Inscrire » le dit.

## 0.7.73 · 07/12/2026

- LFG : le nombre à côté de chaque donjon compte seulement les groupes où tu peux aller (en groupe : ceux qui vous
  prennent tous) ; plus les groupes sans place pour toi ni les joueurs seuls.

## 0.7.72 · 07/12/2026

- LFG : plus d'erreur « C stack overflow » en cliquant un donjon en groupe : un évènement du jeu reçu pendant
  l'affichage ne relance plus l'affichage sans fin.

## 0.7.71 · 07/12/2026

- LFG : un groupe inscrit pour plusieurs donjons compte (et se montre) pour chacun, plus seulement pour le premier :
  le nombre de groupes par donjon correspond à ce qu'il y a vraiment.

## 0.7.70 · 07/12/2026

- LFG en groupe : le rôle choisi dans Hydre est donné au jeu (« ton rôle », clic sur une tuile, et pour tout le groupe
  au moment d'« Inscrire ») : l'annonce montre aux autres le même rôle qu'Hydre, et plus « dégâts » par défaut.

## 0.7.69 · 07/12/2026

- Relevé /hydre candidats (pour la fenêtre des candidats du LFG) : ce que le jeu montre des candidatures à ton annonce
  (état, message, nom, classe, niveau et rôles de chaque joueur). Rien n'est accepté ni refusé.

## 0.7.68 · 07/12/2026

- Métiers, Désenchanter : quand il ne reste dans les sacs que des objets « à garder », le panneau s'ouvre quand même,
  objets grisés (« 1 objet à garder ») et bouton grisé ; un clic droit rend l'objet au panneau. Avant, le panneau
  restait fermé et on ne pouvait plus les retrouver.
- Métiers, Désenchanter : un objet que le jeu dit « Ne peut pas être désenchanté » (comme la Baguette magique
  supérieure fabriquée) n'est plus jamais proposé.

## 0.7.67 · 07/12/2026

- Relevé /hydre deliste (objets fabriqués non proposés au désenchantement) : chaque objet vert ou mieux des sacs, ce
  que le jeu en dit (qualité, sorte, niveau, lié) et ce qu'en fait le panneau Désenchanter.

## 0.7.66 · 07/12/2026

- Relevé /hydre buffsgroupe (le bouton des buffs ne propose que toi en donjon) : pour chaque membre du groupe, ce que
  le jeu en dit (nom, classe, niveau, effets lisibles, portée), puis ce que le module Buffs en garde.
- Buffs et auras : un membre du groupe hors de vue ou trop loin n'est plus proposé (le bouton restait bloqué sur lui
  et le sort ne partait pas) ; le bouton passe à ceux qui sont à portée.
- Buffs et auras : en donjon, les membres du groupe ne reviennent plus en double comme « joueurs croisés ».

## 0.7.65 · 07/12/2026

- LFG : bloc « Ton annonce » en haut à droite. « Inscrire · Cimetière » met ton groupe (ou toi seul) dans la
  recherche de groupe du jeu pour le donjon choisi à gauche (nom coupé s'il est trop long) ; ensuite « en ligne »
  et depuis combien de temps, le donjon, le nombre de candidats, et « Retirer ». En groupe, seul le chef a les
  boutons.

## 0.7.64 · 07/12/2026

- Métiers, liste d'achat : le panneau ne s'affiche plus chez le marchand quand tu joues un autre perso que celui à qui
  est la liste (la liste de la forge de Bière Bénite n'apparaît plus sur ton travailleur du cuir).
- Métiers, liste d'achat : « Place dans les sacs » ne chevauche plus sa valeur (« 6 à prendre · 23 libre(s) »).

## 0.7.62 · 07/12/2026

- Essai /hydre lfgliste (pour inscrire son groupe depuis le LFG) : Hydre inscrit le groupe (ou toi seul) dans la
  recherche du jeu pour un donjon, d'abord dans la commande tapée, puis par une minuterie, et retire l'annonce au
  bout de 3 s à chaque fois. Le chat dit si le jeu l'a acceptée ou bloquée.

## 0.7.61 · 07/12/2026

- LFG en groupe : « Ton groupe » remplace « Je joue » : chaque membre avec son rôle (celui du jeu, sinon deviné
  d'après sa classe ; un clic le change, clic droit le rend), les places libres, ce qui manque, qui est chef.
- LFG en groupe : « Une place pour vous » ne garde que les groupes qui ont assez de places pour vous tous et de la
  place pour vos rôles ; « Les autres » en lignes courtes grisées, avec la raison (« 2 place(s), vous êtes 3 »).
- LFG en groupe : « Pour compléter ton groupe » range les joueurs seuls : ceux qui comblent un rôle manquant d'abord
  (trait vert), grisés si leur rôle est déjà là ou s'ils sont trop bas pour le donjon ; « Inviter » seulement si tu
  es chef. Les donjons « Pour vous » tiennent compte du niveau de tout le groupe.
- LFG en groupe : « ton rôle : dégâts » sous ce qui manque : un clic ouvre les rôles de ta classe ; le rôle choisi
  est aussi donné au jeu quand il le permet, pour que le groupe le voie.

## 0.7.60 · 07/12/2026

- LFG : un double clic sur « Demander » ou « Inviter » n'envoie plus deux fois la même chose.
- LFG : « Inviter » vérifie d'abord que tu peux inviter : pas chef du groupe (ni assistant en raid) ou groupe de 5
  plein, un message le dit dans le chat et le joueur n'est pas noté « invité ».
- LFG, Langues : la langue de ton jeu est toujours cochée et verrouillée (« toujours ») : le jeu la renvoie de toute
  façon, cochée ou non.

## 0.7.59 · 07/12/2026

- Leveling, Talents : curseur « Points dépensés » sous les arbres. Il fait défiler le plan suivi niveau par niveau : les
  arbres montrent les points prévus jusqu'au niveau choisi (« 1 » 3 » : rang à ce niveau » rang du plan entier), le
  journal grise ce qui a été pris après, avec un repère « au niv. 31 ». « tout le plan » revient à l'affichage normal ;
  pendant l'aperçu, un clic sur un talent ne change pas le plan.

## 0.7.58 · 06/12/2026

- LFG : catégories et donjons relus quand le jeu change sa liste (au premier affichage, à chaque niveau gagné) ;
  avant, une liste encore vide à l'ouverture restait vide jusqu'au /reload. Une catégorie sans donjon n'est plus
  proposée.
- LFG : quand seul le français est coché dans « Langues », le message chuchoté au chef est en français (classe, rôle
  et donjon compris), avec son propre modèle modifiable ; « en français » est écrit sous le message.
- LFG, nouveaux groupes : après « Actualiser », un groupe apparu depuis la recherche précédente a un halo à la couleur
  d'Hydre qui pulse trois fois, puis garde son liseré et « nouveau » jusqu'à la recherche suivante ; un nouveau
  joueur seul a sa ligne éclairée. Le nombre de nouveaux est écrit à côté d'« Actualiser » et dans « Une place pour
  toi ».
- Essai /hydre lfgauto : une recherche de groupe sans clic, pour vérifier si le jeu la bloque (elle l'est : pas
  d'actualisation automatique possible).

## 0.7.57 · 06/12/2026

- LFG, « Demander » : la demande n'est plus notée « envoyée » quand le jeu n'a rien envoyé (pendant un combat de boss,
  ou message refusé) ; la fenêtre de chuchotement du jeu s'ouvre alors vers le chef, pour lui écrire toi-même. Un
  message trop long (plus de 255 caractères, une lettre accentuée compte double) est coupé proprement au lieu d'être
  refusé par le jeu.
- LFG, « Je joue » : le rôle choisi est à la couleur d'Hydre (liseré, icône et nom).

## 0.7.56 · 06/12/2026

- Buffs et auras, paladin : un joueur qui porte déjà une bénédiction plus forte que la tienne (rang plus haut d'un
  autre paladin, ou bénédiction supérieure) n'en reçoit plus de proposition, même quand elle finit bientôt.
- Buffs et auras, toutes les classes : même règle pour Robustesse, Marque du fauve, Intelligence des arcanes... : un
  rang plus fort déjà posé par un autre joueur (ou la version de groupe) n'est plus proposé à remplacer.
- LFG, joueurs seuls : moins de « ? » à la place du nom. Quand le jeu ne donne pas le nom du chef, Hydre prend celui du
  joueur seul ; un nom que le jeu cache aux addons est quand même affiché (sans bouton Inviter : le jeu le refuserait).
- LFG, combat de boss : le jeu y cache toutes les annonces aux addons. Les annonces déjà relevées restent justes
  (avant, elles se vidaient et passaient toutes dans « Pour toi » avec un chef inconnu) ; une recherche faite pendant
  le combat le dit au lieu de « rien trouvé ».

## 0.7.55 · 05/12/2026

- Buffs et auras, chaman : les enchantements d'arme (Croque-roc, Langue de feu, Arme de givre, Furie-des-vents).
  Un seul choisi à la fois dans « Mes buffs » (bouton rond) ; le bouton le propose quand ton arme en main droite n'en
  porte plus, ou quand il finit bientôt, au meilleur rang appris. Nouvelle partie « Arme » : ton arme, ce qu'elle
  porte et ce qui est prévu. Une arme qui porte déjà une pierre à aiguiser ou une huile compte comme faite (le jeu ne
  dit pas lequel est posé).
- Essai /hydre bouclier : ce que le jeu laisse lire du Bouclier de foudre, hors combat et en combat (en combat :
  aucun effet, même sur toi).
- Buffs et auras, paladin : un PNJ allié pris pour cible n'est plus proposé (seuls les joueurs et leurs familiers).
- Buffs et auras : un clic à la souris sur le bouton ne déclenche plus « action interdite » (le sort partait au
  clavier seulement depuis 0.7.53).

## 0.7.54 · 05/12/2026

- Buffs et auras : « Remercier qui te buffe ». Quand un autre joueur te pose un effet bénéfique, une émote au hasard
  vers lui (merci, révérence, salut ou acclamer). Seulement hors groupe et hors donjon, jamais en combat, une fois par
  joueur toutes les 2 min. Coupé au départ.
- Buffs et auras : la touche du bouton se règle maintenant dans l'en-tête de l'aperçu (petite case à droite de
  « Touche »).
- Essai /hydre roles (pour les futurs buffs selon le rôle) : le rôle de chaque membre du groupe tel que le jeu le
  donne (rôle choisi, tank principal, ligne du raid) et tes rôles cochés dans la recherche de groupe. Rien n'est changé.

## 0.7.53 · 05/12/2026

- Buffs et auras : « Les joueurs croisés ». Dehors comme en donjon, après la cible, toi et le groupe, le bouton propose aussi
  les joueurs amis autour de toi à qui il manque ton buff (ceux cochés pour la cible ; paladin : la bénédiction de sa
  classe). Le bouton cible le joueur par son nom, lance le sort et te rend ta cible d'avant (même façon de faire que
  WarbandKeeper). Jamais en ville ou à l'auberge, ni à cheval ou en vol, ni sur un joueur en combat, ni sur
  un joueur JcJ si tu ne l'es pas ; le buff d'un autre joueur n'est jamais remplacé. Un joueur que le jeu refuse (hors
  de vue...) est passé 2 min. Coupé au départ ; activé, les barres de nom des joueurs amis s'allument et celles des PNJ
  amis se coupent (remises comme avant quand on le coupe). Les icônes « au-dessus des alliés » s'affichent aussi sur
  eux.

## 0.7.52 · 05/12/2026

- Buffs et auras, étape 3 : « Au-dessus des alliés ». L'icône du buff qui te reste à donner apparaît au-dessus de
  chaque allié qui ne l'a pas (sur sa barre de nom, trois au plus), avec un petit aperçu sur la page et une taille au
  choix. Pour voir seulement : c'est toujours le bouton qui lance le sort. Coupé au départ ; activé, les barres de nom
  alliées s'allument, et sont remises comme avant quand on le coupe. En combat, les icônes restent figées.
- Dressage des bêtes : « Enseigner la sélection » n'est plus bloqué par le jeu (« action interdite ») : Hydre clique pour toi la ligne de la technique dans la liste du Dressage, puis « Dresser ». Un rang par clic ; si sa ligne n'est pas visible, Hydre dit jusqu'où faire défiler la liste.
- Micro-menu : raccourci « LFG d'Hydre » (trois silhouettes), qui ouvre la page LFG d'Hydre (un second clic la ferme). À ajouter depuis « Raccourcis possibles » dans les réglages du micro-menu ; absent quand le module LFG est coupé.

## 0.7.51 · 05/12/2026

- Essai pour l'étape 3 des buffs : /hydre allies. Pour chaque membre du groupe (et la cible amie), dit si sa barre
  de nom et ses cadres de groupe sont trouvés, et y pose une icône d'exemple pendant 20 s. Les barres de nom alliées
  sont allumées le temps de l'essai, puis remises comme avant.
- LFG, « Mes demandes » : un nom long est coupé avant « en attente · 0 min », il ne passe plus dessous.
- LFG, « Joueurs croisés » : le lieu et la date sont coupés avant les étoiles ; le texte entier au survol.
- LFG : bouton « Langues » à côté d'« Affiner » : les langues des groupes cherchés, en cases à cocher dans une liste compacte, avec « tout » et « aucun » en haut (bouton : « Langues · EN FR », ou leur nombre au-delà de trois). Au départ : celles de la recherche de groupe du jeu ; aucune cochée : toutes.
- LFG : avec beaucoup de groupes (plusieurs langues), « Actualiser » ne fige plus le jeu : résultats lus par paquets, page redessinée une fois par rafale, 30 groupes au plus par partie (le nombre total reste dans le titre).
- Micro-menu, infobulle des amis : un ami Battle.net dans WoW dont le perso n'est pas lu (autre version du jeu, ou pas encore chargé) montre son nom Battle.net, sans « 0 » pour niveau.
- LFG, message préparé : les zones aussi en anglais (« Excavations : les Paluns » » « Excavation Site: Wetlands »), et les donjons propres à Forever (Ruins of Lordaeron, City of Dalaran, Alcaz Prison...).

## 0.7.50 · 05/12/2026

- Buffs et auras, étape 2 : plusieurs paladins dans le groupe. Une colonne par paladin (quatre au plus) : son nom,
  d'où vient son plan (Hydre, PallyPower ou « sans addon »), les bénédictions qu'il connaît, et ce qu'il donne à
  chaque classe. Ta colonne se règle comme avant.
- Doublons (la même bénédiction de deux paladins sur une classe) entourés de rouge, et dits en clair en bas.
- « Répartir » : une bénédiction différente par classe pour chaque paladin, selon ce qu'il connaît (Rois d'abord,
  puis Puissance pour les combattants, Sagesse pour les lanceurs de sorts), et une aura différente à chacun ; le
  plan est envoyé aux autres paladins, qu'ils aient Hydre ou PallyPower.
- « Suivre le plan reçu » : un plan envoyé par un autre paladin remplace le tien (coupé : tu gardes tes choix).
- Auras : une chacun, en colonnes comme les bénédictions.

## 0.7.49 · 05/12/2026

- Nouveau module « Buffs et auras » (rubrique dans la section Interface, sous Curseur) : buffs à la volée, étape 1.
- Un bouton flottant propose le buff qui manque ou qui finit bientôt : sur la cible, puis sur toi, puis sur le
  groupe. Un clic (ou la touche choisie) lance le sort, au meilleur rang que la cible peut recevoir. Rien n'est
  lancé tout seul, et rien ne change en combat. Sa place se règle dans le mode édition.
- Rubrique Buffs : aperçu du bouton et des trois suivants ; réglages (afficher, hors combat seulement, ordre, prévenir
  N minutes avant la fin, taille, touche) ; « Mes buffs » : pour chaque sort connu, cible / toi / groupe à cocher ;
  « Groupe » : qui a quoi.
- Paladin : bénédiction choisie pour chaque classe (et les familiers), et l'aura à rappeler quand tu n'en as aucune.
- Chasseur : l'aspect à rappeler quand tu n'en as aucun (guépard et meute comptent, mais ne sont jamais proposés) ;
  Aura de précision dans « Mes buffs ».
  Plusieurs paladins dans le groupe : prochaine étape.
- Mode réduit du bouton : l'icône seule avec sa touche ; son liseré prend la couleur de qui reçoit le buff.
- Icônes de classe et d'objet (partout dans Hydre) : liseré net et complet à toutes les tailles, plus de contour rogné sur les petites icônes.
- Micro-menu : pastilles des amis et de la guilde bien rondes, à la couleur d'Hydre (couleur de classe si elle est choisie).
- Logo d'Hydre (fenêtre, panneaux, bouton de la minicarte, mode édition) : à la couleur d'Hydre, donc aussi en couleur de classe si elle est choisie.
- Taille de la fenêtre : « 100 % » correspond maintenant à l'ancien 115 % (traits fins et liserés nets).

## 0.7.48 · 04/12/2026

- LFG : les groupes sans place pour toi (grisés) montrent aussi les icônes de classe de leurs membres.
- LFG : la colonne de gauche porte le nom de la catégorie cherchée (« Quêtes et zones »...), plus seulement
  « Donjons » ; les noms trop longs s'arrêtent plus tôt, sans toucher les niveaux.

## 0.7.47 · 04/12/2026

- Nouveau module « LFG » (rubrique sous Quêtes) : la recherche de groupe du jeu vue depuis le perso en jeu.
- « Je joue » : tank, soins, dégâts (seulement les rôles de la classe), gardé pour chaque perso. « Je cherche » :
  la catégorie du jeu (donjons au départ) ; « Affiner » : choisir un ou plusieurs donjons.
- « Actualiser » lance la recherche du jeu (le jeu ne permet de chercher que sur un clic).
- À gauche, les donjons rangés par niveau : pour toi, bientôt, trop faciles, avec le nombre de groupes trouvés ;
  clic sur un donjon : ne montrer que lui.
- Au milieu, les groupes où il manque un de tes rôles (membres et places libres rangés tank, soins, dégâts ; annonce ; buffs que tu apportes),
  puis les autres groupes, puis les joueurs seuls (« Inviter »).
- « Demander » chuchote au chef un message préparé en anglais (classe, niveau, rôle, nom anglais du donjon) ; le
  modèle se change dans « Mon message ». « Mes demandes » : en attente, a répondu (avec la réponse), gardées 3 h,
  vidées quand tu entres dans un groupe.
- « Joueurs croisés » : les joueurs de tes groupes, notés de 1 à 3 étoiles ; un joueur noté une étoile qui entre dans
  ton groupe est signalé dans le chat.
- Icônes de classe et d'objet (partout) : le liseré fin ne perd plus un de ses côtés selon l'endroit où l'icône
  est posée.

## 0.7.46 · 04/12/2026

- Curseur : traînée derrière le cercle quand la souris bouge, au choix : aucune (au départ), ronds, trait,
  étincelles, comète. Elle prend la couleur et l'opacité du cercle et s'efface derrière la souris. Chaque type a
  son allure : ronds nets, trait continu qui s'affine, étoiles scintillantes, comète lumineuse.
- Micro-menu : l'icône survolée passe au turquoise d'Hydre (avant : blanc).
- Leveling, onglet Maître : l'onglet « Familier » (ou « Démons ») choisi est souligné comme les autres.
- Réglages : « Couleur d'Hydre : couleur de classe » remplace le turquoise par la couleur de classe du perso en jeu
  (boutons, rubrique active, interrupteurs, curseurs...), après un /reload. Le logo garde son turquoise.
- Nouveau réglage « Longueur de la traînée » (de 4 à 30 : 0,6 s à 10, près de 2 s à 30). L'aperçu montre maintenant deux bandes : « Cercle » et « Traînée ».

## 0.7.45 · 04/12/2026

- Nouvelle rubrique « Curseur » (module Interface, sous Micro-menu) : un cercle autour de la souris, pour ne plus la
  perdre. Trois styles (anneau, anneau et point, halo doux), à choisir d'un clic dans l'aperçu.
- Toujours ou seulement en combat ; grossit quand on secoue la souris ; caché pendant qu'on tourne la caméra.
- Couleur (classe du perso en jeu, turquoise d'Hydre, blanc, or, vert, rouge, violet), taille, épaisseur, opacité.

## 0.7.44 · 04/12/2026

- Marchand, étape 3 : onglet « Vente » à côté de « Réassort ». Réglages : vendre les objets gris, vendre aussi les
  objets marqués « à vendre », vendre tout seul (coupé au départ ; sinon bouton « Vendre » du panneau).
- Deux listes communes au compte : « À vendre » et « Jamais vendre » (un gris de quête qu'on veut garder...). On y
  ajoute un objet par son nom ou en le glissant ; « retirer » pour l'enlever.
- « Gagné · 30 j » : ce que les ventes ont rapporté, combien d'objets, et par perso.
- Panneau chez le marchand : section « À vendre » (quantité, prix de vente), ligne « Vente » au bilan, bouton
  « Vendre » à côté d'« Acheter ». Le panneau s'ouvre aussi quand il n'y a que des objets à vendre.
- Tout seul : Hydre vend d'abord, puis achète.

## 0.7.43 · 04/12/2026

- Marchand, étape 2 : chez un marchand, un panneau « Hydre · chez ce marchand » se colle à droite de sa fenêtre
  quand ce marchand vend au moins un objet qui manque au perso en jeu. Ce que ce marchand vend (quantité, prix), ce qu'il ne vend pas (et
  qui le vend, si Hydre l'a déjà vu), le prix de l'achat et la place dans les sacs. Bouton « Acheter ».
- En bas de l'onglet Réassort : « Acheter tout seul à l'ouverture d'un marchand » (coupé au départ) et « Ne jamais
  dépenser plus de » (5 po par passage au départ, de 1 à 100 po).
- Hydre retient les prix des marchands : la colonne « Prix » de l'onglet Réassort se remplit.
- Les objets vendus par lot (flèches, balles...) s'achètent par lots entiers.

## 0.7.42 · 04/12/2026

- Nouveau module « Marchand » (rubrique sous Rangement), étape 1 : onglet « Réassort ». Pour chaque perso, les
  objets qu'il doit toujours avoir sur lui : ce qu'il a dans ses sacs, combien garder, ce qui manque.
- Section « Suggéré » : Hydre lit les sorts que le perso connaît et propose leurs composants (Symbole de divinité,
  Symbole des rois, Poudre des arcanes, Ankh...), avec une quantité de départ. « Ajouter » ou « Non ».
- « Ajouter un objet » : par son nom, ou en glissant un objet des sacs sur la liste.
- Les achats chez le marchand viendront à l'étape suivante.

## 0.7.41 · 04/12/2026

- Essai pour le futur module Marchand : /hydre composants liste les sorts connus du perso qui demandent un
  composant, et vérifie les objets que le réassort proposera (nom dans le jeu, combien le perso en a).

## 0.7.40 · 04/12/2026

- Micro-menu : l'heure garde vraiment sa taille (juste après la connexion, elle restait parfois petite).
- Micro-menu : le nombre d'amis et de membres de guilde en ligne est dans une petite pastille verte.

## 0.7.39 · 04/12/2026

- Mode édition : quatre petites flèches autour de l'élément choisi pour le déplacer au pixel près (Maj-clic : 10
  pixels). Les flèches du clavier font pareil tant qu'un élément est choisi.

## 0.7.38 · 04/12/2026

- Micro-menu : les nombres sur les icônes (amis, guilde, sacs) sont plus lisibles : un peu plus grands, plus gras,
  avec une légère ombre.

## 0.7.37 · 04/12/2026

- Leveling, Maître : un sort n'apparaît plus deux fois au même niveau avec deux rangs (ex. « Totem de Peau de
  pierre » 1 et 2 au niveau 14 alors que le rang 1 était déjà appris). Un rang mal deviné lors d'une ancienne visite
  du maître est retiré tout seul. Vérifié pour toutes les classes : le même défaut touchait aussi le prêtre, le
  druide, le mage, le chasseur et le maître des familiers ; tout est corrigé de la même façon.

## 0.7.36 · 04/12/2026

- Micro-menu : le raccourci Hydre reprend le dessin du logo (les trois têtes) au lieu des trois cous seuls, qui
  ressemblaient à une fourche.

## 0.7.35 · 03/12/2026

- Rangement, onglet « Or » : à droite, les besoins de chaque perso. Leveling y met les sorts à acheter chez le
  maître de classe (maintenant et, si on veut, au prochain palier) et les grimoires du démoniste ; Métiers y met la
  liste d'achat. Au survol d'un besoin : le détail, sort par sort ou objet par objet, avec les prix.
- Un perso garde de quoi payer ses besoins en plus de sa réserve. S'il n'a pas assez, le perso central lui envoie
  ce qu'il faut (réserve complétée) : « reçoit N » en or dans la liste, total « Besoins » en bas.
- Jusqu'où couvrir : curseur « Couvrir d'avance » (0 à 10 niveaux au-delà du niveau de chaque perso ; 2 par défaut,
  le prochain palier) et, pour un perso, colonne « Jusqu'au » dans la liste (clic : niveau choisi, ou « Comme les
  autres » ; un petit point le signale ; oublié quand il l'atteint). Les paliers couverts sont regroupés sur une ligne
  (« Maître, niveaux 30 à 34 »).
- Interrupteurs : couvrir les besoins depuis le perso central, envoyer l'or tout seul au courrier.
- Colonne « Mouvement » : une petite flèche au lieu de « envoie » (verte, vers le haut) et « reçoit » (or, vers
  le bas) ; le mot et le montant exact au survol de la ligne.
- Boîte aux lettres, sur le perso central : une lettre d'or à chaque perso qui en a besoin (« pour ses besoins »),
  tant que son or le permet. L'or déjà envoyé, qui attend au courrier, n'est pas renvoyé.
- Trésor : nouveau repère « Centralisé » sur la période choisie (reçu par le perso central, et ce qu'il a renvoyé
  aux persos). Il remplace « Centralisé · 30 j » de l'onglet « Or ».
- Micro-menu : l'heure garde sa taille, proportionnée à celle des raccourcis (elle rapetissait parfois).

## 0.7.34 · 03/12/2026

- Rangement, nouvel onglet « Or » : un perso garde l'or du compte ; chacun des autres garde une réserve (5 po par
  défaut ; propre à un perso au clic sur sa réserve : petite fenêtre avec un curseur de 0 à 200 po) et lui envoie le reste.
- La liste montre l'or de chaque perso, sa réserve et ce qu'il enverra ; en bas, le total à centraliser.
- « Centralisé · 30 j » : ce que le perso central a reçu, et en combien de lettres.
- Boîte aux lettres : dans « Envoyer aux persos », une ligne « Or » pour le perso central, dans la même lettre que
  ses objets ; interrupteur pour envoyer l'or tout seul à l'ouverture de la boîte.
- Micro-menu : nouveau raccourci « Ranger le compte » (dans les raccourcis possibles, à glisser sur la barre) : lance
  le rangement de tout le compte ; au survol, le nombre d'étapes. Absent quand Rangement est coupé.
- Micro-menu : le raccourci Hydre prend le dessin des autres (les trois cous, au trait, gris clair, blanc au
  survol) au lieu du logo en tuile.

## 0.7.33 · 03/12/2026

- Rangement : plus d'erreur Lua à l'ouverture de la rubrique quand l'onglet « À recevoir » n'a encore jamais été
  ouvert.

## 0.7.32 · 03/12/2026

- Nouveau module Interface, dans une nouvelle section du menu (sous Quêtes) : le micro-menu d'Hydre.
- En haut de l'écran, l'heure ; au survol de l'heure (ou toujours, réglage), les raccourcis de chaque côté :
  Hydre, Personnage, Grimoire, Talents, Quêtes, Carte, Courrier, Pierre de foyer, Amis, Guilde, Sacs, Recharger,
  Menu du jeu. Chacun ouvre la fenêtre du jeu ; le micro-menu du jeu n'est pas touché.
- Repères sur les icônes : point de talent à placer et courrier arrivé (turquoise), quêtes finies à rendre (or), amis
  et guilde en ligne (vert), places libres dans les sacs.
- Survol : l'heure donne, dans une infobulle centrée sur elle, l'heure en grand, l'autre heure, les images par
  seconde et la latence (en vert, or ou rouge) ; Amis (persos et Battle.net) et Guilde, la liste des connectés.
- Rubrique « Micro-menu » : afficher, raccourcis toujours ouverts, heure du royaume, taille des raccourcis (20 à 50 px, l'heure suit), repères,
  latence, listes.
  Place de la barre : mode édition.
- Choisir les raccourcis par glisser-déposer : la barre telle qu'à l'écran, et dessous la ligne des raccourcis
  possibles. De la ligne vers la barre : ajouté (un trait blanc marque où il tombera) ; de la barre vers la ligne :
  retiré ; sur la barre : changé de place, du même côté de l'heure ou de l'autre. La barre en jeu suit tout de suite.

## 0.7.31 · 03/12/2026

- Panneau « Hydre · plan de talents » : le plan suivi et les points libres passent sous le nom du perso (ils
  chevauchaient un nom long).
- Panneau des talents : plus d'erreur Lua quand on ouvre les talents avant d'avoir ouvert le Leveling.

## 0.7.30 · 03/12/2026

- Nouveau panneau « Hydre · plan de talents », collé à droite de la fenêtre des talents du jeu (il se ferme avec
  elle) : le perso, le plan suivi et les points libres, le prochain talent, un bouton « Placer le point » et le
  journal (prévus, prochain, talents pris avec date et temps de jeu).
- En bas, « Placer les points tout seul » : le même réglage que dans l'onglet Talents du Leveling.
- Sans point libre ou en combat, le bouton est grisé. La fenêtre des talents du jeu n'est pas modifiée.

## 0.7.29 · 03/12/2026

- Nouvelle barre d'XP d'Hydre, aux couleurs de l'addon : XP faite en couleur de classe, repos en turquoise, XP des
  quêtes finies à rendre en or pâle, un repère tous les 10 %. La barre du jeu n'est pas touchée.
- Textes sur deux lignes, pour que rien ne se chevauche sur une barre étroite : au-dessus, niveau, pourcentage et
  XP à faire à gauche, temps avant le niveau à droite ; en dessous, repos et quêtes à rendre à gauche, XP par heure
  (et XP de la séance) à droite. Textes en taille normale, avec une ombre pour bien se lire sur le décor. Survol : tous les chiffres (XP du niveau, à faire, repos, quêtes, XP par heure,
  niveau suivant dans, séance).
- XP par heure : sur la séance après 10 minutes de jeu, sinon sur les 7 derniers jours.
- Réglages dans le Leveling, nouvel onglet « Barre » (les mêmes pour tous les persos) : aperçu, afficher la barre,
  cacher au niveau maximum, textes au survol seulement (un interrupteur), et chaque texte à montrer ou non.
- Place et taille (largeur, hauteur) : dans le mode édition, où la barre a son cadre « Barre d'XP ». Par défaut,
  elle est au-dessus des barres d'action du jeu.
- Mode édition : un élément très fin s'attrape quand même facilement.

## 0.7.28 · 03/12/2026

- Nouveau mode édition (icône à quatre flèches en haut à droite de la fenêtre, ou `/hydre edit`) : la fenêtre d'Hydre se cache et chaque
  élément déplaçable d'Hydre a un cadre turquoise à son nom, même s'il est caché d'habitude (cadre pâle).
- On le glisse pour le déplacer. Le magnétisme l'accroche à la grille, au centre et aux bords de l'écran et aux
  autres éléments.
- Clic sur un élément : sa position (et sa taille quand elle se règle) se tape dans un petit panneau ;
  « Remettre à sa place » rend la place d'origine.
- La barre du mode édition est une hydre : le logo au centre et trois têtes au bout de leur cou, Grille (clic :
  montrer ou cacher ; molette : taille), Aimant (magnétisme) et Tout remettre. Un cou turquoise veut dire
  activé, gris coupé ; « Terminer » est dessous. Un quatrième cou sort du contour turquoise du logo par une base
  évasée et va, en s'épaississant, jusqu'à une tête d'hydre posée sur le cadre de l'élément choisi. Le panneau de position est compact.
- La barre (par son logo) et le panneau se glissent où l'on veut ; leur place est gardée. Clic droit sur le
  logo : ils reviennent à leur place. « Tout remettre » demande d'abord une confirmation (Oui / Non).
- Pour l'instant : « Réunir les composants » et « Trajet du rangement » (leur place d'avant est gardée). Par
  défaut, « Réunir les composants » est maintenant à gauche du trajet : les deux ne se recouvrent plus.
  Échap, « Terminer » ou un combat font sortir du mode édition.
- Le panneau Désenchanter reste toujours collé aux sacs : il ne se déplace plus.

## 0.7.27 · 03/12/2026

- Rangement : nouveau bouton « Ranger tout le compte », avec à côté le nombre d'étapes et de persos. Il ouvre une
  fenêtre libre avec le trajet perso par perso : le perso en jeu d'abord, puis ceux qui envoient, ceux qui
  reçoivent, et le perso Banque et le perso HV en dernier.
- Dans chaque bloc : relever le courrier, sortir de la banque ce qui part, ranger en banque, envoyer (une ligne
  par perso). Chaque ligne se coche toute seule, avec un message dans le chat. La fenêtre revient d'un perso à
  l'autre jusqu'à ce que tout soit fait, ou qu'on la ferme.
- Le trajet est fait pour le moins de connexions : chaque perso passe après ceux qui lui envoient et fait tout en
  une fois. Le perso en jeu commence par ce qu'il peut faire tout de suite (sortir, envoyer). S'il attend des
  envois, il revient en fin de trajet (« revient ») pour relever et ranger. En haut, le prochain perso à connecter.
- Un objet lié (porté une fois, lié quand ramassé, de quête) n'est plus proposé à l'envoi : ni dans le trajet, ni
  dans le rangement, ni dans la ligne « à désenchanter » sous les sacs. Hydre l'apprend à la connexion de chaque perso
  (et pour la banque, à son ouverture).
- La fenêtre du trajet ne montre que la suite : les étapes faites et les persos finis disparaissent (l'avancement
  en haut les compte toujours).
- La fenêtre du trajet revient à chaque connexion tant que le rangement n'est pas fini. La croix la cache
  jusqu'à la prochaine connexion ; le trait la réduit à son titre et à l'avancement ;
  le cercle barré annule le rangement.
- Survol d'une ligne : chaque objet dit d'où il vient (« Malachite 6 : 4 dans le courrier, 1 de ... »).
- Pendant ce rangement, « Ranger, puis trier » à la banque sort d'abord ce qui doit partir (partie « Sortir de la
  banque » du panneau), puis range le reste ; il n'y a plus qu'à l'envoyer à la boîte aux lettres.

## 0.7.26 · 03/12/2026

- Rangement, onglet « À recevoir », ligne « Perso HV » : ses règles au-dessus de « Lui partira ». « Équipement que
  personne ne porte » (coupé : il va toujours à l'enchanteur) ; « Surplus de composants » : au-delà de ce nombre
  d'un objet sur tout le compte, le reste part au perso HV (0 : jamais). « Vaut plus de 5 po » est grisé, en
  attendant le futur module HV. Chaque objet dit pourquoi il part (désigné, équipement, surplus).
- Hôtel des ventes : sur le perso HV, un panneau « Hydre · à vendre » se colle à droite de la fenêtre du jeu. Il
  montre ce qu'il a à vendre dans ses sacs, et ce qui est encore en route chez les autres persos.
- Clic gauche sur un objet : il est posé dans la case de vente du jeu, et le prix est mis à 1 pc sous la vente la
  moins chère (le même prix si la moins chère est déjà la vôtre). Sous l'objet : la quantité à mettre en vente
  (retenue pour chaque objet) et la durée. Vous mettez en vente avec le bouton du jeu.
- Clic droit sur un objet du panneau : pas à vendre.
- Désenchanter : le panneau est un peu plus large ; le titre ne passe plus sous « replier », et « Proposer aussi
  les bleus et violets » ne passe plus sous « Activé ».

## 0.7.25 · 03/12/2026

- Rangement, onglet « À recevoir » : nouvelle partie « Rôles du compte », avec deux persos à choisir. Le perso
  Banque reçoit ce dont personne ne se sert et le range dans sa banque (c'est l'ancien perso « banque / HV »). Le
  perso HV reçoit ce qui est à vendre et le garde dans ses sacs.
- Inventaire : clic droit sur un objet, un petit menu dit où il doit aller : comme d'habitude, au perso Banque, au
  perso HV, ou gardé sur moi. Une pastille « banque », « HV » ou « gardé » suit alors son nom. Le choix vaut pour
  tout le compte et passe avant les règles de Rangement (banque, courrier).
- Les objets déjà « gardés sur moi » sont repris tels quels.
- Rangement : les outils de métier (bâtonnets runiques, Silex et amadou, Marteau de forgeron, Pioche de mineur,
  Couteau à dépecer, Clé plate...) restent dans les sacs de qui pratique le métier. Chez un autre perso, ils partent
  au perso qui reçoit ce métier ; ils ne vont plus au perso Banque.

## 0.7.24 · 03/12/2026

- Rangement, onglet Place : le nom du perso « le plus plein » est écrit dans la couleur de sa classe.
- Rangement, onglet À recevoir : les petites lignes sous « Secourisme » et « Objets de classe » ne sont plus coupées
  (« surplus de tissu (Couture) » ; « au perso de la classe le plus haut » sur toute la largeur).

## 0.7.23 · 03/12/2026

- Trois rubriques changent de nom, plus parlantes : Progression devient « Leveling », Savoir-faire devient
  « Métiers », Repaire devient « Rangement » (menu, écran Modules, infobulles, messages ; en anglais : Leveling,
  Professions, Storage). Les réglages sont gardés. La page de présentation suit.

## 0.7.22 · 03/12/2026

- Le panneau d'Hydre à côté de la boîte aux lettres devient « Hydre · courrier », avec des onglets. Nouvel onglet
  « Relever les composants », seulement sur le perso qui reçoit une récupération, quand des lettres en contiennent :
  une ligne par lettre avec son bouton « Relever », et « Relever les N lettres ». Seuls les composants sont pris : le
  reste de la lettre et les autres lettres ne sont pas touchés ; une lettre contre remboursement n'est jamais ouverte.
- L'autre onglet, « Envoyer aux persos », est l'envoi de Repaire, comme avant.
- Nouvel interrupteur « Relever tout seul à l'ouverture » (coupé au départ). Avec « Envoyer tout seul », Hydre envoie
  d'abord (de la place dans les sacs), puis relève. Une seule action à la fois.
- Repaire : un composant de récolte dont personne ne se sert sur le compte part au récolteur : les herbes sans
  alchimiste à l'herboriste, les minerais sans forgeron ni ingénieur au mineur, les cuirs sans travailleur du cuir au
  dépeceur (avant, ils restaient où ils étaient). Les herbes, minerais et cuirs sont reconnus d'après la table de
  récolte de Savoir-faire (Sang-royal, Mage royal, Chardonnier... n'étaient pas reconnus).
  Une herbe qui sert surtout à l'Alchimie (Mage royal : 10 recettes) part à l'herboriste même si un autre métier du
  compte en prend pour une recette (Cuisine, Enchantement, Secourisme...), au lieu de partir à ce métier.
- Panneau « ranger en banque » : clic gauche sur un objet à ranger, il est rangé tout de suite ; clic droit, il
  est gardé sur soi (jamais rangé ni envoyé). Les objets gardés sont listés en bas (« Gardés sur moi ») : clic droit
  pour annuler (avant, un objet gardé disparaissait du panneau, sans moyen de revenir en arrière).
- Panneau du courrier, onglet « Envoyer aux persos » : clic gauche sur un objet, il part seul tout de suite (au
  nombre exact pour une récupération) ; clic droit, il est gardé sur soi, comme avant.
- Panneau « à récupérer » de la banque : après « Tout sortir », la banque est triée (les trous laissés par les piles
  sorties disparaissent).

## 0.7.21 · 03/12/2026

- Récupérer les composants, étape 3 : sur un perso qui doit envoyer des composants, le panneau d'envoi de Repaire
  (à la boîte aux lettres) les ajoute tout seul, dans une lettre à part « récupérer pour Travail du cuir » ; « Envoyer »
  ne joint que ce qu'il faut : une pile trop grosse est d'abord coupée dans une case libre des sacs, puis la lettre
  part avec le nombre exact (le jeu joignait sinon la pile entière : 60 au lieu de 56). La fenêtre du trajet se
  coche.
- Si ces composants sont dans sa banque, le panneau « à récupérer » s'ouvre aussi à sa banque (« À envoyer à X ») :
  « Tout sortir », puis la boîte aux lettres.
- Repaire ne range plus en banque et n'envoie plus ailleurs les composants qu'un perso doit envoyer pour une
  récupération.
- Fenêtre du trajet : une étape faite se voit bien (rond vert coché, texte vert, « fait » à droite), un perso qui a
  tout fait est marqué « FAIT » en vert, et un message dans le chat annonce chaque étape au moment où elle se coche.
- Le trajet se recalcule dès qu'on ouvre ses sacs ou sa banque, ou qu'on relève un courrier qui contient des composants : un perso qui en a reçu
  beaucoup peut tout envoyer seul, les autres n'ont plus rien à faire. Les étapes déjà faites restent cochées.

## 0.7.20 · 03/12/2026

- Récupérer les composants : le clic sur l'icône « récupérer » ouvre tout de suite la fenêtre du trajet, une fenêtre
  libre qu'on déplace où l'on veut. Un bloc par perso, dans l'ordre : ceux qui envoient (sortir de la banque,
  envoyer), puis celui qui fabrique (relever le courrier, sortir de la banque, monter le métier). Le perso en jeu
  est surligné, chaque ligne se coche toute seule ; en bas, ce qui reste à acheter ou à trouver.
- La fenêtre reste d'un perso à l'autre (reconnexion, /reload), à la même place, jusqu'à ce que tout soit arrivé
  (message dans le chat) ou qu'on la ferme (la croix ; l'icône « récupérer » la rouvre).
- Monter le métier : une croix en haut à droite ferme le panneau ; il revient à la prochaine ouverture du métier.
- Les icônes « récupérer » et « liste d'achat » répondent au premier clic (les lignes de la liste prenaient une
  partie des clics).

## 0.7.19 · 03/12/2026

- Monter le métier, onglet Composants : « Déjà sur le compte » (et l'icône « récupérer ») vient juste sous « À
  acheter », visible sans faire défiler.
- Un composant en partie sur le compte et en partie à trouver le dit clairement : « encore 92 à trouver · 48 sur le
  compte (à récupérer) ».

## 0.7.18 · 03/12/2026

- Récupérer les composants, étape 2 : à la banque du perso qui monte son métier, un panneau « Hydre · à récupérer »
  se colle à droite de la banque quand elle contient de quoi compléter ses sacs. « Tout sortir » sort ce qui manque,
  pile par pile (une pile trop grosse est coupée) ; « Ailleurs » rappelle ce que les autres persos enverront.
- Repaire : les composants d'une récupération en cours restent dans les sacs du perso qui les attend (« Ranger, puis
  trier » ne les remet plus en banque, le courrier ne les envoie pas ailleurs).

## 0.7.17 · 03/12/2026

- Monter le métier, onglet Composants : sous chaque composant « déjà sur le compte », où il est (« 46 dans vos sacs
  · 41 en banque », « chez Sauge (banque) » en or).
- Nouvelle icône « récupérer » à côté de « Déjà sur le compte » (si Repaire est activé) : Hydre prépare le trajet
  perso par perso pour faire venir ces composants dans les sacs du perso (sa banque, son courrier, les autres persos
  qui en ont), le garde d'un perso à l'autre et le résume dans le chat. Clic droit : l'annuler. Première étape :
  le panneau de la banque, l'envoi par courrier et la fenêtre du trajet suivent.

## 0.7.16 · 03/12/2026

- Infobulle d'un objet : son contour prend la couleur de sa qualité (vert inhabituel, bleu rare...), comme son nom et
  le liseré de son icône. Sorts et talents gardent le contour gris.

## 0.7.15 · 03/12/2026

- Hydre s'ouvre toujours sur Personnages : après un lancement du jeu, après un /reload, et quand on la ferme puis la
  rouvre (avant : le dernier écran ouvert).

## 0.7.14 · 03/12/2026

- Monter le métier : les composants d'une étape ne sont plus coupés (« Bobine de fil grossier ... ») ; ils passent à
  la ligne quand la place manque, sans couper un nom, et l'étape prend la hauteur qu'il faut. Pareil pour « en garder
  N pour l'étape K ».

## 0.7.13 · 03/12/2026

- Infobulles d'objet et de sort : une seule carte, plus lisible. En tête l'icône habillée, le nom (couleur de
  qualité) et une ligne courte (« Cuir · Pieds · niveau 21 ») ; puis les lignes du jeu aux couleurs adoucies d'Hydre
  et le prix de vente en pièces. Partout où Hydre montre un objet ou un sort (Inventaire, maître de classe, Repaire,
  Savoir-faire...).
- Inventaire : « Chez qui » (perso et endroits), le total du compte et l'âge du relevé de la banque sont dans la même
  carte, sous un trait, au lieu d'une deuxième infobulle à côté.
- Talents : la carte donne l'arbre et le rang en tête, des points pour les rangs (appris, prévus au plan, libres),
  puis le plan et l'aide des clics.

## 0.7.12 · 02/12/2026

- Trésor : l'or perdu est aussi en rouge adouci (« Sur 30 jours », colonne par perso) ; la courbe est rouge là où l'or
  baisse et verte là où il monte, jour par jour ; les gains restent en vert.

## 0.7.11 · 02/12/2026

- Inventaire : glisser un objet (d'un sac, de la banque, du perso) dans le champ de recherche le cherche sur tout le
  compte ; l'objet reste à sa place. Chaque objet glissé devient une pastille (icône, nom, petite croix pour le
  retirer) et la liste se met à jour tout de suite ; « +N » quand la place manque ; on peut encore taper du texte
  après (maquette docs/maquette-inventaire-pastilles.png). Retour arrière sur un champ vide retire la dernière.

## 0.7.10 · 02/12/2026

- Bandeau du haut, Trésor sur 7 jours : quand l'or du compte baisse, le montant et la petite courbe sont en rouge
  adouci ; quand il monte, en vert.

## 0.7.9 · 02/12/2026

- Client PC 0.3.0 : nouvelle section « QuestieDB · pour le module Quêtes ». Le client installe QuestieDB et la tient
  à jour, en la prenant directement chez ses auteurs (github.com/Questie/QuestieDB, version Forever) ; l'ancienne
  version est gardée. Réglage « S'occuper de QuestieDB » pour ceux qui l'installent autrement.
- Client PC : petite icône (flèche en cercle) en haut de la fenêtre pour chercher les mises à jour tout de suite ;
  blanche pendant la recherche.
- Site : il dit que le module Quêtes demande QuestieDB, et que le client l'installe.
- Captures du site : un double-clic sur tools/captures.cmd suffit (la sauvegarde du jeu est trouvée toute seule).

## 0.7.8 · 02/12/2026

- Nouvelle commande /hydre demo (mode captures) : jusqu'au prochain /reload, tous les écrans d'Hydre montrent des
  persos inventés (même classe) à la place des vôtres, et le familier sans son nom, pour faire les captures du site.
  Seul l'affichage change ; /hydre demo encore une fois pour revenir.
- Nouvelle commande /hydre captures : Hydre ouvre chaque rubrique à son tour et en prend une capture d'écran, avec
  des persos inventés (environ 5 s par rubrique, arrêt en cas de combat). Après un /reload,
  tools/export_shots.py découpe la fenêtre dans chaque capture et prépare les images du site.
- Le site montre maintenant de vraies captures du jeu (persos inventés) : sept rubriques défilent en haut de la page.

## 0.7.7 · 02/12/2026

- Page de présentation d'Hydre (maquette docs/maquette-site.png), en français et en anglais : accroche, bouton de
  téléchargement du client (dernière version, lue sur GitHub), les six modules, l'installation en trois étapes.
  Les captures montrent des persos inventés. Publiée par GitHub Pages (dossier site/).
- Sur les grands écrans (1920 px et plus), la page occupe environ la moitié de la largeur, sur deux colonnes : le
  texte à gauche, les captures à droite. Un clic sur une capture l'affiche en grand.
- En haut de la page, les captures (Personnages, Trésor, Quêtes, Savoir-faire) défilent en fondu toutes les 5 s,
  avec une pause au survol ; les petits points dessous choisissent une capture.

## 0.7.6 · 02/12/2026

- Client PC 0.2.3 : au survol, l'icône près de l'horloge montre la version de l'addon dans le jeu (et la nouvelle
  s'il y en a une). Publié pour essayer la mise à jour du client depuis la 0.2.2.

## 0.7.5 · 02/12/2026

- Client PC 0.2.2 : la mise à jour du client ne montre plus l'avertissement « Failed to remove temporary
  directory » ni de fenêtre noire (le nouveau client démarre à neuf, détaché de l'ancien).

## 0.7.4 · 02/12/2026

- Client PC 0.2.1 : après sa mise à jour, il le dit dans ses Réglages (« Client mis à jour en 0.2.1 »). Publié pour
  essayer la mise à jour du client par lui-même depuis la 0.2.0.

## 0.7.3 · 02/12/2026

- Client PC 0.2.0 : il se met à jour lui-même. Quand une nouvelle version du client est publiée, l'icône le dit
  (bulle), et « Mettre à jour » (Réglages, ligne Client PC, ou clic droit sur l'icône) la télécharge, la met à la
  place de l'ancienne et la relance. À installer une fois à la main (la 0.1.0 ne savait pas le faire).

## 0.7.2 · 02/12/2026

- Nouveau client PC (Hydre-Client-0.1.0.exe, page Releases du dépôt) : installe et met à jour l'addon pour WoW
  Forever (trouvé tout seul), copie les réglages d'Hydre avant chaque mise à jour (« Restaurer »), garde la version
  précédente (« Remettre ») ; Quoi de neuf ; icône près de l'horloge (clic droit : ouvrir, mettre à jour, chercher,
  réglages, fermer) ; réglages : lancer avec Windows, démarrer réduit, la croix réduit, fréquence des recherches (au démarrage
  seulement, ou toutes les 1 à 24 h), installation automatique. Fenêtre sans barre de Windows (nos boutons
  réduire et fermer), déplaçable en la tirant de n'importe où, elle garde sa place.
  Menus (icône, fréquence, copies) et confirmations au style d'Hydre, comme les boutons de l'addon.
  Sur le PC de développement (dossier relié au dépôt), il n'installe rien.

## 0.7.1 · 02/12/2026

- Publication : chaque nouvelle version de l'addon est publiée sur GitHub (page Releases) avec son zip
  (Hydre-x.y.z.zip, un dossier Hydre à déposer dans Interface\AddOns) et ses notes, qui disent s'il faut
  redémarrer le jeu ou si un /reload suffit. Le client PC lira ces publications.
- Client PC (étape 8) : maquette validée (docs/maquette-client.png).

## 0.7.0 · 02/12/2026

- Chaque jour (étape 7) : maquette validée (docs/maquette-chaque-jour.png, une grille journalières × persos) ;
  module mis en attente (les seules journalières connues sont les commissions d'artisan, à mieux comprendre).
- Commande d'essai /hydre journalieres : combien de journalières et d'hebdomadaires la base QuestieDB connaît, et le
  temps avant la remise à zéro (détail dans la sauvegarde).

## 0.6.6 · 02/12/2026

- Courrier (panneau « envoyer ») : clic droit sur un objet : gardé sur vous, plus envoyé (clic droit dans le
  panneau de la banque pour le rendre) ; une croix en haut à droite ferme le panneau jusqu'à la prochaine ouverture
  de la boîte aux lettres.

## 0.6.5 · 02/12/2026

- Carte des quêtes : les parties de carte découvertes peuvent être livrées avec l'addon (outil
  tools/export_explored.py, lancé avant une publication) : une nouvelle installation montre déjà les cartes
  découvertes par le compte du mainteneur.

## 0.6.4 · 02/12/2026

- Nouveau module Quêtes (maquette docs/maquette-quetes.png), dans sa propre section du menu : toutes les quêtes du
  jeu, faites ou non, pour le perso choisi (menu en haut), d'après l'addon QuestieDB installé à côté.
- À gauche, la carte de la zone et ses donneurs de quêtes (« ! » à faire, « ? » en cours, vert fait) ; au survol
  d'une quête, son donneur est entouré.
- À droite, onglet Zones (niveaux, faites sur total, barre) et onglet Quêtes de la zone : niveau et nom colorés
  selon la difficulté pour ce perso, état, qui l'a faite sur le compte ; infobulle : donneur, à qui la rendre,
  suite. Recherche de quête par nom, interrupteur « Pas faites seulement ».
- Les quêtes faites et en cours sont relevées à chaque connexion de chaque perso.
- « Pas faites seulement » remonté un peu (il touchait le bas de la fenêtre).
- Couleur du druide plus orange (on aurait dit du marron), partout dans Hydre.
- Carte des quêtes : repères plus petits.
- Carte des quêtes : plus de zones trouvent leur carte (villes, donjons, îles, champs de bataille ; noms comparés
  sans accents).
- Carte des quêtes : les parties de la zone découvertes par tout le compte s'affichent, comme sur la carte du
  monde (chaque perso note ce qu'il a découvert, à chaque connexion et à chaque changement de zone).
- Quêtes en double (version Alliance et version Horde, champs de bataille...) : seule celle du camp du perso est
  montrée, d'après le camp du PNJ qui la donne.

## 0.6.3 · 02/12/2026

- Essai /hydre carte : les zones dont le nom porte aussi le nom anglais (« Sombrivage (Darkshore) ») sont reconnues.

## 0.6.2 · 02/12/2026

- Essai /hydre carte : relève aussi la correspondance entre les zones des quêtes et les cartes du jeu.

## 0.6.1 · 02/12/2026

- Le futur module s'appellera « Quêtes » (et non plus « Traques »), dans une nouvelle section du menu.
- Essai pour Traques : /hydre carte dessine la carte de la zone où vous êtes et place les donneurs de ses quêtes
  (or : à faire, vert : faite, bleu : en cours), d'après QuestieDB. Maquette retenue : docs/maquette-quetes.png.

## 0.6.0 · 01/12/2026

- Essai pour Traques (étape 6) : /hydre quetes relève la base de quêtes de l'addon QuestieDB installé à côté
  (Hydre n'en copie rien), le nom des quêtes dans la langue du jeu et les quêtes faites par ce perso.

## 0.5.34 · 01/12/2026

- Repaire : un objet réservé à une classe (« Classes : Mage », comme les parchemins de Compréhension) part chez le
  perso de cette classe le plus haut en niveau, s'il n'est pas lié. Nouvelle ligne « Objets de classe » dans
  « À recevoir », avec pour chaque objet à qui il va ; lettres du courrier comprises.

## 0.5.33 · 01/12/2026

- Courrier : quand tout est parti (plus rien à envoyer), le panneau « envoyer » se ferme ; il revient si un objet à
  envoyer arrive dans les sacs, boîte aux lettres ouverte.

## 0.5.32 · 01/12/2026

- Personnages : le bas du liseré des icônes de classe n'est plus coupé.

## 0.5.31 · 01/12/2026

- Repaire : les objets désenchantables qui ne sont ni armes ni armures (Effigie en cire rudimentaire...) partent aussi
  chez le perso qui reçoit l'Enchantement (« À recevoir », courrier), s'ils ne sont pas liés.

## 0.5.30 · 01/12/2026

- Désenchanter (maquette docs/maquette-desenchanter-compact.png) : panneau plus petit et discret, montré seulement
  quand un objet des sacs peut être désenchanté. Les objets sont des icônes en grille (5 par ligne, 2 lignes,
  molette), sans nom ; l'infobulle donne l'objet, les composants espérés (et le résultat moins fréquent), le niveau
  requis et le prix. Clic sur une icône : c'est elle qui part au prochain clic ; clic droit : à garder.
- L'interrupteur « Proposer aussi les bleus et violets » reste en bas du panneau.
- Les objets désenchantables qui ne sont ni armes ni armures (Effigie en cire rudimentaire...) sont proposés aussi :
  Hydre les reconnaît à leur infobulle, qui parle du désenchantement.

## 0.5.29 · 01/12/2026

- Monter le métier, onglet Fabrication : « N case(s) à prendre · N libre(s) » passe sur sa propre ligne (il
  chevauchait « Avec les composants dans vos sacs »).
- Fabriquer la suite : quand la fabrication s'arrête (fin de la série, déplacement), le bouton n'est plus bloqué sur
  « en cours ».

## 0.5.28 · 01/12/2026

Relecture complète avant le module suivant ; corrections :

- Courrier : une lettre qui ne répond pas n'arrête plus par erreur la lettre suivante.
- Couper Repaire pendant un rangement ou un envoi les arrête proprement.
- Panneau « monter le métier » : le bouton Fabriquer ne reste plus visible après un combat quand le panneau est fermé.
- Panneaux collés : plus de fermeture inattendue quand ils sont ouverts sans fenêtre du jeu.
- Maître de classe : les cases « sauter / reprendre » marchent toujours, même après un changement de liste.
- Métiers : un perso qui oublie son dernier métier est bien relevé sans métier.
- Dressage (chasseur) : la liste du plan défile à la molette et revient en haut à chaque nouveau plan.
- Savoir-faire : moins de calculs quand le jeu charge beaucoup d'objets d'un coup ; besoins recalculés quand un
  métier change.
- Désenchanter : un ancien désenchantement ne compte plus pour l'objet suivant.
- Récolte : la date de la dernière récolte s'affiche dans le format du jeu.
- Liste d'achat : seuls les objets vraiment reçus sont retirés de la liste.
- Grimoires et maître de classe : une erreur pendant un achat ne bloque plus les achats suivants ; fermer un
  marchand ne ferme plus le panneau d'un maître.

## 0.5.27 · 01/12/2026

- Panneaux du maître de classe, du métier (monter le métier), de la liste d'achat et du désenchantement : textes
  reposés par la fonction commune du noyau, à l'ouverture et après chaque mise à jour (ils n'apparaissaient pas
  toujours).

## 0.5.26 · 01/12/2026

- Envoyer au courrier : si le jeu refuse une lettre, Hydre dit à qui elle allait, combien de piles étaient jointes et
  le message du jeu ; l'envoi tout seul attend un instant après l'ouverture de la boîte aux lettres.

## 0.5.25 · 01/12/2026

- Tous les panneaux Hydre collés à une fenêtre du jeu (courrier, banque, marchand, métier, maître de classe, sacs)
  se ferment dès que cette fenêtre se ferme, quelle que soit la façon de la fermer.

## 0.5.24 · 01/12/2026

- Repaire : les armes et armures vertes, bleues et violettes pas liées quand ramassées partent chez le perso qui
  reçoit l'Enchantement (ligne « Enchantement » de « À recevoir », lettres du courrier), pour être désenchantées.
  Jamais : objets liés, objets gardés sur vous (clic droit), équipement porté.

## 0.5.23 · 01/12/2026

- Panneaux « envoyer » et « ranger en banque » : tous les textes (noms des objets et des persos, « Votre or »)
  s'affichent ; textes d'interrupteur raccourcis (« Envoyer tout seul, puis trier »), plus de chevauchement.

## 0.5.22 · 01/12/2026

- Repaire, envoyer au courrier (maquette docs/maquette-repaire-courrier.png) : à la boîte aux lettres, un panneau
  Hydre se colle à droite : ce que ce perso doit envoyer, une lettre par destinataire (12 piles au plus par lettre),
  frais de port, votre or.
- « Envoyer N lettre(s), puis trier » : les lettres partent une à une, puis les sacs sont triés ; interrupteur
  « Envoyer tout seul à l'ouverture ». Objets gardés sur vous et objets liés : jamais envoyés.

## 0.5.21 · 01/12/2026

- Commande d'essai /hydre courrier (boîte aux lettres ouverte) : Hydre peut-il joindre un objet et envoyer une lettre
  à un autre perso du compte ? Un bouton d'essai envoie un seul composant.

## 0.5.20 · 01/12/2026

- Banque : seulement les onglets de banque (le premier est la banque de base) ; un ancien emplacement de 32 cases que
  le jeu annonce encore n'est plus compté (Chouf : 48 cases, et non 80). Juste après la prochaine ouverture de la
  banque de chaque perso.

## 0.5.19 · 01/12/2026

- Menus déroulants : le niveau (ou le petit trait « pas appris ») est aligné à droite, dans la liste et dans la case.

## 0.5.18 · 01/12/2026

- À recevoir, menu « Reçu par » : un petit trait gris remplace « pas appris » à côté des persos qui n'ont pas le
  métier.

## 0.5.17 · 01/12/2026

- Ranger en banque : vos métiers sur deux lignes (trois par ligne) au lieu d'être coupés.

## 0.5.16 · 01/12/2026

- Ranger en banque : titre « En banque » court, et la liste de vos métiers sur la ligne dessous (le titre sortait du
  panneau).

## 0.5.15 · 01/12/2026

- À recevoir : tous les métiers du jeu sont dans le tableau, même ceux qu'aucun perso n'a appris ; le menu « Reçu
  par » propose tous les persos (ceux qui ont le métier d'abord, avec leur niveau, puis « pas appris »).
- Menus déroulants d'Hydre : au survol, fond discret et nom en blanc (il devenait illisible).
- Composants d'un métier jamais ouvert : reconnus d'après le guide des métiers.

## 0.5.14 · 01/12/2026

- Répartition des composants : un objet qui sert à plusieurs métiers va au métier qui s'en sert le plus (le plus
  de recettes) : le cuir au Travail du cuir, et non plus à la Couture (ordre alphabétique avant). Le tissu garde sa
  règle (Couture puis Secourisme).

## 0.5.13 · 01/12/2026

- À recevoir : dans le détail, les noms des persos sont à la couleur de leur classe.

## 0.5.12 · 01/12/2026

- Repaire, nouvel onglet « À recevoir » (maquette docs/maquette-repaire-recevoir.png ; l'ancien écran est l'onglet
  « Place ») : chaque métier du compte et le perso qui en reçoit les composants (menu « Reçu par » : le plus haut par
  défaut, ou celui que vous choisissez), ce qu'il doit recevoir ; à droite le détail, objet par objet, et chez qui il
  se trouve (sacs, banque, courrier).
- Tissu : au couturier à hauteur de ce que son plan de montée (Savoir-faire) demande encore, le surplus au
  secouriste. « Personne ne s'en sert » et le choix du perso banque / HV sont dans cet onglet.
- Le panneau « ranger en banque » suit ces choix.

## 0.5.11 · 01/12/2026

- Repaire, ranger en banque (maquette docs/maquette-repaire-ranger.png) : banque ouverte, un panneau Hydre se colle à
  gauche de la banque (EllesmereUI ou jeu). En banque : seulement les composants de vos métiers ; « À envoyer » : ceux
  du métier d'un autre perso du compte (le plus haut), et ceux dont personne ne se sert au perso « banque / HV ».
- « Ranger N pile(s), puis trier » : dépôt en banque, puis tri de la banque et des sacs ; interrupteur « Ranger tout
  seul à l'ouverture ». Clic droit sur un objet : gardé sur moi (jamais rangé ni envoyé).
- Rubrique Repaire : choix du « Perso banque / HV » (nouveau menu déroulant d'Hydre).
- L'envoi au courrier viendra en 5.3.

## 0.5.10 · 01/12/2026

- Banque : le sac de composants (porté) n'est plus compté aussi en banque, et les onglets de banque ne sont plus lus
  deux fois : les quantités en banque (Inventaire) et la place de banque (Repaire) sont justes après la prochaine
  ouverture de la banque.

## 0.5.9 · 01/12/2026

- Désenchanter, perso pas enchanteur : plus de grand panneau à chaque ouverture des sacs, mais une seule ligne sous les
  sacs (« 5 objet(s) à désenchanter : à envoyer à ... ») ; « voir » ouvre le panneau complet, « replier » le referme.
  Rien quand il n'y a rien à désenchanter.

## 0.5.8 · 01/12/2026

- Commande d'essai /hydre ranger (banque ouverte) : le dépôt d'un objet en banque marche-t-il pour Hydre ? Deux
  boutons d'essai, chacun dépose un objet.

## 0.5.7 · 01/12/2026

- Repaire : « 120 / 140 » au lieu de « 120 libre(s) / 140 » (« libres » est dans le titre des colonnes) ; plus de
  chevauchement avec la dernière visite à la banque.

## 0.5.6 · 01/12/2026

- Panneau du maître de classe (et des démons) : le bouton dit ce qu'il achète et combien (« Apprendre 2 sort(s) · 2
  argent ») ; au-delà de 1 pièce d'or, un premier clic affiche « Confirmer : ... », le second achète.

## 0.5.5 · 01/12/2026

- Repaire : colonnes resserrées ; la place de la banque ne passe plus sous « il y a … ».

## 0.5.4 · 01/12/2026

- Panneau du maître de classe un peu plus large : les réglages du bas et leur état ne se chevauchent plus.

## 0.5.3 · 01/12/2026

- Panneau du maître de classe : les textes (perso, « Votre or », bouton « Apprendre la sélection ») s'affichent dès
  l'ouverture ; « Remplacer les anciens rangs » ne passe plus sous « Désactivé ».

## 0.5.2 · 01/12/2026

- Progression : à bas niveau, le maître de classe n'était pas reconnu (Forever ne montre que quelques sorts proches
  du niveau du perso) : ses sorts sont maintenant relevés dès qu'un d'eux porte un rang.

## 0.5.1 · 01/12/2026

- Nouveau module « Repaire » (étape 5 ; maquette docs/maquette-repaire.png), rubrique sous Savoir-faire : place libre
  des sacs du compte, perso le plus plein, banques à revoir (pas ouvertes depuis 30 jours ou jamais) ; pour chaque
  perso, ses sacs et sa banque (barre, cases libres, dernière visite à la banque).
- « Trier mes sacs » et « Trier la banque » (banque ouverte) : tri du jeu, rien n'est perdu ; pas en combat.

## 0.5.0 · 01/12/2026

- Étape 5, Repaire : commande d'essai /hydre tri (les fonctions de tri des sacs et de la banque du jeu marchent-elles
  pour Hydre ?), avec deux boutons d'essai.

## 0.4.40 · 01/12/2026

- Désenchanter : le panneau se ferme avec l'inventaire d'EllesmereUI.

## 0.4.39 · 01/12/2026

- Désenchanter : le panneau se colle à gauche de l'inventaire d'EllesmereUI (et toujours des sacs du jeu sans
  EllesmereUI) ; on peut encore le déplacer.

## 0.4.38 · 01/12/2026

- Commande d'essai /hydre cadre : nom de la fenêtre sous la souris (pour coller le panneau « désenchanter » aux
  sacs d'EllesmereUI).

## 0.4.37 · 01/12/2026

- Désenchanter : les textes (noms, résultats, prix, total) s'affichent dès l'ouverture ; le panneau se déplace en le
  faisant glisser, et garde sa place.

## 0.4.36 · 01/12/2026

- Désenchanter : le panneau s'ouvre avec les sacs (il ne s'affichait pas : la fenêtre des sacs du jeu n'existe
  qu'après sa première ouverture).

## 0.4.35 · 01/12/2026

- Savoir-faire, désenchantement (maquette docs/maquette-desenchanter.png) : un panneau Hydre se colle à gauche des
  sacs : armes et armures vertes, bleues, violettes, avec le résultat probable (poussière, essence, éclat), le niveau
  requis, le prix chez le marchand, et le total probable.
- Enchanteur : « Désenchanter : objet » (un clic par objet, pas en combat) ; bleu et violet : un clic pour confirmer
  d'abord ; clic droit sur un objet : à garder (plus jamais proposé). Interrupteur « Proposer aussi les objets
  bleus et violets ».
- Pas enchanteur : la même liste, et à quel perso du compte les envoyer.
- Hydre note ce que chaque désenchantement donne vraiment (pour corriger sa table plus tard).

## 0.4.34 · 01/12/2026

- Commande d'essai /hydre desenchanter (sacs ouverts, avec un enchanteur) : objets désenchantables, et un bouton
  d'essai qui désenchante le premier objet listé par un bouton protégé du jeu.

## 0.4.33 · 01/12/2026

- Menu de gauche : les icônes Modules et Réglages sont turquoise et blanches au survol, comme recharger et fermer ;
  rubrique ouverte : blanche avec le point turquoise. Les rubriques du menu passent en turquoise au survol.

## 0.4.32 · 01/12/2026

- Menu de gauche : « Modules » et « Réglages » deviennent deux icônes en bas, à droite du nombre de persos (pièce de
  puzzle et roue dentée ; maquette docs/maquette-menu-icones.png) : grises, blanches au survol, turquoise avec un
  point dessous quand la rubrique est ouverte ; l'infobulle donne le nom.

## 0.4.31 · 01/12/2026

- Où monter, Minage : les pastilles gardent seulement le nom du minerai (« Argent », « Étain ») ; le nom complet
  reste dans l'infobulle. Plus de minerais tiennent sur la ligne.

## 0.4.30 · 01/12/2026

- Où monter : les pastilles des ressources s'arrêtent avant « confirmé / à confirmer » (les noms français sont
  longs) ; celles qui ne tiennent pas sont dans l'infobulle de la zone.

## 0.4.29 · 01/12/2026

- Savoir-faire, métiers de récolte (Minage, Herboristerie, Dépeçage, Pêche ; maquette docs/maquette-metiers-recolte.png) :
  à la place des recettes, « Où monter » : les zones conseillées pour le perso choisi (clic sur sa ligne dans
  « Qui pratique »), ses ressources avec leur couleur pour lui (orange, jaune, vert, gris), la prochaine ressource à
  débloquer, et « confirmé » quand un perso du compte y a déjà récolté (sinon « à confirmer »).
- Hydre note chaque récolte (minerai, herbe, cuir, poisson) : zone et niveau du métier ; ces relevés confirment et
  complètent la table de départ d'Hydre.

## 0.4.28 · 30/11/2026

- Savoir-faire : Hydre est livré avec les objets vendus par les marchands déjà relevés (prix, marchand, lieu) : une
  nouvelle installation sait déjà qu'un composant se trouve chez un marchand (« À acheter », liste d'achat), avant
  même d'avoir ouvert ce marchand. Un relevé fait en jeu reste prioritaire. Outil : tools/export_vendor.py.

## 0.4.27 · 30/11/2026

- Partout dans Hydre (panneaux du maître, du métier, du marchand, infobulles des persos, messages dans la discussion) :
  les montants s'écrivent avec les pièces d'Hydre (or, argent, cuivre) au lieu de « po pa pc », sans les pièces à
  zéro.

## 0.4.26 · 30/11/2026

- Liste d'achat chez le marchand : prix courts (« 97 pa 20 pc ») ; la quantité ne passe plus sous le prix.

## 0.4.25 · 30/11/2026

- Savoir-faire, panneau « monter le métier » : nouvel onglet « Fabrication » (maquette docs/maquette-metiers-monter.png) :
  la file de ce que les composants dans vos sacs permettent, dans l'ordre des étapes (« composants pour 4 sur 13 »,
  « en cours »), la place dans les sacs, et le bouton « Fabriquer : recette ×N », qui lance la recette suivante
  (un clic par recette ; pas en combat). Le bouton passe par un bouton protégé du jeu (une fabrication lancée
  directement par un addon est bloquée).

## 0.4.24 · 30/11/2026

- /hydre fabriquer : le jeu bloque une fabrication lancée par un addon ; essai 2 avec un bouton protégé du jeu qui
  lance la fabrication par une macro (comme le bouton /reload d'Hydre).

## 0.4.23 · 30/11/2026

- /hydre fabriquer : le bouton d'essai, qui ne s'affichait pas, est maintenant un bouton Hydre sur un petit fond,
  en haut de l'écran.

## 0.4.22 · 30/11/2026

- Commande d'essai /hydre fabriquer (fenêtre de métier ouverte) : le jeu laisse-t-il Hydre lancer une fabrication
  depuis un clic ? Un bouton « Essai : fabriquer 1 » fabrique un seul exemplaire et note ce que le jeu répond.

## 0.4.21 · 30/11/2026

- Savoir-faire : le champ de recherche des recettes ne passe plus sous les filtres (« Toutes », « Font monter »,
  « Fabricables ») ; sa largeur suit la place.

## 0.4.20 · 30/11/2026

- Savoir-faire, monter le métier : pour l'Alchimie, la Forge, la Cuisine, l'Enchantement, l'Ingénierie, le
  Secourisme, le Travail du cuir et la Couture, les étapes suivent le guide des métiers de wowtbc.gg (Warcraft
  Forever), repris avec l'accord de son auteur (source dans l'infobulle de l'onglet Étapes). Hydre y ajoute le stock
  du compte, les objets à garder pour plus tard et les recettes à apprendre (chez le maître, ou « recette à trouver »).
- Couleurs exactes des recettes d'après le guide (plus d'« env. » pour ces métiers).
- Prix de l'hôtel des ventes : pas encore repris (prévu plus tard).

## 0.4.19 · 30/11/2026

- Savoir-faire, monter le métier : une recette du maître est proposée dès le niveau où elle s'apprend (le plan
  s'arrêtait 10 niveaux plus loin) ; prix courts (« 9 pa ») qui ne chevauchent plus le nom ; textes reposés un
  instant après l'ouverture (ils n'apparaissaient pas toujours).

## 0.4.18 · 30/11/2026

- Savoir-faire, panneau « monter le métier » : nouvel onglet « Composants » : à acheter (marchands, recettes chez le
  maître, avec le prix total), par un autre perso du compte qui sait les fabriquer, à trouver, et déjà sur le compte
  (chez qui).
- Hydre relève les prix des marchands à vos visites ; le plan s'en sert pour choisir les recettes les moins chères.
- Icône panier : crée la liste d'achat. Chez un marchand qui en vend, un panneau Hydre se colle à sa fenêtre
  (maquette docs/maquette-metiers-achats.png) : ce qu'il vend, ce qu'il ne vend pas (et qui le vend), total, or,
  place dans les sacs, « Tout acheter » si l'or et la place suffisent.

## 0.4.17 · 30/11/2026

- Savoir-faire, panneau « monter le métier » : le nom du perso, le prochain but, le nom des recettes et leurs
  composants s'affichent ; l'étape en cours n'est plus surlignée en blanc.

## 0.4.16 · 30/11/2026

- Savoir-faire : nouveau panneau « Hydre · monter le métier », collé à droite de la fenêtre du métier tant qu'il
  n'est pas au maximum (maquette docs/maquette-metiers-monter.png) : niveau, prochain but (palier chez le maître),
  et les étapes au moins cher : la recette conseillée par tranche de niveaux, combien en faire, ses composants
  (« a / il faut »), ce qu'il faut garder pour une étape suivante, et les recettes à apprendre chez le maître.
- Chez le maître de métier, Hydre relève le niveau requis et le prix de chaque recette.
- À chaque ouverture d'un métier, Hydre note la couleur de chaque recette : les nombres deviennent exacts au fil du
  jeu (sinon « env. »).

## 0.4.15 · 30/11/2026

- Progression : barres d'action (maquette docs/maquette-progression-barres.png). Dans le panneau Hydre collé au
  maître de classe, une partie « Barres d'action » liste les sorts posés à un ancien rang (« Boule de feu rang 1 »
  rang 2 », barre et case) ; « Remplacer sur les barres » pose le meilleur rang dans les mêmes cases, hors combat.
- Réglage « Remplacer tout seul les anciens rangs » (coupé par défaut), en bas de l'onglet Maître et dans le
  panneau : le remplacement se fait dès qu'un rang supérieur est appris (à la sortie du combat sinon).

## 0.4.14 · 30/11/2026

- Progression : chez le maître des mages, le panneau Hydre montrait le dressage du familier au lieu des sorts à
  apprendre. Le dressage n'est plus reconnu que chez un chasseur, dans la vraie fenêtre « Dressage des bêtes ».

## 0.4.13 · 30/11/2026

- Savoir-faire : nouvel onglet « Fabricables » (maquette docs/maquette-metiers-fabricables.png) : les recettes
  connues qu'on peut faire avec le stock de tout le compte (sacs, banques, porté, courrier), combien, et celles où il
  manque peu.
- Sous chaque recette, ses composants « a / il faut » : blanc, assez chez le perso qui la connaît ; or, assez sur le
  compte mais chez d'autres persos ; gris, il en manque. Au survol d'un composant : l'objet et chez qui il est.
- Les composants se relèvent à l'ouverture de la fenêtre du métier : rouvrez une fois chaque métier.

## 0.4.12 · 30/11/2026

- Savoir-faire : correction d'une erreur Lua à l'affichage des titres de catégorie dans « Toutes ».

## 0.4.11 · 30/11/2026

- Savoir-faire : dans « Toutes », les recettes sont rangées par catégorie du jeu (un titre par catégorie, dans
  l'ordre de la fenêtre du métier). « Font monter » reste trié de la plus haute à la plus basse.
- Les catégories se relèvent à la prochaine ouverture de chaque métier ; d'ici là, ses recettes sont sous « Autres ».

## 0.4.10 · 30/11/2026

- Savoir-faire : dans « Qui pratique », le niveau (« 96 / 150 ») ne chevauche plus le palier (« Compagnon ») ;
  la barre s'arrête avant.

## 0.4.9 · 30/11/2026

- Savoir-faire : Hydre n'ouvre plus la fenêtre d'un métier tout seul (le jeu l'interdit aux addons : « action
  bloquée ») ; les recettes se relèvent quand vous ouvrez vous-même le métier.

## 0.4.8 · 30/11/2026

- Savoir-faire : en choisissant un métier du perso connecté jamais relevé, Hydre ouvre sa fenêtre un instant pour
  lire les recettes, puis la referme (une fois par métier et par séance, jamais en combat).

## 0.4.7 · 30/11/2026

- Savoir-faire : le relevé d'un métier est annoncé dans le chat (« Travail du cuir relevé : N recette(s) apprise(s)
  sur M. »), une fois par séance ; colonne des métiers un peu plus large (le nom ne touche plus le nombre de persos).

## 0.4.6 · 30/11/2026

- Nouveau module « Savoir-faire » (métiers), une seule page organisée par métier : à gauche les métiers du compte
  (persos qui les pratiquent, meilleur niveau) ; à droite la fiche du métier choisi.
- Fiche : qui pratique (niveau, palier, palier suivant chez le maître), et les recettes du compte avec les persos
  qui les connaissent et leur difficulté (orange, jaune, vert, gris) ; recherche et filtre « Font monter ».
- Les recettes se relèvent à l'ouverture de la fenêtre du métier de chaque perso (toutes les recettes du métier
  sont gardées, pour plus tard) ; le métier d'un autre joueur ouvert par un lien est ignoré.

## 0.4.5 · 30/11/2026

- Progression, talents : plus de 4e arbre fantôme (chasseur) : un talent isolé, que le jeu place loin à droite,
  n'est plus affiché ; il recouvrait « Prochain talent » et le journal.

## 0.4.4 · 30/11/2026

- Progression, talents : un plan ne peut plus dépasser 51 points (un par niveau du 10 au 60) ; l'infobulle le dit.

## 0.4.3 · 30/11/2026

- Infobulles de sort et d'objet (talents, inventaire...) : au premier survol, la description manquait (le jeu ne
  l'avait pas encore chargée) ; Hydre la demande et l'affiche dès qu'elle arrive.

## 0.4.2 · 30/11/2026

- Progression, talents : un talent n'exige plus celui qui est en dessous de lui quand le jeu donne le trait dans les
  deux sens (chasseur : Intimidation n'attend plus Courroux bestial).

## 0.4.1 · 30/11/2026

- /hydre metier montre aussi toutes les informations d'une recette apprise (pour trouver le niveau requis).

## 0.4.0 · 30/11/2026

- Préparation du module Savoir-faire (métiers) : commande d'essai /hydre metier, à taper fenêtre d'un métier ouverte
  (recettes, difficulté, niveau requis, objet fabriqué, composants).

## 0.3.65 · 30/11/2026

- Progression, Familier : les rangs connus d'un ancien familier ne comptent plus pour le familier invoqué (son
  grimoire est relu en entier) : les rangs à enseigner réapparaissent dans le panneau du dressage.
- Panneau du dressage : textes qui reviennent à la ligne au lieu d'être coupés ; nom du familier pas répété.

## 0.3.64 · 30/11/2026

- Progression, Familier : à l'ouverture du Dressage des bêtes, le panneau Hydre s'ouvre à côté (comme chez le
  maître) : les rangs du plan suivi qu'on peut enseigner maintenant, cases à cocher, total en points face aux points
  libres, « Enseigner la sélection ».

## 0.3.63 · 30/11/2026

- Progression, Familier : Hydre construit sa propre liste des coûts complets des rangs (points d'apprentissage) à
  chaque ouverture du dressage, sur tous les chasseurs et tous les familiers ; les pastilles montrent ce coût
  complet, et le solde « après le plan » se calcule avec. Cette liste pourra être livrée avec l'addon.

## 0.3.62 · 30/11/2026

- Progression, Familier : sous les points restants, le solde une fois tous les rangs du plan appris (« après le
  plan : 22 », en doré s'il est négatif ; « 22 - ? » si un coût n'est pas encore connu).

## 0.3.61 · 30/11/2026

- Progression, Familier : en grand, les points qu'il reste au familier (comme dans le jeu) ; dessous, ce que le plan
  demande encore (en doré s'il en demande plus qu'il n'en reste).

## 0.3.60 · 30/11/2026

- Progression, Familier : « À dépenser pour le plan » compte les points qu'il reste à mettre (rangs pas encore appris
  par le familier, au coût montré par le dressage), face aux points libres du familier.

## 0.3.59 · 30/11/2026

- Progression, Familier : quand le coût d'un rang visé n'est pas encore connu, les points du plan l'indiquent
  (« 12 + ? ») au lieu d'afficher 0.

## 0.3.58 · 30/11/2026

- Progression, Familier : un changement de familier est pris en compte tout de suite (fiche, régime, rangs connus),
  et ce qu'on savait de l'ancien familier n'est plus compté pour le nouveau.

## 0.3.57 · 30/11/2026

- Progression, Familier : une fenêtre de dressage vide (filtres, plus rien à apprendre) n'efface plus les techniques
  déjà relevées ; points libres affichés (« sur 125 (50 libres) ») ; régime alimentaire lu aussi quand le jeu le
  donne sous forme de liste.
- Les lignes « déjà appris » de la fenêtre du dressage comptent comme rangs connus du familier.
- Commande d'essai /hydre familier : grimoire du familier invoqué et régime, tels que le jeu les donne.

## 0.3.56 · 30/11/2026

- Personnages : « +1 niv. » passe sous la barre d'XP (il chevauchait la colonne Métiers).

## 0.3.55 · 30/11/2026

- Progression, Familier : le régime alimentaire du familier (« Mange : Viande, Poisson »), lu dans le jeu ; sa fiche
  se met à jour dès qu'il est invoqué, sans ouvrir le dressage.

## 0.3.54 · 30/11/2026

- Progression, Familier : les plans du familier sont une liste en bas, comme les plans de talents : nom, techniques
  visées, points, actives ; clic : le suivre ; au survol, « renommer » et « supprimer » ; « + nouveau plan » et
  l'icône pour vider le plan suivi.

## 0.3.53 · 30/11/2026

- Progression, Familier : « Rien à faire... » revient à la ligne au lieu de dépasser de la fenêtre.

## 0.3.52 · 30/11/2026

- Progression, Familier : une icône à côté de « + nouveau plan » vide le plan suivi (après confirmation) ; pastilles
  des rangs un peu plus larges (le texte ne se touche plus).

## 0.3.51 · 30/11/2026

- Personnages : la barre d'XP montre aussi l'XP du repos (en turquoise, après l'XP faite) ; « +1 niv. » quand le
  repos couvre la fin du niveau.

## 0.3.50 · 30/11/2026

- Progression, Familier : les rangs sont des pastilles arrondies, comme les sorts du maître.

## 0.3.49 · 30/11/2026

- Progression, Familier : par technique, seulement les rangs connus (chasseur ou familier) et le rang suivant ; la
  liste s'arrête avant le bas de la fenêtre et défile à la molette.

## 0.3.48 · 30/11/2026

- Progression, chasseur, « Familier » : le dressage du familier. Hydre relève la fenêtre Dressage des bêtes
  (techniques connues du chasseur, coût en points), les points et la loyauté du familier, et les rangs qu'il connaît.
- Plans de familier (vides au départ) : un clic sur un rang le vise ; points du plan sur les points du familier,
  techniques actives (4 au plus) ; chaque rang dit s'il est appris, à enseigner, à acheter ou à apprivoiser.
- « À faire pour ce plan » : apprivoiser, enseigner (total de points), acheter chez le maître des familiers ; bouton
  « Voir dans Forever Bestiary » si cet addon est installé.
- Hydre note aussi les techniques de chaque familier invoqué (famille, niveau, zone), pour pouvoir un jour dire seul
  où apprivoiser.

## 0.3.47 · 30/11/2026

- Progression : les relevés du chasseur et de son familier mélangés à la fenêtre Dressage des bêtes (0.3.45) sont
  oubliés une fois ; ceux livrés avec l'addon les remplacent jusqu'aux prochaines visites aux maîtres.

## 0.3.46 · 30/11/2026

- Progression : la fenêtre Dressage des bêtes (chasseur) n'est plus prise pour un maître de classe : ses techniques
  ne se mêlent pas aux sorts du chasseur.
- /hydre dressage : type de la fenêtre, points d'apprentissage et loyauté du familier (fonctions de Forever),
  liste des techniques.

## 0.3.45 · 30/11/2026

- /hydre dressage cherche aussi les fonctions et fenêtres du jeu liées au dressage (Forever n'utilise pas celles de
  la version classique).

## 0.3.44 · 30/11/2026

- Commande d'essai /hydre dressage : ce que le jeu donne dans la fenêtre Dressage des bêtes (techniques, coûts en
  points d'apprentissage, points et loyauté du familier).

## 0.3.43 · 30/11/2026

- Progression : Hydre est livré avec les sorts relevés chez les maîtres du démoniste (136 sorts) et du chasseur
  (118 sorts), les grimoires des démons (55) et les techniques du familier (47), prix et descriptions compris. Un
  joueur qui n'est jamais passé chez ces maîtres voit quand même l'onglet Maître rempli.

## 0.3.42 · 30/11/2026

- Progression : les techniques du familier relevées avant la 0.3.36 avec les sorts du chasseur sont rangées à part
  (Familier) au chargement.

## 0.3.41 · 30/11/2026

- Commande d'essai /hydre barres : quel rang de chaque sort est posé sur les barres d'action, et s'il en existe un
  plus haut déjà appris.

## 0.3.40 · 30/11/2026

- Progression : depuis « Tout le compte » (onglet XP), Talents et Maître se cliquent et ramènent au perso en jeu.

## 0.3.39 · 30/11/2026

- Progression : l'icône « Tout le compte » n'apparaît que dans l'onglet XP (elle n'a pas de sens pour Talents et
  Maître).

## 0.3.38 · 30/11/2026

- Progression, onglet Maître : les deux réglages du bas sont un peu remontés.

## 0.3.37 · 30/11/2026

- Progression, Démons : les grimoires ont tous la même largeur, alignés en colonnes, le niveau calé à droite.

## 0.3.36 · 30/11/2026

- Progression, onglet Maître : démoniste et chasseur ont un choix « Sorts du démoniste / Démons » (« Sorts du
  chasseur / Familier »). Les sorts des démons sont les grimoires du maître des démons, relevés à l'ouverture de
  sa fenêtre et rangés par démon (diablotin, marcheur du Vide, succube, chasseur corrompu), avec le niveau requis.
- Le maître des familiers est reconnu : ses techniques ne se mélangent plus aux sorts du chasseur.
- Chez le maître des démons, le panneau Hydre propose « Acheter la sélection » (grimoires utilisables, pas encore
  appris ni dans les sacs). Les grimoires appris par le démon invoqué sont notés comme appris.

## 0.3.35 · 30/11/2026

- Commande d'essai /hydre marchand : ce que le jeu donne sur les objets d'un marchand (grimoires des démons).

## 0.3.34 · 30/11/2026

- Progression : une icône « Tout le compte » (les trois cous d'Hydre) avant celles des persos. L'onglet XP montre
  alors tout le compte : XP par heure de tous les persos, XP et niveaux des 7 derniers jours, persos au repos plein,
  XP par jour découpée par perso à la couleur de sa classe (détail au survol), part des quêtes, tous les niveaux
  gagnés. Talents et Maître restent propres à un perso.

## 0.3.33 · 30/11/2026

- Progression, onglet XP : les barres de l'XP par jour sont de la couleur de la classe du perso (celle d'aujourd'hui
  pleine, les jours d'avant un peu estompés), au lieu de blanc pour aujourd'hui.

## 0.3.32 · 30/11/2026

- Progression, onglet Maître : les deux interrupteurs sont alignés l'un sous l'autre.

## 0.3.31 · 30/11/2026

- Plus de phrases d'aide en bas des écrans (Modules, Réglages, Progression : Talents, Maître, XP) : l'aide reste dans
  les infobulles.

## 0.3.30 · 30/11/2026

- Partout dans Hydre : « Activé » / « Désactivé » à côté des interrupteurs est écrit plus petit.

## 0.3.29 · 30/11/2026

- Trésor : la liste « Par personnage » montre un nombre entier de persos (plus de perso coupé en bas) ; la molette
  fait défiler d'un perso à la fois.

## 0.3.28 · 30/11/2026

- Progression, onglet XP : la barre du niveau ne passe plus sur le texte des repères ; sans XP relevée, « D'où vient
  l'XP » le dit au lieu d'afficher « 100 % ».

## 0.3.27 · 30/11/2026

- Progression : nouvel onglet « XP ». En haut : l'XP par heure sur 7 jours, le temps estimé avant le niveau
  suivant, l'XP de la séance et le repos qui reste ; une barre du niveau en cours avec la part reposée.
- L'XP gagnée jour par jour sur 14 jours (avec les niveaux gagnés), la part des quêtes, et pour chaque niveau la
  date et le temps de jeu passé dessus. L'historique commence avec cette version.

## 0.3.26 · 30/11/2026

- Progression, maître de classe : au survol d'un sort (onglet Maître et panneau du maître), sa description, comme
  dans le jeu. Elle est relevée chez le maître : les sorts déjà relevés l'auront à la prochaine visite.

## 0.3.25 · 30/11/2026

- Progression, maître de classe : le maître ne donne pas toujours le rang d'un sort (démoniste : plusieurs sorts de
  haut niveau sans « Rang N »). Hydre le déduit maintenant des rangs d'avant, au lieu de les mélanger ; les anciens
  relevés sont nettoyés à la prochaine visite.

## 0.3.24 · 30/11/2026

- Progression : plus d'erreur Lua à l'ouverture du maître de classe quand la fenêtre d'Hydre n'avait pas encore été
  ouverte depuis la connexion.

## 0.3.23 · 30/11/2026

- Progression : Hydre peut être livré avec les sorts des maîtres de classe déjà relevés (prix compris). Un joueur
  verra l'onglet Maître rempli sans avoir à passer d'abord chez son maître ; un relevé fait chez le maître reste
  prioritaire. Outil tools/export_trainer.py pour copier les relevés dans l'addon.

## 0.3.22 · 30/11/2026

- Commande d'essai /hydre grimoire : le grimoire donne-t-il les sorts pas encore appris, avec leur niveau ?

## 0.3.21 · 30/11/2026

- Progression, onglet Maître : « Activé / Désactivé » ne passe plus par-dessus le texte des réglages.

## 0.3.20 · 30/11/2026

- Progression : nouvel onglet « Maître ». Hydre relève chez le maître de classe tous les sorts de la classe jusqu'au
  niveau 60, avec leur rang, leur niveau et leur vrai prix.
- Par niveau, les sorts à apprendre en pastilles ; un clic saute un sort (et ses rangs suivants) ou le reprend,
  Maj-clic ce rang seul ; les choix sont gardés pour la classe. En haut : ce qu'il faut apprendre maintenant,
  le coût jusqu'au niveau 60 et l'économie des sorts sautés.
- Les sorts liés à un talent ne comptent que si le talent est appris ou prévu dans le plan.
- Chez le maître, un panneau Hydre liste ce qu'on peut apprendre ici (cases à cocher) avec « Apprendre la
  sélection » : les moins chers d'abord, sans dépasser l'or.
- Achat automatique des sorts choisis à l'ouverture du maître (à activer) et rappel des sorts à apprendre au
  passage de niveau.

## 0.3.19 · 30/11/2026

- Progression : le bouton « Placer ce point » est sous le prochain talent, et ne cache plus son nom.

## 0.3.18 · 30/11/2026

- Bandeau : les chiffres « Trésor · 7 j » et « Cette semaine » sont aussi en gras.

## 0.3.17 · 30/11/2026

- Bandeau : le chiffre « Repos plein » (1 / 8) est en gras et centré sous son étiquette.

## 0.3.16 · 29/11/2026

- Inventaire : l'infobulle de l'objet s'ouvre sous son nom, et le détail « Chez qui » à sa droite (ordre inversé,
  plus près de ce qu'on survole).

## 0.3.15 · 29/11/2026

- Inventaire : l'infobulle de l'objet s'ouvre enfin à droite du détail « Chez qui ». La vraie cause était dans
  Hydre (le détail ne donnait pas sa place, l'infobulle s'accrochait donc au coin haut droit de l'écran), pas dans
  une autre extension.

## 0.3.14 · 29/11/2026

- Inventaire et Progression : l'infobulle d'un objet ou d'un talent est maintenant dessinée par Hydre, aux couleurs
  d'Hydre, avec les lignes que donne le jeu (caractéristiques, description du sort). Une autre extension
  d'infobulles ne peut plus l'envoyer près de la minicarte : elle s'ouvre à côté de ce qu'on survole.

## 0.3.13 · 29/11/2026

- Progression : au survol d'un talent, l'infobulle du jeu décrit le sort (effet, rangs), suivie des lignes d'Hydre
  (appris par ce perso, prévu dans le plan, ce qui manque pour le prendre).

## 0.3.12 · 29/11/2026

- Progression : les arbres de talents des 9 classes sont relevés dès la connexion de n'importe quel perso ; on peut
  préparer le plan d'une classe sans avoir connecté un perso de cette classe.

## 0.3.11 · 29/11/2026

- Commande d'essai /hydre arbres : le jeu donne-t-il les arbres de talents des autres classes ?

## 0.3.10 · 29/11/2026

- Progression : les rangs des talents réapparaissent (le fond de l'étiquette passait par-dessus le texte en 0.3.9).

## 0.3.9 · 29/11/2026

- Progression : les rangs des talents sont plus lisibles (texte plus grand, plus clair, dans une étiquette à fin
  liseré) : blanc pour un talent prévu, doré au maximum, gris clair pour « 0/5 ».

## 0.3.8 · 29/11/2026

- Progression : le plan suit les règles des arbres. Une rangée s'ouvre tous les 5 points mis dans l'arbre, et un
  talent relié par un trait demande d'abord le talent du dessus au rang maximum.
- Les traits entre talents sont dessinés comme dans le jeu (de la couleur de classe quand le talent ouvert est dans
  le plan) ; un talent pas encore accessible est très estompé, et son infobulle dit ce qu'il manque.

## 0.3.7 · 29/11/2026

- Progression : sans plan, les arbres sont vides (prêts pour un nouveau plan) au lieu de montrer les talents du perso.

## 0.3.6 · 29/11/2026

- Progression : quand un plan est suivi, les arbres montrent le plan seul, en partant de zéro (rangs prévus, total
  par arbre) : les talents déjà appris par le perso n'y apparaissent plus comme s'ils en faisaient partie. Ils
  restent dans l'infobulle de chaque talent et dans le journal. Sans plan, les arbres montrent les talents du perso.

## 0.3.5 · 29/11/2026

- Progression : une icône à côté de « + nouveau plan » vide le plan suivi (après confirmation), pour le refaire de
  zéro ; les talents du perso ne changent pas.

## 0.3.4 · 29/11/2026

- Progression : les rangs s'affichent enfin sur les talents (ils étaient cachés sous l'icône) ; un talent pas encore
  pris montre son rang maximum en gris (« 0/5 »).

## 0.3.3 · 29/11/2026

- Progression : dans la liste des plans, « renommer » et « supprimer » ne passent plus par-dessus le texte du plan.

## 0.3.2 · 29/11/2026

- Nouveau module « Progression » (montée en niveau), première partie : les talents.
- Les trois arbres de talents du perso, en grand, avec ce qui est pris, ce qui est prévu et le prochain talent ;
  en haut, une icône par perso pour passer de l'un à l'autre.
- Un journal qui note tout seul chaque talent pris : le niveau, la date et le temps de jeu de ce moment-là.
- Des plans de talents par classe, en liste (plusieurs par classe, à nommer), partagés par les persos de la même
  classe : un clic sur un talent l'ajoute au plan suivi, un clic droit retire la dernière étape.
- Bouton « Placer ce point », rappel du prochain talent au passage de niveau, et placement automatique des points
  du plan (à activer).

## 0.3.0 · 29/11/2026

- Préparation du module Progression : deux commandes d'essai, /hydre talents (vos talents tels que le jeu les donne) et
  /hydre maitre (les sorts du maître de classe ouvert, avec prix et niveau).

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
