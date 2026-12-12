# Current architecture boundaries

The project uses native 2D overworld scenes and a separate 3D Battle board. The active
rules remain 20-card, resource-free Standard battles with non-destructive world
card impressions. The older audit is a historical report; `AGENTS.md` governs changes.

- `Resources/Cards/library.tres` references the 79 active `CardResource` assets.
  They own printed fields, sprite Resources and configured `CardEffect` arrays.
  JSON is an export for artwork tools. Runtime HP, ownership and stacks are separate.
- `CardCatalog` validates shared content, `CardData` converts boundary snapshots,
  and `CardAssets` caches artwork. Visual, collision, interaction and trigger-weight
  components compose physical source scenes. Maps own their saved geometry.
- `Scripts/Battle/Effects` contains mechanic handlers with narrow dependencies.
  The former content-batch modules, including `TownTriggers`, are removed. Stack
  mutation emits events; configured observers react. AI uses effect capabilities.
- `TriggerArea` emits an occupancy condition. `FlagOutput` writes a flag, and
  `FlagVisibility` independently reads it. There is no Puzzles subsystem or special
  pressure-plate reward class. A door's safety area prevents closing through a
  player; it cannot unlock an already closed door.
- `FlagManager` owns keyed story flags. Quest definition Resources remain immutable;
  runtime quest progress and dialogue state are distinct domains. Regional data
  configures delivery requests and renewable sources, without bespoke puzzle logic.
- The card collection owns carried cards. The current free-stock shop grants through
  its transaction. There is no separate item inventory, shop collection, party,
  equipment progression or RPG combat adapter. Player progression is identity/XP.
- `BattleEncounterResource` supplies encounter content. `BattleManager` coordinates
  exploration and rewards; the native session owns rules. `GameStateManager` saves
  all current domains and the active encounter as one validated snapshot.
- Compact Collection, Quests and Settings replace the old menu. Their reusable
  widgets live under `Scripts/UI`; their maintained tests live under `Tests/UI`.
  TrainingTable and the old standalone deck-builder screen are removed.

Full-save loads preflight their candidate before replacing live state. Rewards,
XP and completion flags commit or roll back together. Rejected commands do not
rebuild the world. Tests cover malformed loads, failed persistence, source identity,
scene isolation, trigger/door behavior, custom effect assignment and composition,
recorded card outcomes, AI queries, seeded matches and rendered interactions.

See [effect and trigger authoring](card-effects.md), [content authoring](content-authoring.md)
and [editing zones](world/editing-zones.md). Native standalone match-save APIs
remain for independent session tooling and tests. Numbered saves use the full-game snapshot.

World sprite configuration and reusable movement policies are described in
[world sprite authoring](world-sprites.md). `ConversationStation` and its content switch are
removed; the empty chest is scenery and the rival uses its encounter component.
