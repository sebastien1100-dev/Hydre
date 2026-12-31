"""Génère les textures du jeu (TGA 32 bits) à partir des SVG de docs/ et de formes simples.

Usage : python tools/make_textures.py [--preview DOSSIER]
  --preview : écrit aussi une copie PNG de chaque texture (pour les regarder hors du jeu).

Le SVG est lu par un petit lecteur maison qui ne connaît que ce dont le logo a besoin :
rect (rx), circle, path avec M L C Q Z en coordonnées absolues, fill, stroke, stroke-width,
stroke-linecap round. Dépend seulement de Pillow.
"""
import argparse
import math
import random
import re
import struct
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

REPO = Path(__file__).resolve().parent.parent
DOCS = REPO / "docs"
OUT = REPO / "Hydre" / "Media" / "Textures"
# HydreUI (second addon du dépôt, indépendant d'Hydre) a sa propre copie des textures dont sa fenêtre a besoin.
UI_OUT = REPO / "HydreUI" / "Media" / "Textures"
UI_SHARED = ("Dot32", "Pill64", "Check32", "Dash32", "Close32", "Reload32", "LogoTint64", "RoundMask64", "Glow128", "Puzzle32", "Gear32",
             "Move32", "Ring64", "Neck16", "NeckBase64", "Head64", "Grid32", "Magnet32", "Nudge32",  # mode édition (HydreUI 0.10.0)
             "RoleTank32", "RoleHeal32", "RoleDps32",  # rôle du groupe (cadres d'unité, HydreUI 0.12.0)
             "MicroMail32", "Search32",  # minicarte : courrier, suivi (HydreUI 0.16.0)
             "Coin64", "MicroTidy32")  # sacs : argent (HydreUI 0.24.0), trier (0.24.1)
SS = 8  # suréchantillonnage : dessin à 8x puis réduction (bords lisses)


# --------------------------------------------------------------------------- TGA
def save_tga(img: Image.Image, path: Path) -> None:
    """TGA non compressé, 32 bits, origine en haut à gauche (lu tel quel par WoW)."""
    img = img.convert("RGBA")
    w, h = img.size
    assert w & (w - 1) == 0 and h & (h - 1) == 0, "WoW veut des côtés en puissance de 2"
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x28)
    r, g, b, a = img.split()
    data = Image.merge("RGBA", (b, g, r, a)).tobytes()
    path.write_bytes(header + data)


def downscale(img: Image.Image, size: int) -> Image.Image:
    """Réduction en moyenne de surface, alpha prémultiplié (pas de franges sombres)."""
    return img.convert("RGBa").resize((size, size), Image.BOX).convert("RGBA")


# --------------------------------------------------------------------------- SVG
def parse_color(value):
    if not value or value == "none":
        return None
    value = value.strip()
    if re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        return tuple(int(value[i:i + 2], 16) for i in (1, 3, 5))
    raise ValueError(f"couleur non gérée : {value}")


def cubic(p0, p1, p2, p3, steps=48):
    for i in range(1, steps + 1):
        t = i / steps
        u = 1 - t
        yield (u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0],
               u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1])


def quad(p0, p1, p2, steps=32):
    for i in range(1, steps + 1):
        t = i / steps
        u = 1 - t
        yield (u * u * p0[0] + 2 * u * t * p1[0] + t * t * p2[0],
               u * u * p0[1] + 2 * u * t * p1[1] + t * t * p2[1])


def flatten_path(d: str):
    """Renvoie une liste de sous-chemins : (points, fermé)."""
    tokens = re.findall(r"[MLCQZ]|-?\d*\.?\d+(?:e-?\d+)?", d)
    subpaths, pts, closed = [], [], False
    i, cmd, cur = 0, None, (0.0, 0.0)

    def num():
        nonlocal i
        v = float(tokens[i])
        i += 1
        return v

    while i < len(tokens):
        if re.fullmatch(r"[MLCQZ]", tokens[i]):
            cmd = tokens[i]
            i += 1
        if cmd == "M":
            if pts:
                subpaths.append((pts, closed))
            cur = (num(), num())
            pts, closed = [cur], False
            cmd = "L"
        elif cmd == "L":
            cur = (num(), num())
            pts.append(cur)
        elif cmd == "C":
            p1, p2, p3 = (num(), num()), (num(), num()), (num(), num())
            pts.extend(cubic(cur, p1, p2, p3))
            cur = p3
        elif cmd == "Q":
            p1, p2 = (num(), num()), (num(), num())
            pts.extend(quad(cur, p1, p2))
            cur = p2
        elif cmd == "Z":
            closed = True
        else:
            raise ValueError(f"commande de chemin non gérée : {cmd}")
    if pts:
        subpaths.append((pts, closed))
    return subpaths


def render_svg(path: Path, size: int, skip_rect: bool = False) -> Image.Image:
    root = ET.parse(path).getroot()
    vb = [float(v) for v in root.get("viewBox").split()]
    big = size * SS
    k = big / vb[2]

    def P(x, y):
        return ((x - vb[0]) * k, (y - vb[1]) * k)

    canvas = Image.new("RGBA", (big, big), (0, 0, 0, 0))

    def paint(color, draw_mask):
        mask = Image.new("L", (big, big), 0)
        draw_mask(ImageDraw.Draw(mask))
        layer = Image.new("RGBA", (big, big), color + (255,))
        layer.putalpha(mask)
        canvas.alpha_composite(layer)

    for el in root:
        tag = el.tag.split("}")[-1]
        fill = parse_color(el.get("fill", "#000000"))
        stroke = parse_color(el.get("stroke"))
        sw = float(el.get("stroke-width", 1)) * k

        if tag == "rect":
            if skip_rect:
                continue
            x, y, w, h = (float(el.get(a)) for a in ("x", "y", "width", "height"))
            rx = float(el.get("rx", 0)) * k
            (x0, y0), (x1, y1) = P(x, y), P(x + w, y + h)
            if stroke:
                paint(stroke, lambda d: d.rounded_rectangle(
                    (x0 - sw / 2, y0 - sw / 2, x1 + sw / 2, y1 + sw / 2), rx + sw / 2, fill=255))
                if fill:
                    paint(fill, lambda d: d.rounded_rectangle(
                        (x0 + sw / 2, y0 + sw / 2, x1 - sw / 2, y1 - sw / 2), max(rx - sw / 2, 0), fill=255))
            elif fill:
                paint(fill, lambda d: d.rounded_rectangle((x0, y0, x1, y1), rx, fill=255))

        elif tag == "circle":
            cx, cy = P(float(el.get("cx")), float(el.get("cy")))
            r = float(el.get("r")) * k
            if fill:
                paint(fill, lambda d: d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255))

        elif tag == "path":
            subpaths = [([P(*p) for p in pts], closed) for pts, closed in flatten_path(el.get("d"))]
            if fill:
                def draw_fill(d, sp=subpaths):
                    for pts, _ in sp:
                        d.polygon(pts, fill=255)
                paint(fill, draw_fill)
            if stroke:
                round_cap = el.get("stroke-linecap") == "round"

                def draw_stroke(d, sp=subpaths):
                    for pts, closed in sp:
                        line = pts + [pts[0]] if closed else pts
                        d.line(line, fill=255, width=max(1, round(sw)), joint="curve")
                        if round_cap and not closed:
                            for (px, py) in (line[0], line[-1]):
                                d.ellipse((px - sw / 2, py - sw / 2, px + sw / 2, py + sw / 2), fill=255)
                paint(stroke, draw_stroke)
        else:
            raise ValueError(f"élément SVG non géré : {tag}")

    return downscale(canvas, size)


# --------------------------------------------------------------------------- formes blanches
# Blanches sur fond transparent : le jeu les teinte (SetVertexColor).
def whiten(img: Image.Image) -> Image.Image:
    """Même forme, en blanc (la transparence est gardée) : à teinter en jeu."""
    out = Image.new("RGBA", img.size, (255, 255, 255, 255))
    out.putalpha(img.convert("RGBA").getchannel("A"))
    return out


def white_shape(size: int, draw_fn) -> Image.Image:
    big = size * SS
    mask = Image.new("L", (big, big), 0)
    draw_fn(ImageDraw.Draw(mask), big)
    img = Image.new("RGBA", (big, big), (255, 255, 255, 255))
    img.putalpha(mask)
    return downscale(img, size)


ICON_RADIUS = 0.19  # rayon des coins (part du côté), comme les icônes de la maquette


def round_mask(size):
    return white_shape(size, lambda d, b: d.rounded_rectangle((0, 0, b - 1, b - 1), b * ICON_RADIUS, fill=255))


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


def grunge_rect(w, h, seed=7, inset=9, amp=1.3):
    """Masque « bords rongés » en rectangle (barre du micro-menu d'un seul bloc, 0.7.131 ; même idée que
    grunge_mask, plus déchiré) : bords qui ondulent, morsures, coups de pinceau qui dépassent, taches près du bord."""
    rnd = random.Random(seed)
    m = Image.new("L", (w, h), 0)
    px = m.load()
    top, bot = _walk(rnd, w, amp), _walk(rnd, w, amp)
    lef, rig = _walk(rnd, h, amp), _walk(rnd, h, amp)
    fine = [[abs(rnd.gauss(0, 1.3)) for _ in range(max(w, h))] for _ in range(4)]
    for y in range(h):
        for x in range(w):
            if (inset + abs(lef[y]) + fine[0][y] < x < w - inset - abs(rig[y]) - fine[1][y]
                    and inset + abs(top[x]) + fine[2][x] < y < h - inset - abs(bot[x]) - fine[3][x]):
                px[x, y] = 255
    d = ImageDraw.Draw(m)
    per = 2 * (w + h)
    for _ in range(per // 9):  # morsures et bouts qui dépassent
        side = rnd.choices((0, 1, 2, 3), weights=(h, h, w, w))[0]
        ln, wd = rnd.uniform(2, inset * 1.1), max(2, int(rnd.uniform(2, 5)))
        col = 255 if rnd.random() < 0.45 else 0
        e = inset + (rnd.uniform(-ln, 0) if col == 255 else rnd.uniform(0, 2))
        if side == 0:
            s = rnd.uniform(inset, h - inset); d.line((e, s, e + ln, s), fill=col, width=wd)
        elif side == 1:
            s = rnd.uniform(inset, h - inset); d.line((w - e, s, w - e - ln, s), fill=col, width=wd)
        elif side == 2:
            s = rnd.uniform(inset, w - inset); d.line((s, e, s, e + ln), fill=col, width=wd)
        else:
            s = rnd.uniform(inset, w - inset); d.line((s, h - e, s, h - e - ln), fill=col, width=wd)
    for _ in range(per // 40):  # petites taches près du bord
        r = abs(rnd.gauss(0, 1.6)) + 0.8
        a, b2 = rnd.uniform(inset, inset + 7), rnd.random()
        x, y = rnd.choice(((a, inset + b2 * (h - 2 * inset)), (w - a, inset + b2 * (h - 2 * inset)),
                           (inset + b2 * (w - 2 * inset), a), (inset + b2 * (w - 2 * inset), h - a)))
        d.ellipse((x - r, y - r, x + r, y + r), fill=0)
    return m.filter(ImageFilter.GaussianBlur(0.6))


def parchment_bar(w, h, seed):
    """Parchemin aux bords rongés (micro-menu d'un seul bloc, 0.7.131)."""
    img = parchment(w, h, seed).convert("RGB")
    img.putalpha(grunge_rect(w, h, seed + 1))
    return img


def parchment(w, h, seed=5, base=(18, 16, 14)):
    """Parchemin foncé dessiné ici (fenêtres d'Hydre, 0.7.119 ; idée vue dans AishUI, rien repris) : bruit à plusieurs échelles, taches, fibres,
    bords assombris, contour rongé. Rend une image RGBA (transparente hors du contour)."""
    from PIL import ImageChops
    rnd = random.Random(seed)
    img = Image.new("RGB", (w, h), base)
    for scale, amp in ((60, 9), (14, 5), (3, 4)):
        sw, sh = max(2, w // scale), max(2, h // scale)
        n = Image.new("L", (sw, sh))
        n.putdata([int(128 + rnd.gauss(0, 40)) for _ in range(sw * sh)])
        n = n.resize((w, h), Image.BICUBIC).filter(ImageFilter.GaussianBlur(scale / 3))
        lay = Image.merge("RGB", [n.point(lambda v, k=k: max(0, min(255, int((v - 128) * amp / 40 * k + 128))))
                                  for k in (1.0, 0.9, 0.75)])
        img = ImageChops.add(img, lay, 1, -128)
    d = ImageDraw.Draw(img)
    for _ in range(int(w * h / 30000)):  # quelques taches plus sombres, fondues
        x, y, r = rnd.uniform(0, w), rnd.uniform(0, h), rnd.uniform(10, 50)
        d.ellipse((x - r, y - r * 0.7, x + r, y + r * 0.7), fill=tuple(max(0, c - 4) for c in base))
    for _ in range(int(w * h / 2500)):  # fibres
        x, y = rnd.uniform(0, w), rnd.uniform(0, h)
        ln = rnd.uniform(6, 30)
        c = tuple(min(255, b + rnd.randint(6, 14)) for b in base)
        d.line((x, y, x + ln, y + rnd.uniform(-3, 3)), fill=c, width=1)
    img = img.filter(ImageFilter.GaussianBlur(2.2))
    # bords assombris
    v = Image.new("L", (w, h), 0)
    vd = ImageDraw.Draw(v)
    m = min(w, h) // 8
    for i in range(m):
        vd.rectangle((i, i, w - 1 - i, h - 1 - i), outline=int(120 * (1 - i / m) ** 2))
    img.paste(Image.new("RGB", (w, h), (6, 5, 4)), (0, 0), v)
    # contour à peine irrégulier (comme la fenêtre de réglages d'AishCore : bord presque droit, un peu usé)
    a = Image.new("L", (w, h), 0)
    ad = ImageDraw.Draw(a)
    ins = 6

    def wob():
        return abs(rnd.gauss(0, 1.4)) + (rnd.random() < 0.07) * rnd.uniform(2, 7)
    # chaque côté s'arrête aux coins (0.7.130 : sinon de petites pointes dépassaient aux quatre coins)
    pts = ([(x, ins + wob()) for x in range(ins, w - ins + 1, 2)]
           + [(w - ins - wob(), y) for y in range(ins, h - ins + 1, 2)]
           + [(x, h - ins - wob()) for x in range(w - ins, ins - 1, -2)]
           + [(ins + wob(), y) for y in range(h - ins, ins - 1, -2)])
    ad.polygon(pts, fill=255)
    a = a.filter(ImageFilter.GaussianBlur(0.7))
    out = img.convert("RGBA")
    out.putalpha(a)
    return out


def xpbar_mask(w=512, h=32, seed=9):
    """Masque de la barre d'XP aux bords rongés (docs/maquette-progression-barre-xp-parchemin.png, C, 0.7.142) :
    bande blanche dont les bords haut et bas ondulent (marche au hasard lissée), étirée sur toute la barre."""
    rnd = random.Random(seed)
    big = Image.new("L", (w * 4, h * 4), 0)
    d = ImageDraw.Draw(big)
    amp = h * 4 / 10
    top, bot, v1, v2 = [], [], 0.0, 0.0
    for x in range(w * 4):
        v1 = v1 * 0.97 + rnd.gauss(0, amp * 0.18)
        v2 = v2 * 0.97 + rnd.gauss(0, amp * 0.18)
        top.append((x, max(0, amp * 1.4 + v1)))
        bot.append((x, min(h * 4, h * 4 - amp * 1.4 + v2)))
    d.polygon(top + bot[::-1], fill=255)
    m = big.resize((w, h), Image.LANCZOS)
    img = Image.new("RGBA", (w, h), (255, 255, 255, 255))
    img.putalpha(m)
    return img


def stripes(n=16):
    """Rayures en biais, blanches sur transparent, à répéter (part du repos de la barre d'XP, 0.7.142)."""
    big = Image.new("L", (n * SS, n * SS), 0)
    d = ImageDraw.Draw(big)
    b = n * SS
    for k in range(-b, 2 * b, b // 2):
        d.line((k, b, k + b, 0), fill=255, width=int(b * 0.16))
    m = big.resize((n, n), Image.LANCZOS)
    img = Image.new("RGBA", (n, n), (255, 255, 255, 255))
    img.putalpha(m)
    return img


def grunge_tex(size, seed):
    """Masque « bords rongés » en blanc sur transparent (bouton des buffs à la volée, 0.7.115) : dessiné en 256 px
    puis réduit. Idée vue dans AishCore, rien repris (ni code ni image)."""
    m = grunge_mask(256, seed)
    img = Image.new("RGBA", (256, 256), (255, 255, 255, 255))
    img.putalpha(m)
    return img.resize((size, size), Image.LANCZOS)


def round_border(size, width_px=2):
    def draw(d, b):
        w = width_px * SS
        d.rounded_rectangle((0, 0, b - 1, b - 1), b * ICON_RADIUS, fill=255)
        d.rounded_rectangle((w, w, b - 1 - w, b - 1 - w), b * ICON_RADIUS - w, fill=0)
    return white_shape(size, draw)


def dot(size):
    return white_shape(size, lambda d, b: d.ellipse((0, 0, b - 1, b - 1), fill=255))


STROKE = 0.085  # épaisseur du trait des petites icônes (part du côté)


def _round_line(d, p0, p1, w):
    d.line((p0, p1), fill=255, width=round(w))
    for (x, y) in (p0, p1):
        d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=255)


def close_icon(size):
    """Croix fine aux bouts arrondis."""
    def draw(d, b):
        w, a, z = b * STROKE, b * 0.27, b * 0.73
        _round_line(d, (a, a), (z, z), w)
        _round_line(d, (a, z), (z, a), w)
    return white_shape(size, draw)


def cancel_icon(size):
    """Cercle fin barré en diagonale (annuler : sens interdit)."""
    def draw(d, b):
        w, c, r = b * STROKE, b / 2, b * 0.30
        d.ellipse((c - r - w / 2, c - r - w / 2, c + r + w / 2, c + r + w / 2), fill=255)
        d.ellipse((c - r + w / 2, c - r + w / 2, c + r - w / 2, c + r - w / 2), fill=0)
        k = r * 0.707
        _round_line(d, (c - k, c - k), (c + k, c + k), w)
    return white_shape(size, draw)


def reload_icon(size):
    """Flèche circulaire (sens des aiguilles d'une montre), ouverte en haut."""
    def draw(d, b):
        w, c, r = b * STROKE, b / 2, b * 0.29
        start, end = -45, 245  # degrés, sens horaire depuis 3 h ; ouverture en haut à gauche
        d.arc((c - r - w / 2, c - r - w / 2, c + r + w / 2, c + r + w / 2), start, end, fill=255, width=round(w))
        for ang in (start,):
            t = math.radians(ang)
            x, y = c + r * math.cos(t), c + r * math.sin(t)
            d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=255)
        # pointe de flèche au bout de l'arc, dans le sens de la rotation
        t = math.radians(end)
        px, py = c + r * math.cos(t), c + r * math.sin(t)
        tx, ty = -math.sin(t), math.cos(t)  # tangente (sens horaire)
        nx, ny = math.cos(t), math.sin(t)  # normale (vers l'extérieur)
        h = b * 0.17
        tip = (px + tx * h, py + ty * h)
        d.polygon([tip, (px + nx * h * 0.95 - tx * h * 0.15, py + ny * h * 0.95 - ty * h * 0.15),
                   (px - nx * h * 0.95 - tx * h * 0.15, py - ny * h * 0.95 - ty * h * 0.15)], fill=255)
    return white_shape(size, draw)


def search_icon(size):
    """Loupe : cercle fin et manche en bas à droite."""
    def draw(d, b):
        w = b * STROKE
        cx, cy, r = b * 0.43, b * 0.43, b * 0.22
        d.ellipse((cx - r - w / 2, cy - r - w / 2, cx + r + w / 2, cy + r + w / 2), fill=255)
        d.ellipse((cx - r + w / 2, cy - r + w / 2, cx + r - w / 2, cy + r - w / 2), fill=0)
        _round_line(d, (b * 0.60, b * 0.60), (b * 0.77, b * 0.77), w)
    return white_shape(size, draw)


def ring(size):
    """Cercle au trait fin (têtes de la barre du mode édition)."""
    def draw(d, b):
        w = b * 0.05
        d.ellipse((0, 0, b - 1, b - 1), fill=255)
        d.ellipse((w, w, b - 1 - w, b - 1 - w), fill=0)
    return white_shape(size, draw)


def cursor_ring(size, ratio):
    """Anneau du curseur (module Interface, docs/maquette-curseur.png) : trait = ratio du diamètre."""
    def draw(d, b):
        w = max(1.0, b * ratio)
        d.ellipse((0, 0, b - 1, b - 1), fill=255)
        d.ellipse((w, w, b - 1 - w, b - 1 - w), fill=0)
    return white_shape(size, draw)


# épaisseurs des anneaux du curseur (part du diamètre) : la plus proche de « épaisseur / taille » est choisie en jeu
# (même liste dans Hydre/Modules/Interface/Calc.lua, C.RING_RATIOS)
CURSOR_RATIOS = (0.015, 0.025, 0.035, 0.05, 0.065, 0.085, 0.11, 0.14, 0.18, 0.23)


def spark(size):
    """Étincelle à quatre branches, centre lumineux (traînée « Étincelles » du curseur, 0.7.46)."""
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    px = img.load()
    c = (size - 1) / 2
    for y in range(size):
        for x in range(size):
            dx, dy = abs(x - c) / c, abs(y - c) / c
            r = math.hypot(dx, dy)
            star = max(0.0, 1 - (dx ** 0.5 + dy ** 0.5) / 1.05)  # branches fines
            core = max(0.0, 1 - r * 2.2)
            a = min(1.0, star * 1.6 + core)
            px[x, y] = (255, 255, 255, round(255 * a))
    return img


def grid_icon(size):
    """Grille : trois traits dans chaque sens (mode édition)."""
    def draw(d, b):
        w = b * STROKE
        for k in (0.30, 0.5, 0.70):
            _round_line(d, (b * 0.18, b * k), (b * 0.82, b * k), w)
            _round_line(d, (b * k, b * 0.18), (b * k, b * 0.82), w)
    return white_shape(size, draw)


def magnet_icon(size):
    """Aimant en fer à cheval, ouvert en bas (magnétisme du mode édition)."""
    def draw(d, b):
        w, c, r = b * 0.11, b / 2, b * 0.26
        top = b * 0.22
        d.arc((c - r, top, c + r, top + 2 * r), 180, 360, fill=255, width=round(w))
        for x in (c - r + w / 2, c + r - w / 2):
            _round_line(d, (x, top + r), (x, b * 0.80), w)
            d.line((x - w * 0.9, b * 0.66, x + w * 0.9, b * 0.66), fill=0, width=max(1, round(b * 0.03)))
    return white_shape(size, draw)


def soft_line(w, h):
    """Trait aux bords adoucis (en travers) : les cous du mode édition, sans marches d'escalier."""
    img = Image.new("RGBA", (w, h), (255, 255, 255, 0))
    px = img.load()
    for y in range(h):
        t = abs((y + 0.5) / h - 0.5) * 2  # 0 au milieu, 1 au bord
        a = round(255 * max(0.0, min(1.0, (1 - t) * 1.6)))
        for x in range(w):
            px[x, y] = (255, 255, 255, a)
    return img


def neck_base(w, h):
    """Base évasée du cou (mode édition) : collée à gauche contre la tuile du logo sur toute sa hauteur, elle se
    resserre en creux vers la droite jusqu'à un cou fin (1 / 10 de la hauteur). Blanche, teintée par le jeu."""
    import math as _m

    def draw(d, b):
        W_, H_ = w * SS, h * SS
        top, bottom = [], []
        n = 120
        for i in range(n + 1):
            u = i / n
            r = H_ * (0.05 + 0.45 * (1 - u) ** 2.6)
            top.append((u * W_, H_ / 2 - r))
            bottom.append((u * W_, H_ / 2 + r))
        d.polygon(top + bottom[::-1], fill=255)
    big_w, big_h = w * SS, h * SS
    mask = Image.new("L", (big_w, big_h), 0)
    draw(ImageDraw.Draw(mask), None)
    img = Image.new("RGBA", (big_w, big_h), (255, 255, 255, 255))
    img.putalpha(mask)
    return img.resize((w, h), Image.LANCZOS)


def snake_head(size):
    """Tête d'hydre (mode édition), pointe vers la droite : crâne rond, museau pointu, deux yeux (trous)."""
    def draw(d, b):
        cx, cy, r = b * 0.36, b * 0.5, b * 0.26
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
        d.polygon([(b * 0.38, b * 0.5 - b * 0.28), (b * 0.97, b * 0.5), (b * 0.38, b * 0.5 + b * 0.28)], fill=255)
        for side in (-1, 1):
            ex, ey, er = b * 0.46, b * 0.5 + side * b * 0.13, b * 0.05
            d.ellipse((ex - er, ey - er, ex + er, ey + er), fill=0)
    return white_shape(size, draw)


def move_icon(size):
    """Croix à quatre flèches (mode édition : placer les éléments)."""
    def draw(d, b):
        w, c = b * STROKE, b / 2
        a, z, h = b * 0.16, b * 0.84, b * 0.12
        _round_line(d, (a, c), (z, c), w)
        _round_line(d, (c, a), (c, z), w)
        for (tx, ty), (dx, dy) in (((a, c), (1, 0)), ((z, c), (-1, 0)), ((c, a), (0, 1)), ((c, z), (0, -1))):
            # pointe : deux petits traits qui reviennent vers le centre
            px, py = -dy, dx
            _round_line(d, (tx, ty), (tx + dx * h + px * h, ty + dy * h + py * h), w)
            _round_line(d, (tx, ty), (tx + dx * h - px * h, ty + dy * h - py * h), w)
    return white_shape(size, draw)


def gear_icon(size):
    """Roue dentée au trait (Réglages) : contour d'un disque à 8 dents, trou rond au centre."""
    def draw(d, b):
        w = b * STROKE
        c = b / 2
        ro, ri = b * 0.44, b * 0.32  # bout des dents, corps de la roue
        tooth = b * 0.07
        for k in range(8):
            t = k * math.pi / 4
            pts = []
            for (r, s) in ((ri - w, -1.3), (ro, -1), (ro, 1), (ri - w, 1.3)):
                pts.append((c + math.cos(t) * r - math.sin(t) * tooth * s, c + math.sin(t) * r + math.cos(t) * tooth * s))
            d.polygon(pts, fill=255)
        d.ellipse((c - ri, c - ri, c + ri, c + ri), fill=255)
        d.ellipse((c - ri + w, c - ri + w, c + ri - w, c + ri - w), fill=0)
        h = b * 0.09
        d.ellipse((c - h - w / 2, c - h - w / 2, c + h + w / 2, c + h + w / 2), fill=255)
        d.ellipse((c - h + w / 2, c - h + w / 2, c + h - w / 2, c + h - w / 2), fill=0)
    return white_shape(size, draw)


def bell_icon(size):
    """Cloche au trait (rappels du compte, bandeau, 0.7.177) : dôme, bord évasé, battant, anneau en haut."""
    def draw(d, b):
        w = b * STROKE
        c = b / 2
        # corps : contour plein puis creusé
        outer = [(c - b * 0.08, b * 0.17), (c + b * 0.08, b * 0.17), (c + b * 0.25, b * 0.32), (c + b * 0.27, b * 0.58),
                 (c + b * 0.38, b * 0.72), (c - b * 0.38, b * 0.72), (c - b * 0.27, b * 0.58), (c - b * 0.25, b * 0.32)]
        d.polygon(outer, fill=255)
        k = w * 1.05
        inner = [(c - b * 0.08 + k * 0.4, b * 0.17 + k), (c + b * 0.08 - k * 0.4, b * 0.17 + k),
                 (c + b * 0.25 - k, b * 0.32 + k * 0.3), (c + b * 0.27 - k, b * 0.58 + k * 0.4),
                 (c + b * 0.38 - k * 2.2, b * 0.72 - k), (c - b * 0.38 + k * 2.2, b * 0.72 - k),
                 (c - b * 0.27 + k, b * 0.58 + k * 0.4), (c - b * 0.25 + k, b * 0.32 + k * 0.3)]
        d.polygon(inner, fill=0)
        # anneau du haut, battant en bas
        r = b * 0.05
        d.ellipse((c - r, b * 0.17 - 2 * r, c + r, b * 0.17), fill=255)
        r = b * 0.075
        d.ellipse((c - r, b * 0.76, c + r, b * 0.76 + 2 * r), fill=255)
    return white_shape(size, draw)


def puzzle_icon(size):
    """Pièce de puzzle au trait (Modules) : carré, tenons ronds en haut et à droite, contour d'un seul tenant."""
    def draw(d, b):
        w = b * STROKE
        x0, y0, x1, y1 = b * 0.12, b * 0.32, b * 0.68, b * 0.88
        kr = b * 0.115
        knobs = (((x0 + x1) / 2, y0 - kr * 0.85), (x1 + kr * 0.85, (y0 + y1) / 2))
        d.rounded_rectangle((x0, y0, x1, y1), b * 0.06, fill=255)
        for (kx, ky) in knobs:
            d.ellipse((kx - kr, ky - kr, kx + kr, ky + kr), fill=255)
        d.rounded_rectangle((x0 + w, y0 + w, x1 - w, y1 - w), b * 0.03, fill=0)
        for (kx, ky) in knobs:
            d.ellipse((kx - kr + w, ky - kr + w, kx + kr - w, ky + kr - w), fill=0)
        # cou : ouverture entre le carré et chaque tenon (contour d'un seul tenant)
        n = kr * 0.42
        (tx, ty), (rx, ry) = knobs
        d.rectangle((tx - n, ty, tx + n, y0 + w + 1), fill=0)
        d.rectangle((x1 - w - 1, ry - n, rx, ry + n), fill=0)
    return white_shape(size, draw)


def cart_icon(size):
    """Panier au trait fin (liste d'achat) : bord, corbeille, deux roues."""
    def draw(d, b):
        w = b * STROKE
        pts = [(0.08, 0.20), (0.22, 0.20), (0.34, 0.66), (0.80, 0.66), (0.90, 0.32), (0.28, 0.32)]
        for a, c in zip(pts, pts[1:]):
            _round_line(d, (b * a[0], b * a[1]), (b * c[0], b * c[1]), w)
        for cx in (0.40, 0.74):
            r = b * 0.075
            d.ellipse((b * cx - r, b * 0.82 - r, b * cx + r, b * 0.82 + r), fill=255)
    return white_shape(size, draw)


def gavel_icon(size):
    """Marteau d'enchères au trait plein (liste d'achat dans Auctionator, 0.7.149) : tête en travers, manche en biais,
    petit socle."""
    import math

    def draw(d, b):
        ang = math.radians(-45)

        def rect(px, py, w, h):
            pts = []
            for dx, dy in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)):
                pts.append((px + dx * math.cos(ang) - dy * math.sin(ang), py + dx * math.sin(ang) + dy * math.cos(ang)))
            d.polygon(pts, fill=255)
        cx, cy = b * 0.40, b * 0.38
        rect(cx, cy, b * 0.60, b * 0.28)  # tête
        rect(cx + b * 0.28, cy + b * 0.28, b * 0.13, b * 0.60)  # manche
        d.rounded_rectangle((b * 0.50, b * 0.80, b * 0.96, b * 0.94), b * 0.05, fill=255)  # socle
    return white_shape(size, draw)


def fetch_icon(size):
    """Récupérer : petit sac au trait, flèche qui y entre par le haut."""
    def draw(d, b):
        w = b * STROKE
        d.rounded_rectangle((b * 0.12, b * 0.40, b * 0.88, b * 0.92), b * 0.12, fill=255)
        d.rounded_rectangle((b * 0.12 + w, b * 0.40 + w, b * 0.88 - w, b * 0.92 - w), b * 0.06, fill=0)
        d.rectangle((b * 0.34, b * 0.40, b * 0.66, b * 0.40 + w + 1), fill=0)  # ouverture du sac
        _round_line(d, (b * 0.5, b * 0.06), (b * 0.5, b * 0.68), w)
        _round_line(d, (b * 0.30, b * 0.48), (b * 0.5, b * 0.68), w)
        _round_line(d, (b * 0.70, b * 0.48), (b * 0.5, b * 0.68), w)
    return white_shape(size, draw)


def pill(w, h):
    """Piste d'interrupteur : rectangle aux bouts entièrement arrondis (w x h)."""
    big = (w * SS, h * SS)
    mask = Image.new("L", big, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big[0] - 1, big[1] - 1), big[1] / 2, fill=255)
    img = Image.new("RGBA", big, (255, 255, 255, 255))
    img.putalpha(mask)
    return img.convert("RGBa").resize((w, h), Image.BOX).convert("RGBA")


def check_icon(size):
    """Coche (interrupteur activé)."""
    def draw(d, b):
        w = b * 0.13
        p0, p1, p2 = (b * 0.22, b * 0.52), (b * 0.42, b * 0.72), (b * 0.78, b * 0.30)
        d.line((p0, p1, p2), fill=255, width=round(w), joint="curve")
        for (x, y) in (p0, p2):
            d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=255)
    return white_shape(size, draw)


def nudge_icon(size):
    """Petite flèche pleine vers le haut, coins adoucis (mode édition : déplacer au pixel ; tournée en jeu)."""
    def draw(d, b):
        pts = [(b * 0.5, b * 0.24), (b * 0.82, b * 0.70), (b * 0.18, b * 0.70)]
        d.polygon(pts, fill=255)
        w = b * 0.08
        d.line(pts + [pts[0]], fill=255, width=round(w), joint="curve")
    return white_shape(size, draw)


def dash_icon(size):
    """Petit trait (interrupteur coupé)."""
    def draw(d, b):
        _round_line(d, (b * 0.28, b * 0.5), (b * 0.72, b * 0.5), b * 0.11)
    return white_shape(size, draw)


def send_icon(size):
    """Flèche qui part, vers le haut à droite (or envoyé, Rangement)."""
    def draw(d, b):
        w = b * 0.11
        _round_line(d, (b * 0.27, b * 0.73), (b * 0.71, b * 0.29), w)
        _round_line(d, (b * 0.36, b * 0.27), (b * 0.73, b * 0.27), w)
        _round_line(d, (b * 0.73, b * 0.27), (b * 0.73, b * 0.64), w)
    return white_shape(size, draw)


def receive_icon(size):
    """Flèche qui arrive, vers le bas à gauche (or reçu, Rangement)."""
    def draw(d, b):
        w = b * 0.11
        _round_line(d, (b * 0.73, b * 0.27), (b * 0.29, b * 0.71), w)
        _round_line(d, (b * 0.27, b * 0.36), (b * 0.27, b * 0.73), w)
        _round_line(d, (b * 0.27, b * 0.73), (b * 0.64, b * 0.73), w)
    return white_shape(size, draw)


def glow(size):
    """Lueur douce : disque blanc dont l'opacité retombe en cloche vers les bords."""
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    px = img.load()
    c = (size - 1) / 2
    for y in range(size):
        for x in range(size):
            r = math.hypot(x - c, y - c) / (size / 2)
            a = (1 - r * r) ** 3 if r < 1 else 0.0  # large et douce, nulle au bord (pas de coupure)
            px[x, y] = (255, 255, 255, round(255 * a))
    return img


def coin(size):
    """Pièce plate, en niveaux de gris (le jeu la teinte : or, argent, cuivre) : rebord plus foncé, face claire,
    fin cercle gravé, reflet en haut à gauche. Reste lisible en petit (10 à 16 px)."""
    ss = 4
    big = size * ss
    c = (big - 1) / 2
    R = big / 2
    lum = Image.new("L", (big, big), 0)
    alpha = Image.new("L", (big, big), 0)
    pl, pa = lum.load(), alpha.load()
    for y in range(big):
        for x in range(big):
            dx, dy = x - c, y - c
            r = math.hypot(dx, dy) / R
            if r > 1:
                continue
            pa[x, y] = 255
            if r > 0.80:          # rebord (tranche)
                v = 0.62
            elif 0.56 < r < 0.64:  # cercle gravé
                v = 0.78
            else:                  # face
                v = 0.93
                # reflet doux en haut à gauche
                h = max(0.0, 1 - math.hypot(dx / R + 0.32, dy / R + 0.32) / 0.42)
                v = min(1.0, v + 0.07 * h)
            pl[x, y] = round(255 * v)
    img = Image.merge("RGBA", (lum, lum, lum, alpha))
    return downscale(img, size)


# --------------------------------------------------------------------------- liste
def micro_icon(kind):
    """Icônes au trait du micro-menu (docs/maquette-micro-menu.png), dessinées dans un carré de côté b."""
    def draw(d, b):
        w = b * STROKE
        c = b / 2
        r = b * 0.36  # demi-taille du dessin

        def P(x, y):  # point relatif au centre, en parts de r
            return (c + x * r, c + y * r)

        def ring(x0, y0, x1, y1):  # ellipse au trait
            a, z = P(x0, y0), P(x1, y1)
            d.ellipse((a[0] - w / 2, a[1] - w / 2, z[0] + w / 2, z[1] + w / 2), fill=255)
            d.ellipse((a[0] + w / 2, a[1] + w / 2, z[0] - w / 2, z[1] - w / 2), fill=0)

        def path(*pts):
            for i in range(len(pts) - 1):
                _round_line(d, P(*pts[i]), P(*pts[i + 1]), w)

        if kind == "char":  # tête et épaules
            ring(-0.38, -0.95, 0.38, -0.19)
            a, z = P(-0.85, 0.05), P(0.85, 1.75)
            d.arc((a[0], a[1], z[0], z[1]), 180, 360, fill=255, width=round(w))
        elif kind == "book":  # grimoire ouvert
            path((0, -0.6), (0, 0.8))
            path((0, -0.6), (-0.95, -0.85), (-0.95, 0.6), (0, 0.8), (0.95, 0.6), (0.95, -0.85), (0, -0.6))
        elif kind == "talents":  # trois noeuds reliés
            path((0, -0.62), (-0.62, 0.55))
            path((0, -0.62), (0.62, 0.55))
            for x, y in ((0, -0.62), (-0.62, 0.55), (0.62, 0.55)):
                ring(x - 0.3, y - 0.3, x + 0.3, y + 0.3)
        elif kind == "quests":  # parchemin et point d'exclamation
            a, z = P(-0.7, -0.92), P(0.7, 0.92)
            d.rounded_rectangle((a[0], a[1], z[0], z[1]), r * 0.25, fill=255)
            d.rounded_rectangle((a[0] + w, a[1] + w, z[0] - w, z[1] - w), r * 0.25 - w, fill=0)
            path((0, -0.5), (0, 0.15))
            x, y = P(0, 0.52)
            d.ellipse((x - w * 0.7, y - w * 0.7, x + w * 0.7, y + w * 0.7), fill=255)
        elif kind == "map":  # carte pliée
            path((-0.9, -0.6), (-0.3, -0.85), (0.3, -0.6), (0.9, -0.85), (0.9, 0.6), (0.3, 0.85), (-0.3, 0.6),
                 (-0.9, 0.85), (-0.9, -0.6))
            path((-0.3, -0.85), (-0.3, 0.6))
            path((0.3, -0.6), (0.3, 0.85))
        elif kind == "mail":  # enveloppe
            path((-0.95, -0.62), (0.95, -0.62), (0.95, 0.62), (-0.95, 0.62), (-0.95, -0.62))
            path((-0.95, -0.62), (0, 0.1), (0.95, -0.62))
        elif kind == "hearth":  # maison (pierre de foyer)
            path((-0.95, -0.02), (0, -0.92), (0.95, -0.02))
            path((-0.65, -0.3), (-0.65, 0.88), (0.65, 0.88), (0.65, -0.3))
            a, z = P(-0.2, 0.3), P(0.2, 0.88)
            d.rectangle((a[0], a[1], z[0], z[1]), fill=255)
        elif kind == "social":  # deux têtes
            for dx, k in ((-0.42, 1.0), (0.45, 0.82)):
                ring(dx - 0.3 * k, -0.85, dx + 0.3 * k, -0.85 + 0.6 * k)
                a, z = P(dx - 0.62 * k, -0.02), P(dx + 0.62 * k, 1.35)
                d.arc((a[0], a[1], z[0], z[1]), 180, 360, fill=255, width=round(w))
        elif kind == "guild":  # écu
            path((-0.78, -0.85), (0.78, -0.85), (0.78, 0.05), (0, 0.95), (-0.78, 0.05), (-0.78, -0.85))
        elif kind == "bags":  # sac
            a, z = P(-0.82, -0.32), P(0.82, 0.92)
            d.rounded_rectangle((a[0], a[1], z[0], z[1]), r * 0.3, fill=255)
            d.rounded_rectangle((a[0] + w, a[1] + w, z[0] - w, z[1] - w), r * 0.3 - w, fill=0)
            a, z = P(-0.45, -0.98), P(0.45, -0.08)
            d.arc((a[0], a[1], z[0], z[1]), 180, 360, fill=255, width=round(w))
        elif kind == "menu":  # trois traits
            for y in (-0.55, 0, 0.55):
                path((-0.82, y), (0.82, y))
        elif kind == "prof":  # enclume pleine et marteau (0.7.188, docs/maquette-micro-menu-metiers.png, C ; avant, un
            # marteau seul, peu lisible)
            pts = [(x, y * 0.72 + 0.36) for x, y in (
                (-0.42, -0.62), (0.98, -0.62), (0.98, -0.2), (0.38, 0.02), (0.38, 0.38), (0.72, 0.8), (-0.6, 0.8),
                (-0.26, 0.38), (-0.26, 0.08), (-0.62, -0.08), (-1.0, -0.5), (-0.42, -0.5))]
            d.polygon([P(*q) for q in pts], fill=255)
            for i, q in enumerate(pts):  # coins arrondis
                _round_line(d, P(*q), P(*pts[(i + 1) % len(pts)]), w * 0.6)
            path((-0.15, -0.62), (0.8, -0.98))
            _round_line(d, P(-0.42, -0.8), P(-0.22, -0.36), w * 2)
        elif kind == "tidy":  # ranger le compte : deux caisses et une flèche de l'une à l'autre
            for x0 in (-0.95, 0.25):
                path((x0, 0.2), (x0 + 0.7, 0.2), (x0 + 0.7, 0.9), (x0, 0.9), (x0, 0.2))
            a, z = P(-0.6, -0.95), P(0.6, 0.35)
            d.arc((a[0], a[1], z[0], z[1]), 200, 340, fill=255, width=round(w))
            path((0.42, -0.62), (0.6, -0.32), (0.25, -0.28))
        elif kind == "lfg":  # chercher un groupe : loupe, une tête dedans (0.7.134, docs/maquette-micro-menu-lfg.png,
            # A ; l'ancienne, trois personnes, ressemblait trop aux amis)
            ring(-0.95, -0.95, 0.4, 0.4)
            _round_line(d, P(0.36, 0.36), P(0.92, 0.92), w * 1.5)
            ring(-0.42, -0.62, -0.13, -0.33)
            a, z = P(-0.62, -0.2), P(0.07, 0.5)
            d.arc((a[0], a[1], z[0], z[1]), 200, 340, fill=255, width=round(w))
        elif kind == "heritage":  # écu couronné : fenêtre « Suivi de la progression » du jeu, points d'héritage
            # (0.7.139, docs/maquette-micro-menu-heritage.png, D)
            path((-0.7, -0.3), (0.7, -0.3), (0.7, 0.35), (0, 0.95), (-0.7, 0.35), (-0.7, -0.3))
            path((-0.7, -0.45), (-0.7, -0.95), (-0.25, -0.65), (0, -1.0), (0.25, -0.65), (0.7, -0.95), (0.7, -0.45))
        elif kind == "curator":  # addon Curator : trois cartes en éventail, losange sur celle de devant (0.7.167,
            # docs/maquette-micro-menu-curator.png, B avec le losange de A ; dessinée ici, rien repris de Curator)
            def card(ang):
                t = math.radians(ang)
                pts = []
                for x, y in ((-0.45, -0.95), (0.45, -0.95), (0.45, 0.55), (-0.45, 0.55)):
                    y2 = y - 0.25
                    pts.append((x * math.cos(t) - y2 * math.sin(t), x * math.sin(t) + y2 * math.cos(t) + 0.45))
                return pts
            for ang in (-24, 24, 0):
                pts = card(ang)
                d.polygon([P(*q) for q in pts], fill=0)
                path(*(pts + [pts[0]]))
            path((0, -0.62), (0.24, -0.25), (0, 0.12), (-0.24, -0.25), (0, -0.62))
        elif kind == "fish":  # mode pêche : canne, ligne et hameçon (0.7.186, docs/maquette-mode-peche.png, A)
            path((-0.95, 0.95), (0.75, -0.95))
            path((0.75, -0.95), (0.75, 0.25))
            a, z = P(0.35, 0.05), P(0.75, 0.55)
            d.arc((a[0], a[1], z[0], z[1]), 0, 180, fill=255, width=round(w))
            path((0.35, 0.3), (0.35, 0.12))
        elif kind == "help":  # point d'interrogation dans un rond
            ring(-0.95, -0.95, 0.95, 0.95)
            a, z = P(-0.35, -0.6), P(0.35, 0.1)
            d.arc((a[0], a[1], z[0], z[1]), 200, 90, fill=255, width=round(w))
            path((0, 0.1), (0, 0.25))
            x, y = P(0, 0.55)
            d.ellipse((x - w * 0.7, y - w * 0.7, x + w * 0.7, y + w * 0.7), fill=255)
    return draw


def tintable(img: Image.Image) -> Image.Image:
    """Même logo, le turquoise devenu blanc (le reste gardé) : le jeu le teint de la couleur d'Hydre, turquoise ou
    couleur de classe (0.7.49). Chaque pixel est placé entre le fond de la tuile et le turquoise, puis refait entre
    le fond et le blanc."""
    tile, acc = (0x14, 0x15, 0x18), (0x8F, 0xDC, 0xD2)
    out = img.copy()
    px = out.load()
    for y in range(out.size[1]):
        for x in range(out.size[0]):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            t = max(0.0, min(1.0, (g - tile[1]) / (acc[1] - tile[1])))
            px[x, y] = tuple(round(tile[i] + (255 - tile[i]) * t) for i in range(3)) + (a,)
    return out


def logo_glyph(size):
    """Le dessin de docs/logo.svg sans sa tuile, recadré au plus près (marge de 1 px) : têtes et cous lisibles en
    petit."""
    big = render_svg(DOCS / "logo.svg", 512, skip_rect=True)
    # les yeux (sombres) deviennent des trous, comme sur le logo
    lum = big.convert("L").point(lambda v: min(255, v * 255 // 160))
    big.putalpha(Image.composite(lum, Image.new("L", big.size, 0), big.getchannel("A")))
    x0, y0, x1, y1 = big.getchannel("A").getbbox()
    side = max(x1 - x0, y1 - y0)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    box = (round(cx - side / 2), round(cy - side / 2), round(cx + side / 2), round(cy + side / 2))
    inner = size - 2
    glyph = big.crop(box).resize((inner, inner), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.alpha_composite(glyph, (1, 1))
    return out


def hydreui_glyph(size):
    """Raccourci HydreUI du micro-menu (docs/maquette-micro-menu-hydreui.png, variante C) : le dessin du logo
    (MicroHydre) avec une pastille « UI » au coin bas droit, lettres creusées ; blanc, à teinter."""
    from PIL import ImageFont
    s = 256
    mask = whiten(logo_glyph(s)).getchannel("A")
    d = ImageDraw.Draw(mask)
    r = s * 0.26
    cx = cy = s - r - 1
    m = s * 0.05  # vide autour de la pastille, pour la détacher du dessin
    d.ellipse((cx - r - m, cy - r - m, cx + r + m, cy + r + m), fill=0)
    d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    f = ImageFont.truetype(str(REPO / "Hydre" / "Media" / "Fonts" / "Inter-Medium.ttf"), int(s * 0.27))
    d.text((cx, cy + s * 0.005), "UI", font=f, fill=0, anchor="mm")
    out = Image.new("RGBA", (s, s), (255, 255, 255, 0))
    out.putalpha(mask)
    return out.resize((size, size), Image.LANCZOS)


def role_icon(kind):
    """Rôles de la recherche de groupe (module LFG, docs/maquette-lfg.png) : bouclier, croix, épée."""
    def draw(d, b):
        w = b * 0.11
        if kind == "tank":
            pts = [(b * 0.2, b * 0.16), (b * 0.8, b * 0.16), (b * 0.8, b * 0.52), (b * 0.5, b * 0.86), (b * 0.2, b * 0.52)]
            for i in range(len(pts)):
                _round_line(d, pts[i], pts[(i + 1) % len(pts)], w)
        elif kind == "heal":
            t = b * 0.11
            d.rectangle((b * 0.5 - t, b * 0.14, b * 0.5 + t, b * 0.86), fill=255)
            d.rectangle((b * 0.14, b * 0.5 - t, b * 0.86, b * 0.5 + t), fill=255)
        else:
            # lame longue et pointue, garde bien en travers, poignée et pommeau : jamais une coche aux petites tailles
            d.polygon([(b * 0.88, b * 0.12), (b * 0.8, b * 0.34), (b * 0.39, b * 0.75), (b * 0.25, b * 0.61),
                       (b * 0.66, b * 0.2)], fill=255)
            _round_line(d, (b * 0.17, b * 0.53), (b * 0.47, b * 0.83), w * 1.2)
            _round_line(d, (b * 0.3, b * 0.7), (b * 0.15, b * 0.85), w * 1.1)
            d.ellipse((b * 0.06, b * 0.82, b * 0.18, b * 0.94), fill=255)
    return draw


def star_icon(size, filled):
    """Étoile à cinq branches, pleine ou au trait (notes des joueurs croisés, module LFG)."""
    import math as _m

    def draw(d, b):
        pts = []
        for i in range(10):
            a = -_m.pi / 2 + i * _m.pi / 5
            rr = (b * 0.47 if i % 2 == 0 else b * 0.2)
            pts.append((b / 2 + rr * _m.cos(a), b * 0.53 + rr * _m.sin(a)))
        if filled:
            d.polygon(pts, fill=255)
        else:
            for i in range(10):
                _round_line(d, pts[i], pts[(i + 1) % 10], b * 0.07)
    return white_shape(size, draw)


def _bar(w, h, shade):
    """Texture de barre blanche (teintée en jeu par la couleur de la barre) : shade(x, y) » clarté de 0 à 1."""
    img = Image.new("RGBA", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            v = max(0, min(255, round(shade(x, y) * 255)))
            px[x, y] = (v, v, v, 255)
    return img


def swords_icon(size):
    """Deux épées croisées (en combat, cadre du joueur d'HydreUI, 0.8.3) : lames fines en biais, pointes en haut,
    petites gardes, pommeaux en bas ; blanches, teintées en jeu (rouge adouci)."""
    def draw(d, b):
        w = b * 0.07
        for flip in (False, True):
            def P(x, y):
                return ((b - x) if flip else x, y)
            _round_line(d, P(b * 0.14, b * 0.14), P(b * 0.70, b * 0.70), w)        # lame
            _round_line(d, P(b * 0.62, b * 0.80), P(b * 0.80, b * 0.62), w * 1.1)  # garde
            _round_line(d, P(b * 0.72, b * 0.72), P(b * 0.84, b * 0.84), w * 1.2)  # poignée
            x, y = P(b * 0.88, b * 0.88)
            r = w * 0.9
            d.ellipse((x - r, y - r, x + r, y + r), fill=255)                     # pommeau
    return white_shape(size, draw)


def rank_icons():
    """Icônes de rang de la cible d'HydreUI (0.9.3, docs/maquette-ui-cible-rang.png, B) : étoile (élite, rare élite),
    losange (rare), couronne (boss) ; blanches, teintées en jeu (or, argent)."""
    import math

    def star(d, b):
        pts = []
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5
            r = b * 0.48 if i % 2 == 0 else b * 0.48 * 0.45
            pts.append((b / 2 + r * math.cos(a), b * 0.53 + r * math.sin(a)))
        d.polygon(pts, fill=255)

    def diamond(d, b):
        d.polygon([(b / 2, b * 0.04), (b * 0.84, b / 2), (b / 2, b * 0.96), (b * 0.16, b / 2)], fill=255)

    def crown(d, b):
        d.polygon([(0.06 * b, 0.82 * b), (0.06 * b, 0.26 * b), (0.3 * b, 0.55 * b), (0.5 * b, 0.12 * b),
                   (0.7 * b, 0.55 * b), (0.94 * b, 0.26 * b), (0.94 * b, 0.82 * b)], fill=255)

    return {"Star32": white_shape(32, star), "Diamond32": white_shape(32, diamond),
            "Crown32": white_shape(32, crown)}


def group_icons():
    """Icônes de groupe des cadres d'unité d'HydreUI (0.12.0, docs/maquette-ui-icones-groupe.png, A) : drapeau
    (chef du groupe), blason (JcJ activé) ; blanches, teintées en jeu (or, rouge adouci)."""
    def flag(d, b):
        d.rectangle((0.18 * b, 0.08 * b, 0.3 * b, 0.95 * b), fill=255)
        d.polygon([(0.3 * b, 0.1 * b), (0.92 * b, 0.3 * b), (0.3 * b, 0.56 * b)], fill=255)

    def shield(d, b):
        d.polygon([(0.12 * b, 0.1 * b), (0.88 * b, 0.1 * b), (0.88 * b, 0.5 * b), (0.5 * b, 0.95 * b),
                   (0.12 * b, 0.5 * b)], fill=255)

    return {"Flag32": white_shape(32, flag), "Shield32": white_shape(32, shield)}


def state_icons():
    """État d'un joueur sur les cadres d'unité d'HydreUI (0.14.0, docs/maquette-ui-etats.png, B) : prise barrée
    (déconnecté), crâne (mort), fantôme ; blanches, teintées en jeu."""
    def plug(d, b):
        d.rounded_rectangle((0.26 * b, 0.32 * b, 0.74 * b, 0.62 * b), int(0.08 * b), fill=255)
        d.rectangle((0.34 * b, 0.12 * b, 0.42 * b, 0.32 * b), fill=255)
        d.rectangle((0.58 * b, 0.12 * b, 0.66 * b, 0.32 * b), fill=255)
        d.polygon([(0.36 * b, 0.62 * b), (0.64 * b, 0.62 * b), (0.55 * b, 0.74 * b), (0.45 * b, 0.74 * b)], fill=255)
        d.rectangle((0.46 * b, 0.74 * b, 0.54 * b, 0.92 * b), fill=255)
        d.line((0.12 * b, 0.9 * b, 0.88 * b, 0.1 * b), fill=0, width=int(0.17 * b))
        d.line((0.14 * b, 0.88 * b, 0.86 * b, 0.12 * b), fill=255, width=int(0.07 * b))

    def skull(d, b):
        d.ellipse((0.14 * b, 0.06 * b, 0.86 * b, 0.72 * b), fill=255)
        d.rectangle((0.3 * b, 0.6 * b, 0.7 * b, 0.92 * b), fill=255)
        d.ellipse((0.27 * b, 0.32 * b, 0.45 * b, 0.5 * b), fill=0)
        d.ellipse((0.55 * b, 0.32 * b, 0.73 * b, 0.5 * b), fill=0)
        d.rectangle((0.42 * b, 0.76 * b, 0.46 * b, 0.92 * b), fill=0)
        d.rectangle((0.54 * b, 0.76 * b, 0.58 * b, 0.92 * b), fill=0)

    def ghost(d, b):
        d.ellipse((0.18 * b, 0.06 * b, 0.82 * b, 0.66 * b), fill=255)
        d.rectangle((0.18 * b, 0.36 * b, 0.82 * b, 0.8 * b), fill=255)
        for i in range(3):
            x0 = 0.18 * b + i * 0.2133 * b
            d.polygon([(x0, 0.8 * b), (x0 + 0.2133 * b, 0.8 * b), (x0 + 0.1066 * b, 0.95 * b)], fill=255)
        d.ellipse((0.34 * b, 0.3 * b, 0.44 * b, 0.42 * b), fill=0)
        d.ellipse((0.56 * b, 0.3 * b, 0.66 * b, 0.42 * b), fill=0)

    return {"Plug32": white_shape(32, plug), "Skull32": white_shape(32, skull), "Ghost32": white_shape(32, ghost)}


def soft_shadow(size=64, inset=16, blur=6):
    """Ombre portée des cadres d'HydreUI (0.9.12) : rectangle blanc aux bords très flous, teinté noir en jeu et
    découpé en 9 (bords de 16 px) pour s'étirer sous une barre sans déformer le flou."""
    from PIL import ImageFilter
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rectangle((inset, inset, size - inset - 1, size - inset - 1), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(blur))
    img = Image.new("RGBA", (size, size), (255, 255, 255, 255))
    img.putalpha(mask)
    return img


def bar_textures():
    """Les 7 textures de barre d'HydreUI après « Plate », au plus près de la maquette validée
    (docs/maquette-ui-cadres-reglages.png, liste « Textures ») : effets discrets, motifs fins (HydreUI 0.7.4 ; 0.7.3 :
    trop marquées). 256 x 16 : un point de texture par point d'écran sur une barre de vie de 280 x 11. Blanches,
    multipliées en jeu par la couleur de la barre : un effet ne peut qu'assombrir, la base est donc un peu sous 1."""
    import random
    h, w = 16, 256
    base = 0.90

    def fy(y):  # 0 en haut, 1 en bas (sur les 11 points d'une barre de vie)
        return min(1.0, y / 10)

    def gradient(x, y):  # haut clair, bas un peu plus sombre
        return 1.0 - 0.18 * fy(y)

    def glass(x, y):  # reflet : moitié haute claire, moitié basse plus sombre, net entre les deux
        return 1.0 if fy(y) < 0.45 else 0.84

    def satin(x, y):  # bande claire douce au tiers haut
        return 0.84 + 0.16 * math.cos(min(1.0, abs(fy(y) - 0.3) / 0.7) * math.pi / 2)

    def stripes(x, y):  # hachures fines en biais, plus claires que le fond
        return 1.0 if (x + y) % 7 < 2 else base

    rnd = random.Random(16001)
    grain_map = [[rnd.random() for _ in range(w)] for _ in range(h)]

    def grain(x, y):  # grain fin, d'un point
        return 0.80 + 0.20 * grain_map[y][x]

    def scales(x, y):  # écailles en quinconce, 8 x 5 points, contour un peu plus sombre
        row = y // 5
        cx = (x + (4 if row % 2 else 0)) % 8 - 3.5
        cy = y % 5
        d = math.hypot(cx, (cy + 1.2) * 1.15)
        return 0.80 if 3.4 <= d <= 4.4 else 0.97

    def edge(w2, h2):
        """Bord liquide : posée sur toute la partie remplie, transparente au début, lueur blanche douce tout au bout
        (rien à 0 : la partie remplie n'a plus de largeur)."""
        img = Image.new("RGBA", (w2, h2))
        px = img.load()
        for y in range(h2):
            for x in range(w2):
                px[x, y] = (255, 255, 255, round(0.80 * (x / (w2 - 1)) ** 9 * 255))
        return img

    return {
        "BarGradient": _bar(8, h, gradient),
        "BarGlass": _bar(8, h, glass),
        "BarSatin": _bar(8, h, satin),
        "BarStripes": _bar(w, h, stripes),
        "BarGrain": _bar(w, h, grain),
        "BarScales": _bar(w, h, scales),
        "BarEdge": edge(256, 8),
        "Swords32": swords_icon(32),
        **rank_icons(),
        **group_icons(),
        **state_icons(),
        "Play32": white_shape(32, lambda d, b: d.polygon([(0.28 * b, 0.16 * b), (0.28 * b, 0.84 * b), (0.84 * b, 0.5 * b)],
                                                          fill=255)),  # mode test du mode édition (0.15.0)
        "Shadow64": soft_shadow(),
        **minimap_textures(),
        **chat_textures(),
        # suivi des quêtes (0.28.0) : chevron d'une zone (pointe à droite ; tourné vers le bas quand elle est dépliée)
        "Chevron32": white_shape(32, lambda d, b: d.line([(b * 0.36, b * 0.18), (b * 0.68, b * 0.5), (b * 0.36, b * 0.82)],
                                                         fill=255, width=int(b * STROKE * 1.3), joint="curve")),
        # bulles de discussion (0.31.0) : pointe sous la bulle, dans la moitié haute ; fond plein et liseré en V
        "Tail32": white_shape(32, lambda d, b: d.polygon([(0, 0), (b, 0), (b * 0.5, b * 0.5)], fill=255)),
        "TailEdge32": white_shape(32, lambda d, b: d.line([(0, 0), (b * 0.5, b * 0.5), (b, 0)], fill=255,
                                                          width=int(b / 16 * 1.4), joint="curve")),
    }


def minimap_textures():
    """Minicarte d'HydreUI (0.16.0, docs/maquette-ui-minicarte.png) : œil de la file d'attente, tiroir des addons
    (quatre carrés). La carte est carrée, sans arrondi : masque blanc plein du jeu."""
    def eye(d, b):
        w = b * STROKE
        cy = b * 0.5
        d.chord((b * 0.1, b * 0.22, b * 0.9, b * 0.98), 200, 340, fill=255)
        d.chord((b * 0.1 + w, b * 0.22 + w, b * 0.9 - w, b * 0.98 - w), 200, 340, fill=0)
        d.chord((b * 0.1, b * 0.02, b * 0.9, b * 0.78), 20, 160, fill=255)
        d.chord((b * 0.1 + w, b * 0.02 + w, b * 0.9 - w, b * 0.78 - w), 20, 160, fill=0)
        r = b * 0.13
        d.ellipse((b * 0.5 - r, cy - r, b * 0.5 + r, cy + r), fill=255)

    def drawer(d, b):
        s, g = b * 0.3, b * 0.1
        for x0 in (b * 0.5 - g / 2 - s, b * 0.5 + g / 2):
            for y0 in (b * 0.5 - g / 2 - s, b * 0.5 + g / 2):
                d.rounded_rectangle((x0, y0, x0 + s, y0 + s), s * 0.22, fill=255)

    return {
        "Eye32": white_shape(32, eye),
        "Drawer32": white_shape(32, drawer),
    }


def chat_textures():
    """Discussion d'HydreUI (0.26.0, docs/maquette-ui-discussion.png) : copier (deux feuilles), revenir en bas (flèche
    sur un trait)."""
    def copy(d, b):
        w = b * STROKE
        r = b * 0.08
        d.rounded_rectangle((b * 0.12, b * 0.1, b * 0.62, b * 0.64), r, fill=255)
        d.rounded_rectangle((b * 0.12 + w, b * 0.1 + w, b * 0.62 - w, b * 0.64 - w), r, fill=0)
        d.rounded_rectangle((b * 0.34 - w, b * 0.32 - w, b * 0.88 + w, b * 0.9 + w), r, fill=0)
        d.rounded_rectangle((b * 0.34, b * 0.32, b * 0.88, b * 0.9), r, fill=255)
        d.rounded_rectangle((b * 0.34 + w, b * 0.32 + w, b * 0.88 - w, b * 0.9 - w), r, fill=0)

    def bottom(d, b):
        w = b * STROKE
        d.rounded_rectangle((b * 0.5 - w / 2, b * 0.1, b * 0.5 + w / 2, b * 0.66), w / 2, fill=255)
        d.line([(b * 0.24, b * 0.42), (b * 0.5, b * 0.68), (b * 0.76, b * 0.42)], fill=255, width=int(w),
               joint="curve")
        d.rounded_rectangle((b * 0.16, b * 0.84 - w / 2, b * 0.84, b * 0.84 + w / 2), w / 2, fill=255)

    return {
        "Copy32": white_shape(32, copy),
        "Bottom32": white_shape(32, bottom),
    }


def textures():
    return {
        # logo complet (tuile + trois têtes) ; « petit » = les trois cous seuls (32 px et moins)
        "Logo128": render_svg(DOCS / "logo.svg", 128),
        "Logo64": render_svg(DOCS / "logo.svg", 64),
        "Logo32": render_svg(DOCS / "logo-petit.svg", 32),
        # les trois cous sans tuile, pour le bouton de minicarte
        "Necks64": render_svg(DOCS / "logo-petit.svg", 64, skip_rect=True),
        # le dessin du logo (têtes comprises) sans la tuile, recadré, en blanc (à teinter) : raccourci Hydre du
        # micro-menu (0.7.36 : les trois cous seuls ressemblaient à une fourche)
        "MicroHydre32": whiten(logo_glyph(32)),
        # le même avec une pastille « UI » : raccourci vers la fenêtre d'HydreUI (0.7.98)
        "MicroHydreUI32": hydreui_glyph(32),
        # les mêmes logos en blanc, teintés en jeu par la couleur d'Hydre (couleur de classe possible, 0.7.49)
        "LogoTint128": tintable(render_svg(DOCS / "logo.svg", 128)),
        "LogoTint64": tintable(render_svg(DOCS / "logo.svg", 64)),
        "LogoTint32": tintable(render_svg(DOCS / "logo-petit.svg", 32)),
        "NecksTint64": tintable(render_svg(DOCS / "logo-petit.svg", 64, skip_rect=True)),
        # icônes de classe : masque à coins arrondis + liseré
        "RoundMask64": round_mask(64),
        "RoundBorder64": round_border(64),
        # bouton des buffs à la volée : icône aux bords rongés et son ombre (0.7.115)
        "GrungeMask128": grunge_tex(128, 7),
        "GrungeShadow128": grunge_tex(128, 11),
        # fond des fenêtres « vieux parchemin foncé » (docs/maquette-fenetres-parchemin.png, B, 0.7.119)
        "Parchment512": parchment(512, 512, 3),
        # petits cadres (barres du micro-menu, infobulles, 0.7.130) : dessinés à leur forme, le grain reste visible
        "ParchmentStrip": parchment(512, 64, 13),
        "ParchmentSmall": parchment(256, 256, 17),
        "ParchmentBar": parchment_bar(1024, 128, 23),  # micro-menu d'un seul bloc, bords rongés (0.7.131)
        "XPBarMask": xpbar_mask(),  # barre d'XP aux bords rongés (0.7.142)
        "Stripes16": stripes(16),  # repos rayé de la barre d'XP (0.7.142)
        # point (pièces, rubrique active) et lueur (perso en jeu)
        "Dot32": dot(32),
        # pièce (or, argent, cuivre : teintée par le jeu), à côté des montants
        "Coin64": coin(64),
        "Glow128": glow(128),
        # icônes du coin de la fenêtre
        "Close32": close_icon(32),
        "Reload32": reload_icon(32),
        "Cancel32": cancel_icon(32),
        "Move32": move_icon(32),  # mode édition (coin de la fenêtre)
        "Ring64": ring(64),  # têtes de la barre du mode édition
        "Neck16": soft_line(16, 16),  # cous de la barre du mode édition
        "NeckBase64": neck_base(64, 32),  # base évasée du cou vers le panneau (mode édition)
        "Head64": snake_head(64),  # tête d'hydre au bout du cou (mode édition)
        "Grid32": grid_icon(32),
        "Magnet32": magnet_icon(32),  # annuler le rangement du compte (Repaire)
        "Play32": white_shape(32, lambda d, b: d.polygon([(0.28 * b, 0.16 * b), (0.28 * b, 0.84 * b), (0.84 * b, 0.5 * b)],
                                                          fill=255)),  # mode test du mode édition (0.7.141)
        # loupe du champ de recherche (Inventaire)
        "Search32": search_icon(32),
        "Cart32": cart_icon(32),
        "Fetch32": fetch_icon(32),
        "Gavel32": gavel_icon(32),
        "Gear32": gear_icon(32),
        "Puzzle32": puzzle_icon(32),
        "Bell32": bell_icon(32),  # rappels du compte (bandeau, 0.7.177)
        # interrupteur : piste, coche (activé), trait (coupé) ; le bouton rond est Dot32
        "Pill64": pill(64, 32),
        "Check32": check_icon(32),
        "Nudge32": nudge_icon(32),
        # anneaux du curseur (module Interface, 0.7.45)
        **{f"CursorRing{i + 1}": cursor_ring(128, r) for i, r in enumerate(CURSOR_RATIOS)},
        "Spark64": spark(64),  # étincelle de la traînée du curseur (0.7.46)
        "Dash32": dash_icon(32),
        # recherche de groupe (module LFG, 0.7.47) : rôles et étoiles des notes
        "RoleTank32": white_shape(32, role_icon("tank")),
        "RoleHeal32": white_shape(32, role_icon("heal")),
        "RoleDps32": white_shape(32, role_icon("dps")),
        "Star32": star_icon(32, True),
        "StarLine32": star_icon(32, False),
        # or envoyé / reçu (onglet « Or » de Rangement, 0.7.35)
        "Send32": send_icon(32),
        "Receive32": receive_icon(32),
        # icônes du micro-menu (module Interface, docs/maquette-micro-menu.png)
        **{"Micro" + k.capitalize() + "32": white_shape(32, micro_icon(k)) for k in
           ("char", "book", "talents", "quests", "map", "mail", "hearth", "social", "guild", "bags",
            "menu", "prof", "help", "tidy", "lfg", "heritage", "curator", "fish")},
    }


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--preview", type=Path, help="dossier où écrire une copie PNG")
    args = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    if args.preview:
        args.preview.mkdir(parents=True, exist_ok=True)
    UI_OUT.mkdir(parents=True, exist_ok=True)
    for name, img in textures().items():
        save_tga(img, OUT / f"{name}.tga")
        if name in UI_SHARED:
            save_tga(img, UI_OUT / f"{name}.tga")
        if args.preview:
            img.save(args.preview / f"{name}.png")
        print(f"{name}.tga  {img.size[0]}x{img.size[1]}")
    # textures d'HydreUI seulement (barres des cadres d'unité)
    for name, img in bar_textures().items():
        save_tga(img, UI_OUT / f"{name}.tga")
        if args.preview:
            img.save(args.preview / f"{name}.png")
        print(f"HydreUI {name}.tga  {img.size[0]}x{img.size[1]}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
