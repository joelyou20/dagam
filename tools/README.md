# Build and maintenance tools

This folder contains development utilities, not gameplay scripts. Godot normally
hides Python files, which made its subdirectories appear empty. `.gdignore` now
hides the whole folder in the Godot filesystem dock. The files remain available to
normal editors, the command line and CI.

The active pipeline uses:

- `check_code_style.py` and `gd_spacing.py`: formatting and linting.
- `ci/`: Godot installation/error-aware test running, generated-file checks and
  their unit tests.
- `content/export_catalog.gd`: command-line export of authored card Resources for
  artwork tools. `.gdignore` does not prevent this explicit script command.
- `cards/build_item_cards.py`, opacity helpers and frame utilities: card rendering
  and validation. Older set render/import utilities retain the reusable art pipeline.
- `player/`: SpriteFrames tools for source sheets. The player and shopkeeper
  directional animations are authored SpriteFrames. Edit them in Godot.
  The action and rival animation Resources are generated and checked for drift.
- `cards/pack_world_sprites.py`: packing of the existing card-linked object sprites.
- `terrain/slice_approved.gd` and its CLI: Godot cropping/assembly of the accepted
  ground and cliff artwork. TileSet metadata and map layouts are authored Resources
  and scenes, not generator outputs.

The one-time Meadow quest writer was removed. Edit its saved quest/dialogue
Resources in Godot. Do not add scripts that regenerate authored maps or overwrite
Inspector-edited content.
