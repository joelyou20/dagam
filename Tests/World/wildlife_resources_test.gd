extends Node
const Factory = preload("res://Scripts/Wildlife/WildlifeFactory.gd")
const Avoid = preload("res://Scripts/AI/WorldSprite/FleeOnApproachAI.gd")
var checks := 0
var failures: Array[String] = []

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	_check_definitions()
	_check_spawning()
	_check_movement()
	_check_record_queries()

	for failure in failures:
		push_error(failure)

	print("Wildlife Resource contracts: %d checks; %d failures" % [checks, failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)

func _check_definitions() -> void:
	var library: WildlifeLibrary = load("res://Resources/Wildlife/library.tres")

	check(library.validation_errors().is_empty(), "Authored species validate")
	check(library.species.size() == 3, "Explicit library lists the current species")
	var invalid: WildlifeLibrary = library.duplicate()

	invalid.species = [library.species[0], library.species[0]]
	check(not invalid.validation_errors().is_empty(), "Duplicate species are rejected")
	var altered: WildlifeDefinition = Factory.definition("butterfly").duplicate()

	altered.spawn_chance = NAN
	check(not altered.validation_errors().is_empty(), "Non-finite probabilities are rejected")
	check(
		is_equal_approx(Factory.definition("butterfly").spawn_chance, .35),
		"Runtime customization leaves shared assets unchanged"
	)
	var first := Factory.create("butterfly")
	var second := Factory.create("butterfly")

	check(first.definition == second.definition, "Actors share immutable species data")
	check(first._random != second._random, "Actors own independent movement RNG")
	check(
		first.definition.animation.get_frame_count(&"default") == 2,
		"Wing animation uses standard SpriteFrames"
	)
	first.free()
	second.free()

func _check_spawning() -> void:
	var species: WildlifeDefinition = Factory.definition("butterfly").duplicate()

	species.card = species.card.duplicate()
	species.card.world_key = "independent-species"
	species.card.name = "A newly authored creature"
	species.source_cards = [load("res://Resources/Cards/crate.tres")]
	species.spawn_chance = 1.0
	species.spawn_radius = 1
	var random := RandomNumberGenerator.new()

	random.seed = 4
	var source := {
		"id": "a/source",
		"item": "crate",
		"state": "physical",
		"position": [16, 16],
		"scene": "level-a"
	}
	var objects := {source.id: source}
	var rolls := {}
	var spawner := CardSourceSpawner.new(
		[species], objects, rolls, random, 1, "level-a", func(_point, _ignore, _size): return true
	)

	check(spawner.needs_spawns(), "A new species is discovered through configuration")
	check(spawner.on_source_event(source, "pickup") == 0, "Resource selects the triggering event")
	check(
		spawner.spawn_for_scene() == 1,
		"Unrelated source/species names need no implementation switch"
	)
	var id := "wildlife/" + spawner.roll_key(source.id, species)

	check(
		objects.has(id) and objects[id].item == "independent-species",
		"Resource determines the created card identity"
	)
	var rng_state := random.state

	check(
		spawner.spawn_for_scene() == 0 and random.state == rng_state,
		"Repeated events neither duplicate nor reroll"
	)
	check(not spawner.needs_spawns(), "Completed rolls settle the seeding condition")
	var other := source.duplicate(true)

	other.scene = "level-b"
	other.id = "b/source"
	check(
		spawner.try_spawn(other, species) == 0 and random.state == rng_state,
		"Another scene cannot spawn or consume a roll"
	)
	var next_day := CardSourceSpawner.new(
		[species], objects, rolls, random, 2, "level-a", func(_point, _ignore, _size): return false
	)

	check(next_day.spawn_for_scene() == 0, "Blocked terrain prevents placement")
	rng_state = random.state
	check(
		(
			not next_day.needs_spawns()
			and next_day.spawn_for_scene() == 0
			and rng_state == random.state
		),
		"A blocked placement still records the day's attempt"
	)
	var approach := OnPlayerApproach.new()

	approach.radius_pixels = 32.0
	check(
		(
			approach.matches(&"player_approach", Vector2.ZERO, Vector2(16, 0))
			and not approach.matches(&"player_approach", Vector2.ZERO, Vector2(48, 0))
			and not approach.matches(&"level_visit", Vector2.ZERO, Vector2(16, 0))
		),
		"Approach conditions respond only to proximity events in range"
	)
	var large: WildlifeDefinition = species.duplicate()

	large.card = species.card.duplicate()
	large.card.footprint = Vector2i(2, 2)
	large.allow_source_cell = true
	var footprints: Array[Vector2i] = []
	var large_spawn := CardSourceSpawner.new(
		[large],
		objects,
		rolls,
		random,
		3,
		"level-a",
		func(point, _ignore, size):
			footprints.append(size)

			return WorldGridMath.aligned(point, size)
	)

	check(
		large_spawn.spawn_for_scene() == 1 and footprints[0] == Vector2i(2, 2),
		"Spawn validation receives the configured footprint"
	)

func _check_movement() -> void:
	var context := SpriteMovementContext.new()

	context.position = Vector2(16, 16)
	context.anchor = context.position
	context.threat = Vector2(48, 16)
	context.random = RandomNumberGenerator.new()
	context.random.seed = 1
	context.can_enter = func(_point): return true
	var movement := Avoid.new()

	check(
		movement.choose_destination(context) == Vector2(-16, 16),
		"Avoidance chooses the valid step furthest from the threat"
	)
	check(
		movement.speed(context) == movement.escape_speed,
		"Threat proximity selects configured escape speed"
	)
	movement.require_vision_cone = true
	context.facing = Vector2.LEFT
	check(not movement.is_threatened(context), "An approach from behind does not trigger the cone")
	context.facing = Vector2.RIGHT
	check(movement.is_threatened(context), "An approach from the front triggers the cone")
	context.can_enter = func(point): return point.x >= 16
	check(movement.choose_destination(context).x >= 16, "Movement respects injected occupancy")
	context.can_enter = func(_point): return false
	check(not movement.choose_destination(context).is_finite(), "Blocked wildlife stays in place")
	context.can_enter = func(_point): return true
	context.threat = Vector2.INF
	movement.roam_radius = 0
	check(
		not movement.choose_destination(context).is_finite(),
		"Configured home radius bounds wandering"
	)
	check(movement.speed(context) == movement.walk_speed, "Absent threats use normal speed")

func _check_record_queries() -> void:
	var level := Node2D.new()
	var state := {
		"records":
		{
			"weight":
			{"id": "weight", "item": "rock", "scene": "", "state": "physical", "position": [16, 16]}
		}
	}
	var query := LevelGridOccupancy.new(level, state.records, {"rock": {"footprint": [1, 1]}})

	query.record_source = func(): return state.records
	check(
		query.has_placement_obstacle_in_cells(Vector2(16, 16), Vector2i.ONE),
		"Scene query sees the current world records"
	)
	state.records = {}
	check(
		not query.has_placement_obstacle_in_cells(Vector2(16, 16), Vector2i.ONE),
		"Snapshot replacement cannot leave a retained query reading old records"
	)
	level.free()

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		failures.append(message)
