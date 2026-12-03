"""Compile generated pixel artwork into fixed sprite cells and matching terrain edges."""

from pathlib import Path
from collections import deque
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
    shore = Image.new("RGBA", (256, 1344))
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
    shore.save(OUTPUT / "items.png")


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
    variants = Image.open(ART / "terrain-variants-source.png").convert("RGB")
    sheet = Image.new("RGB", (128, 96))
    for row in range(3):
        for column in range(4):
            region = variants.crop(
                (
                    column * variants.width // 4,
                    row * variants.height // 3,
                    (column + 1) * variants.width // 4,
                    (row + 1) * variants.height // 3,
                )
            )
            region = (
                region.resize((32, 32), Image.Resampling.NEAREST)
                .quantize(colors=20)
                .convert("RGB")
            )
            sheet.paste(region, (column * 32, row * 32))
    sheet.save(OUTPUT / "variants.png")
    for index, name in enumerate(["grass", "dirt", "cliff"]):
        tiles[index] = sheet.crop((0, index * 32, 32, (index + 1) * 32))
        tiles[index].save(OUTPUT / (name + ".png"))
    grass, dirt, cliff, _ = tiles
    water = ImageOps.colorize(ImageOps.grayscale(grass), "#295e75", "#6fabb0")
    stone = ImageOps.colorize(ImageOps.grayscale(cliff), "#64685e", "#b7b49a")
    sand = ImageOps.colorize(ImageOps.grayscale(dirt), "#c19354", "#e3ca8c")
    atlas = Image.new("RGB", (256, 384))
    pairs = [
        (grass, dirt),
        (grass, water),
        (grass, stone),
        (grass, sand),
        (dirt, stone),
        (dirt, sand),
    ]
    for index in range(96):
        mask, family = index % 16, index // 16
        base, other = pairs[family]
        tile = Image.new("RGB", (32, 32))
        for y in range(32):
            for x in range(32):
                u, v = x / 31, y / 31
                top = (mask & 1) * (1 - u) + ((mask >> 1) & 1) * u
                bottom = ((mask >> 2) & 1) * (1 - u) + ((mask >> 3) & 1) * u
                weight = top * (1 - v) + bottom * v
                edge_distance = min(x, y, 31 - x, 31 - y)
                # Small clustered variation breaks ruler-straight borders without opening seams.
                jitter = (
                    (((x // 2 * 17 + y // 2 * 31) % 11) - 5)
                    * min(1, edge_distance / 4)
                    * 0.008
                )
                weight = max(0, min(1, (weight + jitter - 0.30) / 0.40))
                weight = weight * weight * (3 - 2 * weight)
                # Mirrored periodic samples make every compatible edge identical.
                sx, sy = round((1 - abs(u * 2 - 1)) * 31), round(
                    (1 - abs(v * 2 - 1)) * 31
                )
                tile.putpixel(
                    (x, y),
                    tuple(
                        round(a * (1 - weight) + b * weight)
                        for a, b in zip(
                            base.getpixel((sx, sy)), other.getpixel((sx, sy))
                        )
                    ),
                )
        atlas.paste(
            tile,
            ((index % 8) * 32, (index // 8) * 32),
        )
    atlas.save(OUTPUT / "autotiles.png")
    terrain_metadata()


def terrain_metadata():
    """Keep editor corner metadata in step with the six rendered material pairs."""
    pairs = [(0, 1), (0, 2), (0, 3), (0, 4), (1, 3), (1, 4)]
    corners = [
        "top_left_corner",
        "top_right_corner",
        "bottom_left_corner",
        "bottom_right_corner",
    ]
    records = {}

    def add(index, center, edges):
        records.setdefault(index, []).append((center, edges))

    for index in range(96):
        a, b = pairs[index // 16]
        mask = index % 16
        edges = [b if mask & (1 << bit) else a for bit in range(4)]
        add(index, b if mask else a, edges)
        if mask not in (0, 15):
            add(index, a, edges)
    for terrain, index in [(0, 0), (1, 15), (2, 31), (3, 47), (4, 63)]:
        for mask in range(15):
            add(
                index,
                terrain,
                [terrain if mask & (1 << bit) else -1 for bit in range(4)],
            )
    lines = [
        '[gd_resource type="TileSet" format=3]',
        "",
        '[ext_resource type="Texture2D" path="res://Assets/Sprites/MeadowPixel/autotiles.png" id="1_atlas"]',
        "",
        '[sub_resource type="TileSetAtlasSource" id="TerrainAtlas"]',
        'texture = ExtResource("1_atlas")',
        "texture_region_size = Vector2i(32, 32)",
    ]
    for index, alternatives in records.items():
        cell = f"{index % 8}:{index // 8}"
        lines.append(f"{cell}/next_alternative_id = {len(alternatives)}")
        for alt, (center, edges) in enumerate(alternatives):
            key = f"{cell}/{alt}"
            lines += [
                f"{key} = {alt}",
                f"{key}/terrain_set = 0",
                f"{key}/terrain = {center}",
                f"{key}/custom_data_0 = {'false' if center == 2 else 'true'}",
                f"{key}/custom_data_1 = {'true' if center in (0, 1) else 'false'}",
            ]
            if center == 2:
                lines.append(
                    f"{key}/physics_layer_0/polygon_0/points = PackedVector2Array(-16, -16, 16, -16, 16, 16, -16, 16)"
                )
            for corner, value in zip(corners, edges):
                lines.append(f"{key}/terrains_peering_bit/{corner} = {value}")
    lines += [
        "",
        "[resource]",
        "tile_size = Vector2i(32, 32)",
        "physics_layer_0/collision_layer = 1",
        'custom_data_layer_0/name = "walkable"',
        "custom_data_layer_0/type = 1",
        'custom_data_layer_1/name = "farmable"',
        "custom_data_layer_1/type = 1",
        "terrain_set_0/mode = 1",
    ]
    for index, name in enumerate(["Grass", "Dirt", "Water", "Stone", "Sand"]):
        lines.append(f'terrain_set_0/terrain_{index}/name = "{name}"')
    lines.append('sources/0 = SubResource("TerrainAtlas")')
    (ROOT / "Resources/Terrain/meadow_pixel_tileset.tres").write_text(
        "\n".join(lines) + "\n"
    )


def build():
    OUTPUT.mkdir(exist_ok=True, parents=True)
    props()
    terrain()
    items()


if __name__ == "__main__":
    build()
