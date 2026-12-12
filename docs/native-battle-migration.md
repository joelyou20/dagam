# Native battle migration

`Scripts/Battle/BattleSession.gd` now uses GDScript services in `Scripts/Battle/Rules`.
The JavaScript rules, QuickJS extension, compiled binaries and Node build/lint
pipeline have been removed. There is one Godot project and one rules authority.
No JavaScript interpreter or compatibility evaluator is involved.

## Scope

The migration covers all 79 cards in the current item-card catalog, Standard
battle flow, tactical AI, public views/events, interactive choices and validated
match persistence. Earlier sets are archived content, not a second playable engine.
Their art, templates and metadata remain available. Retired resource rules and old
archetype/deck-builder menu tests have been removed; the current Collection deck
builder is covered by `Tests/UI/MenuSystems.tscn` and collection tests.

Services keep authored definitions separate from mutable instances. Card Resources select reusable effect handlers explicitly. Task schemas validate suspended abilities before
loading; definitions, owners, instance identity, zones, clocks, modifiers, attachment
limits and pending interactions are validated before a candidate becomes live.
`clear()` removes both authoritative and presented state. Views are detached copies.

## Preserved reference evidence

The JSON fixtures in `Tests/Battle/Native/fixtures` were recorded from the original
engine at develop commit `ff86dd8` using the temporary migration generator preserved
in commit `410c17a` (`tools/battle/native_reference.cjs`). They are frozen behavioral
baselines, not a second content-authoring source. To investigate an intentional
change, inspect those commits rather than restoring a JavaScript runtime dependency.
Do not regenerate expected results from the new implementation merely to pass a test.

The baselines cover five seeded setups, 79 definition/read-rule scenarios, ten
opening flows, 68 damage/lifecycle scenarios, 318 card-action traces, and matching
AI queries and public views. Public-view comparison normalizes JSON numeric types,
redundant source metadata, retired command names and presentation wording; rule outcomes remain compared.
The damage projection excludes bookkeeping used only by retired sets.

## Checks

After importing the project, run the standalone native tests through the error-aware
runner, for example:

```sh
python tools/ci/run_godot.py -- --script res://Tests/Battle/Native/card_traces_test.gd
python tools/ci/run_godot.py -- --script res://Tests/Battle/Native/session_test.gd
python tools/ci/run_godot.py -- --script res://Tests/Battle/Native/view_test.gd
python tools/ci/run_godot.py --timeout 300 -- --script res://Tests/Battle/Native/self_play_test.gd
```

`self_play_test.gd` partitions the complete current roster across four seeded mirror
matches. It verifies state after every action, rejects stalls and checks all 79
cards are represented. Focused AI regressions check losing attacks, defensive
placement and planning isolation. Frozen traces preserve choice/order/damage/
ownership/zone behavior beyond the matches' particular AI decisions.

UI tests now use structured native state and current cards: Lily healing,
Pressure Plate targeting, Ocelot deck search, Garbage Can and Recycle. Opening,
Exposure, 3D board and status tests also use the production native session. CI
loads the GDScript session on Linux, Windows and macOS without compiling an extension.

The effect cleanup is described in [card-effects.md](card-effects.md). The historical
fixture command adapter is test-only; runtime saves do not carry compatibility code
for the removed content-batch effect classes.
