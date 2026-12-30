"""Check the package layout."""
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
LEGAL = ("LICENSE", "ATTRIBUTION.md")
MODS = ("papermon", "papermon_battles")

# Consume Lua comments and strings as whole tokens so examples and disabled
# calls cannot keep an otherwise unreachable dependency in the package.
LUA_IMPORTS = re.compile(
    r"""(?:--)?\[(?P<eq>=*)\[.*?\](?P=eq)\]|--[^\r\n]*"""
    r"""|"(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'"""
    r"""|\b(?P<call>module|pixelShader)\s*\(\s*["'](?P<stem>\w+)["']\s*\)"""
    r"""|\bmod:read\s*\(\s*["'](?P<shader>\w+\.glsl)["']""",
    re.DOTALL,
)


def check_mod(root=ROOT, mod_id="papermon"):
    mod = root / "mods" / mod_id
    legal = set(LEGAL)
    if mod_id == "papermon" and (mod / "cathode.lua").exists():
        legal.add("CATHODE-LICENSE")
        if not (mod / "CATHODE-LICENSE").is_file():
            raise SystemExit("Missing Cathode license")
    for path in mod.iterdir():
        if path.is_symlink() or not path.is_file() or (
            path.name not in {"manifest.json", *legal} and path.suffix not in {".lua", ".glsl"}
        ):
            raise SystemExit(f"Unexpected package file: {path}")
    manifest = json.loads((mod / "manifest.json").read_text(encoding="utf-8"))
    if manifest.get("id") != mod_id or manifest.get("entry") != "main.lua" or not (mod / "main.lua").is_file():
        raise SystemExit(f"Expected the manifest and main.lua of {mod_id} at the mod root")

    # The mods use literal module and shader names. Follow them from the entry
    # point so an unused group of files cannot keep each other in the package.
    pending = {"main.lua"}
    seen = {"manifest.json"}
    while pending:
        name = pending.pop()
        if name in seen:
            continue
        seen.add(name)
        if not (mod / name).is_file():
            raise SystemExit(f"Missing file of {mod_id}: {name}")
        if name.endswith(".lua"):
            source = (mod / name).read_text(encoding="utf-8")
            for match in LUA_IMPORTS.finditer(source):
                if match["shader"]:
                    pending.add(match["shader"])
                elif match["call"]:
                    pending.add(match["stem"] + (".lua" if match["call"] == "module" else ".glsl"))
    unused = {p.name for p in mod.iterdir()} - seen - legal
    if unused:
        raise SystemExit(f"Review files without a known import from main.lua: {sorted(unused)}")


def check_legal(root=ROOT, mod_id="papermon"):
    # A packaged mod carries its own copies, since players only get the ZIP.
    for name in LEGAL:
        if (root / name).read_bytes() != (root / "mods" / mod_id / name).read_bytes():
            raise SystemExit(f"mods/{mod_id}/{name} differs from the root copy")


def main():
    for mod_id in MODS:
        check_mod(ROOT, mod_id)
        check_legal(ROOT, mod_id)


if __name__ == "__main__":
    main()
