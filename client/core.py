"""Client PC d'Hydre : tout ce qui n'est pas la fenêtre (testé hors de la fenêtre : tools/tests/test_client.py).

Trouver WoW Forever, lire la version installée de l'addon, lire les publications GitHub (Releases), installer une
version (après une copie des réglages d'Hydre, en gardant la version précédente), restaurer une copie des réglages,
remettre la version précédente. Sur le PC de développement (dossier de l'addon relié au dépôt par une jonction),
rien n'est installé ni remplacé.
Aucun code téléchargé n'est exécuté : le zip de l'addon est seulement décompressé (fichiers du dossier Hydre/).
"""
from __future__ import annotations

import io
import json
import os
import re
import shutil
import string
import subprocess
import sys
import tempfile
import time
import urllib.request
import zipfile
from dataclasses import dataclass, field
from datetime import datetime
from pathlib import Path

CLIENT_VERSION = "0.4.0"
REPO = "sebastien1100-dev/Hydre"
API = f"https://api.github.com/repos/{REPO}/releases?per_page=30"
USER_AGENT = f"Hydre-Client/{CLIENT_VERSION}"
ADDON = "Hydre"
KEEP_BACKUPS = 5
RESTART_MARK = "Redémarrage complet du jeu nécessaire"
CLIENT_ASSET = re.compile(r"^Hydre-Client-(\d+(?:\.\d+)*)\.exe$")


# --------------------------------------------------------------------------- dossiers du client
def data_dir() -> Path:
    """%APPDATA%\\Hydre Client : réglages, copies des réglages d'Hydre, version précédente de l'addon."""
    base = os.environ.get("APPDATA") or str(Path.home())
    p = Path(base) / "Hydre Client"
    p.mkdir(parents=True, exist_ok=True)
    return p


DEFAULTS = {
    "game_dir": "",
    "autostart": False,
    "start_minimized": True,
    "close_to_tray": True,
    "check_updates": True,
    "auto_install": False,
    "check_hours": 6,  # heures entre deux recherches des mises à jour (0 : au démarrage seulement)
    "notes_seen": "",  # dernière version dont les notes ont été lues (point sur la feuille)
    "notified": "",  # dernière version annoncée par l'icône (une seule bulle par version)
    "manage_qdb": True,  # s'occuper de QuestieDB (module Quêtes) : l'installer et la tenir à jour
    "qdb_notified": "",  # dernière version de QuestieDB annoncée par l'icône
}


def load_config(root: Path | None = None) -> dict:
    path = (root or data_dir()) / "config.json"
    cfg = dict(DEFAULTS)
    try:
        cfg.update(json.loads(path.read_text(encoding="utf-8")))
    except (OSError, ValueError):
        pass
    return cfg


def save_config(cfg: dict, root: Path | None = None) -> None:
    path = (root or data_dir()) / "config.json"
    path.write_text(json.dumps(cfg, indent=2, ensure_ascii=False), encoding="utf-8")


# --------------------------------------------------------------------------- versions
def version_key(v: str) -> tuple[int, ...]:
    parts = re.findall(r"\d+", v or "")
    return tuple(int(x) for x in parts) or (0,)


def newer(a: str, b: str) -> bool:
    """a est-elle plus récente que b ? (b vide : oui)"""
    return bool(a) and (not b or version_key(a) > version_key(b))


def toc_version(addon_dir: Path) -> str:
    """Version de l'addon installé (## Version du .toc), « » s'il n'est pas installé."""
    try:
        for line in (addon_dir / f"{ADDON}.toc").read_text(encoding="utf-8", errors="replace").splitlines():
            if line.startswith("## Version:"):
                return line.split(":", 1)[1].strip()
    except OSError:
        pass
    return ""


# --------------------------------------------------------------------------- jeu
def is_forever(path: Path) -> bool:
    return path.is_dir() and (path / "Wow.exe").is_file() and path.name.lower() == "_forever_"


def normalize_game_dir(path: Path) -> Path | None:
    """Dossier choisi par le joueur » dossier _forever_ (accepte aussi « World of Warcraft » au-dessus)."""
    if is_forever(path):
        return path
    sub = path / "_forever_"
    if is_forever(sub):
        return sub
    return None


def find_game_dirs() -> list[Path]:
    """Installations de WoW Forever : registre de Windows, puis emplacements courants sur chaque disque."""
    found: list[Path] = []

    def add(p: Path | None):
        if p and p not in found:
            found.append(p)

    if sys.platform == "win32":
        try:
            import winreg
            for hive, key in ((winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft"),
                              (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Blizzard Entertainment\World of Warcraft")):
                try:
                    with winreg.OpenKey(hive, key) as k:
                        path = Path(winreg.QueryValueEx(k, "InstallPath")[0])
                        add(normalize_game_dir(path) or normalize_game_dir(path.parent))
                except OSError:
                    pass
        except ImportError:
            pass
        for letter in string.ascii_uppercase:
            drive = Path(f"{letter}:\\")
            if not drive.exists():
                continue
            for rel in ("World of Warcraft", "Games\\World of Warcraft", "Jeux\\World of Warcraft",
                        "Program Files (x86)\\World of Warcraft", "Program Files\\World of Warcraft",
                        "Blizzard\\World of Warcraft"):
                add(normalize_game_dir(drive / rel))
    return found


def addon_dir(game_dir: Path) -> Path:
    return game_dir / "Interface" / "AddOns" / ADDON


def is_dev_link(path: Path) -> bool:
    """Dossier de l'addon relié au dépôt (jonction ou lien) : PC de développement, rien n'est installé."""
    try:
        if path.is_symlink():
            return True
        isj = getattr(os.path, "isjunction", None)
        if isj and isj(path):
            return True
        st = os.lstat(path)
        return bool(getattr(st, "st_file_attributes", 0) & 0x400)  # FILE_ATTRIBUTE_REPARSE_POINT
    except OSError:
        return False


def game_running() -> bool:
    """Le jeu est-il ouvert ? (Wow.exe dans la liste des programmes)"""
    if sys.platform != "win32":
        return False
    try:
        out = subprocess.run(["tasklist", "/FI", "IMAGENAME eq Wow.exe", "/NH"], capture_output=True, text=True,
                             timeout=10, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)).stdout
        return "wow.exe" in out.lower()
    except (OSError, subprocess.SubprocessError):
        return False


# --------------------------------------------------------------------------- publications GitHub
@dataclass
class Release:
    version: str
    date: str  # JJ/MM/AAAA
    notes: str
    zip_url: str = ""
    client_version: str = ""
    client_url: str = ""
    client_size: int = 0
    restart: bool = False


def _date(iso: str) -> str:
    try:
        return datetime.fromisoformat(iso.replace("Z", "+00:00")).astimezone().strftime("%d/%m/%Y")
    except ValueError:
        return ""


def parse_releases(data: list) -> list[Release]:
    """Réponse de l'API GitHub » publications de l'addon, la plus récente en premier (brouillons ignorés)."""
    out = []
    for r in data or []:
        if r.get("draft") or not str(r.get("tag_name", "")).startswith("v"):
            continue
        v = r["tag_name"][1:]
        rel = Release(v, _date(r.get("published_at") or ""), r.get("body") or "")
        rel.restart = RESTART_MARK in rel.notes
        for a in r.get("assets") or []:
            name = a.get("name", "")
            if name == f"{ADDON}-{v}.zip":
                rel.zip_url = a.get("browser_download_url", "")
            m = CLIENT_ASSET.match(name)
            if m:
                rel.client_version, rel.client_url = m.group(1), a.get("browser_download_url", "")
                rel.client_size = int(a.get("size") or 0)
        out.append(rel)
    out.sort(key=lambda r: version_key(r.version), reverse=True)
    return out


def _get(url: str, timeout: int = 20) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


def fetch_releases() -> list[Release]:
    return parse_releases(json.loads(_get(API).decode("utf-8")))


def latest_client(releases: list[Release]) -> tuple[str, str]:
    """(version, lien) du client le plus récent joint aux publications."""
    r = latest_client_release(releases)
    return (r.client_version, r.client_url) if r else ("", "")


def latest_client_release(releases: list[Release]) -> Release | None:
    best = None
    for r in releases:
        if r.client_version and (best is None or newer(r.client_version, best.client_version)):
            best = r
    return best


def note_lines(notes: str) -> list[str]:
    """Notes d'une publication » lignes à afficher : sans titres de version ni ligne /reload / redémarrage,
    une entrée « - » par ligne (les suites de ligne recollées)."""
    lines: list[str] = []
    for raw in notes.replace("\r", "").splitlines():
        s = raw.strip()
        if not s or s.startswith("#") or (s.startswith("_") and s.endswith("_")):
            continue
        if s.startswith("- "):
            lines.append(s[2:])
        elif lines:
            lines[-1] += " " + s
        else:
            lines.append(s)
    return lines


# --------------------------------------------------------------------------- réglages d'Hydre (SavedVariables)
def saved_files(game_dir: Path) -> list[Path]:
    """Fichiers de réglages d'Hydre : compte (HydreDB) et persos (HydreCharDB), avec leurs .bak."""
    wtf = game_dir / "WTF" / "Account"
    out = []
    for pattern in ("*/SavedVariables/Hydre.lua*", "*/*/*/SavedVariables/Hydre.lua*"):
        out += [p for p in wtf.glob(pattern) if p.is_file() and p.name in ("Hydre.lua", "Hydre.lua.bak")]
    return sorted(out)


# Couleurs de classe adoucies (comme Core/Theme.lua) : couleur du client, celle du dernier perso joué (client 0.4.0)
CLASS_COLORS = {
    "WARRIOR": "#e8cfae", "PALADIN": "#f6b8d1", "HUNTER": "#c7e3a3", "ROGUE": "#f4eca0", "PRIEST": "#ece9e2",
    "SHAMAN": "#9cc8f5", "MAGE": "#a6e3e9", "WARLOCK": "#c6b8f5", "DRUID": "#ffa95e",
}


def parse_saved(text: str) -> dict:
    """Lit un fichier de SavedVariables (« Nom = { ... } ») : chaînes, nombres, booléens, nil, tables. Rend
    {nom: valeur} ; une table aux seules clés 1..n reste un dict (on n'en a pas besoin autrement)."""
    i, n = 0, len(text)
    ident = re.compile(r"([A-Za-z_][A-Za-z0-9_]*)\s*=(?!=)")

    def skip():
        nonlocal i
        while i < n:
            if text[i] in " \t\r\n,;":
                i += 1
            elif text.startswith("--", i):
                j = text.find("\n", i)
                i = n if j < 0 else j + 1
            else:
                break

    def string():
        nonlocal i
        q, i = text[i], i + 1
        out = []
        while i < n and text[i] != q:
            if text[i] == "\\" and i + 1 < n:
                i += 1
                out.append({"n": "\n", "t": "\t"}.get(text[i], text[i]))
            else:
                out.append(text[i])
            i += 1
        i += 1
        return "".join(out)

    def value():
        nonlocal i
        skip()
        c = text[i]
        if c in "\"'":
            return string()
        if c == "{":
            i += 1
            t, k = {}, 1
            while True:
                skip()
                if text[i] == "}":
                    i += 1
                    return t
                if text[i] == "[":
                    i += 1
                    key = value()
                    skip()
                    i += 1  # ]
                    skip()
                    i += 1  # =
                    t[key] = value()
                elif (m := ident.match(text, i)):  # clé écrite « nom = valeur »
                    i = m.end()
                    t[m.group(1)] = value()
                else:
                    t[k] = value()
                    k += 1
        m = re.compile(r"-?[0-9.eE+x]+|true|false|nil").match(text, i)
        if not m:
            raise ValueError(f"SavedVariables illisible vers {i}")
        i = m.end()
        w = m.group(0)
        if w in ("true", "false"):
            return w == "true"
        if w == "nil":
            return None
        try:
            return int(w, 0)
        except ValueError:
            return float(w)

    out = {}
    while True:
        skip()
        m = ident.match(text, i)
        if not m:
            break
        i = m.end()
        out[m.group(1)] = value()
    return out


def last_class(game_dir: Path | None) -> str | None:
    """Classe du dernier perso joué (HydreDB.chars, plus grand lastLogin, sinon lastSeen), tous comptes du jeu
    confondus ; None si on ne sait pas."""
    if not game_dir:
        return None
    best, cls = -1, None
    for p in saved_files(game_dir):
        if p.name != "Hydre.lua" or p.parent.parent.parent.name != "Account":
            continue  # fichier du compte seulement (pas ceux des persos, ni les .bak)
        try:
            db = parse_saved(p.read_text(encoding="utf-8", errors="replace")).get("HydreDB")
        except (OSError, ValueError, IndexError, RecursionError):
            continue
        chars = db.get("chars") if isinstance(db, dict) else None
        for c in (chars or {}).values():
            if not isinstance(c, dict) or c.get("class") not in CLASS_COLORS:
                continue
            when = c.get("lastLogin") or c.get("lastSeen") or 0
            if isinstance(when, (int, float)) and when > best:
                best, cls = when, c["class"]
    return cls


def backups_dir(root: Path | None = None) -> Path:
    p = (root or data_dir()) / "backups"
    p.mkdir(parents=True, exist_ok=True)
    return p


@dataclass
class Backup:
    name: str
    path: Path
    when: str  # JJ/MM/AAAA HH:MM
    label: str
    files: int = 0


def list_backups(root: Path | None = None) -> list[Backup]:
    """Copies des réglages, la plus récente en premier."""
    out = []
    for d in backups_dir(root).iterdir():
        m = re.match(r"^(\d{8})-(\d{6})(?:-(.*))?$", d.name)
        if not d.is_dir() or not m:
            continue
        t = datetime.strptime(m.group(1) + m.group(2), "%Y%m%d%H%M%S")
        n = sum(1 for p in d.rglob("*") if p.is_file())
        out.append(Backup(d.name, d, t.strftime("%d/%m/%Y %H:%M"), m.group(3) or "", n))
    out.sort(key=lambda b: b.name, reverse=True)
    return out


def backup_saved(game_dir: Path, label: str = "", root: Path | None = None) -> Backup | None:
    """Copie les réglages d'Hydre (chemins gardés depuis WTF) ; garde les KEEP_BACKUPS plus récentes."""
    files = saved_files(game_dir)
    if not files:
        return None
    stamp = time.strftime("%Y%m%d-%H%M%S")
    name = stamp + (f"-{re.sub(r'[^0-9A-Za-z.]', '', label)}" if label else "")
    dest = backups_dir(root) / name
    k = 1
    while dest.exists():  # deux copies dans la même seconde
        k += 1
        dest = backups_dir(root) / f"{name}-{k}"
    base = game_dir / "WTF"
    for f in files:
        target = dest / f.relative_to(base)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(f, target)
    for old in list_backups(root)[KEEP_BACKUPS:]:
        shutil.rmtree(old.path, ignore_errors=True)
    return next((b for b in list_backups(root) if b.path == dest), None)


def restore_backup(game_dir: Path, backup: Backup) -> int:
    """Remet une copie des réglages (jeu fermé : le jeu réécrit ses réglages en se fermant). Rend le nombre de
    fichiers remis."""
    base = game_dir / "WTF"
    n = 0
    for f in backup.path.rglob("*"):
        if f.is_file():
            target = base / f.relative_to(backup.path)
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(f, target)
            n += 1
    return n


# --------------------------------------------------------------------------- installation
class InstallError(Exception):
    pass


def check_zip(data: bytes) -> zipfile.ZipFile:
    """Le zip ne contient-il que le dossier Hydre/ (pas de chemin qui en sort) ?"""
    try:
        z = zipfile.ZipFile(io.BytesIO(data))
    except zipfile.BadZipFile as e:
        raise InstallError("zip illisible") from e
    names = z.namelist()
    if not names or f"{ADDON}/{ADDON}.toc" not in names:
        raise InstallError("le zip ne contient pas l'addon")
    for n in names:
        parts = n.replace("\\", "/").split("/")
        if parts[0] != ADDON or ".." in parts or n.startswith("/") or ":" in n:
            raise InstallError(f"chemin refusé dans le zip : {n}")
    return z


def previous_dir(root: Path | None = None) -> Path:
    return (root or data_dir()) / "previous"


def previous_version(root: Path | None = None) -> str:
    return toc_version(previous_dir(root) / ADDON)


def install_zip(game_dir: Path, data: bytes, label: str = "", root: Path | None = None) -> str:
    """Installe le zip de l'addon : copie des réglages, l'ancienne version gardée (« version précédente »), puis la
    nouvelle décompressée à sa place. Rend la version installée."""
    target = addon_dir(game_dir)
    if is_dev_link(target):
        raise InstallError("PC de développement : dossier relié au dépôt")
    z = check_zip(data)
    target.parent.mkdir(parents=True, exist_ok=True)
    backup_saved(game_dir, label, root)
    with tempfile.TemporaryDirectory(dir=target.parent, prefix=".hydre-") as tmp:
        z.extractall(tmp)
        new = Path(tmp) / ADDON
        version = toc_version(new)
        prev = previous_dir(root)
        if target.exists():
            shutil.rmtree(prev, ignore_errors=True)
            prev.mkdir(parents=True, exist_ok=True)
            shutil.move(str(target), str(prev / ADDON))
        try:
            shutil.move(str(new), str(target))
        except OSError:
            if (prev / ADDON).exists() and not target.exists():  # on remet l'ancienne
                shutil.move(str(prev / ADDON), str(target))
            raise
    return version


def download_and_install(game_dir: Path, release: Release, root: Path | None = None) -> str:
    if not release.zip_url:
        raise InstallError("pas de zip dans cette publication")
    return install_zip(game_dir, _get(release.zip_url, timeout=120), release.version, root)


def restore_previous(game_dir: Path, root: Path | None = None) -> str:
    """Échange la version installée et la version précédente. Rend la version remise."""
    target, prev = addon_dir(game_dir), previous_dir(root) / ADDON
    if is_dev_link(target):
        raise InstallError("PC de développement : dossier relié au dépôt")
    if not prev.is_dir():
        raise InstallError("pas de version précédente")
    backup_saved(game_dir, "remettre", root)
    swap = previous_dir(root) / (ADDON + ".swap")
    shutil.rmtree(swap, ignore_errors=True)
    if target.exists():
        shutil.move(str(target), str(swap))
    shutil.move(str(prev), str(target))
    if swap.exists():
        shutil.move(str(swap), str(prev))
    return toc_version(target)


# --------------------------------------------------------------------------- QuestieDB (base du module Quêtes)
# Addon d'autres auteurs, jamais redistribué par Hydre : le client le prend directement dans leurs publications
# officielles (version Forever), comme le ferait un gestionnaire d'addons.
QDB = "QuestieDB"
QDB_REPO = "Questie/QuestieDB"
QDB_API = f"https://api.github.com/repos/{QDB_REPO}/releases?per_page=10"
QDB_URL_PREFIX = f"https://github.com/{QDB_REPO}/releases/download/"
QDB_TOC = f"{QDB}_Forever.toc"
QDB_ASSET = re.compile(r"^QuestieDB-(\d+(?:\.\d+)*)-Forever\.zip$")


@dataclass
class QdbRelease:
    version: str
    date: str  # JJ/MM/AAAA
    url: str
    size: int = 0


def parse_qdb_releases(data: list) -> QdbRelease | None:
    """Réponse de l'API GitHub de QuestieDB » sa dernière publication stable qui a un zip Forever."""
    best = None
    for r in data or []:
        if r.get("draft") or r.get("prerelease") or not re.match(r"^v\d", str(r.get("tag_name", ""))):
            continue
        for a in r.get("assets") or []:
            m = QDB_ASSET.match(a.get("name", ""))
            url = a.get("browser_download_url", "")
            if m and url.startswith(QDB_URL_PREFIX) and (best is None or newer(m.group(1), best.version)):
                best = QdbRelease(m.group(1), _date(r.get("published_at") or ""), url, int(a.get("size") or 0))
    return best


def fetch_qdb() -> QdbRelease | None:
    return parse_qdb_releases(json.loads(_get(QDB_API).decode("utf-8")))


def qdb_dir(game_dir: Path) -> Path:
    return game_dir / "Interface" / "AddOns" / QDB


def qdb_version(folder: Path) -> str:
    """Version de QuestieDB installé (## Version de son .toc Forever), « » s'il n'est pas installé."""
    try:
        for line in (folder / QDB_TOC).read_text(encoding="utf-8", errors="replace").splitlines():
            if line.startswith("## Version:"):
                return line.split(":", 1)[1].strip()
    except OSError:
        pass
    return ""


def check_qdb_zip(data: bytes) -> zipfile.ZipFile:
    """Le zip ne contient-il que le dossier QuestieDB/ de la version Forever (pas de chemin qui en sort) ?"""
    try:
        z = zipfile.ZipFile(io.BytesIO(data))
    except zipfile.BadZipFile as e:
        raise InstallError("zip illisible") from e
    names = z.namelist()
    if not names or f"{QDB}/{QDB_TOC}" not in names:
        raise InstallError("le zip ne contient pas QuestieDB pour Forever")
    for n in names:
        parts = n.replace("\\", "/").split("/")
        if parts[0] != QDB or ".." in parts or n.startswith("/") or ":" in n:
            raise InstallError(f"chemin refusé dans le zip : {n}")
    return z


def qdb_previous_version(root: Path | None = None) -> str:
    return qdb_version(previous_dir(root) / QDB)


def install_qdb_zip(game_dir: Path, data: bytes, root: Path | None = None) -> str:
    """Installe le zip de QuestieDB : l'ancienne version gardée, la nouvelle décompressée à sa place."""
    target = qdb_dir(game_dir)
    if is_dev_link(target):
        raise InstallError("dossier de QuestieDB relié ailleurs (lien)")
    z = check_qdb_zip(data)
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=target.parent, prefix=".hydre-") as tmp:
        z.extractall(tmp)
        new = Path(tmp) / QDB
        version = qdb_version(new)
        prev = previous_dir(root) / QDB
        if target.exists():
            shutil.rmtree(prev, ignore_errors=True)
            prev.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(target), str(prev))
        try:
            shutil.move(str(new), str(target))
        except OSError:
            if prev.exists() and not target.exists():  # on remet l'ancienne
                shutil.move(str(prev), str(target))
            raise
    return version


def download_qdb(game_dir: Path, release: QdbRelease, root: Path | None = None) -> str:
    """Télécharge QuestieDB chez ses auteurs (seulement leurs publications officielles) et l'installe."""
    if not release.url.startswith(QDB_URL_PREFIX):
        raise InstallError("adresse refusée : pas une publication officielle de QuestieDB")
    data = _get(release.url, timeout=180)
    if release.size and len(data) != release.size:
        raise InstallError("téléchargement incomplet")
    return install_qdb_zip(game_dir, data, root)


# --------------------------------------------------------------------------- démarrage avec Windows
RUN_KEY = r"Software\Microsoft\Windows\CurrentVersion\Run"
RUN_NAME = "Hydre Client"


def launch_command() -> str:
    """Commande qui relance le client réduit (exe, ou depuis les sources avec pythonw)."""
    if getattr(sys, "frozen", False):
        return f'"{sys.executable}" --tray'
    pyw = Path(sys.executable).with_name("pythonw.exe")
    exe = pyw if pyw.exists() else Path(sys.executable)
    return f'"{exe}" "{Path(__file__).with_name("hydre_client.py")}" --tray'


def set_autostart(on: bool) -> None:
    if sys.platform != "win32":
        return
    import winreg
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, RUN_KEY, 0, winreg.KEY_SET_VALUE) as k:
        if on:
            winreg.SetValueEx(k, RUN_NAME, 0, winreg.REG_SZ, launch_command())
        else:
            try:
                winreg.DeleteValue(k, RUN_NAME)
            except FileNotFoundError:
                pass


@dataclass
class State:
    """Ce que la fenêtre montre ; recalculé après chaque action."""
    game_dir: Path | None = None
    installed: str = ""
    dev: bool = False
    releases: list[Release] = field(default_factory=list)
    checked: bool = False
    error: str = ""
    qdb_installed: str = ""
    qdb_latest: QdbRelease | None = None

    @property
    def qdb_update(self) -> QdbRelease | None:
        """QuestieDB plus récente chez ses auteurs que celle installée (ou pas installée)."""
        r = self.qdb_latest
        if r and self.game_dir and newer(r.version, self.qdb_installed):
            return r
        return None

    @property
    def latest(self) -> Release | None:
        return self.releases[0] if self.releases else None

    @property
    def update(self) -> Release | None:
        """Publication plus récente que la version installée (rien sur le PC de développement)."""
        r = self.latest
        if r and not self.dev and r.zip_url and newer(r.version, self.installed):
            return r
        return None

    def restart_needed(self) -> bool:
        """Une des publications entre l'installée et la dernière demande-t-elle un redémarrage du jeu ?"""
        return any(r.restart for r in self.releases if newer(r.version, self.installed))


def read_state(game_dir: Path | None, releases: list[Release] | None = None, qdb: QdbRelease | None = None) -> State:
    st = State(game_dir=game_dir, releases=releases or [], qdb_latest=qdb)
    if game_dir:
        target = addon_dir(game_dir)
        st.installed = toc_version(target)
        st.dev = is_dev_link(target)
        st.qdb_installed = qdb_version(qdb_dir(game_dir))
    return st


# --------------------------------------------------------------------------- mise à jour du client lui-même
CLIENT_URL_PREFIX = f"https://github.com/{REPO}/releases/download/"


def running_exe() -> Path | None:
    """Chemin de l'exe du client, ou None depuis les sources (pas de mise à jour automatique : git)."""
    return Path(sys.executable) if getattr(sys, "frozen", False) else None


def check_exe(data: bytes, size: int = 0) -> None:
    """Le fichier téléchargé est-il bien un programme Windows complet ?"""
    if len(data) < 1_000_000 or data[:2] != b"MZ":
        raise InstallError("fichier du client invalide")
    if size and len(data) != size:
        raise InstallError("téléchargement du client incomplet")


def swap_exe(current: Path, data: bytes) -> None:
    """Remplace l'exe du client par la nouvelle version. Windows laisse renommer un programme en cours : l'ancien
    devient « .old.exe » (effacé au lancement suivant), le nouveau prend sa place, sous le même nom."""
    new = current.with_name(current.stem + ".new.exe")
    old = current.with_name(current.stem + ".old.exe")
    new.write_bytes(data)
    if old.exists():
        old.unlink()
    current.rename(old)
    try:
        new.rename(current)
    except OSError:
        old.rename(current)  # on remet l'ancien
        raise


def cleanup_old_exe(current: Path | None) -> None:
    """Efface l'ancien exe laissé par une mise à jour du client."""
    if current:
        old = current.with_name(current.stem + ".old.exe")
        try:
            if old.exists():
                old.unlink()
        except OSError:
            pass


def download_client(release: Release) -> bytes:
    """Télécharge l'exe du client (seulement depuis les publications du dépôt d'Hydre) et le vérifie."""
    if not release.client_url.startswith(CLIENT_URL_PREFIX):
        raise InstallError("adresse du client refusée")
    data = _get(release.client_url, timeout=300)
    check_exe(data, release.client_size)
    return data
