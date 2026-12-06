"""Vérifie que les fichiers de l'addon n'utilisent que des caractères affichables par les polices du jeu,
et que chaque texte français (Locales/frFR.lua) a sa traduction anglaise (Locales/enUS.lua).

Les polices de WoW Forever ne couvrent que Windows-1252 : pas de « → », « ≈ », « ✓ », emoji...
Usage : python tools/check_texts.py   (code de sortie 1 si un caractère interdit est trouvé)
"""
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
ADDONS = [REPO / name for name in ("Hydre", "HydreUI") if (REPO / name).is_dir()]  # les deux addons du dépôt
EXTENSIONS = {".lua", ".toc", ".xml"}


def bad_chars(line: str):
    for col, ch in enumerate(line, 1):
        try:
            ch.encode("cp1252")
        except UnicodeEncodeError:
            yield col, ch


KEY_RE = re.compile(r"^\s*L\.([A-Za-z0-9_]+)\s*=", re.MULTILINE)


def locale_keys(root: Path, name: str) -> set:
    path = root / "Locales" / name
    return set(KEY_RE.findall(path.read_text(encoding="utf-8"))) if path.exists() else set()


def check_locales(root: Path) -> int:
    """Chaque texte français doit avoir sa traduction anglaise, et inversement."""
    fr, en = locale_keys(root, "frFR.lua"), locale_keys(root, "enUS.lua")
    problems = 0
    for key in sorted(fr - en):
        print(f"{root.name}/Locales/enUS.lua : traduction anglaise manquante pour L.{key}")
        problems += 1
    for key in sorted(en - fr):
        print(f"{root.name}/Locales/frFR.lua : clé L.{key} présente en anglais mais pas en français")
        problems += 1
    return problems


def main() -> int:
    problems = sum(check_locales(root) for root in ADDONS)
    for path in sorted(p for root in ADDONS for p in root.rglob("*")):
        if path.suffix.lower() not in EXTENSIONS:
            continue
        raw = path.read_bytes()
        if raw.startswith(b"\xef\xbb\xbf"):
            print(f"{path.relative_to(REPO)} : marque BOM en tête de fichier (à retirer)")
            problems += 1
        try:
            text = raw.decode("utf-8")
        except UnicodeDecodeError as exc:
            print(f"{path.relative_to(REPO)} : pas en UTF-8 ({exc})")
            problems += 1
            continue
        for num, line in enumerate(text.splitlines(), 1):
            for col, ch in bad_chars(line):
                print(f"{path.relative_to(REPO)}:{num}:{col} : caractère interdit {ch!r} (U+{ord(ch):04X})")
                problems += 1
    if problems:
        print(f"{problems} problème(s).")
        return 1
    print("Textes OK : Windows-1252 seulement, traduction anglaise complète.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
