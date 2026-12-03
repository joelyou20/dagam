# Architecture refactor implementation

This implements the [December code audit](code-audit.md) while preserving the current
20-card, resource-free battle rules and non-destructive card impressions. The audit
is retained as a dated explanation of the problems; this file describes the new code.

## Content and class boundaries

- `Resources/Cards/library.tres` references 79 individual `CardResource` assets.
  Battle rules, world sources and rewards use those same Resources. JSON is exported
  for artwork tools, not imported over Godot edits. See [card authoring](content-authoring.md).
- `CardCatalog` validates/indexes shared assets; `CardData` handles boundary conversion.
  The former separate card/world-item definition classes are removed. Mutable state
  remains separate. Animated sprites own their AtlasTexture regions.
- `Scenes/World/AlchemyItem.tscn` composes reusable sensor, visual and collision
  components. `InteractionCharge.tscn` owns charge feedback. Held-item textures bind
  on item changes; atlas policy is no longer duplicated in each consumer.
- `CardAssets` owns card artwork loading/cache independently of Button classes.
- `AlchemyManager` coordinates collection operations; `CollectionValidation`,
  `StorySnapshot`, typed content, `WorldActivities`, and scene-scoped query/reconcile
  classes own distinct responsibilities. Its facade remains for existing callers.
- Quest definition assets are not mutated. `QuestProgress` owns status; the manager
  exposes runtime views and loads definitions by stable ID. New dialogue actions and
  quest conditions can use `quest_id`, without extending the original enum adapter.
- Region Resources declare typed delivery/puzzle/reward definitions and the delivery
  quest. Saved 2D scenes own terrain, props, boundaries and spawn markers. Generic world progress stores keyed flags,
  rather than fields for one Meadow story.

## Saves and rewards

`AtomicSaveFile` stages, flushes and rereads a snapshot before replacing the previous
file. `GameSnapshotValidator` validates all domains, cross-field values and the scene
candidate before live interactions close. Load returns a result and checks delegated
restoration; full-snapshot application does not write separate subsystem side files.

Quest completion and all rewards run inside one result-bearing transaction. The
collection snapshot includes story status, flags and player progression, so payment,
card grants, XP and completion commit or roll back together. Reward failure propagates.
Repeated or rejected commands do not emit a full-world restoration event.

Scene transitions retain their loading guard through fades and publish an explicit
completion signal. The committed tree owns its actors; the loader releases the packed
asset before awaiting presentation. Concurrent scene requests serialize. Save restoration commits after old actors leave
the tree and before new actors enter, so fade-out updates cannot mutate the candidate.

## World isolation and lifecycle

- Persistent natural object IDs include scene identity; spatial services query the
  requested scene. One scene's pressure plate cannot satisfy another's puzzle.
- `SceneWorldQuery` receives explicit records/definitions/scene context; `WorldGrid`
  remains the application facade over shared geometry conventions. No speculative
  spatial index was introduced.
- Alchemy actors reconcile by ID. Unaffected actors retain their
  identity instead of being freed during every refresh. Failed commands restore state
  silently, so they do not invalidate the whole scene tree.
- Shared runtime code no longer removes scenery by display-name prefixes. The old
  generated props were removed at their authoring source.
- Native 2D movement uses painted walkability and saved collision geometry. The
  retired 3D fall controller is removed. See [editing levels](world/editing-levels.md).
- Expired daily simulation records and rolls are compacted. Permanent sources/study,
  placed objects, discoveries and owned cards retain separate durable records.
- World actions have validated types/IDs and explicit deterministic precedence.

## Battle rules and presentation

The engine now has explicit named hooks with checked ordering/registration. Item
packs register behavior handlers rather than replacing core global functions. The
roster derives from the catalog; declared behavior names replace numeric-ID effect
switches. Unknown behavior fails validation, while another ID can reuse a supported
behavior. The native GDScript engine is the runtime authority.

Battle loads validate UIDs, ownership, zones, slots, nested Gear and pending references.
The candidate must produce a valid view before replacing the live session. A rejected
load leaves the previous match usable. Native session validation rejects invalid candidates before replacing the match.

Targeting owns selection snapshots and emits commands. Target cues, reactions,
inspection, transient effects and active-ability controls have explicit dependencies
and signals, rather than unrestricted access to a controller host. Revisions invalidate
stale picker callbacks; transient effects cancel on disposal. The obsolete destruction
fallback was removed; the 3D stage retains its visual ownership.

## Tooling and authoring ownership

See [tooling](tooling.md). PR revisions no longer duplicate the whole suite on branch
push, and superseded runs are cancelled. Every Godot test has an isolated profile,
timeout and error-output check. The native matrix imports and evaluates the GDScript battle services
on each supported OS.

Generators declare and validate all outputs, including keyword metadata and typed
content. `Generated/MeadowBase.tscn` is generated; its inherited `MeadowTest.tscn` is
hand-authored. New maintained GDScript paths are discovered automatically; the old
Hex tests now receive lint as well as formatting, with the same assertions retained.

## Audit coverage

| Audit entries | Implementation |
| --- | --- |
| A01–A03 | Complete save candidates, atomic reward transactions, transactional battle load |
| A04–A05 | Scene-scoped puzzles and configurable recovery |
| A06–A11 | Typed catalog/visuals/components, narrow services, generic progress and isolated quest state |
| A12–A15 | Isolated presentation, explicit rule hooks, catalog behavior contracts, checked startup |
| A16–A18 | Scoped events/reconciliation, explicit authored ownership and history policy |
| A19–A23 | CI scheduling, generator ownership/drift, lint/native coverage, stale/dead path cleanup |

These are incremental boundaries, not a claim of zero remaining debt. The original
RPG enum/dialog adapters and archived rule modules still exist for currently referenced
content/tests. Large legacy implementations are not rewritten solely for line count.
Further extraction should follow actual feature changes and measured needs, under
[AGENTS.md](../AGENTS.md), without creating a parallel authoring source or framework.

## Removed farming and action coupling

Farming services, crop Resources, renderers, actions, terrain metadata and save state
are removed. Generic world sources only study the configured card; they never inspect
crop identity. Food recovery receives a CardResource and consume callback. World-card
actions receive explicit target state and narrow callbacks through WorldCardUseContext.
The registry composes those dependencies at the application boundary. A common
`execute` method is the action contract; it is not a Godot lifecycle callback.
