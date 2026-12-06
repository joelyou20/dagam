"""Pack existing card-linked world sprites into their fixed atlas cells."""

from pathlib import Path
from collections import deque
from PIL import Image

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


def cutout(image):
    """Remove the generated sheet's neutral backdrop without erasing enclosed pale details."""
    pixels = image.load()
    width, height = image.size
    visited = set()
    pending = deque(
        [(x, y) for x in range(width) for y in (0, height - 1)]
        + [(x, y) for y in range(height) for x in (0, width - 1)]
    )
    while pending:
        x, y = pending.popleft()
        if (x, y) in visited or not (0 <= x < width and 0 <= y < height):
            continue
        visited.add((x, y))
        r, g, b, alpha = pixels[x, y]
        if alpha < 30 or (min(r, g, b) > 210 and max(r, g, b) - min(r, g, b) < 30):
            pixels[x, y] = (0, 0, 0, 0)
            pending.extend(((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)))
    for y in range(height):
        for x in range(width):
            r, g, b, alpha = pixels[x, y]
            if alpha:
                pixels[x, y] = (r, g, b, 255)
    return image


def items():
    atlas = Image.new("RGBA", (256, 384))
    atlas.alpha_composite(Image.open(OUTPUT / "forms.png").convert("RGBA"))
    source = Image.open(ART / "item-extras-source.png").convert("RGBA")
    for index in range(8):
        column, row = index % 4, index // 4
        region = source.crop(
            (
                column * source.width // 4,
                row * source.height // 2,
                (column + 1) * source.width // 4,
                (row + 1) * source.height // 2,
            )
        )
        region.putalpha(
            region.getchannel("A").point(lambda value: 255 if value >= 128 else 0)
        )
        region = region.crop(region.getbbox())
        ratio = min(58 / region.width, 58 / region.height)
        region = region.resize(
            (max(1, round(region.width * ratio)), max(1, round(region.height * ratio))),
            Image.Resampling.NEAREST,
        )
        atlas.alpha_composite(
            region,
            (
                column * 64 + (64 - region.width) // 2,
                (row + 4) * 64 + 61 - region.height,
            ),
        )
    base = atlas.quantize(colors=128, method=Image.Quantize.FASTOCTREE).convert("RGBA")
    atlas = Image.new("RGBA", (256, 640))
    atlas.alpha_composite(base)
    source = Image.open(ART / "town-items-source.png").convert("RGBA")
    for index in range(15):
        column, row = index % 4, index // 4
        region = source.crop(
            (
                column * source.width // 4,
                row * source.height // 4,
                (column + 1) * source.width // 4,
                (row + 1) * source.height // 4,
            )
        )
        region.putalpha(
            region.getchannel("A").point(lambda value: 255 if value >= 128 else 0)
        )
        region = region.crop(region.getbbox())
        ratio = min(58 / region.width, 58 / region.height)
        region = region.resize(
            (max(1, round(region.width * ratio)), max(1, round(region.height * ratio))),
            Image.Resampling.NEAREST,
        )
        atlas.alpha_composite(
            region,
            (
                column * 64 + (64 - region.width) // 2,
                (row + 6) * 64 + 61 - region.height,
            ),
        )
    expanded = Image.new("RGBA", (256, 960))
    expanded.alpha_composite(atlas)
    source = Image.open(ART / "town-expansion-source.png").convert("RGBA")
    for index in range(20):
        column, row = index % 4, index // 4
        region = source.crop(
            (
                column * source.width // 4,
                row * source.height // 5,
                (column + 1) * source.width // 4,
                (row + 1) * source.height // 5,
            )
        )
        region = cutout(region)
        region = region.crop(region.getbbox())
        ratio = min(58 / region.width, 58 / region.height)
        region = region.resize(
            (max(1, round(region.width * ratio)), max(1, round(region.height * ratio))),
            Image.Resampling.NEAREST,
        )
        expanded.alpha_composite(
            region,
            (
                column * 64 + (64 - region.width) // 2,
                (row + 10) * 64 + 61 - region.height,
            ),
        )
    shore = Image.new("RGBA", (256, 1408))
    shore.alpha_composite(expanded)
    source = Image.open(ART / "shore-items-source.png").convert("RGBA")
    for index in range(23):
        if index == 14:
            region = Image.open(ART / "seashell-source.png").convert("RGBA")
        else:
            cell = index if index < 14 else index - 1
            x, y = cell % 6, cell // 6
            region = source.crop(
                (
                    x * source.width // 6,
                    y * source.height // 4,
                    (x + 1) * source.width // 6,
                    (y + 1) * source.height // 4,
                )
            )
        region.putalpha(
            region.getchannel("A").point(lambda value: 255 if value >= 180 else 0)
        )
        region = region.crop(region.getbbox())
        ratio = min(58 / region.width, 58 / region.height)
        region = region.resize(
            (max(1, round(region.width * ratio)), max(1, round(region.height * ratio))),
            Image.Resampling.NEAREST,
        )
        cell = 60 + index
        shore.alpha_composite(
            region,
            (
                cell % 4 * 64 + (64 - region.width) // 2,
                cell // 4 * 64 + 61 - region.height,
            ),
        )
    with Image.open(ART / "tool-items-source.png") as tools:
        shore.alpha_composite(tools.convert("RGBA"), (0, 1344))
    shore.save(OUTPUT / "items.png")


def build():
    OUTPUT.mkdir(exist_ok=True, parents=True)
    props()
    items()


if __name__ == "__main__":
    build()
