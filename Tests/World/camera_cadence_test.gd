extends SceneTree
const DOCK := "res://Scenes/Environments/FerryDock.tscn"
const FOREST := "res://Scenes/Environments/ForestPath.tscn"
const WALK_START := Vector2(432, 240)
const RELOAD_POSITION := Vector2(1136, 528)
var _failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene_manager := root.get_node("SceneManager")
	var dock: Node = load(DOCK).instantiate()

	root.add_child(dock)
	current_scene = dock
	await create_timer(1.2).timeout

	if not await scene_manager.load_scene(FOREST, false, false, "FromDock"):
		push_error("Forest Path did not load")
		quit(1)

		return

	var forest := current_scene
	var player: CharacterBody2D = root.get_node("PlayerManager").get_player_node()
	var camera := player.get_node("Camera2D") as Camera2D
	var movement := player.get_node("Movement")

	scene_manager.position_player(WALK_START)
	Input.action_press("move_right")
	await create_timer(1.2).timeout
	var previous := _camera_x()
	var max_step_error := 0.0

	# Timers resume after the camera has published the transform for this rendered frame.

	for frame in range(36):
		await create_timer(0.0).timeout
		var current := _camera_x()
		var expected_step: float = movement.speed * camera.get_process_delta_time()

		max_step_error = maxf(max_step_error, absf(current - previous - expected_step))
		previous = current

	Input.action_release("move_right")
	_check(
		max_step_error < 0.08,
		(
			"Steady Forest walk should scroll evenly between physics ticks (max error %.3f)"
			% max_step_error
		)
	)
	_check(camera.offset.x > 1.0, "The camera looks ahead while the player is moving")
	scene_manager.position_player(RELOAD_POSITION)
	await create_timer(0.0).timeout
	_check(camera.offset.is_zero_approx(), "A teleport clears the previous look-ahead offset")
	_check(
		camera.get_screen_center_position().distance_to(RELOAD_POSITION) < 0.01,
		"A teleport snaps to %s, got %s" % [RELOAD_POSITION, camera.get_screen_center_position()]
	)
	forest.queue_free()
	await process_frame

	for failure in _failures:
		push_error(failure)

	print("Forest Path camera cadence: maximum step error %.3f pixels" % max_step_error)
	quit(0 if _failures.is_empty() else 1)

func _camera_x() -> float:
	return root.canvas_transform.affine_inverse().origin.x

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
