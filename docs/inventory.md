# Compact inventory

Press **I** to open or close the inventory directly over the world. **Escape**, the × button, or clicking outside also closes it. The full-screen menu navigation is hidden while viewing inventory; other pages retain their shortcuts and links.

The bag starts with 36 positions in a 12-column desktop grid. Seeds, physical Alchemy objects and ordinary item resources share the grid. Hover for a description. Selecting an item reveals **Use** for consumables or **Place** for physical objects in the header. Selection and rearrangement never consume anything. Seeds are planted through the existing prepared-plot interaction. Cards stay in Collection.

Drag into an empty position to move a stack, or onto another stack to swap positions. **Organize** sorts by name. Extra stacks add scrollable rows instead of disappearing at a fixed capacity. Smaller viewports reflow to fewer columns. Arrow keys move focus between cells, Enter selects, and Tab reaches the action buttons.

## Ownership and saving

`SatchelModel.gd` combines the existing ownership sources without duplicating them. Physical-object identities and seed counts still belong to Alchemy; ordinary items belong to InventoryManager. Grid arrangements persist separately in `user://dagam-inventory-layout-v1.json` and are included in shared game saves. There is no destructive trash action.

Inventory saves now use version 2, preserving resource slot indices and visual grid order. Legacy unversioned saves remain readable. Oversized legacy stacks are split only after restoring all original slots, so overflow cannot overwrite another item. Removing more than owned fails without partially consuming stacks.

The old inventory list has been removed from AdventureMenuUI. Both inventory scene entry points use the new grid. `InventoryUI.gd` owns presentation; `SatchelSlot.gd` handles slot rendering and drag/drop; `SatchelModel.gd` handles arrangement; `Inventory.gd` handles resource stacks.

## Verification

```sh
godot --headless --path . res://Tests/Inventory/Inventory.tscn
```

CI also runs this scene graphically and captures desktop and 640×480 layouts. The graphical run exercises Godot pointer drag/drop; the headless run calls the drop handlers because its display backend does not dispatch pointer drops. Checks cover shortcuts, closing, hover, selection, item use, placement cancellation, swaps, organizing, old and shared saves, overflow, and more than 36 stacks.

## Hotbar and world placement

Ten slots now sit at the bottom of the screen, labelled **1–9, 0**. While inventory is open, drag a stack onto a hotbar slot or hover/select a stack and press its number to assign it. Right-click a hotbar slot to unassign it. Bindings refer to item kinds, aggregate resource stacks and survive depletion, refill and game saves. Assigning never transfers or consumes stock.

Outside inventory, number keys or a hotbar click select a slot. Physical objects and seeds immediately show a placement preview. For consumables, click in the world to use one. Changing slots cancels the previous preview. Movement and collecting are blocked while a preview is active. Finish or cancel placement to resume walking. Opening inventory cancels the held preview. Seeds can be planted only in a prepared, empty farm cell.

Hold an inventory drag outside the visible item grid for one continuous second to close inventory and continue in placement mode. Returning to the grid resets the timer; hovering over the hotbar is excluded so assignment remains easy. The handoff ends the GUI drag without spending an item and waits for the mouse button to be released before accepting a placement click. Escape cancels without spending anything. Ordinary resource items can be placed as world pickups and collected again with the existing interaction.

The world uses **0.25-unit cells**, matching terrain texture tiles. `WorldGrid.gd` is the shared source for cell coordinates, anchors, footprints, support and overlap checks. Small forms occupy one cell; trees occupy a two-by-two footprint declared in the form catalog. Terrain platforms use one-cell elevation, while ramps interpolate between levels. Physical sprites fit those logical footprints; small visual details such as leaves and trim do not define additional cells. Active-meadow movement finishes on cell centers and retains straight-down ledge falls.

The preview marks nearby cells and shows the selected footprint in green or red. Placement is revalidated at confirmation: it must be aligned, nearby, fully supported by flat terrain, and clear of objects, crops and reserved structures. Free coordinates, ramp placements, stacking onto props, partial footprints over edges, and overlapping cells are rejected. Existing Alchemy identities and discoveries are preserved while old positions are aligned to the grid.

Inventory snapshots now use version 3 for hotbar bindings and world pickups, and still read versions 1/unversioned and 2. Item quantities, world pickups and layout changes use the same persisted inventory snapshot; Alchemy keeps its existing atomic ownership transactions. Tests use isolated user-data directories so persisted stock from one test cannot influence another.

```sh
godot --headless --path . res://Tests/World/HotbarGrid.tscn
```
