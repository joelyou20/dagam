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
