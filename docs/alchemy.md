# Item-card prototype

The active roster is 36 cards with a direct one-to-one item mapping. Rock always becomes Rock; Oak Tree always becomes Oak Tree. There are no Forms, terrain requirements, power costs, or rarity rolls when transforming. Rarity now describes the card, not an alternate transformation result.

## Collection and archive

The regular menu is replaced by compact Inventory, Collection, Quests, and Settings sheets. Four matching icon buttons sit above each sheet. Inventory uses an icon-only Sort button. Quests reads the existing quest resources and objectives. Settings currently contains only Save, Load, and Quit and uses the shared game-save system. Archived menu scenes remain isolated from the active game.

Collection always displays pagination controls with 36 objects per page, including when only one page exists. Page changes clear the old preview; smaller windows retain the same pages and scroll within the grid.

Collection has one sprite cell for each object. Unknown objects show `?`. Obtaining the physical item reveals a sprite at 50% opacity; collecting its card unlocks the solid sprite permanently. The small count shows currently owned card copies, including zero after returning the last copy. Hovering a revealed object previews its matching card on the right. Unknown objects do not reveal card information.

Right-click a collected card or press Q while hovering/focusing its slot to return one copy to Inventory. No world-placement mode or stamina payment is involved. Carrot Seeds return to the existing farming seed stock. Discovery tracking survives use, sleeping, reloads, and conversion; older saves derive discoveries from their existing item records. Conversion uses the same atomic collection save and rolls back completely if writing fails.

The previous card ownership and catalogs remain archived in save data and `Resources/Alchemy/Archive`; the active compact interface does not load the old menu shell. Earlier sets remain in `Resources/Hex/Archive`.

Version-one saves migrate old card ownership into the archive while retaining compatible physical inventory, placed objects, farming, stamina and quest progress. Wildflower becomes Flower and River Fish becomes Carp. Removed objects remain in archived save data. Existing legacy Hex saves stay separate from the active practice table.

## World interactions

Tap the interaction key to pick up an item; hold it to transform it for 10 stamina. Interaction letters are hidden; the circular charge indicator appears only during a hold. Beds can be picked up or transformed like other items; right-click a nearby bed to sleep. Sleeping restores stamina. Carrots retain their food recovery and daily recovery limit.

Inventory items can be dragged onto the world or selected from the hotbar. Placement uses quarter-unit grid cells, freezes movement, and turns the character toward the placement point. Trees occupy three-by-three cells and beds one-by-two. Seed packs can be placed as physical items, transformed into their corresponding Trinkets, or planted on prepared farm plots.

Butterflies have a 35% daily chance near each Flower or Lily. Lily Sprites have a 2% daily chance near Lilies. Picking up a Rock has a 40% daily chance to reveal a Worm. Each source is rolled once per day, including failed rolls, and outcomes persist across reloads. Wildlife requires a nearby supported unoccupied cell. Lily Sprites roam around their source and slowly flee approaching players; holding interaction pauses them so they can be captured.

## Battle rules

All 36 item-card abilities are implemented in the isolated `alchemy-training.js` and `item-expansion.js` profiles. It uses the existing standard 20-card battle engine and stronger AI. Archived cards cannot enter this table. The rival temporarily loans a starter deck when the collection is too small.

Aerial can attack the back rank and can only be attacked by Aerial or Ranged units. Sleep 2 prevents attacking for two owner turns and ends early on HP damage. Pressure Plate affects an empty slot on either side, persists, and deals 10 damage whenever a unit enters that slot. Carp gains Shield only when another friendly Fish unit is played. Lily Sprite counts only other friendly Flower units; shield granted by its aura is not refilled merely by recalculating stats. Worm must be sacrificed to recover a Fish from its controller's discard pile.

The additional town items use the same sprite-to-card mapping and are placed in the test meadow. Log grants Shield to newly played Insects on either side. Trash affects both players: during either player's draw phase it mills the top card before drawing; ordinary extra draws do not mill. Ale grants +2 Attack and -1 HP only until end of turn; a unit killed by the HP reduction remains destroyed.

Large requires a fully empty friendly lane and reserves its other slot against entry or movement. Orb Weaver limits opposing units in its lane to attacking that lane. Destroy 1 removes a target without adding a Loss and still triggers death abilities. Expendable units add no Loss when destroyed or sacrificed. Recycle can be activated from discard during the normal main phases: spells are removed after resolving and recycled units are removed when they leave play. Garbage Can pays its sacrifice before offering recovery, and its once-per-turn allowance spans pre- and post-combat. Backpack adds two Gear slots, preserves all equipped bonuses, and sends every Gear card to discard when its unit leaves play. Gear bonuses and temporary Attack penalties are combined before clamping at zero.

## Assets and verification

`Artwork/MeadowPixel` retains source sheets. `tools/terrain/build_pixel_meadow.py` compiles the pixel atlas and edge-matched grass, dirt, and cliff variations. `tools/cards/build_item_cards.py` renders the 36 regular cards from those sprites, catalog text, and colored gradients at 1024 × 1536. Both use the pinned Pillow version in `requirements-dev.txt` and are regenerated in CI.

Collection tests cover direct mappings, archive migration, input, persistence, and rollback. Compact-grid checks also exercise both switch buttons, hidden/half-opacity/unlocked states, right-click and Q conversion, seeds, small layouts, and card previews. Battle regressions exercise every new card plus complete AI matches. World tests cover placement facing, hidden interaction icons, wildlife, and landing without lateral correction. Existing farm, inventory, quest, shop, movement, and archived battle checks remain enabled.

## Compact menus and deck editing

All four tabs use `CompactLayout` for a fixed shell and navigation position, including small viewports. Inventory has a larger sprite, useful item description, and catalog-authored flavour text beneath the grid. Collection has one deck strip: click a collection sprite to add a copy; click its deck sprite to remove one. The deck holds 20 cards with at most two copies. Its selection saves with the collection. Training loans the starter copies and fills incomplete decks from the same `item_starter_deck.json` manifest used by the battle engine. Returning an item card to physical form never deletes the saved deck selection; unavailable copies are replaced by training loans for that battle.

`build_item_cards.py` removes parenthesized reminder text and draws highlighted, bold, underlined keywords. It exports the exact text hit regions to `item_keyword_regions.json`; `KeywordCardPreview` uses those regions and `item_keywords.json` for interactive explanations. Both Collection and battle previews allow the mouse to cross from the source slot onto the card. Gear badges are attached to the unit's floating 3D visual and support multiple Gear cards.

## System boundaries

- `Farming/FarmingSystem` operates on supplied plot positions and a `CropDefinition` resource. It owns preparation, planting, maturity, and harvesting; the crop resource supplies its item, growth duration, and returned seeds.
- `Player/StaminaSystem` owns food recovery, the daily food cap, transformation spending, and sleep recovery. `TransformationRules` owns interaction timing.
- `Quests/ItemDelivery` consumes physical ledger items. `OnceReward` handles repeat protection, and `QuestReward.Counter` extends the existing quest reward base while allowing the enclosing transaction to supply its progress dictionary.
- `Puzzles/PressurePlateReward` validates configured plate and weight items at a configured position. Its messages and reward are resources, not Meadow-specific strings in a general system.
- `World/WorldRegion` supplies placement bounds and scene configuration. `WorldGrid` queries the active scene's region and obstacle actors, without knowing about Meadow coordinates or crop state. The Meadow setup registers its region and marks planted plots as obstacles.
- `Wildlife/Wildlife` supplies common roaming, fleeing, interaction pauses, and position persistence. `Worm`, `Butterfly`, and `LilySprite` specialize behaviour. Wildlife definition resources supply the actor script, spawn sources, event, chance, and source-cell allowance. Adding a species does not require editing a central species-name switch.

`HomesteadState` remains a compatibility adapter for the existing flat save schema and older call sites. Domain behaviour delegates to the systems above. Meadow-specific placements, request text, and rewards live in scene configuration resources. This preserves existing saves without introducing a second ownership or quest system. The current prototype still has one farm seed stock; the extracted farming service is a foundation for expanding crops, not a complete multi-farm simulation.
