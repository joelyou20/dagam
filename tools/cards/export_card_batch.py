"""Export framed PNGs as full-resolution Battle runtime textures."""

import argparse
import json
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

from card_opacity import opaque_interior


def export(manifest, only=None):
    root = Path(__file__).resolve().parents[2]
    output = root / "Assets/Battle/cards"
    output.mkdir(parents=True, exist_ok=True)
    cards = json.loads(manifest.read_text())["cards"]
    if only:
        cards = [card for card in cards if card["id"] in only]
    ids = [card["id"] + suffix for card in cards for suffix in ["", "-FA"]]

    def write(card_id):
        source = manifest.parent / "prints" / (card_id + ".png")
        with Image.open(source) as image:
            image = opaque_interior(image)
            assert image.size == (1024, 1536), source
            image.save(output / (card_id + ".cardtex"), "WEBP", quality=94, method=4)

    with ThreadPoolExecutor(max_workers=4) as workers:
        list(workers.map(write, ids))
    print(f"Exported {len(ids)} runtime card textures.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--only", nargs="+")
    args = parser.parse_args()
    export(args.manifest, args.only)
