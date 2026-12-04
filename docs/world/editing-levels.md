# Editing the 2D overworld

Open the root `project.godot`. The playable overworld uses native Godot 2D nodes;
Hex battles keep their separate 3D board.

## Edit the meadow

1. Open `Scenes/Environments/MeadowTest.tscn` in the **2D** workspace.
2. Select **Ground**, then use the TileMap terrain tools to paint Grass, Dirt,
   Water, Stone or Sand. Tiles are 32 pixels, with matching edge transitions.
   Water tiles block walking. Farming is not part of the game.
3. Turn on grid snapping and set the position step to **32 × 32**.
4. Select and drag objects under **Objects**, NPCs under **Characters**, and puzzle
   pieces under **GardenPuzzle**. Their positions are saved directly in this scene.
5. Move **PlayerSpawn** to change the starting position. **HomeExit** is the return
   marker for the house.
6. Save the scene and run the project with **F5**.

There is no level generation command to run. CI does not regenerate or overwrite
map layouts. `TerrainPainting.tscn` remains available as a painting example.

## Additional terrain collections

The [five biome tilesets](../terrain/biome-tilesets.md) provide beach/dock, bright
forest, town, house interior and cave entrance terrain, plus matching scenery.
Load their saved TileSets on new TileMapLayers; existing maps retain their current
assets. The guide distinguishes the native32 paintable atlases from the larger
illustration studies.

## Reuse objects

Drag scenes from `Scenes/World/Items` into **Objects**. These scenes include the
sprite, physical collision, interaction sensor and corresponding card Resource.
Sprites and collision previews are visible in the editor.

The optional **Source ID** gives a placement a stable identity across renames.
Leave it empty to use its path beneath Objects. Give duplicates distinct IDs if
you set one explicitly. Studying a source grants its card without removing it.
Source state is scoped to its saved level, so separate maps cannot share study or
puzzle completion accidentally.

A source's **Card Resource** is an immutable Resource reference. Use **Make
Unique** before changing appearance or footprint for one placement. Scene-local
appearance changes and root scaling are honored during play. Shared card assets in `Resources/Cards` are authored directly
in Godot. Export their JSON only when updating artwork tool inputs; see
[card authoring](../content-authoring.md).

Reusable environment pieces include:

- `Scenes/World/Pond.tscn`: an editable water polygon, bank collision polygon and
  a shader for gentle water/fish-shadow movement.
- `Scenes/World/Wall.tscn`: a grid-sized wall with a saved sprite and collider.
- `Scenes/World/FlagDoor.tscn`: a saved door and safety area. Assign a flag key;
  connect an independent TriggerArea through FlagOutput when needed.
- `Scenes/World/Chest.tscn` and `Door.tscn`: reusable interaction scenes.
- `Scenes/Characters`: the existing NPCs as 2D scenes with sprite animations and
  interaction areas.

Open a reusable scene to edit its geometry globally, or make a scene-local copy
when a particular instance needs different geometry. Runtime scripts handle
behavior and persistence, not the placement of walls, trees or ponds.

## Create another level

Create an inherited scene from `Scenes/Environments/StarterLevel.tscn` and save it
under `Scenes/Environments`. Paint Ground, place reusable scenes, and move the
spawn marker. Assign a separate WorldRegion Resource for level-specific quests
or rewards. Set the same region on its WorldItems component.

The default region is empty; rivals can run ordinary battles without requiring a
reward. A Door's Inspector properties select the destination scene and spawn
marker. The included house demonstrates a second painted level and return marker.
To start there, change the starting scene property on the world entry scene.

Ground tiles without custom data are walkable by default. Optional `walkable`
boolean tile data refines walking; an optional solids TileMapLayer
can block additional cells. Collision scenes handle physical walls and props.

## What changed

The 3D meadow generator and runtime scenery/wall builders were removed, along with
the JSON placement list. Their replacements are authored scenes. Movement,
interaction, wildlife, world coordinates, contextual item use and saves now use
2D. The current collection, stamina, quests, shop and battle return remain.
Farming is removed.
Pre-2D prototype saves are not migrated.

Texture/tileset and animation-frame compilation tools remain asset tools. They do
not own level layouts. See `Tests/World/EditorAuthoring.tscn` for scene save/reload
checks and `Tests/World/Overworld2D.tscn` for gameplay integration.

See [reusable triggers and effect Resources](../card-effects.md) for signal wiring.
