# Meadow controls and presentation

World movement uses physical WASD keys. Arrow keys remain available for menu navigation. Input turns the character and interaction direction even when a collider prevents travel. Movement stays cardinal and cell aligned. Placement stops horizontal movement immediately, including an in-progress step. Gravity continues while menus are open; falls below the map return to the last grounded position without horizontal momentum.

The shared cell size is 0.25 world units. The authored meadow is 6 by 5 units with a one-cell elevated clearing. Trees reserve 3 by 3 cells; ordinary loose objects reserve one. The player, NPC bodies, bed, props, interaction ranges and placement lattice match this scale. Existing saved physical placements migrate from the older coordinate scale once, without changing ownership, discoveries or stamina.

Inventory drags hand off to world placement after 0.18 seconds outside the grid. Valid world handoff surfaces accept drag data so the cursor does not show a forbidden drop symbol. Hovering the hotbar remains an assignment action. World tutorial prose and physical-item inventory filler have been removed. Menus and dialogue use bundled licensed DejaVu fonts with MSDF rendering and native-resolution canvas scaling.

## Artwork and authoring

`Assets/Sprites/Player/adventurer_actions.png` contains 64 action frames in an 8 by 8 atlas: carry, tired, drop and wave, each with four directions and four frames. Each action occupies two rows, with down/left in the first row and right/up in the second. Placement uses a separate physical-item sprite aligned to the raised hands. The source atlas and slicing resource are committed.

The active meadow uses the generated pixel-art sources in `Artwork/MeadowPixel/`. `tools/terrain/build_pixel_meadow.py` packs complete props into 64-pixel cells and builds 32-pixel terrain tiles with matching corners, enlarged with nearest-neighbour sampling for the existing 128-pixel TileSet format. The compiled atlas and `meadow_pixel_tileset.tres` support the terrain editor. Trees, rocks, crates and the bed use sprites; the collision scene remains three-dimensional. The player camera is orthographic, world sprites use nearest filtering, and menu fonts remain MSDF for readability. Earlier painted assets and model helpers remain available in the repository but are not used for these collectibles.

`MeadowScenery.gd` installs the procedural cloud sky and an elliptical pond. The water shader supplies shore colour, shallow/deep variation, subtle waves and five moving indistinct fish shadows. The pond blocks placement and walking into its center; it does not introduce fishing mechanics.

Regenerate assets and scene with:

```sh
python tools/player/build_action_frames.py
python tools/terrain/split_material_atlas.py
python tools/terrain/build_meadow_scene.py
python tools/terrain/build_pixel_meadow.py
```

Run `Tests/World/MeadowPolish.tscn` for control, carry, dialogue, sky/water and fall-recovery checks. The rendered run saves overview, carry, exhaustion and dialogue screenshots. Existing farm, collection, hotbar, quest, shop and player animation regressions remain enabled.

## Ledge recovery regression

The former grid controller could select a cell inside a ramp wall after landing, then wait forever for that unreachable cell before accepting WASD. The controller now checks reachable anchors one axis at a time and discards stalled targets. It keeps falls vertical and can rejoin the grid after walking clear of the ledge. `Tests/World/LedgeRecovery.tscn` exercises the actual grid-enabled meadow (not archive mode): four plateau edges, both ramp edges, immediate placement locking mid-step, and movement after cancellation. Before the fix both ramp-side escape checks failed; after the fix all six edges resume movement.
