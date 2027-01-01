# Hydre : feuille de route

Un module à la fois, dans cet ordre. On ne passe au suivant qu'une fois le précédent testé et validé en jeu.

## Fait

0. Noyau : fenêtre, menu, thème Hydre, réglages, écran « Modules », commande `/hydre` (0.1.0 à 0.1.3, 29/11/2026).
1. Données du compte (dans le noyau) : relevé de chaque perso à la connexion et à chaque changement (0.1.4 à 0.1.13,
   29/11/2026) : 1.1 identité, niveau, XP, repos, or, lieu, temps de jeu ; 1.2 sacs, banque, porté ; 1.3 courrier ;
   1.4 métiers.

## En cours

2. Personnages : liste des persos, or du compte et évolution, inventaire du compte avec recherche, repos, métiers ; bandeau.
   2.1 liste des persos, infobulle, bandeau (fait, 0.2.0 à 0.2.12 ; maquette docs/maquette-personnages.png) ;
   2.2 Trésor (or du compte et évolution ; maquette docs/maquette-tresor.png ; fait, 0.2.13 à 0.2.14) ; 2.3 Inventaire (recherche sur tout le compte ;
   maquette docs/maquette-inventaire.png ; fait, 0.2.15 à 0.2.19).

## Ensuite

3. Progression (leveling) : 3.1 talents (journal automatique : quel talent, quel rang, à quel niveau, quand ; plan par
   classe suivi par ses persos ; rappel du prochain talent) ; 3.2 maître de classe (relevé des sorts et des vrais
   prix, à acheter / à sauter par classe, coût et économie, « Apprendre la sélection ») ; 3.3 XP (par heure, temps
   avant le niveau, historique des niveaux). Idées reprises de WarbandKeeper « Montée en niveau », simplifiées.
   Essais en jeu faits (0.3.0 : /hydre talents, /hydre maitre).
   3.1 : maquette docs/maquette-progression-talents.png ; fait, 0.3.0 à 0.3.19. 3.2 : maquettes docs/maquette-progression-maitre.png et
   docs/maquette-progression-maitre-panneau.png ; fait, 0.3.20 à 0.3.26 (achat automatique compris).
   Sorts fournis avec l'addon (0.3.23) : visiter le maître de chaque classe (filtres « disponible », « indisponible »
   et « déjà appris » cochés), puis python tools/export_trainer.py <sauvegarde Hydre.lua du compte>, puis commit.
   3.2b : maquette docs/maquette-progression-demons.png ; fait, 0.3.35 à 0.3.38. Sorts des démons et des familiers, séparés de ceux de la classe. Démoniste : ce sont des
   grimoires vendus par le maître des démons (fenêtre de marchand, ex. « Grimoire d'Éclair de feu (rang 2) », prix
   par rang) ; chasseur : maître des familiers (fenêtre de maître, de mémoire du joueur : à confirmer par
   /hydre maitre ; risque actuel : ses techniques mélangées aux sorts du chasseur).
   3.3 : maquettes docs/maquette-progression-xp.png et docs/maquette-progression-xp-compte.png ; fait, 0.3.27 à 0.3.34.
   3.2d : maquette docs/maquette-progression-dressage.png ; fait, 0.3.44 à 0.3.65. Dressage du familier du chasseur. Sur Forever (guides Warcraft Tavern) : le
   maître des familiers n'apprend que les passifs (Grondement, Endurance supérieure, Armure naturelle, résistances) ;
   les autres techniques s'apprennent en apprivoisant une bête qui les connaît puis en les utilisant en combat, et se
   transmettent ensuite par Dressage des bêtes contre des points d'apprentissage (selon la loyauté, 300 au max).
   Hydre pourrait montrer par chasseur les techniques connues, les points du familier, et où apprivoiser les autres.
   Essai d'abord (fenêtre Dressage des bêtes, points du familier).
   3.2c : maquette docs/maquette-progression-barres.png ; fait, 0.4.15. (idée du joueur, 30/11/2026) : après l'apprentissage d'un rang supérieur, proposer de remplacer le rang
   inférieur sur les barres d'action (proposition à accepter, hors combat seulement ; vérifier d'abord en jeu si
   Forever ne le fait pas déjà tout seul, et ce que l'addon a le droit de changer sur les barres). Essai d'abord (lecture de la fenêtre du marchand), puis maquette.
4. Savoir-faire (métiers) : une seule page organisée par métier (liste des métiers du compte à gauche ; fiche du
   métier : qui pratique, niveau, palier ; recettes du compte avec « qui la connaît », difficulté par perso,
   recherche) ; maquette docs/maquette-metiers.png. Idées de WarbandKeeper (simplifiées) ; pas de base de recettes
   d'un site sans licence. Plus tard : fabrications possibles avec le stock du compte, aide pour monter un métier.
   Essais faits (0.4.0 à 0.4.1 : /hydre metier). 4.1 : page des métiers, fait, 0.4.6 à 0.4.12 (recettes par catégorie du jeu dans « Toutes »).
   4.2 : « Fabricables » (stock du compte), maquette docs/maquette-metiers-fabricables.png ; fait, 0.4.13.
   4.3 : aide pour monter un métier : panneau collé à la fenêtre du métier (maquette docs/maquette-metiers-monter.png)
   et liste d'achat collée au marchand (maquette docs/maquette-metiers-achats.png). 4.3a : panneau et onglet
   Étapes, relevé du maître de métier, couleurs apprises en jouant : fait, 0.4.16 à 0.4.17. 4.3b : Composants, liste
   d'achat, panneau au marchand : 0.4.18 à 0.4.20 (étapes du guide de wowtbc.gg, avec l'accord de
   l'auteur) et 0.4.21 : fait. Plus tard : prix de l'hôtel des ventes (tools/export_guide.py --prices). 4.3c : Fabrication (essais 0.4.22 à 0.4.24 :
   CraftRecipe bloqué pour un addon, permis par un bouton protégé avec macro) : fait, 0.4.25 à 0.4.27
   (pièces d'Hydre partout pour les montants).
   4.4 : objets des marchands livrés avec l'addon (tools/export_vendor.py » VendorData.lua) : fait, 0.4.28.
   Visiter les marchands de fournitures de chaque métier, puis relancer l'export et faire un commit.
   4.5 (idée du joueur, 30/11/2026) : métiers de récolte (Minage, Herboristerie, Dépeçage, Pêche, absents du guide
   de wowtbc.gg) : les zones adaptées pour monter, selon le niveau du métier (minerais, herbes, bêtes, poissons de
   la zone). Source à trouver : site avec licence ou accord, ou relevé d'Hydre (ce qu'on récolte, où, à quel
   niveau). Maquette docs/maquette-metiers-recolte.png ; table de départ écrite pour Hydre (GatherData.lua) et relevé
   des récoltes : fait, 0.4.29 à 0.4.31.
   4.6 (idée du joueur, 01/12/2026) : désenchantement : panneau Hydre collé aux sacs (objets désenchantables,
   résultat probable, prix chez le marchand, bouton « Désenchanter » par bouton protégé, liste « à garder »,
   confirmation pour bleu et violet ; sans enchanteur : à quel perso du compte l'envoyer). Essai d'abord (0.4.34 :
   /hydre desenchanter, réussi), maquette docs/maquette-desenchanter.png ; fait, 0.4.35 à 0.4.39 (collé aux sacs du jeu ou d'EllesmereUI). Porte ouverte :
   prix de l'hôtel des ventes (Disenchant:Value, « mieux vaut le vendre / le désenchanter »).
5. Repaire : tri automatique des sacs et des banques. Version simple d'abord (joueur, 01/12/2026 : WarbandKeeper trop
   compliqué) : 5.1 Trier (fonctions de tri du jeu, rubrique Repaire : état des sacs et banques) ; 5.2 Ranger en
   banque (un bouton, catégories cochées) ; 5.3 Récupérer (liste à récupérer du noyau, depuis la banque ; courrier
   plus tard). Essai fait (0.5.0 : /hydre tri, tri des sacs réussi). 5.1 : maquette docs/maquette-repaire.png ;
   fait, 0.5.1 à 0.5.7. 5.2 : maquette docs/maquette-repaire-ranger.png (règles du joueur : composants de mes
   métiers en banque ; ceux d'un autre perso à lui envoyer ; ceux dont personne ne se sert au perso banque / HV) ;
   fait, 0.5.11. 5.2b : onglet « À recevoir » (receveur par métier, tissu Couture puis Secourisme), maquette
   docs/maquette-repaire-recevoir.png ; fait, 0.5.12 à 0.5.20. 5.3 : à la boîte aux lettres, panneau « à envoyer » par perso, bouton « Envoyer », interrupteur
   « envoyer tout seul, puis trier les sacs » ; essai 0.5.21 réussi ; maquette docs/maquette-repaire-courrier.png ;
   fait, 0.5.22 à 0.5.26 (équipement à désenchanter envoyé à l'enchanteur ; panneaux fermés avec la fenêtre du
   jeu).
   Récupérer (maquettes validées le 03/12/2026 : docs/maquette-metiers-recuperer.png, maquette-metiers-trajet.png) :
   R1 icône et trajet dans le noyau (Core/Fetch.lua) : 0.7.17 ; R2 panneau « à récupérer » collé à la banque : 0.7.18 ;
   R3 envoi par courrier (panneau de Repaire) : 0.7.21 ; R4 fenêtre libre du trajet, gardée d'un perso à l'autre : 0.7.20 (avant R3, demande du joueur) ;
   R5 relever le courrier (onglet « Relever les composants » du panneau courrier) : 0.7.22.
   Idée du joueur (30/11/2026) : dans le panneau « monter le métier », une icône à côté de « Déjà sur le compte »
   pour récupérer ces composants (banque du perso, autres persos par courrier). Repaire fera le travail ; les deux
   modules ne dépendent pas l'un de l'autre : passer par le noyau (une « liste à récupérer » commune), et l'icône
   n'apparaît que si Repaire est activé.
6. Quêtes (nom « Traques » abandonné le 02/12/2026, demande du joueur ; rubrique dans une nouvelle section du menu) :
   toutes les quêtes du jeu, faites ou non, par perso. Base : l'addon QuestieDB installé à côté, lu en jeu (rien
   copié ; essai 0.6.0 réussi). Maquette docs/maquette-quetes.png (carte de la zone à gauche, onglets Zones /
   Quêtes à droite, niveau des quêtes coloré) ; essai de la carte : /hydre carte (0.6.1).
7. Chaque jour : quêtes journalières. **En attente** (02/12/2026, décision du joueur : pas encore clair).
   Maquette A validée (docs/maquette-chaque-jour.png : grille journalières × persos, 9 persos). Essai
   /hydre journalieres (0.7.0) : la remise à zéro est lue (C_DateAndTime.GetSecondsUntilDailyReset) ; les seules
   journalières de la base QuestieDB sont 150 « Commissions d'artisan » (catégorie Artisanat, niv. 60, presque
   jamais de donneur connu), aucune hebdomadaire. À éclaircir en jeu avant de reprendre : où et combien de
   commissions par jour, liées aux métiers du perso ?, gains. La grille devra alors montrer les commissions du jour
   par perso plutôt que 150 lignes.
8. Client PC minimal : mises à jour de l'addon. Maquette validée (docs/maquette-client.png) : fenêtre (addon,
   sauvegardes), Quoi de neuf (feuille à côté de la roue), Réglages (démarrage avec Windows, réduit près de
   l'horloge, la croix réduit ; mises à jour ; dossier du jeu ; version du client), icône près de l'horloge et son
   menu (ouvrir, mettre à jour, chercher, réglages, fermer).
   8.1 Publication (0.7.1) : tools/build_zip.py, tools/release_notes.py, .github/workflows/release.yml.
   8.2 Le client (0.7.2) : client/core.py (logique, testée), client/hydre_client.py (fenêtre, icône pystray),
   .exe par PyInstaller joint à la dernière publication ; tests à la main : client/TESTS.md.
   8.3 Sa propre mise à jour (0.7.3, client 0.2.0) : exe téléchargé seulement depuis les publications du dépôt,
   vérifié (programme Windows, taille), mis à la place de l'ancien (renommé .old.exe, effacé au lancement suivant).
9. Page de présentation de l'addon (demande du joueur, 02/12/2026), direction artistique d'Hydre : maquettes
   docs/maquette-site.png (A, page centrée, modules en grille : validée le 02/12/2026) ; B (un module par rangée)
   écartée. Fait (0.7.7) : site/ (index.html, style.css, site.js, FR/EN), images et polices par tools/make_site.py
   (écrans des maquettes, persos inventés : demande du joueur), publié par .github/workflows/pages.yml (GitHub Pages).
   Grand écran (1920 px et plus) : proposition B (deux colonnes) choisie ; captures en montage fondu en haut, zoom au
   clic. Fait (0.7.8) : vraies captures du jeu (/hydre captures, persos inventés, puis tools/export_shots.py).
10. HydreUI : **archivé** (décision du joueur, 31/12/2026 ; en pause depuis le 17/12/2026 : on se concentre sur Hydre ;
    ce qui est fait reste tel quel, en 0.49.0, et ne sera peut-être jamais fini).
    HydreUI (décidé par le joueur le 05/12/2026, voir CLAUDE.md) : second addon dans ce dépôt, qui ne fait que
    modifier l'interface du jeu (barres d'action, cadres de vie, minicarte...) ; Hydre garde les fonctions ajoutées.
    Étapes : squelette (fait, HydreUI 0.1.0 : dossier HydreUI/, addon indépendant d'Hydre, registre des éléments,
    /hui, vérifications et tests hors du jeu adaptés), publication et client PC à adapter avant la première
    publication, puis un élément à la fois (maquette validée, code, tests en jeu), idées reprises de CoeurUI si elles sont bonnes.
    Fenêtre de réglages : fait (HydreUI 0.2.0). Premier élément : cadres d'unité (joueur, cible, cible de la cible,
    familier ; maquettes docs/maquette-ui-cadres.png et docs/maquette-ui-cadres-reglages.png validées le 08/12/2026).
    Carré à gauche : icône de classe habillée pour un joueur, portrait du jeu pour un monstre (choix du joueur,
    08/12/2026). Avant le code : relevé /hui vie (HydreUI 0.2.1), vie lisible ou secrète en combat.
    Suite des cadres d'unité (choix du joueur, 10/12/2026), dans cet ordre : icônes de groupe (chef, rôle, JcJ...),
    menace, joueur déconnecté ou mort. Buffs et débuffs : un élément d'HydreUI à part entière, plus tard (relevé
    d'abord : en combat, le jeu ne rend plus aucun effet). Cadre de la cible de la focalisation : pas pour l'instant.
    Buffs et débuffs (choix du joueur, 10/12/2026) : tes effets et ceux de ta cible sur leurs cadres d'unité, et tes
    effets en haut de l'écran ; relevé /hui effets (HydreUI 0.14.0) avant la maquette.
    Fait (HydreUI 0.15.0 et 0.15.1). Effets de la focalisation : pas pour l'instant ; effets du groupe : avec les
    cadres de groupe, le moment venu (choix du joueur, 10/12/2026).
    Minicarte : faite (HydreUI 0.16.0). Barres d'action (maquette docs/maquette-ui-barres-action.png validée le
    10/12/2026), en trois étapes : 1) barres 1 à 8 (0.17.0) ; 2) familier, postures, boutons spéciaux (0.18.0) ; 3) réputation (0.19.0)
    (l'XP reste à Hydre, choix du joueur). Infobulles et menus (maquette docs/maquette-ui-infobulles.png
    validée le 10/12/2026) : HydreUI 0.20.0. Plaques de nom (maquette docs/maquette-ui-plaques.png validée le
    10/12/2026, idées et pièges de CœurUI) : 1) ennemis (0.21.0) ; 2) amis, nom seul, barre si blessé (0.22.0) ;
    3) points de combo, autres estompées, rôle de menace, placement (0.23.0, docs/maquette-ui-plaques-3.png).
    Sacs (maquette docs/maquette-ui-sacs.png validée le 11/12/2026, idées et pièges de CœurUI ; vente et tri restent
    à Hydre) : 1) sacs (0.24.0) ; 2) banque (0.25.0).
    Cadres de groupe (maquette docs/maquette-ui-groupe.png validée le 11/12/2026, 2e essai) : 1) groupe en barres
    simples (0.38.0) ; 2) raid en tuiles (0.39.0) ; soins prévisionnels (0.39.1) ; 3) débuffs (maquette
    docs/maquette-ui-groupe-debuffs.png validée le 11/12/2026, relevé /hui debuffs) : 0.40.0.
    4) soins sur la durée et défensifs (maquette docs/maquette-ui-groupe-soins.png validée le 12/12/2026, relevé
    /hui defensifs : notre propre liste de sorts) : 0.42.0.
    5) réglages réunis dans « Groupes », onglets 5, 20, 40 joueurs (maquette docs/maquette-ui-groupes-onglets.png,
    A, validée le 12/12/2026) : 0.43.0 ; 6) onglet « Filtres » (docs/maquette-ui-groupe-filtres.png, validée le
    12/12/2026) : 0.44.0.
    Durabilité (demande du joueur, 12/12/2026 ; maquette docs/maquette-ui-durabilite.png, A, validée le
    12/12/2026) : silhouette à plat à la place du bonhomme du jeu : 0.45.0. Icônes carrées partout (demande du
    joueur, 13/12/2026) : 0.45.1. Fenêtre de butin (demande du joueur ; maquette docs/maquette-ui-fenetre-butin.png,
    B, validée le 13/12/2026) : 0.46.0. Fenêtre des marchands (demande du joueur ; maquette
    docs/maquette-ui-marchand.png, A, validée le 13/12/2026) : 0.47.0. Tiroir « Habillage » (Minimap, Durabilité,
    Infobulles, Jets et Fenêtre de butin ; demande du joueur, 13/12/2026) : 0.48.0. Carte du monde (demande du
    joueur ; maquette docs/maquette-ui-carte.png, A, validée le 13/12/2026) : 0.49.0 ; la placer au mode édition :
    plus tard (le jeu place lui-même sa carte).
    Idée d'origine (demande du joueur, 12/12/2026) : filtre à la main, ajouter ou retirer des buffs et débuffs (soins,
    défensifs, débuffs) ; le conteneur du jeu accepte includeSpellIDs et excludeSpellIDs (vus dans EllesmereUI) ;
    réglé hors combat ; un nom de sort a un n° par rang : tous les garder (rangs bas lancés par les autres et pour
    le mana) ; on tape le nom (gardé tel quel) ; tes sorts : tous les rangs que ton perso a appris, suivis quand il
    en apprend (idée du joueur) ; sorts des autres et des monstres : HydreUI parcourt une fois les n° du jeu hors
    combat, en fond, et garde le résultat ; maquette à faire.

## Plus tard

Idées notées pendant le travail, pas encore commencées.

- Hydre sur WoW Retail, en plus de Forever (demande du joueur, 20/12/2026 ; le joueur a un accès Retail pour les
  relevés et les tests). Le même addon pour les deux jeux : le .toc déclare les deux versions, Hydre sait sur lequel
  il tourne. Forever utilise déjà l'API de Retail (talents en « traits », valeurs secrètes, C_Item, C_Container) : le
  travail porte sur le contenu du jeu. Chaque lecture nouvelle passe d'abord par un relevé en jeu, chaque écran
  nouveau par une maquette.
  1. Socle : version du jeu détectée ; données propres à Forever (TrainerData, GuideData, VendorData, GatherData,
     ExploredData) chargées seulement sur Forever ; imitation de Retail pour les tests hors du jeu ; client PC qui
     trouve aussi `_retail_` (CurseForge ou Wago : à décider).
  2. Personnages, Trésor, Inventaire : presque tels quels ; banque de bataillon (banque du compte) dans l'inventaire ;
     niveau maximum lu dans le jeu (pas 60).
  3. LFG pour le Mythique+ : niveau de la clé, score M+ du chef et des candidats, rôles qui manquent ; filtres (donjon,
     niveau de clé, score minimum) ; vue du compte : clé, score et coffre de la semaine de chaque perso. Recherche,
     inscription et retrait toujours dans un clic du joueur ; informations secrètes en instance à vérifier.
  4. Marchand (tel quel), Micro-menu (boutons du jeu renommés, Collections, Guide de l'aventurier ; pas d'Héritage),
     Désenchanter (matériaux et tables de chaque extension ; Auctionator existe sur Retail).
  5. Rangement repensé autour de la banque de bataillon (plus besoin du courrier entre persos).
  6. Leveling : système différent. Pas de maîtres de classe ni de dressage (les sorts s'apprennent seuls) ; talents de
     classe, de spécialisation et héroïques, plusieurs configurations : arbres et plans à refaire ; barre d'XP et
     repos gardés.
  7. Métiers : à refaire en bonne partie (savoir-faire par extension, points de connaissance, qualité, commandes).
  8. Buffs et auras (bénédictions, aspects, PallyPower absents : buffs de raid seulement, ou coupé sur Retail) et
     Macros (plus de rangs de sorts : coupé ou réduit) : à décider.
  9. Quêtes : supprimé sur Retail (demande du joueur ; QuestieDB ne couvre pas Retail). Chaque jour : toujours
     reporté.

- (archivé avec HydreUI) Hydre, Désenchanter : se coller aussi à la fenêtre des sacs d'HydreUI (`HydreUIBags`), comme à celles du jeu et
  d'EllesmereUI (noté le 11/12/2026, sacs d'HydreUI 0.24.0).

- (fait en 0.7.8) Mode « captures » (/hydre demo) : Hydre montre des persos inventés à la place de ceux du compte, pour
  faire les vraies captures du site sans les noms du joueur (02/12/2026).

- (fait en 0.7.190) Fenêtre redimensionnable à la souris : le coin change l'échelle de tout, le bord
  du bas allonge les listes (choix du joueur, 01/01/2027).
- (fait en 0.7.13) Infobulles d'objet (Inventaire) et de talent (Progression) : fonctionnelles mais « pas super jolies » (joueur,
  30/11/2026). Repenser la mise en page avec une maquette, par exemple une seule carte (icône et nom en tête,
  caractéristiques, puis « Chez qui » sous un trait) au lieu de deux infobulles côte à côte.
- (fait en 0.2.0) Retirer le module « Essai » (outil de test de l'écran Modules).
- Idées du joueur et de Claude (03/12/2026), ordre proposé : 2, 3, puis 1, puis 4 et 5 (un module à part, qu'on
  peut couper). Maquette avant chacune.
  1. (fait en 0.7.27, maquette docs/maquette-rangement-trajet.png) Tri de tout le compte avec une route de persos : la répartition de Rangement donne le trajet (fenêtre libre du
     noyau, Core/Fetch.lua) ; bouton « Tout ranger sur le compte », puis « connecte X, envoie ceci ; puis Y, relève
     et range ».
  2. (maquettes validées le 03/12/2026 : docs/maquette-rangement-roles.png, maquette-inventaire-destination.png ;
     étape 1, rôles et désignation dans l'Inventaire : 0.7.25 ; étape 2, règles du perso HV (équipement, surplus,
     « Lui partira ») et panneau de l'hôtel des ventes (docs/maquette-rangement-hv.png) : 0.7.26) Perso Banque et perso HV séparés (aujourd'hui un seul rôle « banque / HV ») : Banque = ce que personne
     n'utilise mais qu'on garde ; HV = ce qui est à vendre (équipement que personne ne porte, surplus au-delà d'un
     seuil). Choisis dans l'onglet « À recevoir ».
  3. (maquettes validées le 03/12/2026 : docs/maquette-rangement-or.png, maquette-rangement-or-courrier.png ;
     étape 1, onglet « Or » de Rangement et envoi au courrier : 0.7.34 ; étape 2 (docs/maquette-rangement-or-besoins.png,
     maquette-tresor-centralise.png) : les besoins des persos, déclarés au noyau par Leveling et Métiers, couverts
     par le perso central, jusqu'au niveau choisi (docs/maquette-rangement-or-niveau-b.png), et le repère
     « Centralisé » du Trésor : 0.7.35) Perso qui centralise l'or : chaque perso garde une réserve réglable, le reste part par courrier (onglet
     « Envoyer aux persos ») ; et l'inverse : « il manque 12 po à X pour son maître / son métier », le perso central
     lui en envoie. Le Trésor montre ce qui a été centralisé.
  4. QoL de classes : fragments d'âme (démoniste), munitions et nourriture du familier (chasseur), poisons (voleur),
     composants de sorts (mage, prêtre, druide, chaman), avec rappel quand il en reste peu.
  5. Réassort chez le marchand, par perso : « toujours avoir 200 flèches », Hydre achète le complément. Module
     « Marchand » (maquettes validées le 04/12/2026 : docs/maquette-marchand-reassort.png, -vente.png, -panneau.png ;
     essai /hydre composants réussi : composants lus dans l'infobulle des sorts) : M1 onglet Réassort et section
     « Suggéré » : 0.7.42 ; M2 panneau collé au marchand, achats (tout seul ou bouton, plafond de dépense, prix
     relevés) : 0.7.43 ; M3 onglet Vente (idée 6) : 0.7.44. Plus tard dans « Suggéré » : poisons du voleur, munitions du chasseur.
  6. Vendre les objets gris (et ceux marqués « à vendre ») à l'ouverture d'un marchand ; total gagné au Trésor.
  7. Rappels du compte dans le bandeau : courrier qui expire, sacs presque pleins, repos plein, talent à placer,
     métier qui peut monter. Maquette validée le 28/12/2026 (docs/maquette-bandeau-rappels.png, B : cloche à côté du
     perso en jeu) ; fait en 0.7.177.
  8. ~~Réparations : coût relevé par perso, le plus abîmé signalé.~~ (fait 0.7.144, colonne « Réparations »)
  9. Résumé à la connexion d'un perso : ce qui l'attend au courrier, ce qu'il peut apprendre, ce qu'il doit envoyer.
  10. Buffs à la volée (demande du joueur) : bouton protégé flottant (touche attachable) qui propose le buff absent
      ou qui expire, sur la cible, puis soi, puis le groupe (Marque du fauve, Robustesse, Esprit divin, Intelligence
      des arcanes, Bénédictions...), meilleur rang que la cible peut recevoir ; un clic = le sort (jamais lancé tout
      seul, rien changé en combat). Paladin : plan des bénédictions par classe (et familiers), parcours du groupe ;
      plus tard, plusieurs paladins. À lire en temps voulu : WarbandKeeper le faisait (idées seulement, en
      simplifiant). Essai d'abord (/hydre buff : effets de la cible lus, meilleur rang, bouton protégé), puis
      maquette. Questions ouvertes : portée (cible seule ou aussi soi et le groupe) ; réglages dans Leveling ou une
      rubrique « Classes » (avec les QoL de classes, idée 4).
      Maquettes validées le 05/12/2026 (docs/maquette-buffs.png, docs/maquette-buffs-paladin.png ; module « Buffs et auras »
      (nom du joueur, avec l'aspect du chasseur), rubrique dans la section Interface ; cible, toi puis le groupe). Étape 1 (bouton, mes buffs, groupe, plan des
      bénédictions d'un seul paladin) : 0.7.49. Étape 2 : plusieurs paladins (répartition, échange avec Hydre et le
      format de messages de PallyPower ; maquette docs/maquette-buffs-repartir.png validée le 05/12/2026) : 0.7.50.
      Étape 3 (idée du joueur, 05/12/2026) : l'icône du buff manquant au-dessus des alliés qui ne l'ont pas. Montrée
      seulement (aucun clic : le bouton reste le seul à lancer). Deux façons, essai d'abord : au-dessus de la barre de
      nom alliée (cadre d'Hydre posé sur sa place, jamais dans le cadre du jeu ; barres alliées à afficher par la
      CVar nameplateShowFriendlyPlayers, rendue quand le module est coupé ; dans les donjons, le jeu peut interdire
      de lire ces barres) ou à côté des cadres du groupe (ceux du jeu, ou d'un autre addon). Effets illisibles en
      combat : les icônes restent figées. Essai : barres de nom retenues ; maquette docs/maquette-buffs-allies.png
      validée le 05/12/2026 : 0.7.52.
      Joueurs croisés (dehors et en donjon, façon WarbandKeeper ; docs/maquette-buffs-croises.png) : 0.7.53.
      Étape 4 (idée du joueur, 05/12/2026) : en groupe, des buffs selon le rôle, par exemple Épines (druide) sur le
      tank, et le Feu intérieur du prêtre dans le même parcours. À voir : comment repérer le tank (rôle choisi dans le
      groupe, UnitGroupRolesAssigned, s'il existe sur Forever ; sinon un tank désigné à la main ou la classe), et la
      place du réglage (colonne « Tank » dans Mes buffs ?). Le Feu intérieur ne se lance que sur soi dans le jeu.
      Maquette d'abord.

  11. Module HV (demande du joueur, 03/12/2026) : prix de l'hôtel des ventes, soit par un scan d'Hydre à l'HV, soit en
      lisant les prix d'Auctionator s'il est installé (lu en jeu, jamais copié, comme QuestieDB). À discuter le moment
      venu. Il servira à la règle « vaut plus de X po : au perso HV » (Rangement, maquette-rangement-roles.png), au
      désenchantement (« mieux vaut le vendre / le désenchanter ») et aux prix d'achat des composants (Métiers).
      Choix du joueur (17/12/2026) : Auctionator, lu par ses fonctions publiques (Core/Auctionator.lua). Fait : prix et
      liste d'achat dans Métiers » Composants (0.7.149) ; vendre ou désenchanter (docs/maquette-desenchanter-valeur.png,
      A, 0.7.172). Reste : règle du perso HV (Rangement).

  12. Barre d'XP personnalisable (Leveling, demande du joueur, 03/12/2026) : une barre d'expérience d'Hydre, aux
      couleurs de l'addon, qu'on règle soi-même (place, largeur, hauteur, textes affichés : niveau, %, XP restante,
      repos, XP/heure, temps avant le niveau, quêtes finies à rendre). La barre du jeu n'est jamais modifiée ni
      cachée. Maquette validée le 03/12/2026 (maquette-progression-barre-xp.png, -jeu.png) ; sa place se règle dans le
      mode édition du noyau, fait avant elle (maquette-mode-edition.png) : les lignes « Place », « Largeur » et « Hauteur » de l'onglet
      disparaissent (position et taille se règlent là). Fait en 0.7.29. Au style d'Hydre (bords rongés sur une bande
      fine de parchemin, repos rayé, réglage « Fond en parchemin » ; docs/maquette-progression-barre-xp-parchemin.png) :
      0.7.142.

  13. Cercle autour du curseur (demande du joueur, 04/12/2026) : un cercle discret qui suit la souris, pour ne plus la
      perdre de vue (couleur, taille, transparence réglables ; seulement en combat, ou toujours). Probablement dans le
      module Interface. Maquette validée le 04/12/2026 (docs/maquette-curseur.png). Fait en 0.7.45.
      Ensuite (demande du joueur, 04/12/2026) : une traînée derrière le cercle (petits ronds qui s'estompent ;
      longueur réglable, coupée au départ). Plusieurs types (ronds, trait, étincelles, comète) : maquette validée
      le 04/12/2026 (docs/maquette-curseur-trainee.png), fait en 0.7.46.

  14. Recherche de groupe (LFG, demande du joueur, 04/12/2026) : idées à reprendre de WarbandKeeper (Modules/LFG.lua,
      en simplifiant, jamais copié). S'appuie sur la recherche de groupe du jeu (C_LFGList) : recherche lancée
      seulement par un clic du joueur (C_LFGList.Search est protégée, jamais différée), résultats par évènement,
      valeurs « secrètes » lues avec prudence (une valeur illisible ne cache jamais un groupe). Ce qu'il y avait :
      catégories et activités (donjons, raids, zones), filtres (classes, niveau, style de jeu, langue), rôle que je
      prendrais dans chaque groupe, buffs présents / manquants d'après les classes, nombre de groupes par donjon,
      demander à rejoindre avec un message préparé en anglais (classe, niveau, rôle, donjon ; noms anglais des
      donjons), inviter un joueur seul, « Mes demandes » gardées 3 h, réponses des chefs (chuchotements), joueurs
      croisés en groupe et notes de 1 à 3 étoiles. Maquette validée le 04/12/2026 (docs/maquette-lfg.png, rubrique
      « LFG », nom choisi par le joueur), fait en 0.7.47 (module LFG).
  15. (fait en 0.7.141 : tête « Mode test » de la barre, docs/maquette-mode-edition-test.png) Mode test dans le mode édition (demande du joueur, 05/12/2026) : en mode édition, chaque élément d'Hydre se
      montre avec un contenu d'exemple, comme en vrai, pour voir comment ça se passe avant de le placer (bouton des
      buffs avec un buff qui manque et sa touche, mode réduit compris ; barre d'XP, cercle du curseur, panneaux...).
      Rien n'est lancé ni changé : l'exemple disparaît en sortant du mode édition. À voir : un interrupteur « Test »
      dans la barre du mode édition, ou l'exemple toujours montré.
  16. Gestion des feux de camp (demande du joueur, 05/12/2026). À préciser avec le joueur avant la maquette : ce que
      Hydre doit faire des feux de camp (les trouver, les rappeler, les suivre par perso...).
  17. Roue des émotes (demande du joueur, 05/12/2026) : une roue autour de la souris, ouverte par une touche, pour
      lancer une émote (/danse, /salut, /rire...) d'un geste. Émotes choisies dans les réglages. À voir : la touche (le
      jeu peut demander un bouton protégé), et si les émotes passent par une macro.
  18. (fait en 0.7.65 : bloc « Ton annonce », bouton « Inscrire ») LFG, inscrire notre groupe (demande du joueur, 07/12/2026) : un bouton dans « Ton groupe » pour mettre le groupe
      dans la recherche du jeu (donjon choisi, rôles qui manquent, annonce préparée). À vérifier d'abord en jeu par un
      relevé : C_LFGList.CreateListing est peut-être protégée comme Search (alors seulement dans un clic du joueur, ou
      impossible) ; les candidatures restent dans la fenêtre du jeu. Relevé fait (0.7.62, /hydre lfgliste) :
      CreateListing marche dans un clic (forme { activityIDs }), bloqué par une minuterie ; RemoveListing bloqué par une
      minuterie (à faire aussi dans un clic : bouton « Retirer »).
  19. Module Macros (demande du joueur, 07/12/2026) : créer en quelques clics les macros utiles, par sort : survol
      (@mouseover), cible, focus, soi-même, ami/ennemi (ex. soin sur le survol sinon la cible), avec le bon rang et
      l'icône du sort ; modèles prêts par classe. À préciser avec le joueur avant la maquette (liste des modèles, macros
      du compte ou du perso). À vérifier : CreateMacro / EditMacro hors combat seulement, 120 macros de compte et 18 par
      perso au plus, macros posées sur les barres par le joueur. Choix du joueur : macros du perso, « sort + cibles »,
      liste des macros créées (modifier, supprimer) ; maquette validée (docs/maquette-macros.png) ; fait en 0.7.81.
  20. Liste « à vendre » partagée (demande du joueur, 07/12/2026, choix A) : la liste « à vendre » du module Marchand
      passe dans le noyau, lue et remplie par tous les modules. Le panneau Désenchanter (Métiers) y ajoute un objet
      d'un clic (Maj + clic droit, par exemple les objets « Ne peut pas être désenchanté »), Marchand les vend comme
      aujourd'hui. Marchand coupé : le clic n'est pas proposé. Reprendre la liste actuelle (db.sell de Marchand) à la
      migration. Maquette validée (docs/maquette-liste-a-vendre.png) ; fait en 0.7.77 (Hydre.db.sellList, schéma 2).

- Réglage « Langue » dans Réglages (Automatique / Français / English) : choisir la langue d'Hydre sans changer celle du
  jeu, par exemple pour vérifier les textes anglais sur un jeu en français.

- (fait en 0.7.181, maquette docs/maquette-objets-a-ouvrir.png, A) Objets à ouvrir (demande du joueur, 29/12/2026) : palourdes, sacs, coffres, boîtes... Ouvrir tout seul est impossible
  (le jeu réserve l'usage d'un objet des sacs à un clic du joueur) : un petit bouton à l'écran montre l'objet à ouvrir
  et son nombre, un clic en ouvre un (bouton protégé, macro « /use sac case », jamais en combat). Liste des objets
  reconnus par le jeu (`hasLoot` de C_Container), objets à ignorer, place dans le mode édition. Maquettes
  avant le code.

- (fait en 0.7.183, maquette docs/maquette-consommables.png, A) Barre des consommables (demande du joueur,
  29/12/2026) : consommables des sacs ajoutés tout seuls, clic pour utiliser, clic droit pour retirer, liste des
  retirés pour annuler, ordre glissé au mode édition.

- (fait en 0.7.184, maquette docs/maquette-courrier-carnet.png, A) Carnet du courrier (demande du joueur,
  29/12/2026) : onglet « Carnet » du panneau Courrier, mes persos, amis, envois récents, favoris. Plus tard peut-être :
  la petite liste sous « À : » pendant qu'on tape (C de la maquette).

- Mode pêche (demande du joueur, 30/12/2026) : fait en 0.7.186 (A de docs/maquette-mode-peche.png, module Pêche,
  raccourci du micro-menu). Reste pour plus tard : les prises notées par séance et par zone (C de la maquette).
