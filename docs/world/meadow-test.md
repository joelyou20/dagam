# Meadow test scene

Run the project with F5 (`Scenes/TerrainTest.tscn`). The existing World/Player/SceneRoot
composition loads `Scenes/Environments/MeadowTest.tscn`, a native 2D zone with saved
TileMapLayer terrain, props, NPCs, walls, a pond and spawn markers.

Edit it in Godot using the [zone editing guide](editing-zones.md). Layouts are not
generated. The former elevated 3D test area has been replaced by a top-down clearing;
there are no gravity, ramps or ledge-recovery systems in the 2D overworld.

The meadow preserves the card-study, contextual card use, stamina, garden
puzzle, Captain Rowan/Liora quest and shopkeeper. Farmer and the original dialogue
characters remain available. The house is another saved 2D zone reached through
the home door. Player movement and item occupied_cell_sizes share a 32-pixel grid.

Touching the rival starts a standard Battle encounter through the existing battle and
return flow. Battle retains its 3D board. Defeat or flee restores exploration; victory
uses the configured encounter reward. The shop keeps its free testing stock.

`Tests/World/EditorAuthoring.tscn` checks that terrain, collision and placements exist
before startup, and that native scene save/reload retains painted cells, dragged
props and scene-local Resources. `Tests/World/Overworld2D.tscn` checks study, stamina,
save/load, zone transitions and entry/return from the 3D battle board. Existing
quest, shop, movement, collection and world-activity checks remain enabled.
