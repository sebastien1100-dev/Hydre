"""Copie dans l'addon les sorts des maîtres de classe relevés en jeu (onglet Maître de Progression).

Usage : python tools/export_trainer.py "<dossier du jeu>\\WTF\\Account\\<compte>\\SavedVariables\\Hydre.lua"
Écrit Hydre/Modules/Progression/TrainerData.lua (fusionné avec les classes déjà fournies). Ensuite : vérifications,
puis commit, pour que les joueurs n'aient plus besoin d'une première visite au maître de leur classe.
Faire le relevé avec les filtres « disponible », « indisponible » et « déjà appris » cochés chez le maître.
"""
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_lua import find_luajit  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
DATA = REPO / "Hydre" / "Modules" / "Progression" / "TrainerData.lua"


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 1
    saved = Path(sys.argv[1])
    if not saved.exists():
        print(f"Sauvegarde introuvable : {saved}")
        return 1
    luajit = find_luajit()
    if not luajit:
        print("LuaJIT introuvable (winget install DEVCOM.LuaJIT).")
        return 1
    result = subprocess.run([luajit, str(REPO / "tools" / "export_trainer.lua"), str(saved), str(DATA)],
                            capture_output=True, text=True, encoding="utf-8", errors="replace")
    print(result.stdout.strip())
    if result.returncode != 0:
        print(result.stderr.strip())
    return result.returncode


if __name__ == "__main__":
    sys.exit(main())
