> Historical audit snapshot. Several named files below have since been deleted.
> The current cleanup and boundaries are documented in [card-effects.md](card-effects.md)
> and [hex-maintenance.md](hex-maintenance.md). Do not restore retired systems from this report.

# Code and architecture audit

> Implementation follow-up: [refactor status and ownership](refactor-status.md).
> The findings below describe the audited baseline, not the refactored branch.

Reviewed 2 December 2026. Final baseline: `40223c2320e8f5b9e0be06a839b6db5d301ea530`
(`develop`, including PR44). Initial parallel inspection used `954adac`; the
non-destructive Alchemy changes were then incorporated and affected references
rechecked. This is a source audit with two focused reproductions, not an exhaustive
playtest, performance benchmark, native-code security review or a claim that every
listed risk currently causes visible failure.

**Conclusion:** the prototype has useful features and some good Resource-based
composition, but its boundaries are inconsistent. Several managers own unrelated
responsibilities, domain classes reach through global services, and some classes
were split into files without isolating their dependencies. Reusable card/item/sprite
definitions need a deliberate authoring model. These are substantive design issues,
not whitespace problems.

This change documents debt and adds [mandatory Codex guidance](../AGENTS.md).
It does **not** implement the runtime refactors below. Confirmed behavior, inferred
failure paths and future scaling risks are identified separately.

## Fix first: correctness and data integrity

### A01 — Full-game save/load is not a safe transaction

**High; confirmed control-flow defect; failure-path risk.**
[GameStateManager](../Scripts/Managers/GameStateManager.gd#L28) opens the destination
with `WRITE`, truncating the prior save before the replacement is known to succeed.
Its load method closes the current battle/shop/menu before checking file existence,
then assumes both `FileAccess.open()` and decoded data are usable. Subsystem load
results are ignored, so a rejected Alchemy or Hex load can leave other systems
restored from a different snapshot.

Use a validated candidate snapshot and an atomic temp-write/replace. Validate all
subsystem candidates before swapping live state; return a result and preserve the
previous world/session on rejection. Regression cases: missing/unreadable/truncated
save, valid envelope with invalid subsystem, and failed write.

### A02 — Reward failure can leave completion recorded or payment consumed

**High; confirmed control-flow defect.**
[QuestManager.complete_quest](../Scripts/Managers/QuestManager.gd#L16) records
completion before applying individual void rewards.
[QuestReward.Cards](../Scripts/Quests/Rewards/QuestReward.Cards.gd#L6) discards the
transaction result. A failed card-save write can roll back the grant while leaving
the quest completed. Similarly, [OnceReward](../Scripts/Quests/OnceReward.gd#L11),
[ItemDelivery](../Scripts/Quests/ItemDelivery.gd#L19), and
[PressurePlateReward](../Scripts/Puzzles/PressurePlateReward.gd#L18) ignore a failed
`reward.grant()` after changing flags or spending cards. The latter is an invalid
reward-definition failure path, not a claim that valid delivery resources currently
lose rewards on every disk failure.

Completion, payment and all grants need one result-bearing transaction. Propagate
failure and roll back all involved domains, or explicitly persist a retryable pending
reward. Test an invalid reward resource and a persistence failure after payment.

### A03 — A malformed battle load can replace the working session

**High; reproduced with the source JS engine in Node.**
[bridge.js validation](../Resources/Hex/Engine/bridge.js#L235) checks saved cards for
a known definition ID and nonempty UID, but not owner, slot or UID uniqueness.
[Load](../Resources/Hex/Engine/bridge.js#L294) commits the candidate before its view
is produced. A known creature moved from deck to board with `owner: 99` passes
validation; load throws while calculating stats, and a subsequent `view` throws too.
Duplicate card UIDs are also accepted. This is a local state-corruption robustness
issue, not a demonstrated remote exploit.

Validate nested state and invariants on a candidate, including owner/zone/slot,
unique instance IDs, Gear and pending references. Build the initial view successfully
before replacing the prior game. Regressions must show failed loads leave the old
session playable, not merely that an error string was returned.

### A04 — Pressure puzzles can use another scene's objects

**High for multi-scene expansion; reproduced headlessly in Godot.**
[PressurePlateReward.pressed](../Scripts/Puzzles/PressurePlateReward.gd#L25) finds
plates by coordinates, then requires the weight to share the *plate's* scene. It
never checks that the plate belongs to the puzzle's scene. With only a pressed
plate/weight at the matching coordinates in `res://OtherScene.tscn`, `pressed()`
returns `true` for the current puzzle.

Pass region/scene identity into puzzle queries. Test two scenes with overlapping
coordinates and distinct completion IDs.

### A05 — Movement recovery assumes the Meadow's vertical layout

**Medium; confirmed reuse defect under a below-origin scene.**
[PlayerMovement](../Scripts/Player/PlayerMovement.gd#L146) only records safe positions
above `-0.1`; its recovery method treats `y <= -2` as a fall and has a fixed Meadow
fallback position. A valid basement, cave or lower town cannot reuse that behavior
safely.

Move kill bounds and checkpoint/recovery policy into region configuration. Validate
recovery against the destination scene and reset cached safe positions on transitions.

## Class isolation, SOLID and reusable content

### A06 — AlchemyManager is a service locator and multi-domain owner

**Medium; confirmed design debt.**
[AlchemyManager](../Scripts/Managers/AlchemyManager.gd#L14) owns catalog dictionaries,
ledger, decks, farming, progress, random rolls, persistence, sprite construction,
story dispatch and quest reconciliation. A new town currently requires changes to
shared [WorldProgress](../Scripts/World/WorldProgress.gd#L5) flags and concrete
`FARM_CARROTS` reconciliation, not just authored town content.

Separate catalog/asset access, collection commands, persistence coordination and
world progression. Keep the autoload as a narrow application entry point during
incremental extraction. Content resources own quest/puzzle/rival identities; the
shared progress model stores their stable IDs. Moving all these methods into
another large class would not fix the responsibility problem.

### A07 — Cards and items have no typed, protected definition boundary

**Medium; confirmed authoring and encapsulation debt.**
[Catalog loading](../Scripts/Managers/AlchemyManager.gd#L35) inserts JSON dictionaries
into public mutable maps without validating the catalog schema. `card_for_item()`
returns the same dictionary, so consumers can change a shared definition. Reusable
world/card metadata has no Godot-inspectable `CardDefinition`/`WorldItemDefinition`
contract. This is different from mutable battle instances, which should remain
separate from definitions.

Introduce typed definition Resources behind a catalog API. Pick **one** authoring
source; export the JS/Python representation deterministically or import a validated
external schema. Do not hand-maintain `.tres` and JSON versions independently.
Validate IDs, required references, defaults and supported effects at that boundary.

### A08 — Sprite construction is duplicated and sits on a hot update path

**Medium; confirmed repeated work, unbenchmarked performance impact.**
[AlchemyManager.sprite](../Scripts/Managers/AlchemyManager.gd#L199) creates a new
`AtlasTexture` with a hardcoded four-column layout.
[MeadowSprite](../Scripts/World/MeadowSprite.gd#L8) repeats layout/trim/scale policy.
[PlayerAnimation](../Scripts/Player/PlayerAnimation.gd#L68) calls `sprite()` and reads
image bounds repeatedly while carrying an item. Changing an atlas or a pivot means
coordinating several implementations.

Author shared `SpriteDefinition` Resources with texture/region, trim bounds, pivot
and intended dimensions. Bind held visuals when the held item changes. Share
immutable assets; duplicate mutable animation regions where required:
[Butterfly](../Scripts/Wildlife/Butterfly.gd#L7) changes its texture region.
Do not naively cache one mutable `AtlasTexture` for every actor.

### A09 — Reusable world actors are assembled by one oversized component

**Medium; confirmed responsibility and scene-reuse debt.**
[AlchemyItem._ready](../Scripts/Alchemy/AlchemyItem.gd#L19) constructs its interaction
area, graphics and collider geometry. The same class lazily creates its prompt
viewport and handles charge feedback, stamina response, crop routing and
transformation animation. Reusing or
customizing one part requires understanding the whole class and global manager.

Use a reusable actor `PackedScene` with explicit visual, collision and interaction
components configured by an item definition. Let the domain command decide the
outcome and a presentation component render it. Avoid a subclass for every item
that only changes data; reserve subclasses/components for genuinely distinct behavior.

### A10 — Several exported Resources lack usable interface constraints

**Medium; confirmed authoring contract gap.**
[WorldRegion](../Scripts/World/WorldRegion.gd#L2) exports delivery, puzzle and reward
as plain `Resource`; consumers assume `.complete()`, `.claim()` and related fields.
The editor accepts assignments that do not satisfy those expectations. Registries
also load `.tres` entries without explicit type/ambiguity validation.

Give these fields concrete custom Resource types or small shared base contracts.
Validate entries at registration. For
[CardActionRegistry](../Scripts/World/CardActions/CardActionRegistry.gd#L5), define
explicit precedence and reject ambiguous handlers instead of using directory order
as implicit gameplay priority.

### A11 — Cached quest definitions contain mutable runtime progress

**Medium; confirmed isolation debt, not a claim that every load is currently wrong.**
[QuestResource.state](../Scripts/Quests/QuestResource.gd#L15) is changed on the cached
Resource returned by `load()`. [QuestManager](../Scripts/Managers/QuestManager.gd#L31)
keeps `initial_states` and restores them to compensate. Definitions can therefore
carry progress between consumers/sessions unless every path resets them correctly.

Keep quest definitions immutable and store status/objective progress in separate
runtime records. Preserve the useful typed composition of requirements, objectives
and rewards. Test two independent runtime progress stores referencing one definition.

### A12 — Battle helpers are separated physically, not isolated logically

**Medium; confirmed dependency/design debt.**
[HexBattleController](../Scripts/Hex/HexBattleController.gd) is 1,194 lines.
[HexBattleTargeting](../Scripts/Hex/HexBattleTargeting.gd#L7) and
[HexBattleEffects](../Scripts/Hex/HexBattleEffects.gd#L50) take a generic host and read
or mutate its fields and private methods. A renderer's asset API also lives on
[HexCardUI](../Scripts/Hex/HexCardUI.gd#L13), a Button class with a static cache.
These modules cannot be used or tested independently through narrow contracts.

Extract cohesive targeting/effects/presentation collaborators with explicit inputs,
outputs and lifecycle methods; move shared artwork access to an asset/catalog service.
Do not simply pass the entire controller into more helper files. Preserve the existing
JS-rule/Godot-presentation boundary.

### A13 — Card effects extend global functions through ordered monkey-patches

**Medium; confirmed open/closed and dependency debt.**
[alchemy-training.js](../Resources/Hex/Engine/alchemy-training.js#L8),
[item-expansion.js](../Resources/Hex/Engine/item-expansion.js#L59) and
[shore-expansion.js](../Resources/Hex/Engine/shore-expansion.js#L69) capture and replace
shared rule functions. Their behavior depends on module installation order in
[HexSession](../Scripts/Hex/HexSession.gd#L29).

Introduce explicit effect-handler registration and ordered rule hooks. Shared
resolution/state-transition code should not be rewrapped by each new content batch.
Migrate effect families incrementally while keeping existing battle regressions.

### A14 — Catalog entries alone do not make a card playable

**Medium; confirmed extensibility defect.**
[alchemy-training.js](../Resources/Hex/Engine/alchemy-training.js#L5) hardcodes the
79 supported item IDs; later filters/deck checks use that list. Expansions dispatch
on numeric IDs. A valid new catalog entry can be silently excluded from battles
until additional code is changed.

Derive the supported roster from validated definitions. Validate that each playable
card's effect references registered handlers. Keep starter/enemy deck lists in
validated data. Bespoke effects still need implementations, but unsupported content
should fail authoring validation rather than silently disappear.

### A15 — Engine initialization ignores module evaluation failures

**Medium; confirmed unchecked failure path.**
[HexSession.initialize](../Scripts/Hex/HexSession.gd#L30) checks the base bundle and
final install result but ignores expansion evaluation results and dereferences the
parsed catalog without a schema check. A broken expansion can leave partial global
registrations and produce a secondary error later.

Check each stage, include its file in the failure, and discard the incomplete runtime.
Test malformed/missing module and catalog inputs at the adapter boundary.

## Scene ownership and long-term world state

### A16 — Rejected commands can recreate all world actors

**Medium; confirmed lifecycle hazard and scaling risk.**
[AlchemyManager.transact](../Scripts/Managers/AlchemyManager.gd#L290) copies the full
snapshot and calls `load_collection(previous, false)` on rejection. That load emits
`state_restored`, even for a command that did not change anything.
[AlchemyMeadow.refresh](../Scripts/Alchemy/AlchemyMeadow.gd#L24) deletes every child,
reparses placement JSON and respawns actors. Cached node/dictionary references can
become invalid after an unrelated rejected action. Entire-snapshot writes also grow
with the save. This pattern has already complicated regression fixtures.

Validate commands before mutation, separate rollback from load notifications, and
emit scoped committed changes. Reconcile actors by ID. Benchmark before replacing
storage; a database is not required to fix the event/ownership problem.

### A17 — Shared world code deletes authored nodes by display-name prefix

**Medium; confirmed reuse defect.**
[AlchemyMeadow._ready](../Scripts/Alchemy/AlchemyMeadow.gd#L11) deletes siblings named
`Tree*`, `Rock*` or `SupplyCrate`. Adding it to a hand-built scene can remove unrelated
scenery. The same component registers global ledger state during view refresh.

Move migration cleanup to authoring tools, remove obsolete nodes explicitly, and
make actor ownership/registration explicit. Use stable IDs/components rather than
presentation names.

### A18 — World identity, query scope and retained history need a design

**Medium; confirmed structural debt; scale impact is a risk, not a measured slowdown.**
[WorldGrid](../Scripts/World/WorldGrid.gd#L90) scans the global ledger and scene-tree
obstacles for occupancy. [Natural IDs](../Scripts/World/WorldProgress.gd#L17) use
placement IDs plus day, without a region namespace; the same placement ID reused in
a second scene can alias the first. Sleeping marks old spawns spent and daily IDs/
wildlife roll records accumulate indefinitely.

Namespace IDs, scope world-query services by scene/region, and define which records
must survive versus which can be compacted. Retain card ownership, study/completion
history and active placed objects. Add a spatial index only when measurements justify it.

## Tooling, coverage and documentation

### A19 — CI runs the same expensive validation twice for PR pushes

**Medium; confirmed configuration issue.**
[Workflow triggers](../.github/workflows/hex.yml#L3) include both all branch pushes
and pull requests, with no concurrency policy. A PR update runs two complete native
matrices/test suites. This creates unnecessary macOS demand; it does not prove that
all GitHub capacity failures are caused by this repository.

Use integration-branch push checks plus PR checks and cancel superseded revisions.
Keep required check names unambiguous.

### A20 — An editable scene has competing authoring owners

**Medium; confirmed workflow/authoring mismatch.**
[build_meadow_scene.py](../tools/terrain/build_meadow_scene.py#L1) describes an editable
scene, while [CI](../.github/workflows/hex.yml#L79) regenerates MeadowTest and requires
it to match exactly. Godot-only edits to that generated scene will fail CI. This does
not apply to the separate hand-editable `TerrainPainting.tscn` added in PR43.

Document ownership and split generated base scenes from inherited/composed authored
scenes. Avoid forcing scene designers to reverse-engineer manual edits into Python.

### A21 — Generated keyword metadata is outside drift validation

**Medium; confirmed CI coverage gap.**
[build_item_cards.py](../tools/cards/build_item_cards.py#L128) writes
`Resources/Hex/item_keyword_regions.json`; [CI](../.github/workflows/hex.yml#L26)
checks only generated `IT-*.hextex` art afterward. A stale regions file can be repaired
inside CI without failing, while the committed metadata remains wrong.

Declare/check every generator output, including sidecars. Test that a deliberately
stale metadata file makes drift validation fail.

### A22 — Lint and platform validation claims exceed actual scope

**Medium/low; verified coverage gaps, not observed platform crashes.**
[check_code_style.py](../tools/check_code_style.py#L90) discovers `Tests/Hex` for
spacing but omits it from the linter's `GDSCRIPT` list. Other coverage relies on a
manual allowlist. [Native CI](../.github/workflows/hex.yml#L46) compiles Windows/macOS
artifacts, while extension-load/gameplay checks run on Linux only.

Discover maintained roots with explicit exclusions, and test at least extension
loading/evaluation on every supported OS. Keep full gameplay suites where practical.
Do not describe compile-only jobs as cross-platform gameplay validation.

### A23 — Historical guidance and dead branches obscure current intent

**Low; confirmed maintenance debt.**
[HexBattleEffects](../Scripts/Hex/HexBattleEffects.gd#L59) skips `destroy`/`return`
events before a later branch handles those same events. That fallback is unreachable;
the 3D stage has its own path, so this is **not** evidence the current animation is
missing. README/current guides also retain stale roster/menu descriptions, while
`docs/hex-maintenance.md` historically mandated legacy preservation.

Remove unreachable behavior when touching that path, identify a single owner for
visual effects and retire stale requirements explicitly. The maintenance guide is
marked historical by this documentation change. Existing legacy files are not a
requirement to keep adding compatibility layers.

## SOLID assessment

| Principle | Concrete shortfall | Intended correction |
| --- | --- | --- |
| Single responsibility | AlchemyManager and AlchemyItem combine persistence, visuals and domain concerns; battle controller spans many interactions | Cohesive domain services and actor/presentation components |
| Open/closed | Numeric card switches and global wrappers; adding town content edits generic progress | Validated definitions, effect hooks and content resources |
| Liskov substitution | Several extension points have no explicit result/lifecycle contract; not every risk is a demonstrated subtype violation | Specify base contracts and test interchangeable implementations; do not claim inheritance alone proves substitutability |
| Interface segregation | Helpers receive a complete generic controller; WorldRegion exposes untyped Resources | Narrow contracts, typed fields and explicit context objects |
| Dependency inversion | World math/actions reach into autoloads, current scene and UI; a Button owns shared asset loading | Inject small query/command services at composition boundaries |

SOLID is a way to reduce the number of assumptions a change must touch, not a mandate
for a service container, an interface per class or an inheritance tree per item.

## Proposed ownership and Resource model

This is a target for incremental work, not a description of classes already implemented.

| Responsibility | Authored definition | Runtime owner / consumer |
| --- | --- | --- |
| Card rules and identity | `CardDefinition` with stable ID, stats/type, keywords and effect references | Battle engine creates instances with UID/owner/HP/stacks; catalog adapter exports definitions |
| Card prints/presentation | `CardPresentation` or visual-definition Resource keyed to the rules ID | Asset service supplies hand, collection, board and preview widgets |
| World object | `WorldItemDefinition` referencing card, visuals, collision/footprint and behaviors | Actor scene composes components; world state tracks individual source IDs/study state |
| Sprite appearance | `SpriteDefinition` referencing `Texture2D`/`AtlasTexture`/`SpriteFrames`, region, pivot and dimensions | Actor renderer; per-instance copies only for mutated regions/materials |
| Region | Typed region definition, placements, bounds and checkpoint policy | Scene-scoped world/query service |
| Quest | Immutable quest definition composing objectives/rewards | Progress records and a transactional completion service |
| Wildlife/crops/actions | Existing typed definitions, refined contracts and validated registries | Specialized behavior with explicitly supplied context |

Built-in `AtlasTexture`, `SpriteFrames`, `PackedScene` and custom Resources are already
Resources; their existence is not the issue. Their authoring ownership, reuse and
mutation contracts are. A flat sprite does not need a new behavior subclass. Transient
bridge payloads do not need to be saved as `.tres` files. Reusable Godot content should
be inspectable and validated without creating duplicate handwritten JS/JSON data.

## Recommended sequence

1. Fix full-save/battle-load validation and reward atomicity, with failure regressions.
2. Fix scene-scoped puzzle queries and configurable movement recovery.
3. Establish definition/instance contracts; introduce the catalog and sprite-definition
   boundary on one representative card/object before migrating the roster.
4. Separate world queries/commands from presentation and replace broad actor rebuilds.
5. Migrate effect families and battle UI collaborators to explicit registries/contracts.
6. Clarify generated-scene ownership and close the CI coverage gaps.
7. Remove obsolete branches/docs/compatibility in bounded passes and measure long-save
   performance before choosing indexing or a different persistence backend.

## Existing practices worth preserving

- Quest requirements/objectives/rewards composed as typed Resources.
- Species definitions and distinct wildlife behavior classes instead of a giant switch.
- Resource-configured world actions and crop definitions.
- JS battle-rule ownership with a structured Godot adapter.
- Atomic Alchemy temp-file replacement and rollback intent, while correcting its scope
  and event behavior.
- Fresh save directories, deterministic RNG and meaningful world/UI regressions.
- The AST-safe formatter with one blank line between functions and readable blocks.

## Validation of this audit change

Source references were checked against the final baseline. Focused scratch reproductions
confirmed cross-scene pressure activation and malformed battle-load session poisoning;
no reproduction was committed as a runtime fix. Link/file existence and whitespace were
checked for the documentation. No gameplay or architecture refactor is included, so the
full game suite was not rerun for this documentation-only change.
