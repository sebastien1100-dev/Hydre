"""Découpe la fenêtre Hydre dans les captures d'écran prises en jeu par /hydre captures (persos inventés) et prépare
les images du site.

Usage : double-clic sur tools/captures.cmd, ou python tools/export_shots.py : la sauvegarde d'Hydre est cherchée
toute seule (dossier du jeu choisi dans le client PC, sinon WoW Forever trouvé sur le PC ; la plus récente s'il y a
plusieurs comptes). Sinon : python tools/export_shots.py "<...>\\SavedVariables\\Hydre.lua".
Faire /reload en jeu après la série, pour que la sauvegarde soit écrite.

Les captures du jeu sont lues dans _forever_\\Screenshots (retrouvées par leur heure). Écrit :
- captures/<rubrique>.png : chaque rubrique en pleine taille (dossier ignoré par git, pour choisir) ;
- site/img/<nom>.png : les captures du site (jamais agrandies, ramenées à 1600 px de large au plus).
"""
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "client"))
from check_lua import find_luajit  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
OUT = REPO / "captures"
SITE = REPO / "site" / "img"
WIDTH = 1600
SITE_SHOTS = {"personnages": "personnages", "inventaire": "inventaire", "tresor": "tresor",
              "progression": "progression", "savoirfaire": "metiers", "repaire": "repaire", "quetes": "quetes"}


def shot_time(path: Path):
    """WoWScrnShot_MMJJAA_HHMMSS.tga » heure (secondes), ou None."""
    try:
        stamp = path.stem.split("_", 1)[1]
        return time.mktime(datetime.strptime(stamp[:13], "%m%d%y_%H%M%S").timetuple())
    except (IndexError, ValueError):
        return None


def find_saved():
    """Hydre.lua le plus récent des comptes de WoW Forever (client PC : dossier choisi, sinon recherche)."""
    import core  # client/core.py
    games = []
    chosen = core.load_config().get("game_dir")
    if chosen:
        games.append(core.normalize_game_dir(Path(chosen)))
    games += core.find_game_dirs()
    found = []
    for game in filter(None, games):
        found += (game / "WTF" / "Account").glob("*/SavedVariables/Hydre.lua")
    return max(found, key=lambda p: p.stat().st_mtime) if found else None


def main() -> int:
    if len(sys.argv) > 2:
        print(__doc__)
        return 1
    saved = Path(sys.argv[1]) if len(sys.argv) == 2 else find_saved()
    if saved is None:
        print("WoW Forever introuvable : donner le chemin de Hydre.lua (voir l'aide en tête de tools/export_shots.py).")
        return 1
    print(f"Sauvegarde : {saved}")
    if not saved.exists():
        print(f"Sauvegarde introuvable : {saved}")
        return 1
    luajit = find_luajit()
    if not luajit:
        print("LuaJIT introuvable (winget install DEVCOM.LuaJIT).")
        return 1
    result = subprocess.run([luajit, str(REPO / "tools" / "export_shots.lua"), str(saved)],
                            capture_output=True, text=True, encoding="utf-8", errors="replace")
    if result.returncode != 0:
        print(result.stderr.strip())
        return 1
    shots = [line.split("\t") for line in result.stdout.splitlines() if line.strip()]
    if not shots:
        print("Aucune capture dans la sauvegarde : /hydre captures en jeu, puis /reload.")
        return 1
    folder = saved.parents[4] / "Screenshots"
    files = [(shot_time(p), p) for p in folder.glob("WoWScrnShot_*")]
    files = [(t, p) for t, p in files if t is not None]
    OUT.mkdir(exist_ok=True)
    done = 0
    for key, at, left, top, right, bottom, height in shots:
        at = float(at)
        near = [(abs(t - at), p) for t, p in files if abs(t - at) <= 3]
        if not near:
            print(f"{key} : capture introuvable dans {folder}")
            continue
        path = min(near)[1]
        img = Image.open(path).convert("RGB")
        k = img.height / float(height) if float(height) > 0 else 1.0
        box = tuple(round(float(v) * k) for v in (left, top, right, bottom))
        crop = img.crop(box)
        crop.save(OUT / f"{key}.png", optimize=True)
        line = f"{key} : {path.name} » captures/{key}.png ({crop.width} x {crop.height})"
        if key in SITE_SHOTS:
            small = crop
            if crop.width > WIDTH:
                small = crop.resize((WIDTH, round(crop.height * WIDTH / crop.width)), Image.LANCZOS)
            small.save(SITE / f"{SITE_SHOTS[key]}.png", optimize=True)
            line += f" et site/img/{SITE_SHOTS[key]}.png"
        print(line)
        done += 1
    print(f"{done} / {len(shots)} capture(s) découpée(s).")
    return 0 if done else 1


if __name__ == "__main__":
    sys.exit(main())
