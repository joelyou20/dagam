"""Export the six painted material tiles without changing their source artwork."""

from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2] / "Assets/Textures/Meadow"


def build():
    atlas = Image.open(ROOT / "material_atlas.png")
    width, height = atlas.size
    for index, name in enumerate(["rock", "bark", "crate", "wall", "cliff", "foliage"]):
        column, row = index % 3, index // 3
        region = (
            column * width // 3,
            row * height // 2,
            (column + 1) * width // 3,
            (row + 1) * height // 2,
        )
        atlas.crop(region).save(ROOT / (name + ".png"))


if __name__ == "__main__":
    build()
