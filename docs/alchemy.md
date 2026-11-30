# Alchemy farm prototype

The active game now uses the 33 Foundations Alchemy designs (FD-027–FD-059). Earlier First Light, Shattered Arcana, War on Elderberry and Plane cards are indexed in `Resources/Hex/Archive/catalog.json`. Their data, source artwork, runtime and saves are preserved; they are not offered by the active menu, shop or rival encounters. A focused 12-card subset now powers rival practice battles. The remaining new cards stay collectible previews until their effects are implemented.

## Playing

Start the meadow scene. Face a collectible and hold E (or Enter). The existing player interaction chooses the nearby object. It becomes one eligible card and disappears with a short animation. A non-modal card reveal confirms the result. Open Collection in the menu, or use the old H shortcut, to browse discoveries.

The meadow contains 26 individually identified objects across 13 forms: Rock, Wildflowers, Lily, Birch Tree, Oak Tree, Wheat, Carrot, Soil, River Fish, Sturgeon, Squirrel, Mattock and Key. Mattock also has the generic Tool form. The atlas includes an extra trowel illustration reserved for future tool cards; it is not spawned, avoiding a Tool-only pool that would guarantee the sole Legendary card.

## Card pools

`Resources/Alchemy/catalog.json` is the active catalog. `forms` on a card is an OR list. An object's `types` includes generic and specific names: Oak Tree is Tree + Oak Tree, Sturgeon is Fish + Sturgeon, Lily is Flower + Lily, Carrot is Crop + Carrot, and Mattock is Tool + Mattock. The source shorthand Oak is normalized to Oak Tree. Sodden Behemoth uses Soil, as confirmed by the user.

Each eligible card has a relative draw weight: Common 100, Uncommon 45, Rare 18, Epic 7, Legendary 2. Weights are normalized over that object's eligible pool. A pool with only one eligible card necessarily awards that card; Wheat currently has one Common result. No guaranteed rarity rolls, fallbacks to unrelated forms or extra cards are introduced.

Only transformed form types get Collection tabs. Each tab shows the number of known and possible cards, the item's form types, and slots for every eligible card. Unknown names, images, rarity, rules and stats stay hidden as ???. A known crossover card is recognized in every discovered matching form. Counts are global card quantities; source-form discovery history is also saved.

## The farm loop

Start `Scenes/TerrainTest.tscn` for the meadow. Four plots sit southwest of the central path, with a rock blocking the first. Face the rock and tap E to pick it up, or hold E to transform it. Face a plot and press E to prepare it, then plant a carrot seed. You begin with six seeds. Rest at the blue bed south of the path to advance a day. Carrots mature after two nights; harvest as a physical carrot or a card. Each harvest returns one seed, so farming remains repeatable without rewards.

Speak to the market shopkeeper, Mara, to accept **Carrots for the Kitchen**. The existing quest resource and journal track it. Deliver three physical carrots from the farm satchel for three seeds, once. Cards do not count toward delivery. A carrot card can be materialized and picked up physically to count. Inventory shows seeds and physical items; Collection handles card copies.

Collection's Materialize action lets you choose a specific owned object's original form. Click nearby clear meadow ground to place a ghost preview; Escape cancels without consuming anything. Card quantities decrease while their objects are physical, but discoveries stay known. Recollecting that object returns exactly the same card without another rarity roll. Every original instance has one binding across card, physical, bag and consumed states.

The gardener's chamber is west of the path. Place a rock on the pressure plate to open its physical gate. The chest grants two seeds once. Completion keeps the gate open, and standing inside also keeps it open so collecting the rock cannot trap the player.

Sleeping refreshes naturally occurring rocks, flowers, fish and squirrels using a stable day-specific identity. Trees, soil, tools, keys and planted crops do not magically regrow. Player-placed objects retain their identities across nights. Sleep is explicit; there is no real-time clock or energy meter yet.

## Rival practice

Face the rival on the northeast platform and press E. Practice builds a 20-card deck from supported collection copies (maximum two each), then lends missing starter cards. Loans never enter the collection or reveal discoveries. The opponent uses the existing stronger AI. Only standard battles are enabled, with no Power or terrain restrictions.

Supported cards: Encase in Stone, Living Boulder, Attendent of the Vernal Fae, Voracious Sapling, Bountiful Harvest, Unearth, Steadfast Atlantean, Tox, Scampering Guide, Nibbling Stripetail, Preserve for Winter, Oak Ancient's Inhabitants, and Disgruntled Farmhand. Their authored effects are implemented, including friendly Plant growth, Supply healing, Ward/Shield, scry, retrieval and damage reduction. Other collected cards remain previews and are not silently treated as vanilla creatures.

First victory grants two seeds once. Defeat, fleeing and repeated victories do not grant seeds. Practice is temporary: leaving returns to the same world; loading a shared save aborts practice safely. It never overwrites archived match or deck files. There are no Legends, tournaments, points or pack rewards in this loop.

## Persistence and archive compatibility

`AlchemyManager` owns transactions, `WorldLedger` owns object identity and `HomesteadState` owns day/crop/request/reward progress. One temp-file-and-rename save covers all of them before an award or placement commits. Failed writes restore the entire snapshot. Positions and crop data are validated before loading; JSON integer/float conversion cannot create a fresh daily resource ID or invalidate a matching collection.

The same snapshot is included in GameStateManager's shared save, alongside the existing quest system. Loading reconciles the world's physical sprites, crops and gate. Version-one collection saves without object bindings get deterministic eligible origins for each owned copy, preferring recorded source discoveries; their existing consumed IDs remain consumed. Such saves did not store original per-copy provenance, so it cannot be reconstructed exactly. Old saves without Alchemy start with an empty collection and a fresh farm.

Legacy Hex deck and match payloads round-trip as archival data without initializing the archived battle profile. Shop ownership is retained for compatibility. `legacy_catalog_enabled` defaults to false with no player-facing toggle; retained battle/shop regression scenes explicitly opt in. Rival practice installs its separate `alchemy-training.js` profile in its own runtime, keeping the archived engine bundle unchanged.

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

## Verification

```sh
godot --headless --path . res://Tests/Alchemy/FarmLoop.tscn
godot --headless --path . --script res://Tests/Alchemy/battle_profile.gd
```

The farm test covers placement cancellation/commit, permanent card identity, farming, day advancement, delivery, once-only rewards, malformed/JSON/shared saves, write rollback, and repeat practice encounters. The battle test covers all 12 supported cards and two full AI matches. CI also renders the farm loop and keeps its screenshots as test artifacts. Existing archived battle, movement, quest, shop and save tests remain enabled.

## Stamina and physical interactions

Tap E (or Enter) to pick up an item in physical form for free. Hold for 0.8 seconds to transform it: the item shakes and a ring fills around its interaction icon. Releasing after a partial hold cancels without spending stamina or picking up the item. Moving out of range or opening another interaction also cancels.

Stamina starts at 100. Each successful transformation costs 10, including harvesting a crop as a card. Exhaustion blocks transformations but allows physical pickups, planting, placement, movement and battles. Sleeping restores 100 stamina and resets the daily food allowance. Carrots can be eaten from the inventory for 10 stamina, with at most 30 actual stamina recovered from food each day. Full stamina and exhausted daily allowance never consume food. Future edible forms use the same `stamina_restore` metadata and shared cap.

The bottom-right meter shows stamina and remaining food recovery. Stamina, consumed food and daily allowance are saved atomically with object identity and farm progress. Older saves receive full stamina and an unused food allowance. Tuning constants live in `HomesteadState.gd`.
