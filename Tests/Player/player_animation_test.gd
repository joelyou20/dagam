extends SceneTree
var checks := 0
var world: Node2D
var player: CharacterBody2D

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		quit(1)
		assert(value, message)

func run() -> void:
	world = load("res://Tests/World/Fixtures/MeadowTestWorld.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await create_timer(1.2).timeout
	player = root.get_node("PlayerManager").get_player_node()
	var sprite: AnimatedSprite2D = player.get_node("Sprite")
	var animator = player.get_node("Animation")

	check(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "Crisp 2D sprite filtering")
	check(
		sprite.sprite_frames.get_animation_names().size() == 24,
		"Four facings retain all movement and action animations"
	)

	for facing in ["down", "left", "right", "up"]:
		for action in ["idle", "walk"]:
			var animation: String = action + "_" + facing

			check(sprite.sprite_frames.has_animation(animation), "Animation exists: " + animation)
			check(
				sprite.sprite_frames.get_frame_count(animation) == 8,
				"Eight frames per movement loop"
			)

		for action in ["carry", "tired", "wave", "drop"]:
			check(
				sprite.sprite_frames.has_animation(action + "_" + facing),
				"Action animation retained"
			)

	var movement = player.get_node("Movement")

	movement.stop()
	player.global_position = Vector2(80, 80)
	Input.action_press("move_right")
	await create_timer(0.08).timeout
	Input.action_release("move_right")
	await create_timer(0.25).timeout
	check(
		player.global_position.is_equal_approx(Vector2(112, 80)),
		"A brief keypress completes exactly one grid step"
	)
	check(sprite.animation == "idle_right", "Actual travel returns to idle")
	player.global_position = Vector2(400, 336)
	movement.stop()
	await physics_frame
	Input.action_press("move_right")
	await create_timer(0.35).timeout
	Input.action_release("move_right")
	check(
		player.global_position.is_equal_approx(Vector2(400, 336)),
		"Authored wall collision blocks the next cell"
	)
	check(
		movement.facing_direction == Vector2.RIGHT and sprite.animation == "idle_right",
		"Pressing into a wall turns without a walking-in-place animation"
	)
	player.global_position = Vector2(16, 16)
	movement.stop()
	Input.action_press("move_left")
	await create_timer(0.2).timeout
	Input.action_release("move_left")
	check(
		player.global_position.is_equal_approx(Vector2(16, 16)),
		"Leaving painted terrain is blocked"
	)
	animator.play_action("wave", 0.3)
	await physics_frame
	await physics_frame
	check(sprite.animation == "wave_left", "Dialogue action respects current facing")
	world.queue_free()
	await create_timer(0.5).timeout
	print("2D player movement and animation checks passed: ", checks)
	quit()
