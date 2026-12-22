"""Check package layout and release archives."""
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile

from workspace import ROOT, check_mod

sys.path.insert(0, str(ROOT / "tools"))
import release


class WorkspaceTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)

    def test_versioned_package(self):
        mod = self.root / "mods/papermon"
        for folder in (mod, self.root / "dist", self.root / "docs"):
            folder.mkdir(parents=True)
        manifest = '{"version":"1.0.0"}'
        (mod / "manifest.json").write_text(manifest)
        (mod / "main.lua").write_text("current")
        for name in release.LEGAL:
            (mod / name).write_text(name)
        # Finder adds this to the linked folder. Modkit never packs it.
        (mod / ".DS_Store").write_text("finder")
        (self.root / "docs/Papermon Guide.md").write_text("# Guide\nPapermon-1.0.0.zip")
        source = self.root / "dist/Papermon-1.0.0.zip"
        with ZipFile(source, "w") as archive:
            archive.writestr(".modkit/pack.json", manifest)
            archive.writestr("manifest.json", manifest)
            archive.writestr("main.lua", "current")
            for name in release.LEGAL:
                archive.writestr(name, name)
        with patch("builtins.print"):
            release.verify(self.root)
        (mod / "main.lua").write_text("newer")
        with self.assertRaisesRegex(ValueError, "Stale packaged file main.lua"):
            release.verify(self.root)

    def test_package(self):
        mod = self.root / "mods/papermon"
        mod.mkdir(parents=True)
        (mod / "manifest.json").write_text('{"id":"papermon","entry":"main.lua"}')
        (mod / "main.lua").touch()
        check_mod(self.root)
        (mod / "old.lua").write_text('module("other")')
        (mod / "other.lua").write_text('module("old")')
        (mod / "old.glsl").touch()
        (mod / "main.lua").write_text("""-- module("old")
            --[=[ pixelShader("old") ]=]
            local help = 'module("other")'
            local example = [[mod:read("old.glsl")]]
        """)
        with self.assertRaisesRegex(SystemExit, "old.glsl.*old.lua.*other.lua"):
            check_mod(self.root)
        (mod / "main.lua").write_text('module("old"); pixelShader("old")')
        check_mod(self.root)
        (mod / "main.lua").write_text('module("old"); mod:read("old.glsl")')
        check_mod(self.root)
        (mod / "capture.png").touch()
        with self.assertRaises(SystemExit):
            check_mod(self.root)


if __name__ == "__main__":
    unittest.main()
