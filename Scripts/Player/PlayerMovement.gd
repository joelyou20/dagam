class_name PlayerMovement
extends Node
@export var speed = 2.0
@export var gravity := 9.8
var input_direction := Vector2.ZERO
var facing_direction := Vector2.DOWN
var interaction_handler := InteractionHandler
var _preferred_axis := 0
var _cell_target: Variant = null
var _last_position := Vector3.ZERO
var _safe_position: Variant = null
@onready var player = get_parent()

func move(delta):
	_recover_fall()

	if InteractionHandler.is_movement_blocked(interaction_handler):
		input_direction = Vector2.ZERO
		_cell_target = null
		player.velocity.x = 0
		player.velocity.z = 0

		player.velocity.y = (
			-gravity * delta if player.is_on_floor() else player.velocity.y - gravity * delta
		)
		player.move_and_slide()

		return

	var input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var horizontal_pressed = (
		Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right")
	)
	var vertical_pressed = (
		Input.is_action_just_pressed("move_up") or Input.is_action_just_pressed("move_down")
	)
	var cardinal = _cardinal_input(input, horizontal_pressed, vertical_pressed)

	if not cardinal.is_zero_approx() and player.is_on_floor():
		facing_direction = cardinal
		player.get_node("Interact").update_last_input(cardinal)

	if (
		is_instance_valid(SceneManager.current_scene)
		and SceneManager.current_scene.get_meta("world_grid", false)
	):
		_move_cells(delta, cardinal)

		return

	var grounded = player.is_on_floor()

	# Ledge falls have no horizontal momentum or air steering.

	input_direction = cardinal if grounded else Vector2.ZERO
	player.velocity.x = input_direction.x * speed
	player.velocity.z = input_direction.y * speed

	if grounded:
		player.velocity.y = 0
	else:
		player.velocity.y -= gravity * delta

	player.move_and_slide()

	if not player.is_on_floor():
		player.velocity.x = 0
		player.velocity.z = 0
		input_direction = Vector2.ZERO

func _cardinal_input(
	input: Vector2, horizontal_pressed := false, vertical_pressed := false
) -> Vector2:
	if input.is_zero_approx():
		return Vector2.ZERO

	# The newest perpendicular key wins. Equal simultaneous inputs keep the last
	# axis, while analogue input uses its stronger axis instead of a diagonal.

	if horizontal_pressed != vertical_pressed:
		_preferred_axis = 0 if horizontal_pressed else 1
	elif not is_equal_approx(absf(input.x), absf(input.y)):
		_preferred_axis = 0 if absf(input.x) > absf(input.y) else 1

	if _preferred_axis == 0 and is_zero_approx(input.x):
		_preferred_axis = 1
	elif _preferred_axis == 1 and is_zero_approx(input.y):
		_preferred_axis = 0

	return Vector2(signf(input.x), 0) if _preferred_axis == 0 else Vector2(0, signf(input.y))

func _move_cells(delta: float, direction: Vector2) -> void:
	if not player.is_on_floor():
		_cell_target = null
		input_direction = Vector2.ZERO
		player.velocity = Vector3(0, player.velocity.y - gravity * delta, 0)
	else:
		if (
			_cell_target == null
			or player.global_position.distance_to(_last_position) > WorldGrid.CELL_SIZE * 0.1
		):
			_cell_target = _reachable_anchor()

		var target: Vector3 = _cell_target
		var distance := _distance_to(target)

		if distance.length() < 0.005:
			player.global_position.x = target.x
			player.global_position.z = target.z
			var anchor := _reachable_anchor()

			if _distance_to(anchor).length() > 0.005:
				_cell_target = anchor
			elif not direction.is_zero_approx():
				var candidate := target + Vector3(direction.x, 0, direction.y) * WorldGrid.CELL_SIZE

				if _can_reach(candidate):
					_cell_target = candidate

			distance = _distance_to(_cell_target)

		input_direction = distance.normalized() if distance.length() > 0.005 else Vector2.ZERO
		var velocity := input_direction * minf(speed, distance.length() / maxf(delta, 0.001))

		player.velocity = Vector3(velocity.x, 0, velocity.y)

	var before: Vector3 = player.global_position

	player.move_and_slide()

	if not player.is_on_floor():
		player.velocity.x = 0
		player.velocity.z = 0
		_cell_target = null
		input_direction = Vector2.ZERO
	elif not input_direction.is_zero_approx():
		var travel := Vector2(
			player.global_position.x - before.x, player.global_position.z - before.z
		)

		# A landing or changed collider can invalidate a previously reachable cell.
		# Never keep retrying that cell while ignoring a new escape direction.

		if travel.length() < 0.001:
			_cell_target = null

	_last_position = player.global_position

	if player.is_on_floor() and player.global_position.y > -0.1:
		_safe_position = player.global_position

func _distance_to(target: Vector3) -> Vector2:
	return Vector2(target.x - player.global_position.x, target.z - player.global_position.z)

func _can_reach(target: Vector3) -> bool:
	var distance := _distance_to(target)
	var motion := Vector3(distance.x, 0, distance.y)
	var collision := KinematicCollision3D.new()

	if motion.is_zero_approx() or not player.test_move(player.global_transform, motion, collision):
		return true

	return collision.get_normal().y > 0.8 or motion.dot(collision.get_normal()) >= -0.001

func _reachable_anchor() -> Vector3:
	var current: Vector3 = player.global_position
	var snapped := WorldGrid.snap(current)
	# Rejoin the grid one axis at a time, only where the lower floor is reachable.
	# An edge may leave the player between cells beside a solid ramp wall.

	for candidate in [
		Vector3(snapped.x, current.y, current.z), Vector3(current.x, current.y, snapped.z)
	]:
		if _distance_to(candidate).length() > 0.005 and _can_reach(candidate):
			return candidate

	return current

func _recover_fall() -> void:
	if player.global_position.y > -2.0:
		return

	var destination: Vector3 = (
		_safe_position if _safe_position != null else Vector3(0.125, 0.2, 1.625)
	)

	player.global_position = destination + Vector3.UP * 0.08
	player.velocity = Vector3.ZERO
	_cell_target = null
	_last_position = player.global_position
