"""Run with python tests/web_materials_regression.py. No editor or Web templates needed."""
import json
from pathlib import Path
import sys
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools/web"))
import build_web as web  # noqa: E402


class WebMaterials(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        plan = web.make_plan(web.ROOT)
        web.add_textures(plan)
        cls.packs = {p["id"]: p for p in plan["packs"]}

    def test_menu_music_is_optional(self):
        plan = web.make_plan(web.ROOT)
        required = {p for ids in plan["maps"].values() for p in ids}
        for age in plan["ages"]:
            key = "music_" + age
            self.assertNotIn(key, required)
            self.assertEqual(len(self.packs[key]["roots"]), 1)
            self.assertTrue(self.packs[key]["roots"][0].startswith("res://assets/audio/music_"))
            self.assertFalse(any("/audio/" in path for path in self.packs["age_" + age]["roots"]))

    def test_budget_and_export_preset(self):
        hero = self.packs["hero_ugo"]
        self.assertIn("res://assets/heroes/ugo_hero_normal.jpg", hero["textures"])
        self.assertNotIn("res://assets/heroes/ugo_base_normal.jpg", hero["textures"])
        self.assertIn("res://assets/robots/walker_walker_albedo.jpg", self.packs["robots"]["textures"])
        self.assertNotIn("res://assets/robots/walker_walker_normal.jpg", self.packs["robots"]["textures"])
        presets = Path(web.PRESETS).read_text(encoding="utf8")
        built = web.with_pack_presets(presets, "Web PC", [hero])
        _, header, _ = web.preset_block(built, "pack:hero_ugo")
        for res in hero["textures"] + hero["roots"]:
            self.assertIn('"%s"' % res, header)

    def test_preset_restored_after_failed_export(self):
        preset = Path(web.PRESETS).read_bytes().replace(b"\r\n", b"\n")
        plan = {"packs": [self.packs["hero_ugo"]]}
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp, "export_presets.cfg")
            args = SimpleNamespace(out="build/test", only="", skip_core=True, preset="Web PC", godot="godot")
            for ending in (b"\n", b"\r\n"):
                original = preset.replace(b"\n", ending)
                path.write_bytes(original)
                with patch.object(web, "ROOT", tmp), patch.object(web, "PRESETS", str(path)), \
                        patch.object(web, "godot", return_value=(1, ["test interruption"])):
                    with self.assertRaisesRegex(SystemExit, "pack hero_ugo failed"):
                        web.export_all(args, plan)
                self.assertEqual(path.read_bytes(), original)

    def test_unique_owners(self):
        owners = {}
        for pack in self.packs.values():
            for tex in pack["textures"]:
                self.assertNotIn(tex, owners)
                owners[tex] = pack["id"]
        self.assertTrue(owners)

    def test_compressed_scene_cannot_mask_missing_images(self):
        pack = self.packs["hero_ugo"]
        plan = {"packs": [pack], "maps": {}}
        # A compressed scene contains no plaintext texture paths. The descriptor and imported image
        # below can each be absent independently when the export runs with a stale dependency cache.
        files = [(pack["roots"][0][6:] + ".import", 1, b""),
                 (".godot/imported/ugo.scn", 4, b"RSCC")]
        with tempfile.TemporaryDirectory() as tmp:
            args = SimpleNamespace(out=tmp)
            pck = Path(tmp, "packs", pack["file"])
            pck.parent.mkdir(parents=True)
            pck.touch()
            index = Path(tmp, "packs/index.json")
            index.write_text("old", encoding="utf8")

            def inspect():
                with patch.object(web, "read_pck", side_effect=[[], files]):
                    return web.check_and_index(args, plan)[0]

            errors = inspect()
            self.assertTrue(any("ugo_hero_albedo.jpg" in e for e in errors))
            self.assertEqual(index.read_text(encoding="utf8"), "old")
            for tex in pack["textures"]:
                files.append((tex[6:] + ".import", 1, b""))
            files[-1] = (files[-1][0], 1, b'path="res://.godot/imported/example.ctex"')
            self.assertTrue(any("example.ctex" in e for e in inspect()))
            files.append((".godot/imported/example.ctex", 1, b""))
            self.assertEqual(inspect(), [])
            self.assertIn("hero_ugo", json.loads(index.read_text(encoding="utf8"))["packs"])


if __name__ == "__main__":
    unittest.main()
