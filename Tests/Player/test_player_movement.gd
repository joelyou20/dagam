extends "res://addons/gut/test.gd"
var player: CharacterBody2D
var movement: PlayerMovement

func before_each():
	player = load("res://Scenes/Player.tscn").instantiate()
	add_child(player)
	player.set_physics_process(false)
	movement = player.get_node("Movement")

func after_each():
	InteractionHandler.unblock("movement-test")
	player.queue_free()
	await get_tree().process_frame

func test_cardinal_input_has_one_axis():
	var direction := movement._cardinal_input(Vector2(0.7, 0.7), true, false)
	assert_eq(direction, Vector2.RIGHT)

func test_new_axis_changes_facing_intent():
	var direction := movement._cardinal_input(Vector2(0.7, 0.7), false, true)
	assert_eq(direction, Vector2.DOWN)

func test_stop_clears_motion():
	player.velocity = Vector2(10, 10)
	movement.stop()
	assert_eq(player.velocity, Vector2.ZERO)
	assert_eq(movement.input_direction, Vector2.ZERO)

func test_blocked_movement_stops_without_needing_a_level():
	InteractionHandler.block("movement-test")
	player.velocity = Vector2(10, 10)
	movement.move(0.1)
	assert_eq(player.velocity, Vector2.ZERO)
