# Coding and architecture rules

These instructions apply to the whole repository. Read this file before every
change, plus any more specific `AGENTS.md` in the affected directories. The latest
user request takes precedence over historical documentation and existing code.
Existing code is evidence of current behavior, not permission to repeat its flaws.

## Before editing

- The repository-root `AGENTS.md` is the canonical project instruction file.
  Read it from the branch being changed. Keep instruction changes in source control
  and verify the reviewed branch contains the same file. Avoid maintaining a
  separate, drifting copy of these rules.

- Trace the active path from scene/input through the owning system to persistence
  and presentation. Identify who owns the data and who is allowed to change it.
- Read nearby Resources, scenes, base classes and tests before adding a parallel
  implementation. Check the current branch and preserve unrelated edits.
- See [the code audit](docs/code-audit.md) for known debt and the proposed boundaries.
  Its findings are a dated snapshot, not additional gameplay requirements.
- Separate gameplay decisions from implementation choices. Do not reintroduce
  retired mechanics or invent restrictions to make implementation easier.
- Fix the requested slice. Do not combine feature work with a repository-wide
  rewrite, a new framework, or speculative abstractions.

## Class isolation and SOLID

- **Single responsibility:** each class owns one coherent reason to change.
  Managers coordinate services; they must not also build sprites/UI, implement
  content-specific quests, run unrelated simulations and serialize everything.
- **Open/closed:** add content through Resources, registries and small behavior
  implementations. Do not extend a central item/card/species switch for every
  new object. Reuse a configurable behavior when the behavior is actually shared.
- **Liskov substitution:** subclasses honor the base method's inputs, results,
  side effects and lifecycle. Do not add hidden scene-tree or singleton requirements
  that make a subclass unusable through the base contract.
- **Interface segregation:** give callers only the methods and data they need.
  Avoid passing an entire controller/manager so helpers can mutate arbitrary fields
  or call its private methods. Use small collaborators or explicit context objects.
- **Dependency inversion:** domain rules depend on explicit inputs/contracts, not
  UI controls, concrete autoloads, global scene paths or the Meadow test scene.
  **New is glue.** Create and wire collaborators at the scene or application
  composition boundary. Inject typed data or the smallest useful callable or
  interface. Do not pass complete managers or controllers to another method as
  a bundle of dependencies. Autoloads can coordinate their own application
  responsibilities and wire narrow dependencies into gameplay logic.
- Prefer composition for interchangeable abilities, actions, visuals and sensors.
  Use inheritance for a genuine shared contract, as with quest actions and world sprites
  movement policies. Do not create a class/interface per data value merely to claim SOLID.
- Keep world object records separate from owned card copies. `WorldObjectState`
  tracks placement and study. `CardCollectionState` tracks copies and counts.
  Actions that affect both go through an `CardManager` transaction.
- Keep mutation behind the owning system's command methods. UI and render helpers
  read snapshots/view models and emit intent; they do not edit the card collection, battle
  state, another controller's selection state or cached Resources directly.
- Document meaningful contracts with types, names and short comments: ownership,
  coordinate space, failure result, lifecycle and event timing. Avoid boolean or
  string modes that secretly turn a method into several unrelated operations.

## Reusable Godot content and Resources

- Reusable authored objects must have reusable Resources, not just entries in
  a manager's dictionary and hardcoded construction inside a UI class.
- Prefer typed custom `Resource` classes and saved `.tres` files for content
  edited/reused in Godot. Use `PackedScene` for reusable node hierarchies, including
  visuals, collision and interaction components. Keep scene-specific placements
  separate from the object Resource.
- `CardResource` is the authored content model, following the original name,
  description and icon Resource design. Each card owns its battle fields and world
  presentation settings. Reference that same `.tres` asset from world scenes,
  rewards and actions; do not introduce a parallel item Resource or copied list.
- `Resources/Cards/library.tres` is authoritative. JSON for Python artwork tools is
  exported from Resources by `tools/content/export_catalog.gd`. Never reverse this
  direction or silently overwrite Inspector edits with an importer.
- Keep instance HP, stacks, quantities, study state and positions outside shared
  card assets. World actions receive a typed card, explicit target/read state and
  narrow command callbacks, not an unrestricted manager/controller reference.
- Compose spawn triggers, spawn placement, actor visuals, and movement independently.
  The reusable spawner resolves chance and placement. A spawn condition describes
  timing or eligibility, such as a daily visit, a source action, or an approach.
  The calling feature owns instantiation and persistence. Keep the shared spawner
  usable for events and actors of any kind.
- Reuse Inspector-configurable world sprite AI under `Scripts/AI/WorldSprite`.
  Name policies for their behaviour, such as `RandomPatrolAI` and
  `FleeOnApproachAI`. Configure patrol radius, speed, pauses, and detection in
  Resources. Keep position, facing, timers, destinations, and RNG on each actor.
- Assign world actions in the card Resource’s World → Card Actions array.
  The array order breaks ties when multiple actions can run. Keep
  `can_execute(context)` side-effect-free and change state only in
  `execute(context)`.
- Farming is retired. Do not add crop checks to generic sources or reintroduce
  tilling, planting, crop state or farm-specific save fields.
- Use one authoritative content model. The battle engine and Python asset tools may
  consume deterministic exports of Godot Resources or a deliberately chosen
  validated external schema. Do not maintain independent handwritten card lists
  in `.tres`, JSON, JavaScript, tests and generators. Resource adoption must include
  an explicit import/export boundary rather than another competing source of truth.
- Treat loaded Resources as immutable shared assets. Godot caches them.
  Keep HP, stacks, ownership, quest completion, positions and inventory quantities
  in per-instance runtime state keyed by stable IDs. If a Resource intentionally
  holds per-instance state, explicitly duplicate it or use scene-local ownership;
  do not mutate an asset shared by multiple actors.
- Existing `QuestResource` composition and
  `CardAction` implementations are useful patterns. Improve their contracts
  where necessary; do not copy their incidental global dependencies.
- Validate Resources and registries: unique IDs, correct resource type, required
  references, supported behaviors and valid ranges. Report a broken Resource
  clearly instead of substituting unrelated content or silently skipping it.
- Cache reusable visual assets in an asset/catalog service, not a Button class.
  Do not repeatedly decode files or recreate GPU textures for unchanged content.
  Never mutate a cached texture/material to customize one instance globally.

## State, saves and transactions

- Declare one authoritative owner for each state domain. Derived counts, views and
  lookup tables are computed or updated by that owner, not independently writable.
- Validate untrusted/serialized input completely before changing live state:
  shape, types, finite numbers, IDs, references and cross-field invariants. A valid
  card ID alone does not make a valid runtime card instance.
- Commands that can fail return a consistent, checked result. Do not ignore results
  from persistence, grants, payments, scene loads or delegated commands.
- Payment, reward grants and completion flags form one transaction. Reject or roll
  back the whole operation on failure. Avoid nested transactions with independent
  commits. Emit success signals and presentation effects only after commit.
- Write full saves to a temporary file, verify the write, then replace the destination.
  Validate a complete load candidate before closing the current UI/battle or swapping
  any subsystem. Failure must preserve the previous usable session.
- Do not rebuild live nodes for a rejected/no-op command. Separate state rollback,
  committed domain events and full-save restoration. Reconcile changed actors by
  stable ID; reserve full reconstruction for real scene/load boundaries.
- Distinguish durable ownership/completion history from disposable simulation data.
  Define a retirement/compaction policy for per-day spawns and rolls before expanding
  the world. Profile scans/serialization before choosing a more complex store.
- Do not preserve obsolete save formats or dead systems solely for hypothetical
  compatibility. When removal is in scope, remove their callers/tests/docs coherently.
  Preserve still-requested gameplay and quests; do not delete content incidentally.

## World and scene boundaries

- The overworld is native 2D. Author zones in saved scenes with `TileMapLayer`,
  `Marker2D`, reusable prop/NPC scenes and editable collision shapes. Keep the Battle
  board's 3D rendering isolated from overworld physics and coordinates.
- Scene files own terrain cells, object transforms, walls, water boundaries and
  spawn points. Never recreate authored zone layouts in `_ready`, a map-specific
  builder script, JSON placement tables or a generator that overwrites scene edits.
- Runtime code may reconcile persistent/dynamic actors from saved `PackedScene`
  files and animate them. It must preserve authored object identity and
  scene-local appearance/size overrides rather than rebuilding the zone.
- A trigger area detects a condition and emits a signal. Outputs consume that signal
  separately. Doors consume flags rather than inspecting a particular plate, reward
  or map. Author signal/output wiring in scenes; use unique flags for independent
  instances. Do not restore a bespoke Puzzles or TrainingTable subsystem.
- Use the shared 32-pixel grid and `Vector2` for world coordinates. Resource helpers
  called by editor previews must support `@tool`; verify opening the actual zone
  in the editor, not only running the game.

- Zone scenes supply terrain bounds, spawn markers and placements. Shared movement, collection and puzzle code must not contain
  Meadow coordinates, concrete NPC names, test-scene paths or content-specific flags.
- Include scene/region identity in persistent object IDs and spatial queries.
  Coordinates alone are not a global identity. Never satisfy a puzzle or occupancy
  query using another scene's objects.
- Keep grid math pure. Name spatial methods for the exact rule they check.
  `is_ground_walkable_at` checks terrain and `has_placement_obstacle_in_cells`
  checks whether something blocks placement. Use `size_in_cells` for grid
  dimensions and `world_position` for global pixel coordinates.
- Controllers coordinate the nodes and lifecycle they own. `MeadowTestWorld`
  opens the starting zone, `ZoneController` owns terrain and refreshes
  scene spawns, and `PlayerController` coordinates input and movement.
  `SceneManager` owns player placement and configures movement and camera bounds
  on zone entry. Use `ZoneManager` for space checks against an explicit zone and
  its records. Keep content selection, grid math, and AI policies in their own classes.
- Use **zone** for a playable overworld area. `WorldSpriteRegistry` lists authored
  sprite resources. `CardActionManager` selects and runs the actions assigned
  to the active card. Reusable action assets live in `Resources/CardActions`.
- A `WorldSpriteResource` supplies its own key and grid dimensions for spawning.
  Assign any card association separately for collection. Spawn code uses the sprite
  key, trigger, grid dimensions and actor scene.
- Keep input and movement on the reusable Player scene. A zone supplies its
  walkable terrain through an explicit binding. Verify a Player placed directly
  in an editable zone can move when that zone is run from Godot.
- Never delete or select actors by a display-name prefix such as `Tree*` or `Rock*`.
  Use explicit references, typed components, groups with a defined purpose, or IDs.
- Reusable components work in a newly authored scene through declared configuration.
  Avoid assuming `/root/World/Player`, a particular parent name, or the first member
  of an unchecked group. Handle unavailable players/services at lifecycle boundaries.
- Presentation scenes do not silently register or migrate gameplay state in `_ready`.
  Make that ownership explicit in a world/session service.

## Battle engine and UI

- Native GDScript domain services in `Scripts/Battle/Rules` own battle rules;
  Godot UI owns rendering and input presentation. Send structured
  commands and render structured results/events. Do not duplicate legality in UI as
  a second authority or infer game outcomes from animation completion.
- Cards own an `Array[CardEffect]` in their Resource. Use the predetermined mechanic
  enum and configured parameters; handlers, AI and status/targeting queries must not
  dispatch on a card name, ID or world key. See [effect authoring](docs/card-effects.md).
- Generic state operations emit events; observers implement consequences. Stack
  mutation must not contain healing rules for a particular trinket. Test assigning
  the same mechanic to a different card and composing multiple effects.
- Add effects through explicit handlers/registries with defined ordering and inputs.
  Do not add another layer of global function monkey-patching or numeric ID switches.
- Separate immutable card Resources and catalog data from mutable card instances and rendered views.
  Validate instance UIDs, owners, zones, slots and referenced objects at save/bridge
  boundaries before committing a candidate session.
- Use a dedicated view/asset service for card imagery and metadata; collection, hand,
  board and preview widgets consume it. Extract cohesive controller responsibilities
  with narrow public APIs, not helper objects that reach back into every host field.
- After `await`, a timer, animation callback or scene change, revalidate node lifetime
  and session/interaction identity. Cancel stale targeting, previews and queued effects
  when the interaction ends. Do not retain freed Controls as durable target identity.
- AI, gameplay and tests must use injected/seedable randomness where outcomes matter.
  Cosmetic variants must not affect rules, AI strength or deck limits.

## Readability and tooling

- Use descriptive file, function, and variable names that explain the data or
  behavior. Each first-party GDScript file that declares `class_name` must have
  the exact same basename. Keep the existing UID when moving a script.
- Keep `Scripts/Controllers` for scripts whose filenames end in `Controller.gd`.
  Put dialogue Resources, actions, and components under their own feature.
- Use “query” for an actual search over records, such as a database or resource
  list, rather than as a name for a service or a boolean check. Use “footprint”
  only for a physical imprint in the ground. For grid dimensions use
  `size_in_cells`. Use “definition” only when literally defining something.
  Name a directory constant for the resources it contains.

- Use descriptive names and explicit types at public/domain boundaries. Raw
  dictionaries are acceptable for JSON/bridge payloads and simple local records;
  validate them once and give repeated shapes a named contract.
- Name classes for the responsibility they own and methods for their result or
  action. Name values for the entities and units they represent, such as
  `cards_by_world_key` and `get_placed_object_size_in_cells`. For boolean checks,
  name both the subject and condition so callers can tell what was tested.
- Use **one blank line between functions** and blank lines between logical blocks
  within functions. Keep control flow readable; avoid dense one-liners, needless
  nesting and comments that only restate the code. Explain non-obvious invariants.
- Follow `.editorconfig`, `gdlintrc` and the repository formatter. Run
  `python tools/check_code_style.py`; use `--fix` when needed. The custom AST-safe
  spacing tool is intentional. Battle rules and AI use the same GDScript checks.
- Do not raise lint limits, add broad suppressions or exclude new code merely to
  make a check green. Extract cohesive behavior when a class becomes hard to reason
  about; line count alone is not a design target.
- Each authored/generated file has one declared owner. Change generator inputs and
  regenerate all outputs; do not patch generated code/art alone. All generated
  sidecars and metadata must be included in drift validation.
- Distinguish generated base scenes from hand-edited scenes. Do not claim a scene is
  freely editable while CI regenerates and overwrites it. Prefer inherited/composed
  authored scenes over fighting a generator.
- Track intentional Godot `.uid` files with new scripts. Do not sweep unrelated
  locally generated files, `.godot`, temporary DLLs or caches into commits.

## Verification and delivery

- Validate in proportion to the change. Behavioral fixes need focused regressions
  proving the failing condition and relevant invariants. Documentation-only changes
  need reference/consistency checks, not a full game rebuild.
- Test contracts and outcomes, not just mirrored implementation. Include failed
  saves/rewards, malformed loads, repeat actions, two-scene isolation and lifecycle
  transitions when those boundaries change.
- Use fresh save directories and deterministic RNG or controlled outcomes in tests.
  Test probabilistic branches explicitly; do not assume a random actor count or an
  opening hand. Do not change random-draw gameplay to accommodate a flaky test.
- Godot can report script errors while the process exits successfully. Check both
  process status and runtime error output. Give every standalone test a timeout and
  clean up actors/resources on success and failure.
- Run affected checks from `.github/workflows/battle.yml`; report what actually ran and
  remaining gaps. Compilation is not proof an extension loads on another OS. A
  queued runner is not a failed game test; inspect the specific job/annotation.
- Keep documentation, authored Resources, generated presentations and behavior in
  agreement. Mark historical guides explicitly. Do not present audit recommendations
  as implemented fixes or claim that a new rules file enforces architecture by itself.
