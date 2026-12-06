"""Analyse fine du code de l'addon avec Lua Language Server (le même analyseur que l'extension Lua de VS Code).

Il signale ce que check_lua.py ne voit pas : variable mal orthographiée, fonction appelée avec de mauvais arguments,
champ inconnu, valeur peut-être nil... Les fonctions du jeu sont connues grâce aux annotations WoW de l'extension
VS Code « WoW API » (Ketho), lues dans le dossier des extensions.

Rien n'est exécuté. Utilisation : python tools/check_luals.py   (code de sortie 1 s'il reste des remarques)
Installation : winget install LuaLS.lua-language-server
"""
import glob
import json
import os
import shutil
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDONS = [os.path.join(ROOT, name) for name in ("Hydre", "HydreUI") if os.path.isdir(os.path.join(ROOT, name))]

# Remarques sans intérêt pour un addon WoW, écartées partout :
IGNORED = {
    # globales du jeu lues par _G.X (règle du projet) qui manquent aux annotations : vérifiées en jeu
    "undefined-field@_G",
}


def find_luals():
    exe = shutil.which("lua-language-server")
    if exe:
        return exe
    pattern = os.path.join(os.environ.get("LOCALAPPDATA", ""), "Microsoft", "WinGet", "Packages",
                           "LuaLS.lua-language-server*", "bin", "lua-language-server.exe")
    found = glob.glob(pattern)
    return found[0] if found else None


def find_wow_annotations():
    found = sorted(glob.glob(os.path.join(os.path.expanduser("~"), ".vscode", "extensions", "ketho.wow-api-*",
                                          "Annotations", "Core")))
    return found[-1] if found else None


def is_ignored(diag, line_text):
    if diag.get("code") == "undefined-field" and "_G." in line_text:
        return "undefined-field@_G" in IGNORED
    return False


def main():
    luals = find_luals()
    if not luals:
        print("Lua Language Server introuvable : winget install LuaLS.lua-language-server")
        return 2
    library = find_wow_annotations()
    if not library:
        print("Annotations WoW introuvables : installer l'extension VS Code « WoW API » (ketho.wow-api).")
        return 2

    config = {
        "runtime.version": "Lua 5.1",
        "runtime.builtin": {name: "disable" for name in
                            ("basic", "debug", "io", "math", "os", "package", "string", "table", "utf8")},
        "workspace.library": [library],
        "workspace.checkThirdParty": False,
        "diagnostics.libraryFiles": "Disable",
    }
    with tempfile.TemporaryDirectory() as tmp:
        config_path = os.path.join(tmp, "luarc.json")
        with open(config_path, "w", encoding="utf-8") as f:
            json.dump(config, f)
        results = {}
        for addon in ADDONS:  # un addon à la fois : chacun a ses propres globales (Hydre, HydreUI)
            report = os.path.join(tmp, os.path.basename(addon) + ".json")
            subprocess.run([luals, "--check=" + addon, "--configpath=" + config_path, "--checklevel=Warning",
                            "--check_format=json", "--check_out_path=" + report,
                            "--logpath=" + tmp], capture_output=True, text=True, encoding="utf-8", errors="replace")
            if not os.path.isfile(report):
                print(f"LuaLS n'a pas rendu de rapport pour {os.path.basename(addon)} : analyse impossible.")
                return 2
            with open(report, encoding="utf-8") as f:
                results.update(json.load(f) or {})

    lines_cache = {}
    remarks = []
    for uri, diags in results.items():
        path = uri.replace("file:///", "").replace("%3A", ":").replace("/", os.sep)
        path = os.path.normpath(path)
        if path not in lines_cache:
            try:
                with open(path, encoding="utf-8") as f:
                    lines_cache[path] = f.read().split("\n")
            except OSError:
                lines_cache[path] = []
        lines = lines_cache[path]
        for d in diags:
            line = d["range"]["start"]["line"]
            text = lines[line] if line < len(lines) else ""
            if is_ignored(d, text):
                continue
            remarks.append((os.path.relpath(path, ROOT), line + 1, d.get("code", "?"), d["message"].split("\n")[0]))

    remarks.sort()
    for rel, line, code, message in remarks:
        print(f"{rel}:{line} [{code}] {message}")
    if remarks:
        print(f"{len(remarks)} remarque(s).")
        return 1
    print("LuaLS OK : aucune remarque.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
