# Collection and quick slots

There is no physical inventory. Ownership is the card collection. Press **I** or
**H** for the compact Collection sheet; its navigation also opens Quests and
Settings. Common sheet widgets, hotbar and stamina HUD live under `Scripts/UI`.
The scene owns the fixed sheet layout.

Collection shows discovered objects and owned cards, supports paged browsing and
named decks, and previews the card on hover. **Owned only** hides cards with zero copies.
Drag an owned card to a quick slot, select that slot, and press **E** to use the card
where its world action applies. Quick slots reference owned card IDs;
selecting or stowing a held card does not change ownership. A contextual world use
spends a card only when it leaves the player's possession. Unsupported uses are
no-ops. Farming and arbitrary placement are retired.

Inscribing a world source consumes a Blank Card, grants the source’s card and
leaves the physical object in place. The Collection header displays the remaining
blanks. Stamina and food limits remain separate player systems. Failed rewards roll back through the Inscription transaction owner.

## Save slots

Open **Settings → Save Slots** to save or load one of three checkpoints. Each
occupied slot shows its saved day and location. Saving over an occupied slot
requires confirmation. Save again to keep progress made after the checkpoint.
**New Game** starts a fresh playthrough at Ferry Dock after confirmation. Existing
save slots remain available to load.

The old full save is available in Slot 1 until you write a new checkpoint there.
Once a numbered checkpoint exists, launching the game starts a fresh playthrough.
Use **Load** to resume a saved one. The old collection autosave stays separate
from the numbered checkpoints.

Current checks are `Tests/UI/CollectionGrid.tscn`, `MenuSystems.tscn` and
`Inventory.tscn` (the card-only storage/quick-slot regression), plus
`Tests/World/HotbarGrid.tscn` and the full-save safety test.
