"""Tests du client PC (client/core.py), sans fenêtre ni réseau : versions, publications, notes, copies des réglages,
installation d'un zip, version précédente, zip refusé. Lancés par tools/run_tests.py."""
import io
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "client"))
import core  # noqa: E402


def make_zip(version: str, extra: dict | None = None) -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("Hydre/Hydre.toc", f"## Interface: 16001\n## Version: {version}\n")
        z.writestr("Hydre/Core/Init.lua", f"-- {version}\n")
        for k, v in (extra or {}).items():
            z.writestr(k, v)
    return buf.getvalue()


def make_qdb_zip(version: str, extra: dict | None = None) -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr("QuestieDB/QuestieDB_Forever.toc", f"## Interface: 16001\n## Version: {version}\n")
        z.writestr("QuestieDB/src/db.lua", f"-- {version}\n")
        for k, v in (extra or {}).items():
            z.writestr(k, v)
    return buf.getvalue()


def make_game(root: Path) -> Path:
    game = root / "World of Warcraft" / "_forever_"
    (game / "Interface" / "AddOns").mkdir(parents=True)
    (game / "Wow.exe").write_bytes(b"")
    sv = game / "WTF" / "Account" / "123#1" / "SavedVariables"
    sv.mkdir(parents=True)
    (sv / "Hydre.lua").write_text("HydreDB = { v = 1 }\n", encoding="utf-8")
    (sv / "Autre.lua").write_text("x = 1\n", encoding="utf-8")
    char = game / "WTF" / "Account" / "123#1" / "Royaume" / "Perso" / "SavedVariables"
    char.mkdir(parents=True)
    (char / "Hydre.lua").write_text("HydreCharDB = {}\n", encoding="utf-8")
    return game


class Versions(unittest.TestCase):
    def test_compare(self):
        self.assertTrue(core.newer("0.7.10", "0.7.9"))
        self.assertTrue(core.newer("0.7.1", ""))
        self.assertFalse(core.newer("0.7.1", "0.7.1"))
        self.assertFalse(core.newer("", "0.7.1"))


class Releases(unittest.TestCase):
    DATA = [
        {"tag_name": "v0.7.1", "published_at": "2026-12-02T10:00:00Z", "draft": False,
         "body": "## 0.7.1 · 02/12/2026\n\n- Publication : chaque\n  nouvelle version.\n\n_Un /reload suffit._\n",
         "assets": [{"name": "Hydre-0.7.1.zip", "browser_download_url": "https://x/z071"},
                    {"name": "Hydre-Client-0.1.0.exe", "browser_download_url": "https://x/c010", "size": 42}]},
        {"tag_name": "v0.7.10", "published_at": "2026-12-05T10:00:00Z", "draft": False,
         "body": "- Nouveau.\n\n_Redémarrage complet du jeu nécessaire (nouveaux fichiers)._",
         "assets": [{"name": "Hydre-0.7.10.zip", "browser_download_url": "https://x/z0710"}]},
        {"tag_name": "v0.8.0", "draft": True, "body": "", "assets": []},
    ]

    def test_parse(self):
        rel = core.parse_releases(self.DATA)
        self.assertEqual([r.version for r in rel], ["0.7.10", "0.7.1"])
        self.assertTrue(rel[0].restart)
        self.assertFalse(rel[1].restart)
        self.assertEqual(rel[1].zip_url, "https://x/z071")
        self.assertEqual(core.latest_client(rel), ("0.1.0", "https://x/c010"))
        self.assertEqual(core.latest_client_release(rel).client_size, 42)

    def test_qdb_releases(self):
        p = core.QDB_URL_PREFIX
        data = [
            {"tag_name": "preview", "prerelease": True, "published_at": "2026-12-02T16:00:00Z",
             "assets": [{"name": "QuestieDB-1.2.0-dev.b8-Forever.zip", "browser_download_url": p + "preview/f.zip"}]},
            {"tag_name": "v1.1.9", "published_at": "2026-12-02T08:00:00Z",
             "assets": [{"name": "QuestieDB-1.1.9-all.zip", "browser_download_url": p + "v1.1.9/all.zip"},
                        {"name": "QuestieDB-1.1.9-Forever.zip", "browser_download_url": p + "v1.1.9/f.zip",
                         "size": 8}]},
            {"tag_name": "v1.1.8", "published_at": "2026-12-01T21:00:00Z",
             "assets": [{"name": "QuestieDB-1.1.8-Forever.zip", "browser_download_url": p + "v1.1.8/f.zip"}]},
        ]
        r = core.parse_qdb_releases(data)
        self.assertEqual((r.version, r.url, r.size), ("1.1.9", p + "v1.1.9/f.zip", 8))
        self.assertIsNone(core.parse_qdb_releases([{"tag_name": "v1.1.9", "assets": [
            {"name": "QuestieDB-1.1.9-Forever.zip", "browser_download_url": "https://evil.example/f.zip"}]}]))

    def test_notes(self):
        rel = core.parse_releases(self.DATA)
        self.assertEqual(core.note_lines(rel[1].notes), ["Publication : chaque nouvelle version."])

    def test_state(self):
        rel = core.parse_releases(self.DATA)
        st = core.State(installed="0.7.0", releases=rel)
        self.assertEqual(st.update.version, "0.7.10")
        self.assertTrue(st.restart_needed())
        st = core.State(installed="0.7.1", releases=rel[1:])
        self.assertIsNone(st.update)
        st = core.State(installed="0.7.0", releases=rel, dev=True)
        self.assertIsNone(st.update)  # PC de développement : jamais de mise à jour


class Install(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.game = make_game(self.root)
        self.data = self.root / "client-data"
        self.data.mkdir()

    def tearDown(self):
        self.tmp.cleanup()

    def test_game_dir(self):
        self.assertEqual(core.normalize_game_dir(self.game.parent), self.game)
        self.assertEqual(core.normalize_game_dir(self.game), self.game)
        self.assertIsNone(core.normalize_game_dir(self.root))

    def test_last_class(self):
        sv = self.game / "WTF" / "Account" / "COMPTE" / "SavedVariables"
        sv.mkdir(parents=True, exist_ok=True)
        (sv / "Hydre.lua").write_text(
            '\nHydreDB = {\n["chars"] = {\n["Brindille Mousse"] = {\n["class"] = "DRUID",\n["lastLogin"] = 200,\n'
            '["group"] = {\n{\n["class"] = "MAGE",\n},\n},\n["note"] = "a \\"b\\" } c",\n},\n'
            '["Arsène"] = {\n["class"] = "ROGUE",\n["lastLogin"] = 100,\n["ok"] = true,\n["x"] = -1.5,\n},\n},\n}\n'
            'HydreCharDB = nil\n', encoding="utf-8")
        self.assertEqual(core.last_class(self.game), "DRUID")
        self.assertIsNone(core.last_class(None))
        self.assertEqual(core.parse_saved("A = { v = 1, [2] = 'x', 3 }")["A"], {"v": 1, 2: "x", 1: 3})
        (sv / "Hydre.lua").write_text("HydreDB = { [\"chars\"] = {", encoding="utf-8")  # fichier coupé
        self.assertIsNone(core.last_class(self.game))

    def test_saved_files(self):
        names = [p.relative_to(self.game / "WTF").as_posix() for p in core.saved_files(self.game)]
        self.assertEqual(names, ["Account/123#1/Royaume/Perso/SavedVariables/Hydre.lua",
                                 "Account/123#1/SavedVariables/Hydre.lua"])

    def test_install_then_previous(self):
        v = core.install_zip(self.game, make_zip("0.7.0"), "0.7.0", self.data)
        self.assertEqual(v, "0.7.0")
        self.assertEqual(core.toc_version(core.addon_dir(self.game)), "0.7.0")
        self.assertEqual(core.previous_version(self.data), "")
        core.install_zip(self.game, make_zip("0.7.1"), "0.7.1", self.data)
        self.assertEqual(core.toc_version(core.addon_dir(self.game)), "0.7.1")
        self.assertEqual(core.previous_version(self.data), "0.7.0")
        # remettre : échange les deux versions
        self.assertEqual(core.restore_previous(self.game, self.data), "0.7.0")
        self.assertEqual(core.previous_version(self.data), "0.7.1")
        self.assertFalse(core.is_dev_link(core.addon_dir(self.game)))

    def test_backup_restore(self):
        core.install_zip(self.game, make_zip("0.7.0"), "0.7.0", self.data)
        sv = self.game / "WTF" / "Account" / "123#1" / "SavedVariables" / "Hydre.lua"
        sv.write_text("HydreDB = { v = 2 }\n", encoding="utf-8")
        backups = core.list_backups(self.data)
        self.assertEqual(len(backups), 1)
        self.assertEqual(backups[0].files, 2)
        self.assertEqual(backups[0].label, "0.7.0")
        self.assertEqual(core.restore_backup(self.game, backups[0]), 2)
        self.assertIn("v = 1", sv.read_text(encoding="utf-8"))

    def test_keep_backups(self):
        for i in range(core.KEEP_BACKUPS + 3):
            core.backup_saved(self.game, str(i), self.data)
        self.assertEqual(len(core.list_backups(self.data)), core.KEEP_BACKUPS)

    def test_bad_zip(self):
        with self.assertRaises(core.InstallError):
            core.install_zip(self.game, make_zip("0.7.0", {"../evil.lua": "x"}), "", self.data)
        with self.assertRaises(core.InstallError):
            core.install_zip(self.game, make_zip("0.7.0", {"Autre/x.lua": "x"}), "", self.data)
        with self.assertRaises(core.InstallError):
            core.install_zip(self.game, b"pas un zip", "", self.data)
        self.assertFalse(core.addon_dir(self.game).exists())

    def test_client_swap(self):
        exe = self.root / "Hydre-Client-0.1.0.exe"
        exe.write_bytes(b"MZ ancien")
        new = b"MZ" + b"\0" * 1_000_000
        core.check_exe(new, len(new))
        core.swap_exe(exe, new)
        self.assertEqual(exe.read_bytes(), new)  # même nom, nouveau contenu
        old = exe.with_name("Hydre-Client-0.1.0.old.exe")
        self.assertEqual(old.read_bytes(), b"MZ ancien")
        core.swap_exe(exe, new)  # deuxième mise à jour : l'ancien .old est remplacé
        core.cleanup_old_exe(exe)
        self.assertFalse(old.exists())
        self.assertFalse(exe.with_name("Hydre-Client-0.1.0.new.exe").exists())

    def test_client_checks(self):
        with self.assertRaises(core.InstallError):
            core.check_exe(b"PK" + b"\0" * 2_000_000)  # pas un programme
        with self.assertRaises(core.InstallError):
            core.check_exe(b"MZ" + b"\0" * 2_000_000, 5)  # taille différente de la publication
        rel = core.Release("0.7.3", "", "", client_version="0.2.0", client_url="https://evil.example/x.exe")
        with self.assertRaises(core.InstallError):
            core.download_client(rel)  # seulement depuis les publications du dépôt

    def test_qdb_install(self):
        st = core.read_state(self.game, [], core.QdbRelease("1.1.9", "02/12/2026", core.QDB_URL_PREFIX + "x"))
        self.assertEqual(st.qdb_installed, "")
        self.assertEqual(st.qdb_update.version, "1.1.9")  # pas installée : à installer
        self.assertEqual(core.install_qdb_zip(self.game, make_qdb_zip("1.1.8"), self.data), "1.1.8")
        self.assertEqual(core.install_qdb_zip(self.game, make_qdb_zip("1.1.9"), self.data), "1.1.9")
        self.assertEqual(core.qdb_previous_version(self.data), "1.1.8")
        st = core.read_state(self.game, [], st.qdb_latest)
        self.assertEqual(st.qdb_installed, "1.1.9")
        self.assertIsNone(st.qdb_update)  # à jour
        self.assertEqual(core.list_backups(self.data), [])  # les réglages d'Hydre ne sont pas touchés

    def test_qdb_refused(self):
        with self.assertRaises(core.InstallError):
            core.install_qdb_zip(self.game, make_qdb_zip("1.1.9", {"QuestieDB/../evil.lua": "x"}), self.data)
        with self.assertRaises(core.InstallError):
            core.install_qdb_zip(self.game, make_qdb_zip("1.1.9", {"Hydre/x.lua": "x"}), self.data)
        with self.assertRaises(core.InstallError):
            core.install_qdb_zip(self.game, make_zip("0.7.0"), self.data)  # pas QuestieDB
        self.assertFalse(core.qdb_dir(self.game).exists())
        with self.assertRaises(core.InstallError):  # seulement depuis les publications de ses auteurs
            core.download_qdb(self.game, core.QdbRelease("1.1.9", "", "https://evil.example/QuestieDB-1.1.9-Forever.zip"))

    def test_config(self):
        cfg = core.load_config(self.data)
        self.assertTrue(cfg["check_updates"])
        self.assertTrue(cfg["manage_qdb"])
        cfg["game_dir"] = "E:\\x"
        core.save_config(cfg, self.data)
        self.assertEqual(core.load_config(self.data)["game_dir"], "E:\\x")


if __name__ == "__main__":
    unittest.main()
