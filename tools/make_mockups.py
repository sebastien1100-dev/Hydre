"""Dessine les maquettes des écrans d'Hydre, au format de docs/maquette-reference.png (2280 x 1360, échelle 2x).

Usage : python tools/make_mockups.py
Écrit docs/maquette-modules.png, docs/maquette-reglages.png et docs/maquette-personnages.png. Dépend seulement de Pillow et de la police Inter
fournie avec l'addon.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

REPO = Path(__file__).resolve().parent.parent
FONTS = REPO / "Hydre" / "Media" / "Fonts"
DOCS = REPO / "docs"
W, H = 2280, 1360
SS = 2  # suréchantillonnage des formes (bords lisses)

C = {
    "outer": "#060607", "bg": "#1a1b1d", "edge": "#292a2e", "line": "#242427", "line2": "#292a2e",
    "tile": "#252629", "white": "#ffffff", "text": "#d9dbe0", "text2": "#8e9097", "text3": "#7a7c83",
    "label": "#696b72", "accent": "#8fdcd2", "gold": "#f3d98b", "silver": "#d5d9df", "gain": "#a8e0b4",
    "daily": "#c6b8f5", "copper": "#e6b596", "hover": "#202124", "tip": "#141517",
    "WARRIOR": "#e8cfae", "PALADIN": "#f6b8d1", "HUNTER": "#c7e3a3", "ROGUE": "#f4eca0", "PRIEST": "#ece9e2",
    "SHAMAN": "#9cc8f5", "MAGE": "#a6e3e9", "WARLOCK": "#c6b8f5", "DRUID": "#ffc89a",
}


def font(weight, size):
    return ImageFont.truetype(str(FONTS / f"Inter-{weight}.ttf"), size)


def rgb(name):
    h = C.get(name, name).lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


class Canvas:
    def __init__(self):
        self.img = Image.new("RGB", (W, H), rgb("outer"))
        self.d = ImageDraw.Draw(self.img)

    # ---- texte
    def text(self, xy, s, size=24, color="text", weight="Regular", anchor="ls"):
        self.d.text(xy, s, font=font(weight, size), fill=rgb(color), anchor=anchor)

    def width(self, s, size=24, weight="Regular"):
        return self.d.textlength(s, font=font(weight, size))

    def label(self, xy, s, size=17, color="text2", track=0.32, right=False, upper=True):
        """Petites capitales espacées (upper=False : minuscules espacées, comme le pied de page)."""
        if upper:
            s = s.upper()
        f = font("Regular", size)
        gap = size * track
        total = sum(self.d.textlength(ch, font=f) for ch in s) + gap * (len(s) - 1)
        x, y = xy
        if right:
            x -= total
        for ch in s:
            self.d.text((x, y), ch, font=f, fill=rgb(color), anchor="ls")
            x += self.d.textlength(ch, font=f) + gap
        return total

    # ---- formes lisses (dessinées à 2x puis réduites, collées avec un masque)
    def shape(self, box, draw_fn, color, alpha=255):
        x0, y0, x1, y1 = [int(v) for v in box]
        w, h = (x1 - x0) * SS, (y1 - y0) * SS
        mask = Image.new("L", (w, h), 0)
        draw_fn(ImageDraw.Draw(mask), w, h)
        mask = mask.resize((x1 - x0, y1 - y0), Image.LANCZOS)
        if alpha < 255:
            mask = mask.point(lambda v: v * alpha // 255)
        self.img.paste(Image.new("RGB", mask.size, rgb(color)), (x0, y0), mask)

    def rrect(self, box, r, color, width=None, alpha=255):
        def fn(d, w, h):
            if width:
                d.rounded_rectangle((0, 0, w - 1, h - 1), r * SS, outline=255, width=int(width * SS))
            else:
                d.rounded_rectangle((0, 0, w - 1, h - 1), r * SS, fill=255)
        self.shape(box, fn, color, alpha)

    def dot(self, cx, cy, r, color):
        self.shape((cx - r, cy - r, cx + r + 1, cy + r + 1), lambda d, w, h: d.ellipse((0, 0, w - 1, h - 1), fill=255),
                   color)

    def hline(self, x0, x1, y, color="line"):
        self.d.line((x0, y, x1, y), fill=rgb(color), width=2)

    def faded_line(self, x0, x1, y, color="line2"):
        """Trait fin estompé sur les côtés."""
        r, g, b = rgb(color)
        br, bg_, bb = rgb("bg")
        n = x1 - x0
        for i in range(n):
            t = i / n
            a = min(t, 1 - t) * 2.2
            a = max(0.0, min(1.0, a)) * 1.6
            a = min(a, 1.0)
            col = (int(br + (r - br) * a), int(bg_ + (g - bg_) * a), int(bb + (b - bb) * a))
            self.d.line((x0 + i, y, x0 + i, y + 1), fill=col)

    def glow(self, cx, cy, radius, color, strength=0.35):
        size = radius * 2
        g = Image.new("L", (size, size), 0)
        px = g.load()
        for y in range(size):
            for x in range(size):
                rr = (((x - radius) ** 2 + (y - radius) ** 2) ** 0.5) / radius
                px[x, y] = int(255 * strength * (1 - rr * rr) ** 3) if rr < 1 else 0
        self.img.paste(Image.new("RGB", (size, size), rgb(color)), (cx - radius, cy - radius), g)

    def icon(self, name, x, y, size, color):
        """Texture blanche du jeu (Media/Textures), teintée."""
        tex = Image.open(REPO / "Hydre" / "Media" / "Textures" / f"{name}.tga").convert("RGBA")
        mask = tex.resize((size, size), Image.LANCZOS).getchannel("A")
        self.img.paste(Image.new("RGB", (size, size), rgb(color)), (x, y), mask)

    def logo(self, x, y, size):
        tex = Image.open(REPO / "Hydre" / "Media" / "Textures" / "Logo128.tga").convert("RGBA")
        tex = tex.resize((size, size), Image.LANCZOS)
        self.img.paste(tex, (x, y), tex)

    # ---- pièces d'interface
    def switch(self, x_right, cy, on, state_text=True):
        """Interrupteur plein : activé = piste turquoise, bouton blanc à droite, coche ;
        coupé = piste grise, bouton à gauche, petit trait. État écrit à gauche."""
        w, h, pad = 80, 42, 4
        x0, y0 = x_right - w, cy - h // 2
        track = Image.open(REPO / "Hydre" / "Media" / "Textures" / "Pill64.tga").convert("RGBA")
        mask = track.resize((w, h), Image.LANCZOS).getchannel("A")
        self.img.paste(Image.new("RGB", (w, h), rgb("accent" if on else "label")), (x0, y0), mask)
        k = h - 2 * pad
        kx = x_right - pad - k if on else x0 + pad
        self.dot(kx + k // 2, cy, k // 2, "white" if on else "text")
        if on:
            self.icon("Check32", x0 + 8, cy - 12, 24, "bg")
        else:
            self.icon("Dash32", x_right - 32, cy - 12, 24, "text")
        if state_text:
            self.text((x0 - 20, cy + 8), "Activé" if on else "Désactivé", 20, "text2" if on else "text3",
                      anchor="rs")

    def button(self, x_right, cy, s, primary=True):
        size = 22
        tw = self.width(s, size)
        w, h = tw + 56, 52
        x0 = x_right - w
        color = "accent" if primary else "text2"
        self.rrect((x0, cy - h // 2, x_right, cy + h // 2), 10, color if primary else "line2", width=2)
        self.text((x0 + w / 2, cy), s, size, color, anchor="mm")
        return x0

    def slider(self, x0, x1, cy, frac, value):
        """Curseur : piste fine grise, partie remplie turquoise, bouton rond blanc ;
        valeur dans une case encadrée à droite (on peut aussi y taper la valeur)."""
        self.rrect((x0, cy - 3, x1, cy + 3), 3, "label")
        xk = x0 + (x1 - x0) * frac
        self.rrect((x0, cy - 3, int(xk), cy + 3), 3, "accent")
        self.dot(int(xk), cy, 13, "white")
        bx0, bx1 = x1 + 32, x1 + 32 + 118
        self.rrect((bx0, cy - 24, bx1, cy + 24), 8, "tile")
        self.rrect((bx0, cy - 24, bx1, cy + 24), 8, "line2", width=2)
        self.text((bx1 - 18, cy + 8), value, 22, "text", anchor="rs")


# --------------------------------------------------------------------------- cadre commun
MENU = [
    [("Personnages", True), ("Trésor", True), ("Repaire", False)],
    [("Mue", True), ("Savoir-faire", True), ("Traques", True), ("Chaque jour", False)],
    [("Modules", True), ("Réglages", True)],
]
LEFT, TOP, RIGHT, BOTTOM = 40, 40, 2240, 1320
SIDE = 377
CX0, CX1 = 438, 2178  # colonne de contenu


DEFAULT_INGAME = ("ROGUE", "Arsène Lupink", "Voleur · niveau 13 · Forgefer · depuis 1 h 12")
DEFAULT_STATS = [
    (1218, "Trésor · 7 j", "1 284", "+22", "gain"),
    (1533, "Cette semaine", "6 h 40", "de jeu, 3 persos", "text2"),
    (1787, "Chaque jour", "3 / 8", "", "text2"),
    (2020, "Repos plein", "2 / 5", "Bière dans 2 h", "accent"),
]


def frame(cv, active, footer="v0.1.0  ·  5 personnages", reload_pending=False, ingame=DEFAULT_INGAME,
          stats=DEFAULT_STATS, spark=None):
    d = cv.d
    d.rectangle((LEFT, TOP, RIGHT, BOTTOM), fill=rgb("bg"), outline=rgb("edge"), width=2)
    d.line((SIDE, TOP, SIDE, BOTTOM), fill=rgb("line2"), width=2)

    cv.logo(78, 86, 52)
    cv.label((150, 122), "Hydre", size=26, color="text", track=0.55)

    y = 232
    for gi, group in enumerate(MENU):
        for name, shown in group:
            if not shown:
                continue  # module coupé : sa rubrique disparaît du menu
            is_active = name == active
            cv.text((78, y), name, 24, "white" if is_active else "text2")
            if is_active:
                cv.dot(int(78 + cv.width(name, 24) + 16), y - 8, 4, "accent")
            y += 52
        if gi < len(MENU) - 1:
            cv.faded_line(78, 330, y - 8)
            y += 52 - 8 + 6
    cv.label((78, 1272), footer, size=20, color="text2", track=0.1, upper=False)

    # bandeau du haut (rempli par le module Personnages)
    cls, who, what = ingame
    cv.glow(492, 140, 110, cls, 0.30)
    cv.rrect((438, 86, 546, 194), 22, "tile")
    cv.rrect((438, 86, 546, 194), 22, cls, width=2.5)
    cv.label((570, 114), "En jeu", 17)
    cv.text((570, 150), who, 32, cls)
    cv.text((570, 179), what, 20, "text2")
    for x, lab, big, sub, subc in stats:
        cv.label((x, 108), lab, 17)
        cv.text((x, 153), big, 44, "text", "Light")
        if sub:
            cv.text((x, 182), sub, 20, subc)
    gx = int(stats[0][0] + cv.width(stats[0][2], 44, "Light") + 14)
    cv.dot(gx, 141, 5, "gold")
    if spark:  # petite courbe de l'or sur 7 jours
        pts = [(gx + 24 + i * 108 / (len(spark) - 1), 154 - v * 26) for i, v in enumerate(spark)]
        cv.d.line(pts, fill=rgb("gain"), width=2, joint="curve")
    cv.hline(CX0, CX1, 227)

    # coin haut droit : recharger (turquoise si un changement attend un /reload) et fermer
    cv.icon("Reload32", 2142, 52, 26, "accent")
    cv.icon("Close32", 2192, 52, 26, "accent")
    if reload_pending:  # point : un changement attend un /reload
        cv.dot(2168, 54, 5, "accent")


def row_text(cv, y, title, desc, dim=False):
    cv.text((CX0, y), title, 26, "text2" if dim else "text")
    cv.text((CX0, y + 30), desc, 20, "text3" if dim else "text2")


# --------------------------------------------------------------------------- écran Modules
def mockup_modules():
    cv = Canvas()
    frame(cv, "Modules", reload_pending=True)
    cv.label((CX0, 286), "Module", 17)
    cv.label((CX1, 286), "État", 17, right=True)
    cv.hline(CX0, CX1, 307)

    modules = [
        ("Personnages", "Liste des persos du compte, or, inventaire, repos, métiers ; bandeau du haut.", True, False),
        ("Mue", "Montée de niveau : progression, repos, prochain palier.", True, False),
        ("Savoir-faire", "Métiers de tous les persos, recettes connues et manquantes.", True, False),
        ("Repaire", "Tri automatique des sacs et des banques.", False, True),
        ("Traques", "Toutes les quêtes du jeu, faites ou non, par perso.", True, False),
        ("Chaque jour", "Quêtes journalières du compte.", False, False),
    ]
    y = 360
    for name, desc, on, reload_ in modules:
        row_text(cv, y, name, desc, dim=not on)
        if reload_:
            tx = CX0 + cv.width(name, 26) + 22
            cv.rrect((tx, y - 24, tx + 118, y + 4), 6, "line2", width=2)
            cv.label((tx + 14, y - 3), "/reload", 15, "text3", track=0.18)
        cv.switch(CX1, y + 4, on)
        cv.hline(CX0, CX1, y + 60)
        y += 106

    # bandeau « à recharger » : n'apparaît que si un changement attend un /reload
    by = y + 40
    cv.dot(CX0 + 6, by + 1, 5, "accent")
    cv.text((CX0 + 26, by + 8), "Repaire sera coupé au prochain rechargement de l'interface.", 22, "text")
    cv.text((CX0 + 26, by + 38), "Pour recharger : la flèche marquée d'un point, en haut à droite (pas pendant un combat).", 20,
            "text3")

    cv.text((CX0, 1272), "Un module coupé ne charge rien et disparaît du menu. L'infobulle d'une rubrique donne "
            "toujours le mot clair.", 18, "text3")
    return cv.img


# --------------------------------------------------------------------------- écran Réglages
def mockup_settings():
    cv = Canvas()
    frame(cv, "Réglages")

    def section(y, title):
        cv.label((CX0, y), title, 17)
        cv.hline(CX0, CX1, y + 21)

    def row(y, title, desc):
        row_text(cv, y, title, desc)
        cv.hline(CX0, CX1, y + 60)

    SL0, SL1 = 1530, 2028
    section(286, "Affichage")
    row(360, "Taille du texte", "Minimum 10, pour rester lisible quand l'interface du jeu est réduite.")
    cv.slider(SL0, SL1, 364, (12 - 10) / (18 - 10), "12")
    row(466, "Échelle de la fenêtre", "Taille de la fenêtre Hydre, indépendante de l'interface du jeu.")
    cv.slider(SL0, SL1, 470, (1.0 - 0.6) / (1.4 - 0.6), "100 %")

    section(600, "Fenêtre")
    row(674, "Verrouiller la position", "Empêche de déplacer la fenêtre par erreur.")
    cv.switch(CX1, 678, False)
    row(780, "Remettre au centre", "Si la fenêtre est sortie de l'écran.")
    cv.button(CX1, 784, "Recentrer", primary=False)

    section(910, "Minicarte")
    row(984, "Bouton de minicarte", "Clic : ouvrir ou fermer Hydre. Glisser : le déplacer autour de la minicarte.")
    cv.switch(CX1, 988, True)

    cv.text((CX0, 1272), "Les réglages d'un module sont dans son propre écran, jamais ici.", 18, "text3")
    return cv.img


# --------------------------------------------------------------------------- écran Personnages (2.1)
def coin(cv, x_right, y, amount, kind):
    """Montant suivi d'une petite pièce (or, argent, cuivre)."""
    cv.dot(x_right - 6, y - 9, 6, kind)
    cv.text((x_right - 24, y), amount, 26, "text", anchor="rs")


def mockup_characters():
    cv = Canvas()
    frame(cv, "Personnages", footer="v0.2.0  ·  4 personnages",
          ingame=("ROGUE", "Arsène Lupink", "Voleur · niveau 17 · Marche de l'Ouest · depuis 42 min"),
          stats=[
              (1300, "Trésor · 7 j", "21", "+3 po 12 pa", "gain"),
              (1640, "Cette semaine", "9 h 20", "de jeu, 4 persos", "text2"),
              (1940, "Repos plein", "1 / 4", "Bière dans 2 j 3 h", "accent"),
          ],
          spark=[0.1, 0.15, 0.05, 0.4, 0.45, 0.7, 0.9])

    COL_MUE0, COL_MUE1, COL_PROF, COL_REST, COL_GOLD = 1090, 1330, 1470, 1990, CX1
    cv.label((CX0, 286), "Personnage", 17)
    cv.label((COL_MUE0, 286), "Niveau · XP", 17)
    cv.label((COL_PROF, 286), "Métiers", 17)
    cv.label((COL_REST, 286), "Repos", 17, right=True)
    cv.label((COL_GOLD, 286), "Or", 17, right=True)
    cv.hline(CX0, CX1, 307)

    # perso en jeu en premier, puis par niveau ; barre : XP du niveau en cours
    chars = [  # classe, nom, ligne 2, XP du niveau (0-1), métiers principaux, repos, or, pièce, en jeu
        ("ROGUE", "Arsène Lupink", "Voleur · niveau 17 · Marche de l'Ouest", 0.69, "Dépeçage 112 · Minage 53",
         "0 %", "2", "gold", True),
        ("PALADIN", "Bière Bénite", "Paladin · niveau 34 · Forgefer · il y a 3 h", 0.11, "Forge 96 · Minage 115",
         "67 %", "18", "gold", False),
        ("WARLOCK", "Satan Lespieds", "Démoniste · niveau 12 · Marche de l'Ouest · il y a 2 h", 0.71, None,
         "9 %", "22", "silver", False),
        ("PRIEST", "Prêt Asoigner", "Prêtre · niveau 2 · Hurlevent · il y a 1 h", 0.59, None, "plein", "3", "silver",
         False),
    ]
    y = 360
    for i, (cls, name, sub, mue, prof, rest, gold, kind, here) in enumerate(chars):
        if i == len(chars) - 1:  # ligne survolée
            cv.d.rectangle((CX0 - 18, y - 52, CX1 + 18, y + 52), fill=rgb("hover"))
        cv.rrect((CX0, y - 30, CX0 + 60, y + 30), 12, "tile")
        cv.rrect((CX0, y - 30, CX0 + 60, y + 30), 12, cls, width=2.5)
        cv.text((CX0 + 84, y - 2), name, 28, cls)
        cv.text((CX0 + 84, y + 28), sub, 20, "text2")
        if here:
            cv.label((CX0 + 84 + cv.width(name, 28) + 18, y - 6), "En jeu", 14, "text3")
        cv.rrect((COL_MUE0, y - 1, COL_MUE1, y + 2), 1, "line2")
        cv.rrect((COL_MUE0, y - 1, int(COL_MUE0 + (COL_MUE1 - COL_MUE0) * mue), y + 2), 1, cls)
        cv.text((COL_MUE1 + 20, y + 8), f"{round(mue * 100)} %", 20, "text3")
        cv.text((COL_PROF, y + 8), prof or "aucun connu", 22, "text2" if prof else "text3")
        cv.text((COL_REST, y + 8), rest, 24, "accent" if rest == "plein" else "text2", anchor="rs")
        coin(cv, COL_GOLD, y + 9, gold, kind)
        cv.hline(CX0, CX1, y + 53)
        y += 106

    # infobulle du perso survolé (sous la ligne)
    tx0, ty0, tx1 = 1090, 742, 1730
    lines = [
        ("Or", "0 po 3 pa 70 pc"), ("Joué", "4 h 33"), ("Niveau", "2 · 59 % · repos plein"),
        ("Sacs", "18 / 46 libres"), ("Banque", "34 / 150 libres"), ("Courrier", "8 lettres · expire dans 24 j"),
    ]
    ty1 = ty0 + 110 + len(lines) * 38 + 30 + 34 + 70
    cv.rrect((tx0, ty0, tx1, ty1), 10, "tip")
    cv.rrect((tx0, ty0, tx1, ty1), 10, "edge", width=2)
    cv.text((tx0 + 28, ty0 + 48), "Prêt Asoigner", 26, "PRIEST")
    cv.text((tx0 + 28, ty0 + 80), "Prêtre · Hurlevent · vu il y a 1 h", 19, "text2")
    yy = ty0 + 132
    for lab, val in lines:
        cv.label((tx0 + 28, yy), lab, 15)
        cv.text((tx0 + 190, yy), val, 20, "text")
        yy += 38
    cv.hline(tx0 + 28, tx1 - 28, yy - 14, "line2")
    yy += 20
    cv.label((tx0 + 28, yy), "Métiers", 15)
    cv.text((tx0 + 190, yy), "aucun connu", 20, "text3")
    cv.text((tx0 + 28, ty1 - 26), "Clic droit : oublier ce perso", 18, "text3")

    cv.text((CX0, 1272), "Survol : tout ce qu'Hydre sait du perso. Barre : XP du niveau en cours. Le perso en jeu est toujours en haut.", 18,
            "text3")
    return cv.img


def main() -> int:
    for name, fn in (("maquette-modules.png", mockup_modules), ("maquette-reglages.png", mockup_settings),
                     ("maquette-personnages.png", mockup_characters)):
        fn().save(DOCS / name)
        print(DOCS / name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
