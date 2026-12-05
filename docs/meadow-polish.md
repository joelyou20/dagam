# Meadow controls and presentation

The overworld now uses native 2D. See [editing zones](world/editing-zones.md) for
Godot authoring and [the meadow guide](world/meadow-test.md) for the playable scene.

Movement uses physical WASD keys, one cardinal grid step at a time. Pressing toward
a blocked cell still changes facing. The shared grid is 32 pixels; multi-cell props
use their configured occupied_cell_sizes. Walking is restricted to painted walkable terrain
and collision-free cells. The former 3D gravity, ledge recovery and skybox are retired.

Player and NPC sprites use nearest filtering. Menus and dialogue retain MSDF fonts.
`Assets/Sprites/Player/adventurer_actions.png` and its frame Resource retain the
carry, tired, drop and wave frames; the 2D animation component uses the relevant
states. Contextual item use follows the facing direction without action menus.

The accepted ground/cliff images are sliced with Godot's image tools. See the
[painted terrain guide](terrain/biome-tilesets.md) for source images, the TileSet and
normal editor painting. The previous procedural terrain and duplicate decoration
atlases are removed. `tools/cards/pack_world_sprites.py` retains packing of existing
card-linked object art. `Scenes/Environments/Scenery/Pond.tscn` retains editable water/bank polygons
and the canvas shader for waves and fish shadows in the meadow test fixture.

Regenerate asset outputs with:

```sh
python tools/player/build_action_frames.py
python tools/cards/pack_world_sprites.py
python tools/ci/run_godot.py -- --script res://tools/terrain/slice_approved_cli.gd
```

`Tests/Player/player_animation_test.gd` verifies cardinal movement, blocked facing
and sprite states. `Tests/World/Overworld2D.tscn` has headless and rendered integration
checks. Quest, world-activity, hotbar, shop and collection regressions remain enabled.
