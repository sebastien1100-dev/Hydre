"""Notes d'une version pour sa publication sur GitHub : les entrées de CHANGELOG.md de toutes les versions publiées
depuis la précédente publication (de la plus récente à la plus ancienne), puis une dernière ligne : redémarrage
complet du jeu ou /reload. Le client PC lit cette ligne pour prévenir le joueur.

Usage : python tools/release_notes.py <version> [version précédemment publiée] [restart]
  restart : « 1 » s'il y a de nouveaux fichiers depuis la précédente publication (redémarrage complet du jeu).
Écrit les notes sur la sortie standard.
"""
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
HEAD = re.compile(r"^## (\d+(?:\.\d+)*) · ")
RESTART = "_Redémarrage complet du jeu nécessaire (nouveaux fichiers)._"
RELOAD = "_Un /reload suffit._"


def key(v: str) -> tuple[int, ...]:
    return tuple(int(x) for x in v.split("."))


def sections(text: str) -> list[tuple[str, list[str]]]:
    """[(version, lignes de son titre et de ses entrées)], dans l'ordre du fichier (la plus récente en premier)."""
    out: list[tuple[str, list[str]]] = []
    for line in text.splitlines():
        m = HEAD.match(line)
        if m:
            out.append((m.group(1), [line]))
        elif out:
            out[-1][1].append(line)
    return out


def notes(text: str, version: str, previous: str = "", restart: bool = False) -> str:
    chosen = []
    for v, lines in sections(text):
        if key(v) > key(version):
            continue
        if previous and key(v) <= key(previous):
            break
        chosen.append("\n".join(lines).strip())
        if not previous:
            break  # pas de publication précédente : seulement cette version
    body = "\n\n".join(chosen) or f"## {version}"
    return body + "\n\n" + (RESTART if restart else RELOAD) + "\n"


def main() -> int:
    if not 2 <= len(sys.argv) <= 4:
        print(__doc__)
        return 1
    version = sys.argv[1]
    previous = sys.argv[2].lstrip("v") if len(sys.argv) >= 3 else ""
    restart = len(sys.argv) == 4 and sys.argv[3] == "1"
    text = (REPO / "CHANGELOG.md").read_text(encoding="utf-8")
    sys.stdout.reconfigure(encoding="utf-8")
    sys.stdout.write(notes(text, version, previous, restart))
    return 0


if __name__ == "__main__":
    sys.exit(main())
