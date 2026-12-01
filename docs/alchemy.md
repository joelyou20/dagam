# Item-card prototype

The active roster is 79 cards with a one-to-one physical item mapping. Rock becomes Rock; Oak Tree becomes Oak Tree. There are no Forms, terrain requirements, power costs, or random transformation results. Archived sets remain separate from the active roster.

## Menus and decks

Inventory, Collection, Quests, and Settings share one fixed responsive frame. Inventory shows the highlighted item's larger sprite, useful physical description, and flavour text. Battle card rules appear in Collection, not Inventory.

Collection uses 36 object cells per page. Unknown objects show `?`; a discovered physical item shows a half-opacity sprite; discovering its card permanently unlocks the solid sprite. Counts show currently owned copies. Hover either a collection cell or a sprite in the selected deck to preview its card on the right. The preview stays accessible while the cursor moves onto it. Bold, underlined, highlighted keyword tags have hover explanations. Parenthesized reminder text is omitted from printed card rules.

The deck dropdown selects and loads a named deck. Its action menu creates, renames, or deletes decks. New decks start empty; the final remaining deck cannot be deleted. Click a collection sprite to add a copy and a deck sprite to remove one. Decks have 20 cards and a two-copy limit. Training loans starter copies and fills incomplete or unavailable selections from `Resources/Hex/item_starter_deck.json`, which is shared with the engine. Multiple deck selections save with the collection.

Right-click a collected card or press Q while hovering its slot to return a copy to physical inventory. Discovery stays unlocked. Ownership changes and deck edits use the atomic collection transaction, including rollback if saving fails.

## Farming and interactions

A Mattock is available in the meadow. Pick it up, assign it to the hotbar, and select it. Click a clear nearby ground cell to till it; the cursor stays active for another cell, and Escape puts the tool away. Mattock use does not spend transformation stamina. Occupied cells, slopes without level support, and water cannot be tilled.

Select Carrot, Wheat, Turnip, or Melon Seeds from the hotbar or drag them from Inventory. Click an empty tilled cell to plant. Untilled ground and occupied crops reject planting without spending seeds. Crop resources in `Resources/Farming` define the seed, resulting item, growth duration, seed return, and optional inventory counter. These crops mature after two sleeps. Tap a mature crop to harvest its physical item or hold to transform it into its card. Harvest leaves tilled soil and returns the crop's configured seed. Farm records are keyed by scene and grid cell, with no fixed plot count or coordinates.

Tap the interaction key to pick up ordinary world items. Hold it to shake the item, fill its circular indicator, and transform it for 10 stamina. Sleep restores stamina; carrots restore a little stamina within the daily food cap. Placement uses the same quarter-unit grid as terrain, blocks movement, and turns the character toward the selected cell.

Mara, the rival, bed prompts, and chest feedback use the existing `DialogUI`, as do Captain Rowan and Liora. Mara's physical-carrot delivery uses the existing quest objective and reward infrastructure. There is no separate FarmUI action menu, and farm tiles themselves are not menu interactables.

The pressure plate is a flat, two-by-two physical item. Place an object over any part of it through ordinary grid placement to press it automatically; there is no plate-selection step. It stays visible beneath the weight and can still be picked up or transformed. Removing it removes the pressure signal. The configured chest reward is paid once.

## Runtime structure

- `WorldProgress` stores current day, stamina, seed stock, and one-time progress flags. The current save schema is version 3; obsolete saves are rejected, without adapters or coordinate migration.
- `FarmingSystem` owns arbitrary tilled cells, resource-defined planting, growth, and harvesting. `FarmWorld` renders tilled soil and crop actors.
- `StaminaSystem` owns food recovery, the daily cap, transformation spending, and sleep recovery. `TransformationRules` owns interaction timing.
- `ItemDelivery`, `OnceReward`, and `PressurePlateReward` handle their respective interactions. Counter rewards extend the existing quest reward base.
- `WorldRegion` supplies scene configuration. `WorldGrid` handles support, reach, occupancy, and farmable surfaces. `UnfarmableArea` marks regions such as ponds.
- `WorldConversations` supplies contextual text and choices through the existing dialogue UI and action lifecycle.
- Wildlife uses a shared base plus distinct Worm, Butterfly, and LilySprite scripts, selected through species resources. Sources roll once per day, including failed rolls. Holding an interaction pauses fleeing wildlife.

## Battles and assets

The isolated `alchemy-training.js`, `item-expansion.js`, `town-expansion.js`, and `shore-expansion.js` profiles implement all 79 active cards using standard battles and the stronger AI. The rival encounter uses the selected collection deck and training loans. Circular Gear sprite badges appear on the left of equipped units, including multiple attachments. Status previews accept both counted and uncounted engine effects.

`Artwork/MeadowPixel` retains source art. `build_pixel_meadow.py` compiles the pixel atlas and terrain variations; `build_item_cards.py` renders 1024 × 1536 cards and matching keyword hit-region metadata. Both use the pinned Pillow toolchain. CI covers mappings, persistence, deck management, direct farming, dialogue, pressure plates, stamina, movement, shop interactions, every card's battle behaviour, and rendered UI input.

Active battlefield abilities pulse green. Hold the source card to activate; a short click still selects an attacker. Hold the highlighted friendly discard pile to choose a Recycle card. Garbage Can activations belong to the Can, independently of Recycle. Combat previews dismiss immediately on leaving their source and list printed keyword explanations above current statuses; Collection keeps interactive keyword explanations. Exposure is cumulative and never resets when a unit is deployed.

Town expansion cards include Cats, Insects, utility Gear, stack-based Trinkets, and Turnip/Melon crops. Catfish and Tomcat check other friendly units. Log shields only friendly Insects. Empty Grave affects both players. Trees keep their placement footprint but use narrow trunk colliders. The sprite compiler extracts the retained town source sheet into atlas slots 40–59, preserving earlier indices.

The expanded meadow keeps the original quest/puzzle coordinates and adds walkable space around them. Pixel terrain has 96 corner-matched tiles across Grass/Dirt, Grass/Water, Grass/Stone, Grass/Sand, Dirt/Stone and Dirt/Sand pairs. The compiler generates the editor TileSet metadata alongside the atlas; compatible edges remain pixel-identical. Soft, irregular transition bands replace binary material cuts.

Shore cards add permanent slot Lily Pads, Berry and Inevitable stacks, marked Snail targets, Chicken summons, coin effects and resource-defined Ward grants on Gear. Simple House raises both players’ Gear capacity. Tall Grass grants Ambush dynamically to both players, including units in hand. Bramble snapshots Reflect before Shield is consumed. Sand Dollar uses the shared Recycle activation/lifetime rules, and recycled Trinkets are removed when sacrificed. Snailshell Necklace grants three nonrefreshing Ward charges.
