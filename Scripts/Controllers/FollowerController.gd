class_name FollowerController
extends DialogueInteraction
## A scene-authored NPC that walks behind the player while its escort flags are active.

const FOLLOW_DISTANCE := 44.0
const WALK_ACCELERATION := 1100.0
const MAX_PATH_RADIUS_IN_CELLS := 12
const ROUTE_RETRY_DELAY := 0.25
const CARDINAL_STEPS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

@export var start_flag := ""
@export var stop_flag := ""
@export var visible_before_start := false
@export var walk_speed := 176.0

var _zone: ZoneController
var _following := false
var _place_near_player := false
var _facing := "down"
var _trail: Array[Vector2] = []
var _last_player_position := Vector2.INF
var _trail_distance := 0.0
var _speed := 0.0
var _retry_after := 0.0
@onready var _visual: AnimatedSprite2D = $Visual
@onready var _body: StaticBody2D = $Body
@onready var _shape: CollisionShape2D = $Body/CollisionShape2D

func _ready() -> void:
	super._ready()
	var ancestor := get_parent()

	while ancestor != null and not ancestor is ZoneController:
		ancestor = ancestor.get_parent()

	_zone = ancestor as ZoneController
	FlagManager.changed.connect(_on_flag_changed)
	FlagManager.restored.connect(_update_visibility)
	_place_near_player = FlagManager.is_flag_set(start_flag)
	_update_visibility()

func _on_flag_changed(key: String, _value: bool) -> void:
	if key == start_flag or key == stop_flag:
		_update_visibility()

func _update_visibility() -> void:
	var arrived := FlagManager.is_flag_set(stop_flag)

	var should_follow := _zone != null and not arrived and FlagManager.is_flag_set(start_flag)

	if should_follow != _following:
		_clear_trail()

	_following = should_follow
	visible = not arrived and (_following or visible_before_start)
	is_enabled = visible and not _following
	_body.set_deferred("collision_layer", 1 if is_enabled else 0)

	if is_enabled:
		add_to_group("grid_obstacle")
	else:
		remove_from_group("grid_obstacle")

	set_physics_process(_following)

func _physics_process(delta: float) -> void:
	var player := PlayerManager.get_player_node() as PlayerController

	if player == null:
		return

	var player_point := player.global_position

	if _place_near_player and not InteractionHandler.is_blocked():
		_place_near_player = false

		if global_position.distance_to(player_point) > GridMath.CELL_SIZE * 4:
			_join_player(player_point, player.movement.facing_direction)
			reset_physics_interpolation()

	_record_player_position(player_point, delta)

	if InteractionHandler.is_blocked():
		_speed = 0.0
		_play_animation("idle")

		return

	var available := maxf(0.0, _trail_distance - FOLLOW_DISTANCE)
	var target_speed := minf(walk_speed, sqrt(2.0 * WALK_ACCELERATION * available))

	_speed = move_toward(_speed, target_speed, WALK_ACCELERATION * delta)
	var previous_position := global_position

	_walk_trail(minf(available, _speed * delta))
	var movement := global_position - previous_position

	if movement.is_zero_approx():
		_play_animation("idle")
	else:
		_face_movement(movement)
		_play_animation("walk")

func _record_player_position(point: Vector2, delta: float) -> void:
	_retry_after = maxf(0.0, _retry_after - delta)

	if _last_player_position.is_finite():
		var step_distance := _last_player_position.distance_to(point)

		if is_zero_approx(step_distance):
			return

		# A scene spawn or teleport is not a segment the player walked.

		if step_distance > GridMath.CELL_SIZE or _trail_distance > GridMath.CELL_SIZE * 12:
			_clear_trail()
		else:
			_trail.append(point)
			_trail_distance += step_distance
			_last_player_position = point

			return

	if _retry_after > 0.0:
		return

	_retry_after = ROUTE_RETRY_DELAY

	if _find_approach(GridMath.cell(point)):
		var last := _trail.back() as Vector2 if not _trail.is_empty() else global_position

		_trail.append(point)
		_trail_distance += last.distance_to(point)
		_last_player_position = point

func _walk_trail(distance: float) -> void:
	while distance > 0.001 and not _trail.is_empty():
		var waypoint := _trail.front() as Vector2
		var remaining := global_position.distance_to(waypoint)
		var step := minf(distance, remaining)
		var next_position := global_position.move_toward(waypoint, step)

		if not _can_step_to(next_position):
			_clear_trail()

			return

		global_position = next_position
		_trail_distance = maxf(0.0, _trail_distance - step)
		distance -= step

		if step >= remaining:
			_trail.pop_front()

func _clear_trail() -> void:
	_trail.clear()
	_trail_distance = 0.0
	_last_player_position = Vector2.INF
	_speed = 0.0

func _face_movement(movement: Vector2) -> void:
	if absf(movement.x) > absf(movement.y):
		_facing = "right" if movement.x > 0.0 else "left"
	else:
		_facing = "down" if movement.y > 0.0 else "up"

func _find_approach(goal: Vector2i) -> bool:
	var start := GridMath.cell(global_position)
	var previous := {start: start}
	var frontier: Array[Vector2i] = [start]
	var index := 0

	while index < frontier.size():
		var current := frontier[index]

		if current == goal:
			while current != start:
				_trail.push_front(_cell_center(current))
				current = previous[current]

			var last := global_position

			for waypoint in _trail:
				_trail_distance += last.distance_to(waypoint)
				last = waypoint

			return true

		index += 1

		for step: Vector2i in CARDINAL_STEPS:
			var next := current + step

			if (
				not previous.has(next)
				and (next - start).length_squared() <= MAX_PATH_RADIUS_IN_CELLS ** 2
				and _can_step_to(_cell_center(next))
			):
				previous[next] = current
				frontier.append(next)

	return false

func _join_player(point: Vector2, facing: Vector2) -> void:
	var cell := GridMath.cell(point)
	var behind := _cell_center(cell - Vector2i(facing))

	if not facing.is_zero_approx() and _can_step_to(behind):
		global_position = behind

		return

	for step: Vector2i in CARDINAL_STEPS:
		var nearby := _cell_center(cell + step)

		if _can_step_to(nearby):
			global_position = nearby

			return

func _can_step_to(point: Vector2) -> bool:
	if not _zone.can_enter(point):
		return false

	var collision := PhysicsShapeQueryParameters2D.new()

	collision.shape = _shape.shape
	collision.transform = Transform2D(0.0, point)
	collision.collision_mask = 1
	collision.exclude = [_body.get_rid()]

	return get_world_2d().direct_space_state.intersect_shape(collision, 1).is_empty()

func _cell_center(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * GridMath.CELL_SIZE

func _play_animation(action: String) -> void:
	_visual.play(action + "_" + _facing)
