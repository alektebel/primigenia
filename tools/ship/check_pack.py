#!/usr/bin/env python3
"""Ship check: is everything the game opens in the package?   tools/ship/check_pack.py <primigenia.pck> [list]

The export packs resources by itself, but a raw file (read with FileAccess) only when its kind is in include_filter of godot/export_presets.cfg. In the editor and in the tests the
file is there, so nothing fails until the package runs (far_island.bin, 2026-12-26). Two questions, both red when the answer is no:
 1. every "res://..." written in the game's scripts and scenes (outside tests/ and tools/) is in the package; a name with %s or %d stands for every file of the tree it can mean, a
    folder for every file under it;
 2. every file of the project that is NOT in the package is of a kind that is not shipped on purpose (NOT_SHIPPED). This one sees the names built while the game runs.
"""
import fnmatch, re, struct, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "godot"
# Kinds and folders the package leaves out on purpose, each with its reason. The export's own exclude_filter is read from the presets.
NOT_SHIPPED = {
    "extension/*": "source of the C extension; the built library lies beside the executable",
    "*.uid": "the editor's ids; the export keeps its own table",
    "*.gitignore": "git", "*/.gitignore": "git",
    "export_presets.cfg": "the editor's",
    "bin/*": "built libraries", "*.gdshaderinc": "folded into the shaders that include them",
    "project.godot": "packed as project.binary",
    "*.ico": "the Windows icon is inside the executable",
}
# Written in the game's code, not in the package, and right so.
NOT_NEEDED = {
    "res://../": "a path outside the project: a developer's tool, never in a package",
    "res://devtools/": "developer's tools: they ask whether the file is there",
    "res://scenarios": "developer's stored moments; the player's saves are in user://",
    "res://creature/tools/": "developer's tools", "res://tuning": "developer's tuning file, asked for with file_exists",
    "res://data/looks/overrides.json": "the look tuner writes it on a developer's machine; look_overrides.gd asks with file_exists",
}
# Files that have an importer but that the game reads as they are (get_file_as_bytes): the imported copy does not serve, the file itself must be there.
RAW_READ = ["creature/assets/parts/*.glb"]
SKIP = re.compile(r"(^|/)(tests?|tools)/|^devtools/|^lab/")


def pack_files(path):
    """The names in a Godot 4 pack (versions 2, 3 and 4 of the format)."""
    with open(path, "rb") as f:
        magic, ver, *_ = struct.unpack("<4s4I", f.read(20))
        if magic != b"GDPC":
            sys.exit(f"check_pack: {path} is not a Godot pack")
        flags, base = struct.unpack("<IQ", f.read(12))
        if ver >= 3:
            f.seek(struct.unpack("<Q", f.read(8))[0])
        else:
            f.seek(16 * 4, 1)
        out = set()
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            n = struct.unpack("<I", f.read(4))[0]
            out.add(f.read(n).rstrip(b"\0").decode().removeprefix("res://"))
            f.seek(8 + 8 + 16 + 4, 1)
    return out


def main():
    packed = pack_files(sys.argv[1])
    if "list" in sys.argv[2:]:
        print("\n".join(sorted(packed)))
        return 0
    presets = (GAME / "export_presets.cfg").read_text()
    excluded = [p for line in set(re.findall(r'^exclude_filter="(.*)"', presets, re.M)) for p in line.split(",")]
    tree = subprocess.run(["git", "ls-files", "-z", "."], cwd=GAME, capture_output=True, text=True, check=True).stdout.split("\0")[:-1]
    tree = [t for t in tree if (GAME / t).exists()]

    def is_packed(name):      # a script is packed as .gdc, a scene or resource as .remap, an imported file by its .import
        if off(name, RAW_READ):
            return name in packed
        stem = name.rsplit(".", 1)[0]
        return any(n in packed for n in (name, name + ".import", name + ".remap", stem + ".gdc"))

    def off(name, kinds):
        return any(fnmatch.fnmatchcase(name, k) for k in kinds)

    bad = {}                  # file -> where the game opens it
    seen = 0
    for src in tree:
        if not src.endswith((".gd", ".tscn", ".tres", ".gdshader")) or SKIP.search(src):
            continue
        for n, line in enumerate((GAME / src).read_text().splitlines(), 1):
            code = line.split("#", 1)[0] if src.endswith(".gd") and '"' not in line.split("#", 1)[-1] else line
            for ref in re.findall(r'"(res://[^"]*)"', code):
                if ref == "res://" or any(ref.startswith(k) for k in NOT_NEEDED):
                    continue
                name = ref.removeprefix("res://").rstrip("/")
                if "%" in name:
                    want = [t for t in tree if fnmatch.fnmatchcase(t, re.sub(r"%[0-9.]*[sd]", "*", name))]
                elif (GAME / name).is_dir():
                    want = [t for t in tree if t.startswith(name + "/") and not off(t, NOT_SHIPPED) and not off(t, excluded)]
                else:
                    want = [name]
                seen += 1
                for w in want:
                    if not is_packed(w) and not off(w, NOT_SHIPPED) and not w.endswith(".import") and not ("%" in name and off(w, excluded)):
                        bad.setdefault(w, []).append(f"{src}:{n}")
    for t in tree:
        if t not in bad and not is_packed(t) and not t.endswith(".import") and not off(t, NOT_SHIPPED) and not off(t, excluded):
            bad[t] = []
    for name, by in sorted(bad.items()):
        why = "opened by " + ", ".join(by[:3]) if by else "nobody names it, but its kind is not declared as left out (NOT_SHIPPED)"
        print(f"MISSING {name}: not in the package; {why}")
    print(f"check_pack: {len(packed)} files in the package, {seen} paths in the game's code, {len(tree)} files in the project: {len(bad)} missing")
    return 1 if bad else 0


sys.exit(main())
