extends Node
var failures := 0
var checks := 0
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
	AlchemyManager.save_path = "user://ledge-recovery.json"
	AlchemyManager.load_collection({}, false)
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(0.5)
	player = PlayerManager.get_player_node()
	check(SceneManager.current_scene.get_meta("world_grid", false), "Exercise real grid movement")
	var cases := [
		[Vector3(-1.125, 0.42, -1.125), "move_left", "move_down"],
		[Vector3(1.125, 0.42, -1.125), "move_right", "move_down"],
		[Vector3(0.375, 0.42, -1.875), "move_up", "move_right"],
		[Vector3(0.875, 0.42, -0.625), "move_down", "move_right"],
		[Vector3(-0.125, 0.6, -0.125), "move_left", "move_down"],
		[Vector3(0.125, 0.6, -0.125), "move_right", "move_down"]
	]

	for entry in cases:
		await drop_and_walk(entry[0], entry[1], entry[2])

	await placement_lock()
	world.queue_free()
	await pause(0.2)
	print("Grid ledge checks: ", checks, "; failures: ", failures)
	get_tree().quit(1 if failures else 0)

func drop_and_walk(start: Vector3, fall_key: String, escape_key: String) -> void:
	player.global_position = start
	player.velocity = Vector3.ZERO
	await pause(0.35)
	Input.action_press(fall_key)
	var fell := false

	for frame in range(80):
		await get_tree().physics_frame

		if not player.is_on_floor():
			fell = true
			break

	Input.action_release(fall_key)
	check(fell, "Step off ledge: " + str(start))
	var airborne := player.global_position

	for frame in range(90):
		await get_tree().physics_frame

		if player.is_on_floor():
			break

	check(player.is_on_floor(), "Landed on lower ground: " + str(start))
	check(
		(
			(
				Vector2(
					player.global_position.x - airborne.x, player.global_position.z - airborne.z
				)
				. length()
			)
			< 0.01
		),
		"Fall stays vertical"
	)
	var landed := player.global_position

	await pause(0.25)
	check(player.global_position.distance_to(landed) < 0.005, "Landing has no idle wiggle")
	Input.action_press(escape_key)
	await pause(0.35)
	Input.action_release(escape_key)
	await pause(0.25)
	var lateral := (
		absf(player.global_position.x - landed.x)
		if escape_key in ["move_up", "move_down"]
		else absf(player.global_position.z - landed.z)
	)

	check(lateral < 0.005, "Escape does not realign the other axis")
	var travel := (
		Vector2(player.global_position.x - landed.x, player.global_position.z - landed.z).length()
	)

	print("Ledge ", start, " landed ", landed, " escape ", escape_key, " travel ", travel)
	check(
		travel >= WorldGrid.CELL_SIZE * 0.8,
		"WASD resumes after " + fall_key + " from " + str(start)
	)

func placement_lock() -> void:
	player.global_position = Vector3(0.125, 0.16, 1.625)
	player.velocity = Vector3.ZERO
	await pause(0.25)
	AlchemyManager.take_physical("ledge/held-carrot", "carrot")
	Input.action_press("move_right")
	await pause(0.03)
	FarmUI.placement.begin("ledge/held-carrot")
	var held := player.global_position

	await pause(0.3)
	Input.action_release("move_right")
	check(
		(
			Vector2(player.global_position.x - held.x, player.global_position.z - held.z).length()
			< 0.005
		),
		"Opening placement stops an in-progress step"
	)
	FarmUI.placement.hide_ui()
	Input.action_press("move_left")
	await pause(0.35)
	Input.action_release("move_left")
	check(player.global_position.x < held.x - 0.15, "Movement resumes after placement is cancelled")
