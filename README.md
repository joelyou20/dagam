> Current prototype: study world objects to collect card impressions without removing their physical sources, build 20-card decks, and play standard Battle battles with the current item-card roster. See [the prototype guide](docs/inscription.md). Earlier sets and migration guides describe historical behavior.

# dagam
## Battle

Open the root `project.godot` and run the configured main scene, `Scenes/Environments/FerryDock.tscn`. The active prototype uses the compact Collection, Quests and Settings menus. Battle shares the project and world encounter flow. The [Battle guide](docs/battle.md) describes its native GDScript rules and UI.

## Contributing code

Read [AGENTS.md](AGENTS.md) before making changes. The [code and architecture audit](docs/code-audit.md) records known defects, design debt and the recommended refactoring order.

The [refactor implementation guide](docs/refactor-status.md) describes current ownership and the [content guide](docs/content-authoring.md) explains reusable card/item/sprite Resources.

## Overworld authoring

The overworld uses native Godot 2D scenes. Open `Scenes/Environments/MeadowTest.tscn`
to paint terrain and move props or NPCs directly. See [editing levels](docs/world/editing-levels.md)
for the reusable level template and object scenes. Battle battles keep their 3D board.

The [painted terrain guide](docs/terrain/biome-tilesets.md) covers the accepted
ground/cliff TileSet and Godot terrain painting. Scenery uses existing card sprites.

The [ferry dock area guide](docs/world/ferry-dock.md) covers the dock, forest route,
cottage garden, home and cellar. `Scenes/TerrainTest.tscn` retains the meadow
prototype for focused testing.
