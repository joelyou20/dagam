# Biome tilesets

Five additive tile collections use the same 32 × 32 world grid. Existing maps and
their TileSets are unchanged. These assets do not create levels at runtime.

| Collection | Ground materials | Matching scenery |
| --- | --- | --- |
| `beach_dock` | Dry sand, damp sand, shallows, sea, boardwalk, coastal grass | Dock fittings, coastal plants, rocks and boat pieces |
| `bright_forest` | Sunlit grass, moss, woodland path, leaf loam, creek, pale stone | Trees, logs, flowers, mushrooms and trail details |
| `town` | Limestone, cobblestones, warm brick, village grass, slate, timber | Walls, roof pieces, doors, windows and street furniture |
| `house_interior` | Honey boards, chestnut boards, cream plaster, indigo weave, terracotta, hearth stone | Furniture, fireplace, shelves and household details |
| `cave_entrance` | Blue stone, cave earth, gravel, cave moss, still water, dark recess | Rock entrances, roots, crystals, fungi and mine supports |

## Paint a level in Godot

1. Inherit `Scenes/Environments/StarterLevel.tscn` and save your new level.
   Select its empty **Ground** TileMapLayer.
2. Assign
   `Resources/Terrain/Collections/<collection>.tres` to **Tile Set**.
   If you create a replacement ground layer, assign it to the level root's
   exported **Terrain** property: this reference supplies world bounds and tile
   walkability. Make the layer's **Texture Filter** `Nearest` and leave its scale at `(1, 1)`.
3. Open the **TileMap** bottom panel, choose **Terrains**, select a named material
   from terrain set 0 and use **Connect** to paint. Start with a base material,
   then paint paths, shorelines or patches over it on that same layer.
4. Add a separate TileMapLayer for scenery and assign
   `Resources/Terrain/Collections/<collection>_props.tres`. Use its ordinary tile
   palette. Props can cover several atlas cells; select the registered whole tile.
   Their saved texture origins align the ground footprint to the grid.
   Leave the level root's **Solids** reference empty for this mixed scenery layer;
   that reference treats every occupied cell as blocked, including decoration.
   Solid props already have physical collision.
5. Use 32-pixel position snapping for other scene objects. Save the level normally.

Transitions require neighboring materials to be on the **same terrain layer**.
A grass layer underneath a separate path layer cannot make these corner connections.
The six material indices belong to their particular collection; substituting a
TileSet on a painted layer changes what those indices mean. Use separate layers
for decorative overlays instead of replacing an authored map's TileSet blindly.
Keep one primary Ground reference for the level's bounds and walkability queries.

Each collection supplies all 1,296 four-corner combinations of its six materials,
plus four additional pure tiles per material: 1,320 tiles total, with five pure
surface variants. Terrain alternatives support the Godot terrain solver and outer
map boundaries. Matching corner signatures use identical boundary pixels.

Water and dark recess materials have static collision on layer 1 and `walkable`
custom data set to false. Other ground materials are walkable. Scenery Resources
include ground-footprint collision for solid props. Decorative scenery alone does
not register an interactable world card; use a reusable world-object scene for that.
Entrance props have side colliders so the opening remains clear. They do not
create portals or imply a second elevation level.

## Files and artwork

- `Assets/Sprites/TerrainCollections/<collection>_terrain.png`: native32 terrain atlas.
- `<collection>_surfaces.png`: quick overview of the six surfaces and five variants.
- `<collection>/props.png`: transparent scenery atlas.
- `<collection>_terrain.json` and `props_manifest.json`: generated atlas metadata.
- `props-preview.png`: enlarged overview of the scenery collections.
- `Artwork/TerrainCollections/Studies/<collection>.png`: original generated
  illustration studies, preserved unchanged. These larger sheets show art direction;
  they are **not** the native32 terrain atlases and cannot be dropped directly into
  the terrain painter. The native tiles are separately drawn pixel assets.

Use the `.tres` files above for painting; no atlas setup is required. You may edit
collision and terrain settings in the Inspector, but these Resources are generated:
commit permanent changes in their owning tools and regenerate so CI preserves them.
Authored `.tscn` map cells are never outputs of those tools.

## Rebuild and verify

`tools/terrain/build_biome_terrain.py` owns native ground textures, material palettes,
corner metadata and ground TileSets. `tools/terrain/build_biome_props.py` owns prop
textures, footprints, collision and prop TileSets. Neither reads or modifies the
illustration studies or writes map layouts.

```sh
python tools/terrain/build_biome_terrain.py
python tools/terrain/build_biome_props.py
python tools/ci/run_godot.py -- --editor --import --quit
python tools/ci/run_godot.py -- --script res://Tests/Player/biome_tilesets_test.gd
```

After committing generated files, `python tools/ci/check_generated.py biomes`
checks reproducibility. CI checks corner coverage, exact matching edge pixels,
pure-tile variation, actual Godot terrain painting, collision metadata and prop
bounds/padding. This does not claim that the high-resolution illustration studies
have seamless native32 edges.
