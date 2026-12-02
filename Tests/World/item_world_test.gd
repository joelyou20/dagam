extends Node
const Wildlife = preload("res://Scripts/Alchemy/ItemWildlife.gd")
var checks := 0
var failures := 0
var world: Node
var player: CharacterBody3D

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
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(0.5)
	player = PlayerManager.get_player_node()
	check(
		(
			Wildlife.LILY_CHANCE == 0.02
			and Wildlife.WORM_CHANCE == 0.4
			and Wildlife.BUTTERFLY_CHANCE == 0.35
		),
		"Wildlife uses distinct rare/moderate probabilities"
	)
	var point := free_point()
	var source := {
		"id": "test/flower",
		"item": "lily",
		"state": "physical",
		"card": "",
		"position": [point.x, point.y, point.z],
		"scene": SceneManager.current_scene.scene_file_path
	}

	AlchemyManager.ledger.objects[source.id] = source
	check(
		Wildlife.attempt(AlchemyManager, source, "lily-sprite", 1.0) == 1,
		"Lily source spawns a sprite on supported free terrain"
	)
	check(
		Wildlife.attempt(AlchemyManager, source, "lily-sprite", 1.0) == 0,
		"A source cannot reroll on the same day"
	)
	check(
		Wildlife.attempt(AlchemyManager, source, "butterfly", 1.0) == 1,
		"Flowers support butterflies"
	)
	AlchemyManager.state_restored.emit()
	await pause(0.1)
	var sprite: Node3D

	for node in get_tree().get_nodes_in_group("alchemy_item"):
		node.show_action_bubble()
		check(not node.charge_icon.visible, "Idle interaction has no letter or charge icon")

		if node.item_id == "lily-sprite":
			sprite = node

	check(is_instance_valid(sprite), "Persisted wildlife receives a visible moving actor")

	if is_instance_valid(sprite):
		player.global_position = sprite.global_position + Vector3(0.5, 0.15, 0)
		await pause(0.15)
		sprite.destination = null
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
		check(sprite.global_position == held, "Charging interaction pauses fleeing wildlife")
		player.get_node("Interact").cancel_hold()

	await rock_pickup()
	await seeds()
	var saved := AlchemyManager.save_collection()

	check(AlchemyManager.load_collection(saved, false), "Wildlife and item ownership reload")
	check(
		AlchemyManager.wildlife == saved.wildlife,
		"Reload preserves successful and failed encounter rolls"
	)
	var invalid := saved.duplicate(true)

	invalid.wildlife.rolls["bad"] = 2
	check(
		not AlchemyManager.load_collection(invalid, false), "Malformed wildlife rolls are rejected"
	)
	world.queue_free()
	await pause(0.2)
	print("Item world checks: ", checks, "; failures: ", failures)
	get_tree().quit(1 if failures else 0)

func free_point() -> Vector3:
	for x in range(-10, 10):
		for z in range(-7, 8):
			var point := Vector3((x + 0.5) * 0.25, 0.02, (z + 0.5) * 0.25)

			if Wildlife.valid_point(point) and Wildlife.valid_point(point + Vector3.RIGHT * 0.25):
				return point

	check(false, "Meadow needs free supported cells")

	return Vector3.ZERO

func rock_pickup() -> void:
	var point := free_point()
	var source := {
		"id": "test/rock",
		"item": "rock",
		"state": "physical",
		"card": "",
		"position": [point.x, point.y, point.z],
		"scene": SceneManager.current_scene.scene_file_path
	}

	AlchemyManager.ledger.objects[source.id] = source

	for seed in range(100):
		AlchemyManager.random.seed = seed

		if AlchemyManager.random.randf() < Wildlife.WORM_CHANCE:
			AlchemyManager.random.seed = seed
			break

	check(AlchemyManager.transform(source.id, "rock").ok, "Rock pickup succeeds")
	var key := Wildlife.key(AlchemyManager, source.id, "worm")

	check(not AlchemyManager.wildlife.rolls.has(key), "Studying is not a rock pickup")
	check(source.state == "physical", "Studying leaves the rock physical")
	Wildlife.pickup(AlchemyManager, source)
	check(
		AlchemyManager.ledger.objects.has("wildlife/" + key),
		"A successful rock pickup reveals a Worm"
	)
	check(
		not AlchemyManager.transform(source.id, "rock").ok,
		"Picking the same rock twice is rejected"
	)

func seeds() -> void:
	var count: int = AlchemyManager.quantity("IT-010")

	check(
		AlchemyManager.transform("test/seeds", "carrot-seeds").ok,
		"Seed pack transforms directly into its card"
	)
	check(
		AlchemyManager.quantity("IT-010") == count + 1,
		"All seed ownership is in the card collection"
	)
	check(not AlchemyManager.progress.state.has("seeds"), "There is no separate seed inventory")
