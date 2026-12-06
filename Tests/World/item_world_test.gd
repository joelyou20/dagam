extends Node
const Factory = preload("res://Scripts/Sprites/WorldSpriteFactory.gd")
var spawner: WorldSpriteSpawner
var checks := 0
var failures := 0
var world: Node
var player: CharacterBody2D

func _ready() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		failures += 1
		push_error(message)

func pause(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func run() -> void:
	AlchemyManager.save_path = "user://item-world.json"
	AlchemyManager.load_collection({}, false)
	check(AlchemyManager.blank_cards.grant(BlankCardInventory.basic(), 20), "Stock fixture blanks")
	world = load("res://Scenes/Root.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(0.5)
	player = PlayerManager.get_player_node()
	spawner = WorldSpriteSpawner.for_zone(
		SceneManager.current_scene.scene_file_path,
		AlchemyManager.world_objects.records,
		ZoneGrid.zone_manager().can_actor_enter_grid_cells,
		AlchemyManager.sprite_spawn_history.rolls,
		AlchemyManager.random,
		PlayerManager.player.day
	)
	check(
		(
			Factory.sprite_resource("lily-sprite").spawn_chance == 0.02
			and Factory.sprite_resource("worm").spawn_chance == 0.4
			and Factory.sprite_resource("butterfly").spawn_chance == 0.35
		),
		"World sprites uses distinct rare and moderate probabilities"
	)
	var point := free_point()
	var source := {
		"id": "test/flower",
		"item": "lily",
		"state": "physical",
		"card": "",
		"position": [point.x, point.y],
		"scene": SceneManager.current_scene.scene_file_path
	}

	AlchemyManager.world_objects.records[source.id] = source
	check(
		spawner.try_spawn(source, guaranteed("lily-sprite")) == 1,
		"Lily source spawns a sprite on supported free terrain"
	)
	check(
		spawner.try_spawn(source, guaranteed("lily-sprite")) == 0,
		"A source cannot reroll on the same day"
	)
	check(spawner.try_spawn(source, guaranteed("butterfly")) == 1, "Flowers support butterflies")
	AlchemyManager.state_restored.emit()
	await pause(0.1)
	var sprite: Node2D

	for node in get_tree().get_nodes_in_group("alchemy_item"):
		node.show_action_bubble()
		check(
			not node.charge_feedback.icon.visible, "Idle interaction has no letter or charge icon"
		)

		if node.item_id == "lily-sprite":
			sprite = node

	check(is_instance_valid(sprite), "Persisted sprite receives a visible moving actor")

	if is_instance_valid(sprite):
		player.global_position = sprite.global_position + Vector2(64, 0)
		await pause(0.15)
		sprite.destination = Vector2.INF
		sprite.pause_time = 0
		var before := sprite.global_position.distance_to(player.global_position)

		await pause(0.4)
		check(
			sprite.global_position.distance_to(player.global_position) > before,
			"Lily Sprite slowly moves away from the player"
		)
		player.get_node("Interact").held_target = sprite
		var held := sprite.global_position

		sprite._process(0.2)
		check(sprite.global_position == held, "Charging an interaction pauses the fleeing sprite")
		player.get_node("Interact").cancel_hold()

	await rock_pickup()
	await seeds()
	var saved := AlchemyManager.save_collection()

	check(AlchemyManager.load_collection(saved, false), "World sprites and item ownership reload")
	check(
		AlchemyManager.sprite_spawn_history == saved.sprite_spawn_history,
		"Reload preserves successful and failed encounter rolls"
	)
	var invalid := saved.duplicate(true)

	invalid.sprite_spawn_history.rolls["bad"] = 2
	check(not AlchemyManager.load_collection(invalid, false), "Malformed spawn rolls are rejected")
	invalid = saved.duplicate(true)
	invalid.objects["test/rock"].spawned_sprite = true
	invalid.objects["test/rock"].anchor = invalid.objects["test/rock"].position.duplicate()
	check(
		not AlchemyManager.load_collection(invalid, false),
		"A valid card ID cannot impersonate an unregistered sprite"
	)
	check(
		AlchemyManager.save_collection() == saved,
		"Rejected sprite spawn records preserve the current session"
	)
	world.queue_free()
	await pause(0.2)
	print("Item world checks: ", checks, "; failures: ", failures)
	get_tree().quit(1 if failures else 0)

func free_point() -> Vector2:
	for x in range(2, 20):
		for y in range(2, 30):
			var point := (Vector2(x, y) + Vector2.ONE * 0.5) * 32

			if (
				ZoneGrid.zone_manager().can_actor_enter_grid_cells(point)
				and ZoneGrid.zone_manager().can_actor_enter_grid_cells(point + Vector2.RIGHT * 32)
			):
				return point

	return Vector2.ZERO

func rock_pickup() -> void:
	var point := free_point()
	var source := {
		"id": "test/rock",
		"item": "rock",
		"state": "physical",
		"card": "",
		"position": [point.x, point.y],
		"scene": SceneManager.current_scene.scene_file_path
	}

	AlchemyManager.world_objects.records[source.id] = source

	for seed in range(100):
		AlchemyManager.random.seed = seed

		if AlchemyManager.random.randf() < Factory.sprite_resource("worm").spawn_chance:
			AlchemyManager.random.seed = seed
			break

	check(AlchemyManager.inscribe(source.id, "rock").ok, "Rock inscription succeeds")
	var key := spawner.roll_key(source.id, Factory.sprite_resource("worm"))

	check(not AlchemyManager.sprite_spawn_history.rolls.has(key), "Studying is not a rock pickup")
	check(source.state == "physical", "Studying leaves the rock physical")
	spawner.on_source_event(source, "pickup")
	check(
		AlchemyManager.world_objects.records.has("sprite/" + key),
		"A successful rock pickup reveals a Worm"
	)
	check(
		not AlchemyManager.inscribe(source.id, "rock").ok, "Picking the same rock twice is rejected"
	)

func seeds() -> void:
	var count: int = AlchemyManager.quantity("IT-010")

	check(AlchemyManager.inscribe("test/seeds", "carrot-seeds").ok, "Seed pack can be inscribed")
	check(
		AlchemyManager.quantity("IT-010") == count + 1,
		"All seed ownership is in the card collection"
	)
	check(
		not AlchemyManager.save_collection().progress.has("seeds"),
		"There is no separate seed inventory"
	)

func guaranteed(species: String) -> WorldSpriteResource:
	var settings: WorldSpriteResource = Factory.sprite_resource(species).duplicate()

	settings.spawn_chance = 1.0

	return settings
