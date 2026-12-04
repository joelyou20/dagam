"""Regenerate a declared output group and reject modified or missing tracked outputs."""

import argparse
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
GROUPS = {
    "content": (
        [
            [
                "tools/ci/run_godot.py",
                "--",
                "--script",
                "res://tools/content/export_catalog.gd",
            ]
        ],
        ["Resources/Alchemy/catalog.json"],
    ),
    "world_sprites": (
        [["tools/cards/pack_world_sprites.py"]],
        [
            "Assets/Sprites/MeadowPixel/forms.png",
            "Assets/Sprites/MeadowPixel/items.png",
        ],
    ),
    "terrain": (
        [
            [
                "tools/ci/run_godot.py",
                "--",
                "--script",
                "res://tools/terrain/slice_approved_cli.gd",
            ]
        ],
        [
            "Assets/Sprites/ApprovedTerrain/ground.png",
            "Assets/Sprites/ApprovedTerrain/cliffs.png",
            "Assets/Sprites/ApprovedTerrain/connections.png",
        ],
    ),
    "cards": (
        [["tools/cards/build_item_cards.py"]],
        ["Assets/Hex/cards/IT-*.hextex", "Resources/Hex/item_keyword_regions.json"],
    ),
    "runtime": (
        [
            ["tools/player/build_player_frames.py"],
            ["tools/player/build_action_frames.py"],
            [
                "tools/player/build_player_frames.py",
                "--atlas",
                "Assets/Sprites/Characters/shopkeeper.png",
                "--output",
                "Resources/Characters/shopkeeper_frames.tres",
            ],
            [
                "tools/player/build_player_frames.py",
                "--atlas",
                "Assets/Sprites/Characters/rival.png",
                "--output",
                "Resources/Characters/rival_frames.tres",
            ],
        ],
        [
            "Resources/Player/adventurer_frames.tres",
            "Resources/Player/adventurer_actions.tres",
            "Resources/Characters/shopkeeper_frames.tres",
            "Resources/Characters/rival_frames.tres",
        ],
    ),
}


def changed_outputs(paths, root=ROOT):
    """Status includes new files, unlike git diff alone."""
    result = subprocess.run(
        ["git", "status", "--porcelain", "--untracked-files=all", "--", *paths],
        cwd=root,
        capture_output=True,
        text=True,
        check=True,
    )
    return result.stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("group", choices=GROUPS)
    options = parser.parse_args()
    commands, outputs = GROUPS[options.group]
    for command in commands:
        subprocess.run([sys.executable, *command], cwd=ROOT, check=True)
    changes = changed_outputs(outputs)
    if changes:
        print("Generated outputs differ from the committed sources:\n" + changes)
        return 1
    print(f"Generated {options.group} outputs match their committed inputs")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
