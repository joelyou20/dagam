# Card-only prototype

The active roster has 79 cards with a one-to-one world object mapping. Rock becomes Rock; Oak Tree becomes Oak Tree. Archived sets remain separate. There are no Forms, terrain requirements, power costs, or carried physical inventories.

## Collection and quick slots

Collection, Quests, and Settings share one fixed responsive frame. The former inventory shortcut opens Collection. Unknown objects show `?`; encountering an object shows its half-opacity sprite; collecting its card permanently unlocks its solid sprite. Counts are the owned card copies. Hover collection or deck sprites to preview the card, including interactive keyword explanations.

The deck controls create, rename, delete and select named decks. Click collection sprites to add copies and deck sprites to remove them. Decks use 20 cards and a two-copy limit. Training loans starter copies and fills incomplete selections from the shared starter definition.

Drag an owned Collection card to one of ten quick slots, or hover it and press 1–9/0. Right-click a collection sprite or press Q to equip it and return to the world. Select a quick slot by its number or by clicking it. Select it again or press Escape to stow it.

Selecting, holding, walking with and stowing cards never changes ownership. The character displays the selected card's physical sprite. There is no intermediate conversion, bag transfer, placement overlay or movement lock. Quick-slot bindings persist with the card collection; an exhausted stack stays bound and becomes usable again when another copy is obtained.

## Contextual world use

Press Interact while facing the appropriate grid cell:

- Mattock tills clear, supported, farmable ground. It remains owned and reusable.
- Carrot, Wheat, Turnip and Melon Seeds plant on empty tilled soil. Planting spends one seed card.
- Rock becomes a physical weight on a pressure plate, spending one card. It cannot be dropped on arbitrary ground.
- Food restores stamina within the daily cap and spends one card only when recovery succeeds.
- Studying a pressure plate leaves it installed; its card does not remove or relocate the original fixture.

Cards without a matching action do nothing in the world. Unsupported terrain, blocked cells and unsuccessful actions never spend cards. Actions use the character's facing direction, not the mouse position, and open no prompts or action-selection menus.

Hold Interact on a world object to shake it, fill its progress circle and create its card impression for 10 stamina. The source stays in the world with its sprite, collision and puzzle role intact. Each object grants one impression; this study state persists across scene changes and saves. The card copy has its own ledger entry and can be spent or placed without changing the source. A short tap does not create a physical inventory item. Exhaustion prevents transformations. Sleep restores stamina and the daily food allowance. Encountering an object does not spend stamina.

Crops mature after two sleeps. Holding Interact on a mature crop grants one produce card while leaving the crop planted. Studying does not harvest it or return seeds. Mara accepts carrot cards and rewards seed cards; chest and rival rewards also grant cards. Existing NPC conversations use the shared dialogue interface.

The pressure plate retains its two-by-two footprint. A Rock placed on it supplies the existing pressure signal. Studying either the weight or the plate grants a card without removing it or interrupting the pressure signal. Chest rewards are once-only.

## Runtime structure

- `WorldLedger` tracks objects as physical, card or spent. Its counts and the collection change in one atomic transaction, with rollback if persistence fails.
- `AlchemyManager` owns the collection, discovery, deck library, quick-slot bindings, farm and progress. Schema 4 stores card ownership without an active inventory save. Obsolete dual-inventory saves are rejected.
- `WorldCardAction` resources define supported cards, valid contexts and effects. `CardActionRegistry` resolves them; `ActionContext` derives the supported cell in front of the player. New actions extend this interface under `Scripts/World/CardActions` and register resources in `Resources/WorldActions`.
- `FarmingSystem` handles arbitrary tilled cells and resource-defined seeds, growth and crop study. Studying a mature crop leaves it planted and does not return seeds. `FarmWorld` renders them. It has no separate seed stock.
- `StaminaSystem` handles transformation spending, food recovery and sleep. `QuestReward.Cards` grants card copies inside the enclosing transaction. Existing item-resource rewards use an explicit `collection_card_id`, so changing display names cannot change their mapping.
- `WorldRegion` supplies scene configuration. `WorldGrid` handles support, reach, footprints and occupancy. `UnfarmableArea` marks ponds and other unsuitable ground.
- Wildlife shares a base with distinct Worm, Butterfly and LilySprite implementations selected by species resources. Studying a Rock does not count as picking it up and does not reveal Worms. Pickup-triggered wildlife remains separate from card impressions. Source rolls persist, including unsuccessful rolls.

## Battles and assets

The four item profiles implement all 79 cards using standard battles and the stronger AI. Battle effects and selected decks retain the same rules. Circular Gear badges show equipped items. Hold highlighted cards to activate their abilities; hold the friendly discard pile for Recycle. Combat previews dismiss immediately on leaving their source and list keyword explanations above active statuses. Exposure is cumulative.

`Artwork/MeadowPixel` retains source artwork. The pixel compiler builds the fixed item atlas and 96 corner-matched terrain tiles across six material pairs, including dirt/stone and dirt/sand. It generates the editor TileSet metadata alongside the atlas. The card renderer creates 1024 × 1536 frames and keyword hit-region metadata. Both use the pinned Pillow toolchain.

CI covers card ownership and persistence, actual Collection dragging, quick-slot assignment, facing-based use, farming, food, quests, pressure plates, movement, every card's battle behaviour, completed AI matches and rendered UI input.
