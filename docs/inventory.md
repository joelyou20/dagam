# Collection and quick slots

There is no physical inventory. Ownership is a single card ledger. Press **I** or
**H** for the compact Collection sheet; its navigation also opens Quests and
Settings. Common sheet widgets, hotbar and stamina HUD live under `Scripts/UI`.
The scene owns the fixed sheet layout.

Collection shows discovered objects and owned cards, supports paged browsing and
named decks, and previews the card on hover. Quick slots reference owned card IDs;
selecting or stowing a held card does not change ownership. A contextual world use
spends a card only when it leaves the player's possession. Unsupported uses are
no-ops. Farming and arbitrary placement are retired.

Studying a world source grants its corresponding card and leaves the physical
source in place. Each source grants once; stamina and food limits remain separate
player systems. Save/load and reward failure roll back through the Alchemy
transaction owner. There is no second inventory or shop collection to synchronize.

Current checks are `Tests/UI/CollectionGrid.tscn`, `MenuSystems.tscn` and
`Inventory.tscn` (the card-only storage/quick-slot regression), plus
`Tests/World/HotbarGrid.tscn` and the full-save safety test.
