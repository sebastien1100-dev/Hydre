"""Dessine les maquettes des écrans d'Hydre, au format de docs/maquette-reference.png (2280 x 1360, échelle 2x).

Usage : python tools/make_mockups.py
Écrit docs/maquette-modules.png, docs/maquette-reglages.png, docs/maquette-personnages.png, docs/maquette-tresor.png
et docs/maquette-inventaire.png. Dépend seulement de Pillow et de la police Inter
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
    "label": "#696b72", "accent": "#8fdcd2", "gold": "#f3d98b", "silver": "#d5d9df", "gain": "#a8e0b4", "loss": "#f19a9a",
    "daily": "#c6b8f5", "copper": "#e6b596", "hover": "#202124", "tip": "#141517",
    "WARRIOR": "#e8cfae", "PALADIN": "#f6b8d1", "HUNTER": "#c7e3a3", "ROGUE": "#f4eca0", "PRIEST": "#ece9e2",
    "SHAMAN": "#9cc8f5", "MAGE": "#a6e3e9", "WARLOCK": "#c6b8f5", "DRUID": "#ffa95e",
    # qualités des objets, adoucies : médiocre, commun, inhabituel, rare, épique
    "Q0": "#8e9097", "Q1": "#d9dbe0", "Q2": "#b9e4a0", "Q3": "#9cc8f5", "Q4": "#c6b8f5",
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

    coins = False  # True : vraies pièces (Coin64.tga) au lieu de ronds plats (maquettes à partir de 2.2)

    def coin(self, cx, cy, r, kind):
        """Pièce teintée (or, argent, cuivre) centrée sur (cx, cy) ; rond plat sur les anciennes maquettes."""
        if not self.coins:
            self.dot(cx, cy, r, kind)
            return
        size = int(r * 2 + 1)
        tex = Image.open(REPO / "Hydre" / "Media" / "Textures" / "Coin64.tga").convert("RGBA")
        tex = tex.resize((size, size), Image.LANCZOS)
        tint = Image.new("RGB", (size, size), rgb(kind))
        lum = tex.convert("L")
        shaded = tint.copy()
        px, lp = shaded.load(), lum.load()
        for y in range(size):
            for x in range(size):
                k = lp[x, y] / 255
                r0, g0, b0 = px[x, y]
                px[x, y] = (round(r0 * k), round(g0 * k), round(b0 * k))
        self.img.paste(shaded, (int(cx - size / 2), int(cy - size / 2)), tex.getchannel("A"))

    def logo(self, x, y, size, name="Logo128"):
        tex = Image.open(REPO / "Hydre" / "Media" / "Textures" / f"{name}.tga").convert("RGBA")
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
    [("Progression", True), ("Savoir-faire", True), ("Chaque jour", False)],
    [("Quêtes", True)],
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
          stats=DEFAULT_STATS, spark=None, menu=None):
    d = cv.d
    d.rectangle((LEFT, TOP, RIGHT, BOTTOM), fill=rgb("bg"), outline=rgb("edge"), width=2)
    d.line((SIDE, TOP, SIDE, BOTTOM), fill=rgb("line2"), width=2)

    cv.logo(78, 86, 52)
    cv.label((150, 122), "Hydre", size=26, color="text", track=0.55)

    y = 232
    menu = menu or MENU
    for gi, group in enumerate(menu):
        for name, shown in group:
            if not shown:
                continue  # module coupé : sa rubrique disparaît du menu
            is_active = name == active
            cv.text((78, y), name, 24, "white" if is_active else "text2")
            if is_active:
                cv.dot(int(78 + cv.width(name, 24) + 16), y - 8, 4, "accent")
            y += 52
        if gi < len(menu) - 1:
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
    cv.coin(gx + (6 if cv.coins else 0), 141, 9 if cv.coins else 5, "gold")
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
        ("Progression", "Montée de niveau : progression, repos, prochain palier.", True, False),
        ("Savoir-faire", "Métiers de tous les persos, recettes connues et manquantes.", True, False),
        ("Repaire", "Tri automatique des sacs et des banques.", False, True),
        ("Quêtes", "Toutes les quêtes du jeu, faites ou non, par perso.", True, False),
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
    cv.coin(x_right - (8 if cv.coins else 6), y - 9, 8 if cv.coins else 6, kind)
    cv.text((x_right - (30 if cv.coins else 24), y), amount, 26, "text", anchor="rs")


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

    COL_LVL0, COL_LVL1, COL_PROF, COL_REST, COL_GOLD = 1090, 1330, 1470, 1990, CX1
    cv.label((CX0, 286), "Personnage", 17)
    cv.label((COL_LVL0, 286), "Niveau · XP", 17)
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
    for i, (cls, name, sub, xpfrac, prof, rest, gold, kind, here) in enumerate(chars):
        if i == len(chars) - 1:  # ligne survolée
            cv.d.rectangle((CX0 - 18, y - 52, CX1 + 18, y + 52), fill=rgb("hover"))
        cv.rrect((CX0, y - 30, CX0 + 60, y + 30), 12, "tile")
        cv.rrect((CX0, y - 30, CX0 + 60, y + 30), 12, cls, width=2.5)
        cv.text((CX0 + 84, y - 2), name, 28, cls)
        cv.text((CX0 + 84, y + 28), sub, 20, "text2")
        if here:
            cv.label((CX0 + 84 + cv.width(name, 28) + 18, y - 6), "En jeu", 14, "text3")
        cv.rrect((COL_LVL0, y - 1, COL_LVL1, y + 2), 1, "line2")
        cv.rrect((COL_LVL0, y - 1, int(COL_LVL0 + (COL_LVL1 - COL_LVL0) * xpfrac), y + 2), 1, cls)
        cv.text((COL_LVL1 + 20, y + 8), f"{round(xpfrac * 100)} %", 20, "text3")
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


# --------------------------------------------------------------------------- écran Trésor (2.2)
def mockup_treasure():
    cv = Canvas()
    cv.coins = True
    frame(cv, "Trésor", footer="4 persos",
          ingame=("ROGUE", "Arsène Lupink", "niv. 18 · Hurlevent · depuis 1 h 05"),
          stats=[
              (1300, "Trésor · 7 j", "21", "+3 po 12 pa", "gain"),
              (1640, "Cette semaine", "9 h 20", "de jeu, 4 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 4", "Bière dans 2 j 3 h", "accent"),
          ],
          spark=[0.1, 0.15, 0.05, 0.4, 0.45, 0.7, 0.9])
    cv.label((150, 158), "v0.2.13", size=17, color="text2", track=0.3, upper=False)  # version sous le titre

    # trois repères + choix de la période
    def money(x, y, parts, size=44, weight="Light", color="text"):
        """« 21 [or] 51 [argent] » : chiffres suivis de leur pièce."""
        for value, kind in parts:
            cv.text((x, y), value, size, color, weight)
            x += cv.width(value, size, weight) + 12
            cv.coin(int(x + 14), int(y - size * 0.33), 11 if size > 30 else 8, kind)
            x += 44
        return x

    cv.label((CX0, 286), "Or du compte")
    money(CX0, 346, [("21", "gold"), ("51", "silver"), ("69", "copper")])
    cv.label((CX0 + 470, 286), "Sur 30 jours")
    cv.text((CX0 + 470, 346), "+8", 44, "gain", "Light")
    money(CX0 + 470, 346, [("+8", "gold"), ("40", "silver")], color="gain")
    cv.label((CX0 + 860, 286), "Au courrier")
    money(CX0 + 860, 346, [("1", "gold"), ("20", "silver")])
    cv.text((CX0 + 860, 380), "à retirer, chez 2 persos", 20, "text2")

    # période : 7 j · 30 j · 60 j (choisie en blanc, soulignée)
    px = CX1
    for name, on in reversed([("7 j", False), ("30 j", True), ("60 j", False)]):
        w = cv.width(name, 22)
        cv.text((px - w, 340), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 354, "text")
        px -= w + 36
    cv.label((px + 10, 340), "Période", right=True)

    # courbe de l'or du compte sur 30 jours
    G0, G1, GT, GB = CX0 + 110, CX1, 440, 760
    vals = [13.1, 13.1, 13.4, 13.0, 12.6, 12.6, 13.9, 14.2, 14.2, 14.8, 14.1, 14.1, 15.0, 15.6, 15.2, 15.2, 16.0, 16.4,
            16.1, 17.3, 17.0, 17.0, 17.8, 18.4, 18.2, 18.2, 18.9, 19.6, 20.1, 21.5]
    lo, hi = 12, 22
    for v in (12, 17, 22):  # repères horizontaux discrets
        y = GB - (v - lo) / (hi - lo) * (GB - GT)
        cv.d.line((G0, y, G1, y), fill=rgb("line"), width=2)
        cv.text((G0 - 30, y + 7), f"{v}", 18, "text2", anchor="rs")
        cv.coin(int(G0 - 14), int(y), 7, "gold")
    pts = [(G0 + i * (G1 - G0) / (len(vals) - 1), GB - (v - lo) / (hi - lo) * (GB - GT)) for i, v in enumerate(vals)]
    # léger voile sous la courbe
    veil = Image.new("L", (W, H), 0)
    ImageDraw.Draw(veil).polygon(pts + [(G1, GB), (G0, GB)], fill=26)
    cv.img.paste(Image.new("RGB", (W, H), rgb("gain")), (0, 0), veil)
    cv.d.line(pts, fill=rgb("gain"), width=3, joint="curve")
    for x, s in ((G0, "31/10"), ((G0 + G1) / 2, "15/11"), (G1, "aujourd'hui")):
        cv.text((x, GB + 34), s, 18, "text2", anchor="ms" if x != G1 else "rs")
    # point survolé : trait vertical, point, petite infobulle
    hx, hy = pts[19]
    cv.d.line((hx, GT - 10, hx, GB), fill=rgb("line2"), width=2)
    cv.dot(int(hx), int(hy), 7, "gain")
    tx0, ty0 = int(hx) - 360, int(hy) - 150
    cv.rrect((tx0, ty0, tx0 + 340, ty0 + 92), 8, "tile")
    cv.rrect((tx0, ty0, tx0 + 340, ty0 + 92), 8, "label", width=2)
    cv.text((tx0 + 20, ty0 + 36), "mer. 19/11", 20, "text2")
    cv.text((tx0 + 20, ty0 + 72), "17 po 30 pa  ·  +1 po 20 pa", 22, "text")

    # par perso
    cv.label((CX0, 870), "Par personnage")
    cv.label((CX0 + 820, 870), "Part du compte")
    cv.label((CX1 - 260, 870), "30 jours", right=True)
    cv.label((CX1, 870), "Or", right=True)
    cv.hline(CX0, CX1, 891)
    rows = [("PALADIN", "Bière Bénite", 0.87, "+6 po 10 pa", "gain", "18", "gold"),
            ("ROGUE", "Arsène Lupink", 0.09, "+1 po 85 pa", "gain", "1", "gold"),
            ("WARLOCK", "Satan Lespieds", 0.01, "+12 pa", "gain", "22", "silver"),
            ("PRIEST", "Prêt Asoigner", 0.002, "-4 pa", "text2", "3", "silver")]
    y = 940
    for cls, name, share, delta, dcol, amount, kind in rows:
        cv.rrect((CX0, y - 22, CX0 + 44, y + 22), 10, "tile")
        cv.rrect((CX0, y - 22, CX0 + 44, y + 22), 10, cls, width=2.5)
        cv.text((CX0 + 66, y + 9), name, 24, cls)
        cv.rrect((CX0 + 820, y - 1, CX0 + 1180, y + 2), 1, "line2")
        cv.rrect((CX0 + 820, y - 1, int(CX0 + 820 + max(3, 360 * share)), y + 2), 1, "gold")
        cv.text((CX0 + 1200, y + 8), f"{round(share * 100)} %", 20, "text2")
        cv.text((CX1 - 260, y + 8), delta, 22, dcol, anchor="rs")
        coin(cv, CX1, y + 9, amount, kind)
        cv.hline(CX0, CX1, y + 37)
        y += 74
    return cv.img


# --------------------------------------------------------------------------- écran Inventaire (2.3)
def mockup_inventory_pills():
    """2.3b : objets glissés dans le champ de recherche de l'Inventaire. Chaque objet devient une pastille (icône
    habillée à la couleur de qualité, nom, petite croix) ; la croix retire l'objet et la liste se met à jour tout
    de suite ; on peut encore taper après les pastilles (texte cherché en plus). Trop d'objets pour la largeur :
    pastille « +2 » (la liste des autres dans son infobulle). Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Inventaire", footer="9 persos",
          ingame=("DRUID", "Ronce Sauvage", "niv. 10 · Île de Zéphras · depuis 30 min"),
          stats=[
              (1300, "Trésor · 7 j", "15", "-6 po 16 pa", "loss"),
              (1640, "Cette semaine", "1 j 9 h", "de jeu, 9 perso(s)", "text2"),
              (1940, "Repos plein", "0 / 9", "Aube dans 2 j 0 h", "accent"),
          ],
          spark=[0.9, 0.9, 0.9, 0.9, 0.85, 0.3, 0.2],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True), ("Savoir-faire", True), ("Repaire", True)], [("Quêtes", True)]])

    # champ de recherche : pastilles des objets glissés, puis le texte tapé
    x0, x1, cy = CX0, CX0 + 1060, 290
    cv.rrect((x0, cy - 30, x1, cy + 30), 10, "tile")
    cv.rrect((x0, cy - 30, x1, cy + 30), 10, "accent", width=2)
    cv.d.ellipse((x0 + 22, cy - 14, x0 + 44, cy + 8), outline=rgb("text2"), width=3)
    cv.d.line((x0 + 41, cy + 5, x0 + 50, cy + 14), fill=rgb("text2"), width=3)
    px, hover_x = x0 + 66, x0
    pills = [("Cuir léger", "Q1", False), ("Étoffe de lin", "Q1", True), ("Anneau de zircon de la chasse", "Q2", False)]
    for name, q, hover in pills:
        tw = cv.width(name, 20)
        w = int(26 + 10 + tw + 14 + 18 + 14)
        cv.rrect((px, cy - 20, px + w, cy + 20), 20, "hover" if hover else "bg")
        cv.rrect((px, cy - 20, px + w, cy + 20), 20, "line2", width=2)
        cv.rrect((px + 8, cy - 13, px + 34, cy + 13), 6, "tile")
        cv.rrect((px + 8, cy - 13, px + 34, cy + 13), 6, q, width=2)
        cv.text((px + 44, cy + 8), name, 20, q)
        cx = px + 44 + tw + 18
        cv.icon("Close32", int(cx - 2), cy - 8, 16, "white" if hover else "text3")
        if hover:
            hover_x = int(cx)
        px += w + 10
    cv.rrect((px, cy - 20, px + 58, cy + 20), 20, "bg")
    cv.rrect((px, cy - 20, px + 58, cy + 20), 20, "line2", width=2)
    cv.text((px + 29, cy + 1), "+2", 19, "text2", anchor="mm")
    px += 72
    cv.d.line((px, cy - 14, px, cy + 14), fill=rgb("text"), width=2)  # curseur : on peut encore taper
    cv.icon("Close32", x1 - 44, cy - 11, 22, "text2")  # tout effacer
    # infobulle de la croix survolée
    tx, ty = hover_x - 30, cy + 34
    cv.rrect((tx, ty, tx + 290, ty + 40), 8, "tip")
    cv.rrect((tx, ty, tx + 290, ty + 40), 8, "label", width=2)
    cv.text((tx + 16, ty + 27), "Retirer de la recherche", 18, "text")

    # où chercher
    pxr = CX1
    for name, on in reversed([("Tout", True), ("Sacs", False), ("Banque", False), ("Porté", False),
                              ("Courrier", False)]):
        w = cv.width(name, 22)
        cv.text((pxr - w, cy + 8), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(pxr - w), int(pxr), cy + 22, "text")
        pxr -= w + 36

    COL_WHO = CX0 + 480
    COL_WHERE = 1440
    cv.label((CX0, 392), "5 objets · 5 recherchés")
    cv.label((COL_WHO, 392), "Chez qui")
    cv.label((COL_WHERE, 392), "Où")
    cv.label((CX1, 392), "Compte", right=True)
    cv.hline(CX0, CX1, 413)
    items = [
        ("Anneau de zircon de la chasse", "Q2", "1", [("HUNTER", "Sauge Vivace", "1")], ["porté"]),
        ("Cuir léger", "Q1", "86", [("ROGUE", "Félix Ombrelame", "46"), ("PALADIN", "Aube Lumière", "40")],
         ["sacs", "banque", "courrier"]),
        ("Étoffe de lin", "Q1", "52", [("PRIEST", "Clémence Douce", "40"), ("MAGE", "Basile Givre", "12")],
         ["sacs", "banque"]),
        ("Fil grossier", "Q1", "18", [("PRIEST", "Clémence Douce", "18")], ["banque"]),
        ("Pierre de foyer", "Q1", "9", [("DRUID", "Ronce Sauvage", "1"), ("PALADIN", "Aube Lumière", "1")],
         ["sacs"]),
    ]
    y = 462
    for name, q, total, owners, where in items:
        cv.rrect((CX0, y - 24, CX0 + 48, y + 24), 8, "tile")
        cv.rrect((CX0, y - 24, CX0 + 48, y + 24), 8, q, width=2.5)
        cv.text((CX0 + 72, y + 9), name, 24, q)
        x = COL_WHO
        for cls, who, n in owners:
            cv.text((x, y + 9), who, 22, cls)
            x += cv.width(who, 22) + 10
            cv.text((x, y + 9), n, 22, "text2")
            x += cv.width(n, 22) + 30
        px = COL_WHERE
        for lab in where:
            w = int(cv.width(lab, 19)) + 36
            cv.rrect((px, y - 17, px + w, y + 17), 17, "tile")
            cv.rrect((px, y - 17, px + w, y + 17), 17, "line2", width=2)
            cv.text((px + w / 2, y + 1), lab, 19, "text2", anchor="mm")
            px += w + 12
        cv.text((CX1, y + 10), total, 28, "text", anchor="rs")
        cv.hline(CX0, CX1, y + 46)
        y += 92
    return cv.img


def mockup_inventory():
    cv = Canvas()
    cv.coins = True
    frame(cv, "Inventaire", footer="4 persos",
          ingame=("ROGUE", "Arsène Lupink", "niv. 19 · Forêt d'Elwynn · depuis 1 h 12"),
          stats=[
              (1300, "Trésor · 7 j", "22", "+1 po 40 pa", "gain"),
              (1640, "Cette semaine", "6 h 46", "de jeu, 4 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 4", "Bière dans 5 j 9 h", "accent"),
          ],
          spark=[0.1, 0.15, 0.15, 0.3, 0.45, 0.5, 0.6],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Modules", True), ("Réglages", True)]])
    cv.label((150, 158), "v0.2.18", size=17, color="text2", track=0.3, upper=False)

    # champ de recherche (loupe, texte tapé, croix pour effacer)
    x0, x1, cy = CX0, CX0 + 820, 290
    cv.rrect((x0, cy - 30, x1, cy + 30), 10, "tile")
    cv.rrect((x0, cy - 30, x1, cy + 30), 10, "accent", width=2)  # champ actif : liseré turquoise
    cv.d.ellipse((x0 + 22, cy - 14, x0 + 44, cy + 8), outline=rgb("text2"), width=3)
    cv.d.line((x0 + 41, cy + 5, x0 + 50, cy + 14), fill=rgb("text2"), width=3)
    cv.text((x0 + 70, cy + 9), "cuir", 24, "text")
    cv.d.line((x0 + 70 + cv.width("cuir", 24) + 3, cy - 14, x0 + 70 + cv.width("cuir", 24) + 3, cy + 14),
              fill=rgb("text"), width=2)
    cv.icon("Close32", x1 - 44, cy - 11, 22, "text2")

    # où chercher : Tout · Sacs · Banque · Porté · Courrier (le choix en blanc, souligné)
    px = CX1
    for name, on in reversed([("Tout", True), ("Sacs", False), ("Banque", False), ("Porté", False),
                              ("Courrier", False)]):
        w = cv.width(name, 22)
        cv.text((px - w, cy + 8), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), cy + 22, "text")
        px -= w + 36
    cv.label((px + 10, cy + 8), "Où", right=True)

    # résultats : qui en a, puis une colonne par endroit (pastille avec la quantité, alignée sous son titre)
    COL_WHO = CX0 + 480
    # une place fixe par endroit : les pastilles d'un même endroit s'alignent d'une ligne à l'autre
    PLACES = [("Sacs", 1490), ("Banque", 1620), ("Porté", 1750), ("Courrier", 1890)]
    cv.label((CX0, 392), "6 objets · « cuir »")
    cv.label((COL_WHO, 392), "Chez qui")
    COL_WHERE = 1440
    cv.label((COL_WHERE, 392), "Où")
    cv.label((CX1, 392), "Compte", right=True)
    cv.hline(CX0, CX1, 413)
    items = [  # nom, qualité, total, [(classe, nom, n)], {endroit: quantité}
        ("Bottes en cuir renforcé", "Q2", "1", [("PALADIN", "Bière Bénite", "1")], {"Banque": "1"}),
        ("Cuir léger", "Q1", "86", [("ROGUE", "Arsène Lupink", "46"), ("PALADIN", "Bière Bénite", "40")],
         {"Sacs": "26", "Banque": "40", "Courrier": "20"}),
        ("Cuir moyen", "Q1", "34", [("ROGUE", "Arsène Lupink", "34")], {"Sacs": "34"}),
        ("Gants de cuir patiné", "Q2", "1", [("ROGUE", "Arsène Lupink", "1")], {"Porté": "1"}),
        ("Peau légère", "Q1", "12", [("ROGUE", "Arsène Lupink", "12")], {"Sacs": "12"}),
        ("Restes de cuir", "Q1", "57", [("ROGUE", "Arsène Lupink", "37"), ("WARLOCK", "Satan Lespieds", "20")],
         {"Sacs": "57"}),
    ]
    y = 462
    for i, (name, q, total, owners, where) in enumerate(items):
        if i == 1:  # ligne survolée
            cv.d.rectangle((CX0 - 18, y - 46, CX1 + 18, y + 46), fill=rgb("hover"))
        cv.rrect((CX0, y - 24, CX0 + 48, y + 24), 8, "tile")
        cv.rrect((CX0, y - 24, CX0 + 48, y + 24), 8, q, width=2.5)
        cv.text((CX0 + 72, y + 9), name, 24, q)
        x = COL_WHO
        for cls, who, n in owners:
            cv.text((x, y + 9), who, 22, cls)
            x += cv.width(who, 22) + 10
            cv.text((x, y + 9), n, 22, "text2")
            x += cv.width(n, 22) + 30
        px = COL_WHERE  # pastilles à la suite les unes des autres, la colonne commence au même endroit
        for lab, _ in PLACES:
            if where.get(lab):  # pastille : fond d'icône, fin liseré, nom de l'endroit (la quantité est dans l'infobulle)
                w = int(cv.width(lab.lower(), 19)) + 36
                cv.rrect((px, y - 17, px + w, y + 17), 17, "tile")
                cv.rrect((px, y - 17, px + w, y + 17), 17, "line2", width=2)
                cv.text((px + w / 2, y + 1), lab.lower(), 19, "text2", anchor="mm")
                px += w + 12
        cv.text((CX1, y + 10), total, 28, "text", anchor="rs")
        cv.hline(CX0, CX1, y + 46)
        y += 92

    cv.text((CX0, 1272), "Sans texte : tous les objets du compte, par nom. Majuscules et accents ignorés "
                         "(« etoffe » trouve « Étoffe »).", 18, "text3")
    return cv.img


# --------------------------------------------------------------------------- écran Progression : talents (3.1)
# Arbre du paladin relevé en jeu (/hydre talents, 0.3.0) : (colonne, rangée, rang, max) par arbre.
PALADIN_TREES = [
    ("Sacré", [(1, 0, 0, 5), (2, 0, 0, 5), (0, 1, 0, 3), (1, 1, 0, 2), (2, 1, 0, 5), (3, 1, 0, 2), (0, 2, 0, 1),
               (1, 2, 0, 5), (2, 2, 0, 2), (0, 3, 0, 2), (1, 3, 0, 2), (2, 3, 0, 1), (0, 4, 0, 2), (1, 4, 0, 1),
               (2, 4, 0, 2), (2, 5, 0, 5), (1, 6, 0, 1)]),
    ("Protection", [(1, 0, 0, 5), (2, 0, 0, 5), (0, 1, 0, 3), (1, 1, 0, 2), (3, 1, 0, 2), (0, 2, 0, 1), (1, 2, 0, 3),
                    (2, 2, 0, 2), (3, 2, 0, 5), (0, 3, 0, 1), (1, 3, 0, 3), (2, 3, 0, 5), (0, 4, 0, 2), (1, 4, 0, 1),
                    (2, 4, 0, 5), (2, 5, 0, 3), (1, 6, 0, 1)]),
    ("Vindicte", [(1, 0, 0, 5), (2, 0, 5, 5), (0, 1, 2, 2), (1, 1, 3, 3), (2, 1, 3, 3), (0, 2, 3, 3), (1, 2, 0, 2),
                  (2, 2, 1, 1), (3, 2, 1, 2), (0, 3, 0, 2), (1, 3, 1, 1), (3, 3, 3, 3), (0, 4, 0, 2), (1, 4, 0, 1),
                  (2, 4, 3, 3), (2, 5, 0, 5), (1, 6, 0, 1)]),
]
# talents du plan pas encore pris : (arbre, colonne, rangée) » rang visé
PALADIN_PLAN = {(2, 2, 5): 5, (2, 1, 2): 2, (2, 3, 2): 2, (2, 1, 6): 1}
PALADIN_NEXT = (2, 2, 5)


def mockup_progression(timeline=False):
    cv = Canvas()
    cv.coins = True
    frame(cv, "Progression", footer="9 persos",
          ingame=("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 12 min"),
          stats=[
              (1300, "Trésor · 7 j", "22", "+1 po 40 pa", "gain"),
              (1640, "Cette semaine", "7 h 45", "de jeu, 4 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 4", "Bière dans 5 j 7 h", "accent"),
          ],
          spark=[0.1, 0.15, 0.15, 0.3, 0.45, 0.5, 0.6],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True)],
                [("Modules", True), ("Réglages", True)]])
    cv.label((150, 158), "v0.3.2", size=17, color="text2", track=0.3, upper=False)

    # choix du perso : une icône de classe par perso (9 classes, ou plus de persos), le choisi en grand à côté
    x = CX0
    chars = ["PALADIN", "ROGUE", "WARLOCK", "PRIEST", "WARRIOR", "HUNTER", "MAGE", "SHAMAN", "DRUID"]
    for i, cls in enumerate(chars):
        on = i == 0
        cv.rrect((x, 266, x + 40, 306), 9, "tile")
        cv.rrect((x, 266, x + 40, 306), 9, cls, width=3 if on else 2)
        if on:
            cv.hline(x + 4, x + 36, 318, "text")
        x += 52
    cv.text((x + 20, 296), "Bière Bénite", 26, "PALADIN")
    cv.text((x + 26 + cv.width("Bière Bénite", 26), 296),
            "niv. 34 · 25 points, 0 libre" if not timeline else "aperçu au niv. 31 · 22 points sur 25", 20, "text2")
    px = CX1
    for name, on in reversed([("Talents", True), ("Maître", False), ("XP", False)]):
        w = cv.width(name, 22)
        cv.text((px - w, 296), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 312, "text")
        px -= w + 36

    # les trois arbres, en grand : 4 colonnes x 7 rangées au plus (toutes les classes y tiennent)
    TX, STEP, IC, TY, GAP = CX0, 92, 72, 410, 52
    TW = 3 * STEP + IC
    # curseur de niveau (timeline) : rang de chaque talent au niveau choisi (points pris aux niv. 32 à 34 retirés)
    AT = {(2, 3, 3): 1, (2, 2, 4): 2} if timeline else {}
    for t, (tname, nodes) in enumerate(PALADIN_TREES):
        x0 = TX + t * (TW + GAP)
        spent = sum(AT.get((t, n[0], n[1]), n[2]) for n in nodes)
        cv.label((x0, 376), tname)
        cv.text((x0 + TW, 378), str(spent), 24, "text" if spent else "text3", anchor="rs")
        for col, row, rank, mx in nodes:
            ix, iy = x0 + col * STEP, TY + row * STEP
            planned = PALADIN_PLAN.get((t, col, row)) if not timeline else None
            nxt = (t, col, row) == PALADIN_NEXT and not timeline
            later = (t, col, row) in AT  # points pris après le niveau choisi : « rang au niveau » » rang d'aujourd'hui
            if later:
                shown = AT[(t, col, row)]
                cv.rrect((ix, iy, ix + IC, iy + IC), 14, "#3a3b40" if shown else "tile")
                cv.rrect((ix, iy, ix + IC, iy + IC), 14, "PALADIN", width=3, alpha=255 if shown else 110)
                tag = f"{shown} » {rank}"
                tw = cv.width(tag, 18) + 14
                cv.rrect((ix + IC - tw + 8, iy + IC - 16, ix + IC + 8, iy + IC + 10), 7, "bg")
                cv.text((ix + IC + 1, iy + IC + 5), tag, 18, "text3", anchor="rs")
                continue
            if rank > 0:
                cv.rrect((ix, iy, ix + IC, iy + IC), 14, "#3a3b40")
                cv.rrect((ix, iy, ix + IC, iy + IC), 14, "PALADIN", width=3)
            else:
                cv.rrect((ix, iy, ix + IC, iy + IC), 14, "tile")
                cv.rrect((ix, iy, ix + IC, iy + IC), 14, "white" if nxt else ("text2" if planned else "line2"),
                         width=3 if nxt else 2)
            if rank > 0 or planned:
                tag = f"{rank}/{mx}" if not planned else f"{rank} » {planned}"
                tw = cv.width(tag, 18) + 14
                cv.rrect((ix + IC - tw + 8, iy + IC - 16, ix + IC + 8, iy + IC + 10), 7, "bg")
                cv.text((ix + IC + 1, iy + IC + 5), tag, 18,
                        ("gold" if rank == mx else "text") if not planned else "text2", anchor="rs")
    if timeline:
        # curseur sous les arbres : niveau 10 (premier point) à 34 (maintenant) ; un cran par point dépensé
        sy = 1104
        cv.label((CX0, sy - 30), "Points dépensés")
        cv.label((CX0 + 1144, sy - 30), "revenir à maintenant", right=True, color="text2", upper=False, size=19,
                 track=0)
        x0, x1 = CX0, CX0 + 1144 - 150
        for lvl in range(10, 35):
            tx = x0 + (x1 - x0) * (lvl - 10) / 24
            cv.d.line((int(tx), sy + 14, int(tx), sy + 20), fill=rgb("line2"), width=2)
        for lvl in (10, 20, 30, 34):
            tx = x0 + (x1 - x0) * (lvl - 10) / 24
            cv.text((int(tx), sy + 44), str(lvl), 16, "text3", anchor="ms")
        cv.slider(x0, x1, sy, 21 / 24, "niv. 31")
    # plans de la classe : une liste (le plan suivi en blanc, avec un point) ; survol : renommer, supprimer
    py = 1078 if not timeline else 1182
    cv.label((CX0, py), "Plans du paladin")
    cv.text((CX0 + 1144, py + 2), "+ nouveau plan", 20, "text2", anchor="rs")
    cv.hline(CX0, CX0 + 1144, py + 16)
    plans = [("Vindicte 2M", "31 étapes · niv. 10 à 40 · suivi par Bière Bénite", True, False),
             ("Tank", "18 étapes · niv. 10 à 27", False, not timeline),
             ("Soins en donjon", "12 étapes · niv. 10 à 21", False, False)]
    if timeline:
        plans = plans[:2]
    y = py + 50
    for name, sub, on, hover in plans:
        if hover:
            cv.d.rectangle((CX0 - 12, y - 22, CX0 + 1156, y + 18), fill=rgb("hover"))
        cv.text((CX0, y + 4), name, 22, "white" if on else "text")
        if on:
            cv.dot(int(CX0 + cv.width(name, 22) + 14), y - 4, 4, "accent")
        cv.text((CX0 + 330, y + 4), sub, 19, "text2")
        if hover:
            cv.text((CX0 + 1144, y + 4), "renommer   ·   supprimer", 19, "text2", anchor="rs")
        cv.hline(CX0, CX0 + 1144, y + 20)
        y += 42
    # colonne de droite : prochain talent, journal (deux lignes par étape), réglages
    RX = 1640
    cv.label((RX, 376), "Prochain talent")
    cv.rrect((RX, 402, RX + 56, 458), 11, "tile")
    cv.rrect((RX, 402, RX + 56, 458), 11, "white", width=3)
    cv.text((RX + 74, 426), "Champion de la lumière 1/5", 24, "text")
    cv.text((RX + 74, 454), "niv. 35 · Vindicte", 19, "text2")

    cv.label((RX, 520), "Journal")
    cv.label((CX1, 520), "10 à venir", right=True)
    cv.hline(RX, CX1, 538)
    rows = [  # talent, rang, ligne 2, état
        ("Champion de la lumière", "2/5", "niv. 36 · prévu", "plan"),
        ("Champion de la lumière", "1/5", "niv. 35 · prochain", "next"),
        ("Vengeance", "3/3", "niv. 34 · 29/11 · 2 j 4 h de jeu", "done"),
        ("Vengeance", "2/3", "niv. 33 · 27/11 · 2 j 1 h de jeu", "done"),
        ("Spécialisation Arme 2M", "3/3", "niv. 32 · 26/11 · 1 j 22 h", "done"),
        ("Sentence sacrée", "1/1", "niv. 31 · 25/11 · 1 j 20 h", "done"),
        ("Poursuite de la justice", "1/2", "niv. 30 · 24/11 · 1 j 17 h", "done"),
    ]
    if timeline:  # étapes après le niveau choisi : grisées ; repère « niv. 31 » à la place du curseur
        rows = [(n, r, sb, "undone" if st == "done" and (" 32 " in sb or " 33 " in sb or " 34 " in sb) else
                 ("plan" if st == "next" else st)) for n, r, sb, st in rows]
    y = 572
    for name, rank, sub, state in rows:
        if timeline and state == "done" and " 31 " in sub:
            y += 22
            cv.label((RX, y - 30), "au niv. 31", color="white")
            cv.hline(RX + 150, CX1, y - 37, "text2")
        col = {"plan": "text3", "next": "white", "done": "text", "undone": "text3"}[state]
        cv.rrect((RX, y - 16, RX + 36, y + 20), 8, "tile")
        cv.rrect((RX, y - 16, RX + 36, y + 20), 8, "PALADIN" if state == "done" else
                 ("white" if state == "next" else "line2"), width=2)
        cv.text((RX + 52, y + 2), name, 21, col)
        cv.text((RX + 52 + cv.width(name, 21) + 10, y + 2), rank, 19,
                "gold" if state == "done" and rank[0] == rank[-1] else "text2")
        cv.text((RX + 52, y + 28), sub, 17, "text2" if state == "done" else "text3")
        if state == "next":
            cv.hline(RX, CX1, y + 44, "line2")
        y += 66
    cv.text((RX, y + 4), "Avant Hydre : 20 points, avant le 29/11", 17, "text3")

    for i, label in enumerate(("Rappel au passage de niveau", "Placer les points tout seul")):
        yy = 1150 + i * 56
        cv.text((RX, yy + 7), label, 19, "text2")
        cv.switch(CX1, yy, i == 0, state_text=False)

    if not timeline:
        cv.text((CX0, 1272), "Clic sur un talent : l'ajouter au plan suivi · clic droit : retirer la dernière étape. "
                             "Clic sur un plan : le suivre. Un perso par icône en haut (survol : son nom).", 18, "text3")
    return cv.img


# --------------------------------------------------------------------------- Progression : maître de classe (3.2)
# Sorts relevés chez le maître du paladin (/hydre maitre, 0.3.0) : niveau » [(nom, rang, état)], prix d'un sort.
# état : "buy" à acheter, "skip" sauté par le joueur, "talent" sort d'un talent absent du plan (pas compté)
TRAINER_ROWS = [
    (34, 9900, [("Bénédiction de sagesse", "3", "buy"), ("Bouclier divin", "1", "buy"), ("Éclair lumineux", "3", "buy"),
                ("Sceau de fureur", "4", "skip"), ("Sceau de piété", "5", "buy")]),
    (36, 10800, [("Aura de résistance au Feu", "1", "buy"), ("Aura de vindicte", "3", "buy"), ("Exorcisme", "3", "buy"),
                 ("Frappe sacrée", "5", "buy"), ("Rédemption", "3", "skip")]),
    (38, 11700, [("Bénédiction de protection", "3", "buy"), ("Lumière sacrée", "6", "buy"),
                 ("Renvoi des morts-vivants", "2", "skip"), ("Sceau de sagesse", "1", "buy")]),
    (40, 13500, [("Armure en plaques", "", "buy"), ("Aura de dévotion", "5", "buy"), ("Aura de résistance à l'Ombre", "2", "skip"),
                 ("Bouclier sacré", "2", "talent"), ("Consécration", "3", "buy"), ("Horion sacré", "2", "talent"),
                 ("Marteau de la justice", "3", "buy"), ("Sceau d'autorité", "3", "buy"), ("Sceau de lumière", "2", "buy")]),
    (42, 14400, [("Bénédiction de puissance", "5", "buy"), ("Éclair lumineux", "4", "buy"), ("Épuration", "", "buy"),
                 ("Sceau de fureur", "5", "skip"), ("Sceau de piété", "6", "buy"), ("Sceau du Croisé", "5", "buy")]),
]


def money_text(cv, x_right, y, parts, size=22, color="text"):
    """« 3 [or] 40 [argent] » aligné à droite sur x_right (pièces Coin64)."""
    x = x_right
    for value, kind in reversed(parts):
        x -= 16
        cv.coin(int(x + 8), int(y - size * 0.33), 7, kind)
        x -= 6
        cv.text((x, y), value, size, color, anchor="rs")
        x -= cv.width(value, size) + 10


def spell_pill(cv, x, y, name, rank, state):
    label = name + (f" {rank}" if rank else "")
    w = int(cv.width(label, 19)) + 64
    dim = state != "buy"
    cv.rrect((x, y - 19, x + w, y + 19), 19, "tile")
    cv.rrect((x, y - 19, x + w, y + 19), 19, "PALADIN" if not dim else "line2", width=2)
    cv.rrect((x + 6, y - 13, x + 32, y + 13), 7, "#3a3b40" if not dim else "bg")
    cv.text((x + 42, y + 7), name, 19, "text" if not dim else "text3")
    if rank:
        cv.text((x + 42 + cv.width(name, 19) + 6, y + 7), rank, 19, "gold" if not dim else "text3")
    if state == "skip":  # sauté : barré d'un trait fin
        cv.d.line((x + 40, y, x + w - 14, y), fill=rgb("text3"), width=2)
    return w


def mockup_trainer():
    cv = Canvas()
    cv.coins = True
    frame(cv, "Progression", footer="9 persos",
          ingame=("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 12 min"),
          stats=[
              (1300, "Trésor · 7 j", "22", "+1 po 40 pa", "gain"),
              (1640, "Cette semaine", "7 h 45", "de jeu, 4 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 4", "Bière dans 5 j 7 h", "accent"),
          ],
          spark=[0.1, 0.15, 0.15, 0.3, 0.45, 0.5, 0.6],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True)],
                [("Modules", True), ("Réglages", True)]])
    cv.label((150, 158), "v0.3.20", size=17, color="text2", track=0.3, upper=False)

    # choix du perso et parties de Progression (Maître actif)
    x = CX0
    for i, cls in enumerate(["PALADIN", "ROGUE", "WARLOCK", "PRIEST", "WARRIOR", "HUNTER", "MAGE", "SHAMAN", "DRUID"]):
        cv.rrect((x, 266, x + 40, 306), 9, "tile")
        cv.rrect((x, 266, x + 40, 306), 9, cls, width=3 if i == 0 else 2)
        if i == 0:
            cv.hline(x + 4, x + 36, 318, "text")
        x += 52
    cv.text((x + 20, 296), "Bière Bénite", 26, "PALADIN")
    cv.text((x + 26 + cv.width("Bière Bénite", 26), 296), "niv. 34 · 22 po 17 pa", 20, "text2")
    px = CX1
    for name, on in reversed([("Talents", False), ("Maître", True), ("XP", False)]):
        w = cv.width(name, 22)
        cv.text((px - w, 296), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 312, "text")
        px -= w + 36

    # repères : à apprendre maintenant, tout ce qui reste (choisi), économie des sorts sautés
    def stat(x, label, parts, sub, color="text", subc="text2"):
        cv.label((x, 380), label)
        xx = x
        for value, kind in parts:
            cv.text((xx, 436), value, 44, color, "Light")
            xx += cv.width(value, 44, "Light") + 12
            cv.coin(int(xx + 10), int(436 - 15), 10, kind)
            xx += 40
        cv.text((x, 470), sub, 20, subc)
    stat(CX0, "Maintenant · niv. 34", [("3", "gold"), ("96", "silver")], "4 sorts à apprendre chez le maître", subc="accent")
    stat(CX0 + 560, "Jusqu'au niv. 60", [("142", "gold"), ("35", "silver")], "68 sorts choisis")
    stat(CX0 + 1120, "Économie", [("21", "gold"), ("60", "silver")], "14 sorts sautés", color="gain")

    # liste par niveau : sorts en pastilles, coût du niveau à droite
    cv.label((CX0, 560), "Par niveau")
    cv.label((CX1, 560), "Coût", right=True)
    cv.hline(CX0, CX1, 578)
    y = 622
    for lvl, price, spells in TRAINER_ROWS:
        now = lvl == 34
        if now:
            cv.d.rectangle((CX0 - 18, y - 32, CX1 + 18, y + 32), fill=rgb("hover"))
        cv.text((CX0, y + 8), f"niv. {lvl}", 22, "white" if now else "text2")
        if now:
            cv.dot(int(CX0 + cv.width(f"niv. {lvl}", 22) + 14), y, 4, "accent")
        x = CX0 + 150
        line_y = y
        for name, rank, state in spells:
            label = name + (f" {rank}" if rank else "")
            w = int(cv.width(label, 19)) + 64
            if x + w > CX1 - 220:
                x = CX0 + 150
                line_y += 50
            spell_pill(cv, x, line_y, name, rank, state)
            x += w + 12
        n = sum(1 for sp in spells if sp[2] == "buy")
        total = n * price
        money_text(cv, CX1, y + 8, [(str(total // 10000), "gold"), (str(total // 100 % 100), "silver")])
        y = line_y + 72
        cv.hline(CX0, CX1, y - 36)

    # réglages et aide
    cv.text((CX0, 1218), "Acheter tout seul les sorts choisis à l'ouverture du maître", 19, "text2")
    cv.switch(CX0 + 700, 1211, False, state_text=False)
    cv.text((CX0 + 860, 1218), "Rappel au passage de niveau : sorts à apprendre", 19, "text2")
    cv.switch(CX1, 1211, True, state_text=False)
    cv.text((CX0, 1272), "Clic sur un sort : le sauter (rangs suivants compris) ou le reprendre · Maj-clic : ce rang seul. "
                         "Choix gardés pour la classe. Sorts de talent : comptés seulement s'ils sont dans le plan.",
            18, "text3")
    return cv.img


def mockup_trainer_panel():
    """Panneau d'Hydre collé à la fenêtre du maître de classe (à sa droite)."""
    cv = Canvas()
    img_w, img_h = 1100, 1000
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    # la fenêtre du jeu (esquisse) à gauche
    cv.d.rectangle((20, 60, 420, 940), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((220, 120), "Maître de classe", 26, "#c8b48a", anchor="ms")
    cv.text((220, 160), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")
    # le panneau d'Hydre
    X0, Y0, X1, Y1 = 440, 60, 1060, 940
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 28, Y0 + 26, 40)
    cv.label((X0 + 84, Y0 + 54), "Hydre · à apprendre ici", 17)
    cv.text((X0 + 28, Y0 + 116), "Bière Bénite · niv. 34", 22, "PALADIN")
    cv.hline(X0 + 28, X1 - 28, Y0 + 140)
    rows = [("Bénédiction de sagesse", "3", True, "99 pa"), ("Bouclier divin", "1", True, "99 pa"),
            ("Éclair lumineux", "3", True, "99 pa"), ("Sceau de fureur", "4", False, "99 pa"),
            ("Sceau de piété", "5", True, "99 pa")]
    y = Y0 + 190
    for name, rank, on, cost in rows:
        # case à cocher
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "accent" if on else "tile")
        if on:
            cv.icon("Check32", X0 + 32, y - 12, 24, "bg")
        else:
            cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "label", width=2)
        cv.rrect((X0 + 76, y - 16, X0 + 108, y + 16), 7, "#3a3b40" if on else "tile")
        cv.text((X0 + 124, y + 8), name, 21, "text" if on else "text3")
        cv.text((X0 + 124 + cv.width(name, 21) + 8, y + 8), rank, 21, "gold" if on else "text3")
        cv.text((X1 - 28, y + 8), cost, 20, "text2" if on else "text3", anchor="rs")
        y += 54
    cv.hline(X0 + 28, X1 - 28, y - 18)
    cv.label((X0 + 28, y + 22), "Sélection")
    cv.text((X1 - 28, y + 24), "4 sorts · 3 po 96 pa", 21, "text", anchor="rs")
    cv.label((X0 + 28, y + 64), "Votre or")
    cv.text((X1 - 28, y + 66), "22 po 17 pa", 21, "text2", anchor="rs")
    # bouton principal
    by = y + 140
    cv.rrect((X0 + 28, by - 30, X1 - 28, by + 30), 10, "accent", width=2)
    cv.text(((X0 + X1) / 2, by), "Apprendre la sélection", 22, "accent", anchor="mm")
    cv.text((X0 + 28, by + 80), "Plus tard : 64 sorts choisis jusqu'au niv. 60", 18, "text3")
    cv.text((X0 + 28, by + 112), "Décoché = sauté (gardé pour la classe)", 18, "text3")
    cv.text((X0 + 28, Y1 - 36), "Acheter tout seul", 19, "text2")
    cv.switch(X1 - 28, Y1 - 44, False, state_text=False)
    return cv.img


def mockup_talents_panel():
    """Panneau d'Hydre collé à la fenêtre des talents du jeu (à sa droite) : prochain talent, placer, journal."""
    cv = Canvas()
    img_w, img_h = 1100, 1000
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    # la fenêtre du jeu (esquisse) à gauche
    cv.d.rectangle((20, 60, 420, 940), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((220, 120), "Talents", 26, "#c8b48a", anchor="ms")
    cv.text((220, 160), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")
    # le panneau d'Hydre
    X0, Y0, X1, Y1 = 440, 60, 1060, 940
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 28, Y0 + 26, 40)
    cv.label((X0 + 84, Y0 + 54), "Hydre · plan de talents", 17)
    cv.text((X0 + 28, Y0 + 116), "Ronce Vive · niv. 12", 22, "DRUID")
    cv.text((X1 - 28, Y0 + 116), "Plan 1 · 1 point libre", 19, "text2", anchor="rs")
    cv.hline(X0 + 28, X1 - 28, Y0 + 140)
    # prochain talent
    y = Y0 + 186
    cv.label((X0 + 28, y), "Prochain talent")
    cv.rrect((X0 + 28, y + 22, X0 + 84, y + 78), 11, "tile")
    cv.rrect((X0 + 28, y + 22, X0 + 84, y + 78), 11, "white", width=3)
    cv.text((X0 + 102, y + 46), "Férocité 3/5", 24, "text")
    cv.text((X0 + 102, y + 74), "niv. 12 · Combat farouche", 19, "text2")
    # bouton principal
    by = y + 132
    cv.rrect((X0 + 28, by - 28, X1 - 28, by + 28), 10, "accent", width=2)
    cv.text(((X0 + X1) / 2, by), "Placer le point", 22, "accent", anchor="mm")
    # journal
    y = by + 78
    cv.label((X0 + 28, y), "Journal")
    cv.label((X1 - 28, y), "49 à venir", right=True)
    cv.hline(X0 + 28, X1 - 28, y + 18)
    rows = [
        ("Férocité", "5/5", "niv. 14 · prévu", "plan"),
        ("Férocité", "4/5", "niv. 13 · prévu", "plan"),
        ("Férocité", "3/5", "niv. 12 · prochain", "next"),
        ("Férocité", "2/5", "niv. 11 · 03/12 · 5 h 53 de jeu", "done"),
        ("Férocité", "1/5", "niv. 10 · 02/12 · 4 h 32 de jeu", "done"),
    ]
    y += 52
    for name, rank, sub, state in rows:
        col = {"plan": "text3", "next": "white", "done": "text"}[state]
        cv.rrect((X0 + 28, y - 16, X0 + 64, y + 20), 8, "tile")
        cv.rrect((X0 + 28, y - 16, X0 + 64, y + 20), 8, "DRUID" if state == "done" else
                 ("white" if state == "next" else "line2"), width=2)
        cv.text((X0 + 80, y + 2), name, 21, col)
        cv.text((X0 + 80 + cv.width(name, 21) + 10, y + 2), rank, 19,
                "gold" if state == "done" and rank[0] == rank[-1] else "text2")
        cv.text((X0 + 80, y + 28), sub, 17, "text2" if state == "done" else "text3")
        if state == "next":
            cv.hline(X0 + 28, X1 - 28, y + 44, "line2")
        y += 66
    # réglage (le même que dans l'onglet Talents du Leveling)
    cv.hline(X0 + 28, X1 - 28, Y1 - 86)
    cv.text((X0 + 28, Y1 - 36), "Placer les points tout seul", 19, "text2")
    cv.switch(X1 - 28, Y1 - 44, False, state_text=False)
    return cv.img


def _mm_icon(cv, kind, cx, cy, r, color):
    """Icônes au trait du micro-menu (seront des textures blanches teintées, tools/make_textures.py)."""
    c = rgb(color)
    w = max(2, int(r / 6))
    d = cv.d
    if kind == "char":  # tête et épaules
        d.ellipse((cx - r * 0.38, cy - r * 0.95, cx + r * 0.38, cy - r * 0.19), outline=c, width=w)
        d.arc((cx - r * 0.85, cy - r * 0.05, cx + r * 0.85, cy + r * 1.6), 180, 360, fill=c, width=w)
    elif kind == "book":  # grimoire ouvert
        d.line((cx, cy - r * 0.6, cx, cy + r * 0.8), fill=c, width=w)
        d.polygon((cx, cy - r * 0.6, cx - r * 0.95, cy - r * 0.85, cx - r * 0.95, cy + r * 0.6, cx, cy + r * 0.8),
                  outline=c, width=w)
        d.polygon((cx, cy - r * 0.6, cx + r * 0.95, cy - r * 0.85, cx + r * 0.95, cy + r * 0.6, cx, cy + r * 0.8),
                  outline=c, width=w)
    elif kind == "talents":  # trois noeuds reliés
        pts = [(cx, cy - r * 0.7), (cx - r * 0.65, cy + r * 0.55), (cx + r * 0.65, cy + r * 0.55)]
        d.line((pts[0], pts[1]), fill=c, width=w)
        d.line((pts[0], pts[2]), fill=c, width=w)
        for x, y in pts:
            d.ellipse((x - r * 0.26, y - r * 0.26, x + r * 0.26, y + r * 0.26), fill=rgb("bg"), outline=c, width=w)
    elif kind == "quests":  # parchemin et point d'exclamation
        d.rounded_rectangle((cx - r * 0.7, cy - r * 0.9, cx + r * 0.7, cy + r * 0.9), r * 0.2, outline=c, width=w)
        d.line((cx, cy - r * 0.5, cx, cy + r * 0.2), fill=c, width=w + 1)
        d.ellipse((cx - w, cy + r * 0.45, cx + w, cy + r * 0.45 + 2 * w), fill=c)
    elif kind == "social":  # deux têtes
        for dx, k in ((-0.38, 0.85), (0.42, 0.7)):
            x = cx + dx * r
            d.ellipse((x - r * 0.28 * k / 0.85, cy - r * 0.8, x + r * 0.28 * k / 0.85, cy - r * 0.8 + r * 0.56 * k / 0.85),
                      outline=c, width=w)
            d.arc((x - r * 0.6 * k, cy - r * 0.05, x + r * 0.6 * k, cy + r * 1.3), 180, 360, fill=c, width=w)
    elif kind == "group":  # loupe
        d.ellipse((cx - r * 0.8, cy - r * 0.8, cx + r * 0.35, cy + r * 0.35), outline=c, width=w)
        d.line((cx + r * 0.22, cy + r * 0.22, cx + r * 0.85, cy + r * 0.85), fill=c, width=w + 1)
    elif kind == "map":  # carte pliée
        xs = [cx - r * 0.9, cx - r * 0.3, cx + r * 0.3, cx + r * 0.9]
        d.line(((xs[0], cy - r * 0.6), (xs[1], cy - r * 0.85), (xs[2], cy - r * 0.6), (xs[3], cy - r * 0.85),
                (xs[3], cy + r * 0.6), (xs[2], cy + r * 0.85), (xs[1], cy + r * 0.6), (xs[0], cy + r * 0.85),
                (xs[0], cy - r * 0.6)), fill=c, width=w)
        d.line((xs[1], cy - r * 0.85, xs[1], cy + r * 0.6), fill=c, width=w)
        d.line((xs[2], cy - r * 0.6, xs[2], cy + r * 0.85), fill=c, width=w)
    elif kind == "bags":  # sac
        d.rounded_rectangle((cx - r * 0.8, cy - r * 0.35, cx + r * 0.8, cy + r * 0.9), r * 0.3, outline=c, width=w)
        d.arc((cx - r * 0.45, cy - r * 0.95, cx + r * 0.45, cy - r * 0.05), 180, 360, fill=c, width=w)
    elif kind == "menu":  # trois traits
        for k in (-0.55, 0, 0.55):
            d.line((cx - r * 0.8, cy + k * r, cx + r * 0.8, cy + k * r), fill=c, width=w)


def _mm_icon2(cv, kind, cx, cy, r, color):
    """Icônes du micro-menu qui manquaient à _mm_icon : courrier, pierre de foyer, guilde, recharger."""
    c = rgb(color)
    w = max(2, int(r / 6))
    d = cv.d
    if kind == "mail":  # enveloppe
        d.rectangle((cx - r * 0.9, cy - r * 0.6, cx + r * 0.9, cy + r * 0.6), outline=c, width=w)
        d.line(((cx - r * 0.9, cy - r * 0.6), (cx, cy + r * 0.1), (cx + r * 0.9, cy - r * 0.6)), fill=c, width=w)
    elif kind == "hearth":  # pierre de foyer : galet et spirale
        d.line(((cx - r * 0.95, cy - r * 0.05), (cx, cy - r * 0.9), (cx + r * 0.95, cy - r * 0.05)), fill=c, width=w)
        d.line(((cx - r * 0.65, cy - r * 0.3), (cx - r * 0.65, cy + r * 0.85), (cx + r * 0.65, cy + r * 0.85),
                (cx + r * 0.65, cy - r * 0.3)), fill=c, width=w)
        d.rectangle((cx - r * 0.2, cy + r * 0.3, cx + r * 0.2, cy + r * 0.85), fill=c)
    elif kind == "guild":  # écu
        d.line(((cx - r * 0.75, cy - r * 0.85), (cx + r * 0.75, cy - r * 0.85), (cx + r * 0.75, cy + r * 0.05),
                (cx, cy + r * 0.95), (cx - r * 0.75, cy + r * 0.05), (cx - r * 0.75, cy - r * 0.85)), fill=c, width=w)
    elif kind == "reload":
        cv.icon("Reload32", int(cx - r), int(cy - r), int(2 * r), color)
    elif kind == "prof":  # marteau
        d.line((cx - r * 0.6, cy + r * 0.85, cx + r * 0.25, cy - r * 0.15), fill=c, width=w + 1)
        d.polygon(((cx - r * 0.05, cy - r * 0.75), (cx + r * 0.55, cy - r * 0.95), (cx + r * 0.95, cy - r * 0.35),
                   (cx + r * 0.35, cy - r * 0.15)), outline=c, width=w)
    elif kind == "help":  # point d'interrogation dans un rond
        d.ellipse((cx - r * 0.9, cy - r * 0.9, cx + r * 0.9, cy + r * 0.9), outline=c, width=w)
        cv.text((cx, cy + r * 0.05), "?", int(r * 1.15), color, weight="Medium", anchor="mm")
    else:
        _mm_icon(cv, kind, cx, cy, r, color)


MM_LEFT = [("hydre", "Hydre", None), ("char", "Personnage", None), ("book", "Grimoire", None),
           ("talents", "Talents", ("dot", "accent")), ("quests", "Quêtes", ("6", "gold")), ("map", "Carte", None)]
MM_RIGHT = [("mail", "Courrier", ("dot", "accent")), ("hearth", "Pierre de foyer", None), ("social", "Amis", ("3", "gain")),
            ("guild", "Guilde", ("12", "gain")), ("bags", "Sacs", ("12", "text2")), ("reload", "Recharger", None),
            ("menu", "Menu du jeu", None)]


def _mm_clock(cv, cx, cy, step, size, hover=False):
    w, h = step * 1.7, step * 0.82
    cv.rrect((cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2), h * 0.3, "bg")
    cv.rrect((cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2), h * 0.3, "label" if hover else "line2", width=2)
    cv.text((cx, cy), "21:47", size, "text", weight="Medium", anchor="mm")
    return w


def _micro_menu2(cv, cx, cy, step, r, hover=None, folded=False, size=None):
    """Micro-menu d'Hydre : l'heure au centre, raccourcis de chaque côté (une tuile sombre par groupe).
    Rend les centres des icônes { clé: x } et le nom de chacune."""
    size = size or int(step * 0.36)
    cw = _mm_clock(cv, cx, cy, step, size, hover == "clock")
    out = {}
    if folded:
        return out
    gap = step * 0.18
    h = step * 0.92
    for side, items in ((-1, MM_LEFT), (1, MM_RIGHT)):
        n = len(items)
        inner = cx + side * (cw / 2 + gap)
        outer = inner + side * (n * step + step * 0.2)
        x0, x1 = min(inner, outer), max(inner, outer)
        cv.rrect((x0, cy - h / 2, x1, cy + h / 2), h * 0.24, "bg")
        cv.rrect((x0, cy - h / 2, x1, cy + h / 2), h * 0.24, "line2", width=2)
        for i, (kind, _, mark) in enumerate(items):
            # de l'heure vers l'extérieur
            k = i if side == 1 else n - 1 - i
            icx = inner + side * (step * 0.1 + step * (k + 0.5))
            out[kind] = icx
            if hover == kind:
                cv.rrect((icx - step * 0.42, cy - step * 0.38, icx + step * 0.42, cy + step * 0.38), step * 0.12, "tile")
            if kind == "hydre":
                ls = int(r * 2.1)
                cv.logo(int(icx - ls / 2), int(cy - ls / 2), ls, name="Logo64")
            else:
                _mm_icon2(cv, kind, icx, cy, r, "white" if hover == kind else "text2")
            if mark:
                mx, my = icx + r * 0.85, cy - r * 0.8
                if mark[0] == "dot":
                    cv.dot(int(mx), int(my), max(3, int(r * 0.22)), mark[1])
                else:
                    cv.text((mx + r * 0.35, my + r * 0.25), mark[0], max(11, int(r * 0.7)), mark[1], weight="Medium",
                            anchor="ms")
    return out


def _mm_tip(cv, x0, y0, w, title, rows, foot=None, cols=None):
    """Infobulle d'Hydre : titre, lignes (gauche, droite, couleur gauche, couleur droite), pied."""
    h = 70 + len(rows) * 30 + (34 if foot else 0)
    cv.rrect((x0, y0, x0 + w, y0 + h), 8, "bg")
    cv.rrect((x0, y0, x0 + w, y0 + h), 8, "label", width=2)
    cv.text((x0 + 20, y0 + 36), title[0], 20, "text")
    if len(title) > 1:
        cv.text((x0 + w - 20, y0 + 36), title[1], 17, "text3", anchor="rs")
    y = y0 + 74
    for lt, rt, lc, rc in rows:
        cv.text((x0 + 20, y), lt, 17, lc)
        cv.text((x0 + w - 20, y), rt, 17, rc, anchor="rs")
        y += 30
    if foot:
        cv.text((x0 + 20, y + 6), foot, 15, "text3")
    return h


def mockup_micro_menu():
    """Micro-menu d'Hydre (maquette, 03/12/2026 ; idées reprises de WarbandKeeper, en plus simple) : l'heure au
    centre, les raccourcis de chaque côté, au survol de l'heure ou toujours. Boutons à nous qui ouvrent les fenêtres
    du jeu ; le micro-menu du jeu n'est pas touché. Place : mode édition."""
    W2, H2 = 1800, 1180
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.label((80, 64), "Micro-menu d'Hydre · agrandi")
    cv.hline(80, W2 - 80, 82)
    xs = _micro_menu2(cv, W2 / 2, 180, 92, 21, hover="talents", size=30)
    for kind, name, _ in MM_LEFT + MM_RIGHT:
        cv.text((xs[kind], 262), name, 15, "text2", anchor="ms")
    cv.text((W2 / 2, 262), "l'heure", 15, "text2", anchor="ms")
    notes = [
        ("Repères", "turquoise : point de talent à placer, courrier arrivé · or : quêtes finies à rendre · "
                    "vert : amis et guilde en ligne · gris : places libres"),
        ("Au repos", "l'heure seule ; survol de l'heure : les raccourcis s'ouvrent (ou toujours ouverts, réglage)"),
        ("Survol de l'heure", "images par seconde, latence (point vert, or ou rouge adouci), heure du royaume"),
        ("Réglages", "quels raccourcis, et de quel côté de l'heure ; place dans le mode édition"),
    ]
    y = 330
    for k, v in notes:
        cv.label((160, y), k)
        cv.text((460, y), v, 19, "text")
        y += 40
    # en jeu : en haut de l'écran
    GY = 520
    cv.d.rectangle((0, GY, W2, H2), fill=(52, 60, 48))
    cv.d.rectangle((0, GY, W2, GY + 330), fill=(74, 86, 98))
    cv.d.ellipse((-200, GY + 280, 900, H2 + 300), fill=(60, 70, 52))
    cv.d.ellipse((700, GY + 320, 2100, H2 + 300), fill=(66, 74, 54))
    cv.text((W2 / 2, H2 - 60), "(le jeu)", 22, "#9aa38f", anchor="ms")
    # au repos (à gauche, en petit) et ouvert au survol (au centre)
    cv.label((80, GY + 44), "Au repos", color="text")
    _micro_menu2(cv, 190, GY + 92, 50, 12, folded=True, size=17)
    cv.label((560, GY + 44), "Survol : ouvert, infobulle des amis", color="text")
    mx = _micro_menu2(cv, 1110, GY + 92, 50, 12, hover="social", size=17)
    _mm_tip(cv, int(mx["social"] - 60), GY + 128, 420, ("Amis", "3 en ligne"), [
        ("27  Ronce Vive", "Sombrivage", "DRUID", "text2"),
        ("41  Thalia Brisevent", "Strangleronce", "MAGE", "text2"),
        ("12  Bruno Pied-de-Fer", "Dun Morogh · absent", "WARRIOR", "text3"),
    ], foot="Clic : la liste d'amis du jeu")
    # survol de l'heure : performances
    _mm_tip(cv, 80, GY + 140, 330, ("21:47", "royaume 21:47"), [
        ("Images par seconde", "60", "text2", "text"),
        ("Latence", "48 ms", "text2", "gain"),
    ])
    return cv.img


def mockup_micro_menu_settings():
    """Réglages du micro-menu (maquette, 03/12/2026) : rubrique « Micro-menu » d'une nouvelle section du menu de
    gauche (module Interface). Raccourcis rangés sur la barre telle qu'à l'écran, masqués dessous ; affichage et
    repères. Aide dans les infobulles. Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Micro-menu", footer="9 persos",
          ingame=("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 42 min"),
          stats=[
              (1300, "Trésor · 7 j", "22", "+1 po 40 pa", "gain"),
              (1640, "Cette semaine", "7 h 45", "de jeu, 4 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 4", "Bière dans 5 j 7 h", "accent"),
          ],
          spark=[0.1, 0.15, 0.15, 0.3, 0.45, 0.5, 0.6],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True)],
                [("Quêtes", True)],
                [("Micro-menu", True)]])
    cv.label((150, 158), "v0.7.32", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    cv.text((CX0, 296), "Micro-menu", 26, "text")
    cv.text((CX0 + cv.width("Micro-menu", 26) + 16, 296), "réglages du compte, les mêmes pour tous les persos", 20,
            "text2")
    # raccourcis : la barre telle qu'à l'écran ; dessous, la ligne des raccourcis possibles ; glisser-déposer seulement
    cv.label((CX0, 370), "Raccourcis")
    cv.label((CX1, 370), "13 sur la barre · 4 possibles", right=True)
    cv.hline(CX0, CX1, 388)
    cv.rrect((CX0, 410, CX1, 560), 10, "outer")
    mid = (CX0 + CX1) / 2
    xs = _micro_menu2(cv, mid, 485, 96, 22, size=30)
    # glissé en cours : « Groupe » quitte la ligne du dessous, la place où il tombera est marquée sur la barre
    ix = (xs["map"] + 96 / 2 + 2)
    cv.d.line((ix, 448, ix, 522), fill=rgb("white"), width=3)
    gx, gy = ix + 30, 575
    cv.rrect((gx - 34, gy - 34, gx + 34, gy + 34), 12, "tile")
    cv.rrect((gx - 34, gy - 34, gx + 34, gy + 34), 12, "label", width=2)
    _mm_icon2(cv, "group", gx, gy, 20, "white")
    # ligne des raccourcis possibles (pas sur la barre)
    cv.label((CX0, 660), "Raccourcis possibles")
    cv.hline(CX0, CX1, 678)
    cv.rrect((CX0, 700, CX1, 800), 10, "outer")
    x = CX0 + 60
    for kind, name, ghost in (("group", "Groupe", True), ("prof", "Métiers", False), ("help", "Assistance", False),
                              ("gear", "Options du jeu", False)):
        if ghost:  # sa place, vide pendant le glissé
            cv.rrect((x - 28, 708, x + 28, 764), 10, "line2", width=2)
        elif kind == "gear":
            gear_icon(cv, x, 736, 16, "text2")
        else:
            _mm_icon2(cv, kind, x, 736, 20, "text2")
        cv.text((x, 790), name, 15, "text3" if ghost else "text2", anchor="ms")
        x += 150
    # affichage
    LX1 = CX0 + 760
    cv.label((CX0, 870), "Affichage")
    cv.hline(CX0, LX1, 888)
    rows = [("Afficher le micro-menu", None, True),
            ("Raccourcis toujours ouverts", "coupé : au survol de l'heure", False),
            ("Heure du royaume", "coupé : l'heure de l'ordinateur", False)]
    y = 888
    for title, sub, on in rows:
        if sub:
            cv.text((CX0, y + 46), title, 22, "text")
            cv.text((CX0, y + 76), sub, 18, "text2")
        else:
            cv.text((CX0, y + 58), title, 22, "text")
        cv.switch(LX1, y + 50, on, state_text=False)
        y += 100
        cv.hline(CX0, LX1, y)
    # repères
    RX0 = CX0 + 940
    cv.label((RX0, 870), "Repères")
    cv.hline(RX0, CX1, 888)
    rows = [("Points et nombres sur les icônes", "talents, courrier, quêtes, amis, guilde, sacs", True),
            ("Images par seconde et latence", "au survol de l'heure", True),
            ("Amis et guilde en ligne", "liste au survol de leur icône", True)]
    y = 888
    for title, sub, on in rows:
        cv.text((RX0, y + 46), title, 22, "text")
        cv.text((RX0, y + 76), sub, 18, "text2")
        cv.switch(CX1, y + 50, on, state_text=False)
        y += 100
        cv.hline(RX0, CX1, y)
    return cv.img


def mockup_trainer_bars():
    """3.2c : panneau du maître après un achat : anciens rangs sur les barres d'action, à remplacer."""
    cv = Canvas()
    img_w, img_h = 1100, 1000
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.d.rectangle((20, 60, 420, 940), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((220, 120), "Maître de classe", 26, "#c8b48a", anchor="ms")
    cv.text((220, 160), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")
    X0, Y0, X1, Y1 = 440, 60, 1060, 940
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 28, Y0 + 26, 40)
    cv.label((X0 + 84, Y0 + 54), "Hydre · à apprendre ici", 17)
    cv.text((X0 + 28, Y0 + 116), "Marryk Nurribit · niv. 6", 22, "MAGE")
    cv.hline(X0 + 28, X1 - 28, Y0 + 140)
    cv.text((X0 + 28, Y0 + 190), "Rien à apprendre ici pour l'instant.", 20, "text3")
    cv.hline(X0 + 28, X1 - 28, Y0 + 230)
    cv.label((X0 + 28, Y0 + 272), "Sélection")
    cv.text((X1 - 28, Y0 + 274), "0 sort", 21, "text2", anchor="rs")

    # barres d'action : anciens rangs encore posés
    y0 = Y0 + 360
    cv.label((X0 + 28, y0), "Barres d'action")
    cv.text((X1 - 28, y0 + 2), "1 ancien rang", 20, "gold", anchor="rs")
    cv.hline(X0 + 28, X1 - 28, y0 + 18)
    rows = [("Boule de feu", "1", "2", "barre 1, case 2")]
    y = y0 + 66
    for name, old, new, where in rows:
        cv.rrect((X0 + 28, y - 18, X0 + 64, y + 18), 8, "tile")
        cv.rrect((X0 + 28, y - 18, X0 + 64, y + 18), 8, "text2", width=2)
        cv.text((X0 + 80, y + 8), name, 21, "text")
        x = X0 + 80 + cv.width(name, 21) + 12
        cv.text((x, y + 8), f"rang {old}", 20, "text3")
        x += cv.width(f"rang {old}", 20) + 10
        cv.text((x, y + 8), "»", 20, "text2")
        x += cv.width("»", 20) + 10
        cv.text((x, y + 8), f"rang {new}", 20, "gold")
        cv.text((X1 - 28, y + 8), where, 18, "text3", anchor="rs")
        y += 56
    by = y + 40
    cv.rrect((X0 + 28, by - 30, X1 - 28, by + 30), 10, "accent", width=2)
    cv.text(((X0 + X1) / 2, by), "Remplacer sur les barres", 22, "accent", anchor="mm")

    cv.text((X0 + 28, Y1 - 92), "Remplacer tout seul les anciens rangs", 19, "text2")
    cv.switch(X1 - 28, Y1 - 100, False, state_text=False)
    cv.text((X0 + 28, Y1 - 36), "Acheter tout seul", 19, "text2")
    cv.switch(X1 - 28, Y1 - 44, False, state_text=False)
    return cv.img


# --------------------------------------------------------------------------- Progression : XP (3.3)
def mockup_xp():
    cv = Canvas()
    cv.coins = True
    frame(cv, "Progression", footer="9 persos",
          ingame=("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 42 min"),
          stats=[
              (1300, "Trésor · 7 j", "22", "+1 po 40 pa", "gain"),
              (1640, "Cette semaine", "7 h 45", "de jeu, 4 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 4", "Bière dans 5 j 7 h", "accent"),
          ],
          spark=[0.1, 0.15, 0.15, 0.3, 0.45, 0.5, 0.6],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True)],
                [("Modules", True), ("Réglages", True)]])
    cv.label((150, 158), "v0.3.27", size=17, color="text2", track=0.3, upper=False)

    # choix du perso et parties de Progression (XP actif)
    x = CX0
    for i, cls in enumerate(["PALADIN", "ROGUE", "WARLOCK", "PRIEST", "WARRIOR", "HUNTER", "MAGE", "SHAMAN", "DRUID"]):
        cv.rrect((x, 266, x + 40, 306), 9, "tile")
        cv.rrect((x, 266, x + 40, 306), 9, cls, width=3 if i == 0 else 2)
        if i == 0:
            cv.hline(x + 4, x + 36, 318, "text")
        x += 52
    cv.text((x + 20, 296), "Bière Bénite", 26, "PALADIN")
    cv.text((x + 26 + cv.width("Bière Bénite", 26), 296), "niv. 34 · 46 % du niveau", 20, "text2")
    px = CX1
    for name, on in reversed([("Talents", False), ("Maître", False), ("XP", True)]):
        w = cv.width(name, 22)
        cv.text((px - w, 296), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 312, "text")
        px -= w + 36

    # quatre repères
    stats = [
        (CX0, "XP par heure", "14 200", "sur les 7 derniers jours", "text2", "text"),
        (CX0 + 440, "Niveau 35 dans", "env. 1 h 20", "18 400 XP à faire", "text2", "text"),
        (CX0 + 880, "Cette séance", "+8 450", "XP en 42 min", "text2", "gain"),
        (CX0 + 1320, "Repos", "4 300", "XP doublées encore", "accent", "text"),
    ]
    for sx, lab, big, sub, subc, bigc in stats:
        cv.label((sx, 380), lab)
        cv.text((sx, 436), big, 44, bigc, "Light")
        cv.text((sx, 470), sub, 20, subc)
    # barre du niveau en cours (XP du niveau, part reposée en turquoise)
    cv.rrect((CX0, 506, CX1, 512), 3, "line2")
    cv.rrect((CX0, 506, int(CX0 + (CX1 - CX0) * 0.46), 512), 3, "PALADIN")
    cv.rrect((int(CX0 + (CX1 - CX0) * 0.46), 506, int(CX0 + (CX1 - CX0) * 0.57), 512), 3, "accent")

    # XP par jour (14 jours) : barres, passages de niveau marqués
    G0, G1, GT, GB = CX0, 1380, 600, 900
    cv.label((G0, 570), "XP par jour · 14 j")
    vals = [0.2, 0.0, 0.55, 0.7, 0.1, 0.0, 0.85, 0.6, 0.3, 0.95, 0.0, 0.4, 0.75, 0.5]
    lvls = {3: "31", 6: "32", 9: "33", 12: "34"}
    bw = (G1 - G0) / len(vals)
    for i, v in enumerate(vals):
        bx = G0 + i * bw + 8
        h = (GB - GT) * v
        if v > 0:
            cv.rrect((int(bx), int(GB - h), int(bx + bw - 16), GB), 4, "PALADIN" if i < len(vals) - 1 else "white")
        if i in lvls:
            cv.dot(int(bx + (bw - 16) / 2), int(GB - h - 22), 5, "accent")
            cv.text((bx + (bw - 16) / 2, GB - h - 38), lvls[i], 17, "accent", anchor="ms")
    cv.hline(G0, G1, GB + 2)
    for i, lab in ((0, "17/11"), (7, "24/11"), (13, "aujourd'hui")):
        cv.text((G0 + i * bw + 8 + (bw - 16) / 2, GB + 32), lab, 17, "text2", anchor="ms")
    cv.text((G0, 970), "Point turquoise : niveau gagné ce jour-là. Survol d'une barre : XP, temps de jeu, XP par heure.",
            17, "text3")

    # d'où vient l'XP (7 jours) : quêtes / monstres et le reste
    cv.label((G0, 1040), "D'où vient l'XP · 7 j")
    cv.rrect((G0, 1066, G1, 1078), 6, "line2")
    cv.rrect((G0, 1066, int(G0 + (G1 - G0) * 0.62), 1078), 6, "gold")
    cv.text((G0, 1114), "Quêtes 62 %", 20, "gold")
    cv.text((G0 + 260, 1114), "Monstres, découvertes et le reste 38 %", 20, "text2")

    # niveaux : date et temps de jeu de chaque niveau
    RX = 1460
    cv.label((RX, 570), "Niveaux")
    cv.label((CX1, 570), "Temps de jeu", right=True)
    cv.hline(RX, CX1, 588)
    rows = [("34", "29/11", "2 h 10"), ("33", "27/11", "1 h 55"), ("32", "26/11", "2 h 02"), ("31", "25/11", "1 h 41"),
            ("30", "24/11", "1 h 48"), ("29", "22/11", "1 h 37"), ("28", "21/11", "1 h 29")]
    y = 630
    for lvl, day, dur in rows:
        cv.text((RX, y), f"niv. {lvl}", 22, "text")
        cv.text((RX + 120, y), day, 20, "text2")
        cv.text((CX1, y), dur, 22, "text", anchor="rs")
        cv.hline(RX, CX1, y + 18)
        y += 52
    cv.text((RX, y + 6), "En moyenne : 1 h 49 par niveau", 19, "text2")
    cv.text((RX, y + 38), "Niveaux d'avant Hydre : temps inconnu", 17, "text3")

    return cv.img


def mockup_xp_account():
    """Onglet XP avec l'icône « Tout le compte » (avant les persos) : XP de tous les persos, à la couleur de leur classe."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Progression", footer="9 persos",
          ingame=("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 42 min"),
          stats=[
              (1300, "Trésor · 7 j", "22", "+1 po 40 pa", "gain"),
              (1640, "Cette semaine", "7 h 45", "de jeu, 4 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 4", "Bière dans 5 j 7 h", "accent"),
          ],
          spark=[0.1, 0.15, 0.15, 0.3, 0.45, 0.5, 0.6],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True)],
                [("Modules", True), ("Réglages", True)]])
    cv.label((150, 158), "v0.3.34", size=17, color="text2", track=0.3, upper=False)

    # icône « Tout le compte » (logo d'Hydre) avant les icônes des persos, puis un petit trait de séparation
    x = CX0
    cv.rrect((x, 266, x + 40, 306), 9, "tile")
    cv.rrect((x, 266, x + 40, 306), 9, "accent", width=3)
    tex = Image.open(REPO / "Hydre" / "Media" / "Textures" / "Necks64.tga").convert("RGBA").resize((28, 28), Image.LANCZOS)
    cv.img.paste(Image.new("RGB", (28, 28), rgb("accent")), (x + 6, 272), tex.getchannel("A"))
    cv.hline(x + 4, x + 36, 318, "text")
    x += 52
    cv.d.line((x - 2, 272, x - 2, 300), fill=rgb("line2"), width=2)
    x += 12
    for cls in ["PALADIN", "ROGUE", "WARLOCK", "PRIEST", "WARRIOR", "HUNTER", "MAGE", "SHAMAN", "DRUID"]:
        cv.rrect((x, 266, x + 40, 306), 9, "tile")
        cv.rrect((x, 266, x + 40, 306), 9, cls, width=2)
        x += 52
    cv.text((x + 20, 296), "Tout le compte", 26, "text")
    cv.text((x + 26 + cv.width("Tout le compte", 26), 296), "9 persos", 20, "text2")
    px = CX1
    for name, on in reversed([("Talents", False), ("Maître", False), ("XP", True)]):
        w = cv.width(name, 22)
        cv.text((px - w, 296), name, 22, "white" if on else ("text2" if name == "XP" else "text3"))
        if on:
            cv.hline(int(px - w), int(px), 312, "text")
        px -= w + 36

    # repères du compte
    stats = [
        (CX0, "XP par heure", "13 100", "tous les persos, 7 jours", "text2", "text"),
        (CX0 + 440, "XP · 7 j", "312 400", "sur 5 persos", "text2", "text"),
        (CX0 + 880, "Niveaux · 7 j", "9", "gagnés sur le compte", "text2", "text"),
        (CX0 + 1320, "Repos plein", "1 / 9", "Bière dans 5 j 7 h", "accent", "text"),
    ]
    for sx, lab, big, sub, subc, bigc in stats:
        cv.label((sx, 380), lab)
        cv.text((sx, 436), big, 44, bigc, "Light")
        cv.text((sx, 470), sub, 20, subc)

    # XP par jour : un morceau par perso, à la couleur de sa classe (jusqu'à 9 classes)
    G0, G1, GT, GB = CX0, 1380, 600, 900
    cv.label((G0, 570), "XP par jour · 14 j")
    days = [
        [("PALADIN", 0.20)], [], [("PALADIN", 0.35), ("WARLOCK", 0.20)], [("PALADIN", 0.40), ("ROGUE", 0.30)],
        [("PRIEST", 0.10)], [], [("PALADIN", 0.45), ("WARLOCK", 0.25), ("HUNTER", 0.15)],
        [("ROGUE", 0.30), ("MAGE", 0.30)], [("WARLOCK", 0.30)], [("PALADIN", 0.40), ("DRUID", 0.20), ("SHAMAN", 0.25)],
        [], [("WARRIOR", 0.40)], [("PALADIN", 0.35), ("WARLOCK", 0.30), ("PRIEST", 0.10)], [("WARLOCK", 0.50)],
    ]
    bw = (G1 - G0) / len(days)
    for i, parts in enumerate(days):
        bx = G0 + i * bw + 8
        y = GB
        for cls, v in parts:
            h = (GB - GT) * v
            cv.d.rectangle((int(bx), int(y - h) + 2, int(bx + bw - 16), int(y)), fill=rgb(cls))
            y -= h
    cv.hline(G0, G1, GB + 2)
    for i, lab in ((0, "17/11"), (7, "24/11"), (13, "aujourd'hui")):
        cv.text((G0 + i * bw + 8 + (bw - 16) / 2, GB + 32), lab, 17, "text2", anchor="ms")
    # d'où vient l'XP (compte)
    cv.label((G0, 1040), "D'où vient l'XP · 7 j")
    cv.rrect((G0, 1066, G1, 1078), 6, "line2")
    cv.rrect((G0, 1066, int(G0 + (G1 - G0) * 0.55), 1078), 6, "gold")
    cv.text((G0, 1114), "Quêtes 55 %", 20, "gold")
    cv.text((G0 + 260, 1114), "Monstres, découvertes et le reste 45 %", 20, "text2")

    # niveaux gagnés sur le compte (perso en couleur de classe)
    RX = 1460
    cv.label((RX, 570), "Niveaux")
    cv.label((CX1, 570), "Temps de jeu", right=True)
    cv.hline(RX, CX1, 588)
    rows = [("WARLOCK", "Satan Lespieds", "14", "30/11", "1 h 02"), ("PALADIN", "Bière Bénite", "34", "29/11", "2 h 10"),
            ("PRIEST", "Prêt Asoigner", "9", "28/11", "38 min"), ("PALADIN", "Bière Bénite", "33", "27/11", "1 h 55"),
            ("ROGUE", "Arsène Lupink", "20", "26/11", "1 h 12"), ("SHAMAN", "Nestor Grospaf", "6", "26/11", "21 min"),
            ("PALADIN", "Bière Bénite", "32", "26/11", "2 h 02")]
    y = 630
    for cls, name, lvl, day, dur in rows:
        cv.text((RX, y), name, 21, cls)
        cv.text((RX + 250, y), f"niv. {lvl}", 20, "text")
        cv.text((RX + 360, y), day, 19, "text2")
        cv.text((CX1, y), dur, 21, "text", anchor="rs")
        cv.hline(RX, CX1, y + 18)
        y += 52
    # survol (dessiné en dernier, par-dessus le reste) : d'une barre : le détail par perso
    hx = G0 + 9 * bw + 8 + (bw - 16) / 2
    tx0, ty0, tx1 = int(hx) + 40, 610, int(hx) + 440
    cv.rrect((tx0, ty0, tx1, ty0 + 200), 8, "tip")
    cv.rrect((tx0, ty0, tx1, ty0 + 200), 8, "label", width=2)
    cv.text((tx0 + 20, ty0 + 36), "mar. 26/11 · 21 400 XP", 20, "white")
    for k, (cls, name, xp) in enumerate((("PALADIN", "Bière Bénite", "10 200"), ("SHAMAN", "Nestor Grospaf", "6 300"),
                                          ("DRUID", "Cerf Pillière", "4 900"))):
        yy = ty0 + 80 + k * 38
        cv.d.rectangle((tx0 + 20, yy - 14, tx0 + 32, yy - 2), fill=rgb(cls))
        cv.text((tx0 + 44, yy), name, 20, cls)
        cv.text((tx1 - 20, yy), xp, 20, "text", anchor="rs")

    return cv.img


# --------------------------------------------------------------------------- Progression : démons et familiers (3.2b)
DEMONS = [  # démon, [(sort, rang, niveau, état)], prix total choisi
    ("Diablotin", [("Éclair de feu", "3", "18", "buy"), ("Pacte de sang", "2", "14", "learned"), ("Bouclier de feu", "1", "14", "buy"),
                   ("Éclair de feu", "4", "28", "buy"), ("Pacte de sang", "3", "26", "skip"), ("Bouclier de feu", "2", "24", "buy")]),
    ("Marcheur du Vide", [("Tourment", "2", "20", "buy"), ("Sacrifice", "1", "16", "buy"), ("Consumer les ombres", "1", "18", "buy"),
                          ("Souffrance", "1", "24", "skip")]),
    ("Succube", [("Fouet de la douleur", "2", "28", "buy"), ("Séduction", "1", "26", "buy"), ("Invisibilité adoucie", "1", "32", "buy")]),
    ("Chasseur corrompu", [("Dévorer la magie", "2", "38", "buy"), ("Verrou magique", "1", "36", "buy"),
                           ("Paranoïa", "1", "42", "buy")]),
]


def mockup_demons():
    cv = Canvas()
    cv.coins = True
    frame(cv, "Progression", footer="9 persos",
          ingame=("WARLOCK", "Satan Lespieds", "niv. 14 · Hurlevent · depuis 20 min"),
          stats=[
              (1300, "Trésor · 7 j", "21", "sans changement", "text2"),
              (1640, "Cette semaine", "10 h 21", "de jeu, 8 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 8", "Lapine dans 3 j 5 h", "accent"),
          ],
          spark=[0.4, 0.4, 0.4, 0.4, 0.4, 0.4, 0.4],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True)],
                [("Modules", True), ("Réglages", True)]])
    cv.label((150, 158), "v0.3.36", size=17, color="text2", track=0.3, upper=False)

    # icônes : compte puis persos (le démoniste choisi)
    x = CX0
    cv.rrect((x, 266, x + 40, 306), 9, "tile")
    cv.rrect((x, 266, x + 40, 306), 9, "accent", width=2)
    x += 64
    for i, cls in enumerate(["PALADIN", "ROGUE", "WARLOCK", "PRIEST", "WARRIOR", "HUNTER", "MAGE", "SHAMAN", "DRUID"]):
        cv.rrect((x, 266, x + 40, 306), 9, "tile")
        cv.rrect((x, 266, x + 40, 306), 9, cls, width=3 if cls == "WARLOCK" else 2)
        if cls == "WARLOCK":
            cv.hline(x + 4, x + 36, 318, "text")
        x += 52
    cv.text((x + 20, 296), "Satan Lespieds", 26, "WARLOCK")
    cv.text((x + 26 + cv.width("Satan Lespieds", 26), 296), "niv. 14 · 23 pa 89 pc", 20, "text2")
    px = CX1
    for name, on in reversed([("Talents", False), ("Maître", True), ("XP", False)]):
        w = cv.width(name, 22)
        cv.text((px - w, 296), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 312, "text")
        px -= w + 36

    # choix : sorts de la classe / démons (chasseur : « Familier »)
    xx = CX0
    for name, on in (("Sorts du démoniste", False), ("Démons", True)):
        cv.text((xx, 372), name, 22, "white" if on else "text2")
        if on:
            cv.hline(xx, int(xx + cv.width(name, 22)), 386, "text")
        xx += int(cv.width(name, 22) + 40)
    cv.text((CX1, 372), "Grimoires du maître des démons · relevés le 30/11", 18, "text3", anchor="rs")

    # repères
    def stat(x, label, parts, sub, color="text", subc="text2"):
        cv.label((x, 440), label)
        xx = x
        for value, kind in parts:
            cv.text((xx, 494), value, 44, color, "Light")
            xx += cv.width(value, 44, "Light") + 12
            cv.coin(int(xx + 10), int(494 - 15), 10, kind)
            xx += 40
        cv.text((x, 528), sub, 20, subc)
    stat(CX0, "Maintenant · niv. 14", [("9", "silver")], "1 grimoire à acheter", subc="accent")
    stat(CX0 + 560, "Jusqu'au niv. 60", [("38", "gold"), ("40", "silver")], "52 grimoires choisis")
    stat(CX0 + 1120, "Économie", [("4", "gold"), ("70", "silver")], "5 grimoires sautés", color="gain")

    # par démon : grimoires en pastilles (sort, rang, niveau requis), coût à droite
    cv.label((CX0, 610), "Par démon")
    cv.label((CX1, 610), "Coût", right=True)
    cv.hline(CX0, CX1, 628)
    y = 680
    for demon, spells in DEMONS:
        cv.rrect((CX0, y - 20, CX0 + 40, y + 20), 9, "tile")
        cv.rrect((CX0, y - 20, CX0 + 40, y + 20), 9, "WARLOCK", width=2)
        cv.text((CX0 + 56, y + 8), demon, 22, "text")
        x = CX0 + 300
        for name, rank, lvl, state in spells:
            label = f"{name} {rank}"
            w = int(cv.width(label, 19) + cv.width(f"niv. {lvl}", 16)) + 80
            if x + w > CX1 - 200:
                x = CX0 + 300
                y += 50
            dim = state != "buy"
            cv.rrect((x, y - 19, x + w, y + 19), 19, "tile")
            cv.rrect((x, y - 19, x + w, y + 19), 19, "line2" if dim else "WARLOCK", width=2)
            cv.text((x + 18, y + 7), name, 19, "text3" if dim else "text")
            cv.text((x + 18 + cv.width(name, 19) + 6, y + 7), rank, 19, "text3" if dim else "gold")
            cv.text((x + w - 16, y + 6), f"niv. {lvl}", 16, "text3", anchor="rs")
            if state == "skip":
                cv.d.line((x + 16, y, x + w - 70, y), fill=rgb("text3"), width=2)
            if state == "learned":
                cv.icon("Check32", int(x + w - 92), y - 11, 20, "accent")
            x += w + 12
        cv.text((CX1, y + 8), "4 po 20 pa" if demon == "Diablotin" else "8 po 10 pa", 22, "text", anchor="rs")
        cv.hline(CX0, CX1, y + 36)
        y += 84
    return cv.img


# --------------------------------------------------------------------------- Progression : dressage du familier (3.2d)
def mockup_beast():
    cv = Canvas()
    cv.coins = True
    frame(cv, "Progression", footer="8 persos",
          ingame=("HUNTER", "Lapine Desbois", "niv. 26 · Marche de l'Ouest · depuis 30 min"),
          stats=[
              (1300, "Trésor · 7 j", "21", "sans changement", "text2"),
              (1640, "Cette semaine", "10 h 21", "de jeu, 8 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 8", "Lapine dans 3 j 5 h", "accent"),
          ],
          spark=[0.4, 0.4, 0.4, 0.4, 0.4, 0.4, 0.4],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True)],
                [("Modules", True), ("Réglages", True)]])
    cv.label((150, 158), "v0.3.48", size=17, color="text2", track=0.3, upper=False)
    x = CX0
    for cls in ["PALADIN", "ROGUE", "WARLOCK", "PRIEST", "WARRIOR", "HUNTER", "MAGE", "SHAMAN"]:
        cv.rrect((x, 266, x + 40, 306), 9, "tile")
        cv.rrect((x, 266, x + 40, 306), 9, cls, width=3 if cls == "HUNTER" else 2)
        if cls == "HUNTER":
            cv.hline(x + 4, x + 36, 318, "text")
        x += 52
    cv.text((x + 20, 296), "Lapine Desbois", 26, "HUNTER")
    cv.text((x + 26 + cv.width("Lapine Desbois", 26), 296), "niv. 26 · 1 po 12 pa", 20, "text2")
    px = CX1
    for name, on in reversed([("Talents", False), ("Maître", True), ("XP", False)]):
        w = cv.width(name, 22)
        cv.text((px - w, 296), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 312, "text")
        px -= w + 36
    xx = CX0
    for name, on in (("Sorts du chasseur", False), ("Familier", True)):
        cv.text((xx, 372), name, 22, "white" if on else "text2")
        if on:
            cv.hline(xx, int(xx + cv.width(name, 22)), 386, "text")
        xx += int(cv.width(name, 22) + 40)
    cv.text((CX1, 372), "Dressage relevé le 30/11", 18, "text3", anchor="rs")

    # le familier, et les plans de familier (comme les plans de talents)
    cv.rrect((CX0, 420, CX0 + 64, 484), 14, "tile")
    cv.rrect((CX0, 420, CX0 + 64, 484), 14, "HUNTER", width=2)
    cv.text((CX0 + 84, 448), "Crocilisque", 28, "text")
    cv.text((CX0 + 84, 478), "niv. 25 · Meilleur ami (loyauté 6 / 6)", 20, "text2")
    cv.label((CX0 + 620, 432), "Plan du familier")
    xx = CX0 + 620
    for name, on in (("Plan 1", True), ("+ nouveau", False)):
        cv.text((xx, 474), name, 22, "white" if on else "text2")
        if on:
            cv.dot(int(xx + cv.width(name, 22) + 12), 466, 4, "accent")
            cv.hline(xx, int(xx + cv.width(name, 22)), 486, "text")
        xx += int(cv.width(name, 22) + 44)
    # points : plan / disponibles ; actives : 3 / 4
    cv.label((CX0 + 1180, 432), "Points du plan")
    cv.text((CX0 + 1180, 484), "118", 44, "text", "Light")
    cv.text((CX0 + 1180 + cv.width("118", 44, "Light") + 12, 484), "sur 125 · actives 3 / 4", 20, "text2")
    cv.rrect((CX0 + 1180, 500, CX1, 506), 3, "line2")
    cv.rrect((CX0 + 1180, 500, int(CX0 + 1180 + (CX1 - CX0 - 1180) * 118 / 125), 506), 3, "HUNTER")

    # techniques : rangs en pastilles ; état de chaque rang du plan
    L0, L1 = CX0, CX0 + 1060
    cv.label((L0, 570), "Techniques · clic : ajouter au plan")
    cv.hline(L0, L1, 588)
    # état : "pet" appris par le familier, "teach" à enseigner (connu du chasseur), "tame" à apprivoiser,
    #        "buy" à acheter (maître des familiers), "off" hors du plan
    techs = [
        ("Morsure", [("1", "1", "pet"), ("2", "4", "teach"), ("3", "7", "tame"), ("4", "10", "tame")]),
        ("Dérobade", [("1", "8", "off")]),
        ("Grondement", [("1", "0", "pet"), ("2", "0", "pet"), ("3", "0", "pet"), ("4", "0", "buy")]),
        ("Armure naturelle", [("1", "1", "teach"), ("2", "5", "teach"), ("3", "10", "teach"), ("4", "15", "teach")]),
        ("Endurance supérieure", [("1", "5", "teach"), ("2", "10", "teach"), ("3", "15", "teach"), ("4", "25", "off")]),
        ("Résistance au Feu", [("1", "5", "off")]),
    ]
    style = {"pet": ("HUNTER", "text", "gold"), "teach": ("white", "text", "text"), "tame": ("label", "text2", "text2"),
             "buy": ("gold", "text", "gold"), "off": ("line2", "text3", "text3")}
    y = 630
    for name, ranks in techs:
        cv.text((L0, y + 8), name, 22, "text")
        x = L0 + 300
        for rank, pts, state in ranks:
            border, tc, pc = style[state]
            w = 170
            cv.rrect((x, y - 17, x + w, y + 17), 17, "tile")
            cv.rrect((x, y - 17, x + w, y + 17), 17, border, width=2)
            cv.text((x + 16, y + 7), f"rang {rank}", 18, tc)
            cv.text((x + w - 14, y + 7), f"{pts} pt", 17, pc, anchor="rs")
            if state == "tame":  # à apprivoiser : petit trait en pointillés sous le rang
                for k in range(x + 16, x + 76, 10):
                    cv.d.line((k, y + 12, k + 5, y + 12), fill=rgb("text2"), width=2)
            x += w + 10
        cv.hline(L0, L1, y + 34)
        y += 66

    # à faire pour ce plan
    R0 = CX0 + 1140
    cv.label((R0, 570), "À faire pour ce plan")
    cv.hline(R0, CX1, 588)
    todo = [
        ("Apprivoiser", "une bête qui connaît Morsure rang 3 (familier niv. 24 et +)", "label"),
        ("Enseigner", "Morsure 2, Armure naturelle 1 à 4, Endurance supérieure 1 à 3 · 67 pt", "white"),
        ("Acheter", "Grondement 4 chez le maître des familiers · niv. 30 · 16 pa", "gold"),
    ]
    y = 640
    for verb, what, color in todo:
        cv.rrect((R0, y - 16, R0 + 16, y), 5, color, width=2)
        cv.text((R0 + 30, y), verb, 21, "text")
        yy = y + 30
        words, line = what.split(" "), ""
        for wd in words:
            if cv.width(line + " " + wd, 18) > CX1 - R0 - 30:
                cv.text((R0 + 30, yy), line.strip(), 18, "text2")
                yy += 26
                line = ""
            line += " " + wd
        cv.text((R0 + 30, yy), line.strip(), 18, "text2")
        if verb == "Apprivoiser":  # Forever Bestiary installé : ouvre sa fenêtre (bêtes qui enseignent ce rang)
            yy += 22
            bw = int(cv.width("Voir dans Forever Bestiary", 18)) + 40
            cv.rrect((R0 + 30, yy, R0 + 30 + bw, yy + 40), 8, "line2", width=2)
            cv.text((R0 + 30 + bw / 2, yy + 20), "Voir dans Forever Bestiary", 18, "text2", anchor="mm")
            yy += 40
        y = yy + 52
    return cv.img


# --------------------------------------------------------------------------- Savoir-faire : page des métiers (4.1)
def mockup_professions(mode="all"):
    cv = Canvas()
    cv.coins = True
    frame(cv, "Savoir-faire", footer="8 persos",
          ingame=("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 12 min"),
          stats=[
              (1300, "Trésor · 7 j", "21", "sans changement", "text2"),
              (1640, "Cette semaine", "13 h 35", "de jeu, 8 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 8", "Lapine dans 3 j 2 h", "accent"),
          ],
          spark=[0.4, 0.4, 0.4, 0.4, 0.4, 0.4, 0.4],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True), ("Savoir-faire", True)],
                [("Modules", True), ("Réglages", True)]])
    cv.label((150, 158), "v0.4.0", size=17, color="text2", track=0.3, upper=False)

    # colonne gauche : les métiers du compte
    L0, L1 = CX0, CX0 + 400
    cv.label((L0, 286), "Métiers du compte")
    cv.hline(L0, L1, 304)
    profs = [("Forge", "1 perso · 96", True), ("Minage", "3 persos · 115", False), ("Dépeçage", "3 persos · 163", False),
             ("Travail du cuir", "1 perso · 54", False), ("Couture", "1 perso · 75", False),
             ("Enchantement", "1 perso · 1", False), ("Cuisine", "aucun", False), ("Secourisme", "aucun", False),
             ("Pêche", "aucun", False), ("Alchimie", "aucun", False), ("Herboristerie", "aucun", False),
             ("Ingénierie", "aucun", False)]
    y = 346
    for name, sub, on in profs:
        none = sub == "aucun"
        if on:
            cv.d.rectangle((L0 - 14, y - 30, L1 + 8, y + 26), fill=rgb("hover"))
        cv.rrect((L0, y - 20, L0 + 40, y + 20), 9, "tile")
        cv.rrect((L0, y - 20, L0 + 40, y + 20), 9, "line2" if none else "text2", width=2)
        cv.text((L0 + 56, y + 2), name, 22, "white" if on else ("text3" if none else "text"))
        if on:
            cv.dot(int(L0 + 56 + cv.width(name, 22) + 14), y - 6, 4, "accent")
        cv.text((L1, y + 2), sub, 18, "text3" if none else "text2", anchor="rs")
        y += 64

    # à droite : le métier choisi
    R0 = CX0 + 480
    cv.rrect((R0, 270, R0 + 64, 334), 14, "tile")
    cv.rrect((R0, 270, R0 + 64, 334), 14, "text2", width=2)
    cv.text((R0 + 84, 304), "Forge", 32, "text")
    cv.text((R0 + 84, 330), "Métier principal · 112 recettes connues sur le compte", 19, "text2")

    # qui pratique ce métier : niveau, palier, barre
    cv.label((R0, 392), "Qui pratique")
    cv.hline(R0, CX1, 410)
    who = [("PALADIN", "Bière Bénite", 96, 150, "Compagnon", "palier suivant : Expert au niv. 125, chez le maître"),
           ("WARRIOR", "Chouf Maurice", 0, 0, "", "ne pratique pas · peut l'apprendre")]
    y = 450
    for cls, name, r, mx, tier, sub in who[:1]:
        cv.rrect((R0, y - 20, R0 + 40, y + 20), 9, "tile")
        cv.rrect((R0, y - 20, R0 + 40, y + 20), 9, cls, width=2)
        cv.text((R0 + 56, y + 2), name, 22, cls)
        cv.text((R0 + 56, y + 28), sub, 17, "text2")
        bx0, bx1 = R0 + 560, R0 + 980
        cv.rrect((bx0, y - 3, bx1, y + 3), 3, "line2")
        cv.rrect((bx0, y - 3, int(bx0 + (bx1 - bx0) * r / mx), y + 3), 3, cls)
        cv.text((bx1 + 20, y + 8), f"{r} / {mx}", 20, "text")
        cv.text((CX1, y + 8), tier, 19, "text2", anchor="rs")
        y += 70

    # recettes : recherche, filtres, liste avec qui la connaît (point de couleur = difficulté pour ce perso)
    cv.label((R0, 560), "Recettes")
    sx0, sx1 = R0 + 160, R0 + 760
    cv.rrect((sx0, 536, sx1, 580), 8, "tile")
    cv.rrect((sx0, 536, sx1, 580), 8, "line2", width=2)
    cv.text((sx0 + 20, 566), "Chercher une recette ou un objet", 19, "text3")
    px = CX1
    tabs = [("Toutes", mode == "all"), ("Font monter", False), ("Fabricables", mode == "craft")]
    for name, on in reversed(tabs):
        w = cv.width(name, 20)
        cv.text((px - w, 566), name, 20, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 578, "text")
        px -= w + 30
    cv.hline(R0, CX1, 600)
    if mode == "craft":
        craft_rows(cv, R0)
        return cv.img
    recipes = [
        ("Grande hache en bronze", "Q2", "niv. 115", [("PALADIN", "Bière", "orange")]),
        ("Ceinture en bronze patiné", "Q2", "niv. 105", [("PALADIN", "Bière", "yellow")]),
        ("Barre de bronze", "Q1", "niv. 65", [("PALADIN", "Bière", "green")]),
        ("Pierre à aiguiser grossière", "Q1", "niv. 65", [("PALADIN", "Bière", "grey")]),
        ("Gants en cuivre grossiers", "Q1", "niv. 20", [("PALADIN", "Bière", "grey")]),
    ]
    dot = {"orange": "#f2a46b", "yellow": "#f3d98b", "green": "#a8e0b4", "grey": "#7a7c83"}
    y = 640
    for name, q, lvl, who in recipes:
        cv.rrect((R0, y - 18, R0 + 36, y + 18), 8, "tile")
        cv.rrect((R0, y - 18, R0 + 36, y + 18), 8, q, width=2)
        cv.text((R0 + 52, y + 8), name, 21, q)
        cv.text((R0 + 560, y + 8), lvl, 18, "text3")
        x = R0 + 700
        for cls, pn, diff in who:
            cv.dot(x + 6, y + 1, 6, dot[diff])
            cv.text((x + 20, y + 8), pn, 19, cls)
            x += int(cv.width(pn, 19) + 50)
        cv.hline(R0, CX1, y + 30)
        y += 60
    return cv.img


def cart_icon(cv, x, y, size, color):
    """Panier au trait fin (x, y : coin haut gauche)."""
    k = size / 32
    w = max(2, int(2.4 * k))
    c = rgb(color)
    pts = [(2, 6), (7, 6), (11, 21), (26, 21), (29, 10), (9, 10)]
    cv.d.line([(x + px * k, y + py * k) for px, py in pts], fill=c, width=w, joint="curve")
    for cx in (13, 24):
        r = 2.4 * k
        cv.d.ellipse((x + cx * k - r, y + 26 * k - r, x + cx * k + r, y + 26 * k + r), fill=c)


def queue_icon(cv, x, y, size, color):
    """File de fabrication : trois traits (liste) et un triangle « lancer » (x, y : coin haut gauche)."""
    k = size / 32
    w = max(2, int(2.4 * k))
    c = rgb(color)
    for yy in (8, 16, 24):
        cv.d.line([(x + 2 * k, y + yy * k), (x + 16 * k, y + yy * k)], fill=c, width=w)
    cv.d.polygon([(x + 21 * k, y + 8 * k), (x + 30 * k, y + 16 * k), (x + 21 * k, y + 24 * k)], fill=c)


def gear_icon(cv, cx, cy, r, color):
    """Roue dentée au trait : anneau, 8 dents, trou au centre."""
    import math as _m
    c = rgb(color)
    w = max(2, int(r * 0.16))
    for k in range(8):
        a = k * _m.pi / 4
        x0, y0 = cx + _m.cos(a) * r * 0.72, cy + _m.sin(a) * r * 0.72
        x1, y1 = cx + _m.cos(a) * r * 1.0, cy + _m.sin(a) * r * 1.0
        cv.d.line((x0, y0, x1, y1), fill=c, width=int(w * 1.6))
    cv.d.ellipse((cx - r * 0.74, cy - r * 0.74, cx + r * 0.74, cy + r * 0.74), outline=c, width=w)
    cv.d.ellipse((cx - r * 0.28, cy - r * 0.28, cx + r * 0.28, cy + r * 0.28), outline=c, width=w)


def puzzle_icon(cv, cx, cy, r, color):
    """Pièce de puzzle au trait : carré, tenon rond en haut et à droite."""
    c = rgb(color)
    bg = rgb("bg")
    w = max(2, int(r * 0.16))
    x0, y0, x1, y1 = cx - r * 0.8, cy - r * 0.5, cx + r * 0.5, cy + r * 0.8
    cv.d.rounded_rectangle((x0, y0, x1, y1), radius=r * 0.12, outline=c, width=w)
    k = r * 0.3
    mx, my = (x0 + x1) / 2, (y0 + y1) / 2
    for (ex, ey) in ((mx, y0 - k * 0.55), (x1 + k * 0.55, my)):
        cv.d.ellipse((ex - k, ey - k, ex + k, ey + k), outline=c, width=w)
        cv.d.ellipse((ex - k + w, ey - k + w, ex + k - w, ey + k - w), fill=bg)


def grid_icon(cv, cx, cy, r, color):
    """Quatre petits carrés en grille."""
    c = rgb(color)
    w = max(2, int(r * 0.14))
    s = r * 0.62
    g = r * 0.2
    for dx in (-1, 1):
        for dy in (-1, 1):
            x0 = cx + (g / 2 if dx > 0 else -g / 2 - s)
            y0 = cy + (g / 2 if dy > 0 else -g / 2 - s)
            cv.d.rounded_rectangle((x0, y0, x0 + s, y0 + s), radius=s * 0.2, outline=c, width=w)


def toggles_icon(cv, cx, cy, r, color):
    """Deux interrupteurs empilés."""
    c = rgb(color)
    w = max(2, int(r * 0.14))
    for k, on in ((-1, True), (1, False)):
        yy = cy + k * r * 0.45
        cv.d.rounded_rectangle((cx - r * 0.85, yy - r * 0.3, cx + r * 0.85, yy + r * 0.3), radius=r * 0.3,
                               outline=c, width=w)
        bx = cx + r * 0.5 if on else cx - r * 0.5
        cv.d.ellipse((bx - r * 0.2, yy - r * 0.2, bx + r * 0.2, yy + r * 0.2), fill=c)


def mockup_menu_icons():
    """Menu de gauche : Modules et Réglages deviennent deux icônes en bas, à côté du nombre de persos.
    Turquoise : rubrique ouverte ; gris : sinon (blanches au survol) ; l'infobulle donne le mot clair.
    À droite : les trois idées pour l'icône Modules, à comparer (la pièce de puzzle est proposée)."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Réglages", footer="8 persos",
          ingame=("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 12 min"),
          stats=[
              (1300, "Trésor · 7 j", "21", "sans changement", "text2"),
              (1640, "Cette semaine", "13 h 35", "de jeu, 8 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 8", "Lapine dans 3 j 2 h", "accent"),
          ],
          spark=[0.4, 0.4, 0.4, 0.4, 0.4, 0.4, 0.4],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True), ("Savoir-faire", True)]])
    cv.label((150, 158), "v0.4.32", size=17, color="text2", track=0.3, upper=False)
    # bas du menu : « 8 persos » à gauche, Modules puis Réglages à droite (Réglages ouvert : turquoise)
    puzzle_icon(cv, 262, 1264, 16, "text2")
    gear_icon(cv, 318, 1264, 16, "accent")
    cv.dot(318, 1294, 3, "accent")

    # à droite : comparaison des idées
    X = CX0
    cv.label((X, 286), "Icônes du bas du menu")
    cv.hline(X, CX1, 304)
    rows = [
        ("Réglages", "roue dentée", gear_icon, True),
        ("Modules · idée 1 (proposée)", "pièce de puzzle : extensions, morceaux qu'on ajoute ou retire", puzzle_icon, True),
        ("Modules · idée 2", "quatre carrés : des blocs qu'on assemble (sobre, moins parlant)", grid_icon, False),
        ("Modules · idée 3", "deux interrupteurs : activer, couper (se confond avec les réglages)", toggles_icon, False),
    ]
    y = 380
    for title, desc, fn, pick in rows:
        # trois états : repos (gris), survol (blanc), ouvert (turquoise)
        for k, col in enumerate(("text2", "white", "accent")):
            fn(cv, X + 40 + k * 90, y, 22, col)
        cv.text((X + 320, y - 4), title, 24, "text" if pick else "text2")
        cv.text((X + 320, y + 28), desc, 19, "text3")
        cv.hline(X, CX1, y + 56)
        y += 120
    cv.text((X, y + 10), "repos · survol · ouvert", 18, "text3")
    return cv.img


def mockup_gather():
    """4.5 : métier de récolte (Minage, Herboristerie, Dépeçage, Pêche) dans la page Savoir-faire : à la place des
    recettes, « Où monter » pour le perso choisi dans « Qui pratique » (clic sur sa ligne) : zones conseillées pour
    son niveau, ressources de la zone avec leur couleur pour lui (orange, jaune, vert : font monter ; gris : plus),
    « confirmé » quand un perso du compte y a déjà récolté (relevé d'Hydre), sinon d'après la table d'Hydre."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Savoir-faire", footer="8 persos",
          ingame=("HUNTER", "Lapine Desbois", "niv. 31 · Les Paluns · depuis 40 min"),
          stats=[
              (1300, "Trésor · 7 j", "21", "sans changement", "text2"),
              (1640, "Cette semaine", "13 h 35", "de jeu, 8 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 8", "Lapine dans 3 j 2 h", "accent"),
          ],
          spark=[0.4, 0.4, 0.4, 0.4, 0.4, 0.4, 0.4],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True), ("Savoir-faire", True)],
                [("Modules", True), ("Réglages", True)]])
    cv.label((150, 158), "v0.4.29", size=17, color="text2", track=0.3, upper=False)
    L0, L1 = CX0, CX0 + 400
    cv.label((L0, 286), "Métiers du compte")
    cv.hline(L0, L1, 304)
    profs = [("Forge", "1 perso · 96", False), ("Minage", "3 persos · 115", True), ("Dépeçage", "3 persos · 163", False),
             ("Travail du cuir", "1 perso · 54", False), ("Couture", "1 perso · 75", False),
             ("Enchantement", "1 perso · 1", False), ("Cuisine", "aucun", False), ("Secourisme", "aucun", False),
             ("Pêche", "aucun", False), ("Alchimie", "aucun", False), ("Herboristerie", "aucun", False),
             ("Ingénierie", "aucun", False)]
    y = 346
    for name, sub, on in profs:
        none = sub == "aucun"
        if on:
            cv.d.rectangle((L0 - 14, y - 30, L1 + 8, y + 26), fill=rgb("hover"))
        cv.rrect((L0, y - 20, L0 + 40, y + 20), 9, "tile")
        cv.rrect((L0, y - 20, L0 + 40, y + 20), 9, "line2" if none else "text2", width=2)
        cv.text((L0 + 56, y + 2), name, 22, "white" if on else ("text3" if none else "text"))
        if on:
            cv.dot(int(L0 + 56 + cv.width(name, 22) + 14), y - 6, 4, "accent")
        cv.text((L1, y + 2), sub, 18, "text3" if none else "text2", anchor="rs")
        y += 64

    R0 = CX0 + 480
    cv.rrect((R0, 270, R0 + 64, 334), 14, "tile")
    cv.rrect((R0, 270, R0 + 64, 334), 14, "text2", width=2)
    cv.text((R0 + 84, 304), "Minage", 32, "text")
    cv.text((R0 + 84, 330), "Métier de récolte · 3 persos", 19, "text2")

    cv.label((R0, 392), "Qui pratique")
    cv.hline(R0, CX1, 410)
    who = [("HUNTER", "Lapine Desbois", 115, 150, "Compagnon", "palier suivant : Expert dès 125, chez le maître", True),
           ("PALADIN", "Bière Bénite", 62, 75, "Apprenti", "palier suivant : Compagnon dès 50, chez le maître", False),
           ("WARRIOR", "Chouf Maurice", 31, 75, "Apprenti", "palier suivant : Compagnon dès 50, chez le maître", False)]
    y = 450
    for cls, name, r, mx, tier, sub, on in who:
        if on:
            cv.d.rectangle((R0 - 14, y - 28, CX1 + 14, y + 40), fill=rgb("hover"))
        cv.rrect((R0, y - 20, R0 + 40, y + 20), 9, "tile")
        cv.rrect((R0, y - 20, R0 + 40, y + 20), 9, cls, width=2)
        cv.text((R0 + 56, y + 2), name, 22, cls)
        if on:
            cv.dot(int(R0 + 56 + cv.width(name, 22) + 14), y - 6, 4, "accent")
        cv.text((R0 + 56, y + 28), sub, 17, "text2")
        bx0, bx1 = R0 + 560, R0 + 980
        cv.rrect((bx0, y - 3, bx1, y + 3), 3, "line2")
        cv.rrect((bx0, y - 3, int(bx0 + (bx1 - bx0) * r / mx), y + 3), 3, cls)
        cv.text((bx1 + 20, y + 8), f"{r} / {mx}", 20, "text")
        cv.text((CX1, y + 8), tier, 19, "text2", anchor="rs")
        y += 70

    # où monter, pour le perso choisi
    y += 20
    cv.label((R0, y), "Où monter")
    cv.text((R0 + 180, y + 2), "pour Lapine Desbois · Minage 115", 19, "text2")
    cv.text((CX1, y + 2), "prochain : Fer dès 125", 19, "text2", anchor="rs")
    cv.hline(R0, CX1, y + 18)
    dot = {"orange": "#f2a46b", "yellow": "#f3d98b", "green": "#a8e0b4", "grey": "#7a7c83"}
    zones = [
        ("Les Paluns", "20-30", [("Étain", "yellow"), ("Argent", "orange"), ("Cuivre", "grey")], True),
        ("Contreforts d'Hautebrande", "20-30", [("Étain", "yellow"), ("Argent", "orange"), ("Fer", "grey")], False),
        ("Bois de la Pénombre", "18-30", [("Étain", "yellow"), ("Argent", "orange"), ("Cuivre", "grey")], False),
        ("Les Carmines", "15-25", [("Étain", "yellow"), ("Cuivre", "grey")], True),
    ]
    y += 64
    for zname, lvl, res, ok in zones:
        cv.text((R0, y + 8), zname, 21, "text")
        cv.text((R0 + 380, y + 8), "zone " + lvl, 18, "text3")
        x = R0 + 520
        for rn, diff in res:
            w = int(cv.width(rn, 18)) + 44
            cv.rrect((x, y - 12, x + w, y + 20), 16, "tile")
            cv.rrect((x, y - 12, x + w, y + 20), 16, "line2", width=2)
            cv.dot(x + 16, y + 4, 5, dot[diff])
            cv.text((x + 28, y + 10), rn, 18, "text2" if diff == "grey" else "text")
            x += w + 10
        cv.text((CX1, y + 8), "confirmé" if ok else "à confirmer", 17, "gain" if ok else "text3", anchor="rs")
        cv.hline(R0, CX1, y + 36)
        y += 64
    return cv.img


def mockup_disenchant():
    """4.6 : panneau d'Hydre collé à GAUCHE des sacs (fenêtre ContainerFrameCombinedBags, en bas à droite de l'écran),
    avec un perso enchanteur. Objets désenchantables des sacs (vert, bleu, violet ; armes, armures), niveau requis,
    résultat probable, prix chez le marchand ; « Désenchanter » par bouton protégé (essai 0.4.34 réussi), un clic par
    objet ; clic droit : « à garder » (plus jamais proposé) ; bleu et violet : deuxième clic pour confirmer."""
    cv = Canvas()
    img_w, img_h = 1400, 1120
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    # les sacs du jeu (esquisse) à droite
    cv.d.rectangle((960, 60, 1380, 1100), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((1170, 120), "Sacs", 26, "#c8b48a", anchor="ms")
    cv.text((1170, 160), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")
    # panneau d'Hydre à gauche des sacs
    X0, Y0, X1, Y1 = 180, 60, 940, 1100
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 28, Y0 + 26, 40)
    cv.label((X0 + 84, Y0 + 54), "Hydre · désenchanter", 17)
    cv.text((X0 + 28, Y0 + 116), "Bière Bénite", 22, "PALADIN")
    cv.text((X1 - 28, Y0 + 116), "Enchantement 54", 20, "text2", anchor="rs")
    cv.hline(X0 + 28, X1 - 28, Y0 + 140)
    cv.label((X0 + 28, Y0 + 186), "Dans vos sacs · 25 objets")
    cv.hline(X0 + 28, X1 - 28, Y0 + 204)
    rows = [
        ("Jambières grossières en bronze", "Q2", "niv. 21", "Poussière étrange ×2", [("47", "copper")], True, False),
        ("Bottes brunies", "Q2", "niv. 21", "Poussière étrange ×2", [("35", "copper")], False, False),
        ("Cape de l'aigle", "Q3", "niv. 28", "Éclat brillant ×1", [("1", "silver"), ("12", "copper")], False, False),
        ("Épée runique", "Q2", "niv. 38", "requis 100", [("2", "silver"), ("4", "copper")], False, True),
    ]
    y = Y0 + 250
    for name, q, lvl, res, price, sel, locked in rows:
        if sel:
            cv.d.rectangle((X0 + 14, y - 28, X1 - 14, y + 50), fill=rgb("hover"))
        cv.rrect((X0 + 28, y - 18, X0 + 64, y + 18), 8, "tile")
        cv.rrect((X0 + 28, y - 18, X0 + 64, y + 18), 8, "line2" if locked else q, width=2)
        cv.text((X0 + 80, y + 8), name, 20, "text3" if locked else q)
        money_text(cv, X1 - 28, y + 8, price, size=18, color="text3" if locked else "text2")
        cv.text((X0 + 80, y + 38), lvl, 16, "text3")
        cv.text((X0 + 180, y + 38), res, 16, "text3" if locked else "text2")
        y += 86
    cv.text((X0 + 28, y), "+ 21 autres (molette)", 16, "text3")
    # résultat attendu de tout ce qui est désenchantable
    y += 50
    cv.label((X0 + 28, y), "Tout désenchanter donnerait env.")
    cv.hline(X0 + 28, X1 - 28, y + 18)
    cv.text((X0 + 28, y + 56), "Poussière étrange ×38 · Essence magique inférieure ×4 · Éclat brillant ×1", 18, "text2")
    # bouton principal
    by = Y1 - 110
    cv.rrect((X0 + 28, by - 30, X1 - 28, by + 30), 10, "accent", width=2)
    cv.text(((X0 + X1) / 2, by), "Désenchanter : Jambières grossières en bronze", 21, "accent", anchor="mm")
    cv.text((X0 + 28, Y1 - 36), "Proposer aussi les objets bleus et violets", 18, "text2")
    cv.switch(X1 - 28, Y1 - 44, True, state_text=False)
    return cv.img


def mockup_repaire():
    """5.1 : rubrique Repaire : sacs et banque de chaque perso (cases libres, barre), quand la banque a été vue ;
    boutons « Trier mes sacs » (perso connecté) et « Trier la banque » (banque ouverte) : fonctions de tri du jeu
    (C_Container.SortBags, SortBankBags ; essai 0.5.0 réussi pour les sacs)."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Repaire", footer="8 persos",
          ingame=("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 12 min"),
          stats=[
              (1300, "Trésor · 7 j", "21", "sans changement", "text2"),
              (1640, "Cette semaine", "13 h 35", "de jeu, 8 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 8", "Lapine dans 3 j 2 h", "accent"),
          ],
          spark=[0.4, 0.4, 0.4, 0.4, 0.4, 0.4, 0.4],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True), ("Savoir-faire", True), ("Repaire", True)]])
    cv.label((150, 158), "v0.5.1", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")

    # repères : place libre du compte, perso le plus plein, banque à revoir
    def stat(x, label, big, sub, subc="text2"):
        cv.label((x, 286), label)
        cv.text((x, 342), big, 44, "text", "Light")
        cv.text((x, 376), sub, 20, subc)
    stat(CX0, "Sacs · tout le compte", "146 / 412", "cases libres")
    stat(CX0 + 520, "Le plus plein", "Bière Bénite", "4 cases libres sur 62", "gold")
    stat(CX0 + 1040, "Banque à revoir", "3 persos", "pas ouverte depuis 30 jours ou jamais")

    # boutons (perso connecté)
    cv.rrect((CX1 - 640, 1150, CX1 - 340, 1200), 10, "accent", width=2)
    cv.text((CX1 - 490, 1176), "Trier mes sacs", 21, "accent", anchor="mm")
    cv.rrect((CX1 - 320, 1150, CX1, 1200), 10, "line2", width=2)
    cv.text((CX1 - 160, 1176), "Trier la banque", 21, "text3", anchor="mm")

    # par perso
    cv.label((CX0, 460), "Par perso")
    cv.label((CX0 + 560, 460), "Sacs")
    cv.label((CX0 + 1120, 460), "Banque")
    cv.hline(CX0, CX1, 478)
    rows = [("PALADIN", "Bière Bénite", 58, 62, 18, 28, "il y a 2 h"),
            ("HUNTER", "Lapine Desbois", 41, 70, 20, 28, "il y a 3 j"),
            ("WARRIOR", "Chouf Maurice", 12, 46, None, None, "jamais ouverte"),
            ("MAGE", "Marryk Nurribit", 20, 40, 5, 28, "il y a 41 j"),
            ("ROGUE", "Arsène Lupink", 33, 56, 10, 28, "il y a 6 j")]
    y = 530
    for cls, name, used, tot, bused, btot, seen in rows:
        cv.rrect((CX0, y - 20, CX0 + 40, y + 20), 9, "tile")
        cv.rrect((CX0, y - 20, CX0 + 40, y + 20), 9, cls, width=2)
        cv.text((CX0 + 56, y + 8), name, 22, cls)
        # sacs
        bx0, bx1 = CX0 + 560, CX0 + 900
        cv.rrect((bx0, y - 3, bx1, y + 3), 3, "line2")
        full = used / tot
        cv.rrect((bx0, y - 3, int(bx0 + (bx1 - bx0) * full), y + 3), 3, "gold" if tot - used <= 5 else cls)
        cv.text((bx1 + 20, y + 8), f"{tot - used} libres / {tot}", 19, "gold" if tot - used <= 5 else "text2")
        # banque
        if btot:
            kx0, kx1 = CX0 + 1120, CX0 + 1400
            cv.rrect((kx0, y - 3, kx1, y + 3), 3, "line2")
            cv.rrect((kx0, y - 3, int(kx0 + (kx1 - kx0) * bused / btot), y + 3), 3, cls)
            cv.text((kx1 + 20, y + 8), f"{btot - bused} libres / {btot}", 19, "text2")
        cv.text((CX1, y + 8), seen, 18, "text3" if btot else "gold", anchor="rs")
        cv.hline(CX0, CX1, y + 36)
        y += 72
    return cv.img


def mockup_receive():
    """5.2b : rubrique Repaire, onglet « À recevoir ». À gauche, chaque métier du compte et le perso qui en reçoit
    les composants (menu déroulant : par défaut le plus haut dans ce métier ; le joueur peut choisir), avec ce qu'il
    doit recevoir ; dernière ligne : « Personne ne s'en sert » et le perso banque / HV (réglage déplacé ici : un seul
    endroit). À droite, le détail de la ligne choisie : objet par objet, et chez qui il se trouve."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Repaire", footer="8 persos",
          ingame=("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 12 min"),
          stats=[
              (1300, "Trésor · 7 j", "21", "sans changement", "text2"),
              (1640, "Cette semaine", "13 h 35", "de jeu, 8 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 8", "Lapine dans 3 j 2 h", "accent"),
          ],
          spark=[0.4, 0.4, 0.4, 0.4, 0.4, 0.4, 0.4],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True), ("Savoir-faire", True), ("Repaire", True)]])
    cv.label((150, 158), "v0.5.12", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    px = CX1
    for name, on in reversed([("Place", False), ("À recevoir", True)]):
        w = cv.width(name, 22)
        cv.text((px - w, 270), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 286, "text")
        px -= w + 36

    # à gauche : métier » perso qui reçoit (menu déroulant) » ce qu'il doit recevoir
    L0, L1 = CX0, CX0 + 900
    cv.label((L0, 340), "Métier")
    cv.label((L0 + 330, 340), "Reçu par")
    cv.label((L1, 340), "À recevoir", right=True)
    cv.hline(L0, L1, 358)
    rows = [("Travail du cuir", "HUNTER", "Lapine Desbois", "54", "5 objets · 64", True),
            ("Couture", "PRIEST", "Prêt Asoigner", "75", "2 objets · 31", False),
            ("Enchantement", "PRIEST", "Prêt Asoigner", "50", "2 objets · 21", False),
            ("Secourisme", "MAGE", "Marryk Nurribit", "85", "1 objet · 11", False),
            ("Forge", "PALADIN", "Bière Bénite", "96", "2 objets · 47", False),
            ("Minage", "HUNTER", "Lapine Desbois", "115", "1 objet · 24", False),
            ("Cuisine", "WARRIOR", "Chouf Maurice", "69", "rien", False)]
    y = 410
    for prof, cls, who, rank, n, on in rows:
        if on:
            cv.d.rectangle((L0 - 14, y - 30, L1 + 10, y + 30), fill=rgb("hover"))
        cv.text((L0, y + 8), prof, 22, "white" if on else "text")
        if on:
            cv.dot(int(L0 + cv.width(prof, 22) + 14), y - 2, 4, "accent")
        # menu déroulant
        dx0, dx1 = L0 + 330, L0 + 690
        cv.rrect((dx0, y - 20, dx1, y + 20), 8, "tile")
        cv.rrect((dx0, y - 20, dx1, y + 20), 8, "line2", width=2)
        cv.text((dx0 + 16, y + 8), who, 20, cls)
        cv.text((dx0 + 16 + cv.width(who, 20) + 10, y + 8), rank, 17, "text3")
        cv.text((dx1 - 14, y + 8), "v", 18, "text2", anchor="rs")
        cv.text((L1, y + 8), n, 19, "text3" if n == "rien" else "text", anchor="rs")
        if prof == "Secourisme":
            cv.text((L0, y + 34), "le tissu dont la Couture n'a plus besoin", 16, "text3")
        y += 70
    # personne ne s'en sert » perso banque / HV
    cv.hline(L0, L1, y - 30)
    y += 10
    cv.text((L0, y + 8), "Personne ne s'en sert", 22, "text")
    dx0, dx1 = L0 + 330, L0 + 690
    cv.rrect((dx0, y - 20, dx1, y + 20), 8, "tile")
    cv.rrect((dx0, y - 20, dx1, y + 20), 8, "line2", width=2)
    cv.text((dx0 + 16, y + 8), "Arsène Lupink", 20, "ROGUE")
    cv.text((dx0 + 16 + cv.width("Arsène Lupink", 20) + 10, y + 8), "banque / HV", 17, "text3")
    cv.text((dx1 - 14, y + 8), "v", 18, "text2", anchor="rs")
    cv.text((L1, y + 8), "6 objets · 23", 19, "text", anchor="rs")

    # à droite : le détail de la ligne choisie
    R0 = CX0 + 1000
    cv.label((R0, 340), "Travail du cuir » Lapine")
    cv.hline(R0, CX1, 358)
    y = 410
    items = [("Cuir léger", "Q1", "×24", "Bière (sacs 20) · Arsène (banque 4)"),
             ("Peau légère", "Q1", "×6", "Bière (sacs)"),
             ("Cuir moyen", "Q1", "×18", "Chouf (banque)"),
             ("Fil grossier", "Q1", "×12", "Prêt (sacs)"),
             ("Teinture grise", "Q1", "×4", "Marryk (courrier)")]
    # (détail d'une autre ligne, pour exemple : Couture » Prêt)
    cv.label((R0, 860), "Couture » Prêt · Secourisme » Marryk")
    cv.hline(R0, CX1, 878)
    cv.rrect((R0, 930 - 16, R0 + 32, 930 + 16), 7, "tile")
    cv.rrect((R0, 930 - 16, R0 + 32, 930 + 16), 7, "Q1", width=2)
    cv.text((R0 + 46, 937), "Étoffe de lin", 19, "Q1")
    cv.text((CX1, 937), "×31", 18, "text", anchor="rs")
    cv.text((R0 + 46, 964), "Prêt en a encore besoin de 20 (plan de couture) · 11 pour Marryk", 16, "text3")
    for name, q, n, where in items:
        cv.rrect((R0, y - 16, R0 + 32, y + 16), 7, "tile")
        cv.rrect((R0, y - 16, R0 + 32, y + 16), 7, q, width=2)
        cv.text((R0 + 46, y + 7), name, 19, q)
        cv.text((CX1, y + 7), n, 18, "text", anchor="rs")
        cv.text((R0 + 46, y + 34), where, 16, "text3")
        y += 70
    return cv.img


def mockup_mail():
    """5.3 : panneau d'Hydre collé à droite de la boîte aux lettres (fenêtre du jeu jamais modifiée). Ce que ce perso
    doit envoyer (règles et choix de l'onglet « À recevoir »), une lettre par perso (12 objets au plus par lettre,
    plusieurs lettres sinon), frais de port ; « Envoyer N lettres » (essai 0.5.21 réussi : objet joint, nom complet
    « Prénom Nom », frais lus, MAIL_SEND_SUCCESS) ; interrupteur : envoyer tout seul à l'ouverture, puis trier les sacs."""
    cv = Canvas()
    img_w, img_h = 1400, 1180
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.d.rectangle((20, 60, 440, 1120), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((230, 120), "Boîte aux lettres", 26, "#c8b48a", anchor="ms")
    cv.text((230, 160), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")
    X0, Y0, X1, Y1 = 460, 60, 1220, 1120
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 28, Y0 + 26, 40)
    cv.label((X0 + 84, Y0 + 54), "Hydre · envoyer", 17)
    cv.text((X0 + 28, Y0 + 116), "Bière Bénite", 22, "PALADIN")
    cv.text((X1 - 28, Y0 + 116), "3 lettres", 20, "text2", anchor="rs")
    cv.hline(X0 + 28, X1 - 28, Y0 + 140)

    def item(y, name, q, n):
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "tile")
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, q, width=2)
        cv.text((X0 + 76, y + 7), name, 19, q)
        cv.text((X1 - 28, y + 7), n, 18, "text", anchor="rs")
        return y + 46

    def who(y, name, cls, sub, fee):
        cv.text((X0 + 28, y + 7), name, 21, cls)
        cv.text((X0 + 28 + cv.width(name, 21) + 12, y + 7), sub, 17, "text3")
        money_text(cv, X1 - 28, y + 7, fee, size=17, color="text2")
        return y + 46

    y = Y0 + 196
    y = who(y, "Lapine Desbois", "HUNTER", "Travail du cuir · 1 lettre", [("30", "copper")])
    y = item(y, "Cuir léger", "Q1", "×24")
    y = item(y, "Peau légère", "Q1", "×6")
    y += 14
    y = who(y, "Prêt Asoigner", "PRIEST", "Couture, Enchantement · 1 lettre", [("30", "copper")])
    y = item(y, "Étoffe de lin", "Q1", "×20")
    y = item(y, "Poussière étrange", "Q1", "×10")
    y += 14
    y = who(y, "Arsène Lupink", "ROGUE", "banque / HV · 1 lettre", [("30", "copper")])
    y = item(y, "Oeil de tigre", "Q2", "×3")
    y += 30
    cv.hline(X0 + 28, X1 - 28, y)
    cv.label((X0 + 28, y + 44), "Frais de port")
    money_text(cv, X1 - 28, y + 46, [("90", "copper")], size=21)
    cv.label((X0 + 28, y + 88), "Votre or")
    money_text(cv, X1 - 28, y + 90, [("22", "gold"), ("17", "silver")], size=21, color="text2")

    by = Y1 - 120
    cv.rrect((X0 + 28, by - 30, X1 - 28, by + 30), 10, "accent", width=2)
    cv.text(((X0 + X1) / 2, by), "Envoyer 3 lettres, puis trier", 21, "accent", anchor="mm")
    cv.text((X0 + 28, Y1 - 40), "Envoyer tout seul à l'ouverture, puis trier les sacs", 18, "text2")
    cv.switch(X1 - 28, Y1 - 48, False, state_text=False)
    return cv.img


def mockup_stash():
    """5.2 : panneau d'Hydre collé à gauche de la banque (EllesmereUI ou jeu), banque ouverte. Règle du joueur
    (01/12/2026) : la banque d'un perso ne garde que les composants de SES métiers ; les composants d'un métier
    qu'un autre perso du compte pratique sont à lui envoyer, ceux dont personne ne se sert au perso « banque / HV »
    choisi dans la rubrique Repaire (envoi au courrier : 5.3 ; si c'est ce perso, ils vont dans sa banque). « Ranger » : clic droit
    du jeu, objet par objet (essai 0.5.8 réussi). Clic droit sur un objet : à garder sur soi."""
    cv = Canvas()
    img_w, img_h = 1400, 1240
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.d.rectangle((960, 60, 1380, 1220), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((1170, 120), "Banque", 26, "#c8b48a", anchor="ms")
    cv.text((1170, 160), "(fenêtre du jeu ou d'EllesmereUI)", 18, "#8a7a5a", anchor="ms")
    X0, Y0, X1, Y1 = 180, 60, 940, 1220
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 28, Y0 + 26, 40)
    cv.label((X0 + 84, Y0 + 54), "Hydre · ranger en banque", 17)
    cv.text((X0 + 28, Y0 + 116), "Bière Bénite", 22, "PALADIN")
    cv.text((X1 - 28, Y0 + 116), "banque : 29 cases libres", 20, "text2", anchor="rs")
    cv.hline(X0 + 28, X1 - 28, Y0 + 140)

    def item(y, name, q, n, right_color="text", sub=None):
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "tile")
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, q, width=2)
        cv.text((X0 + 76, y + 7), name, 19, q)
        cv.text((X1 - 28, y + 7), n, 18, right_color, anchor="rs")
        return y + 46

    # en banque : les composants de ses métiers
    y = Y0 + 190
    cv.label((X0 + 28, y), "En banque · vos métiers : Forge, Minage")
    cv.hline(X0 + 28, X1 - 28, y + 18)
    y += 60
    y = item(y, "Minerai de cuivre", "Q1", "×40")
    y = item(y, "Barre de bronze", "Q1", "×18")
    y = item(y, "Catalyseur faible", "Q1", "×12")
    cv.text((X0 + 28, y), "+ 4 autres", 16, "text3")
    by = y + 56
    cv.rrect((X0 + 28, by - 28, X1 - 28, by + 28), 10, "accent", width=2)
    cv.text(((X0 + X1) / 2, by), "Ranger 7 objets, puis trier", 21, "accent", anchor="mm")

    # à envoyer : composants d'un métier d'un autre perso
    y = by + 80
    cv.label((X0 + 28, y), "À envoyer")
    cv.text((X1 - 28, y + 2), "au courrier", 17, "text3", anchor="rs")
    cv.hline(X0 + 28, X1 - 28, y + 18)
    y += 58
    cv.text((X0 + 28, y + 7), "Lapine Desbois", 20, "HUNTER")
    cv.text((X0 + 28 + cv.width("Lapine Desbois", 20) + 12, y + 7), "Travail du cuir", 17, "text3")
    y += 44
    y = item(y, "Cuir léger", "Q1", "×24")
    y = item(y, "Peau légère", "Q1", "×6")
    cv.text((X0 + 28, y + 7), "Prêt Asoigner", 20, "PRIEST")
    cv.text((X0 + 28 + cv.width("Prêt Asoigner", 20) + 12, y + 7), "Couture, Enchantement", 17, "text3")
    y += 44
    y = item(y, "Étoffe de lin", "Q1", "×31")
    y = item(y, "Poussière étrange", "Q1", "×10")

    # personne ne s'en sert
    y += 20
    cv.label((X0 + 28, y), "Personne ne s'en sert")
    cv.text((X1 - 28, y + 2), "au courrier", 17, "text3", anchor="rs")
    cv.hline(X0 + 28, X1 - 28, y + 18)
    y += 58
    cv.text((X0 + 28, y + 7), "Arsène Lupink", 20, "ROGUE")
    cv.text((X0 + 28 + cv.width("Arsène Lupink", 20) + 12, y + 7), "perso banque / HV", 17, "text3")
    y += 44
    y = item(y, "Oeil de tigre", "Q2", "×3")

    # rangement tout seul à l'ouverture de la banque, puis tri de la banque et des sacs
    cv.text((X0 + 28, Y1 - 48), "Ranger tout seul à l'ouverture, puis trier banque et sacs", 18, "text2")
    cv.switch(X1 - 28, Y1 - 56, True, state_text=False)
    return cv.img


def mockup_profession_panel():
    """4.3 : panneau d'Hydre collé à la fenêtre du métier (à sa droite), tant que le métier n'est pas au maximum.
    En haut : perso, niveau, prochain but ; puis trois onglets pour limiter la hauteur : Étapes, Fabrication,
    Composants (la maquette montre les trois, côte à côte).
    But : dépenser le moins possible, recettes simples. Choix de chaque étape parmi les recettes orange et jaunes
    (connues, ou à apprendre chez le maître de métier : niveau et prix relevés par Hydre) :
      1. ce qu'elle fabrique sert à une étape suivante (on en garde une partie) ;
      2. composants déjà sur le compte, puis vendus par un marchand (prix relevés par Hydre), puis fabricables par
         un autre perso du compte (ex. barres fondues par un mineur) ; le moins de composants à trouver ;
      3. à égalité, le moins de composants par fabrication.
    Couleurs exactes (jaune, vert) apprises en jouant : à chaque ouverture du métier, Hydre note la couleur de chaque
    recette au niveau du perso ; le vert tombe au milieu entre jaune et gris. Sinon : estimées (« env. »)."""
    cv = Canvas()
    PW, GAP = 760, 40
    img_w, img_h = 20 + 300 + 20 + 3 * PW + 2 * GAP + 20, 1160
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.d.rectangle((20, 60, 320, 1100), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((170, 120), "Forge", 26, "#c8b48a", anchor="ms")
    cv.text((170, 160), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")
    dot = {"orange": "#f2a46b", "yellow": "#f3d98b"}

    def reag_line(x, y, reags):
        for rn, cnt, c in reags:
            cv.text((x, y), rn, 16, "text2")
            x += int(cv.width(rn, 16) + 8)
            cv.text((x, y), cnt, 16, c)
            x += int(cv.width(cnt, 16) + 26)

    def panel(X0, tab):
        Y0, X1, Y1 = 60, X0 + PW, 1100
        cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
        cv.logo(X0 + 28, Y0 + 26, 40)
        cv.label((X0 + 84, Y0 + 54), "Hydre · monter le métier", 17)
        cv.text((X0 + 28, Y0 + 116), "Bière Bénite", 22, "PALADIN")
        cv.text((X1 - 28, Y0 + 116), "96 / 150", 22, "text", anchor="rs")
        bx0, bx1 = X0 + 28, X1 - 28
        cv.rrect((bx0, Y0 + 136, bx1, Y0 + 142), 3, "line2")
        cv.rrect((bx0, Y0 + 136, int(bx0 + (bx1 - bx0) * 96 / 150), Y0 + 142), 3, "PALADIN")
        cv.text((X0 + 28, Y0 + 180), "Prochain but : 125, palier Expert chez le maître", 18, "text2")
        cv.text((X1 - 28, Y0 + 180), "env. 34", 18, "text2", anchor="rs")
        # onglets
        x = X0 + 28
        for name in ("Étapes", "Fabrication", "Composants"):
            on = name == tab
            w = cv.width(name, 21)
            cv.text((x, Y0 + 246), name, 21, "white" if on else "text2")
            if on:
                cv.hline(int(x), int(x + w), Y0 + 258, "text")
            x += w + 36
        cv.hline(X0 + 28, X1 - 28, Y0 + 272)
        y = Y0 + 320
        if tab == "Étapes":
            cv.d.rectangle((X0 + 14, y - 30, X1 - 14, y + 92), fill=rgb("hover"))
            cv.text((X0 + 28, y + 8), "96 » 105", 18, "white")
            cv.rrect((X0 + 150, y - 16, X0 + 182, y + 16), 7, "tile")
            cv.rrect((X0 + 150, y - 16, X0 + 182, y + 16), 7, "Q1", width=2)
            cv.dot(X0 + 200, y + 1, 5, dot["orange"])
            cv.text((X0 + 216, y + 8), "Pierre de lest lourde", 20, "Q1")
            cv.text((X1 - 28, y + 8), "×12", 20, "text", anchor="rs")
            reag_line(X0 + 216, y + 42, [("Pierre lourde", "14 / 12", "text")])
            cv.text((X0 + 216, y + 72), "en garder 6 pour l'étape 4", 16, "gain")
            y += 134
            cv.text((X0 + 28, y + 8), "105", 18, "text2")
            cv.rrect((X0 + 150, y - 16, X0 + 182, y + 16), 7, "tile")
            cv.rrect((X0 + 150, y - 16, X0 + 182, y + 16), 7, "line2", width=2)
            cv.text((X0 + 216, y + 8), "Apprendre : Gantelets en bronze patiné", 19, "text")
            money_text(cv, X1 - 28, y + 8, [("1", "silver")], size=18, color="text2")
            cv.text((X0 + 216, y + 38), "chez le maître de forge", 16, "text3")
            y += 84
            cv.text((X0 + 28, y + 8), "105 » 115", 18, "text2")
            cv.rrect((X0 + 150, y - 16, X0 + 182, y + 16), 7, "tile")
            cv.rrect((X0 + 150, y - 16, X0 + 182, y + 16), 7, "Q2", width=2)
            cv.dot(X0 + 200, y + 1, 5, dot["yellow"])
            cv.text((X0 + 216, y + 8), "Gantelets en bronze patiné", 20, "Q2")
            cv.text((X1 - 28, y + 8), "×13", 20, "text", anchor="rs")
            reag_line(X0 + 216, y + 42, [("Barre de bronze", "8 / 26", "gold"), ("Fil grossier", "0 / 13", "gain")])
            money_text(cv, X1 - 28, y + 42, [("13", "copper")], size=16, color="text2")
            y += 104
            cv.text((X0 + 28, y + 8), "115 » 125", 18, "text2")
            cv.rrect((X0 + 150, y - 16, X0 + 182, y + 16), 7, "tile")
            cv.rrect((X0 + 150, y - 16, X0 + 182, y + 16), 7, "Q2", width=2)
            cv.dot(X0 + 200, y + 1, 5, dot["yellow"])
            cv.text((X0 + 216, y + 8), "Masse en bronze lourde", 20, "Q2")
            cv.text((X1 - 28, y + 8), "env. ×12", 20, "text", anchor="rs")
            reag_line(X0 + 216, y + 42, [("Barre de bronze", "0 / 72", "text3"), ("Pierre de lest lourde", "6 / 6", "text")])
            cv.text((X0 + 216, y + 72), "les pierres viennent de l'étape 1", 16, "text3")
            y += 134
            cv.text((X0 + 28, y - 10), "Puis : palier Expert chez le maître (125).", 17, "text3")
        elif tab == "Fabrication":
            # file : ce qui est faisable avec les composants dans les sacs du perso, dans l'ordre des étapes
            cv.text((X0 + 28, y - 4), "Avec les composants dans vos sacs", 18, "text2")
            cv.text((X1 - 28, y - 4), "il faut 2 cases · 14 libres", 18, "text2", anchor="rs")
            y += 50
            for k, (name, q, n, state, c) in enumerate([
                    ("Pierre de lest lourde", "Q1", "×12", "en cours · 4 / 12", "accent"),
                    ("Gantelets en bronze patiné", "Q2", "×4", "barres pour 4 sur 13", "text3")]):
                cv.text((X0 + 28, y + 7), f"{k + 1}.", 18, "text2")
                cv.rrect((X0 + 56, y - 14, X0 + 84, y + 14), 6, "tile")
                cv.rrect((X0 + 56, y - 14, X0 + 84, y + 14), 6, q, width=2)
                cv.text((X0 + 98, y + 7), name, 18, q)
                cv.text((X1 - 28, y + 7), n, 18, "text", anchor="rs")
                cv.text((X0 + 98, y + 34), state, 16, c)
                y += 74
            by = y + 30
            cv.rrect((X0 + 28, by - 28, X1 - 28, by + 28), 10, "accent", width=2)
            cv.text(((X0 + X1) / 2, by), "Fabriquer la suite", 21, "accent", anchor="mm")
        else:
            def item(y, name, right, color="text", right_color="text", sub=None, border="Q1"):
                cv.rrect((X0 + 28, y - 14, X0 + 56, y + 14), 6, "tile")
                cv.rrect((X0 + 28, y - 14, X0 + 56, y + 14), 6, border, width=2)
                cv.text((X0 + 70, y + 7), name, 18, color)
                cv.text((X1 - 28, y + 7), right, 18, right_color, anchor="rs")
                if sub:
                    cv.text((X0 + 70, y + 34), sub, 16, "text3")
                    return y + 70
                return y + 44
            y -= 10
            cv.label((X0 + 28, y), "À acheter")
            lw = cv.width("À ACHETER", 17) + 9 * 0.32 * 17 + 22
            cart_icon(cv, int(X0 + 28 + lw), y - 24, 30, "accent")  # clic : crée la liste d'achat
            money_text(cv, X1 - 28, y + 2, [("1", "silver"), ("13", "copper")], size=19)
            cv.hline(X0 + 28, X1 - 28, y + 18)
            y += 56
            y = item(y, "Fil grossier", "×13", "gain")
            y = item(y, "Gantelets en bronze patiné (recette)", "maître de forge", "gain", "text3", border="line2")
            y += 26
            cv.label((X0 + 28, y), "Par un autre perso")
            cv.hline(X0 + 28, X1 - 28, y + 18)
            y += 56
            y = item(y, "Barre de bronze", "×90", sub="Lapine peut les fondre (Minage 115) · il faut le minerai")
            y += 26
            cv.label((X0 + 28, y), "À trouver")
            cv.hline(X0 + 28, X1 - 28, y + 18)
            y += 56
            y = item(y, "Minerai de cuivre", "×45", "text3", "text3")
            y = item(y, "Minerai d'étain", "×45", "text3", "text3")
            y += 26
            cv.label((X0 + 28, y), "Déjà sur le compte")
            cv.hline(X0 + 28, X1 - 28, y + 18)
            y += 56
            y = item(y, "Pierre lourde", "×12")
            y = item(y, "Barre de bronze", "×8 · chez Lapine", "text", "gold")

    x = 340
    for tab in ("Étapes", "Fabrication", "Composants"):
        panel(x, tab)
        x += PW + GAP
    return cv.img


def mockup_shopping_panel():
    """4.3 : liste d'achat (créée par l'icône panier du panneau « monter le métier ») ; chez un marchand qui vend
    au moins un objet de la liste, panneau d'Hydre collé à la fenêtre du marchand ; « Tout acheter » achète ce que
    ce marchand vend, si l'or et la place dans les sacs suffisent."""
    cv = Canvas()
    img_w, img_h = 1260, 1000
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.d.rectangle((20, 60, 440, 940), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((230, 120), "Marchand", 26, "#c8b48a", anchor="ms")
    cv.text((230, 160), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")
    X0, Y0, X1, Y1 = 460, 60, 1220, 940
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 28, Y0 + 26, 40)
    cv.label((X0 + 84, Y0 + 54), "Hydre · liste d'achat", 17)
    cv.text((X0 + 28, Y0 + 116), "Forge · Bière Bénite", 22, "text")
    cv.text((X1 - 28, Y0 + 116), "vider la liste", 18, "text3", anchor="rs")
    cv.hline(X0 + 28, X1 - 28, Y0 + 140)

    cv.label((X0 + 28, Y0 + 196), "Chez ce marchand")
    cv.hline(X0 + 28, X1 - 28, Y0 + 214)
    y = Y0 + 262
    for rn, cnt, price in [("Fil grossier", "×13", [("13", "copper")]),
                           ("Flux élémentaire", "×12", [("2", "silver"), ("40", "copper")])]:
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "tile")
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "Q1", width=2)
        cv.text((X0 + 76, y + 8), rn, 20, "text")
        cv.text((X0 + 560, y + 8), cnt, 20, "text2", anchor="rs")
        money_text(cv, X1 - 28, y + 8, price, size=20)
        y += 52
    cv.label((X0 + 28, y + 30), "Pas chez ce marchand")
    cv.hline(X0 + 28, X1 - 28, y + 48)
    y += 96
    cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "tile")
    cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "line2", width=2)
    cv.text((X0 + 76, y + 8), "Sel de fonte", 20, "text3")
    cv.text((X0 + 560, y + 8), "×4", 20, "text3", anchor="rs")
    cv.text((X0 + 76, y + 38), "vendu par Grimand (Forgefer)", 16, "text3")
    y += 70
    cv.hline(X0 + 28, X1 - 28, y)
    cv.label((X0 + 28, y + 44), "Total")
    money_text(cv, X1 - 28, y + 46, [("2", "silver"), ("53", "copper")], size=21)
    cv.label((X0 + 28, y + 88), "Votre or")
    money_text(cv, X1 - 28, y + 90, [("22", "gold"), ("17", "silver")], size=21, color="text2")
    cv.label((X0 + 28, y + 132), "Place dans les sacs")
    cv.text((X1 - 28, y + 134), "2 cases à prendre · 14 libres", 21, "text2", anchor="rs")
    by = y + 210
    cv.rrect((X0 + 28, by - 30, X1 - 28, by + 30), 10, "accent", width=2)
    cv.text(((X0 + X1) / 2, by), "Tout acheter", 22, "accent", anchor="mm")
    return cv.img


def craft_rows(cv, R0):
    # « Fabricables » : avec le stock de tout le compte (sacs, banques, courrier de tous les persos).
    # ligne 1 : recette, qui la connaît, combien on peut en faire ; ligne 2 : composants, « a / il faut ».
    # composant : blanc = assez chez le perso qui la connaît ; or = assez sur le compte, mais chez d'autres persos
    # (l'infobulle dit chez qui) ; gris = il en manque.
    rows = [
        ("Barre de bronze", "Q1", [("PALADIN", "Bière", "green")], "12 possibles", "accent",
         [("Q1", "Barre de cuivre", "24 / 1", "text"), ("Q1", "Barre d'étain", "12 / 1", "gold")]),
        ("Grande hache en bronze", "Q2", [("PALADIN", "Bière", "orange")], "2 possibles", "accent",
         [("Q1", "Barre de bronze", "8 / 4", "gold"), ("Q1", "Pierre de lest", "5 / 2", "text"),
          ("Q1", "Cuir moyen", "4 / 2", "gold")]),
        ("Ceinture en bronze patiné", "Q2", [("PALADIN", "Bière", "yellow")], "il manque 1 composant", "text3",
         [("Q1", "Barre de bronze", "8 / 4", "gold"), ("Q2", "Perle de lune", "0 / 1", "text3")]),
    ]
    dot = {"orange": "#f2a46b", "yellow": "#f3d98b", "green": "#a8e0b4", "grey": "#7a7c83"}
    y = 644
    for name, q, who, can, can_c, reags in rows:
        cv.rrect((R0, y - 18, R0 + 36, y + 18), 8, "tile")
        cv.rrect((R0, y - 18, R0 + 36, y + 18), 8, q, width=2)
        cv.text((R0 + 52, y + 8), name, 21, q)
        x = R0 + 560
        for cls, pn, diff in who:
            cv.dot(x + 6, y + 1, 6, dot[diff])
            cv.text((x + 20, y + 8), pn, 19, cls)
        cv.text((CX1, y + 8), can, 19, can_c, anchor="rs")
        x = R0 + 52
        yy = y + 46
        for rq, rn, cnt, c in reags:
            cv.rrect((x, yy - 13, x + 26, yy + 13), 6, "tile")
            cv.rrect((x, yy - 13, x + 26, yy + 13), 6, rq, width=2)
            cv.text((x + 36, yy + 6), rn, 17, "text2")
            x += int(cv.width(rn, 17) + 46)
            cv.text((x, yy + 6), cnt, 17, c)
            x += int(cv.width(cnt, 17) + 44)
        cv.hline(R0, CX1, y + 74)
        y += 104
    return cv.img


def mockup_disenchant_compact():
    """4.6b (disposition A validée, sans le nom des objets : l'infobulle le donne) : panneau « désenchanter » discret,
    montré seulement quand un objet des sacs est désenchantable. Icônes agrandies en grille (5 par ligne, 2 lignes au
    plus, molette au-delà), l'objet qui partira au prochain clic surligné ; survol : infobulle de l'objet, puis
    composants espérés en désenchantant (résultat probable), niveau requis, prix ; clic : le choisir ; clic droit :
    à garder. L'interrupteur « bleus et violets » reste en bas du panneau."""
    cv = Canvas()
    img_w, img_h = 1000, 760
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.d.rectangle((600, 60, 960, 720), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((780, 120), "Sacs", 26, "#c8b48a", anchor="ms")
    cv.text((780, 160), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")
    X0, Y0, X1 = 160, 60, 580
    items = ["Q2", "Q2", "Q3", "Q2", "Q2", "Q4", "Q2"]
    S, G, per = 64, 14, 5
    nrows = (len(items) + per - 1) // per
    Y1 = Y0 + 84 + nrows * (S + G) + 140
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 20, Y0 + 20, 28)
    cv.label((X0 + 60, Y0 + 40), "Désenchanter · %d" % len(items), 15)
    cv.text((X1 - 20, Y0 + 40), "Ench. 75", 16, "text3", anchor="rs")
    cv.hline(X0 + 20, X1 - 20, Y0 + 62)
    gx = X0 + (X1 - X0 - (per * S + (per - 1) * G)) // 2
    for k, q in enumerate(items):
        x = gx + (k % per) * (S + G)
        y = Y0 + 84 + (k // per) * (S + G)
        if k == 0:
            cv.rrect((x - 6, y - 6, x + S + 6, y + S + 6), 12, "hover")
        cv.rrect((x, y, x + S, y + S), 10, "tile")
        cv.rrect((x, y, x + S, y + S), 10, q, width=3)
    by = Y1 - 94
    cv.rrect((X0 + 20, by - 24, X1 - 20, by + 24), 9, "accent", width=2)
    cv.text(((X0 + X1) / 2, by), "Désenchanter", 18, "accent", anchor="mm")
    cv.text((X0 + 20, Y1 - 28), "Proposer aussi les bleus et violets", 15, "text2")
    cv.switch(X1 - 20, Y1 - 36, True, state_text=False)
    # infobulle au survol de la troisième icône (bleue)
    tx, ty = gx + 2 * (S + G) + S // 2 - 40, Y1 + 16  # sous le panneau, pour laisser voir l'interrupteur
    tw, th = 360, 236
    cv.d.rectangle((tx, ty, tx + tw, ty + th), fill=rgb("bg"), outline=(105, 107, 114), width=2)
    cv.text((tx + 16, ty + 32), "Cape de l'aigle", 19, "Q3")
    cv.text((tx + 16, ty + 58), "Lié quand équipé · Dos", 15, "text2")
    cv.text((tx + 16, ty + 82), "Tissu · Armure : 21", 15, "text2")
    cv.text((tx + 16, ty + 106), "(infobulle du jeu)", 14, "text3")
    cv.hline(tx + 16, tx + tw - 16, ty + 124)
    cv.label((tx + 16, ty + 150), "Désenchanter donnera env.", 13)
    cv.text((tx + 16, ty + 178), "Éclat brillant ×1", 16, "Q3")
    cv.text((tx + 16, ty + 202), "ou Poussière étrange ×2 (rare)", 15, "text2")
    money_text(cv, tx + tw - 16, ty + 226, [("1", "silver"), ("12", "copper")], size=15, color="text3")
    cv.text((tx + 16, ty + 226), "niv. 28 requis 50", 14, "text3")
    return cv.img


def mockup_disenchant_kept():
    """Désenchanter, seulement des objets « à garder » (07/12/2026, choix B du joueur) : le panneau s'ouvre quand même,
    objets grisés ; clic droit : le rendre au panneau ; bouton grisé (rien à désenchanter)."""
    cv = Canvas()
    img_w, img_h = 1000, 620
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.d.rectangle((600, 60, 960, 560), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((780, 120), "Sacs", 26, "#c8b48a", anchor="ms")
    cv.text((780, 160), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")
    X0, Y0, X1 = 160, 60, 580
    S, G, per = 64, 14, 5
    Y1 = Y0 + 84 + S + 140
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 20, Y0 + 20, 28)
    cv.label((X0 + 60, Y0 + 40), "Désenchanter · 0", 15)
    cv.text((X1 - 20, Y0 + 40), "Ench. 76", 16, "text3", anchor="rs")
    cv.hline(X0 + 20, X1 - 20, Y0 + 62)
    gx = X0 + (X1 - X0 - (per * S + (per - 1) * G)) // 2
    x, y = gx, Y0 + 84
    cv.rrect((x - 6, y - 6, x + S + 6, y + S + 6), 12, "hover")
    cv.rrect((x, y, x + S, y + S), 10, "bg")
    cv.rrect((x, y, x + S, y + S), 10, "line2", width=3)
    cv.text((x + S + 20, y + 40), "1 objet à garder", 17, "text3")
    by = Y1 - 94
    cv.rrect((X0 + 20, by - 24, X1 - 20, by + 24), 9, "line2", width=2)
    cv.text(((X0 + X1) / 2, by), "Désenchanter", 18, "text3", anchor="mm")
    cv.text((X0 + 20, Y1 - 28), "Proposer aussi les bleus et violets", 15, "text2")
    cv.switch(X1 - 20, Y1 - 36, True, state_text=False)
    tx, ty = x - 20, Y1 + 16
    tw, th = 380, 150
    cv.d.rectangle((tx, ty, tx + tw, ty + th), fill=rgb("bg"), outline=(105, 107, 114), width=2)
    cv.text((tx + 16, ty + 32), "Baguette magique supérieure", 19, "Q2")
    cv.text((tx + 16, ty + 58), "(infobulle du jeu)", 14, "text3")
    cv.hline(tx + 16, tx + tw - 16, ty + 76)
    cv.text((tx + 16, ty + 104), "À garder : pas proposée au désenchantement.", 15, "gold")
    cv.text((tx + 16, ty + 130), "Clic droit : la rendre au panneau.", 15, "text2")
    return cv.img


QUEST_ZONES = [("Forêt d'Elwynn", "1-10", 38, 42), ("Marche de l'Ouest", "10-20", 12, 56),
               ("Bois de la Pénombre", "18-30", 0, 47), ("Les Carmines", "15-25", 3, 41),
               ("Loch Modan", "10-20", 0, 34), ("Dun Morogh", "1-10", 0, 38), ("Classe : Prêtre", "", 4, 9)]
QUEST_LIST = [
    ("todo", "Les plans de Princesse", "9", "Marchand Lindsay · faite par Bière, Chouf"),
    ("prog", "Le collier perdu", "6", "Billy Maclure · en cours, 1 / 1"),
    ("todo", "Bijoux de famille", "12", "Billy Maclure · suite de « Le collier perdu »"),
    ("todo", "La vengeance de Gramma", "15", "Grand-mère Stonefield · faite par Chouf"),
    ("high", "Le Défias de la mine", "18", "Maréchal Dughan · requis niv. 15"),
    ("done", "Menace intérieure", "1", "Député Willem · faite"),
]
# couleur du niveau d'une quête pour un perso niv. 12, comme le jeu (adoucie) : gris (trop facile), vert, jaune
# (son niveau, à 2 près), orange (+3, +4), rouge (+5 et plus)
QUEST_DIFF = {"grey": "#7a7c83", "green": "#a8e0b4", "yellow": "#f3d98b", "orange": "#f2a46b", "red": "#f19a9a"}


def quest_color(lvl, me=12):
    d = int(lvl) - me
    if d >= 5:
        return QUEST_DIFF["red"]
    if d >= 3:
        return QUEST_DIFF["orange"]
    if d >= -2:
        return QUEST_DIFF["yellow"]
    if d >= -7:
        return QUEST_DIFF["green"]
    return QUEST_DIFF["grey"]


def _quests_frame(cv):
    frame(cv, "Quêtes", footer="9 persos",
          ingame=("PRIEST", "Prêt Asoigner", "niv. 12 · Forêt d'Elwynn · depuis 25 min"),
          stats=[
              (1300, "Trésor · 7 j", "21", "sans changement", "text2"),
              (1640, "Cette semaine", "13 h 35", "de jeu, 9 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 9", "Lapine dans 3 j 2 h", "accent"),
          ],
          spark=[0.4, 0.4, 0.4, 0.4, 0.4, 0.4, 0.4],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True), ("Savoir-faire", True), ("Repaire", True)],
                [("Quêtes", True)]])
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    # ligne du haut : perso regardé, résumé, recherche
    y = 270
    dx0, dx1 = CX0, CX0 + 380
    cv.rrect((dx0, y - 22, dx1, y + 22), 8, "tile")
    cv.rrect((dx0, y - 22, dx1, y + 22), 8, "line2", width=2)
    cv.text((dx0 + 16, y + 8), "Prêt Asoigner", 21, "PRIEST")
    cv.text((dx0 + 16 + cv.width("Prêt Asoigner", 21) + 10, y + 8), "niv. 12", 17, "text3")
    cv.text((dx1 - 14, y + 8), "v", 18, "text2", anchor="rs")
    cv.text((dx1 + 30, y + 8), "174 faites · 2 en cours · 1 412 pour ce perso", 19, "text2")
    sx0 = CX1 - 300
    cv.rrect((sx0, y - 22, CX1, y + 22), 8, "tile")
    cv.rrect((sx0, y - 22, CX1, y + 22), 8, "line2", width=2)
    cv.icon("Search32", sx0 + 12, y - 11, 22, "text3")
    cv.text((sx0 + 46, y + 8), "Chercher une quête", 18, "text3")


def _quest_map(cv, x0, y0, x1, y1, markers=True, hl=None):
    """Carte de la zone (dessin : en jeu, les tuiles de la carte du monde lues dans le client), et les donneurs
    des quêtes : « ! » or à faire, « ? » or en cours, rond vert fait, estompé trop haut."""
    d = cv.d
    d.rectangle((x0, y0, x1, y1), fill=(44, 42, 36))
    # relief et routes esquissés
    d.polygon([(x0 + 60, y0 + 90), (x0 + 360, y0 + 40), (x0 + 560, y0 + 160), (x0 + 480, y0 + 380),
               (x0 + 200, y0 + 420), (x0 + 40, y0 + 260)], fill=(56, 60, 46))
    d.polygon([(x0 + 520, y0 + 420), (x1 - 60, y0 + 380), (x1 - 40, y1 - 120), (x0 + 600, y1 - 60)],
              fill=(52, 56, 44))
    d.ellipse((x0 + 380, y1 - 260, x0 + 560, y1 - 140), fill=(48, 64, 72))
    d.line([(x0 + 40, y0 + 520), (x0 + 300, y0 + 470), (x0 + 520, y0 + 300), (x1 - 80, y0 + 200)],
           fill=(92, 84, 66), width=5)
    d.line([(x0 + 300, y0 + 470), (x0 + 360, y1 - 40)], fill=(92, 84, 66), width=5)
    d.rectangle((x0, y0, x1, y1), outline=rgb("line2"), width=2)
    cv.text((x0 + 18, y1 - 18), "carte de la zone (lue dans le jeu)", 16, "text3")
    if not markers:
        return
    pts = [(x0 + 520, y0 + 300, "todo"), (x0 + 610, y0 + 520, "prog"), (x0 + 630, y0 + 548, "todo"),
           (x0 + 300, y0 + 470, "high"), (x0 + 180, y0 + 330, "done")]
    for k, (mx, my, st) in enumerate(pts):
        if hl is not None and k == hl:
            d.ellipse((mx - 26, my - 26, mx + 26, my + 26), outline=rgb("white"), width=2)
        if st == "done":
            d.ellipse((mx - 11, my - 11, mx + 11, my + 11), fill=rgb("gain"))
        else:
            col = "line2" if st == "high" else "gold"
            d.ellipse((mx - 16, my - 16, mx + 16, my + 16), fill=rgb("bg"), outline=rgb(col), width=3)
            cv.text((mx, my + 1), "!" if st != "prog" else "?", 22, col, "Medium", anchor="mm")


def _quest_state(cv, cx, cy, state, r=12):
    d = cv.d
    if state == "done":
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=rgb("gain"))
        cv.icon("Check32", cx - r + 3, cy - r + 3, 2 * r - 6, "bg")
    elif state == "prog":
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=rgb("gold"), width=2)
        cv.dot(cx, cy, 5, "gold")
    else:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=rgb("line2" if state == "high" else "text2"), width=2)


def _zone_row(cv, x0, x1, y, z, on, bar=True):
    name, lvl, done, tot = z
    if on:
        cv.d.rectangle((x0 - 14, y - 28, x1 + 10, y + 30), fill=rgb("hover"))
    cv.text((x0, y + 6), name, 20, "white" if on else "text")
    if on:
        cv.dot(int(x0 + cv.width(name, 20) + 14), y - 2, 4, "accent")
    cv.text((x0 + 330, y + 6), lvl, 17, "text3")
    cv.text((x1, y + 6), "%d / %d" % (done, tot), 17, "accent" if done == tot else "text", anchor="rs")
    if bar:
        cv.d.rectangle((x0, y + 20, x1, y + 22), fill=rgb("line2"))
        cv.d.rectangle((x0, y + 20, x0 + (x1 - x0) * done / tot, y + 22), fill=rgb("PRIEST"))


def mockup_quests_a():
    """6.1, proposition A : carte de la zone à gauche (donneurs de quêtes dessus) ; à droite, deux onglets :
    « Zones » (liste des zones, faites / total) et « Quêtes » (celles de la zone choisie). Clic sur une zone :
    la carte s'affiche et l'onglet Quêtes s'ouvre ; survol d'une quête : son donneur entouré sur la carte."""
    cv = Canvas()
    cv.coins = True
    _quests_frame(cv)
    M0, M1, MY0, MY1 = CX0, CX0 + 1080, 330, 1250
    cv.label((M0, 350 - 20), "Forêt d'Elwynn · 38 faites sur 42")
    _quest_map(cv, M0, MY0 + 20, M1, MY1, hl=1)
    R0, R1 = M1 + 50, CX1
    # onglets
    px = R0
    for name, on in (("Zones", False), ("Quêtes · Forêt d'Elwynn", True)):
        cv.text((px, 344), name, 20, "white" if on else "text2")
        if on:
            cv.hline(int(px), int(px + cv.width(name, 20)), 358, "text")
        px += cv.width(name, 20) + 34
    cv.hline(R0, R1, 372)
    y = 420
    for k, (st, name, lvl, sub) in enumerate(QUEST_LIST):
        if k == 1:
            cv.d.rectangle((R0 - 12, y - 28, R1 + 8, y + 44), fill=rgb("hover"))
        _quest_state(cv, R0 + 12, y - 2, st)
        # niveau puis nom, de la couleur de difficulté pour ce perso (faite : estompée)
        col = "text3" if st == "done" else quest_color(lvl)
        tag = "[%s]" % lvl
        cv.text((R0 + 40, y + 6), tag, 18, col, "Medium")
        cv.text((R0 + 40 + cv.width(tag, 18, "Medium") + 10, y + 6), name, 20, col)
        cv.text((R0 + 40, y + 32), sub, 15, "text3")
        y += 76
    y += 4
    cv.text((R0, y), "Pas faites seulement", 17, "text2")
    cv.switch(R1, y - 8, False, state_text=False)
    # vignette de l'autre onglet
    cv.label((R0, 1010), "onglet Zones :")
    yy = 1060
    for k, z in enumerate(QUEST_ZONES[:3]):
        _zone_row(cv, R0, R1, yy, z, k == 0)
        yy += 64
    return cv.img


def mockup_quests_b():
    """6.1, proposition B : carte de la zone à gauche ; à droite la liste des zones, et la zone choisie se déplie
    sur place pour montrer ses quêtes (les autres zones restent repliées dessous). Clic sur une autre zone : elle
    se déplie, la carte change. Survol d'une quête : son donneur entouré sur la carte."""
    cv = Canvas()
    cv.coins = True
    _quests_frame(cv)
    M0, M1, MY0, MY1 = CX0, CX0 + 1080, 330, 1250
    cv.label((M0, 350 - 20), "Forêt d'Elwynn · 38 faites sur 42")
    _quest_map(cv, M0, MY0 + 20, M1, MY1, hl=1)
    R0, R1 = M1 + 50, CX1
    cv.label((R0, 330), "Zone")
    cv.label((R0 + 330, 330), "Niv.")
    cv.label((R1, 330), "Faites", right=True)
    cv.hline(R0, R1, 348)
    y = 396
    _zone_row(cv, R0, R1, y, QUEST_ZONES[0], True, bar=False)
    y += 52
    # quêtes de la zone dépliée
    for k, (st, name, lvl, sub) in enumerate(QUEST_LIST):
        if k == 1:
            cv.d.rectangle((R0 + 8, y - 24, R1 + 8, y + 40), fill=rgb("hover"))
        _quest_state(cv, R0 + 32, y - 2, st, r=10)
        cv.text((R0 + 56, y + 5), name, 18, "text3" if st in ("high", "done") else "text")
        cv.text((R1, y + 5), lvl, 16, "text3" if st == "high" else "text2", anchor="rs")
        cv.text((R0 + 56, y + 29), sub, 14, "text3")
        y += 66
    cv.text((R0 + 56, y - 8), "+ 37 faites (masquées)", 15, "text3")
    cv.hline(R0, R1, y + 14)
    y += 60
    for z in QUEST_ZONES[1:]:
        _zone_row(cv, R0, R1, y, z, False)
        y += 64
    return cv.img


DAILY_CHARS = [  # classe, nom, niveau
    ("PALADIN", "Bière Bénite", 60), ("ROGUE", "Arsène Lupink", 58), ("PRIEST", "Prêt Asoigner", 47),
    ("MAGE", "Chouf Lambic", 44), ("WARRIOR", "Brute Épaisse", 38), ("WARLOCK", "Satan Lespieds", 31),
    ("HUNTER", "Lapine Agile", 24), ("SHAMAN", "Orage Grondant", 19), ("DRUID", "Cerf Pillière", 12),
]
# journalière, lieu, niveau requis, gain (or), état par perso : d faite, t à faire, n pas encore (niveau)
DAILY_QUESTS = [
    ("La pêche du jour", "Hurlevent", 10, "4 pa", list("ddtdtdtdt")),
    ("Ravitailler le camp", "Hinterlands", 45, "6 po", list("dttnnnnnn")),
    ("Les cristaux corrompus", "Gangrebois", 50, "7 po", list("ddnnnnnnn")),
    ("Chasse aux élites", "Maleterres de l'Est", 55, "9 po", list("tdnnnnnnn")),
    ("Cuisine du chef", "Forgefer", 20, "2 po", list("dtttdtdnn")),
    ("Herbes de la vallée", "Les Tarides", 15, "1 po", list("ddtdtddtn")),
]


def _daily_totals():
    sts = [st for q in DAILY_QUESTS for st in q[4]]
    return sts.count("d"), sum(1 for st in sts if st != "n")


def _daily_frame(cv):
    dn, pn = _daily_totals()
    frame(cv, "Chaque jour", footer="9 persos",
          ingame=("PALADIN", "Bière Bénite", "Paladin · niveau 60 · Gangrebois · depuis 40 min"),
          stats=[
              (1218, "Trésor · 7 j", "184", "+12", "gain"),
              (1533, "Cette semaine", "18 h 40", "de jeu, 9 persos", "text2"),
              (1787, "Chaque jour", "%d / %d" % (dn, pn), "remise dans 7 h 12", "text2"),
              (2020, "Repos plein", "2 / 9", "Cerf dans 4 h", "accent"),
          ],
          spark=[0.2, 0.3, 0.3, 0.5, 0.55, 0.7, 0.8],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Progression", True), ("Savoir-faire", True), ("Repaire", True)],
                [("Quêtes", True), ("Chaque jour", True)]])
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")


def _daily_cell(cv, cx, cy, st, r=13):
    """Case d'une journalière : faite (rond plein violet pâle, coche), à faire (cercle), pas encore (petit trait)."""
    if st == "d":
        cv.dot(cx, cy, r, "daily")
        cv.icon("Check32", cx - r + 4, cy - r + 4, 2 * r - 8, "bg")
    elif st == "t":
        cv.d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=rgb("text2"), width=2)
    else:
        cv.d.line((cx - 7, cy, cx + 7, cy), fill=rgb("line2"), width=3)


def mockup_daily_a():
    """7.1, proposition A : une grille. Une ligne par journalière (nom, lieu, niveau, gain), une colonne par perso ;
    case faite / à faire / pas encore. En haut : le temps avant la remise à zéro et le total du jour."""
    cv = Canvas()
    cv.coins = True
    _daily_frame(cv)
    y = 286
    cv.label((CX0, y), "Aujourd'hui · %d faites sur %d possibles" % _daily_totals())
    cv.text((CX1, y + 2), "Remise à zéro dans 7 h 12", 19, "text2", anchor="rs")
    # en-têtes : un perso par colonne (icône + prénom, couleur de classe)
    C0 = 1100
    CW = (CX1 + 10 - C0) // len(DAILY_CHARS)
    hy = 372
    for k, (cls, name, lvl) in enumerate(DAILY_CHARS):
        cx = C0 + k * CW + CW // 2
        cv.rrect((cx - 22, hy - 50, cx + 22, hy - 6), 9, "tile")
        cv.rrect((cx - 22, hy - 50, cx + 22, hy - 6), 9, cls, width=2)
        first = name.split(" ")[0]
        cv.text((cx, hy + 22), first, 17, cls, anchor="ms")
        cv.text((cx, hy + 44), "niv. %d" % lvl, 15, "text3", anchor="ms")
    cv.label((CX0, hy + 40), "Journalière")
    cv.label((1010, hy + 40), "Gain", right=True)
    cv.hline(CX0, CX1, hy + 62)
    y = hy + 116
    for i, (name, where, req, gain, states) in enumerate(DAILY_QUESTS):
        if i == 1:
            cv.d.rectangle((CX0 - 18, y - 36, CX1 + 18, y + 40), fill=rgb("hover"))
        cv.text((CX0, y), name, 22, "text")
        cv.text((CX0, y + 28), "%s · requis niv. %d" % (where, req), 17, "text3")
        amt, kind = gain.split(" ")
        coin(cv, 1010, y + 14, amt, "gold" if kind == "po" else "silver")
        for k, st in enumerate(states):
            _daily_cell(cv, C0 + k * CW + CW // 2, y + 6, st)
        cv.hline(CX0, CX1, y + 48, "line")
        y += 90
    # bilan par perso
    cv.label((CX0, y + 14), "Faites / possibles")
    for k in range(len(DAILY_CHARS)):
        sts = [q[4][k] for q in DAILY_QUESTS]
        d_, p_ = sts.count("d"), sum(1 for s in sts if s != "n")
        cv.text((C0 + k * CW + CW // 2, y + 16), "%d / %d" % (d_, p_), 19,
                "accent" if d_ == p_ else "text", anchor="ms")
    # infobulle de la ligne survolée
    tx0, ty0, tx1 = 1120, 1072, 1760
    cv.rrect((tx0, ty0, tx1, ty0 + 230), 10, "tip")
    cv.rrect((tx0, ty0, tx1, ty0 + 230), 10, "edge", width=2)
    cv.text((tx0 + 24, ty0 + 44), "Ravitailler le camp", 22, "daily")
    cv.text((tx0 + 24, ty0 + 76), "Donnée par Fermier Dalson · Hinterlands", 17, "text2")
    cv.text((tx0 + 24, ty0 + 120), "Faite : Bière", 18, "text")
    cv.text((tx0 + 24, ty0 + 150), "À faire : Arsène, Prêt", 18, "text")
    cv.text((tx0 + 24, ty0 + 180), "Pas encore (niv. 45) : Chouf, Brute, Satan, Lapine, Orage, Cerf", 18, "text3")
    cv.text((tx0 + 24, ty0 + 212), "Gain : 6 po · réputation Aube d'argent +250", 16, "text3")
    return cv.img


def mockup_daily_b():
    """7.1, proposition B : les persos à gauche (faites / possibles, petite barre) ; à droite, les journalières du
    perso choisi, avec leur lieu, leur gain et les autres persos qui l'ont faite aujourd'hui."""
    cv = Canvas()
    cv.coins = True
    _daily_frame(cv)
    y = 286
    cv.label((CX0, y), "Aujourd'hui · %d faites sur %d possibles" % _daily_totals())
    cv.text((CX1, y + 2), "Remise à zéro dans 7 h 12", 19, "text2", anchor="rs")
    cv.hline(CX0, CX1, y + 22)
    L1 = CX0 + 560
    SEL = 2  # perso choisi
    yy = 372
    for k, (cls, name, lvl) in enumerate(DAILY_CHARS):
        sts = [q[4][k] for q in DAILY_QUESTS]
        d_, p_ = sts.count("d"), sum(1 for s in sts if s != "n")
        if k == SEL:
            cv.d.rectangle((CX0 - 18, yy - 44, L1 - 10, yy + 44), fill=rgb("hover"))
        cv.rrect((CX0, yy - 26, CX0 + 52, yy + 26), 10, "tile")
        cv.rrect((CX0, yy - 26, CX0 + 52, yy + 26), 10, cls, width=2)
        cv.text((CX0 + 74, yy - 2), name, 22, cls)
        if k == SEL:
            cv.dot(int(CX0 + 74 + cv.width(name, 22) + 14), yy - 10, 4, "accent")
        cv.text((CX0 + 74, yy + 24), "niv. %d" % lvl, 16, "text3")
        cv.text((L1 - 40, yy + 6), "%d / %d" % (d_, p_), 20, "accent" if d_ == p_ else "text", anchor="rs")
        cv.d.rectangle((CX0 + 74, yy + 36, L1 - 40, yy + 38), fill=rgb("line2"))
        if p_:
            cv.d.rectangle((CX0 + 74, yy + 36, CX0 + 74 + (L1 - 40 - CX0 - 74) * d_ / p_, yy + 38), fill=rgb("daily"))
        yy += 98
    cv.d.line((L1 + 20, 330, L1 + 20, 1290), fill=rgb("line2"), width=2)
    R0 = L1 + 70
    cv.label((R0, 352), "Journalières de Prêt Asoigner")
    cv.label((CX1, 352), "Gain", right=True)
    cv.hline(R0, CX1, 372)
    y = 428
    k = SEL
    for i, (name, where, req, gain, states) in enumerate(DAILY_QUESTS):
        st = states[k]
        if st == "n":
            continue
        _daily_cell(cv, R0 + 14, y - 2, st)
        cv.text((R0 + 46, y + 4), name, 22, "text3" if st == "d" else "text")
        others = [DAILY_CHARS[j][1].split(" ")[0] for j, s in enumerate(states) if s == "d" and j != k]
        sub = where + (" · faite aussi par " + ", ".join(others) if others else "")
        cv.text((R0 + 46, y + 32), sub, 16, "text3")
        amt, kind = gain.split(" ")
        coin(cv, CX1, y + 10, amt, "gold" if kind == "po" else "silver")
        y += 84
    cv.hline(R0, CX1, y - 30)
    cv.label((R0, y + 10), "Plus tard (niveau)")
    y += 58
    for name, where, req, gain, states in DAILY_QUESTS:
        if states[k] == "n":
            _daily_cell(cv, R0 + 14, y - 2, "n")
            cv.text((R0 + 46, y + 4), name, 20, "text3")
            cv.text((CX1, y + 4), "requis niv. %d" % req, 17, "text3", anchor="rs")
            y += 60
    y += 20
    cv.text((R0, y + 10), "Pas faites seulement", 17, "text2")
    cv.switch(CX1, y + 2, False, state_text=False)
    return cv.img


def notes_icon(cv, cx, cy, r, color, dot=False):
    """Feuille de notes au trait (Quoi de neuf) : page à coins arrondis, trois lignes ; dot : notes pas encore lues."""
    c = rgb(color)
    w = max(2, int(r * 0.16))
    cv.d.rounded_rectangle((cx - r * 0.72, cy - r, cx + r * 0.72, cy + r), int(r * 0.25), outline=c, width=w)
    for k in range(3):
        yy = cy - r * 0.45 + k * r * 0.45
        cv.d.line((cx - r * 0.38, yy, cx + (r * 0.38 if k < 2 else r * 0.1), yy), fill=c, width=w)
    if dot:
        cv.dot(int(cx + r * 0.75), int(cy - r * 0.95), 5, "accent")


def _client_head(cv, x0, y0, x1, title=None, active=None):
    """En-tête des fenêtres du client : logo, titre de la vue, version du client, Quoi de neuf, Réglages."""
    cv.logo(x0 + 40, y0 + 36, 48)
    cv.label((x0 + 106, y0 + 70), "Hydre", size=24, color="text", track=0.55)
    if title:
        cv.text((x0 + 106 + 170, y0 + 70), "·  " + title, 22, "text2")
    notes_icon(cv, x1 - 110, y0 + 60, 15, "white" if active == "notes" else "accent", dot=active is None)
    gear_icon(cv, x1 - 58, y0 + 60, 15, "white" if active == "settings" else "accent")
    cv.hline(x0 + 40, x1 - 40, y0 + 112)


def _client_main(cv, x0, y0, x1, y1):
    """Fenêtre principale du client PC : addon, sauvegardes. La feuille ouvre Quoi de neuf, la roue les Réglages."""
    cv.d.rectangle((x0, y0, x1, y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    _client_head(cv, x0, y0, x1)
    X0, X1 = x0 + 40, x1 - 40
    y = y0 + 168
    cv.label((X0, y), "Addon")
    y += 64
    cv.text((X0, y), "0.6.6", 44, "text", "Light")
    cv.text((X0 + cv.width("0.6.6", 44, "Light") + 20, y), "dans le jeu", 20, "text2")
    cv.text((X0, y + 40), "nouvelle version : 0.7.0 · publiée le 02/12/2026", 19, "accent")
    cv.button(X1, y - 10, "Mettre à jour")
    y += 96
    cv.text((X0, y), "Jeu ouvert : redémarrage complet après la mise à jour (nouveaux fichiers).", 18, "text3")
    y += 44
    cv.hline(X0, X1, y)
    y += 52
    cv.label((X0, y), "Sauvegardes")
    y += 42
    cv.text((X0, y), "Réglages d'Hydre (tous les persos)", 20, "text")
    cv.text((X1, y), "Restaurer", 18, "text2", anchor="rs")
    cv.text((X0, y + 30), "5 copies · la dernière avant la mise à jour du 30/11/2026", 17, "text3")
    y += 74
    cv.text((X0, y), "Version précédente de l'addon : 0.6.5", 20, "text")
    cv.text((X1, y), "Remettre", 18, "text2", anchor="rs")
    cv.text((X0, y + 30), "si la nouvelle version pose problème", 17, "text3")


def _client_settings(cv, x0, y0, x1, y1):
    """Réglages du client (roue en haut à droite, ou clic droit sur l'icône près de l'horloge)."""
    cv.d.rectangle((x0, y0, x1, y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    _client_head(cv, x0, y0, x1, "Réglages", "settings")
    X0, X1 = x0 + 40, x1 - 40

    def opt(y, text, on, sub=None):
        cv.text((X0, y), text, 20, "text" if on else "text2")
        if sub:
            cv.text((X0, y + 28), sub, 17, "text3")
        cv.switch(X1, y - 8, on)

    y = y0 + 168
    cv.label((X0, y), "Démarrage")
    opt(y + 58, "Lancer avec Windows", True)
    opt(y + 128, "Démarrer réduit", True, "seulement l'icône près de l'horloge, pas de fenêtre")
    opt(y + 210, "La croix réduit au lieu de fermer", True, "pour fermer : clic droit sur l'icône » Fermer")
    y += 268
    cv.hline(X0, X1, y)
    y += 46
    cv.label((X0, y), "Mises à jour")
    opt(y + 58, "Chercher les mises à jour", True, "au démarrage, puis toutes les 6 h")
    opt(y + 140, "Installer toutes seules", False, "sinon : l'icône prévient, on clique « Mettre à jour »")
    y += 198
    cv.hline(X0, X1, y)
    y += 46
    cv.label((X0, y), "Dossier du jeu")
    cv.text((X1, y + 2), "Changer", 18, "text2", anchor="rs")
    y += 40
    cv.text((X0, y), r"E:\World of Warcraft\_forever_", 20, "text")
    cv.dot(X0 + 6, y + 30, 5, "gold")
    cv.text((X0 + 24, y + 36), "PC de développement : dossier de l'addon relié au dépôt, le client n'y installe rien", 17,
            "text2")
    y += 76
    cv.hline(X0, X1, y)
    y += 46
    cv.label((X0, y), "Client PC")
    cv.text((X1, y + 2), "0.1.0 · à jour", 18, "text2", anchor="rs")


def _client_notes(cv, x0, y0, x1, y1):
    """Quoi de neuf (feuille à côté de la roue) : notes des versions, la plus récente en premier (CHANGELOG.md)."""
    cv.d.rectangle((x0, y0, x1, y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    _client_head(cv, x0, y0, x1, "Quoi de neuf", "notes")
    X0, X1 = x0 + 40, x1 - 40
    y = y0 + 168
    for ver, date, tag, lines in (
            ("0.7.0", "02/12/2026", "nouvelle", ["Commande d'essai /hydre journalieres : combien de journalières",
                                                 "connaît la base QuestieDB, et le temps avant la remise à zéro.",
                                                 "Chaque jour (étape 7) : maquette validée, module en attente."]),
            ("0.6.6", "02/12/2026", "dans le jeu", ["Courrier : clic droit sur un objet : gardé sur vous ; une croix",
                                                    "ferme le panneau jusqu'à la prochaine boîte aux lettres."])):
        cv.text((X0, y), ver, 26, "text", "Medium")
        cv.text((X0 + cv.width(ver, 26, "Medium") + 18, y), date, 18, "text3")
        cv.text((X1, y), tag, 17, "accent" if tag == "nouvelle" else "text2", anchor="rs")
        y += 40
        for line in lines:
            cv.text((X0, y), line, 19, "text" if tag == "nouvelle" else "text2")
            y += 31
        y += 34
    cv.text((X0, y), "Versions plus anciennes : faire défiler", 17, "text3")


def _client_tray(cv, x0, x1, ybar):
    """Barre des tâches de Windows (bas de l'écran), icône d'Hydre près de l'horloge et son menu (clic droit)."""
    d = cv.d
    d.rectangle((x0, ybar, x1, ybar + 70), fill=(32, 33, 36))
    # autres icônes, horloge
    for k in range(3):
        d.rounded_rectangle((x1 - 420 + k * 50, ybar + 22, x1 - 396 + k * 50, ybar + 46), 5, fill=(70, 72, 78))
    hx = x1 - 270
    cv.logo(hx - 18, ybar + 17, 36)
    cv.dot(hx + 16, ybar + 18, 6, "accent")  # une mise à jour attend
    cv.text((x1 - 30, ybar + 30), "14:32", 18, "text", anchor="rs")
    cv.text((x1 - 30, ybar + 56), "02/12/2026", 15, "text2", anchor="rs")
    # menu
    mw, items = 430, [("Ouvrir Hydre", "text"), ("Mettre à jour (0.7.0)", "accent"),
                      ("Chercher les mises à jour", "text"), ("Réglages", "text"), (None, None), ("Fermer", "text")]
    mh = 34 + sum(20 if t is None else 48 for t, _ in items)
    mx0, my1 = hx - mw + 60, ybar - 14
    my0 = my1 - mh
    cv.rrect((mx0, my0, mx0 + mw, my1), 10, "tip")
    cv.rrect((mx0, my0, mx0 + mw, my1), 10, "edge", width=2)
    y = my0 + 17
    for k, (t, c) in enumerate(items):
        if t is None:
            cv.hline(mx0 + 20, mx0 + mw - 20, y + 10, "line2")
            y += 20
            continue
        if k == 2:
            d.rectangle((mx0 + 8, y, mx0 + mw - 8, y + 46), fill=rgb("hover"))
        cv.text((mx0 + 28, y + 31), t, 20, c)
        y += 48
    cv.text((x0 + 30, ybar + 44), "clic gauche sur l'icône : ouvrir · clic droit : ce menu", 17, "text3")


def mockup_client():
    """8.1 : le client PC (mises à jour). À gauche : la fenêtre (nouvelle version à installer), puis Quoi de neuf
    (feuille à côté de la roue, point turquoise : notes pas encore lues). À droite : les
    Réglages (démarrage avec Windows, réduit près de l'horloge ; mises à jour ; dossier du jeu). En bas : l'icône
    près de l'horloge et son menu du clic droit (ouvrir, mettre à jour, chercher, réglages, fermer)."""
    cv = Canvas()
    _client_main(cv, 60, 40, 1110, 640)
    _client_notes(cv, 60, 680, 1110, 1240)
    _client_settings(cv, 1170, 40, 2220, 970)
    _client_tray(cv, 0, W, 1290)
    return cv.img


def _client_main_questie(cv, x0, y0, x1, y1, state):
    """Fenêtre principale du client avec la section QuestieDB (sous l'addon). state : « absent » (pas installé,
    bouton Installer) ou « update » (installé, nouvelle version chez ses auteurs)."""
    cv.d.rectangle((x0, y0, x1, y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    _client_head(cv, x0, y0, x1)
    X0, X1 = x0 + 40, x1 - 40
    y = y0 + 168
    cv.label((X0, y), "Addon")
    y += 64
    cv.text((X0, y), "0.7.9", 44, "text", "Light")
    cv.text((X0 + cv.width("0.7.9", 44, "Light") + 20, y), "dans le jeu · à jour", 20, "text2")
    y += 60
    cv.hline(X0, X1, y)
    y += 52
    cv.label((X0, y), "QuestieDB · pour le module Quêtes")
    y += 64
    if state == "absent":
        cv.text((X0, y), "pas installé", 30, "text2", "Light")
        cv.text((X0, y + 40), "base des quêtes, gratuite : sans elle, la rubrique Quêtes reste vide", 18, "text3")
        cv.button(X1, y - 10, "Installer", primary=True)
        y += 84
        cv.text((X0, y), "Prise chez ses auteurs : github.com/Questie/QuestieDB (version Forever).", 17, "text3")
    else:
        cv.text((X0, y), "1.1.8", 44, "text", "Light")
        cv.text((X0 + cv.width("1.1.8", 44, "Light") + 20, y), "dans le jeu", 20, "text2")
        cv.text((X0, y + 40), "nouvelle version : 1.1.9 · publiée le 02/12/2026", 19, "accent")
        cv.button(X1, y - 10, "Mettre à jour")
        y += 84
        cv.text((X0, y), "Jeu ouvert : un /reload ne suffit pas, redémarrage complet après la mise à jour.", 17,
                "text3")
    y += 44
    cv.hline(X0, X1, y)
    y += 52
    cv.label((X0, y), "Sauvegardes")
    y += 42
    cv.text((X0, y), "Réglages d'Hydre (tous les persos)", 20, "text")
    cv.text((X1, y), "Restaurer", 18, "text2", anchor="rs")


def _client_settings_questie(cv, x0, y0, x1, y1):
    """Réglages du client, partie Mises à jour, avec l'option QuestieDB."""
    cv.d.rectangle((x0, y0, x1, y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    _client_head(cv, x0, y0, x1, "Réglages", "settings")
    X0, X1 = x0 + 40, x1 - 40

    def opt(y, text, on, sub=None):
        cv.text((X0, y), text, 20, "text" if on else "text2")
        if sub:
            cv.text((X0, y + 28), sub, 17, "text3")
        cv.switch(X1, y - 8, on)

    y = y0 + 168
    cv.label((X0, y), "Mises à jour")
    opt(y + 58, "Chercher les mises à jour", True, "au démarrage, puis toutes les 6 h")
    opt(y + 140, "Installer toutes seules", False, "sinon : l'icône prévient, on clique « Mettre à jour »")
    opt(y + 222, "S'occuper de QuestieDB", True, "l'installer et la tenir à jour avec Hydre (module Quêtes)")
    y += 280
    cv.hline(X0, X1, y)
    y += 46
    cv.text((X0, y), "Coupé : la section QuestieDB disparaît, le client n'y touche plus", 17, "text3")
    cv.text((X0, y + 30), "(pour ceux qui l'installent autrement, par exemple avec CurseForge).", 17, "text3")


def mockup_client_questie():
    """8.4 : QuestieDB dans le client PC. À gauche : pas installée (bouton Installer, turquoise : action principale) ;
    au milieu : installée, nouvelle version chez ses auteurs ; à droite : l'option dans les Réglages. Rien n'est
    redistribué : le client la télécharge directement dans les publications officielles de Questie/QuestieDB."""
    cv = Canvas()
    _client_main_questie(cv, 40, 40, 760, 860, "absent")
    _client_main_questie(cv, 800, 40, 1520, 860, "update")
    _client_settings_questie(cv, 1560, 40, 2240, 700)
    return cv.img.crop((0, 0, cv.img.width, 900))


# --------------------------------------------------------------------------- page du site (présentation de l'addon)
class PageCanvas(Canvas):
    """Toile de la taille d'une page web entière (largeur 1140 px à l'écran, dessinée à 2x)."""

    def __init__(self, w, h):
        self.img = Image.new("RGB", (w, h), rgb("bg"))
        self.d = ImageDraw.Draw(self.img)


SITE_MODULES = [
    ("Personnages", "Tous vos persos d'un coup d'œil : niveau, or, repos, métiers, où ils sont et depuis quand."),
    ("Trésor et inventaire", "L'or du compte sur 7 jours, et la recherche d'un objet dans tous les sacs, banques "
                             "et courriers."),
    ("Progression", "Sorts et talents à apprendre, ce qu'il manque au maître de classe, l'XP et le repos du compte."),
    ("Savoir-faire", "Monter un métier pas à pas, ce qu'il faut acheter, ce que le compte possède déjà, "
                     "désenchanter."),
    ("Repaire", "Ranger les sacs et la banque, et envoyer chaque objet au bon perso par le courrier."),
    ("Quêtes", "Toutes les quêtes du jeu sur la carte de la zone, faites ou non, pour chaque perso."),
]


def _shot(cv, name, box, r=14):
    """Capture d'un écran d'Hydre (maquette validée), coins arrondis, fin liseré."""
    x0, y0, x1, y1 = box
    im = Image.open(DOCS / name).convert("RGB").resize((x1 - x0, y1 - y0), Image.LANCZOS)
    mask = Image.new("L", (im.width * SS, im.height * SS), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, im.width * SS - 1, im.height * SS - 1), r * SS, fill=255)
    cv.img.paste(im, (x0, y0), mask.resize(im.size, Image.LANCZOS))
    cv.rrect(box, r, "edge", width=2)


def _site_nav(cv, w, active=None):
    cv.logo(120, 44, 52)
    cv.label((192, 80), "Hydre", size=24, color="text", track=0.55)
    x = w - 120
    cv.text((x, 80), "FR · EN", 20, "text3", anchor="rs")
    x -= 150
    for name in ("GitHub", "Quoi de neuf", "Installer", "Modules")[::1]:
        cv.text((x, 80), name, 22, "white" if name == active else "text2", anchor="rs")
        x -= cv.width(name, 22) + 56
    cv.hline(120, w - 120, 130, "line2")


def _primary(cv, x, cy, s, filled=True):
    size = 24
    w, h = cv.width(s, size) + 72, 68
    if filled:
        cv.rrect((x, cy - h // 2, x + w, cy + h // 2), 12, "accent")
        cv.text((x + w / 2, cy), s, size, "bg", "Medium", anchor="mm")
    else:
        cv.rrect((x, cy - h // 2, x + w, cy + h // 2), 12, "line2", width=2)
        cv.text((x + w / 2, cy), s, size, "text2", anchor="mm")
    return x + w


def _site_install(cv, x0, x1, y):
    cv.label((x0, y), "Installer en trois étapes", 20)
    y += 70
    steps = [("1", "Télécharger le client PC", "Hydre-Client.exe, sur la page des publications. Gratuit, sans "
                                                 "compte."),
             ("2", "Il trouve WoW Forever", "et installe l'addon. Vos réglages sont copiés avant chaque mise à "
                                           "jour."),
             ("3", "Lancer le jeu", "Hydre est là : /hydre ou le bouton près de la minicarte.")]
    cw = (x1 - x0) // 3
    for i, (n, t, s) in enumerate(steps):
        x = x0 + i * cw
        cv.text((x, y + 40), n, 64, "accent", "Light")
        cv.text((x + 64, y + 4), t, 26, "text")
        words, line, yy = s.split(" "), "", y + 46
        for wd in words:
            if cv.width(line + " " + wd, 20) > cw - 110:
                cv.text((x + 64, yy), line.strip(), 20, "text2")
                yy += 30
                line = ""
            line += " " + wd
        cv.text((x + 64, yy), line.strip(), 20, "text2")
    return y + 160


def _site_footer(cv, w, y):
    cv.hline(120, w - 120, y, "line2")
    cv.logo(120, y + 40, 36)
    cv.text((172, y + 66), "Hydre · addon pour World of Warcraft (serveur WoW Forever), fait par un joueur.", 19,
            "text3")
    cv.text((w - 120, y + 66), "Code ouvert sur GitHub · licence · v0.7.2", 19, "text3", anchor="rs")
    cv.text((172, y + 100), "Hydre n'est ni fait ni soutenu par Blizzard Entertainment.", 17, "text3")


def mockup_site_a():
    """Site, proposition A : une page centrée. En haut le logo, la phrase d'accroche et les deux boutons
    (télécharger, GitHub), une grande capture ; puis les six modules en grille, l'installation en trois étapes,
    et le pied de page."""
    w, h = 2280, 4300
    cv = PageCanvas(w, h)
    cv.coins = True
    _site_nav(cv, w)
    cx = w // 2
    cv.glow(cx, 420, 260, "accent", 0.10)
    cv.logo(cx - 90, 250, 180)
    cv.text((cx, 560), "Tous vos personnages, d'un seul endroit.", 64, "text", "Light", anchor="ms")
    cv.text((cx, 626), "Un addon pour WoW Forever : un compte, plusieurs persos, comme une hydre a plusieurs têtes",
            26, "text2", anchor="ms")
    cv.text((cx, 664), "sur un seul corps. Gratuit, en français et en anglais.", 26, "text2", anchor="ms")
    bw = cv.width("Télécharger le client PC", 24) + 72 + 24 + cv.width("Voir sur GitHub", 24) + 72
    x = _primary(cv, int(cx - bw / 2), 760, "Télécharger le client PC")
    _primary(cv, x + 24, 760, "Voir sur GitHub", filled=False)
    cv.text((cx, 840), "version 0.7.2 · 02/12/2026 · Windows · WoW Forever", 19, "text3", anchor="ms")
    _shot(cv, "maquette-personnages.png", (260, 920, 2020, 920 + int(1760 * 1360 / 2280)))
    y = 920 + int(1760 * 1360 / 2280) + 160
    cv.label((260, y), "Six modules, à activer un par un", 20)
    cv.text((260, y + 64), "Chaque module se coupe dans l'écran Modules ; coupé, il disparaît du menu.", 24,
            "text2")
    y += 140
    colw = (2020 - 260) // 3
    for i, (t, s) in enumerate(SITE_MODULES):
        col, row = i % 3, i // 3
        x, yy = 260 + col * colw, y + row * 250
        cv.dot(x + 6, yy + 18, 5, "accent")
        cv.text((x + 26, yy + 28), t, 30, "text")
        words, line, ly = s.split(" "), "", yy + 74
        for wd in words:
            if cv.width(line + " " + wd, 21) > colw - 90:
                cv.text((x + 26, ly), line.strip(), 21, "text2")
                ly += 32
                line = ""
            line += " " + wd
        cv.text((x + 26, ly), line.strip(), 21, "text2")
        if row == 0:
            cv.hline(x, x + colw - 60, yy + 200, "line")
    y += 560
    _shot(cv, "maquette-quetes.png", (260, y, 1120, y + int(860 * 1360 / 2280)), 10)
    _shot(cv, "maquette-metiers.png", (1160, y, 2020, y + int(860 * 1360 / 2280)), 10)
    y += int(860 * 1360 / 2280) + 150
    y = _site_install(cv, 260, 2020, y)
    y += 60
    cv.rrect((260, y, 2020, y + 200), 16, "tile")
    cv.text((320, y + 86), "Déjà installé ?", 30, "text")
    cv.text((320, y + 132), "Le client prévient quand une version sort, et dit s'il faut un /reload ou redémarrer.",
            22, "text2")
    _primary(cv, 2020 - 60 - int(cv.width("Quoi de neuf", 24) + 72), y + 100, "Quoi de neuf", filled=False)
    _site_footer(cv, w, h - 180)
    return cv.img


def mockup_site_b():
    """Site, proposition B : accroche à gauche et capture à droite, puis une rangée par module, capture et texte
    alternés (gauche / droite), l'installation et le pied de page."""
    w, h = 2280, 5560
    cv = PageCanvas(w, h)
    cv.coins = True
    _site_nav(cv, w, "Modules")
    cv.text((120, 360), "Tous vos personnages,", 68, "text", "Light")
    cv.text((120, 440), "d'un seul endroit.", 68, "accent", "Light")
    for i, line in enumerate(("Un addon pour WoW Forever qui suit chaque perso du compte :",
                              "or, sacs, banques, métiers, quêtes, progression.",
                              "Gratuit, en français et en anglais.")):
        cv.text((120, 530 + i * 38), line, 25, "text2")
    x = _primary(cv, 120, 700, "Télécharger le client PC")
    _primary(cv, x + 24, 700, "Voir sur GitHub", filled=False)
    cv.text((120, 790), "version 0.7.2 · 02/12/2026 · Windows · WoW Forever", 19, "text3")
    cv.glow(1600, 520, 420, "accent", 0.08)
    _shot(cv, "maquette-personnages.png", (1060, 230, 2160, 230 + int(1100 * 1360 / 2280)), 12)
    y = 1000
    cv.hline(120, w - 120, y, "line2")
    y += 120
    rows = [("maquette-tresor.png", 1), ("maquette-progression-talents.png", 2),
            ("maquette-metiers.png", 3), ("maquette-repaire.png", 4), ("maquette-quetes.png", 5)]
    sw = 1100
    sh = int(sw * 1360 / 2280)
    for k, (img, mi) in enumerate(rows):
        t, s = SITE_MODULES[mi]
        left = k % 2 == 0
        sx = 120 if left else w - 120 - sw
        tx = 120 + sw + 100 if left else 120
        tw = w - 240 - sw - 100
        _shot(cv, img, (sx, y, sx + sw, y + sh), 12)
        ty = y + sh // 2 - 90
        cv.label((tx, ty), "Module", 17)
        cv.text((tx, ty + 60), t, 44, "text", "Light")
        words, line, ly = s.split(" "), "", ty + 116
        for wd in words:
            if cv.width(line + " " + wd, 24) > tw:
                cv.text((tx, ly), line.strip(), 24, "text2")
                ly += 36
                line = ""
            line += " " + wd
        cv.text((tx, ly), line.strip(), 24, "text2")
        y += sh + 110
    cv.hline(120, w - 120, y, "line2")
    y = _site_install(cv, 120, w - 120, y + 110)
    _site_footer(cv, w, h - 180)
    return cv.img


# --------------------------------------------------------------------------- infobulles (cartes)
def _tip_card(cv, x, y, w, icon_color, name, name_color, subtitle, body, extra, pips=None):
    """Carte d'infobulle : icône habillée et nom en tête, sous-titre, lignes du jeu (couleurs adoucies), puis la
    partie d'Hydre sous un trait. body / extra : listes de (gauche, droite, couleur) ; ("-", ...) = trait ;
    ("LABEL", texte) = étiquette en petites capitales ; ("$", parts) = prix en pièces. Rend la hauteur."""
    pad, ih = 28, 64
    # hauteur d'abord (même boucle à blanc), puis dessin
    def rows_h(rows):
        h = 0
        for r in rows:
            h += 24 if r[0] == "-" else (40 if r[0] == "LABEL" else 34)
        return h
    h = pad + ih + 22 + 2 + 18 + rows_h(body) + (18 + rows_h(extra) if extra else 0) + pad - 6
    cv.rrect((x, y, x + w, y + h), 8, "tile")
    cv.rrect((x, y, x + w, y + h), 8, "label", width=2)
    # tête : icône habillée, nom, sous-titre
    cv.rrect((x + pad, y + pad, x + pad + ih, y + pad + ih), 10, "bg")
    cv.rrect((x + pad, y + pad, x + pad + ih, y + pad + ih), 10, icon_color, width=2.5)
    tx = x + pad + ih + 20
    cv.text((tx, y + pad + 28), name, 27, name_color, weight="Medium")
    cv.text((tx, y + pad + 58), subtitle, 19, "text2")
    if pips:  # rangs du talent : appris (pleins), prévus (cerclés), libres (gris)
        got, planned, total = pips
        px = x + w - pad - total * 22 + 6
        for i in range(total):
            cx, cy = px + i * 22, y + pad + 20
            if i < got:
                cv.dot(cx, cy, 6, "text")
            elif i < planned:
                cv.shape((cx - 7, cy - 7, cx + 8, cy + 8),
                         lambda d, ww, hh: d.ellipse((1, 1, ww - 2, hh - 2), outline=255, width=4), "text")
            else:
                cv.dot(cx, cy, 6, "line2")
    yy = y + pad + ih + 22
    cv.hline(x + pad, x + w - pad, yy, "line2")
    yy += 18

    def draw(rows, yy):
        for r in rows:
            if r[0] == "-":
                cv.hline(x + pad, x + w - pad, yy + 10, "line2")
                yy += 24
            elif r[0] == "LABEL":
                cv.label((x + pad, yy + 26), r[1], size=16)
                yy += 40
            elif r[0] == "$":
                cv.text((x + pad, yy + 24), r[1], 21, "text2")
                xr = x + w - pad
                for amount, kind in reversed(r[2]):
                    cv.coin(int(xr - 8), yy + 17, 8, kind)
                    xr -= 22
                    cv.text((xr, yy + 24), amount, 21, "text", anchor="rs")
                    xr -= cv.width(amount, 21) + 12
                yy += 34
            else:
                left, right, color = r
                parts = left if isinstance(left, list) else [(left, color)]
                lx = x + pad
                for t, c in parts:
                    cv.text((lx, yy + 24), t, 21, c)
                    lx += cv.width(t, 21)
                if right:
                    rt, rc = right
                    cv.text((x + w - pad, yy + 24), rt, 21, rc, anchor="rs")
                yy += 34
        return yy

    yy = draw(body, yy)
    if extra:
        cv.hline(x + pad, x + w - pad, yy + 8, "line2")
        yy = draw(extra, yy + 18)
    return h


def mockup_tooltips():
    """Infobulles en une seule carte (0.7.13) : en tête l'icône habillée et le nom à la couleur de qualité, un
    sous-titre court (type et emplacement ; arbre et rang pour un talent), puis les lignes du jeu aux couleurs
    adoucies (vert du jeu » gains, jaune » or, gris » secondaire), le prix de vente en pièces, et enfin la partie
    d'Hydre sous un trait. Même carte partout où Hydre montre un objet ou un sort. Persos inventés."""
    cv = Canvas()
    cv.coins = True
    d = cv.d
    d.rectangle((40, 40, 2240, 960), fill=rgb("bg"), outline=rgb("edge"), width=2)

    # ---- gauche : Inventaire, ligne survolée puis la carte de l'objet en dessous
    x0, x1 = 90, 1120
    cv.label((x0, 112), "Inventaire · objet survolé", color="text3")
    y = 190
    d.rectangle((x0 - 18, y - 46, x1 + 18, y + 46), fill=rgb("hover"))
    cv.rrect((x0, y - 24, x0 + 48, y + 24), 8, "tile")
    cv.rrect((x0, y - 24, x0 + 48, y + 24), 8, "Q2", width=2.5)
    cv.text((x0 + 72, y + 9), "Bottes en cuir renforcé", 24, "Q2")
    cv.text((x0 + 560, y + 9), "Aube Lumière", 22, "PALADIN")
    cv.text((x0 + 560 + cv.width("Aube Lumière", 22) + 10, y + 9), "1", 22, "text2")
    cv.text((x0 + 760, y + 9), "Félix Ombrelame", 22, "ROGUE")
    cv.text((x0 + 760 + cv.width("Félix Ombrelame", 22) + 10, y + 9), "1", 22, "text2")
    cv.text((x1, y + 10), "2", 28, "text", anchor="rs")
    cv.hline(x0, x1, y + 46)

    body = [
        ("Lié quand équipé", None, "text2"),
        ("Armure : 58", None, "text"),
        ("+4 Agilité", None, "text"),
        ("+3 Endurance", None, "text"),
        ("Durabilité 40 / 40", None, "text2"),
        ("Niveau 17 requis", None, "text2"),
        ("Équipé : augmente légèrement la vitesse de course.", None, "gain"),
        ("$", "Prix de vente", [("1", "silver"), ("32", "copper")]),
    ]
    extra = [
        ("LABEL", "Chez qui"),
        ([("Aube Lumière", "PALADIN")], ("banque 1", "text2"), "text"),
        ([("Félix Ombrelame", "ROGUE")], ("porté 1", "text2"), "text"),
        ("-",),
        ([("Compte", "text2")], ("2", "white"), "text"),
        ("Banque d'Aube Lumière relevée il y a 3 j", None, "text3"),
    ]
    _tip_card(cv, x0 + 72, y + 54, 640, "Q2", "Bottes en cuir renforcé", "Q2", "Cuir · Pieds · niveau 21",
              body, extra)

    # ---- droite : Progression, talent survolé (carte à droite de l'icône)
    gx = 1240
    cv.label((gx, 112), "Progression · talent survolé", color="text3")
    for row in range(3):
        for col in range(2):
            cx, cy = gx + col * 84, 170 + row * 84
            on = (row, col) == (1, 1)
            cv.rrect((cx, cy, cx + 60, cy + 60), 10, "tile")
            cv.rrect((cx, cy, cx + 60, cy + 60), 10, "PALADIN" if (row, col) != (2, 0) else "line2",
                     width=3 if on else 2)
    body = [
        ("Augmente de 3 % vos chances d'infliger un", None, "text"),
        ("coup critique avec les armes de mêlée.", None, "text"),
    ]
    extra = [
        ("LABEL", "Plan"),
        ("Appris par ce perso : 3 / 5", None, "text"),
        ("Prévu dans le plan : 5 (encore 2 points)", None, "text2"),
        ("-",),
        ("Clic : ajouter au plan", None, "text3"),
        ("Clic droit : retirer la dernière étape", None, "text3"),
    ]
    _tip_card(cv, gx + 168 + 16, 254, 600, "PALADIN", "Conviction", "text", "Vindicte · rang 3 / 5",
              body, extra, pips=(3, 5, 5))
    return cv.img.crop((0, 0, W, 1000))


# --------------------------------------------------------------------------- Savoir-faire : réunir les composants
def fetch_icon(cv, x, y, size, color):
    """Récupérer : petit sac, flèche qui y entre."""
    s = size
    cv.rrect((x + s * 0.12, y + s * 0.38, x + s * 0.88, y + s * 0.95), s * 0.14, color, width=max(2, s * 0.08))
    cv.d.line((x + s * 0.5, y + s * 0.02, x + s * 0.5, y + s * 0.66), fill=rgb(color), width=max(2, int(s * 0.09)))
    cv.d.line((x + s * 0.3, y + s * 0.46, x + s * 0.5, y + s * 0.68), fill=rgb(color), width=max(2, int(s * 0.09)))
    cv.d.line((x + s * 0.7, y + s * 0.46, x + s * 0.5, y + s * 0.68), fill=rgb(color), width=max(2, int(s * 0.09)))


def _sf_panel(cv, X0, Y0, PW, Y1, tabs, tab, title="Hydre · monter le métier"):
    X1 = X0 + PW
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 28, Y0 + 26, 40)
    cv.label((X0 + 84, Y0 + 54), title, 17)
    cv.text((X0 + 28, Y0 + 116), "Ronce Sauvage", 22, "DRUID")
    cv.text((X1 - 28, Y0 + 116), "54 / 75", 22, "text", anchor="rs")
    bx0, bx1 = X0 + 28, X1 - 28
    cv.rrect((bx0, Y0 + 136, bx1, Y0 + 142), 3, "line2")
    cv.rrect((bx0, Y0 + 136, int(bx0 + (bx1 - bx0) * 54 / 75), Y0 + 142), 3, "DRUID")
    cv.text((X0 + 28, Y0 + 180), "Prochain but : 75, maximum du palier", 18, "text2")
    cv.text((X1 - 28, Y0 + 180), "21", 18, "text2", anchor="rs")
    x = X0 + 28
    for name in tabs:
        on = name == tab
        w = cv.width(name, 21)
        cv.text((x, Y0 + 246), name, 21, "white" if on else "text2")
        if on:
            cv.hline(int(x), int(x + w), Y0 + 258, "text")
        x += w + 34
    cv.hline(X0 + 28, X1 - 28, Y0 + 272)
    return X1


def _sf_item(cv, X0, X1, y, name, right, color="text", right_color="text", sub=None, border="Q1", sub_color="text3"):
    cv.rrect((X0 + 28, y - 14, X0 + 56, y + 14), 6, "tile")
    cv.rrect((X0 + 28, y - 14, X0 + 56, y + 14), 6, border, width=2)
    cv.text((X0 + 70, y + 7), name, 18, color)
    cv.text((X1 - 28, y + 7), right, 18, right_color, anchor="rs")
    if sub:
        cv.text((X0 + 70, y + 34), sub, 16, sub_color)
        return y + 70
    return y + 44


def mockup_fetch_a():
    """Idée du joueur (30/11/2026) : dans l'onglet Composants, une icône « récupérer » à côté de « Déjà sur le
    compte ». Chaque composant dit où il est (banque du perso, chez un autre perso). Un clic met ces composants dans
    la liste à récupérer du noyau ; Repaire (s'il est activé, sinon pas d'icône) fait le reste : à la banque du
    perso, un panneau « à récupérer » collé à la banque sort tout ; sur l'autre perso, à la boîte aux lettres, le
    panneau d'envoi de Repaire les ajoute (« pour Ronce Sauvage »). Persos inventés."""
    cv = Canvas()
    PW, GAP = 760, 40
    img_w, img_h = 40 + PW + GAP + 300 + 20 + PW + 40, 1180
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    # panneau du métier, onglet Composants
    X0, Y0 = 40, 60
    X1 = _sf_panel(cv, X0, Y0, PW, 1120, ("Étapes", "Fabrication", "Composants"), "Composants")
    y = Y0 + 310
    cv.label((X0 + 28, y), "À acheter")
    money_text(cv, X1 - 28, y + 2, [("1", "silver"), ("20", "copper")], size=19)
    cv.hline(X0 + 28, X1 - 28, y + 18)
    y += 56
    y = _sf_item(cv, X0, X1, y, "Bobine de fil grossier", "×21", "gain")
    y += 26
    cv.label((X0 + 28, y), "Déjà sur le compte")
    lw = cv.width("DÉJÀ SUR LE COMPTE", 17) + 17 * 0.32 * 17 + 20
    ix = int(X0 + 28 + lw)
    cv.rrect((ix - 6, y - 30, ix + 34, y + 8), 8, "tile")
    fetch_icon(cv, ix, y - 26, 28, "accent")
    cv.hline(X0 + 28, X1 - 28, y + 18)
    # infobulle de l'icône
    tx, ty = ix - 20, y - 150
    cv.rrect((tx, ty, tx + 470, ty + 110), 8, "tile")
    cv.rrect((tx, ty, tx + 470, ty + 110), 8, "label", width=2)
    cv.text((tx + 18, ty + 34), "Récupérer ces composants", 19, "text")
    cv.text((tx + 18, ty + 64), "Banque : sortis à la prochaine visite.", 16, "text2")
    cv.text((tx + 18, ty + 90), "Autres persos : envoyés à leur boîte aux lettres.", 16, "text2")
    y += 56
    y = _sf_item(cv, X0, X1, y, "Cuir léger", "×87", sub="46 dans vos sacs · 41 en banque", sub_color="text2")
    y = _sf_item(cv, X0, X1, y, "Cuir moyen", "×14", sub="chez Sauge Vivace (banque)", sub_color="gold")
    y = _sf_item(cv, X0, X1, y, "Teinture grise", "×4", sub="dans vos sacs", sub_color="text2")
    y += 20
    cv.text((X0 + 28, y + 8), "Après un clic : l'icône devient « 2 envois en attente ».", 16, "text3")

    # fenêtre de la banque (jeu) + panneau d'Hydre collé
    bx = X1 + GAP
    cv.d.rectangle((bx, 60, bx + 300, 760), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((bx + 150, 120), "Banque", 26, "#c8b48a", anchor="ms")
    cv.text((bx + 150, 160), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")
    PX0 = bx + 320
    PX1 = PX0 + PW
    cv.d.rectangle((PX0, 60, PX1, 760), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(PX0 + 28, 86, 40)
    cv.label((PX0 + 84, 114), "Hydre · à récupérer", 17)
    cv.text((PX0 + 28, 176), "Pour Travail du cuir (monter à 75)", 20, "text")
    cv.hline(PX0 + 28, PX1 - 28, 200)
    y = 250
    y = _sf_item(cv, PX0, PX1, y, "Cuir léger", "×41")
    y += 10
    cv.label((PX0 + 28, y + 10), "Ailleurs")
    cv.hline(PX0 + 28, PX1 - 28, y + 28)
    y += 66
    y = _sf_item(cv, PX0, PX1, y, "Cuir moyen", "×14", "text2", "text2",
                 sub="Sauge Vivace l'enverra (boîte aux lettres)")
    cv.text((PX0 + 28, y + 10), "Place dans les sacs : 3 cases à prendre · 9 libres", 18, "text2")
    by = y + 90
    cv.rrect((PX0 + 28, by - 28, PX1 - 28, by + 28), 10, "accent", width=2)
    cv.text(((PX0 + PX1) / 2, by), "Tout sortir", 21, "accent", anchor="mm")
    cv.text((PX0 + 28, 900), "Sur Sauge Vivace, à la boîte aux lettres : le panneau d'envoi de Repaire", 17, "text3")
    cv.text((PX0 + 28, 930), "montre « Cuir moyen ×14 pour Ronce Sauvage » ; « Envoyer » comme aujourd'hui.", 17,
            "text3")
    return cv.img


def mockup_fetch_route():
    """Après le clic sur « récupérer » (maquette A) : fenêtre libre d'Hydre (déplaçable, pas collée à une fenêtre du
    jeu), le trajet perso par perso pour tout faire arriver chez celui qui monte le métier. Un bloc par perso, dans
    l'ordre : ceux qui envoient d'abord, celui qui fabrique en dernier. Dans chaque bloc, ce qu'il y a à faire sur ce
    perso (sortir de la banque, envoyer par courrier, relever le courrier). Le perso EN JEU est mis en avant ; chaque
    ligne se coche toute seule (relevés d'Hydre). Le trajet est gardé dans les sauvegardes du compte : la fenêtre
    reste affichée d'un perso à l'autre (reconnexion, /reload), à la même place, quel que soit le perso connecté,
    jusqu'à ce que tout soit arrivé ou qu'on la ferme (demande du joueur, 03/12/2026). Persos inventés."""
    cv = Canvas()
    PW = 840
    img_w, img_h = 40 + PW + 40, 1150
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    X0, Y0, X1, Y1 = 40, 60, 40 + PW, 1090
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 28, Y0 + 26, 40)
    cv.label((X0 + 84, Y0 + 54), "Hydre · réunir les composants", 17)
    cv.icon("Close32", X1 - 52, Y0 + 32, 22, "accent")
    cv.text((X0 + 28, Y0 + 118), "Travail du cuir de ", 21, "text")
    cv.text((X0 + 28 + cv.width("Travail du cuir de ", 21), Y0 + 118), "Ronce Sauvage", 21, "DRUID")
    cv.text((X1 - 28, Y0 + 118), "monter à 75", 19, "text2", anchor="rs")
    y = Y0 + 160
    cv.text((X0 + 28, y), "3 persos · 2 / 6 faites", 18, "text2")
    cv.rrect((X0 + 28, y + 18, X1 - 28, y + 22), 2, "line2")
    cv.rrect((X0 + 28, y + 18, int(X0 + 28 + (X1 - X0 - 56) * 2 / 6), y + 22), 2, "accent")
    y += 70

    def check(cx, cy, state):
        if state == "done":
            cv.dot(cx, cy, 11, "line2")
            cv.icon("Check32", cx - 8, cy - 8, 16, "text2")
        elif state == "now":
            cv.dot(cx, cy, 11, "accent")
        else:
            cv.shape((cx - 11, cy - 11, cx + 12, cy + 12),
                     lambda d, w, h: d.ellipse((1, 1, w - 2, h - 2), outline=255, width=3), "label")

    def block(y, n, cls, name, tag, lines, ingame=False, done=False):
        # tête du bloc : numéro, icône de classe, nom, « EN JEU » / « à connecter » / « fait »
        if ingame:
            cv.d.rectangle((X0 + 14, y - 14, X1 - 14, y + 64 + 56 * len(lines)), fill=rgb("hover"))
        cv.text((X0 + 28, y + 30), str(n), 22, "white" if ingame else "text3", anchor="ls")
        cv.rrect((X0 + 60, y, X0 + 104, y + 44), 10, "tile")
        cv.rrect((X0 + 60, y, X0 + 104, y + 44), 10, cls, width=2.5)
        cv.text((X0 + 122, y + 22), name, 22, "text3" if done else cls)
        cv.text((X0 + 122, y + 46), tag, 16, "text3")
        if ingame:
            cv.label((X1 - 28, y + 30), "En jeu", color="accent", right=True)
        elif done:
            cv.label((X1 - 28, y + 30), "Fait", color="text3", right=True)
        else:
            cv.label((X1 - 28, y + 30), "À connecter", color="text2", right=True)
        y += 82
        for state, what, items, where in lines:
            check(X0 + 136, y - 6, state)
            tc = {"done": "text3", "now": "white", "todo": "text"}[state]
            cv.text((X0 + 162, y + 1), what, 19, tc, weight="Medium" if state == "now" else "Regular")
            cv.text((X1 - 28, y + 1), where, 17, "text3" if state == "done" else "text2", anchor="rs")
            cv.text((X0 + 162, y + 28), items, 16, "text3" if state == "done" else "text2")
            y += 56
        cv.hline(X0 + 28, X1 - 28, y - 4, "line")
        return y + 34

    y = block(y, 1, "HUNTER", "Sauge Vivace", "Chasseur · niv. 31", [
        ("done", "Sortir de la banque", "Cuir moyen 14", "banque"),
        ("done", "Envoyer à Ronce Sauvage", "Cuir moyen 14", "boîte aux lettres"),
    ], done=True)
    y = block(y, 2, "MAGE", "Basile Givre", "Mage · niv. 22", [
        ("now", "Envoyer à Ronce Sauvage", "Teinture grise 4 · dans vos sacs", "boîte aux lettres"),
    ], ingame=True)
    y = block(y, 3, "DRUID", "Ronce Sauvage", "Druide · niv. 26 · fabrique", [
        ("todo", "Relever le courrier", "Cuir moyen 14 · Teinture grise 4", "boîte aux lettres"),
        ("todo", "Sortir de la banque", "Cuir léger 41", "banque"),
        ("todo", "Monter le métier", "tout est là : onglet Fabrication", "métier"),
    ])
    cv.label((X0 + 28, y + 6), "Encore à acheter ou trouver")
    cv.text((X0 + 28, y + 44), "Bobine de fil grossier 21 (acheter) · Cuir moyen 6 (trouver)", 17, "text2")
    return cv.img


def mockup_fetch_inbox():
    """Récupérer, étape 4 (idée du joueur, 03/12/2026) : à la boîte aux lettres, UN panneau d'Hydre collé à droite
    (fenêtre du jeu jamais modifiée), avec des onglets aux titres explicites (demande du joueur). « Envoyer aux
    persos » : le panneau d'envoi de Repaire (5.3).
    « Relever les composants » : n'apparaît que si une récupération attend des lettres dans cette boîte (perso qui reçoit) ; une
    ligne par lettre (expéditeur, composants), chacune avec son bouton « Relever », puis « Relever les N lettres » et
    « Relever tout seul à l'ouverture ». Seuls les composants de la récupération sont pris : les autres pièces jointes
    et les autres lettres ne sont pas touchées. Le panneau s'ouvre sur « Relever » quand il est là. Une seule action
    à la fois (pendant un envoi, « Relever » est grisé, et l'inverse). À gauche : onglet Relever ; à droite : le même
    panneau sur l'onglet Envoyer. Persos inventés."""
    cv = Canvas()
    PW = 700
    img_w, img_h = 20 + 300 + 20 + PW + 40 + PW + 40, 1000
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.d.rectangle((20, 60, 320, 940), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((170, 120), "Boîte aux lettres", 24, "#c8b48a", anchor="ms")
    cv.text((170, 156), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")

    def panel(X0, tab):
        Y0, X1, Y1 = 60, X0 + PW, 940
        cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
        cv.logo(X0 + 28, Y0 + 26, 40)
        cv.label((X0 + 84, Y0 + 54), "Hydre · courrier", 17)
        cv.icon("Close32", X1 - 52, Y0 + 32, 22, "accent")
        x = X0 + 28
        for key, name, n in (("Relever", "Relever les composants", "3"), ("Envoyer", "Envoyer aux persos", "2")):
            on = key == tab
            w = cv.width(name, 21)
            cv.text((x, Y0 + 122), name, 21, "white" if on else "text2")
            cv.text((x + w + 8, Y0 + 122), n, 17, "accent" if key == "Relever" else "text3")
            if on:
                cv.hline(int(x), int(x + w), Y0 + 134, "text")
            x += w + cv.width(n, 17) + 44
        cv.hline(X0 + 28, X1 - 28, Y0 + 148)
        y = Y0 + 196
        if tab == "Relever":
            cv.text((X0 + 28, y), "Récupérer pour Couture", 21, "text")
            cv.text((X1 - 28, y), "3 lettres", 19, "text2", anchor="rs")
            y += 44

            def letter(y, name, cls, items, other=None):
                cv.text((X0 + 28, y + 8), name, 20, cls)
                cv.text((X0 + 28, y + 40), items, 17, "text2")
                if other:
                    cv.text((X0 + 28, y + 68), other, 16, "text3")
                cv.button(X1 - 28, y + 22, "Relever", primary=False)
                y += 104 if other else 80
                cv.hline(X0 + 28, X1 - 28, y - 10, "line")
                return y + 16

            y = letter(y, "Sauge Vivace", "HUNTER", "Cuir léger 56")
            y = letter(y, "Sauge Vivace", "HUNTER", "Cuir léger 15 · Bobine de fil grossier 4",
                       "et 1 autre objet, laissé dans la lettre")
            y = letter(y, "Basile Givre", "MAGE", "Étoffe de laine 15 · Étoffe de soie 20")
            cv.label((X0 + 28, y + 10), "Pas touchées")
            cv.text((X0 + 28, y + 48), "4 autres lettres", 18, "text3")
            by = Y1 - 120
            cv.rrect((X0 + 28, by - 30, X1 - 28, by + 30), 10, "accent", width=2)
            cv.text(((X0 + X1) / 2, by), "Relever les 3 lettres", 21, "accent", anchor="mm")
            cv.text((X0 + 28, Y1 - 40), "Relever tout seul à l'ouverture", 18, "text2")
        else:
            cv.text((X0 + 28, y), "Ronce Sauvage", 21, "DRUID")
            cv.text((X1 - 28, y), "2 lettres", 19, "text2", anchor="rs")
            y += 50

            def who(y, name, cls, sub):
                cv.text((X0 + 28, y + 7), name, 20, cls)
                cv.text((X0 + 28 + cv.width(name, 20) + 12, y + 7), sub, 16, "text3")
                money_text(cv, X1 - 28, y + 7, [("30", "copper")], size=17, color="text2")
                return y + 46

            def item(y, name, q, n):
                cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "tile")
                cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, q, width=2)
                cv.text((X0 + 76, y + 7), name, 18, q)
                cv.text((X1 - 28, y + 7), n, 18, "text", anchor="rs")
                return y + 46

            y = who(y, "Sauge Vivace", "HUNTER", "Travail du cuir · 1 lettre")
            y = item(y, "Peau légère", "Q1", "×6")
            y += 14
            y = who(y, "Basile Givre", "MAGE", "Enchantement · 1 lettre")
            y = item(y, "Poussière étrange", "Q1", "×10")
            by = Y1 - 120
            cv.rrect((X0 + 28, by - 30, X1 - 28, by + 30), 10, "accent", width=2)
            cv.text(((X0 + X1) / 2, by), "Envoyer 2 lettres, puis trier", 21, "accent", anchor="mm")
            cv.text((X0 + 28, Y1 - 40), "Envoyer tout seul à l'ouverture, puis trier", 18, "text2")
        cv.switch(X1 - 28, Y1 - 48, False, state_text=False)

    panel(340, "Relever")
    panel(340 + PW + 40, "Envoyer")
    return cv.img


def mockup_bank_roles():
    """Idée 2 de la ROADMAP (03/12/2026) : rubrique Rangement, onglet « À recevoir ». Le rôle unique « banque / HV »
    devient deux rôles, en bas de la liste sous « Rôles du compte » : le perso Banque (ce que personne n'utilise, gardé
    dans sa banque) et le perso HV (ce qui est à vendre : il le garde dans ses sacs pour l'hôtel des ventes). Chacun a
    son menu déroulant (personne : rôle coupé). À droite, le détail de la ligne choisie : pour le perso HV, ses
    règles (objets désignés dans l'Inventaire ; équipement que personne ne porte ; surplus au-delà d'un seuil par
    composant ; plus tard, avec le futur module HV : objet qui vaut plus de X po, grisé en attendant) puis les objets
    qui lui partiront et chez qui ils sont. Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Rangement", footer="8 persos",
          ingame=("DRUID", "Ronce Sauvage", "niv. 26 · Darnassus · depuis 40 min"),
          stats=[
              (1300, "Trésor · 7 j", "38", "+4 po", "gain"),
              (1640, "Cette semaine", "9 h 10", "de jeu, 8 perso(s)", "text2"),
              (1940, "Repos plein", "2 / 8", "Basile dans 1 j 4 h", "accent"),
          ],
          spark=[0.3, 0.35, 0.4, 0.38, 0.5, 0.55, 0.6],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True)]])
    cv.label((150, 158), "v0.7.24", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    px = CX1
    for name, on in reversed([("Place", False), ("À recevoir", True)]):
        w = cv.width(name, 22)
        cv.text((px - w, 270), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 286, "text")
        px -= w + 36

    L0, L1 = CX0, CX0 + 900

    def dropdown(y, who, cls, extra=None):
        dx0, dx1 = L0 + 330, L0 + 690
        cv.rrect((dx0, y - 20, dx1, y + 20), 8, "tile")
        cv.rrect((dx0, y - 20, dx1, y + 20), 8, "line2", width=2)
        cv.text((dx0 + 16, y + 8), who, 20, cls)
        if extra:
            cv.text((dx0 + 16 + cv.width(who, 20) + 10, y + 8), extra, 17, "text3")
        cv.text((dx1 - 14, y + 8), "v", 18, "text2", anchor="rs")

    cv.label((L0, 340), "Métier")
    cv.label((L0 + 330, 340), "Reçu par")
    cv.label((L1, 340), "À recevoir", right=True)
    cv.hline(L0, L1, 358)
    rows = [("Travail du cuir", "HUNTER", "Sauge Vivace", "54", "3 objets · 40"),
            ("Couture", "PRIEST", "Lise Clairval", "75", "2 objets · 31"),
            ("Enchantement", "PRIEST", "Lise Clairval", "50", "rien"),
            ("Herboristerie", "DRUID", "Ronce Sauvage", "18", "3 objets · 9"),
            ("Minage", "WARRIOR", "Gaspard Rouille", "115", "1 objet · 24")]
    y = 410
    for prof, cls, who, rank, n in rows:
        cv.text((L0, y + 8), prof, 22, "text")
        dropdown(y, who, cls, rank)
        cv.text((L1, y + 8), n, 19, "text3" if n == "rien" else "text", anchor="rs")
        y += 70
    # rôles du compte
    cv.hline(L0, L1, y - 30)
    cv.label((L0, y + 14), "Rôles du compte")
    y += 76
    cv.text((L0, y + 2), "Perso Banque", 22, "text")
    cv.text((L0, y + 32), "personne ne s'en sert : gardé", 16, "text3")
    dropdown(y, "Basile Givre", "MAGE")
    cv.text((L1, y + 8), "6 objets · 23", 19, "text", anchor="rs")
    y += 86
    cv.d.rectangle((L0 - 14, y - 34, L1 + 10, y + 50), fill=rgb("hover"))
    cv.text((L0, y + 2), "Perso HV", 22, "white")
    cv.dot(int(L0 + cv.width("Perso HV", 22) + 14), y - 8, 4, "accent")
    cv.text((L0, y + 32), "à vendre à l'hôtel des ventes", 16, "text3")
    dropdown(y, "Octave Cendre", "WARLOCK")
    cv.text((L1, y + 8), "4 objets · 71", 19, "text", anchor="rs")

    # à droite : règles du perso HV, puis ce qui lui partira
    R0 = CX0 + 1000
    cv.label((R0, 340), "À vendre » Octave")
    cv.hline(R0, CX1, 358)
    y = 410
    cv.text((R0, y + 2), "Désignés dans l'Inventaire", 20, "text")
    cv.text((R0, y + 32), "clic droit sur un objet : « au perso HV »", 16, "text3")
    cv.text((CX1, y + 8), "2 objets", 19, "text", anchor="rs")
    y += 90
    cv.text((R0, y + 2), "Équipement que personne ne porte", 20, "text")
    cv.text((R0, y + 32), "vert et mieux, pas lié ; coupé : à l'enchanteur", 16, "text3")
    cv.switch(CX1, y - 4, True, state_text=False)
    y += 90
    cv.text((R0, y + 2), "Surplus de composants", 20, "text")
    cv.text((R0, y + 32), "au-delà de ce seuil par objet (0 : jamais)", 16, "text3")
    y += 76
    cv.slider(R0, CX1 - 170, y, 0.5, "100")
    y += 70
    # règle à venir : demande les prix de l'hôtel des ventes (futur module HV), grisée en attendant
    cv.text((R0, y + 2), "Vaut plus de 5 po à l'hôtel des ventes", 20, "text3")
    cv.text((R0, y + 32), "avec le futur module HV (prix relevés)", 16, "text3")
    cv.switch(CX1, y - 4, False, state_text=False)
    y += 84
    cv.label((R0, y + 6), "Lui partira")
    cv.hline(R0, CX1, y + 24)
    y += 76
    items = [("Perle iridescente", "Q2", "×3", "désigné · Lise (banque)"),
             ("Épaulières de bandit", "Q2", "×1", "équipement · Sauge (sacs)"),
             ("Bâton de chêne noueux", "Q2", "×1", "équipement · Gaspard (banque)"),
             ("Cuir léger", "Q1", "×64", "surplus au-delà de 100 · Sauge (banque)")]
    for name, q, n, where in items:
        cv.rrect((R0, y - 16, R0 + 32, y + 16), 7, "tile")
        cv.rrect((R0, y - 16, R0 + 32, y + 16), 7, q, width=2)
        cv.text((R0 + 46, y + 7), name, 19, q)
        cv.text((CX1, y + 7), n, 18, "text", anchor="rs")
        cv.text((R0 + 46, y + 34), where, 16, "text3")
        y += 70
    return cv.img


def mockup_inventory_dest():
    """Avec maquette-rangement-roles.png (demande du joueur, 03/12/2026) : dans l'Inventaire, clic droit sur un objet,
    un petit menu dit où il doit aller : comme d'habitude (règles de Rangement), au perso Banque, au perso HV, ou
    gardé sur soi. Une pastille « banque » / « HV » / « gardé » suit alors son nom dans la liste. Le choix vaut pour
    tout le compte ; Rangement l'applique (onglet « À recevoir », panneaux banque et courrier). Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Inventaire", footer="8 persos",
          ingame=("DRUID", "Ronce Sauvage", "niv. 26 · Darnassus · depuis 40 min"),
          stats=[
              (1300, "Trésor · 7 j", "38", "+4 po", "gain"),
              (1640, "Cette semaine", "9 h 10", "de jeu, 8 perso(s)", "text2"),
              (1940, "Repos plein", "2 / 8", "Basile dans 1 j 4 h", "accent"),
          ],
          spark=[0.3, 0.35, 0.4, 0.38, 0.5, 0.55, 0.6],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True)]])
    cv.label((150, 158), "v0.7.25", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    x0, x1, cy = CX0, CX0 + 820, 290
    cv.rrect((x0, cy - 30, x1, cy + 30), 10, "tile")
    cv.rrect((x0, cy - 30, x1, cy + 30), 10, "line2", width=2)
    cv.d.ellipse((x0 + 22, cy - 14, x0 + 44, cy + 8), outline=rgb("text2"), width=3)
    cv.d.line((x0 + 41, cy + 5, x0 + 50, cy + 14), fill=rgb("text2"), width=3)
    cv.text((x0 + 70, cy + 9), "perle", 24, "text")
    COL_WHO = CX0 + 560
    cv.label((CX0, 392), "4 objets · « perle »")
    cv.label((COL_WHO, 392), "Chez qui")
    cv.label((CX1, 392), "Compte", right=True)
    cv.hline(CX0, CX1, 413)
    items = [("Perle iridescente", "Q2", "3", [("PRIEST", "Lise Clairval", "3")], "HV"),
             ("Perle noire", "Q2", "1", [("MAGE", "Basile Givre", "1")], "banque"),
             ("Petite perle brillante", "Q2", "6", [("HUNTER", "Sauge Vivace", "4"), ("WARRIOR", "Gaspard Rouille", "2")], None),
             ("Perle de lune", "Q3", "1", [("DRUID", "Ronce Sauvage", "1")], "gardé")]
    y = 462
    for i, (name, q, total, owners, tag) in enumerate(items):
        if i == 2:
            cv.d.rectangle((CX0 - 18, y - 46, CX1 + 18, y + 46), fill=rgb("hover"))
        cv.rrect((CX0, y - 24, CX0 + 48, y + 24), 8, "tile")
        cv.rrect((CX0, y - 24, CX0 + 48, y + 24), 8, q, width=2.5)
        cv.text((CX0 + 72, y + 9), name, 24, q)
        if tag:
            px = CX0 + 72 + cv.width(name, 24) + 18
            w = int(cv.width(tag, 18)) + 30
            cv.rrect((px, y - 16, px + w, y + 16), 16, "tile")
            cv.rrect((px, y - 16, px + w, y + 16), 16, "line2", width=2)
            cv.text((px + w / 2, y + 1), tag, 18, "text2", anchor="mm")
        x = COL_WHO
        for cls, who, n in owners:
            cv.text((x, y + 9), who, 22, cls)
            x += cv.width(who, 22) + 10
            cv.text((x, y + 9), n, 22, "text2")
            x += cv.width(n, 22) + 30
        cv.text((CX1, y + 10), total, 28, "text", anchor="rs")
        cv.hline(CX0, CX1, y + 46)
        y += 92
    # menu du clic droit sur « Petite perle brillante »
    mx0, my0 = CX0 + 420, 462 + 92 * 2 + 30
    mx1 = mx0 + 520
    opts = [("Comme d'habitude", "règles de Rangement", True),
            ("Au perso Banque", "Basile Givre", False),
            ("Au perso HV", "Octave Cendre", False),
            ("Garder sur moi", "jamais rangé ni envoyé", False)]
    my1 = my0 + 70 + len(opts) * 62
    cv.d.rectangle((mx0, my0, mx1, my1), fill=rgb("bg"), outline=rgb("label"), width=2)
    cv.label((mx0 + 24, my0 + 42), "Petite perle brillante · où ?", 16)
    cv.hline(mx0 + 24, mx1 - 24, my0 + 60)
    yy = my0 + 104
    for title, sub, on in opts:
        if on:
            cv.dot(mx0 + 34, yy - 8, 5, "accent")
        cv.text((mx0 + 56, yy), title, 21, "white" if on else "text")
        cv.text((mx1 - 24, yy), sub, 17, "text3", anchor="rs")
        yy += 62
    return cv.img


def mockup_hv_panel():
    """Perso HV, étape 2 (demande du joueur, 03/12/2026 ; règles validées dans maquette-rangement-roles.png) : à
    l'hôtel des ventes, le perso HV voit un panneau d'Hydre collé à droite de la fenêtre du jeu (jamais modifiée) :
    ce qu'il a à vendre dans ses sacs, pourquoi (désigné, équipement, surplus), et ce qui est encore en route chez
    les autres persos (à leur envoyer : panneau du courrier de Rangement). Un clic sur un objet le pose dans la case
    de mise en vente du jeu, cherche cet objet à l'HV et met le prix à 1 pc de moins que la vente la moins chère
    (demande du joueur, 03/12/2026 ; pas moins que soi-même si la moins chère est déjà la sienne ; aucune autre
    vente : prix laissé au joueur). Sous l'objet choisi : quantité mise en vente d'un coup (curseur, jusqu'à ce qu'il
    en a ; gardée par objet ; l'hôtel des ventes de Forever n'a pas de piles, 0.7.26) et durée de l'enchère (gardée pour toutes les ventes), mises dans les champs du jeu (demande du
    joueur, 03/12/2026). Le joueur met en vente lui-même (bouton du jeu). Clic droit : « pas à vendre » (comme d'habitude). Se ferme avec la fenêtre du jeu. Sur un
    autre perso que le perso HV : pas de panneau. Persos inventés."""
    cv = Canvas()
    PW = 720
    img_w, img_h = 20 + 520 + 20 + PW + 40, 1300
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.d.rectangle((20, 60, 540, 1240), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((280, 120), "Hôtel des ventes", 24, "#c8b48a", anchor="ms")
    cv.text((280, 156), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")
    X0, Y0 = 560, 60
    X1, Y1 = X0 + PW, 1240
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 28, Y0 + 26, 40)
    cv.label((X0 + 84, Y0 + 54), "Hydre · à vendre", 17)
    cv.icon("Close32", X1 - 52, Y0 + 32, 22, "accent")
    cv.text((X0 + 28, Y0 + 124), "Octave Cendre", 22, "WARLOCK")
    cv.text((X0 + 28 + cv.width("Octave Cendre", 22) + 12, Y0 + 124), "perso HV", 17, "text3")
    cv.text((X1 - 28, Y0 + 124), "5 objets", 19, "text", anchor="rs")
    cv.label((X0 + 28, Y0 + 186), "Dans mes sacs")
    cv.hline(X0 + 28, X1 - 28, Y0 + 204)
    y = Y0 + 250
    items = [("Perle iridescente", "Q2", "×3", "désigné dans l'Inventaire", False),
             ("Épaulières de bandit", "Q2", "×1", "équipement que personne ne porte", False),
             ("Bâton de chêne noueux", "Q2", "×1", "équipement que personne ne porte", False),
             ("Cuir léger", "Q1", "×64", "surplus au-delà de 100", True),
             ("Étoffe de laine", "Q1", "×40", "surplus au-delà de 100", False)]
    for name, q, n, why, hover in items:
        if hover:
            cv.d.rectangle((X0 + 14, y - 30, X1 - 14, y + 252), fill=rgb("hover"))
            cv.dot(int(X0 + 76 + cv.width(name, 19) + 14), y, 4, "accent")
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "tile")
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, q, width=2)
        cv.text((X0 + 76, y + 7), name, 19, q)
        cv.text((X1 - 28, y + 7), n, 18, "text", anchor="rs")
        cv.text((X0 + 76, y + 34), why, 16, "text3")
        if hover:
            # clic : posé dans la case de vente ; prix à 1 pc sous la vente la moins chère (à l'unité)
            yy = y + 72
            cv.text((X0 + 76, yy), "moins chère, l'unité", 16, "text3")
            money_text(cv, X0 + 76 + cv.width("moins chère, l'unité", 16) + 100, yy, [("1", "silver"), ("20", "copper")],
                       size=17, color="text2")
            cv.text((X1 - 28 - 120, yy), "mis à", 16, "text3", anchor="rs")
            money_text(cv, X1 - 28, yy, [("1", "silver"), ("19", "copper")], size=17, color="accent")
            # taille de la pile : curseur (1 à ce qu'il a, 20 max par pile)
            yy += 62
            cv.text((X0 + 76, yy + 6), "Quantité", 18, "text2")
            cv.slider(X0 + 200, X1 - 28 - 150, yy, 1.0, "20")
            yy += 30
            # durée de l'enchère
            yy += 52
            cv.text((X0 + 76, yy + 6), "Durée", 18, "text2")
            x = X0 + 200
            for d, on in (("2 h", False), ("8 h", True), ("24 h", False)):
                w = cv.width(d, 18) + 36
                cv.rrect((x, yy - 18, x + w, yy + 18), 8, "tile")
                cv.rrect((x, yy - 18, x + w, yy + 18), 8, "accent" if on else "line2", width=2)
                cv.text((x + w / 2, yy), d, 18, "white" if on else "text2", anchor="mm")
                x += w + 12
            y += 218
        y += 80
    y += 10
    cv.label((X0 + 28, y + 6), "En route")
    cv.text((X1 - 28, y + 6), "2 objets", 17, "text3", anchor="rs")
    cv.hline(X0 + 28, X1 - 28, y + 24)
    y += 70
    for name, q, n, who, cls, where in (("Perle iridescente", "Q2", "×2", "Lise Clairval", "PRIEST", "banque"),
                                        ("Bottes de cuir clouté", "Q2", "×1", "Gaspard Rouille", "WARRIOR", "courrier")):
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "tile")
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, q, width=2)
        cv.text((X0 + 76, y + 7), name, 19, q)
        cv.text((X1 - 28, y + 7), n, 18, "text2", anchor="rs")
        cv.text((X0 + 76, y + 34), who, 16, cls)
        cv.text((X0 + 76 + cv.width(who, 16) + 10, y + 34), "· " + where, 16, "text3")
        y += 80
    cv.text((X0 + 28, Y1 - 40), "Ouvrir avec l'hôtel des ventes", 18, "text2")
    cv.switch(X1 - 28, Y1 - 48, True, state_text=False)
    return cv.img


def mockup_account_route():
    """Idée 1 de la ROADMAP (demande du joueur, 03/12/2026) : ranger tout le compte. Dans Rangement, un bouton
    « Ranger tout le compte » (à gauche des onglets) calcule, d'après la répartition de Rangement (À recevoir, perso
    Banque, perso HV), le trajet perso par perso, dans la fenêtre libre du noyau (celle de « réunir les composants » :
    déplaçable, gardée d'un perso à l'autre jusqu'à la fin ou la croix). Ordre : le perso en jeu d'abord, puis ceux
    qui envoient, ceux qui reçoivent en dernier ; un perso qui envoie et reçoit passe une seule fois si possible
    (après ceux qui lui envoient). Dans chaque bloc : relever le courrier, sortir de la banque ce qui part, envoyer
    (un perso par ligne), ranger en banque ; chaque ligne se coche toute seule (relevés d'Hydre, panneaux banque et
    courrier de Rangement). Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Rangement", footer="8 persos",
          ingame=("HUNTER", "Sauge Vivace", "niv. 31 · Darnassus · depuis 12 min"),
          stats=[
              (1300, "Trésor · 7 j", "38", "+4 po", "gain"),
              (1640, "Cette semaine", "9 h 10", "de jeu, 8 perso(s)", "text2"),
              (1940, "Repos plein", "2 / 8", "Basile dans 1 j 4 h", "accent"),
          ],
          spark=[0.3, 0.35, 0.4, 0.38, 0.5, 0.55, 0.6],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True)]])
    cv.label((150, 158), "v0.7.26", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    # onglets à droite, bouton à gauche
    px = CX1
    for name, on in reversed([("Place", False), ("À recevoir", True)]):
        w = cv.width(name, 22)
        cv.text((px - w, 270), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 286, "text")
        px -= w + 36
    bw = cv.width("Ranger tout le compte", 22) + 56
    cv.button(CX0 + bw, 262, "Ranger tout le compte")
    cv.text((CX0 + bw + 24, 270), "10 étapes sur 5 persos", 19, "text2")
    # liste « À recevoir » (comme d'habitude), en partie sous la fenêtre
    L0, L1 = CX0, CX0 + 900
    cv.label((L0, 340), "Métier")
    cv.label((L0 + 330, 340), "Reçu par")
    cv.label((L1, 340), "À recevoir", right=True)
    cv.hline(L0, L1, 358)
    y = 410
    for prof, cls, who, n in (("Travail du cuir", "HUNTER", "Sauge Vivace", "3 objets · 40"),
                              ("Couture", "PRIEST", "Lise Clairval", "2 objets · 31"),
                              ("Enchantement", "PRIEST", "Lise Clairval", "1 objet · 6"),
                              ("Minage", "WARRIOR", "Gaspard Rouille", "1 objet · 24"),
                              ("Perso Banque", "MAGE", "Basile Givre", "6 objets · 23"),
                              ("Perso HV", "WARLOCK", "Octave Cendre", "4 objets · 71")):
        cv.text((L0, y + 8), prof, 22, "text")
        cv.text((L0 + 346, y + 8), who, 20, cls)
        cv.text((L1, y + 8), n, 19, "text", anchor="rs")
        y += 70

    # fenêtre libre du trajet, par-dessus
    PW = 860
    X0, Y0 = CX1 - PW + 30, 312
    X1, Y1 = X0 + PW, H - 30
    cv.d.rectangle((X0 + 10, Y0 + 12, X1 + 10, Y1 + 12), fill=rgb("outer"))
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 28, Y0 + 26, 40)
    cv.label((X0 + 84, Y0 + 54), "Hydre · ranger le compte", 17)
    cv.icon("Close32", X1 - 52, Y0 + 32, 22, "accent")
    cv.icon("Dash32", X1 - 88, Y0 + 32, 22, "accent")  # réduire
    cv.icon("Cancel32", X1 - 124, Y0 + 32, 22, "accent")  # annuler le rangement
    y = Y0 + 116
    cv.text((X0 + 28, y), "5 persos · 1 / 10 faites", 18, "text2")
    cv.rrect((X0 + 28, y + 18, X1 - 28, y + 22), 2, "line2")
    cv.rrect((X0 + 28, y + 18, int(X0 + 28 + (X1 - X0 - 56) * 1 / 10), y + 22), 2, "accent")
    y += 52

    def check(cx, cy, state):
        if state == "done":
            cv.dot(cx, cy, 10, "line2")
            cv.icon("Check32", cx - 7, cy - 7, 14, "text2")
        elif state == "now":
            cv.dot(cx, cy, 10, "accent")
        else:
            cv.shape((cx - 10, cy - 10, cx + 11, cy + 11),
                     lambda d, w, h: d.ellipse((1, 1, w - 2, h - 2), outline=255, width=3), "label")

    def block(y, n, cls, name, tag, lines, state="todo"):
        ingame = state == "now"
        if ingame:
            cv.d.rectangle((X0 + 14, y - 10, X1 - 14, y + 50 + 42 * len(lines)), fill=rgb("hover"))
        cv.text((X0 + 28, y + 26), str(n), 20, "white" if ingame else "text3", anchor="ls")
        cv.rrect((X0 + 58, y, X0 + 96, y + 38), 9, "tile")
        cv.rrect((X0 + 58, y, X0 + 96, y + 38), 9, cls, width=2.5)
        cv.text((X0 + 112, y + 18), name, 20, cls)
        cv.text((X0 + 112 + cv.width(name, 20) + 12, y + 18), tag, 16, "text3")
        lab = {"now": ("En jeu", "accent"), "todo": ("À connecter", "text2"), "done": ("Fait", "text3")}[state]
        cv.label((X1 - 28, y + 26), lab[0], color=lab[1], right=True)
        y += 62
        for st, what, items, where in lines:
            check(X0 + 124, y - 6, st)
            tc = {"done": "text3", "now": "white", "todo": "text"}[st]
            cv.text((X0 + 148, y + 1), what, 18, tc, weight="Medium" if st == "now" else "Regular")
            cv.text((X1 - 28, y + 1), where, 16, "text3" if st == "done" else "text2", anchor="rs")
            cv.text((X0 + 148 + cv.width(what, 18) + 14, y + 1), items, 16, "text3" if st == "done" else "text2")
            y += 42
        cv.hline(X0 + 28, X1 - 28, y - 8, "line")
        return y + 22

    y = block(y, 1, "HUNTER", "Sauge Vivace", "envoie · range", [
        ("done", "Ranger en banque", "Cuir léger 40", "banque"),
        ("now", "Envoyer à Lise Clairval", "Étoffe de laine 31", "boîte aux lettres"),
        ("todo", "Envoyer à Octave Cendre", "2 objets (à vendre)", "boîte aux lettres"),
    ], state="now")
    y = block(y, 2, "WARRIOR", "Gaspard Rouille", "envoie · range", [
        ("todo", "Ranger en banque", "Minerai de cuivre 24", "banque"),
        ("todo", "Envoyer à Basile Givre", "6 objets (perso Banque)", "boîte aux lettres"),
    ])
    y = block(y, 3, "PRIEST", "Lise Clairval", "reçoit", [
        ("todo", "Relever le courrier", "Étoffe de laine 31 · Poussière étrange 6", "boîte aux lettres"),
        ("todo", "Ranger en banque", "3 objets", "banque"),
    ])
    y = block(y, 4, "MAGE", "Basile Givre", "perso Banque", [
        ("todo", "Relever le courrier", "6 objets", "boîte aux lettres"),
        ("todo", "Ranger en banque", "6 objets", "banque"),
    ])
    y = block(y, 5, "WARLOCK", "Octave Cendre", "perso HV", [
        ("todo", "Relever le courrier", "4 objets : à vendre, dans ses sacs", "boîte aux lettres"),
    ])
    return cv.img



# --------------------------------------------------------------------------- Leveling : barre d'XP (idée 12)
def _xp_bar(cv, x0, x1, y, h, texts=True, size=19):
    """Barre d'XP d'Hydre : fond gris fin, XP du niveau (couleur de classe), part reposée (turquoise), XP des quêtes
    finies à rendre (or, plus pâle) ; textes au-dessus (niveau à gauche, le reste à droite)."""
    w = x1 - x0
    cv.rrect((x0, y, x1, y + h), h // 2, "line2")
    a, b, c = x0 + int(w * 0.46), x0 + int(w * 0.57), x0 + int(w * 0.66)
    cv.rrect((a, y, c, y + h), h // 2, "gold", alpha=110)  # quêtes finies à rendre
    cv.rrect((a, y, b, y + h), h // 2, "accent", alpha=200)  # repos
    cv.rrect((x0, y, a, y + h), h // 2, "PALADIN")
    for i in range(1, 10):  # repères des dixièmes
        cv.d.line((x0 + w * i / 10, y, x0 + w * i / 10, y + h - 1), fill=rgb("bg"), width=1)
    if texts:
        ty = y - 12
        cv.text((x0, ty), "niv. 34", size, "text")
        cv.text((x0 + cv.width("niv. 34", size) + 18, ty), "46 % · 18 400 XP à faire", size, "text2")
        right = [("repos 4 300", "accent"), ("3 quêtes à rendre +5 200", "gold"), ("14 200 XP/h", "text2"),
                 ("niv. 35 dans env. 1 h 20", "text")]
        rx = x1
        for t, col in reversed(right):
            cv.text((rx, ty), t, size, col, anchor="rs")
            rx -= cv.width(t, size) + 26


def mockup_xp_bar():
    """Idée 12 de la ROADMAP (demande du joueur, 03/12/2026) : barre d'XP d'Hydre, réglée dans un onglet « Barre » de
    Leveling (un seul endroit, réglages du compte, les mêmes pour tous les persos). Aperçu en haut (suit les réglages),
    puis la barre (afficher, largeur, hauteur, déplacer / verrouiller, cacher au niveau maximum) et les textes affichés
    (un interrupteur chacun). La barre du jeu n'est jamais modifiée ni cachée. Survol de la barre en jeu : infobulle
    avec tous les chiffres (même ceux qu'on n'affiche pas). Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Leveling", footer="9 persos",
          ingame=("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 42 min"),
          stats=[
              (1300, "Trésor · 7 j", "22", "+1 po 40 pa", "gain"),
              (1640, "Cette semaine", "7 h 45", "de jeu, 4 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 4", "Bière dans 5 j 7 h", "accent"),
          ],
          spark=[0.1, 0.15, 0.15, 0.3, 0.45, 0.5, 0.6],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True)]])
    cv.label((150, 158), "v0.7.28", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    px = CX1
    for name, on in reversed([("XP", False), ("Barre", True), ("Maître", False), ("Talents", False)]):
        w = cv.width(name, 22)
        cv.text((px - w, 296), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 312, "text")
        px -= w + 36
    cv.text((CX0, 296), "Barre d'XP", 26, "text")
    cv.text((CX0 + cv.width("Barre d'XP", 26) + 16, 296), "réglages du compte, les mêmes pour tous les persos", 20,
            "text2")

    # aperçu : la barre telle qu'elle sera en jeu, sur un fond sombre
    cv.label((CX0, 376), "Aperçu")
    cv.hline(CX0, CX1, 397)
    cv.rrect((CX0, 420, CX1, 540), 10, "outer")
    _xp_bar(cv, CX0 + 120, CX1 - 120, 486, 12)

    # deux colonnes : la barre, les textes
    A0, A1 = CX0, CX0 + 800
    B0, B1 = CX0 + 940, CX1
    cv.label((A0, 610), "Barre")
    cv.hline(A0, A1, 631)
    cv.label((B0, 610), "Textes affichés")
    cv.hline(B0, B1, 631)

    def row(x0, x1, y, title, sub=None):
        cv.text((x0, y), title, 22, "text")
        if sub:
            cv.text((x0, y + 28), sub, 18, "text2")
        cv.hline(x0, x1, y + 50)

    SL0, SL1 = A0 + 300, A1 - 150
    row(A0, A1, 688, "Afficher la barre", "sur tous les persos")
    cv.switch(A1, 692, True, state_text=False)
    row(A0, A1, 780, "Largeur")
    cv.slider(SL0, SL1, 774, (900 - 300) / (1600 - 300), "900")
    row(A0, A1, 872, "Hauteur")
    cv.slider(SL0, SL1, 866, (12 - 4) / (24 - 4), "12")
    row(A0, A1, 964, "Place", "glisser la barre en jeu")
    cv.button(A1 - 150, 958, "Déplacer", primary=False)
    cv.switch(A1, 958, True, state_text=False)
    cv.text((A1 - 40, 1000), "verrouillée", 17, "text3", anchor="ms")
    row(A0, A1, 1056, "Cacher au niveau maximum")
    cv.switch(A1, 1050, True, state_text=False)
    row(A0, A1, 1148, "Textes", "au-dessus de la barre ou au survol seulement")
    cv.rrect((A1 - 300, 1124, A1, 1172), 8, "tile")
    cv.rrect((A1 - 300, 1124, A1, 1172), 8, "line2", width=2)
    cv.text((A1 - 280, 1156), "Au-dessus", 20, "text")
    cv.text((A1 - 26, 1154), "v", 18, "text2", anchor="rs")

    texts = [("Niveau", "niv. 34", True), ("Pourcentage", "46 %", True), ("XP restante", "18 400 XP à faire", True),
             ("Repos", "repos 4 300 (part turquoise)", True),
             ("Quêtes finies à rendre", "3 quêtes +5 200 (part or)", True),
             ("XP par heure", "14 200 XP/h, sur la séance", True),
             ("Temps avant le niveau", "niv. 35 dans env. 1 h 20", True),
             ("XP de la séance", "+8 450 en 42 min", False)]
    y = 680
    for name, ex, on in texts:
        cv.text((B0, y), name, 22, "text" if on else "text2")
        cv.text((B0 + 330, y), ex, 18, "text2" if on else "text3")
        cv.switch(B1, y - 6, on, state_text=False)
        cv.hline(B0, B1, y + 28)
        y += 66
    return cv.img


def mockup_xp_bar_game():
    """Barre d'XP d'Hydre en jeu, au-dessus des barres d'action du jeu (inchangées), avec son infobulle au survol."""
    W2, H2 = 1800, 900
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), (52, 60, 48))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    # décor du jeu, flou et terne
    cv.d.rectangle((0, 0, W2, 420), fill=(74, 86, 98))
    cv.d.ellipse((-200, 300, 900, 800), fill=(60, 70, 52))
    cv.d.ellipse((700, 340, 2100, 900), fill=(66, 74, 54))
    cv.text((W2 / 2, 380), "(le jeu)", 22, "#9aa38f", anchor="ms")
    # barres d'action du jeu (inchangées)
    bx0, bx1 = 420, 1380
    cv.d.rectangle((bx0 - 10, 790, bx1 + 10, 880), fill=(40, 34, 28), outline=(110, 90, 60), width=3)
    for i in range(12):
        x = bx0 + 6 + i * 80
        cv.d.rectangle((x, 802, x + 68, 870), fill=(28, 26, 24), outline=(90, 76, 54), width=2)
    cv.text(((bx0 + bx1) / 2, 776), "barres d'action du jeu (inchangées)", 17, "#c8b48a", anchor="ms")
    # barre d'Hydre au-dessus
    _xp_bar(cv, 300, 1500, 730, 12, size=18)
    # infobulle au survol
    TX0, TY0, TX1, TY1 = 1060, 380, 1500, 670
    cv.rrect((TX0, TY0, TX1, TY1), 8, "bg")
    cv.rrect((TX0, TY0, TX1, TY1), 8, "label", width=2)
    cv.text((TX0 + 22, TY0 + 40), "Bière Bénite · niv. 34", 21, "PALADIN")
    rows = [("XP du niveau", "15 700 / 34 100 (46 %)", "text"), ("À faire", "18 400", "text"),
            ("Repos", "4 300 XP doublées", "accent"), ("Quêtes finies à rendre", "3 · +5 200 XP", "gold"),
            ("XP par heure", "14 200 (séance)", "text"), ("Niveau 35 dans", "env. 1 h 20", "text"),
            ("Cette séance", "+8 450 XP en 42 min", "gain")]
    y = TY0 + 82
    for k, v, col in rows:
        cv.text((TX0 + 22, y), k, 18, "text2")
        cv.text((TX1 - 22, y), v, 18, col, anchor="rs")
        y += 30
    return cv.img



def mockup_xp_bar_parchment():
    """Barre d'XP d'Hydre au design d'aujourd'hui (maquette, 17/12/2026) : vieux parchemin foncé, couleur de classe,
    or. Trois essais en jeu, au-dessus des barres d'action du jeu (inchangées). Depuis 0.7.132 l'accent est la couleur
    de classe : le repos (turquoise avant) se confondait avec l'XP faite ; il passe en couleur de classe pâle, rayée.
    A : bande de parchemin aux bords rongés, textes dessus ; B : sans fond, piste creuse au liseré doré, niveau dans
    une pastille de parchemin ; C : bande fine aux bords rongés, textes au survol seulement (infobulle en parchemin).
    Choix du joueur (17/12/2026) : C pour la barre ; réglage « Fond en parchemin » : la bande large de A. Druide inventé."""
    import random
    import make_textures as MT
    from PIL import ImageFilter
    W2, H2 = 1800, 1400
    CL, TX, T2, GOLD = C["DRUID"], "#e4dccd", "#a89c88", C["gold"]
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.label((80, 64), "Barre d'XP · vieux parchemin foncé, couleur de classe")
    cv.hline(80, W2 - 80, 82)

    def mix(a, b, k):
        a, b = rgb(a), rgb(b)
        return "#%02x%02x%02x" % tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))

    REST = mix(CL, "#ffffff", 0.55)

    def scene(y0, h):
        cv.d.rectangle((0, y0, W2, y0 + h), fill=(52, 60, 48))
        cv.d.rectangle((0, y0, W2, y0 + h * 0.45), fill=(74, 86, 98))
        cv.d.ellipse((-200, y0 + h * 0.3, 900, y0 + h * 1.6), fill=(60, 70, 52))
        cv.d.ellipse((700, y0 + h * 0.35, 2100, y0 + h * 1.6), fill=(66, 74, 54))
        bx0, bx1 = 420, 1380
        by = y0 + h - 100
        cv.d.rectangle((bx0 - 10, by, bx1 + 10, by + 86), fill=(40, 34, 28), outline=(110, 90, 60), width=3)
        for i in range(12):
            x = bx0 + 6 + i * 80
            cv.d.rectangle((x, by + 10, x + 68, by + 76), fill=(28, 26, 24), outline=(90, 76, 54), width=2)

    def ragged(w, h, seed, amp):
        """Masque d'une bande aux bords haut et bas irréguliers (dessiné ici)."""
        rnd = random.Random(seed)
        m = Image.new("L", (w, h), 0)
        d = ImageDraw.Draw(m)
        top, bot, v1, v2 = [], [], 0.0, 0.0
        for x in range(w):
            v1 = v1 * 0.93 + rnd.gauss(0, amp * 0.3)
            v2 = v2 * 0.93 + rnd.gauss(0, amp * 0.3)
            top.append((x, max(0, amp * 1.5 + v1)))
            bot.append((x, min(h, h - amp * 1.5 + v2)))
        d.polygon(top + bot[::-1], fill=255)
        return m.filter(ImageFilter.GaussianBlur(0.6))

    def fill(x0, x1, y, h, rough=False, stripes=True):
        w = x1 - x0
        layer = Image.new("RGBA", (int(w), int(h)), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        a, b, c = int(w * 0.46), int(w * 0.57), int(w * 0.66)
        d.rectangle((0, 0, w, h), fill=(8, 7, 6, 200))  # piste : creux sombre
        d.rectangle((a, 0, c, h), fill=rgb(GOLD) + (95,))  # quêtes à rendre
        d.rectangle((a, 0, b, h), fill=rgb(REST) + (215,))  # repos
        if stripes:  # repos rayé : on le distingue de l'XP faite
            for k in range(a - int(h), b, 7):
                d.line((k, h, k + h, 0), fill=rgb(CL) + (200,), width=2)
            d.rectangle((b, 0, c, h), fill=rgb(GOLD) + (95,))
        d.rectangle((0, 0, a, h), fill=rgb(CL) + (255,))
        for i in range(1, 10):
            d.line((w * i / 10, 0, w * i / 10, h), fill=(8, 7, 6, 150), width=1)
        mask = ragged(int(w), int(h), 9, max(1, h / 10)) if rough else Image.new("L", (int(w), int(h)), 255)
        alpha = Image.composite(layer.getchannel("A"), Image.new("L", layer.size, 0), mask)
        layer.putalpha(alpha)
        cv.img.paste(layer, (int(x0), int(y)), layer)

    def texts(x0, x1, y, h, size, shadow=False):
        def t(xy, s, col, anchor="ls"):
            if shadow:
                cv.text((xy[0] + 1, xy[1] + 1), s, size, "#000000", anchor=anchor)
            cv.text(xy, s, size, col, anchor=anchor)
        ty, by = y - 12, y + h + size + 8
        t((x0, ty), "niv. 34", TX)
        t((x0 + cv.width("niv. 34", size) + 18, ty), "46 % · 18 400 XP à faire", T2)
        t((x1, ty), "niv. 35 dans env. 1 h 20", TX, "rs")
        t((x0, by), "repos 4 300", REST)
        t((x0 + cv.width("repos 4 300", size) + 22, by), "3 quêtes à rendre +5 200", GOLD)
        t((x1, by), "+8 450 XP en 42 min", "gain", "rs")
        t((x1 - cv.width("+8 450 XP en 42 min", size) - 22, by), "14 200 XP/h", T2, "rs")

    def plate(x0, y0, x1, y1, seed, rough=True):
        w, h = int(x1 - x0), int(y1 - y0)
        sh = Image.new("L", (w + 30, h + 30), 0)
        ImageDraw.Draw(sh).rectangle((15, 18, w + 15, h + 12), fill=120)
        sh = sh.filter(ImageFilter.GaussianBlur(7))
        cv.img.paste(Image.new("RGB", sh.size, (0, 0, 0)), (int(x0) - 15, int(y0) - 15), sh)
        pp = MT.parchment_bar(w, h, seed) if rough else parchment(w, h, seed)
        cv.img.paste(pp, (int(x0), int(y0)), pp)

    X0, X1 = 340, 1460
    # A : bande de parchemin aux bords rongés, textes dessus
    y = 120
    cv.text((80, y + 36), "A · bande de parchemin aux bords rongés, textes dessus", 22, TX, weight="Medium")
    scene(y + 56, 330)
    plate(X0 - 34, y + 150, X1 + 34, y + 266, 31)
    fill(X0, X1, y + 200, 12)
    texts(X0, X1, y + 200, 12, 17)

    # B : sans fond, piste creuse au liseré doré, niveau dans une pastille
    y = 520
    cv.text((80, y + 36), "B · sans fond : piste creuse au liseré doré, niveau dans une pastille de parchemin", 22, TX,
            weight="Medium")
    scene(y + 56, 330)
    fill(X0, X1, y + 210, 12)
    cv.d.rectangle((X0 - 2, y + 208, X1 + 2, y + 224), outline=mix(GOLD, "#000000", 0.35), width=1)
    plate(X0 - 74, y + 192, X0 - 14, y + 240, 44, rough=False)
    cv.text((X0 - 44, y + 224), "34", 22, CL, weight="Medium", anchor="ms")
    texts(X0, X1, y + 210, 12, 17, shadow=True)

    # C : bande fine aux bords rongés ; textes au survol, dans une infobulle en parchemin
    y = 920
    cv.text((80, y + 36), "C · bande fine aux bords rongés ; tous les chiffres au survol (infobulle en parchemin)", 22,
            TX, weight="Medium")
    scene(y + 56, 400)
    plate(X0 - 20, y + 262, X1 + 20, y + 296, 57)
    fill(X0 + 4, X1 - 4, y + 271, 16, rough=True)
    TX0, TY0, TX1, TY1 = 1040, y + 40, 1460, y + 248
    plate(TX0, TY0, TX1, TY1, 61, rough=False)
    cv.dot(TX0 + 22, TY0 + 30, 4, CL)
    cv.text((TX0 + 36, TY0 + 36), "Ronce Sauvage · niv. 34", 19, CL, weight="Medium")
    rows = [("XP du niveau", "15 700 / 34 100 (46 %)", TX), ("Repos", "4 300 XP doublées", REST),
            ("Quêtes finies à rendre", "3 · +5 200 XP", GOLD), ("XP par heure", "14 200 (séance)", TX),
            ("Niveau 35 dans", "env. 1 h 20", TX)]
    yy = TY0 + 72
    for k, v, col in rows:
        cv.text((TX0 + 22, yy), k, 16, T2)
        cv.text((TX1 - 22, yy), v, 16, col, anchor="rs")
        yy += 28
    cv.text((80, H2 - 20), "Les trois : XP faite en couleur de classe, repos en couleur de classe pâle et rayée, quêtes à "
            "rendre en or pâle, dixièmes marqués ; mêmes réglages (textes, taille, mode édition).", 17, TX)
    return cv.img


def mockup_icons_grunge():
    """Toutes les icônes d'Hydre aux bords rongés, comme le bouton des buffs à la volée (maquette, 17/12/2026, demande
    du joueur). Aujourd'hui : coins arrondis et liseré de couleur (classe, qualité). Trois façons de garder la couleur :
    A trait dessous (comme Désenchanter), B ombre rongée teintée de la couleur, C rien (la couleur reste sur le nom).
    En liste de persos, liste d'objets et bandeau du haut, à la taille du jeu (x2). Persos et objets inventés ; les
    icônes du jeu sont figurées par des dégradés. Choix du joueur : C (17/12/2026)."""
    import make_textures as MT
    from PIL import ImageFilter
    W2, H2 = 1800, 940
    TX, T2 = "#e4dccd", "#a89c88"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.label((80, 64), "Icônes d'Hydre aux bords rongés")
    cv.hline(80, W2 - 80, 82)
    MASK, SHADOW = MT.grunge_mask(256, 7), MT.grunge_mask(256, 11)
    pp = parchment(W2 - 120, H2 - 160, 71)
    cv.img.paste(pp, (60, 110), pp)

    def art(n, c1, c2):
        im = Image.new("RGB", (n, n), c1)
        d = ImageDraw.Draw(im)
        for i in range(14):
            k = i / 14
            col = tuple(int(c1[j] + (c2[j] - c1[j]) * k) for j in range(3))
            d.ellipse((n * (0.02 + k * 0.3), n * (0.02 + k * 0.3), n * (0.98 - k * 0.3), n * (0.98 - k * 0.3)), fill=col)
        return im

    def rounded(x, y, n, im, col):
        m = Image.new("L", (n, n), 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, n - 1, n - 1), n // 5, fill=255)
        cv.img.paste(Image.new("RGB", (n, n), rgb(col)), (x, y), m)
        m2 = Image.new("L", (n - 4, n - 4), 0)
        ImageDraw.Draw(m2).rounded_rectangle((0, 0, n - 5, n - 5), n // 5 - 2, fill=255)
        cv.img.paste(im.resize((n - 4, n - 4)), (x + 2, y + 2), m2)

    def grunge(x, y, n, im, col, style):
        e = int(n * 0.12)
        sm = SHADOW.resize((n + 2 * e, n + 2 * e), Image.LANCZOS).filter(ImageFilter.GaussianBlur(max(1, n / 50)))
        shade = (0, 0, 0) if style != "B" else rgb(col)
        k = 0.85 if style != "B" else 0.95
        cv.img.paste(Image.new("RGB", sm.size, shade), (x - e, y - e), sm.point(lambda v: v * k))
        cv.img.paste(im.resize((n, n)), (x, y), MASK.resize((n, n), Image.LANCZOS))
        if style == "A":
            cv.d.rectangle((x + n * 0.1, y + n + 5, x + n * 0.9, y + n + 7), fill=rgb(col))

    CLS = {"DRUID": ((120, 70, 30), (250, 170, 90)), "MAGE": ((30, 60, 110), (140, 210, 240)),
           "WARRIOR": ((70, 50, 30), (220, 190, 150)), "PRIEST": ((70, 70, 70), (240, 238, 230))}
    ITEMS = [("Épée du gardien", "#9cc8f5", ((30, 40, 80), (120, 150, 230))),
             ("Cape de laine épaisse", "#b9e4a0", ((20, 60, 30), (120, 200, 120))),
             ("Poussière étrange", "#d9dbe0", ((60, 60, 70), (200, 200, 220)))]
    PERSOS = [("Ronce Sauvage", "DRUID", "Druide · niv. 34"), ("Basile Givre", "MAGE", "Mage · niv. 41"),
              ("Gaspard Rocroi", "WARRIOR", "Guerrier · niv. 27")]
    cols = [("Aujourd'hui", None), ("A · trait de couleur dessous", "A"), ("B · ombre rongée de la couleur", "B"),
            ("C · bords rongés seuls (couleur sur le nom)", "C")]
    CW = (W2 - 160) // 4
    for ci, (title, st) in enumerate(cols):
        x0 = 90 + ci * CW
        cv.text((x0, 160), title, 19, TX, weight="Medium")
        # bandeau du haut : perso en jeu
        cl = "DRUID"
        if st is None:
            rounded(x0, 190, 64, art(64, *CLS[cl]), cl)
        else:
            grunge(x0, 190, 64, art(64, *CLS[cl]), cl, st)
        cv.label((x0 + 80, 208), "En jeu", 13, T2)
        cv.text((x0 + 80, 236), "Ronce Sauvage", 20, cl, weight="Medium")
        cv.text((x0 + 80, 260), "Druide · 34 · Sombrivage", 15, T2)
        # liste des persos
        y = 330
        for name, c, sub in PERSOS:
            if st is None:
                rounded(x0, y, 40, art(40, *CLS[c]), c)
            else:
                grunge(x0, y, 40, art(40, *CLS[c]), c, st)
            cv.text((x0 + 56, y + 18), name, 18, c)
            cv.text((x0 + 56, y + 38), sub, 14, T2)
            y += 66
        cv.d.line((x0, y + 4, x0 + CW - 40, y + 4), fill=(70, 62, 50), width=1)
        # liste d'objets
        y += 30
        for name, q, colors in ITEMS:
            if st is None:
                rounded(x0, y, 40, art(40, *colors), q)
            else:
                grunge(x0, y, 40, art(40, *colors), q, st)
            cv.text((x0 + 56, y + 26), name, 17, q)
            y += 66
        cv.d.line((x0, y + 4, x0 + CW - 40, y + 4), fill=(70, 62, 50), width=1)
        # petites tailles (22 px, comme dans les trajets)
        y += 30
        cv.text((x0, y + 4), "en petit", 14, T2)
        for i, c in enumerate(("DRUID", "MAGE", "WARRIOR", "PRIEST")):
            if st is None:
                rounded(x0 + 80 + i * 44, y - 14, 24, art(24, *CLS[c]), c)
            else:
                grunge(x0 + 80 + i * 44, y - 14, 24, art(24, *CLS[c]), c, st)
    cv.text((90, H2 - 70), "Partout la même pièce (liste des persos, inventaire, trajets, LFG, talents, macros...) : un seul "
            "changement les habille toutes ; la lueur du bandeau du haut reste.", 17, TX)
    return cv.img


def mockup_repairs():
    """Réparations (idée 8 de la ROADMAP, maquette du 17/12/2026) : coût de réparation relevé par perso (relevé
    /hydre reparation : durabilité et coût de chaque objet porté, lisibles partout), le plus abîmé signalé. Liste des
    persos en parchemin, trois façons : A une colonne « Réparations » ; B rien en plus dans la liste, un mot sous le
    nom quand il faut réparer, détail dans l'infobulle ; C la colonne de A et un repère « Réparations » dans le
    bandeau du haut. Couleur d'après l'objet le plus abîmé : sous 50 % or, sous 25 % rouge. Persos inventés."""
    import make_textures as MT
    from PIL import ImageFilter
    W2, H2 = 2000, 1600
    TX, T2, T3 = "#e4dccd", "#a89c88", "#8a7f6e"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.label((80, 64), "Personnages · réparations")
    cv.hline(80, W2 - 80, 82)
    MASK, SHADOW = MT.grunge_mask(256, 7), MT.grunge_mask(256, 11)
    CLS = {"PALADIN": ((110, 60, 80), (246, 184, 209)), "HUNTER": ((60, 80, 40), (199, 227, 163)),
           "SHAMAN": ((30, 60, 110), (156, 200, 245)), "MAGE": ((30, 70, 90), (166, 227, 233))}

    def icon(x, y, n, cls):
        c1, c2 = CLS[cls]
        im = Image.new("RGB", (n, n), c1)
        d = ImageDraw.Draw(im)
        for i in range(14):
            k = i / 14
            col = tuple(int(c1[j] + (c2[j] - c1[j]) * k) for j in range(3))
            d.ellipse((n * (0.02 + k * 0.3), n * (0.02 + k * 0.3), n * (0.98 - k * 0.3), n * (0.98 - k * 0.3)), fill=col)
        e = int(n * 0.1)
        sm = SHADOW.resize((n + 2 * e, n + 2 * e), Image.LANCZOS)
        cv.img.paste(Image.new("RGB", sm.size, (0, 0, 0)), (x - e, y - e), sm.point(lambda v: v * 0.85))
        cv.img.paste(im, (x, y), MASK.resize((n, n), Image.LANCZOS))

    def money(xr, y, parts, size=22):
        """Montant aligné à droite : [(« 10 », « silver »), ...] » chiffres suivis de leur pièce."""
        x = xr
        for value, kind in reversed(parts):
            x -= 14
            cv.coin(x + 7, y - 8, 7, kind)
            x -= 6
            cv.text((x, y), value, size, TX, anchor="rs")
            x -= cv.width(value, size) + 10
        return x

    CH = [  # classe, nom, sous-ligne, niveau %, métiers, repos, or, pire %, coût, en jeu
        ("PALADIN", "Aube Claire", "niv. 37 · Désolace", 0.42, "Forge 165 · Minage 170", "12 %", [("31", "gold")],
         56, [("10", "silver"), ("85", "copper")], True),
        ("SHAMAN", "Orage Grondant", "niv. 22 · Forgefer · il y a 1 h", 0.21, "Cuir 120 · Dépeçage 140", "plein",
         [("12", "gold")], 18, [("1", "gold"), ("24", "silver")], False),
        ("HUNTER", "Brindille Vive", "niv. 31 · Dun Morogh · il y a 3 h", 0.72, "Cuir 54 · Dépeçage 201", "48 %",
         [("7", "gold")], 41, [("38", "silver"), ("10", "copper")], False),
        ("MAGE", "Basile Givre", "niv. 12 · Hurlevent · il y a 2 j", 0.35, "Couture 60", "plein", [("2", "gold")],
         100, None, False),
    ]

    def pcol(p):
        return "loss" if p < 25 else (GOLD if p < 50 else T2)
    GOLD = C["gold"]

    def panel(y0, title, variant):
        X0, X1 = 80, W2 - 80
        h = 140 + len(CH) * 92 + (40 if variant == "B" else 0)
        pp = parchment(X1 - X0, h, 81 + y0)
        cv.img.paste(pp, (X0, y0), pp)
        cv.text((X0 + 30, y0 + 44), title, 22, TX, weight="Medium")
        hy = y0 + 92
        CN, CL0, CL1, CPR, CRP, CRE, CGO = X0 + 30, X0 + 640, X0 + 860, X0 + 990, X0 + 1500, X0 + 1640, X1 - 30
        if variant == "B":
            CPR, CRE = X0 + 990, X0 + 1520
        cv.label((CN, hy), "Personnage", 15, T2)
        cv.label((CL0, hy), "Niveau · XP", 15, T2)
        cv.label((CPR, hy), "Métiers", 15, T2)
        if variant != "B":
            cv.label((CRP, hy), "Réparations", 15, T2, right=True)
        cv.label((CRE, hy), "Repos", 15, T2, right=True)
        cv.label((CGO, hy), "Or", 15, T2, right=True)
        cv.d.line((CN, hy + 14, CGO, hy + 14), fill=(70, 62, 50), width=1)
        y = hy + 60
        worst = min(CH, key=lambda c: c[7])
        for cls, name, sub, xp, prof, rest, gold, p, cost, here in CH:
            icon(CN, y - 24, 46, cls)
            cv.text((CN + 64, y - 2), name, 24, cls)
            if here:
                cv.label((CN + 64 + cv.width(name, 24) + 14, y - 6), "En jeu", 13, T3)
            line2 = sub
            cv.text((CN + 64, y + 24), line2, 17, T2)
            if variant == "B" and cost and p < 50:
                w = cv.width(line2 + " · ", 17)
                cv.text((CN + 64 + w, y + 24), "à réparer", 17, pcol(p))
                if cls == worst[0]:
                    cv.label((CN + 64 + w + cv.width("à réparer", 17) + 12, y + 20), "le plus abîmé", 12, "loss")
            cv.d.rectangle((CL0, y - 1, CL1, y + 1), fill=(60, 54, 44))
            cv.d.rectangle((CL0, y - 1, CL0 + (CL1 - CL0) * xp, y + 1), fill=rgb(cls))
            cv.text((CL1 + 18, y + 7), f"{round(xp * 100)} %", 17, T3)
            cv.text((CPR, y + 7), prof, 19, T2)
            if variant != "B":
                if cost:
                    money(CRP, y - 2, cost, 20)
                    cv.text((CRP, y + 24), f"{p} %" + (" · le plus abîmé" if cls == worst[0] else ""), 15, pcol(p),
                            anchor="rs")
                else:
                    cv.text((CRP, y + 7), "rien à réparer", 17, T3, anchor="rs")
            cv.text((CRE, y + 7), rest, 20, "accent" if rest == "plein" else T2, anchor="rs")
            money(CGO, y + 8, gold, 22)
            cv.d.line((CN, y + 46, CGO, y + 46), fill=(60, 54, 44), width=1)
            y += 92
        return y0 + h

    y = panel(120, "A · une colonne « Réparations » : coût, durabilité de l'objet le plus abîmé", "A")
    # B : infobulle du perso survolé, avec ses réparations
    yb = panel(y + 30, "B · rien de plus dans la liste : « à réparer » sous le nom (sous 50 %), détail au survol", "B")
    tx0, ty0, tx1 = 1220, y + 30 + 200, 1880
    ty1 = ty0 + 300
    cv.d.rectangle((tx0 + 6, ty0 + 6, tx1 - 6, ty1 - 6), fill=(18, 16, 13))
    tp = parchment(tx1 - tx0, ty1 - ty0, 93)
    cv.img.paste(tp, (tx0, ty0), tp)
    cv.dot(tx0 + 24, ty0 + 30, 4, "SHAMAN")
    cv.text((tx0 + 38, ty0 + 36), "Orage Grondant", 20, "SHAMAN", weight="Medium")
    cv.text((tx0 + 24, ty0 + 66), "Chaman · Forgefer · il y a 1 h", 15, T2)
    rows = [("Réparations", "1 po 24 pa", TX), ("Durabilité", "62 % en moyenne", TX),
            ("Le plus abîmé", "Mantelet de nécrorateur 18 %", "loss"), ("", "Défenseuse de Dalaran 31 %", GOLD),
            ("", "relevé il y a 1 h", T3)]
    yy = ty0 + 110
    for k, v, col in rows:
        if k:
            cv.label((tx0 + 24, yy), k, 13, T2)
        cv.text((tx0 + 200, yy), v, 17, col)
        yy += 34
    # C : colonne + repère du bandeau
    y0 = yb + 30
    pp = parchment(W2 - 160, 170, 97)
    cv.img.paste(pp, (80, y0), pp)
    cv.text((110, y0 + 44), "C · la colonne de A, et un repère « Réparations » dans le bandeau du haut", 22, TX,
            weight="Medium")
    for x, lab, big, sub, sc in ((900, "Trésor · 7 j", "31", "+8 po 39 pa", "gain"),
                                 (1240, "Repos plein", "3 / 7", "Brindille dans 4 h 09", "accent"),
                                 (1560, "Réparations", "1 po 73", "Orage : 18 %", "loss")):
        cv.label((x, y0 + 84), lab, 14, T2)
        cv.text((x, y0 + 128), big, 36, TX, weight="Medium")
        cv.text((x, y0 + 156), sub, 16, sc)
    cv.text((110, y0 + 128), "bandeau du haut :", 18, T2)
    return cv.img


def mockup_header_components():
    """Valeur des composants du compte dans le bandeau du haut (demande du joueur, 17/12/2026) : objets d'artisanat
    (classe « Artisanat » du jeu) de tous les persos, sacs, banque et courrier, au prix d'Auctionator. A : un repère
    de plus, « Composants · HV » ; B : sous le Trésor, une seconde ligne ; C : un repère « Patrimoine », or et
    composants ensemble. Infobulle du repère : les plus chers, par perso, objets sans prix. Persos inventés."""
    import make_textures as MT
    W2, H2 = 2000, 1500
    TX, T2, T3 = "#e4dccd", "#a89c88", "#8a7f6e"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.label((80, 64), "Bandeau du haut · valeur des composants")
    cv.hline(80, W2 - 80, 82)
    MASK, SHADOW = MT.grunge_mask(256, 7), MT.grunge_mask(256, 11)

    def icon(x, y, n, c1, c2):
        im = Image.new("RGB", (n, n), c1)
        d = ImageDraw.Draw(im)
        for i in range(14):
            k = i / 14
            col = tuple(int(c1[j] + (c2[j] - c1[j]) * k) for j in range(3))
            d.ellipse((n * (0.02 + k * 0.3), n * (0.02 + k * 0.3), n * (0.98 - k * 0.3), n * (0.98 - k * 0.3)), fill=col)
        e = int(n * 0.1)
        sm = SHADOW.resize((n + 2 * e, n + 2 * e), Image.LANCZOS)
        cv.img.paste(Image.new("RGB", sm.size, (0, 0, 0)), (x - e, y - e), sm.point(lambda v: v * 0.85))
        cv.img.paste(im, (x, y), MASK.resize((n, n), Image.LANCZOS))

    def big(x, y, value, coin=True):
        cv.text((x, y), value, 40, TX, weight="Medium")
        if coin:
            cv.coin(int(x + cv.width(value, 40, "Medium") + 16), y - 14, 9, "gold")

    def spark(x, y):
        pts = [(x + i * 70 / 6, y - v * 22) for i, v in enumerate([0.1, 0.1, 0.12, 0.1, 0.6, 0.9, 0.9])]
        cv.d.line(pts, fill=rgb("gain"), width=2)

    def band(y0, title, stats):
        X0, X1 = 80, W2 - 80
        pp = parchment(X1 - X0, 250, 61 + y0)
        cv.img.paste(pp, (X0, y0), pp)
        cv.text((X0 + 30, y0 + 44), title, 22, TX, weight="Medium")
        yb = y0 + 90
        icon(X0 + 30, yb, 92, (60, 30, 30), (200, 80, 60))
        cv.label((X0 + 150, yb + 18), "En jeu", 14, T2)
        cv.text((X0 + 150, yb + 56), "Orage Grondant", 30, "SHAMAN")
        cv.text((X0 + 150, yb + 86), "niv. 22 · Forgefer · depuis 6 min", 18, T2)
        for x, lab, value, coin, sub, sc, extra in stats:
            cv.label((x, yb + 18), lab, 14, T2)
            big(x, yb + 62, value, coin)
            if lab.startswith("Trésor"):
                spark(int(x + cv.width(value, 40, "Medium") + 44), yb + 58)
            cv.text((x, yb + 92), sub, 18, sc)
            if extra:
                cv.text((x, yb + 118), extra[0], 16, extra[1])
        cv.d.line((X0 + 30, y0 + 236, X1 - 30, y0 + 236), fill=(70, 62, 50), width=1)
        return y0 + 250

    SEM = (1350, "Cette semaine", "20 h 40", False, "de jeu, 8 perso(s)", T2, None)
    REP = (1650, "Repos plein", "4 / 8", False, "Brindille dans 1 h 21", "SHAMAN", None)
    y = band(120, "A · un repère de plus, « Composants · HV », à côté du Trésor", [
        (740, "Trésor · 7 j", "31", True, "+8 po 26 pa", "gain", None),
        (1050, "Composants · HV", "412", True, "1 284 objets", T2, None),
        SEM, REP])
    y = band(y + 30, "B · sous le Trésor, une seconde ligne : ce que valent les composants", [
        (740, "Trésor · 7 j", "31", True, "+8 po 26 pa", "gain", ("+ 412 po en composants", C["gold"])),
        SEM, REP])
    y = band(y + 30, "C · un repère « Patrimoine » à la place du Trésor : or et composants ensemble", [
        (740, "Patrimoine", "443", True, "31 or · 412 composants", T2, None),
        SEM, REP])

    # infobulle du repère (A ; la même au survol de la ligne en B, du repère en C)
    tx0, ty0, tx1 = 1040, y + 40, 1700
    ty1 = ty0 + 480
    cv.text((80, ty0 + 30), "infobulle du repère :", 18, T2)
    cv.d.rectangle((tx0 + 6, ty0 + 6, tx1 - 6, ty1 - 6), fill=(18, 16, 13))
    tp = parchment(tx1 - tx0, ty1 - ty0, 93)
    cv.img.paste(tp, (tx0, ty0), tp)
    cv.text((tx0 + 24, ty0 + 40), "Composants du compte", 20, TX, weight="Medium")
    cv.text((tx0 + 24, ty0 + 68), "prix d'Auctionator · sacs, banque et courrier", 15, T2)
    yy = ty0 + 112
    cv.label((tx0 + 24, yy), "Les plus chers", 13, T2)
    yy += 32
    for name, n, val, q in (("Étoffe de mage", "x 240", "96 po", "Q1"), ("Barre de mithril", "x 60", "84 po", "Q1"),
                            ("Essence éternelle inférieure", "x 12", "60 po", "Q2"),
                            ("Cuir épais", "x 140", "42 po", "Q1")):
        cv.text((tx0 + 24, yy), name, 17, q)
        cv.text((tx0 + 400, yy), n, 16, T3, anchor="rs")
        cv.text((tx1 - 24, yy), val, 17, TX, anchor="rs")
        yy += 30
    yy += 10
    cv.label((tx0 + 24, yy), "Par perso", 13, T2)
    yy += 32
    for name, cls, val in (("Aube Claire", "PALADIN", "188 po"), ("Orage Grondant", "SHAMAN", "131 po"),
                           ("Brindille Vive", "HUNTER", "93 po")):
        cv.text((tx0 + 24, yy), name, 17, cls)
        cv.text((tx1 - 24, yy), val, 17, TX, anchor="rs")
        yy += 30
    cv.text((tx0 + 24, yy + 14), "38 objets sans prix, comptés à 0 · relevé d'Auctionator il y a 2 j", 14, T3)
    return cv.img


def mockup_header_reminders():
    """Rappels du compte dans le bandeau du haut (idée 7 de la ROADMAP, maquette du 22/12/2026) : courrier qui expire,
    sacs presque pleins, repos plein, talent à placer, métier qui peut monter. A : une ligne de rappels en bas du
    bandeau ; B : une cloche à côté du perso en jeu, avec le nombre ; C : un repère « Rappels » de plus. Infobulle
    commune (clic sur une ligne : la rubrique qui va avec) et réglages (rubrique Personnages). Persos inventés."""
    import make_textures as MT
    W2, H2 = 2000, 1700
    TX, T2, T3, CL = "#e4dccd", "#a89c88", "#8a7f6e", "SHAMAN"
    URG, SOON = C["loss"], C["gold"]
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.label((80, 64), "Bandeau du haut · rappels du compte")
    cv.hline(80, W2 - 80, 82)
    MASK, SHADOW = MT.grunge_mask(256, 7), MT.grunge_mask(256, 11)

    def icon(x, y, n, c1, c2):
        im = Image.new("RGB", (n, n), c1)
        d = ImageDraw.Draw(im)
        for i in range(14):
            k = i / 14
            col = tuple(int(c1[j] + (c2[j] - c1[j]) * k) for j in range(3))
            d.ellipse((n * (0.02 + k * 0.3), n * (0.02 + k * 0.3), n * (0.98 - k * 0.3), n * (0.98 - k * 0.3)), fill=col)
        e = int(n * 0.1)
        sm = SHADOW.resize((n + 2 * e, n + 2 * e), Image.LANCZOS)
        cv.img.paste(Image.new("RGB", sm.size, (0, 0, 0)), (x - e, y - e), sm.point(lambda v: v * 0.85))
        cv.img.paste(im, (x, y), MASK.resize((n, n), Image.LANCZOS))

    def bell(cx, cy, s, color):
        # cloche au trait : dôme, bord évasé, battant
        col = rgb(color)
        cv.d.arc((cx - s, cy - s, cx + s, cy + s * 1.1), 180, 360, fill=col, width=3)
        cv.d.line((cx - s, cy + s * 0.05, cx - s * 1.25, cy + s * 0.8), fill=col, width=3)
        cv.d.line((cx + s, cy + s * 0.05, cx + s * 1.25, cy + s * 0.8), fill=col, width=3)
        cv.d.line((cx - s * 1.3, cy + s * 0.8, cx + s * 1.3, cy + s * 0.8), fill=col, width=3)
        cv.d.ellipse((cx - s * 0.28, cy + s * 0.95, cx + s * 0.28, cy + s * 1.45), fill=col)
        cv.d.line((cx, cy - s * 1.2, cx, cy - s), fill=col, width=3)

    def big(x, y, value, coin=True):
        cv.text((x, y), value, 40, TX, weight="Medium")
        if coin:
            cv.coin(int(x + cv.width(value, 40, "Medium") + 16), y - 14, 9, "gold")

    def band(y0, h, title, stats, bell_n=None):
        X0, X1 = 80, W2 - 80
        pp = parchment(X1 - X0, h, 71 + y0)
        cv.img.paste(pp, (X0, y0), pp)
        cv.text((X0 + 30, y0 + 44), title, 22, TX, weight="Medium")
        yb = y0 + 90
        icon(X0 + 30, yb, 92, (40, 60, 90), (120, 170, 230))
        cv.label((X0 + 150, yb + 18), "En jeu", 14, T2)
        cv.text((X0 + 150, yb + 56), "Orage Grondant", 30, CL)
        cv.text((X0 + 150, yb + 86), "niv. 22 · Forgefer · depuis 6 min", 18, T2)
        if bell_n:
            bx = int(X0 + 150 + cv.width("Orage Grondant", 30) + 40)
            bell(bx, yb + 38, 11, CL)
            cv.d.ellipse((bx + 8, yb + 18, bx + 34, yb + 44), fill=rgb(URG))
            cv.text((bx + 21, yb + 38), str(bell_n), 16, "#1a1b1d", weight="Medium", anchor="ms")
        for x, lab, value, coin, sub, sc in stats:
            cv.label((x, yb + 18), lab, 14, T2)
            if value:
                big(x, yb + 62, value, coin)
            cv.text((x, yb + 92), sub, 18, sc)
        return X0, X1, yb

    TRE = (700, "Trésor · 7 j", "31", True, "+8 po 26 pa", "gain")
    COM = (960, "Composants · HV", "412", True, "1 284 objets", T2)
    SEM = (1230, "Cette semaine", "20 h 40", False, "de jeu, 8 perso(s)", T2)
    REP = (1500, "Repos plein", "4 / 8", False, "Brindille dans 1 h 21", CL)

    # A : une ligne en bas du bandeau, les trois plus urgents, puis « + 2 »
    X0, X1, yb = band(120, 300, "A · une ligne de rappels en bas du bandeau, les plus urgents d'abord", [TRE, COM, SEM, REP])
    yl = yb + 160
    cv.d.line((X0 + 30, yl - 30, X1 - 30, yl - 30), fill=(70, 62, 50), width=1)
    x = X0 + 30
    for dot, txt, color in ((URG, "Courrier : 3 objets d'Aube Claire expirent dans 1 j", TX),
                            (SOON, "Sacs : Orage Grondant, 2 cases libres", TX),
                            (SOON, "Talent à placer : Cendre Noire, 2 points", TX)):
        cv.dot(x + 6, yl - 6, 5, dot)
        cv.text((x + 20, yl), txt, 18, color)
        x += int(cv.width(txt, 18)) + 56
    cv.text((X1 - 30, yl), "+ 2", 18, T2, anchor="rs")

    # B : une cloche à côté du nom, le nombre dans une pastille
    X0, X1, yb = band(450, 250, "B · une cloche à côté du perso en jeu, avec le nombre de rappels", [TRE, COM, SEM, REP], bell_n=5)

    # C : un repère de plus, « Rappels »
    X0, X1, yb = band(730, 250, "C · un repère « Rappels » de plus, le plus urgent dessous", [
        (660, "Trésor · 7 j", "31", True, "+8 po 26 pa", "gain"),
        (900, "Composants · HV", "412", True, "1 284 objets", T2),
        (1140, "Cette semaine", "20 h 40", False, "de jeu, 8 perso(s)", T2),
        (1380, "Repos plein", "4 / 8", False, "Brindille dans 1 h 21", CL),
        (1620, "Rappels", "5", False, "courrier d'Aube : 1 j", URG)])

    # infobulle commune
    tx0, ty0, tx1 = 80, 1030, 900
    ty1 = ty0 + 570
    cv.d.rectangle((tx0 + 6, ty0 + 6, tx1 - 6, ty1 - 6), fill=(18, 16, 13))
    tp = parchment(tx1 - tx0, ty1 - ty0, 97)
    cv.img.paste(tp, (tx0, ty0), tp)
    cv.text((tx0 + 24, ty0 + 40), "Rappels du compte", 20, TX, weight="Medium")
    cv.text((tx0 + 24, ty0 + 68), "clic sur une ligne : la rubrique qui va avec", 15, T2)
    yy = ty0 + 112
    GROUPS = [
        ("Courrier qui expire", [("Aube Claire", "PALADIN", "3 objets · 1 j", URG),
                                 ("Brindille Vive", "HUNTER", "12 po · 4 j", SOON)]),
        ("Sacs presque pleins", [("Orage Grondant", "SHAMAN", "2 cases libres", SOON)]),
        ("Talent à placer", [("Cendre Noire", "WARLOCK", "2 points", SOON)]),
        ("Repos plein", [("Brindille Vive", "HUNTER", "depuis 3 j", CL)]),
        ("Métier qui peut monter", [("Aube Claire", "PALADIN", "Forge 150 / 150 · palier Expert", SOON)]),
    ]
    for title, rows in GROUPS:
        cv.label((tx0 + 24, yy), title, 13, T2)
        yy += 30
        for name, cls, what, color in rows:
            cv.dot(tx0 + 32, yy - 6, 4, color)
            cv.text((tx0 + 46, yy), name, 17, cls)
            cv.text((tx1 - 24, yy), what, 17, TX, anchor="rs")
            yy += 28
        yy += 12
    cv.text((tx0 + 24, ty1 - 24), "rouge : à faire vite · or : bientôt", 14, T3)

    # réglages (rubrique Réglages de Personnages)
    sx0, sy0, sx1 = 980, 1030, W2 - 80
    sy1 = sy0 + 570
    sp = parchment(sx1 - sx0, sy1 - sy0, 103)
    cv.img.paste(sp, (sx0, sy0), sp)
    cv.text((sx0 + 30, sy0 + 44), "Réglages · Personnages · Rappels", 20, TX, weight="Medium")
    cv.d.line((sx0 + 30, sy0 + 62, sx1 - 30, sy0 + 62), fill=(70, 62, 50), width=1)

    def check(x, y, on):
        if on:
            cv.d.rectangle((x, y - 18, x + 22, y + 4), fill=(214, 170, 80))
            cv.d.line((x + 5, y - 7, x + 10, y - 2, x + 18, y - 13), fill=(20, 18, 14), width=3)
        else:
            cv.d.rectangle((x, y - 18, x + 22, y + 4), fill=(16, 14, 12), outline=(214, 170, 80), width=1)

    def slider(x, y, w, k, val):
        cv.d.rounded_rectangle((x, y - 3, x + w, y + 3), 3, fill=rgb("label"))
        cv.d.rounded_rectangle((x, y - 3, int(x + w * k), y + 3), 3, fill=rgb(CL))
        cv.d.ellipse((int(x + w * k) - 9, y - 9, int(x + w * k) + 9, y + 9), fill=(240, 240, 240))
        cv.d.rectangle((x + w + 20, y - 18, x + w + 100, y + 16), fill=rgb("#252629"))
        cv.text((x + w + 60, y + 7), val, 17, TX, anchor="ms")

    yy = sy0 + 110
    ROWS = [("Courrier qui expire", True, ("moins de", 0.3, "3 j")),
            ("Sacs presque pleins", True, ("moins de", 0.25, "4 cases")),
            ("Talent à placer", True, None),
            ("Repos plein", True, None),
            ("Métier qui peut monter", True, None)]
    for name, on, sl in ROWS:
        check(sx0 + 30, yy, on)
        cv.text((sx0 + 68, yy), name, 18, TX)
        if sl:
            cv.text((sx0 + 380, yy), sl[0], 16, T2)
            slider(sx0 + 470, yy - 6, 260, sl[1], sl[2])
        yy += 58
    yy += 10
    cv.d.line((sx0 + 30, yy - 24, sx1 - 30, yy - 24), fill=(70, 62, 50), width=1)
    check(sx0 + 30, yy + 10, False)
    cv.text((sx0 + 68, yy + 10), "Seulement le perso en jeu", 18, TX)
    cv.text((sx0 + 68, yy + 40), "sinon : tous les persos du compte", 15, T3)
    check(sx0 + 30, yy + 96, True)
    cv.text((sx0 + 68, yy + 96), "Le dire dans le chat à la connexion", 18, TX)
    cv.text((sx0 + 68, yy + 126), "une ligne : « Hydre : 5 rappels, le courrier d'Aube Claire expire dans 1 j »", 15, T3)

    cv.text((80, H2 - 70), "Repos plein reste aussi dans son repère ; un rappel disparaît dès que c'est fait "
            "(courrier relevé, sacs vidés, talent placé...).", 17, T2)
    return cv.img


def mockup_bag_crafting():
    """Objets qui servent à l'artisanat du compte (demande du joueur, 29/12/2026) : un repère sur les cases des sacs
    (posé par Hydre par-dessus, jamais dans la fenêtre du jeu ni celle d'un addon de sacs), et une ligne dans
    l'infobulle. A : petit marteau dans le coin, couleur de classe du perso qui s'en sert ; B : coin coloré en haut
    à gauche ; C : rien sur les cases, seulement l'infobulle. Objets et persos inventés."""
    from make_textures import grunge_mask
    W2, H2 = 1960, 960
    TX, T2, T3 = "#e4dccd", "#a89c88", "#8a7f6e"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.label((80, 64), "Sacs · objets qui servent à l'artisanat du compte")
    cv.hline(80, W2 - 80, 82)
    S, G = 64, 10
    MASK, SHADOW = grunge_mask(256, 7), grunge_mask(256, 11)
    # (couleur de l'icône, qualité, perso qui s'en sert : classe ou None, moi ?)
    ITEMS = [((150, 120, 90), "Q1", "PALADIN", False), ((90, 90, 100), "Q0", None, False),
             ((120, 150, 170), "Q1", "SHAMAN", True), ((160, 90, 70), "Q2", None, False),
             ((110, 140, 90), "Q1", "SHAMAN", True), ((170, 150, 110), "Q1", "HUNTER", False),
             ((80, 100, 150), "Q3", None, False), ((140, 110, 150), "Q1", "PALADIN", False),
             ((100, 100, 90), "Q1", None, False), ((150, 140, 80), "Q1", "SHAMAN", True),
             ((90, 120, 110), "Q2", None, False), ((130, 90, 90), "Q1", "HUNTER", False),
             ((120, 120, 130), "Q1", None, False), ((160, 130, 90), "Q1", "SHAMAN", True),
             ((90, 90, 90), "Q0", None, False)]

    def hammer(x, y, s, color):
        # petit marteau au trait plein : tête en travers, manche en biais, sur une pastille sombre
        cv.d.ellipse((x - s, y - s, x + s, y + s), fill=(14, 12, 10))
        col = rgb(color)
        k = s * 0.62
        cv.d.line((x - k * 0.7, y + k * 0.8, x + k * 0.35, y - k * 0.25), fill=col, width=max(2, int(s * 0.28)))
        cv.d.polygon([(x - k * 0.05, y - k * 0.95), (x + k * 0.95, y + k * 0.05), (x + k * 0.6, y + k * 0.4),
                      (x - k * 0.4, y - k * 0.6)], fill=col)

    def slot(x, y, it, mark):
        e = 5
        sh = SHADOW.resize((S + 2 * e, S + 2 * e), Image.LANCZOS)
        cv.img.paste(Image.new("RGB", sh.size, (0, 0, 0)), (x - e, y - e), sh.point(lambda v: v * 0.85))
        im = Image.new("RGB", (S, S), it[0])
        d = ImageDraw.Draw(im)
        light = tuple(min(255, int(c * 1.6)) for c in it[0])
        d.ellipse((S * .22, S * .22, S * .78, S * .78), fill=light)
        cv.img.paste(im, (x, y), MASK.resize((S, S), Image.LANCZOS))
        cv.d.line((x + 6, y + S + 5, x + S - 6, y + S + 5), fill=rgb(it[1]), width=3)
        who = it[2]
        if not who:
            return
        if mark == "A":
            hammer(x + 15, y + S - 15, 15, who)
        elif mark == "B":
            n = 20
            cv.d.polygon([(x, y), (x + n, y), (x, y + n)], fill=rgb(who))

    def bags(x0, y0, mark, title, sub):
        w = 5 * (S + G) - G + 48
        h = 3 * (S + G + 6) + 120
        pp = parchment(w, h, 41 + x0)
        cv.img.paste(pp, (x0, y0), pp)
        cv.text((x0 + 24, y0 + 40), title, 20, TX, weight="Medium")
        cv.text((x0 + 24, y0 + 66), sub, 15, T2)
        for k, it in enumerate(ITEMS):
            slot(x0 + 24 + (k % 5) * (S + G), y0 + 96 + (k // 5) * (S + G + 6), it, mark)
        return w

    x = 80
    w = bags(x, 120, "A", "A · un petit marteau dans le coin", "couleur de classe du perso qui s'en sert")
    bags(x + w + 60, 120, "B", "B · un coin coloré en haut à gauche", "couleur de classe du perso qui s'en sert")
    bags(x + 2 * (w + 60), 120, "C", "C · rien sur les cases", "seulement la ligne dans l'infobulle")

    # infobulle commune : le nom de l'objet, puis une ligne « Artisanat »
    tx0, ty0, tx1 = 80, 560, 760
    ty1 = ty0 + 330
    cv.d.rectangle((tx0 + 6, ty0 + 6, tx1 - 6, ty1 - 6), fill=(18, 16, 13))
    tp = parchment(tx1 - tx0, ty1 - ty0, 91)
    cv.img.paste(tp, (tx0, ty0), tp)
    cv.text((tx0 + 24, ty0 + 40), "Étoffe de laine", 20, "Q1", weight="Medium")
    cv.text((tx0 + 24, ty0 + 68), "Artisanat", 16, T2)
    cv.text((tx0 + 24, ty0 + 94), "Pile de 20", 16, T2)
    cv.d.line((tx0 + 24, ty0 + 116, tx1 - 24, ty0 + 116), fill=(70, 62, 50), width=1)
    yy = ty0 + 150
    hammer(tx0 + 36, yy - 6, 13, "gold")
    cv.text((tx0 + 56, yy), "Sert à l'artisanat du compte", 17, TX, weight="Medium")
    yy += 32
    for prof, name, cls, note in (("Couture", "Orage Grondant", "SHAMAN", "toi · 12 recettes"),
                                  ("Secourisme", "Aube Claire", "PALADIN", "4 recettes")):
        cv.text((tx0 + 56, yy), prof, 17, TX)
        cv.text((tx0 + 210, yy), name, 17, cls)
        cv.text((tx1 - 24, yy), note, 16, T3, anchor="rs")
        yy += 28
    yy += 10
    cv.text((tx0 + 56, yy), "en tout sur le compte : 86 (sacs 20, banque 66)", 15, T3)
    cv.text((tx0 + 24, ty1 - 22), "la même ligne pour A, B et C", 14, T3)

    # règles de la marque
    rx = 860
    cv.text((rx, 600), "Quels objets ?", 20, TX, weight="Medium")
    lines = [
        ("Un composant d'une recette connue d'un perso du compte (Métiers), ou d'une étape", TX),
        ("du guide pour monter un métier du compte.", TX),
        ("Couleur : celle du perso qui s'en sert ; plusieurs persos : celui qui est en jeu", TX),
        ("d'abord, sinon le premier.", TX),
        ("Les cases sont celles des sacs du jeu, de NaowhForever, de Baganator ou", TX),
        ("d'EllesmereUI : Hydre pose sa marque par-dessus, rien n'est changé dans leurs fenêtres.", TX),
        ("Réglages (Métiers) : montrer la marque ; seulement mes métiers ou tout le compte.", TX),
    ]
    yy = 640
    for t, c in lines:
        cv.text((rx, yy), t, 17, c)
        yy += 30
    return cv.img


def mockup_open_items():
    """Objets à ouvrir (demande du joueur, 29/12/2026) : palourdes, sacs, coffres, boîtes. Ouvrir tout seul est
    impossible (le jeu réserve l'usage d'un objet des sacs à un clic du joueur) : Hydre montre l'objet, un clic en
    ouvre un (bouton protégé, jamais en combat). A : un seul bouton, le prochain objet ; B : une petite barre, un
    bouton par objet ; C : une ligne sous les sacs, comme celle de Désenchanter. Objets inventés."""
    from make_textures import grunge_mask
    W2, H2 = 1960, 1010
    TX, T2, T3 = "#e4dccd", "#a89c88", "#8a7f6e"
    CL = "SHAMAN"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.label((80, 64), "Objets à ouvrir · un clic, un objet ouvert")
    cv.hline(80, W2 - 80, 82)
    MASK, SHADOW = grunge_mask(256, 7), grunge_mask(256, 11)
    # (nom, couleur de l'icône, forme, nombre)
    ITEMS = [("Palourde fermée", (150, 140, 120), "clam", 7), ("Sac de butin usé", (140, 105, 70), "sack", 2),
             ("Petit coffre ouvragé", (120, 90, 60), "box", 1)]

    def icon(x, y, S, it, count=True):
        e = max(4, S // 12)
        sh = SHADOW.resize((S + 2 * e, S + 2 * e), Image.LANCZOS)
        cv.img.paste(Image.new("RGB", sh.size, (0, 0, 0)), (x - e, y - e), sh.point(lambda v: v * 0.85))
        im = Image.new("RGB", (S, S), tuple(int(c * 0.55) for c in it[1]))
        d = ImageDraw.Draw(im)
        light = tuple(min(255, int(c * 1.45)) for c in it[1])
        if it[2] == "clam":
            d.chord((S * .16, S * .28, S * .84, S * .86), 180, 360, fill=light)
            d.chord((S * .16, S * .46, S * .84, S * .80), 0, 180, fill=it[1])
        elif it[2] == "sack":
            d.ellipse((S * .2, S * .34, S * .8, S * .88), fill=light)
            d.polygon([(S * .36, S * .38), (S * .64, S * .38), (S * .58, S * .18), (S * .42, S * .18)], fill=it[1])
        else:
            d.rectangle((S * .18, S * .38, S * .82, S * .82), fill=light)
            d.rectangle((S * .18, S * .26, S * .82, S * .42), fill=it[1])
            d.rectangle((S * .45, S * .38, S * .55, S * .52), fill=(230, 200, 120))
        cv.img.paste(im, (x, y), MASK.resize((S, S), Image.LANCZOS))
        if count:
            cv.text((x + S - 5, y + S - 6), str(it[3]), max(14, S // 4), TX, weight="Medium", anchor="rs")

    def scene(x0, y0, w, h, seed):
        # un bout d'écran de jeu, sombre, pour poser le bouton
        cv.d.rectangle((x0, y0, x0 + w, y0 + h), fill=(30, 33, 30))
        for k in range(9):
            r = 40 + (seed * 7 + k * 37) % 90
            cx, cy = x0 + (seed * 13 + k * 97) % w, y0 + (seed * 5 + k * 61) % h
            cv.d.ellipse((max(x0, cx - r), max(y0, cy - r), min(x0 + w, cx + r), min(y0 + h, cy + r)),
                         fill=(34 + k % 3 * 3, 38 + k % 2 * 4, 33))

    PW, PH, PY = 560, 330, 160
    # A : un seul bouton
    xa = 80
    cv.text((xa, PY - 26), "A · un seul bouton : le prochain objet", 20, TX, weight="Medium")
    scene(xa, PY, PW, PH, 3)
    bx, by, S = xa + 242, PY + 100, 76
    icon(bx, by, S, ITEMS[0])
    cv.text((bx + S // 2, by + S + 34), "Palourde fermée", 16, TX, anchor="ms")
    cv.text((bx + S // 2, by + S + 58), "puis 2 autres objets", 14, T3, anchor="ms")
    cv.text((xa + 16, PY + PH - 16), "dans le mode édition : placé où l'on veut", 14, T3)
    # B : une barre
    xb = xa + PW + 60
    cv.text((xb, PY - 26), "B · une petite barre : un bouton par objet", 20, TX, weight="Medium")
    scene(xb, PY, PW, PH, 8)
    S = 60
    bw = 3 * S + 2 * 14 + 32
    pp = parchment(bw, S + 32, 57)
    bx0, by0 = xb + (PW - bw) // 2, PY + 110
    cv.img.paste(pp, (bx0, by0), pp)
    for k, it in enumerate(ITEMS):
        icon(bx0 + 16 + k * (S + 14), by0 + 16, S, it)
    cv.text((bx0 + bw // 2, by0 + S + 72), "la barre disparaît quand il n'y a rien à ouvrir", 14, T3, anchor="ms")
    cv.text((xb + 16, PY + PH - 16), "dans le mode édition : placée où l'on veut", 14, T3)
    # C : la ligne sous les sacs
    xc = xb + PW + 60
    cv.text((xc, PY - 26), "C · une ligne sous les sacs", 20, TX, weight="Medium")
    scene(xc, PY, PW, PH, 13)
    gx, gy, gw = xc + 40, PY + 24, PW - 80
    cv.d.rectangle((gx, gy, gx + gw, gy + 170), fill=(24, 22, 20), outline=(60, 54, 46))
    cv.text((gx + 14, gy + 26), "Sacs", 15, T2)
    for k in range(16):
        c = (70 + (k * 23) % 60, 60 + (k * 31) % 50, 50 + (k * 17) % 40)
        cx0, cy0 = gx + 14 + (k % 8) * 50, gy + 44 + (k // 8) * 54
        cv.d.rectangle((cx0, cy0, cx0 + 42, cy0 + 42), fill=c)
    ly = gy + 178
    lp = parchment(gw, 42, 71)
    cv.img.paste(lp, (gx, ly), lp)
    icon(gx + 12, ly + 7, 28, ITEMS[0], count=False)
    cv.text((gx + 52, ly + 27), "10 objets à ouvrir · palourde, sac, coffre", 15, TX)
    cv.text((gx + gw - 14, ly + 27), "ouvrir", 15, CL, anchor="rs")
    cv.text((xc + 16, PY + PH - 16), "collée aux sacs, comme Désenchanter ; « ouvrir » en ouvre un", 14, T3)

    # infobulle commune
    tx0, ty0, tx1 = 80, 560, 760
    ty1 = ty0 + 360
    cv.d.rectangle((tx0 + 6, ty0 + 6, tx1 - 6, ty1 - 6), fill=(18, 16, 13))
    tp = parchment(tx1 - tx0, ty1 - ty0, 93)
    cv.img.paste(tp, (tx0, ty0), tp)
    cv.text((tx0 + 24, ty0 + 40), "Palourde fermée", 20, "Q1", weight="Medium")
    cv.text((tx0 + 24, ty0 + 68), "7 dans les sacs", 16, T2)
    cv.d.line((tx0 + 24, ty0 + 90, tx1 - 24, ty0 + 90), fill=(70, 62, 50), width=1)
    yy = ty0 + 124
    for k, v in (("Clic", "en ouvrir une"), ("Clic droit", "ne plus proposer cet objet")):
        cv.text((tx0 + 24, yy), k, 17, CL)
        cv.text((tx0 + 170, yy), v, 17, TX)
        yy += 30
    yy += 14
    cv.text((tx0 + 24, yy), "Ensuite", 15, T3)
    yy += 32
    for it in ITEMS[1:]:
        icon(tx0 + 24, yy - 20, 26, it, count=False)
        cv.text((tx0 + 62, yy), it[0], 16, TX)
        cv.text((tx1 - 24, yy), "x %d" % it[3], 16, T3, anchor="rs")
        yy += 36
    cv.text((tx0 + 24, ty1 - 22), "la même infobulle pour A, B et C", 14, T3)

    # règles
    rx = 860
    cv.text((rx, 600), "Quels objets ?", 20, TX, weight="Medium")
    lines = [
        "Ceux que le jeu dit « à ouvrir » (clic droit pour ouvrir) : palourdes, sacs, coffres, boîtes.",
        "Un coffre fermé à clé n'est proposé qu'une fois crocheté.",
        "Un clic = un objet ouvert : le jeu refuse qu'un addon les ouvre tout seul.",
        "En combat : rien (le bouton s'efface, il revient après le combat).",
        "Le butin s'ouvre comme d'habitude (fenêtre du jeu, ou butin automatique).",
        "Réglages (Rangement) : montrer le bouton ; objets ignorés, avec « ne plus ignorer ».",
    ]
    yy = 640
    for t in lines:
        cv.text((rx, yy), t, 17, TX)
        yy += 30
    return cv.img


def mockup_consumables():
    """Barre des consommables (demande du joueur, 29/12/2026) : les consommables des sacs s'y ajoutent tout seuls
    (potions, nourriture, boissons, bandages, élixirs, pierres...) ; clic : l'utiliser ; clic droit : le retirer de
    la barre ; liste des retirés pour annuler. Mode édition : placer la barre et changer l'ordre. A : une ligne ;
    B : une colonne ; C : par sorte, avec un petit titre. Objets inventés."""
    from make_textures import grunge_mask
    W2, H2 = 1960, 1180
    TX, T2, T3, GOLD = "#e4dccd", "#a89c88", "#8a7f6e", C["gold"]
    CL = "SHAMAN"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.label((80, 64), "Barre des consommables · ajoutés tout seuls, retirés d'un clic droit")
    cv.hline(80, W2 - 80, 82)
    MASK, SHADOW = grunge_mask(256, 7), grunge_mask(256, 11)
    # (nom, sorte, couleur, forme, nombre)
    ITEMS = [("Potion de soins supérieure", "Soins", (190, 60, 60), "potion", 6),
             ("Potion de mana", "Mana", (70, 100, 200), "potion", 4),
             ("Pain de seigle", "Nourriture", (190, 150, 90), "bread", 20),
             ("Eau de source", "Boisson", (120, 170, 210), "potion", 18),
             ("Bandage en laine épais", "Bandages", (210, 200, 180), "bandage", 9),
             ("Élixir de défense", "Élixirs", (110, 170, 90), "potion", 2),
             ("Pierre à aiguiser solide", "Pierres", (150, 150, 160), "stone", 5)]

    def icon(x, y, S, it, count=True):
        e = max(4, S // 12)
        sh = SHADOW.resize((S + 2 * e, S + 2 * e), Image.LANCZOS)
        cv.img.paste(Image.new("RGB", sh.size, (0, 0, 0)), (x - e, y - e), sh.point(lambda v: v * 0.85))
        col = it[2]
        im = Image.new("RGB", (S, S), tuple(int(c * 0.35) for c in col))
        d = ImageDraw.Draw(im)
        light = tuple(min(255, int(c * 1.25)) for c in col)
        if it[3] == "potion":
            d.ellipse((S * .24, S * .36, S * .76, S * .88), fill=light)
            d.rectangle((S * .42, S * .16, S * .58, S * .40), fill=(200, 190, 170))
        elif it[3] == "bread":
            d.ellipse((S * .14, S * .32, S * .86, S * .80), fill=light)
            d.line((S * .34, S * .44, S * .42, S * .66), fill=col, width=max(2, S // 16))
            d.line((S * .56, S * .42, S * .64, S * .64), fill=col, width=max(2, S // 16))
        elif it[3] == "bandage":
            d.ellipse((S * .2, S * .2, S * .8, S * .8), fill=light)
            d.ellipse((S * .38, S * .38, S * .62, S * .62), fill=tuple(int(c * 0.6) for c in col))
        else:
            d.polygon([(S * .2, S * .7), (S * .5, S * .22), (S * .82, S * .5), (S * .55, S * .84)], fill=light)
        cv.img.paste(im, (x, y), MASK.resize((S, S), Image.LANCZOS))
        if count:
            cv.text((x + S - 4, y + S - 5), str(it[4]), max(13, S // 4), TX, weight="Medium", anchor="rs")

    def scene(x0, y0, w, h, seed):
        cv.d.rectangle((x0, y0, x0 + w, y0 + h), fill=(30, 33, 30))
        for k in range(9):
            r = 40 + (seed * 7 + k * 37) % 90
            cx, cy = x0 + (seed * 13 + k * 97) % w, y0 + (seed * 5 + k * 61) % h
            cv.d.ellipse((max(x0, cx - r), max(y0, cy - r), min(x0 + w, cx + r), min(y0 + h, cy + r)),
                         fill=(34 + k % 3 * 3, 38 + k % 2 * 4, 33))

    def strip(x, y, w, h, seed):
        pp = parchment(w, h, seed)
        cv.img.paste(pp, (x, y), pp)

    S, G, PY, PH = 44, 8, 160, 380
    # A : une ligne
    xa, wa = 80, 640
    cv.text((xa, PY - 26), "A · une ligne", 20, TX, weight="Medium")
    scene(xa, PY, wa, PH, 3)
    bw = len(ITEMS) * (S + G) - G + 24
    bx, by = xa + (wa - bw) // 2, PY + 150
    strip(bx, by, bw, S + 24, 51)
    for k, it in enumerate(ITEMS):
        icon(bx + 12 + k * (S + G), by + 12, S, it)
    cv.text((xa + wa // 2, by + S + 60), "un consommable de plus dans les sacs : il s'ajoute au bout", 14, T3,
            anchor="ms")
    cv.text((xa + 16, PY + PH - 16), "s'allonge et se raccourcit tout seul ; cachée s'il n'y a rien", 14, T3)
    # B : une colonne
    xb, wb = xa + wa + 40, 300
    cv.text((xb, PY - 26), "B · une colonne", 20, TX, weight="Medium")
    scene(xb, PY, wb, PH, 8)
    bh = len(ITEMS) * (S + G) - G + 24
    bx, by = xb + (wb - S - 24) // 2, PY + (PH - bh) // 2
    strip(bx, by, S + 24, bh, 53)
    for k, it in enumerate(ITEMS):
        icon(bx + 12, by + 12 + k * (S + G), S, it)
    # C : par sorte
    xc, wc = xb + wb + 40, W2 - 80 - (xb + wb + 40)
    cv.text((xc, PY - 26), "C · par sorte, avec un petit titre", 20, TX, weight="Medium")
    scene(xc, PY, wc, PH, 13)
    groups = [("Soins", ITEMS[0:2]), ("Nourriture", ITEMS[2:4]), ("Bandages", ITEMS[4:5]),
              ("Élixirs", ITEMS[5:7])]
    gw = sum(len(g[1]) * (S + G) - G + 30 for g in groups) + 16
    bx, by = xc + (wc - gw) // 2, PY + 140
    strip(bx, by, gw, S + 50, 57)
    x = bx + 16
    for title, its in groups:
        cv.text((x, by + 22), title.upper(), 11, T2)
        for k, it in enumerate(its):
            icon(x + k * (S + G), by + 32, S, it)
        x += len(its) * (S + G) - G + 30
    cv.text((xc + 16, PY + PH - 16), "les sortes vides ne prennent pas de place", 14, T3)

    # infobulle commune
    tx0, ty0, tx1 = 80, 600, 660
    ty1 = ty0 + 250
    cv.d.rectangle((tx0 + 6, ty0 + 6, tx1 - 6, ty1 - 6), fill=(18, 16, 13))
    tp = parchment(tx1 - tx0, ty1 - ty0, 95)
    cv.img.paste(tp, (tx0, ty0), tp)
    cv.text((tx0 + 24, ty0 + 40), "Potion de soins supérieure", 20, "Q1", weight="Medium")
    cv.text((tx0 + 24, ty0 + 68), "Soins · 6 dans les sacs", 16, T2)
    cv.d.line((tx0 + 24, ty0 + 90, tx1 - 24, ty0 + 90), fill=(70, 62, 50), width=1)
    yy = ty0 + 126
    for k, v in (("Clic", "l'utiliser"), ("Clic droit", "la retirer de la barre"),
                 ("Mode édition", "la glisser pour changer l'ordre")):
        cv.text((tx0 + 24, yy), k, 17, CL)
        cv.text((tx0 + 190, yy), v, 17, TX)
        yy += 30
    cv.text((tx0 + 24, ty1 - 22), "la même infobulle pour A, B et C", 14, T3)

    # mode édition : la barre et l'ordre
    ex0, ey0 = 720, 600
    cv.text((ex0, ey0 + 16), "Mode édition", 20, TX, weight="Medium")
    cv.text((ex0, ey0 + 44), "la barre se place comme les autres éléments ; ses consommables se glissent", 15, T2)
    bw = 5 * (S + G) - G + 24
    bx, by = ex0, ey0 + 80
    cv.d.rectangle((bx - 8, by - 8, bx + bw + 8, by + S + 32), outline=rgb(CL), width=1)
    cv.text((bx - 8, by - 16), "BARRE DES CONSOMMABLES", 11, CL)
    strip(bx, by, bw, S + 24, 59)
    order = [ITEMS[0], ITEMS[2], ITEMS[3], ITEMS[4], ITEMS[6]]
    for k, it in enumerate(order):
        if k == 1:
            cv.d.rectangle((bx + 12 + k * (S + G), by + 12, bx + 12 + k * (S + G) + S, by + 12 + S),
                           outline=rgb(CL), width=1)
            continue
        icon(bx + 12 + k * (S + G), by + 12, S, it)
    icon(bx + 12 + (S + G) + 18, by + 12 + 30, S, ITEMS[2])  # le pain, glissé
    cv.text((bx + bw + 30, by + 36), "le pain, glissé à sa nouvelle place", 14, T3)

    # réglages : retirés de la barre
    sx0, sy0, sx1 = 720, 800, W2 - 80
    sy1 = H2 - 60
    cv.d.rectangle((sx0, sy0, sx1, sy1), fill=rgb("bg"))
    cv.label((sx0 + 24, sy0 + 34), "Réglages · barre des consommables")
    cv.hline(sx0 + 24, sx1 - 24, sy0 + 48)
    yy = sy0 + 84
    for k, (lab, on) in enumerate((("Montrer la barre", True), ("Ajouter tout seul les nouveaux consommables", True),
                                   ("Cachée en combat", False))):
        cv.d.rectangle((sx0 + 24, yy - 14, sx0 + 38, yy), fill=GOLD if on else None, outline=GOLD)
        cv.text((sx0 + 50, yy), lab, 16, TX)
        yy += 32
    rx = sx0 + 620
    cv.label((rx, sy0 + 84), "Retirés de la barre · 3")
    yy = sy0 + 116
    for it in (ITEMS[1], ITEMS[5], ("Eau gazeuse", "Boisson", (140, 190, 220), "potion", 3)):
        icon(rx, yy - 20, 26, it, count=False)
        cv.text((rx + 38, yy - 2), it[0], 16, TX)
        cv.text((sx1 - 24, yy - 2), "remettre", 15, CL, anchor="rs")
        yy += 34
    cv.text((rx, yy + 14), "annuler le dernier retrait", 15, CL)
    cv.text((sx1 - 24, yy + 14), "tout remettre", 15, CL, anchor="rs")
    return cv.img


def mockup_mail_book():
    """Carnet d'adresses de la boîte aux lettres (demande du joueur, 29/12/2026) : mes persos (rerolls), mes amis,
    envois récents (journal du courrier, Hydre.db.mailLog). Un clic sur un nom l'écrit dans « À : » du jeu.
    A : un onglet « Carnet » dans le panneau Courrier d'Hydre (à droite de la boîte) ; B : une colonne à gauche de la
    boîte, sur l'onglet « Envoyer » du jeu ; C : une petite liste sous le champ « À : », filtrée pendant qu'on tape.
    Persos et amis inventés."""
    W2, H2 = 2180, 1260
    TX, T2, T3, GOLD = "#e4dccd", "#a89c88", "#8a7f6e", C["gold"]
    CL = "MAGE"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.label((80, 64), "Courrier · carnet d'adresses : mes persos, mes amis, envois récents")
    cv.hline(80, W2 - 80, 82)

    ALTS = [("Ronce Sauvage", "DRUID", "60", "Banque", "Herboristerie · Alchimie"),
            ("Sauge Vivace", "ROGUE", "42", "", "Travail du cuir · Dépeçage"),
            ("Basile Givre", "MAGE", "38", "HV", "Enchantement · Couture"),
            ("Aube Claire", "PALADIN", "25", "", "Forge · Minage")]
    FRIENDS = [("Grimbald", "WARRIOR", "60", True, "Forge-Fer"), ("Lysandra", "PRIEST", "54", True, "Orneval"),
               ("Torvik", "HUNTER", "47", False, "vu il y a 3 j")]
    RECENT = [("Sauge Vivace", "ROGUE", "hier", "Peau légère x6"),
              ("Grimbald", "WARRIOR", "il y a 2 j", "12 po"),
              ("Mirelle", "WARLOCK", "il y a 5 j", "Étoffe de laine x20")]

    def dot(x, y, r, col):
        cv.d.ellipse((x - r, y - r, x + r, y + r), fill=rgb(col) if isinstance(col, str) else col)

    def classicon(x, y, s, cls):
        cv.d.rectangle((x, y, x + s, y + s), fill=(20, 18, 15))
        cv.d.rectangle((x + 3, y + 3, x + s - 3, y + s - 3), fill=tuple(int(c * 0.55) for c in rgb(cls)))

    def game_mail(x0, y0, w, h, field=True):
        # fenêtre du jeu (boîte aux lettres, onglet Envoyer) : jamais modifiée
        cv.d.rectangle((x0, y0, x0 + w, y0 + h), fill=(46, 36, 26), outline=(120, 96, 60), width=3)
        cv.text((x0 + w // 2, y0 + 40), "Boîte aux lettres", 20, "#d8b878", anchor="ms")
        cv.text((x0 + w // 2, y0 + 66), "(fenêtre du jeu, onglet Envoyer)", 14, "#a08860", anchor="ms")
        if field:
            cv.text((x0 + 24, y0 + 112), "À :", 16, "#d8b878")
            cv.d.rectangle((x0 + 64, y0 + 94, x0 + w - 24, y0 + 120), fill=(22, 18, 14), outline=(110, 90, 60))
        for k in range(3):
            cv.d.rectangle((x0 + 24, y0 + 150 + k * 40, x0 + w - 24, y0 + 176 + k * 40), fill=(38, 30, 22))

    def section(x, y, title, w):
        cv.text((x, y), title.upper(), 12, T2)
        cv.d.line((x, y + 8, x + w, y + 8), fill=(70, 62, 50), width=1)
        return y + 34

    def alt_row(x, y, w, a, compact=False):
        classicon(x, y - 18, 22, a[1])
        cv.text((x + 32, y), a[0], 16, a[1])
        if a[3]:
            tw = len(a[3]) * 8 + 14
            nx = x + 32 + len(a[0]) * 9 + 10
            cv.d.rounded_rectangle((nx, y - 15, nx + tw, y + 3), 4, outline=GOLD)
            cv.text((nx + tw // 2, y - 2), a[3], 11, GOLD, anchor="ms")
        cv.text((x + w, y), "niv. " + a[2], 14, T3, anchor="rs")
        if not compact:
            cv.text((x + 32, y + 20), a[4], 13, T3)
            return y + 46
        return y + 30

    def friend_row(x, y, w, f, compact=False):
        dot(x + 8, y - 6, 5, "gain" if f[3] else (90, 90, 90))
        cv.text((x + 32, y), f[0], 16, f[1] if f[3] else T3)
        cv.text((x + w, y), (("niv. " + f[2]) if compact else f[4]), 14, T3, anchor="rs")
        return y + 30

    def recent_row(x, y, w, r, compact=False):
        cv.text((x + 32, y), r[0], 16, r[1])
        cv.text((x + w, y), r[2], 14, T3, anchor="rs")
        if not compact:
            cv.text((x + 32, y + 20), r[3], 13, T3)
            return y + 46
        return y + 30

    def search(x, y, w, text, ph=True):
        cv.d.rectangle((x, y, x + w, y + 30), fill=(20, 18, 15), outline=(70, 62, 50))
        cv.text((x + 12, y + 21), text, 15, T3 if ph else TX)

    # ---- A : onglet du panneau Courrier
    ax = 80
    cv.text((ax, 128), "A · un onglet « Carnet » dans le panneau Courrier d'Hydre", 20, TX, weight="Medium")
    game_mail(ax, 150, 300, 560)
    px, pw, ph = ax + 312, 470, 900
    pp = parchment(pw, ph, 61)
    cv.img.paste(pp, (px, 150), pp)
    cv.label((px + 24, 190), "Hydre · courrier", color=CL)
    tx = px + 24
    for t, n, on in (("Relever", "3", False), ("Envoyer aux persos", "2", False), ("Carnet", "", True)):
        cv.text((tx, 232), t, 16, TX if on else T2)
        tw = int(len(t) * 8.4)
        if n:
            cv.text((tx + tw + 6, 232), n, 13, CL)
        if on:
            cv.d.line((tx, 240, tx + tw, 240), fill=rgb(TX), width=2)
        tx += tw + 34
    search(px + 24, 260, pw - 48, "Chercher un nom...")
    y = section(px + 24, 324, "Mes persos · 4", pw - 48)
    for a in ALTS:
        y = alt_row(px + 24, y, pw - 48, a)
    y = section(px + 24, y + 8, "Amis · 2 en ligne", pw - 48)
    for f in FRIENDS:
        y = friend_row(px + 24, y, pw - 48, f)
    y = section(px + 24, y + 8, "Envois récents", pw - 48)
    for r in RECENT:
        y = recent_row(px + 24, y, pw - 48, r)
    cv.text((px + 24, 150 + ph - 22), "clic : le nom va dans « À : » ; le panneau s'ouvre toujours avec la boîte", 13,
            T3)

    # ---- B : colonne à gauche
    bx = 960
    cv.text((bx, 128), "B · une colonne à gauche de la boîte", 20, TX, weight="Medium")
    cw = 340
    pp = parchment(cw, 680, 63)
    cv.img.paste(pp, (bx, 150), pp)
    cv.label((bx + 20, 186), "Carnet", color=CL)
    search(bx + 20, 202, cw - 40, "Chercher...")
    y = section(bx + 20, 262, "Mes persos", cw - 40)
    for a in ALTS:
        y = alt_row(bx + 20, y, cw - 40, a, compact=True)
    y = section(bx + 20, y + 6, "Amis", cw - 40)
    for f in FRIENDS:
        y = friend_row(bx + 20, y, cw - 40, f, compact=True)
    y = section(bx + 20, y + 6, "Récents", cw - 40)
    for r in RECENT:
        y = recent_row(bx + 20, y, cw - 40, r, compact=True)
    game_mail(bx + cw + 12, 150, 300, 560)
    cv.text((bx, 860), "seulement sur l'onglet « Envoyer » du jeu ; plus étroit, une ligne par nom", 13, T3)

    # ---- C : liste sous « À : »
    cx = 80
    cy = 1090 - 20
    cv.text((1640 - 1640 + 960, 920), "C · une petite liste sous « À : », pendant qu'on tape", 20, TX,
            weight="Medium")
    gx, gy = 960, 945
    game_mail(gx, gy, 380, 290)
    cv.text((gx + 74, gy + 113), "sa", 16, TX)
    lp = parchment(320, 134, 67)
    lx, ly = gx + 64, gy + 126
    cv.img.paste(lp, (lx, ly), lp)
    yy = ly + 30
    for name, cls, tag in (("Sauge Vivace", "ROGUE", "mon perso"), ("Saelis", "PRIEST", "amie, en ligne"),
                           ("Sanderin", "SHAMAN", "envoyé il y a 4 j")):
        cv.text((lx + 16, yy), name, 16, cls)
        cv.text((lx + 304, yy), tag, 13, T3, anchor="rs")
        yy += 30
    cv.text((lx + 16, ly + 120), "flèches + Entrée, ou clic", 12, T3)
    cv.text((gx + 400, gy + 120), "filtrée par ce qui est tapé :", 15, T2)
    cv.text((gx + 400, gy + 146), "mes persos, puis amis, puis récents", 15, T2)
    cv.text((gx + 400, gy + 172), "posée sous le champ, jamais dedans", 15, T2)

    # règles
    rx, ry = 1690, 160
    cv.text((rx, ry), "Ce qui est repris", 20, TX, weight="Medium")
    lines = [
        "Mes persos : ceux du compte (même royaume),",
        "couleur de classe, niveau, rôle Banque ou HV",
        "(onglet « À recevoir ») et métiers.",
        "Infobulle : place dans les sacs, et ce que",
        "Hydre a à lui envoyer.",
        "",
        "Amis : la liste d'amis du jeu, en ligne d'abord.",
        "",
        "Récents : le journal du courrier (Rangement),",
        "derniers noms écrits, ni persos ni amis en double.",
        "",
        "Un clic écrit le nom dans « À : » du jeu,",
        "rien d'autre n'y change.",
        "Clic droit : épingler en haut (favoris),",
        "ou retirer un récent.",
    ]
    yy = ry + 40
    for t in lines:
        if t:
            cv.text((rx, yy), t, 16, TX)
        yy += 26
    return cv.img


def mockup_fishing():
    """Mode pêche (demande du joueur, 30/12/2026, ROADMAP) : un mode qu'on allume pour pêcher. A : une petite barre
    (lancer, niveau, appât, canne) ; B : le double-clic seul, avec un repère discret ; C : un panneau avec les prises
    de la séance et de la zone. Réglages communs : double-clic, son du bouchon, butin automatique, canne et appât,
    équipement remis en sortant. Prises et zone inventées."""
    from make_textures import grunge_mask
    W2, H2 = 1960, 1090
    TX, T2, T3, GOLD = "#e4dccd", "#a89c88", "#8a7f6e", C["gold"]
    CL = "SHAMAN"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.label((80, 64), "Mode pêche · lancer d'un double-clic, son du bouchon, appât, prises")
    cv.hline(80, W2 - 80, 82)
    MASK, SHADOW = grunge_mask(256, 7), grunge_mask(256, 11)

    def icon(x, y, S, col, shape, count=None):
        e = max(4, S // 12)
        sh = SHADOW.resize((S + 2 * e, S + 2 * e), Image.LANCZOS)
        cv.img.paste(Image.new("RGB", sh.size, (0, 0, 0)), (x - e, y - e), sh.point(lambda v: v * 0.85))
        im = Image.new("RGB", (S, S), tuple(int(c * 0.35) for c in col))
        d = ImageDraw.Draw(im)
        light = tuple(min(255, int(c * 1.25)) for c in col)
        if shape == "rod":
            d.line((S * .2, S * .85, S * .82, S * .15), fill=light, width=max(2, S // 10))
            d.line((S * .82, S * .15, S * .82, S * .6), fill=(220, 220, 220), width=1)
            d.ellipse((S * .76, S * .58, S * .88, S * .7), fill=(220, 80, 70))
        elif shape == "fish":
            d.ellipse((S * .14, S * .34, S * .72, S * .70), fill=light)
            d.polygon([(S * .68, S * .52), (S * .9, S * .32), (S * .9, S * .72)], fill=light)
        else:  # appât
            d.ellipse((S * .28, S * .28, S * .72, S * .72), fill=light)
            d.line((S * .5, S * .1, S * .5, S * .3), fill=(220, 220, 220), width=1)
        cv.img.paste(im, (x, y), MASK.resize((S, S), Image.LANCZOS))
        if count is not None:
            cv.text((x + S - 4, y + S - 5), str(count), max(13, S // 3), TX, weight="Medium", anchor="rs")

    def water(x0, y0, w, h, seed):
        cv.d.rectangle((x0, y0, x0 + w, y0 + h), fill=(22, 34, 40))
        for k in range(14):
            yy = y0 + 20 + (seed * 11 + k * 29) % (h - 40)
            xx = x0 + (seed * 37 + k * 71) % (w - 120)
            cv.d.line((xx, yy, xx + 60 + k % 4 * 15, yy), fill=(36, 54, 62), width=2)
        # bouchon
        bx, by = x0 + w // 2 + 40, y0 + h // 2 + 30
        cv.d.ellipse((bx - 7, by - 7, bx + 7, by + 7), fill=(210, 70, 60))
        cv.d.ellipse((bx - 7, by - 2, bx + 7, by + 7), fill=(230, 225, 215))

    def bar(x, y, w, val, mx, col):
        cv.d.rectangle((x, y, x + w, y + 4), fill=(50, 46, 40))
        cv.d.rectangle((x, y, x + int(w * val / mx), y + 4), fill=rgb(col))

    def strip(x, y, w, h, seed):
        pp = parchment(w, h, seed)
        cv.img.paste(pp, (x, y), pp)

    PW, PH, PY = 560, 420, 160
    # ---- A : petite barre
    xa = 80
    cv.text((xa, PY - 26), "A · une petite barre", 20, TX, weight="Medium")
    water(xa, PY, PW, PH, 2)
    bw, bh = 400, 92
    bx, by = xa + (PW - bw) // 2, PY + 40
    strip(bx, by, bw, bh, 71)
    icon(bx + 14, by + 14, 64, (120, 150, 110), "rod")
    cv.text((bx + 14 + 32, by + 14 + 62), "", 12, TX)
    cv.text((bx + 92, by + 34), "Pêche  142 / 225", 16, TX, weight="Medium")
    bar(bx + 92, by + 44, 180, 142, 225, CL)
    cv.text((bx + 92, by + 72), "palier 150 dans 8 points", 13, T3)
    icon(bx + bw - 74, by + 22, 40, (200, 170, 90), "lure")
    cv.text((bx + bw - 54, by + 82), "6:12", 14, GOLD, anchor="ms")
    cv.text((bx + bw - 14, by + 34), "", 12, TX)
    cv.text((xa + PW // 2, by + bh + 28), "clic sur la canne : lancer · double-clic sur l'eau aussi", 14, T3,
            anchor="ms")
    cv.text((xa + 16, PY + PH - 16), "allumée : la barre apparaît ; éteinte : plus rien à l'écran", 14, T3)

    # ---- B : double-clic seul
    xb = xa + PW + 40
    cv.text((xb, PY - 26), "B · le double-clic seul, un repère discret", 20, TX, weight="Medium")
    water(xb, PY, PW, PH, 7)
    tw = 260
    tx0, ty0 = xb + (PW - tw) // 2, PY + 30
    strip(tx0, ty0, tw, 40, 73)
    cv.d.ellipse((tx0 + 14, ty0 + 15, tx0 + 24, ty0 + 25), fill=rgb(CL))
    cv.text((tx0 + 34, ty0 + 26), "PÊCHE · 142 · appât 6:12", 13, TX)
    cv.text((xb + PW // 2, PY + PH - 60), "double-clic droit n'importe où : lancer", 15, T2, anchor="ms")
    cv.text((xb + 16, PY + PH - 16), "le plus léger : rien d'autre à l'écran", 14, T3)

    # ---- C : panneau avec les prises
    xc = xb + PW + 40
    cw = W2 - 80 - xc
    cv.text((xc, PY - 26), "C · un panneau avec les prises", 20, TX, weight="Medium")
    water(xc, PY, cw, PH, 13)
    pw, ph = 380, 360
    px, py = xc + cw - pw - 20, PY + 30
    strip(px, py, pw, ph, 75)
    cv.label((px + 20, py + 34), "Hydre · pêche", color=CL)
    icon(px + 20, py + 52, 52, (120, 150, 110), "rod")
    cv.text((px + 86, py + 70), "Pêche  142 / 225", 16, TX, weight="Medium")
    bar(px + 86, py + 80, 160, 142, 225, CL)
    icon(px + pw - 62, py + 54, 36, (200, 170, 90), "lure")
    cv.text((px + pw - 44, py + 106), "6:12", 13, GOLD, anchor="ms")
    cv.text((px + 20, py + 140), "CETTE SÉANCE · 23 PRISES · 18 MIN", 11, T2)
    cv.d.line((px + 20, py + 148, px + pw - 20, py + 148), fill=(70, 62, 50))
    yy = py + 176
    for name, n, col, q in (("Poisson-chat visqueux", 12, (150, 140, 110), "Q1"),
                            ("Saumon d'argent", 7, (170, 180, 190), "Q1"),
                            ("Huître solide", 3, (160, 150, 140), "Q1"),
                            ("Coffre en fer cabossé", 1, (140, 110, 70), "Q2")):
        icon(px + 20, yy - 20, 26, col, "fish")
        cv.text((px + 56, yy - 2), name, 15, q)
        cv.text((px + pw - 20, yy - 2), "x %d" % n, 14, T3, anchor="rs")
        yy += 32
    cv.text((px + 20, yy + 14), "zone : Côte des Murmures · eau de niveau 150", 13, T3)

    # ---- réglages communs
    sx0, sy0, sx1 = 80, 640, 1180
    sy1 = H2 - 60
    cv.d.rectangle((sx0, sy0, sx1, sy1), fill=rgb("bg"))
    cv.label((sx0 + 24, sy0 + 34), "Réglages · mode pêche")
    cv.hline(sx0 + 24, sx1 - 24, sy0 + 48)
    yy = sy0 + 86
    for lab, on in (("Lancer d'un double-clic droit", True),
                    ("Son du bouchon plus fort, musique et ambiance baissées", True),
                    ("Butin automatique pendant la pêche", True),
                    ("Mettre la canne et l'appât en allumant", True),
                    ("Remettre l'équipement d'avant en éteignant", True),
                    ("Rappeler l'appât 30 s avant la fin", True),
                    ("Éteindre seul après 5 min sans lancer", False)):
        cv.d.rectangle((sx0 + 24, yy - 14, sx0 + 38, yy), fill=GOLD if on else None, outline=GOLD)
        cv.text((sx0 + 50, yy), lab, 16, TX)
        yy += 34
    yy += 10
    cv.text((sx0 + 24, yy), "Volume des effets pendant la pêche", 15, T2)
    cv.d.line((sx0 + 330, yy - 5, sx0 + 630, yy - 5), fill=rgb("label"), width=2)
    cv.d.line((sx0 + 330, yy - 5, sx0 + 600, yy - 5), fill=rgb(CL), width=2)
    cv.d.ellipse((sx0 + 593, yy - 12, sx0 + 607, yy + 2), fill=(240, 240, 240))
    cv.text((sx0 + 660, yy), "100 %", 15, TX)
    cv.text((sx0 + 24, sy1 - 24), "Allumer : touche au choix (Raccourcis du jeu), clic sur l'icône du micro-menu, ou "
            "/hydre peche", 14, T3)

    # règles
    rx = 1240
    cv.text((rx, sy0 + 20), "Ce que le jeu permet", 20, TX, weight="Medium")
    lines = [
        "Lancer : un bouton protégé (sort Pêche) ; le double-clic",
        "l'appelle le temps de la pêche, jamais en combat.",
        "Le jeu ne laisse pas un addon ferrer seul :",
        "le clic sur le bouchon reste au joueur.",
        "",
        "Son et butin : réglages du jeu notés et rendus",
        "en éteignant le mode (ou en coupant le module).",
        "",
        "Canne et appât : hors combat seulement ;",
        "l'équipement d'avant est remis en sortant.",
        "",
        "En combat : le mode se met en veille.",
    ]
    yy = sy0 + 60
    for t in lines:
        if t:
            cv.text((rx, yy), t, 16, TX)
        yy += 28
    return cv.img


def mockup_disenchant_value():
    """Vendre ou désenchanter (idée 11 de la ROADMAP, maquette du 17/12/2026) : panneau Désenchanter avec les prix
    d'Auctionator (relevé /hydre deprix : valeur désenchantée donnée par Auctionator, prix de tous les matériaux).
    A : une pièce sur les objets qu'il vaut mieux vendre ; B : deux groupes, avec la valeur sous chaque objet ;
    C : une ligne pour l'objet choisi. Infobulle commune : les trois valeurs, la meilleure en or. Objets inventés."""
    from make_textures import grunge_mask
    W2, H2 = 1900, 1330
    TX, T2, T3, CL, GOLD = "#e4dccd", "#a89c88", "#8a7f6e", "MAGE", C["gold"]
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), (58, 50, 44))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.text((80, 64), "Désenchanter · vendre ou désenchanter ?", 24, TX, weight="Medium")
    cv.text((80, 98), "prix d'Auctionator ; objets inventés", 17, T2)
    S, G, PW = 62, 18, 520
    MASK, SHADOW = grunge_mask(256, 7), grunge_mask(256, 11)
    # couleur de l'icône, qualité, mieux : « de » désenchanter, « hv » hôtel des ventes ; valeur
    ITEMS = [((92, 74, 112), "Q2", "de", "14 pa"), ((70, 92, 110), "Q2", "de", "9 pa"), ((112, 84, 54), "Q2", "de", "9 pa"),
             ((62, 98, 78), "Q2", "de", "6 pa"), ((104, 62, 58), "Q2", "de", "4 pa"), ((58, 78, 122), "Q3", "hv", "2 po 40"),
             ((120, 100, 60), "Q2", "hv", "38 pa"), ((88, 88, 94), "Q2", "hv", "21 pa")]

    def bg(x, y, w, h, seed):
        pp = parchment(w, h, seed)
        cv.img.paste(pp, (x, y), pp)

    def icon(x, y, it, chosen=False, coin=False):
        e = 6
        sh = SHADOW.resize((S + 2 * e, S + 2 * e), Image.LANCZOS)
        cv.img.paste(Image.new("RGB", sh.size, (0, 0, 0)), (x - e, y - e), sh.point(lambda v: v * 0.85))
        im = Image.new("RGB", (S, S), it[0])
        d = ImageDraw.Draw(im)
        light = tuple(min(255, int(c * 1.7)) for c in it[0])
        d.polygon([(S * .5, S * .16), (S * .8, S * .4), (S * .66, S * .84), (S * .34, S * .84), (S * .2, S * .4)], fill=light)
        cv.img.paste(im, (x, y), MASK.resize((S, S), Image.LANCZOS))
        cv.d.line((x + 6, y + S + 6, x + S - 6, y + S + 6), fill=rgb(it[1]), width=3)
        if chosen:  # coins dorés (0.7.151)
            a, b, n = -8, S + 12, 13
            for cx, cy, sx, sy in ((a, a, 1, 1), (b - 4, a, -1, 1), (a, b, 1, -1), (b - 4, b, -1, -1)):
                cv.d.line((x + cx, y + cy, x + cx + sx * n, y + cy), fill=rgb(GOLD), width=3)
                cv.d.line((x + cx, y + cy, x + cx, y + cy + sy * n), fill=rgb(GOLD), width=3)
        if coin:
            cv.d.ellipse((x + S - 19, y + S - 19, x + S + 7, y + S + 7), fill=(12, 11, 9))
            cv.coin(x + S - 6, y + S - 6, 10, "gold")

    def head(x, y, title, right=None, size=18):
        cv.dot(x + 6, y - 6, 4, CL)
        cv.text((x + 20, y), title.upper(), size, TX, weight="Medium")
        x0 = int(x + 34 + cv.width(title.upper(), size, "Medium"))
        x1 = x + PW - 48
        if right:
            cv.text((x1, y), right, 17, T2, anchor="rs")
            x1 -= int(cv.width(right, 17)) + 14
        cv.d.line((x0, y - 6, x1, y - 6), fill=rgb(CL), width=1)

    def button(x, y, w, label, color=CL):
        cv.d.rectangle((x, y, x + w, y + 46), fill=(16, 14, 12), outline=rgb(color), width=1)
        cv.text((x + w / 2, y + 30), label, 20, TX, weight="Medium", anchor="ms")

    def foot(x, y):
        cv.text((x, y), "Proposer aussi les bleus et violets", 17, T2)
        cx = x + PW - 70
        cv.d.rectangle((cx, y - 18, cx + 22, y + 4), fill=(214, 170, 80))
        cv.d.line((cx + 5, y - 7, cx + 10, y - 2, cx + 18, y - 13), fill=(20, 18, 14), width=3)

    def grid(x, y, items, chosen=None, coin=False, values=False):
        for k, it in enumerate(items):
            ix, iy = x + 34 + (k % 5) * (S + G), y + (k // 5) * (S + G + 8)
            icon(ix, iy, it, chosen == k, coin and it[2] == "hv")
            if values:
                cv.text((ix + S / 2, iy + S + 30), it[3], 16, GOLD if it[2] == "hv" else T2, anchor="ms")

    X = [80, 690, 1300]
    Y = 190
    for x, t in zip(X, ("A · une pièce sur ceux à vendre", "B · deux groupes, avec la valeur", "C · une ligne pour l'objet choisi")):
        cv.text((x, Y - 26), t, 20, TX, weight="Medium")

    # A
    x = X[0]
    bg(x, Y, PW, 440, 21)
    head(x + 24, Y + 48, "Désenchanter · 8", "Ench. 176")
    grid(x + 24, Y + 86, ITEMS, 0, coin=True)
    button(x + 24, Y + 262, PW - 48, "Désenchanter")
    cv.text((x + 24, Y + 344), "3 à vendre plutôt", 17, T2)
    cv.text((x + PW - 24, Y + 344), "Les envoyer à l'HV", 17, GOLD, anchor="rs")
    foot(x + 24, Y + 400)

    # B
    x = X[1]
    bg(x, Y, PW, 590, 22)
    head(x + 24, Y + 48, "Désenchanter · 5", "Ench. 176")
    grid(x + 24, Y + 86, ITEMS[:5], 0, values=True)
    button(x + 24, Y + 202, PW - 48, "Désenchanter")
    head(x + 24, Y + 300, "Plutôt vendre · 3", "env. 2 po 99")
    grid(x + 24, Y + 336, ITEMS[5:], values=True)
    cv.text((x + PW - 24, Y + 486), "Les envoyer à l'HV", 17, GOLD, anchor="rs")
    foot(x + 24, Y + 548)

    # C
    x = X[2]
    bg(x, Y, PW, 440, 23)
    head(x + 24, Y + 48, "Désenchanter · 8", "Ench. 176")
    grid(x + 24, Y + 86, ITEMS, 6)
    cv.text((x + 24, Y + 278), "Plutôt vendre : 38 pa", 18, GOLD)
    cv.text((x + PW - 24, Y + 278), "désenchanté 11 pa", 17, T2, anchor="rs")
    button(x + 24, Y + 300, PW - 48, "Désenchanter")
    foot(x + 24, Y + 400)

    # infobulles
    def tip(x, y, name, q, sub, rows, note, seed):
        w, h = 560, 356
        bg(x, y, w, h, seed)
        cv.text((x + 26, y + 46), name, 21, q, weight="Medium")
        cv.text((x + 26, y + 74), sub, 16, T3)
        cv.label((x + 26, y + 114), "Ce qu'il rapporte", 13, T2)
        yy = y + 150
        for lab, val, best in rows:
            cv.text((x + 26, yy), lab, 18, GOLD if best else T2)
            cv.text((x + w - 26, yy), val, 18, GOLD if best else (TX if val[0].isdigit() else T3), anchor="rs")
            yy += 34
        cv.d.line((x + 26, yy - 10, x + w - 26, yy - 10), fill=(70, 62, 50), width=1)
        for i, t in enumerate(note):
            cv.text((x + 26, yy + 18 + i * 28), t, 16, T2 if i == 0 else T3)

    ty = 890
    cv.text((80, ty - 26), "Au survol d'un objet (A, B et C) : la meilleure solution en or", 20, TX, weight="Medium")
    tip(80, ty, "Anneau de cuivre ciselé", "Q2", "niv. 24 · requis 25",
        (("Hôtel des ventes (- 5 %)", "38 pa", True), ("Désenchanté", "11 pa", False), ("Marchand", "4 pa", False)),
        ("donnerait env. Poussière étrange x 4-6", "prix d'Auctionator du jour"), 31)
    tip(690, ty, "Bottes de laine grise", "Q2", "niv. 19 · requis 1 · lié",
        (("Hôtel des ventes", "lié : impossible", False), ("Désenchanté", "4 pa", True), ("Marchand", "3 pa", False)),
        ("donnerait env. Poussière étrange x 2-3", "prix d'Auctionator du jour"), 32)
    for i, t in enumerate(("Égalité ou presque (moins de 10 % d'écart) :", "on désenchante, c'est plus simple.", "",
                           "Pas de prix connu pour l'objet :", "rien n'est conseillé, il reste à désenchanter.", "",
                           "Sans Auctionator :", "le panneau reste comme aujourd'hui.")):
        cv.text((1310, ty + 50 + i * 32), t, 18, TX if t.endswith(":") else T2)
    return cv.img


def mockup_ah_list():
    """Métiers, liste d'achat pour l'hôtel des ventes (demande du joueur, 17/12/2026), par Auctionator (essai
    /hydre auctionator réussi : prix lus, liste d'achat créée avec les quantités). Onglet Composants : « À trouver »
    montre le prix d'Auctionator de chaque objet et le total ; l'icône (marteau d'enchères) crée ou remplace dans
    Auctionator la liste « Hydre · métier · perso » (recherches exactes, quantités qui manquent). L'achat se fait dans
    Auctionator (onglet Achats). Sans Auctionator : pas de prix, pas d'icône. Persos inventés."""
    W2, H2 = 1960, 920
    TX, T2, T3 = "#e4dccd", "#a89c88", "#8a7f6e"
    ACC = C["SHAMAN"] if "SHAMAN" in C else "#9cc8f5"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), (60, 52, 46))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    for k in range(40):
        cv.d.line(((k * 97) % W2, (k * 53) % H2, (k * 97) % W2 + 60, (k * 53) % H2 + 30), fill=(70, 61, 54), width=6)
    cv.text((60, 56), "Métiers · liste d'achat pour l'hôtel des ventes", 22, "#d9c7a8", weight="Medium")

    def gavel(x, y, s, col):
        """Marteau d'enchères : tête en travers, manche en biais, petit socle."""
        big = Image.new("L", (s * 4, s * 4), 0)
        d = ImageDraw.Draw(big)
        k = 4
        import math
        cx, cy, ang = s * 0.42 * k, s * 0.40 * k, math.radians(-45)

        def rect(px, py, w, h, a):
            pts = []
            for dx, dy in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)):
                pts.append((px + dx * math.cos(a) - dy * math.sin(a), py + dx * math.sin(a) + dy * math.cos(a)))
            d.polygon(pts, fill=255)
        rect(cx, cy, s * 0.62 * k, s * 0.30 * k, ang)  # tête
        hx, hy = cx + s * 0.30 * k, cy + s * 0.30 * k
        rect(hx, hy, s * 0.13 * k, s * 0.62 * k, ang)  # manche
        d.rounded_rectangle((s * 0.50 * k, s * 0.80 * k, s * 0.96 * k, s * 0.94 * k), radius=s * 0.05 * k, fill=255)
        m = big.resize((s, s), Image.LANCZOS)
        cv.img.paste(Image.new("RGB", (s, s), rgb(col) if isinstance(col, str) and not col.startswith("#") else col),
                     (x, y), m)

    def item_icon(x, y, n, base):
        im = Image.new("RGB", (n, n), base)
        dd = ImageDraw.Draw(im)
        dd.ellipse((n * 0.2, n * 0.2, n * 0.8, n * 0.8), fill=tuple(min(255, v + 50) for v in base))
        cv.img.paste(im, (x, y))
        cv.d.rectangle((x, y, x + n, y + n), outline=(20, 18, 15), width=1)

    def panel_bg(x0, y0, x1, y1, seed):
        pad = 14
        pp = parchment(x1 - x0 + 2 * pad, y1 - y0 + 2 * pad, seed)
        cv.img.paste(pp, (x0 - pad, y0 - pad), pp)

    def head(x0, y0, x1, title):
        cv.logo(x0 + 18, y0 + 16, 26, )
        cv.dot(x0 + 58, y0 + 30, 4, ACC)
        w = cv.label((x0 + 70, y0 + 36), title, 15, ACC)
        cv.d.line((x0 + 70 + w + 24, y0 + 30, x1 - 52, y0 + 30), fill=ACC, width=1)
        cv.text((x1 - 22, y0 + 38), "x", 18, ACC, anchor="rs")

    # --- 1 : panneau « monter le métier », onglet Composants --------------------------------------------------------
    X0, Y0, X1, Y1 = 60, 110, 560, 800
    panel_bg(X0, Y0, X1, Y1, 21)
    head(X0, Y0, X1, "Hydre · monter le métier")
    cv.text((X0 + 22, Y0 + 86), "Orage Grondant", 20, ACC)
    cv.text((X1 - 22, Y0 + 86), "104 / 150", 20, TX, anchor="rs")
    cv.d.rectangle((X0 + 22, Y0 + 100, X1 - 22, Y0 + 102), fill=(60, 54, 44))
    cv.d.rectangle((X0 + 22, Y0 + 100, X0 + 22 + int((X1 - X0 - 44) * 0.69), Y0 + 102), fill=ACC)
    cv.text((X0 + 22, Y0 + 134), "Prochain but : 125, palier Expert chez le maître", 16, T2)
    for k, (t, on) in enumerate((("Étapes", False), ("Fabrication", False), ("Composants", True))):
        x = X0 + 22 + k * 130
        cv.text((x, Y0 + 178), t, 19, "white" if on else T2)
        if on:
            cv.d.line((x, Y0 + 188, x + cv.width(t, 19), Y0 + 188), fill=TX, width=1)
    cv.d.line((X0 + 22, Y0 + 198, X1 - 22, Y0 + 198), fill=(70, 62, 50))
    y = Y0 + 240
    w = cv.label((X0 + 22, y), "À acheter", 13, T2)
    cv.icon("Cart32", int(X0 + 22 + w + 10), y - 15, 18, ACC)
    money_text(cv, X1 - 22, y + 2, [("1", "silver"), ("40", "copper")], size=17)
    cv.d.line((X0 + 22, y + 10, X1 - 22, y + 10), fill=(70, 62, 50))
    y += 40
    for name, n in (("Épices douces", "×52"), ("Sel raffiné", "×20")):
        item_icon(X0 + 22, y - 16, 22, (120, 96, 60))
        cv.text((X0 + 52, y), name, 18, "gain")
        cv.text((X1 - 22, y), n, 18, TX, anchor="rs")
        y += 32
    y += 16
    w = cv.label((X0 + 22, y), "Déjà sur le compte", 13, T2)
    cv.icon("Fetch32", int(X0 + 22 + w + 10), y - 15, 18, ACC)
    cv.d.line((X0 + 22, y + 10, X1 - 22, y + 10), fill=(70, 62, 50))
    y += 40
    item_icon(X0 + 22, y - 16, 22, (130, 70, 60))
    cv.text((X0 + 52, y), "Viande de loup", 18, TX)
    cv.text((X1 - 22, y), "×6", 18, TX, anchor="rs")
    cv.text((X0 + 52, y + 24), "Basile Givre · banque", 14, T3)
    y += 64
    w = cv.label((X0 + 22, y), "À trouver", 13, T2)
    gx = int(X0 + 22 + w + 10)
    cv.d.rounded_rectangle((gx - 5, y - 20, gx + 25, y + 6), radius=4, fill=(52, 46, 38))
    gavel(gx, y - 17, 20, "white")
    cv.d.line((X0 + 22, y + 10, X1 - 22, y + 10), fill=(70, 62, 50))
    y += 40
    money_text(cv, X1 - 22, y - 38, [("6", "silver"), ("12", "copper")], size=17)
    for name, n, col, pr in (("Recette : Sagerelle fumée", "×1", (70, 100, 120), [("1", "silver"), ("50", "copper")]),
                             ("Sagerelle crue", "×22", (90, 120, 110), [("2", "silver"), ("64", "copper")]),
                             ("Viande de loup", "×8", (130, 70, 60), [("60", "copper")]),
                             ("Chair de raptor", "×30", (140, 90, 70), [("1", "silver"), ("38", "copper")]),
                             ("Œuf de busard", "×12", (160, 150, 120), None)):
        item_icon(X0 + 22, y - 16, 22, col)
        cv.text((X0 + 52, y), name, 18, T3)
        cv.text((X1 - 132, y), n, 18, T3, anchor="rs")
        if pr:
            money_text(cv, X1 - 22, y, pr, size=16, color=T2)
        else:
            cv.text((X1 - 22, y), "pas de prix", 15, T3, anchor="rs")
        y += 32
    # infobulle de l'icône
    tx0, ty0 = X1 + 24, Y0 + 430
    tb = (24, 21, 17)
    cv.d.rectangle((tx0, ty0, tx0 + 380, ty0 + 92), fill=tb, outline=(105, 107, 114))
    cv.text((tx0 + 16, ty0 + 32), "Liste d'achat dans Auctionator", 17, "white")
    cv.text((tx0 + 16, ty0 + 60), "« Hydre · Cuisine · Orage » : ce qui manque", 14, T2)
    cv.text((tx0 + 16, ty0 + 80), "prix : dernier relevé d'Auctionator", 14, T2)

    # --- 2 : Auctionator, onglet Achats (fenêtre de l'addon, jamais modifiée) ----------------------------------------
    AX0, AY0, AX1, AY1 = 1010, 110, 1900, 800
    cv.d.rectangle((AX0, AY0, AX1, AY1), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text(((AX0 + AX1) // 2, AY0 + 50), "Auctionator · Achats", 24, "#c8b48a", anchor="ms")
    cv.text(((AX0 + AX1) // 2, AY0 + 82), "(fenêtre d'Auctionator, rien n'y est changé)", 18, "#8a7a5a", anchor="ms")
    cv.d.rectangle((AX0 + 30, AY0 + 120, AX0 + 340, AY1 - 30), outline=(80, 66, 46), width=1)
    for k2, (ln, on) in enumerate((("Hydre · Cuisine · Orage", True), ("Hydre · Forge · Aube", False),
                                   ("Mes potions", False))):
        yy = AY0 + 160 + k2 * 44
        if on:
            cv.d.rectangle((AX0 + 34, yy - 26, AX0 + 336, yy + 14), fill=(70, 58, 42))
        cv.text((AX0 + 50, yy), ln, 17, "#e8d6a8" if on else "#c8b48a")
    for k2, (nm, q) in enumerate((("Recette : Sagerelle fumée", "1"), ("Sagerelle crue", "22"), ("Viande de loup", "8"),
                                  ("Chair de raptor", "30"), ("Œuf de busard", "12"))):
        yy = AY0 + 160 + k2 * 44
        cv.d.rectangle((AX0 + 360, yy - 26, AX1 - 30, yy + 14), outline=(80, 66, 46), width=1)
        cv.text((AX0 + 376, yy), nm, 17, "#c8b48a")
        cv.text((AX1 - 50, yy), "× " + q, 17, "#c8b48a", anchor="rs")
    cv.text(((AX0 + 360 + AX1) // 2, AY0 + 420), "Rechercher, acheter : boutons d'Auctionator", 16, "#8a7a5a", anchor="ms")
    return cv.img


def _hydra_neck(cv, p0, p3, w0=4, w1=8, head=62, flare=22, flare_len=130):
    """Cou d'hydre qui ne fait qu'un avec la tuile du logo : il part à l'horizontale du bord de la tuile (p0), avec
    deux congés en creux qui se fondent dans le liseré, se resserre jusqu'à l'épaisseur des autres cous, puis
    s'épaissit doucement jusqu'à la tête (forme des têtes du logo) qui arrive sur p3. Contour en polygone dessiné
    4 fois plus grand puis réduit, pour des bords lisses."""
    import math as _m
    S = 4
    W_, H_ = cv.img.size
    mask = Image.new("L", (W_ * S, H_ * S), 0)
    md = ImageDraw.Draw(mask)
    x0, y0 = p0
    x3, y3 = p3
    reach = _m.dist(p0, p3) * 0.5
    ax, ay = x0 + reach, y0
    bx, by = x3, y3 - (y3 - y0) * 0.45
    n = 200
    pts = []
    for k in range(n + 1):
        u = k / n
        v = 1 - u
        pts.append((v ** 3 * x0 + 3 * v * v * u * ax + 3 * v * u * u * bx + u ** 3 * x3,
                    v ** 3 * y0 + 3 * v * v * u * ay + 3 * v * u * u * by + u ** 3 * y3))
    seg = [_m.dist(pts[i], pts[i + 1]) for i in range(n)]
    total = sum(seg)
    stop, acc = n, 0
    dist = [0.0]
    for d in seg:
        dist.append(dist[-1] + d)
    for i in range(n + 1):
        if dist[i] >= total - head * 0.7:
            stop = i
            break
    left, right = [], []
    for i in range(stop + 1):
        a, b = pts[max(0, i - 1)], pts[min(n, i + 1)]
        tx, ty = b[0] - a[0], b[1] - a[1]
        ln = _m.hypot(tx, ty) or 1
        nx, ny = -ty / ln, tx / ln
        d = dist[i]
        # congé : très large contre la tuile, se resserre en creux sur flare_len
        k = max(0.0, 1 - d / flare_len)
        r = (w0 + (w1 - w0) * (i / stop)) / 2 + flare * k ** 2.6
        x, y = pts[i]
        left.append(((x + nx * r) * S, (y + ny * r) * S))
        right.append(((x - nx * r) * S, (y - ny * r) * S))
    # le départ rentre un peu sous la tuile (caché par elle) : aucune fente entre le cou et le liseré
    x, y = pts[0]
    r0 = w0 / 2 + flare
    md.polygon([((x - 3) * S, (y - r0) * S)] + left + right[::-1] + [((x - 3) * S, (y + r0) * S)], fill=255)
    # tête
    hx, hy = pts[stop]
    tx, ty = pts[stop][0] - pts[stop - 3][0], pts[stop][1] - pts[stop - 3][1]
    ln = _m.hypot(tx, ty) or 1
    tx, ty = tx / ln, ty / ln
    nx, ny = -ty, tx
    hd = head
    L, half = hd * 0.62, hd * 0.30

    def P(a, b):
        return ((hx + tx * a + nx * b) * S, (hy + ty * a + ny * b) * S)
    cx_, cy_ = P(hd * 0.12, 0)
    rr = half * 0.95 * S
    md.ellipse((cx_ - rr, cy_ - rr, cx_ + rr, cy_ + rr), fill=255)
    md.polygon([P(hd * 0.10, half), P(L, 0), P(hd * 0.10, -half)], fill=255)
    small = mask.resize((W_, H_), Image.LANCZOS)
    cv.img.paste(Image.new("RGB", (W_, H_), rgb("accent")), (0, 0), small)
    cv.d = ImageDraw.Draw(cv.img)
    for side in (1, -1):
        ex, ey = P(hd * 0.22, side * half * 0.45)
        cv.dot(int(ex / S), int(ey / S), 3, "outer")


# --------------------------------------------------------------------------- noyau : mode édition
def mockup_edit_mode():
    """Mode édition du noyau (demande du joueur, 03/12/2026), avant la barre d'XP : tous les éléments déplaçables
    d'Hydre (fenêtres libres, barre d'XP, plus tard le micro-menu...) se placent au même endroit. On l'ouvre par
    l'icône à quatre flèches du coin de la fenêtre ou /hydre edit ; la fenêtre d'Hydre se cache. Chaque élément montre un cadre turquoise
    à son nom, même s'il est caché d'habitude (il est montré à sa taille). Glisser pour déplacer ; magnétisme sur la
    grille, le centre de l'écran et les autres éléments. Clic : petit panneau (position, remettre à sa place, lien vers
    ses réglages ; ses réglages restent dans leur écran). Échap ou « Terminer » : sortie ; un combat le ferme aussi.
    Une fenêtre ancrée sur une autre n'y est jamais proposée (demande du joueur, 03/12/2026) : panneaux collés aux
    fenêtres du jeu (maître, banque, courrier, HV), Désenchanter et sa ligne près des sacs ; ils suivent leur fenêtre.
    Grille : taille de 2 en 2. Clic sur un élément : position et taille (ou glisser un coin). Persos inventés."""
    W2, H2 = 2240, 1260
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), (52, 60, 48))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    # décor du jeu, assombri par le mode édition
    cv.d.rectangle((0, 0, W2, 560), fill=(74, 86, 98))
    cv.d.ellipse((-260, 420, 1100, 1200), fill=(60, 70, 52))
    cv.d.ellipse((900, 480, 2600, 1300), fill=(66, 74, 54))
    shade = Image.new("RGB", (W2, H2), (0, 0, 0))
    cv.img = Image.blend(cv.img, shade, 0.45)
    cv.d = ImageDraw.Draw(cv.img)
    # grille fine et axes du centre
    for x in range(0, W2, 64):
        cv.d.line((x, 0, x, H2), fill=(44, 48, 46), width=1)
    for y in range(0, H2, 64):
        cv.d.line((0, y, W2, y), fill=(44, 48, 46), width=1)
    cv.d.line((W2 // 2, 0, W2 // 2, H2), fill=rgb("label"), width=1)
    cv.d.line((0, H2 // 2, W2, H2 // 2), fill=rgb("label"), width=1)
    # barres d'action du jeu (inchangées, pas dans le mode édition)
    bx0, bx1 = 640, 1600
    cv.d.rectangle((bx0 - 10, 1150, bx1 + 10, 1240), fill=(30, 26, 22), outline=(80, 66, 46), width=3)
    for i in range(12):
        x = bx0 + 6 + i * 80
        cv.d.rectangle((x, 1162, x + 68, 1230), fill=(22, 20, 18), outline=(70, 60, 42), width=2)

    def element(box, name, sel=False, ghost=False, inner=None):
        x0, y0, x1, y1 = box
        cv.rrect(box, 8, "bg", alpha=150 if ghost else 225)
        if inner:
            inner()
        cv.rrect(box, 8, "accent" if not ghost else "text2", width=3 if sel else 2, alpha=255 if sel else 170)
        if sel:
            for cx, cy in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
                cv.dot(cx, cy, 7, "white")
        cv.label((x0 + 18, y0 + 30), name, 16, "accent" if not ghost else "text2")

    # barre d'XP (sélectionnée)
    def xpinner():
        _xp_bar(cv, 520, 1720, 1112, 12, size=17)
    element((480, 1020, 1760, 1138), "Barre d'XP", sel=True, inner=xpinner)
    # repères de magnétisme : centrée sur l'écran
    cv.d.line((W2 // 2, 994, W2 // 2, 1016), fill=rgb("accent"), width=2)

    # fenêtre du trajet de rangement (cachée d'habitude : montrée à sa taille, en pâle)
    element((1700, 220, 2140, 760), "Trajet du rangement", ghost=True)
    cv.text((1920, 500), "montrée seulement", 18, "text3", anchor="ms")
    cv.text((1920, 528), "pendant un rangement", 18, "text3", anchor="ms")
    # réunir les composants
    element((100, 220, 540, 640), "Réunir les composants", ghost=True)

    # barre du mode édition « Hydre » (proposition C, validée le 03/12/2026) : le logo au centre, trois têtes au bout
    # de leur cou : Grille (clic : montrer ou cacher ; molette : taille de 2 en 2), Aimant (magnétisme), Remettre
    # (tout remettre) ; cou turquoise = activé, gris = coupé ; « Terminer » dessous ; se glisse par le logo
    import math as _m
    hx, hy = W2 // 2, 196
    heads = ((-150, "Grille · 16", _ico_grid, True), (-90, "Aimant", _ico_magnet, True),
             (-30, "Tout remettre", _ico_reset, False))
    for ang, lab, ico, on in heads:
        t = _m.radians(ang)
        bx, by = hx + 120 * _m.cos(t), hy + 120 * _m.sin(t)
        cv.d.line((hx + 40 * _m.cos(t), hy + 40 * _m.sin(t), bx - 30 * _m.cos(t), by - 30 * _m.sin(t)),
                  fill=rgb("accent" if on else "label"), width=4)
        cv.dot(int(bx), int(by), 30, "bg")
        cv.d.ellipse((bx - 30, by - 30, bx + 30, by + 30), outline=rgb("accent" if on else "label"), width=2)
        ico(cv, bx, by, 12, "accent" if on else "text2")
        cv.text((bx + (-44 if ang < -100 else 44), by + 6), lab, 16, "text2", anchor="rs" if ang < -100 else "ls")
    cv.rrect((hx - 42, hy - 42, hx + 42, hy + 42), 18, "bg")
    cv.rrect((hx - 42, hy - 42, hx + 42, hy + 42), 18, "accent", width=2)
    cv.logo(hx - 30, hy - 30, 60)
    cv.rrect((hx - 70, hy + 60, hx + 70, hy + 98), 19, "bg")
    cv.rrect((hx - 70, hy + 60, hx + 70, hy + 98), 19, "accent", width=2)
    cv.text((hx, hy + 86), "Terminer", 18, "accent", anchor="ms")

    # panneau de l'élément choisi, à côté de lui : position et taille (les coins se glissent aussi)
    PX0, PY0, PX1, PY1 = 1240, 520, 1640, 990
    # quatrième cou : du logo au panneau de l'élément choisi (il le suit quand on glisse l'un ou l'autre)
    # (demande du joueur, 03/12/2026) : il s'affine du logo vers le bout et finit par une tête d'hydre comme celles du
    # logo (pointe, oeil), tournée vers le panneau
    _hydra_neck(cv, (hx + 41, hy - 2), (PX0 + 80, PY0 - 4))
    # la tuile du logo par-dessus : le cou sort de dessous, comme ceux des têtes ; son contour est plein, turquoise
    # (il ne fait qu'un avec le cou : demande du joueur, 03/12/2026), le logo habituel au centre
    cv.rrect((hx - 42, hy - 42, hx + 42, hy + 42), 18, "accent")
    cv.logo(hx - 39, hy - 39, 78)
    cv.rrect((PX0, PY0, PX1, PY1), 10, "bg")
    cv.rrect((PX0, PY0, PX1, PY1), 10, "edge", width=2)
    cv.text((PX0 + 24, PY0 + 44), "Barre d'XP", 22, "text")
    cv.text((PX0 + 24, PY0 + 72), "module Leveling", 17, "text2")
    cv.hline(PX0 + 24, PX1 - 24, PY0 + 92)

    def boxes(y, pairs):
        for i, (lab, val) in enumerate(pairs):
            bx = PX0 + 24 + i * 180
            cv.text((bx, y + 30), lab, 19, "text2")
            cv.rrect((bx + 30, y, bx + 150, y + 44), 8, "tile")
            cv.rrect((bx + 30, y, bx + 150, y + 44), 8, "line2", width=2)
            cv.text((bx + 132, y + 30), val, 20, "text", anchor="rs")

    cv.label((PX0 + 24, PY0 + 128), "Position", 15)
    boxes(PY0 + 142, (("X", "0"), ("Y", "-470")))
    cv.text((PX0 + 24, PY0 + 214), "centrée en bas de l'écran", 17, "text3")
    cv.label((PX0 + 24, PY0 + 262), "Taille", 15)
    boxes(PY0 + 276, (("L", "1280"), ("H", "12")))
    cv.text((PX0 + 24, PY0 + 348), "ou glisser un coin du cadre", 17, "text3")
    cv.hline(PX0 + 24, PX1 - 24, PY0 + 368)
    cv.text((PX0 + 24, PY0 + 404), "Remettre à sa place", 20, "text2")
    cv.text((PX0 + 24, PY0 + 442), "Ses réglages (Leveling · Barre)", 20, "accent")
    return cv.img


def mockup_edit_test():
    """Mode test du mode édition d'Hydre (idée 15 de la ROADMAP, maquette du 17/12/2026), comme celui d'HydreUI
    (docs/maquette-ui-mode-test.png) : une quatrième tête « Mode test » sur la barre. Allumée, chaque élément d'Hydre
    se remplit d'un exemple, comme en vrai : bouton des buffs avec un buff qui manque et sa touche, messages du LFG,
    trajet du rangement, réunir les composants, repères du micro-menu, barre d'XP. Rien n'est lancé ni changé (un clic
    sur l'exemple ne fait rien) ; coupée, ou à la fin du mode édition, tout revient. Paladin et persos inventés."""
    from PIL import ImageChops, ImageFilter
    import math as _m
    old_accent = C["accent"]
    C["accent"] = C["PALADIN"]  # depuis 0.7.132 : l'accent est la couleur de classe du perso en jeu
    try:
        W2, H2 = 2240, 1260
        TX, T2, T3 = "#e4dccd", "#a89c88", "#8a7f6e"
        cv = Canvas()
        cv.img = Image.new("RGB", (W2, H2), (52, 60, 48))
        cv.d = ImageDraw.Draw(cv.img)
        cv.coins = True
        cv.d.rectangle((0, 0, W2, 560), fill=(74, 86, 98))
        cv.d.ellipse((-260, 420, 1100, 1200), fill=(60, 70, 52))
        cv.d.ellipse((900, 480, 2600, 1300), fill=(66, 74, 54))
        cv.img = Image.blend(cv.img, Image.new("RGB", (W2, H2), (0, 0, 0)), 0.45)
        cv.d = ImageDraw.Draw(cv.img)
        for x in range(0, W2, 64):
            cv.d.line((x, 0, x, H2), fill=(44, 48, 46), width=1)
        for y in range(0, H2, 64):
            cv.d.line((0, y, W2, y), fill=(44, 48, 46), width=1)
        cv.d.line((W2 // 2, 0, W2 // 2, H2), fill=rgb("label"), width=1)
        cv.d.line((0, H2 // 2, W2, H2 // 2), fill=rgb("label"), width=1)
        bx0, bx1 = 640, 1600
        cv.d.rectangle((bx0 - 10, 1150, bx1 + 10, 1240), fill=(30, 26, 22), outline=(80, 66, 46), width=3)
        for i in range(12):
            x = bx0 + 6 + i * 80
            cv.d.rectangle((x, 1162, x + 68, 1230), fill=(22, 20, 18), outline=(70, 60, 42), width=2)
        seed = [40]

        def plate(x0, y0, x1, y1, shadow=True):
            seed[0] += 1
            if shadow:
                sh = Image.new("L", (int(x1 - x0) + 24, int(y1 - y0) + 24), 0)
                ImageDraw.Draw(sh).rectangle((12, 14, sh.width - 12, sh.height - 8), fill=110)
                sh = sh.filter(ImageFilter.GaussianBlur(6))
                cv.img.paste(Image.new("RGB", sh.size, (0, 0, 0)), (int(x0) - 12, int(y0) - 12), sh)
            pp = parchment(int(x1 - x0) + 8, int(y1 - y0) + 8, seed=seed[0])
            cv.img.paste(pp, (int(x0) - 4, int(y0) - 4), pp)

        def icon(name, cx, cy, n, color):
            tex = Image.open(REPO / "Hydre" / "Media" / "Textures" / f"{name}.tga").convert("RGBA")
            tex = tex.resize((n, n), Image.LANCZOS)
            col = Image.new("RGB", (n, n), rgb(color))
            cv.img.paste(ImageChops.multiply(tex.convert("RGB"), col), (int(cx - n / 2), int(cy - n / 2)),
                         tex.getchannel("A"))

        def element(box, name, sel=False):
            x0, y0, x1, y1 = box
            cv.rrect(box, 8, "accent", width=3 if sel else 2, alpha=255 if sel else 170)
            if sel:
                for cx, cy in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
                    cv.dot(cx, cy, 7, "white")
            cv.label((x0 + 4, y0 - 10), name, 15, "accent")

        def tlogo(x, y, n):
            tex = Image.open(REPO / "Hydre" / "Media" / "Textures" / "LogoTint128.tga").convert("RGBA")
            tex = tex.resize((n, n), Image.LANCZOS)
            col = Image.new("RGB", (n, n), rgb("accent"))
            cv.img.paste(ImageChops.multiply(tex.convert("RGB"), col), (int(x), int(y)), tex.getchannel("A"))

        def head(x0, y0, x1, title, note=None):
            tlogo(x0 + 18, y0 + 14, 26)
            cv.label((x0 + 56, y0 + 34), title, 14, "accent")
            if note:
                cv.text((x1 - 18, y0 + 34), note, 15, "accent", anchor="rs")
            cv.d.line((x0 + 18, y0 + 52, x1 - 18, y0 + 52), fill=rgb("accent"), width=1)

        # ---- messages du LFG (montrés d'habitude seulement quand ton annonce est en ligne et qu'on t'a écrit)
        LX0, LY0, LX1, LY1 = 100, 660, 640, 1000
        plate(LX0, LY0, LX1, LY1)
        head(LX0, LY0, LX1, "Messages reçus · 2", "Mortemines · exemple")
        cv.text((LX0 + 18, LY0 + 84), "Ton groupe 3 / 5 · manque : tank, 1 dégâts", 16, T2)
        y = LY0 + 104
        for name, cls, sub, role, tag, tcol, msg in (
                ("Chêne Rude", "WARRIOR", "guerrier · niv. 19 · il y a 1 min", "tank", "comble le tank qui manque",
                 "gain", "salut, tank dispo pour mortemines ?"),
                ("Lys Ardent", None, "classe inconnue · il y a 3 min", "heal", "soins déjà là", T3,
                 "heal ici si besoin")):
            if cls:
                _cls_tile(cv, LX0 + 18, y + 30, cls, 32)
            else:
                _spell_tile(cv, LX0 + 18, y + 30, 32, "line2")
                cv.text((LX0 + 34, y + 37), "?", 17, "text3", anchor="ms")
            cv.text((LX0 + 62, y + 26), name, 18, cls or TX)
            cv.text((LX0 + 62, y + 48), sub, 14, T3)
            _role_icon(cv, LX0 + 70, y + 66, role, TX, r=7)
            cv.text((LX0 + 84, y + 72), tag, 15, tcol)
            cv.text((LX0 + 62, y + 96), "« " + msg + " »", 15, T2)
            cv.text((LX1 - 18, y + 30), "Inviter", 16, "accent", anchor="rs")
            cv.text((LX1 - 18, y + 54), "Répondre", 15, T2, anchor="rs")
            y += 112
            cv.d.line((LX0 + 18, y - 6, LX1 - 18, y - 6), fill=(70, 62, 50), width=1)
        element((LX0 - 12, LY0 - 12, LX1 + 12, LY1 + 12), "Messages du LFG")

        # ---- trajet du rangement (montré d'habitude seulement pendant un rangement)
        RX0, RY0, RX1, RY1 = 1680, 230, 2140, 640
        plate(RX0, RY0, RX1, RY1)
        head(RX0, RY0, RX1, "Ranger tout le compte", "2 / 5 faits")
        y = RY0 + 90
        for who, cls, rows in (
                ("Sauge Vivace", "HUNTER", (("Relever le courrier", True), ("Sortir de la banque : 14 objets", True),
                                             ("Envoyer à Basile Grain : 6 objets", False))),
                ("Basile Grain", "WARRIOR", (("Relever le courrier", False), ("Ranger en banque : 6 objets", False)))):
            _cls_tile(cv, RX0 + 18, y, cls, 26)
            cv.text((RX0 + 54, y + 7), who, 18, cls)
            if who == "Sauge Vivace":
                cv.text((RX1 - 18, y + 7), "EN JEU", 13, "accent", anchor="rs")
            y += 34
            for t, done in rows:
                cv.rrect((RX0 + 56, y - 13, RX0 + 72, y + 3), 3, "accent" if done else "bg")
                if not done:
                    cv.rrect((RX0 + 56, y - 13, RX0 + 72, y + 3), 3, "gold", width=2)
                cv.text((RX0 + 84, y + 2), t, 16, T3 if done else TX)
                y += 30
            y += 22
        element((RX0 - 12, RY0 - 12, RX1 + 12, RY1 + 12), "Trajet du rangement")

        # ---- réunir les composants (même fenêtre libre, autre exemple : à droite, sous le trajet)
        FX0, FY0, FX1, FY1 = 1680, 700, 2140, 940
        plate(FX0, FY0, FX1, FY1)
        head(FX0, FY0, FX1, "Réunir les composants")
        cv.text((FX0 + 18, FY0 + 86), "Travail du cuir de ", 17, TX)
        cv.text((FX0 + 18 + cv.width("Travail du cuir de ", 17), FY0 + 86), "Sauge Vivace", 17, "HUNTER")
        y = FY0 + 124
        for t, done in (("Thalia : envoyer 20 cuirs légers", True), ("Thalia : envoyer 8 fils grossiers", False),
                        ("Sauge : relever le courrier", False)):
            cv.rrect((FX0 + 22, y - 13, FX0 + 38, y + 3), 3, "accent" if done else "bg")
            if not done:
                cv.rrect((FX0 + 22, y - 13, FX0 + 38, y + 3), 3, "gold", width=2)
            cv.text((FX0 + 50, y + 2), t, 16, T3 if done else TX)
            y += 30
        element((FX0 - 12, FY0 - 12, FX1 + 12, FY1 + 12), "Réunir les composants")

        # ---- bouton des buffs (montré d'habitude seulement quand un buff manque) : exemple, choisi
        BN, BXc, BYc = 84, 860, 520
        plate(BXc - BN / 2 - 6, BYc - BN / 2 - 6, BXc + BN / 2 + 6, BYc + BN / 2 + 6)
        n = BN - 12
        im = Image.new("RGB", (n, n), (38, 40, 92))
        dd = ImageDraw.Draw(im)
        for i in range(12):
            k = i / 12
            dd.ellipse((n * (0.05 + k * 0.2), n * (0.05 + k * 0.2), n * (0.95 - k * 0.2), n * (0.95 - k * 0.2)),
                       fill=(int(150 + 90 * k), int(110 + 70 * k), int(60 + 40 * k)))
        dd.polygon([(n * 0.5, n * 0.14), (n * 0.8, n * 0.3), (n * 0.5, n * 0.86), (n * 0.2, n * 0.3)],
                   fill=(250, 236, 190))
        cv.img.paste(im, (int(BXc - n / 2), int(BYc - n / 2)))
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            cv.text((BXc + n / 2 - 4 + dx, BYc - n / 2 + 20 + dy), "S3", 18, "#000000", weight="Medium", anchor="rs")
        cv.text((BXc + n / 2 - 4, BYc - n / 2 + 20), "S3", 18, "#6fa8ff", weight="Medium", anchor="rs")
        cv.text((BXc, BYc + BN / 2 + 46), "Bénédiction de puissance", 16, TX, anchor="ms")
        cv.text((BXc, BYc + BN / 2 + 68), "sur Chêne Rude · exemple", 15, T2, anchor="ms")
        element((BXc - BN / 2 - 16, BYc - BN / 2 - 16, BXc + BN / 2 + 16, BYc + BN / 2 + 16), "Buffs", sel=True)

        # ---- micro-menu (toujours là) : repères d'exemple (courrier, talents, quêtes, amis)
        MY = 1040
        items = [("MicroChar32", None), ("MicroBook32", None), ("MicroTalents32", ("dot", "accent")),
                 ("MicroQuests32", ("6", "gold")), ("MicroMail32", ("dot", "accent")), ("MicroSocial32", ("3", "gain")),
                 ("MicroBags32", ("12", T2)), ("MicroMenu32", None)]
        mx0 = 1680
        mx1 = mx0 + len(items) * 52 + 110
        plate(mx0, MY - 25, mx1, MY + 25)
        for i, (nm, mark) in enumerate(items):
            icx = mx0 + 30 + i * 52
            icon(nm, icx, MY, 26, "accent")
            if mark:
                if mark[0] == "dot":
                    cv.dot(int(icx + 13), int(MY - 12), 4, mark[1])
                else:
                    cv.text((icx + 17, MY - 8), mark[0], 13, mark[1], weight="Medium", anchor="ms")
        cv.text((mx1 - 52, MY), "21:47", 20, TX, weight="Medium", anchor="mm")
        element((mx0 - 14, MY - 38, mx1 + 14, MY + 38), "Micro-menu")

        # ---- barre d'XP (cachée au niveau maximum : l'exemple la montre quand même)
        _xp_bar(cv, 520, 1560, 1104, 10, size=16)
        element((488, 1060, 1592, 1128), "Barre d'XP")

        # ---- barre du mode édition : quatre têtes, « Mode test » allumée
        hx, hy = W2 // 2, 196
        for ang, lab, ico, on in ((-162, "Grille · 16", _ico_grid, True), (-114, "Aimant", _ico_magnet, True),
                                  (-66, "Mode test", _ico_test, True), (-18, "Tout remettre", _ico_reset, False)):
            t_ = _m.radians(ang)
            bx, by = hx + 120 * _m.cos(t_), hy + 120 * _m.sin(t_)
            cv.d.line((hx + 40 * _m.cos(t_), hy + 40 * _m.sin(t_), bx - 30 * _m.cos(t_), by - 30 * _m.sin(t_)),
                      fill=rgb("accent" if on else "label"), width=4)
            cv.dot(int(bx), int(by), 30, "bg")
            cv.d.ellipse((bx - 30, by - 30, bx + 30, by + 30), outline=rgb("accent" if on else "label"), width=2)
            ico(cv, bx, by, 12, "accent" if on else "text2")
            cv.text((bx + (-44 if ang < -100 else 44), by + 6), lab, 16, "text2", anchor="rs" if ang < -100 else "ls")
        cv.rrect((hx - 70, hy + 60, hx + 70, hy + 98), 19, "bg")
        cv.rrect((hx - 70, hy + 60, hx + 70, hy + 98), 19, "accent", width=2)
        cv.text((hx, hy + 86), "Terminer", 18, "accent", anchor="ms")
        cv.text((hx + 70, hy + 136), "Mode test : chaque élément montre un exemple, rien n'est lancé ni changé ; "
                "à la fin du mode édition, tout revient", 17, "text2", anchor="ms")

        # ---- panneau de l'élément choisi (bouton des buffs)
        PX0, PY0, PX1, PY1 = 140, 250, 540, 620
        _hydra_neck(cv, (hx - 41, hy - 2), (PX1 - 80, PY0 - 4))
        cv.rrect((hx - 42, hy - 42, hx + 42, hy + 42), 18, "accent")
        cv.rrect((hx - 38, hy - 38, hx + 38, hy + 38), 15, "bg")
        tlogo(hx - 36, hy - 36, 72)
        plate(PX0, PY0, PX1, PY1)
        cv.text((PX0 + 24, PY0 + 44), "Buffs à la volée", 22, TX)
        cv.text((PX0 + 24, PY0 + 72), "module Buffs · le bouton", 17, T2)
        cv.d.line((PX0 + 24, PY0 + 92, PX1 - 24, PY0 + 92), fill=(70, 62, 50), width=1)

        def boxes(yy, pairs):
            for i, (lab, val) in enumerate(pairs):
                bxx = PX0 + 24 + i * 180
                cv.text((bxx, yy + 30), lab, 19, T2)
                cv.rrect((bxx + 30, yy, bxx + 150, yy + 44), 8, "#141210", alpha=140)
                cv.text((bxx + 132, yy + 30), val, 20, TX, anchor="rs")

        cv.label((PX0 + 24, PY0 + 128), "Position", 15, "accent")
        boxes(PY0 + 142, (("X", "-300"), ("Y", "-70")))
        cv.label((PX0 + 24, PY0 + 234), "Taille", 15, "accent")
        boxes(PY0 + 248, (("", "42"),))
        cv.d.line((PX0 + 24, PY0 + 312, PX1 - 24, PY0 + 312), fill=(70, 62, 50), width=1)
        cv.text((PX0 + 24, PY0 + 344), "Ses réglages (Buffs et auras · Affichage)", 17, "accent")
        return cv.img
    finally:
        C["accent"] = old_accent



# --------------------------------------------------------------------------- mode édition : 4 barres (propositions)
def _ico_grid(cv, cx, cy, r, color):
    c = rgb(color)
    for i in (-1, 0, 1):
        cv.d.line((cx - r, cy + i * r * 0.66, cx + r, cy + i * r * 0.66), fill=c, width=2)
        cv.d.line((cx + i * r * 0.66, cy - r, cx + i * r * 0.66, cy + r), fill=c, width=2)


def _ico_magnet(cv, cx, cy, r, color):
    c = rgb(color)
    cv.d.arc((cx - r, cy - r, cx + r, cy + r), 180, 360, fill=c, width=4)
    cv.d.line((cx - r + 2, cy, cx - r + 2, cy + r), fill=c, width=4)
    cv.d.line((cx + r - 2, cy, cx + r - 2, cy + r), fill=c, width=4)
    cv.d.line((cx - r - 2, cy + r * 0.55, cx - r + 6, cy + r * 0.55), fill=c, width=2)
    cv.d.line((cx + r - 6, cy + r * 0.55, cx + r + 2, cy + r * 0.55), fill=c, width=2)


def _ico_reset(cv, cx, cy, r, color):
    cv.icon("Reload32", int(cx - r), int(cy - r), int(2 * r), color)


def _ico_done(cv, cx, cy, r, color):
    cv.icon("Check32", int(cx - r), int(cy - r), int(2 * r), color)


def mockup_edit_bars():
    """Quatre propositions de barre pour le mode édition (demande du joueur, 03/12/2026) : A pilule d'icônes,
    B règle graduée en haut de l'écran, C les trois têtes de l'hydre, D rail latéral avec la liste des éléments."""
    W2, PH = 2240, 400
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, PH * 4 + 20), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True

    def scene(i, letter, title, sub):
        y0 = i * PH + (i * 5)
        cv.d.rectangle((0, y0, W2, y0 + PH - 6), fill=(31, 35, 33))
        for x in range(0, W2, 32):
            cv.d.line((x, y0, x, y0 + PH - 6), fill=(38, 42, 40), width=1)
        for y in range(y0, y0 + PH - 6, 32):
            cv.d.line((0, y, W2, y), fill=(38, 42, 40), width=1)
        cv.d.line((W2 // 2, y0, W2 // 2, y0 + PH - 6), fill=rgb("label"), width=1)
        cv.text((40, y0 + PH - 60), letter, 44, "accent", "Light")
        cv.text((96, y0 + PH - 62), title, 24, "text")
        cv.text((96, y0 + PH - 30), sub, 18, "text2")
        return y0

    # A : pilule d'icônes, la taille de la grille en petit compteur
    y0 = scene(0, "A", "Pilule", "icônes seules (infobulle sur chacune), compteur de grille « - 16 + », Terminer = coche turquoise")
    cx0, cx1, cy = 840, 1400, y0 + 90
    cv.rrect((cx0, cy - 34, cx1, cy + 34), 34, "bg")
    cv.rrect((cx0, cy - 34, cx1, cy + 34), 34, "edge", width=2)
    cv.logo(cx0 + 18, cy - 18, 36)
    _ico_grid(cv, cx0 + 112, cy, 13, "accent")
    cv.d.line((cx0 + 146, cy - 18, cx0 + 146, cy + 18), fill=rgb("line2"), width=2)
    cv.text((cx0 + 172, cy + 8), "-", 24, "text2")
    cv.text((cx0 + 225, cy + 9), "16", 22, "text", anchor="ms")
    cv.text((cx0 + 268, cy + 8), "+", 24, "text2")
    cv.d.line((cx0 + 298, cy - 18, cx0 + 298, cy + 18), fill=rgb("line2"), width=2)
    _ico_magnet(cv, cx0 + 336, cy, 13, "accent")
    _ico_reset(cv, cx0 + 400, cy, 13, "text2")
    cv.dot(cx1 - 52, cy, 26, "accent")
    _ico_done(cv, cx1 - 52, cy, 13, "bg")
    cv.text(((cx0 + cx1) / 2, cy + 64), "Magnétisme", 16, "text2", anchor="ms")
    cv.d.line((cx0 + 336, cy + 36, cx0 + 336, cy + 46), fill=rgb("label"), width=1)

    # B : règle graduée le long du haut de l'écran
    y0 = scene(1, "B", "Règle", "bande fine sur tout le haut de l'écran, graduée à la taille de la grille ; on glisse le repère pour la changer")
    ry = y0 + 22
    cv.d.rectangle((0, ry, W2, ry + 56), fill=rgb("bg"))
    cv.d.line((0, ry + 56, W2, ry + 56), fill=rgb("edge"), width=2)
    for k, x in enumerate(range(0, W2, 16)):
        big = (x - W2 // 2) % 128 == 0
        cv.d.line((x, ry + 56, x, ry + (34 if big else 46)), fill=rgb("text3" if not big else "text2"), width=1)
        if big and 420 < x < 1560:
            cv.text((x + 3, ry + 30), str(x - W2 // 2), 13, "text3")
    cv.d.polygon([(W2 // 2 + 16, ry + 56), (W2 // 2 + 8, ry + 66), (W2 // 2 + 24, ry + 66)], fill=rgb("accent"))
    cv.text((W2 // 2 + 30, ry + 80), "16", 18, "accent")
    cv.d.rectangle((0, ry, 400, ry + 40), fill=rgb("bg"))
    cv.d.rectangle((1580, ry, W2, ry + 40), fill=rgb("bg"))
    cv.logo(14, ry + 4, 30)
    cv.label((56, ry + 26), "Mode édition", 15)
    x = 1600
    for lab, on in (("Grille", True), ("Aimant", True)):
        cv.text((x, ry + 22), lab, 18, "text2" if on else "text3")
        cv.dot(int(x + cv.width(lab, 18) + 12), ry + 16, 4, "accent" if on else "label")
        x += cv.width(lab, 18) + 50
    cv.text((x + 10, ry + 22), "Tout remettre", 18, "text2")
    cv.text((W2 - 30, ry + 22), "Terminer", 18, "accent", anchor="rs")

    # C : les trois têtes de l'hydre
    y0 = scene(2, "C", "Hydre", "le logo au centre, trois têtes autour : Grille, Aimant, Remettre ; la molette sur la tête Grille change sa taille")
    hx, hy = W2 // 2, y0 + 190
    for ang, lab, ico, on in ((-150, "Grille 16", _ico_grid, True), (-90, "Aimant", _ico_magnet, True),
                              (-30, "Remettre", _ico_reset, False)):
        import math as _m
        t = _m.radians(ang)
        bx, by = hx + 128 * _m.cos(t), hy + 128 * _m.sin(t)
        cv.d.line((hx + 40 * _m.cos(t), hy + 40 * _m.sin(t), bx - 30 * _m.cos(t), by - 30 * _m.sin(t)),
                  fill=rgb("accent" if on else "label"), width=4)
        cv.dot(int(bx), int(by), 30, "bg")
        cv.d.ellipse((bx - 30, by - 30, bx + 30, by + 30), outline=rgb("accent" if on else "label"), width=2)
        ico(cv, bx, by, 12, "accent" if on else "text2")
        cv.text((bx, by - 42), lab, 16, "text2", anchor="ms")
    cv.rrect((hx - 42, hy - 42, hx + 42, hy + 42), 18, "bg")
    cv.rrect((hx - 42, hy - 42, hx + 42, hy + 42), 18, "accent", width=2)
    cv.logo(hx - 30, hy - 30, 60)
    cv.rrect((hx - 70, hy + 62, hx + 70, hy + 100), 19, "accent", width=2)
    cv.text((hx, hy + 88), "Terminer", 18, "accent", anchor="ms")

    # D : rail latéral avec la liste des éléments
    y0 = scene(3, "D", "Rail", "rail fin sur le bord gauche : réglages en icônes, puis la liste des éléments (clic : le choisir ; oeil : montrer ou cacher)")
    rx0, rx1 = 24, 360
    cv.rrect((rx0, y0 + 20, rx1, y0 + 290), 12, "bg")
    cv.rrect((rx0, y0 + 20, rx1, y0 + 290), 12, "edge", width=2)
    cv.logo(rx0 + 16, y0 + 36, 30)
    cv.label((rx0 + 58, y0 + 58), "Mode édition", 15)
    yy = y0 + 92
    _ico_grid(cv, rx0 + 34, yy + 8, 11, "accent")
    cv.text((rx0 + 60, yy + 16), "16", 18, "text")
    _ico_magnet(cv, rx0 + 130, yy + 8, 11, "accent")
    _ico_reset(cv, rx0 + 190, yy + 8, 11, "text2")
    cv.dot(rx1 - 34, yy + 8, 16, "accent")
    _ico_done(cv, rx1 - 34, yy + 8, 9, "bg")
    cv.hline(rx0 + 16, rx1 - 16, yy + 36)
    for i, (name, sel, ghost) in enumerate((("Barre d'XP", True, False), ("Trajet du rangement", False, True),
                                             ("Réunir les composants", False, True))):
        ly = yy + 72 + i * 44
        if sel:
            cv.rrect((rx0 + 8, ly - 26, rx1 - 8, ly + 14), 8, "tile")
            cv.dot(rx0 + 22, ly - 6, 4, "accent")
        cv.text((rx0 + 38, ly), name, 19, "white" if sel else ("text2" if ghost else "text"))
        cv.d.ellipse((rx1 - 46, ly - 14, rx1 - 26, ly + 0), outline=rgb("text3" if ghost else "text2"), width=2)
        if not ghost:
            cv.dot(rx1 - 36, ly - 7, 3, "text2")
    return cv.img


def mockup_gold():
    """Idée 3 de la ROADMAP (03/12/2026) : centraliser l'or. Rubrique Rangement, onglet « Or ». À gauche : le perso qui
    garde l'or du compte (menu déroulant ; personne : coupé), la réserve que chaque perso garde (curseur, réglable par
    perso dans la liste), puis chaque perso : son or, sa réserve, ce qu'il envoie (au-delà de sa réserve) ou ce qu'il
    reçoit (ses besoins). À droite : les besoins des persos (maître de classe, monture, composants à acheter :
    déclarés au noyau par les modules, aucun module ne dépend d'un autre), ce que le perso central enverra, et ce qui a
    été centralisé sur 30 jours (repris dans le Trésor). Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Rangement", footer="6 persos",
          ingame=("MAGE", "Basile Givre", "niv. 42 · Hurlevent · depuis 25 min"),
          stats=[
              (1300, "Trésor · 7 j", "164", "+18 po", "gain"),
              (1640, "Cette semaine", "11 h 05", "de jeu, 6 perso(s)", "text2"),
              (1940, "Repos plein", "2 / 6", "Lise dans 6 h", "accent"),
          ],
          spark=[0.3, 0.32, 0.4, 0.45, 0.5, 0.62, 0.7],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True)]])
    cv.label((150, 158), "v0.7.34", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    px = CX1
    for name, on in reversed([("Place", False), ("À recevoir", False), ("Or", True)]):
        w = cv.width(name, 22)
        cv.text((px - w, 270), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 286, "text")
        px -= w + 36

    L0, L1 = CX0, CX0 + 1000
    # réglages du haut : perso central, réserve par défaut
    cv.text((L0, 342), "Perso qui garde l'or", 22, "text")
    cv.text((L0, 372), "le reste de chaque perso lui est envoyé", 16, "text3")
    dx0, dx1 = L1 - 360, L1
    cv.rrect((dx0, 330, dx1, 370), 8, "tile")
    cv.rrect((dx0, 330, dx1, 370), 8, "line2", width=2)
    cv.text((dx0 + 16, 358), "Basile Givre", 20, "MAGE")
    cv.text((dx1 - 14, 358), "v", 18, "text2", anchor="rs")
    cv.text((L0, 440), "Réserve de chaque perso", 22, "text")
    cv.text((L0, 470), "gardée sur lui ; plus haute pour un perso : sa ligne", 16, "text3")
    cv.slider(L1 - 510, L1 - 150, 444, 0.25, "5 po")

    # par perso
    y0 = 540
    cv.label((L0, y0), "Personnage")
    cv.label((L0 + 520, y0), "Or", right=True)
    cv.label((L0 + 700, y0), "Réserve", right=True)
    cv.label((L1, y0), "Mouvement", right=True)
    cv.hline(L0, L1, y0 + 18)
    rows = [("MAGE", "Basile Givre", [("118", "gold"), ("40", "silver")], None, ("garde l'or", "text2"), True),
            ("WARLOCK", "Octave Cendre", [("23", "gold"), ("12", "silver")], None, ("envoie 18 po 12 pa", "gain"), False),
            ("HUNTER", "Sauge Vivace", [("14", "gold"), ("80", "silver")], ("10 po", True), ("envoie 4 po 80 pa", "gain"), False),
            ("WARRIOR", "Gaspard Rouille", [("6", "gold"), ("05", "silver")], None, ("envoie 1 po 5 pa", "gain"), False),
            ("PRIEST", "Lise Clairval", [("2", "gold"), ("30", "silver")], None, ("reçoit 8 po 70 pa", "gold"), False),
            ("DRUID", "Ronce Sauvage", [("3", "gold"), ("75", "silver")], None, ("reçoit 2 po 45 pa", "gold"), False)]
    y = y0 + 64
    for cls, name, gold, res, (mv, mvc), central in rows:
        if central:
            cv.d.rectangle((L0 - 14, y - 30, L1 + 10, y + 30), fill=rgb("hover"))
        cv.rrect((L0, y - 18, L0 + 36, y + 18), 8, "tile")
        cv.rrect((L0, y - 18, L0 + 36, y + 18), 8, cls, width=2)
        cv.text((L0 + 52, y + 8), name, 21, cls)
        money_text(cv, L0 + 520, y + 8, gold, size=20)
        if central:
            cv.text((L0 + 700, y + 8), "-", 19, "text3", anchor="rs")
        elif res:
            cv.text((L0 + 700, y + 8), res[0], 19, "text", anchor="rs")
            cv.dot(L0 + 712, y + 1, 3, "text2")  # réglée pour ce perso
        else:
            cv.text((L0 + 700, y + 8), "5 po", 19, "text3", anchor="rs")
        cv.text((L1, y + 8), mv, 19, mvc, anchor="rs")
        cv.hline(L0, L1, y + 34, "line")
        y += 68
    cv.label((L0, y + 22), "À centraliser")
    cv.text((L0 + 220, y + 24), "23 po 97 pa · 3 persos", 20, "gain")
    cv.label((L1 - 300, y + 22), "Besoins", right=False)
    cv.text((L1, y + 24), "11 po 15 pa", 20, "gold", anchor="rs")

    # à droite : besoins, centralisé, réglages d'envoi
    R0 = L1 + 100
    cv.label((R0, 340), "Besoins des persos")
    cv.hline(R0, CX1, 358)
    needs = [("PRIEST", "Lise Clairval", "Maître de classe au niveau 30", "5 sorts", [("6", "gold"), ("20", "silver")]),
             ("PRIEST", "Lise Clairval", "Composants à acheter · Couture", "fil, teinture", [("2", "gold"), ("50", "silver")]),
             ("DRUID", "Ronce Sauvage", "Maître de classe, maintenant", "3 sorts", [("2", "gold"), ("45", "silver")])]
    y = 410
    for cls, who, what, sub, cost in needs:
        cv.text((R0, y + 2), who, 20, cls)
        cv.text((R0 + cv.width(who, 20) + 12, y + 2), what, 19, "text")
        cv.text((R0, y + 30), sub, 16, "text3")
        money_text(cv, CX1, y + 8, cost, size=19)
        y += 76
    cv.text((R0, y + 4), "réserve comprise : le besoin s'ajoute aux 5 po gardées", 16, "text3")

    y += 70
    cv.label((R0, y), "Centralisé · 30 j")
    cv.hline(R0, CX1, y + 18)
    y += 74
    cv.text((R0, y), "+86 po", 40, "gain", "Light")
    cv.text((R0 + 190, y), "reçus par Basile, 14 lettres", 19, "text2")
    y += 36
    cv.text((R0, y + 4), "envoyés aux persos dans le besoin : 31 po · repris dans le Trésor", 16, "text3")

    y += 72
    cv.hline(R0, CX1, y)
    y += 52
    cv.text((R0, y), "Envoyer l'or tout seul au courrier", 20, "text")
    cv.text((R0, y + 28), "à l'ouverture de la boîte aux lettres", 16, "text3")
    cv.switch(CX1, y - 6, True, state_text=False)
    y += 82
    cv.text((R0, y), "Couvrir les besoins depuis Basile", 20, "text")
    cv.text((R0, y + 28), "coupé : seulement centraliser", 16, "text3")
    cv.switch(CX1, y - 6, True, state_text=False)
    return cv.img


def mockup_gold_mail():
    """Centraliser l'or, à la boîte aux lettres : en tête de l'onglet « Envoyer aux persos » du panneau de Rangement
    (collé à la boîte aux lettres, fenêtre du jeu jamais modifiée), une ligne « Or » : à gauche le perso qui envoie
    (au-delà de sa réserve, vers le perso central) ; à droite le perso central (vers les persos dans le besoin). Les
    objets suivent comme avant. Persos inventés."""
    cv = Canvas()
    img_w, img_h = 2280, 1180
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True

    def panel(gx, title_who, cls, letters, tabs_on, body):
        cv.d.rectangle((gx, 60, gx + 300, 1120), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
        cv.text((gx + 150, 120), "Boîte aux lettres", 22, "#c8b48a", anchor="ms")
        cv.text((gx + 150, 156), "(fenêtre du jeu)", 16, "#8a7a5a", anchor="ms")
        X0, Y0, X1, Y1 = gx + 320, 60, gx + 1060, 1120
        cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
        cv.logo(X0 + 28, Y0 + 26, 40)
        cv.label((X0 + 84, Y0 + 54), "Hydre · courrier", 17)
        tx = X0 + 28
        for name, on in (("Envoyer aux persos", tabs_on), ("Relever les composants", False)):
            cv.text((tx, Y0 + 116), name, 19, "white" if on else "text2")
            if on:
                cv.hline(int(tx), int(tx + cv.width(name, 19)), Y0 + 130, "text")
            tx += cv.width(name, 19) + 32
        cv.text((X0 + 28, Y0 + 182), title_who, 22, cls)
        cv.text((X1 - 28, Y0 + 182), letters, 19, "text2", anchor="rs")
        cv.hline(X0 + 28, X1 - 28, Y0 + 204)
        body(X0, Y0, X1, Y1)

    def coin_icon(x, y):
        cv.rrect((x, y - 16, x + 32, y + 16), 7, "tile")
        cv.rrect((x, y - 16, x + 32, y + 16), 7, "gold", width=2)
        cv.coin(x + 16, y, 8, "gold")

    def item(X0, X1, y, name, q, n):
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "tile")
        cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, q, width=2)
        cv.text((X0 + 76, y + 7), name, 19, q)
        cv.text((X1 - 28, y + 7), n, 18, "text", anchor="rs")
        return y + 46

    def bottom(X0, X1, Y1, label, fee, gold):
        y = Y1 - 250
        cv.hline(X0 + 28, X1 - 28, y)
        cv.label((X0 + 28, y + 44), "Frais de port")
        money_text(cv, X1 - 28, y + 46, fee, size=20)
        cv.label((X0 + 28, y + 86), "Votre or après envoi")
        money_text(cv, X1 - 28, y + 88, gold, size=20, color="text2")
        by = Y1 - 100
        cv.rrect((X0 + 28, by - 30, X1 - 28, by + 30), 10, "accent", width=2)
        cv.text(((X0 + X1) / 2, by), label, 20, "accent", anchor="mm")
        cv.text((X0 + 28, Y1 - 30), "Envoyer tout seul à l'ouverture, puis trier les sacs", 17, "text2")
        cv.switch(X1 - 28, Y1 - 38, False, state_text=False)

    # 1. un perso ordinaire : son or au-delà de la réserve part au perso central
    def body1(X0, Y0, X1, Y1):
        y = Y0 + 262
        cv.text((X0 + 28, y + 7), "Basile Givre", 21, "MAGE")
        cv.text((X0 + 28 + cv.width("Basile Givre", 21) + 12, y + 7), "garde l'or · 1 lettre", 17, "text3")
        money_text(cv, X1 - 28, y + 7, [("30", "copper")], size=17, color="text2")
        y += 50
        coin_icon(X0 + 28, y)
        cv.text((X0 + 76, y + 7), "Or", 19, "gold")
        cv.text((X0 + 76 + cv.width("Or", 19) + 12, y + 7), "réserve de 5 po gardée", 16, "text3")
        money_text(cv, X1 - 28, y + 7, [("18", "gold"), ("12", "silver")], size=19)
        y += 46
        y = item(X0, X1, y, "Perle iridescente", "Q2", "×2")
        y += 18
        cv.text((X0 + 28, y + 7), "Lise Clairval", 21, "PRIEST")
        cv.text((X0 + 28 + cv.width("Lise Clairval", 21) + 12, y + 7), "Couture · 1 lettre", 17, "text3")
        money_text(cv, X1 - 28, y + 7, [("30", "copper")], size=17, color="text2")
        y += 50
        y = item(X0, X1, y, "Étoffe de lin", "Q1", "×20")
        bottom(X0, X1, Y1, "Envoyer 2 lettres", [("60", "copper")], [("4", "gold"), ("99", "silver"), ("40", "copper")])

    # 2. le perso central : il couvre les besoins des autres
    def body2(X0, Y0, X1, Y1):
        y = Y0 + 262
        for who, cls, why, amount in (("Lise Clairval", "PRIEST", "maître niv. 30, Couture", [("8", "gold"), ("70", "silver")]),
                                      ("Ronce Sauvage", "DRUID", "maître de classe", [("2", "gold"), ("45", "silver")])):
            cv.text((X0 + 28, y + 7), who, 21, cls)
            cv.text((X0 + 28 + cv.width(who, 21) + 12, y + 7), "1 lettre", 17, "text3")
            money_text(cv, X1 - 28, y + 7, [("30", "copper")], size=17, color="text2")
            y += 50
            coin_icon(X0 + 28, y)
            cv.text((X0 + 76, y + 7), "Or", 19, "gold")
            cv.text((X0 + 76 + cv.width("Or", 19) + 12, y + 7), why, 16, "text3")
            money_text(cv, X1 - 28, y + 7, amount, size=19)
            y += 64
        bottom(X0, X1, Y1, "Envoyer 2 lettres", [("60", "copper")], [("107", "gold"), ("24", "silver"), ("40", "copper")])

    panel(40, "Octave Cendre", "WARLOCK", "2 lettres", True, body1)
    panel(1160, "Basile Givre · garde l'or", "MAGE", "2 lettres", True, body2)
    return cv.img


def mockup_gold_needs(tip=True):
    """Centraliser l'or, étape 2 : les besoins des persos. Onglet « Or » de Rangement, colonne de droite : par perso, ce
    qu'il lui faudra (LEVELING : maître de classe, maintenant ou au prochain palier ; MÉTIERS : composants à acheter
    au marchand), déclaré au noyau par ces modules (aucun module ne dépend d'un autre). Un besoin s'ajoute à la
    réserve : si le perso a déjà de quoi, rien ne part ; sinon le perso central envoie la différence. Infobulle d'un
    besoin : le détail (sorts et prix). Persos inventés."""
    cv = Canvas()
    cv.img = mockup_gold()
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    R0 = CX0 + 1100
    cv.d.rectangle((R0 - 20, 310, CX1 + 4, 1300), fill=rgb("bg"))
    # Octave a de quoi pour ses grimoires : il garde 4 po 10 pa de plus, n'envoie que le reste
    cv.d.rectangle((CX0 + 210, 1004, CX0 + 760, 1046), fill=rgb("bg"))
    cv.text((CX0 + 220, 1036), "19 po 87 pa · 3 persos", 20, "gain")

    cv.label((R0, 340), "Besoins des persos")
    money_text(cv, CX1, 342, [("11", "gold"), ("15", "silver")], size=19, color="gold")
    cv.hline(R0, CX1, 358)

    def group(y, cls, name, state, state_color, total):
        cv.rrect((R0, y - 16, R0 + 32, y + 16), 7, "tile")
        cv.rrect((R0, y - 16, R0 + 32, y + 16), 7, cls, width=2)
        cv.text((R0 + 46, y + 7), name, 20, cls)
        cv.text((R0 + 46 + cv.width(name, 20) + 12, y + 7), state, 16, state_color)
        if total:
            money_text(cv, CX1, y + 7, total, size=19)
        return y + 44

    def need(y, source, what, amount, hover=False):
        if hover:
            cv.d.rectangle((R0 + 34, y - 20, CX1 + 8, y + 18), fill=rgb("tile"))
        cv.label((R0 + 46, y + 5), source, 14, "text3")
        cv.text((R0 + 46 + 128, y + 6), what, 18, "white" if hover else "text")
        money_text(cv, CX1, y + 6, amount, size=17, color="text2")
        return y + 40

    y = 412
    y = group(y, "PRIEST", "Lise Clairval", "reçoit 8 po 70 pa", "gold", None)
    y = need(y, "Leveling", "Maître de classe au niveau 30 · 5 sorts", [("6", "gold"), ("20", "silver")], hover=True)
    hover_y = y - 40
    y = need(y, "Métiers", "Couture : fil fin, teinture grise", [("2", "gold"), ("50", "silver")])
    y += 16
    y = group(y, "DRUID", "Ronce Sauvage", "reçoit 2 po 45 pa", "gold", None)
    y = need(y, "Leveling", "Maître de classe, maintenant · 3 sorts", [("2", "gold"), ("45", "silver")])
    y += 16
    y = group(y, "WARLOCK", "Octave Cendre", "a de quoi", "text3", None)
    y = need(y, "Leveling", "Grimoires au niveau 30 · 2", [("4", "gold"), ("10", "silver")])
    y += 30

    cv.hline(R0, CX1, y)
    y += 50
    cv.text((R0, y), "Couvrir les besoins depuis Basile", 20, "text")
    cv.text((R0, y + 28), "coupé : seulement centraliser", 16, "text3")
    cv.switch(CX1, y - 6, True, state_text=False)
    y += 82
    cv.text((R0, y), "Compter le prochain palier du maître", 20, "text")
    cv.text((R0, y + 28), "les sorts du niveau suivant, pas seulement ceux de maintenant", 16, "text3")
    cv.switch(CX1, y - 6, True, state_text=False)
    y += 82
    cv.text((R0, y), "Envoyer l'or tout seul au courrier", 20, "text")
    cv.text((R0, y + 28), "à l'ouverture de la boîte aux lettres", 16, "text3")
    cv.switch(CX1, y - 6, True, state_text=False)

    if not tip:
        return cv.img
    # infobulle du besoin survolé : le détail, relevé chez le maître de classe
    tx, ty, tw = R0 - 560, hover_y - 30, 520
    rows = [("Soins supérieurs (rang 2)", "", "text", "text"),
            ("Mot de pouvoir : Bouclier (rang 5)", "", "text", "text"),
            ("Renvoi des morts-vivants (rang 2)", "", "text", "text"),
            ("Prière de soins (rang 2)", "", "text", "text"),
            ("Dissipation de la magie (rang 2)", "", "text", "text")]
    prices = [[("1", "gold"), ("80", "silver")], [("1", "gold"), ("40", "silver")], [("1", "gold")],
              [("1", "gold"), ("20", "silver")], [("80", "silver")]]
    h = _mm_tip(cv, tx, ty, tw, ("Maître de classe · niveau 30", "Lise"), rows,
                foot="prix relevés chez le maître ; réduction de réputation comprise")
    yy = ty + 74
    for pr in prices:
        money_text(cv, tx + tw - 20, yy, pr, size=17, color="text2")
        yy += 30
    return cv.img


def _gold_level_popup(cv, x0, y0, who, cls, value, frac, default):
    """Petite fenêtre « couvrir jusqu'au niveau » d'un perso : curseur et « Comme les autres »."""
    w, h = 600, 208
    cv.rrect((x0, y0, x0 + w, y0 + h), 8, "bg")
    cv.rrect((x0, y0, x0 + w, y0 + h), 8, "label", width=2)
    t = cv.label((x0 + 24, y0 + 40), "Couvrir jusqu'au · ")
    cv.label((x0 + 24 + t + 6, y0 + 40), who, color=cls)
    cv.hline(x0 + 24, x0 + w - 24, y0 + 56, "line")
    cv.slider(x0 + 34, x0 + w - 24 - 150, y0 + 100, frac, value)
    cv.rrect((x0 + 24, y0 + 136, x0 + w - 24, y0 + 186), 10, "line2", width=2)
    cv.text((x0 + w / 2, y0 + 161), f"Comme les autres ({default})", 20, "text2", anchor="mm")


def _gold_needs_column(cv, R0, chips, lines_lise):
    """Colonne des besoins (étape 2), paliers regroupés ; chips = texte de la puce de niveau de chaque perso, ou None."""
    cv.d.rectangle((R0 - 20, 310, CX1 + 4, 1300), fill=rgb("bg"))
    cv.label((R0, 340), "Besoins des persos")
    money_text(cv, CX1, 342, [("23", "gold"), ("75", "silver")], size=19, color="gold")
    cv.hline(R0, CX1, 358)
    chip_pos = {}

    def group(y, cls, name, state, state_color):
        cv.rrect((R0, y - 16, R0 + 32, y + 16), 7, "tile")
        cv.rrect((R0, y - 16, R0 + 32, y + 16), 7, cls, width=2)
        cv.text((R0 + 46, y + 7), name, 20, cls)
        cv.text((R0 + 46 + cv.width(name, 20) + 12, y + 7), state, 16, state_color)
        chip = chips and chips.get(name)
        if chip:
            text, custom, hover = chip
            tw = cv.width(text, 16)
            x1 = CX1
            x0 = x1 - tw - (40 if custom else 28)
            cv.rrect((x0, y - 15, x1, y + 15), 15, "tile")
            cv.rrect((x0, y - 15, x1, y + 15), 15, "text2" if hover else "line2", width=2)
            cv.text((x0 + 14, y + 6), text, 16, "white" if hover else ("text" if custom else "text2"))
            if custom:
                cv.dot(x1 - 16, y, 3, "text2")
            chip_pos[name] = (x0, x1, y)
        return y + 44

    def need(y, source, what, amount):
        cv.label((R0 + 46, y + 5), source, 14, "text3")
        cv.text((R0 + 46 + 128, y + 6), what, 18, "text")
        money_text(cv, CX1, y + 6, amount, size=17, color="text2")
        return y + 40

    y = 412
    y = group(y, "PRIEST", "Lise Clairval", "reçoit 19 po 80 pa", "gold")
    for src, what, amount in lines_lise:
        y = need(y, src, what, amount)
    y += 16
    y = group(y, "DRUID", "Ronce Sauvage", "reçoit 5 po 65 pa", "gold")
    y = need(y, "Leveling", "Maître, maintenant · 3 sorts", [("2", "gold"), ("45", "silver")])
    y = need(y, "Leveling", "Maître, niveau 32 · 4 sorts", [("3", "gold"), ("20", "silver")])
    y += 16
    y = group(y, "WARLOCK", "Octave Cendre", "a de quoi", "text3")
    y = need(y, "Leveling", "Grimoires, niveau 30 · 2", [("4", "gold"), ("10", "silver")])
    return y + 30, chip_pos


def _gold_settings(cv, R0, y, level_sub):
    cv.hline(R0, CX1, y)
    y += 50
    cv.text((R0, y), "Couvrir les besoins depuis Basile", 20, "text")
    cv.text((R0, y + 28), "coupé : seulement centraliser", 16, "text3")
    cv.switch(CX1, y - 6, True, state_text=False)
    y += 82
    # remplace l'interrupteur « Compter le prochain palier du maître »
    cv.text((R0, y), "Couvrir d'avance", 20, "text")
    cv.text((R0, y + 28), level_sub, 16, "text3")
    cv.slider(CX1 - 150 - 32 - 230, CX1 - 150 - 32, y - 6, 0.2, "+2 niv.")
    y += 82
    cv.text((R0, y), "Envoyer l'or tout seul au courrier", 20, "text")
    cv.text((R0, y + 28), "à l'ouverture de la boîte aux lettres", 16, "text3")
    cv.switch(CX1, y - 6, True, state_text=False)


LISE_LINES = [("Leveling", "Maître, niveaux 30 à 34 · 12 sorts", [("14", "gold"), ("60", "silver")]),
              ("Métiers", "Couture : fil fin, teinture grise", [("2", "gold"), ("50", "silver")])]


def _gold_left(cv, level):
    """Liste de gauche de l'onglet « Or » avec les besoins jusqu'au niveau ; level : colonne « Jusqu'au »."""
    L0, L1 = CX0, CX0 + 1000
    xo, xr, xl = (430, 580, 730) if level else (520, 700, None)
    # liste de gauche redessinée avec la colonne « Jusqu'au »
    y0 = 540
    cv.d.rectangle((L0 - 20, y0 - 30, L1 + 40, 1300), fill=rgb("bg"))
    cv.label((L0, y0), "Personnage")
    cv.label((L0 + xo, y0), "Or", right=True)
    cv.label((L0 + xr, y0), "Réserve", right=True)
    if level:
        cv.label((L0 + 730, y0), "Jusqu'au", right=True)
    cv.label((L1, y0), "Mouvement", right=True)
    cv.hline(L0, L1, y0 + 18)
    rows = [("MAGE", "Basile Givre", [("118", "gold"), ("40", "silver")], None, None, ("garde l'or", "text2"), True),
            ("WARLOCK", "Octave Cendre", [("23", "gold"), ("12", "silver")], None, ("niv. 31", False), ("envoie 13 po 2 pa", "gain"), False),
            ("HUNTER", "Sauge Vivace", [("14", "gold"), ("80", "silver")], ("10 po", True), ("niv. 37", False), ("envoie 4 po 80 pa", "gain"), False),
            ("WARRIOR", "Gaspard Rouille", [("6", "gold"), ("05", "silver")], None, ("niv. 24", False), ("envoie 1 po 5 pa", "gain"), False),
            ("PRIEST", "Lise Clairval", [("2", "gold"), ("30", "silver")], None, ("niv. 34", True), ("reçoit 19 po 80 pa", "gold"), False),
            ("DRUID", "Ronce Sauvage", [("3", "gold"), ("75", "silver")], None, ("niv. 33", False), ("reçoit 5 po 65 pa", "gold"), False)]
    y = y0 + 64
    lise_y = None
    for cls, name, gold, res, lvl, (mv, mvc), central in rows:
        if central:
            cv.d.rectangle((L0 - 14, y - 30, L1 + 10, y + 30), fill=rgb("tile"))
        cv.rrect((L0, y - 18, L0 + 36, y + 18), 8, "tile")
        cv.rrect((L0, y - 18, L0 + 36, y + 18), 8, cls, width=2)
        cv.text((L0 + 52, y + 8), name, 21, cls)
        money_text(cv, L0 + xo, y + 8, gold, size=20)
        if central:
            cv.text((L0 + xr, y + 8), "-", 19, "text3", anchor="rs")
            if level:
                cv.text((L0 + 730, y + 8), "-", 19, "text3", anchor="rs")
        else:
            if res:
                cv.text((L0 + xr, y + 8), res[0], 19, "text", anchor="rs")
                cv.dot(L0 + xr + 12, y + 1, 3, "text2")
            else:
                cv.text((L0 + xr, y + 8), "5 po", 19, "text3", anchor="rs")
            hover = name == "Lise Clairval"
            if level:
                cv.text((L0 + 730, y + 8), lvl[0], 19, "white" if hover else ("text" if lvl[1] else "text3"),
                        anchor="rs")
                if lvl[1]:
                    cv.dot(L0 + 742, y + 1, 3, "text2")
            if hover:
                lise_y = y
        cv.text((L1, y + 8), mv, 19, mvc, anchor="rs")
        cv.hline(L0, L1, y + 34, "line")
        y += 68
    cv.label((L0, y + 22), "À centraliser")
    cv.text((L0 + 220, y + 24), "18 po 87 pa · 3 persos", 20, "gain")
    cv.label((L1 - 300, y + 22), "Besoins")
    cv.text((L1, y + 24), "25 po 45 pa", 20, "gold", anchor="rs")

    return lise_y


def mockup_gold_levels_a():
    """Couvrir jusqu'à un niveau, proposition A (04/12/2026) : un réglage pour tous, « Couvrir d'avance » (+N niveaux,
    0 : seulement maintenant), à la place de l'interrupteur « prochain palier » ; pour un perso, une puce « jusqu'au
    niv. 34 » sur sa ligne dans les besoins, clic : petite fenêtre avec un curseur du niveau (son niveau à 60) et
    « Comme les autres ». Les paliers couverts sont regroupés sur une ligne. Persos inventés."""
    cv = Canvas()
    cv.img = mockup_gold_needs(tip=False)
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    _gold_left(cv, False)
    R0 = CX0 + 1100
    chips = {"Lise Clairval": ("jusqu'au niv. 34", True, True), "Ronce Sauvage": ("jusqu'au niv. 33", False, False),
             "Octave Cendre": ("jusqu'au niv. 31", False, False)}
    y, pos = _gold_needs_column(cv, R0, chips, LISE_LINES)
    _gold_settings(cv, R0, y, "au-delà du niveau de chaque perso")
    x0, x1, cy = pos["Lise Clairval"]
    _gold_level_popup(cv, x1 - 600, cy + 22, "Lise Clairval", "PRIEST", "niv. 34", 0.19, "+2 niv.")
    return cv.img


def mockup_gold_levels_b():
    """Couvrir jusqu'à un niveau, proposition B (04/12/2026) : même réglage pour tous (« Couvrir d'avance ») ; pour un
    perso, une colonne « Jusqu'au » dans la liste de gauche, à côté de sa réserve, réglée de la même façon (clic :
    petite fenêtre, curseur du niveau, « Comme les autres » ; un petit point quand elle est la sienne). Les besoins à
    droite restent sans puce. Persos inventés."""
    cv = Canvas()
    cv.img = mockup_gold_needs(tip=False)
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    lise_y = _gold_left(cv, True)
    R0 = CX0 + 1100
    y, _ = _gold_needs_column(cv, R0, None, LISE_LINES)
    _gold_settings(cv, R0, y, "au-delà du niveau de chaque perso")
    _gold_level_popup(cv, CX0 + 760 - 600, lise_y + 30, "Lise Clairval", "PRIEST", "niv. 34", 0.19, "+2 niv.")
    return cv.img


def mockup_treasure_gold():
    """Centraliser l'or, étape 2 : le Trésor reprend ce qui a été centralisé (quatrième repère en haut : reçu par le
    perso central sur la période, renvoyé pour les besoins). Persos inventés."""
    cv = Canvas()
    cv.img = mockup_treasure()
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    x = CX0 + 1190
    cv.label((x, 286), "Centralisé")
    cv.text((x, 346), "+86", 44, "gain", "Light")
    gx = int(x + cv.width("+86", 44, "Light") + 12)
    cv.coin(gx + 14, int(346 - 44 * 0.33), 11, "gold")
    cv.text((x, 380), "chez Basile · 31 renvoyés", 20, "text2")
    return cv.img


# --------------------------------------------------------------------------- mode édition : déplacer au pixel
def _tri(cv, cx, cy, r, direction, color):
    """Petite flèche pleine (triangle) : up, down, left, right."""
    pts = {"up": ((cx, cy - r), (cx + r, cy + r * 0.6), (cx - r, cy + r * 0.6)),
           "down": ((cx, cy + r), (cx + r, cy - r * 0.6), (cx - r, cy - r * 0.6)),
           "left": ((cx - r, cy), (cx + r * 0.6, cy - r), (cx + r * 0.6, cy + r)),
           "right": ((cx + r, cy), (cx - r * 0.6, cy - r), (cx - r * 0.6, cy + r))}[direction]
    cv.shape((cx - r - 2, cy - r - 2, cx + r + 3, cy + r + 3),
             lambda d, w, h: d.polygon([((x - (cx - r - 2)) * SS, (y - (cy - r - 2)) * SS) for x, y in pts], fill=255),
             color)


def _nudge_btn(cv, cx, cy, direction, s=44, hover=False):
    cv.rrect((cx - s / 2, cy - s / 2, cx + s / 2, cy + s / 2), 8, "tile")
    cv.rrect((cx - s / 2, cy - s / 2, cx + s / 2, cy + s / 2), 8, "label" if hover else "line2", width=2)
    _tri(cv, cx, cy, 8, direction, "white" if hover else "accent")


def _nudge_scene(cv, x0, y0, title, desc):
    """Fond de jeu assombri, grille, le micro-menu choisi (cadre turquoise, coins)."""
    W_, H_ = 700, 1000
    cv.rrect((x0, y0, x0 + W_, y0 + H_), 14, "#282e28")
    for x in range(x0 + 20, x0 + W_, 48):
        cv.d.line((x, y0 + 4, x, y0 + H_ - 4), fill=(50, 56, 50), width=1)
    for y in range(y0 + 20, y0 + H_, 48):
        cv.d.line((x0 + 4, y, x0 + W_ - 4, y), fill=(50, 56, 50), width=1)
    cv.text((x0, y0 - 64), title, 26, "white", "Medium")
    cv.text((x0, y0 - 30), desc, 19, "text2")
    # l'élément choisi : le micro-menu
    ex0, ey0, ex1, ey1 = x0 + 90, y0 + 90, x0 + 610, y0 + 170
    cv.rrect((ex0, ey0, ex1, ey1), 8, "bg", alpha=225)
    for i, kind in enumerate(("char", "book", "talents", "quests")):
        _mm_icon2(cv, kind, ex0 + 50 + i * 56, ey0 + 46, 13, "text2")
    cv.text((ex0 + 330, ey0 + 56), "16:11", 26, "text", "Medium")
    for i, kind in enumerate(("mail", "hearth", "reload")):
        _mm_icon2(cv, kind, ex0 + 420 + i * 46, ey0 + 46, 13, "text2")
    cv.rrect((ex0, ey0, ex1, ey1), 8, "accent", width=3)
    for cx, cy in ((ex0, ey0), (ex1, ey0), (ex0, ey1), (ex1, ey1)):
        cv.dot(cx, cy, 7, "white")
    cv.label((ex0 + 14, ey0 + 22), "Micro-menu", 14, "accent")
    return (ex0, ey0, ex1, ey1)


def _nudge_panel(cv, x0, y0, h, body):
    """Panneau de l'élément choisi (comme en jeu) ; body(y) dessine le milieu et rend le y suivant."""
    x1 = x0 + 420
    cv.rrect((x0, y0, x1, y0 + h), 10, "bg")
    cv.rrect((x0, y0, x1, y0 + h), 10, "edge", width=2)
    cv.text((x0 + 24, y0 + 44), "Micro-menu", 22, "text")
    cv.text((x0 + 24, y0 + 72), "module Interface", 17, "text2")
    cv.hline(x0 + 24, x1 - 24, y0 + 92)
    y = body(y0 + 128)
    cv.hline(x0 + 24, x1 - 24, y)
    for i, (lab, col) in enumerate((("Remettre à sa place", "text2"), ("Ses réglages", "accent"))):
        by = y + 22 + i * 62
        cv.rrect((x0 + 24, by, x0 + 250, by + 46), 6, "bg")
        cv.rrect((x0 + 24, by, x0 + 250, by + 46), 6, "accent" if col == "accent" else "line2", width=2)
        cv.text((x0 + 137, by + 30), lab, 18, col, anchor="ms")


def _pos_boxes(cv, x, y, arrows=False):
    """Cases X et Y ; arrows : une petite flèche de chaque côté de la valeur."""
    for i, (lab, val, dirs) in enumerate((("X", "0", ("left", "right")), ("Y", "720", ("down", "up")))):
        bx = x + i * 190 if not arrows else x
        by = y if not arrows else y + i * 60
        cv.text((bx, by + 30), lab, 19, "text2")
        if arrows:
            _nudge_btn(cv, bx + 56, by + 22, dirs[0], s=40)
            cv.rrect((bx + 84, by, bx + 214, by + 44), 8, "tile")
            cv.rrect((bx + 84, by, bx + 214, by + 44), 8, "line2", width=2)
            cv.text((bx + 196, by + 30), val, 20, "text", anchor="rs")
            _nudge_btn(cv, bx + 242, by + 22, dirs[1], s=40, hover=(i == 0))
        else:
            cv.rrect((bx + 30, by, bx + 150, by + 44), 8, "tile")
            cv.rrect((bx + 30, by, bx + 150, by + 44), 8, "line2", width=2)
            cv.text((bx + 132, by + 30), val, 20, "text", anchor="rs")


def _nudge_tip(cv, x, y, lines):
    w, h = 300, 30 + 28 * len(lines)
    cv.rrect((x, y, x + w, y + h), 8, "tip")
    cv.rrect((x, y, x + w, y + h), 8, "label", width=2)
    for i, (t, col) in enumerate(lines):
        cv.text((x + 18, y + 38 + i * 28), t, 17, col)


NUDGE_TIP = [("Déplacer de 1 pixel", "text"), ("Maj-clic : 10 pixels", "text2"),
             ("Flèches du clavier : pareil", "text2")]


def mockup_edit_nudge():
    """Mode édition : déplacer l'élément choisi au pixel (demande du joueur, 04/12/2026). Trois propositions ; dans
    toutes, les flèches du clavier déplacent aussi l'élément choisi (1 pixel, Maj : 10), tant que le mode édition est
    ouvert (le clavier est rendu au jeu en sortant, et en combat)."""
    cv = Canvas()
    cv.text((90, 90), "Mode édition · déplacer au pixel", 40, "text", "Light")
    cv.text((90, 128), "Trois propositions. Dans les trois : flèches du clavier sur l'élément choisi (1 px, Maj : 10 px).",
            21, "text2")
    Y0 = 260
    # A : pavé de quatre flèches dans le panneau, sous la position
    xa = 70
    _nudge_scene(cv, xa, Y0, "A · Pavé de flèches dans le panneau", "sous la position, comme une croix")

    def body_a(y):
        cv.label((xa + 164, y), "Position", 15)
        _pos_boxes(cv, xa + 164, y + 14)
        cy = y + 150
        cx = xa + 164 + 210
        _nudge_btn(cv, cx, cy - 50, "up")
        _nudge_btn(cv, cx - 50, cy, "left")
        _nudge_btn(cv, cx + 50, cy, "right", hover=True)
        _nudge_btn(cv, cx, cy + 50, "down")
        cv.dot(cx, cy, 4, "label")
        cv.text((xa + 188, cy - 6), "au pixel", 17, "text2")
        cv.text((xa + 188, cy + 20), "Maj : 10 px", 17, "text3")
        return y + 240
    _nudge_panel(cv, xa + 140, Y0 + 280, 560, body_a)
    _nudge_tip(cv, xa + 380, Y0 + 610, NUDGE_TIP)

    # B : une flèche de chaque côté des cases X et Y
    xb = 790
    _nudge_scene(cv, xb, Y0, "B · Flèches autour des valeurs", "X : gauche / droite ; Y : bas / haut")

    def body_b(y):
        cv.label((xb + 164, y), "Position", 15)
        _pos_boxes(cv, xb + 164, y + 14, arrows=True)
        cv.text((xb + 164, y + 156), "au centre, en haut de l'écran", 17, "text3")
        return y + 186
    _nudge_panel(cv, xb + 140, Y0 + 280, 500, body_b)
    _nudge_tip(cv, xb + 380, Y0 + 476, NUDGE_TIP)

    # C : quatre flèches collées au cadre de l'élément choisi
    xc = 1510
    box = _nudge_scene(cv, xc, Y0, "C · Flèches sur le cadre", "au milieu de chaque bord de l'élément choisi")
    ex0, ey0, ex1, ey1 = box
    mx, my = (ex0 + ex1) / 2, (ey0 + ey1) / 2
    _nudge_btn(cv, mx, ey0 - 30, "up", s=36)
    _nudge_btn(cv, mx, ey1 + 30, "down", s=36, hover=True)
    _nudge_btn(cv, ex0 - 30, my, "left", s=36)
    _nudge_btn(cv, ex1 + 30, my, "right", s=36)

    def body_c(y):
        cv.label((xc + 164, y), "Position", 15)
        _pos_boxes(cv, xc + 164, y + 14)
        cv.text((xc + 164, y + 96), "au centre, en haut de l'écran", 17, "text3")
        return y + 126
    _nudge_panel(cv, xc + 140, Y0 + 380, 440, body_c)
    _nudge_tip(cv, xc + 370, Y0 + 230, NUDGE_TIP)
    return cv.img


# --------------------------------------------------------------------------- module Marchand (proposition, 04/12/2026)
MERCHANT_MENU = [[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                 [("Leveling", True), ("Métiers", True), ("Rangement", True), ("Marchand", True)],
                 [("Quêtes", True)], [("Micro-menu", True)]]


def _item(cv, x, cy, q, size=36):
    """Icône d'objet habillée : tuile sombre, liseré de la couleur de qualité adoucie."""
    cv.rrect((x, cy - size / 2, x + size, cy + size / 2), 8, "tile")
    cv.rrect((x, cy - size / 2, x + size, cy + size / 2), 8, q, width=2)


def _merchant_frame(cv, tab):
    cv.coins = True
    frame(cv, "Marchand", footer="6 persos",
          ingame=("HUNTER", "Sauge Vivace", "niv. 27 · Les Carmines · depuis 40 min"),
          stats=[(1300, "Trésor · 7 j", "164", "+18 po", "gain"),
                 (1640, "Cette semaine", "11 h 05", "de jeu, 6 perso(s)", "text2"),
                 (1940, "Repos plein", "2 / 6", "Lise dans 6 h", "accent")],
          spark=[0.3, 0.32, 0.4, 0.45, 0.5, 0.62, 0.7], menu=MERCHANT_MENU)
    cv.label((150, 158), "v0.7.41", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    px = CX1
    for name in reversed(["Réassort", "Vente"]):
        w = cv.width(name, 22)
        cv.text((px - w, 270), name, 22, "white" if name == tab else "text2")
        if name == tab:
            cv.hline(int(px - w), int(px), 286, "text")
        px -= w + 36


def mockup_merchant_restock():
    """Module Marchand, onglet « Réassort » (idée 5 de la ROADMAP) : pour chaque perso, les objets qu'il doit toujours
    avoir sur lui (« toujours 200 flèches ») ; chez un marchand qui les vend, Hydre achète le complément (tout seul ou
    par le bouton du panneau collé au marchand). À gauche les persos (nombre d'objets suivis, ce qui manque) ; à droite
    la liste du perso choisi : objet, ce qu'il a (sacs), quantité à garder (case, molette ou clavier), ce qui sera
    acheté et son prix. Ajouter : chercher un objet, ou le glisser sur la liste.
    Section « Suggéré » (demande du joueur, 04/12/2026) : les composants des sorts que le perso connaît (Symbole des
    rois pour les bénédictions supérieures, Poudre des arcanes, Ankh...), au rang connu, avec une quantité de départ ;
    « Ajouter » le met dans la liste, « Non » le retire des suggestions (« refusées » : les revoir). Persos inventés."""
    cv = Canvas()
    _merchant_frame(cv, "Réassort")
    L0, L1 = CX0, CX0 + 440
    cv.label((L0, 342), "Personnage")
    cv.label((L1, 342), "Manque", right=True)
    cv.hline(L0, L1, 360)
    persos = [("PALADIN", "Aube Clémente", "2 objets · 1 suggéré", ("3 Symboles", "gold"), True),
              ("HUNTER", "Sauge Vivace", "3 objets", ("154 Flèches", "gold"), False),
              ("WARLOCK", "Octave Cendre", "2 objets", ("ok", "text3"), False),
              ("ROGUE", "Lune Furtive", "2 objets · 1 suggéré", ("12 Poudre", "gold"), False),
              ("MAGE", "Basile Givre", "1 objet · 2 suggérés", ("ok", "text3"), False),
              ("PRIEST", "Lise Clairval", "aucun · 2 suggérés", ("", "text3"), False)]
    y = 410
    for cls, name, n, (miss, mc), sel in persos:
        if sel:
            cv.d.rectangle((L0 - 14, y - 32, L1 + 10, y + 32), fill=rgb("hover"))
        cv.rrect((L0, y - 18, L0 + 36, y + 18), 8, "tile")
        cv.rrect((L0, y - 18, L0 + 36, y + 18), 8, cls, width=2)
        cv.text((L0 + 52, y + 2), name, 21, cls)
        cv.text((L0 + 52, y + 26), n, 16, "text3")
        cv.text((L1, y + 8), miss, 18, mc, anchor="rs")
        cv.hline(L0, L1, y + 36, "line")
        y += 74

    R0, R1 = L1 + 90, CX1
    cv.text((R0, 342), "Aube Clémente", 24, "PALADIN")
    cv.text((R0 + cv.width("Aube Clémente", 24) + 14, 342), "paladin · niv. 54", 18, "text2")
    y0 = 410
    cols = {"has": R0 + 690, "keep": R0 + 880, "buy": R0 + 1040, "price": R1}
    cv.label((R0, y0), "Objet")
    cv.label((cols["has"], y0), "A", right=True)
    cv.label((cols["keep"], y0), "Garder", right=True)
    cv.label((cols["buy"], y0), "Acheter", right=True)
    cv.label((cols["price"], y0), "Prix", right=True)
    cv.hline(R0, R1, y0 + 18)

    def keep_box(y, val, dim=False):
        bx1 = cols["keep"]
        cv.rrect((bx1 - 96, y - 20, bx1, y + 20), 8, "tile")
        cv.rrect((bx1 - 96, y - 20, bx1, y + 20), 8, "line2", width=2)
        cv.text((bx1 - 14, y + 8), val, 20, "text2" if dim else "text", anchor="rs")

    rows = [("Q1", "Symbole de divinité", "Intervention divine", "2", "5", "3", [("75", "silver")]),
            ("Q1", "Eau de source glacée", "Aubergiste", "20", "40", "20", [("5", "silver")])]
    y = y0 + 70
    for q, name, who, has, keep, buy, price in rows:
        _item(cv, R0, y, q)
        cv.text((R0 + 52, y + 2), name, 21, "text")
        cv.text((R0 + 52, y + 26), who, 16, "text3")
        cv.text((cols["has"], y + 8), has, 20, "text2", anchor="rs")
        keep_box(y, keep)
        cv.text((cols["buy"], y + 8), buy, 20, "gold", anchor="rs")
        money_text(cv, cols["price"], y + 8, price, size=20)
        cv.hline(R0, R1, y + 38, "line")
        y += 80
    cv.rrect((R0, y - 22, R0 + 560, y + 22), 8, "line2", width=2)
    cv.icon("Search32", R0 + 14, y - 11, 22, "text3")
    cv.text((R0 + 48, y + 7), "Ajouter un objet", 19, "text3")

    # suggéré : composants des sorts connus du perso
    y += 84
    cv.label((R0, y), "Suggéré · paladin")
    cv.text((R1, y + 2), "1 refusée · revoir", 17, "text3", anchor="rs")
    cv.hline(R0, R1, y + 18)
    y += 70
    _item(cv, R0, y, "Q1")
    cv.text((R0 + 52, y + 2), "Symbole des rois", 21, "text2")
    cv.text((R0 + 52, y + 26), "Bénédictions supérieures · connues depuis le niv. 52", 16, "text3")
    cv.text((cols["has"], y + 8), "0", 20, "text3", anchor="rs")
    keep_box(y, "100", dim=True)
    # Ajouter (accent) et Non
    ax1 = cols["price"]
    cv.rrect((ax1 - 250, y - 22, ax1 - 120, y + 22), 8, "accent", width=2)
    cv.text((ax1 - 185, y + 7), "Ajouter", 19, "accent", anchor="ms")
    cv.rrect((ax1 - 104, y - 22, ax1, y + 22), 8, "line2", width=2)
    cv.text((ax1 - 52, y + 7), "Non", 19, "text2", anchor="ms")
    cv.hline(R0, R1, y + 38, "line")

    y += 90
    cv.label((R0, y + 8), "Total à acheter")
    money_text(cv, R1, y + 10, [("3", "gold"), ("25", "silver")], size=21, color="gold")

    # réglages
    ys = 1120
    cv.hline(R0, R1, ys - 40)
    for i, (t, sub, on) in enumerate((("Acheter tout seul à l'ouverture d'un marchand", "sinon : bouton « Acheter » du panneau", True),
                                      ("Ne jamais dépenser plus de", "par passage chez un marchand", None))):
        y = ys + i * 84
        cv.text((R0, y), t, 21, "text")
        cv.text((R0, y + 28), sub, 16, "text3")
        if on is not None:
            cv.switch(R1, y - 6, on)
        else:
            cv.slider(R1 - 520, R1 - 150, y - 4, 0.2, "5 po")
    return cv.img


def mockup_merchant_sell():
    """Module Marchand, onglet « Vente » (idée 6 de la ROADMAP) : vendre les objets gris et ceux marqués « à vendre »
    (clic droit dans l'Inventaire d'Hydre, ou glissés ici), sauf ceux de la liste « à garder ». Le total gagné est
    noté et repris au Trésor. Persos inventés."""
    cv = Canvas()
    _merchant_frame(cv, "Vente")
    L0, L1 = CX0, CX0 + 760
    toggles = [("Vendre les objets gris", "qualité médiocre, à l'ouverture d'un marchand", True),
               ("Vendre aussi les objets marqués « à vendre »", "liste à droite", True),
               ("Vendre tout seul", "sinon : bouton « Vendre » du panneau", True)]
    y = 352
    for t, sub, on in toggles:
        cv.text((L0, y), t, 21, "text")
        cv.text((L0, y + 28), sub, 16, "text3")
        cv.switch(L1, y - 6, on)
        cv.hline(L0, L1, y + 50, "line")
        y += 92
    # gagné
    y += 40
    cv.label((L0, y), "Gagné · 30 j")
    cv.text((L0, y + 62), "+14", 44, "gain", "Light")
    gx = int(L0 + cv.width("+14", 44, "Light") + 12)
    cv.coin(gx + 14, int(y + 62 - 44 * 0.33), 11, "gold")
    cv.text((L0, y + 96), "312 objets vendus · repris au Trésor", 18, "text2")
    # par perso
    y += 160
    cv.label((L0, y), "Personnage")
    cv.label((L1, y), "30 j", right=True)
    cv.hline(L0, L1, y + 18)
    y += 62
    for cls, name, parts in (("HUNTER", "Sauge Vivace", [("6", "gold"), ("12", "silver")]),
                             ("ROGUE", "Lune Furtive", [("4", "gold"), ("80", "silver")]),
                             ("MAGE", "Basile Givre", [("3", "gold"), ("8", "silver")])):
        cv.rrect((L0, y - 16, L0 + 32, y + 16), 7, "tile")
        cv.rrect((L0, y - 16, L0 + 32, y + 16), 7, cls, width=2)
        cv.text((L0 + 48, y + 8), name, 20, cls)
        money_text(cv, L1, y + 8, parts, size=20, color="gain")
        y += 56

    # listes : à vendre, à garder
    R0, R1 = L1 + 110, CX1
    for title, count, items, y in (("À vendre", "4 objets", [("Q2", "Bottes de la Main noire", "équipement que personne ne porte"),
                                                             ("Q1", "Écaille de murloc", "plus de 20 sur le compte"),
                                                             ("Q1", "Gelée de limon", ""),
                                                             ("Q2", "Anneau de l'aube", "")], 342),
                                   ("Jamais vendre", "2 objets", [("Q0", "Os de raptor fêlé", "gris, mais gardé (quête)"),
                                                                  ("Q1", "Lin brut", "")], 862)):
        cv.label((R0, y), title)
        cv.text((R1, y + 2), count, 18, "text3", anchor="rs")
        cv.hline(R0, R1, y + 18)
        yy = y + 66
        for q, name, why in items:
            _item(cv, R0, yy, q, 32)
            cv.text((R0 + 48, yy + 8 if not why else yy + 1), name, 20, q)
            if why:
                cv.text((R0 + 48, yy + 25), why, 15, "text3")
            cv.text((R1, yy + 7), "retirer", 16, "text3", anchor="rs")
            cv.hline(R0, R1, yy + 30, "line")
            yy += 64
        cv.rrect((R0, yy - 18, R0 + 400, yy + 20), 8, "line2", width=2)
        cv.icon("Search32", R0 + 12, yy - 10, 20, "text3")
        cv.text((R0 + 42, yy + 7), "Ajouter un objet", 18, "text3")
    return cv.img


def mockup_merchant_panel():
    """Module Marchand : panneau d'Hydre collé à la fenêtre du marchand du jeu (jamais modifiée), fermé avec elle.
    En haut ce qui sera vendu (gris, objets « à vendre »), puis ce qui sera acheté (réassort du perso, seulement ce
    que ce marchand vend ; le reste : chez qui le trouver), le bilan et les deux boutons (réglés « tout seuls » : fait
    à l'ouverture, le panneau montre ce qui a été fait). Persos inventés."""
    cv = Canvas()
    img_w, img_h = 1320, 1060
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.d.rectangle((20, 60, 460, 1000), fill=(46, 38, 30), outline=(110, 90, 60), width=4)
    cv.text((240, 120), "Marchand", 26, "#c8b48a", anchor="ms")
    cv.text((240, 160), "(fenêtre du jeu)", 18, "#8a7a5a", anchor="ms")
    X0, Y0, X1, Y1 = 480, 60, 1280, 1000
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 28, Y0 + 26, 40)
    cv.label((X0 + 84, Y0 + 54), "Hydre · chez ce marchand", 17)
    cv.text((X0 + 28, Y0 + 116), "Sauge Vivace", 22, "HUNTER")
    cv.text((X1 - 28, Y0 + 116), "Fournitures générales", 18, "text2", anchor="rs")
    cv.hline(X0 + 28, X1 - 28, Y0 + 140)

    def row(y, q, name, cnt, parts, color="text", sub=None, money_color="text"):
        _item(cv, X0 + 28, y, q, 32)
        cv.text((X0 + 76, y + (1 if sub else 8)), name, 20, color)
        if sub:
            cv.text((X0 + 76, y + 25), sub, 15, "text3")
        cv.text((X0 + 560, y + 8), cnt, 20, "text2", anchor="rs")
        if parts:
            money_text(cv, X1 - 28, y + 8, parts, size=20, color=money_color)

    y = Y0 + 196
    cv.label((X0 + 28, y), "À vendre")
    cv.text((X1 - 28, y + 2), "7 objets", 17, "text3", anchor="rs")
    cv.hline(X0 + 28, X1 - 28, y + 18)
    y += 64
    for q, name, cnt, parts, sub in (("Q0", "Peau de loup déchirée", "×5", [("45", "copper")], None),
                                     ("Q0", "Croc ébréché", "×2", [("18", "copper")], None),
                                     ("Q2", "Bottes de la Main noire", "×1", [("1", "gold"), ("2", "silver")], "marqué « à vendre »")):
        row(y, q, name, cnt, parts, color=q, sub=sub, money_color="gain")
        y += 56
    y += 20
    cv.label((X0 + 28, y), "À acheter")
    cv.text((X1 - 28, y + 2), "réassort", 17, "text3", anchor="rs")
    cv.hline(X0 + 28, X1 - 28, y + 18)
    y += 64
    row(y, "Q1", "Flèche acérée", "×154", [("15", "silver"), ("40", "copper")], sub="46 sur 200")
    y += 70
    cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "tile")
    cv.rrect((X0 + 28, y - 16, X0 + 60, y + 16), 7, "line2", width=2)
    cv.text((X0 + 76, y + 1), "Viande de sanglier épicée", 20, "text3")
    cv.text((X0 + 76, y + 25), "pas ici · vendue par l'aubergiste (Refuge de l'Ornière)", 15, "text3")
    cv.text((X0 + 560, y + 8), "×12", 20, "text3", anchor="rs")
    y += 66
    cv.hline(X0 + 28, X1 - 28, y)
    cv.label((X0 + 28, y + 44), "Vente")
    money_text(cv, X1 - 28, y + 46, [("1", "gold"), ("2", "silver"), ("63", "copper")], size=21, color="gain")
    cv.label((X0 + 28, y + 88), "Achat")
    money_text(cv, X1 - 28, y + 90, [("15", "silver"), ("40", "copper")], size=21, color="loss")
    cv.label((X0 + 28, y + 132), "Place dans les sacs")
    cv.text((X1 - 28, y + 134), "7 cases libérées · 1 à prendre", 21, "text2", anchor="rs")
    by = y + 210
    mid = (X0 + X1) / 2
    cv.rrect((X0 + 28, by - 30, mid - 10, by + 30), 10, "accent", width=2)
    cv.text(((X0 + 28 + mid - 10) / 2, by), "Vendre", 22, "accent", anchor="mm")
    cv.rrect((mid + 10, by - 30, X1 - 28, by + 30), 10, "accent", width=2)
    cv.text(((mid + 10 + X1 - 28) / 2, by), "Acheter", 22, "accent", anchor="mm")
    return cv.img


def mockup_sell_list():
    """Idée 20 (07/12/2026, choix A) : liste « à vendre » dans le noyau, remplie par tous les modules, vendue par
    Marchand. À gauche, le panneau Désenchanter : Maj + clic droit sur un objet le met « à vendre » (il quitte le
    panneau) ; en bas, les objets des sacs qui ne peuvent pas être désenchantés, mis à vendre d'un clic. À droite, le
    panneau Marchand : l'objet arrive dans « À vendre », avec d'où il vient. Marchand coupé : ni la ligne du bas ni
    le Maj + clic droit (l'infobulle ne le propose pas). Persos inventés."""
    cv = Canvas()
    img_w, img_h = 1400, 860
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    # --- panneau Désenchanter (près des sacs)
    X0, Y0, X1 = 40, 60, 460
    items = ["Q2", "Q2", "Q3", "Q2"]
    S, G, per = 64, 14, 5
    Y1 = Y0 + 84 + (S + G) + 196
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 20, Y0 + 20, 28)
    cv.label((X0 + 60, Y0 + 40), "Désenchanter · %d" % len(items), 15)
    cv.text((X1 - 20, Y0 + 40), "Ench. 76", 16, "text3", anchor="rs")
    cv.hline(X0 + 20, X1 - 20, Y0 + 62)
    gx = X0 + (X1 - X0 - (per * S + (per - 1) * G)) // 2
    for k, q in enumerate(items):
        x = gx + k * (S + G)
        y = Y0 + 84
        if k == 2:
            cv.rrect((x - 6, y - 6, x + S + 6, y + S + 6), 12, "hover")
        cv.rrect((x, y, x + S, y + S), 10, "tile")
        cv.rrect((x, y, x + S, y + S), 10, q, width=3)
    # objet tout juste mis à vendre : sa case vide, « à vendre » et une petite pièce
    x = gx + 4 * (S + G)
    y = Y0 + 84
    cv.rrect((x, y, x + S, y + S), 10, "bg")
    cv.rrect((x, y, x + S, y + S), 10, "line2", width=2)
    cv.coin(x + S // 2, y + S // 2 - 6, 9, "gold")
    cv.text((x + S // 2, y + S - 10), "à vendre", 12, "text3", anchor="ms")
    by = Y0 + 84 + S + 52
    cv.rrect((X0 + 20, by - 24, X1 - 20, by + 24), 9, "accent", width=2)
    cv.text(((X0 + X1) / 2, by), "Désenchanter", 18, "accent", anchor="mm")
    # ligne : objets qui ne peuvent pas être désenchantés
    ly = by + 52
    cv.hline(X0 + 20, X1 - 20, ly - 22, "line")
    cv.text((X0 + 20, ly + 6), "2 objets impossibles à désenchanter", 15, "text2")
    cv.text((X1 - 20, ly + 6), "Mettre à vendre", 15, "accent", anchor="rs")
    cv.text((X0 + 20, Y1 - 28), "Proposer aussi les bleus et violets", 15, "text2")
    cv.switch(X1 - 20, Y1 - 36, True, state_text=False)
    # infobulle au survol de la troisième icône
    tx, ty = gx + 2 * (S + G) - 60, Y1 + 16
    tw, th = 400, 196
    cv.d.rectangle((tx, ty, tx + tw, ty + th), fill=rgb("bg"), outline=(105, 107, 114), width=2)
    cv.text((tx + 16, ty + 32), "Cape de l'aigle", 19, "Q3")
    cv.text((tx + 16, ty + 58), "(infobulle du jeu)", 14, "text3")
    cv.hline(tx + 16, tx + tw - 16, ty + 76)
    cv.text((tx + 16, ty + 104), "Clic : la choisir.", 15, "text2")
    cv.text((tx + 16, ty + 130), "Clic droit : à garder.", 15, "text2")
    cv.text((tx + 16, ty + 156), "Maj + clic droit : à vendre (chez un marchand).", 15, "gold")
    cv.text((tx + 16, ty + 182), "Liste dans Marchand, onglet Vente.", 14, "text3")
    # --- panneau Marchand (collé au marchand du jeu)
    M0, MY0, M1, MY1 = 560, 60, 1360, 760
    cv.d.rectangle((M0, MY0, M1, MY1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(M0 + 28, MY0 + 26, 40)
    cv.label((M0 + 84, MY0 + 54), "Hydre · chez ce marchand", 17)
    cv.text((M0 + 28, MY0 + 116), "Sauge Vivace", 22, "HUNTER")
    cv.text((M1 - 28, MY0 + 116), "Fournitures générales", 18, "text2", anchor="rs")
    cv.hline(M0 + 28, M1 - 28, MY0 + 140)
    y = MY0 + 196
    cv.label((M0 + 28, y), "À vendre")
    cv.text((M1 - 28, y + 2), "4 objets", 17, "text3", anchor="rs")
    cv.hline(M0 + 28, M1 - 28, y + 18)
    y += 64
    rows = (("Q0", "Peau de loup déchirée", "×5", [("45", "copper")], None, False),
            ("Q2", "Gants du chasseur", "×1", [("38", "silver")], "à vendre · depuis Désenchanter", True),
            ("Q1", "Baguette d'ébène", "×1", [("12", "silver")], "à vendre · ne peut pas être désenchanté", True),
            ("Q1", "Talisman fêlé", "×1", [("9", "silver")], "à vendre · ne peut pas être désenchanté", True))
    for q, name, cnt, parts, sub, new in rows:
        if new and name == "Gants du chasseur":
            cv.d.rectangle((M0 + 10, y - 22, M0 + 13, y + 22), fill=rgb("accent"))
        _item(cv, M0 + 28, y, q, 32)
        cv.text((M0 + 76, y + (1 if sub else 8)), name, 20, q)
        if sub:
            cv.text((M0 + 76, y + 25), sub, 15, "text3")
        cv.text((M0 + 560, y + 8), cnt, 20, "text2", anchor="rs")
        money_text(cv, M1 - 28, y + 8, parts, size=20, color="gain")
        y += 58
    y += 10
    cv.hline(M0 + 28, M1 - 28, y)
    cv.label((M0 + 28, y + 44), "Vente")
    money_text(cv, M1 - 28, y + 46, [("59", "silver"), ("45", "copper")], size=21, color="gain")
    by = y + 110
    cv.rrect((M0 + 28, by - 30, M1 - 28, by + 30), 10, "accent", width=2)
    cv.text(((M0 + M1) / 2, by), "Vendre", 22, "accent", anchor="mm")
    cv.text((M0 + 28, MY1 + 36), "(panneau Marchand, déjà validé : seule la provenance des objets est nouvelle)", 16,
            "text3")
    return cv.img


def mockup_macros(multi=False, library=None):
    """Idée 19 (07/12/2026, choix du joueur) : module Macros, rubrique « Macros » dans la section Interface. Macros du
    perso (18 au plus), créées par « sort + cibles » : un sort du grimoire à gauche, les cibles dans l'ordre au milieu
    (survol, cible, focus, soi-même ; ami ou ennemi selon le sort), aperçu de la macro, nom, « Créer la macro » (icône
    du sort, hors combat). À droite, les macros créées par Hydre : modifier, supprimer ; le joueur les pose lui-même sur
    ses barres. Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Macros", footer="9 persos", ingame=("PRIEST", "Tilleul Doux", "niv. 42 · Tanaris · depuis 1 h 10"),
          stats=[(1300, "Trésor · 7 j", "164", "+18 po", "gain"),
                 (1640, "Cette semaine", "11 h 05", "de jeu, 6 perso(s)", "text2"),
                 (1940, "Repos plein", "2 / 6", "Lise dans 6 h", "accent")],
          spark=[0.2, 0.25, 0.3, 0.3, 0.45, 0.5, 0.62],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True), ("Marchand", True)],
                [("Quêtes", True), ("LFG", True)],
                [("Micro-menu", True), ("Curseur", True), ("Buffs et auras", True), ("Macros", True)]])
    cv.label((150, 158), "v0.7.95" if library else "v0.7.81", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    cv.text((CX0, 296), "Macros", 26, "text")
    cv.text((CX0 + cv.width("Macros", 26) + 16, 296), "de Tilleul Doux · 16 / 18" if library else "de Tilleul Doux · 7 / 18",
            20, "text3")

    # --- gauche : sorts du grimoire
    A0, A1 = CX0, CX0 + 440
    cv.label((A0, 366), "Sorts")
    cv.text((A1, 368), "Prêtre · 24", 18, "text3", anchor="rs")
    cv.hline(A0, A1, 384)
    cv.rrect((A0, 404, A1, 448), 8, "tile")
    cv.rrect((A0, 404, A1, 448), 8, "line2", width=2)
    cv.icon("Search32", A0 + 12, 414, 22, "text3")
    cv.text((A0 + 44, 434), "Rechercher un sort", 18, "text3")
    spells = [("Soins rapides", "rang 7 · ami", True), ("Rénovation", "rang 8 · ami", False),
              ("Mot de pouvoir : Bouclier", "rang 7 · ami", False), ("Soins supérieurs", "rang 2 · ami", False),
              ("Dissipation de la magie", "rang 2 · ami ou ennemi", False), ("Guérison des maladies", "ami", False),
              ("Mot de l'ombre : Douleur", "rang 7 · ennemi", False), ("Châtiment", "rang 7 · ennemi", False),
              ("Cri psychique", "rang 3", False), ("Mot de pouvoir : Robustesse", "rang 5 · ami", False)]
    y = 500
    for name, sub, sel in spells:
        if sel:
            cv.rrect((A0 - 8, y - 26, A1 + 8, y + 26), 8, "hover")
            cv.d.rectangle((A0 - 8, y - 22, A0 - 5, y + 22), fill=rgb("accent"))
        _spell_tile(cv, A0, y, 36, "PRIEST")
        cv.text((A0 + 50, y - 2), name, 19, "white" if sel else "text")
        cv.text((A0 + 50, y + 20), sub, 15, "text3")
        y += 64

    # --- milieu : nouvelle macro
    B0, B1 = A1 + 70, A1 + 70 + 700
    cv.label((B0, 366), "Nouvelle macro")
    cv.hline(B0, B1, 384)
    if multi:
        # plusieurs sorts lancés d'un seul appui (07/12/2026) : Maj + clic dans la liste ajoute un sort
        ens = [("Focalisation intérieure", "sans cible · lancé en premier", False),
               ("Soins rapides", "sort principal · icône de la macro · sur les cibles", True)]
        y = 432
        for name, sub, main in ens:
            _spell_tile(cv, B0, y, 44, "PRIEST")
            cv.text((B0 + 60, y - 2), name, 22, "text")
            cv.text((B0 + 60, y + 22), sub, 16, "text3")
            cv.text((B1 - 150, y + 8), "^", 20, "text2", anchor="ms")
            cv.text((B1 - 118, y + 10), "v", 18, "text2", anchor="ms")
            if not main:
                cv.text((B1, y + 8), "retirer", 16, "text3", anchor="rs")
            cv.hline(B0, B1, y + 34, "line")
            y += 66
        cv.text((B0, y + 6), "+ ajouter un sort", 17, "accent")
        cv.text((B0 + cv.width("+ ajouter un sort", 17) + 14, y + 6), "Maj + clic dans la liste", 15, "text3")
        top, step = 624, 62
    else:
        _spell_tile(cv, B0, 444, 64, "PRIEST")
        cv.text((B0 + 84, 440), "Soins rapides", 26, "text")
        cv.text((B0 + 84, 470), "sort d'ami · le jeu prend toujours ton meilleur rang", 17, "text3")
        top, step = 540, 74
    cv.label((B0, top), "Cibles, dans l'ordre")
    cv.text((B1, top + 2), "la première valable est soignée", 16, "text3", anchor="rs")
    cv.hline(B0, B1, top + 16)
    rows = [("1", "Survol", "l'unité sous la souris, si elle est amie", True),
            ("2", "Cible", "ta cible, si elle est amie", True),
            ("", "Focus", "ta focalisation", False),
            ("3", "Soi-même", "sinon, toi", True)]
    y = top + 64
    for num, name, sub, on in rows:
        cv.text((B0 + 10, y + 8), num or "-", 20, "accent" if on else "text3", anchor="ms")
        cv.text((B0 + 44, y), name, 21, "text" if on else "text3")
        cv.text((B0 + 44, y + 24), sub, 16, "text3")
        # flèches pour changer l'ordre
        cv.text((B1 - 150, y + 10), "^", 20, "text2" if on else "line2", anchor="ms")
        cv.text((B1 - 118, y + 12), "v", 18, "text2" if on else "line2", anchor="ms")
        cv.switch(B1, y + 4, on, state_text=False)
        cv.hline(B0, B1, y + 42, "line")
        y += step
    cv.label((B0, y + 30 - (74 - step)), "Aperçu")
    y -= 74 - step
    cv.hline(B0, B1, y + 46)
    by = y + 66
    lines = ["#showtooltip Soins rapides", "/cast Focalisation intérieure"] if multi else ["#showtooltip"]
    lines.append("/cast [@mouseover,help,nodead][help,nodead][@player] Soins rapides")
    bh = 28 + 34 * len(lines)
    cv.rrect((B0, by, B1, by + bh), 8, "tile")
    cv.rrect((B0, by, B1, by + bh), 8, "line2", width=2)
    for i, ln in enumerate(lines):
        cv.text((B0 + 18, by + 36 + 34 * i), ln, 18 if i == 0 else 17, "text2" if i == 0 else "text")
    ny = by + bh + 54
    cv.text((B0, ny), "Nom", 21, "text")
    cv.rrect((B0 + 110, ny - 30, B0 + 470, ny + 14), 8, "tile")
    cv.rrect((B0 + 110, ny - 30, B0 + 470, ny + 14), 8, "line2", width=2)
    cv.text((B0 + 126, ny - 1), "Focus soins" if multi else "Soins survol", 19, "text")
    cv.text((B0 + 486, ny - 1), "14 lettres au plus", 15, "text3")
    cv.button(B1, ny + 74, "Créer la macro", True)

    # --- droite : macros créées par Hydre
    C0, C1 = B1 + 70, CX1
    if library:
        _macros_library(cv, C0, C1, library)
        return cv.img
    cv.label((C0, 366), "Créées par Hydre")
    cv.text((C1, 368), "3", 18, "text3", anchor="rs")
    cv.hline(C0, C1, 384)
    made = [("Bouclier survol", "survol » cible » soi"),
            ("Dissip survol", "survol » cible"),
            ("Douleur focus", "focus » cible")]
    y = 440
    for name, how in made:
        _spell_tile(cv, C0, y, 36, "PRIEST")
        cv.text((C0 + 50, y - 2), name, 19, "text")
        cv.text((C0 + 50, y + 20), how, 15, "text3")
        cv.text((C1, y - 2), "modifier", 15, "accent", anchor="rs")
        cv.text((C1, y + 20), "supprimer", 15, "text3", anchor="rs")
        cv.hline(C0, C1, y + 36, "line")
        y += 70
    return cv.img


MAC_LIB = [("Bouclier survol", "survol » cible » soi", True), ("Soins survol", "survol » cible » soi", True),
           ("Rénov survol", "survol » cible » soi", True), ("Dissip survol", "survol » cible", True),
           ("Douleur focus", "focus » cible", True), ("Châtiment cible", "cible · attaque auto", True),
           ("Focus soins", "2 sorts · survol » soi", True), ("Robu groupe", "cible » soi", True),
           ("Guérison survol", "survol » cible » soi", True),
           ("Cri psy", "sans cible", False), ("Soins sup survol", "survol » cible » soi", False),
           ("Lévitation", "cible » soi", False), ("Mot de l'ombre", "focus » cible", False),
           ("Résurrection", "cible", False)]


def _checkbox(cv, x, cy, on, enabled=True):
    box = (x, cy - 12, x + 24, cy + 12)
    if on:
        cv.rrect(box, 6, "accent")
        cv.icon("Check32", x + 3, cy - 9, 18, "bg")
    else:
        cv.rrect(box, 6, "tile")
        cv.rrect(box, 6, "line2" if enabled else "line", width=2)


def _macros_library(cv, C0, C1, variant):
    """Plus de 12 macros créées par Hydre (08/12/2026, demande du joueur) : Hydre les garde toutes ; une case à cocher
    choisit celles qui sont dans le jeu (macros du perso, 18 places moins ses autres macros). Décochée : retirée du jeu
    (et donc de ses barres), gardée dans Hydre ; recochée : recréée. A : une seule liste, case devant chaque macro ;
    B : deux groupes, « Dans le jeu » puis « Gardées dans Hydre ». La molette fait défiler."""
    ingame = [m for m in MAC_LIB if m[2]]
    kept = [m for m in MAC_LIB if not m[2]]
    places = 11  # 18 places du perso moins ses 7 autres macros
    cv.label((C0, 366), "Créées par Hydre")
    cv.text((C1, 368), f"{len(MAC_LIB)} · {len(ingame)} en jeu", 18, "text3", anchor="rs")
    cv.hline(C0, C1, 384)

    def line(y, name, how, on, box=True, link=None):
        if box:
            _checkbox(cv, C0, y + 6, on)
            x = C0 + 40
        else:
            x = C0
        _spell_tile(cv, x, y + 6, 32, "PRIEST")
        if not on:
            cv.shape((x, y - 10, x + 32, y + 22), lambda d, w, h: d.rectangle((0, 0, w, h), fill=255), "bg", alpha=120)
        cv.text((x + 44, y + 2), name, 18, "text" if on else "text2")
        cv.text((x + 44, y + 22), how, 14, "text3")
        if link:
            cv.text((C1, y + 2), link[0], 15, link[1], anchor="rs")
            cv.text((C1, y + 22), "modifier", 14, "text3", anchor="rs")
        else:
            cv.text((C1, y + 2), "modifier", 15, "accent" if on else "text2", anchor="rs")
            cv.text((C1, y + 22), "supprimer", 14, "text3", anchor="rs")
        cv.hline(C0, C1, y + 36, "line")

    if variant == "a":
        cv.text((C0, 412), "Dans le jeu", 16, "text2")
        cv.text((C0 + cv.width("Dans le jeu", 16) + 10, 412), f"{len(ingame)} / {places} places", 16, "accent")
        cv.text((C1, 412), "décochée : gardée dans Hydre", 14, "text3", anchor="rs")
        y = 450
        for name, how, on in MAC_LIB[:12]:
            line(y, name, how, on)
            y += 56
        cv.text((C0 + (C1 - C0) // 2, y + 6), "molette · 2 de plus", 14, "text3", anchor="ms")
    else:
        cv.label((C0, 418), "Dans le jeu", size=15)
        cv.text((C1, 418), f"{len(ingame)} / {places} places", 16, "accent", anchor="rs")
        y = 456
        for name, how, on in ingame[:7]:
            line(y, name, how, on, box=False, link=("retirer", "text2"))
            y += 56
        cv.text((C0 + (C1 - C0) // 2, y + 4), "molette · 2 de plus", 14, "text3", anchor="ms")
        y += 40
        cv.label((C0, y), "Gardées dans Hydre", size=15)
        cv.text((C1, y), str(len(kept)), 16, "text3", anchor="rs")
        y += 38
        for name, how, on in kept[:4]:
            line(y, name, how, on, box=False, link=("mettre en jeu", "accent"))
            y += 56
    # infobulle de la case (A) ou de « retirer » (B)
    tx, ty = C0 - 360, 830 if variant == "a" else 560
    cv.rrect((tx, ty, tx + 340, ty + 150), 10, "bg")
    cv.rrect((tx, ty, tx + 340, ty + 150), 10, "label", width=2)
    cv.text((tx + 18, ty + 34), "Cri psy" if variant == "a" else "Retirer du jeu", 19, "text")
    tip = (["Cochée : dans le jeu, à poser sur", "tes barres. Décochée : retirée du jeu",
            "et des barres, gardée dans Hydre.", "11 places : 18 moins tes 7 autres."] if variant == "a" else
           ["La macro quitte le jeu et tes barres ;", "Hydre la garde. « mettre en jeu » la",
            "recrée (à reposer sur tes barres).", "11 places : 18 moins tes 7 autres."])
    for i, ln in enumerate(tip):
        cv.text((tx + 18, ty + 66 + 22 * i), ln, 15, "text2")


def mockup_macros_improve():
    """Macros (07/12/2026, demande du joueur : « améliorer les macros ») : retoucher les macros du perso qu'Hydre n'a pas
    créées. À droite, sous « Créées par Hydre », les autres macros du perso, avec le nombre d'idées ; « améliorer »
    ouvre au milieu le texte actuel, les propositions (interrupteurs) et le texte après. Le nom et l'icône restent.
    Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Macros", footer="9 persos", ingame=("WARRIOR", "Brise Roc", "niv. 38 · Les Paluns · depuis 25 min"),
          stats=[(1300, "Trésor · 7 j", "86", "+9 po", "gain"),
                 (1640, "Cette semaine", "11 h 05", "de jeu, 6 perso(s)", "text2"),
                 (1940, "Repos plein", "2 / 6", "Lise dans 6 h", "accent")],
          spark=[0.2, 0.25, 0.3, 0.3, 0.45, 0.5, 0.62],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True), ("Marchand", True)],
                [("Quêtes", True), ("LFG", True)],
                [("Micro-menu", True), ("Curseur", True), ("Buffs et auras", True), ("Macros", True)]])
    cv.label((150, 158), "v0.7.87", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    cv.text((CX0, 296), "Macros", 26, "text")
    cv.text((CX0 + cv.width("Macros", 26) + 16, 296), "de Brise Roc · 9 / 18", 20, "text3")

    # --- gauche : sorts du grimoire (inchangé)
    A0, A1 = CX0, CX0 + 440
    cv.label((A0, 366), "Sorts")
    cv.text((A1, 368), "Guerrier · 31", 18, "text3", anchor="rs")
    cv.hline(A0, A1, 384)
    cv.rrect((A0, 404, A1, 448), 8, "tile")
    cv.rrect((A0, 404, A1, 448), 8, "line2", width=2)
    cv.icon("Search32", A0 + 12, 414, 22, "text3")
    cv.text((A0 + 44, 434), "Rechercher un sort", 18, "text3")
    spells = [("Charge", "rang 2 · ennemi"), ("Coup de tonnerre", "rang 4"), ("Cri de guerre", "rang 4"),
              ("Exécution", "rang 3 · ennemi"), ("Frappe héroïque", "rang 6 · ennemi"), ("Fulgurance", "rang 3"),
              ("Interception", "ennemi"), ("Moulinet", ""), ("Pourfendre", "rang 5 · ennemi"),
              ("Provocation", "ennemi")]
    y = 500
    for name, sub in spells:
        _spell_tile(cv, A0, y, 36, "WARRIOR")
        cv.text((A0 + 50, y - 2), name, 19, "text")
        cv.text((A0 + 50, y + 20), sub, 15, "text3")
        y += 64

    # --- milieu : améliorer une macro
    B0, B1 = A1 + 70, A1 + 70 + 700
    cv.label((B0, 366), "Améliorer")
    cv.hline(B0, B1, 384)
    _spell_tile(cv, B0, 444, 64, "WARRIOR")
    cv.text((B0 + 84, 440), "Charge2", 26, "text")
    cv.text((B0 + 84, 470), "macro du perso · son nom et son icône restent", 17, "text3")
    cv.label((B0, 540), "Maintenant")
    cv.hline(B0, B1, 556)
    cv.rrect((B0, 574, B1, 644), 8, "tile")
    cv.rrect((B0, 574, B1, 644), 8, "line2", width=2)
    cv.text((B0 + 18, 610), "/cast Charge(Rang 2)", 17, "text2")
    cv.text((B0 + 18, 636), "", 17, "text2")
    cv.label((B0, 700), "Propositions")
    cv.text((B1, 702), "3 sur 4 retenues", 16, "text3", anchor="rs")
    cv.hline(B0, B1, 716)
    props = [("Icône et infobulle du sort", "#showtooltip : l'icône suit le sort, avec son temps de recharge", True),
             ("Survol, puis cible", "le sort part sur l'ennemi sous la souris, sinon sur ta cible", True),
             ("Attaque auto", "/startattack : tu frappes aussi avec ton arme", True),
             ("Meilleur rang", "sans « (Rang 2) », le jeu prend toujours ton meilleur rang", False)]
    y = 760
    for title, sub, on in props:
        cv.text((B0, y), title, 21, "text" if on else "text3")
        cv.text((B0, y + 24), sub, 16, "text3")
        cv.switch(B1, y + 4, on, state_text=False)
        cv.hline(B0, B1, y + 42, "line")
        y += 70
    cv.label((B0, y + 26), "Après")
    cv.hline(B0, B1, y + 42)
    by = y + 60
    lines = [("#showtooltip", "gain"), ("/startattack [@mouseover,harm,nodead][harm,nodead]", "gain"),
             ("/cast [@mouseover,harm,nodead][harm,nodead] Charge(Rang 2)", "text")]
    bh = 28 + 32 * len(lines)
    cv.rrect((B0, by, B1, by + bh), 8, "tile")
    cv.rrect((B0, by, B1, by + bh), 8, "line2", width=2)
    for i, (ln, col) in enumerate(lines):
        cv.text((B0 + 18, by + 36 + 32 * i), ln, 17, col)
    cv.button(B1, by + bh + 58, "Enregistrer", True)
    cv.text((B1 - 210, by + bh + 64), "annuler", 16, "text3", anchor="rs")

    # --- droite : créées par Hydre, puis les autres macros du perso
    C0, C1 = B1 + 70, CX1
    cv.label((C0, 366), "Créées par Hydre")
    cv.text((C1, 368), "2", 18, "text3", anchor="rs")
    cv.hline(C0, C1, 384)
    y = 440
    for name, how in [("Frappe survol", "survol » cible"), ("Provoc focus", "focus » cible")]:
        _spell_tile(cv, C0, y, 36, "WARRIOR")
        cv.text((C0 + 50, y - 2), name, 19, "text")
        cv.text((C0 + 50, y + 20), how, 15, "text3")
        cv.text((C1, y - 2), "modifier", 15, "accent", anchor="rs")
        cv.text((C1, y + 20), "supprimer", 15, "text3", anchor="rs")
        cv.hline(C0, C1, y + 36, "line")
        y += 70
    cv.label((C0, y + 30), "Autres macros")
    cv.text((C1, y + 32), "7", 18, "text3", anchor="rs")
    cv.hline(C0, C1, y + 48)
    y += 104
    others = [("Charge2", "4 idées", True), ("Monture", "rien à améliorer", False), ("Exec", "2 idées", False),
              ("Pansement", "1 idée", False), ("Assist", "rien à améliorer", False)]
    for name, ideas, sel in others:
        if sel:
            cv.rrect((C0 - 8, y - 30, C1 + 8, y + 32), 8, "hover")
            cv.d.rectangle((C0 - 8, y - 26, C0 - 5, y + 28), fill=rgb("accent"))
        _spell_tile(cv, C0, y, 36, "WARRIOR")
        cv.text((C0 + 50, y - 2), name, 19, "white" if sel else "text")
        cv.text((C0 + 50, y + 20), ideas, 15, "text3")
        if ideas != "rien à améliorer":
            cv.text((C1, y + 8), "améliorer", 15, "accent", anchor="rs")
        cv.hline(C0, C1, y + 36, "line")
        y += 70
    return cv.img


# --------------------------------------------------------------------------- cercle autour du curseur (idée 13)
def _ring(cv, cx, cy, r, width, color, alpha=255, style="ring"):
    """Cercle autour du curseur, dessiné en transparence ; style : ring (anneau), dot (anneau + point), halo."""
    k = 4
    size = int((r + width + 30) * 2)
    layer = Image.new("L", (size * k, size * k), 0)
    d = ImageDraw.Draw(layer)
    c = size * k / 2
    if style == "halo":
        for i in range(24, 0, -1):
            rr = r * k * i / 24
            d.ellipse((c - rr, c - rr, c + rr, c + rr), fill=int(alpha * (1 - i / 24) ** 0.6 * 0.9))
    else:
        R, w = r * k, width * k
        d.ellipse((c - R, c - R, c + R, c + R), outline=alpha, width=int(w))
        if style == "dot":
            rr = width * 1.3 * k
            d.ellipse((c - rr, c - rr, c + rr, c + rr), fill=alpha)
    layer = layer.resize((size, size), Image.LANCZOS)
    cv.img.paste(Image.new("RGB", (size, size), rgb(color)), (int(cx - size / 2), int(cy - size / 2)), layer)


def _arrow(cv, x, y, s=1.0):
    """Flèche de souris (pointe en x, y)."""
    pts = [(0, 0), (0, 34), (9, 26), (15, 40), (21, 37), (15, 24), (27, 24)]
    poly = [(x + px * s, y + py * s) for px, py in pts]
    cv.d.polygon(poly, fill=rgb("white"), outline=(20, 20, 20))
    cv.d.line(poly + [poly[0]], fill=(20, 20, 20), width=2)


def _trail(cv, cx, cy, color, style, n=10):
    """Traînée : petits ronds qui s'estompent et rétrécissent derrière le cercle (la souris vient du bas à gauche)."""
    import math as _m
    for i in range(n, 0, -1):
        t = i / n
        x = cx - 210 * t
        y = cy + 40 * _m.sin(t * 3.1) + 30 * t
        a = int(210 * (1 - t) ** 1.3) + 20
        r = 5 + 9 * (1 - t)
        if style == "halo":
            _ring(cv, x, y, r * 1.8, 2, color, alpha=a, style="halo")
        else:
            _ring(cv, x, y, r * 0.55, r * 0.55, color, alpha=a, style="dot")


def mockup_cursor_ring(trail=False):
    """Idée 13 (04/12/2026) : cercle autour du curseur pour ne plus perdre la souris. Rubrique « Curseur » du module
    Interface, sous Micro-menu. Couleur de classe par défaut ; turquoise d'Hydre proposé (demande du joueur). Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Curseur", footer="9 persos",
          ingame=("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 42 min"),
          stats=[
              (1300, "Trésor · 7 j", "22", "+1 po 40 pa", "gain"),
              (1640, "Cette semaine", "7 h 45", "de jeu, 4 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 4", "Bière dans 5 j 7 h", "accent"),
          ],
          spark=[0.1, 0.15, 0.15, 0.3, 0.45, 0.5, 0.6],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True), ("Marchand", True)],
                [("Quêtes", True)],
                [("Micro-menu", True), ("Curseur", True)]])
    cv.label((150, 158), "v0.7.45", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    cv.text((CX0, 296), "Curseur", 26, "text")
    cv.text((CX0 + cv.width("Curseur", 26) + 16, 296), "un cercle autour de la souris, pour ne plus la perdre", 20,
            "text2")
    # aperçu : un bout de jeu, la souris et son cercle (couleur de classe du perso en jeu : paladin)
    cv.label((CX0, 370), "Aperçu")
    cv.label((CX1, 370), "suit la souris · au-dessus de tout", right=True)
    cv.hline(CX0, CX1, 388)
    y0, y1 = 410, 640
    cv.rrect((CX0, y0, CX1, y1), 12, "#282e28")
    for x in range(CX0 + 20, CX1, 48):
        cv.d.line((x, y0 + 4, x, y1 - 4), fill=(50, 56, 50), width=1)
    for y in range(y0 + 20, y1, 48):
        cv.d.line((CX0 + 4, y, CX1 - 4, y), fill=(50, 56, 50), width=1)
    # trois styles, côte à côte ; le choisi est encadré
    styles = [("ring", "Anneau", True), ("dot", "Anneau et point", False), ("halo", "Halo doux", False)]
    w = (CX1 - CX0) / 3
    for i, (st, name, chosen) in enumerate(styles):
        cx, cy = CX0 + w * i + w / 2, 512
        if trail:
            _trail(cv, cx, cy, "PALADIN", st)
        _ring(cv, cx, cy, 44, 4, "PALADIN", alpha=200, style=st)
        _arrow(cv, cx, cy)
        if chosen:
            cv.rrect((cx - 150, y0 + 16, cx + 150, y1 - 16), 12, "text", width=2)
        cv.text((cx, y1 - 34), name, 20, "white" if chosen else "text2", anchor="ms")
    # affichage
    LX1 = CX0 + 760
    cv.label((CX0, 720), "Affichage")
    cv.hline(CX0, LX1, 738)
    rows = [("Afficher le cercle", None, True),
            ("Seulement en combat", "coupé : toujours", False),
            ("Grossir quand on secoue la souris", "pour la retrouver d'un coup d'œil", True),
            ("Cacher pendant qu'on tourne la caméra", "clic droit maintenu", True)]
    if trail:
        rows.append(("Traînée", "petits ronds qui s'estompent derrière le cercle", True))
    y = 738
    for title, sub, on in rows:
        if sub:
            cv.text((CX0, y + 46), title, 22, "text")
            cv.text((CX0, y + 76), sub, 18, "text2")
        else:
            cv.text((CX0, y + 58), title, 22, "text")
        cv.switch(LX1, y + 50, on)
        y += 100
        cv.hline(CX0, LX1, y)
    # apparence
    RX0 = CX0 + 940
    cv.label((RX0, 720), "Apparence")
    cv.hline(RX0, CX1, 738)
    cv.text((RX0, 800), "Couleur", 22, "text")
    swatches = [("PALADIN", "classe", True), ("accent", "Hydre", False), ("white", "blanc", False), ("gold", "or", False), ("gain", "vert", False),
                ("loss", "rouge", False), ("WARLOCK", "violet", False)]
    x = CX1 - 7 * 82 + 30
    for color, name, chosen in swatches:
        cv.dot(int(x), 792, 22, color)
        if chosen:
            cv.d.ellipse((x - 30, 762, x + 30, 822), outline=rgb("white"), width=3)
        cv.text((x, 852), name, 16, "text" if chosen else "text3", anchor="ms")
        x += 82
    cv.hline(RX0, CX1, 888)
    sl = [("Taille", "48 px", 0.4), ("Épaisseur", "4 px", 0.3), ("Opacité", "80 %", 0.8)]
    if trail:
        sl.append(("Longueur de la traînée", "10 ronds", 0.45))
    y = 888
    for title, value, frac in sl:
        cv.text((RX0, y + 58), title, 22, "text")
        cv.slider(RX0 + 260, CX1 - 150, y + 50, frac, value)
        y += 100
        cv.hline(RX0, CX1, y)
    return cv.img


def _trail_kind(cv, cx, cy, color, kind, length=200):
    """Types de traînée : dots (ronds), line (trait qui s'affine), sparks (étincelles), comet (comète floue)."""
    import math as _m
    import random as _r
    rnd = _r.Random(7)

    def path(t):
        return cx - length * t, cy + 22 * _m.sin(t * 3.1) + 6 * t
    if kind == "dots":
        for i in range(10, 0, -1):
            t = i / 10
            x, y = path(t)
            r = 5 + 9 * (1 - t)
            _ring(cv, x, y, r * 0.55, r * 0.55, color, alpha=int(210 * (1 - t) ** 1.3) + 20, style="dot")
    elif kind == "line":
        for i in range(80, 0, -1):
            t = i / 80
            x, y = path(t)
            w = 1 + 5 * (1 - t)
            _ring(cv, x, y, w * 0.5, w * 0.5, color, alpha=int(200 * (1 - t) ** 1.2) + 10, style="dot")
    elif kind == "sparks":
        for i in range(26, 0, -1):
            t = i / 26
            x, y = path(t)
            x += rnd.uniform(-14, 14)
            y += rnd.uniform(-16, 16)
            r = rnd.uniform(1.5, 4) * (1.2 - t)
            _ring(cv, x, y, r, r, "white" if i % 4 == 0 else color, alpha=int(230 * (1 - t)) + 25, style="dot")
    elif kind == "comet":
        for i in range(14, 0, -1):
            t = i / 14
            x, y = path(t)
            _ring(cv, x, y, 10 + 18 * (1 - t), 2, color, alpha=int(160 * (1 - t)) + 15, style="halo")


def _scene_box(cv, y0, y1):
    cv.rrect((CX0, y0, CX1, y1), 12, "#282e28")
    for x in range(CX0 + 20, CX1, 48):
        cv.d.line((x, y0 + 4, x, y1 - 4), fill=(50, 56, 50), width=1)
    for y in range(y0 + 20, y1, 48):
        cv.d.line((CX0 + 4, y, CX1 - 4, y), fill=(50, 56, 50), width=1)


def mockup_cursor_trails():
    """Traînée du curseur (demande du joueur, 04/12/2026) : plusieurs types au choix, sous les styles du cercle."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Curseur", footer="9 persos",
          ingame=("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 42 min"),
          stats=[
              (1300, "Trésor · 7 j", "22", "+1 po 40 pa", "gain"),
              (1640, "Cette semaine", "7 h 45", "de jeu, 4 perso(s)", "text2"),
              (1940, "Repos plein", "1 / 4", "Bière dans 5 j 7 h", "accent"),
          ],
          spark=[0.1, 0.15, 0.15, 0.3, 0.45, 0.5, 0.6],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True), ("Marchand", True)],
                [("Quêtes", True)],
                [("Micro-menu", True), ("Curseur", True)]])
    cv.label((150, 158), "v0.7.46", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    cv.text((CX0, 296), "Curseur", 26, "text")
    cv.text((CX0 + cv.width("Curseur", 26) + 16, 296), "un cercle autour de la souris, pour ne plus la perdre", 20,
            "text2")
    # cercle : trois styles
    cv.label((CX0, 360), "Cercle")
    cv.label((CX1, 360), "suit la souris · au-dessus de tout", right=True)
    cv.hline(CX0, CX1, 378)
    y0, y1 = 394, 554
    _scene_box(cv, y0, y1)
    w = (CX1 - CX0) / 3
    for i, (st, name, chosen) in enumerate([("ring", "Anneau", True), ("dot", "Anneau et point", False),
                                            ("halo", "Halo doux", False)]):
        cx, cy = CX0 + w * i + w / 2, 452
        _ring(cv, cx, cy, 34, 4, "PALADIN", alpha=200, style=st)
        _arrow(cv, cx, cy)
        if chosen:
            cv.rrect((cx - 150, y0 + 12, cx + 150, y1 - 12), 12, "text", width=2)
        cv.text((cx, y1 - 26), name, 20, "white" if chosen else "text2", anchor="ms")
    # traînée : cinq choix (aucune comprise), montrés avec le cercle choisi
    cv.label((CX0, 600), "Traînée")
    cv.label((CX1, 600), "quand la souris bouge · s'efface en une demi-seconde", right=True)
    cv.hline(CX0, CX1, 618)
    y0, y1 = 634, 794
    _scene_box(cv, y0, y1)
    kinds = [("none", "Aucune", False), ("dots", "Ronds", True), ("line", "Trait", False),
             ("sparks", "Étincelles", False), ("comet", "Comète", False)]
    w = (CX1 - CX0) / 5
    for i, (kind, name, chosen) in enumerate(kinds):
        cx, cy = CX0 + w * i + w / 2 + 70, 682
        if kind != "none":
            _trail_kind(cv, cx, cy, "PALADIN", kind, length=180)
        _ring(cv, cx, cy, 26, 3, "PALADIN", alpha=200, style="ring")
        _arrow(cv, cx, cy, 0.75)
        bx = CX0 + w * i + w / 2
        if chosen:
            cv.rrect((bx - 160, y0 + 12, bx + 160, y1 - 12), 12, "text", width=2)
        cv.text((bx, y1 - 26), name, 20, "white" if chosen else "text2", anchor="ms")
    # affichage
    LX1 = CX0 + 760
    cv.label((CX0, 850), "Affichage")
    cv.hline(CX0, LX1, 868)
    rows = [("Afficher le cercle", None, True),
            ("Seulement en combat", "coupé : toujours", False),
            ("Grossir quand on secoue la souris", "pour la retrouver d'un coup d'œil", True),
            ("Cacher pendant qu'on tourne la caméra", "clic droit maintenu", True)]
    y = 868
    for title, sub, on in rows:
        if sub:
            cv.text((CX0, y + 42), title, 22, "text")
            cv.text((CX0, y + 70), sub, 18, "text2")
        else:
            cv.text((CX0, y + 54), title, 22, "text")
        cv.switch(LX1, y + 46, on)
        y += 92
        cv.hline(CX0, LX1, y)
    # apparence
    RX0 = CX0 + 940
    cv.label((RX0, 850), "Apparence")
    cv.hline(RX0, CX1, 868)
    cv.text((RX0, 918), "Couleur", 22, "text")
    swatches = [("PALADIN", "classe", True), ("accent", "Hydre", False), ("white", "blanc", False),
                ("gold", "or", False), ("gain", "vert", False), ("loss", "rouge", False), ("WARLOCK", "violet", False)]
    x = CX1 - 7 * 82 + 30
    for color, name, chosen in swatches:
        cv.dot(int(x), 910, 20, color)
        if chosen:
            cv.d.ellipse((x - 28, 882, x + 28, 938), outline=rgb("white"), width=3)
        cv.text((x, 966), name, 16, "text" if chosen else "text3", anchor="ms")
        x += 82
    cv.hline(RX0, CX1, 988)
    y = 988
    for title, value, frac in [("Taille", "48 px", 0.4), ("Épaisseur", "4 px", 0.3), ("Opacité", "80 %", 0.8),
                               ("Longueur de la traînée", "10 ronds", 0.45)]:
        cv.text((RX0, y + 52), title, 22, "text")
        cv.slider(RX0 + 300, CX1 - 150, y + 44, frac, value)
        y += 80
        cv.hline(RX0, CX1, y)
    return cv.img


# --------------------------------------------------------------------------- recherche de groupe (idée 14)
def _role_icon(cv, cx, cy, role, color, r=11):
    """Rôles : tank = bouclier, soins = croix, dégâts = épée."""
    if role == "tank":
        pts = [(cx - r, cy - r), (cx + r, cy - r), (cx + r, cy + 1), (cx, cy + r + 2), (cx - r, cy + 1)]
        cv.d.polygon(pts, outline=rgb(color))
        cv.d.line(pts + [pts[0]], fill=rgb(color), width=3)
    elif role == "heal":
        cv.d.rectangle((cx - 3, cy - r, cx + 3, cy + r), fill=rgb(color))
        cv.d.rectangle((cx - r, cy - 3, cx + r, cy + 3), fill=rgb(color))
    else:
        cv.d.line((cx - r, cy + r, cx + r, cy - r), fill=rgb(color), width=4)
        cv.d.line((cx - r + 2, cy + r - 9, cx - r + 9, cy + r - 2), fill=rgb(color), width=4)


def _star(cv, cx, cy, r, color, filled=True):
    import math as _m
    pts = []
    for i in range(10):
        a = -_m.pi / 2 + i * _m.pi / 5
        rr = r if i % 2 == 0 else r * 0.45
        pts.append((cx + rr * _m.cos(a), cy + rr * _m.sin(a)))
    if filled:
        cv.d.polygon(pts, fill=rgb(color))
    else:
        cv.d.line(pts + [pts[0]], fill=rgb(color), width=2)


def _cls_tile(cv, x, cy, cls, size=36, dim=False):
    h = size // 2
    cv.rrect((x, cy - h, x + size, cy + h), 8, "tile")
    cv.rrect((x, cy - h, x + size, cy + h), 8, "line2" if dim else cls, width=2)


def _empty_slot(cv, x, cy, role, size=36):
    h = size // 2
    cv.rrect((x, cy - h, x + size, cy + h), 8, "label", width=2)
    _role_icon(cv, x + h, cy, role, "text2", r=8)


def _lfg_card(cv, x0, x1, y, leader, cls, members, slots, note, age, buffs, state, new=False):
    """Carte d'un groupe : chef, membres (classes) et places libres (rôles), annonce, buffs, bouton.
    new : groupe apparu à la dernière recherche (flash : halo de la couleur d'Hydre qui s'éteint, « nouveau »)."""
    dim = state == "full"
    if new:
        for k, a in ((10, 30), (6, 60), (3, 110)):
            cv.rrect((x0 - k, y - k, x1 + k, y + 128 + k), 12 + k, "accent", width=2, alpha=a)
    cv.rrect((x0, y, x1, y + 128), 12, "tile" if not dim else "bg")
    cv.rrect((x0, y, x1, y + 128), 12, "accent" if new else "line2", width=2)
    cv.text((x0 + 24, y + 40), leader, 22, "text3" if dim else cls)
    cv.text((x0 + 30 + cv.width(leader, 22), y + 40), "· chef", 18, "text3")
    cv.text((x1 - 24, y + 40), age, 18, "text3", anchor="rs")
    if new:
        cv.label((x1 - 34 - cv.width(age, 18), y + 38), "nouveau", 15, "accent", right=True)
    x = x0 + 24
    for c in members:
        _cls_tile(cv, x, y + 76, c, 32, dim)
        x += 42
    for role in slots:
        _empty_slot(cv, x, y + 76, role, 32)
        x += 42
    cv.text((x + 14, y + 84), note, 19, "text3" if dim else "text2")
    if buffs:
        cv.text((x0 + 24, y + 116), buffs, 17, "gain")
    if state == "ask":
        cv.button(x1 - 24, y + 96, "Demander", True)
    elif state == "asked":
        cv.button(x1 - 24, y + 96, "Demandé", False)
    else:
        cv.text((x1 - 24, y + 104), "complet", 19, "text3", anchor="rs")


def mockup_lfg(flash=False):
    """Idée 14 (04/12/2026) : recherche de groupe. Idées de WarbandKeeper (Modules/LFG.lua), simplifiées. Rubrique
    « LFG » dans la section de Quêtes (nom choisi par le joueur). Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "LFG", footer="9 persos",
          ingame=("HUNTER", "Sauge Vivace", "niv. 27 · Les Carmines · depuis 40 min"),
          stats=[
              (1300, "Trésor · 7 j", "164", "+18 po", "gain"),
              (1640, "Cette semaine", "11 h 05", "de jeu, 6 perso(s)", "text2"),
              (1940, "Repos plein", "2 / 6", "Lise dans 6 h", "accent"),
          ],
          spark=[0.2, 0.25, 0.3, 0.3, 0.45, 0.5, 0.62],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True), ("Marchand", True)],
                [("Quêtes", True), ("LFG", True)],
                [("Micro-menu", True), ("Curseur", True)]])
    cv.label((150, 158), "v0.7.47", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    # titre, état, Actualiser
    cv.text((CX0, 296), "LFG", 26, "text")
    cv.text((CX0 + cv.width("LFG", 26) + 16, 296), "la recherche de groupe du jeu, vue depuis le perso en jeu", 20,
            "text2")
    bx = cv.button(CX1, 288, "Actualiser", True)
    cv.text((bx - 20, 296), "actualisé à l'instant · 2 nouveaux" if flash else "actualisé il y a 2 min", 18,
            "text3", anchor="rs")
    # je joue / je cherche
    cv.label((CX0, 356), "Je joue")
    x = CX0
    for role, name, on in (("tank", "Tank", False), ("heal", "Soins", False), ("dps", "Dégâts", True)):
        w = cv.width(name, 20) + 70
        cv.rrect((x, 372, x + w, 418), 10, "tile")
        sel = ("accent" if flash else "text") if on else "line2"
        cv.rrect((x, 372, x + w, 418), 10, sel, width=2)
        _role_icon(cv, x + 24, 395, role, ("accent" if flash else "white") if on else "text3", r=9)
        cv.text((x + 46, 403), name, 20, ("accent" if flash else "white") if on else "text3")
        x += w + 12
    LX = CX0 + 560
    cv.label((LX, 356), "Je cherche")
    cv.rrect((LX, 372, LX + 300, 418), 10, "tile")
    cv.rrect((LX, 372, LX + 300, 418), 10, "line2", width=2)
    cv.text((LX + 18, 403), "Donjons", 20, "text")
    cv.d.polygon([(LX + 270, 390), (LX + 284, 390), (LX + 277, 400)], fill=rgb("text2"))
    cv.rrect((LX + 316, 372, LX + 480, 418), 10, "line2", width=2)
    cv.text((LX + 398, 403), "Affiner · 1", 20, "text2", anchor="ms")
    cv.hline(CX0, CX1, 446)
    # colonnes
    L1 = CX0 + 400
    C0, C1 = CX0 + 450, CX0 + 1240
    R0 = CX0 + 1290
    # ---- donjons : échelle par niveau, trait « toi »
    cv.label((CX0, 490), "Donjons")
    cv.label((L1, 490), "groupes", right=True)
    cv.hline(CX0, L1, 506)
    y = 540
    def section(name, color):
        nonlocal y
        cv.label((CX0, y + 14), name, 15, color)
        y += 30
    def dungeon(name, lv, n, sel=False, dim=False):
        nonlocal y
        if sel:
            cv.rrect((CX0 - 12, y - 4, L1 + 8, y + 40), 8, "tile")
        cv.text((CX0, y + 26), name, 20, "white" if sel else ("text3" if dim else "text"))
        cv.text((L1 - 54, y + 26), lv, 17, "text3", anchor="rs")
        if n:
            cv.rrect((L1 - 40, y + 6, L1, y + 34), 14, "gain" if not dim else "label")
            cv.text((L1 - 20, y + 27), str(n), 17, "bg", "Medium", anchor="ms")
        else:
            cv.text((L1 - 20, y + 26), "-", 18, "text3", anchor="ms")
        y += 44
    section("Pour toi", "gain")
    dungeon("Monastère · Cimetière", "26-36", 3, sel=True)
    dungeon("Kraal de Tranchebauge", "25-35", 1)
    dungeon("Monastère · Bibliothèque", "29-39", 2)
    y += 14
    cv.text((CX0, y), "toi · niv. 27", 16, "HUNTER")
    cv.d.line((CX0 + cv.width("toi · niv. 27", 16) + 12, y - 6, L1, y - 6), fill=rgb("HUNTER"), width=2)
    y += 16
    section("Bientôt", "gold")
    dungeon("Monastère · Armurerie", "32-42", 0, dim=True)
    dungeon("Uldaman", "37-45", 1, dim=True)
    y += 8
    section("Trop faciles", "text3")
    dungeon("Mortemines", "17-26", 4, dim=True)
    dungeon("Donjon d'Ombrecroc", "22-30", 1, dim=True)
    # ---- groupes
    cv.label((C0, 490), "Une place pour toi")
    cv.text((C1, 492), "2 groupes cherchent dégâts · Cimetière" + (" · 1 nouveau" if flash else ""), 18, "text2",
            anchor="rs")
    cv.hline(C0, C1, 506)
    _lfg_card(cv, C0, C1, 526, "Brume Ardente", "WARRIOR", ["WARRIOR", "PRIEST"], ["dps", "dps", "dps"],
              "Cimetière rapide, on part dans 5 min", "à l'instant" if flash else "il y a 3 min", "+2 buffs avec toi",
              "ask", new=flash)
    _lfg_card(cv, C0, C1, 668, "Hugo Pierrefond", "PALADIN", ["PALADIN", "MAGE", "DRUID"], ["dps", "dps"],
              "Cimetière puis Bibli", "il y a 9 min", "+1 buff avec toi", "asked")
    cv.label((C0, 848), "Groupes")
    cv.text((C1, 850), "1 complet", 18, "text3", anchor="rs")
    cv.hline(C0, C1, 864)
    _lfg_card(cv, C0, C1, 884, "Mira Sablefin", "ROGUE", ["ROGUE", "SHAMAN", "WARLOCK", "PRIEST", "WARRIOR"], [],
              "full run", "il y a 20 min", None, "full")
    cv.label((C0, 1064), "Joueurs seuls")
    cv.text((C1, 1066), "2 pour Cimetière", 18, "text2", anchor="rs")
    cv.hline(C0, C1, 1080)
    y = 1100
    for i, (name, cls, sub, role) in enumerate((("Tilleul Doux", "PRIEST", "prêtre · niv. 28", "heal"),
                                                ("Gaspard Noirval", "MAGE", "mage · niv. 26", "dps"))):
        if flash and i == 0:  # joueur seul nouveau : fond éclairé de la couleur d'Hydre, « nouveau »
            cv.rrect((C0 - 12, y - 6, C1 + 12, y + 58), 10, "accent", alpha=28)
            cv.d.rectangle((C0 - 12, y - 6, C0 - 8, y + 58), fill=rgb("accent"))
            cv.label((C0 + 480, y + 34), "nouveau", 15, "accent")
        _cls_tile(cv, C0, y + 26, cls, 36)
        cv.text((C0 + 52, y + 22), name, 21, cls)
        cv.text((C0 + 52, y + 48), sub, 17, "text3")
        _role_icon(cv, C0 + 420, y + 26, role, "text2", r=9)
        cv.button(C1, y + 26, "Inviter", False)
        y += 72
        cv.hline(C0, C1, y - 8)
    # ---- mes demandes, message, joueurs croisés
    cv.label((R0, 490), "Mes demandes")
    cv.text((CX1, 492), "vider", 18, "text3", anchor="rs")
    cv.hline(R0, CX1, 506)
    y = 530
    for who, cls, where, state, scol, extra in (
            ("Hugo Pierrefond", "PALADIN", "Cimetière", "en attente · 2 min", "gold", None),
            ("Cendre Vive", "WARLOCK", "Kraal", "a répondu", "gain", "« on t'invite dans 2 min »")):
        cv.text((R0, y + 22), who, 21, cls)
        cv.text((CX1, y + 22), state, 18, scol, anchor="rs")
        cv.text((R0, y + 48), where if not extra else where + " · " + extra, 17, "text3")
        y += 68
        cv.hline(R0, CX1, y - 8)
    cv.label((R0, 720), "Mon message")
    cv.hline(R0, CX1, 736)
    cv.rrect((R0, 756, CX1, 860), 10, "tile")
    cv.rrect((R0, 756, CX1, 860), 10, "line2", width=2)
    cv.text((R0 + 18, 794), "Hi! Hunter 27, dps, available", 19, "text")
    cv.text((R0 + 18, 826), "for Scarlet Monastery.", 19, "text")
    cv.text((CX1 - 16, 850), "en anglais", 15, "text3", anchor="rs")
    cv.label((R0, 914), "Joueurs croisés")
    cv.hline(R0, CX1, 930)
    y = 950
    for who, cls, where, stars in (("Orme Tranquille", "DRUID", "Mortemines · hier", 3),
                                   ("Pervenche Nue", "SHAMAN", "Ombrecroc · 3 j", 2),
                                   ("Corbin Lame", "ROGUE", "Mortemines · 5 j", 1)):
        cv.text((R0, y + 22), who, 21, cls)
        cv.text((R0, y + 48), where, 17, "text3")
        for k in range(3):
            _star(cv, CX1 - 70 + k * 28, y + 24, 10, "gold" if k < stars else "label", k < stars)
        y += 68
        cv.hline(R0, CX1, y - 8)
    return cv.img


def mockup_lfg_group(listing=None):
    """LFG en groupe (07/12/2026) : bandeau « Ton groupe » (rôles, places libres, chef), groupes qui ont la place pour
    vous tous et les rôles qu'il vous faut, joueurs seuls rangés par rôle manquant. Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "LFG", footer="9 persos",
          ingame=("HUNTER", "Sauge Vivace", "niv. 27 · Les Carmines · depuis 40 min"),
          stats=[
              (1300, "Trésor · 7 j", "164", "+18 po", "gain"),
              (1640, "Cette semaine", "11 h 05", "de jeu, 6 perso(s)", "text2"),
              (1940, "Repos plein", "2 / 6", "Lise dans 6 h", "accent"),
          ],
          spark=[0.2, 0.25, 0.3, 0.3, 0.45, 0.5, 0.62],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True), ("Marchand", True)],
                [("Quêtes", True), ("LFG", True)],
                [("Micro-menu", True), ("Curseur", True)]])
    cv.label((150, 158), "v0.7.61", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    cv.text((CX0, 296), "LFG", 26, "text")
    cv.text((CX0 + cv.width("LFG", 26) + 16, 296), "la recherche de groupe du jeu, vue depuis ton groupe", 20, "text2")
    bx = cv.button(CX1, 288, "Actualiser", True)
    cv.text((bx - 20, 296), "actualisé il y a 1 min", 18, "text3", anchor="rs")
    # ---- 1. bandeau « Ton groupe » (à la place de « Je joue »)
    cv.label((CX0, 356), "Ton groupe · 3 / 5 · tu es chef")
    x = CX0
    for cls, role, me in (("HUNTER", "dps", True), ("PRIEST", "heal", False), ("MAGE", "dps", False)):
        _cls_tile(cv, x, 395, cls, 46)
        cv.d.ellipse((x + 34, 405, x + 56, 427), fill=rgb("bg"), outline=rgb("line2"), width=2)
        _role_icon(cv, x + 45, 416, role, "text", r=6)
        if me:
            cv.d.ellipse((x + 20, 428, x + 26, 434), fill=rgb("accent"))
        x += 62
    for role in ("tank", "dps"):
        _empty_slot(cv, x, 395, role, 46)
        x += 62
    cv.text((x + 10, 390), "manque : tank, 1 dégâts", 20, "text")
    cv.text((x + 10, 416), "Lin Clair 28 · Bastien Roc 26 · toi 27", 17, "text3")
    LX = CX0 + 760
    cv.label((LX, 356), "Je cherche")
    cv.rrect((LX, 372, LX + 300, 418), 10, "tile")
    cv.rrect((LX, 372, LX + 300, 418), 10, "line2", width=2)
    cv.text((LX + 18, 403), "Donjons", 20, "text")
    cv.d.polygon([(LX + 270, 390), (LX + 284, 390), (LX + 277, 400)], fill=rgb("text2"))
    cv.rrect((LX + 316, 372, LX + 480, 418), 10, "line2", width=2)
    cv.text((LX + 398, 403), "Affiner · 1", 20, "text2", anchor="ms")
    L1 = CX0 + 400
    C0, C1 = CX0 + 450, CX0 + 1240
    R0 = CX0 + 1290
    if listing:  # ton annonce dans la recherche du jeu (07/12/2026) : inscrire / retirer, dans un clic
        cv.label((R0, 356), "Ton annonce")
        if listing == "on":
            cv.d.ellipse((R0, 388, R0 + 12, 400), fill=rgb("accent"))
            cv.text((R0 + 22, 400), "en ligne · Cimetière", 20, "text")
            cv.text((R0 + 22, 426), "depuis 3 min · 2 candidats", 17, "accent")
            cv.button(CX1, 395, "Retirer", False)
        else:
            cv.text((R0, 400), "pas en ligne", 20, "text3")
            cv.button(CX1, 395, "Inscrire · Cimetière", True)
    cv.hline(CX0, CX1, 446)
    # ---- donjons : pour le groupe entier
    cv.label((CX0, 490), "Donjons")
    cv.label((L1, 490), "groupes", right=True)
    cv.hline(CX0, L1, 506)
    y = 540
    def section(name, color):
        nonlocal y
        cv.label((CX0, y + 14), name, 15, color)
        y += 30
    def dungeon(name, lv, n, sel=False, dim=False):
        nonlocal y
        if sel:
            cv.rrect((CX0 - 12, y - 4, L1 + 8, y + 40), 8, "tile")
        cv.text((CX0, y + 26), name, 20, "white" if sel else ("text3" if dim else "text"))
        cv.text((L1 - 54, y + 26), lv, 17, "text3", anchor="rs")
        if n:
            cv.rrect((L1 - 40, y + 6, L1, y + 34), 14, "gain" if not dim else "label")
            cv.text((L1 - 20, y + 27), str(n), 17, "bg", "Medium", anchor="ms")
        else:
            cv.text((L1 - 20, y + 26), "-", 18, "text3", anchor="ms")
        y += 44
    section("Pour vous", "gain")
    dungeon("Monastère · Cimetière", "26-36", 1, sel=True)
    dungeon("Kraal de Tranchebauge", "25-35", 0)
    y += 14
    cv.text((CX0, y), "vous · niv. 26 à 28", 16, "HUNTER")
    cv.d.line((CX0 + cv.width("vous · niv. 26 à 28", 16) + 12, y - 6, L1, y - 6), fill=rgb("HUNTER"), width=2)
    y += 16
    section("Bientôt", "gold")
    dungeon("Monastère · Bibliothèque", "29-39", 2, dim=True)
    dungeon("Uldaman", "37-45", 1, dim=True)
    y += 8
    section("Trop faciles", "text3")
    dungeon("Mortemines", "17-26", 4, dim=True)
    # ---- 2. groupes : place pour vous tous, rôles qu'il vous faut
    cv.label((C0, 490), "Une place pour vous")
    cv.text((C1, 492), "1 groupe a 3 places : soins et 2 dégâts · Cimetière", 18, "text2", anchor="rs")
    cv.hline(C0, C1, 506)
    _lfg_card(cv, C0, C1, 526, "Brume Ardente", "WARRIOR", ["WARRIOR", "SHAMAN"], ["heal", "dps", "dps"],
              "Cimetière, on part vite", "il y a 3 min", "+2 buffs avec vous", "ask")
    cv.label((C0, 690), "Les autres")
    cv.text((C1, 692), "2 groupes ne vous prennent pas tous", 18, "text3", anchor="rs")
    cv.hline(C0, C1, 706)
    y = 726
    for leader, cls, members, slots, why in (
            ("Hugo Pierrefond", "PALADIN", ["PALADIN", "MAGE", "DRUID"], ["dps", "heal"], "2 places, vous êtes 3"),
            ("Mira Sablefin", "ROGUE", ["ROGUE", "WARRIOR"], ["heal", "dps", "tank"], "cherche un tank, vous n'en avez pas")):
        cv.text((C0, y + 26), leader, 20, "text3")
        xx = C0 + cv.width(leader, 20) + 24
        for c in members:
            _cls_tile(cv, xx, y + 18, c, 26, True)
            xx += 34
        for role in slots:
            _empty_slot(cv, xx, y + 18, role, 26)
            xx += 34
        cv.text((C1, y + 26), why, 17, "text3", anchor="rs")
        y += 52
        cv.hline(C0, C1, y - 10)
    # ---- 3. joueurs seuls : pour compléter ton groupe
    cv.label((C0, 886), "Pour compléter ton groupe")
    cv.text((C1, 888), "manque : tank, 1 dégâts", 18, "text2", anchor="rs")
    cv.hline(C0, C1, 902)
    y = 922
    for name, cls, sub, role, tag, good in (
            ("Chêne Rude", "WARRIOR", "guerrier · niv. 28", "tank", "il vous manque un tank", True),
            ("Gaspard Noirval", "MAGE", "mage · niv. 26", "dps", "il vous manque 1 dégâts", True),
            ("Tilleul Doux", "PRIEST", "prêtre · niv. 28", "heal", "soins déjà là", False),
            ("Pousse Verte", "DRUID", "druide · niv. 21", "tank", "trop bas pour Cimetière", False)):
        if good:
            cv.d.rectangle((C0 - 12, y - 4, C0 - 8, y + 56), fill=rgb("gain"))
        _cls_tile(cv, C0, y + 26, cls, 36, not good)
        cv.text((C0 + 52, y + 22), name, 21, cls if good else "text3")
        cv.text((C0 + 52, y + 48), sub, 17, "text3")
        _role_icon(cv, C0 + 360, y + 26, role, "text" if good else "text3", r=9)
        cv.text((C0 + 390, y + 33), tag, 18, "gain" if good else "text3")
        cv.button(C1, y + 26, "Inviter", good)
        y += 72
        cv.hline(C0, C1, y - 8)
    # ---- colonne de droite inchangée
    cv.label((R0, 490), "Mes demandes")
    cv.text((CX1, 492), "vider", 18, "text3", anchor="rs")
    cv.hline(R0, CX1, 506)
    cv.text((R0, 552), "Chêne Rude", 21, "WARRIOR")
    cv.text((CX1, 552), "invité · 1 min", 18, "gold", anchor="rs")
    cv.text((R0, 578), "Cimetière", 17, "text3")
    cv.hline(R0, CX1, 590)
    cv.label((R0, 720), "Mon message")
    cv.hline(R0, CX1, 736)
    cv.rrect((R0, 756, CX1, 860), 10, "tile")
    cv.rrect((R0, 756, CX1, 860), 10, "line2", width=2)
    cv.text((R0 + 18, 794), "Hi! Hunter 27, dps, available", 19, "text")
    cv.text((R0 + 18, 826), "for Scarlet Monastery.", 19, "text")
    cv.text((CX1 - 16, 850), "en anglais", 15, "text3", anchor="rs")
    return cv.img


def mockup_lfg_applicants():
    """Candidats à ton annonce (07/12/2026) : petite fenêtre d'Hydre à l'écran (déplaçable, mode édition), montrée
    tant que ton annonce est en ligne et qu'il y a des candidats ; Inviter / Refuser dans un clic. Persos inventés."""
    cv = Canvas()
    img_w, img_h = 1000, 720
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.text((img_w - 40, img_h - 30), "(écran du jeu)", 18, "#55575d", anchor="rs")
    X0, Y0, X1 = 100, 60, 860
    Y1 = 640
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 20, Y0 + 20, 28)
    cv.label((X0 + 60, Y0 + 40), "Candidats · 3", 15)
    cv.text((X1 - 20, Y0 + 40), "Cimetière · 3 min", 16, "text3", anchor="rs")
    cv.hline(X0 + 20, X1 - 20, Y0 + 62)
    cv.text((X0 + 20, Y0 + 96), "Ton groupe 3 / 5 · manque : tank, 1 dégâts", 17, "text2")
    y = Y0 + 124
    rows = (
        ([("Chêne Rude", "WARRIOR", "guerrier · niv. 28", "tank")], "salut, tank dispo", True, "ask"),
        ([("Lys Ardent", "MAGE", "mage · niv. 27", "dps"), ("Noé Brise", "PRIEST", "prêtre · niv. 27", "heal")],
         "on est deux", False, "ask"),
        ([("Gaspard Noirval", "MAGE", "mage · niv. 26", "dps")], "", False, "invited"),
    )
    for members, note, new, state in rows:
        h = 64 * len(members) + (26 if note else 0) + 10
        if new:  # nouveau candidat : trait et « nouveau » de la couleur d'Hydre
            cv.d.rectangle((X0 + 8, y + 4, X0 + 11, y + h - 8), fill=rgb("accent"))
            cv.label((X0 + 90 + cv.width(members[0][0], 20), y + 24), "nouveau", 14, "accent")
        yy = y
        for name, cls, sub, role in members:
            dim = state == "invited"
            _cls_tile(cv, X0 + 24, yy + 30, cls, 36, dim)
            cv.text((X0 + 74, yy + 26), name, 20, "text3" if dim else cls)
            cv.text((X0 + 74, yy + 50), sub, 16, "text3")
            _role_icon(cv, X0 + 370, yy + 30, role, "text3" if dim else "text", r=9)
            yy += 64
        if note:
            cv.text((X0 + 74, yy + 8), "« " + note + " »", 16, "text2")
        cy = y + (64 * len(members)) // 2 - 2
        if state == "ask":
            bx = cv.button(X1 - 20, cy, "Inviter", True)
            cv.button(bx - 14, cy, "Refuser", False)
        else:
            cv.text((X1 - 20, cy + 8), "invité", 18, "text3", anchor="rs")
        y += h
        cv.hline(X0 + 20, X1 - 20, y - 4)
    cv.button(X1 - 20, Y1 - 40, "Retirer l'annonce", False)
    return cv.img


def mockup_lfg_whispers():
    """Messages reçus pendant que ton annonce est en ligne (07/12/2026, remplace la fenêtre des candidats : sur
    Forever on ne postule pas, on chuchote au chef). Petite fenêtre d'Hydre à l'écran (déplaçable, mode édition),
    montrée tant que l'annonce est en ligne et qu'un joueur t'a écrit. Classe et niveau : connus seulement si le
    joueur est dans la dernière recherche (sinon « classe inconnue ») ; rôle deviné des mots du message (tank, heal,
    dps...), en vert s'il comble ce qui manque. Inviter (dans un clic), Répondre (ouvre le chuchotement), Ignorer
    (retiré de la liste). Persos inventés."""
    cv = Canvas()
    img_w, img_h = 1000, 720
    cv.img = Image.new("RGB", (img_w, img_h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.text((img_w - 40, img_h - 30), "(écran du jeu)", 18, "#55575d", anchor="rs")
    X0, Y0, X1 = 100, 60, 860
    Y1 = 640
    cv.d.rectangle((X0, Y0, X1, Y1), fill=rgb("bg"), outline=rgb("edge"), width=2)
    cv.logo(X0 + 20, Y0 + 20, 28)
    cv.label((X0 + 60, Y0 + 40), "Messages reçus · 3", 15)
    cv.text((X1 - 20, Y0 + 40), "Mortemines · en ligne · 6 min", 16, "accent", anchor="rs")
    cv.hline(X0 + 20, X1 - 20, Y0 + 62)
    cv.text((X0 + 20, Y0 + 96), "Ton groupe 3 / 5 · manque : tank, 1 dégâts", 17, "text2")
    y = Y0 + 124
    rows = (
        ("Chêne Rude", "WARRIOR", "guerrier · niv. 19", "tank", "need", "salut, tank dispo pour mortemines ?",
         "il y a 1 min", True, "ask"),
        ("Lys Ardent", None, "classe inconnue", "heal", "have", "heal ici si besoin", "il y a 3 min", False, "ask"),
        ("Gaspard Noirval", "MAGE", "mage · niv. 18", "dps", "need", "dps dispo", "il y a 5 min", False, "invited"),
    )
    for name, cls, sub, role, fit, msg, ago, new, state in rows:
        h = 128
        dim = state == "invited"
        if new:  # message pas encore vu : trait et « nouveau » de la couleur d'Hydre
            cv.d.rectangle((X0 + 8, y + 4, X0 + 11, y + h - 12), fill=rgb("accent"))
            cv.label((X0 + 90 + cv.width(name, 20), y + 24), "nouveau", 14, "accent")
        if cls:
            _cls_tile(cv, X0 + 24, y + 30, cls, 36, dim)
        else:
            _spell_tile(cv, X0 + 24, y + 30, 36, "line2", dim)
            cv.text((X0 + 42, y + 37), "?", 18, "text3", anchor="ms")
        cv.text((X0 + 74, y + 26), name, 20, "text3" if dim else (cls or "text"))
        tag = {"need": ("comble " + {"tank": "le tank", "heal": "les soins", "dps": "les dégâts"}[role] + " qui manque",
                        "gain"),
               "have": ("soins déjà là", "text3")}[fit]
        cv.text((X0 + 74, y + 50), sub + " · " + ago, 16, "text3")
        _role_icon(cv, X0 + 84, y + 70, role, "text3" if dim else "text", r=8)
        cv.text((X0 + 100, y + 76), tag[0] + " (deviné du message)", 16, "text3" if dim else tag[1])
        cv.text((X0 + 74, y + 106), "« " + msg + " »", 17, "text3" if dim else "text2")
        cy = y + 28
        if state == "ask":
            bx = cv.button(X1 - 20, cy, "Inviter", True)
            bx = cv.button(bx - 12, cy, "Répondre", False)
            cv.text((X1 - 20, y + 76), "Ignorer", 16, "text3", anchor="rs")
        else:
            cv.text((X1 - 20, cy + 8), "invité", 18, "text3", anchor="rs")
        y += h
        cv.hline(X0 + 20, X1 - 20, y - 6)
    cv.button(X1 - 20, Y1 - 40, "Retirer l'annonce", False)
    return cv.img


# --------------------------------------------------------------------------- buffs à la volée (idée 10)
def _spell_tile(cv, x, cy, size, color="line2", dim=False):
    """Emplacement d'une icône de sort du jeu (lue dans le client) : carré sombre à liseré."""
    h = size // 2
    cv.rrect((x, cy - h, x + size, cy + h), max(6, size // 5), "bg" if dim else "tile")
    cv.rrect((x, cy - h, x + size, cy + h), max(6, size // 5), color, width=2)


def _chip(cv, x, cy, s, on):
    w = cv.width(s, 18) + 32
    cv.rrect((x, cy - 18, x + w, cy + 18), 9, "tile")
    cv.rrect((x, cy - 18, x + w, cy + 18), 9, "text" if on else "line2", width=2)
    cv.text((x + w / 2, cy + 7), s, 18, "white" if on else "text3", anchor="ms")
    return x + w + 10


def _buffs_split(cv, RX0):
    """Étape 2 (05/12/2026) : plusieurs paladins. Une colonne par paladin du groupe ; sous le nom, les bénédictions
    qu'il connaît (Rois : talent) ; ma colonne se règle, les autres viennent de leur plan (Hydre ou PallyPower) ; un
    paladin sans addon est compté à part. Doublon (même bénédiction de deux paladins sur une classe) en rouge.
    « Répartir » : chacun reçoit une bénédiction différente par classe, selon ce qu'il connaît, plan envoyé aux autres.
    Persos inventés."""
    cv.label((RX0, 360), "Bénédictions par classe")
    cv.label((CX1, 360), "4 paladins", right=True)
    cv.hline(RX0, CX1, 378)
    BL = ("Puissance", "Sagesse", "Rois", "Lumière", "Salut")
    cols = [("Bière Bénite", "toi", "text", (1, 1, 0, 1, 1)),
            ("Aube Claire", "Hydre · il y a 1 min", "gain", (1, 1, 1, 1, 0)),
            ("Roc Dur", "PallyPower", "text2", (1, 1, 0, 1, 1)),
            ("Gant Doré", "sans addon", "text3", None)]
    CW_ = 150
    C0_ = CX1 - 4 * CW_ + 10
    for k, (who, via, col, known) in enumerate(cols):
        x = C0_ + k * CW_ + 70
        cv.text((x, 414), who, 18, "PALADIN" if known else "text3", anchor="ms")
        cv.text((x, 436), via, 14, col, anchor="ms")
        # bénédictions connues : cinq petites cases, pleines si connue
        for i in range(5):
            tx = x - 65 + i * 27
            if known is None or not known[i]:
                cv.rrect((tx, 448, tx + 22, 470), 6, "bg")
                cv.rrect((tx, 448, tx + 22, 470), 6, "line2", width=1)
            else:
                cv.rrect((tx, 448, tx + 22, 470), 6, "tile")
                cv.rrect((tx, 448, tx + 22, 470), 6, "PALADIN", width=2)
    cv.text((RX0 + 48, 466), "connues", 15, "text3")
    plan = [("WARRIOR", "Guerrier", ("Puissance", "Rois", "Lumière")),
            ("ROGUE", "Voleur", ("Puissance", "Rois", "Lumière")),
            ("HUNTER", "Chasseur", ("Puissance", "Rois", "Lumière")),
            ("MAGE", "Mage", ("Sagesse", "Rois", "Lumière")),
            ("WARLOCK", "Démoniste", ("Sagesse", "Rois", "Lumière")),
            ("PRIEST", "Prêtre", ("Sagesse", "Rois", "Sagesse")),
            ("DRUID", "Druide", ("Sagesse", "Rois", "Puissance")),
            ("PALADIN", "Paladin", ("Sagesse", "Rois", "Puissance")),
            ("SHAMAN", "Chaman", ("Sagesse", "Rois", "Puissance")),
            (None, "Familiers", ("Puissance", "Rois", "Lumière"))]
    y = 482
    for c, name, bl in plan:
        if c:
            _cls_tile(cv, RX0, y + 22, c, 30)
        else:
            _spell_tile(cv, RX0, y + 22, 30, "line2")
        cv.text((RX0 + 46, y + 30), name, 19, c or "text")
        dup = bl[0] == bl[2]
        for k in range(4):
            x = C0_ + k * CW_
            if k == 3:
                cv.text((x + 70, y + 30), "?", 17, "text3", anchor="ms")
                continue
            b = bl[k]
            mine = k == 0
            edge = "loss" if dup and k in (0, 2) else ("text" if mine else "line2")
            cv.rrect((x, y + 5, x + 140, y + 39), 9, "tile")
            cv.rrect((x, y + 5, x + 140, y + 39), 9, edge, width=2)
            cv.text((x + (62 if mine else 70), y + 29), b, 16, "white" if mine else "text2", anchor="ms")
            if mine:
                cv.text((x + 124, y + 28), "v", 14, "text2", anchor="ms")
        y += 46
        cv.hline(RX0, CX1, y + 1, "line")
    # doublon signalé, plan reçu, répartir
    cv.text((RX0, y + 44), "1 doublon : Prêtre, Sagesse deux fois", 17, "loss")
    bx = cv.button(CX1, y + 38, "Répartir", True)
    cv.text((bx - 20, y + 46), "plan d'Aube Claire appliqué · il y a 1 min", 16, "text3", anchor="rs")
    y += 78
    cv.hline(RX0, CX1, y)
    cv.text((RX0, y + 40), "Suivre le plan reçu", 21, "text")
    cv.text((RX0, y + 68), "un plan envoyé par un autre paladin remplace le tien", 17, "text2")
    cv.switch(CX1, y + 44, True)
    y += 96
    cv.label((RX0, y + 22), "Auras")
    cv.hline(RX0, CX1, y + 40)
    _spell_tile(cv, RX0, y + 74, 30, "PALADIN")
    cv.text((RX0 + 46, y + 82), "une aura chacun", 19, "text")
    for k, aura in enumerate(("Dévotion", "Concentration", "Rés. au feu", None)):
        x = C0_ + k * CW_
        if aura is None:
            cv.text((x + 70, y + 82), "?", 17, "text3", anchor="ms")
            continue
        cv.rrect((x, y + 57, x + 140, y + 91), 9, "tile")
        cv.rrect((x, y + 57, x + 140, y + 91), 9, "text" if k == 0 else "line2", width=2)
        cv.text((x + (62 if k == 0 else 70), y + 81), aura, 16, "white" if k == 0 else "text2", anchor="ms")
        if k == 0:
            cv.text((x + 124, y + 80), "v", 14, "text2", anchor="ms")


def _buffs_allies(cv, RX0, y):
    """Étape 3 (05/12/2026, idée du joueur) : l'icône du buff qui manque au-dessus des alliés qui ne l'ont pas, sur
    leur barre de nom (cadre d'Hydre posé sur sa place, jamais dans le cadre du jeu). Montrée seulement : aucun clic,
    le bouton reste le seul à lancer. Barres de nom alliées allumées tant que c'est activé, rendues après. Effets
    illisibles en combat : icônes figées. Persos inventés."""
    cv.label((RX0, y), "Au-dessus des alliés")
    cv.label((CX1, y), "sur leur barre de nom", right=True)
    cv.hline(RX0, CX1, y + 18)
    # petite scène : trois alliés, leur barre de nom, les icônes des buffs qui leur manquent
    sx0, sy0, sx1, sy1 = RX0, y + 34, RX0 + 420, y + 198
    cv.rrect((sx0, sy0, sx1, sy1), 12, "#282e28")
    for x in range(sx0 + 20, sx1, 48):
        cv.d.line((x, sy0 + 4, x, sy1 - 4), fill=(50, 56, 50), width=1)
    for yy in range(sy0 + 20, sy1, 48):
        cv.d.line((sx0 + 4, yy, sx1 - 4, yy), fill=(50, 56, 50), width=1)
    allies = [(sx0 + 78, sy0 + 112, "Brume Ardente", "WARRIOR", ()),
              (sx0 + 210, sy0 + 136, "Gaspard Noirval", "MAGE", ("PRIEST",)),
              (sx0 + 342, sy0 + 96, "Orme Tranquille", "DRUID", ("PRIEST",))]
    for cx, ny, who, c, missing in allies:
        cv.text((cx, ny), who, 15, c, anchor="ms")
        cv.rrect((cx - 54, ny + 8, cx + 54, ny + 14), 3, "bg")
        cv.rrect((cx - 53, ny + 9, cx + 53, ny + 13), 2, c)
        n = len(missing)
        for i in range(n):
            ix = cx - (n * 34 - 6) // 2 + i * 34
            _spell_tile(cv, ix, ny - 38, 28, "PRIEST")
    # réglages
    x0 = sx1 + 40
    cv.text((x0, y + 70), "Icônes au-dessus des alliés", 21, "text")
    cv.text((x0, y + 98), "barres de nom alliées allumées", 17, "text2")
    cv.switch(CX1, y + 76, True, state_text=False)
    cv.hline(x0, CX1, y + 124)
    cv.text((x0, y + 172), "Taille", 21, "text")
    cv.slider(x0 + 100, CX1 - 150, y + 164, 0.35, "28 px")


def mockup_buffs(paladin=False, split=False, allies=False, around=False, thanks=False, shaman=False):
    """Idée 10 (05/12/2026) : buffs à la volée. Un bouton flottant (bouton protégé, touche attachable) propose le buff
    qui manque ou qui expire : sur la cible, puis sur soi, puis sur le groupe ; meilleur rang que la cible peut
    recevoir ; un clic = le sort, jamais lancé tout seul, rien changé en combat. Rubrique « Buffs » (module Buffs) dans
    la section Interface. Variante paladin : plan des bénédictions par classe. Persos inventés."""
    cv = Canvas()
    cv.coins = True
    if paladin:
        ingame = ("PALADIN", "Bière Bénite", "niv. 34 · Forgefer · depuis 42 min")
        cls = "PALADIN"
    elif shaman:
        # enchantements d'arme du chaman (idée du joueur, 05/12/2026) : un seul à la fois sur l'arme, choisi ici
        ingame = ("SHAMAN", "Galet Sage", "niv. 34 · Les Tarides · depuis 25 min")
        cls = "SHAMAN"
    else:
        ingame = ("PRIEST", "Tilleul Doux", "niv. 42 · Tanaris · depuis 1 h 10")
        cls = "PRIEST"
    frame(cv, "Buffs et auras", footer="9 persos", ingame=ingame,
          stats=[
              (1300, "Trésor · 7 j", "164", "+18 po", "gain"),
              (1640, "Cette semaine", "11 h 05", "de jeu, 6 perso(s)", "text2"),
              (1940, "Repos plein", "2 / 6", "Lise dans 6 h", "accent"),
          ],
          spark=[0.2, 0.25, 0.3, 0.3, 0.45, 0.5, 0.62],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True), ("Marchand", True)],
                [("Quêtes", True), ("LFG", True)],
                [("Micro-menu", True), ("Curseur", True), ("Buffs et auras", True)]])
    cv.label((150, 158), "v0.7.55" if shaman else "v0.7.54" if thanks else "v0.7.53" if around else ("v0.7.52" if allies else "v0.7.49"), size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    cv.text((CX0, 296), "Buffs et auras", 26, "text")
    cv.text((CX0 + cv.width("Buffs et auras", 26) + 16, 296),
            "le buff qui manque, en un clic : la cible, puis toi, puis le groupe"
            + (", puis les joueurs croisés" if around else ""), 20, "text2")
    LX1 = CX0 + 760
    RX0 = CX0 + 860
    # ---- aperçu : le bouton flottant tel qu'en jeu
    cv.label((CX0, 360), "Aperçu")
    if thanks:
        # la touche se règle ici (clic sur la case, puis la touche) : la ligne « Touche » du bas laisse sa place
        cv.rrect((LX1 - 64, 340, LX1, 372), 8, "tile")
        cv.rrect((LX1 - 64, 340, LX1, 372), 8, "line2", width=2)
        cv.text((LX1 - 32, 364), "F", 19, "text", anchor="ms")
        cv.label((LX1 - 80, 360), "touche", right=True)
    else:
        cv.label((LX1, 360), "touche : F", right=True)
    cv.hline(CX0, LX1, 378)
    y0, y1 = 394, 640
    cv.rrect((CX0, y0, LX1, y1), 12, "#282e28")
    for x in range(CX0 + 20, LX1, 48):
        cv.d.line((x, y0 + 4, x, y1 - 4), fill=(50, 56, 50), width=1)
    for y in range(y0 + 20, y1, 48):
        cv.d.line((CX0 + 4, y, LX1 - 4, y), fill=(50, 56, 50), width=1)
    # bouton : fond sombre, grande icône du sort, liseré de la couleur de classe, nom, pour qui, touche
    bx0, by0, bx1, by1 = CX0 + 36, y0 + 40, CX0 + 476, y0 + 206
    cv.rrect((bx0, by0, bx1, by1), 14, "bg")
    cv.rrect((bx0, by0, bx1, by1), 14, "line2", width=2)
    _spell_tile(cv, bx0 + 22, by0 + 74, 96, cls)
    cv.text((bx0 + 104, by0 + 112), "F", 18, "white", "Medium", anchor="rs")
    if paladin:
        name, rank, who, whocls, why = "Bénédiction de puissance", "rang 3", "Brume Ardente", "WARRIOR", "absente"
    else:
        name, rank, who, whocls, why = "Robustesse", "rang 5", "Gaspard Noirval", "MAGE", "finit dans 1 min"
    if shaman:
        name, rank, who, whocls, why = "Arme Langue de feu", "rang 3", "toi", "text", "absente"
    elif around:
        # joueur croisé en monde ouvert (pris sur sa barre de nom) : buff absent seulement, jamais en combat
        name, rank, who, whocls, why = "Robustesse", "rang 4", "Ronce Vive", "ROGUE", "absente"
    cv.text((bx0 + 140, by0 + 48), name, 22, "text")
    cv.text((bx0 + 140, by0 + 78), rank + " · " + why, 17, "gold" if "finit" in why else "text2")
    cv.text((bx0 + 140, by0 + 118), "» " + who, 21, whocls)
    cv.text((bx0 + 140, by0 + 146), "arme · main droite" if shaman else "joueur croisé" if around else ("cible" if not paladin else "groupe · 2 sur 4"),
            17, "text3")
    # ensuite : file des prochains
    cv.label((bx0 + 470, by0 + 30), "Ensuite", size=15)
    nxt = ([("Esprit divin", "PRIEST", "toi"), ("Robustesse", "WARRIOR", "Brume Ardente"),
            ("Robustesse", "DRUID", "Orme Tranquille")] if not paladin else
           [("Sagesse", "PRIEST", "Tilleul Doux"), ("Sagesse", "MAGE", "Gaspard Noirval"),
            ("Aura de dévotion", "PALADIN", "toi")])
    if shaman:
        nxt = [("Bouclier de foudre", "SHAMAN", "toi")]
    elif around:
        nxt = [("Robustesse · croisé", "HUNTER", "Lin Calme"), ("Robustesse · croisé", "WARRIOR", "Sève Brune"),
               ("Robustesse · croisé", "MAGE", "Pluie Fine")]
    yy = by0 + 64
    for sp, c, w in nxt:
        _spell_tile(cv, bx0 + 470, yy, 32, "line2")
        cv.text((bx0 + 516, yy - 2), w, 18, c if w != "toi" else "text")
        cv.text((bx0 + 516, yy + 20), sp, 15, "text3")
        yy += 50
    # ---- affichage
    cv.label((CX0, 690), "Affichage")
    cv.hline(CX0, LX1, 708)
    rows = [("Afficher le bouton", "seulement quand un buff manque", True),
            ("Hors combat seulement", "en combat le bouton ne change plus", True),
            ("Dans l'ordre : cible, toi, groupe", "coupé : toi d'abord", True)]
    if around:
        rows.append(("Les joueurs croisés", "dehors et en donjon, hors ville : ceux qui n'ont pas le buff" if thanks
                     else "en monde ouvert, hors ville : ceux qui n'ont pas le buff", True))
    if thanks:
        rows.append(("Remercier qui te buffe", "une émote au hasard : merci, révérence, salut...", True))
    RS, RS2, dy = (88, 80, -6) if around else (100, 100, 0)
    y = 708
    for title, sub, on in rows:
        cv.text((CX0, y + 46 + dy), title, 22, "text")
        cv.text((CX0, y + 76 + dy), sub, 18, "text2")
        cv.switch(LX1, y + 50 + dy, on)
        y += RS
        cv.hline(CX0, LX1, y)
    dy2 = -10 if around else 0
    for title, value, frac in (("Prévenir avant la fin", "2 min", 0.25), ("Taille du bouton", "48 px", 0.4)):
        cv.text((CX0, y + 58 + dy2), title, 22, "text")
        cv.slider(CX0 + 300, LX1 - 150, y + 50 + dy2, frac, value)
        y += RS2
        cv.hline(CX0, LX1, y)
    y += dy2
    if not thanks:  # avec « Remercier », la touche passe dans l'en-tête de l'aperçu
        cv.text((CX0, y + 58), "Touche", 22, "text")
        cv.rrect((LX1 - 220, y + 26, LX1, y + 74), 10, "tile")
        cv.rrect((LX1 - 220, y + 26, LX1, y + 74), 10, "line2", width=2)
        cv.text((LX1 - 110, y + 58), "F", 22, "text", anchor="ms")
        cv.text((LX1 - 240, y + 58), "clic, puis la touche", 17, "text3", anchor="rs")
    # ---- à droite : mes buffs, ou plan des bénédictions (paladin)
    if not paladin:
        cv.label((RX0, 360), "Mes buffs")
        cv.label((CX1, 360), "sorts connus · chaman niv. 34" if shaman else "sorts connus · prêtre niv. 42", right=True)
        cv.hline(RX0, CX1, 378)
        cv.label((CX1 - 330, 410), "cible", size=14, track=0.2)
        cv.label((CX1 - 220, 410), "toi", size=14, track=0.2)
        cv.label((CX1 - 110, 410), "groupe", size=14, track=0.2)
        y = 430
        RH = 70 if allies else 84
        rows_ = (("Robustesse", "rang 5 · le meilleur que la cible peut recevoir", (1, 1, 1), False),
                 ("Esprit divin", "rang 2 · talent", (1, 1, 1), False),
                 ("Protection contre l'Ombre", "rang 1 · donjons et raids seulement", (0, 0, 1), False),
                 ("Feu intérieur", "rang 4 · sur toi seulement", (None, 1, None), False),
                 ("Bouclier divin", "pas un buff qu'on entretient", (0, 0, 0), True))
        if shaman:
            rows_ = (("Bouclier de foudre", "rang 5 · sur toi seulement", (None, 1, None), False),
                     ("Arme Croque-roc", "rang 3 · arme", (None, 0, None), False),
                     ("Arme Langue de feu", "rang 3 · arme · un seul à la fois", (None, 1, None), False),
                     ("Arme de givre", "rang 2 · arme", (None, 0, None), False),
                     ("Arme Furie-des-vents", "pas encore appris · niv. 30", (None, 0, None), True))
        for name, sub, on, dim in rows_:
            _spell_tile(cv, RX0, y + 40, 44, "line2", dim)
            cv.text((RX0 + 62, y + 36), name, 22, "text3" if dim else "text")
            cv.text((RX0 + 62, y + 64), sub, 17, "text3")
            for k, x in enumerate((CX1 - 310, CX1 - 200, CX1 - 90)):
                if on[k] is None:
                    cv.text((x, y + 48), "-", 20, "text3", anchor="ms")
                elif shaman and name.startswith("Arme"):
                    # un seul enchantement à la fois : bouton rond (choix unique)
                    cv.dot(x, y + 40, 14, "accent" if on[k] else "line2")
                    cv.dot(x, y + 40, 12, "tile")
                    if on[k]:
                        cv.dot(x, y + 40, 7, "accent")
                else:
                    cv.rrect((x - 14, y + 26, x + 14, y + 54), 6, "accent" if on[k] else "tile")
                    cv.rrect((x - 14, y + 26, x + 14, y + 54), 6, "accent" if on[k] else "line2", width=2)
                    if on[k]:
                        cv.icon("Check32", x - 11, y + 29, 22, "bg")
            y += RH
            cv.hline(RX0, CX1, y)
        if shaman:
            # l'arme : ce qu'elle porte maintenant (lu sur l'arme, pas dans les effets)
            cv.label((RX0, y + 50), "Arme")
            cv.label((CX1, y + 50), "main droite", right=True)
            cv.hline(RX0, CX1, y + 68)
            _spell_tile(cv, RX0, y + 112, 44, "Q2")
            cv.text((RX0 + 62, y + 108), "Masse de la Garde-Roc", 21, "Q2")
            cv.text((RX0 + 62, y + 136), "aucun enchantement", 17, "gold")
            cv.text((CX1, y + 120), "Langue de feu prévue", 17, "text2", anchor="rs")
            return cv.img
        # groupe : qui a quoi
        gy = 36 if allies else 50
        cv.label((RX0, y + gy), "Groupe")
        cv.label((CX1, y + gy), "3 sur 4 couverts", right=True)
        cv.hline(RX0, CX1, y + gy + 18)
        yy = y + gy + 46
        for who, c, have in (("Brume Ardente", "WARRIOR", (1, 1)), ("Gaspard Noirval", "MAGE", (0, 1)),
                             ("Orme Tranquille", "DRUID", (1, 0)), ("toi", "PRIEST", (1, 1))):
            _cls_tile(cv, RX0, yy + 18, c, 32)
            cv.text((RX0 + 48, yy + 26), who, 20, c if who != "toi" else "text")
            for k, (sp, ok) in enumerate(zip(("Robustesse", "Esprit divin"), have)):
                x = CX1 - 360 + k * 190
                cv.text((x, yy + 26), sp, 17, "gain" if ok else "gold")
            yy += 42 if allies else 50
        if allies:
            _buffs_allies(cv, RX0, yy + 30)
    elif split:
        _buffs_split(cv, RX0)
    else:
        # plusieurs paladins : chacun donne une bénédiction différente à chaque classe (une seule bénédiction
        # d'un même paladin par joueur sur Forever, pas de grandes bénédictions) ; répartition automatique, échangée
        # avec les autres paladins qui ont Hydre (ou PallyPower : même format de messages, aucun code repris)
        cv.label((RX0, 360), "Bénédictions par classe")
        cv.label((CX1, 360), "3 paladins dans le groupe", right=True)
        cv.hline(RX0, CX1, 378)
        cols = [("Bière Bénite", "toi", "text"), ("Aube Claire", "Hydre", "gain"), ("Roc Dur", "PallyPower", "text2")]
        CW_ = 190
        C0_ = CX1 - 3 * CW_ + 10
        for k, (who, via, col) in enumerate(cols):
            x = C0_ + k * CW_ + 85
            cv.text((x, 418), who, 19, "PALADIN", anchor="ms")
            cv.text((x, 442), via, 15, col, anchor="ms")
        plan = [("WARRIOR", "Guerrier", ("Puissance", "Rois", "Lumière")),
                ("ROGUE", "Voleur", ("Puissance", "Rois", "Lumière")),
                ("HUNTER", "Chasseur", ("Puissance", "Rois", "Sagesse")),
                ("MAGE", "Mage", ("Sagesse", "Rois", "Lumière")),
                ("WARLOCK", "Démoniste", ("Sagesse", "Rois", "Lumière")),
                ("PRIEST", "Prêtre", ("Sagesse", "Rois", "Lumière")),
                ("DRUID", "Druide", ("Sagesse", "Rois", "Puissance")),
                ("PALADIN", "Paladin", ("Sagesse", "Rois", "Puissance")),
                ("SHAMAN", "Chaman", ("Sagesse", "Rois", "Puissance")),
                (None, "Familiers", ("Puissance", "Rois", "Lumière"))]
        y = 458
        for c, name, bl in plan:
            if c:
                _cls_tile(cv, RX0, y + 24, c, 32)
            else:
                _spell_tile(cv, RX0, y + 24, 32, "line2")
            cv.text((RX0 + 48, y + 32), name, 20, c or "text")
            for k, b in enumerate(bl):
                x = C0_ + k * CW_
                mine = k == 0
                cv.rrect((x, y + 6, x + 170, y + 42), 9, "tile")
                cv.rrect((x, y + 6, x + 170, y + 42), 9, "text" if mine else "line2", width=2)
                cv.text((x + 85, y + 31), b, 16, "white" if mine else "text2", anchor="ms")
            y += 52
            cv.hline(RX0, CX1, y + 2, "line")
        bx = cv.button(CX1, y + 48, "Répartir", True)
        cv.text((bx - 20, y + 56), "envoyée aux 2 autres paladins · il y a 1 min", 17, "text3", anchor="rs")
        cv.label((RX0, y + 112), "Auras")
        cv.hline(RX0, CX1, y + 130)
        for k, (aura, who) in enumerate((("Dévotion", 0), ("Concentration", 1), ("Résistance au feu", 2))):
            x = C0_ + k * CW_
            cv.rrect((x, y + 146, x + 170, y + 182), 9, "tile")
            cv.rrect((x, y + 146, x + 170, y + 182), 9, "text" if k == 0 else "line2", width=2)
            cv.text((x + 85, y + 171), aura, 16, "white" if k == 0 else "text2", anchor="ms")
        _spell_tile(cv, RX0, y + 164, 32, "PALADIN")
        cv.text((RX0 + 48, y + 172), "une aura chacun", 20, "text")
    return cv.img


def mockup_mail_log():
    """Journal des courriers (08/12/2026, demande du joueur : « un log de tous les courriers envoyés ») : Rangement,
    onglet « Journal ». Toutes les lettres envoyées par les persos du compte, par Hydre ou à la main depuis la boîte
    aux lettres du jeu (lues sans toucher à sa fenêtre), 60 jours. Recherche par perso ou par objet ; filtre Tout /
    Envoyées / Reçues (le joueur, à la validation : noter aussi les lettres reçues). Une ligne par lettre : heure, de qui à qui, objets (icône, nom, nombre), or. Persos inventés."""
    cv = Canvas()
    cv.coins = True
    frame(cv, "Rangement", footer="6 persos",
          ingame=("MAGE", "Basile Givre", "niv. 42 · Hurlevent · depuis 25 min"),
          stats=[(1300, "Trésor · 7 j", "164", "+18 po", "gain"),
                 (1640, "Cette semaine", "11 h 05", "de jeu, 6 perso(s)", "text2"),
                 (1940, "Repos plein", "2 / 6", "Lise dans 6 h", "accent")],
          spark=[0.3, 0.32, 0.4, 0.45, 0.5, 0.62, 0.7],
          menu=[[("Personnages", True), ("Trésor", True), ("Inventaire", True)],
                [("Leveling", True), ("Métiers", True), ("Rangement", True)]])
    cv.label((150, 158), "v0.7.94", size=17, color="text2", track=0.3, upper=False)
    puzzle_icon(cv, 262, 1264, 16, "accent")
    gear_icon(cv, 318, 1264, 16, "accent")
    px = CX1
    for name, on in reversed([("Place", False), ("À recevoir", False), ("Or", False), ("Journal", True)]):
        w = cv.width(name, 22)
        cv.text((px - w, 270), name, 22, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), 286, "text")
        px -= w + 36

    # recherche (perso ou objet) et filtre
    x0, x1, cy = CX0, CX0 + 620, 350
    cv.rrect((x0, cy - 26, x1, cy + 26), 10, "tile")
    cv.rrect((x0, cy - 26, x1, cy + 26), 10, "line2", width=2)
    cv.d.ellipse((x0 + 20, cy - 12, x0 + 40, cy + 8), outline=rgb("text2"), width=3)
    cv.d.line((x0 + 37, cy + 5, x0 + 45, cy + 13), fill=rgb("text2"), width=3)
    cv.text((x0 + 62, cy + 8), "perso ou objet", 21, "text3")
    px = CX1
    for name, on in reversed([("Tout", True), ("Envoyées", False), ("Reçues", False)]):
        w = cv.width(name, 21)
        cv.text((px - w, cy + 8), name, 21, "white" if on else "text2")
        if on:
            cv.hline(int(px - w), int(px), cy + 22, "text")
        px -= w + 32
    cv.label((px + 6, cy + 8), "Lettres", right=True)

    # en-tête du tableau
    y0 = 440
    C_T, C_WHO, C_WHAT = CX0, CX0 + 110, CX0 + 720
    cv.label((C_T, y0), "Heure")
    cv.label((C_WHO, y0), "De » à")
    cv.label((C_WHAT, y0), "Contenu")
    cv.label((CX1, y0), "Or", right=True)
    cv.hline(CX0, CX1, y0 + 18)

    def item(x, y, name, q, n):
        cv.rrect((x, y - 15, x + 30, y + 15), 6, "tile")
        cv.rrect((x, y - 15, x + 30, y + 15), 6, q, width=2)
        t = f"{name} × {n}" if n > 1 else name
        cv.text((x + 40, y + 7), t, 19, q)
        return x + 40 + cv.width(t, 19) + 26

    days = [
        ("Aujourd'hui", [
            ("14:32", ("MAGE", "Basile"), ("PRIEST", "Lise"), True,
             [("Étoffe de lin", "Q1", 20), ("Fil grossier", "Q1", 5)], None),
            ("14:31", ("MAGE", "Basile"), ("WARRIOR", "Gaspard"), True,
             [("Minerai de cuivre", "Q1", 12)], None),
            ("14:30", ("MAGE", "Basile"), ("DRUID", "Ronce"), True, [], [("2", "gold"), ("45", "silver")]),
            ("11:08", ("WARLOCK", "Octave"), ("MAGE", "Basile"), "reçue · Hydre", [], [("18", "gold"), ("12", "silver")]),
        ]),
        ("Hier", [
            ("21:47", ("HUNTER", "Sauge"), ("WARLOCK", "Octave"), False,
             [("Anneau de zircon de la chasse", "Q2", 1)], None),
            ("21:40", ("HUNTER", "Sauge"), ("PRIEST", "Lise"), True,
             [("Cuir léger", "Q1", 40), ("Peau légère", "Q1", 8), ("Étoffe de laine", "Q1", 14)], None),
        ]),
        ("06/12", [
            ("18:02", ("PRIEST", "Lise"), (None, "Tharn"), False, [("Potion de soins", "Q1", 5)],
             [("1", "gold")]),
        ]),
    ]
    y = y0 + 60
    for day, rows in days:
        cv.label((C_T, y), day)
        y += 44
        for t, (fc, fn), (tc, tn), hydre, items, gold in rows:
            cv.text((C_T, y + 7), t, 19, "text2")
            cv.text((C_WHO, y + 7), fn, 21, fc)
            xw = C_WHO + cv.width(fn, 21) + 12
            cv.text((xw, y + 7), "»", 21, "text3")
            xw += 24
            cv.text((xw, y + 7), tn, 21, tc or "text")
            xw += cv.width(tn, 21) + 14
            tag = hydre if isinstance(hydre, str) else ("Hydre" if hydre else "à la main")
            cv.text((xw, y + 7), tag, 16, "text3")
            x = C_WHAT
            for name, q, n in items:
                x = item(x, y, name, q, n)
            if not items:
                cv.text((C_WHAT, y + 7), "or seul", 19, "text3")
            if gold:
                money_text(cv, CX1, y + 7, gold, size=20)
            else:
                cv.text((CX1, y + 7), "-", 19, "text3", anchor="rs")
            cv.hline(CX0, CX1, y + 30, "line")
            y += 62
        y += 16
    cv.text((CX0, 1270), "60 jours · 47 lettres", 17, "text3")
    return cv.img


def hydreui_glyph(variant, size=256):
    """Icône du raccourci HydreUI du micro-menu : le dessin du logo d'Hydre (MicroHydre) avec « UI » dedans.
    a : lettres découpées dans une bande pleine, en bas, où les cous se rejoignent ;
    b : lettres pleines sous les cous, à la place du socle ;
    c : pastille pleine au coin bas droit, lettres découpées.
    Rend une image blanche (transparence = forme), à teinter comme les autres icônes."""
    sys.path.insert(0, str(REPO / "tools"))
    import make_textures as MT  # noqa: E402 (outil voisin : le même dessin que la texture MicroHydre32)
    base = MT.whiten(MT.logo_glyph(size)).getchannel("A")
    s = size
    big = Image.new("L", (s, s), 0)
    d = ImageDraw.Draw(big)
    if variant == "a":
        big.paste(base, (0, 0))
        box = (s * 0.14, s * 0.6, s * 0.86, s * 0.99)
        d.rounded_rectangle(box, radius=s * 0.1, fill=255)
        f = font("Medium", int(s * 0.36))
        d.text((s * 0.5, s * 0.8), "UI", font=f, fill=0, anchor="mm")
    elif variant == "b":
        # le haut du dessin (têtes et cous), le socle effacé, « UI » plein dessous
        top = base.crop((0, 0, s, int(s * 0.66)))
        big.paste(top, (0, 0))
        f = font("Medium", int(s * 0.34))
        d.text((s * 0.5, s * 0.84), "UI", font=f, fill=255, anchor="mm")
    else:
        big.paste(base, (0, 0))
        r = s * 0.26
        cx, cy = s - r - 1, s - r - 1
        # liseré transparent autour de la pastille, pour la détacher du dessin
        d.ellipse((cx - r - s * 0.05, cy - r - s * 0.05, cx + r + s * 0.05, cy + r + s * 0.05), fill=0)
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
        f = font("Medium", int(s * 0.27))
        d.text((cx, cy + s * 0.005), "UI", font=f, fill=0, anchor="mm")
    out = Image.new("RGBA", (s, s), (255, 255, 255, 0))
    out.putalpha(big)
    return out


def mockup_micro_hydreui():
    """Raccourci HydreUI du micro-menu (maquette, 09/12/2026) : le dessin du logo d'Hydre avec « UI » dedans ; trois
    variantes, en grand puis à la taille du jeu, dans la barre (survol : infobulle). Absent sans HydreUI."""
    W2, H2 = 1800, 1180
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.label((80, 64), "Micro-menu · raccourci HydreUI · trois variantes")
    cv.hline(80, W2 - 80, 82)

    def paste(img, x, y, n, color):
        mask = img.resize((n, n), Image.LANCZOS).getchannel("A")
        cv.img.paste(Image.new("RGB", (n, n), rgb(color)), (int(x), int(y)), mask)

    names = {"a": "A · « UI » découpé en bas", "b": "B · « UI » à la place du socle", "c": "C · pastille « UI » au coin"}
    for i, v in enumerate("abc"):
        x0 = 140 + i * 540
        cv.label((x0, 140), names[v], color="text")
        g = hydreui_glyph(v)
        # en grand, puis 32 / 20 / 16 px (taille du jeu), au repos (gris) et survolé (blanc)
        cv.rrect((x0, 170, x0 + 260, 430), 24, "bg")
        cv.rrect((x0, 170, x0 + 260, 430), 24, "line2", width=2)
        paste(g, x0 + 30, 200, 200, "accent")
        x = x0 + 300
        for n, col in ((32, "text2"), (20, "text2"), (16, "text2"), (16, "white")):
            paste(g, x, 220 + (32 - n) // 2, n, col)
            x += n + 22
        cv.text((x0 + 300, 290), "32 · 20 · 16 px", 15, "text3")
        cv.text((x0 + 300, 316), "(16 px blanc : survol)", 15, "text3")
        # à côté du logo d'Hydre, pour comparer
        paste(Image.open(REPO / "Hydre" / "Media" / "Textures" / "MicroHydre32.tga")
              .convert("RGBA"), x0 + 300, 360, 32, "text2")
        cv.text((x0 + 344, 384), "Hydre", 15, "text3")
        paste(g, x0 + 420, 360, 32, "text2")
        cv.text((x0 + 464, 384), "HydreUI", 15, "text3")

    # en jeu : la barre, raccourci HydreUI juste après celui d'Hydre, survolé (variante A)
    GY = 520
    cv.d.rectangle((0, GY, W2, H2), fill=(52, 60, 48))
    cv.d.rectangle((0, GY, W2, GY + 330), fill=(74, 86, 98))
    cv.d.ellipse((-200, GY + 280, 900, H2 + 300), fill=(60, 70, 52))
    cv.d.ellipse((700, GY + 320, 2100, H2 + 300), fill=(66, 74, 54))
    cv.text((W2 / 2, H2 - 60), "(le jeu)", 22, "#9aa38f", anchor="ms")
    for row, v in enumerate("abc"):
        cy = GY + 90 + row * 150
        cv.label((80, cy - 30), "Variante " + v.upper(), color="text")
        step, r = 50, 12
        left = ["hydre", "hydreui", "char", "book", "talents", "quests", "map"]
        cx = 1000
        cw = _mm_clock(cv, cx, cy, step, 17)
        gap, h = step * 0.18, step * 0.92
        inner = cx - (cw / 2 + gap)
        outer = inner - (len(left) * step + step * 0.2)
        cv.rrect((outer, cy - h / 2, inner, cy + h / 2), h * 0.24, "bg")
        cv.rrect((outer, cy - h / 2, inner, cy + h / 2), h * 0.24, "line2", width=2)
        for i, kind in enumerate(left):
            icx = outer + step * 0.1 + step * (i + 0.5)
            hover = kind == "hydreui"
            if hover:
                cv.rrect((icx - step * 0.42, cy - step * 0.38, icx + step * 0.42, cy + step * 0.38), step * 0.12, "tile")
            if kind == "hydre":  # le dessin du logo, sans tuile (MicroHydre32, comme en jeu depuis 0.7.36)
                n = int(r * 2.1)
                paste(Image.open(REPO / "Hydre" / "Media" / "Textures" / "MicroHydre32.tga").convert("RGBA"),
                      icx - n / 2, cy - n / 2, n, "text2")
            elif kind == "hydreui":
                n = int(r * 2.1)
                paste(hydreui_glyph(v), icx - n / 2, cy - n / 2, n, "white")
                hx = icx
            else:
                _mm_icon2(cv, kind, icx, cy, r, "text2")
        # la barre de droite, sans changement
        x0 = cx + cw / 2 + gap
        cv.rrect((x0, cy - h / 2, x0 + 7 * step + step * 0.2, cy + h / 2), h * 0.24, "bg")
        cv.rrect((x0, cy - h / 2, x0 + 7 * step + step * 0.2, cy + h / 2), h * 0.24, "line2", width=2)
        for i, (kind, _, _) in enumerate(MM_RIGHT):
            _mm_icon2(cv, kind, x0 + step * 0.1 + step * (i + 0.5), cy, r, "text2")
        if v == "c":
            _mm_tip(cv, int(hx - 40), cy + 36, 380, ("HydreUI",), [], foot="Clic : la fenêtre d'HydreUI (/hui)")
    return cv.img


def parchment(w, h, seed=5):
    """Parchemin foncé : le même dessin que la texture du jeu (make_textures.parchment)."""
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from make_textures import parchment as _p
    return _p(w, h, seed)


def mockup_window_parchment():
    """Fenêtres d'Hydre en « vieux parchemin foncé » (maquette, 14/12/2026 ; idée vue dans AishUI, rien repris : la
    texture est dessinée ici) : panneau Désenchanter, l'actuel puis deux variantes."""
    W2, H2 = 1800, 900
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), (74, 62, 54))
    cv.d = ImageDraw.Draw(cv.img)
    for k in range(40):  # sol du jeu
        cv.d.line(((k * 97) % W2, (k * 53) % H2, (k * 97) % W2 + 60, (k * 53) % H2 + 30), fill=(86, 72, 62), width=6)
    cv.text((80, 64), "Désenchanter · vieux parchemin foncé", 22, "#d9c7a8")
    PW, PH = 480, 330

    def panel(x0, y0, style):
        x1, y1 = x0 + PW, y0 + PH
        acc = {"now": "accent", "a": "accent", "b": "#6fa8ff"}[style]
        if style == "now":
            cv.d.rectangle((x0, y0, x1, y1), fill=rgb("bg"), outline=rgb("line2"), width=2)
        else:
            pad = 18
            pp = parchment(PW + 2 * pad, PH + 2 * pad, seed=3 if style == "a" else 9)
            cv.img.paste(pp, (x0 - pad, y0 - pad), pp)
        tcol = "text" if style == "now" else "#e4dccd"
        t2 = "text2" if style == "now" else "#a89c88"
        cv.logo(x0 + 18, y0 + 18, 26)
        if style == "now":
            cv.label((x0 + 58, y0 + 38), "Désenchanter · 1", 15)
            cv.text((x1 - 18, y0 + 38), "Ench. 76", 16, "text3", anchor="rs")
            cv.hline(x0 + 18, x1 - 18, y0 + 60)
        else:
            # titre de section : point, titre en capitales, trait fin de la couleur d'accent
            cv.d.ellipse((x0 + 58, y0 + 27, x0 + 66, y0 + 35), fill=rgb(acc))
            cv.text((x0 + 76, y0 + 38), "DÉSENCHANTER · 1", 17, acc if style == "b" else tcol, weight="Medium")
            cv.d.line((x0 + 270, y0 + 31, x1 - 110, y0 + 31), fill=rgb(acc), width=1)
            cv.text((x1 - 22, y0 + 38), "Ench. 76", 16, t2, anchor="rs")
        # objet
        ix, iy, S = x0 + 40, y0 + 80, 58
        if style == "now":
            cv.rrect((ix, iy, ix + S, iy + S), 9, "tile")
            cv.rrect((ix, iy, ix + S, iy + S), 9, "Q2", width=3)
        else:  # comme le bouton des buffs : bords rongés sur une ombre noire, liseré de qualité en dessous
            sys.path.insert(0, str(Path(__file__).resolve().parent))
            from make_textures import grunge_mask
            e = 7
            sh = grunge_mask(256, 11).resize((S + 2 * e, S + 2 * e), Image.LANCZOS)
            cv.img.paste(Image.new("RGB", sh.size, (0, 0, 0)), (ix - e, iy - e), sh.point(lambda v: v * 0.85))
            cv.img.paste(Image.new("RGB", (S, S), (70, 56, 40)), (ix, iy), grunge_mask(256, 7).resize((S, S), Image.LANCZOS))
            cv.d.line((ix + 6, iy + S + 6, ix + S - 6, iy + S + 6), fill=rgb("Q2"), width=2)
        cv.d.line((ix + 14, iy + 44, ix + 44, iy + 14), fill=(190, 160, 120), width=6)
        # bouton
        by = y0 + 190
        if style == "now":
            cv.d.rectangle((x0 + 18, by - 22, x1 - 18, by + 22), outline=rgb(acc), width=2)
            cv.text(((x0 + x1) / 2, by + 7), "Désenchanter", 19, acc, anchor="ms")
        else:
            cv.d.rectangle((x0 + 18, by - 22, x1 - 18, by + 22), fill=(16, 14, 12), outline=rgb(acc), width=1)
            cv.text(((x0 + x1) / 2, by + 7), "Désenchanter", 19, tcol, weight="Medium", anchor="ms")
        cv.text((x1 - 20, by + 52), "Tout mettre à vendre", 16, acc if style != "b" else "#f3d98b", anchor="rs")
        # réglage
        ry = y1 - 40
        cv.text((x0 + 18, ry), "Proposer aussi les bleus et violets", 16, t2)
        if style == "now":
            cv.switch(x1 - 18, ry - 8, True, state_text=False)
        else:  # case à cocher, comme les réglages d'AishUI
            cx = x1 - 40
            cv.d.rectangle((cx, ry - 18, cx + 20, ry + 2), fill=rgb(acc) if style == "a" else (214, 170, 80))
            cv.d.line((cx + 4, ry - 8, cx + 9, ry - 3, cx + 16, ry - 14), fill=(20, 18, 14), width=3)

    for i, (title, st) in enumerate((("Actuel", "now"), ("A · parchemin, accents turquoise d'Hydre", "a"),
                                     ("B · parchemin, accents bleu et or (comme AishUI)", "b"))):
        x0 = 80 + i * 570
        cv.text((x0, 150), title, 18, "#d9c7a8")
        panel(x0, 200, st)
    cv.text((80, 620), "A et B : texture dessinée pour Hydre (bruit, fibres, bords assombris, contour à peine usé), rien repris d'AishUI.", 17, "#a89c88")
    cv.text((80, 650), "Si tu valides : d'abord Désenchanter, puis les autres fenêtres d'Hydre (fenêtre principale, panneaux collés).", 17, "#a89c88")
    return cv.img


def mockup_main_parchment():
    """Fenêtre principale d'Hydre en « vieux parchemin foncé » (maquette, 14/12/2026) : couleur de classe du perso en
    jeu pour tout (logo, rubrique active, titres, curseurs, bouton), cases à cocher dorées à la place des
    interrupteurs. Écran Réglages, druide inventé."""
    cv = Canvas()
    cv.img = Image.new("RGB", (W, H), (58, 50, 44))
    cv.d = ImageDraw.Draw(cv.img)
    for k in range(60):  # sol du jeu
        cv.d.line(((k * 97) % W, (k * 53) % H, (k * 97) % W + 80, (k * 53) % H + 40), fill=(70, 60, 52), width=8)
    pad = 6
    pp = parchment(RIGHT - LEFT + 2 * pad, BOTTOM - TOP + 2 * pad, seed=5)
    cv.img.paste(pp, (LEFT - pad, TOP - pad), pp)
    CL, GOLD, TX, T2, T3, LN = "#ffa95e", "#d6aa50", "#e4dccd", "#a89c88", "#8a7f6e", (52, 46, 40)

    def line(x0, x1, y, col=LN):
        cv.d.line((x0, y, x1, y), fill=col if isinstance(col, tuple) else rgb(col), width=1)

    def faded(x0, x1, y):
        n = x1 - x0
        for i in range(n):
            a = min(1.0, min(i / n, 1 - i / n) * 3.5)
            px = cv.img.getpixel((x0 + i, y))
            cv.img.putpixel((x0 + i, y), tuple(int(p + (c - p) * a * 0.8) for p, c in zip(px, (70, 62, 54))))

    def logo(x, y, s):
        tex = Image.open(REPO / "Hydre" / "Media" / "Textures" / "LogoTint128.tga").convert("RGBA").resize((s, s), Image.LANCZOS)
        col = Image.new("RGB", (s, s), rgb(CL))
        from PIL import ImageChops
        cv.img.paste(ImageChops.multiply(tex.convert("RGB"), col), (x, y), tex.getchannel("A"))

    def check(x, cy, on):
        cv.d.rectangle((x, cy - 11, x + 22, cy + 11), fill=rgb(GOLD) if on else (20, 18, 15),
                       outline=rgb(GOLD) if on else (96, 86, 72), width=1 if on else 2)
        if on:
            cv.d.line((x + 5, cy, x + 10, cy + 5, x + 18, cy - 6), fill=(20, 18, 14), width=3)

    def section(y, title):
        cv.dot(CX0 + 4, y - 7, 4, CL)
        cv.text((CX0 + 20, y), title.upper(), 18, CL, weight="Medium")
        tw = cv.width(title.upper(), 18, "Medium")
        line(int(CX0 + 40 + tw), CX1, y - 7, CL)

    def row(y, title, desc):
        cv.text((CX0, y), title, 26, TX)
        cv.text((CX0, y + 30), desc, 20, T2)
        line(CX0, CX1, y + 60)

    def slider(x0, x1, cy, frac, value):
        cv.rrect((x0, cy - 2, x1, cy + 2), 2, "#5a5046")
        xk = int(x0 + (x1 - x0) * frac)
        cv.rrect((x0, cy - 2, xk, cy + 2), 2, CL)
        cv.dot(xk, cy, 11, TX)
        bx0, bx1 = x1 + 32, x1 + 150
        cv.d.rectangle((bx0, cy - 22, bx1, cy + 22), fill=(16, 14, 12), outline=LN, width=2)
        cv.text((bx1 - 16, cy + 8), value, 22, TX, anchor="rs")

    # menu de gauche
    line(SIDE, SIDE, TOP + 20, LN)
    cv.d.line((SIDE, TOP + 24, SIDE, BOTTOM - 24), fill=LN, width=1)
    logo(78, 86, 52)
    cv.label((150, 122), "Hydre", size=26, color=CL, track=0.55)
    menu = [["Personnages", "Trésor", "Inventaire"], ["Leveling", "Métiers", "Rangement", "Marchand"],
            ["Quêtes", "LFG"], ["Micro-menu", "Curseur", "Buffs et auras", "Macros"]]
    y = 232
    for gi, g in enumerate(menu):
        for name in g:
            cv.text((78, y), name, 24, TX if False else T2)
            y += 52
        if gi < len(menu) - 1:
            faded(78, 330, y - 8)
            y += 50
    cv.label((78, 1272), "6 personnages", size=20, color=T3, track=0.1, upper=False)
    cv.icon("Puzzle32", 286, 1250, 28, T2)
    cv.icon("Gear32", 326, 1250, 28, CL)
    cv.dot(360, 1264, 4, CL)

    # bandeau du haut
    cv.glow(492, 140, 110, CL, 0.22)
    cv.rrect((438, 86, 546, 194), 22, "#181512")
    cv.rrect((438, 86, 546, 194), 22, CL, width=2.5)
    cv.label((570, 114), "En jeu", 17, T2)
    cv.text((570, 150), "Brindille Mousseronce", 32, CL)
    cv.text((570, 179), "Druide · niveau 24 · Darnassus · depuis 38 min", 20, T2)
    for x, lab, big, sub, subc in ((1218, "Trésor · 7 j", "2 416", "+148", "gain"), (1533, "Cette semaine", "9 h 05", "de jeu, 4 persos", T2),
                                   (1787, "Chaque jour", "2 / 6", "", T2), (2020, "Repos plein", "1 / 6", "Grisaille dans 4 h", CL)):
        cv.label((x, 108), lab, 17, T2)
        cv.text((x, 153), big, 44, TX, "Medium")
        if sub:
            cv.text((x, 182), sub, 20, subc)
    line(CX0, CX1, 227)
    for i, n in enumerate(("Move32", "Reload32", "Close32")):
        cv.icon(n, 2092 + i * 50, 52, 26, CL)

    # page Réglages
    SL0, SL1 = 1530, 2028
    section(286, "Affichage")
    row(360, "Taille du texte", "Minimum 10, pour rester lisible quand l'interface du jeu est réduite.")
    slider(SL0, SL1, 364, 0.25, "12")
    row(466, "Échelle de la fenêtre", "Taille de la fenêtre Hydre, indépendante de l'interface du jeu.")
    slider(SL0, SL1, 470, 0.5, "100 %")
    section(600, "Fenêtre")
    row(674, "Verrouiller la position", "Empêche de déplacer la fenêtre par erreur.")
    check(CX1 - 22, 678, False)
    row(780, "Remettre au centre", "Si la fenêtre est sortie de l'écran.")
    cv.d.rectangle((CX1 - 190, 758, CX1, 806), fill=(16, 14, 12), outline=rgb(CL), width=1)
    cv.text((CX1 - 95, 790), "Recentrer", 22, TX, weight="Medium", anchor="ms")
    section(910, "Minicarte")
    row(984, "Bouton de minicarte", "Clic : ouvrir ou fermer Hydre. Glisser : le déplacer autour de la minicarte.")
    check(CX1 - 22, 988, True)
    row(1090, "Infobulles d'objets", "Ajoute aux infobulles ce que possèdent les autres persos du compte.")
    check(CX1 - 22, 1094, True)
    # survol d'une rubrique du menu : rubrique active en blanc, point de la couleur de classe
    return cv.img


def mockup_client_parchment():
    """Client PC en « vieux parchemin foncé » (maquette, 14/12/2026), comme les fenêtres d'Hydre : couleur de classe
    du dernier perso joué (lue dans les sauvegardes d'Hydre ; turquoise s'il n'y en a pas), cases à cocher dorées à
    la place des interrupteurs. Mêmes écrans que maquette-client.png : fenêtre, Quoi de neuf, Réglages."""
    from PIL import ImageChops
    KEY = (19, 17, 15)  # fond provisoire, remplacé ensuite par le parchemin (presque la même couleur)
    saved = dict(C)
    C.update({"bg": "#%02x%02x%02x" % KEY, "accent": C["DRUID"], "text": "#e4dccd", "text2": "#a89c88",
              "text3": "#8a7f6e", "line": "#342e28", "line2": "#3a332c", "edge": "#3a332c", "label": "#5a5046",
              "tile": "#100e0c"})
    try:
        cv = Canvas()
        cv.img = Image.new("RGB", (W, H), (58, 50, 44))
        cv.d = ImageDraw.Draw(cv.img)
        for k in range(60):  # bureau Windows derrière
            cv.d.line(((k * 97) % W, (k * 53) % H, (k * 97) % W + 80, (k * 53) % H + 40), fill=(70, 60, 52), width=8)

        def logo(x, y, size, name="Logo128"):
            tex = Image.open(REPO / "Hydre" / "Media" / "Textures" / "LogoTint128.tga").convert("RGBA")
            tex = tex.resize((size, size), Image.LANCZOS)
            col = Image.new("RGB", (size, size), rgb("accent"))
            cv.img.paste(ImageChops.multiply(tex.convert("RGB"), col), (x, y), tex.getchannel("A"))
        cv.logo = logo

        def switch(x_right, cy, on, state_text=True):  # case à cocher dorée
            x = x_right - 24
            cv.d.rectangle((x, cy - 12, x + 24, cy + 12), fill=(214, 170, 80) if on else (16, 14, 12),
                           outline=(214, 170, 80) if on else (110, 98, 82), width=1 if on else 2)
            if on:
                cv.d.line((x + 5, cy, x + 10, cy + 6, x + 19, cy - 7), fill=(20, 18, 14), width=3)
        cv.switch = switch

        def button(x_right, cy, s, primary=True):
            w = cv.width(s, 22) + 56
            cv.d.rectangle((x_right - w, cy - 26, x_right, cy + 26), fill=(16, 14, 12),
                           outline=rgb("accent" if primary else "line2"), width=1 if primary else 2)
            cv.text((x_right - w / 2, cy), s, 22, "text" if primary else "text2", "Medium", anchor="mm")
            return x_right - w
        cv.button = button

        boxes = ((60, 40, 1110, 640), (60, 680, 1110, 1240), (1170, 40, 2220, 970))
        _client_main(cv, *boxes[0])
        _client_notes(cv, *boxes[1])
        _client_settings(cv, *boxes[2])
        # fond provisoire » parchemin (le contour des fenêtres aussi)
        for x0, y0, x1, y1 in boxes:
            pad = 6
            pp = parchment(x1 - x0 + 2 * pad, y1 - y0 + 2 * pad, seed=x0 + y0)
            region = cv.img.crop((x0 - pad, y0 - pad, x1 + pad, y1 + pad))
            diff = ImageChops.difference(region, Image.new("RGB", region.size, KEY)).convert("L")
            keep = diff.point(lambda v: 255 if v > 3 else 0)  # ce qui n'est pas du fond : on le garde
            out = region.copy()
            out.paste(pp, (0, 0), pp)
            out.paste(region, (0, 0), keep)
            edge = Image.new("L", region.size, 0)  # le liseré droit des fenêtres disparaît
            ImageDraw.Draw(edge).rectangle((pad - 2, pad - 2, region.size[0] - pad + 1, region.size[1] - pad + 1),
                                           outline=255, width=4)
            bgfill = region.copy()
            bgfill.paste(pp, (0, 0), pp)
            out.paste(bgfill, (0, 0), edge)
            cv.img.paste(out, (x0 - pad, y0 - pad))
        cv.text((1170, 1040), "Couleur : celle de la classe du dernier perso joué (ici un druide), lue dans les", 19,
                "#d9c7a8")
        cv.text((1170, 1070), "sauvegardes d'Hydre ; turquoise tant qu'aucun perso n'est connu.", 19, "#d9c7a8")
        cv.text((1170, 1110), "Icône près de l'horloge et son menu : ceux de Windows, inchangés.", 19, "#d9c7a8")
        return cv.img
    finally:
        C.clear()
        C.update(saved)


def mockup_micro_menu_parchment():
    """Micro-menu d'Hydre en « vieux parchemin foncé » (maquette, 15/12/2026), comme les fenêtres : barres et heure sur
    du parchemin au contour à peine usé, infobulle aussi. A : icônes gris chaud, survol blanc ; B : icônes de la couleur
    de classe du perso en jeu, survol blanc. Repères (talents, courrier, quêtes, amis) inchangés. Druide inventé.
    Icônes : les textures du jeu (Micro*32)."""
    from PIL import ImageChops
    W2, H2 = 1800, 1180
    CL, TX, T2 = C["DRUID"], "#e4dccd", "#a89c88"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.label((80, 64), "Micro-menu · vieux parchemin foncé")
    cv.hline(80, W2 - 80, 82)
    GY = 120
    cv.d.rectangle((0, GY, W2, H2), fill=(52, 60, 48))  # le jeu
    cv.d.rectangle((0, GY, W2, GY + 420), fill=(74, 86, 98))
    cv.d.ellipse((-200, GY + 380, 900, H2 + 300), fill=(60, 70, 52))
    cv.d.ellipse((700, GY + 420, 2100, H2 + 300), fill=(66, 74, 54))
    seed = [30]

    def plate(x0, y0, x1, y1):
        """Morceau de parchemin au contour à peine usé, avec une ombre douce dessous."""
        seed[0] += 1
        sh = Image.new("L", (int(x1 - x0) + 24, int(y1 - y0) + 24), 0)
        ImageDraw.Draw(sh).rectangle((12, 14, sh.width - 12, sh.height - 8), fill=110)
        from PIL import ImageFilter
        sh = sh.filter(ImageFilter.GaussianBlur(6))
        cv.img.paste(Image.new("RGB", sh.size, (0, 0, 0)), (int(x0) - 12, int(y0) - 12), sh)
        pp = parchment(int(x1 - x0) + 8, int(y1 - y0) + 8, seed=seed[0])
        cv.img.paste(pp, (int(x0) - 4, int(y0) - 4), pp)

    def icon(name, cx, cy, n, color):
        tex = Image.open(REPO / "Hydre" / "Media" / "Textures" / f"{name}.tga").convert("RGBA")
        tex = tex.resize((n, n), Image.LANCZOS)
        col = Image.new("RGB", (n, n), rgb(color))
        cv.img.paste(ImageChops.multiply(tex.convert("RGB"), col), (int(cx - n / 2), int(cy - n / 2)), tex.getchannel("A"))

    LEFT_ = [("LogoTint64", None), ("MicroChar32", None), ("MicroBook32", None), ("MicroTalents32", ("dot", CL)),
             ("MicroQuests32", ("6", "gold")), ("MicroMap32", None)]
    RIGHT_ = [("MicroMail32", ("dot", CL)), ("MicroHearth32", None), ("MicroSocial32", ("3", "gain")),
              ("MicroGuild32", ("12", "gain")), ("MicroBags32", ("12", T2)), ("Reload32", None), ("MicroMenu32", None)]
    STEP, N = 60, 28

    def bar(cx, cy, icol, hover):
        cw, h = 100, 50
        plate(cx - cw / 2, cy - h / 2 + 3, cx + cw / 2, cy + h / 2 - 3)
        cv.text((cx, cy), "21:47", 22, TX, weight="Medium", anchor="mm")
        out = {}
        for side, items in ((-1, LEFT_), (1, RIGHT_)):
            inner = cx + side * (cw / 2 + 12)
            outer = inner + side * (len(items) * STEP + 12)
            plate(min(inner, outer), cy - h / 2, max(inner, outer), cy + h / 2)
            for i, (name, mark) in enumerate(items):
                k = i if side == 1 else len(items) - 1 - i
                icx = inner + side * (6 + STEP * (k + 0.5))
                out[name] = icx
                if name == "LogoTint64":
                    icon(name, icx, cy, N + 4, CL)
                else:
                    icon(name, icx, cy, N, "white" if hover == name else icol)
                if hover == name:
                    cv.d.line((icx - 10, cy + 20, icx + 10, cy + 20), fill=rgb(CL), width=2)
                if mark:
                    mx, my = icx + 13, cy - 12
                    if mark[0] == "dot":
                        cv.dot(int(mx), int(my), 4, mark[1])
                    else:
                        cv.text((mx + 4, my + 4), mark[0], 13, mark[1], weight="Medium", anchor="ms")
        return out

    def tip(x0, y0):
        w, rows = 440, [("27  Ronce Vive", "Sombrivage", "DRUID"), ("41  Thalia Brisevent", "Strangleronce", "MAGE"),
                        ("12  Bruno Pied-de-Fer", "Dun Morogh · absent", "WARRIOR")]
        h = 70 + len(rows) * 30 + 34
        plate(x0, y0, x0 + w, y0 + h)
        cv.dot(x0 + 22, y0 + 30, 4, CL)
        cv.text((x0 + 36, y0 + 36), "AMIS", 18, CL, weight="Medium")
        cv.d.line((x0 + 96, y0 + 30, x0 + w - 130, y0 + 30), fill=rgb(CL), width=1)
        cv.text((x0 + w - 20, y0 + 36), "3 en ligne", 17, T2, anchor="rs")
        y = y0 + 74
        for lt, rt, lc in rows:
            cv.text((x0 + 20, y), lt, 17, lc)
            cv.text((x0 + w - 20, y), rt, 17, T2, anchor="rs")
            y += 30
        cv.text((x0 + 20, y + 6), "Clic : la liste d'amis du jeu", 15, "#8a7f6e")

    for title, icol, cy in (("A · icônes gris chaud, survol blanc", T2, GY + 100),
                            ("B · icônes de la couleur de classe, survol blanc", CL, GY + 580)):
        cv.label((80, cy - 50), title, color=TX)
        xs = bar(1000, cy + 20, icol, "MicroSocial32")
        tip(int(xs["MicroSocial32"] - 60), cy + 66)
        cv.label((120, cy + 110), "Au repos", color=TX)
        plate(160, cy + 135, 260, cy + 179)
        cv.text((210, cy + 157), "21:47", 22, TX, weight="Medium", anchor="mm")
    cv.text((80, H2 - 50), "Le reste ne change pas : mêmes raccourcis, mêmes réglages, même place (mode édition) ; "
            "les réglages du micro-menu montrent la barre de la même façon.", 18, TX)
    return cv.img


def mockup_micro_lfg_icon():
    """Nouvelle icône LFG du micro-menu (maquette, 15/12/2026) : l'ancienne (trois personnes) ressemblait trop à celle
    des amis. Quatre essais au même trait que les autres icônes (make_textures.micro_icon), sur la barre en parchemin
    d'un seul bloc, à côté de la guilde et des amis ; en grand puis à la taille du jeu. Chaman inventé."""
    from PIL import ImageChops
    import make_textures as MT

    def lfg_draw(kind):
        def draw(d, b):
            w, c, r = b * MT.STROKE, b / 2, b * 0.36

            def P(x, y):
                return (c + x * r, c + y * r)

            def ring(x0, y0, x1, y1):
                a, z = P(x0, y0), P(x1, y1)
                d.ellipse((a[0] - w / 2, a[1] - w / 2, z[0] + w / 2, z[1] + w / 2), fill=255)
                d.ellipse((a[0] + w / 2, a[1] + w / 2, z[0] - w / 2, z[1] - w / 2), fill=0)

            def path(*pts):
                for i in range(len(pts) - 1):
                    MT._round_line(d, P(*pts[i]), P(*pts[i + 1]), w)

            def dot(x, y, k=0.75):
                x, y = P(x, y)
                d.ellipse((x - w * k, y - w * k, x + w * k, y + w * k), fill=255)

            if kind == "a":  # loupe, une tête dedans : « chercher quelqu'un »
                ring(-0.95, -0.95, 0.4, 0.4)
                MT._round_line(d, P(0.36, 0.36), P(0.92, 0.92), w * 1.5)
                ring(-0.42, -0.62, -0.13, -0.33)
                a, z = P(-0.62, -0.2), P(0.07, 0.5)
                d.arc((a[0], a[1], z[0], z[1]), 200, 340, fill=255, width=round(w))
            elif kind == "b":  # porte de donjon : arche, battants, marche
                a, z = P(-0.62, -0.95), P(0.62, 0.3)
                d.arc((a[0], a[1], z[0], z[1]), 180, 360, fill=255, width=round(w))
                path((-0.62, -0.33), (-0.62, 0.78))
                path((0.62, -0.33), (0.62, 0.78))
                path((0, -0.95), (0, 0.78))
                path((-0.95, 0.78), (0.95, 0.78))
                dot(-0.2, 0.2, 0.55)
                dot(0.2, 0.2, 0.55)
            elif kind == "c":  # deux épées croisées : « partir à l'aventure à plusieurs »
                for s in (-1, 1):
                    path((-0.85 * s, -0.85), (0.6 * s, 0.6))
                    path((0.32 * s, 0.82), (0.82 * s, 0.32))
                    path((0.68 * s, 0.68), (0.92 * s, 0.92))
            elif kind == "d":  # trois pastilles reliées en triangle (le groupe) et une loupe
                ring(-0.95, -0.95, -0.25, -0.25)
                ring(0.25, -0.95, 0.95, -0.25)
                ring(-0.35, 0.05, 0.35, 0.75)
                path((-0.25, -0.6), (0.25, -0.6))
                path((-0.48, -0.25), (-0.25, 0.12))
                path((0.48, -0.25), (0.25, 0.12))
        return draw

    W2, H2 = 1800, 1120
    CL, TX, T2 = C["SHAMAN"], "#e4dccd", "#a89c88"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.label((80, 64), "Micro-menu · nouvelle icône LFG")
    cv.hline(80, W2 - 80, 82)
    cv.d.rectangle((0, 110, W2, H2), fill=(58, 62, 66))
    cv.d.ellipse((-300, 600, 1100, H2 + 400), fill=(66, 60, 50))

    def paste_icon(img, cx, cy, color):
        col = Image.new("RGB", img.size, rgb(color))
        cv.img.paste(ImageChops.multiply(img.convert("RGB"), col), (int(cx - img.width / 2), int(cy - img.height / 2)),
                     img.getchannel("A"))

    def tex(name, n):
        t = Image.open(REPO / "Hydre" / "Media" / "Textures" / f"{name}.tga").convert("RGBA")
        return t.resize((n, n), Image.LANCZOS)

    variants = [("A · loupe, une tête dedans", "a", "chercher quelqu'un"),
                ("B · porte de donjon", "b", "entrer dans un donjon"),
                ("C · deux épées croisées", "c", "partir se battre à plusieurs"),
                ("D · trois ronds reliés", "d", "un groupe qui se forme")]
    for i, (title, k, hint) in enumerate(variants):
        col, row = i % 2, i // 2
        x0, y0 = 80 + col * 840, 150 + row * 470
        cv.text((x0, y0), title, 22, TX, weight="Medium")
        cv.text((x0, y0 + 30), hint, 17, T2)
        big = MT.white_shape(160, lfg_draw(k))
        paste_icon(big, x0 + 110, y0 + 170, CL)
        # à la taille du jeu (x2 pour la maquette), barre d'un seul bloc : guilde, amis, LFG, heure
        bw, bh = 520, 70
        bx, by = x0 + 240, y0 + 125
        bar = MT.parchment_bar(1024, 128, 23).resize((bw + 20, bh + 16), Image.LANCZOS)
        cv.img.paste(bar, (bx - 10, by - 8), bar)
        N, step = 44, 84
        items = [tex("MicroGuild32", N), tex("MicroSocial32", N), MT.white_shape(N, lfg_draw(k))]
        for j, im in enumerate(items):
            paste_icon(im, bx + 50 + j * step, by + bh / 2, CL)
        cv.text((bx + 50 + step + 26, by + 18), "6", 17, "#ffffff", weight="Medium", anchor="mm")
        cv.text((bx + 50 + 3 * step + 70, by + bh / 2), "12:23", 36, TX, weight="Medium", anchor="mm")
        # taille réelle (32 px)
        cv.text((bx, y0 + 250), "taille réelle", 15, T2)
        sb = MT.parchment_bar(1024, 128, 23).resize((150, 40), Image.LANCZOS)
        cv.img.paste(sb, (bx, y0 + 265), sb)
        for j, im in enumerate([tex("MicroGuild32", 22), tex("MicroSocial32", 22), MT.white_shape(22, lfg_draw(k))]):
            paste_icon(im, bx + 30 + j * 44, y0 + 285, CL)
    cv.text((80, H2 - 50), "Même trait, même couleur de classe et même survol que les autres icônes ; seule l'icône LFG change.",
            18, TX)
    return cv.img


def mockup_micro_heritage_icon():
    """Icône « Héritage » du micro-menu (maquette, 15/12/2026) : raccourci vers la fenêtre « Suivi de la progression »
    du jeu (points d'héritage, touche Y). Quatre essais au même trait que les autres icônes (make_textures.micro_icon),
    sur la barre en parchemin, à côté de la guilde et du LFG ; en grand puis à la taille du jeu. Chaman inventé."""
    from PIL import ImageChops
    import make_textures as MT

    def her_draw(kind):
        def draw(d, b):
            w, c, r = b * MT.STROKE, b / 2, b * 0.36

            def P(x, y):
                return (c + x * r, c + y * r)

            def ring(x0, y0, x1, y1):
                a, z = P(x0, y0), P(x1, y1)
                d.ellipse((a[0] - w / 2, a[1] - w / 2, z[0] + w / 2, z[1] + w / 2), fill=255)
                d.ellipse((a[0] + w / 2, a[1] + w / 2, z[0] - w / 2, z[1] - w / 2), fill=0)

            def path(*pts):
                for i in range(len(pts) - 1):
                    MT._round_line(d, P(*pts[i]), P(*pts[i + 1]), w)

            def dot(x, y, k=0.75):
                x, y = P(x, y)
                d.ellipse((x - w * k, y - w * k, x + w * k, y + w * k), fill=255)

            if kind == "a":  # couronne à trois pointes, bandeau dessous
                path((-0.9, 0.45), (-0.9, -0.55), (-0.45, -0.05), (0, -0.85), (0.45, -0.05), (0.9, -0.55), (0.9, 0.45),
                     (-0.9, 0.45))
                path((-0.9, 0.8), (0.9, 0.8))
                for x, y in ((-0.9, -0.55), (0, -0.85), (0.9, -0.55)):
                    dot(x, y - 0.12, 0.8)
            elif kind == "b":  # médaille : rond, étoile en creux suggérée par un point, deux rubans
                ring(-0.55, -0.35, 0.55, 0.75)
                path((-0.45, -0.3), (-0.7, -0.95))
                path((0.45, -0.3), (0.7, -0.95))
                path((-0.7, -0.95), (-0.2, -0.95))
                path((0.7, -0.95), (0.2, -0.95))
                dot(0, 0.2, 1.1)
            elif kind == "c":  # coffre : caisse, couvercle bombé, serrure
                path((-0.95, -0.15), (0.95, -0.15), (0.95, 0.85), (-0.95, 0.85), (-0.95, -0.15))
                a, z = P(-0.95, -0.95), P(0.95, 0.65)
                d.arc((a[0], a[1], z[0], z[1]), 180, 360, fill=255, width=round(w))
                path((-0.95, -0.15), (-0.95, -0.25))
                path((0.95, -0.15), (0.95, -0.25))
                x0, y0 = P(-0.16, 0.05)
                x1, y1 = P(0.16, 0.45)
                d.rectangle((x0, y0, x1, y1), fill=255)
            elif kind == "d":  # écu couronné (comme l'emblème de la fenêtre du jeu)
                path((-0.7, -0.3), (0.7, -0.3), (0.7, 0.35), (0, 0.95), (-0.7, 0.35), (-0.7, -0.3))
                path((-0.7, -0.45), (-0.7, -0.95), (-0.25, -0.65), (0, -1.0), (0.25, -0.65), (0.7, -0.95), (0.7, -0.45))
        return draw

    W2, H2 = 1800, 1120
    CL, TX, T2 = C["SHAMAN"], "#e4dccd", "#a89c88"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.label((80, 64), "Micro-menu · icône Héritage (touche Y)")
    cv.hline(80, W2 - 80, 82)
    cv.d.rectangle((0, 110, W2, H2), fill=(58, 62, 66))
    cv.d.ellipse((-300, 600, 1100, H2 + 400), fill=(66, 60, 50))

    def paste_icon(img, cx, cy, color):
        col = Image.new("RGB", img.size, rgb(color))
        cv.img.paste(ImageChops.multiply(img.convert("RGB"), col), (int(cx - img.width / 2), int(cy - img.height / 2)),
                     img.getchannel("A"))

    def tex(name, n):
        t = Image.open(REPO / "Hydre" / "Media" / "Textures" / f"{name}.tga").convert("RGBA")
        return t.resize((n, n), Image.LANCZOS)

    variants = [("A · couronne", "a", "ce que tu as gagné sur le compte"),
                ("B · médaille à rubans", "b", "une récompense"),
                ("C · coffre", "c", "les objets d'héritage débloqués"),
                ("D · écu couronné", "d", "l'emblème de la fenêtre du jeu (proche de l'écu de la guilde)")]
    for i, (title, k, hint) in enumerate(variants):
        col, row = i % 2, i // 2
        x0, y0 = 80 + col * 840, 150 + row * 470
        cv.text((x0, y0), title, 22, TX, weight="Medium")
        cv.text((x0, y0 + 30), hint, 17, T2)
        big = MT.white_shape(160, her_draw(k))
        paste_icon(big, x0 + 110, y0 + 170, CL)
        bw, bh = 520, 70
        bx, by = x0 + 240, y0 + 125
        bar = MT.parchment_bar(1024, 128, 23).resize((bw + 20, bh + 16), Image.LANCZOS)
        cv.img.paste(bar, (bx - 10, by - 8), bar)
        N, step = 44, 84
        items = [tex("MicroGuild32", N), tex("MicroLfg32", N), MT.white_shape(N, her_draw(k))]
        for j, im in enumerate(items):
            paste_icon(im, bx + 50 + j * step, by + bh / 2, CL)
        cv.text((bx + 50 + 3 * step + 70, by + bh / 2), "12:23", 36, TX, weight="Medium", anchor="mm")
        cv.text((bx, y0 + 250), "taille réelle", 15, T2)
        sb = MT.parchment_bar(1024, 128, 23).resize((150, 40), Image.LANCZOS)
        cv.img.paste(sb, (bx, y0 + 265), sb)
        for j, im in enumerate([tex("MicroGuild32", 22), tex("MicroLfg32", 22), MT.white_shape(22, her_draw(k))]):
            paste_icon(im, bx + 30 + j * 44, y0 + 285, CL)
    cv.text((80, H2 - 50), "Clic : ouvre la fenêtre « Suivi de la progression » du jeu, comme la touche Y ; "
            "infobulle : « Héritage », touche Y.", 18, TX)
    return cv.img


def mockup_micro_curator_icon():
    """Icône « Curator » du micro-menu (maquette, 20/12/2026) : raccourci vers l'album de l'addon Curator (cartes des
    créatures), s'il est installé ; ses images sont réservées par son auteur, l'icône est dessinée ici. Quatre essais au même trait que les autres icônes (make_textures.micro_icon),
    sur la barre en parchemin, à côté de la guilde et du LFG ; en grand puis à la taille du jeu. Chaman inventé."""
    from PIL import ImageChops
    import make_textures as MT

    def cur_draw(kind):
        def draw(d, b):
            w, c, r = b * MT.STROKE, b / 2, b * 0.36

            def P(x, y):
                return (c + x * r, c + y * r)

            def ring(x0, y0, x1, y1):
                a, z = P(x0, y0), P(x1, y1)
                d.ellipse((a[0] - w / 2, a[1] - w / 2, z[0] + w / 2, z[1] + w / 2), fill=255)
                d.ellipse((a[0] + w / 2, a[1] + w / 2, z[0] - w / 2, z[1] - w / 2), fill=0)

            def path(*pts):
                for i in range(len(pts) - 1):
                    MT._round_line(d, P(*pts[i]), P(*pts[i + 1]), w)

            def dot(x, y, k=0.75):
                x, y = P(x, y)
                d.ellipse((x - w * k, y - w * k, x + w * k, y + w * k), fill=255)

            if kind == "a":  # une carte, coins arrondis, losange au milieu
                path((-0.62, -0.95), (0.62, -0.95), (0.62, 0.95), (-0.62, 0.95), (-0.62, -0.95))
                path((0, -0.5), (0.34, 0), (0, 0.5), (-0.34, 0), (0, -0.5))
            elif kind == "b":  # trois cartes en éventail, losange de A (retenue : make_textures.micro_icon)
                return MT.micro_icon("curator")(d, b)
            elif kind == "c":  # album ouvert, une carte sur chaque page
                path((0, -0.7), (-0.95, -0.9), (-0.95, 0.7), (0, 0.9), (0.95, 0.7), (0.95, -0.9), (0, -0.7), (0, 0.9))
                path((-0.72, -0.5), (-0.25, -0.42), (-0.25, 0.25), (-0.72, 0.17), (-0.72, -0.5))
                path((0.25, -0.42), (0.72, -0.5), (0.72, 0.17), (0.25, 0.25), (0.25, -0.42))
            elif kind == "d":  # gemme taillée, comme un joyau de collection
                path((-0.95, -0.3), (-0.5, -0.85), (0.5, -0.85), (0.95, -0.3), (0, 0.95), (-0.95, -0.3))
                path((-0.95, -0.3), (0.95, -0.3))
                path((-0.3, -0.85), (-0.42, -0.3), (0, 0.95))
                path((0.3, -0.85), (0.42, -0.3), (0, 0.95))
        return draw

    W2, H2 = 1800, 1120
    CL, TX, T2 = C["SHAMAN"], "#e4dccd", "#a89c88"
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.label((80, 64), "Micro-menu · raccourci Curator (si l'addon est installé)")
    cv.hline(80, W2 - 80, 82)
    cv.d.rectangle((0, 110, W2, H2), fill=(58, 62, 66))
    cv.d.ellipse((-300, 600, 1100, H2 + 400), fill=(66, 60, 50))

    def paste_icon(img, cx, cy, color):
        col = Image.new("RGB", img.size, rgb(color))
        cv.img.paste(ImageChops.multiply(img.convert("RGB"), col), (int(cx - img.width / 2), int(cy - img.height / 2)),
                     img.getchannel("A"))

    def tex(name, n):
        t = Image.open(REPO / "Hydre" / "Media" / "Textures" / f"{name}.tga").convert("RGBA")
        return t.resize((n, n), Image.LANCZOS)

    variants = [("A · une carte", "a", "une carte à collectionner"),
                ("B · trois cartes en éventail (retenue, avec le losange de A)", "b", "une main de cartes, la collection"),
                ("C · album ouvert", "c", "l'album qu'on remplit zone par zone"),
                ("D · gemme taillée", "d", "un joyau, proche du bouton de Curator près de la minicarte")]
    for i, (title, k, hint) in enumerate(variants):
        col, row = i % 2, i // 2
        x0, y0 = 80 + col * 840, 150 + row * 470
        cv.text((x0, y0), title, 22, TX, weight="Medium")
        cv.text((x0, y0 + 30), hint, 17, T2)
        big = MT.white_shape(160, cur_draw(k))
        paste_icon(big, x0 + 110, y0 + 170, CL)
        bw, bh = 520, 70
        bx, by = x0 + 240, y0 + 125
        bar = MT.parchment_bar(1024, 128, 23).resize((bw + 20, bh + 16), Image.LANCZOS)
        cv.img.paste(bar, (bx - 10, by - 8), bar)
        N, step = 44, 84
        items = [tex("MicroLfg32", N), tex("MicroHeritage32", N), MT.white_shape(N, cur_draw(k))]
        for j, im in enumerate(items):
            paste_icon(im, bx + 50 + j * step, by + bh / 2, CL)
        cv.text((bx + 50 + 3 * step + 70, by + bh / 2), "12:23", 36, TX, weight="Medium", anchor="mm")
        cv.text((bx, y0 + 250), "taille réelle", 15, T2)
        sb = MT.parchment_bar(1024, 128, 23).resize((150, 40), Image.LANCZOS)
        cv.img.paste(sb, (bx, y0 + 265), sb)
        for j, im in enumerate([tex("MicroLfg32", 22), tex("MicroHeritage32", 22), MT.white_shape(22, cur_draw(k))]):
            paste_icon(im, bx + 30 + j * 44, y0 + 285, CL)
    cv.text((80, H2 - 50), "Clic : ouvre l'album de Curator (comme /curator) ; infobulle : « Curator » ; "
            "absent de la barre quand Curator n'est pas installé.", 18, TX)
    return cv.img


def mockup_buff_button_style():
    """Bouton des buffs à la volée, nouvel habillage (maquette, 14/12/2026, 2e essai, idée vue dans AishCore : rien
    repris, masque dessiné ici) : icône aux bords rongés, posée sur une ombre noire rongée un peu plus grande, touche
    en petit en haut à droite, contour noir. En grand, puis à la taille du jeu à côté de boutons d'action."""
    import random
    from PIL import ImageFilter
    def _walk(rnd, n, amp):
        """Profil d'un bord : marche au hasard lissée, une valeur par pixel."""
        v, out = 0.0, []
        for _ in range(n):
            v = v * 0.92 + rnd.gauss(0, amp)
            out.append(v)
        return out

    def grunge_mask(n=256, seed=7):
        """Masque « bords rongés » dessiné ici (rien repris d'un autre addon) : carré blanc aux bords irréguliers, de
        courts coups de pinceau et quelques taches près des bords."""
        rnd = random.Random(seed)
        m = Image.new("L", (n, n), 0)
        px = m.load()
        inset = n * 0.08
        prof = [_walk(rnd, n, n * 0.006) for _ in range(4)]
        fine = [[rnd.gauss(0, n * 0.006) for _ in range(n)] for _ in range(4)]
        for y in range(n):
            for x in range(n):
                l = inset + prof[0][y] + fine[0][y]
                r = n - inset - prof[1][y] - fine[1][y]
                t = inset + prof[2][x] + fine[2][x]
                b = n - inset - prof[3][x] - fine[3][x]
                if l < x < r and t < y < b:
                    px[x, y] = 255
        d = ImageDraw.Draw(m)
        # courts coups de pinceau : des bouts de bord qui dépassent ou rentrent
        for _ in range(int(n * 0.12)):
            side, s = rnd.randrange(4), rnd.uniform(inset, n - inset)
            ln, w = rnd.uniform(n * 0.02, n * 0.07), max(1, int(rnd.uniform(1, n * 0.01)))
            col = 255 if rnd.random() < 0.5 else 0
            e = inset + (rnd.uniform(-ln, 0) if col == 255 else rnd.uniform(0, n * 0.01))
            if side == 0: d.line((e, s, e + ln, s), fill=col, width=w)
            elif side == 1: d.line((n - e, s, n - e - ln, s), fill=col, width=w)
            elif side == 2: d.line((s, e, s, e + ln), fill=col, width=w)
            else: d.line((s, n - e, s, n - e - ln), fill=col, width=w)
        for _ in range(int(n * 0.03)):  # petites taches près des bords
            r = abs(rnd.gauss(0, n * 0.01)) + 1
            a, b2 = rnd.uniform(inset, inset + n * 0.12), rnd.uniform(inset, n - inset)
            x, y = rnd.choice(((a, b2), (n - a, b2), (b2, a), (b2, n - a)))
            d.ellipse((x - r, y - r, x + r, y + r), fill=0)
        return m.filter(ImageFilter.GaussianBlur(n / 400))

    W2, H2 = 1800, 1060
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.label((80, 64), "Buffs à la volée · habillage du bouton · bords rongés")
    cv.hline(80, W2 - 80, 82)
    MASK, SHADOW = grunge_mask(256, 7), grunge_mask(256, 11)

    def shield(n):
        im = Image.new("RGB", (n, n), (38, 40, 92))
        d = ImageDraw.Draw(im)
        for i in range(12):
            k = i / 12
            d.ellipse((n * (0.05 + k * 0.2), n * (0.05 + k * 0.2), n * (0.95 - k * 0.2), n * (0.95 - k * 0.2)),
                      fill=(int(70 + 90 * k), int(60 + 40 * k), int(150 + 80 * k)))
        pts = [(n * 0.5, n * 0.14), (n * 0.8, n * 0.26), (n * 0.76, n * 0.58), (n * 0.5, n * 0.88),
               (n * 0.24, n * 0.58), (n * 0.2, n * 0.26)]
        d.polygon(pts, fill=(20, 22, 30), outline=(150, 170, 230), width=max(1, n // 40))
        return im

    def outlined(x, y, key, fs, col):
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)):
            k = max(1, fs // 14)
            cv.text((x + dx * k, y + dy * k), key, fs, "#000000", weight="Medium", anchor="rs")
        cv.text((x, y), key, fs, col, weight="Medium", anchor="rs")

    def button(x, y, n, key, keycol, style):
        x, y, n = int(x), int(y), int(n)
        if style == "now":
            b = max(2, n // 28)
            cv.d.rectangle((x, y, x + n, y + n), fill=rgb("#9cc8f5"))
            cv.img.paste(shield(n - 2 * b), (x + b, y + b))
            fs = max(12, int(n * 0.24))
            tw = cv.width(key, fs) + fs * 0.6
            px, py = x + n - tw / 2, y + n - fs * 0.2
            cv.d.rectangle((px - tw / 2, py - fs * 0.7, px + tw / 2, py + fs * 0.7), fill=rgb("#111214"),
                           outline=rgb("label"), width=1)
            cv.text((px, py + fs * 0.36), key, fs, "text", anchor="ms")
            return
        if style == "slot":  # case vide (pour comparer : l'ombre seule)
            m = SHADOW.resize((n, n), Image.LANCZOS).point(lambda v: v * 0.55)
            cv.img.paste(Image.new("RGB", (n, n), (0, 0, 0)), (x, y), m)
            return
        # ombre noire rongée, un peu plus grande, puis l'icône aux bords rongés
        e = int(n * 0.10)
        sm = SHADOW.resize((n + 2 * e, n + 2 * e), Image.LANCZOS).filter(ImageFilter.GaussianBlur(max(1, n / 60)))
        cv.img.paste(Image.new("RGB", sm.size, (0, 0, 0)), (x - e, y - e), sm.point(lambda v: v * 0.85))
        cv.img.paste(shield(n), (x, y), MASK.resize((n, n), Image.LANCZOS))
        fs = max(11, int(n * 0.24))
        outlined(x + n - n * 0.06, y + fs + n * 0.04, key, fs, keycol)

    cols = [("Actuel", None, "now"), ("A · touche bleue", "#6fa8ff", "new"), ("B · touche gris clair", "#d9dbe0", "new")]
    for i, (title, kc, st) in enumerate(cols):
        x0 = 90 + i * 560
        cv.text((x0, 150), title, 17, "text")
        cv.d.rectangle((x0, 170, x0 + 500, 470), fill=(92, 50, 24))
        button(x0 + 150, 210, 200, "S3", kc, st)

    GY = 540
    cv.d.rectangle((0, GY, W2, H2), fill=(92, 50, 24))
    rnd = random.Random(3)
    for k in range(70):
        xx, yy = rnd.uniform(0, W2), rnd.uniform(GY, H2)
        cv.d.line((xx, yy, xx + 30, yy - 18), fill=(120, 70, 34), width=3)
    cv.text((W2 / 2, H2 - 40), "(le jeu · taille réelle)", 22, "#c9a27a", anchor="ms")
    for i, (title, kc, st) in enumerate(cols):
        x0 = 140 + i * 560
        cv.text((x0, GY + 70), title.split(" · ")[0], 18, "#f0dcc0")
        button(x0 + 40, GY + 120, 44, "S3", kc, st)
        button(x0 + 40, GY + 250, 60, "S3", kc, st)
        cv.text((x0 + 120, GY + 150), "44 px", 15, "#e0c8a8")
        cv.text((x0 + 120, GY + 286), "60 px", 15, "#e0c8a8")
        if st == "new":  # case vide à côté, pour voir l'ombre seule
            button(x0 + 210, GY + 250, 60, "", kc, "slot")
            cv.text((x0 + 290, GY + 286), "case vide", 15, "#e0c8a8")
    return cv.img


# --------------------------------------------------------------------------- HydreUI : sous-rubriques des cadres
UI_MENU = ["Cadres d'unité", "Groupe et raid", "Barres d'action", "Minicarte", "Infobulles"]
UF_SUBS = ["Général", "Joueur", "Cible", "Cible de la cible", "Ressources", "Focalisation", "Barre d'incantation"]


def _ui_canvas(w, h):
    cv = Canvas()
    cv.img = Image.new("RGB", (w, h), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    return cv


def _ui_choice(cv, x_right, cy, items, active, disabled=()):
    """Boutons à choix : case encadrée, choix séparés d'un trait fin ; actif sur fond sombre en blanc."""
    size, pad, h = 18, 22, 40
    ws = [cv.width(s, size) + pad * 2 for s in items]
    x0 = x_right - sum(ws) - (len(items) - 1)
    cv.d.rectangle((x0, cy - h // 2, x_right, cy + h // 2), fill=rgb("tile"), outline=rgb("line2"), width=2)
    x = x0
    for i, (s, w) in enumerate(zip(items, ws)):
        if s == active:
            cv.d.rectangle((x + 2, cy - h // 2 + 2, x + w, cy + h // 2 - 2), fill=rgb("bg"))
        col = "white" if s == active else ("#4a4c52" if s in disabled else "text2")
        cv.text((x + w / 2, cy + 6), s, size, col, anchor="ms")
        x += w
        if i < len(items) - 1:
            cv.d.line((x, cy - h // 2 + 2, x, cy + h // 2 - 2), fill=rgb("line2"), width=2)
            x += 1


def _ui_drop(cv, x_right, cy, s, w=270):
    cv.d.rectangle((x_right - w, cy - 20, x_right, cy + 20), fill=rgb("tile"), outline=rgb("line2"), width=2)
    cv.text((x_right - w + 16, cy + 6), s, 18, "text")
    cv.text((x_right - 16, cy + 5), "v", 15, "text2", anchor="rs")


def _ui_slider(cv, x_right, cy, frac, value, w=230):
    x1 = x_right - 112
    x0 = x1 - w
    cv.rrect((x0, cy - 2, x1, cy + 3), 2, "label")
    xk = int(x0 + w * frac)
    cv.rrect((x0, cy - 2, xk, cy + 3), 2, "accent")
    cv.dot(xk, cy, 10, "white")
    cv.d.rectangle((x_right - 92, cy - 20, x_right, cy + 20), fill=rgb("tile"), outline=rgb("line2"), width=2)
    cv.text((x_right - 14, cy + 6), value, 18, "text", anchor="rs")


def _ui_switch(cv, x_right, cy, on):
    w, h = 64, 34
    x0 = x_right - w
    cv.rrect((x0, cy - h // 2, x_right, cy + h // 2), h // 2, "accent" if on else "label")
    k = h - 8
    kx = x_right - 4 - k if on else x0 + 4
    cv.dot(kx + k // 2, cy, k // 2, "white" if on else "text")
    cv.text((x0 - 16, cy + 6), "Activé" if on else "Désactivé", 16, "text2" if on else "text3", anchor="rs")


class _Rows:
    """Lignes de réglages (comme Widgets:Rows d'HydreUI) : section soulignée, puis titre (et explication) à gauche,
    réglage à droite, trait fin dessous."""

    def __init__(self, cv, x0, x1, y):
        self.cv, self.x0, self.x1, self.y = cv, x0, x1, y

    def section(self, s, first=False):
        if not first:
            self.y += 30
        self.cv.label((self.x0, self.y + 16), s, 15)
        self.y += 26
        self.cv.hline(self.x0, self.x1, self.y)

    def row(self, title, desc=None, ctl=None, *args, **kw):
        cv, h = self.cv, 64
        cy = self.y + h // 2
        if desc:
            cv.text((self.x0, cy - 4), title, 21, "text")
            cv.text((self.x0, cy + 20), desc, 15, "text2")
        else:
            cv.text((self.x0, cy + 7), title, 21, "text")
        if ctl:
            ctl(cv, self.x1, cy, *args, **kw)
        self.y += h
        cv.hline(self.x0, self.x1, self.y)


def _ui_frame(cv, x, y, k, cls, name, info, values, hp, pw_col, pw, mirror=False, pips=0, small=False,
              res="glued", where="glued", color=None, portrait=False):
    """Cadre d'unité d'HydreUI (docs/maquette-ui-cadres.png) à l'échelle k : icône, nom, infos, chiffres, barres."""
    icon, gap, bw, hh = (24, 8, 150, 7) if small else (34, 10, 280, 11)
    col = color or cls
    W = icon + gap + bw
    ix = x + W * k - icon * k if mirror else x
    iy = y + (15 + 4) * k - (icon * k - (hh + 4) * k) / 2 - 4 * k
    cv.glow(int(ix + icon * k / 2), int(iy + icon * k / 2), int(icon * k * 1.1), col, 0.25)
    cv.rrect((ix, iy, ix + icon * k, iy + icon * k), 6 * k / 1.6, col)
    cv.rrect((ix + 2, iy + 2, ix + icon * k - 2, iy + icon * k - 2), 6 * k / 1.6, "#2b3038" if portrait else "tile")
    bx = x if mirror else x + (icon + gap) * k
    by = y + (15 + 4) * k
    # textes
    ns = int((11 if small else 13) * k)
    if mirror:
        cv.text((bx + bw * k, by - 6 * k), name, ns, col, anchor="rs")
        if info:
            cv.text((bx + bw * k - cv.width(name, ns) - 8 * k, by - 6.5 * k), info, int(9.5 * k), "text2", anchor="rs")
        if values:
            cv.text((bx, by - 6 * k), values, int(10 * k), "text")
    else:
        cv.text((bx, by - 6 * k), name, ns, col)
        if info:
            cv.text((bx + cv.width(name, ns) + 8 * k, by - 6.5 * k), info, int(9.5 * k), "text2")
        if values:
            cv.text((bx + bw * k, by - 6 * k), values, int(10 * k), "text", anchor="rs")

    def bar(x0, y0, w, h, frac, c, back=True):
        if back:
            cv.d.rectangle((x0, y0, x0 + w, y0 + h), fill=rgb("#1d1e21"))
        if mirror:
            cv.d.rectangle((x0 + w * (1 - frac), y0, x0 + w, y0 + h), fill=rgb(c))
        else:
            cv.d.rectangle((x0, y0, x0 + w * frac, y0 + h), fill=rgb(c))

    W2 = bw * k
    bar(bx, by, W2, hh * k, hp, cls if not color else color)
    yb = by + hh * k
    tabx = None
    if pw_col:
        if res == "inset":
            bar(bx + 2 * k, yb - 4 * k, W2 - 4 * k, 3 * k, pw, pw_col)
        elif res == "tab":
            tw = W2 * 0.58
            tabx = bx + (8 * k if mirror else W2 - 8 * k - tw)
            bar(tabx, yb, tw, 5 * k, pw, pw_col)
        else:
            bar(bx, yb + 1 * k, W2, 3 * k, pw, pw_col)
            yb += 4 * k
    if pips:
        x0p, span = bx + 2 * k, W2 - 4 * k
        py = yb + 2 * k + (3 * k if where == "row" else 0)
        if where == "left" and tabx is not None:  # à côté de la languette, côté icône
            span = (tabx - bx) - 6 * k
            x0p, py = bx, yb + 2 * k
        pw_ = (span - 8 * k) / 5
        for i in range(5):
            px = x0p + i * (pw_ + 2 * k)
            on = (4 - i) < pips if mirror else i < pips
            cv.d.rectangle((px, py, px + pw_, py + 3 * k), fill=rgb("#f2a07a" if on else "#2a2c30"))
    return W * k


def _ui_cast(cv, x, y, w, k, spell, time, frac, color, icon=True, lat=0.0, shield=False):
    """Barre d'incantation proposée : icône du sort, barre fine, nom à gauche, temps restant à droite."""
    h = 9 * k
    x0 = x
    if icon:
        cv.rrect((x, y - 4 * k, x + 17 * k, y + 13 * k), 4 * k / 1.6, color)
        cv.rrect((x + 2, y - 4 * k + 2, x + 17 * k - 2, y + 13 * k - 2), 4 * k / 1.6, "tile")
        x0 = x + 23 * k
    bw = w - (x0 - x)
    cv.d.rectangle((x0, y, x0 + bw, y + h), fill=rgb("#1d1e21"))
    cv.d.rectangle((x0, y, x0 + bw * frac, y + h), fill=rgb(color))
    if lat:
        cv.d.rectangle((x0 + bw * (1 - lat), y, x0 + bw, y + h), fill=rgb("#5a3d3f"))
    cv.text((x0, y - 5 * k), spell, int(9.5 * k), "text")
    cv.text((x0 + bw, y - 5 * k), time, int(9.5 * k), "text2", anchor="rs")
    if shield:
        cv.text((x0 + cv.width(spell, int(9.5 * k)) + 8 * k, y - 5 * k), "non interruptible", int(8.5 * k), "text3")


def _ui_window(cv, x, y, w, h, title, subtitle, menu_active, subs_in_menu=None, sub_active=None):
    """Fenêtre d'HydreUI (docs/maquette-ui-cadres-reglages.png) : menu à gauche, titre, sous-titre."""
    cv.d.rectangle((x, y, x + w, y + h), fill=rgb("bg"), outline=rgb("line2"), width=2)
    side = 290
    cv.d.line((x + side, y, x + side, y + h), fill=rgb("line2"), width=2)
    cv.rrect((x + 32, y + 40, x + 80, y + 88), 9, "accent", width=2)
    cv.icon("MicroHydre32", x + 42, y + 50, 28, "accent")
    cv.label((x + 100, y + 72), "Hydre", 22, "text", track=0.5)
    cv.label((x + 100 + cv.width("HYDRE", 22) * 1.5 + 18, y + 72), "UI", 22, "text2", track=0.5)
    my = y + 150
    cv.text((x + 32, my), "Éléments", 20, "text2")
    cv.faded_line(x + 32, x + side - 32, my + 26)
    my += 76
    for item in UI_MENU:
        on = item == menu_active
        cv.text((x + 32, my), item, 20, "white" if on and not subs_in_menu else ("text" if on else "text2"))
        if on and not subs_in_menu:
            cv.dot(int(x + 40 + cv.width(item, 20)), my - 6, 3, "accent")
        my += 46
        if on and subs_in_menu:
            my -= 6
            for s in subs_in_menu:
                act = s == sub_active
                cv.text((x + 54, my), s, 17, "white" if act else "text3")
                if act:
                    cv.dot(int(x + 62 + cv.width(s, 17)), my - 5, 3, "accent")
                my += 34
            my += 12
    gx, gy = x + side - 40, y + h - 40
    gear_icon(cv, gx, gy, 12, "accent")
    puzzle_icon(cv, gx - 44, gy, 12, "accent")
    cx = x + side + 56
    cv.text((cx, y + 82), title, 34, "text", weight="Light")
    cv.text((cx, y + 112), subtitle, 16, "text2")
    cv.icon("Close32", x + w - 36, y + 12, 20, "accent")
    cv.icon("Reload32", x + w - 68, y + 12, 20, "accent")
    return cx


def _ui_preview(cv, x, y, w, h, draw):
    cv.label((x, y - 14), "Aperçu", 15)
    cv.d.rectangle((x, y, x + w, y + h), fill=rgb("tile"), outline=rgb("line2"), width=2)
    draw(x, y)


def _general_rows(r):
    r.section("Barres", first=True)
    r.row("Texture", "vie et ressource", _ui_drop, "Plate")
    r.row("Fond des barres", "opacité", _ui_slider, 0.78, "80 %")
    r.section("Chiffres")
    r.row("Chiffres", None, _ui_choice, ["2 480 / 2 900", "85 %", "les deux"], "2 480 / 2 900")
    r.row("Dégâts récents", "le dernier coup reste un instant en plus clair", _ui_switch, True)
    r.section("Couleurs")
    r.row("Couleur de la vie", None, _ui_choice, ["classe", "humeur", "unie"], "classe")
    r.row("Vie basse en rouge", "sous 25 %", _ui_switch, True)


def mockup_ui_subs_nav():
    """HydreUI, cadres d'unité (09/12/2026, demande du joueur) : sous-rubriques Général, Joueur, Cible, Cible de la
    cible, Ressources, Focalisation, Barre d'incantation. Deux façons de les montrer : A, onglets sous le titre ;
    B, sous-rubriques dans le menu de gauche, sous « Cadres d'unité ». Page montrée : Général."""
    W2, H2 = 1800, 2330
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · cadres d'unité · sous-rubriques · deux propositions")
    cv.hline(60, W2 - 60, 74)
    for n, (tag, y) in enumerate((("A · onglets sous le titre", 120), ("B · sous-rubriques dans le menu de gauche", 1230))):
        cv.label((60, y), tag, 17, "text")
        wy = y + 30
        if n == 0:
            cx = _ui_window(cv, 60, wy, 1680, 1040, "Cadres d'unité", "joueur, cible, cible de la cible, familier, "
                            "focalisation", "Cadres d'unité")
            tx, ty = cx, wy + 170
            for s in UF_SUBS:
                on = s == "Général"
                cv.text((tx, ty), s, 19, "white" if on else "text2")
                if on:
                    cv.d.rectangle((tx, ty + 12, tx + cv.width(s, 19), ty + 14), fill=rgb("accent"))
                tx += cv.width(s, 19) + 34
            cv.hline(cx, 60 + 1680 - 56, ty + 14)
            top = ty + 40
        else:
            cx = _ui_window(cv, 60, wy, 1680, 1040, "Général", "Cadres d'unité · réglages communs à tous les cadres",
                            "Cadres d'unité", UF_SUBS, "Général")
            top = wy + 170
        r = _Rows(cv, cx, cx + 820, top)
        _general_rows(r)
        px = cx + 880
        _ui_preview(cv, px, top + 20, 1680 + 60 - 56 - px, 150,
                    lambda x, y: _ui_frame(cv, x + 22, y + 40, 1.0, "ROGUE", "Arsène Lupink", "13 · Voleur",
                                           "480 / 520", 0.92, "ROGUE", 0.68, pips=3))
    return cv.img


def mockup_ui_subs_pages():
    """Contenu proposé des sept sous-rubriques des cadres d'unité (09/12/2026). Chaque page : réglages à gauche,
    aperçu à droite quand il aide."""
    W2, H2 = 2000, 3080
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · cadres d'unité · contenu des sous-rubriques · à valider")
    cv.hline(60, W2 - 60, 74)
    PW, PH = 920, 700
    pos = [(60, 120), (1020, 120), (60, 860), (1020, 860), (60, 1600), (1020, 1600), (60, 2340)]

    def panel(i, title, sub):
        x, y = pos[i]
        cv.d.rectangle((x, y, x + PW, y + PH), fill=rgb("bg"), outline=rgb("line2"), width=2)
        cv.text((x + 36, y + 56), title, 28, "text", weight="Light")
        cv.text((x + 36, y + 84), sub, 15, "text2")
        return x + 36, y + 120, x + PW - 36

    # 1 Général
    x0, y0, x1 = panel(0, "Général", "réglages communs à tous les cadres")
    r = _Rows(cv, x0, x1, y0)
    _general_rows(r)

    # 2 Joueur (et familier)
    x0, y0, x1 = panel(1, "Joueur", "ton cadre et celui de ton familier")
    r = _Rows(cv, x0, x1, y0)
    r.section("Joueur", first=True)
    r.row("Montrer", None, _ui_switch, True)
    r.row("Largeur", "barre de vie", _ui_slider, 0.5, "280")
    r.row("Hauteur de la vie", None, _ui_slider, 0.35, "11")
    r.row("Icône", None, _ui_choice, ["classe", "portrait", "aucune"], "classe")
    r.row("Repos et combat", "« repos », point rouge en combat", _ui_switch, True)
    r.section("Familier")
    r.row("Montrer", None, _ui_switch, True)
    r.row("Largeur", None, _ui_slider, 0.3, "150")

    # 3 Cible
    x0, y0, x1 = panel(2, "Cible", "cadre de la cible, en miroir du tien")
    r = _Rows(cv, x0, x1, y0)
    r.section("Cible", first=True)
    r.row("Montrer", None, _ui_switch, True)
    r.row("Largeur", "barre de vie", _ui_slider, 0.5, "280")
    r.row("Icône", "joueurs : classe ; monstres : portrait", _ui_choice, ["auto", "portrait", "aucune"], "auto")
    r.row("Seuil", "trait sur la barre de la cible", _ui_slider, 0.4, "20 %")
    r.row("Élite, rare, boss", "écrit devant le nom", _ui_switch, True)
    r.row("En miroir", "icône à droite, vie qui se vide vers la droite", _ui_switch, True)
    cv.label((x0, r.y + 46), "Aperçu", 15)
    _ui_frame(cv, x0 + 60, r.y + 64, 1.5, "loss", "Défias pillard", "Élite · 35", "1 020 / 3 000", 0.34, None, 0.0,
              mirror=True, color="loss", portrait=True)

    # 4 Cible de la cible
    x0, y0, x1 = panel(3, "Cible de la cible", "petit cadre : qui ta cible regarde")
    r = _Rows(cv, x0, x1, y0)
    r.section("Cible de la cible", first=True)
    r.row("Montrer", None, _ui_switch, True)
    r.row("Place", None, _ui_choice, ["sous la cible", "à côté", "libre"], "sous la cible")
    r.row("Largeur", None, _ui_slider, 0.3, "150")
    r.row("Ressource", "fine barre sous la vie", _ui_switch, True)
    r.row("C'est toi", "nom en turquoise quand la cible te regarde", _ui_switch, True)
    cv.label((x0, r.y + 46), "Aperçu", 15)
    _ui_frame(cv, x0 + 80, r.y + 70, 1.6, "accent", "Arsène Lupink", None, None, 0.92, "ROGUE", 0.6, small=True,
              mirror=True, color="accent")

    # 5 Ressources
    x0, y0, x1 = panel(4, "Ressources", "mana, rage, énergie et points de combo")
    r = _Rows(cv, x0, x1, y0)
    r.section("Ressource", first=True)
    r.row("Place de la ressource", None, _ui_choice, ["A collée", "B incrustée", "C languette"], "C languette")
    r.row("Texture de la ressource", None, _ui_drop, "comme la vie")
    r.section("Points de combo")
    r.row("Place des points", None, _ui_choice, ["A soudés", "C à gauche", "D rangée"], "C à gauche")
    r.row("Montrer les points", None, _ui_choice, ["joueur", "cible", "les deux"], "joueur")
    r.row("Mana en forme (druide)", "fine ligne sous l'énergie ou la rage", _ui_switch, True)
    cv.label((x0, r.y + 46), "Aperçu", 15)
    _ui_frame(cv, x0 + 60, r.y + 64, 1.5, "ROGUE", "Arsène Lupink", "13 · Voleur", "480 / 520", 0.92, "ROGUE", 0.7,
              res="tab", pips=3, where="left")

    # 6 Focalisation
    x0, y0, x1 = panel(5, "Focalisation", "cadre de ta focalisation (/focus), comme celui de la cible")
    r = _Rows(cv, x0, x1, y0)
    r.section("Focalisation", first=True)
    r.row("Montrer", None, _ui_switch, True)
    r.row("Taille", None, _ui_choice, ["grande", "petite"], "petite")
    r.row("Barre d'incantation", "ce qu'elle lance, sous son cadre", _ui_switch, True)
    r.row("Sa cible", "petit cadre de la cible de la focalisation", _ui_switch, False)
    cv.label((x0, r.y + 46), "Aperçu", 15)
    _ui_frame(cv, x0 + 80, r.y + 70, 1.6, "MAGE", "Givre Lune", None, None, 0.7, "#86aef0", 0.55, small=True)
    _ui_cast(cv, x0 + 80, r.y + 70 + 52 * 1.6, 182 * 1.6, 1.6, "Polymorphe", "1,1 s", 0.45, "gold")

    # 7 Barre d'incantation
    x0, y0, x1 = panel(6, "Barre d'incantation", "la tienne, celle de la cible, celle de la focalisation")
    r = _Rows(cv, x0, x1, y0)
    r.section("Barres", first=True)
    r.row("Les tiennes", "remplace celle du jeu", _ui_switch, True)
    r.row("Cible et focalisation", "sous leur cadre", _ui_switch, True)
    r.row("Place de la tienne", None, _ui_choice, ["sous ton cadre", "centre de l'écran"], "centre de l'écran")
    r.row("Largeur", None, _ui_slider, 0.5, "240")
    r.section("En plus")
    r.row("Latence", "fin de la barre en rouge : tu peux déjà relancer", _ui_switch, True)
    x2 = pos[6][0] + PW + 40
    cv.label((x2, pos[6][1] + 56), "Aperçu · quatre états", 15, "text")
    cy = pos[6][1] + 120
    for title, args in (
            ("Toi · Soins inférieurs (couleur de ta classe, latence au bout)",
             ("Soins inférieurs", "1,4 s", 0.62, "SHAMAN", True, 0.08, False)),
            ("Cible · sort interruptible (or)", ("Boule de feu", "0,9 s", 0.71, "gold", True, 0, False)),
            ("Cible · non interruptible (gris)", ("Explosion des Arcanes", "2,0 s", 0.33, "label", True, 0, True)),
            ("Interrompu · la barre reste un instant, en rouge adouci", ("Interrompu", "", 1.0, "loss", True, 0, False)),
    ):
        cv.text((x2, cy), title, 17, "text2")
        a = args
        _ui_cast(cv, x2, cy + 46, 760, 1.8, a[0], a[1], a[2], a[3], a[4], a[5], a[6])
        cy += 150
    cv.text((x2, cy + 10), "Couleurs proposées : accent turquoise jamais utilisé (réservé à « prêt / plein »).", 16,
            "text3")
    return cv.img


def _rank_icon(cv, kind, cx, cy, r):
    """Petite icône de rang (HydreUI, proposée 09/12/2026) : élite étoile d'or, rare losange d'argent, rare élite
    étoile d'argent, boss couronne d'or. Centrée sur (cx, cy), rayon r."""
    import math

    def star(d, w, h):
        pts = []
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5
            rr = (w / 2) if i % 2 == 0 else (w / 2) * 0.45
            pts.append((w / 2 + rr * math.cos(a), h / 2 + rr * math.sin(a)))
        d.polygon(pts, fill=255)

    def diamond(d, w, h):
        d.polygon([(w / 2, 0), (w * 0.85, h / 2), (w / 2, h), (w * 0.15, h / 2)], fill=255)

    def crown(d, w, h):
        d.polygon([(0.05 * w, 0.85 * h), (0.05 * w, 0.25 * h), (0.3 * w, 0.55 * h), (0.5 * w, 0.1 * h),
                   (0.7 * w, 0.55 * h), (0.95 * w, 0.25 * h), (0.95 * w, 0.85 * h)], fill=255)

    fn, col = {"elite": (star, "gold"), "rare": (diamond, "silver"), "rareelite": (star, "silver"),
               "boss": (crown, "gold")}[kind]
    cv.shape((cx - r, cy - r, cx + r, cy + r), fn, col)


def mockup_ui_rank():
    """HydreUI, cadre de la cible : petites icônes de rang au lieu des mots « Élite », « Rare », « Boss » (demande du
    joueur, 09/12/2026). Trois places proposées, quatre rangs chacune."""
    W2, H2 = 1900, 1000
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · cible · icônes de rang · à valider")
    cv.hline(60, W2 - 60, 74)
    # les icônes, en grand
    cv.label((60, 130), "Les icônes", 15)
    x = 60
    for kind, name in (("elite", "Élite"), ("rare", "Rare"), ("rareelite", "Rare élite"), ("boss", "Boss")):
        _rank_icon(cv, kind, x + 20, 180, 18)
        cv.text((x + 50, 188), name, 20, "text")
        x += 260
    cv.text((1120, 188), "or : élite et boss · argent : rare", 17, "text2")

    k = 1.6
    icon, gap, bw, hh = 34, 10, 280, 11
    FW = (icon + gap + bw) * k
    mobs = (("elite", "Défias pillard", "loss", 0.34), ("rare", "Gueule-de-pierre", "gold", 0.8),
            ("rareelite", "Ombre ancienne", "loss", 0.62), ("boss", "Seigneur des cendres", "loss", 1.0))
    cols = (("A", "dans la ligne d'infos", "l'icône remplace le mot, avant le niveau"),
            ("B", "sur le portrait", "pastille au coin haut du portrait"),
            ("C", "ailes du portrait", "deux fines ailes autour du portrait, couronne au-dessus du boss"))
    for ci, (letter, title, sub) in enumerate(cols):
        x0 = 60 + ci * 610
        cv.text((x0, 290), letter + "  " + title, 26, "text", weight="Light")
        cv.text((x0, 318), sub, 15, "text2")
        y = 380
        for kind, name, col, hp in mobs:
            info = "lvl. 35"
            _ui_frame(cv, x0 + 20, y, k, col, name, info, "1 020 / 3 000", hp, None, 0, mirror=True, color=col,
                      portrait=True)
            ix = x0 + 20 + FW - icon * k
            iy = y + (15 + 4) * k - (icon * k - (hh + 4) * k) / 2 - 4 * k
            bx = x0 + 20
            by = y + (15 + 4) * k
            if letter == "A":
                ns = int(13 * k)
                right = bx + bw * k - cv.width(name, ns) - 8 * k
                left = right - cv.width(info, int(9.5 * k))
                _rank_icon(cv, kind, int(left - 4 * k - 6 * k), int(by - 10.5 * k), int(6 * k))
            elif letter == "B":
                cx, cy = int(ix + icon * k - 2 * k), int(iy + 2 * k)
                cv.dot(cx, cy, int(8 * k), "bg")
                cv.dot(cx, cy, int(7.2 * k), "line2")
                cv.dot(cx, cy, int(6.4 * k), "bg")
                _rank_icon(cv, kind, cx, cy, int(4.6 * k))
            else:
                wc = "gold" if kind in ("elite", "boss") else "silver"
                cx, cy = ix + icon * k / 2, iy + icon * k / 2
                half = icon * k / 2
                # trois plumes fines en éventail de chaque côté, de la plus longue (en haut) à la plus courte
                for side in (-1, 1):
                    x1 = cx + side * (half + 2 * k)
                    for dy, ln, up in ((-7, 9, 6), (-2, 7, 3), (3, 5, 1)):
                        y1 = cy + dy * k
                        def feather(d, w, h, side=side):
                            a, b = ((w, h), (0, 0)) if side < 0 else ((0, h), (w, 0))
                            d.line((a, b), fill=255, width=int(1.6 * k * SS))
                        bx0, bx1 = sorted((x1, x1 + side * ln * k))
                        cv.shape((bx0, y1 - up * k - 1, bx1 + 1, y1 + 1), feather, wc)
                if kind == "boss":
                    _rank_icon(cv, "boss", int(cx), int(iy - 7 * k), int(6 * k))
            y += 150
    cv.text((60, H2 - 40), "Infobulle de l'icône : le mot (« Élite », « Rare », « Rare élite », « Boss »).", 16, "text3")
    return cv.img


def mockup_ui_outline():
    """HydreUI, cadres d'unité : léger contour pour qu'ils ne fassent plus « plats » (demande du joueur, 09/12/2026).
    Quatre propositions, sur un fond qui imite le monde du jeu (clair en haut, sombre en bas)."""
    from PIL import ImageFilter
    W2, H2 = 1900, 1220
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · cadres d'unité · contour · à valider")
    cv.hline(60, W2 - 60, 74)
    k = 1.6
    icon, gap, bw, hh = 34, 10, 280, 11
    FW = (icon + gap + bw) * k
    variants = (("A", "contour sombre", "1 px noir, discret : détache les barres du décor"),
                ("B", "contour gris", "1 px gris clair (#696b72), comme le liseré des infobulles"),
                ("C", "relief", "contour sombre + reflet clair en haut de la vie : léger volume"),
                ("D", "ombre portée", "pas de trait : ombre douce sous les barres et le portrait"))
    top = 110
    rowh = 260
    for vi, (letter, title, sub) in enumerate(variants):
        y0 = top + vi * rowh
        # fond « monde du jeu » : dégradé vert-gris, plus clair à gauche (neige, pierre) qu'à droite
        for xx in range(60, W2 - 60):
            tx = (xx - 60) / (W2 - 120)
            for band, (c0, c1) in enumerate((((150, 160, 150), (70, 84, 66)),)):
                pass
            r = int(150 + (60 - 150) * tx)
            g = int(158 + (74 - 158) * tx)
            b = int(150 + (58 - 150) * tx)
            cv.d.line((xx, y0 + 40, xx, y0 + rowh - 20), fill=(r, g, b))
        cv.text((60, y0 + 26), letter + "  " + title, 26, "text", weight="Light")
        cv.text((60 + cv.width(letter + "  " + title, 26) + 24, y0 + 26), sub, 16, "text2")
        frames_ = ((100, False, "MAGE", "Freezy Mercury", "Mage lvl. 8", "1 840 / 2 100", 0.86),
                   (1000, True, "loss", "Défias pillard", "Humanoïde lvl. 35", "1 020 / 3 000", 0.34))
        for fx, mirror, col, name, info, values, hp in frames_:
            fy = y0 + 100
            bx = fx if mirror else fx + (icon + gap) * k
            by = fy + (15 + 4) * k
            ix = fx + FW - icon * k if mirror else fx
            iy = fy + (15 + 4) * k - (icon * k - (hh + 4) * k) / 2 - 4 * k
            block = (bx, by, bx + bw * k, by + (hh + 4) * k)
            port = (ix, iy, ix + icon * k, iy + icon * k)
            if letter == "D":
                for box_ in (block, port):
                    pad = 14
                    w_, h_ = int(box_[2] - box_[0]) + pad * 2, int(box_[3] - box_[1]) + pad * 2
                    m = Image.new("L", (w_, h_), 0)
                    ImageDraw.Draw(m).rectangle((pad, pad + 3, w_ - pad, h_ - pad + 3), fill=170)
                    m = m.filter(ImageFilter.GaussianBlur(4))
                    cv.img.paste(Image.new("RGB", (w_, h_), (0, 0, 0)), (int(box_[0]) - pad, int(box_[1]) - pad), m)
            _ui_frame(cv, fx, fy, k, col, name, info, values, hp, "#3d6fe0" if col == "MAGE" else "#f2a27e",
                      0.7, mirror=mirror, color=col, portrait=True)
            if letter in ("A", "C"):
                cv.rrect((block[0] - 2, block[1] - 2, block[2] + 2, block[3] + 2), 0, "#000000", width=1.6, alpha=210)
                cv.rrect((port[0] - 2, port[1] - 2, port[2] + 2, port[3] + 2), 6 * k / 1.6 + 2, "#000000",
                         width=1.6, alpha=210)
            elif letter == "B":
                cv.rrect((block[0] - 2, block[1] - 2, block[2] + 2, block[3] + 2), 0, "label", width=1.6)
            if letter == "C":
                # reflet : fine ligne claire en haut de la vie, ombre en bas
                cv.shape((block[0], block[1], block[2], block[1] + 2),
                         lambda d, w, h: d.rectangle((0, 0, w, h), fill=255), "#ffffff", alpha=80)
                cv.shape((block[0], by + hh * k - 2, block[2], by + hh * k),
                         lambda d, w, h: d.rectangle((0, 0, w, h), fill=255), "#000000", alpha=70)
    cv.text((60, H2 - 36), "Le contour suit les barres (vie, ressource) et le portrait ; les textes gardent leur ombre.", 16,
            "text3")
    return cv.img


def _ico_test(cv, cx, cy, r, color):
    """Mode test : triangle « lecture »."""
    cv.d.polygon(((cx - r * 0.6, cy - r), (cx - r * 0.6, cy + r), (cx + r, cy)), fill=rgb(color))


def mockup_ui_edit_test():
    """HydreUI, mode test dans le mode édition (demande du joueur, 10/12/2026) : une quatrième tête « Mode test » sur
    la barre ; allumée, toute l'interface se remplit de fausses données, ensemble : cible, focalisation et familier
    comme en jeu (plus en pâle), incantation qui défile, buffs et débuffs (durées qui défilent, seuil, clignotement).
    Chaque élément y apporte les siens ; coupé, ou à la fin du mode édition, tout revient."""
    return mockup_ui_edit(test=True)


def mockup_ui_edit(test=False):
    """HydreUI, mode édition (demande du joueur, 09/12/2026) : le même que celui d'Hydre (docs/maquette-mode-edition.png,
    barre « hydre » C), pour les éléments d'HydreUI. Ouvert par l'icône à quatre flèches du coin de la fenêtre
    d'HydreUI ou /hui edit, hors combat (cadres protégés) ; un combat le ferme. Chaque cadre montre une case turquoise
    à son nom, même sans unité (cible, focalisation, familier : montrés en aperçu à leur taille, en pâle). Glisser :
    déplacer ; coin : largeur et hauteur de la barre de vie. Un élément collé à un autre (cible de la cible « sous la
    cible » ou « à côté », ressource attachée, barres d'incantation de la cible et de la focalisation) n'y est pas
    proposé : il suit son cadre. Maj + glisser reste possible hors du mode édition."""
    W2, H2 = 2240, 1260
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), (52, 60, 48))
    cv.d = ImageDraw.Draw(cv.img)
    cv.coins = True
    cv.d.rectangle((0, 0, W2, 560), fill=(74, 86, 98))
    cv.d.ellipse((-260, 420, 1100, 1200), fill=(60, 70, 52))
    cv.d.ellipse((900, 480, 2600, 1300), fill=(66, 74, 54))
    cv.img = Image.blend(cv.img, Image.new("RGB", (W2, H2), (0, 0, 0)), 0.45)
    cv.d = ImageDraw.Draw(cv.img)
    for x in range(0, W2, 64):
        cv.d.line((x, 0, x, H2), fill=(44, 48, 46), width=1)
    for y in range(0, H2, 64):
        cv.d.line((0, y, W2, y), fill=(44, 48, 46), width=1)
    cv.d.line((W2 // 2, 0, W2 // 2, H2), fill=rgb("label"), width=1)
    cv.d.line((0, H2 // 2, W2, H2 // 2), fill=rgb("label"), width=1)
    bx0, bx1 = 640, 1600
    cv.d.rectangle((bx0 - 10, 1150, bx1 + 10, 1240), fill=(30, 26, 22), outline=(80, 66, 46), width=3)
    for i in range(12):
        x = bx0 + 6 + i * 80
        cv.d.rectangle((x, 1162, x + 68, 1230), fill=(22, 20, 18), outline=(70, 60, 42), width=2)

    def element(box, name, sel=False, ghost=False):
        x0, y0, x1, y1 = box
        cv.rrect(box, 8, "accent" if not ghost else "text2", width=3 if sel else 2, alpha=255 if sel else 170)
        if sel:
            for cx, cy in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
                cv.dot(cx, cy, 7, "white")
        cv.label((x0 + 4, y0 - 10), name, 15, "accent" if not ghost else "text2")

    if test:
        _element = element

        def element(box, name, sel=False, ghost=False):
            _element(box, name, sel, False)  # mode test : tout est rempli, plus d'aperçu pâle

    k = 1.6
    # joueur (choisi)
    px, py = 470, 700
    fw = _ui_frame(cv, px, py, k, "MAGE", "Freezy Mercury", "Mage lvl. 8", "1 840 / 2 100", 0.86, "#3d6fe0", 0.7,
                   portrait=True)
    element((px - 12, py - 12, px + fw + 12, py + 62), "Joueur", sel=True)
    # ressource détachée, sous le joueur
    rx, ry = 560, 808
    cv.d.rectangle((rx, ry, rx + 300, ry + 6), fill=rgb("#1d1e21"))
    cv.d.rectangle((rx, ry, rx + 210, ry + 6), fill=rgb("#3d6fe0"))
    element((rx - 12, ry - 14, rx + 312, ry + 20), "Ressource")
    # familier, sous le joueur
    fx, fy = 470, 880
    fw2 = _ui_frame(cv, fx, fy, k, "MAGE", "Élémentaire", None, None, 1.0, "#3d6fe0", 1.0, small=True,
                    color="gain")
    element((fx - 12, fy - 12, fx + fw2 + 12, fy + 40), "Familier", ghost=True)
    # cible (aperçu, en miroir) et sa cible collée dessous : pas de case, elle suit
    tx, ty = 1210, 700
    fw3 = _ui_frame(cv, tx, ty, k, "loss", "Défias pillard", "Humanoïde lvl. 35", "1 020 / 3 000", 0.34, "#f2a27e",
                    0.5, mirror=True, color="loss", portrait=True)
    element((tx - 12, ty - 12, tx + fw3 + 12, ty + 62), "Cible", ghost=True)
    _ui_frame(cv, tx + 40, ty + 82, k, "loss", "Freezy Mercury", "Mage lvl. 8", None, 0.86, None, 0, small=True,
              color="MAGE")
    cv.text((tx + 40, ty + 150), "cible de la cible : suit la cible (libre : sa propre case)", 15, "text3")
    # focalisation (aperçu), libre
    ox, oy = 1560, 460
    fw4 = _ui_frame(cv, ox, oy, k, "gold", "Gueule-de-pierre", "Bête lvl. 33", None, 0.62, None, 0, small=True,
                    color="gold")
    element((ox - 12, oy - 12, ox + fw4 + 12, oy + 40), "Focalisation", ghost=True)
    # ta barre d'incantation, au centre (place « centre de l'écran »)
    cx0 = W2 // 2 - 200
    _ui_cast(cv, cx0, 1050, 400, k, "Boule de feu", "1.4", 0.55, "accent", lat=0.12)
    element((cx0 - 12, 1022, cx0 + 412, 1080), "Incantation")
    cv.d.line((W2 // 2, 1000, W2 // 2, 1018), fill=rgb("accent"), width=2)

    if test:
        # faux effets : tes débuffs au-dessus de ta barre, à droite du nom ; ceux de la cible au-dessus d'elle
        x = px + fw - 40
        for kind, dur, cnt in (("poison", "12", "2"), ("curse", "5", None), ("magic", "18", None)):
            _aura(cv, x, py - 100, 40, kind, dur, cnt, "below")
            x -= 48
        x = tx
        for kind, dur, cnt, sz in (("magic", "18", None, 38), ("none", "15", None, 38), ("none", "30", "5", 38),
                                   ("buff", "30m", None, 28), ("buff", "10m", None, 28)):
            _aura(cv, x, py - 62 - sz, sz, kind, dur, cnt, "below")
            x += sz + 8
        # tes buffs, en haut à droite
        x = W2 - 300
        for kind, dur, cnt in (("enchant", "25m", None), ("buff", "30m", None), ("buff", "30m", None),
                               ("buff", "10m", None), ("buff", "28", None), ("buff", "4", "3"), ("buff", None, None)):
            _aura(cv, x, 40, 40, kind, dur, cnt, "below", dcol="loss" if dur == "4" else "text2")
            x -= 48
        element((x + 48 - 12, 28, W2 - 300 + 52, 104), "Tes buffs")
        cv.text((W2 - 300 + 20, 128), "« 4 » : clignote en rouge", 15, "loss", anchor="rs")

    # barre du mode édition (C, comme Hydre)
    import math as _m
    hx, hy = W2 // 2, 196
    heads_ = ((-150, "Grille · 16", _ico_grid, True), (-90, "Aimant", _ico_magnet, True),
              (-30, "Tout remettre", _ico_reset, False))
    if test:
        heads_ = ((-162, "Grille · 16", _ico_grid, True), (-114, "Aimant", _ico_magnet, True),
                  (-66, "Mode test", _ico_test, True), (-18, "Tout remettre", _ico_reset, False))
    for ang, lab, ico, on in heads_:
        t_ = _m.radians(ang)
        bx, by = hx + 120 * _m.cos(t_), hy + 120 * _m.sin(t_)
        cv.d.line((hx + 40 * _m.cos(t_), hy + 40 * _m.sin(t_), bx - 30 * _m.cos(t_), by - 30 * _m.sin(t_)),
                  fill=rgb("accent" if on else "label"), width=4)
        cv.dot(int(bx), int(by), 30, "bg")
        cv.d.ellipse((bx - 30, by - 30, bx + 30, by + 30), outline=rgb("accent" if on else "label"), width=2)
        ico(cv, bx, by, 12, "accent" if on else "text2")
        cv.text((bx + (-44 if ang < -100 else 44), by + 6), lab, 16, "text2", anchor="rs" if ang < -100 else "ls")
    cv.rrect((hx - 70, hy + 60, hx + 70, hy + 98), 19, "bg")
    cv.rrect((hx - 70, hy + 60, hx + 70, hy + 98), 19, "accent", width=2)
    cv.text((hx, hy + 86), "Terminer", 18, "accent", anchor="ms")

    # panneau du cadre choisi
    PX0, PY0, PX1, PY1 = 140, 230, 540, 666
    _hydra_neck(cv, (hx - 41, hy - 2), (PX1 - 80, PY0 - 4))
    cv.rrect((hx - 42, hy - 42, hx + 42, hy + 42), 18, "accent")
    cv.logo(hx - 39, hy - 39, 78)
    cv.rrect((PX0, PY0, PX1, PY1), 10, "bg")
    cv.rrect((PX0, PY0, PX1, PY1), 10, "edge", width=2)
    cv.text((PX0 + 24, PY0 + 44), "Joueur", 22, "text")
    cv.text((PX0 + 24, PY0 + 72), "Cadres d'unité", 17, "text2")
    cv.hline(PX0 + 24, PX1 - 24, PY0 + 92)

    def boxes(y, pairs):
        for i, (lab, val) in enumerate(pairs):
            bx = PX0 + 24 + i * 180
            cv.text((bx, y + 30), lab, 19, "text2")
            cv.rrect((bx + 30, y, bx + 150, y + 44), 8, "tile")
            cv.rrect((bx + 30, y, bx + 150, y + 44), 8, "line2", width=2)
            cv.text((bx + 132, y + 30), val, 20, "text", anchor="rs")

    cv.label((PX0 + 24, PY0 + 128), "Position", 15)
    boxes(PY0 + 142, (("X", "-330"), ("Y", "-120")))
    cv.label((PX0 + 24, PY0 + 234), "Barre de vie", 15)
    boxes(PY0 + 248, (("L", "280"), ("H", "11")))
    cv.text((PX0 + 24, PY0 + 320), "ou glisser un coin du cadre", 17, "text3")
    cv.hline(PX0 + 24, PX1 - 24, PY0 + 340)
    cv.text((PX0 + 24, PY0 + 376), "Remettre à sa place", 20, "text2")
    cv.text((PX0 + 24, PY0 + 406), "Ses réglages (Cadres d'unité · Joueur)", 18, "accent")

    if test:
        cv.text((hx + 70, hy + 140), "Mode test : de fausses données partout, ensemble ; à la fin du mode édition, "
                "tout revient", 16, "text3", anchor="ms")
        return cv.img
    # coin de la fenêtre d'HydreUI : la nouvelle icône à quatre flèches, avant recharger et fermer
    WX, WY = 1720, 40
    cv.rrect((WX, WY, WX + 460, WY + 130), 10, "bg")
    cv.rrect((WX, WY, WX + 460, WY + 130), 10, "edge", width=2)
    cv.label((WX + 20, WY + 34), "Fenêtre d'HydreUI · coin", 13)
    for i, name in enumerate(("Move32", "Reload32", "Close32")):
        cv.icon(name, WX + 300 + i * 50, WY + 60, 30, "accent")
    cv.text((WX + 20, WY + 100), "nouveau :", 16, "text3")
    cv.d.line((WX + 315, WY + 98, WX + 315, WY + 108), fill=rgb("accent"), width=2)
    cv.text((WX + 20, WY + 122), "/hui edit aussi", 16, "text3")
    return cv.img


def mockup_ui_resource_text():
    """HydreUI, ressource (demande du joueur, 10/12/2026) : en gris, ce que le sort en cours va dépenser (au bout de la
    partie remplie) ; texte de la ressource avec ses réglages, comme celui de la vie (montrer, chiffres, place,
    taille), cadre par cadre dans Textes. Trois exemples à gauche, les réglages à droite."""
    W2, H2 = 1900, 1060
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · ressource · coût du sort et texte · à valider")
    cv.hline(60, W2 - 60, 74)

    def resbar(x, y, w, h, frac, cost, color, text=None, where="inside", size=17, mirror=False):
        cv.d.rectangle((x - 2, y - 2, x + w + 2, y + h + 2), outline=(0, 0, 0), width=2)
        cv.d.rectangle((x, y, x + w, y + h), fill=rgb("#141517"))
        if mirror:
            x0 = x + w * (1 - frac)
            cv.d.rectangle((x0, y, x + w, y + h), fill=rgb(color))
            if cost:
                cv.d.rectangle((x0, y, x0 + w * cost, y + h), fill=rgb("#8a8d94"))
        else:
            x1 = x + w * frac
            cv.d.rectangle((x, y, x1, y + h), fill=rgb(color))
            if cost:
                cv.d.rectangle((x1 - w * cost, y, x1, y + h), fill=rgb("#8a8d94"))
        if text:
            if where == "inside":
                cv.text((x + w / 2, y + h / 2 + size * 0.36), text, size, "white", anchor="ms")
            elif where == "end":
                cv.text((x + w + 10, y + h / 2 + size * 0.36), text, size, "text", anchor="ls")
            elif where == "below":
                cv.text((x + (0 if mirror else w), y + h + size + 4), text, size, "text", anchor="ls" if mirror else "rs")

    def frame(x, y, name, info, values, hp, color, portrait_col):
        k = 1.6
        icon = 34 * k
        cv.rrect((x, y, x + icon, y + icon), 6, portrait_col)
        cv.rrect((x + 2, y + 2, x + icon - 2, y + icon - 2), 6, "#2b3038")
        bx = x + icon + 10 * k
        cv.text((bx, y + 8), name, 21, color)
        cv.text((bx + cv.width(name, 21) + 12, y + 8), info, 15, "text2")
        cv.text((bx + 280 * k, y + 8), values, 16, "text", anchor="rs")
        cv.d.rectangle((bx - 2, y + 18, bx + 280 * k + 2, y + 18 + 11 * k + 2), outline=(0, 0, 0), width=2)
        cv.d.rectangle((bx, y + 20, bx + 280 * k, y + 20 + 11 * k), fill=rgb("#141517"))
        cv.d.rectangle((bx, y + 20, bx + 280 * k * hp, y + 20 + 11 * k), fill=rgb(color))
        return bx, y + 20 + 11 * k + 2

    X = 80
    cv.text((X, 140), "A  ton cadre · ressource collée", 24, "text", weight="Light")
    cv.text((X, 168), "texte au bout de la barre ; en gris : ce que Vague de soins va dépenser", 15, "text2")
    bx, by = frame(X, 200, "Nestor Grospaf", "Chaman lvl. 13", "1 840 / 2 100", 0.86, "SHAMAN", "SHAMAN")
    resbar(bx, by + 2, 280 * 1.6, 7, 0.82, 0.11, "#3d6fe0", "820", "end", 17)

    cv.text((X, 360), "B  barre détachée", 24, "text", weight="Light")
    cv.text((X, 388), "texte dans la barre, valeur / maximum", 15, "text2")
    cv.text((X + 60, 424), "pendant le sort", 15, "text3")
    resbar(X + 60, 436, 400, 16, 0.82, 0.11, "#3d6fe0", "820 / 1 000", "inside", 15)
    cv.text((X + 60, 500), "le sort fini : le gris est parti, la barre est descendue", 15, "text3")
    resbar(X + 60, 512, 400, 16, 0.71, 0, "#3d6fe0", "710 / 1 000", "inside", 15)

    cv.text((X, 640), "C  cible · rage", 24, "text", weight="Light")
    cv.text((X, 668), "texte dessous, en % ; pas de gris (seulement tes sorts)", 15, "text2")
    resbar(X + 60, 700, 448, 7, 0.45, 0, "#f2a27e", "45 %", "below", 17, mirror=True)

    cv.text((X, 820), "Gris : le coût du sort en cours, posé au bout de la partie remplie (il suit la barre).", 16,
            "text3")
    cv.text((X, 846), "Ton sort seulement (le jeu ne donne pas le coût des sorts des monstres).", 16, "text3")

    # réglages
    x0, x1 = 1000, W2 - 80
    r = _Rows(cv, x0, x1, 120)
    r.section("Textes · Ressource  (pour chaque cadre, comme la vie)", first=True)
    r.row("Montrer", None, _ui_switch, True)
    r.row("Chiffres", None, _ui_choice, ["820", "820 / 1 000", "82 %"], "820")
    r.row("Place", None, _ui_choice, ["dans la barre", "au bout", "dessous"], "au bout")
    r.row("Taille", None, _ui_slider, 0.3, "10")
    r.section("Ressources · Coût du sort")
    r.row("Coût en gris", "ce que ton sort en cours va dépenser", _ui_switch, True)
    cv.text((x0, r.y + 50), "La police est celle choisie pour le cadre (Textes).", 16, "text3")
    return cv.img


def _group_icon(cv, kind, cx, cy, r):
    """Icônes de groupe proposées (HydreUI, 10/12/2026), centrées sur (cx, cy), rayon r : chef (petit drapeau d'or),
    rôles (textures d'Hydre), JcJ (blason), marques de raid (celles du jeu, ici esquissées)."""
    if kind == "leader":
        def flag(d, w, h):
            d.rectangle((0.18 * w, 0.08 * h, 0.28 * w, 0.95 * h), fill=255)
            d.polygon([(0.28 * w, 0.1 * h), (0.92 * w, 0.3 * h), (0.28 * w, 0.55 * h)], fill=255)
        cv.shape((cx - r, cy - r, cx + r, cy + r), flag, "gold")
    elif kind in ("tank", "heal", "dps"):
        cv.icon({"tank": "RoleTank32", "heal": "RoleHeal32", "dps": "RoleDps32"}[kind], int(cx - r), int(cy - r),
                int(2 * r), "text")
    elif kind == "pvp":
        def shield(d, w, h):
            d.polygon([(0.12 * w, 0.1 * h), (0.88 * w, 0.1 * h), (0.88 * w, 0.5 * h), (0.5 * w, 0.95 * h),
                       (0.12 * w, 0.5 * h)], fill=255)
        cv.shape((cx - r, cy - r, cx + r, cy + r), shield, "loss")
    elif kind == "star":
        _rank_icon(cv, "elite", cx, cy, r)
    elif kind == "skull":
        cv.dot(cx, cy - r * 0.15, int(r * 0.8), "white")
        cv.d.rectangle((cx - r * 0.45, cy + r * 0.3, cx + r * 0.45, cy + r * 0.85), fill=rgb("white"))
        cv.dot(int(cx - r * 0.32), int(cy - r * 0.15), int(r * 0.2), "#1a1b1d")
        cv.dot(int(cx + r * 0.32), int(cy - r * 0.15), int(r * 0.2), "#1a1b1d")
    elif kind == "cross":
        cv.d.line((cx - r * 0.8, cy - r * 0.8, cx + r * 0.8, cy + r * 0.8), fill=rgb("#e05555"), width=int(r * 0.5))
        cv.d.line((cx - r * 0.8, cy + r * 0.8, cx + r * 0.8, cy - r * 0.8), fill=rgb("#e05555"), width=int(r * 0.5))


def mockup_ui_group_icons():
    """HydreUI, cadres d'unité : icônes de groupe (demande du joueur, 10/12/2026) : chef de groupe, rôle (tank,
    soigneur, dégâts), JcJ, et la marque de raid (crâne, croix...). Deux places proposées, sur ton cadre et la cible."""
    W2, H2 = 1900, 980
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · cadres d'unité · icônes de groupe · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.label((60, 130), "Les icônes", 15)
    x = 60
    for kind, name in (("leader", "Chef"), ("tank", "Tank"), ("heal", "Soigneur"), ("dps", "Dégâts"),
                       ("pvp", "JcJ"), ("skull", "Marque de raid")):
        _group_icon(cv, kind, x + 18, 180, 15)
        cv.text((x + 44, 188), name, 20, "text")
        x += 220
    cv.text((60, 236), "chef : or · rôle : gris clair · JcJ : blason rouge adouci · marques de raid : celles du jeu (crâne, "
            "croix, étoile...)", 16, "text2")

    k = 1.6
    icon, gap, bw, hh = 34, 10, 280, 11
    FW = (icon + gap + bw) * k
    cols = (("A", "sur le portrait", "pastilles aux coins du portrait (comme le rang) ; marque de raid au-dessus"),
            ("B", "dans la ligne du nom", "petites icônes après « Chaman lvl. 13 » ; marque de raid au milieu de la barre de vie"))
    for ci, (letter, title, sub) in enumerate(cols):
        y0 = 300 + ci * 330
        cv.text((60, y0), letter + "  " + title, 26, "text", weight="Light")
        cv.text((60, y0 + 28), sub, 15, "text2")
        frames_ = ((80, False, "SHAMAN", "Nestor Grospaf", "Chaman lvl. 13", "1 840 / 2 100", 0.86,
                    ("leader", "heal", None)),
                   (980, True, "WARRIOR", "Brann Hautecime", "Guerrier lvl. 14", "2 020 / 2 300", 0.62,
                    (None, "tank", "pvp")))
        for fx, mirror, cls, name, info, values, hp, icons in frames_:
            fy = y0 + 110
            _ui_frame(cv, fx, fy, k, cls, name, info, values, hp, "#3d6fe0" if not mirror else "#f2a27e", 0.7,
                      mirror=mirror, color=cls, portrait=False)
            ix = fx + FW - icon * k if mirror else fx
            iy = fy + (15 + 4) * k - (icon * k - (hh + 4) * k) / 2 - 4 * k
            bx = fx if mirror else fx + (icon + gap) * k
            by = fy + (15 + 4) * k
            leader, role, pvp = icons
            raid = "skull" if mirror else "star"
            if letter == "A":
                inner_x = ix if mirror else ix + icon * k     # coin tourné vers la barre
                outer_x = ix + icon * k if mirror else ix
                def badge(cx, cy, kind):
                    cv.dot(int(cx), int(cy), int(8 * k), "bg")
                    cv.dot(int(cx), int(cy), int(7.2 * k), "line2")
                    cv.dot(int(cx), int(cy), int(6.4 * k), "bg")
                    _group_icon(cv, kind, cx, cy, int(4.4 * k))
                if leader:
                    badge(inner_x - (2 * k if not mirror else -2 * k), iy + 2 * k, "leader")
                if role:
                    badge(outer_x, iy + icon * k - 2 * k, role)
                if pvp:
                    badge(inner_x, iy + icon * k - 2 * k, "pvp")
                _group_icon(cv, raid, ix + icon * k / 2, iy - 11 * k, int(7 * k))
            else:
                ns = int(13 * k)
                kinds = [kd for kd in (leader, role, pvp) if kd]
                step = 13 * k
                off = cv.width(name, ns) + 8 * k + cv.width(info, int(9.5 * k)) + 12 * k
                for i, kd in enumerate(kinds):
                    if mirror:
                        cx = bx + bw * k - off - i * step
                    else:
                        cx = bx + off + i * step
                    _group_icon(cv, kd, cx, by - 10.5 * k, int(5 * k))
                _group_icon(cv, raid, bx + bw * k / 2, by + hh * k / 2, int(6 * k))
    cv.text((60, H2 - 40), "Infobulle de chaque icône : « Chef du groupe », « Rôle : soigneur », « JcJ activé », « Marque : crâne ».",
            16, "text3")
    return cv.img


THREAT_COLORS = {1: "#f3d98b", 2: "#f2b27e", 3: "#f19a9a"}


def mockup_ui_threat():
    """HydreUI, cadres d'unité : menace (demande du joueur, 10/12/2026 ; relevé /hui menace : tout est lisible, même
    en combat). Trois façons de la montrer, sur ton cadre et la cible ; seul, rien (tu as toujours toute la menace)."""
    W2, H2 = 1900, 1180
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · cadres d'unité · menace · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.label((60, 130), "Les niveaux du jeu", 15)
    x = 60
    for lvl, word in ((1, "tu vas la prendre"), (2, "tu l'as, de justesse"), (3, "le monstre te tape")):
        cv.dot(x + 10, 182, 9, THREAT_COLORS[lvl])
        cv.text((x + 30, 189), word, 20, "text")
        x += 330
    cv.text((x, 189), "rien en dessous (personne ne te regarde)", 20, "text3")
    cv.text((60, 236), "or · orange adouci · rouge adouci ; ton pourcentage de menace sur la cible (87 %) ; "
            "seul ou sans menace : rien n'est montré", 16, "text2")

    k = 1.6
    icon, gap, bw, hh = 34, 10, 280, 11
    W = (icon + gap + bw)

    def portrait(fx, fy, mirror, col, glow):
        ix = fx + W * k - icon * k if mirror else fx
        iy = fy + 19 * k - (icon * k - 15 * k) / 2 - 4 * k
        if glow:
            cv.glow(int(ix + icon * k / 2), int(iy + icon * k / 2), int(icon * k * 1.2), col, 0.5)
        cv.rrect((ix, iy, ix + icon * k, iy + icon * k), 6 * k / 1.6, col)
        cv.rrect((ix + 2, iy + 2, ix + icon * k - 2, iy + icon * k - 2), 6 * k / 1.6, "tile")

    rows = (("A", "le portrait", "le liseré et la lueur de ton portrait prennent la couleur de la menace ; "
             "sur la cible, « menace 87 % » sous ses barres"),
            ("B", "une barre de menace", "fine barre sous la cible, remplie de ton pourcentage, à sa couleur ; "
             "ton cadre ne change pas"),
            ("C", "un halo", "lueur douce autour de ton cadre, de la couleur de la menace ; "
             "sur la cible, « menace 87 % » sous ses barres"))
    fk = 1.25
    for ri, (letter, title, sub) in enumerate(rows):
        y0 = 300 + ri * 270
        cv.text((60, y0), letter + "  " + title, 26, "text", weight="Light")
        cv.text((60, y0 + 28), sub, 15, "text2")
        fy = y0 + 100
        for px, lvl, pct in ((70, 3, "100 %"), (970, 1, "87 %")):
            col = THREAT_COLORS[lvl]
            tx = px + W * fk + 50
            if letter == "C":
                # halo : lueur très douce, serrée autour de ton cadre
                x0, y1 = px - 6, fy + 2 * fk
                x1, y2 = px + W * fk + 6, fy + 38 * fk
                for grow, al in ((14, 10), (9, 16), (5, 24), (2, 34)):
                    cv.rrect((x0 - grow, y1 - grow, x1 + grow, y2 + grow), 8 + grow, col, alpha=al)
                cv.rrect((x0, y1, x1, y2), 8, "outer")
            _ui_frame(cv, px, fy, fk, "SHAMAN", "Nestor Grospaf", "Chaman lvl. 13", None, 0.86, "#3d6fe0", 0.7)
            if letter == "A":
                ix, iy = px, fy + 19 * fk - (icon * fk - 15 * fk) / 2 - 4 * fk
                cv.glow(int(ix + icon * fk / 2), int(iy + icon * fk / 2), int(icon * fk * 1.25), col, 0.55)
                cv.rrect((ix, iy, ix + icon * fk, iy + icon * fk), 6 * fk / 1.6, col)
                cv.rrect((ix + 2, iy + 2, ix + icon * fk - 2, iy + icon * fk - 2), 6 * fk / 1.6, "tile")
            _ui_frame(cv, tx, fy, fk, "loss", "Gnoll pillard", "Humanoïde lvl. 12", None, 0.55, "#f2a27e", 0.8,
                      mirror=True)
            by = fy + 19 * fk + hh * fk + 4 * fk
            if letter == "B":
                yy = by + 4 * fk
                cv.d.rectangle((tx, yy, tx + bw * fk, yy + 3 * fk), fill=rgb("#1d1e21"))
                frac = 1.0 if lvl == 3 else 0.87
                cv.d.rectangle((tx + bw * fk * (1 - frac), yy, tx + bw * fk, yy + 3 * fk), fill=rgb(col))
                cv.text((tx, yy + 3 * fk + 13 * fk), pct, int(10 * fk), col)
            else:
                cv.text((tx + bw * fk, by + 15 * fk), "menace " + pct, int(10 * fk), col, anchor="rs")
            cv.text((px, fy + 80 * fk), ("le monstre te tape" if lvl == 3 else "tu vas la prendre"), 15, "text3")
    cv.text((60, H2 - 70), "Réglages (Général) : « Menace » activé ; « Seulement en groupe » activé (seul, tu as "
            "toujours toute la menace).", 16, "text2")
    cv.text((60, H2 - 40), "Infobulle : « Menace : 87 % · tu vas la prendre ».", 16, "text3")
    return cv.img


def _state_icon(cv, kind, cx, cy, r, color):
    """Icônes d'état proposées : prise débranchée (déconnecté), crâne (mort), fantôme."""
    if kind == "off":
        def plug(d, w, h):
            # prise : corps arrondi, deux broches en haut, câble en bas ; barrée en biais
            d.rounded_rectangle((0.26 * w, 0.32 * h, 0.74 * w, 0.62 * h), int(0.08 * w), fill=255)
            d.rectangle((0.34 * w, 0.12 * h, 0.42 * w, 0.32 * h), fill=255)
            d.rectangle((0.58 * w, 0.12 * h, 0.66 * w, 0.32 * h), fill=255)
            d.polygon([(0.36 * w, 0.62 * h), (0.64 * w, 0.62 * h), (0.55 * w, 0.74 * h), (0.45 * w, 0.74 * h)], fill=255)
            d.rectangle((0.46 * w, 0.74 * h, 0.54 * w, 0.92 * h), fill=255)
            d.line((0.12 * w, 0.9 * h, 0.88 * w, 0.1 * h), fill=0, width=int(0.17 * w))
            d.line((0.14 * w, 0.88 * h, 0.86 * w, 0.12 * h), fill=255, width=int(0.07 * w))
        cv.shape((cx - r, cy - r, cx + r, cy + r), plug, color)
    elif kind == "dead":
        def skull(d, w, h):
            d.ellipse((0.14 * w, 0.06 * h, 0.86 * w, 0.72 * h), fill=255)
            d.rectangle((0.3 * w, 0.6 * h, 0.7 * w, 0.92 * h), fill=255)
            d.ellipse((0.27 * w, 0.32 * h, 0.45 * w, 0.5 * h), fill=0)
            d.ellipse((0.55 * w, 0.32 * h, 0.73 * w, 0.5 * h), fill=0)
            d.rectangle((0.42 * w, 0.76 * h, 0.46 * w, 0.92 * h), fill=0)
            d.rectangle((0.54 * w, 0.76 * h, 0.58 * w, 0.92 * h), fill=0)
        cv.shape((cx - r, cy - r, cx + r, cy + r), skull, color)
    else:
        def ghost(d, w, h):
            d.ellipse((0.18 * w, 0.06 * h, 0.82 * w, 0.66 * h), fill=255)
            d.rectangle((0.18 * w, 0.36 * h, 0.82 * w, 0.8 * h), fill=255)
            for i in range(3):
                x0 = 0.18 * w + i * 0.2133 * w
                d.polygon([(x0, 0.8 * h), (x0 + 0.2133 * w, 0.8 * h), (x0 + 0.1066 * w, 0.95 * h)], fill=255)
            d.ellipse((0.34 * w, 0.3 * h, 0.44 * w, 0.42 * h), fill=0)
            d.ellipse((0.56 * w, 0.3 * h, 0.66 * w, 0.42 * h), fill=0)
        cv.shape((cx - r, cy - r, cx + r, cy + r), ghost, color)


def mockup_ui_states():
    """HydreUI, cadres d'unité : joueur déconnecté, mort ou fantôme (demande du joueur, 10/12/2026 ; relevé /hui etat :
    « connecté » lisible, le jeu prévient). Aujourd'hui : mort et fantôme ont un portrait gris et le mot à la place des
    chiffres ; déconnecté : rien. Deux façons, sur la cible (même chose sur la focalisation et la cible de la cible)."""
    W2, H2 = 1900, 1000
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · cadres d'unité · déconnecté, mort, fantôme · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 130), "Aujourd'hui : mort et fantôme ont un portrait gris, un nom estompé et « mort » / « fantôme » à la "
            "place des chiffres ; déconnecté : rien (on croit le joueur là).", 17, "text2")
    k = 1.25
    icon, gap, bw, hh = 34, 10, 280, 11
    W = icon + gap + bw
    states = (("off", "Déconnecté", "hors ligne"), ("dead", "Mort", "mort"), ("ghost", "Fantôme", "fantôme"))
    rows = (("A", "estompé", "tout le cadre à moitié transparent, barre vide grise, le mot à la place des chiffres "
             "(comme aujourd'hui pour un mort)"),
            ("B", "pastille sur le portrait", "portrait gris avec l'icône de l'état au milieu, barre vide grise, "
             "le mot à la place des chiffres"))
    for ri, (letter, title, sub) in enumerate(rows):
        y0 = 210 + ri * 330
        cv.text((60, y0), letter + "  " + title, 26, "text", weight="Light")
        cv.text((60, y0 + 28), sub, 15, "text2")
        fy = y0 + 110
        for si, (kind, word, small) in enumerate(states):
            fx = 70 + si * 600
            name = "Brann Hautecime"
            if letter == "A":
                _ui_frame(cv, fx, fy, k, "label", name, "Guerrier lvl. 14", small, 0.0, None, 0, mirror=True,
                          color="#4a4c53")
            else:
                _ui_frame(cv, fx, fy, k, "label", name, "Guerrier lvl. 14", small, 0.0, None, 0, mirror=True,
                          color="label")
                ix = fx + W * k - icon * k
                iy = fy + 19 * k - (icon * k - 15 * k) / 2 - 4 * k
                _state_icon(cv, kind, ix + icon * k / 2, iy + icon * k / 2, int(icon * k * 0.42), "text")
            cv.text((fx + W * k - icon * k, fy + 72 * k), word, 15, "text3")
    cv.text((60, H2 - 100), "Pour les deux : le nom reste lisible (gris) ; la ligne d'infos garde classe et niveau ; "
            "à la reconnexion ou à la résurrection, tout revient d'un coup.", 16, "text2")
    cv.text((60, H2 - 70), "Infobulle de la pastille (B) : « Déconnecté », « Mort », « Fantôme ». Ton propre cadre : "
            "mort et fantôme seulement.", 16, "text3")
    return cv.img


AURA_TYPES = {"magic": "#9cc8f5", "poison": "#a8e0b4", "curse": "#c6b8f5", "disease": "#e6b596", "none": "#f19a9a",
              "buff": "#696b72", "enchant": "#c6b8f5"}


def _aura(cv, x, y, s, kind, dur=None, count=None, where="below", mine=True, dcol="text2"):
    """Icône d'effet habillée (carré vide = icône du jeu) : coins arrondis, liseré, durée, charges."""
    col = AURA_TYPES[kind]
    cv.rrect((x, y, x + s, y + s), s * 0.16, col)
    cv.rrect((x + 2, y + 2, x + s - 2, y + s - 2), s * 0.14, "tile")
    if not mine:
        cv.rrect((x + 2, y + 2, x + s - 2, y + s - 2), s * 0.14, "#060607", alpha=110)
    if count:
        cv.text((x + s - 3, y + s - 4), count, int(s * 0.36), "white", weight="Medium", anchor="rs")
    if dur:
        if where == "below":
            cv.text((x + s / 2, y + s + s * 0.38), dur, int(s * 0.3), dcol, anchor="ms")
        else:
            cv.text((x + 4, y + s * 0.38), dur, int(s * 0.3), "white", weight="Medium")


def mockup_ui_auras():
    """HydreUI : buffs et débuffs (choix du joueur, 10/12/2026, après le relevé /hui effets) : tes buffs du jeu en haut
    de l'écran, habillés ; tes débuffs du jeu sous ton cadre ; les effets de la cible hors combat seulement."""
    W2, H2 = 1900, 1240
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · buffs et débuffs · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "En combat, le jeu ne laisse lire aucun effet aux addons : HydreUI habille et place les buffs et "
            "débuffs du jeu (qu'il remplit lui-même, même en combat).", 17, "text2")

    # 1. en haut de l'écran
    cv.text((60, 200), "1  Tes buffs, en haut de l'écran", 26, "text", weight="Light")
    cv.text((60, 228), "icônes du jeu à coins arrondis, fin liseré gris (violet : enchantement d'arme), une ligne de "
            "droite à gauche ; place et taille dans le mode édition", 15, "text2")
    s = 46
    rows = (("A", "durée sous l'icône", "below"), ("B", "durée sur l'icône, en haut à gauche", "inside"))
    buffs = (("enchant", "28 m", None), ("buff", "58 m", None), ("buff", "12 m", "3"), ("buff", "4 m", None),
             ("buff", "45 s", None), ("buff", "1 h", None), ("buff", None, None))
    for ri, (letter, title, where) in enumerate(rows):
        y = 300 + ri * 120
        cv.text((60, y + 30), letter + "  " + title, 20, "text")
        x = W2 - 80 - s
        for kind, dur, cnt in buffs:
            _aura(cv, x, y, s, kind, dur, cnt, where)
            x -= s + 10
    cv.hline(60, W2 - 60, 540, "line")

    # 2. sous ton cadre
    k = 1.4
    cv.text((60, 600), "2  Tes débuffs, sous ton cadre", 26, "text", weight="Light")
    cv.text((60, 628), "les débuffs du jeu, posés sous ta barre ; liseré de la couleur du type (magie, poison, malédiction, "
            "maladie ; rouge : physique)", 15, "text2")
    fx, fy = 80, 690
    fw = _ui_frame(cv, fx, fy, k, "SHAMAN", "Nestor Grospaf", "Chaman lvl. 13", "1 840 / 2 100", 0.86, "#3d6fe0", 0.7)
    bx = fx + (34 + 10) * k
    ds = 34
    x, y = bx, fy + (15 + 4 + 11 + 4) * k + 14
    for kind, dur, cnt in (("poison", "12 s", "2"), ("curse", "1 m", None), ("magic", "6 s", None), ("none", "3 s", None)):
        _aura(cv, x, y, ds, kind, dur, cnt, "below")
        x += ds + 8
    lx = 1000
    for i, (kind, word) in enumerate((("magic", "magie"), ("poison", "poison"), ("curse", "malédiction"),
                                      ("disease", "maladie"), ("none", "physique"))):
        cv.rrect((lx, 700 + i * 36, lx + 22, 722 + i * 36), 4, AURA_TYPES[kind])
        cv.rrect((lx + 2, 702 + i * 36, lx + 20, 720 + i * 36), 3, "tile")
        cv.text((lx + 34, 718 + i * 36), word, 17, "text")
    cv.hline(60, W2 - 60, 900, "line")

    # 3. la cible, hors combat
    cv.text((60, 960), "3  Les effets de ta cible, hors combat seulement", 26, "text", weight="Light")
    cv.text((60, 988), "sous le cadre de la cible : ses débuffs (les tiens en clair, ceux des autres estompés), puis ses "
            "buffs plus petits ; dès le combat, la rangée disparaît", 15, "text2")
    tx, ty = 80, 1050
    _ui_frame(cv, tx, ty, k, "loss", "Gnoll pillard", "Humanoïde lvl. 12", "640 / 800", 0.8, "#f2a27e", 0.8, mirror=True)
    W = (34 + 10 + 280) * k
    x = tx + 280 * k
    y = ty + (15 + 4 + 11 + 4) * k + 14
    for kind, dur, mine, sz in (("poison", "14 s", True, 30), ("magic", "8 s", True, 30), ("curse", "1 m", False, 30),
                                ("buff", None, True, 22), ("buff", None, True, 22)):
        x -= sz
        _aura(cv, x, y, sz, kind, dur, None, "below", mine)
        x -= 7
    ox = 1000
    _ui_frame(cv, ox, ty, k, "loss", "Gnoll pillard", "Humanoïde lvl. 12", "640 / 800", 0.8, "#f2a27e", 0.8, mirror=True)
    cv.text((ox + 280 * k, ty + (15 + 4 + 11 + 4) * k + 34), "en combat : rien", 16, "text3", anchor="rs")
    cv.text((60, H2 - 30), "Infobulle d'une icône : celle du jeu (nom et texte de l'effet) ; clic droit sur un buff : "
            "l'enlever, comme dans le jeu (hors combat).", 16, "text3")
    return cv.img


def _terrain(w, h, seed=3):
    """Terrain de minicarte inventé : taches d'herbe, de terre et un chemin, adoucies."""
    import random
    from PIL import ImageFilter
    rnd = random.Random(seed)
    img = Image.new("RGB", (w, h), (58, 74, 44))
    d = ImageDraw.Draw(img)
    for _ in range(70):
        x, y, r = rnd.randint(0, w), rnd.randint(0, h), rnd.randint(w // 14, w // 5)
        d.ellipse((x - r, y - r, x + r, y + r), fill=rnd.choice(((70, 88, 50), (48, 62, 38), (92, 84, 58), (64, 80, 46))))
    d.line([(0, h * 0.7), (w * 0.3, h * 0.55), (w * 0.55, h * 0.6), (w * 0.8, h * 0.35), (w, h * 0.3)],
           fill=(132, 116, 84), width=max(6, w // 40))
    d.ellipse((w * 0.62, h * 0.62, w * 0.9, h * 0.86), fill=(52, 84, 104))
    return img.filter(ImageFilter.GaussianBlur(w / 70))


def _ui_mm_icon(cv, kind, cx, cy, r, color="text"):
    """Petites icônes fines à nous (proposées) : courrier, suivi (loupe), file d'attente (œil), tiroir (4 carrés).
    Nom à part : _mm_icon est celle du micro-menu d'Hydre (elles se masquaient, corrigé le 17/12/2026)."""
    d, c = cv.d, rgb(color)
    if kind == "mail":
        d.rectangle((cx - r, cy - r * 0.7, cx + r, cy + r * 0.7), outline=c, width=3)
        d.line((cx - r, cy - r * 0.7, cx, cy + r * 0.1, cx + r, cy - r * 0.7), fill=c, width=3)
    elif kind == "track":
        d.ellipse((cx - r * 0.85, cy - r * 0.85, cx + r * 0.35, cy + r * 0.35), outline=c, width=3)
        d.line((cx + r * 0.2, cy + r * 0.2, cx + r, cy + r), fill=c, width=4)
    elif kind == "queue":
        d.arc((cx - r, cy - r * 0.9, cx + r, cy + r * 0.9), 200, 340, fill=c, width=3)
        d.arc((cx - r, cy - r * 0.9, cx + r, cy + r * 0.9), 20, 160, fill=c, width=3)
        cv.dot(cx, cy, int(r * 0.35), color)
    elif kind == "drawer":
        s, g = r * 0.8, r * 0.25
        for dx in (-1, 1):
            for dy in (-1, 1):
                x0 = cx + (g / 2 if dx > 0 else -g / 2 - s)
                y0 = cy + (g / 2 if dy > 0 else -g / 2 - s)
                cv.rrect((x0, y0, x0 + s, y0 + s), 2, color)


def _mm_button(cv, kind, cx, cy, r=17, color="text", dot=None):
    """Bouton d'un coin : petite case sombre à liseré fin ; dot : pastille (ex. courrier en attente)."""
    cv.rrect((cx - r, cy - r, cx + r, cy + r), 6, "line2")
    cv.rrect((cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2), 5, "#111214")
    _ui_mm_icon(cv, kind, cx, cy, r * 0.5, color)
    if dot:
        cv.dot(int(cx + r - 4), int(cy - r + 4), 5, dot)


def _minimap(cv, x, y, s, zone="inside", mail=True, queue=True, open_drawer=False):
    """Minicarte carrée d'HydreUI (proposée) à (x, y), côté s."""
    pad = 3
    cv.d.rectangle((x - pad, y - pad, x + s + pad - 1, y + s + pad - 1), fill=rgb("line2"))
    ter = _terrain(s, s)
    mask = Image.new("L", (s * SS, s * SS), 0)
    ImageDraw.Draw(mask).rectangle((0, 0, s * SS - 1, s * SS - 1), fill=255)
    cv.img.paste(ter, (x, y), mask.resize((s, s), Image.LANCZOS))
    # points (groupe, quêtes) et la flèche du joueur
    for px, py, col in ((0.3, 0.35, "gold"), (0.72, 0.22, "gold"), (0.2, 0.78, "SHAMAN"), (0.6, 0.7, "white")):
        cv.dot(int(x + s * px), int(y + s * py), 4, col)
    cx, cy = x + s / 2, y + s / 2
    cv.shape((cx - 10, cy - 12, cx + 11, cy + 13),
             lambda d, w, h: d.polygon([(w / 2, 0), (w, h), (w / 2, h * 0.72), (0, h)], fill=255), "white")
    zc = "gain"
    if zone == "above":
        cv.text((x + s / 2, y - 16), "Forêt d'Elwynn", 20, zc, anchor="ms")
        cv.text((x + s / 2, y - 40), "Comté-du-Lac", 14, "text2", anchor="ms")
    else:
        cv.rrect((x, y, x + s, y + 40), 8, "#060607", alpha=150)
        cv.text((x + s / 2, y + 27), "Forêt d'Elwynn", 18, zc, anchor="ms")
    # coordonnées, centrées en bas, sur un voile
    cv.rrect((x + s / 2 - 52, y + s - 32, x + s / 2 + 52, y + s - 6), 6, "#060607", alpha=170)
    cv.text((x + s / 2, y + s - 13), "42.6 · 65.3", 16, "text", anchor="ms")
    # coins : suivi (toujours), courrier (en attente), file (en file) ; tiroir sous la carte
    top = y + (58 if zone == "inside" else 22)
    _mm_button(cv, "track", x + s - 24, top)
    if mail:
        _mm_button(cv, "mail", x + 24, top, dot="accent")
    if queue:
        _mm_button(cv, "queue", x + 24, y + s - 24, color="accent")
    _mm_button(cv, "drawer", x + s - 24, y + s + 30, color="accent" if open_drawer else "text")
    if open_drawer:
        # sous la carte, de sa largeur (demande du joueur) : autant de boutons par ligne qu'il en tient
        cs, g = 34, 8
        n = (s - 2 * g + g) // (cs + g)
        k = 11
        rows = (k + n - 1) // n
        gx0 = x + (s - (n * (cs + g) - g)) / 2
        gy0 = y + s + 58
        cv.rrect((x - pad, gy0 - g - 2, x + s + pad, gy0 + rows * (cs + g) + 2), 8, "line2")
        cv.rrect((x - pad + 2, gy0 - g, x + s + pad - 2, gy0 + rows * (cs + g)), 7, "bg")
        for i in range(k):
            bx, by = gx0 + (i % n) * (cs + g), gy0 + (i // n) * (cs + g)
            cv.rrect((bx, by, bx + cs, by + cs), 6, "line2")
            cv.rrect((bx + 2, by + 2, bx + cs - 2, by + cs - 2), 5, "tile")


def mockup_ui_minimap():
    """HydreUI : minicarte (choix du joueur, 10/12/2026) : carrée à la taille voulue, nom de la zone, coordonnées,
    boutons du jeu redessinés aux coins (montrés quand ils servent), boutons des addons rangés dans un tiroir. Idées
    reprises de CœurUI (module Minicarte), simplifiées."""
    W2, H2 = 1900, 1240
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · minicarte · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Carrée, taille réglable ; sans la bordure ronde, la boussole, les boutons + / -, l'heure ni le "
            "calendrier du jeu. Zoom à la molette.", 17, "text2")
    s = 340
    for i, (letter, title, zone) in enumerate((("A", "nom de la zone au-dessus de la carte", "above"),
                                              ("B", "nom de la zone dans la carte, en haut", "inside"))):
        x0 = 80 + i * 560
        cv.text((x0, 200), letter + "  " + title, 22, "text")
        _minimap(cv, x0 + 60, 300, s, zone)
    x0 = 1200
    cv.text((x0, 200), "Tiroir ouvert : sous la carte, de sa largeur", 22, "text")
    _minimap(cv, x0 + 60, 300, s, "above", mail=False, queue=False, open_drawer=True)

    # légende des coins
    y = 860
    cv.hline(60, W2 - 60, y - 40, "line")
    cv.text((60, y), "Aux coins (icônes fines à nous, l'action reste celle du jeu)", 22, "text")
    items = (("track", "suivi", "toujours ; clic : le menu de suivi du jeu", "text", None),
             ("mail", "courrier", "seulement avec du courrier en attente ; survol : les expéditeurs", "text", "accent"),
             ("queue", "file d'attente", "seulement en file (donjon, champ de bataille) ; clic : l'état de la file",
              "accent", None),
             ("drawer", "tiroir", "sous la carte : une grille de la largeur de la carte, les boutons des addons", "text", None))
    for i, (kind, name, desc, col, dot) in enumerate(items):
        yy = y + 50 + i * 52
        _mm_button(cv, kind, 84, yy - 6, color=col, dot=dot)
        cv.text((120, yy), name, 19, "text")
        cv.text((280, yy), desc, 16, "text2")

    # réglages
    r = _Rows(cv, 1150, W2 - 80, y - 20)
    r.section("Minicarte", first=True)
    r.row("Taille", None, _ui_slider, 0.45, "220")
    r.row("Zoom à la molette", None, _ui_switch, True)
    r.row("Nom de la zone", None, _ui_switch, True)
    r.row("Coordonnées", None, _ui_switch, True)
    r.row("Boutons des addons", "rangés dans le tiroir", _ui_switch, True)
    cv.text((60, H2 - 30), "Mode édition : la carte se place et se règle (taille) ; nom, boutons et tiroir la suivent. "
            "Couper l'élément : /reload, la minicarte du jeu revient telle quelle.", 16, "text3")
    return cv.img


def _ab_button(cv, x, y, s, state="ready", key=None, count=None, macro=None, cd=None, panel=False):
    """Bouton d'action d'HydreUI (proposé) : comme les icônes d'effets (coins arrondis, liseré gris fin, fond sombre).
    state : ready, cd (voile sombre + temps), range (hors de portée : teinte rouge), mana (pas assez : bleu),
    empty (case vide), glow (sort mis en avant par le jeu : liseré clair)."""
    edge = {"glow": "gold", "empty": "line2"}.get(state, "label")
    cv.rrect((x, y, x + s, y + s), s * 0.16, edge)
    cv.rrect((x + 2, y + 2, x + s - 2, y + s - 2), s * 0.14, "tile" if state != "empty" else "#111214")
    if state == "empty":
        return
    # « icône du jeu » : un dégradé neutre
    cv.rrect((x + 5, y + 5, x + s - 5, y + s - 5), s * 0.1, "#3a3c42")
    if state == "range":
        cv.rrect((x + 2, y + 2, x + s - 2, y + s - 2), s * 0.14, "loss", alpha=110)
    if state == "mana":
        cv.rrect((x + 2, y + 2, x + s - 2, y + s - 2), s * 0.14, "#3d6fe0", alpha=120)
    if state == "cd":
        cv.rrect((x + 2, y + 2, x + s - 2, y + s - 2), s * 0.14, "#060607", alpha=170)
        cv.text((x + s / 2, y + s / 2 + s * 0.14), cd or "8", int(s * 0.38), "white", weight="Medium", anchor="ms")
    if key:
        cv.text((x + s - 4, y + s * 0.3), key, int(s * 0.24), "text", anchor="rs")
    if count:
        cv.text((x + s - 4, y + s - 5), count, int(s * 0.28), "white", weight="Medium", anchor="rs")
    if macro:
        cv.text((x + s / 2, y + s - 5), macro, int(s * 0.2), "text2", anchor="ms")


def _ab_bar(cv, x, y, n, s, gap, per=None, panel=False, states=None, keys=True):
    per = per or n
    rows = (n + per - 1) // per
    w, h = per * (s + gap) - gap, rows * (s + gap) - gap
    if panel:
        cv.rrect((x - 8, y - 8, x + w + 8, y + h + 8), 8, "line2")
        cv.rrect((x - 6, y - 6, x + w + 6, y + h + 6), 7, "bg")
    for i in range(n):
        bx, by = x + (i % per) * (s + gap), y + (i // per) * (s + gap)
        st = (states or {}).get(i, {})
        _ab_button(cv, bx, by, s, st.get("state", "ready"), (st.get("key") or (str(i + 1) if i < 9 else ("0", "-", "=")[i - 9]))
                   if keys else None, st.get("count"), st.get("macro"), st.get("cd"))
    return w, h


def mockup_ui_actionbars():
    """HydreUI : barres d'action (choix du joueur, 10/12/2026) : barres 1 à 8, familier et postures, boutons spéciaux,
    barres d'XP et de réputation. Boutons du jeu (le jeu les tient à jour), rangés et habillés comme les icônes
    d'effets. Idées reprises de CœurUI (module Barres d'actions), simplifiées."""
    W2, H2 = 1900, 2400
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · barres d'action · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Les boutons du jeu, rangés dans les barres d'HydreUI et habillés comme les icônes d'effets ; "
            "le jeu les tient à jour (sorts, recharges, raccourcis). Rien ne bouge en combat.", 17, "text2")

    # 1. à l'écran
    cv.text((60, 196), "1  À l'écran (taille réelle x 1,4)", 26, "text", weight="Light")
    s, g = 46, 6
    bw = 12 * (s + g) - g
    x0 = (W2 - bw) // 2
    yb1, yb2 = 720, 660
    # familier (gauche) et postures (droite), au-dessus des barres
    _ab_bar(cv, x0, 596, 10, 32, 5, keys=False, states={2: {"state": "cd", "cd": "3"}})
    cv.text((x0, 586), "familier", 14, "text3")
    pw = 4 * (32 + 5) - 5
    _ab_bar(cv, x0 + bw - pw, 596, 4, 32, 5, keys=False, states={1: {"state": "glow"}})
    cv.text((x0 + bw - pw, 586), "postures", 14, "text3")
    _ab_bar(cv, x0, yb2, 12, s, g, states={0: {"key": "S1"}, 3: {"state": "empty"}, 4: {"state": "empty"},
                                            8: {"macro": "Soins"}, 11: {"key": "S="}})
    _ab_bar(cv, x0, yb1, 12, s, g, states={1: {"state": "cd", "cd": "8"}, 3: {"state": "range"},
                                            5: {"state": "mana"}, 6: {"state": "glow"}, 7: {"count": "12"},
                                            9: {"state": "cd", "cd": "1 m"}})
    # barres d'XP (repos plus clair) et de réputation, fines sous la barre 1
    by = yb1 + s + 12
    cv.rrect((x0, by, x0 + bw, by + 6), 3, "#141517")
    cv.rrect((x0, by, x0 + int(bw * 0.62), by + 6), 3, "daily")
    cv.rrect((x0 + int(bw * 0.62), by, x0 + int(bw * 0.8), by + 6), 0, "#5e5873")
    cv.rrect((x0, by + 11, x0 + bw, by + 15), 2, "#141517")
    cv.rrect((x0, by + 11, x0 + int(bw * 0.35), by + 15), 2, "gain")
    cv.text((x0 + bw + 14, by + 8), "XP 62 % · repos", 14, "text2")
    cv.text((x0 + bw + 14, by + 26), "Hurlevent 35 %", 14, "text3")
    # bouton spécial (action en plus), plus grand, au-dessus
    ex = W2 // 2 - 36
    _ab_button(cv, ex, 440, 72, "glow", key=None)
    cv.text((ex + 36, 430), "action en plus (quand le jeu la donne)", 14, "text3", anchor="ms")
    # barres de côté (3 et 4) verticales, à droite
    rx = W2 - 140
    _ab_bar(cv, rx, 250, 12, 36, 5, per=1, keys=False)
    _ab_bar(cv, rx - 46, 250, 12, 36, 5, per=1, keys=False, states={0: {"state": "empty"}})
    cv.text((rx + 36, 238), "barres 3 et 4 (verticales)", 14, "text3", anchor="rs")

    # légende des états
    ly = 860
    cv.text((60, ly), "États (dessinés par le jeu, habillés par HydreUI)", 20, "text")
    items = (("ready", None, "prêt ; raccourci en petit en haut à droite"), ("cd", "8", "recharge : voile sombre, temps au milieu"),
             ("range", None, "hors de portée : teinte rouge adoucie"), ("mana", None, "pas assez de ressource : teinte bleue"),
             ("glow", None, "mis en avant par le jeu (proc) : liseré or"), ("empty", None, "case vide : visible seulement en "
                                                                                       "glissant un sort"))
    for i, (st, cd, word) in enumerate(items):
        xx, yy = 60 + (i % 3) * 600, ly + 30 + (i // 3) * 70
        _ab_button(cv, xx, yy, 46, st, key="1" if st == "ready" else None, cd=cd)
        cv.text((xx + 62, yy + 30), word, 16, "text2")
    cv.text((60, ly + 200), "Fond de barre : les boutons seuls (ci-dessus), ou posés sur un panneau sombre :", 16, "text2")
    _ab_bar(cv, 760, ly + 172, 12, 36, 5, panel=True, keys=False)
    cv.hline(60, W2 - 60, ly + 250, "line")

    # 2. réglages
    wy = ly + 300
    cv.text((60, wy - 10), "2  Réglages : un tiroir, quatre sous-rubriques ; Barres 1 à 8 : un menu choisit la barre",
            26, "text", weight="Light")
    cx = _ui_window(cv, 60, wy + 20, 1780, 1140, "Barres 1 à 8", "Barres d'action · une barre à la fois",
                    "Barres d'action", ["Barres 1 à 8", "Familier et postures", "Boutons spéciaux", "XP et réputation"],
                    "Barres 1 à 8")
    r = _Rows(cv, cx, cx + 1180, wy + 150)
    r.row("Barre", None, _ui_drop, "Barre 1 (principale)")
    r.section("Disposition")
    r.row("Montrer", None, _ui_switch, True)
    r.row("Boutons", None, _ui_slider, 1.0, "12")
    r.row("Par ligne", None, _ui_slider, 1.0, "12")
    r.row("Taille", None, _ui_slider, 0.5, "36")
    r.row("Espacement", None, _ui_slider, 0.25, "4")
    r.row("Fond de barre", "boutons posés sur un panneau sombre", _ui_switch, False)
    r.section("Visibilité")
    r.row("Montrer", None, _ui_choice, ["Toujours", "Au survol", "En combat", "Jamais"], "Toujours")
    r.row("Opacité hors survol", None, _ui_slider, 1.0, "100 %")
    r.section("Textes")
    r.row("Raccourci", None, _ui_switch, True)
    r.row("Nom des macros", None, _ui_switch, False)
    r.row("Charges", None, _ui_switch, True)
    cv.text((60, H2 - 30), "Familier et postures : les mêmes réglages (sans « Boutons »). Boutons spéciaux : taille. XP et "
            "réputation : montrer chacune, épaisseur. Tout se place au mode édition. Couper l'élément : /reload.", 16, "text3")
    return cv.img


def _ui_tip(cv, x, y, w, lines, ids=None, mark=False):
    """Infobulle d'HydreUI (proposée) : fond de la fenêtre d'HydreUI, liseré gris fin, angles nets, police d'HydreUI.
    lines : (texte, couleur, taille) ou (gauche, couleur, taille, droite, couleur_droite) ; ids : ligne grise du bas."""
    pad = 20
    h = pad * 2 - 6 + sum(36 if i == 0 else 28 for i in range(len(lines))) + (40 if ids else 0)
    cv.d.rectangle((x, y, x + w, y + h), fill=rgb("bg"), outline=rgb("label"), width=2)
    yy = y + pad
    for i, ln in enumerate(lines):
        txt, col, size = ln[0], ln[1], ln[2]
        lx = x + pad
        if i == 0 and mark:  # marque de raid devant le nom
            cv.dot(lx + 10, yy + 14, 10, "gold")
            lx += 30
        cv.text((lx, yy + (26 if i == 0 else 20)), txt, size, col, weight="Medium" if i == 0 else "Regular")
        if len(ln) > 3:
            cv.text((x + w - pad, yy + 20), ln[3], size, ln[4], anchor="rs")
        yy += 36 if i == 0 else 28
    if ids:
        cv.hline(x + pad, x + w - pad, yy + 10, "line2")
        cv.text((x + pad, yy + 34), ids, 16, "text3")
    return h


def mockup_ui_tooltips():
    """HydreUI : infobulles et menus (choix du joueur, 10/12/2026) : infobulles du jeu et des addons habillées comme
    HydreUI, unités enrichies (couleur de classe, guilde, niveau · race · classe, cible, marque de raid), sans barre
    de vie, identifiants en bas, place fixe réglable au mode édition ; menus du jeu habillés pareil. Idées reprises de
    CœurUI (module Infobulles et menus), simplifiées."""
    W2, H2 = 1900, 1560
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · infobulles et menus · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Toutes les infobulles (du jeu et des addons) prennent le fond et le liseré d'HydreUI, angles nets ; "
            "le contenu reste celui du jeu, ses couleurs aussi (qualité, attitude).", 17, "text2")

    # 1. unités
    cv.text((60, 196), "1  Unités (taille réelle x 1,4)", 26, "text", weight="Light")
    _ui_tip(cv, 60, 240, 440, [("Aube Lumière", "PALADIN", 24), ("<Les Veilleurs du Gué>", "text2", 19),
                                ("Niveau 60 · Humain · Paladin", "text", 19),
                                ("cible : Cendre Vive", "text2", 19)], mark=True)
    cv.text((60, 460), "joueur : nom en couleur de classe adoucie, guilde, niveau · race · classe,", 15, "text3")
    cv.text((60, 482), "sa cible (en couleur de classe ou d'attitude), marque de raid devant le nom", 15, "text3")
    _ui_tip(cv, 620, 240, 400, [("Gardien de pierre", "loss", 24), ("Niveau 58 · Élite · Élémentaire", "text", 19),
                                 ("cible : toi", "white", 19)])
    cv.text((620, 430), "monstre : nom en couleur d'attitude (hostile, neutre,", 15, "text3")
    cv.text((620, 452), "amical) ; « toi » en blanc quand il te vise", 15, "text3")
    cv.text((620, 474), "aucune barre de vie sous l'infobulle", 15, "text3")

    # 2. objets et sorts, identifiants
    cv.text((60, 560), "2  Objets et sorts : n° en bas (réglage)", 26, "text", weight="Light")
    _ui_tip(cv, 60, 600, 440, [("Lame de la Lumière", "Q4", 24), ("Lié quand ramassé", "text", 19),
                                ("Une main", "text", 19, "Épée", "text"), ("78 - 145 Dégâts", "text", 19, "Vitesse 2,70", "text"),
                                ("+12 Force", "text", 19), ("Niveau requis 60", "text", 19)], ids="n° objet 19019")
    _ui_tip(cv, 620, 600, 400, [("Éclair lumineux", "text", 24), ("Rang 6", "text2", 19),
                                 ("Coût : 140 mana", "text", 19, "40 m", "text"), ("Incantation 1,5 s", "text", 19),
                                 ("Rend de 343 à 383 points de vie", "gold", 19)], ids="n° sort 19943")

    # 3. menus
    cv.text((1140, 196), "3  Menus du jeu (clic droit)", 26, "text", weight="Light")
    mx, my, mw = 1140, 240, 300
    items = (("Aube Lumière", "PALADIN", None), ("-", None, None), ("Murmurer", "text", None),
             ("Inspecter", "text", "over"), ("Inviter", "text", None), ("Suivre", "text", None),
             ("-", None, None), ("Marque de raid  >", "text", None), ("Annuler", "text2", None))
    hh = 20 + sum(14 if it[0] == "-" else 34 for it in items) + 10
    cv.d.rectangle((mx, my, mx + mw, my + hh), fill=rgb("bg"), outline=rgb("label"), width=2)
    yy = my + 16
    for txt, col, st in items:
        if txt == "-":
            cv.hline(mx + 16, mx + mw - 16, yy + 6, "line2")
            yy += 14
            continue
        if st == "over":
            cv.d.rectangle((mx + 4, yy, mx + mw - 4, yy + 32), fill=rgb("tile"))
        cv.text((mx + 20, yy + 23), txt, 19, "white" if st == "over" else col,
                weight="Medium" if col == "PALADIN" else "Regular")
        yy += 34
    cv.text((mx, my + hh + 28), "même fond, ligne survolée plus claire,", 15, "text3")
    cv.text((mx, my + hh + 50), "cases, coches et flèches en gris et blanc", 15, "text3")
    # coche
    cx0 = 1500
    cv.d.rectangle((cx0, 260, cx0 + 260, 360), fill=rgb("bg"), outline=rgb("label"), width=2)
    cv.d.rectangle((cx0 + 18, 282, cx0 + 36, 300), outline=rgb("text2"), width=2)
    cv.d.rectangle((cx0 + 22, 286, cx0 + 32, 296), fill=rgb("white"))
    cv.text((cx0 + 50, 298), "Coché", 19, "text")
    cv.d.rectangle((cx0 + 18, 318, cx0 + 36, 336), outline=rgb("text2"), width=2)
    cv.text((cx0 + 50, 334), "Pas coché", 19, "text")

    # 4. place
    py = 940
    cv.hline(60, W2 - 60, py - 40, "line")
    cv.text((60, py), "4  Place", 26, "text", weight="Light")
    sx, sy, sw, sh = 60, py + 40, 720, 400
    cv.d.rectangle((sx, sy, sx + sw, sy + sh), fill=rgb("#2a2f2a"), outline=rgb("line2"), width=2)
    cv.text((sx + sw / 2, sy + sh / 2), "écran de jeu", 18, "text3", anchor="ms")
    cv.d.rectangle((sx + sw - 200, sy + sh - 150, sx + sw - 24, sy + sh - 70), fill=rgb("bg"), outline=rgb("accent"), width=2)
    cv.text((sx + sw - 112, sy + sh - 104), "infobulle", 16, "accent", anchor="ms")
    cv.text((sx + sw - 112, sy + sh - 82), "(bas à droite)", 14, "text2", anchor="ms")
    cv.text((sx, sy + sh + 30), "Survol du monde ou d'un cadre : à une place fixe, en bas à droite par défaut, "
            "déplaçable au mode édition.", 15, "text3")
    cv.text((sx, sy + sh + 52), "Survol d'un bouton (sort, objet) : à côté du bouton, comme le jeu la met.", 15, "text3")

    # réglages
    r = _Rows(cv, 900, W2 - 80, py + 10)
    r.section("Infobulles", first=True)
    r.row("Unités enrichies", "guilde, niveau · race · classe, cible", _ui_switch, True)
    r.row("Identifiants", "n° du sort, de l'effet ou de l'objet en bas", _ui_switch, False)
    r.row("Taille du texte", None, _ui_slider, 0.5, "100 %")
    r.section("Menus")
    r.row("Habiller les menus du jeu", None, _ui_switch, True)
    cv.text((60, H2 - 30), "Mode édition : « Infobulle » se place (case pâle hors survol). Couper l'élément : /reload, "
            "les infobulles et menus du jeu reviennent tels quels.", 16, "text3")
    return cv.img


def _np(cv, x, y, k, name, level, frac, col, pct=True, edge=None, quest=None, mark=False, cast=None, auras=(),
        name_col="text", w=150, h=10, rank=None, cast_gap=3):
    """Plaque d'ennemi d'HydreUI (proposée) à l'échelle k : nom au-dessus (niveau en gris devant), barre fine dans une
    case sombre au liseré gris fin (couleur de la menace), pourcentage dedans, avancement de quête à gauche, marque de
    raid à droite, incantation dessous, tes affaiblissements au-dessus du nom."""
    W, H = w * k, h * k
    x0 = x - W / 2
    cv.d.rectangle((x0 - 1, y - 1, x0 + W + 1, y + H + 1), fill=rgb("#141517"), outline=rgb(edge or "line2"),
                   width=max(2, int(k)) if edge else 2)
    cv.d.rectangle((x0 + 1, y + 1, x0 + 1 + (W - 2) * frac, y + H - 1), fill=rgb(col))
    ns = int(11 * k)
    lw = cv.width(level, int(9 * k)) + 6 * k if level else 0
    rw = 14 * k if rank else 0
    tw = cv.width(name, ns) + lw + rw
    tx = x - tw / 2
    if rank:  # rang du monstre, comme sur le portrait de la cible (docs/maquette-ui-cible-rang.png)
        _rank_icon(cv, rank, tx + 5 * k, y - 9 * k, 5.5 * k)
        tx += rw
    if level:
        cv.text((tx, y - 5 * k), level, int(9 * k), "text2")
    cv.text((tx + lw, y - 5 * k), name, ns, name_col)
    if pct:
        cv.text((x0 + W + 5 * k, y + H - 0.5 * k), "%d %%" % round(frac * 100), int(8 * k), "text2")
    if quest:
        cv.text((x0 - 5 * k, y + H - 1 * k), quest, int(9 * k), "daily", anchor="rs")
    if mark:
        cv.dot(x0 + W + 34 * k, y + H / 2, 6 * k, "#f2b27e")  # marque de raid du jeu (ici le rond), après le %
    if auras:
        s = 16 * k
        n = len(auras)
        ax = x - (n * s + (n - 1) * 3 * k) / 2
        ay = y - 22 * k - s - 9 * k
        for i, (kind, dur) in enumerate(auras):
            xx = ax + i * (s + 3 * k)
            cv.d.rectangle((xx, ay, xx + s, ay + s), fill=rgb("tile"), outline=rgb(AURA_TYPES[kind]), width=2)
            cv.text((xx + s / 2, ay + s + 7 * k), dur, int(7.5 * k), "text2", anchor="ms")
    if cast:
        spell, t, f, ccol, lock = cast
        cy = y + H + cast_gap * k
        ch = 6 * k
        cv.d.rectangle((x0 - 1, cy - 1, x0 + W + 1, cy + ch + 1), fill=rgb("#141517"), outline=rgb("line2"), width=2)
        cv.d.rectangle((x0 + 1, cy + 1, x0 + 1 + (W - 2) * f, cy + ch - 1), fill=rgb(ccol))
        cv.text((x0, cy + ch + 10 * k), spell, int(8 * k), "text2")
        if lock:
            cv.text((x0 + cv.width(spell, int(8 * k)) + 6 * k, cy + ch + 10 * k), "non interruptible", int(7 * k), "text3")
        cv.text((x0 + W, cy + ch + 10 * k), t, int(8 * k), "text2", anchor="rs")


def _np_friend(cv, x, y, k, name, col, frac=None, w=110):
    """Plaque amie d'HydreUI (proposée) : le nom seul ; barre très fine dessous quand l'allié est blessé."""
    cv.text((x, y), name, int(11 * k), col, anchor="ms")
    if frac is not None:
        W = w * k
        cv.d.rectangle((x - W / 2, y + 6 * k, x + W / 2, y + 10 * k), fill=rgb("#141517"))
        cv.d.rectangle((x - W / 2, y + 6 * k, x - W / 2 + W * frac, y + 10 * k), fill=rgb(col))


def mockup_ui_nameplates():
    """HydreUI : plaques de nom (choix du joueur, 10/12/2026) : ennemis d'abord (vie, nom, niveau, pourcentage, cible
    plus grande, marque de raid, menace sur le liseré, incantation, tes affaiblissements, monstres de quête), puis amis
    (nom seul, barre si blessé). Idées reprises de CœurUI (module Plaques de nom), simplifiées."""
    W2, H2 = 1900, 2220
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · plaques de nom · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Les plaques du jeu restent en place (le jeu les crée, les place et les rend cliquables) : HydreUI "
            "dessine la sienne dessus et rend celle du jeu invisible.", 17, "text2")

    k = 1.6
    # 1. ennemis
    cv.text((60, 196), "1  Ennemis (taille réelle x 1,6)", 26, "text", weight="Light")
    _np(cv, 330, 330, k, "Gnoll Bâtard", "22", 0.84, "loss")
    cv.text((330, 400), "hostile : rouge adouci ; niveau en gris devant, % à droite", 15, "text3", anchor="ms")
    _np(cv, 950, 330, k, "Sanglier des rochers", "21", 1.0, "gold")
    cv.text((950, 400), "neutre : or ; plein : 100 %", 15, "text3", anchor="ms")
    _np(cv, 1560, 330, k, "Kobold Mineur", "20", 0.55, "text3")
    cv.text((1560, 400), "pris par un autre joueur : gris", 15, "text3", anchor="ms")

    _np(cv, 330, 520, k, "Défias Coupe-jarret", "19", 0.62, "daily", quest="3/8")
    cv.text((330, 590), "monstre de ta quête : couleur de quête, avancement à gauche", 15, "text3", anchor="ms")
    cv.text((330, 612), "(comme le journal ; seulement tes quêtes, aussi en groupe)", 15, "text3", anchor="ms")
    _np(cv, 950, 520, k, "Cendre Vive", "60", 0.71, "MAGE")
    cv.text((950, 590), "joueur adverse : couleur de sa classe", 15, "text3", anchor="ms")
    _np(cv, 1560, 520, k, "Gardien de pierre", "58", 0.9, "loss", mark=True, rank="elite")
    cv.text((1560, 612), "marque de raid (icône du jeu) à droite", 15, "text3", anchor="ms")
    cv.text((1560, 590), "rang (élite, rare, rare élite, boss) devant le niveau ;", 15, "text3", anchor="ms")

    # cible, plus grande, avec incantation et affaiblissements
    cv.hline(60, W2 - 60, 670, "line")
    cv.text((60, 720), "Ta cible : 125 % (réglable), tes affaiblissements au-dessus, incantation dessous", 20, "text")
    kt = k * 1.25
    _np(cv, 560, 900, kt, "Chaman Mâchefer", "24", 0.48, "loss", edge="#f19a9a",
        auras=(("magic", "12"), ("curse", "8"), ("none", "1 m")), cast=("Éclair", "1,2 s", 0.6, "gold", False))
    cv.text((560, 1050), "affaiblissements posés par toi (le jeu les tient à jour, même en combat),", 15, "text3", anchor="ms")
    cv.text((560, 1072), "carrés au liseré de leur type, durée dessous ; nombre au plus réglable", 15, "text3", anchor="ms")
    _np(cv, 1380, 860, k, "Mage Défias", "21", 0.8, "loss", cast=("Bouclier de glace", "0,8 s", 0.3, "label", True))
    _np(cv, 1380, 1000, k, "Brigand Défias", "20", 0.66, "loss", cast=("Interrompu", "", 1.0, "loss", False))
    cv.text((1380, 1072), "incantation : or ; non interruptible : grise ; interrompue : rouge un instant", 15, "text3",
            anchor="ms")

    # menace
    cv.hline(60, W2 - 60, 1130, "line")
    cv.text((60, 1180), "Menace sur le liseré (comme ton portrait) : rien quand personne ne te regarde", 20, "text")
    for i, (edge, word) in enumerate(((None, "calme"), ("#f3d98b", "tu vas la prendre"), ("#f2b27e", "tu l'as, de justesse"),
                                      ("#f19a9a", "il te tape"))):
        xx = 260 + i * 460
        _np(cv, xx, 1270, k, "Loup", "18", 0.7, "loss", edge=edge)
        cv.text((xx, 1335), word, 15, "text3", anchor="ms")
    cv.text((60, 1380), "Tank : les couleurs s'inversent (orange quand tu vas la perdre, rouge quand il tape un autre).",
            15, "text3")

    # 2. amis
    cv.hline(60, W2 - 60, 1420, "line")
    cv.text((60, 1470), "2  Amis (deuxième étape)", 26, "text", weight="Light")
    _np_friend(cv, 300, 1560, k, "Garde de Hurlevent", "gain")
    cv.text((300, 1610), "PNJ : nom seul, vert adouci", 15, "text3", anchor="ms")
    _np_friend(cv, 800, 1560, k, "Aube Lumière", "PALADIN")
    cv.text((800, 1610), "joueur : couleur de sa classe", 15, "text3", anchor="ms")
    _np_friend(cv, 1300, 1560, k, "Raz Moqet", "PRIEST", 0.45)
    cv.text((1300, 1610), "blessé : barre très fine dessous", 15, "text3", anchor="ms")
    cv.text((60, 1660), "Ta propre plaque et les plaques amies en donjon et en raid (interdites aux addons) restent celles "
            "du jeu.", 15, "text3")

    # réglages
    cv.hline(60, W2 - 60, 1700, "line")
    cv.text((60, 1750), "Réglages : deux sous-rubriques, « Ennemis » et « Amis »", 26, "text", weight="Light")
    r = _Rows(cv, 60, 900, 1780)
    r.section("Disposition", first=True)
    r.row("Largeur", None, _ui_slider, 0.45, "150")
    r.row("Hauteur", None, _ui_slider, 0.3, "10")
    r.row("Taille de la cible", None, _ui_slider, 0.4, "125 %")
    r.row("Taille du nom", None, _ui_slider, 0.4, "11")
    r2 = _Rows(cv, 1000, W2 - 60, 1780)
    r2.section("Afficher", first=True)
    r2.row("Niveau et pourcentage", None, _ui_switch, True)
    r2.row("Incantation", None, _ui_switch, True)
    r2.row("Mes affaiblissements", "taille, nombre au plus", _ui_switch, True)
    r2.row("Monstres de quête", "couleur au choix, avancement", _ui_switch, True)
    r2.row("Menace sur le liseré", None, _ui_switch, True)
    cv.text((60, H2 - 30), "Amis : habiller (sinon celles du jeu), barre si blessé, taille du nom. Couper l'élément : "
            "/reload, les plaques du jeu reviennent.", 16, "text3")
    return cv.img


def _np_pips(cv, x, y, k, n, full, w=150):
    """Points de combo sous la plaque de la cible : carrés fins de la largeur de la barre, vides visibles."""
    W = w * k
    gap = 3 * k
    pw = (W - gap * (n - 1)) / n
    x0 = x - W / 2
    for i in range(n):
        xx = x0 + i * (pw + gap)
        cv.d.rectangle((xx, y, xx + pw, y + 4 * k), fill=rgb("#f2a46b" if i < full else "line2"))


def _fade(cv, box, a):
    """Voile : la zone mélangée au fond (plaque estompée à l'opacité a)."""
    box = tuple(int(v) for v in box)
    reg = cv.img.crop(box)
    cv.img.paste(Image.blend(Image.new("RGB", reg.size, rgb("outer")), reg, a), box[:2])


def mockup_ui_nameplates3():
    """HydreUI : plaques de nom, étape 3 (choix du joueur, 11/12/2026) : points de combo sous la cible, autres plaques
    estompées, rôle de menace réglé, placement des plaques (réglages du jeu habillés)."""
    W2, H2 = 1900, 2060
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · plaques de nom · étape 3 · à valider")
    cv.hline(60, W2 - 60, 74)
    k = 1.6

    # 1. points de combo
    cv.text((60, 140), "1  Points de combo sous ta cible ennemie (voleur, druide en félin)", 26, "text", weight="Light")
    kt = k * 1.25
    _np(cv, 520, 300, kt, "Brigand Défias", "20", 0.66, "loss")
    _np_pips(cv, 520, 300 + 10 * kt + 4 * kt, kt, 5, 3)
    cv.text((520, 420), "3 points sur 5 : pleins orange (comme sur tes cadres), vides visibles", 15, "text3", anchor="ms")
    _np(cv, 1340, 280, kt, "Brigand Défias", "20", 0.66, "loss",
        cast=("Coup de bouclier", "0,9 s", 0.5, "gold", False), cast_gap=11)
    _np_pips(cv, 1340, 280 + 10 * kt + 4 * kt, kt, 5, 3)
    cv.text((1340, 420), "l'incantation passe dessous ; seulement sur ta cible", 15, "text3", anchor="ms")

    # 2. estomper
    cv.hline(60, W2 - 60, 470, "line")
    cv.text((60, 530), "2  Les autres plaques estompées quand tu as une cible", 26, "text", weight="Light")
    for i, (name, frac) in enumerate((("Loup des bois", 0.9), ("Loup affamé", 0.4), ("Loup des bois", 1.0))):
        xx = 360 + i * 590
        target = i == 1
        kk = kt if target else k
        _np(cv, xx, 660, kk, name, "18", frac, "loss")
        if not target:
            _fade(cv, (xx - 150 * k, 620, xx + 150 * k, 700), 0.5)
        cv.text((xx, 740), "ta cible : 100 %" if target else "autre : 50 % (réglable)", 15, "text3", anchor="ms")
    cv.text((60, 790), "Sans cible, toutes à 100 %. Les plaques amies restent pleines.", 15, "text3")

    # 3. rôle de menace
    cv.hline(60, W2 - 60, 830, "line")
    cv.text((60, 890), "3  Rôle pour la menace : réglé, ou selon ta spécialisation", 26, "text", weight="Light")
    cv.text((60, 930), "Selon la spécialisation (aujourd'hui) ; Tank : couleurs inversées (rouge quand il tape un autre) ; "
            "Soins ou dégâts : rouge quand il te tape.", 15, "text3")

    # 4. placement
    cv.hline(60, W2 - 60, 970, "line")
    cv.text((60, 1030), "4  Placement des plaques (réglages du jeu, rendus quand l'élément est coupé)", 26, "text",
            weight="Light")
    # empilées
    for i, y in enumerate((1110, 1160, 1210)):
        _np(cv, 480, y, 1.2, "Gnoll", "22", 0.8 - i * 0.2, "loss", pct=False)
    cv.text((480, 1270), "empilées : jamais l'une sur l'autre", 15, "text3", anchor="ms")
    for i, (dx, dy) in enumerate(((-30, 0), (10, 14), (40, 6))):
        _np(cv, 1380 + dx, 1150 + dy, 1.2, "Gnoll", "22", 0.8 - i * 0.2, "loss", pct=False)
    cv.text((1380, 1270), "superposées : chaque plaque sur son monstre", 15, "text3", anchor="ms")

    # réglages
    cv.hline(60, W2 - 60, 1320, "line")
    cv.text((60, 1370), "Réglages : nouvelle sous-rubrique « Général » (avant Ennemis et Amis)", 26, "text",
            weight="Light")
    r = _Rows(cv, 60, 900, 1400)
    r.section("Placement", first=True)
    r.row("Plaques", None, _ui_choice, ["Empilées", "Superposées"], 0)
    r.row("Distance d'affichage", None, _ui_slider, 0.6, "40 m")
    r.row("Toujours montrer les ennemis", "même hors combat", _ui_switch, True)
    r.section("Cible")
    r.row("Estomper les autres", "quand tu as une cible", _ui_switch, True)
    r.row("Opacité des autres", None, _ui_slider, 0.5, "50 %")
    r2 = _Rows(cv, 1000, W2 - 60, 1400)
    r2.section("Menace", first=True)
    r2.row("Rôle", None, _ui_drop, "Selon la spécialisation")
    r2.section("Ennemis » Afficher (ajout)")
    r2.row("Points de combo", "sous ta cible", _ui_switch, True)
    cv.text((60, H2 - 30), "Distance et « toujours montrer » : réglages du jeu, relevés en jeu d'abord (/hui plaques) ; "
            "absents sur Forever : pas montrés.", 16, "text3")
    return cv.img


ICON_TINTS = ["#4a5a6e", "#6e5a4a", "#4f6b52", "#6b4f62", "#5e6470", "#7a6a48", "#4a6a6a", "#665a7a"]


def _bag_slot(cv, x, y, s, q=None, ilvl=None, count=None, new=False, quest=False, starts=False, junk=False,
              dim=False, empty=False, n=0):
    """Case de sac d'HydreUI (proposée) : carré net comme les boutons d'action, liseré gris fin, liseré de la
    qualité à partir de « peu commun », niveau d'objet en bas à gauche, nombre en bas à droite."""
    edge = "line2" if empty else ("gold" if quest else ({"Q2": "Q2", "Q3": "Q3", "Q4": "Q4"}.get(q, "label")))
    cv.d.rectangle((x, y, x + s, y + s), fill=rgb("#111214" if empty else "tile"), outline=rgb(edge), width=2)
    if empty:
        return
    cv.d.rectangle((x + 4, y + 4, x + s - 4, y + s - 4), fill=rgb(ICON_TINTS[n % len(ICON_TINTS)]))
    if junk:
        cv.rrect((x + 2, y + 2, x + s - 2, y + s - 2), 0, "#060607", alpha=110)
    if ilvl:
        cv.text((x + 5, y + s - 5), ilvl, int(s * 0.27), "white", weight="Medium")
    if count:
        cv.text((x + s - 5, y + s - 5), count, int(s * 0.3), "white", weight="Medium", anchor="rs")
    if new:
        cv.dot(x + s - 4, y + 4, 5, "accent")
    if starts:
        cv.dot(x + 6, y + 6, 8, "gold")
        cv.text((x + 6, y + 11), "!", 13, "#101218", weight="Medium", anchor="ms")
    if dim:
        cv.rrect((x, y, x + s + 1, y + s + 1), 0, "#060607", alpha=170)


def _bag_window(cv, x, y, per, s, gap, sections, title="Sacs", search="", special=True, grid=None, dim_all=None):
    """Fenêtre des sacs : barre de titre (icônes vrac / catégories, tiroir, fermer), recherche, sections, sacs à
    part, bas : emplacements de sac, places libres, argent."""
    pad = 16
    w = pad * 2 + per * s + (per - 1) * gap
    # hauteur
    rows_h = 0
    if grid is not None:
        rows_h = ((grid + per - 1) // per) * (s + gap)
    else:
        for name, items in sections:
            rows_h += 30 + ((len(items) + per - 1) // per) * (s + gap) + 8
    sp_h = 2 * (30 + s + gap) if special else 0
    h = 44 + 44 + rows_h + sp_h + 56
    cv.d.rectangle((x, y, x + w, y + h), fill=rgb("bg"), outline=rgb("line2"), width=2)
    cv.label((x + pad, y + 28), title, 15)
    # icônes : catégories / vrac, tiroir, fermer
    ix = x + w - pad
    cv.icon("Close32", int(ix - 18), y + 13, 18, "accent")
    cv.icon("Grid32", int(ix - 52), y + 13, 18, "accent")
    cv.icon("Dash32", int(ix - 86), y + 13, 18, "accent")
    cv.hline(x + 2, x + w - 2, y + 44)
    # recherche
    fy = y + 54
    cv.d.rectangle((x + pad, fy, x + w - pad, fy + 28), fill=rgb("tile"),
                   outline=rgb("accent" if search else "line2"), width=2)
    cv.icon("Search32", x + pad + 8, fy + 6, 16, "text2")
    cv.text((x + pad + 32, fy + 20), search or "Rechercher", 15, "text" if search else "text3")
    yy = y + 98
    k = 0

    def grid_items(items, yy):
        nonlocal k
        for i, it in enumerate(items):
            cx = x + pad + (i % per) * (s + gap)
            cy = yy + (i // per) * (s + gap)
            it = dict(it)
            if dim_all is not None:
                it["dim"] = k not in dim_all
            _bag_slot(cv, cx, cy, s, n=k, **it)
            k += 1
        return yy + ((len(items) + per - 1) // per) * (s + gap)

    if grid is not None:
        items = [it for _, its in sections for it in its]
        items += [{"empty": True}] * (grid - len(items))
        yy = grid_items(items, yy)
    else:
        for name, items in sections:
            cv.label((x + pad, yy + 18), "%s · %d" % (name, len(items)), 13)
            yy = grid_items(items, yy + 28) + 8
    if special:
        for name, free, n in (("Carquois", "4 libres sur 18", 4), ("Sac d'herbes", "12 libres sur 16", 4)):
            cv.hline(x + pad, x + w - pad, yy + 4, "line")
            cv.label((x + pad, yy + 24), name, 13)
            cv.text((x + w - pad, yy + 24), free, 13, "text3", anchor="rs")
            yy = grid_items([{"q": "Q1", "count": "200"}] * 2 + [{"empty": True}] * (n - 2), yy + 30)
    # bas
    cv.hline(x + 2, x + w - 2, y + h - 48)
    by = y + h - 38
    for i in range(5):
        cv.d.rectangle((x + pad + i * 32, by, x + pad + i * 32 + 28, by + 28), fill=rgb("tile"),
                       outline=rgb("label"), width=2)
        cv.d.rectangle((x + pad + i * 32 + 4, by + 4, x + pad + i * 32 + 24, by + 24), fill=rgb("#5a4a3e"))
    cv.text((x + pad + 5 * 32 + 12, by + 20), "38 libres", 15, "text2")
    cv.coins = True
    money_text(cv, x + w - pad, by + 20, [("124", "gold"), ("37", "silver"), ("12", "copper")], size=16)
    return w, h


def mockup_ui_bags():
    """HydreUI : sacs (choix du joueur, 11/12/2026) : une fenêtre pour tous les sacs, par catégories ou en vrac,
    qualité et niveau d'objet, nouveaux objets et quêtes, recherche, sacs spéciaux à part ; la banque à l'étape 2.
    Idées reprises de CœurUI (module Sacs et banque), simplifiées ; vente et tri restent à Hydre."""
    W2, H2 = 1900, 1680
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · sacs · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Une fenêtre pour tous tes sacs, à la place de ceux du jeu (touche B, clic sur un sac). Les cases "
            "sont les boutons d'objet du jeu : clics, glisser, infobulle, utilisation restent les siens.", 17, "text2")

    eq = [{"q": "Q2", "ilvl": "24"}, {"q": "Q3", "ilvl": "27", "new": True}, {"q": "Q2", "ilvl": "22"},
          {"q": "Q4", "ilvl": "30"}, {"q": "Q1", "ilvl": "18"}]
    cons = [{"q": "Q1", "count": "20"}, {"q": "Q1", "count": "5"}, {"q": "Q1", "count": "12", "new": True},
            {"q": "Q1"}, {"q": "Q1", "count": "3"}, {"q": "Q1", "count": "8"}]
    craft = [{"q": "Q1", "count": "40"}, {"q": "Q1", "count": "18"}, {"q": "Q2", "count": "4"},
             {"q": "Q1", "count": "11"}, {"q": "Q1", "count": "60"}, {"q": "Q1", "count": "7"},
             {"q": "Q1", "count": "2"}, {"q": "Q1", "count": "15"}]
    quest = [{"quest": True, "count": "6"}, {"quest": True, "starts": True}, {"quest": True}]
    misc = [{"q": "Q1"}, {"q": "Q1", "count": "2"}]
    junk = [{"q": "Q0", "junk": True}, {"q": "Q0", "junk": True, "count": "4"}, {"q": "Q0", "junk": True}]
    sections = [("Équipement", eq), ("Consommables", cons), ("Artisanat", craft), ("Quêtes", quest),
                ("Divers", misc), ("Camelote", junk), ("Places libres", [{"empty": True}] * 3)]

    cv.text((60, 196), "1  Par catégories (réglage ; bouton dans la barre de titre)", 26, "text", weight="Light")
    s, g = 38, 4
    w, h = _bag_window(cv, 60, 230, 10, s, g, sections)
    cv.text((60, 230 + h + 28), "Sections avec leur nombre, seules celles qui ont des objets ; sacs de composants et "
            "carquois à part, en bas.", 15, "text3")

    cv.text((W2 // 2 + 40, 196), "2  En vrac, et recherche", 26, "text", weight="Light")
    w2, h2 = _bag_window(cv, W2 // 2 + 40, 230, 10, s, g, sections[:-1], grid=40, special=False, search="potion",
                         dim_all={5, 6, 7})
    cv.text((W2 // 2 + 40, 230 + h2 + 28), "Une grille dans l'ordre des sacs. Recherche : le reste s'assombrit.", 15,
            "text3")

    # détail des cases
    dy = 230 + h2 + 90
    cv.text((W2 // 2 + 40, dy), "Les cases (x 2)", 20, "text")
    S = 76
    cases = [({"q": "Q3", "ilvl": "27"}, "qualité, niveau d'objet"), ({"q": "Q1", "count": "20"}, "nombre"),
             ({"q": "Q1", "new": True}, "nouvel objet (survol : parti)"),
             ({"quest": True, "starts": True}, "objet de quête ; « ! » : commence une quête"),
             ({"q": "Q0", "junk": True}, "camelote : éteinte")]
    for i, (it, word) in enumerate(cases):
        yy = dy + 30 + i * (S + 22)
        _bag_slot(cv, W2 // 2 + 40, yy, S, n=i + 2, **it)
        cv.text((W2 // 2 + 40 + S + 20, yy + S // 2 + 6), word, 15, "text2")

    # réglages
    ry = max(230 + h + 80, dy + 30 + 5 * (S + 22) + 30)
    cv.hline(60, W2 - 60, ry, "line")
    cv.text((60, ry + 50), "Réglages : élément « Sacs », sous-rubrique « Sacs » (« Banque » à l'étape 2)", 26, "text",
            weight="Light")
    r = _Rows(cv, 60, 900, ry + 80)
    r.section("Rangement", first=True)
    r.row("Par catégories", "sinon en vrac, dans l'ordre des sacs", _ui_switch, True)
    r.row("Sacs spéciaux à part", "composants, carquois", _ui_switch, True)
    r.section("Disposition")
    r.row("Cases par rangée", None, _ui_slider, 0.3, "10")
    r.row("Taille des cases", None, _ui_slider, 0.45, "38")
    r2 = _Rows(cv, 1000, W2 - 60, ry + 80)
    r2.section("Afficher", first=True)
    r2.row("Niveau d'objet", None, _ui_switch, True)
    r2.row("Liseré de qualité", None, _ui_switch, True)
    r2.row("Nouveaux objets", "pastille jusqu'au survol", _ui_switch, True)
    r2.row("Objets de quête", "liseré, « ! »", _ui_switch, True)
    cv.text((60, H2 - 30), "Place : mode édition (« Sacs »), en bas à droite par défaut. Vente de la camelote et tri : "
            "restent à Hydre (Marchand, Rangement). Couper l'élément : /reload.", 16, "text3")
    return cv.img


CHAT_COL = {"say": "#e6e6e6", "guild": "#7fe08a", "party": "#aab4ff", "whisper": "#f09cf0", "sys": "#f3e27a",
            "trade": "#f2c4b8", "raid": "#ffa56b", "link": "#9cc8f5", "time": "#7a7c83",
            "MAGE": "#3fc7eb", "PALADIN": "#f48cba", "ROGUE": "#fff468", "PRIEST": "#ffffff", "HUNTER": "#aad372",
            "WARRIOR": "#c69b6d", "DRUID": "#ff7c0a"}


def _chat_line(cv, x, y, parts, size=17, alpha=1.0, time=True):
    """Une ligne de discussion : morceaux (texte, couleur), l'heure grise devant."""
    if time:
        parts = [("[21:05] ", "time")] + parts
    for s, col in parts:
        c = rgb(CHAT_COL.get(col, col))
        if alpha < 1:
            b = rgb("bg")
            c = tuple(int(b[i] + (c[i] - b[i]) * alpha) for i in range(3))
        cv.d.text((x, y), s, font=font("Regular", size), fill=c, anchor="ls")
        x += cv.width(s, size)
    return x


def _chat_icon(cv, kind, cx, cy, color="accent"):
    """Icônes de la discussion : copier (deux feuilles), aller en bas (flèche sur un trait)."""
    c = rgb(color)
    if kind == "copy":
        cv.d.rectangle((cx - 8, cy - 10, cx + 4, cy + 4), outline=c, width=2)
        cv.d.rectangle((cx - 3, cy - 4, cx + 9, cy + 10), fill=rgb("bg"), outline=c, width=2)
    else:
        cv.d.line((cx, cy - 10, cx, cy + 5), fill=c, width=2)
        cv.d.line((cx - 6, cy - 1, cx, cy + 5, cx + 6, cy - 1), fill=c, width=2)
        cv.d.line((cx - 8, cy + 10, cx + 8, cy + 10), fill=c, width=2)


MSGS = [
    [("[1. Général] ", "trade"), ("[Brindille]", "MAGE"), (" : quelqu'un pour les Mortemines ? il manque un soigneur", "trade")],
    [("[G] ", "guild"), ("[Arsène Lupink]", "ROGUE"), (" : j'arrive dans 5 min", "guild")],
    [("[Gr] ", "party"), ("[Prêt Asoigner]", "PRIEST"), (" : je pose les bénédictions avant le pull", "party")],
    [("[Céleste Lame] chuchote : ", "whisper"), ("tu as encore du ", "whisper"), ("[Tissu de soie]", "Q1"),
     (" ?", "whisper")],
    [("[2. Commerce] ", "trade"), ("[Morne Plume]", "WARRIOR"), (" : guide des métiers : ", "trade"),
     ("https://exemple.org/guide", "link")],
    [("Tu reçois le butin : ", "say"), ("[Lame de Vancleef]", "Q3"), (".", "say")],
    [("[Brindille]", "MAGE"), (" dit : on y va ?", "say")],
]


def _chat_window(cv, x, y, w, h, bg_alpha=0.78, tab_new=True, typing=False, faded=False, game=False):
    """Discussion d'HydreUI : onglets en petites capitales au-dessus, fond sombre (opacité réglable) sous les
    messages, icônes copier / en bas à droite des onglets, saisie collée dessous."""
    # fond semi-transparent sur le décor
    box = (x, y, x + w, y + h)
    reg = cv.img.crop(box)
    cv.img.paste(Image.blend(reg, Image.new("RGB", reg.size, rgb("bg")), bg_alpha), box[:2])
    cv.d.rectangle(box, outline=rgb("line2"), width=2)
    # onglets
    tx = x + 4
    for name, active, dot in (("Général", True, False), ("Journal de combat", False, False),
                              ("Murmures", False, tab_new)):
        tw = cv.label((tx + 12, y - 16), name, 13, color="white" if active else "text2")
        if active:
            cv.d.line((tx + 12, y - 8, tx + 12 + tw, y - 8), fill=rgb("accent"), width=2)
        if dot:
            cv.dot(int(tx + 12 + tw + 9), y - 26, 4, "accent")
        tx += tw + 40
    _chat_icon(cv, "copy", x + w - 52, y - 22)
    _chat_icon(cv, "bottom", x + w - 18, y - 22)
    # messages
    ly = y + h - 16 - (len(MSGS) - 1) * 26
    for i, parts in enumerate(MSGS):
        a = 0.28 if faded and i < 4 else 1.0
        _chat_line(cv, x + 14, ly + i * 26, parts, alpha=a)
    # saisie
    ey = y + h + 8
    if typing:
        cv.d.rectangle((x, ey, x + w, ey + 34), fill=rgb("tile"), outline=rgb("label"), width=2)
        tx = _chat_line(cv, x + 12, ey + 23, [("Guilde : ", "guild"), ("merci pour les potions !", "text")],
                        time=False)
        cv.d.line((tx + 2, ey + 8, tx + 2, ey + 26), fill=rgb("text"), width=2)
    else:
        reg = cv.img.crop((x, ey, x + w, ey + 34))
        cv.img.paste(Image.blend(reg, Image.new("RGB", reg.size, rgb("bg")), bg_alpha), (x, ey))
        cv.d.rectangle((x, ey, x + w, ey + 34), outline=rgb("line2"), width=2)
    return ey + 34


def mockup_ui_chat():
    """HydreUI : discussion (proposée, 11/12/2026). Idées reprises de CœurUI (module Discussion), simplifiées :
    fenêtres du jeu habillées (fond, onglets, saisie), boutons du jeu retirés, messages plus lisibles."""
    W2, H2 = 1900, 1440
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · discussion · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Les fenêtres de discussion du jeu, habillées : rien n'est remplacé, les messages, les onglets, "
            "les clics sur les noms et les objets restent ceux du jeu.", 17, "text2")

    # 1 : la fenêtre sur un décor
    cv.text((60, 196), "1  La fenêtre (étape 1 : fond, onglets, saisie, boutons du jeu retirés)", 26, "text",
            weight="Light")
    scene = (60, 226, W2 - 60, 226 + 330)
    cv.img.paste(_terrain(scene[2] - scene[0], scene[3] - scene[1], seed=7), scene[:2])
    _chat_window(cv, 100, 290, 860, 200)
    notes = [("Onglets", "petites capitales ; l'actif en blanc, souligné ;"),
             ("", "point turquoise : nouveau message"),
             ("Icônes", "copier la discussion, revenir en bas"),
             ("Retirés", "boutons amis, canaux, menu, défilement,"),
             ("", "décor et bords du jeu"),
             ("Saisie", "collée sous la fenêtre, de sa largeur")]
    ny = 300
    for k, v in notes:
        if k:
            cv.label((1020, ny), k, 13)
        cv.text((1140, ny), v, 16, "text")
        ny += 34

    # 2 : messages
    y2 = 620
    cv.text((60, y2), "2  Les messages (étape 2)", 26, "text", weight="Light")
    rows = [
        ("Canaux raccourcis", [("[G] ", "guild"), ("[Gr] ", "party"), ("[R] ", "raid"),
                               ("[1. Général] ", "trade"), ("sans le nom de la zone", "text3")], False),
        ("Heure", [("[21:05] ", "time"), ("en gris devant chaque message (ou [21:05:30], ou rien)", "text3")], False),
        ("Noms", [("[Brindille] ", "MAGE"), ("[Arsène Lupink] ", "ROGUE"), ("en couleur de classe", "text3")], False),
        ("Liens web", [("https://exemple.org/guide", "link"),
                       ("   clic : petite fenêtre, l'adresse prête à copier", "text3")], False),
    ]
    ry = y2 + 50
    for k, parts, _ in rows:
        cv.label((60, ry), k, 13)
        _chat_line(cv, 300, ry, parts, time=False)
        ry += 40

    # effacement et saisie
    cv.text((60, ry + 40), "Vieux messages : s'effacent (réglable), reviennent au survol", 20, "text")
    sy = ry + 70
    scene2 = (60, sy, 60 + 840, sy + 290)
    cv.img.paste(_terrain(scene2[2] - scene2[0], scene2[3] - scene2[1], seed=11), scene2[:2])
    _chat_window(cv, 80, sy + 40, 800, 200, faded=True, tab_new=False, typing=True)
    cv.text((60, sy + 320), "Effacés au bout de 2 min ici ; saisie active : case pleine, liseré plus clair.", 15,
            "text3")

    # réglages
    r = _Rows(cv, 1000, W2 - 60, y2 + 30)
    r.section("Fenêtre", first=True)
    r.row("Opacité du fond", None, _ui_slider, 0.75, "75 %")
    r.row("Taille du texte", None, _ui_slider, 0.35, "13")
    r.row("Largeur, hauteur", "aussi en mode édition, avec la place", _ui_slider, 0.5, "430")
    r.section("Messages")
    r.row("Canaux raccourcis", None, _ui_switch, True)
    r.row("Heure", None, _ui_choice, ["Non", "[21:05]", "[21:05:30]"], "[21:05]")
    r.row("Noms en couleur de classe", None, _ui_switch, True)
    r.row("Liens web cliquables", None, _ui_switch, True)
    r.row("Effacer les vieux messages", "au bout de 2 min (curseur)", _ui_switch, True)
    r.section("Onglets")
    r.row("Point des nouveaux messages", None, _ui_switch, True)
    cv.text((60, H2 - 30), "Place : mode édition (« Discussion »), en bas à gauche par défaut. Couleurs des canaux : "
            "celles du jeu. Couper l'élément : /reload.", 16, "text3")
    return cv.img


def _chat_box(cv, x, y, w, lines, bg_alpha=0.8, line_h=28):
    """Fond de la discussion d'HydreUI sur le décor, lignes données : (morceaux, alpha, extra) ; extra :
    "mark" (liseré or à gauche), ("sep", texte) (trait de reprise), None."""
    h = 24 + len(lines) * line_h
    box = (x, y, x + w, y + h)
    reg = cv.img.crop(box)
    cv.img.paste(Image.blend(reg, Image.new("RGB", reg.size, rgb("bg")), bg_alpha), box[:2])
    cv.d.rectangle(box, outline=rgb("line2"), width=2)
    ly = y + 6 + line_h - 6
    for parts, alpha, extra in lines:
        if isinstance(extra, tuple) and extra[0] == "sep":
            tw = cv.width(extra[1], 13) + 30
            mid = x + w // 2
            cv.hline(x + 16, mid - tw // 2, ly - 6, "label")
            cv.hline(mid + tw // 2, x + w - 16, ly - 6, "label")
            cv.text((mid, ly - 1), extra[1], 14, "text3", anchor="ms")
        else:
            if extra == "mark":
                cv.d.rectangle((x + 4, ly - 20, x + 7, ly + 4), fill=rgb("gold"))
                reg = cv.img.crop((x + 8, ly - 20, x + w - 4, ly + 5))
                cv.img.paste(Image.blend(reg, Image.new("RGB", reg.size, rgb("#3a3524")), 0.55), (x + 8, ly - 20))
            _chat_line(cv, x + 16, ly, parts, alpha=alpha)
        ly += line_h
    return h


def _bubble(cv, x, y, lines, color="text", size=17):
    """Bulle de discussion d'HydreUI (proposée) : style des infobulles (fond sombre, liseré gris fin, angles nets),
    pointe au même style, texte à la couleur du canal."""
    w = max(cv.width(s, size) for s in lines) + 36
    h = 22 + len(lines) * 26
    cv.d.rectangle((x, y, x + w, y + h), fill=rgb("bg"), outline=rgb("label"), width=2)
    px = x + 34
    cv.d.polygon([(px, y + h - 1), (px + 18, y + h - 1), (px + 4, y + h + 14)], fill=rgb("bg"))
    cv.d.line((px, y + h, px + 4, y + h + 14, px + 18, y + h), fill=rgb("label"), width=2)
    for i, s in enumerate(lines):
        cv.text((x + 18, y + 34 + i * 26), s, size, CHAT_COL.get(color, color))
    return w, h


def _figure(cv, cx, by, color="#4a4c52"):
    """Silhouette simple d'un personnage (place de la bulle)."""
    cv.d.ellipse((cx - 26, by - 6, cx + 26, by + 6), fill=rgb("#14151a"))
    cv.d.rounded_rectangle((cx - 14, by - 62, cx + 14, by), radius=12, fill=rgb(color))
    cv.d.ellipse((cx - 12, by - 90, cx + 12, by - 66), fill=rgb(color))


def mockup_ui_chat_more():
    """HydreUI : discussion, suite (proposée le 11/12/2026, choix du joueur : les quatre idées) : bulles de
    discussion, historique gardé, mots surveillés, spam masqué. Une étape par idée (3 à 6)."""
    W2, H2 = 1900, 1420
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · discussion, suite · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Quatre ajouts à la discussion, une étape chacun. Les messages restent ceux du jeu : rien n'est "
            "envoyé, rien d'autre n'est remplacé.", 17, "text2")
    L0, L1, R0, R1 = 60, 900, 1000, W2 - 60

    # 3 : bulles
    y = 190
    cv.text((L0, y), "3  Bulles de discussion", 26, "text", weight="Light")
    scene = (L0, y + 26, L1, y + 26 + 300)
    cv.img.paste(_terrain(scene[2] - scene[0], scene[3] - scene[1], seed=13), scene[:2])
    _figure(cv, 250, y + 300, "#5a5d66")
    _figure(cv, 640, y + 300, "#5a5d66")
    _bubble(cv, 200, y + 66, ["on y va ?"], "say")
    _bubble(cv, 560, y + 50, ["je pose les bénédictions", "avant le pull"], "party")
    r = _Rows(cv, L0, L1, y + 350)
    r.row("Taille du texte", None, _ui_slider, 0.4, "14")
    r.row("Opacité du fond", None, _ui_slider, 0.85, "90 %")
    r.row("Couleur du canal", "dire, crier, groupe : texte à leur couleur", _ui_switch, True)
    cv.text((L0, r.y + 30), "En donjon et en raid, le jeu verrouille ses bulles : elles restent les siennes.", 15,
            "text3")

    # 4 : historique gardé
    cv.text((R0, y), "4  Historique gardé", 26, "text", weight="Light")
    scene = (R0, y + 26, R1, y + 26 + 300)
    cv.img.paste(_terrain(scene[2] - scene[0], scene[3] - scene[1], seed=17), scene[:2])
    hist = [
        ([("[G] ", "guild"), ("[Arsène Lupink]", "ROGUE"), (" : j'arrive dans 5 min", "guild")], 0.45, None),
        ([("[Gr] ", "party"), ("[Prêt Asoigner]", "PRIEST"), (" : on fait les Mortemines ?", "party")], 0.45, None),
        ([("[Céleste Lame] chuchote : ", "whisper"), ("merci !", "whisper")], 0.45, None),
        ([], 1.0, ("sep", "repris · /reload à 21:04")),
        ([("[G] ", "guild"), ("[Arsène Lupink]", "ROGUE"), (" : te revoilà", "guild")], 1.0, None),
        ([("[Brindille]", "MAGE"), (" dit : on y va ?", "say")], 1.0, None),
    ]
    _chat_box(cv, R0 + 30, y + 60, R1 - R0 - 60, hist)
    r = _Rows(cv, R0, R1, y + 350)
    r.row("Garder l'historique", "après un /reload ou une reconnexion", _ui_switch, True)
    r.row("Messages gardés", "par fenêtre", _ui_slider, 0.4, "200")
    r.row("Murmures compris", None, _ui_switch, True)
    cv.text((R0, r.y + 30), "Repris en gris, sous un trait daté ; gardés par perso.", 15, "text3")

    # 5 : mots surveillés
    y = 840
    cv.text((L0, y), "5  Mots surveillés", 26, "text", weight="Light")
    scene = (L0, y + 26, L1, y + 26 + 230)
    cv.img.paste(_terrain(scene[2] - scene[0], scene[3] - scene[1], seed=19), scene[:2])
    words = [
        ([("[2. Commerce] ", "trade"), ("[Morne Plume]", "WARRIOR"), (" : vends sac de soie 14 cases", "trade")],
         1.0, None),
        ([("[1. Général] ", "trade"), ("[Brindille]", "MAGE"), (" : LFG ", "trade"), ("Mortemines", "gold"),
          (", il manque un soigneur", "trade")], 1.0, "mark"),
        ([("[G] ", "guild"), ("[Prêt Asoigner]", "PRIEST"), (" : ", "guild"), ("Lupink", "gold"),
          (" tu viens ?", "guild")], 1.0, "mark"),
        ([("[Brindille]", "MAGE"), (" dit : on y va ?", "say")], 1.0, None),
    ]
    _chat_box(cv, L0 + 30, y + 60, L1 - L0 - 60, words)
    r = _Rows(cv, L0, L1, y + 280)

    def _input(cv, x_right, cy, s, w=380):
        cv.d.rectangle((x_right - w, cy - 20, x_right, cy + 20), fill=rgb("tile"), outline=rgb("line2"), width=2)
        cv.text((x_right - w + 14, cy + 6), s, 17, "text")

    r.row("Mots", "séparés par des virgules", _input, "Mortemines, LFG tank, Lupink")
    r.row("Ton nom", "le prénom du perso en jeu", _ui_switch, True)
    r.row("Son", None, _ui_drop, "Clochette", 240)
    cv.text((L0, r.y + 30), "Ligne surlignée d'or, le mot en or ; tes propres messages jamais.", 15, "text3")

    # 6 : spam masqué
    cv.text((R0, y), "6  Spam masqué", 26, "text", weight="Light")
    scene = (R0, y + 26, R1, y + 26 + 230)
    cv.img.paste(_terrain(scene[2] - scene[0], scene[3] - scene[1], seed=23), scene[:2])
    spam = [
        ([("[2. Commerce] ", "trade"), ("[Gros Sous]", "HUNTER"), (" : WTS ", "trade"), ("[Tissu de soie]", "Q1"),
          (" pas cher, MP !", "trade")], 1.0, None),
        ([("[1. Général] ", "trade"), ("[Brindille]", "MAGE"), (" : quelqu'un pour les Mortemines ?", "trade")],
         1.0, None),
        ([("[2. Commerce] ", "trade"), ("[Gros Sous]", "HUNTER"), (" : WTS ", "trade"), ("[Tissu de soie]", "Q1"),
          (" pas cher, MP !", "trade")], 0.18, None),
        ([("[G] ", "guild"), ("[Arsène Lupink]", "ROGUE"), (" : j'arrive", "guild")], 1.0, None),
    ]
    _chat_box(cv, R0 + 30, y + 60, R1 - R0 - 60, spam)
    cv.text((R1 - 40, y + 60 + 24 + 2 * 28 + 2), "masqué", 14, "loss", anchor="rs")
    r = _Rows(cv, R0, R1, y + 280)
    r.row("Masquer les répétitions", "même joueur, même message", _ui_switch, True)
    r.row("Pendant", None, _ui_slider, 0.25, "60 s")
    r.row("Canaux publics seulement", "Général, Commerce, Recherche de groupe", _ui_switch, True)
    cv.text((R0, r.y + 30), "Un message masqué n'apparaît pas du tout (montré ici en fantôme).", 15, "text3")

    cv.text((60, H2 - 30), "Réglages : élément « Discussion », dans de nouvelles sections. Une étape à la fois, testée en "
            "jeu avant la suivante.", 16, "text3")
    return cv.img


def _chevron(cv, x, cy, open_, color="text2"):
    c = rgb(color)
    if open_:
        cv.d.line((x, cy - 3, x + 6, cy + 3, x + 12, cy - 3), fill=c, width=2)
    else:
        cv.d.line((x + 3, cy - 6, x + 9, cy, x + 3, cy + 6), fill=c, width=2)


def _q_badge(cv, cx, cy, kind, ring=False):
    """Pastille d'une quête : « ! » en cours (gris), « ? » à rendre (or) ; anneau blanc : suivie sur la carte."""
    col = "gold" if kind == "?" else "label"
    if ring:
        cv.shape((cx - 15, cy - 15, cx + 16, cy + 16),
                 lambda d, w, h: (d.ellipse((0, 0, w - 1, h - 1), fill=255), d.ellipse((5, 5, w - 6, h - 6), fill=0)),
                 "white")
    cv.dot(cx, cy, 11, col)
    cv.text((cx, cy + 6), kind, 16, "#101218", weight="Medium", anchor="ms")


def _q_item(cv, x, y, s=40, count=None):
    cv.d.rectangle((x, y, x + s, y + s), fill=rgb("tile"), outline=rgb("label"), width=2)
    cv.d.rectangle((x + 4, y + 4, x + s - 4, y + s - 4), fill=rgb("#6a5a8a"))
    if count:
        cv.text((x + s - 4, y + s - 4), count, 13, "white", weight="Medium", anchor="rs")


PROG = {0: "loss", 1: "#f2b27e", 2: "gold", 3: "gain"}


def _q_obj(cv, x, y, have, need, text, done=False):
    if done:
        cv.icon("Check32", x, y - 15, 18, "gain")
        cv.text((x + 26, y), text, 17, "gain")
        return
    r = have / need if need else 0
    col = "loss" if r == 0 else ("#f2b27e" if r < 0.5 else ("gold" if r < 1 else "gain"))
    s = "%d/%d " % (have, need)
    cv.text((x + 26, y), s, 17, col, weight="Medium")
    cv.text((x + 26 + cv.width(s, 17, "Medium"), y), text, 17, "text")


def _q_tracker(cv, x, y, w, menu=False):
    """Notre liste des quêtes suivies (proposée) : en-tête, zones, quêtes, objectifs, objets ; le reste du suivi du
    jeu dessous."""
    pad = 18
    h = 730
    cv.d.rectangle((x, y, x + w, y + h), fill=rgb("bg"), outline=rgb("line2"), width=2)
    # en-tête
    cv.label((x + pad, y + 32), "Quêtes · 12 / 25", 14)
    cv.d.line((x + w - pad - 16, y + 26, x + w - pad, y + 26), fill=rgb("accent"), width=2)
    cv.hline(x + 2, x + w - 2, y + 48, "line2")
    yy = y + 84
    # zone actuelle
    _chevron(cv, x + pad, yy - 6, True, "text")
    cv.text((x + pad + 22, yy), "Marche de l'Ouest", 19, "white")
    cv.label((x + pad + 22 + cv.width("Marche de l'Ouest", 19) + 12, yy - 1), "ici", 12, color="accent")
    cv.text((x + w - pad, yy), "4", 16, "text3", anchor="rs")
    cv.hline(x + pad, x + w - pad - 60, yy + 12, "line")
    yy += 46
    # quête à rendre
    _q_badge(cv, x + pad + 10, yy - 6, "?")
    cv.text((x + pad + 34, yy), "[12] Les Défias", 18, "gold")
    cv.text((x + w - pad, yy), "à rendre", 15, "gain", anchor="rs")
    yy += 30
    _q_obj(cv, x + pad + 34, yy, 0, 0, "Retourne voir Gryan Rudepique", done=True)
    yy += 46
    # quête suivie sur la carte, avec objet
    _q_badge(cv, x + pad + 10, yy - 6, "!", ring=True)
    cv.text((x + pad + 34, yy), "[13] La Garde du Sud", 18, "#f2b27e")
    cv.text((x + w - pad - 52, yy), "120 m", 15, "text3", anchor="rs")
    _q_item(cv, x + w - pad - 40, yy - 22, 40, "3")
    yy += 30
    _q_obj(cv, x + pad + 34, yy, 3, 8, "Gnoll Rivepatte")
    yy += 28
    _q_obj(cv, x + pad + 34, yy, 0, 5, "Collier de gnoll")
    yy += 46
    _q_badge(cv, x + pad + 10, yy - 6, "!")
    cv.text((x + pad + 34, yy), "[11] Viande de murloc", 18, "gain")
    cv.text((x + w - pad, yy), "340 m", 15, "text3", anchor="rs")
    yy += 30
    _q_obj(cv, x + pad + 34, yy, 6, 8, "Nageoire de murloc")
    yy += 46
    _q_badge(cv, x + pad + 10, yy - 6, "!")
    cv.text((x + pad + 34, yy), "[14] Le Défias tapi", 18, "loss")
    cv.icon("Star32", int(x + pad + 34 + cv.width("[14] Le Défias tapi", 18) + 8), yy - 17, 18, "text2")
    cv.text((x + w - pad, yy), "1,2 km", 15, "text3", anchor="rs")
    yy += 30
    _q_obj(cv, x + pad + 34, yy, 0, 1, "Tue Klaven Mortwake")
    yy += 50
    # autres zones, repliées
    for name, n in (("Elwynn", 3), ("Bois de la Pénombre", 2), ("Mortemines", 3)):
        _chevron(cv, x + pad, yy - 6, False)
        cv.text((x + pad + 22, yy), name, 19, "text2")
        cv.text((x + w - pad, yy), str(n), 16, "text3", anchor="rs")
        yy += 40
    # reste du suivi du jeu
    yy += 10
    cv.hline(x + 2, x + w - 2, yy, "line2")
    yy += 34
    cv.label((x + pad, yy), "Objectifs bonus", 13)
    yy += 32
    cv.text((x + pad + 4, yy), "Les mines de Jangol", 17, "text")
    yy += 28
    cv.text((x + pad + 26, yy), "40 % Kobolds", 17, "gold")
    if menu:
        mx, my = x - 300, y + 300
        cv.d.rectangle((mx, my, mx + 270, my + 250), fill=rgb("tip"), outline=rgb("label"), width=2)
        cv.label((mx + 18, my + 30), "La Garde du Sud", 12)
        for i, s in enumerate(("Ouvrir dans le journal", "Ne plus suivre", "Partager avec le groupe",
                               "Lien dans la discussion", "Abandonner")):
            cv.text((mx + 18, my + 74 + i * 38), s, 17, "loss" if s == "Abandonner" else "text")
    return h


def mockup_ui_quest_tracker():
    """HydreUI : suivi des quêtes (proposé, 11/12/2026, choix du joueur : notre liste, avancée en couleur, objets,
    distance et quête suivie, repli auto et clic droit). Idées reprises de CœurUI (module Suivi des quêtes),
    simplifiées."""
    W2, H2 = 1900, 1500
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · suivi des quêtes · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Notre liste des quêtes suivies, à la place de celles du suivi du jeu (qui impose son ordre et ne "
            "défile pas) ; le jeu garde le reste (objectifs bonus...), habillé dessous.", 17, "text2")
    scene = (60, 170, W2 - 60, 170 + 960)
    cv.img.paste(_terrain(scene[2] - scene[0], scene[3] - scene[1], seed=5), scene[:2])
    _q_tracker(cv, W2 - 60 - 40 - 480, 200, 480, menu=True)
    # légende à gauche
    notes = [("En-tête", "quêtes suivies / journal ; le trait replie tout"),
             ("Zones", "la tienne en premier (« ici »), dépliée ; les autres repliées, un clic les ouvre"),
             ("Ordre", "à rendre en premier, puis l'ordre du journal"),
             ("Titre", "[niveau] à la couleur de la difficulté ; élite, donjon : petite icône"),
             ("Pastille", "« ! » en cours, « ? » à rendre ; clic : suivie sur la carte (anneau blanc)"),
             ("Distance", "à droite du titre, mise à jour en marchant"),
             ("Objectifs", "avancée en début de ligne, rouge » orange » jaune » vert ; faits : coche verte"),
             ("Objet", "à droite de sa quête, un clic l'utilise (aussi en combat)"),
             ("Clic", "la quête dans le journal ; Maj-clic : son lien dans la discussion"),
             ("Clic droit", "ouvrir, ne plus suivre, partager, lien, abandonner"),
             ("Molette", "fait défiler quand la liste dépasse la hauteur réglée"),
             ("Repli", "replié en donjon et en raid ; en combat (réglage)")]
    ny = 250
    for k, v in notes:
        cv.d.rectangle((96, ny - 26, 96 + 820, ny + 12), fill=rgb("bg"))
        cv.label((110, ny), k, 13)
        cv.text((270, ny), v, 16, "text")
        ny += 48
    # réglages
    ry = 1160
    r = _Rows(cv, 60, 900, ry)
    r.section("Liste", first=True)
    r.row("Largeur", None, _ui_slider, 0.4, "280")
    r.row("Hauteur maximale", "au-delà : défile à la molette", _ui_slider, 0.5, "500")
    r.row("Ne déplier que ma zone", None, _ui_switch, True)
    r2 = _Rows(cv, 1000, W2 - 60, ry)
    r2.section("Afficher", first=True)
    r2.row("Distance", None, _ui_switch, True)
    r2.row("Replier en combat", None, _ui_switch, False)
    r2.row("Replier en donjon et en raid", None, _ui_switch, True)
    cv.text((60, H2 - 26), "Place : mode édition (« Suivi des quêtes »), en haut à droite par défaut ; il grandit vers le "
            "bas. Opacité du fond, tailles des textes : réglages. Couper l'élément : /reload.", 16, "text3")
    return cv.img


def _ws_frame(cv, x, y, w, h, title, style, right_icons=(), fold_text=None):
    """Cadre d'une fenêtre d'Hydre : style « avant » (liseré clair, logo, trait en retrait, mot d'action turquoise)
    ou « a » / « b » (comme les sacs d'HydreUI : liseré sombre, en-tête de 68 px, trait sur toute la largeur,
    icônes à droite ; b garde le petit logo devant le titre). Rend le haut du contenu."""
    cv.d.rectangle((x, y, x + w, y + h), fill=rgb("bg"))
    edge = "text" if style == "avant" else "line2"
    cv.d.rectangle((x, y, x + w, y + h), outline=rgb(edge), width=2)
    if style == "avant":
        cv.logo(x + 24, y + 22, 36, name="Logo64")
        cv.label((x + 76, y + 48), title)
        if fold_text:
            cv.text((x + w - 24, y + 48), fold_text, 17, "accent", anchor="rs")
        cv.hline(x + 24, x + w - 24, y + 76, "line")
        return y + 76
    hx = x + 24
    if style == "b":
        cv.icon("MicroHydre32", x + 22, y + 20, 28, "accent")
        hx = x + 62
    cv.label((hx, y + 41), title)
    ix = x + w - 30
    for name, size in right_icons:
        cv.icon(name, int(ix - size / 2), int(y + 34 - size / 2), size, "accent")
        ix -= 40
    cv.hline(x + 2, x + w - 2, y + 68, "line2")
    return y + 68


def _ws_disenchant(cv, x, y, style):
    w, h = 520, 370
    top = _ws_frame(cv, x, y, w, h, "Désenchanter · 1", style,
                    right_icons=(("Close32", 22), ("Dash32", 22)), fold_text="replier")
    cv.rrect((x + 40, top + 26, x + 108, top + 94), 8, "tile")
    cv.rrect((x + 40, top + 26, x + 108, top + 94), 8, "#9cc8f5", width=2)
    cv.text((x + 40, top + 136), "À envoyer à Prêt Asoigner, qui peut les", 19, "text2")
    cv.text((x + 40, top + 162), "désenchanter (Enchantement 76).", 19, "text2")
    cv.text((x + w - 40, top + 204), "Tout mettre à vendre", 19, "accent", anchor="rs")
    cv.hline(x + 24, x + w - 24, top + 226, "line")
    cv.text((x + 40, top + 262), "Proposer aussi les bleus et violets", 19, "text2")
    cv.switch(x + w - 40, top + 256, True, state_text=False)
    return w


def _ws_bags(cv, x, y):
    w, h = 640, 330
    top = _ws_frame(cv, x, y, w, h, "Sacs", "a",
                    right_icons=(("Close32", 22), ("Grid32", 22), ("Grid32", 22), ("Fetch32", 22)))
    cv.rrect((x + 24, top + 16, x + w - 24, top + 52), 4, "tile")
    cv.text((x + 64, top + 41), "Rechercher", 18, "text3")
    for r in range(2):
        for c in range(9):
            bx, by = x + 24 + c * 66, top + 68 + r * 66
            cv.rrect((bx, by, bx + 60, by + 60), 4, "tile")
    cv.hline(x + 2, x + w - 2, y + h - 52, "line2")
    cv.text((x + 24, y + h - 18), "22 libres", 18, "text2")
    return w


def mockup_window_style():
    """Fenêtres d'Hydre au style des sacs d'HydreUI (maquette, 11/12/2026) : avant, puis A (comme les sacs : liseré
    sombre, titre seul, trait sur toute la largeur, icônes en haut à droite) et B (pareil, avec le petit logo)."""
    W2, H2 = 2280, 1240
    cv = Canvas()
    cv.img = Image.new("RGB", (W2, H2), rgb("outer"))
    cv.d = ImageDraw.Draw(cv.img)
    cv.label((80, 64), "Fenêtres d'Hydre · même style que les sacs d'HydreUI")
    cv.hline(80, W2 - 80, 82)
    cols = [("Avant (aujourd'hui)", "avant"), ("A · comme les sacs", "a"), ("B · comme les sacs, avec le logo", "b")]
    for i, (name, style) in enumerate(cols):
        x = 100 + i * 720
        cv.label((x, 150), name, color="text")
        _ws_disenchant(cv, x, 180, style)
    notes = [
        ("Liseré", "avant : clair (couleur du texte, par erreur) · A et B : trait sombre #292a2e, comme les sacs"),
        ("En-tête", "titre en petites capitales, trait sur toute la largeur ; les mots d'action (replier) deviennent "
                    "des icônes à droite"),
        ("Partout", "Désenchanter, maître de classe, talents, métiers (monter, achats), marchand, courrier, banque, "
                    "hôtel des ventes, récupérer, trajet, LFG, mode édition"),
    ]
    y = 640
    for k, v in notes:
        cv.label((100, y), k)
        cv.text((330, y), v, 19, "text")
        y += 40
    # à côté des sacs d'HydreUI (variante A)
    cv.label((100, 820), "A, collé aux sacs d'HydreUI", color="text")
    _ws_disenchant(cv, 100, 840, "a")
    _ws_bags(cv, 640, 840)
    return cv.img


def _loot_glyph(cv, kind, cx, cy, r=9, color=None):
    """Choix d'un jet de butin, au trait : Besoin (dé), Cupidité (pièce), Désenchanter (éclat), Passer (croix)."""
    if kind == "need":
        c = rgb(color or "text")
        cv.d.rounded_rectangle((cx - r, cy - r, cx + r, cy + r), radius=3, outline=c, width=2)
        for dx, dy in ((-4, -4), (4, 4), (0, 0)):
            cv.d.ellipse((cx + dx - 2, cy + dy - 2, cx + dx + 2, cy + dy + 2), fill=c)
    elif kind == "greed":
        c = rgb(color or "gold")
        cv.d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=c, width=2)
        cv.d.ellipse((cx - r + 5, cy - r + 5, cx + r - 5, cy + r - 5), outline=c, width=1)
    elif kind == "de":
        c = rgb(color or "Q4")
        cv.d.polygon([(cx, cy - r), (cx + r - 2, cy), (cx, cy + r), (cx - r + 2, cy)], outline=c, width=2)
    else:
        c = rgb(color or "text2")
        cv.d.line((cx - r + 3, cy - r + 3, cx + r - 3, cy + r - 3), fill=c, width=2)
        cv.d.line((cx - r + 3, cy + r - 3, cx + r - 3, cy - r + 3), fill=c, width=2)


def _loot_row(cv, x, y, w, name, q, ilvl, bop, state, frac=None, counts=None, mine=None, winner=None, n=0, s=44):
    """Ligne d'un jet : case carrée (liseré de la qualité), nom et niveau, puis les choix ou le résultat ; barre du
    temps restant dessous."""
    cv.d.rectangle((x, y, x + w, y + s + 14), fill=rgb("bg"), outline=rgb("line2"), width=2)
    _bag_slot(cv, x + 6, y + 6, s, q=q, n=n)
    tx = x + s + 18
    cv.text((tx, y + 24), name, 17, q)
    sub = "niv. %s" % ilvl + ("  ·  lié quand ramassé" if bop else "")
    cv.text((tx, y + 44), sub, 13, "text3")
    if state == "open":
        bx = x + w - 10
        for kind in ("pass", "de", "greed", "need"):
            cv.d.rectangle((bx - 32, y + 12, bx, y + 44), fill=rgb("tile"), outline=rgb("label" if kind != "need"
                           else "text"), width=2)
            _loot_glyph(cv, kind, bx - 16, y + 28)
            bx -= 38
    elif state == "wait":
        bx = x + w - 12
        for kind, k in (("pass", counts[3]), ("de", counts[2]), ("greed", counts[1]), ("need", counts[0])):
            col = "white" if kind == mine else "text2"
            cv.text((bx, y + 34), str(k), 16, col, weight="Medium", anchor="rs")
            _loot_glyph(cv, kind, bx - 26, y + 28, r=8, color="accent" if kind == mine else None)
            bx -= 58
    elif state == "won":
        cls, who, roll, kind = winner
        _loot_glyph(cv, kind, x + w - 150, y + 28, r=8)
        cv.text((x + w - 134, y + 34), who, 16, cls)
        cv.text((x + w - 12, y + 34), roll, 16, "gold", weight="Medium", anchor="rs")
    # barre du temps (fine, sous la ligne)
    by = y + s + 8
    cv.d.rectangle((x + 6, by, x + w - 6, by + 3), fill=rgb("#696b72"))
    if frac is not None:
        col = "accent" if frac > 0.5 else ("gold" if frac > 0.2 else "loss")
        cv.d.rectangle((x + 6, by, x + 6 + int((w - 12) * frac), by + 3), fill=rgb(col))
    elif state == "won":
        cv.d.rectangle((x + 6, by, x + w - 6, by + 3), fill=rgb("gold"))


def mockup_ui_loot():
    """HydreUI : jets de butin en groupe (proposé, 11/12/2026, idée de CœurUI) : une liste à la place des fenêtres
    du jeu, les choix de chacun, le gagnant, et l'historique des derniers objets."""
    W2, H2 = 1900, 1360
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · jets de butin · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Une seule liste à la place des fenêtres de jet du jeu (cachées, jamais modifiées) ; le jeu tire "
            "les dés, HydreUI montre qui a choisi quoi et qui gagne.", 17, "text2")
    scene = (60, 170, W2 - 60, 170 + 760)
    cv.img.paste(_terrain(scene[2] - scene[0], scene[3] - scene[1], seed=29), scene[:2])
    # liste des jets
    lx, ly, lw = 130, 220, 540
    cv.d.rectangle((lx, ly, lx + lw, ly + 34), fill=rgb("bg"), outline=rgb("line2"), width=2)
    cv.label((lx + 12, ly + 23), "Butin · 3 jets", 13)
    cv.text((lx + lw - 14, ly + 24), "historique", 14, "accent", anchor="rs")
    y = ly + 42
    _loot_row(cv, lx, y, lw, "Bottes de la marée noire", "Q3", "24", True, "open", frac=0.72, n=1)
    y += 70
    _loot_row(cv, lx, y, lw, "Bâton de l'ancien", "Q3", "25", True, "wait", frac=0.35, counts=(2, 1, 0, 2),
              mine="greed", n=4)
    y += 70
    _loot_row(cv, lx, y, lw, "Anneau de vigilance", "Q2", "22", False, "won",
              winner=("MAGE", "Brindille", "87", "need"), n=2)
    # infobulle des jets au survol
    tx, ty, tw = lx + lw + 24, y - 30, 330
    rolls = [("MAGE", "Brindille", "need", "87", True), ("PRIEST", "Prêt Asoigner", "need", "41", False),
             ("WARRIOR", "Morne Plume", "greed", "93", False), ("ROGUE", "Arsène Lupink", "pass", "", False),
             ("HUNTER", "Gros Sous", "pass", "", False)]
    th = 52 + len(rolls) * 30
    cv.d.rectangle((tx, ty, tx + tw, ty + th), fill=rgb("bg"), outline=rgb("label"), width=2)
    cv.text((tx + 14, ty + 28), "Anneau de vigilance", 17, "Q2")
    yy = ty + 62
    for cls, who, kind, roll, win in rolls:
        if win:
            cv.d.rectangle((tx + 4, yy - 22, tx + tw - 4, yy + 6), fill=rgb("#3a3524"))
        _loot_glyph(cv, kind, tx + 22, yy - 8, r=8)
        cv.text((tx + 42, yy), who, 16, cls)
        cv.text((tx + tw - 14, yy), roll or "-", 16, "gold" if win else "text2", weight="Medium" if win else "Regular",
                anchor="rs")
        yy += 30
    # historique
    hx, hy, hw = 1180, 220, 560
    hist = [("Anneau de vigilance", "Q2", "MAGE", "Brindille", "need", "87"),
            ("Gants du contremaître", "Q2", "WARRIOR", "Morne Plume", "greed", "64"),
            ("Épée de Bébé Fléau", "Q3", "ROGUE", "Arsène Lupink", "need", "99"),
            ("Robe du nécromant", "Q3", None, "tout le monde a passé", "pass", ""),
            ("Collier du capitaine", "Q4", "PRIEST", "Prêt Asoigner", "need", "72")]
    hh = 56 + len(hist) * 52
    cv.d.rectangle((hx, hy, hx + hw, hy + hh), fill=rgb("bg"), outline=rgb("line2"), width=2)
    cv.label((hx + 14, hy + 26), "Historique · Les Mortemines", 13)
    cv.text((hx + hw - 14, hy + 27), "x", 16, "accent", anchor="rs")
    cv.hline(hx + 10, hx + hw - 10, hy + 40, "line2")
    yy = hy + 52
    for i, (name, q, cls, who, kind, roll) in enumerate(hist):
        _bag_slot(cv, hx + 12, yy, 36, q=q, n=i + 3)
        cv.text((hx + 62, yy + 16), name, 16, q)
        _loot_glyph(cv, kind, hx + 70, yy + 30, r=6)
        cv.text((hx + 84, yy + 35), who, 14, cls or "text3")
        cv.text((hx + hw - 14, yy + 24), roll, 16, "gold", weight="Medium", anchor="rs")
        yy += 52
    # légende
    notes = [("Ligne", "objet (liseré de sa qualité), niveau, « lié quand ramassé »"),
             ("Choix", "Besoin, Cupidité, Désenchanter, Passer ; ceux que le jeu refuse : grisés"),
             ("Barre", "temps restant : turquoise, puis or, puis rouge"),
             ("Après ton choix", "combien ont choisi quoi ; ton choix en turquoise"),
             ("Fin", "le gagnant, son dé et son choix ; la ligne part après 8 s (survol : elle reste)"),
             ("Survol", "qui a choisi quoi et son dé, le gagnant surligné d'or"),
             ("Historique", "les derniers objets du donjon ; clic : l'objet en lien dans la discussion")]
    ny = 620
    for k, v in notes:
        cv.d.rectangle((96, ny - 26, 96 + 980, ny + 12), fill=rgb("bg"))
        cv.label((110, ny), k, 13)
        cv.text((300, ny), v, 16, "text")
        ny += 44
    ry = 980
    r = _Rows(cv, 60, 900, ry)
    r.section("Liste", first=True)
    r.row("Largeur", None, _ui_slider, 0.45, "540")
    r.row("Taille des icônes", None, _ui_slider, 0.4, "44")
    r.row("Garder le résultat", "après la fin du jet", _ui_slider, 0.25, "8 s")
    r2 = _Rows(cv, 1000, W2 - 60, ry)
    r2.section("Historique", first=True)
    r2.row("Objets gardés", None, _ui_slider, 0.3, "30")
    r2.row("Annoncer le gagnant", "une ligne dans la discussion (pour toi seul)", _ui_switch, False)
    cv.text((60, H2 - 26), "Place : mode édition (« Jets de butin »), avec de faux jets en mode test. Les fenêtres du "
            "jeu reviennent quand l'élément est coupé (/reload).", 16, "text3")
    return cv.img


def _gf_member(cv, x, y, w, cls, name, hp, pw_col, pw, role=None, leader=False, mark=None, text="",
               state=None, far=False, target=False, threat=None, debuffs=(), you=False):
    """Cadre d'un membre du groupe (proposé) : icône de classe à liseré, nom, texte de vie à droite, barre de vie à la
    couleur de classe, barre de ressource fine ; rôle et chef aux coins de l'icône ; affaiblissements à dissiper à
    droite ; hors de portée : estompé ; ta cible : liseré blanc."""
    icon, h = 34, 50
    if target:
        cv.d.rectangle((x - 5, y - 5, x + w + 5, y + h + 5), outline=rgb("white"), width=2)
    cv.d.rectangle((x - 3, y - 3, x + w + 3, y + h + 3), fill=rgb("bg"), outline=rgb(threat or "line2"), width=2)
    edge = "#4a4c52" if state in ("dead", "off") else cls
    cv.rrect((x + 4, y + 8, x + 4 + icon, y + 8 + icon), 4, edge)
    cv.rrect((x + 6, y + 10, x + 2 + icon, y + 6 + icon), 4, "tile")
    bx, bw = x + icon + 14, w - icon - 20
    cv.text((bx, y + 20), name, 16, "text3" if state else cls)
    if you:
        cv.text((bx + cv.width(name, 16) + 8, y + 20), "toi", 12, "text3")
    if state == "dead":
        cv.text((x + w - 8, y + 20), "Mort", 14, "loss", anchor="rs")
    elif state == "off":
        cv.text((x + w - 8, y + 20), "Déconnecté", 14, "text3", anchor="rs")
    elif text:
        cv.text((x + w - 8, y + 20), text, 14, "text", anchor="rs")
    cv.d.rectangle((bx, y + 26, bx + bw, y + 37), fill=rgb("#1d1e21"))
    if not state:
        cv.d.rectangle((bx, y + 26, bx + bw * hp, y + 37), fill=rgb(cls))
        if pw_col:
            cv.d.rectangle((bx, y + 39, bx + bw, y + 42), fill=rgb("#1d1e21"))
            cv.d.rectangle((bx, y + 39, bx + bw * pw, y + 42), fill=rgb(pw_col))
    dx = x + w + 10  # affaiblissements à droite du cadre, dehors
    for col in debuffs:
        cv.d.rectangle((dx, y + 6, dx + 26, y + 32), fill=rgb("tile"), outline=rgb(col), width=2)
        dx += 30

    def badge(cx, cy, kind):
        cv.dot(int(cx), int(cy), 10, "bg")
        cv.dot(int(cx), int(cy), 9, "line2")
        cv.dot(int(cx), int(cy), 8, "bg")
        _group_icon(cv, kind, cx, cy, 6)
    if role:
        badge(x + 6, y + 8 + icon, role)
    if leader:
        badge(x + 6, y + 8, "leader")
    if mark:
        _group_icon(cv, mark, x + 4 + icon / 2, y + 4 + icon / 2 + 4, 8)
    if far:
        cv.rrect((x - 3, y - 3, x + w + 4, y + h + 4), 0, "#060607", alpha=130)
    return h


def _gf_tile(cv, x, y, w, h, cls, name, hp, role=None, state=None, far=False, debuff=None, target=False):
    """Tuile de raid (proposée) : nom court en couleur de classe, vie en fond de tuile, rôle en haut à gauche,
    affaiblissement à dissiper : liseré de sa couleur."""
    edge = debuff or ("white" if target else "line2")
    cv.d.rectangle((x, y, x + w, y + h), fill=rgb("#1d1e21"), outline=rgb(edge), width=2)
    if not state:
        c = rgb(cls)
        dark = tuple(int(v * 0.42) for v in c)
        cv.d.rectangle((x + 2, y + 2, x + 2 + (w - 4) * hp, y + h - 2), fill=dark)
    cv.text((x + w / 2, y + h / 2 + 2), name, 13, "text3" if state else cls, anchor="ms")
    if state == "dead":
        cv.text((x + w / 2, y + h - 7), "mort", 11, "loss", anchor="ms")
    elif state == "off":
        cv.text((x + w / 2, y + h - 7), "déco.", 11, "text3", anchor="ms")
    elif hp < 0.999:
        cv.text((x + w / 2, y + h - 7), "-%d" % int((1 - hp) * 3000), 11, "text2", anchor="ms")
    if role:
        _group_icon(cv, role, x + 10, y + 10, 5)
    if far:
        cv.rrect((x, y, x + w + 1, y + h + 1), 0, "#060607", alpha=130)


def _gf_bar(cv, x, y, w, h, cls, name, hp, pct=True, role=None, leader=False, mark=None, dispel=None,
            state=None, far=False, target=False, pw=None, pw_col=None, size=15):
    """Membre du groupe (proposé, 2e essai) : une barre rectangulaire simple. Vie en fond (couleur de classe
    assombrie), nom en couleur de classe à gauche, % à droite, rôle au début, contour de la couleur d'un
    affaiblissement à dissiper (sinon trait fin)."""
    edge = dispel or ("white" if target else "line2")
    cv.d.rectangle((x, y, x + w, y + h), fill=rgb("#16171a"), outline=rgb(edge), width=3 if dispel else 2)
    inner = (x + 3, y + 3, x + w - 3, y + h - 3)
    if not state:
        c = rgb(cls)
        dark = tuple(int(v * 0.42) for v in c)
        cv.d.rectangle((inner[0], inner[1], inner[0] + (inner[2] - inner[0]) * hp, inner[3]), fill=dark)
        if pw is not None:
            cv.d.rectangle((inner[0], inner[3] - 3, inner[0] + (inner[2] - inner[0]) * pw, inner[3]), fill=rgb(pw_col))
    tx = x + 10
    if role:
        _group_icon(cv, role, x + 16, y + h / 2, 7)
        tx = x + 32
    cy = y + h / 2 + size * 0.36
    cv.text((tx, cy), name, size, "text3" if state else cls)
    if leader:
        _group_icon(cv, "leader", tx + cv.width(name, size) + 12, y + h / 2, 5)
    right = {"dead": ("Mort", "loss"), "off": ("Déconnecté", "text3")}.get(state)
    if right:
        cv.text((x + w - 10, cy), right[0], size - 2, right[1], anchor="rs")
    elif pct:
        cv.text((x + w - 10, cy), "%d %%" % round(hp * 100), size - 1, "text", anchor="rs")
    if mark:
        _group_icon(cv, mark, x + w - 62, y + h / 2, 7)
    if far:
        cv.rrect((x, y, x + w + 1, y + h + 1), 0, "#060607", alpha=140)


def mockup_ui_group():
    """HydreUI : cadres de groupe (proposé, 11/12/2026, 2e essai, demande du joueur : « barre simple rectangulaire,
    avec le nom, % de vie, contour pour les effets à dissiper, icône de rôle »). Étape 1 le groupe ; étape 2 le
    raid, mêmes barres plus petites. Les cadres du jeu cachés (jamais modifiés)."""
    W2, H2 = 1900, 1520
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · cadres de groupe · validée le 11/12/2026")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Une barre simple par membre, à la place des cadres de groupe et de raid du jeu (cachés, jamais "
            "modifiés). Clic : cibler ; clic droit : le menu du jeu ; aussi en combat.", 17, "text2")
    scene = (60, 170, W2 - 60, 170 + 920)
    cv.img.paste(_terrain(scene[2] - scene[0], scene[3] - scene[1], seed=31), scene[:2])
    cv.d.rectangle((96, 196, 96 + 420, 230), fill=rgb("bg"))
    cv.text((110, 222), "1  Groupe", 22, "text", weight="Light")
    gx, gy, gw, gh = 110, 262, 260, 38
    members = [
        dict(cls="PALADIN", name="Nestor", hp=0.92, role="tank", leader=True, pw=0.6, pw_col="#3d6fe0"),
        dict(cls="PRIEST", name="Prêt Asoigner", hp=0.71, role="heal", dispel="#c6b8f5", pw=0.35, pw_col="#3d6fe0"),
        dict(cls="MAGE", name="Brindille", hp=0.38, role="dps", mark="star", target=True, pw=0.8, pw_col="#3d6fe0"),
        dict(cls="ROGUE", name="Arsène Lupink", hp=1.0, role="dps", far=True, pw=0.9, pw_col="#f6e7a1"),
        dict(cls="WARRIOR", name="Morne Plume", hp=0, role="dps", state="dead"),
    ]
    for i, m in enumerate(members):
        _gf_bar(cv, gx, gy + i * (gh + 6), gw, gh, **m)
    # en ligne
    cv.d.rectangle((96, 560, 96 + 330, 586), fill=rgb("bg"))
    cv.text((110, 580), "en ligne (réglage)", 16, "text2")
    for i, m in enumerate(members):
        mm = dict(m)
        mm.pop("pw", None)
        mm.pop("pw_col", None)
        _gf_bar(cv, 110 + i * 196, 600, 190, 34, size=14, **mm)
    notes = [("Barre", "vie en fond, couleur de classe assombrie ; ressource : trait fin en bas (réglage)"),
             ("Texte", "nom en couleur de classe ; vie en % à droite (ou rien)"),
             ("Rôle", "tank, soigneur, dégâts au début de la barre ; chef : petit drapeau après le nom"),
             ("Contour", "un affaiblissement que tu peux dissiper : contour de sa couleur (magie, malédiction...)"),
             ("Ta cible", "contour blanc ; marque de raid à droite"),
             ("États", "hors de portée : estompé ; mort, déconnecté : gris, écrit à droite")]
    ny = 290
    for k, v in notes:
        cv.d.rectangle((430, ny - 26, 430 + 900, ny + 12), fill=rgb("bg"))
        cv.label((444, ny), k, 13)
        cv.text((570, ny), v, 16, "text")
        ny += 42
    # raid
    rx, ry = 110, 700
    cv.d.rectangle((96, ry - 30, 96 + 1300, ry + 4), fill=rgb("bg"))
    cv.text((110, ry - 4), "2  Raid (plus tard)", 22, "text", weight="Light")
    cv.text((360, ry - 6), "tuiles (premier essai) : nom au milieu, vie en fond, vie manquante dessous ; une colonne "
            "par groupe", 15, "text2")
    names = [["Nestor", "Prêt A.", "Brindille", "Arsène", "Morne"],
             ["Gros Sous", "Ronce", "Céleste", "Pic-Vert", "Lame"],
             ["Ombre", "Valérien", "Tisane", "Écorce", "Givre"],
             ["Fendoir", "Lys", "Braise", "Plume", "Silex"]]
    clss = ["PALADIN", "PRIEST", "MAGE", "ROGUE", "WARRIOR", "HUNTER", "DRUID", "SHAMAN", "WARLOCK"]
    tw, th = 112, 46
    for gi, col in enumerate(names):
        for mi, nm in enumerate(col):
            cls = clss[(gi * 5 + mi) % len(clss)]
            st = "dead" if (gi, mi) == (1, 3) else ("off" if (gi, mi) == (3, 4) else None)
            hp = [1.0, 0.84, 0.52, 0.27, 0.95][(gi + mi) % 5]
            _gf_tile(cv, rx + gi * (tw + 8), ry + 22 + mi * (th + 6), tw, th, cls, nm, hp,
                     role="tank" if mi == 0 and gi == 0 else ("heal" if mi == 1 else None), state=st,
                     far=(gi, mi) == (2, 2), debuff="#9cc8f5" if (gi, mi) == (0, 2) else None,
                     target=(gi, mi) == (1, 1))
    ry2 = 1130
    r = _Rows(cv, 60, 900, ry2)
    r.section("Groupe", first=True)
    r.row("Largeur, hauteur", "aussi au mode édition", _ui_slider, 0.35, "260")
    r.row("Vie écrite", None, _ui_choice, ["Rien", "%"], "%")
    r.row("Disposition", None, _ui_choice, ["En colonne", "En ligne"], "En colonne")
    r.row("Me montrer", "ta barre en premier", _ui_switch, True)
    r2 = _Rows(cv, 1000, W2 - 60, ry2)
    r2.section("Afficher", first=True)
    r2.row("Ressource", "trait fin en bas de la barre", _ui_switch, True)
    r2.row("Contour des affaiblissements", "seulement ceux que tu peux dissiper", _ui_switch, True)
    r2.row("Estomper hors de portée", None, _ui_switch, True)
    r2.row("Opacité du fond", None, _ui_slider, 0.8, "90 %")
    cv.text((60, H2 - 26), "Place : mode édition (« Groupe »), faux membres en mode test. Couper l'élément : les cadres du "
            "jeu reviennent après un /reload.", 16, "text3")
    return cv.img


def _gf_debuff(cv, x, y, s, kind, dur=None, count=None):
    """Débuff dans une barre de groupe ou une tuile de raid (proposé) : carré net (comme les icônes d'effets des
    barres d'action), liseré de la couleur du type ; carré vide = icône du jeu ; durée en bas, charges en haut."""
    col = AURA_TYPES[kind]
    cv.d.rectangle((x, y, x + s, y + s), fill=rgb(col))
    cv.d.rectangle((x + 2, y + 2, x + s - 2, y + s - 2), fill=rgb("tile"))
    if count:
        cv.text((x + s - 2, y + max(9, s * 0.42)), count, max(9, int(s * 0.4)), "white", weight="Medium", anchor="rs")
    if dur:
        cv.text((x + s / 2, y + s - 3), dur, max(8, int(s * 0.34)), "white", weight="Medium", anchor="ms")


def mockup_ui_group_debuffs():
    """HydreUI : débuffs du groupe et du raid (proposé, 11/12/2026, choix du joueur : A, « importants » par
    défaut). Petites icônes dans la barre, avant le % (groupe, 3 au plus) ; en bas à droite de la tuile (raid, 2 au
    plus). Dessinés par le conteneur d'effets du jeu (aussi en combat), seulement habillés et placés par HydreUI."""
    W2, H2 = 1900, 1480
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · débuffs du groupe et du raid · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Les débuffs de chaque membre en petites icônes dans sa barre (A). Le jeu les choisit et les "
            "dessine, même en combat ; HydreUI les habille et les place.", 17, "text2")
    scene = (60, 170, W2 - 60, 170 + 880)
    cv.img.paste(_terrain(scene[2] - scene[0], scene[3] - scene[1], seed=37), scene[:2])

    # 1. groupe
    cv.d.rectangle((96, 196, 96 + 420, 230), fill=rgb("bg"))
    cv.text((110, 222), "1  Groupe", 22, "text", weight="Light")
    gx, gy, gw, gh = 110, 262, 300, 38
    members = [
        (dict(cls="PALADIN", name="Nestor", hp=0.92, role="tank", leader=True, pw=0.6, pw_col="#3d6fe0"),
         [("none", "12", "3"), ("none", "4", None)]),
        (dict(cls="PRIEST", name="Prêt Asoigner", hp=0.71, role="heal", dispel="#c6b8f5", pw=0.35, pw_col="#3d6fe0"),
         [("curse", "28", None)]),
        (dict(cls="MAGE", name="Brindille", hp=0.38, role="dps", mark="star", target=True, pw=0.8, pw_col="#3d6fe0"),
         []),
        (dict(cls="ROGUE", name="Arsène", hp=0.64, role="dps", pw=0.9, pw_col="#f6e7a1"),
         [("poison", "9", "2"), ("disease", "1m", None), ("none", "6", None)]),
        (dict(cls="WARRIOR", name="Morne Plume", hp=0, role="dps", state="dead"), []),
    ]
    s = gh - 12
    for i, (m, debuffs) in enumerate(members):
        y = gy + i * (gh + 6)
        mm = dict(m)
        if debuffs:
            mm.pop("mark", None)
        _gf_bar(cv, gx, y, gw, gh, **mm)
        x = gx + gw - 58 - s
        for kind, dur, cnt in reversed(debuffs):
            _gf_debuff(cv, x, y + 6, s, kind, dur, cnt)
            x -= s + 3
    # zoom
    cv.d.rectangle((96, 510, 96 + 300, 536), fill=rgb("bg"))
    cv.text((110, 530), "de près (×2)", 16, "text2")
    zx, zy, zw, zh = 110, 548, 600, 76
    _gf_bar(cv, zx, zy, zw, zh, cls="ROGUE", name="Arsène", hp=0.64, role="dps", pw=0.9, pw_col="#f6e7a1", size=26)
    zs = zh - 24
    x = zx + zw - 108 - zs
    for kind, dur, cnt in reversed([("poison", "9", "2"), ("disease", "1m", None), ("none", "6", None)]):
        _gf_debuff(cv, x, zy + 12, zs, kind, dur, cnt)
        x -= zs + 6

    notes = [("Place", "dans la barre, avant le % de vie ; 3 au plus (réglage), le plus récent à droite"),
             ("Lesquels", "Importants (par défaut) : ceux que le jeu marque (boss, contrôles...) ; ou Tous"),
             ("Icône", "carré net, liseré du type : magie, malédiction, poison, maladie ; rouge : autres"),
             ("Texte", "durée en bas de l'icône (réglage) ; charges en haut à droite"),
             ("Contour", "inchangé : un débuff que tu peux dissiper, contour et voile de sa couleur"),
             ("Nom", "coupé avant les icônes ; la marque de raid laisse la place aux débuffs")]
    ny = 290
    for k, v in notes:
        cv.d.rectangle((760, ny - 26, 760 + 1000, ny + 12), fill=rgb("bg"))
        cv.label((774, ny), k, 13)
        cv.text((900, ny), v, 16, "text")
        ny += 42

    # 2. raid
    rx, ry = 110, 700
    cv.d.rectangle((96, ry - 30, 96 + 1300, ry + 4), fill=rgb("bg"))
    cv.text((110, ry - 4), "2  Raid", 22, "text", weight="Light")
    cv.text((230, ry - 6), "2 au plus, en bas à droite de la tuile ; la vie manquante reste au milieu", 15, "text2")
    names = [["Nestor", "Prêt A.", "Brindille", "Arsène", "Morne"],
             ["Gros Sous", "Ronce", "Céleste", "Pic-Vert", "Lame"],
             ["Ombre", "Valérien", "Tisane", "Écorce", "Givre"]]
    clss = ["PALADIN", "PRIEST", "MAGE", "ROGUE", "WARRIOR", "HUNTER", "DRUID", "SHAMAN", "WARLOCK"]
    deb = {(0, 0): [("none", "12", "3")], (0, 3): [("poison", "9", None), ("disease", None, None)],
           (1, 1): [("magic", "5", None)], (2, 0): [("none", "20", None), ("curse", None, None)],
           (2, 4): [("none", "3", None)]}
    tw, th = 112, 46
    ts = 16
    for gi, col in enumerate(names):
        for mi, nm in enumerate(col):
            cls = clss[(gi * 5 + mi) % len(clss)]
            st = "dead" if (gi, mi) == (1, 3) else None
            hp = [1.0, 0.84, 0.52, 0.27, 0.95][(gi + mi) % 5]
            x0, y0 = rx + gi * (tw + 8), ry + 22 + mi * (th + 6)
            _gf_tile(cv, x0, y0, tw, th, cls, nm, hp,
                     role="tank" if mi == 0 and gi == 0 else ("heal" if mi == 1 else None), state=st,
                     debuff="#9cc8f5" if (gi, mi) == (1, 1) else None)
            x = x0 + tw - 3 - ts
            for kind, dur, cnt in reversed(deb.get((gi, mi), [])):
                _gf_debuff(cv, x, y0 + th - 3 - ts, ts, kind, None, cnt)
                x -= ts + 2
    # tuile de près
    cv.d.rectangle((560, ry + 22, 560 + 250, ry + 48), fill=rgb("bg"))
    cv.text((574, ry + 42), "de près (×2)", 16, "text2")
    zx, zy, zw, zh = 574, ry + 62, 224, 92
    _gf_tile(cv, zx, zy, zw, zh, "ROGUE", "Arsène", 0.27)
    zs = 32
    x = zx + zw - 5 - zs
    for kind, dur, cnt in reversed([("poison", "9", "2"), ("disease", "1m", None)]):
        _gf_debuff(cv, x, zy + zh - 5 - zs, zs, kind, dur, cnt)
        x -= zs + 4

    ry2 = 1110
    r = _Rows(cv, 60, 900, ry2)
    r.section("Débuffs (Groupe, et pareil dans Raid)", first=True)
    r.row("Montrer les débuffs", None, _ui_switch, True)
    r.row("Lesquels", "importants : ceux que le jeu marque", _ui_choice, ["Importants", "Tous"], "Importants")
    r.row("Nombre", "groupe : 3 ; raid : 2", _ui_slider, 0.5, "3")
    r2 = _Rows(cv, 1000, W2 - 60, ry2)
    r2.section("Icônes", first=True)
    r2.row("Taille", "suit la hauteur de la barre", _ui_slider, 0.6, "26")
    r2.row("Durée", "en bas de l'icône", _ui_switch, True)
    r2.row("Charges", "en haut à droite", _ui_switch, True)
    return cv.img


def _gf_buff(cv, x, y, s, edge="#696b72", dur=None, gold=False):
    """Effet utile sur une barre de groupe (proposé) : carré net, liseré gris (tes soins sur la durée) ou or
    (défensif) ; carré vide = icône du jeu ; durée en bas."""
    cv.d.rectangle((x, y, x + s, y + s), fill=rgb("gold" if gold else edge))
    cv.d.rectangle((x + 2, y + 2, x + s - 2, y + s - 2), fill=rgb("tile"))
    if dur:
        cv.text((x + s / 2, y + s - 3), dur, max(8, int(s * 0.36)), "white", weight="Medium", anchor="ms")


def mockup_ui_group_hots():
    """HydreUI : soins sur la durée et défensifs du groupe et du raid (proposé, 12/12/2026, demande du joueur).
    Places fixes (en combat, on ne sait pas si un effet est montré : rien ne peut se décaler)."""
    W2, H2 = 1900, 1500
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · soins sur la durée et défensifs · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Tes soins sur la durée (et boucliers) en petite rangée, le défensif d'un membre en icône à "
            "liseré d'or. Le jeu les choisit et les dessine, même en combat.", 17, "text2")
    scene = (60, 170, W2 - 60, 170 + 900)
    cv.img.paste(_terrain(scene[2] - scene[0], scene[3] - scene[1], seed=41), scene[:2])

    # 1. groupe
    cv.d.rectangle((96, 196, 96 + 420, 230), fill=rgb("bg"))
    cv.text((110, 222), "1  Groupe", 22, "text", weight="Light")
    gx, gy, gw, gh = 156, 262, 300, 38
    members = [
        (dict(cls="PALADIN", name="Nestor", hp=0.62, role="tank", leader=True, pw=0.6, pw_col="#3d6fe0"),
         [("12",), ("8",)], "6", [("none", "12", "3")]),
        (dict(cls="PRIEST", name="Prêt Asoigner", hp=0.71, role="heal", pw=0.35, pw_col="#3d6fe0"),
         [("15",)], None, [("curse", "28", None)]),
        (dict(cls="MAGE", name="Brindille", hp=0.38, role="dps", mark="star", target=True, pw=0.8, pw_col="#3d6fe0"),
         [("9",), ("3",), ("21",)], None, []),
        (dict(cls="ROGUE", name="Arsène", hp=0.44, role="dps", pw=0.9, pw_col="#f6e7a1"),
         [], "4", [("poison", "9", "2")]),
        (dict(cls="WARRIOR", name="Morne Plume", hp=0.95, role="dps", pw=0.2, pw_col="#f19a9a"),
         [], None, []),
    ]

    def group_bar(x, y, w, h, m, hots, defn, debuffs, k=1.0):
        mm = dict(m)
        if debuffs:
            mm.pop("mark", None)
        size = int(15 * k)
        _gf_bar(cv, x, y, w, h, size=size, **mm)
        # hors de la barre : défensif collé à gauche, soins sur la durée collés à droite (choix du joueur)
        gap = int(4 * k)
        if defn:
            _gf_buff(cv, x - gap - h, y, h, gold=True, dur=defn)
        hs = h - int(10 * k)
        hx = x + w + gap
        for (dur,) in hots:
            _gf_buff(cv, hx, y + (h - hs) / 2, hs, dur=dur)
            hx += hs + int(2 * k)
        s = h - int(12 * k)
        dx = x + w - int(58 * k) - s
        for kind, dur, cnt in reversed(debuffs):
            _gf_debuff(cv, dx, y + int(6 * k), s, kind, dur, cnt)
            dx -= s + 3

    for i, (m, hots, defn, deb) in enumerate(members):
        group_bar(gx, gy + i * (gh + 8), gw, gh, m, hots, defn, deb)
    # de près
    cv.d.rectangle((96, 520, 96 + 300, 546), fill=rgb("bg"))
    cv.text((110, 540), "de près (×2)", 16, "text2")
    group_bar(196, 560, 440, 76, members[0][0], members[0][1], members[0][2], members[0][3], k=2.0)

    notes = [("Soins", "tes soins sur la durée et boucliers (moins d'une minute) : collés à droite de la barre"),
             ("Liseré", "gris ; ceux des autres soigneurs : au choix (réglage, coupé par défaut)"),
             ("Défensif", "un seul, le plus fort (bouclier divin, mur protecteur...) : liseré d'or, collé à gauche"),
             ("Barre", "inchangée : rôle, nom, débuffs, % ; le bloc s'élargit des deux côtés (mode édition)"),
             ("Débuffs", "inchangés : avant le %, à droite"),
             ("À vérifier", "quels défensifs le jeu reconnaît sur Forever (relevé en jeu avant le code)")]
    ny = 290
    for kk, v in notes:
        cv.d.rectangle((760, ny - 26, 760 + 1020, ny + 12), fill=rgb("bg"))
        cv.label((774, ny), kk, 13)
        cv.text((900, ny), v, 16, "text")
        ny += 42

    # 2. raid
    rx, ry = 110, 720
    cv.d.rectangle((96, ry - 30, 96 + 1300, ry + 4), fill=rgb("bg"))
    cv.text((110, ry - 4), "2  Raid", 22, "text", weight="Light")
    cv.text((230, ry - 6), "soins en bas à gauche (2 au plus), débuffs en bas à droite, défensif en haut à gauche",
            15, "text2")
    names = [["Nestor", "Prêt A.", "Brindille", "Arsène", "Morne"],
             ["Gros Sous", "Ronce", "Céleste", "Pic-Vert", "Lame"],
             ["Ombre", "Valérien", "Tisane", "Écorce", "Givre"]]
    clss = ["PALADIN", "PRIEST", "MAGE", "ROGUE", "WARRIOR", "HUNTER", "DRUID", "SHAMAN", "WARLOCK"]
    hot = {(0, 0): 2, (0, 2): 1, (1, 2): 2, (2, 1): 1, (0, 3): 1}
    deb = {(0, 0): [("none", None, "3")], (0, 3): [("poison", None, None)], (2, 0): [("curse", None, None)]}
    dfn = {(0, 0), (1, 4)}
    tw, th = 112, 46
    for gi, col in enumerate(names):
        for mi, nm in enumerate(col):
            cls = clss[(gi * 5 + mi) % len(clss)]
            st = "dead" if (gi, mi) == (1, 3) else None
            hp = [0.62, 0.84, 0.52, 0.27, 0.95][(gi + mi) % 5]
            x0, y0 = rx + gi * (tw + 8), ry + 22 + mi * (th + 6)
            has_def = (gi, mi) in dfn
            _gf_tile(cv, x0, y0, tw, th, cls, nm, hp,
                     role=None if has_def else ("tank" if mi == 0 and gi == 0 else ("heal" if mi == 1 else None)),
                     state=st)
            for j in range(hot.get((gi, mi), 0)):
                _gf_buff(cv, x0 + 3 + j * 13, y0 + th - 3 - 11, 11)
            x = x0 + tw - 3 - 16
            for kind, dur, cnt in reversed(deb.get((gi, mi), [])):
                _gf_debuff(cv, x, y0 + th - 3 - 16, 16, kind, None, cnt)
                x -= 18
            if has_def:
                _gf_buff(cv, x0 + 3, y0 + 3, 16, gold=True)
    cv.d.rectangle((560, ry + 22, 560 + 250, ry + 48), fill=rgb("bg"))
    cv.text((574, ry + 42), "de près (×2)", 16, "text2")
    zx, zy, zw, zh = 574, ry + 62, 224, 92
    _gf_tile(cv, zx, zy, zw, zh, "PALADIN", "Nestor", 0.62)
    for j in range(2):
        _gf_buff(cv, zx + 5 + j * 26, zy + zh - 5 - 22, 22, dur=["12", "8"][j])
    _gf_debuff(cv, zx + zw - 5 - 32, zy + zh - 5 - 32, 32, "none", "12", "3")
    _gf_buff(cv, zx + 5, zy + 5, 30, gold=True, dur="6")

    ry2 = 1140
    r = _Rows(cv, 60, 900, ry2)
    r.section("Soins et défensifs (Groupe, et pareil dans Raid)", first=True)
    r.row("Soins sur la durée", "tes soins et boucliers de moins d'une minute", _ui_switch, True)
    r.row("Ceux des autres soigneurs", None, _ui_switch, False)
    r.row("Nombre", "groupe : 3 ; raid : 2", _ui_slider, 0.5, "3")
    r2 = _Rows(cv, 1000, W2 - 60, ry2)
    r2.section("Défensifs", first=True)
    r2.row("Défensifs", "le plus fort, à gauche (groupe)", _ui_switch, True)
    r2.row("Taille des icônes", None, _ui_slider, 0.4, "14")
    r2.row("Durée", "en bas de l'icône", _ui_switch, True)
    return cv.img


def mockup_ui_group_filters():
    """HydreUI : filtre à la main des effets des cadres de groupe et de raid (proposé, 12/12/2026, demande du joueur) :
    ajouter ou retirer des soins, défensifs, débuffs, par nom de sort ; tous les rangs gardés (les tiens : ceux que
    ton perso a appris ; les autres : cherchés une fois dans le jeu, hors combat)."""
    W2, H2 = 1900, 1560
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · filtres des effets (groupe et raid) · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Ajouter un effet que la liste de base n'a pas, ou en retirer un qu'on ne veut pas voir. Par nom "
            "de sort : tous ses rangs suivent.", 17, "text2")
    wx, wy, ww, wh = 60, 170, 1780, 1060
    subs = ["Général", "Joueur", "Cible", "Cible de la cible", "Familier", "Focalisation", "Incantation", "Groupe",
            "Raid", "Débuffs", "Soins", "Filtres"]
    cx = _ui_window(cv, wx, wy, ww, wh, "Filtres", "effets ajoutés ou retirés, pour le groupe et le raid",
                    "Cadres d'unité", subs_in_menu=subs, sub_active="Filtres")
    xr = wx + ww - 56
    # onglets : une liste par sorte d'effet
    tabs = ["Soins sur la durée", "Défensifs", "Débuffs"]
    tw = sum(cv.width(s, 18) + 44 for s in tabs) + 2
    _ui_choice(cv, cx + tw, wy + 172, tabs, "Soins sur la durée")
    by = wy + 236
    cv.label((cx, by), "De base", 15)
    cv.text((cx + 110, by + 1), "Rénovation, Mot de pouvoir : Bouclier, Prière de guérison, Récupération, Rétablissement, "
            "Fleur de vie, Bouclier de terre", 16, "text2")

    def column(x0, x1, y, title, desc, items, placeholder):
        cv.label((x0, y + 16), title, 15)
        cv.text((x0 + cv.width(title.upper(), 15) * 1.32 + 18, y + 16), desc, 15, "text3")
        y += 26
        cv.hline(x0, x1, y)
        y += 18
        # saisie et bouton
        bw = 130
        cv.d.rectangle((x0, y, x1 - bw - 12, y + 40), fill=rgb("tile"), outline=rgb("line2"), width=2)
        cv.text((x0 + 14, y + 26), placeholder, 17, "text3")
        cv.rrect((x1 - bw, y, x1, y + 40), 6, "accent")
        cv.text((x1 - bw / 2, y + 27), "Ajouter", 17, "#101113", anchor="ms")
        y += 62
        for edge, name, sub, state in items:
            cy = y + 30
            s = 34
            if edge in AURA_TYPES:
                _gf_debuff(cv, x0, cy - s / 2, s, edge)
            else:
                _gf_buff(cv, x0, cy - s / 2, s, edge=edge if edge.startswith("#") else "#696b72",
                         gold=edge == "gold")
            cv.text((x0 + s + 16, cy - 3), name, 19, "text")
            cv.text((x0 + s + 16, cy + 19), sub, 14, "accent" if state == "busy" else "text2")
            if state == "busy":
                cv.rrect((x1 - 170, cy - 2, x1 - 40, cy + 3), 2, "label")
                cv.rrect((x1 - 170, cy - 2, x1 - 170 + 52, cy + 3), 2, "accent")
            # croix pour retirer de la liste
            cv.d.line((x1 - 14, cy - 7, x1, cy + 7), fill=rgb("text2"), width=2)
            cv.d.line((x1 - 14, cy + 7, x1, cy - 7), fill=rgb("text2"), width=2)
            y += 64
            cv.hline(x0, x1, y)
        return y

    ly = wy + 290
    mid = cx + (xr - cx) // 2
    column(cx, mid - 30, ly, "Ajoutés", "montrés en plus", [
        ("#696b72", "Bouclier de mana", "tes sorts · 6 rangs appris", None),
        ("#696b72", "Vague de soins", "autres soigneurs · 7 rangs trouvés", None),
        ("#696b72", "Régénération", "recherche des rangs... 40 %", "busy"),
    ], "nom du sort")
    column(mid + 30, xr, ly, "Retirés", "jamais montrés", [
        ("#696b72", "Bouclier de terre", "de base · 3 rangs", None),
    ], "nom du sort")

    # même page, onglet Débuffs (aperçu)
    ry = wy + 700
    cv.d.rectangle((cx - 16, ry - 10, xr + 16, ry + 330), fill=rgb("#16171a"), outline=rgb("line2"), width=2)
    cv.label((cx, ry + 20), "Onglet « Débuffs »", 15)
    tabs2 = tabs
    _ui_choice(cv, cx + tw, ry + 66, tabs2, "Débuffs")
    column(cx, mid - 30, ry + 116, "Ajoutés", "toujours, même « importants »", [
        ("magic", "Marque du chasseur", "trouvé dans le jeu · 4 rangs", None),
    ], "nom du sort")
    column(mid + 30, xr, ry + 116, "Retirés", "jamais montrés", [
        ("none", "Affaiblissement", "trouvé dans le jeu · 1 n°", None),
    ], "nom du sort")

    notes = [("Rangs", "tous gardés : tes sorts, ceux que ton perso a appris (suivis quand il en apprend) ; les autres, "
              "cherchés une fois dans le jeu"),
             ("Recherche", "hors combat, en fond, quelques secondes ; gardée dans la sauvegarde (pas refaite)"),
             ("Nom inconnu", "rien trouvé : la ligne le dit en rouge, rien n'est ajouté"),
             ("Retirés", "gagnent toujours : un sort ajouté et retiré n'est pas montré"),
             ("Réglage", "hors combat ; commun au groupe et au raid (les deux suivent aussitôt)")]
    ny = wy + wh + 56
    for kk, v in notes:
        cv.label((60, ny), kk, 13)
        cv.text((230, ny), v, 16, "text")
        ny += 38
    return cv.img


def mockup_ui_group_tabs():
    """HydreUI : rangement des réglages des cadres de groupe (proposé, 12/12/2026, demande du joueur : trop de
    sous-rubriques ; « Groupes » avec des onglets 5, 20, 40 joueurs, filtres, soins, débuffs). Trois propositions."""
    W2, H2 = 1900, 1960
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · réglages des cadres de groupe · trois propositions")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "Aujourd'hui : Groupe, Raid, Débuffs, Soins (et Filtres) en sous-rubriques des cadres d'unité. "
            "Une seule entrée « Groupes » à la place, avec des onglets.", 17, "text2")

    def panel(y, letter, title, desc, menu, tabs, active, draw, h=500):
        cv.text((60, y), letter, 30, "accent", weight="Light")
        cv.text((100, y), title, 26, "text", weight="Light")
        cv.text((100, y + 30), desc, 16, "text2")
        y0 = y + 56
        x0, x1 = 60, W2 - 60
        cv.d.rectangle((x0, y0, x1, y0 + h), fill=rgb("bg"), outline=rgb("line2"), width=2)
        side = 290
        cv.d.line((x0 + side, y0, x0 + side, y0 + h), fill=rgb("line2"), width=2)
        my = y0 + 50
        for item, kind in menu:
            if kind == "sub" or kind == "subon":
                cv.text((x0 + 54, my), item, 17, "white" if kind == "subon" else "text3")
                if kind == "subon":
                    cv.dot(int(x0 + 62 + cv.width(item, 17)), my - 5, 3, "accent")
                my += 34
            else:
                cv.text((x0 + 32, my), item, 20, "white" if kind == "on" else ("text" if kind == "open" else "text2"))
                if kind == "on":
                    cv.dot(int(x0 + 40 + cv.width(item, 20)), my - 6, 3, "accent")
                my += 44
        cx = x0 + side + 50
        cv.text((cx, y0 + 64), "Groupes", 30, "text", weight="Light")
        tx = cx
        ty = y0 + 92
        for t in tabs:
            on = t == active
            w = cv.width(t, 18) + 40
            cv.text((tx + 20, ty + 26), t, 18, "white" if on else "text2")
            if on:
                cv.d.rectangle((tx + 12, ty + 38, tx + w - 12, ty + 41), fill=rgb("accent"))
            tx += w
        cv.hline(cx, x1 - 40, ty + 42, "line2")
        draw(cx, ty + 62, x1 - 40)

    def stub(x0, x1, y, title, rows):
        r = _Rows(cv, x0, x1, y)
        r.section(title, first=True)
        for row in rows:
            r.row(*row)
        return r.y

    menu_base = [("Éléments", None), ("Cadres d'unité", "open"), ("Général", "sub"), ("Joueur", "sub"),
                 ("Cible", "sub"), ("Groupes", "subon"), ("Barres d'action", None), ("Minicarte", None)]

    # A : un onglet par taille de groupe, et dedans tout (cadre, débuffs, soins) ; filtres à part
    def draw_a(cx, y, xr):
        cw = (xr - cx - 80) // 3
        stub(cx, cx + cw, y, "Barres", [("Largeur", None, _ui_slider, 0.5, "260"), ("Hauteur", None, _ui_slider, 0.4, "38"),
                                        ("Disposition", None, _ui_choice, ["Colonne", "Ligne"], "Colonne")])
        stub(cx + cw + 40, cx + 2 * cw + 40, y, "Débuffs", [("Montrer", None, _ui_switch, True),
                                                           ("Lesquels", None, _ui_choice, ["Importants", "Tous"], "Importants"),
                                                           ("Nombre", None, _ui_slider, 0.5, "3")])
        stub(cx + 2 * cw + 80, xr, y, "Soins et défensifs", [("Soins sur la durée", None, _ui_switch, True),
                                                            ("Défensifs", None, _ui_switch, True),
                                                            ("Nombre", None, _ui_slider, 0.5, "3")])
    panel(190, "A", "Un onglet par taille de groupe (recommandé)",
          "chaque taille a tous ses réglages sur une page : barres, débuffs, soins côte à côte ; les filtres, communs, "
          "dans leur onglet", menu_base, ["5 joueurs", "20 joueurs", "40 joueurs", "Filtres"], "5 joueurs", draw_a)

    # B : onglets par sujet, colonnes par taille
    def draw_b(cx, y, xr):
        cw = (xr - cx - 80) // 3
        for i, t in enumerate(["5 joueurs", "20 joueurs", "40 joueurs"]):
            x = cx + i * (cw + 40)
            stub(x, x + cw, y, t, [("Montrer", None, _ui_switch, True),
                                   ("Lesquels", None, _ui_choice, ["Importants", "Tous"], "Importants"),
                                   ("Nombre", None, _ui_slider, [0.5, 0.3, 0.3][i], ["3", "2", "2"][i])])
    panel(810, "B", "Un onglet par sujet",
          "onglets Barres, Débuffs, Soins, Filtres ; dans chacun, une colonne par taille de groupe (comme la page "
          "Débuffs d'aujourd'hui)", menu_base, ["Barres", "Débuffs", "Soins", "Filtres"], "Débuffs", draw_b)

    # C : deux niveaux
    def draw_c(cx, y, xr):
        sx = cx
        for t in ["Barres", "Débuffs", "Soins"]:
            on = t == "Débuffs"
            w = cv.width(t, 16) + 34
            cv.d.rectangle((sx, y - 6, sx + w, y + 28), fill=rgb("tile" if on else "bg"), outline=rgb("line2"), width=2)
            cv.text((sx + w / 2, y + 17), t, 16, "white" if on else "text2", anchor="ms")
            sx += w + 6
        cw = (xr - cx - 40) // 2
        stub(cx, cx + cw, y + 50, "Débuffs · 20 joueurs", [("Montrer", None, _ui_switch, True),
                                                            ("Lesquels", None, _ui_choice, ["Importants", "Tous"], "Importants")])
        stub(cx + cw + 40, xr, y + 50, "Icônes", [("Nombre", None, _ui_slider, 0.3, "2"),
                                                  ("Taille", None, _ui_slider, 0.4, "16")])
    panel(1430, "C", "Deux niveaux",
          "onglets 5, 20, 40 joueurs, Filtres ; sous l'onglet d'une taille, de petits boutons Barres, Débuffs, Soins",
          menu_base, ["5 joueurs", "20 joueurs", "40 joueurs", "Filtres"], "20 joueurs", draw_c, h=440)
    return cv.img


def _dur_doll(cv, x, y, k, state, legend=False):
    """Silhouette de durabilité d'HydreUI (proposée) : pièces à plat, coins arrondis ; grise si bonne, or si abîmée,
    rouge si cassée. state : { pièce: "ok" | "worn" | "broken" }. k : échelle."""
    col = {"ok": "#3a3c42", "worn": "gold", "broken": "loss"}
    def p(name, box, r=3):
        x0, y0, x1, y1 = box
        cv.rrect((x + x0 * k, y + y0 * k, x + x1 * k, y + y1 * k), r * k, col[state.get(name, "ok")])
    p("head", (26, 0, 42, 16), 5)
    p("shoulder", (12, 18, 24, 28), 4)
    p("shoulder", (44, 18, 56, 28), 4)
    p("chest", (25, 18, 43, 44), 3)
    p("wrist", (12, 30, 22, 44), 3)
    p("wrist", (46, 30, 56, 44), 3)
    p("hands", (11, 46, 22, 56), 4)
    p("hands", (46, 46, 57, 56), 4)
    p("waist", (25, 46, 43, 51), 2)
    p("legs", (25, 53, 33, 78), 3)
    p("legs", (35, 53, 43, 78), 3)
    p("feet", (22, 80, 33, 88), 3)
    p("feet", (35, 80, 46, 88), 3)
    p("main", (0, 8, 7, 58), 3)
    p("off", (61, 22, 72, 50), 4)
    p("ranged", (62, 56, 70, 84), 3)


def mockup_ui_durability():
    """HydreUI : durabilité (demande du joueur, 12/12/2026) : à la place du bonhomme du jeu (pièces jaunes ou
    rouges sous la minicarte), une version à nous, au style d'HydreUI."""
    W2, H2 = 1900, 1300
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · durabilité · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "À la place du bonhomme du jeu : montrée quand une pièce s'abîme, cachée quand tout va bien. "
            "Survol : chaque pièce et son %.", 17, "text2")
    state = {"chest": "worn", "hands": "broken", "legs": "worn", "main": "worn"}

    # A : silhouette à plat
    ax, ay = 80, 200
    cv.text((ax, ay), "A  silhouette à plat, à nos couleurs", 22, "text")
    bx, by = ax + 40, ay + 60
    cv.d.rectangle((bx, by, bx + 330, by + 360), fill=rgb("#111214"), outline=rgb("line2"), width=2)
    _dur_doll(cv, bx + 90, by + 40, 2.1, state)
    cv.text((bx + 165, by + 270), "12 %", 30, "loss", weight="Medium", anchor="ms")
    cv.text((bx + 165, by + 300), "pire pièce", 14, "text3", anchor="ms")
    # légende
    ly = by + 400
    for c, t in (("#3a3c42", "bonne"), ("gold", "abîmée (25 % ou moins)"), ("loss", "cassée (0 %)")):
        cv.rrect((ax + 40, ly - 14, ax + 58, ly + 2), 3, c)
        cv.text((ax + 70, ly), t, 16, "text2")
        ly += 30

    # B : liste compacte
    bx2, by2 = 620, 200
    cv.text((bx2, by2), "B  liste compacte : les pièces abîmées seulement", 22, "text")
    wx, wy, ww = bx2 + 40, by2 + 60, 360
    cv.d.rectangle((wx, wy, wx + ww, wy + 300), fill=rgb("#111214"), outline=rgb("line2"), width=2)
    cv.label((wx + 18, wy + 34), "Durabilité", 14)
    cv.text((wx + ww - 18, wy + 36), "12 %", 22, "loss", weight="Medium", anchor="rs")
    cv.rrect((wx + 18, wy + 52, wx + ww - 18, wy + 56), 2, "label")
    cv.rrect((wx + 18, wy + 52, wx + 18 + (ww - 36) * 0.64, wy + 56), 2, "gold")
    items = (("Gantelets de l'aube", "Q3", 0, "loss"), ("Plastron runique", "Q3", 14, "gold"),
             ("Jambières de fer noir", "Q2", 21, "gold"), ("Épée du veilleur", "Q4", 24, "gold"))
    iy = wy + 76
    for i, (name, q, pct, c) in enumerate(items):
        _bag_slot(cv, wx + 18, iy, 40, q=q, n=i + 2)
        cv.text((wx + 72, iy + 27), name, 17, "Q" + q[1] if False else "text")
        cv.text((wx + ww - 18, iy + 27), "%d %%" % pct, 18, c, weight="Medium", anchor="rs")
        iy += 54
    cv.text((wx, wy + 330), "en haut : la moyenne de l'équipement (barre) et la pire pièce", 15, "text3")

    # où : sous la minicarte (comme le jeu)
    mx = 1240
    cv.text((mx, by2), "Où : sous la minicarte, comme le jeu", 22, "text")
    _minimap(cv, mx + 60, by2 + 70, 300, "above", mail=False, queue=False)
    _dur_doll(cv, mx + 60, by2 + 70 + 300 + 30, 1.05, state)
    cv.text((mx + 150, by2 + 70 + 300 + 60), "A ici, petite (taille réglable) ;", 15, "text3")
    cv.text((mx + 150, by2 + 70 + 300 + 84), "se place au mode édition", 15, "text3")

    # réglages
    y = 790
    cv.hline(60, W2 - 60, y - 30, "line")
    r = _Rows(cv, 80, 900, y)
    r.section("Durabilité", first=True)
    r.row("Style", None, _ui_choice, ["Silhouette", "Liste"], "Silhouette")
    r.row("Montrer", None, _ui_choice, ["Pièce abîmée", "Toujours"], "Pièce abîmée")
    r.row("Abîmée à partir de", "pièce en or en dessous", _ui_slider, 0.25, "25 %")
    r.row("Taille", None, _ui_slider, 0.4, "100 %")
    r.row("Pourcentage", "la pire pièce, sous la silhouette", _ui_switch, True)

    # infobulle au survol
    tx, ty = 1000, y + 10
    cv.label((tx, ty), "Survol", 15)
    tw = 420
    cv.d.rectangle((tx, ty + 20, tx + tw, ty + 300), fill=rgb("#111214"), outline=rgb("label"), width=2)
    cv.text((tx + 18, ty + 56), "Durabilité · 64 %", 19, "text")
    rows = (("Mains", "Gantelets de l'aube", "0 %", "loss"), ("Torse", "Plastron runique", "14 %", "gold"),
            ("Jambes", "Jambières de fer noir", "21 %", "gold"), ("Main droite", "Épée du veilleur", "24 %", "gold"),
            ("Tête", "Heaume de fer noir", "88 %", "text2"))
    yy = ty + 92
    for slot, name, pct, c in rows:
        cv.text((tx + 18, yy), slot, 15, "text3")
        cv.text((tx + 130, yy), name, 16, "text")
        cv.text((tx + tw - 18, yy), pct, 16, c, anchor="rs")
        yy += 34
    cv.text((tx + 18, yy + 4), "Réparer chez un marchand qui répare", 14, "text3")

    cv.text((60, H2 - 30), "Couper l'élément : le bonhomme du jeu revient tel quel. Pièce cassée : ne compte plus pour "
            "les caractéristiques (règle du jeu, rappelée au survol).", 16, "text3")
    return cv.img


def mockup_ui_loot_window():
    """HydreUI : fenêtre de butin (demande du joueur, 13/12/2026) : à la place de celle du jeu (LootFrame), une
    fenêtre au style des sacs d'HydreUI ; clic sur une ligne : le jeu ramasse (LootSlot), comme sa fenêtre."""
    W2, H2 = 1900, 1330
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · fenêtre de butin · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "À la place de la fenêtre de butin du jeu, au style des sacs. Clic : ramasser ; Maj + clic : "
            "lien dans la discussion ; survol : l'infobulle de l'objet.", 17, "text2")
    loot = [("Q4", "Lame du gardien d'os", None, "lié quand ramassé"), ("Q3", "Anneau de la crypte", None, None),
            ("Q2", "Brassards de soie noire", None, None), ("Q1", "Tissu de soie", "7", None),
            ("Q0", "Os jauni", "3", None), ("quest", "Crâne de nécromancien", None, "objet de quête")]
    QCOL = {"Q4": "q4", "Q3": "q3", "Q2": "q2", "Q1": "q1", "Q0": "q0", "quest": "gold"}
    QHEX = {"q4": "#c6b8f5", "q3": "#9cc8f5", "q2": "#b9e4a0", "q1": "#d9dbe0", "q0": "#8e9097", "gold": "#f3d98b"}

    # A : liste
    ax, ay = 80, 200
    cv.text((ax, ay), "A  liste : icône, nom de la couleur de qualité, nombre", 22, "text")
    wx, wy, ww = ax + 20, ay + 50, 460
    rows_h = 52
    wh = 68 + 54 + len(loot) * rows_h + 70
    top = _ws_frame(cv, wx, wy, ww, wh, "Squelette rôdeur", "a", right_icons=(("Close32", 18),))
    # argent en tête
    y = top + 14
    cv.text((wx + 24, y + 26), "2", 19, "text")
    cv.coin(wx + 49, y + 20, 7, "gold")
    cv.text((wx + 66, y + 26), "37", 19, "text")
    cv.coin(wx + 100, y + 20, 7, "silver")
    cv.text((wx + 117, y + 26), "14", 19, "text")
    cv.coin(wx + 151, y + 20, 7, "copper")
    y += 46
    cv.hline(wx + 24, wx + ww - 24, y, "line")
    for i, (q, name, count, sub) in enumerate(loot):
        ry = y + 8 + i * rows_h
        if i == 1:
            cv.d.rectangle((wx + 2, ry - 4, wx + ww - 2, ry + rows_h - 8), fill=rgb("#222326"))
        _bag_slot(cv, wx + 24, ry, 40, q=q if q != "quest" else None, quest=q == "quest", count=count, n=i)
        col = QHEX[QCOL[q]]
        if sub:
            cv.text((wx + 80, ry + 18), name, 18, col)
            cv.text((wx + 80, ry + 38), sub, 14, "text3")
        else:
            cv.text((wx + 80, ry + 27), name, 18, col)
    by = wy + wh - 52
    cv.hline(wx + 2, wx + ww - 2, by - 14, "line2")
    cv.rrect((wx + ww - 170, by, wx + ww - 24, by + 36), 6, "accent")
    cv.text((wx + ww - 97, by + 25), "Tout prendre", 17, "#101113", anchor="ms")
    cv.text((wx + 24, by + 25), "6 objets", 16, "text3")
    cv.text((wx, wy + wh + 30), "ligne survolée : fond plus clair ; pleine largeur cliquable", 15, "text3")

    # B : grille compacte
    bx, byy = 700, 200
    cv.text((bx, byy), "B  grille : cases seules, nom au survol", 22, "text")
    gx, gy, gw = bx + 20, byy + 50, 400
    gh = 68 + 46 + 2 * 60 + 70
    top = _ws_frame(cv, gx, gy, gw, gh, "Squelette rôdeur", "a", right_icons=(("Close32", 18),))
    y = top + 14
    cv.text((gx + 24, y + 26), "2", 19, "text")
    cv.coin(gx + 49, y + 20, 7, "gold")
    cv.text((gx + 66, y + 26), "37", 19, "text")
    cv.coin(gx + 100, y + 20, 7, "silver")
    cv.text((gx + 117, y + 26), "14", 19, "text")
    cv.coin(gx + 151, y + 20, 7, "copper")
    y += 46
    for i, (q, name, count, sub) in enumerate(loot):
        cx_ = gx + 24 + (i % 5) * 56
        cy_ = y + 10 + (i // 5) * 56
        _bag_slot(cv, cx_, cy_, 48, q=q if q != "quest" else None, quest=q == "quest", count=count, n=i)
    by = gy + gh - 52
    cv.hline(gx + 2, gx + gw - 2, by - 14, "line2")
    cv.rrect((gx + gw - 170, by, gx + gw - 24, by + 36), 6, "accent")
    cv.text((gx + gw - 97, by + 25), "Tout prendre", 17, "#101113", anchor="ms")

    # où
    ox = 1260
    cv.text((ox, 200), "Où", 22, "text")
    cv.text((ox, 250), "Au curseur : la fenêtre s'ouvre sous la souris", 18, "text")
    cv.text((ox, 276), "(le premier objet sous le pointeur, comme le jeu)", 15, "text3")
    cv.text((ox, 326), "ou à une place fixe, réglée au mode édition", 18, "text")
    cv.text((ox, 400), "Ramassage automatique du jeu : inchangé", 18, "text")
    cv.text((ox, 426), "(la fenêtre ne s'ouvre pas, ou se ferme aussitôt)", 15, "text3")
    cv.text((ox, 476), "Sac plein : la ligne reste, rouge un instant", 18, "text")
    cv.text((ox, 526), "Butin de groupe (seuil) : la ligne garde son nom ;", 18, "text")
    cv.text((ox, 552), "le jet se fait dans la liste des jets de butin", 15, "text3")

    # réglages
    y = 900
    cv.hline(60, W2 - 60, y - 30, "line")
    r = _Rows(cv, 80, 900, y)
    r.section("Fenêtre de butin", first=True)
    r.row("Style", None, _ui_choice, ["Liste", "Grille"], "Liste")
    r.row("Place", None, _ui_choice, ["Au curseur", "Fixe"], "Au curseur")
    r.row("Taille des icônes", None, _ui_slider, 0.4, "40")
    r.row("Fond", "opacité", _ui_slider, 0.9, "95 %")
    r2 = _Rows(cv, 1000, W2 - 80, y)
    r2.section("Ramasser", first=True)
    r2.row("Bouton « Tout prendre »", None, _ui_switch, True)
    r2.row("Objets gris", "en dernier, plus pâles", _ui_switch, True)

    cv.text((60, H2 - 30), "Couper l'élément : la fenêtre du jeu revient telle quelle. Rien n'est ramassé sans ton clic.",
            16, "text3")
    return cv.img


def _coins(cv, x, y, parts, size=16, color="text"):
    """Montant en pièces : parts = [(valeur, "gold"|"silver"|"copper"), ...] ; rend la largeur."""
    x0 = x
    for v, kind in parts:
        cv.text((x, y), str(v), size, color)
        x += cv.width(str(v), size) + 4
        cv.coin(x + 6, y - size * 0.35, int(size * 0.38), kind)
        x += 18
    return x - x0


def mockup_ui_merchant():
    """HydreUI : fenêtre des marchands (demande du joueur, 13/12/2026) : à la place de celle du jeu (MerchantFrame),
    au style des sacs ; même place et même largeur, pour que les panneaux d'Hydre restent collés à côté."""
    W2, H2 = 1900, 1300
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · fenêtre des marchands · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "À la place de celle du jeu, au même endroit et de la même largeur (le panneau Marchand d'Hydre "
            "reste collé à droite). Clic droit : acheter ; Maj + clic droit : combien ; survol : l'infobulle.", 17,
            "text2")
    goods = [("Q1", "Pain de seigle", [(4, "silver")], "x5", None), ("Q1", "Eau de source", [(4, "silver")], "x5", None),
             ("Q1", "Flèche aiguisée", [(1, "copper")], "x200", None),
             ("Q2", "Cape du veilleur", [(1, "gold"), (25, "silver")], None, None),
             ("Q1", "Fil grossier", [(10, "copper")], None, None),
             ("Q1", "Fiole vide", [(4, "copper")], None, None),
             ("Q2", "Bâton de l'apprenti", [(3, "gold"), (10, "silver")], None, "cher"),
             ("Q1", "Bottes en cuir", [(52, "silver")], None, "unusable"),
             ("Q1", "Pierre à aiguiser", [(8, "silver")], "3 en stock", None),
             ("Q1", "Sel de mer", [(1, "silver")], None, None)]
    QHEX = {"Q2": "#b9e4a0", "Q1": "#d9dbe0"}

    def window(x, y, w, h, tab):
        top = _ws_frame(cv, x, y, w, h, "Vieux Gerold · fournitures", "a", right_icons=(("Close32", 18),))
        # onglets
        tx = x + 24
        for t in ("Acheter", "Racheter"):
            on = t == tab
            cv.text((tx, top + 34), t, 18, "white" if on else "text2")
            if on:
                cv.d.rectangle((tx, top + 44, tx + cv.width(t, 18), top + 46), fill=rgb("accent"))
            tx += cv.width(t, 18) + 34
        cv.hline(x + 2, x + w - 2, top + 54, "line2")
        return top + 54

    def footer(x, y, w, h):
        fy = y + h - 60
        cv.hline(x + 2, x + w - 2, fy, "line2")
        _coins(cv, x + 24, fy + 38, [(12, "gold"), (48, "silver"), (6, "copper")], 17)
        # réparer : icône fine + coût
        bx = x + w - 24
        cv.d.rectangle((bx - 200, fy + 14, bx, fy + 48), outline=rgb("accent"), width=2)
        cv.text((bx - 100, fy + 38), "Réparer · 1", 16, "accent", anchor="ms")
        cv.coin(bx - 38, fy + 32, 6, "gold")

    def item_box(x, y, s, q, n, red=False):
        _bag_slot(cv, x, y, s, q=q if q != "Q1" else None, n=n)
        if red:
            cv.rrect((x + 2, y + 2, x + s - 2, y + s - 2), 0, "#f19a9a", alpha=90)

    # A : liste en deux colonnes
    ax, ay, aw = 80, 200, 700
    cv.text((ax, ay), "A  liste en deux colonnes (comme le jeu), qui défile", 22, "text")
    wy, wh = ay + 40, 740
    top = window(ax, wy, aw, wh, "Acheter")
    colw = (aw - 48 - 20) // 2
    for i, (q, name, price, extra, state) in enumerate(goods):
        cx_ = ax + 24 + (i % 2) * (colw + 20)
        cy_ = top + 18 + (i // 2) * 104
        item_box(cx_, cy_, 48, q, i, red=state == "unusable")
        ncol = "loss" if state == "unusable" else QHEX[q]
        cv.text((cx_ + 62, cy_ + 18), name, 17, ncol)
        pc = "loss" if state == "cher" else "text"
        w_ = _coins(cv, cx_ + 62, cy_ + 44, price, 16, pc)
        if extra:
            cv.text((cx_ + 62 + w_ + 8, cy_ + 44), extra, 14, "text3")
        cv.hline(cx_, cx_ + colw, cy_ + 82, "line")
    # barre de défilement fine
    cv.rrect((ax + aw - 10, top + 14, ax + aw - 7, top + 300), 2, "label")
    footer(ax, wy, aw, wh)

    # B : grille de cases, prix dessous
    bx, by = 900, 200
    cv.text((bx, by), "B  grille : cases carrées, prix dessous, nom au survol", 22, "text")
    bw = 700
    bh = 68 + 54 + 20 + 2 * 116 + 80
    top = window(bx, wy, bw, bh, "Acheter")
    per, s, cw, ch = 6, 64, 108, 116
    for i, (q, name, price, extra, state) in enumerate(goods):
        cx_ = bx + 24 + (i % per) * cw
        cy_ = top + 20 + (i // per) * ch
        item_box(cx_ + (cw - 20 - s) // 2, cy_, s, q, i, red=state == "unusable")
        if extra and extra.startswith("x"):
            cv.text((cx_ + (cw - 20 - s) // 2 + s - 5, cy_ + s - 6), extra[1:], 15, "white", weight="Medium",
                    anchor="rs")
        pc = "loss" if state == "cher" else "text"
        pw = sum(cv.width(str(v), 14) + 22 for v, _ in price)
        _coins(cv, cx_ + (cw - 20 - pw) // 2, cy_ + s + 26, price, 14, pc)
    footer(bx, wy, bw, bh)
    cv.text((bx, wy + bh + 30), "la fenêtre prend la hauteur des objets du marchand (défile au-delà)", 15, "text3")

    # légende
    ly = wy + wh + 50
    leg = [("Prix", "en pièces ; trop cher : en rouge"), ("Inutilisable", "case et nom en rouge pâle (comme le jeu)"),
           ("Par lot", "x5 : vendu par 5 ; « 3 en stock » : quantité limitée"),
           ("Racheter", "second onglet : tes ventes récentes, même présentation"),
           ("Bas", "ton or, « Réparer » (coût de tout l'équipement ; survol : le détail)")]
    for k, v in leg:
        cv.label((80, ly), k, 13)
        cv.text((260, ly), v, 16, "text")
        ly += 36

    cv.text((60, H2 - 30), "Rien de neuf : tout ce que fait la fenêtre du jeu, à nos couleurs. La vente et le "
            "réassort restent au module Marchand d'Hydre. Couper l'élément : /reload, la fenêtre du jeu revient.", 16,
            "text3")
    return cv.img


def _worldmap(cv, x, y, w, h):
    """Fond de la carte du monde (maquette) : terrain, quelques repères, la flèche du joueur."""
    cv.img.paste(_terrain(w, h), (x, y))
    for px, py, col in ((0.32, 0.3, "gold"), (0.7, 0.24, "gold"), (0.55, 0.62, "gold"), (0.22, 0.7, "SHAMAN")):
        cv.dot(int(x + w * px), int(y + h * py), 6, col)
    cx, cy = x + w * 0.45, y + h * 0.52
    cv.shape((cx - 12, cy - 14, cx + 13, cy + 15),
             lambda d, ww, hh: d.polygon([(ww / 2, 0), (ww, hh), (ww / 2, hh * 0.72), (0, hh)], fill=255), "white")
    cv.text((x + w * 0.62, y + h * 0.4), "Comté-du-Lac", 16, "white", anchor="ms")
    cv.text((x + w * 0.3, y + h * 0.8), "Mine de Fargodeep", 14, "white", anchor="ms")


def mockup_ui_worldmap():
    """HydreUI : carte du monde (demande du joueur, 13/12/2026), rangée dans « Habillage » : la carte du jeu (WorldMapFrame)
    habillée au style d'HydreUI ; la carte elle-même, ses repères et ses boutons restent ceux du jeu."""
    W2, H2 = 1900, 1360
    cv = _ui_canvas(W2, H2)
    cv.label((60, 56), "HydreUI · carte du monde · à valider")
    cv.hline(60, W2 - 60, 74)
    cv.text((60, 124), "La carte du jeu habillée : cadre sombre fin, en-tête en petites capitales, coordonnées. Les "
            "repères, les quêtes et le clic droit (revenir en arrière) restent ceux du jeu.", 17, "text2")

    # A : fenêtre habillée
    ax, ay = 80, 200
    cv.text((ax, ay), "A  fenêtre : en-tête, chemin, coordonnées en bas", 22, "text")
    wx, wy, ww, wh = ax, ay + 40, 820, 620
    cv.d.rectangle((wx, wy, wx + ww, wy + wh), fill=rgb("bg"), outline=rgb("line2"), width=2)
    cv.label((wx + 24, wy + 41), "Forêt d'Elwynn", 15)
    # chemin cliquable (le jeu : menus de navigation)
    cv.text((wx + 330, wy + 42), "Azeroth  ›  Royaumes de l'Est  ›  Elwynn",
            15, "text3")
    for i, (name, size) in enumerate((("Close32", 18), ("Move32", 18))):
        cv.icon(name, int(wx + ww - 32 - i * 40 - size / 2), int(wy + 34 - size / 2), size, "accent")
    cv.hline(wx + 2, wx + ww - 2, wy + 68, "line2")
    mx, my, mw, mh = wx + 2, wy + 70, ww - 4, wh - 70 - 46
    _worldmap(cv, mx, my, mw, mh)
    cv.hline(wx + 2, wx + ww - 2, wy + wh - 46, "line2")
    fy = wy + wh - 16
    cv.label((wx + 24, fy), "Toi", 13)
    cv.text((wx + 70, fy), "42.6 · 65.3", 16, "text")
    cv.label((wx + 200, fy), "Souris", 13)
    cv.text((wx + 280, fy), "51.2 · 30.8", 16, "text")
    cv.text((wx + ww - 24, fy), "niv. 10 à 20", 15, "text3", anchor="rs")

    # B : carte seule
    bx, by = 980, 200
    cv.text((bx, by), "B  carte seule : liseré fin, textes posés sur la carte", 22, "text")
    bw, bh = 820, 620
    cv.d.rectangle((bx - 2, by + 38, bx + bw + 2, by + 40 + bh + 2), fill=rgb("line2"))
    _worldmap(cv, bx, by + 40, bw, bh)
    cv.rrect((bx + 12, by + 52, bx + 330, by + 96), 6, "#060607", alpha=170)
    cv.label((bx + 26, by + 81), "Forêt d'Elwynn", 15, color="text")
    cv.text((bx + 230, by + 81), "niv. 10 à 20", 13, "text3")
    cv.rrect((bx + bw - 52, by + 52, bx + bw - 12, by + 92), 6, "#060607", alpha=170)
    cv.icon("Close32", bx + bw - 41, by + 62, 18, "accent")
    cv.rrect((bx + bw - 270, by + 40 + bh - 46, bx + bw - 12, by + 40 + bh - 12), 6, "#060607", alpha=170)
    cv.text((bx + bw - 24, by + 40 + bh - 22), "toi 42.6 · 65.3   souris 51.2 · 30.8", 15, "text", anchor="rs")
    cv.text((bx, by + bh + 74), "chemin (Azeroth › ...) : au survol de l'en-tête", 15, "text3")

    # réglages
    y = 960
    cv.hline(60, W2 - 60, y - 30, "line")
    r = _Rows(cv, 80, 900, y)
    r.section("Carte du monde", first=True)
    r.row("Montrer", None, _ui_switch, True)
    r.row("Taille", "la carte du jeu en fenêtre", _ui_slider, 0.5, "80 %")
    r.row("Coordonnées", "toi et la souris", _ui_switch, True)
    r2 = _Rows(cv, 1000, W2 - 80, y)
    r2.section("Quand tu bouges", first=True)
    r2.row("Plus transparente", "on voit le jeu à travers", _ui_switch, True)
    r2.row("Opacité", "en mouvement", _ui_slider, 0.5, "50 %")

    cv.text((60, H2 - 30), "Se place et se règle au mode édition. Couper l'élément : /reload, la carte du jeu revient "
            "telle quelle.", 16, "text3")
    return cv.img


def main() -> int:
    for name, fn in (("maquette-modules.png", mockup_modules), ("maquette-reglages.png", mockup_settings),
                     ("maquette-personnages.png", mockup_characters), ("maquette-tresor.png", mockup_treasure),
                     ("maquette-inventaire.png", mockup_inventory),
                     ("maquette-inventaire-pastilles.png", mockup_inventory_pills),
                     ("maquette-progression-talents.png", mockup_progression),
                     ("maquette-progression-maitre.png", mockup_trainer),
                     ("maquette-progression-maitre-panneau.png", mockup_trainer_panel),
                     ("maquette-progression-barres.png", mockup_trainer_bars),
                     ("maquette-progression-xp.png", mockup_xp),
                     ("maquette-progression-xp-compte.png", mockup_xp_account),
                     ("maquette-progression-demons.png", mockup_demons),
                     ("maquette-progression-dressage.png", mockup_beast),
                     ("maquette-metiers.png", mockup_professions),
                     ("maquette-metiers-fabricables.png", lambda: mockup_professions("craft")),
                     ("maquette-metiers-monter.png", mockup_profession_panel),
                     ("maquette-metiers-achats.png", mockup_shopping_panel),
                     ("maquette-metiers-recolte.png", mockup_gather),
                     ("maquette-menu-icones.png", mockup_menu_icons),
                     ("maquette-desenchanter.png", mockup_disenchant),
                     ("maquette-desenchanter-compact.png", mockup_disenchant_compact),
                     ("maquette-repaire.png", mockup_repaire),
                     ("maquette-repaire-ranger.png", mockup_stash),
                     ("maquette-repaire-recevoir.png", mockup_receive),
                     ("maquette-repaire-courrier.png", mockup_mail),
                     ("maquette-quetes.png", mockup_quests_a),
                     ("maquette-quetes-b.png", mockup_quests_b),
                     ("maquette-chaque-jour.png", mockup_daily_a),
                     ("maquette-chaque-jour-b.png", mockup_daily_b),
                     ("maquette-client.png", mockup_client),
                     ("maquette-client-questiedb.png", mockup_client_questie),
                     ("maquette-site.png", mockup_site_a),
                     ("maquette-site-b.png", mockup_site_b),
                     ("maquette-infobulles.png", mockup_tooltips),
                     ("maquette-metiers-recuperer.png", mockup_fetch_a),
                     ("maquette-metiers-trajet.png", mockup_fetch_route),
                     ("maquette-metiers-relever.png", mockup_fetch_inbox),
                     ("maquette-rangement-roles.png", mockup_bank_roles),
                     ("maquette-inventaire-destination.png", mockup_inventory_dest),
                     ("maquette-rangement-hv.png", mockup_hv_panel),
                     ("maquette-rangement-trajet.png", mockup_account_route),
                     ("maquette-progression-barre-xp.png", mockup_xp_bar),
                     ("maquette-progression-barre-xp-jeu.png", mockup_xp_bar_game),
                     ("maquette-mode-edition.png", mockup_edit_mode),
                     ("maquette-progression-talents-panneau.png", mockup_talents_panel),
                     ("maquette-micro-menu.png", mockup_micro_menu),
                     ("maquette-micro-menu-reglages.png", mockup_micro_menu_settings),
                     ("maquette-micro-menu-hydreui.png", mockup_micro_hydreui),
                     ("maquette-buffs-bouton-style.png", mockup_buff_button_style),
                     ("maquette-fenetres-parchemin.png", mockup_window_parchment),
                     ("maquette-fenetre-principale-parchemin.png", mockup_main_parchment),
                     ("maquette-client-parchemin.png", mockup_client_parchment),
                     ("maquette-micro-menu-parchemin.png", mockup_micro_menu_parchment),
                     ("maquette-mode-edition-test.png", mockup_edit_test),
                     ("maquette-progression-barre-xp-parchemin.png", mockup_xp_bar_parchment),
                     ("maquette-icones-rongees.png", mockup_icons_grunge),
                     ("maquette-reparations.png", mockup_repairs), ("maquette-metiers-hv.png", mockup_ah_list),
                     ("maquette-bandeau-composants.png", mockup_header_components), ("maquette-bandeau-rappels.png", mockup_header_reminders), ("maquette-sacs-artisanat.png", mockup_bag_crafting), ("maquette-objets-a-ouvrir.png", mockup_open_items), ("maquette-consommables.png", mockup_consumables), ("maquette-courrier-carnet.png", mockup_mail_book), ("maquette-mode-peche.png", mockup_fishing), ("maquette-desenchanter-valeur.png", mockup_disenchant_value),
                     ("maquette-micro-menu-lfg.png", mockup_micro_lfg_icon),
                     ("maquette-micro-menu-heritage.png", mockup_micro_heritage_icon),
                     ("maquette-micro-menu-curator.png", mockup_micro_curator_icon),
                     ("maquette-fenetres-style.png", mockup_window_style),
                     ("maquette-rangement-or.png", mockup_gold),
                     ("maquette-rangement-or-courrier.png", mockup_gold_mail),
                     ("maquette-rangement-or-besoins.png", mockup_gold_needs),
                     ("maquette-tresor-centralise.png", mockup_treasure_gold),
                     ("maquette-rangement-or-niveau-a.png", mockup_gold_levels_a),
                     ("maquette-rangement-or-niveau-b.png", mockup_gold_levels_b),
                     ("maquette-mode-edition-pixel.png", mockup_edit_nudge),
                     ("maquette-marchand-reassort.png", mockup_merchant_restock),
                     ("maquette-marchand-vente.png", mockup_merchant_sell),
                     ("maquette-marchand-panneau.png", mockup_merchant_panel),
                     ("maquette-liste-a-vendre.png", mockup_sell_list),
                     ("maquette-macros.png", mockup_macros),
                     ("maquette-macros-plusieurs.png", lambda: mockup_macros(multi=True)),
                     ("maquette-macros-ameliorer.png", mockup_macros_improve),
                     ("maquette-macros-garder-a.png", lambda: mockup_macros(library="a")),
                     ("maquette-macros-garder-b.png", lambda: mockup_macros(library="b")),
                     ("maquette-rangement-journal.png", mockup_mail_log),
                     ("maquette-curseur.png", mockup_cursor_ring),
                     ("maquette-curseur-trainee.png", mockup_cursor_trails),
                     ("maquette-lfg.png", mockup_lfg),
                     ("maquette-buffs.png", mockup_buffs),
                     ("maquette-buffs-paladin.png", lambda: mockup_buffs(True)),
                     ("maquette-buffs-repartir.png", lambda: mockup_buffs(True, True)),
                     ("maquette-buffs-allies.png", lambda: mockup_buffs(allies=True)),
                     ("maquette-buffs-croises.png", lambda: mockup_buffs(allies=True, around=True)),
                     ("maquette-buffs-merci.png", lambda: mockup_buffs(allies=True, around=True, thanks=True)),
                     ("maquette-buffs-chaman.png",
                      lambda: mockup_buffs(around=True, thanks=True, shaman=True)),
                     ("maquette-progression-talents-curseur.png", lambda: mockup_progression(timeline=True)),
                     ("maquette-lfg-nouveau.png", lambda: mockup_lfg(flash=True)),
                     ("maquette-lfg-groupe.png", mockup_lfg_group),
                     ("maquette-lfg-inscrire.png", lambda: mockup_lfg_group(listing="off")),
                     ("maquette-lfg-inscrit.png", lambda: mockup_lfg_group(listing="on")),
                     ("maquette-lfg-candidats.png", mockup_lfg_applicants),
                     ("maquette-lfg-messages.png", mockup_lfg_whispers),
                     ("maquette-ui-cadres-sous-rubriques.png", mockup_ui_subs_nav),
                     ("maquette-ui-cadres-sous-pages.png", mockup_ui_subs_pages),
                     ("maquette-ui-cible-rang.png", mockup_ui_rank),
                     ("maquette-ui-contour.png", mockup_ui_outline),
                     ("maquette-ui-mode-edition.png", mockup_ui_edit),
                     ("maquette-ui-ressource-texte.png", mockup_ui_resource_text),
                     ("maquette-ui-icones-groupe.png", mockup_ui_group_icons),
                     ("maquette-ui-menace.png", mockup_ui_threat),
                     ("maquette-ui-etats.png", mockup_ui_states),
                     ("maquette-ui-effets.png", mockup_ui_auras),
                     ("maquette-ui-mode-test.png", mockup_ui_edit_test),
                     ("maquette-ui-minicarte.png", mockup_ui_minimap), ("maquette-ui-infobulles.png", mockup_ui_tooltips),
                     ("maquette-ui-barres-action.png", mockup_ui_actionbars),
                     ("maquette-ui-plaques.png", mockup_ui_nameplates),
                     ("maquette-ui-plaques-3.png", mockup_ui_nameplates3),
                     ("maquette-ui-sacs.png", mockup_ui_bags),
                     ("maquette-ui-discussion.png", mockup_ui_chat),
                     ("maquette-ui-discussion-suite.png", mockup_ui_chat_more),
                     ("maquette-ui-suivi-quetes.png", mockup_ui_quest_tracker),
                     ("maquette-ui-butin.png", mockup_ui_loot),
                     ("maquette-ui-groupe.png", mockup_ui_group),
                     ("maquette-ui-groupe-debuffs.png", mockup_ui_group_debuffs),
                     ("maquette-ui-groupe-soins.png", mockup_ui_group_hots),
                     ("maquette-ui-groupe-filtres.png", mockup_ui_group_filters),
                     ("maquette-ui-groupes-onglets.png", mockup_ui_group_tabs),
                     ("maquette-ui-durabilite.png", mockup_ui_durability),
                     ("maquette-ui-fenetre-butin.png", mockup_ui_loot_window),
                     ("maquette-ui-marchand.png", mockup_ui_merchant),
                     ("maquette-ui-carte.png", mockup_ui_worldmap)):
        # noms donnés en arguments : seulement ces maquettes (ex. make_mockups.py ui-cadres-sous)
        if sys.argv[1:] and not any(a in name for a in sys.argv[1:]):
            continue
        fn().save(DOCS / name)
        print(DOCS / name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
