"""Check the package layout."""
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
LEGAL = ("LICENSE", "ATTRIBUTION.md")

# Consume Lua comments and strings as whole tokens so examples and disabled
# calls cannot keep an otherwise unreachable dependency in the package.
LUA_IMPORTS = re.compile(
    r"""(?:--)?\[(?P<eq>=*)\[.*?\](?P=eq)\]|--[^\r\n]*"""
    r"""|"(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'"""
    r"""|\b(?P<call>module|pixelShader)\s*\(\s*["'](?P<stem>\w+)["']\s*\)"""
    r"""|\bmod:read\s*\(\s*["'](?P<shader>\w+\.glsl)["']""",
    re.DOTALL,
)


def check_mod(root=ROOT):
    mod = root / "mods/papermon"
    for path in mod.iterdir():
        if path.is_symlink() or not path.is_file() or (
            path.name not in {"manifest.json", *LEGAL} and path.suffix not in {".lua", ".glsl"}
        ):
            raise SystemExit(f"Unexpected Papermon package file: {path}")
    manifest = json.loads((mod / "manifest.json").read_text())
    if manifest.get("id") != "papermon" or manifest.get("entry") != "main.lua" or not (mod / "main.lua").is_file():
        raise SystemExit("Expected Papermon manifest and main.lua at the mod root")

    # Papermon uses literal module and shader names. Follow them from the entry
    # point so an unused group of files cannot keep each other in the package.
    pending = {"main.lua"}
    seen = {"manifest.json"}
    while pending:
        name = pending.pop()
        if name in seen:
            continue
        seen.add(name)
        if not (mod / name).is_file():
            raise SystemExit(f"Missing Papermon dependency: {name}")
        if name.endswith(".lua"):
            source = (mod / name).read_text()
            for match in LUA_IMPORTS.finditer(source):
                if match["shader"]:
                    pending.add(match["shader"])
                elif match["call"]:
                    pending.add(match["stem"] + (".lua" if match["call"] == "module" else ".glsl"))
    unused = {p.name for p in mod.iterdir()} - seen - set(LEGAL)
    if unused:
        raise SystemExit(f"Review files without a known import from main.lua: {sorted(unused)}")


def check_legal(root=ROOT):
    # The packaged mod carries its own copies, since players only get the ZIP.
    for name in LEGAL:
        if (root / name).read_bytes() != (root / "mods/papermon" / name).read_bytes():
            raise SystemExit(f"mods/papermon/{name} differs from the root copy")


def main():
    check_mod()
    check_legal()


if __name__ == "__main__":
    main()
