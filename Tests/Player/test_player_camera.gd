extends "res://addons/gut/test.gd"
var player: CharacterBody2D
var camera: Camera2D

func before_each():
	player = load("res://Scenes/Player.tscn").instantiate()
	add_child(player)
	player.set_physics_process(false)
	camera = player.get_node("Camera2D")
	camera.set_process(false)

func after_each():
	InteractionHandler.unblock("camera-test")
	player.queue_free()
	await get_tree().process_frame

func test_camera_leads_in_actual_motion_direction():
	player.get_node("Movement").input_direction = Vector2.RIGHT
	camera._process(0.1)
	assert_gt(camera.offset.x, 0.0)
	assert_eq(camera.offset.y, 0.0)

func test_camera_recenters_when_movement_is_blocked():
	camera.offset = Vector2(12, 0)
	player.get_node("Movement").input_direction = Vector2.RIGHT
	InteractionHandler.block("camera-test")
	camera._process(0.1)
	assert_lt(camera.offset.x, 12.0)

func test_idle_camera_recenters():
	camera.offset = Vector2(12, 0)
	player.get_node("Movement").input_direction = Vector2.ZERO
	camera._process(0.1)
	assert_lt(camera.offset.x, 12.0)
