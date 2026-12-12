# Card effects and reusable world triggers

## Author a card

`Resources/Cards/library.tres` owns the playable catalog. Each `CardResource`
contains its printed fields, world appearance and an `effects: Array[CardEffect]`.
Add an effect Resource in the Inspector, select its `Kind` dropdown, and configure
its amount, unit type, stack name or referenced card ID as applicable. Reuse the
same kind on any card with that mechanic. Unit types are authored only in
`unit_types`; the display subtitle and keyword list are derived at export time.

Effects are immutable configuration. Instance HP, consumed Ward, stacks and usage
clocks live in match state. Export JSON from Resources for artwork tools; never
maintain a second hand-authored effect list in JSON.

## Implement a mechanic

`Scripts/Battle/Effects/BattleCardEffectRegistry.gd` is the battle composition root for
handlers. Its fixed registrations select implementations such as
`AmbushCardEffect`, `HealOnStackCardEffect` and `SplitLaneDamageCardEffect`.
Handlers declare their narrow constructor dependencies and register ordered event
subscriptions, validated commands or stat modifiers. The registry retains them for
one table's lifetime; event/task recipients are weak references. Stat callbacks
must not retain their owning stat service and form a reference cycle.

A new card using an existing mechanic needs only Resource configuration. A new
mechanic needs a handler and registry entry, plus a focused behavior test. Do not
check a card's name, numeric ID or world key to decide its behavior. A configured
summon/target ID is content data, not an implementation switch.

The resolution service supplies generic events. For example `StackState` adds a
stack and emits `stack_added`; a separate configured observer decides whether to
heal. Generic stack code knows nothing about Turnip Seeds. Battlefield effects
apply to both sides; friendly effects query only their owner's sources.

Spell effects execute in Resource array order. Targeted effects share a target;
legal choices are the intersection of their target sets. Untargeted effects such
as drawing compose with them. Different targets in a single spell need an explicit
staged-choice mechanic rather than ambiguous implicit targeting.

Simple keyword effects are interpreted by shared legality/lifecycle services; they
do not require empty handler classes. Unimplemented reserved enum values retain
stable IDs but are hidden from the Inspector and rejected by validation.

The AI evaluates effect kinds and configuration. It does not maintain a second
card-name behavior table. UI status/targeting reads the same catalog and match.

Axe removes Shield from the enemy unit before Shield would absorb an eligible
combat hit from the equipped creature. Ladder draws at the end of its owner’s
turn if the turn had no combat HP damage. Spell damage and fully absorbed hits
do not stop Ladder. The match saves the turn of the last combat HP damage so
the check also works when resuming a battle.

## Trigger an independent output

Instance `Scenes/Interactions/TriggerArea.tscn` and edit its shape, required group and
minimum count. It emits `condition_changed(bool)` for qualifying bodies or areas.
It does not know about doors, rewards or quests.

A separate `FlagOutput` node references the area, a flag key and optional latch.
It writes only to FlagManager; full-game saves own persistence. Initial synchronization
waits for physics participants so stale non-latched flags are cleared on scene entry.
A `FlagVisibility` binding reads the flag and makes the gate and its collision follow
the configured visibility. Several outputs or doors
can connect to the same condition without changing the sensor. Use distinct flag
keys for independent scene instances.

`TriggerWeight.tscn` supplies a monitorable prop area separately from movement
collision. This also supports placed objects appearing after entering a zone.
The Meadow pressure plate wires these reusable pieces in its saved scene. No puzzle
reward class or map-specific puzzle manager remains.

## Validation

`effect_composition_test.gd` assigns mechanics to unrelated custom cards and combines
damage with drawing. Native recorded traces preserve rules outcomes and ordering;
test-only adapters translate retired command names and old slot annotations. Their
presentation wording is not an engine contract. The Crate view baseline now includes
its configured Expendable status, previously omitted by identity-based presentation.

`TriggerArea.tscn` tests occupancy counts, independent areas, latching, flag
restoration and a door consuming the flag. Encounter tests cover defeat, fleeing,
reward rollback, save/resume and one-shot completion. Full-save tests reject malformed
loads before replacing the current session.
