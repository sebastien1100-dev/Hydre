"""Client PC d'Hydre (maquette validée : docs/maquette-client.png).

Fenêtre (addon, sauvegardes), Quoi de neuf (feuille à côté de la roue), Réglages (roue), icône près de l'horloge
(clic gauche : ouvrir ; clic droit : ouvrir, mettre à jour, chercher, réglages, fermer).
Lancer depuis les sources : python client/hydre_client.py   (--tray : démarrage avec Windows, réduit si réglé)
Dépendances : Pillow, pystray (licence LGPL-3.0, voir client/README.md). La logique est dans client/core.py.
"""
from __future__ import annotations

import ctypes
import queue
import socket
import sys
import threading
import tkinter as tk
from pathlib import Path
from tkinter import filedialog

from PIL import Image, ImageDraw, ImageTk

sys.path.insert(0, str(Path(__file__).resolve().parent))
import core  # noqa: E402

try:
    import pystray
except ImportError:  # sans pystray : pas d'icône près de l'horloge, la croix ferme
    pystray = None

RES = Path(getattr(sys, "_MEIPASS", Path(__file__).resolve().parent.parent))
FONTS = RES / "Hydre" / "Media" / "Fonts"
LOGO = RES / "Hydre" / "Media" / "Textures" / "Logo128.tga"
LOGO_TINT = RES / "Hydre" / "Media" / "Textures" / "LogoTint128.tga"  # blanc, teinté de la couleur du client
PARCHMENT = RES / "Hydre" / "Media" / "Textures" / "Parchment512.tga"  # fond, comme les fenêtres d'Hydre
PORT = 47391  # une seule fenêtre : la deuxième ouverture montre la première
FREQS = (0, 1, 3, 6, 12, 24)  # heures entre deux recherches (0 : au démarrage seulement)

# Client 0.4.0 : « vieux parchemin foncé » (docs/maquette-client-parchemin.png). La fenêtre est en deux : derrière, le
# parchemin (self.back) ; devant, le contenu, dont le fond « bg » est rendu transparent par Windows (couleur clé, très
# proche de celle du parchemin, pour que le lissage des lettres ne se voie pas). « near » : presque la même couleur,
# mais pleine, sous ce qui se clique (cases, icônes). « accent » : couleur de classe du dernier perso joué.
C = {
    "bg": "#110f0d", "near": "#120f0d", "out": "#010203", "edge": "#3a332c", "line": "#342e28", "line2": "#3a332c",
    "tile": "#100e0c", "hover": "#2a2520", "tip": "#161310", "btn": "#0d0b09",
    "text": "#e4dccd", "text2": "#a89c88", "text3": "#8a7f6e", "grey": "#5a5046", "white": "#ffffff",
    "accent": "#8fdcd2", "hover_accent": "#232a2b", "gold": "#f3d98b", "check": "#d6aa50", "red": "#f19a9a",
}


def set_accent(hex_color: str | None):
    """Couleur du client : celle de la classe du dernier perso joué, turquoise sinon ; fond des boutons survolés :
    15 % de cette couleur sur le fond des boutons."""
    if hex_color:
        C["accent"] = hex_color
    a, b = _hex(C["accent"]), _hex(C["btn"])
    C["hover_accent"] = "#%02x%02x%02x" % tuple(round(y + (x - y) * 0.15) for x, y in zip(a, b))

TEXTS = {
    "fr": {
        "addon": "Addon", "in_game": "dans le jeu", "not_installed": "pas installé",
        "new_version": "nouvelle version : {v} · publiée le {d}", "latest": "dernière publiée : {v} · {d}",
        "up_to_date": "à jour · publiée le {d}", "checking": "Recherche des mises à jour…",
        "offline": "GitHub injoignable : nouvel essai plus tard.", "update": "Mettre à jour", "install": "Installer",
        "hint_restart": "Jeu ouvert : redémarrage complet après la mise à jour (nouveaux fichiers).",
        "hint_reload": "Jeu ouvert : un /reload suffira après la mise à jour.",
        "downloading": "Téléchargement et installation de {v}…",
        "done_restart": "{v} installée : redémarrez complètement le jeu (nouveaux fichiers).",
        "done_reload": "{v} installée : faites /reload en jeu.",
        "done_closed": "{v} installée : elle sera là au prochain lancement du jeu.",
        "failed": "Échec de l'installation : {e}", "no_game": "WoW Forever introuvable",
        "choose_game": "Choisir le dossier du jeu", "bad_game": "Ce dossier n'est pas celui de WoW Forever "
                                                                 "(il faut le dossier _forever_ avec Wow.exe).",
        "backups": "Sauvegardes", "saved": "Réglages d'Hydre (tous les persos)", "restore": "Restaurer",
        "copies": "{n} copie(s) · la dernière le {w}", "no_copy": "aucune copie pour l'instant",
        "copy_item": "{w} · avant {l}", "copy_item_plain": "{w}",
        "restore_ask": "Remettre les réglages d'Hydre copiés le {w} ?\nLes réglages actuels sont copiés avant.",
        "restore_running": "Fermez d'abord le jeu : il réécrit ses réglages en se fermant.",
        "restored": "Réglages du {w} remis ({n} fichier(s)).",
        "previous": "Version précédente de l'addon : {v}", "previous_none": "Version précédente de l'addon : aucune",
        "previous_sub": "si la nouvelle version pose problème", "put_back": "Remettre",
        "put_back_ask": "Remettre la version {v} de l'addon ?", "put_back_done": "{v} remise : redémarrez le jeu "
                                                                                 "s'il est ouvert.",
        "notes": "Quoi de neuf", "settings": "Réglages", "new": "nouvelle", "installed_tag": "dans le jeu",
        "no_notes": "Pas encore de notes : le client n'a pas pu lire les publications.",
        "startup": "Démarrage", "autostart": "Lancer avec Windows", "start_min": "Démarrer réduit",
        "start_min_sub": "seulement l'icône près de l'horloge, pas de fenêtre",
        "close_tray": "La croix réduit au lieu de fermer", "close_tray_sub": "pour fermer : clic droit sur l'icône "
                                                                           "» Fermer",
        "updates": "Mises à jour", "check": "Chercher les mises à jour", "check_sub": "au démarrage, puis {f}",
        "freq_0": "au démarrage seulement", "freq_1": "toutes les heures", "freq_n": "toutes les {n} h",
        "auto": "Installer toutes seules", "auto_sub": "sinon : l'icône prévient, on clique « Mettre à jour »",
        "game_dir": "Dossier du jeu", "change": "Changer", "found_auto": "WoW Forever trouvé tout seul",
        "dev": "PC de développement : dossier de l'addon relié au dépôt, le client n'y installe rien",
        "client": "Client PC", "client_ok": "{v} · à jour", "client_new": "{v} · {n} disponible",
        "client_update": "Mettre à jour", "client_tray": "Mettre à jour le client ({v})",
        "client_busy": "Téléchargement du client {v}…", "client_failed": "Mise à jour du client impossible : {e}",
        "client_source": "depuis les sources : mise à jour par git",
        "client_toast": "Le client Hydre {v} est disponible.",
        "client_done": "Client mis à jour en {v}.",
        "on": "Activé", "off": "Désactivé",
        "tray_open": "Ouvrir Hydre", "tray_update": "Mettre à jour ({v})", "tray_check": "Chercher les mises à jour",
        "tray_settings": "Réglages", "tray_quit": "Fermer",
        "tray_installed": "{v} dans le jeu", "tray_new": "{v} disponible",
        "toast": "Hydre {v} est disponible.", "toast_installed": "Hydre {v} est installée.",
        "already": "Hydre est déjà ouvert : regardez l'icône près de l'horloge.",
        "cancel": "Annuler", "ok": "OK",
        "qdb": "QuestieDB · pour le module Quêtes",
        "qdb_missing_sub": "base des quêtes, gratuite : sans elle, la rubrique Quêtes reste vide",
        "qdb_source": "Prise chez ses auteurs : github.com/Questie/QuestieDB (version Forever).",
        "qdb_hint": "Jeu ouvert : un /reload ne suffit pas, redémarrage complet après la mise à jour.",
        "qdb_busy": "Téléchargement de QuestieDB {v}…",
        "qdb_done_running": "QuestieDB {v} installée : redémarrez complètement le jeu.",
        "qdb_done_closed": "QuestieDB {v} installée : elle sera là au prochain lancement du jeu.",
        "qdb_failed": "Échec de l'installation de QuestieDB : {e}",
        "qdb_toast": "QuestieDB {v} est disponible (module Quêtes).",
        "qdb_tray": "Mettre à jour QuestieDB ({v})", "qdb_tray_install": "Installer QuestieDB ({v})",
        "manage_qdb": "S'occuper de QuestieDB",
        "manage_qdb_sub": "l'installer et la tenir à jour avec Hydre (module Quêtes)",
    },
    "en": {
        "addon": "Addon", "in_game": "in the game", "not_installed": "not installed",
        "new_version": "new version: {v} · released {d}", "latest": "latest release: {v} · {d}",
        "up_to_date": "up to date · released {d}", "checking": "Checking for updates…",
        "offline": "GitHub unreachable: will try again later.", "update": "Update", "install": "Install",
        "hint_restart": "Game open: full restart after the update (new files).",
        "hint_reload": "Game open: a /reload will do after the update.",
        "downloading": "Downloading and installing {v}…",
        "done_restart": "{v} installed: fully restart the game (new files).",
        "done_reload": "{v} installed: type /reload in game.",
        "done_closed": "{v} installed: it will be there next time you start the game.",
        "failed": "Install failed: {e}", "no_game": "WoW Forever not found",
        "choose_game": "Choose the game folder", "bad_game": "This is not the WoW Forever folder "
                                                             "(pick the _forever_ folder with Wow.exe).",
        "backups": "Backups", "saved": "Hydre settings (all characters)", "restore": "Restore",
        "copies": "{n} copy(ies) · latest {w}", "no_copy": "no copy yet",
        "copy_item": "{w} · before {l}", "copy_item_plain": "{w}",
        "restore_ask": "Restore the Hydre settings copied on {w}?\nThe current settings are copied first.",
        "restore_running": "Close the game first: it rewrites its settings when it closes.",
        "restored": "Settings from {w} restored ({n} file(s)).",
        "previous": "Previous addon version: {v}", "previous_none": "Previous addon version: none",
        "previous_sub": "if the new version causes trouble", "put_back": "Put back",
        "put_back_ask": "Put back version {v} of the addon?", "put_back_done": "{v} put back: restart the game if "
                                                                               "it is open.",
        "notes": "What's new", "settings": "Settings", "new": "new", "installed_tag": "in the game",
        "no_notes": "No notes yet: the client could not read the releases.",
        "startup": "Startup", "autostart": "Start with Windows", "start_min": "Start minimized",
        "start_min_sub": "only the icon next to the clock, no window",
        "close_tray": "The cross minimizes instead of closing", "close_tray_sub": "to quit: right-click the icon » "
                                                                                 "Quit",
        "updates": "Updates", "check": "Check for updates", "check_sub": "at startup, then {f}",
        "freq_0": "at startup only", "freq_1": "every hour", "freq_n": "every {n} h",
        "auto": "Install automatically", "auto_sub": "otherwise: the icon tells you, you click « Update »",
        "game_dir": "Game folder", "change": "Change", "found_auto": "WoW Forever found automatically",
        "dev": "Development PC: addon folder linked to the repository, the client installs nothing there",
        "client": "PC client", "client_ok": "{v} · up to date", "client_new": "{v} · {n} available",
        "client_update": "Update", "client_tray": "Update the client ({v})",
        "client_busy": "Downloading client {v}…", "client_failed": "Client update failed: {e}",
        "client_source": "running from source: update with git",
        "client_toast": "Hydre client {v} is available.",
        "client_done": "Client updated to {v}.",
        "on": "On", "off": "Off",
        "tray_open": "Open Hydre", "tray_update": "Update ({v})", "tray_check": "Check for updates",
        "tray_settings": "Settings", "tray_quit": "Quit",
        "tray_installed": "{v} in the game", "tray_new": "{v} available",
        "toast": "Hydre {v} is available.", "toast_installed": "Hydre {v} is installed.",
        "already": "Hydre is already open: look for the icon next to the clock.",
        "cancel": "Cancel", "ok": "OK",
        "qdb": "QuestieDB · for the Quests module",
        "qdb_missing_sub": "free quest database: without it, the Quests section stays empty",
        "qdb_source": "Taken from its authors: github.com/Questie/QuestieDB (Forever version).",
        "qdb_hint": "Game open: a /reload is not enough, full restart after the update.",
        "qdb_busy": "Downloading QuestieDB {v}…",
        "qdb_done_running": "QuestieDB {v} installed: fully restart the game.",
        "qdb_done_closed": "QuestieDB {v} installed: it will be there next time you start the game.",
        "qdb_failed": "QuestieDB install failed: {e}",
        "qdb_toast": "QuestieDB {v} is available (Quests module).",
        "qdb_tray": "Update QuestieDB ({v})", "qdb_tray_install": "Install QuestieDB ({v})",
        "manage_qdb": "Take care of QuestieDB",
        "manage_qdb_sub": "install it and keep it up to date with Hydre (Quests module)",
    },
}


def ui_lang() -> str:
    try:
        return "fr" if ctypes.windll.kernel32.GetUserDefaultUILanguage() & 0x3FF == 0x0C else "en"
    except (AttributeError, OSError):
        return "fr"


L = TEXTS[ui_lang()]


def caps(s: str) -> str:
    """Petites capitales espacées (« A D D O N »)."""
    return "  ".join(s.upper())


def load_fonts() -> dict:
    """Polices Inter de l'addon, chargées pour ce programme seulement (FR_PRIVATE) ; sinon Segoe UI."""
    fam = {"regular": "Segoe UI", "light": "Segoe UI Light", "medium": "Segoe UI Semibold"}
    try:
        add = ctypes.windll.gdi32.AddFontResourceExW
        ok = all(add(str(FONTS / f"Inter-{w}.ttf"), 0x10, 0) > 0 for w in ("Regular", "Light", "Medium"))
        if ok:
            fam = {"regular": "Inter", "light": "Inter Light", "medium": "Inter Medium"}
    except (AttributeError, OSError):
        pass
    return fam


# --------------------------------------------------------------------------- images (dessinées à 4x, lissées)
def _hex(c: str) -> tuple:
    return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))


def logo_image(size: int, dot: bool = False) -> Image.Image:
    """Logo de la couleur du client (dessin blanc teinté) ; le logo d'origine si la texture teintée manque."""
    try:
        img = Image.open(LOGO_TINT).convert("RGBA").resize((size, size), Image.LANCZOS)
        r, g, b = _hex(C["accent"])
        red, gre, blu, alpha = img.split()
        img = Image.merge("RGBA", (red.point(lambda v: v * r // 255), gre.point(lambda v: v * g // 255),
                                   blu.point(lambda v: v * b // 255), alpha))
    except OSError:
        img = Image.open(LOGO).convert("RGBA").resize((size, size), Image.LANCZOS)
    if dot:
        d = ImageDraw.Draw(img)
        r = max(3, size // 7)
        d.ellipse((size - 2 * r - 1, 0, size - 1, 2 * r), fill=_hex(C["accent"]) + (255,), outline=(26, 27, 29, 255),
                  width=max(1, r // 3))
    return img


def edge_mask(w: int, h: int, ins: int) -> Image.Image:
    """Contour à peine usé (comme les fenêtres d'Hydre) : bord presque droit, quelques petites encoches. Tout ou rien
    (pas de demi-transparence : un liseré de la couleur clé se verrait)."""
    import random
    rnd = random.Random(5)

    def wob():
        return abs(rnd.gauss(0, ins * 0.35)) + (rnd.random() < 0.07) * rnd.uniform(ins * 0.5, ins * 1.6)
    pts = ([(x, ins + wob()) for x in range(0, w + 1, 2)] + [(w - ins - wob(), y) for y in range(0, h + 1, 2)]
           + [(x, h - ins - wob()) for x in range(w, -1, -2)] + [(ins + wob(), y) for y in range(h, -1, -2)])
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return m


def icon_image(kind: str, size: int, color: str, dot: bool = False) -> Image.Image:
    """Feuille de notes ou roue dentée au trait, comme la maquette."""
    import math
    k = 4
    s = size * k
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = _hex(color) + (255,)
    cx = cy = s / 2
    r = s * 0.40
    w = max(2, int(r * 0.16))
    if kind == "min":
        d.line((cx - r * 0.7, cy, cx + r * 0.7, cy), fill=c, width=w)
    elif kind == "close":
        d.line((cx - r * 0.62, cy - r * 0.62, cx + r * 0.62, cy + r * 0.62), fill=c, width=w)
        d.line((cx - r * 0.62, cy + r * 0.62, cx + r * 0.62, cy - r * 0.62), fill=c, width=w)
    elif kind == "refresh":  # flèche en cercle (comme le rechargement de l'addon) : chercher les mises à jour
        rr = r * 0.78
        d.arc((cx - rr, cy - rr, cx + rr, cy + rr), 300, 240, fill=c, width=w)
        a = math.radians(300)
        tx, ty = cx + math.cos(a) * rr, cy + math.sin(a) * rr
        h = r * 0.42
        d.polygon([(tx - h * 0.9, ty - h * 0.55), (tx + h * 0.55, ty - h * 0.85), (tx + h * 0.1, ty + h * 0.75)],
                  fill=c)
    elif kind == "notes":
        d.rounded_rectangle((cx - r * 0.72, cy - r, cx + r * 0.72, cy + r), int(r * 0.25), outline=c, width=w)
        for i in range(3):
            y = cy - r * 0.45 + i * r * 0.45
            d.line((cx - r * 0.38, y, cx + (r * 0.38 if i < 2 else r * 0.1), y), fill=c, width=w)
        if dot:
            rr = s * 0.12
            d.ellipse((s - 2 * rr, 0, s, 2 * rr), fill=_hex(C["accent"]) + (255,))
    else:
        for i in range(8):
            a = i * math.pi / 4
            d.line((cx + math.cos(a) * r * 0.72, cy + math.sin(a) * r * 0.72, cx + math.cos(a) * r,
                    cy + math.sin(a) * r), fill=c, width=int(w * 1.6))
        d.ellipse((cx - r * 0.74, cy - r * 0.74, cx + r * 0.74, cy + r * 0.74), outline=c, width=w)
        d.ellipse((cx - r * 0.28, cy - r * 0.28, cx + r * 0.28, cy + r * 0.28), outline=c, width=w)
    return img.resize((size, size), Image.LANCZOS)


# --------------------------------------------------------------------------- pièces d'interface
class Switch(tk.Canvas):
    """Case à cocher dorée (client 0.4.0, comme les fenêtres d'Hydre) : cochée = case pleine dorée, coche sombre ;
    vide = case sombre au liseré gris."""

    def __init__(self, parent, app, value: bool, on_change):
        self.app = app
        self.w = self.h = app.px(15)
        super().__init__(parent, width=self.w, height=self.h, bg=C["near"], highlightthickness=0, cursor="hand2")
        self.value, self.on_change = value, on_change
        self.bind("<Button-1>", lambda _e: self.toggle())
        self.draw()

    def draw(self):
        self.delete("all")
        k = 4
        s = self.w * k
        img = Image.new("RGBA", (s, s), _hex(C["near"]) + (255,))
        d = ImageDraw.Draw(img)
        if self.value:
            d.rectangle((0, 0, s - 1, s - 1), fill=_hex(C["check"]))
            d.line((s * 0.22, s * 0.52, s * 0.42, s * 0.72, s * 0.8, s * 0.28), fill=(20, 18, 14), width=int(k * 2.2),
                   joint="curve")
        else:
            d.rectangle((0, 0, s - 1, s - 1), fill=_hex(C["btn"]), outline=_hex("#6e6252"), width=int(k * 1.5))
        self._img = ImageTk.PhotoImage(img.resize((self.w, self.h), Image.LANCZOS))
        self.create_image(0, 0, image=self._img, anchor="nw")

    def toggle(self):
        self.value = not self.value
        self.draw()
        self.on_change(self.value)


class App:
    def __init__(self, tray_start: bool):
        self.q: queue.Queue = queue.Queue()
        self.cfg = core.load_config()
        self.busy = ""
        self.status = ("", "text3")
        self.client_busy = ""
        self.client_status = ("", "text3")
        self.qdb_busy = ""
        self.qdb_status = ("", "text3")
        self.checking = False
        core.cleanup_old_exe(core.running_exe())
        if "--updated" in sys.argv:  # relancé par la mise à jour du client : on le dit dans les Réglages
            self.client_status = (L["client_done"].format(v=core.CLIENT_VERSION), "accent")
        self.view = "main"
        self.offline = False
        self.icon = None

        try:
            ctypes.windll.shcore.SetProcessDpiAwareness(1)
            ctypes.windll.shell32.SetCurrentProcessExplicitAppUserModelID("Hydre.Client")
        except (AttributeError, OSError):
            pass
        self.root = tk.Tk()
        self.scale = self.root.winfo_fpixels("1i") / 96
        self.fam = load_fonts()
        self.root.title("Hydre")
        self.root.configure(bg=C["bg"])
        self.root.attributes("-transparentcolor", C["bg"])  # le parchemin de derrière se voit à travers le fond
        self.root.resizable(False, False)
        self.root.overrideredirect(True)  # pas de barre de Windows : nos boutons, en haut à droite
        self._logo_win = ImageTk.PhotoImage(logo_image(self.px(32)))
        self.root.iconphoto(True, self._logo_win)
        self.root.protocol("WM_DELETE_WINDOW", self.on_close)

        game = core.normalize_game_dir(Path(self.cfg["game_dir"])) if self.cfg["game_dir"] else None
        self.found_auto = False
        if not game:
            dirs = core.find_game_dirs()
            if dirs:
                game, self.found_auto = dirs[0], True
                self.cfg["game_dir"] = str(game)
                core.save_config(self.cfg)
        self.state = core.read_state(game)
        set_accent(core.CLASS_COLORS.get(core.last_class(game) or ""))
        self._logo_win = ImageTk.PhotoImage(logo_image(self.px(32)))  # à la couleur du client
        self.root.iconphoto(True, self._logo_win)
        self.make_back()

        self.frame = tk.Frame(self.root, bg=C["bg"])
        self.frame.pack(fill="both", expand=True, padx=1, pady=1)  # 1 px de liseré autour
        self.head = tk.Frame(self.frame, bg=C["bg"])
        self.head.pack(fill="x", padx=(self.px(18), self.px(8)), pady=(self.px(4), 0))  # icônes près du coin
        self.body = tk.Frame(self.frame, bg=C["bg"])
        self.body.pack(fill="both", expand=True, padx=self.px(18), pady=(0, self.px(16)))
        self._timer = None
        self.render()
        self.place_window()
        self.enable_drag()
        self.start_tray()
        hidden = bool(tray_start and self.cfg["start_minimized"] and self.icon)
        self.root.after(10, lambda: self.app_window(show=not hidden))
        self.root.after(100, self.poll)
        if self.cfg["check_updates"]:
            self.check()
        self.schedule()

    # ---- fenêtre sans barre : place, barre des tâches, déplacement
    def place_window(self):
        self.root.update_idletasks()
        w, h = self.root.winfo_reqwidth(), self.root.winfo_reqheight()
        sw, sh = self.root.winfo_screenwidth(), self.root.winfo_screenheight()
        x, y = self.cfg.get("x"), self.cfg.get("y")
        if not (isinstance(x, int) and isinstance(y, int) and 0 <= x < sw - 40 and 0 <= y < sh - 40):
            x, y = (sw - w) // 2, (sh - h) // 3
        self.root.geometry(f"+{x}+{y}")

    def app_window(self, show=True):
        """Fenêtre sans barre de Windows, mais avec son bouton dans la barre des tâches."""
        try:
            u = ctypes.windll.user32
            hwnd = u.GetParent(self.root.winfo_id())
            style = u.GetWindowLongW(hwnd, -20)  # GWL_EXSTYLE
            u.SetWindowLongW(hwnd, -20, (style & ~0x80) | 0x40000)  # sans TOOLWINDOW, avec APPWINDOW
        except (AttributeError, OSError):
            pass
        self.root.withdraw()
        if show:
            self.root.after(10, self.show)

    def enable_drag(self):
        """Tirer n'importe où dans la fenêtre la déplace (un simple clic garde son effet) ; sa place est gardée."""
        self._drag = None

        def in_window(e) -> bool:
            w = e.widget
            return not isinstance(w, str) and w.winfo_class() != "Menu" and w.winfo_toplevel() in (self.root,
                                                                                                    self.back)

        def start(e):
            self._drag = (e.x_root - self.root.winfo_x(), e.y_root - self.root.winfo_y(), False) \
                if in_window(e) else None

        def move(e):
            if self._drag:
                dx, dy, _ = self._drag
                self._drag = (dx, dy, True)
                self.root.geometry(f"+{e.x_root - dx}+{e.y_root - dy}")

        def stop(_e):
            if self._drag and self._drag[2]:
                self.cfg["x"], self.cfg["y"] = self.root.winfo_x(), self.root.winfo_y()
                core.save_config(self.cfg)
            self._drag = None
        self.root.bind_all("<ButtonPress-1>", start, add="+")
        self.root.bind_all("<B1-Motion>", move, add="+")
        self.root.bind_all("<ButtonRelease-1>", stop, add="+")

    def minimize(self):
        if self.icon:  # réduit à l'icône près de l'horloge
            self.root.withdraw()
            return
        self.root.overrideredirect(False)
        self._restore_override = True  # remis par on_map, au retour de la fenêtre
        self.root.iconify()

    # ---- fond en parchemin : une fenêtre derrière le contenu, à sa place et à sa taille
    def make_back(self):
        self.back = tk.Toplevel(self.root, bg=C["out"])
        self.back.overrideredirect(True)
        self.back.attributes("-transparentcolor", C["out"])  # hors du contour usé : rien
        self.back.withdraw()
        self._back_img, self._back_size = None, None
        self._back_label = tk.Label(self.back, bg=C["out"], bd=0, highlightthickness=0)
        self._back_label.pack(fill="both", expand=True)
        self._back_label.bind("<ButtonRelease-1>", self.forward_click)
        self._restore_override = False
        self.root.bind("<Configure>", lambda e: e.widget is self.root and self.sync_back(), add="+")
        self.root.bind("<Map>", self.on_map, add="+")
        self.root.bind("<Unmap>", lambda e: e.widget is self.root and self.back.withdraw(), add="+")

    def on_map(self, e):
        if e.widget is not self.root:
            return
        if self._restore_override:
            self._restore_override = False
            self.root.overrideredirect(True)
        self.sync_back()

    def sync_back(self):
        """Le parchemin suit le contenu ; le contenu appartient à sa fenêtre (Windows le garde alors devant)."""
        if not self.root.winfo_viewable():
            self.back.withdraw()
            return
        w, h = self.root.winfo_width(), self.root.winfo_height()
        if w < 10 or h < 10:
            return
        if self._back_size != (w, h):
            self._back_size = (w, h)
            try:  # le milieu de la texture (son bord rongé, étiré, ferait trop déchiré ici)
                pp = Image.open(PARCHMENT).convert("RGB")
                k = pp.width // 10
                pp = pp.crop((k, k, pp.width - k, pp.height - k)).resize((w, h), Image.LANCZOS)
            except OSError:
                pp = Image.new("RGB", (w, h), _hex(C["tile"]))
            base = Image.new("RGB", (w, h), _hex(C["out"]))
            base.paste(pp, (0, 0), edge_mask(w, h, self.px(3)))
            self._back_img = ImageTk.PhotoImage(base)
            self._back_label.configure(image=self._back_img)
        self.back.geometry(f"{w}x{h}+{self.root.winfo_rootx()}+{self.root.winfo_rooty()}")
        if not self.back.winfo_viewable():
            self.back.deiconify()
        try:
            u = ctypes.windll.user32
            setp = getattr(u, "SetWindowLongPtrW", u.SetWindowLongW)
            front, behind = u.GetParent(self.root.winfo_id()), u.GetParent(self.back.winfo_id())
            setp(front, -8, behind)  # GWLP_HWNDPARENT : propriétaire = le parchemin, toujours derrière
        except (AttributeError, OSError):
            pass
        self.root.lift()

    def widget_at(self, x: int, y: int):
        """Élément du contenu sous le pointeur (le plus profond), même là où son fond est transparent."""
        def find(w):
            for c in reversed(w.winfo_children()):
                if isinstance(c, tk.Toplevel) or not c.winfo_ismapped():
                    continue
                cx, cy = c.winfo_rootx(), c.winfo_rooty()
                if cx <= x < cx + c.winfo_width() and cy <= y < cy + c.winfo_height():
                    return find(c) or c
            return None
        return find(self.root)

    def forward_click(self, e):
        """Un clic passé à travers le fond transparent arrive au parchemin : il est rendu à l'élément du dessus."""
        if self._drag and self._drag[2]:
            return  # c'était un déplacement de la fenêtre
        w = self.widget_at(e.x_root, e.y_root)
        if w is not None:
            w.event_generate("<Button-1>", x=e.x_root - w.winfo_rootx(), y=e.y_root - w.winfo_rooty())
            w.event_generate("<ButtonRelease-1>", x=e.x_root - w.winfo_rootx(), y=e.y_root - w.winfo_rooty())

    # ---- outils
    def px(self, v: float) -> int:
        return int(round(v * self.scale))

    def font(self, size: float, weight: str = "regular"):
        return (self.fam[weight], -self.px(size))

    def text(self, parent, s: str, size=10.5, color="text", weight="regular", **kw):
        return tk.Label(parent, text=s, bg=C["bg"], fg=C[color], font=self.font(size * 1.2, weight), anchor="w",
                        justify="left", **kw)

    def label(self, parent, s: str):
        return self.text(parent, caps(s), 8.5, "text2")

    def button(self, parent, s: str, cmd, primary=True, enabled=True):
        """Bouton comme ceux de l'addon : principal = texte et liseré turquoise ; secondaire = texte gris clair,
        liseré gris ; au survol, texte et liseré turquoise sur un léger fond turquoise (8 %)."""
        fg = C["text"] if primary else (C["text2"] if enabled else C["text3"])
        edge = C["accent"] if primary else (C["line2"] if enabled else C["line"])
        size, pad = (13, (14, 5)) if primary else (11, (10, 2))
        b = tk.Label(parent, text=s, bg=C["btn"], fg=fg, font=self.font(size), padx=self.px(pad[0]),
                     pady=self.px(pad[1]), highlightthickness=1, highlightbackground=edge, highlightcolor=edge)
        if enabled:
            b.configure(cursor="hand2")
            b.bind("<Enter>", lambda _e: b.configure(bg=C["hover_accent"], fg=C["accent"],
                                                     highlightbackground=C["accent"]))
            b.bind("<Leave>", lambda _e: b.configure(bg=C["btn"], fg=fg, highlightbackground=edge))
            b.bind("<Button-1>", lambda _e: cmd())
        return b

    def line(self, parent, top=14, bottom=14):
        tk.Frame(parent, bg=C["line2"], height=1).pack(fill="x", pady=(self.px(top), self.px(bottom)))

    def run_bg(self, fn, done):
        def work():
            try:
                self.q.put(("done", done, fn(), None))
            except Exception as e:  # noqa: BLE001 : toute erreur est montrée au joueur
                self.q.put(("done", done, None, e))
        threading.Thread(target=work, daemon=True).start()

    def poll(self):
        try:
            while True:
                msg = self.q.get_nowait()
                if msg[0] == "done":
                    msg[1](msg[2], msg[3])
                elif msg[0] == "show":
                    self.show(msg[1] if len(msg) > 1 else None)
                elif msg[0] == "update":
                    self.install()
                elif msg[0] == "check":
                    self.check()
                elif msg[0] == "quit":
                    self.quit()
                elif msg[0] == "menu":
                    self.tray_menu()
        except queue.Empty:
            pass
        self.root.after(100, self.poll)

    # ---- fenêtre
    def show(self, view=None):
        if view:
            self.set_view(view)
        self.root.deiconify()
        self.root.lift()
        self.root.focus_force()

    def on_close(self):
        if self.cfg["close_to_tray"] and self.icon:
            self.root.withdraw()
        else:
            self.quit()

    def quit(self):
        if self.icon:
            self.icon.stop()
        self.root.destroy()

    def set_view(self, view: str):
        self.view = "main" if self.view == view else view
        if self.view == "notes" and self.state.latest:
            self.cfg["notes_seen"] = self.state.latest.version
            core.save_config(self.cfg)
            self.refresh_tray()
        self.render()

    def notes_unread(self) -> bool:
        r = self.state.latest
        return bool(r and core.newer(r.version, self.cfg["notes_seen"]))

    def render(self):
        for w in self.head.winfo_children() + self.body.winfo_children():
            w.destroy()
        self.render_head()
        {"main": self.render_main, "notes": self.render_notes, "settings": self.render_settings}[self.view]()
        # même largeur pour toutes les vues ; la hauteur suit le contenu
        self.root.update_idletasks()
        self.root.geometry(f"{self.px(500)}x{max(self.root.winfo_reqheight(), self.px(260))}")

    def render_head(self):
        row = tk.Frame(self.head, bg=C["bg"])
        row.pack(fill="x")
        self._logo = ImageTk.PhotoImage(logo_image(self.px(22)))
        tk.Label(row, image=self._logo, bg=C["bg"]).pack(side="left", pady=(self.px(8), 0))
        self.text(row, " ".join("HYDRE"), 10.5, "text").pack(side="left", padx=(self.px(10), 0), pady=(self.px(8), 0))
        if self.view != "main":
            self.text(row, "·  " + L[self.view], 9.5, "text2").pack(side="left", padx=(self.px(12), 0), pady=(self.px(8), 0))
        self._icons = []

        def icon(kind, cmd, white=False, dot=False, gap=6):
            imgs = [ImageTk.PhotoImage(icon_image(kind, self.px(12), C[c], dot=dot)) for c in
                    (("white", "white") if white else ("accent", "white"))]
            self._icons += imgs
            b = tk.Label(row, image=imgs[0], bg=C["near"], cursor="hand2")
            b.pack(side="right", anchor="n", padx=(self.px(gap), 0))  # plus haut que le titre
            b.bind("<Enter>", lambda _e: b.configure(image=imgs[1]))
            b.bind("<Leave>", lambda _e: b.configure(image=imgs[0]))
            b.bind("<Button-1>", lambda _e: cmd())
        # de droite à gauche : fermer, réduire, puis (un peu plus loin) réglages et quoi de neuf
        icon("close", self.on_close)
        icon("min", self.minimize)
        icon("gear", lambda: self.set_view("settings"), white=self.view == "settings", gap=14)
        icon("notes", lambda: self.set_view("notes"), white=self.view == "notes",
             dot=self.notes_unread() and self.view != "notes")
        icon("refresh", self.check, white=self.checking)  # blanche pendant la recherche
        tk.Frame(self.head, bg=C["line2"], height=1).pack(fill="x", padx=(0, self.px(10)), pady=(self.px(14), 0))

    # ---- vue principale
    def render_main(self):
        b = self.body
        st = self.state
        self.label(b, L["addon"]).pack(fill="x", pady=(self.px(22), self.px(6)))
        if not st.game_dir:
            self.text(b, L["no_game"], 13).pack(fill="x")
            row = tk.Frame(b, bg=C["bg"])
            row.pack(fill="x", pady=(self.px(14), 0))
            self.button(row, L["choose_game"], self.choose_game).pack(side="left")
            return
        top = tk.Frame(b, bg=C["bg"])
        top.pack(fill="x")
        left = tk.Frame(top, bg=C["bg"])
        left.pack(side="left", fill="x", expand=True)
        vrow = tk.Frame(left, bg=C["bg"])
        vrow.pack(fill="x")
        self.text(vrow, st.installed or "—", 20, "text", "light").pack(side="left")
        self.text(vrow, L["in_game"] if st.installed else L["not_installed"], 10.5, "text2").pack(
            side="left", padx=(self.px(10), 0), pady=(self.px(8), 0))
        r, upd = st.latest, st.update
        if upd:
            sub, color = L["new_version"].format(v=upd.version, d=upd.date), "accent"
        elif r and st.dev:
            sub, color = L["latest"].format(v=r.version, d=r.date), "text3"
        elif r:
            sub, color = L["up_to_date"].format(d=r.date), "text3"
        else:
            sub, color = "", "text3"
        if sub:
            self.text(left, sub, 10, color).pack(fill="x")
        if upd and not self.busy:
            self.button(top, L["update"] if st.installed else L["install"], self.install).pack(side="right",
                                                                                                   anchor="n")
        # ligne d'état : action en cours, résultat, ou ce qu'il faudra faire en jeu
        msg, col = self.busy, "text2"
        if not msg and self.status[0]:
            msg, col = self.status
        elif not msg and upd:
            msg = L["hint_restart"] if (st.restart_needed() or not st.installed) else L["hint_reload"]
            col = "text3"
        elif not msg and self.offline:
            msg, col = L["offline"], "text3"
        elif not msg and not st.checked and self.cfg["check_updates"]:
            msg, col = L["checking"], "text3"
        if msg:
            self.text(b, msg, 9.5, col, wraplength=self.px(450)).pack(fill="x", pady=(self.px(12), 0))
        self.line(b, 22, 0)
        if self.cfg.get("manage_qdb", True):
            self.render_qdb(b)
        # sauvegardes
        self.label(b, L["backups"]).pack(fill="x", pady=(self.px(22), self.px(8)))
        backups = core.list_backups()
        row = tk.Frame(b, bg=C["bg"])
        row.pack(fill="x")
        self.text(row, L["saved"], 10.5).pack(side="left")
        self.button(row, L["restore"], self.restore_menu, primary=False, enabled=bool(backups)).pack(side="right")
        sub = L["copies"].format(n=len(backups), w=backups[0].when) if backups else L["no_copy"]
        self.text(b, sub, 9, "text3").pack(fill="x")
        prev = core.previous_version()
        row = tk.Frame(b, bg=C["bg"])
        row.pack(fill="x", pady=(self.px(14), 0))
        self.text(row, L["previous"].format(v=prev) if prev else L["previous_none"], 10.5,
                  "text" if prev and not st.dev else "text3").pack(side="left")
        self.button(row, L["put_back"], self.put_back, primary=False, enabled=bool(prev) and not st.dev and not self.busy).pack(
            side="right")
        self.text(b, L["previous_sub"], 9, "text3").pack(fill="x")

    def render_qdb(self, b):
        """QuestieDB (base du module Quêtes) : version dans le jeu, Installer ou Mettre à jour."""
        st = self.state
        self.label(b, L["qdb"]).pack(fill="x", pady=(self.px(22), self.px(6)))
        top = tk.Frame(b, bg=C["bg"])
        top.pack(fill="x")
        left = tk.Frame(top, bg=C["bg"])
        left.pack(side="left", fill="x", expand=True)
        upd = st.qdb_update
        if st.qdb_installed:
            vrow = tk.Frame(left, bg=C["bg"])
            vrow.pack(fill="x")
            self.text(vrow, st.qdb_installed, 20, "text", "light").pack(side="left")
            self.text(vrow, L["in_game"], 10.5, "text2").pack(side="left", padx=(self.px(10), 0),
                                                               pady=(self.px(8), 0))
            r = st.qdb_latest
            if upd:
                self.text(left, L["new_version"].format(v=upd.version, d=upd.date), 10, "accent").pack(fill="x")
            elif r:
                self.text(left, L["up_to_date"].format(d=r.date), 10, "text3").pack(fill="x")
        else:
            self.text(left, L["not_installed"], 15, "text2", "light").pack(fill="x")
            self.text(left, L["qdb_missing_sub"], 9.5, "text3", wraplength=self.px(330)).pack(fill="x")
        if upd and not self.qdb_busy:
            self.button(top, L["update"] if st.qdb_installed else L["install"], self.install_qdb).pack(
                side="right", anchor="n")
        msg, col = self.qdb_busy, "text2"
        if not msg and self.qdb_status[0]:
            msg, col = self.qdb_status
        elif not msg and upd and st.qdb_installed:
            msg, col = L["qdb_hint"], "text3"
        elif not msg and not st.qdb_installed:
            msg, col = L["qdb_source"], "text3"
        if msg:
            self.text(b, msg, 9.5, col, wraplength=self.px(450)).pack(fill="x", pady=(self.px(12), 0))
        self.line(b, 22, 0)

    # ---- Quoi de neuf
    def render_notes(self):
        outer = tk.Frame(self.body, bg=C["bg"])
        outer.pack(fill="both", expand=True, pady=(self.px(10), 0))
        cv = tk.Canvas(outer, bg=C["bg"], highlightthickness=0, width=self.px(462), height=self.px(380))
        cv.pack(fill="both", expand=True)
        inner = tk.Frame(cv, bg=C["bg"])
        cv.create_window(0, 0, window=inner, anchor="nw", width=self.px(462))
        inner.bind("<Configure>", lambda _e: cv.configure(scrollregion=cv.bbox("all")))
        cv.bind_all("<MouseWheel>", lambda e: cv.yview_scroll(int(-e.delta / 120), "units")
                    if self.view == "notes" else None)
        if not self.state.releases:
            self.text(inner, L["no_notes"], 10, "text3").pack(fill="x", pady=(self.px(12), 0))
        for r in self.state.releases:
            head = tk.Frame(inner, bg=C["bg"])
            head.pack(fill="x", pady=(self.px(12), self.px(4)))
            self.text(head, r.version, 13, "text", "medium").pack(side="left")
            self.text(head, r.date, 9, "text3").pack(side="left", padx=(self.px(10), 0), pady=(self.px(4), 0))
            tag = ""
            if core.newer(r.version, self.state.installed) and not self.state.dev:
                tag, col = L["new"], "accent"
            elif r.version == self.state.installed:
                tag, col = L["installed_tag"], "text2"
            if tag:
                self.text(head, tag, 9, col).pack(side="right")
            new = core.newer(r.version, self.state.installed)
            for line in core.note_lines(r.notes):
                self.text(inner, line, 10, "text" if new else "text2", wraplength=self.px(455)).pack(
                    fill="x", pady=(0, self.px(3)))

    # ---- Réglages
    def option(self, parent, key: str, title: str, sub: str = "", apply=None, sub_cmd=None):
        row = tk.Frame(parent, bg=C["bg"])
        row.pack(fill="x", pady=(self.px(10), 0))
        on = bool(self.cfg[key])
        left = tk.Frame(row, bg=C["bg"])
        left.pack(side="left", fill="x", expand=True)
        t = self.text(left, title, 10.5, "text" if on else "text2")
        t.pack(fill="x")
        if sub and sub_cmd:  # sous-titre qui ouvre un choix
            link = self.text(left, sub + "  \u25be", 9, "text2", cursor="hand2")
            link.pack(fill="x")
            link.bind("<Enter>", lambda _e: link.configure(fg=C["text"]))
            link.bind("<Leave>", lambda _e: link.configure(fg=C["text2"]))
            link.bind("<Button-1>", lambda _e: sub_cmd())
        elif sub:
            self.text(left, sub, 9, "text3").pack(fill="x")
        def change(v):
            self.cfg[key] = v
            core.save_config(self.cfg)
            t.configure(fg=C["text" if v else "text2"])
            if apply:
                apply(v)
        Switch(row, self, on, change).pack(side="right", anchor="n", pady=(self.px(3), 0))

    def render_settings(self):
        b = self.body
        st = self.state

        def autostart(v):
            try:
                core.set_autostart(v)
            except OSError as e:
                self.dialog(str(e))

        self.label(b, L["startup"]).pack(fill="x", pady=(self.px(22), 0))
        self.option(b, "autostart", L["autostart"], apply=autostart)
        self.option(b, "start_minimized", L["start_min"], L["start_min_sub"])
        self.option(b, "close_to_tray", L["close_tray"], L["close_tray_sub"])
        self.line(b, 18, 0)
        self.label(b, L["updates"]).pack(fill="x", pady=(self.px(20), 0))
        self.option(b, "check_updates", L["check"], L["check_sub"].format(f=self.freq_text()),
                    apply=self.check_changed, sub_cmd=self.freq_menu)
        self.option(b, "auto_install", L["auto"], L["auto_sub"])
        self.option(b, "manage_qdb", L["manage_qdb"], L["manage_qdb_sub"], apply=self.qdb_changed)
        self.line(b, 18, 0)
        row = tk.Frame(b, bg=C["bg"])
        row.pack(fill="x", pady=(self.px(20), self.px(6)))
        self.label(row, L["game_dir"]).pack(side="left")
        self.button(row, L["change"], self.choose_game, primary=False).pack(side="right")
        self.text(b, str(st.game_dir) if st.game_dir else L["no_game"], 10.5,
                  "text" if st.game_dir else "text3").pack(fill="x")
        if st.dev:
            row = tk.Frame(b, bg=C["bg"])
            row.pack(fill="x", pady=(self.px(4), 0))
            self.text(row, "●", 7, "gold").pack(side="left")
            self.text(row, L["dev"], 9, "text2", wraplength=self.px(430)).pack(side="left", padx=(self.px(6), 0))
        elif self.found_auto:
            self.text(b, L["found_auto"], 9, "text3").pack(fill="x")
        self.line(b, 18, 0)
        row = tk.Frame(b, bg=C["bg"])
        row.pack(fill="x", pady=(self.px(20), 0))
        self.label(row, L["client"]).pack(side="left")
        rel = self.client_update()
        if rel and core.running_exe() and not self.client_busy:
            self.button(row, L["client_update"], self.update_client).pack(side="right")
        cv, _url = core.latest_client(st.releases)
        s = L["client_new"].format(v=core.CLIENT_VERSION, n=cv) if core.newer(cv, core.CLIENT_VERSION) else (
            L["client_ok"].format(v=core.CLIENT_VERSION) if st.checked else core.CLIENT_VERSION)
        self.text(row, s, 9.5, "accent" if rel else "text2").pack(side="right", padx=(0, self.px(12) if rel and
                                                                                         core.running_exe() else 0))
        msg = self.client_busy or self.client_status[0]
        if msg:
            self.text(b, msg, 9, "text2" if self.client_busy else self.client_status[1],
                      wraplength=self.px(450)).pack(fill="x", pady=(self.px(6), 0))
        elif rel and not core.running_exe():
            self.text(b, L["client_source"], 9, "text3").pack(fill="x", pady=(self.px(6), 0))

    # ---- actions
    def choose_game(self):
        path = filedialog.askdirectory(title=L["game_dir"])
        if not path:
            return
        game = core.normalize_game_dir(Path(path))
        if not game:
            self.dialog(L["bad_game"])
            return
        self.cfg["game_dir"] = str(game)
        core.save_config(self.cfg)
        self.found_auto = False
        self.state = core.read_state(game, self.state.releases, self.state.qdb_latest)
        self.state.checked = bool(self.state.releases)
        self.render()
        self.refresh_tray()

    def fetch(self):
        releases = core.fetch_releases()
        qdb = self.state.qdb_latest
        if self.cfg.get("manage_qdb", True):
            try:
                qdb = core.fetch_qdb()
            except Exception:  # noqa: BLE001 : QuestieDB injoignable, on garde ce qu'on savait
                pass
        return releases, qdb

    def check(self):
        if self.checking:
            return

        def done(result, err):
            self.checking = False
            qdb = self.state.qdb_latest
            if err:
                self.offline = True
                releases = self.state.releases
            else:
                self.offline = False
                releases, qdb = result
            self.state = core.read_state(self.state.game_dir, releases, qdb)
            self.state.checked = not err
            upd = self.state.update
            if upd and self.cfg["notified"] != upd.version:
                self.cfg["notified"] = upd.version
                core.save_config(self.cfg)
                self.notify(L["toast"].format(v=upd.version))
            if upd and self.cfg["auto_install"] and not self.busy:
                self.install()
            crel = self.client_update()
            if crel and core.running_exe() and self.cfg.get("client_notified") != crel.client_version:
                self.cfg["client_notified"] = crel.client_version
                core.save_config(self.cfg)
                self.notify(L["client_toast"].format(v=crel.client_version))
            qupd = self.qdb_update()
            if qupd and self.state.qdb_installed and self.cfg.get("qdb_notified") != qupd.version:
                self.cfg["qdb_notified"] = qupd.version
                core.save_config(self.cfg)
                self.notify(L["qdb_toast"].format(v=qupd.version))
            if qupd and self.state.qdb_installed and self.cfg["auto_install"] and not self.state.dev \
                    and not self.qdb_busy:
                self.install_qdb()
            self.render()
            self.refresh_tray()
        self.checking = True
        if self.view != "notes":  # pas de saut dans la liste des notes en cours de lecture
            self.render()
        self.run_bg(self.fetch, done)

    def qdb_update(self):
        """Nouvelle QuestieDB à installer, si le client s'en occupe (ou None)."""
        return self.state.qdb_update if self.cfg.get("manage_qdb", True) else None

    def qdb_changed(self, on: bool):
        if on:
            self.check()
        else:
            self.render()
            self.refresh_tray()

    def install_qdb(self):
        upd = self.qdb_update()
        if not upd or self.qdb_busy or not self.state.game_dir:
            return
        self.qdb_busy = L["qdb_busy"].format(v=upd.version)
        self.qdb_status = ("", "text3")
        self.render()

        def done(version, err):
            self.qdb_busy = ""
            if err:
                self.qdb_status = (L["qdb_failed"].format(e=err), "red")
            else:
                key = "qdb_done_running" if core.game_running() else "qdb_done_closed"
                self.qdb_status = (L[key].format(v=version), "accent")
            self.state = core.read_state(self.state.game_dir, self.state.releases, self.state.qdb_latest)
            self.state.checked = True
            self.render()
            self.refresh_tray()
        self.run_bg(lambda: core.download_qdb(self.state.game_dir, upd), done)

    def freq_text(self, h=None) -> str:
        h = self.cfg.get("check_hours", 6) if h is None else h
        return L["freq_0"] if h == 0 else (L["freq_1"] if h == 1 else L["freq_n"].format(n=h))

    def freq_menu(self):
        cur = self.cfg.get("check_hours", 6)
        self.popup([(self.freq_text(h), lambda x=h: self.set_freq(x), "text", h == cur) for h in FREQS])

    def set_freq(self, h: int):
        self.cfg["check_hours"] = h
        core.save_config(self.cfg)
        self.schedule()
        self.render()

    def check_changed(self, on: bool):
        if on:
            self.check()
        self.schedule()

    def schedule(self):
        """Prochaine recherche des mises à jour, selon la fréquence choisie."""
        if self._timer:
            self.root.after_cancel(self._timer)
            self._timer = None
        h = self.cfg.get("check_hours", 6)
        if self.cfg["check_updates"] and h:
            self._timer = self.root.after(h * 3600 * 1000, self.periodic)

    def periodic(self):
        self._timer = None
        if self.cfg["check_updates"]:
            self.check()
        self.schedule()

    def install(self):
        upd = self.state.update
        if not upd or self.busy or not self.state.game_dir:
            return
        restart = self.state.restart_needed() or not self.state.installed
        self.busy = L["downloading"].format(v=upd.version)
        self.status = ("", "text3")
        self.render()

        def done(version, err):
            self.busy = ""
            if err:
                self.status = (L["failed"].format(e=err), "red")
            else:
                key = ("done_restart" if restart else "done_reload") if core.game_running() else "done_closed"
                self.status = (L[key].format(v=version), "accent")
                if not self.root.winfo_viewable():
                    self.notify(L["toast_installed"].format(v=version))
            self.state = core.read_state(self.state.game_dir, self.state.releases, self.state.qdb_latest)
            self.state.checked = True
            self.render()
            self.refresh_tray()
        self.run_bg(lambda: core.download_and_install(self.state.game_dir, upd), done)

    def client_update(self):
        """Publication qui porte un client plus récent que celui-ci (ou None)."""
        rel = core.latest_client_release(self.state.releases)
        return rel if rel and core.newer(rel.client_version, core.CLIENT_VERSION) else None

    def update_client(self):
        """Télécharge le nouveau client, le met à la place de celui-ci, le lance et se ferme."""
        rel, exe = self.client_update(), core.running_exe()
        if not rel or not exe or self.client_busy:
            return
        self.client_busy = L["client_busy"].format(v=rel.client_version)
        self.client_status = ("", "text3")
        self.show("settings") if self.view != "settings" else self.render()

        def done(_r, err):
            self.client_busy = ""
            if err:
                self.client_status = (L["client_failed"].format(e=err), "red")
                self.render()
                return
            self.restart_client(exe)
        self.run_bg(lambda: core.swap_exe(exe, core.download_client(rel)), done)

    def restart_client(self, exe):
        """Lance le nouveau client (il attend que celui-ci ait libéré sa place) puis ferme celui-ci."""
        import subprocess
        args = [str(exe), "--updated"] + (["--tray"] if not self.root.winfo_viewable() else [])
        try:
            SERVER.close()
        except OSError:
            pass
        # le nouveau client démarre « à neuf » : sans les réglages internes de l'exe en cours (PyInstaller), sinon il
        # reprend le dossier temporaire de celui-ci, qui ne peut plus l'effacer en se fermant (avertissement)
        import os
        env = {k: v for k, v in os.environ.items() if not k.startswith(("_MEI", "_PYI"))}
        env["PYINSTALLER_RESET_ENVIRONMENT"] = "1"
        flags = getattr(subprocess, "DETACHED_PROCESS", 0) | getattr(subprocess, "CREATE_NEW_PROCESS_GROUP", 0)
        subprocess.Popen(args, close_fds=True, env=env, creationflags=flags)
        self.quit()

    def restore_menu(self):
        items = []
        for bk in core.list_backups():
            s = L["copy_item"].format(w=bk.when, l=bk.label) if bk.label else L["copy_item_plain"].format(w=bk.when)
            items.append((s, lambda x=bk: self.restore(x), "text", False))
        self.popup(items, right=True)

    def restore(self, bk):
        if core.game_running():
            self.dialog(L["restore_running"])
            return
        self.dialog(L["restore_ask"].format(w=bk.when), L["restore"], lambda: self.do_restore(bk))

    def do_restore(self, bk):
        core.backup_saved(self.state.game_dir, "restaurer")
        n = core.restore_backup(self.state.game_dir, bk)
        self.status = (L["restored"].format(w=bk.when, n=n), "accent")
        self.render()

    def put_back(self):
        prev = core.previous_version()
        if prev:
            self.dialog(L["put_back_ask"].format(v=prev), L["put_back"], self.do_put_back)

    def do_put_back(self):
        try:
            v = core.restore_previous(self.state.game_dir)
            self.status = (L["put_back_done"].format(v=v), "accent")
        except (OSError, core.InstallError) as e:
            self.status = (L["failed"].format(e=e), "red")
        self.state = core.read_state(self.state.game_dir, self.state.releases, self.state.qdb_latest)
        self.state.checked = True
        self.render()
        self.refresh_tray()

    def dialog(self, message: str, action: str = "", on_yes=None):
        """Confirmation (action : bouton turquoise, plus « Annuler ») ou simple message (« OK »), au style de la
        fenêtre : fond sombre, fin liseré, centrée sur la fenêtre (ou sur l'écran si elle est cachée)."""
        if getattr(self, "_dialog", None):
            self._dialog.destroy()
        top = tk.Toplevel(self.root, bg=C["edge"])
        top.overrideredirect(True)
        top.attributes("-topmost", True)
        self._dialog = top
        box = tk.Frame(top, bg=C["bg"])
        box.pack(padx=1, pady=1)
        inner = tk.Frame(box, bg=C["bg"])
        inner.pack(padx=self.px(22), pady=(self.px(20), self.px(18)))
        self._dlg_logo = ImageTk.PhotoImage(logo_image(self.px(18)))
        tk.Label(inner, image=self._dlg_logo, bg=C["bg"]).pack(anchor="w")
        self.text(inner, message, 10.5, "text", wraplength=self.px(340)).pack(fill="x", pady=(self.px(12), 0))

        def close(_e=None):
            if self._dialog is top:
                self._dialog = None
            top.destroy()

        def yes(_e=None):
            close()
            if on_yes:
                on_yes()
        row = tk.Frame(inner, bg=C["bg"])
        row.pack(fill="x", pady=(self.px(18), 0))
        if on_yes:
            self.button(row, action, yes).pack(side="right")
            self.button(row, L["cancel"], close, primary=False).pack(side="right", padx=(0, self.px(10)))
        else:
            self.button(row, L["ok"], close).pack(side="right")
        top.update_idletasks()
        w, h = top.winfo_reqwidth(), top.winfo_reqheight()
        if self.root.winfo_viewable():
            x = self.root.winfo_rootx() + (self.root.winfo_width() - w) // 2
            y = self.root.winfo_rooty() + (self.root.winfo_height() - h) // 3
        else:
            x, y = (self.root.winfo_screenwidth() - w) // 2, (self.root.winfo_screenheight() - h) // 3
        top.geometry(f"+{x}+{y}")
        top.bind("<Escape>", close)
        top.bind("<Return>", yes)
        top.focus_force()
        top.grab_set()  # la fenêtre attend la réponse

    # ---- icône près de l'horloge
    def start_tray(self):
        """Icône près de l'horloge. Sous Windows, les clics sont pris avant pystray : clic gauche ouvre la fenêtre,
        clic droit ouvre le menu d'Hydre (dessiné comme l'addon) au lieu du menu gris de Windows."""
        if not pystray:
            return
        app = self
        base = pystray.Icon

        class TrayIcon(base):
            def _on_notify(self, wparam, lparam):
                if lparam == 0x0202:  # WM_LBUTTONUP
                    app.q.put(("show",))
                elif lparam == 0x0205:  # WM_RBUTTONUP
                    app.q.put(("menu",))
                else:
                    super()._on_notify(wparam, lparam)

        own = hasattr(base, "_on_notify")  # pystray pour Windows (version fixée dans la publication)
        menu = None
        if not own:  # autre système : menu de pystray
            M = pystray.MenuItem
            menu = pystray.Menu(
                M(L["tray_open"], lambda: self.q.put(("show",)), default=True),
                M(L["tray_check"], lambda: self.q.put(("check",))),
                M(L["tray_settings"], lambda: self.q.put(("show", "settings"))),
                pystray.Menu.SEPARATOR,
                M(L["tray_quit"], lambda: self.q.put(("quit",))),
            )
        self.icon = (TrayIcon if own else base)("Hydre", logo_image(64, dot=bool(self.state.update)), self.tray_title(),
                                                 menu)
        self.icon.run_detached()

    def tray_menu(self):
        """Menu du clic droit sur l'icône : s'ouvre au-dessus du pointeur, à sa gauche."""
        upd = self.state.update
        items = [(L["tray_open"], self.show, "text", False)]
        if upd and not self.busy:
            items.append((L["tray_update"].format(v=upd.version), self.install, "accent", False))
        crel = self.client_update()
        if crel and core.running_exe() and not self.client_busy:
            items.append((L["client_tray"].format(v=crel.client_version), self.update_client, "accent", False))
        qupd = self.qdb_update()
        if qupd and not self.qdb_busy:
            key = "qdb_tray" if self.state.qdb_installed else "qdb_tray_install"
            items.append((L[key].format(v=qupd.version), self.install_qdb, "accent", False))
        items += [(L["tray_check"], self.check, "text", False),
                  (L["tray_settings"], lambda: self.show("settings"), "text", False),
                  None,
                  (L["tray_quit"], self.quit, "text", False)]
        self.popup(items, above=True, right=True)

    def popup(self, items, above=False, right=False):
        """Menu au style d'Hydre (celui de la fenêtre) : fond sombre, fin liseré, survol plus clair, point turquoise
        devant le choix en cours. items : (texte, action, couleur, choisi) ou None (trait). S'ouvre au pointeur
        (above : au-dessus, right : à sa gauche) et se ferme dès qu'on clique ailleurs ou sur Échap."""
        if getattr(self, "_menu", None):
            self._menu.destroy()
        top = tk.Toplevel(self.root, bg=C["edge"])
        top.overrideredirect(True)
        top.attributes("-topmost", True)
        self._menu = top
        box = tk.Frame(top, bg=C["tip"])
        box.pack(padx=1, pady=1)

        def close(_e=None):
            if self._menu is top:
                self._menu = None
            top.destroy()

        def run(fn):
            close()
            fn()

        tk.Frame(box, bg=C["tip"], height=self.px(5)).pack(fill="x")
        for it in items:
            if it is None:
                tk.Frame(box, bg=C["line2"], height=1).pack(fill="x", padx=self.px(12), pady=self.px(5))
                continue
            text, fn, color, chosen = it
            row = tk.Frame(box, bg=C["tip"], cursor="hand2")
            row.pack(fill="x")
            dot = tk.Label(row, text="\u2022" if chosen else "", bg=C["tip"], fg=C["accent"], font=self.font(12),
                           width=2)
            dot.pack(side="left", padx=(self.px(4), 0))
            lab = tk.Label(row, text=text, bg=C["tip"], fg=C[color], font=self.font(12), anchor="w",
                           padx=0, pady=self.px(4))
            lab.pack(side="left", fill="x", expand=True, padx=(0, self.px(16)))
            hover_fg = C["accent"] if color == "accent" else C["white"]
            for w in (row, dot, lab):
                w.bind("<Enter>", lambda _e, r=row, d=dot, la=lab, h=hover_fg: (
                    r.configure(bg=C["hover"]), d.configure(bg=C["hover"]), la.configure(bg=C["hover"], fg=h)))
                w.bind("<Leave>", lambda _e, r=row, d=dot, la=lab, c=color: (
                    r.configure(bg=C["tip"]), d.configure(bg=C["tip"]), la.configure(bg=C["tip"], fg=C[c])))
                w.bind("<ButtonRelease-1>", lambda _e, f=fn: run(f))
        tk.Frame(box, bg=C["tip"], height=self.px(5)).pack(fill="x")
        top.update_idletasks()
        x, y = self.root.winfo_pointerxy()
        w, h = top.winfo_reqwidth(), top.winfo_reqheight()
        top.geometry(f"+{max(0, x - w if right else x)}+{max(0, y - h if above else y)}")
        top.bind("<FocusOut>", close)
        top.bind("<Escape>", close)
        try:  # au premier plan, sinon Windows ne lui donne pas le focus (et il ne se fermerait pas)
            ctypes.windll.user32.SetForegroundWindow(ctypes.windll.user32.GetParent(top.winfo_id()))
        except (AttributeError, OSError):
            pass
        top.focus_force()

    def tray_title(self) -> str:
        """Bulle au survol de l'icône : version de l'addon dans le jeu, et la nouvelle s'il y en a une."""
        st = self.state
        s = "Hydre"
        if st.installed:
            s += " " + L["tray_installed"].format(v=st.installed)
        if st.update:
            s += " · " + L["tray_new"].format(v=st.update.version)
        return s

    def refresh_tray(self):
        if self.icon:
            self.icon.icon = logo_image(64, dot=bool(self.state.update or self.qdb_update()))
            self.icon.title = self.tray_title()

    def notify(self, msg: str):
        if self.icon:
            try:
                self.icon.notify(msg, "Hydre")
            except Exception:  # noqa: BLE001 : bulle facultative
                pass

    def run(self):
        threading.Thread(target=self.listen, daemon=True).start()
        self.root.mainloop()

    def listen(self):
        """Une deuxième ouverture du client montre cette fenêtre."""
        srv = SERVER
        while True:
            try:
                conn, _ = srv.accept()
                with conn:
                    if conn.recv(16) == b"show":
                        self.q.put(("show",))
            except OSError:
                return


SERVER: socket.socket


def main() -> int:
    global SERVER
    tray_start = "--tray" in sys.argv
    tries = 40 if "--updated" in sys.argv else 1  # après une mise à jour : l'ancien client se ferme
    for i in range(tries):
        SERVER = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        try:
            SERVER.bind(("127.0.0.1", PORT))
            SERVER.listen(1)
            break
        except OSError:
            SERVER.close()
            if i < tries - 1:
                import time
                time.sleep(0.25)
    else:  # déjà ouvert : on le montre (sauf démarrage avec Windows)
        if not tray_start:
            try:
                with socket.create_connection(("127.0.0.1", PORT), timeout=2) as s:
                    s.sendall(b"show")
            except OSError:
                pass
        return 0
    App(tray_start).run()
    return 0


if __name__ == "__main__":
    sys.exit(main())
