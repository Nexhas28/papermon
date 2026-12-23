"""Verify a packaged mod against its sources."""
from hashlib import sha256
from pathlib import Path
import json
import re
import sys
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
LEGAL = ("LICENSE", "ATTRIBUTION.md")
# The name of each mod's ZIP, and the page with its installation steps. Both
# ZIPs are in one release, and the launcher updates Papermon from the first one
# whose name starts with "papermon". No other name may start like that.
PACKAGES = {
    "papermon": ("Papermon", "docs/Papermon Guide.md"),
    "papermon_battles": ("Battle-Scenes-for-Papermon", "docs/Battle Scenes.md"),
}


def verify(root, mod_id="papermon"):
    mod = root / "mods" / mod_id
    title, guide = PACKAGES[mod_id]
    version = json.loads((mod / "manifest.json").read_bytes())["version"]
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
        raise ValueError(f"Invalid release version {version!r}")
    package = root / "dist" / f"{title}-{version}.zip"
    with ZipFile(package) as archive:
        # Modkit leaves out hidden files, such as the .DS_Store Finder adds.
        files = {path.name for path in mod.iterdir() if not path.name.startswith(".")}
        if not files.issuperset(LEGAL):
            raise ValueError("The package is missing its license files")
        if sorted(archive.namelist()) != sorted(files | {".modkit/pack.json"}):
            raise ValueError("The package contents differ from the runtime folder")
        for name in sorted(files):
            if archive.read(name) != (mod / name).read_bytes():
                raise ValueError(f"Stale packaged file {name}")
        if json.loads(archive.read(".modkit/pack.json"))["version"] != version:
            raise ValueError("The modkit package version differs from the manifest")
    if package.name not in (root / guide).read_text():
        raise ValueError("Update the installation steps in the guide before packaging")
    print(package.name, sha256(package.read_bytes()).hexdigest())


if __name__ == "__main__":
    for mod_id in sys.argv[1:] or ["papermon"]:
        verify(ROOT, mod_id)
