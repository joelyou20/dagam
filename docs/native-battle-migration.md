# Native battle migration

The production session still uses the existing engine. The replacement lives in
`Scripts/Hex/Rules`; it is being verified before changing `HexSession`.

The native code loads the authoritative typed content catalog. It does not execute
JavaScript, interpret JavaScript syntax, or infer mechanics from rules text.

## Verified foundation

- Standard rule Resource and per-match mutable state.
- Deterministic 32-bit random stream, deck shuffle and match construction.
- All 79 current card definitions, deck limits and isolated definition snapshots.
- Stats, auras, keyword grants, targeting, readiness, Large and gear capacity.
- Serializable events, ordered task/trigger registry and response/choice queue.
- Coin flip, first player, opening draws, mulligan, phase clock and exposure.
- Damage, shield, Ward charges, Resilient, reflection, Saddle and Thicket.
- Simultaneous losses, original-owner discard, Summon removal and recycled cards.

All current card abilities are registered through native handlers. AI, the public
battle view/command adapter, save validation and the final runtime switch are
still in progress; the production session has not switched backends.
Do not remove the current runtime or claim the game is migrated until the full
card behavior, AI, scene and UI checks pass against the replacement.

## Verification

Run `node tools/hex/native_reference.cjs` to regenerate the migration fixtures from
the existing rules. This is a temporary development oracle, not a runtime dependency.
The fixtures cover five setup seeds, all current definitions, 79 read-rule
scenarios, ten opening flows, 68 damage/lifecycle scenarios and 318 recorded card behavior
traces from the current four card packs.

After importing the project, run each standalone Godot test through the error-aware
runner:

```sh
python tools/ci/run_godot.py -- --script res://Tests/Hex/Native/seed_parity_test.gd
python tools/ci/run_godot.py -- --script res://Tests/Hex/Native/read_rules_test.gd
python tools/ci/run_godot.py -- --script res://Tests/Hex/Native/opening_flow_test.gd
python tools/ci/run_godot.py -- --script res://Tests/Hex/Native/damage_lifecycle_test.gd
python tools/ci/run_godot.py -- --script res://Tests/Hex/Native/card_traces_test.gd
```

Setup and opening checks compare complete saved state. Read-rule checks compare
calculated results. Damage checks compare observable zones, HP, statuses, original
ownership, losses, pending interactions, event ordering and logs; they deliberately
exclude unused bookkeeping belonging to archived sets.

Handlers are registered by explicit task/event names. Each registry recipient is
weakly referenced, while the composition root retains the service for its intended
lifetime. This prevents a service/registry reference cycle. UI must receive
snapshots, never the live dictionaries used by internal domain queries.
