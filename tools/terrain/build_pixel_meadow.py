"""Compile generated pixel artwork into fixed sprite cells and matching terrain edges."""

from pathlib import Path
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[2]
ART = ROOT / "Artwork/MeadowPixel"
OUTPUT = ROOT / "Assets/Sprites/MeadowPixel"
CELL = 64


def props():
    source = Image.open(ART / "props-source.png").convert("RGBA")
    # Authored row baselines differ; isolate complete crowns and roots before packing.
    columns = [0, 320, 636, 957, 1254]
    rows = [0, 378, 705, 950, 1254]
    atlas = Image.new("RGBA", (CELL * 4, CELL * 4))
    for row in range(4):
        for column in range(4):
            region = source.crop(
                (columns[column], rows[row], columns[column + 1], rows[row + 1])
            )
            alpha = region.getchannel("A").point(
                lambda value: 255 if value >= 128 else 0
            )
            region.putalpha(alpha)
            bounds = region.getbbox()
            if bounds is None:
                raise ValueError("Empty prop cell")
            region = region.crop(bounds)
            ratio = min(58 / region.width, 58 / region.height)
            region = region.resize(
                (
                    max(1, round(region.width * ratio)),
                    max(1, round(region.height * ratio)),
                ),
                Image.Resampling.NEAREST,
            )
            atlas.alpha_composite(
                region,
                (
                    column * CELL + (CELL - region.width) // 2,
                    row * CELL + CELL - region.height - 3,
                ),
            )
    atlas = atlas.quantize(colors=96, method=Image.Quantize.FASTOCTREE).convert("RGBA")
    atlas.save(OUTPUT / "forms.png")


def terrain():
    source = Image.open(ART / "terrain-source.png").convert("RGB")
    width, height = source.size
    tiles = []
    for index, name in enumerate(["grass", "dirt", "cliff", "wood"]):
        x, y = index % 2, index // 2
        tile = source.crop(
            (
                x * width // 2,
                y * height // 2,
                (x + 1) * width // 2,
                (y + 1) * height // 2,
            )
        ).resize((32, 32), Image.Resampling.NEAREST)
        tile = tile.quantize(colors=16).convert("RGB")
        tile.save(OUTPUT / (name + ".png"))
        tiles.append(tile)
    grass, dirt, cliff, _ = tiles
    water = ImageOps.colorize(ImageOps.grayscale(grass), "#295e75", "#6fabb0")
    stone = ImageOps.colorize(ImageOps.grayscale(cliff), "#64685e", "#b7b49a")
    sand = ImageOps.colorize(ImageOps.grayscale(dirt), "#c19354", "#e3ca8c")
    atlas = Image.new("RGB", (1024, 1024))
    for index in range(64):
        mask, family = index % 16, index // 16
        other = [dirt, water, stone, sand][family]
        tile = Image.new("RGB", (32, 32))
        for y in range(32):
            for x in range(32):
                u, v = x / 31, y / 31
                top = (mask & 1) * (1 - u) + ((mask >> 1) & 1) * u
                bottom = ((mask >> 2) & 1) * (1 - u) + ((mask >> 3) & 1) * u
                choose_other = top * (1 - v) + bottom * v >= 0.5
                # Mirrored periodic samples make every compatible edge identical.
                sx, sy = round((1 - abs(u * 2 - 1)) * 31), round(
                    (1 - abs(v * 2 - 1)) * 31
                )
                tile.putpixel(
                    (x, y), (other if choose_other else grass).getpixel((sx, sy))
                )
        atlas.paste(
            tile.resize((128, 128), Image.Resampling.NEAREST),
            ((index % 8) * 128, (index // 8) * 128),
        )
    atlas.save(OUTPUT / "autotiles.png")


def build():
    OUTPUT.mkdir(exist_ok=True, parents=True)
    props()
    terrain()


if __name__ == "__main__":
    build()
