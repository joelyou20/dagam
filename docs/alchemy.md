# Alchemy collection prototype

The active game now uses the 33 Foundations Alchemy designs (FD-027–FD-059). Earlier First Light, Shattered Arcana, War on Elderberry and Plane cards are indexed in `Resources/Hex/Archive/catalog.json`. Their data, source artwork, runtime and saves are preserved; they are not offered by the active menu, shop or rival encounters. The new card effects are authoring definitions for later battle integration; this change implements world collection rather than new battle rules.

## Playing

Start the meadow scene. Face a collectible and press E (or Enter). The existing player interaction chooses the nearby object. It becomes one eligible card and disappears with a short animation. A non-modal card reveal confirms the result. Open Collection in the menu, or use the old H shortcut, to browse discoveries.

The meadow contains 26 individually identified objects across 13 forms: Rock, Wildflowers, Lily, Birch Tree, Oak Tree, Wheat, Carrot, Soil, River Fish, Sturgeon, Squirrel, Mattock and Key. Mattock also has the generic Tool form. The atlas includes an extra trowel illustration reserved for future tool cards; it is not spawned, avoiding a Tool-only pool that would guarantee the sole Legendary card.

## Card pools

`Resources/Alchemy/catalog.json` is the active catalog. `forms` on a card is an OR list. An object's `types` includes generic and specific names: Oak Tree is Tree + Oak Tree, Sturgeon is Fish + Sturgeon, Lily is Flower + Lily, Carrot is Crop + Carrot, and Mattock is Tool + Mattock. The source shorthand Oak is normalized to Oak Tree. Sodden Behemoth uses Soil, as confirmed by the user.

Each eligible card has a relative draw weight: Common 100, Uncommon 45, Rare 18, Epic 7, Legendary 2. Weights are normalized over that object's eligible pool. A pool with only one eligible card necessarily awards that card; Wheat currently has one Common result. No guaranteed rarity rolls, fallbacks to unrelated forms or extra cards are introduced.

Only transformed form types get Collection tabs. Each tab shows the number of known and possible cards, the item's form types, and slots for every eligible card. Unknown names, images, rarity, rules and stats stay hidden as ???. A known crossover card is recognized in every discovered matching form. Counts are global card quantities; source-form discovery history is also saved.

## Persistence and archive compatibility

`AlchemyManager` owns quantities, source discoveries and consumed world IDs. A conversion updates all three in a single temp-file-and-rename transaction before the sprite disappears. Failed writes roll back the award and keep the world object. Duplicate conversions of the same ID are rejected. `Resources/Alchemy/meadow.json` supplies stable IDs and placements.

The same snapshot is included in GameStateManager's shared save. Loading a snapshot reconciles the scene's collectible objects in both directions, including loading an older state where an object was not yet collected. Old saves without Alchemy start with an empty collection. Legacy Hex deck and match payloads round-trip as archival data without initializing the battle engine; the separate legacy saves are untouched. Shop ownership is retained for archival save compatibility but old cards cannot be bought from the active shop.

`legacy_catalog_enabled` defaults to false and has no player-facing toggle. Retained battle/shop regression scenes explicitly enable the archived module to keep its compatibility coverage. New Alchemy tests exercise the actual default mode.

## Art authoring

All 33 regular-card crops have individual vertical framing positions, prioritizing faces and focal props; full-art PNGs are unchanged. Runtime textures are exported at 1024 × 1536 with opaque interiors. Physical forms remain metadata and never appear on card faces.

```sh
python tools/cards/render_card_batch.py Artwork/Foundations/Alchemy/cards.json --regular-only
python tools/cards/export_card_batch.py Artwork/Foundations/Alchemy/cards.json
python tools/check_code_style.py
Godot_v4.6.3-stable_linux.x86_64 --headless --path . res://Tests/Alchemy/Collection.tscn
```

`Assets/Sprites/Alchemy/forms.png` is a transparent four-by-four atlas. Each form stores its zero-based cell; AtlasTexture slices it without editing the generated sprites. The original grid order is Rock, Wildflowers, Lily, Birch, Oak, Wheat, Carrot, Soil, River Fish, Sturgeon, Squirrel, Mattock, Trowel, Key, empty, empty. Cell sizes are derived from the atlas dimensions.

Standalone `SceneTree` battle UI tests enable archive mode inside their deferred `run`/`_run` entry point, after autoloads exist. Scene-based legacy tests enable it in `_ready`. The Alchemy test keeps the production default disabled. CI bounds UI subprocesses to 90 seconds; the full rules/coverage simulation has a 600-second budget.
