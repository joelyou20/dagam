> Current prototype: study world objects to collect card impressions without removing their physical sources, build 20-card decks, and play standard Hex battles with the current item-card roster. See [the prototype guide](docs/alchemy.md). Earlier sets and migration guides describe historical behavior.

# dagam
## Hex

Open the root `project.godot` and run the configured main scene, `Scenes/TerrainTest.tscn`. The active prototype uses the compact Collection, Quests and Settings menus. Hex shares the project and world encounter flow. The older [Hex integration guide](docs/hex.md) documents the original migration.

## Contributing code

Read [AGENTS.md](AGENTS.md) before making changes. The [code and architecture audit](docs/code-audit.md) records known defects, design debt and the recommended refactoring order.

The [refactor implementation guide](docs/refactor-status.md) describes current ownership and the [content guide](docs/content-authoring.md) explains reusable card/item/sprite Resources.
