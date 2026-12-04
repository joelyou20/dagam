"""Compile original native-32 terrain textures and complete corner-matched TileSets.

This owns terrain imagery/metadata only. It never writes authored scene layouts.
All compatible boundaries share a canonical material sample, including variants.
"""

from pathlib import Path
import itertools
import json
import math
import random

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "Assets/Sprites/TerrainCollections"
RESOURCES = ROOT / "Resources/Terrain/Collections"
SIZE = 32
PERIOD = SIZE - 1
COLUMNS = 16
VARIANTS = 5
CORNERS = [
    "top_left_corner",
    "top_right_corner",
    "bottom_left_corner",
    "bottom_right_corner",
]

# A palette entry owns its independent material identity, texture language and movement rule.
THEMES = {
    "beach_dock": [
        ("Dry Sand", "sand", "e8d29b", True),
        ("Damp Sand", "sand", "b7a878", True),
        ("Shallows", "water", "63bbb9", False),
        ("Sea", "water", "287b9a", False),
        ("Boardwalk", "wood", "a2794c", True),
        ("Coastal Grass", "grass", "8baf68", True),
    ],
    "bright_forest": [
        ("Sunlit Grass", "grass", "8dac58", True),
        ("Moss", "moss", "668a4d", True),
        ("Woodland Path", "dirt", "bb9561", True),
        ("Leaf Loam", "leaf", "786546", True),
        ("Creek", "water", "5597a1", False),
        ("Pale Stone", "stone", "a0a18a", True),
    ],
    "town": [
        ("Limestone", "paving", "b5a88e", True),
        ("Cobblestones", "stone", "9c9d90", True),
        ("Warm Brick", "brick", "aa795b", True),
        ("Village Grass", "grass", "8eaa62", True),
        ("Slate", "slate", "697b7e", True),
        ("Timber", "wood", "a07b51", True),
    ],
    "house_interior": [
        ("Honey Boards", "wood", "b18a58", True),
        ("Chestnut Boards", "wood", "825b42", True),
        ("Cream Plaster", "plaster", "d2c5a2", True),
        ("Indigo Weave", "rug", "657383", True),
        ("Terracotta", "tile", "b5886c", True),
        ("Hearth Stone", "stone", "8e8a7c", True),
    ],
    "cave_entrance": [
        ("Blue Stone", "slate", "6f7d83", True),
        ("Cave Earth", "dirt", "8d795b", True),
        ("Gravel", "gravel", "99988b", True),
        ("Cave Moss", "moss", "647a59", True),
        ("Still Water", "water", "3f6875", False),
        ("Dark Recess", "shadow", "343f48", False),
    ],
}


def rgb(value):
    return tuple(int(value[index : index + 2], 16) for index in [0, 2, 4])


def tint(color, factor, warmth=0):
    return tuple(
        max(
            0, min(255, round(channel * factor + warmth * (1 if index == 0 else -0.35)))
        )
        for index, channel in enumerate(color)
    )


def blend(first, second, amount):
    return tuple(round(a * (1 - amount) + b * amount) for a, b in zip(first, second))


def noise(x, y, frequency, seed):
    """Smooth periodic value noise, used in clusters rather than per-pixel speckle."""
    px, py = x / PERIOD * frequency, y / PERIOD * frequency
    ix, iy = int(px), int(py)
    u, v = px - ix, py - iy
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)

    def value(a, b):
        return random.Random(
            (a % frequency) * 737 + (b % frequency) * 2399 + seed
        ).random()

    top = value(ix, iy) * (1 - u) + value(ix + 1, iy) * u
    bottom = value(ix, iy + 1) * (1 - u) + value(ix + 1, iy + 1) * u
    return top * (1 - v) + bottom * v


def periodic_draw(pixels, x, y, color):
    x, y = x % PERIOD, y % PERIOD
    pixels[y][x] = color


def surface(kind, base, seed, variant):
    random_source = random.Random(seed + variant * 4409)
    palette = [
        tint(base, factor, (index - 2) * 0.9)
        for index, factor in enumerate([0.78, 0.89, 1, 1.075, 1.14])
    ]
    pixels = []
    for y in range(PERIOD):
        row = []
        for x in range(PERIOD):
            broad = noise(x, y, 3, seed + variant * 103)
            fine = noise(x, y, 8, seed + variant * 163)
            shade = min(4, max(0, int((broad * 0.8 + fine * 0.2) * 5)))
            row.append(palette[shade])
        pixels.append(row)

    if kind in ["grass", "moss", "leaf"]:
        count = 26 if kind == "grass" else 20
        for _ in range(count):
            x, y = random_source.randrange(PERIOD), random_source.randrange(PERIOD)
            length = random_source.choice([2, 2, 3])
            periodic_draw(pixels, x, y, palette[1])
            for step in range(length):
                periodic_draw(pixels, x - 1, y - step, palette[3])
            periodic_draw(pixels, x + 1, y - 1, palette[2 if kind == "moss" else 4])
            if kind == "leaf":
                periodic_draw(pixels, x, y - 1, tint(base, 1.18, 6))
    elif kind in ["sand", "dirt", "gravel", "plaster", "shadow"]:
        for _ in range(
            {"sand": 15, "dirt": 18, "gravel": 32, "plaster": 7, "shadow": 5}[kind]
        ):
            x, y = random_source.randrange(PERIOD), random_source.randrange(PERIOD)
            width = random_source.choice([2, 3, 4])
            for step in range(width):
                periodic_draw(pixels, x + step, y, palette[1])
                if kind in ["sand", "gravel"]:
                    periodic_draw(pixels, x + step, y - 1, palette[3])
            if kind == "gravel":
                periodic_draw(pixels, x + 1, y - 2, palette[4])
    elif kind == "water":
        for y in range(PERIOD):
            for x in range(PERIOD):
                wave = math.sin(
                    y / PERIOD * math.tau * 3 + math.sin(x / PERIOD * math.tau) * 0.5
                )
                pixels[y][x] = palette[
                    2 + (1 if wave > 0.72 else -1 if wave < -0.72 else 0)
                ]
        for _ in range(8):
            x, y = random_source.randrange(PERIOD), random_source.randrange(PERIOD)
            width = random_source.choice([3, 4, 6])
            for step in range(width):
                periodic_draw(
                    pixels, x + step, y - int(step in [0, width - 1]), palette[4]
                )
    elif kind == "wood":
        for y in range(PERIOD):
            board = int(y / (PERIOD / 4))
            within = y - board * PERIOD / 4
            joint = (board * 13 + seed + variant * 11) % PERIOD
            for x in range(PERIOD):
                if within < 0.75 or abs(x - joint) < 0.7:
                    pixels[y][x] = palette[0]
                elif within < 1.75:
                    pixels[y][x] = palette[3]
                elif (x * 2 + int(within) + board * 5) % 19 == 0:
                    pixels[y][x] = palette[1]
    elif kind in ["stone", "paving", "slate"]:
        seeds = [
            (
                random_source.uniform(0, PERIOD),
                random_source.uniform(0, PERIOD),
                random_source.choice([1, 2, 2, 3]),
            )
            for _ in range(10 if kind == "paving" else 8)
        ]
        for y in range(PERIOD):
            for x in range(PERIOD):
                distances = []
                for sx, sy, shade in seeds:
                    dx, dy = min(abs(x - sx), PERIOD - abs(x - sx)), min(
                        abs(y - sy), PERIOD - abs(y - sy)
                    )
                    distances.append((math.hypot(dx, dy), sy, shade))
                distances.sort()
                nearest, second = distances[:2]
                if second[0] - nearest[0] < 0.65:
                    pixels[y][x] = palette[0]
                elif second[0] - nearest[0] < 1.4:
                    pixels[y][x] = palette[3 if y < nearest[1] else 1]
                else:
                    pixels[y][x] = palette[nearest[2]]
    elif kind in ["brick", "tile"]:
        for y in range(PERIOD):
            band = int(y / (PERIOD / 4))
            for x in range(PERIOD):
                py = y % (PERIOD / 4)
                px = (x + (band % 2) * 7.75) % 15.5
                if py < 0.75 or px < 0.75:
                    pixels[y][x] = palette[0 if kind == "brick" else 1]
                elif py < 1.7:
                    pixels[y][x] = palette[4]
    elif kind == "rug":
        for y in range(PERIOD):
            for x in range(PERIOD):
                diagonal = (x + y) % 8
                other = (x - y) % 8
                if diagonal == 0 or other == 0:
                    pixels[y][x] = tint(base, 1.33, 9)
                elif diagonal == 1 or other == 1:
                    pixels[y][x] = palette[1]

    image = Image.new("RGB", (SIZE, SIZE))
    for y in range(SIZE):
        for x in range(SIZE):
            image.putpixel((x, y), pixels[y % PERIOD][x % PERIOD])
    return image


def material_images(materials, seed):
    textures = []
    for index, (_, kind, color, _) in enumerate(materials):
        canonical = surface(kind, rgb(color), seed + index * 701, 0)
        variants = [canonical]
        for variant in range(1, VARIANTS):
            image = surface(kind, rgb(color), seed + index * 701, variant)
            # Variant interiors differ; every boundary retains the shared periodic sample.
            for position in range(SIZE):
                for point in [
                    (position, 0),
                    (position, PERIOD),
                    (0, position),
                    (PERIOD, position),
                ]:
                    image.putpixel(point, canonical.getpixel(point))
            variants.append(image)
        textures.append(variants)
    return textures


def sample_coordinates():
    samples = []
    for y in range(SIZE):
        for x in range(SIZE):
            u, v = x / PERIOD, y / PERIOD
            taper = min(1.0, min(x, y, PERIOD - x, PERIOD - y) / 3)
            jitter = (noise(x, y, 7, 932) - 0.5) * 0.19 * taper
            samples.append(
                (x, y, [(1 - u) * (1 - v), u * (1 - v), (1 - u) * v, u * v], jitter)
            )
    return samples


SAMPLES = sample_coordinates()


def wang_tile(corners, materials, textures):
    tile = Image.new("RGB", (SIZE, SIZE))
    unique = sorted(set(corners))
    if len(unique) == 1:
        return textures[unique[0]][0], unique[0]
    center = unique[0]
    for x, y, corner_weights, jitter in SAMPLES:
        weights = {material: 0.0 for material in unique}
        for material, weight in zip(corners, corner_weights):
            weights[material] += weight
        for material in unique:
            weights[material] += jitter * (1 if material % 2 else -1)
        ranked = sorted(unique, key=lambda material: (-weights[material], material))
        primary, secondary = ranked[:2]
        gap = weights[primary] - weights[secondary]
        color = textures[primary][0].getpixel((x, y))
        if gap < 0.10:
            kind, other_kind = materials[primary][1], materials[secondary][1]
            if kind == "water" and other_kind != "water":
                color = blend(color, (210, 224, 190), (1 - gap / 0.10) * 0.38)
            elif kind in ["grass", "moss"] and other_kind not in ["grass", "moss"]:
                color = tint(color, 0.91 if ((x % PERIOD) + (y % PERIOD)) % 3 else 1.08)
            elif kind == "rug":
                color = tint(color, 1.15, 3)
            else:
                color = blend(
                    color,
                    textures[secondary][0].getpixel((x, y)),
                    (1 - gap / 0.10) * 0.30,
                )
        tile.putpixel((x, y), color)
        if x == SIZE // 2 and y == SIZE // 2:
            center = primary
    return tile, center


def tile_metadata(slug, materials, entries):
    lines = [
        '[gd_resource type="TileSet" format=3]',
        f'[ext_resource type="Texture2D" path="res://Assets/Sprites/TerrainCollections/{slug}_terrain.png" id="atlas"]',
        '[sub_resource type="TileSetAtlasSource" id="Terrain"]',
        'texture = ExtResource("atlas")',
        "texture_region_size = Vector2i(32, 32)",
    ]
    for entry in entries:
        column, row = entry["atlas"]
        cell = f"{column}:{row}"
        centers = [entry["center"]] + [
            material
            for material in sorted(set(entry["corners"]))
            if material != entry["center"]
        ]
        alternatives = [(center, entry["corners"]) for center in centers]
        if len(set(entry["corners"])) == 1 and entry["variant"] == 0:
            material = entry["center"]
            alternatives += [
                (material, [material if mask & (1 << bit) else -1 for bit in range(4)])
                for mask in range(15)
            ]
        lines.append(f"{cell}/next_alternative_id = {len(alternatives)}")
        for alternative, (center, corners) in enumerate(alternatives):
            key = f"{cell}/{alternative}"
            walkable = materials[entry["center"]][3]
            lines += [
                f"{key} = {alternative}",
                f"{key}/terrain_set = 0",
                f"{key}/terrain = {center}",
                f"{key}/probability = {0.40 if len(set(entry['corners'])) == 1 else 1.0}",
                f"{key}/custom_data_0 = {'true' if walkable else 'false'}",
            ]
            if not walkable:
                lines.append(
                    f"{key}/physics_layer_0/polygon_0/points = PackedVector2Array(-16, -16, 16, -16, 16, 16, -16, 16)"
                )
            for name, terrain in zip(CORNERS, corners):
                lines.append(f"{key}/terrains_peering_bit/{name} = {terrain}")
    lines += [
        "[resource]",
        "tile_size = Vector2i(32, 32)",
        "physics_layer_0/collision_layer = 1",
        'custom_data_layer_0/name = "walkable"',
        "custom_data_layer_0/type = 1",
        "terrain_set_0/mode = 1",
    ]
    for index, (name, _, color, _) in enumerate(materials):
        channels = ", ".join(f"{channel / 255:.6f}" for channel in rgb(color))
        lines += [
            f'terrain_set_0/terrain_{index}/name = "{name}"',
            f"terrain_set_0/terrain_{index}/color = Color({channels}, 1)",
        ]
    lines.append('sources/0 = SubResource("Terrain")')
    (RESOURCES / f"{slug}.tres").write_text("\n".join(lines) + "\n")


def build_theme(slug, materials, seed):
    textures = material_images(materials, seed)
    count = len(materials) ** 4 + len(materials) * (VARIANTS - 1)
    atlas = Image.new("RGBA", (COLUMNS * SIZE, math.ceil(count / COLUMNS) * SIZE))
    entries = []
    for corners in itertools.product(range(len(materials)), repeat=4):
        tile, center = wang_tile(corners, materials, textures)
        index = len(entries)
        cell = [index % COLUMNS, index // COLUMNS]
        atlas.paste(tile, (cell[0] * SIZE, cell[1] * SIZE))
        entries.append(
            {"atlas": cell, "corners": list(corners), "center": center, "variant": 0}
        )
    for material, variants in enumerate(textures):
        for variant in range(1, VARIANTS):
            index = len(entries)
            cell = [index % COLUMNS, index // COLUMNS]
            atlas.paste(variants[variant], (cell[0] * SIZE, cell[1] * SIZE))
            entries.append(
                {
                    "atlas": cell,
                    "corners": [material] * 4,
                    "center": material,
                    "variant": variant,
                }
            )
    atlas.save(OUTPUT / f"{slug}_terrain.png")
    swatches = Image.new("RGB", (len(materials) * SIZE, VARIANTS * SIZE))
    for material, variants in enumerate(textures):
        for variant, texture in enumerate(variants):
            swatches.paste(texture, (material * SIZE, variant * SIZE))
    swatches.save(OUTPUT / f"{slug}_surfaces.png")
    manifest = {
        "tile_size": SIZE,
        "atlas_columns": COLUMNS,
        "variants_per_material": VARIANTS,
        "materials": [
            {"name": name, "kind": kind, "walkable": walkable}
            for name, kind, _, walkable in materials
        ],
        "entries": entries,
    }
    (OUTPUT / f"{slug}_terrain.json").write_text(
        json.dumps(manifest, separators=(",", ":")) + "\n"
    )
    tile_metadata(slug, materials, entries)
    print(
        f"Built {slug}: {len(entries)} native32 tiles, complete six-material corner coverage",
        flush=True,
    )


def build():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    RESOURCES.mkdir(parents=True, exist_ok=True)
    for index, (slug, materials) in enumerate(THEMES.items()):
        build_theme(slug, materials, 1709 + index * 9001)


if __name__ == "__main__":
    build()
