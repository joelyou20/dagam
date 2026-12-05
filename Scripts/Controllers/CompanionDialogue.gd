class_name CompanionDialogue
extends DialogueInteraction
## A scene-authored NPC that walks behind the player while its escort flags are active.

const FOLLOW_DISTANCE := 44.0
const CARDINAL_STEPS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

@export var start_flag := ""
@export var stop_flag := ""
@export var visible_before_start := false
@export var walk_speed := 176.0

var _zone: ZoneController
var _following := false
var _place_near_player := false
var _facing := "down"
var _next_step := Vector2.INF
var _last_player_cell := Vector2i.MAX
var _path: Array[Vector2] = []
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

	_following = _zone != null and not arrived and FlagManager.is_flag_set(start_flag)
	visible = not arrived and (_following or visible_before_start)
	is_enabled = visible and not _following
	_body.set_deferred("collision_layer", 1 if is_enabled else 0)

	if is_enabled:
		add_to_group("grid_obstacle")
	else:
		remove_from_group("grid_obstacle")

	set_physics_process(_following)

func _physics_process(delta: float) -> void:
	if InteractionHandler.is_blocked():
		_play_animation("idle")

		return

	var player := PlayerManager.get_player_node() as Node2D

	if player == null:
		return

	_retry_after = maxf(0.0, _retry_after - delta)
	var player_point := player.global_position

	if _place_near_player:
		_place_near_player = false

		if global_position.distance_to(player_point) > GridMath.CELL_SIZE * 4:
			_join_player(player_point)

	if not _next_step.is_finite():
		if global_position.distance_to(player_point) <= FOLLOW_DISTANCE:
			_play_animation("idle")

			return

		var player_cell := GridMath.cell(player_point)

		if player_cell != _last_player_cell or (_path.is_empty() and _retry_after == 0.0):
			_last_player_cell = player_cell
			_retry_after = 0.25
			_find_path(player_cell)

		if _path.is_empty():
			_play_animation("idle")

			return

		_next_step = _path.pop_front()

	var displacement := _next_step - global_position

	if absf(displacement.x) > absf(displacement.y):
		_facing = "right" if displacement.x > 0.0 else "left"
	else:
		_facing = "down" if displacement.y > 0.0 else "up"

	_play_animation("walk")
	global_position = global_position.move_toward(_next_step, walk_speed * delta)

	if global_position.is_equal_approx(_next_step):
		_next_step = Vector2.INF

func _find_path(goal: Vector2i) -> void:
	_path.clear()
	var start := GridMath.cell(global_position)
	var previous := {start: start}
	var frontier: Array[Vector2i] = [start]
	var index := 0

	# The escort crosses nearby paths with the player. Limit searches during teleports.

	while index < frontier.size():
		var current := frontier[index]

		if current == goal:
			while current != start:
				_path.push_front(_cell_center(current))
				current = previous[current]

			return

		index += 1

		for step: Vector2i in CARDINAL_STEPS:
			var next := current + step

			if not previous.has(next) and (next - start).length_squared() <= 144:
				if _can_step_to(_cell_center(next)):
					previous[next] = current
					frontier.append(next)

func _join_player(point: Vector2) -> void:
	var cell := GridMath.cell(point)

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
