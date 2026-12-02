# Hydre : client PC

Petit programme Windows qui installe et met à jour l'addon Hydre pour **WoW Forever**, sans manipuler de zip.
Maquette validée : `docs/maquette-client.png`.

- **Fenêtre** : version de l'addon dans le jeu et dernière version publiée, « Mettre à jour » ; sauvegardes des
  réglages d'Hydre (copie faite avant chaque mise à jour, « Restaurer », jeu fermé) et version précédente de l'addon
  (« Remettre »).
- **Quoi de neuf** (feuille à côté de la roue) : notes des versions publiées ; un point turquoise quand il y en a de
  nouvelles.
- **Réglages** (roue) : lancer avec Windows, démarrer réduit, la croix réduit au lieu de fermer ; chercher les mises
  à jour (au démarrage, puis toutes les 1 à 24 h, au choix), les installer toutes seules ; dossier du jeu ; version du client.
- **Icône près de l'horloge** : clic gauche ouvre la fenêtre ; clic droit : Ouvrir Hydre, Mettre à jour (s'il y a
  une nouvelle version), Chercher les mises à jour, Réglages, Fermer. Un point turquoise quand une version attend.
- **Mise à jour du client** : quand une nouvelle version est publiée, bulle de l'icône ; « Mettre à jour » (Réglages,
  ligne Client PC, ou clic droit sur l'icône) la télécharge, la met à la place de l'ancienne et la relance (exe
  seulement ; depuis les sources : git).
- **QuestieDB** (base du module Quêtes, maquette `docs/maquette-client-questiedb.png`) : sa version dans le jeu,
  « Installer » ou « Mettre à jour ». Le client la prend **directement chez ses auteurs** (publications officielles
  de github.com/Questie/QuestieDB, zip « Forever » seulement, vérifié avant l'installation) : Hydre ne la
  redistribue jamais (sa licence réserve une partie des droits). L'ancienne version est gardée. Réglage « S'occuper
  de QuestieDB » : coupé, le client n'y touche plus. Sur le PC de développement, jamais installée toute seule.
- **PC de développement** : si le dossier `Interface\AddOns\Hydre` est relié au dépôt (jonction), le client montre
  les versions mais n'installe ni ne remet rien.

## Installation

Sur GitHub, page **Releases** du dépôt : télécharger `Hydre-Client-x.y.z.exe` et le lancer. Windows peut afficher
« Windows a protégé votre ordinateur » (programme non signé) : **Informations complémentaires » Exécuter quand même**.

Le client lit les publications du dépôt public (aucun compte ni jeton). Ses réglages, les copies des réglages
d'Hydre et la version précédente de l'addon sont dans `%APPDATA%\Hydre Client`. Il ne télécharge que le zip de
l'addon, qu'il décompresse (dossier `Hydre` seulement) ; il n'exécute rien de téléchargé.

## Pour le développement

- Depuis les sources : `python client/hydre_client.py` (Python 3.10+ avec Tkinter, Pillow, pystray).
- Logique sans fenêtre : `client/core.py`, testée par `tools/tests/test_client.py` (lancé par `tools/run_tests.py`).
- L'exe est construit par `.github/workflows/release.yml` (PyInstaller, Windows) et joint à la dernière Release.
  Monter `CLIENT_VERSION` (client/core.py) à chaque changement du client.
- Tests à la main : `client/TESTS.md`.

## Bibliothèques

- [Pillow](https://python-pillow.org) : licence MIT-CMU (HPND).
- [pystray](https://github.com/moses-palmer/pystray) : licence LGPL-3.0 (icône près de l'horloge), intégrée à l'exe
  sans modification.
- Police Inter (dossier `Hydre/Media/Fonts`, licence SIL OFL, `OFL.txt`).
