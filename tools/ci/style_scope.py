"""Discover project-owned GDScript; only frozen original-RPG files are exempt."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GDSCRIPT_ROOTS = ("Scripts", "Tests", "tools")


def maintained_gdscript(root=ROOT):
    legacy = root / "tools/ci/legacy_style_files.txt"
    excluded = {
        line.strip()
        for line in legacy.read_text().splitlines()
        if line.strip() and not line.startswith("#")
    }
    return sorted(
        path
        for directory in GDSCRIPT_ROOTS
        for path in (root / directory).rglob("*.gd")
        if path.relative_to(root).as_posix() not in excluded
    )
