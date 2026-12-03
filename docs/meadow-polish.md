# Meadow controls and presentation

The overworld now uses native 2D. See [editing levels](world/editing-levels.md) for
Godot authoring and [the meadow guide](world/meadow-test.md) for the playable scene.

Movement uses physical WASD keys, one cardinal grid step at a time. Pressing toward
a blocked cell still changes facing. The shared grid is 32 pixels; multi-cell props
use their configured footprints. Walking is restricted to painted walkable terrain
and collision-free cells. The former 3D gravity, ledge recovery and skybox are retired.

Player and NPC sprites use nearest filtering. Menus and dialogue retain MSDF fonts.
`Assets/Sprites/Player/adventurer_actions.png` and its frame Resource retain the
carry, tired, drop and wave frames; the 2D animation component uses the relevant
states. Contextual item use follows the facing direction without action menus.

`tools/terrain/build_pixel_meadow.py` compiles the pixel sources in
`Artwork/MeadowPixel` into the prop atlas and native 32-pixel terrain tiles. The
TileSet includes matching terrain corners, walkability data and water collision.
This tool generates assets, never scene layouts. `Scenes/World/Pond.tscn` contains
editable water/bank polygons and the canvas shader for waves and fish shadows.

Regenerate asset outputs with:

```sh
python tools/player/build_action_frames.py
python tools/terrain/build_pixel_meadow.py
```

`Tests/Player/player_animation_test.gd` verifies cardinal movement, blocked facing
and sprite states. `Tests/World/Overworld2D.tscn` has headless and rendered integration
checks. Quest, world-activity, hotbar, shop and collection regressions remain enabled.
