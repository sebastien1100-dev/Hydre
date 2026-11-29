"""Lance les tests hors du jeu (tools/tests/run.lua) avec LuaJIT.

Ils font tourner les fichiers de données d'Hydre dans une imitation du jeu (tools/tests/wow.lua) : relevé des persos,
sacs, banque, courrier, recherche d'objets. Ils ne remplacent pas les tests en jeu (TESTS.md).
Utilisation : python tools/run_tests.py
"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from check_lua import ROOT, find_luajit  # noqa: E402


def main():
    luajit = find_luajit()
    if not luajit:
        print("LuaJIT introuvable : winget install DEVCOM.LuaJIT")
        return 2
    result = subprocess.run([luajit, os.path.join(ROOT, "tools", "tests", "run.lua"), ROOT], cwd=ROOT)
    return result.returncode


if __name__ == "__main__":
    sys.exit(main())
