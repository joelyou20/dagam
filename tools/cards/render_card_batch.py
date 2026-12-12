"""Render an art-only batch using Battle's shared rarity and full-art frames."""

import argparse
import hashlib
import json
from pathlib import Path

from PIL import Image, ImageDraw

import render_revisions as renderer
from card_opacity import opaque_interior
from frame_composer import artwork_mask


def build(manifest, partial=False, only=None, regular_only=False):
    batch = manifest.parent
    cards = json.loads(manifest.read_text(encoding="utf-8"))["cards"]
    frames = {}
    root = Path(__file__).resolve().parents[2]

    for rarity in {card["rarity"] for card in cards}:
        path = root / "Artwork/Templates" / (rarity.lower() + ".png")
        frame = Image.open(path).convert("RGBA")
        mask, bounds = artwork_mask(frame)
        frames[rarity] = frame, mask, bounds

    full_frame = Image.open(root / "Artwork/Templates/full-art.png").convert("RGBA")
    output = batch / "prints"
    output.mkdir(exist_ok=True)
    selected = set(only or [])
    if regular_only and not selected:
        selected = {card["id"] for card in cards}
    unknown = selected - {c["id"] for c in cards}
    if unknown:
        raise ValueError("Unknown card IDs: " + ", ".join(sorted(unknown)))

    report = batch / "render-report.json"
    records = json.loads(report.read_text()) if selected and report.exists() else []
    records = [
        r
        for r in records
        if r["card"] not in selected or (regular_only and r["variant"] == "full-art")
    ]
    hashes = set()

    for card in cards:
        if selected and card["id"] not in selected:
            continue

        source = batch / "art" / (card["id"] + ".png")

        if partial and not source.exists():
            continue

        digest = hashlib.sha256(source.read_bytes()).hexdigest()
        assert digest not in hashes, "Repeated artwork: " + card["id"]
        hashes.add(digest)
        art = Image.open(source).convert("RGB")

        variants = [("", lambda: renderer.regular(card, art, frames))]
        if not regular_only:
            variants.append(("-FA", lambda: renderer.full(card, art, full_frame)))
        for suffix, render in variants:
            image, info = render()
            image = opaque_interior(image)
            assert image.size == (1024, 1536), image.size
            path = output / (card["id"] + suffix + ".png")
            image.save(path, optimize=True)
            records.append(
                {
                    "card": card["id"],
                    "variant": "full-art" if suffix else "regular",
                    "source_sha256": digest,
                    "output_sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
                    "file": str(path.relative_to(batch)),
                    "layout": info,
                }
            )

    records.sort(key=lambda record: (record["card"], record["variant"]))
    report.write_text(json.dumps(records, indent=2) + "\n")

    for suffix, label in [("", "regular"), ("-FA", "full-art")]:
        available = [
            c for c in cards if (output / (c["id"] + suffix + ".png")).exists()
        ]
        sheet = Image.new("RGB", (1200, ((len(available) + 5) // 6) * 334), "#171d23")
        draw = ImageDraw.Draw(sheet)

        for i, card in enumerate(available):
            path = output / (card["id"] + suffix + ".png")
            thumb = Image.open(path).convert("RGBA")
            thumb.thumbnail((196, 294), Image.Resampling.LANCZOS)
            x, y = (i % 6) * 200 + 2, (i // 6) * 334
            sheet.paste(thumb, (x, y), thumb)
            draw.text((x, y + 297), card["id"], fill="white")
            name = card["name"]
            draw.text((x, y + 312), name[:28], fill="white")

        if available:
            sheet.save(batch / ("contact-" + label + ".jpg"), quality=92)

    print(
        f"Rebuilt {len(hashes) * (1 if regular_only else 2)} prints from {len(hashes)} illustrations; "
        f"report contains {len(records)} prints."
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--partial", action="store_true")
    parser.add_argument("--regular-only", action="store_true")
    parser.add_argument("--only", nargs="+", help="Rebuild only these card IDs")
    args = parser.parse_args()
    build(args.manifest, args.partial, args.only, args.regular_only)
