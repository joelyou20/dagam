"""Build readable item cards from the catalog, existing sprites and simple gradients."""

from pathlib import Path
import colorsys
import json
import textwrap
import re
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONT = ROOT / "Assets/Fonts/DejaVuSans.ttf"
BOLD = ROOT / "Assets/Fonts/DejaVuSans-Bold.ttf"


def build():
    data = json.loads((ROOT / "Resources/Cards/Generated/catalog.json").read_text())
    items = {item["id"]: item for item in data["items"]}
    atlas = Image.open(ROOT / "Assets/Sprites/MeadowPixel/items.png").convert("RGBA")
    keywords = json.loads((ROOT / "Resources/Battle/item_keywords.json").read_text())
    hit_regions = {}
    for index, card in enumerate(data["cards"]):
        image = Image.new("RGB", (1024, 1536), "#20352c")
        draw = ImageDraw.Draw(image)
        border = {
            "Common": "#9b8764",
            "Uncommon": "#bbcbd2",
            "Rare": "#e4bd58",
            "Epic": "#bd80df",
        }[card["rarity"]]
        draw.rounded_rectangle(
            (20, 20, 1004, 1516), radius=42, fill="#20352c", outline=border, width=14
        )
        hue = ((index * 0.61803398875) + 0.1) % 1
        tint = tuple(round(c * 255) for c in colorsys.hsv_to_rgb(hue, 0.34, 0.65))
        for y in range(180, 946):
            blend = (y - 180) / 766
            color = tuple(round(c * (1 - blend) + 235 * blend) for c in tint)
            draw.line((60, y, 964, y), fill=color)
        draw.text(
            (512, 98),
            card["name"],
            font=ImageFont.truetype(str(BOLD), 64),
            anchor="mm",
            fill="#fff1cf",
        )
        cell = items[card["item_id"]]["sprite"]
        sprite = atlas.crop(
            (cell % 4 * 64, cell // 4 * 64, cell % 4 * 64 + 64, cell // 4 * 64 + 64)
        )
        sprite = sprite.crop(sprite.getbbox())
        ratio = min(650 / sprite.width, 650 / sprite.height)
        sprite = sprite.resize(
            (round(sprite.width * ratio), round(sprite.height * ratio)),
            Image.Resampling.NEAREST,
        )
        image.paste(sprite, (512 - sprite.width // 2, 565 - sprite.height // 2), sprite)
        type_text = card["card_type"] + (
            " · " + ", ".join(card["unit_types"]) if card["unit_types"] else ""
        )
        draw.text(
            (512, 982),
            type_text,
            font=ImageFont.truetype(str(FONT), 34),
            anchor="mm",
            fill="#fff1cf",
        )
        draw.rounded_rectangle((60, 1020, 964, 1330), radius=22, fill="#f3e6c8")
        lines = []
        rules = re.sub(r"\s*\([^)]*\)", "", card["rules"]).strip()
        for paragraph in rules.splitlines():
            lines.extend(textwrap.wrap(paragraph, 39) or [""])
        font = ImageFont.truetype(str(FONT), 39)
        bold = ImageFont.truetype(str(BOLD), 39)
        regions = []
        pattern = r"\b((?:" + "|".join(map(re.escape, keywords)) + r")(?:\s+\d+)?)\b"
        for row, line in enumerate(lines):
            x, y = 90, 1048 + row * 48
            for part in re.split(pattern, line):
                keyword = part.split(" ", 1)[0]
                tagged = keyword in keywords
                face = bold if tagged else font
                width = draw.textlength(part, font=face)
                if tagged:
                    draw.rounded_rectangle(
                        (x - 3, y + 4, x + width + 3, y + 43), radius=5, fill="#dfc582"
                    )
                    draw.line((x, y + 42, x + width, y + 42), fill="#685024", width=2)
                    regions.append(
                        {"keyword": keyword, "rect": [x - 3, y, width + 6, 48]}
                    )
                draw.text((x, y), part, font=face, fill="#25382d")
                x += width
        hit_regions[card["id"]] = regions
        if card["card_type"] == "Unit":
            for x, label, value in [
                (120, "ATK", card["attack"]),
                (904, "HP", card["hp"]),
            ]:
                draw.ellipse(
                    (x - 67, 1347, x + 67, 1481),
                    fill="#15271e",
                    outline=border,
                    width=7,
                )
                draw.text(
                    (x, 1377),
                    label,
                    font=ImageFont.truetype(str(FONT), 22),
                    anchor="mm",
                    fill="#d7c6a3",
                )
                draw.text(
                    (x, 1425),
                    str(value),
                    font=ImageFont.truetype(str(BOLD), 54),
                    anchor="mm",
                    fill="white",
                )
        draw.text(
            (512, 1462),
            "MEADOW · " + card["id"] + " · " + card["rarity"],
            font=ImageFont.truetype(str(FONT), 22),
            anchor="mm",
            fill="#d7c6a3",
        )
        path = ROOT / "Assets/Battle/cards" / (card["id"] + ".cardtex")
        image.save(path, format="WEBP", lossless=True, method=6)
    (ROOT / "Resources/Battle/item_keyword_regions.json").write_text(
        json.dumps(hit_regions, indent=2) + "\n"
    )
    print("Built", len(data["cards"]), "item cards")


if __name__ == "__main__":
    build()
