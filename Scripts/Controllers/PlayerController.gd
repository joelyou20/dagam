class_name PlayerController
extends CharacterBody2D

@onready var movement: PlayerMovement = $Movement
@onready var interaction = $Interact
@onready var animation: PlayerAnimation = get_node_or_null("Animation")
@onready var camera := get_node_or_null("Camera2D") as Camera2D

func _physics_process(delta: float) -> void:
	var previous_position := global_position

	movement.move(delta)

	if animation != null:
		animation.update_motion(global_position - previous_position, delta)

	interaction.check_input()

func enter_level(is_walkable: Callable, terrain_bounds: Rect2) -> void:
	movement.set_walkable_ground(is_walkable)

	if camera == null or not terrain_bounds.has_area():
		return

	camera.limit_left = floori(terrain_bounds.position.x)
	camera.limit_top = floori(terrain_bounds.position.y)
	camera.limit_right = ceili(terrain_bounds.end.x)
	camera.limit_bottom = ceili(terrain_bounds.end.y)
	camera.reset_smoothing()

func move_to_spawn(world_position: Vector2) -> void:
	global_position = world_position
	movement.stop()

	if camera != null:
		camera.reset_smoothing()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if UIManager.handle_cancel():
			get_viewport().set_input_as_handled()

			return

		MenuManager.set_menu(true, MenuTabs.Tab.OPTIONS)

	if (
		event.is_action_pressed("toggle_inventory_menu")
		or event.is_action_pressed("toggle_hex_menu")
	):
		MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)

	if event.is_action_pressed("toggle_skills_menu"):
		MenuManager.set_menu(true, MenuTabs.Tab.JOURNAL)
