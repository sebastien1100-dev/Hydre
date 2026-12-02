"""Prépare les images du site (site/img) et ses polices (site/fonts).

Les captures sont les écrans validés de tools/make_mockups.py, redessinés avec des persos INVENTÉS (aucun nom des
persos du joueur sur le site) et sans les anciennes phrases d'aide du bas d'écran. Les polices Inter viennent de
l'addon (licence SIL OFL, copiée avec elles).

Usage : python tools/make_site.py              logo, icône et polices
       python tools/make_site.py --maquettes  en plus, les captures redessinées depuis les maquettes
(les vraies captures du site viennent du jeu : /hydre captures puis tools/export_shots.py)
"""
import re
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_mockups as mm  # noqa: E402

REPO = Path(__file__).resolve().parent.parent
SITE = REPO / "site"
WIDTH = 1600  # largeur des captures sur le site (les maquettes font 2280)

# persos des maquettes (ceux du joueur) » persos inventés, même classe ; nom complet d'abord, puis le prénom seul
NAMES = [
    ("Bière Bénite", "Aube Lumière"), ("Arsène Lupink", "Félix Ombrelame"), ("Prêt Asoigner", "Clémence Douce"),
    ("Satan Lespieds", "Morgane Cendrée"), ("Lapine Desbois", "Sauge Vivace"), ("Lapine Agile", "Sauge Vivace"),
    ("Chouf Maurice", "Basile Givre"), ("Chouf Lambic", "Basile Givre"), ("Nestor Grospaf", "Hector Brasier"),
    ("Marryk Nurribit", "Ilda Pierrefeu"), ("Cerf Pillière", "Ronce Sauvage"), ("Brute Épaisse", "Gaspard Rocroi"),
    ("Orage Grondant", "Nuée Lointaine"),
]
FIRST = [(a.split()[0], b.split()[0]) for a, b in NAMES]
PATTERNS = [(re.compile(r"\b" + re.escape(a) + r"\b"), b) for a, b in NAMES + FIRST]
# anciennes phrases d'aide (règle 0.3.31) et notes de maquette
SKIP = ("Survol : ", "Clic sur un talent", "Clic droit : oublier", "carte de la zone (lue", "onglet Zones",
        "ONGLET ZONES")


def rename(s):
    if not isinstance(s, str):
        return s
    for pat, new in PATTERNS:
        s = pat.sub(new, s)
    return s


def patch():
    text, width, label = mm.Canvas.text, mm.Canvas.width, mm.Canvas.label

    def t(self, xy, s, *a, **k):
        if isinstance(s, str) and s.startswith(SKIP):
            return None
        return text(self, xy, rename(s), *a, **k)

    def w(self, s, *a, **k):
        return width(self, rename(s), *a, **k)

    def lab(self, xy, s, *a, **k):
        if isinstance(s, str) and s.startswith(SKIP):
            return 0
        return label(self, xy, rename(s), *a, **k)
    mm.Canvas.text, mm.Canvas.width, mm.Canvas.label = t, w, lab


SHOTS = {
    "personnages": mm.mockup_characters,
    "quetes": mm.mockup_quests_a,
    "metiers": lambda: mm.mockup_professions(),
    "tresor": mm.mockup_treasure,
}


def main() -> int:
    patch()
    (SITE / "img").mkdir(parents=True, exist_ok=True)
    for name, fn in (SHOTS.items() if "--maquettes" in sys.argv else ()):
        img = fn().convert("RGB")
        img = img.resize((WIDTH, round(img.height * WIDTH / img.width)), mm.Image.LANCZOS)
        out = SITE / "img" / f"{name}.png"
        img.save(out, optimize=True)
        print(out, f"{out.stat().st_size // 1024} Ko")
    logo = mm.Image.open(REPO / "Hydre" / "Media" / "Textures" / "Logo128.tga").convert("RGBA")
    logo.save(SITE / "img" / "logo.png", optimize=True)
    logo.resize((64, 64), mm.Image.LANCZOS).save(SITE / "favicon.png", optimize=True)
    fonts = SITE / "fonts"
    fonts.mkdir(exist_ok=True)
    for f in ("Inter-Light.ttf", "Inter-Regular.ttf", "Inter-Medium.ttf", "OFL.txt"):
        shutil.copy2(REPO / "Hydre" / "Media" / "Fonts" / f, fonts / f)
    print(fonts, "polices copiées")
    return 0


if __name__ == "__main__":
    sys.exit(main())
