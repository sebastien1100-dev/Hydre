"""Fabrique le zip de publication de l'addon : le dossier Hydre/ tel qu'il est dans git (un commit), sans les
listes de tests en jeu (TESTS.md). Le zip contient un seul dossier « Hydre », à déposer dans Interface\\AddOns.

Usage : python tools/build_zip.py <sortie.zip> [commit, HEAD par défaut]
Lancé par .github/workflows/release.yml à chaque nouvelle version ; utilisable à la main pour vérifier.
"""
import subprocess
import sys
import zipfile
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SKIP = ("TESTS.md",)


def git(*args: str) -> bytes:
    return subprocess.run(["git", *args], cwd=REPO, check=True, capture_output=True).stdout


def files(ref: str) -> list[str]:
    out = git("ls-tree", "-r", "--name-only", ref, "--", "Hydre/").decode("utf-8")
    return [p for p in out.splitlines() if p and Path(p).name not in SKIP]


def version(ref: str) -> str:
    for line in git("show", f"{ref}:Hydre/Hydre.toc").decode("utf-8").splitlines():
        if line.startswith("## Version:"):
            return line.split(":", 1)[1].strip()
    return "?"


def build(out: Path, ref: str = "HEAD") -> int:
    names = files(ref)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for name in names:
            z.writestr(name, git("show", f"{ref}:{name}"))
    return len(names)


def main() -> int:
    if len(sys.argv) not in (2, 3):
        print(__doc__)
        return 1
    out, ref = Path(sys.argv[1]), sys.argv[2] if len(sys.argv) == 3 else "HEAD"
    n = build(out, ref)
    print(f"{out} : Hydre {version(ref)}, {n} fichier(s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
