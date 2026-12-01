"""Copie dans l'addon les objets vendus par les marchands, relevés en jeu par Savoir-faire (prix à l'unité, marchand,
lieu).

Usage : python tools/export_vendor.py "<dossier du jeu>\\WTF\\Account\\<compte>\\SavedVariables\\Hydre.lua"
Écrit Hydre/Modules/SavoirFaire/VendorData.lua (fusionné avec les objets déjà fournis). Ensuite : vérifications,
puis commit, pour qu'une nouvelle installation sache déjà quels composants se vendent chez un marchand.
Faire le relevé en ouvrant les marchands de fournitures (forge, couture, alchimie, cuisine, artisans...).
"""
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from check_lua import find_luajit  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
DATA = REPO / "Hydre" / "Modules" / "SavoirFaire" / "VendorData.lua"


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
    result = subprocess.run([luajit, str(REPO / "tools" / "export_vendor.lua"), str(saved), str(DATA)],
                            capture_output=True, text=True, encoding="utf-8", errors="replace")
    print(result.stdout.strip())
    if result.returncode != 0:
        print(result.stderr.strip())
    return result.returncode


if __name__ == "__main__":
    sys.exit(main())
