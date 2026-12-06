"""Lance les tests hors du jeu (tools/tests/run.lua) avec LuaJIT.

Ils font tourner les fichiers de données d'Hydre dans une imitation du jeu (tools/tests/wow.lua) : relevé des persos,
sacs, banque, courrier, recherche d'objets. Puis les tests du client PC (tools/tests/test_client.py, Python).
Ils ne remplacent pas les tests en jeu (TESTS.md).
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
    ui = subprocess.run([luajit, os.path.join(ROOT, "tools", "tests", "run_ui.lua"), ROOT], cwd=ROOT)  # HydreUI
    client = subprocess.run([sys.executable, "-m", "unittest", "-q", os.path.join("tools", "tests", "test_client.py")],
                            cwd=ROOT)
    print("client PC : " + ("tests OK" if client.returncode == 0 else "ÉCHEC"))
    return result.returncode or ui.returncode or client.returncode


if __name__ == "__main__":
    sys.exit(main())
