# Authoring and validation

Run `python tools/check_code_style.py` for project GDScript spacing/lint, Python
formatting and native formatting. `--fix` applies the formatters. GDScript under
`Scripts`, `Tests` (including Battle), and `tools` is discovered automatically. The
frozen `tools/ci/legacy_style_files.txt` lists exact original-RPG files awaiting
adoption; remove an entry when that file is refactored. New files must not be added
to this exception list. Vendor code in `addons` is not project-owned GDScript.

## Scene ownership

- The overworld is native 2D. `Scenes/Environments/MeadowTest.tscn` owns its
  TileMapLayer cells, saved prop/NPC instances, collision geometry and spawn markers.
- Edit these scenes in Godot. No generator rebuilds layouts or overwrites scene edits.
  `Scenes/Environments/StarterZone.tscn` is a reusable empty zone template.
- `TerrainPainting.tscn` remains an editable painting example. See the
  [zone editing guide](world/editing-zones.md) for tiles, props and new maps.
- Battle retains its independent 3D board. Overworld physics and coordinates are 2D.

## Generated content

`tools/ci/check_generated.py` declares generation commands and all outputs for each
group (`terrain`, `world_sprites`, `cards`, `runtime`, `content`). It runs the generators and fails
on changed, deleted or new outputs, including the card keyword-region sidecar.
Commit generator inputs and regenerated outputs together. A new generator or
sidecar must be registered in that manifest. The content export reads the authored CardResource library and writes JSON for
artwork tooling. Run a Godot editor import first so custom Resource classes are registered.

## Godot checks

Use the same wrapper as CI rather than relying only on the Godot exit status:

```sh
python tools/ci/run_godot.py -- --script res://Tests/Battle/platform_runtime_smoke.gd
python tools/ci/run_godot.py --render -- res://Tests/Inscription/Collection.tscn
```

Set `GODOT_BIN` or pass `--engine` when the executable is not named `godot`.
The wrapper creates an isolated save profile, captures diagnostics, checks runtime
errors even on exit status zero, and stops the process tree after 90 seconds.
Use `--timeout` for a justified longer check and `--log` for a chosen output file.
Linux rendered runs reuse `DISPLAY` or start `xvfb-run` if no display is available.
The isolated directories remain available to CI's evidence artifact upload.

CI validates PR revisions and integration-branch pushes, cancelling superseded
runs. Native Linux, Windows and macOS jobs load and evaluate the native GDScript battle engine. The full gameplay and rendered suite runs on
Linux; native smoke success does not establish full gameplay coverage on every OS.

`python -m unittest discover -s tools/ci -p 'test_*.py'` checks failure detection,
timeouts, generated-output drift and automatic style discovery without Godot.

The tools folder is excluded from Godot’s editor filesystem by `.gdignore`; Python
maintenance scripts and the command-line content exporter remain available in Git
and CI. See [tools/README.md](../tools/README.md).
