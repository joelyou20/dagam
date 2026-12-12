# Card Resources

Edit cards directly in Godot under `Resources/Cards`. Each active card is one
`CardResource` `.tres` asset, following the project's original name, description
and icon Resource pattern. There is no separate item definition to synchronize.

The Inspector groups contain:

- Basic identity: stable card ID, name, description and icon.
- Battle: type, rarity, rules text, stats, unit types and configured effect Resources.
- Print: card number and set metadata.
- World: source key, sprite Resource, height, size in cells, collision, interaction
  settings and optional stamina recovery.

`Resources/Cards/library.tres` lists the active cards. World scenes reference those
same assets through **Card Resource**. Use Make Unique for an intentional scene-local
appearance override. Treat shared assets as immutable during play; HP, quantities,
positions and study state belong to runtime objects and saves.

`CardCatalog` indexes and validates the library. `CardData` converts Resources to
battle/tool view data; it does not own another set of definitions. The sprite Resource
holds atlas geometry; each animated actor receives its own AtlasTexture region.
`CardAssets` caches full card imagery independently of UI widgets.

After editing card content, export JSON for the Python artwork tools:

```sh
python tools/ci/run_godot.py -- --script res://tools/content/export_catalog.gd
python tools/cards/build_item_cards.py
```

`Resources/Cards/Generated/catalog.json` is generated output. Do not edit it as a second
source of content. CI checks export drift and card image drift independently.
Do not run the removed JSON-to-Resource importer.

To add a card, create a CardResource asset, set its sprite and rules fields, and add
it to the library. A new mechanic needs an effect handler; cards reuse existing
mechanics through their effect arrays. Place a reusable world-source scene and assign the
card Resource. See [editing zones](world/editing-zones.md).

Run `Tests/Content/catalog_test.gd` and `Tests/World/CardActions.tscn` through the
Godot test wrapper to verify authored content and isolated action contracts.
Farming, crop Resources, tilling and planting are removed. Seeds and tools remain
cards with their existing battle behavior; they have no farming action in the world.

## Battle effects

Configure each card’s `effects` Resource array using the mechanic enum and relevant
parameters. `subtype` is no longer an authored field; unit types supply its display
text. See [effect architecture](card-effects.md) for handlers and composition.
