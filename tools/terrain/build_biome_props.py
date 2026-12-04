"""Draw original native-grid scenery; source artwork and existing maps are untouched."""

from pathlib import Path
import json
import math
import random
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "Assets/Sprites/TerrainCollections"
RESOURCES = ROOT / "Resources/Terrain/Collections"
CELL = 32
ATLAS_SIZE = (512, 256)
INK = "#4a4e43"
WOOD = ["#594638", "#79573e", "#a67a4f", "#c59b65", "#e1ba80"]
STONE = ["#46545b", "#62747a", "#839197", "#a7b1ad", "#c4c8b5"]
LEAF = ["#355e45", "#4d784c", "#71964e", "#94b45c", "#bed172"]


def shadow(draw, box):
    draw.ellipse(box, fill=(39, 50, 46, 65))


def outlined(draw, points, fill, outline=INK):
    draw.polygon(points, fill=fill)
    draw.line(points + [points[0]], fill=outline, width=1)


def plank(draw, box, palette=WOOD, vertical=False, seed=1):
    x0, y0, x1, y1 = box
    draw.rectangle(box, fill=palette[1], outline=palette[0])
    if vertical:
        for x in range(x0 + 1, x1, 7):
            draw.line((x, y0 + 1, x, y1 - 1), fill=palette[3])
            draw.line((x + 6, y0 + 1, x + 6, y1 - 1), fill=palette[0])
    else:
        for y in range(y0 + 1, y1, 6):
            draw.line((x0 + 1, y, x1 - 1, y), fill=palette[3])
            draw.line((x0 + 1, y + 5, x1 - 1, y + 5), fill=palette[0])
    rng = random.Random(seed)
    for _ in range(max(1, (x1 - x0) * (y1 - y0) // 90)):
        x = rng.randint(x0 + 2, max(x0 + 2, x1 - 6))
        y = rng.randint(y0 + 2, max(y0 + 2, y1 - 3))
        draw.line((x, y, min(x1 - 1, x + rng.randrange(3, 7)), y), fill=palette[2])


def barrel(draw, box, palette=WOOD, hoops="#58676b"):
    x, y, w, h = box
    shadow(draw, (x, y + h - 4, x + w, y + h + 1))
    outlined(
        draw,
        [
            (x + 3, y + 3),
            (x + w - 4, y + 3),
            (x + w - 1, y + 8),
            (x + w - 2, y + h - 5),
            (x + w - 5, y + h - 1),
            (x + 4, y + h - 1),
            (x, y + h - 6),
            (x, y + 8),
        ],
        palette[2],
        palette[0],
    )
    for px in range(x + 4, x + w - 2, 4):
        draw.line((px, y + 5, px, y + h - 3), fill=palette[1])
        draw.line((px + 1, y + 6, px + 1, y + h - 4), fill=palette[3])
    draw.ellipse((x + 2, y, x + w - 3, y + 6), fill=palette[1], outline=palette[0])
    draw.arc((x + 3, y + 1, x + w - 4, y + 5), 185, 345, fill=palette[4])
    for py in [y + 9, y + h - 7]:
        draw.line((x + 1, py, x + w - 2, py), fill=hoops, width=3)
        draw.line((x + 2, py - 1, x + w - 3, py - 1), fill="#9ca49a")


def crate(draw, box, seed=3):
    x, y, w, h = box
    shadow(draw, (x, y + h - 2, x + w, y + h + 2))
    plank(draw, (x, y + 4, x + w, y + h), seed=seed)
    outlined(
        draw, [(x, y + 4), (x + 5, y), (x + w + 3, y), (x + w, y + 4)], WOOD[3], WOOD[0]
    )
    draw.rectangle((x + 2, y + 6, x + 4, y + h - 1), fill=WOOD[3])
    draw.rectangle((x + w - 4, y + 6, x + w - 2, y + h - 1), fill=WOOD[3])
    draw.line((x + 5, y + h - 2, x + w - 5, y + 7), fill=WOOD[0], width=4)
    draw.line((x + 5, y + h - 3, x + w - 5, y + 6), fill=WOOD[3], width=2)
    for px, py in [
        (x + 3, y + 7),
        (x + 3, y + h - 3),
        (x + w - 3, y + 7),
        (x + w - 3, y + h - 3),
    ]:
        draw.point((px, py), fill="#474f52")


def rock(draw, box, palette=STONE, moss=False):
    x, y, w, h = box
    shadow(draw, (x - 1, y + h - 3, x + w + 1, y + h + 1))
    points = [
        (x, y + h - 5),
        (x + 2, y + h // 3),
        (x + w // 3, y),
        (x + w - 4, y + 2),
        (x + w, y + h // 2),
        (x + w - 2, y + h - 2),
        (x + w // 3, y + h),
    ]
    outlined(draw, points, palette[1], palette[0])
    draw.polygon(
        [
            (x + 3, y + h // 3),
            (x + w // 3, y + 1),
            (x + w - 5, y + 3),
            (x + w - 8, y + h // 2),
            (x + w // 3, y + h // 2 + 2),
        ],
        fill=palette[3],
    )
    draw.polygon(
        [
            (x + w // 3, y + h // 2 + 2),
            (x + w - 7, y + h // 2),
            (x + w - 1, y + h // 2 + 2),
            (x + w - 3, y + h - 3),
            (x + 5, y + h - 2),
        ],
        fill=palette[2],
    )
    draw.line((x + w // 3, y + 2, x + w // 3 - 2, y + h // 2), fill=palette[4])
    if moss:
        draw.polygon(
            [
                (x + 3, y + h // 3),
                (x + 5, y + 3),
                (x + w // 2, y + 1),
                (x + w // 2 + 4, y + 5),
                (x + w // 3, y + 8),
                (x + 4, y + 7),
            ],
            fill=LEAF[1],
        )
        draw.line((x + 5, y + 3, x + w // 2 - 1, y + 2), fill=LEAF[3])


def tuft(draw, base, palette=LEAF, height=16, stems=7):
    x, y = base
    for i in range(stems):
        lean = (i - stems // 2) * 3
        top = y - height + abs(i - stems // 2) * 2
        outlined(
            draw,
            [
                (x, y),
                (x + lean, top),
                (x + lean + (1 if lean < 0 else -1), top + 5),
                (x + 2, y - 1),
            ],
            palette[1 + i % 3],
            palette[0],
        )


def flower(draw, x, y, color, leaves=LEAF):
    draw.line((x, y + 2, x - 1, y + 10), fill=leaves[0])
    draw.polygon([(x - 1, y + 8), (x - 5, y + 5), (x - 2, y + 5)], fill=leaves[2])
    for px, py in [(x - 3, y), (x + 2, y), (x, y - 3), (x, y + 2)]:
        draw.rectangle((px, py, px + 2, py + 2), fill=color)
    draw.rectangle((x, y, x + 1, y + 1), fill="#f1d778")


def leaf_mass(draw, x, y, rx, ry, palette, rng):
    # Broken leaf edges and offset light masses avoid concentric oval canopies.
    points = []
    for index in range(20):
        angle = index * math.tau / 20
        radius = rng.uniform(0.88, 1.08)
        points.append(
            (
                round(x + math.cos(angle) * rx * radius),
                round(y + math.sin(angle) * ry * radius),
            )
        )
    outlined(draw, points, palette[1], palette[0])
    middle = [
        (round(x + (px - x) * 0.83 - 1), round(y + (py - y) * 0.76 - 2))
        for px, py in points
    ]
    draw.polygon(middle, fill=palette[2])
    highlight = [
        (x - rx * 0.75, y - ry * 0.14),
        (x - rx * 0.68, y - ry * 0.52),
        (x - rx * 0.35, y - ry * 0.64),
        (x - rx * 0.18, y - ry * 0.82),
        (x + rx * 0.23, y - ry * 0.64),
        (x + rx * 0.48, y - ry * 0.25),
        (x + rx * 0.15, y - ry * 0.12),
        (x - rx * 0.12, y - ry * 0.25),
        (x - rx * 0.32, y + ry * 0.07),
        (x - rx * 0.61, y + ry * 0.08),
    ]
    draw.polygon([(round(px), round(py)) for px, py in highlight], fill=palette[3])
    for _ in range(max(8, int(rx * ry / 30))):
        px = rng.randint(round(x - rx * 0.70), round(x + rx * 0.65))
        py = rng.randint(round(y - ry * 0.65), round(y + ry * 0.6))
        if ((px - x) / rx) ** 2 + ((py - y) / ry) ** 2 > 0.7:
            continue
        color = (
            palette[4]
            if py < y - ry * 0.25 and px < x + rx * 0.2
            else palette[3 if py < y else 2]
        )
        draw.polygon(
            [
                (px, py),
                (px + 2, py - 1),
                (px + 4, py),
                (px + 2, py + 2),
                (px - 1, py + 1),
            ],
            fill=color,
        )
        if py > y:
            draw.line((px + 1, py + 3, px + 3, py + 3), fill=palette[1])


def tree(draw, width, height, palette=LEAF, seed=2, slender=False, bark=WOOD):
    cx, base = width // 2, height - 7
    shadow(draw, (cx - width // 3, base - 6, cx + width // 3, base + 4))
    outlined(
        draw,
        [
            (cx - 8, base + 1),
            (cx - 5, base - 10),
            (cx - 5, base - 33),
            (cx - 11, base - 42),
            (cx - 7, base - 45),
            (cx + 1, base - 35),
            (cx + 7, base - 42),
            (cx + 11, base - 40),
            (cx + 5, base - 29),
            (cx + 5, base - 10),
            (cx + 9, base + 1),
            (cx + 14, base + 3),
            (cx + 2, base + 2),
            (cx - 3, base + 4),
            (cx - 14, base + 3),
        ],
        bark[1],
        bark[0],
    )
    draw.polygon(
        [
            (cx - 3, base - 30),
            (cx, base - 33),
            (cx + 1, base - 9),
            (cx + 5, base + 1),
            (cx - 2, base),
            (cx - 5, base + 2),
        ],
        fill=bark[2],
    )
    draw.line(
        (cx - 3, base - 28, cx - 2, base - 9, cx - 5, base + 1), fill=bark[3], width=2
    )
    draw.line((cx + 3, base - 22, cx + 2, base - 10, cx + 5, base - 3), fill=bark[0])
    rng = random.Random(seed)
    if slender:
        clusters = [
            (0.46, 0.14, 0.22, 0.10),
            (0.35, 0.27, 0.27, 0.12),
            (0.68, 0.33, 0.25, 0.13),
            (0.25, 0.45, 0.22, 0.12),
            (0.59, 0.49, 0.31, 0.15),
            (0.42, 0.58, 0.27, 0.11),
        ]
        for y in range(base - 24, base - 3, 6):
            draw.line((cx - 3 + y % 3, y, cx + 1, y), fill=bark[0])
    else:
        clusters = [
            (0.48, 0.19, 0.25, 0.15),
            (0.27, 0.31, 0.24, 0.19),
            (0.73, 0.31, 0.23, 0.18),
            (0.49, 0.36, 0.28, 0.22),
            (0.18, 0.47, 0.15, 0.15),
            (0.79, 0.49, 0.17, 0.15),
            (0.35, 0.54, 0.25, 0.16),
            (0.59, 0.57, 0.23, 0.15),
        ]
    for x, y, rx, ry in clusters:
        leaf_mass(
            draw,
            round(3 + x * (width - 6)),
            round(y * height),
            round(rx * (width - 8)),
            round(ry * height),
            palette,
            rng,
        )


def fence(draw, x=0, y=12, style="wood"):
    palette = (
        WOOD
        if style == "wood"
        else ["#616b63", "#819283", "#a2afa0", "#d3d4b3", "#ece4c5"]
    )
    for py in [y + 4, y + 11]:
        draw.rectangle((0, py, 31, py + 3), fill=palette[1])
        draw.line((0, py, 31, py), fill=palette[3])
        draw.line((0, py + 3, 31, py + 3), fill=palette[0])
    for px in [x + 5, x + 23]:
        outlined(
            draw,
            [(px - 2, y + 16), (px - 2, y), (px, y - 3), (px + 3, y), (px + 3, y + 16)],
            palette[2],
            palette[0],
        )
        draw.line((px - 1, y + 1, px - 1, y + 15), fill=palette[4])


def pot(draw, x, y, flowers=False):
    outlined(
        draw,
        [(x - 7, y), (x + 7, y), (x + 5, y + 10), (x - 4, y + 10)],
        "#a76b50",
        "#694c40",
    )
    draw.rectangle((x - 8, y - 1, x + 8, y + 2), fill="#c38b65", outline="#694c40")
    draw.line((x - 5, y + 3, x - 4, y + 8), fill="#e1ac78", width=2)
    tuft(draw, (x, y - 1), height=13, stems=5)
    if flowers:
        for px, py in [(x - 4, y - 9), (x + 3, y - 13), (x + 6, y - 6)]:
            flower(draw, px, py, "#db927d")


def rope(draw, x, y):
    for i in range(3):
        draw.arc(
            (x - 10 + i * 2, y - 6 + i, x + 10 - i * 2, y + 6 - i),
            0,
            355,
            fill="#8d754e",
            width=3,
        )
        draw.arc(
            (x - 10 + i * 2, y - 6 + i, x + 10 - i * 2, y + 6 - i),
            185,
            335,
            fill="#d8c69a",
        )
    draw.line((x + 7, y + 3, x + 12, y + 8, x + 10, y + 12), fill="#b8a276", width=2)


def lamp(draw, x, y, tall=True):
    if tall:
        draw.rectangle((x - 1, y + 3, x + 1, y + 32), fill="#596262")
        draw.line((x - 1, y + 3, x - 1, y + 30), fill="#a0a58a")
        draw.ellipse((x - 5, y + 30, x + 5, y + 34), fill="#535b54")
    draw.rectangle((x - 5, y, x + 5, y + 10), fill="#6b6960", outline="#414f50")
    draw.rectangle((x - 3, y + 2, x + 3, y + 8), fill="#e8ba6a")
    draw.rectangle((x - 2, y + 2, x, y + 6), fill="#f3dca1")
    outlined(
        draw,
        [(x - 7, y), (x - 3, y - 4), (x + 3, y - 4), (x + 7, y)],
        "#6b7f7e",
        "#414f50",
    )
    draw.line((x - 3, y - 3, x + 2, y - 3), fill="#a5aea0")


def roof(draw, box, palette):
    x, y, w, h = box
    outlined(
        draw,
        [
            (x + 10, y),
            (x + w - 10, y),
            (x + w, y + h - 2),
            (x + w - 2, y + h),
            (x, y + h),
        ],
        palette[0],
        WOOD[0],
    )
    for row, py in enumerate(range(y + 3, y + h, 5)):
        inset = max(0, 9 - (py - y) * 10 // h)
        for px in range(x + inset + 1, x + w - inset - 2, 7):
            offset = (row % 2) * 3
            draw.line(
                (px + offset, py, min(x + w - inset - 1, px + offset + 5), py),
                fill=palette[2],
            )
            draw.line(
                (px + offset, py + 2, min(x + w - inset - 1, px + offset + 5), py + 2),
                fill=palette[1],
            )
    draw.line((x + 11, y + 1, x + w - 11, y + 1), fill=palette[3], width=2)


def cottage(draw):
    shadow(draw, (10, 80, 87, 94))
    draw.rectangle((16, 36, 80, 86), fill="#cfbc91", outline=WOOD[0])
    draw.rectangle((18, 53, 78, 83), fill="#e5d3a4")
    for px in [19, 47, 77]:
        draw.rectangle((px, 40, px + 3, 85), fill=WOOD[2], outline=WOOD[0])
    draw.rectangle((18, 56, 78, 59), fill=WOOD[2])
    roof(draw, (8, 15, 80, 36), ["#815f5b", "#9b7064", "#c09073", "#ddb090"])
    draw.rectangle((64, 9, 74, 25), fill="#8b8373", outline="#575c55")
    draw.rectangle((62, 7, 76, 11), fill="#aca18a", outline="#575c55")
    for y in [14, 20]:
        draw.line((65, y, 73, y), fill="#c5b695")
    outlined(
        draw,
        [(40, 85), (40, 67), (43, 63), (51, 63), (55, 67), (55, 85)],
        WOOD[1],
        WOOD[0],
    )
    draw.line((43, 67, 43, 83), fill=WOOD[3])
    draw.point((51, 76), fill="#e6c57c")
    for px in [24, 62]:
        draw.rectangle((px, 63, px + 10, 75), fill="#536c72", outline=WOOD[0])
        draw.rectangle((px + 2, 65, px + 8, 72), fill="#a7c4bf")
        draw.line((px + 5, 64, px + 5, 74), fill=WOOD[1])
        draw.line((px + 1, 69, px + 9, 69), fill=WOOD[1])
        draw.rectangle((px - 2, 75, px + 12, 78), fill=WOOD[2])
    draw.rectangle((37, 86, 59, 90), fill="#acac96", outline="#6f7668")


def cave(draw):
    shadow(draw, (4, 50, 91, 62))
    outlined(
        draw,
        [
            (5, 52),
            (4, 35),
            (11, 17),
            (23, 6),
            (47, 3),
            (69, 7),
            (85, 21),
            (92, 43),
            (89, 57),
            (67, 59),
            (62, 32),
            (55, 24),
            (40, 23),
            (31, 30),
            (27, 58),
        ],
        STONE[1],
        STONE[0],
    )
    outlined(
        draw,
        [(29, 57), (32, 35), (39, 26), (55, 26), (63, 35), (66, 58)],
        "#263b43",
        "#344851",
    )
    draw.polygon(
        [(36, 54), (38, 37), (45, 30), (57, 31), (62, 42), (64, 57)], fill="#1d3038"
    )
    facets = [
        [(9, 30), (16, 16), (31, 10), (27, 22), (18, 33)],
        [(29, 8), (48, 5), (56, 9), (49, 18), (30, 21)],
        [(55, 10), (69, 10), (81, 23), (68, 25)],
        [(74, 29), (84, 24), (89, 43), (81, 48)],
        [(9, 37), (20, 35), (24, 55), (8, 52)],
        [(70, 36), (77, 45), (82, 56), (69, 56)],
    ]
    for i, points in enumerate(facets):
        outlined(draw, points, STONE[2 + i % 2], STONE[1])
    for points in [
        [(13, 22), (21, 13), (30, 10)],
        [(32, 9), (47, 6), (54, 10)],
        [(70, 13), (77, 20)],
    ]:
        draw.line(points, fill=STONE[4], width=2)
    for px, py in [(15, 26), (63, 17), (78, 30)]:
        draw.line((px, py, px + 2, py + 9, px - 1, py + 16), fill="#4c684e", width=2)
        for j in range(3):
            draw.rectangle(
                (px - 1 + j % 2 * 3, py + j * 5, px + 2 + j % 2 * 3, py + 2 + j * 5),
                fill="#8da264",
            )
    draw.polygon([(33, 58), (39, 54), (56, 54), (64, 59)], fill="#8c8067")


class Sheet:
    def __init__(self, theme):
        self.theme = theme
        self.image = Image.new("RGBA", ATLAS_SIZE)
        self.tiles = []
        self.x = self.y = self.row_height = 0

    def add(
        self,
        name,
        size,
        paint,
        footprint=None,
        solid=False,
        collision_polygons=None,
        connectable=False,
    ):
        w, h = size
        if self.x + w > ATLAS_SIZE[0] // CELL:
            self.x = 0
            self.y += self.row_height
            self.row_height = 0
        if self.y + h > ATLAS_SIZE[1] // CELL:
            raise ValueError("Prop sheet overflow")
        sprite = Image.new("RGBA", (w * CELL, h * CELL))
        paint(ImageDraw.Draw(sprite))
        if sprite.getbbox() is None:
            raise ValueError("Empty prop: " + name)
        self.image.alpha_composite(sprite, (self.x * CELL, self.y * CELL))
        ground = list(footprint or size)
        if collision_polygons is None:
            collision_polygons = []
            if solid:
                width = min(ground[0] * 16 - 4, w * 16 - 3)
                top = 16 - ground[1] * 32 + 8
                collision_polygons = [
                    [[-width, top], [width, top], [width, 14], [-width, 14]]
                ]

        self.tiles.append(
            {
                "id": name,
                "atlas": [self.x, self.y],
                "size": [w, h],
                "texture_origin": [0, -(h - 1) * CELL // 2],
                "footprint": ground,
                "solid": solid,
                "connectable": connectable,
                "collision_polygons": collision_polygons,
            }
        )
        self.x += w
        self.row_height = max(self.row_height, h)

    def preview(self):
        height = max((tile["atlas"][1] + tile["size"][1]) * CELL for tile in self.tiles)
        art = self.image.crop((0, 0, ATLAS_SIZE[0], height))
        art = art.resize((art.width * 2, art.height * 2), Image.Resampling.NEAREST)
        result = Image.new("RGBA", (art.width, art.height + 24), "#202925")
        ImageDraw.Draw(result).text(
            (8, 6), self.theme.replace("_", " ").title(), fill="#e5d8b9"
        )
        result.alpha_composite(art, (0, 24))
        return result

    def save(self):
        folder = OUTPUT / self.theme
        folder.mkdir(parents=True, exist_ok=True)
        self.image.save(folder / "props.png")
        self.preview().save(folder / "preview.png")
        resource = RESOURCES / (self.theme + "_props.tres")
        resource.parent.mkdir(parents=True, exist_ok=True)
        path = "res://" + (folder / "props.png").relative_to(ROOT).as_posix()
        lines = [
            '[gd_resource type="TileSet" load_steps=3 format=3]',
            f'[ext_resource type="Texture2D" path="{path}" id="1"]',
            '[sub_resource type="TileSetAtlasSource" id="Atlas"]',
            'texture = ExtResource("1")',
            "texture_region_size = Vector2i(32, 32)",
        ]
        for tile in self.tiles:
            key = "%d:%d" % tuple(tile["atlas"])
            if tile["size"] != [1, 1]:
                lines.append(f'{key}/size_in_atlas = Vector2i{tuple(tile["size"])}')
            lines.append(f"{key}/0 = 0")
            lines.append(
                f'{key}/0/texture_origin = Vector2i{tuple(tile["texture_origin"])}'
            )
            lines.append(f'{key}/0/custom_data_0 = "{tile["id"]}"')
            lines.append(f'{key}/0/custom_data_1 = Vector2i{tuple(tile["footprint"])}')
            for index, polygon in enumerate(tile["collision_polygons"]):
                coordinates = ", ".join(
                    str(value) for point in polygon for value in point
                )
                lines.append(
                    f"{key}/0/physics_layer_0/polygon_{index}/points = PackedVector2Array({coordinates})"
                )
        lines += [
            "[resource]",
            f'resource_name = "{self.theme.replace("_", " ").title()} · Scenery"',
            "tile_size = Vector2i(32, 32)",
            "physics_layer_0/collision_layer = 1",
            "physics_layer_0/collision_mask = 0",
            'custom_data_layer_0/name = "prop_id"',
            "custom_data_layer_0/type = 4",
            'custom_data_layer_1/name = "footprint"',
            "custom_data_layer_1/type = 6",
            'sources/0 = SubResource("Atlas")',
        ]
        resource.write_text(
            "\n\n".join(lines[:2]) + "\n\n" + "\n".join(lines[2:]) + "\n"
        )
        return {
            "atlas": path,
            "resource": "res://" + resource.relative_to(ROOT).as_posix(),
            "atlas_size": list(ATLAS_SIZE),
            "tiles": self.tiles,
        }


def beach():
    s = Sheet("beach_dock")
    s.add("weathered_barrel", (1, 1), lambda d: barrel(d, (6, 5, 19, 23)), (1, 1), True)
    s.add("fishing_crate", (1, 1), lambda d: crate(d, (5, 8, 20, 19)), (1, 1), True)
    s.add("rope_coil", (1, 1), lambda d: rope(d, 14, 16))

    def post(d):
        shadow(d, (8, 23, 26, 29))
        plank(d, (12, 8, 21, 27), vertical=True)
        d.ellipse((10, 4, 23, 11), fill=WOOD[3], outline=WOOD[0])
        d.ellipse((13, 6, 20, 9), outline=WOOD[1])
        d.line((10, 15, 23, 15), fill="#c9b57e", width=3)
        d.line((11, 17, 23, 17), fill="#8c815f")

    s.add("dock_bollard", (1, 1), post, (1, 1), True)
    s.add(
        "seagrass_tall",
        (1, 1),
        lambda d: tuft(
            d, (16, 29), ["#526d4a", "#72935d", "#8eae68", "#b9c881", "#d8d99e"], 23, 9
        ),
    )
    s.add(
        "dune_grass",
        (1, 1),
        lambda d: tuft(
            d, (15, 28), ["#7c8054", "#999c64", "#b3b778", "#d0cc94", "#e4dbb2"], 14, 7
        ),
    )
    s.add(
        "tidal_boulder",
        (2, 1),
        lambda d: (
            rock(
                d,
                (4, 4, 38, 23),
                ["#677d78", "#85928a", "#a6b0a1", "#c1c7ae", "#dce0c3"],
            ),
            rock(d, (41, 15, 16, 13), STONE),
        ),
        (2, 1),
        True,
    )

    def shells(d):
        for x, y, c in [(9, 18, "#f0ddbc"), (22, 10, "#dfb9a0")]:
            outlined(
                d,
                [
                    (x - 6, y + 4),
                    (x - 6, y),
                    (x - 3, y - 4),
                    (x + 3, y - 4),
                    (x + 6, y),
                    (x + 4, y + 5),
                ],
                c,
                "#b09d80",
            )
            for dx in [-3, 0, 3]:
                d.line((x, y + 3, x + dx, y - 2), fill="#cbb495")

    s.add("shell_scatter", (1, 1), shells)

    def anchor(d):
        d.ellipse((12, 3, 19, 10), outline="#56676a", width=2)
        d.line((16, 9, 16, 26), fill="#586f74", width=3)
        d.line((8, 12, 24, 12), fill="#80989a", width=2)
        d.arc((4, 11, 27, 28), 0, 180, fill="#526a72", width=3)
        d.line((5, 20, 6, 26, 11, 24), fill="#526a72", width=2)
        d.line((26, 20, 25, 26, 20, 24), fill="#526a72", width=2)

    s.add("old_anchor", (1, 1), anchor)

    def driftwood(d):
        outlined(
            d,
            [
                (3, 20),
                (10, 16),
                (24, 16),
                (34, 9),
                (42, 9),
                (36, 17),
                (53, 20),
                (60, 25),
                (48, 27),
                (29, 23),
                (13, 26),
                (4, 25),
            ],
            "#a99370",
            "#70654f",
        )
        d.line((6, 21, 19, 19, 31, 20, 48, 23), fill="#d9c69e", width=2)
        d.line((22, 22, 34, 18, 39, 12), fill="#7f745b")

    s.add("driftwood_branch", (2, 1), driftwood)

    def boat(d):
        shadow(d, (8, 44, 56, 61))
        outlined(
            d,
            [
                (31, 3),
                (45, 13),
                (54, 40),
                (50, 54),
                (37, 60),
                (22, 58),
                (12, 47),
                (14, 28),
                (22, 12),
            ],
            WOOD[2],
            WOOD[0],
        )
        outlined(
            d,
            [
                (31, 9),
                (40, 17),
                (48, 39),
                (45, 49),
                (35, 54),
                (24, 51),
                (18, 43),
                (20, 29),
                (26, 16),
            ],
            WOOD[0],
        )
        for y, w in [(24, 11), (38, 16), (48, 12)]:
            d.rectangle((32 - w, y, 32 + w, y + 4), fill=WOOD[3], outline=WOOD[1])
        d.line((17, 17, 49, 47), fill="#c6ad79", width=2)
        d.polygon([(47, 43), (54, 48), (52, 53), (45, 49)], fill="#dcc391")

    s.add("beached_rowboat", (2, 2), boat, (2, 2), True)

    def sail(d):
        d.line((18, 4, 18, 56), fill=WOOD[1], width=3)
        outlined(d, [(20, 5), (45, 38), (21, 35)], "#e8ddbc", "#a69e83")
        d.line((23, 14, 40, 35), fill="#f6ebc9", width=2)
        d.line((8, 45, 45, 45), fill=WOOD[3], width=2)
        d.polygon(
            [(6, 44), (48, 44), (41, 55), (16, 55)], fill=WOOD[2], outline=WOOD[0]
        )

    s.add("little_sailboat", (2, 2), sail, (2, 1), True)
    return s


def forest():
    s = Sheet("bright_forest")
    s.add(
        "sunlit_oak",
        (3, 3),
        lambda d: tree(
            d, 96, 96, ["#2c513d", "#426b45", "#638f4a", "#91b45b", "#c6d483"]
        ),
        (1, 1),
        True,
        collision_polygons=[[[-5, -6], [5, -6], [6, 12], [-6, 12]]],
    )
    s.add(
        "silver_birch",
        (2, 3),
        lambda d: tree(
            d,
            64,
            96,
            ["#416951", "#5a8256", "#83a764", "#abc578", "#cfdb94"],
            17,
            True,
            ["#646a5a", "#c2c1a0", "#d6d5ad", "#eee1b9", "#faf0cb"],
        ),
        (1, 1),
        True,
        collision_polygons=[[[-4, -6], [4, -6], [5, 12], [-5, 12]]],
    )

    def stump(d):
        shadow(d, (4, 23, 29, 29))
        outlined(
            d,
            [
                (7, 13),
                (24, 13),
                (26, 25),
                (29, 28),
                (21, 27),
                (15, 30),
                (9, 27),
                (3, 28),
                (6, 23),
            ],
            WOOD[1],
            WOOD[0],
        )
        d.ellipse((6, 8, 25, 18), fill=WOOD[3], outline=WOOD[0])
        d.ellipse((10, 11, 22, 16), outline=WOOD[1])
        d.line((16, 12, 17, 15, 20, 13), fill=WOOD[2])
        d.line((9, 19, 8, 24), fill=WOOD[3])

    s.add("old_stump", (1, 1), stump, (1, 1), True)

    def log(d):
        plank(d, (7, 11, 55, 23), seed=5)
        d.ellipse((48, 9, 60, 25), fill=WOOD[3], outline=WOOD[0])
        d.ellipse((51, 13, 57, 21), outline=WOOD[1])
        d.line((12, 10, 20, 10, 22, 7, 28, 9, 39, 9), fill=LEAF[1], width=3)
        d.line((13, 9, 20, 9), fill=LEAF[3])

    s.add("mossy_log", (2, 1), log, (2, 1), True)
    s.add("fern", (1, 1), lambda d: tuft(d, (16, 28), height=21, stems=9))
    s.add(
        "bluebell_patch",
        (1, 1),
        lambda d: [flower(d, x, y, "#8292b5") for x, y in [(7, 12), (16, 6), (25, 15)]],
    )
    s.add(
        "warm_wildflowers",
        (1, 1),
        lambda d: [flower(d, x, y, "#e6b169") for x, y in [(8, 12), (21, 6), (23, 17)]],
    )
    s.add(
        "leafy_boulder",
        (1, 1),
        lambda d: rock(d, (3, 8, 26, 20), moss=True),
        (1, 1),
        True,
    )

    def mushrooms(d):
        for x, y, r in [(9, 19, 6), (21, 14, 8)]:
            d.rectangle((x - 1, y + 2, x + 1, y + 10), fill="#d2c4a1")
            d.pieslice(
                (x - r, y - r + 3, x + r, y + 5),
                180,
                360,
                fill="#b4795f",
                outline="#795848",
            )
            d.line((x - r + 1, y + 2, x + r - 1, y + 2), fill="#e5b38a")
            d.point((x - 2, y - 2), fill="#edc69a")

    s.add("woodland_mushrooms", (1, 1), mushrooms)

    def bush(d):
        for x, y, r in [(10, 20, 9), (21, 20, 9), (16, 13, 10)]:
            d.ellipse((x - r, y - r, x + r, y + r), fill=LEAF[1], outline=LEAF[0])
            d.arc(
                (x - r + 2, y - r + 2, x + r - 2, y + r - 3),
                190,
                280,
                fill=LEAF[3],
                width=2,
            )
        for x, y in [(9, 17), (20, 12), (23, 23)]:
            d.rectangle((x, y, x + 2, y + 2), fill="#c88572")

    s.add("redberry_shrub", (1, 1), bush, (1, 1), True)

    def sign(d):
        d.rectangle((14, 15, 17, 29), fill=WOOD[1])
        outlined(d, [(5, 6), (24, 6), (29, 12), (24, 18), (5, 18)], WOOD[2], WOOD[0])
        d.line((7, 8, 22, 8), fill=WOOD[4])
        d.line((10, 13, 23, 13), fill=WOOD[0])
        d.line((20, 10, 24, 13, 20, 16), fill=WOOD[0])

    s.add("trail_sign", (1, 1), sign, (1, 1), True)
    s.add(
        "soft_grass_clump",
        (1, 1),
        lambda d: (
            tuft(d, (10, 26), height=12, stems=5),
            tuft(d, (23, 29), height=15, stems=5),
        ),
    )
    return s


def town():
    s = Sheet("town")
    s.add("plaster_cottage", (3, 3), cottage, (3, 2), True)
    s.add(
        "picket_fence",
        (1, 1),
        lambda d: fence(d, style="pale"),
        (1, 1),
        True,
        connectable=True,
    )
    s.add("timber_fence", (1, 1), fence, (1, 1), True, connectable=True)
    s.add("street_lantern", (1, 2), lambda d: lamp(d, 16, 18), (1, 1), True)
    s.add("flower_planter", (1, 1), lambda d: pot(d, 16, 18, True), (1, 1), True)
    s.add("goods_crate", (1, 1), lambda d: crate(d, (5, 8, 20, 19)), (1, 1), True)
    s.add("cask", (1, 1), lambda d: barrel(d, (6, 5, 19, 23)), (1, 1), True)

    def well(d):
        shadow(d, (11, 48, 55, 62))
        d.ellipse((10, 33, 54, 58), fill="#8b9389", outline="#53635e")
        d.rectangle((11, 33, 53, 47), fill="#9da498")
        d.ellipse((10, 24, 54, 46), fill="#bfc3a8", outline="#53635e")
        d.ellipse((17, 28, 47, 40), fill="#385862", outline="#879688")
        for x in [16, 47]:
            d.rectangle((x, 13, x + 3, 43), fill=WOOD[2], outline=WOOD[0])
        roof(d, (7, 7, 50, 19), ["#696d70", "#7a8585", "#99a49c", "#bcc0a8"])
        d.line((32, 22, 32, 37), fill="#a99f7a")
        d.rectangle((28, 34, 36, 40), fill=WOOD[2], outline=WOOD[0])
        for x, y in [(16, 45), (29, 51), (42, 44)]:
            d.line((x, y, x + 8, y), fill="#d5d1b5")

    s.add("village_well", (2, 2), well, (2, 1), True)

    def bench(d):
        plank(d, (7, 5, 56, 14), seed=7)
        plank(d, (5, 15, 58, 24), seed=2)
        for x in [10, 50]:
            d.rectangle((x, 24, x + 4, 29), fill=WOOD[1])

    s.add("park_bench", (2, 1), bench, (2, 1), True)

    def cart(d):
        crate(d, (10, 15, 38, 25))
        for x in [11, 47]:
            d.ellipse((x - 6, 31, x + 6, 47), fill=WOOD[0])
            d.ellipse((x - 4, 33, x + 4, 45), fill=WOOD[2])
            d.line((x, 34, x, 44), fill=WOOD[4])
        d.line((48, 21, 60, 12), fill=WOOD[1], width=3)
        for x, y in [(17, 17), (29, 13), (38, 19)]:
            d.ellipse((x - 5, y - 3, x + 5, y + 5), fill="#9ca975", outline="#677653")

    s.add("produce_handcart", (2, 2), cart, (2, 1), True)
    s.add(
        "roadside_tree",
        (2, 2),
        lambda d: tree(d, 64, 64, seed=43),
        (1, 1),
        True,
        collision_polygons=[[[-5, -6], [5, -6], [6, 12], [-6, 12]]],
    )

    def steps(d):
        for y, w in [(7, 20), (14, 26), (21, 28)]:
            d.rectangle(
                (16 - w // 2, y, 16 + w // 2, y + 7), fill="#92988c", outline="#646f68"
            )
            d.line((17 - w // 2, y, 15 + w // 2, y), fill="#c8c8ac")

    s.add("limestone_steps", (1, 1), steps)
    return s


def interior():
    s = Sheet("house_interior")

    def bed(d):
        plank(d, (5, 5, 26, 58), vertical=True, seed=21)
        d.rectangle((7, 12, 24, 50), fill="#d8cfa9", outline="#8d8065")
        d.rectangle((7, 28, 24, 51), fill="#718a91")
        d.rectangle((9, 28, 14, 49), fill="#97afb0")
        d.rectangle((7, 28, 24, 31), fill="#b3c4b8")
        d.rectangle((9, 16, 22, 24), fill="#efe4c5", outline="#c2b694")
        d.line((10, 17, 20, 17), fill="#fff0cc")
        for x in [5, 24]:
            d.rectangle((x, 4, x + 2, 10), fill=WOOD[3])
            d.rectangle((x, 53, x + 2, 60), fill=WOOD[1])

    s.add("blue_coverlet_bed", (1, 2), bed, (1, 2), True)

    def table(d):
        for x in [8, 52]:
            d.rectangle((x, 20, x + 4, 29), fill=WOOD[1])
        plank(d, (5, 6, 58, 23), seed=4)
        d.line((7, 7, 56, 7), fill=WOOD[4])
        d.ellipse((18, 10, 28, 18), fill="#dfd7b7", outline="#9e9f8c")
        d.ellipse((20, 11, 26, 16), fill="#d69f6d")
        d.rectangle((42, 10, 47, 17), fill="#b7c8bd", outline="#748b88")

    s.add("set_kitchen_table", (2, 1), table, (2, 1), True)

    def chair(d):
        plank(d, (9, 5, 23, 17), vertical=True)
        plank(d, (7, 16, 25, 23))
        for x in [8, 22]:
            d.rectangle((x, 23, x + 2, 29), fill=WOOD[1])

    s.add("wooden_chair", (1, 1), chair, (1, 1), True)

    def rug(d):
        d.rectangle((5, 7, 58, 57), fill="#5e6e7d", outline="#424f61")
        d.rectangle((8, 10, 55, 54), outline="#b7b298", width=2)
        d.rectangle((12, 14, 51, 50), outline="#8e9ea2")
        for x in range(16, 52, 9):
            for y in range(19, 49, 9):
                d.polygon(
                    [(x, y - 2), (x + 2, y), (x, y + 2), (x - 2, y)], fill="#a8b3ad"
                )
        for x in range(6, 59, 3):
            d.line((x, 5, x, 7), fill="#c4bda0")
            d.line((x, 57, x, 60), fill="#c4bda0")

    s.add("woven_indigo_rug", (2, 2), rug)

    def shelf(d):
        plank(d, (7, 5, 56, 54), vertical=True)
        for y in [10, 26, 42]:
            d.rectangle((10, y, 53, y + 12), fill=WOOD[0])
            for i in range(7):
                x = 12 + i * 6
                color = ["#718b89", "#b8876b", "#a4a071", "#81768e"][i % 4]
                d.rectangle((x, y + 2 + i % 3, x + 3, y + 10), fill=color)
                d.point((x + 1, y + 5), fill="#d4c59d")
            d.line((9, y + 12, 54, y + 12), fill=WOOD[4])

    s.add("bookcase", (2, 2), shelf, (2, 1), True)

    def hearth(d):
        d.rectangle((10, 7, 54, 51), fill="#a09b8a", outline="#5b6461")
        for row, y in enumerate(range(10, 46, 8)):
            for x in range(12 + (row % 2) * 8, 51, 16):
                d.line((x, y, min(52, x + 12), y), fill="#c4bea4")
                d.line((x + 13, y, x + 13, y + 6), fill="#737c73")
        outlined(
            d,
            [(19, 50), (19, 33), (24, 25), (40, 25), (45, 33), (45, 50)],
            "#3d4c50",
            "#596660",
        )
        d.polygon(
            [(24, 47), (25, 37), (29, 41), (33, 31), (37, 40), (41, 37), (40, 48)],
            fill="#c48558",
        )
        d.polygon([(28, 47), (31, 39), (34, 44), (37, 38), (38, 48)], fill="#ecc776")
        plank(d, (6, 20, 58, 25))
        d.rectangle((8, 51, 56, 56), fill="#a5a18c", outline="#68736a")

    s.add("stone_hearth", (2, 2), hearth, (2, 1), True)
    s.add("indoor_fern", (1, 1), lambda d: pot(d, 16, 19), (1, 1), True)

    def counter(d):
        plank(d, (4, 10, 60, 29), vertical=True)
        d.rectangle((3, 6, 61, 13), fill="#bbab88", outline=WOOD[0])
        d.line((5, 7, 59, 7), fill="#e1d1ab")
        for x in [15, 43]:
            d.rectangle((x, 18, x + 8, 20), fill=WOOD[0])

    s.add("kitchen_counter", (2, 1), counter, (2, 1), True)

    def basket(d):
        d.arc((7, 5, 25, 23), 180, 360, fill="#8e734c", width=2)
        d.polygon(
            [(6, 16), (26, 16), (24, 28), (9, 28)], fill="#b89a60", outline="#6f6249"
        )
        for y in [19, 23, 26]:
            d.line((9, y, 24, y), fill="#d3b77a")
        for x in [11, 16, 21]:
            d.line((x, 17, x, 27), fill="#89794f")
        d.ellipse((11, 12, 18, 18), fill="#c69c72")
        d.ellipse((17, 12, 24, 18), fill="#aab77d")

    s.add("woven_basket", (1, 1), basket, (1, 1), True)
    s.add("small_lantern", (1, 1), lambda d: lamp(d, 16, 11, False))

    def window(d):
        plank(d, (7, 5, 25, 28), vertical=True)
        d.rectangle((10, 8, 22, 23), fill="#7fabb1", outline=WOOD[0])
        d.polygon([(10, 18), (19, 8), (22, 8), (10, 23)], fill="#bad0c4")
        d.line((16, 8, 16, 24), fill=WOOD[1])
        d.line((10, 16, 23, 16), fill=WOOD[1])
        d.rectangle((5, 26, 27, 29), fill=WOOD[3], outline=WOOD[0])

    s.add("casement_window", (1, 1), window)

    def chest(d):
        crate(d, (5, 12, 21, 15))
        d.pieslice((5, 5, 26, 20), 180, 360, fill=WOOD[3], outline=WOOD[0])
        d.rectangle((15, 15, 18, 22), fill="#c7b46e", outline="#7e774e")

    s.add("linen_chest", (1, 1), chest, (1, 1), True)
    return s


def cave_set():
    s = Sheet("cave_entrance")
    s.add(
        "rooted_cave_mouth",
        (3, 2),
        cave,
        (3, 1),
        True,
        collision_polygons=[
            [[-43, -10], [-22, -10], [-22, 14], [-43, 14]],
            [[22, -10], [43, -10], [43, 14], [22, 14]],
        ],
    )
    s.add(
        "blue_slate_boulder",
        (2, 1),
        lambda d: (rock(d, (4, 4, 36, 23)), rock(d, (39, 12, 21, 16))),
        (2, 1),
        True,
    )

    def crystals(d):
        shadow(d, (4, 23, 29, 29))
        for x, y, h, color in [
            (9, 24, 15, "#7da7ae"),
            (18, 27, 24, "#9ac1bd"),
            (24, 24, 13, "#688d9b"),
        ]:
            outlined(
                d,
                [
                    (x - 3, y),
                    (x - 4, y - h + 5),
                    (x, y - h),
                    (x + 4, y - h + 5),
                    (x + 3, y),
                ],
                color,
                "#486777",
            )
            d.line((x, y - h + 1, x, y - 2), fill="#d0ded2")

    s.add("pale_ore_crystals", (1, 1), crystals, (1, 1), True)

    def stalagmite(d):
        shadow(d, (4, 23, 28, 29))
        outlined(
            d,
            [(5, 27), (10, 15), (12, 6), (16, 2), (20, 10), (23, 23), (27, 28)],
            "#77898c",
            "#445962",
        )
        d.polygon([(12, 8), (16, 3), (16, 26), (8, 26)], fill="#9eaaa2")
        d.line((15, 8, 13, 23), fill="#b8c1b1")

    s.add("limestone_spire", (1, 1), stalagmite, (1, 1), True)

    def fungi(d):
        for x, y, r in [(9, 18, 6), (22, 14, 8)]:
            d.rectangle((x - 1, y + 2, x + 1, y + 10), fill="#b0bdad")
            d.pieslice(
                (x - r, y - r + 2, x + r, y + 4),
                180,
                360,
                fill="#799c9a",
                outline="#486d75",
            )
            d.line((x - r + 1, y + 1, x + r - 1, y + 1), fill="#b7d1ba")
            d.point((x, y - 3), fill="#d1dfba")

    s.add("cave_fungi", (1, 1), fungi)

    def roots(d):
        for points in [
            [(4, 3), (12, 5), (18, 13), (25, 22)],
            [(28, 4), (22, 8), (21, 16), (16, 25)],
            [(12, 5), (7, 15), (9, 27)],
            [(21, 16), (28, 18)],
        ]:
            d.line(points, fill="#5e584b", width=3)
            d.line([(x - 1, y) for x, y in points], fill="#9c8760")

    s.add("exposed_roots", (1, 1), roots)

    def rubble(d):
        for x, y, w, h in [(5, 18, 12, 10), (16, 16, 12, 11), (11, 7, 10, 9)]:
            rock(d, (x, y, w, h))

    s.add("loose_rubble", (1, 1), rubble)

    def ore(d):
        rock(d, (3, 7, 26, 21))
        for x, y in [(9, 15), (17, 11), (23, 21)]:
            d.polygon(
                [(x - 2, y), (x, y - 3), (x + 3, y), (x + 1, y + 3)],
                fill="#b4b995",
                outline="#728a82",
            )
            d.point((x, y - 1), fill="#e0d8b0")

    s.add("iron_fleck_rock", (1, 1), ore, (1, 1), True)
    s.add(
        "dry_cave_shrub",
        (1, 1),
        lambda d: tuft(
            d, (16, 29), ["#546653", "#6e7a58", "#93935e", "#b3ad77", "#cebf88"], 21, 7
        ),
    )

    def lantern(d):
        lamp(d, 16, 13, False)
        d.line((16, 7, 17, 4, 21, 4), fill=WOOD[2], width=2)
        d.line((21, 3, 25, 3), fill=WOOD[1], width=3)

    s.add("entry_lantern", (1, 1), lantern)

    def broken_support(d):
        plank(d, (6, 6, 12, 60), vertical=True, seed=5)
        plank(d, (49, 13, 55, 60), vertical=True, seed=6)
        outlined(d, [(4, 5), (36, 5), (41, 8), (35, 11), (4, 11)], WOOD[2], WOOD[0])
        outlined(d, [(43, 12), (59, 10), (59, 17), (48, 18)], WOOD[1], WOOD[0])
        d.line((14, 38, 35, 17), fill=WOOD[0], width=5)
        d.line((14, 37, 35, 16), fill=WOOD[3], width=3)
        d.line((38, 25, 48, 38), fill=WOOD[1], width=4)
        d.rectangle((7, 13, 11, 15), fill="#7d8d89")
        d.rectangle((50, 20, 54, 22), fill="#7d8d89")

    s.add(
        "weathered_mine_support",
        (2, 2),
        broken_support,
        (2, 1),
        True,
        collision_polygons=[
            [[-26, -12], [-20, -12], [-20, 14], [-26, 14]],
            [[17, -12], [23, -12], [23, 14], [17, 14]],
        ],
    )

    def moss(d):
        for x, y, r in [(7, 22, 5), (16, 16, 7), (24, 22, 5)]:
            d.ellipse((x - r, y - r, x + r, y + r), fill="#647a59", outline="#4d654e")
            d.arc(
                (x - r + 1, y - r + 1, x + r - 1, y + r - 1),
                190,
                280,
                fill="#91a36f",
                width=2,
            )

    s.add("cool_moss_patch", (1, 1), moss)
    return s


def build():
    manifest = {"cell_size": CELL, "sets": {}}
    sheets = [beach(), forest(), town(), interior(), cave_set()]
    for sheet in sheets:
        manifest["sets"][sheet.theme] = sheet.save()
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / "props_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")
    previews = [sheet.preview() for sheet in sheets]
    overview = Image.new(
        "RGBA",
        (
            max(image.width for image in previews),
            sum(image.height for image in previews),
        ),
    )
    offset = 0
    for image in previews:
        overview.alpha_composite(image, (0, offset))
        offset += image.height
    overview.save(OUTPUT / "props-preview.png")
    print("Built original native32 props for five terrain collections")


if __name__ == "__main__":
    build()
