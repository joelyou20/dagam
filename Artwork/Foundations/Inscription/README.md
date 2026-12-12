# Foundations: Inscription art batch

33 new card designs, FD-027 through FD-059, with individual original illustrations and regular/full-art prints at 1024 × 1536 pixels.

This is an **art-only authoring batch**. These cards are not registered as playable cards and no Inscription or new battle effects are implemented. Physical forms are retained only in authoring metadata for later world interactions; they are never printed on either card variant. No power costs or terrain requirements are printed.

## Files

- `source-list.txt`: the supplied card descriptions.
- `cards.json`: titles, rarity, rules, stats, creature tribes, physical-form metadata and individual art directions.
- `style-prompt.txt`: the shared Foundations art direction; append each card’s name and `art_direction` to reproduce its generation prompt.
- `art/`: original unframed illustrations, one per card.
- `prints/`: lossless PNG regular cards and `-FA` full-art variants.
- `contact-regular.jpg` and `contact-full-art.jpg`: visual indexes.
- `render-report.json`: source/output hashes and text layout information.

## Rebuild

From the repository root, with Pillow installed:

```sh
python tools/cards/render_card_batch.py Artwork/Foundations/Inscription/cards.json
```

Common, Uncommon, Rare, Epic and Legendary use the established templates in `Artwork/Templates/`. The Epic frame is preserved from the earlier Shattered Arcana authoring assets; Legendary matches the previously stored revision template. Full-art cards use the established full-art frame. Creature ATK/HP and tribes match the supplied list. The obvious `Battefield` category typo is printed as `Battlefield`; names and rules otherwise retain the supplied wording. `N/A` and absent rules produce empty rules wells.

The renderer reads only battle details for print content. It keeps card interiors opaque and preserves decorative corner transparency.

For a targeted crop or text revision, add `--only FD-036` (multiple IDs are accepted). Other prints and their render records are preserved. Individual `framing` positions tune the regular artwork crop without altering the full-art painting.
