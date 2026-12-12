# Card-only prototype

The active roster uses `CardResource` assets under `Resources/Cards` (see [card authoring](content-authoring.md)). It has 79 cards with a one-to-one world object mapping. Rock becomes Rock; Oak Tree becomes Oak Tree. Archived sets remain separate. There are no Forms, terrain requirements, power costs, or carried physical inventories.

## Collection and quick slots

Collection, Quests, and Settings share one fixed responsive frame. The former inventory shortcut opens Collection. Unknown objects show `?`; encountering an object shows its half-opacity sprite; collecting its card permanently unlocks its solid sprite. Counts are the owned card copies. Hover collection or deck sprites to preview the card, including interactive keyword explanations.

The deck controls create, rename, delete and select named decks. Click collection sprites to add copies and deck sprites to remove them. Decks use 20 cards and a two-copy limit. Build decks from owned copies. In the Meadow test, the Rival lends a deck for that encounter if your selected deck cannot field 20 owned cards.

Once the hotbar is unlocked, drag an owned Collection card to one of ten quick slots, or hover it and press 1–9/0. Right-click a Collection sprite to equip it and return to the world. Select a quick slot by its number or by clicking it. Select it again to stow it. Escape stows it and opens Settings during exploration.

Selecting, holding, walking with and stowing cards never changes ownership. The character displays the selected card's physical sprite. There is no intermediate conversion, bag transfer, placement overlay or movement lock. Quick-slot bindings persist with the card collection; an exhausted stack stays bound and becomes usable again when another copy is obtained.

## Contextual world use

Press E while facing the appropriate grid cell:

- Mattock remains a battle Gear card; it has no farming action.
- Seed cards retain their battle effects; they have no planting action.
- Rock becomes a physical weight on a pressure plate, spending one card. It cannot be dropped on arbitrary ground.
- Food restores stamina within the daily cap and spends one card only when recovery succeeds.
- Inscribing a pressure plate leaves it installed; its card does not remove or relocate the original fixture.

Cards without a matching action do nothing in the world. Unsupported terrain, blocked cells and unsuccessful actions never spend cards. Actions use the character's facing direction, not the mouse position, and open no prompts or action-selection menus.

Face a world object and hold Q to inscribe it. Successful Inscription spends one Blank Card and 10 stamina and creates an independent card copy. The source stays in the world with its sprite, collision and puzzle role intact. Each source can be inscribed once. Inscription state and blank counts persist across scene changes and saves. Evocation spends an owned card copy to manifest its item through a supported card action. Short taps and rejected inscriptions spend no blanks or stamina. Sleep restores stamina and the daily food allowance.

The Collection header shows your Blank Cards. The Mayor’s Forest Path lesson supplies five and starts First Inscriptions. The journal counts three distinct item types, so two separate rocks spend two blanks but count as one kind. The grant occurs once per playthrough.

Farming is removed. Mara accepts collected carrot cards and rewards cards. Encounter Resources configure
rival rewards. Sleep advances the day and resets stamina. Existing
NPC conversations use the shared dialogue interface.

The pressure plate retains its two-by-two grid size. A Rock placed on it supplies the existing pressure signal. Inscribing either the weight or the plate grants a card without removing it or interrupting the pressure signal. A generic AreaTrigger and FlagOutput control the flag-driven door; the old chest reward system is removed.

## Runtime structure

- `WorldObjectState` tracks scene objects and inscription state. `CardCollectionState` tracks owned card copies and counts. `CardManager` saves changes to both together and rolls back if persistence fails. The existing save format still stores both under `objects`.
- `CardManager` coordinates card ownership, discovery, saved decks, quick-slot bindings and progress. Schema 8 stores card ownership and sprite spawn history. Obsolete dual-inventory saves are rejected.
- Assign reusable `CardAction` resources under **World → Card Actions** on each card. The first action that can run in the current context wins. `CardActionManager` supplies the faced target and command callbacks. Shared actions live in `Resources/CardActions`.
- `PlayerStamina` handles inscription spending, food recovery and sleep. `QuestReward.Cards` grants card copies inside the enclosing transaction. Rewards reference a CardResource directly, so changing display names cannot change their rules identity.
- `ZoneGrid` handles support, reach, occupied_cell_sizes and occupancy. Water tiles and saved collision shapes block walking.
- World sprite resources select a shared actor, movement policy and standard SpriteFrames through Resources. Worm stays still through configuration; Butterfly and Lily Sprite share an avoidance policy. Inscribing a Rock does not count as picking it up and does not reveal Worms. Pickup-triggered world sprites remains separate from card impressions. Source rolls persist, including unsuccessful rolls.

## Battles and assets

Resource-owned effect arrays implement all 79 cards using standard battles and the stronger AI. Battle effects and selected decks retain the same rules. Circular Gear badges show equipped items. Hold highlighted cards to activate their abilities; hold the friendly discard pile for Recycle. Combat previews dismiss immediately on leaving their source and list keyword explanations above active statuses. Exposure is cumulative.

`Artwork/MeadowPixel` retains source artwork. The pixel compiler builds the fixed item atlas and 96 corner-matched terrain tiles across six material pairs, including dirt/stone and dirt/sand. It generates the editor TileSet metadata alongside the atlas. The card renderer creates 1024 × 1536 frames and keyword hit-region metadata. Both use the pinned Pillow toolchain.

CI covers card ownership and persistence, actual Collection dragging, quick-slot assignment, facing-based use, food, quests, pressure plates, movement, every card's battle behaviour, completed AI matches and rendered UI input.
