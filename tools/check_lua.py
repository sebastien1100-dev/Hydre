"""Vérifie les fichiers Lua de l'addon avec LuaJIT (même langage que le jeu : Lua 5.1).

1. Chaque fichier doit se lire sans faute d'écriture (parenthèse, « end », virgule...).
2. Aucune variable globale créée par accident (« x = 1 » ou « function f() » sans « local ») : les globales voulues
   passent par _G (_G.Hydre, _G.SLASH_HYDRE1...).

Rien n'est exécuté : LuaJIT lit seulement les fichiers. Utilisation : python tools/check_lua.py
"""
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDONS = [os.path.join(ROOT, name) for name in ("Hydre", "HydreUI")]  # les deux addons du dépôt


def find_luajit():
    exe = shutil.which("luajit")
    if exe:
        return exe
    # installé par « winget install DEVCOM.LuaJIT » (le PATH d'un terminal déjà ouvert ne le connaît pas encore)
    guess = os.path.join(os.environ.get("LOCALAPPDATA", ""), "Programs", "LuaJIT", "bin", "luajit.exe")
    return guess if os.path.isfile(guess) else None


def lua_files():
    for addon in ADDONS:
        for folder, dirs, files in os.walk(addon):
            dirs[:] = [d for d in dirs if d != "Libs"]  # bibliothèques tierces : pas vérifiées ici
            for name in sorted(files):
                if name.endswith(".lua"):
                    yield os.path.join(folder, name)


GSET = re.compile(r'\bGSET\b.*"([^"]+)"')


def main():
    luajit = find_luajit()
    if not luajit:
        print("LuaJIT introuvable : winget install DEVCOM.LuaJIT")
        return 2
    errors = 0
    count = 0
    for path in lua_files():
        count += 1
        rel = os.path.relpath(path, ROOT)
        # -bl : lit le fichier et liste ses instructions, sans rien exécuter
        result = subprocess.run([luajit, "-bl", path], capture_output=True, text=True, encoding="utf-8",
                                errors="replace")
        if result.returncode != 0:
            errors += 1
            message = (result.stderr or result.stdout).strip().replace(path, rel)
            print(f"{rel} : faute d'écriture\n  {message}")
            continue
        names = sorted(set(GSET.findall(result.stdout)))
        if names:
            errors += 1
            print(f"{rel} : variable(s) globale(s) créée(s) sans « local » : {', '.join(names)}")
    if errors:
        print(f"{errors} problème(s) dans {count} fichier(s).")
        return 1
    print(f"Lua OK : {count} fichier(s) lus sans faute, aucune globale créée par accident.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
