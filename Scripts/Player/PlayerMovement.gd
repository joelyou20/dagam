class_name PlayerMovement
extends Node
@export_range(32, 512, 8) var speed := 160.0
var input_direction := Vector2.ZERO
var facing_direction := Vector2.DOWN
var interaction_handler := InteractionHandler
var _can_step_on_ground: Callable
var _preferred_axis := 0
var _cell_target: Variant = null
@onready var player: CharacterBody2D = get_parent()

func set_walkable_ground(check_ground: Callable) -> void:
	_can_step_on_ground = check_ground
	stop()

func stop() -> void:
	input_direction = Vector2.ZERO
	_cell_target = null
	player.velocity = Vector2.ZERO

func move(delta: float) -> void:
	if InteractionHandler.is_movement_blocked(interaction_handler):
		stop()

		return

	var raw := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var horizontal := (
		Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right")
	)
	var vertical := (
		Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("move_down")
	)
	var direction := _cardinal_input(raw, horizontal, vertical)

	if not direction.is_zero_approx():
		facing_direction = direction
		player.get_node("Interact").update_last_input(direction)

	if _cell_target == null and not direction.is_zero_approx():
		var next := WorldGrid.snap(player.global_position) + direction * WorldGrid.CELL_SIZE

		if (
			(not _can_step_on_ground.is_valid() or _can_step_on_ground.call(next))
			and not player.test_move(player.global_transform, next - player.global_position)
		):
			_cell_target = next

	if _cell_target == null:
		input_direction = Vector2.ZERO
		player.velocity = Vector2.ZERO

		return

	var remaining: Vector2 = _cell_target - player.global_position

	input_direction = remaining.normalized()
	player.velocity = remaining.limit_length(speed * delta) / maxf(delta, 0.0001)
	player.move_and_slide()

	if player.global_position.distance_to(_cell_target) < 0.1:
		player.global_position = _cell_target
		_cell_target = null
	elif player.get_slide_collision_count() > 0:
		_cell_target = null

func _cardinal_input(raw: Vector2, horizontal: bool, vertical: bool) -> Vector2:
	if horizontal:
		_preferred_axis = 0
	elif vertical:
		_preferred_axis = 1

	if raw.is_zero_approx():
		return Vector2.ZERO

	if is_zero_approx(raw.y) or (not is_zero_approx(raw.x) and _preferred_axis == 0):
		return Vector2(signf(raw.x), 0)

	return Vector2(0, signf(raw.y))
