extends Node
const Factory = preload("res://Scripts/Sprites/WorldSpriteFactory.gd")
const Avoid = preload("res://Scripts/AI/WorldSprite/FleeOnApproachAI.gd")
var checks := 0
var failures: Array[String] = []

func _ready() -> void:
	call_deferred("run")

func run() -> void:
	_check_sprite_resources()
	_check_spawning()
	_check_frequency()
	_check_movement()
	_check_record_queries()

	for failure in failures:
		push_error(failure)

	print("World sprite resource contracts: %d checks; %d failures" % [checks, failures.size()])
	get_tree().quit(0 if failures.is_empty() else 1)

func _check_sprite_resources() -> void:
	var registry: WorldSpriteRegistry = load("res://Resources/WorldSprites/registry.tres")

	check(registry.validation_errors().is_empty(), "Authored sprite resources validate")
	check(registry.sprites.size() == 3, "Explicit registry lists the current sprites")
	var invalid: WorldSpriteRegistry = registry.duplicate()

	invalid.sprites = [registry.sprites[0], registry.sprites[0]]
	check(not invalid.validation_errors().is_empty(), "Duplicate sprite keys are rejected")
	var altered: WorldSpriteResource = Factory.sprite_resource("butterfly").duplicate()

	altered.spawn_chance = NAN
	check(not altered.validation_errors().is_empty(), "Non-finite probabilities are rejected")
	check(
		is_equal_approx(Factory.sprite_resource("butterfly").spawn_chance, .35),
		"Runtime customization leaves shared assets unchanged"
	)
	var first := Factory.create("butterfly")
	var second := Factory.create("butterfly")

	check(first.sprite_resource == second.sprite_resource, "Actors share immutable sprite data")
	check(first._random != second._random, "Actors own independent movement RNG")
	check(
		first.sprite_resource.animation.get_frame_count(&"default") == 2,
		"Wing animation uses standard SpriteFrames"
	)
	first.free()
	second.free()

func _check_frequency() -> void:
	var rule := SpawnRule.new()
	var rolls := {}
	var spawner := Spawner.new(rolls, RandomNumberGenerator.new())

	check(
		spawner.attempt(rule, "repeat") and spawner.attempt(rule, "repeat"),
		"An always rule repeats without recording attempts"
	)
	check(rolls.is_empty(), "Always rules do not add to save history")
	rule.frequency = SpawnRule.TriggerFrequency.DAILY
	rule.spawn_chance = 0.0
	var day_one := Spawner.attempt_key(rule, "daily", 1)

	check(not spawner.attempt(rule, day_one), "Zero probability does not spawn")
	check(spawner.has_attempted(rule, day_one), "A daily miss still uses the day's attempt")
	rule.spawn_chance = 1.0
	check(not spawner.attempt(rule, day_one), "A daily rule does not reroll a miss")
	check(spawner.attempt(rule, Spawner.attempt_key(rule, "daily", 2)), "A new day can roll")
	rule.frequency = SpawnRule.TriggerFrequency.ONCE
	var first := Spawner.attempt_key(rule, "release", 1)
	var later := Spawner.attempt_key(rule, "release", 3)

	check(first == later and spawner.attempt(rule, first), "A once rule uses a permanent key")
	check(not spawner.attempt(rule, later), "A once rule cannot spawn again on a later day")

func _check_spawning() -> void:
	var sprite: WorldSpriteResource = Factory.sprite_resource("butterfly").duplicate()

	sprite.sprite_key = "independent-sprite"
	sprite.inscription_card = null
	sprite.trigger_object_keys = PackedStringArray(["crate"])
	sprite.spawn_chance = 1.0
	sprite.spawn_radius = 1
	var random := RandomNumberGenerator.new()

	random.seed = 4
	var source := {
		"id": "a/source",
		"item": "crate",
		"state": "physical",
		"position": [16, 16],
		"scene": "zone-a"
	}
	var objects := {source.id: source}
	var rolls := {}
	var spawner := WorldSpriteSpawner.new(
		[sprite], objects, rolls, random, 1, "zone-a", func(_point, _ignore, _size): return true
	)

	check(spawner.needs_spawns(), "A new sprite is discovered through configuration")
	check(spawner.on_source_event(source, "pickup") == 0, "Resource selects the triggering event")
	check(
		spawner.spawn_for_zone_visit() == 1,
		"Unrelated source/sprite names need no implementation switch"
	)
	var id := "sprite/" + spawner.roll_key(source.id, sprite)

	check(
		objects.has(id) and objects[id].item == "independent-sprite",
		"Sprite key controls the spawn even without an inscription card"
	)
	var rng_state := random.state

	check(
		spawner.spawn_for_zone_visit() == 0 and random.state == rng_state,
		"Repeated events neither duplicate nor reroll"
	)
	check(not spawner.needs_spawns(), "Completed rolls settle the seeding condition")
	var other := source.duplicate(true)

	other.scene = "zone-b"
	other.id = "b/source"
	check(
		spawner.try_spawn(other, sprite) == 0 and random.state == rng_state,
		"Another scene cannot spawn or consume a roll"
	)
	var next_day := WorldSpriteSpawner.new(
		[sprite], objects, rolls, random, 2, "zone-a", func(_point, _ignore, _size): return false
	)

	check(next_day.spawn_for_zone_visit() == 0, "Blocked terrain prevents placement")
	rng_state = random.state
	check(
		(
			not next_day.needs_spawns()
			and next_day.spawn_for_zone_visit() == 0
			and rng_state == random.state
		),
		"A blocked placement still records the day's attempt"
	)
	var approach := OnPlayerApproachTrigger.new()

	approach.radius_pixels = 32.0
	check(
		(
			approach.matches(&"player_approach", Vector2.ZERO, Vector2(16, 0))
			and not approach.matches(&"player_approach", Vector2.ZERO, Vector2(48, 0))
			and not approach.matches(&"zone_visit", Vector2.ZERO, Vector2(16, 0))
		),
		"Approach conditions respond only to proximity events in range"
	)
	var large: WorldSpriteResource = sprite.duplicate()

	large.size_in_cells = Vector2i(2, 2)
	large.allow_source_cell = true
	var occupied_cell_sizes: Array[Vector2i] = []
	var large_spawn := WorldSpriteSpawner.new(
		[large],
		objects,
		rolls,
		random,
		3,
		"zone-a",
		func(point, _ignore, size):
			occupied_cell_sizes.append(size)

			return GridUtil.aligned(point, size)
	)

	check(
		large_spawn.spawn_for_zone_visit() == 1 and occupied_cell_sizes[0] == Vector2i(2, 2),
		"Spawn validation receives the sprite dimensions"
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
	check(
		not movement.choose_destination(context).is_finite(), "Blocked world sprites stays in place"
	)
	context.can_enter = func(_point): return true
	context.threat = Vector2.INF
	movement.roam_radius = 0
	check(
		not movement.choose_destination(context).is_finite(),
		"Configured home radius bounds wandering"
	)
	check(movement.speed(context) == movement.walk_speed, "Absent threats use normal speed")

func _check_record_queries() -> void:
	var state := {
		"records":
		{
			"weight":
			{"id": "weight", "item": "rock", "scene": "", "state": "physical", "position": [16, 16]}
		}
	}
	var placement := ZoneManager.new(
		"", func(): return state.records, {"rock": {"size_in_cells": [1, 1]}}
	)

	check(
		placement.has_placement_obstacle_in_cells(Vector2(16, 16), Vector2i.ONE),
		"Scene query sees the current world records"
	)
	state.records = {}
	check(
		not placement.has_placement_obstacle_in_cells(Vector2(16, 16), Vector2i.ONE),
		"Snapshot replacement cannot leave a retained query reading old records"
	)

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		failures.append(message)
