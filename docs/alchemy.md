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
