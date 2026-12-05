# Accepted ground and cliff tiles

Use `Resources/Terrain/Approved/landscape_connected.tres` with a 32px
TileMapLayer. This contains the accepted painted ground and cliff artwork, not
procedurally drawn replacement textures. The rejected TerrainCollections assets,
illustration studies, duplicate object sprites and their generators are removed.

## Artwork and atlas sources

| Source ID | Texture | Purpose |
| --- | --- | --- |
| 0 | `Assets/Sprites/ApprovedTerrain/ground.png` | Cropped cells of the accepted ground sheet, available for manual painting |
| 1 | `Assets/Sprites/ApprovedTerrain/cliffs.png` | Cliff rims, faces, feet and side pieces |
| 2 | Existing `Assets/Sprites/MeadowPixel/wood.png` | Existing wooden floor and jetty texture |
| 3 | `Assets/Sprites/ApprovedTerrain/connections.png` | Ground connections arranged by four-corner mask |

The unchanged accepted originals are `Assets/Sprites/ApprovedTerrain/Sources/ground.png`
and `cliffs.png`. This source directory is excluded from Godot's runtime imports.
These are the actual source images used for the sliced atlases.

`tools/terrain/slice_approved.gd` crops the sheets, trims chart separators and scales
cells to the existing 32px world grid. It uses Godot Image regions, never draws noise,
paints surfaces, changes palettes or generates object art. The source had missing
concave orientations: `connections.png` completes them by copying/mirroring quarters
of its accepted corner and straight-edge artwork. This assembly is deliberately
recorded here; it is not a claim that every generated source cell was already correct.

Ground rows cover Grass/Dirt, Grass/Mud, Grass/Rock, Dirt/Mud, Dirt/Rock, Mud/Rock,
Grass/Water, Sand/Water and Grass/Sand. Grass/Sand reuses the grass shoreline
silhouette with the accepted sand pixels replacing water. The connected source has
16 corner masks per pair. Ground
materials are Grass, Dirt, Mud, Rock, Sand and Water. The source images still contain
some repetition and edge differences; this integration does not assert perfect
pixel-equal or visually invisible joins.

## Painting in Godot

1. Open a saved area or `Scenes/Environments/StarterZone.tscn` in the 2D editor.
2. Select Ground, assign the connected TileSet and keep nearest texture filtering.
3. Use the Terrains/Connect brush for ground; source3 supplies the connection pieces.
4. Paint cliffs from source1 on a separate TileMapLayer. Stack a top rim, middle
   wall sections and a foot; select appropriate side and corner pieces manually.
5. Keep collision on cliff faces and water. Water defaults to blocked; other
   ground materials are walkable. The saved-area collision alternatives have zero
   brush probability and preserve the existing physical boundary while maps are
   reskinned. They are not random terrain variants.

The zone's exported Terrain reference must point to Ground for world bounds and
walkability. Decorative layers do not belong in its Solids reference. Use authored
colliders for buildings. Current cliffs are physical barriers, not a new elevation
or climbing system.

All scenery objects in the rebuilt ferry dock areas use existing card Resources and
world-object scenes. Trees, flowers, mushrooms, crates, furniture and the cottage
appearance use their existing card-linked sprites. No new decorative sprite family
is introduced. Author placements in the saved scenes; no generator owns their layout.

## Re-slice and verify

Run `tools/terrain/slice_approved.gd` as an EditorScript, or:

```sh
python tools/ci/run_godot.py -- --script res://tools/terrain/slice_approved_cli.gd
python tools/ci/run_godot.py -- --editor --import --quit
python tools/ci/run_godot.py -- --script res://Tests/Player/terrain_tiles_test.gd
python tools/ci/run_godot.py -- res://Tests/World/FerryDock.tscn
```

The TileSet is an authored Resource; Inspector changes are saved normally. The
slicing script owns only the three normalized PNGs. The `terrain` CI drift group
checks those outputs, while `world_sprites` repacks existing card-linked atlases.
The terrain test pins the accepted source images and checks atlas coverage,
connection metadata and physical defaults. The ferry dock test checks actual player
clearance, transitions, inscription, key/rest/save behavior. Rendered review remains
necessary for judging the artwork.
