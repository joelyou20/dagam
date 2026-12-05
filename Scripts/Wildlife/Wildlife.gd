@tool
class_name WildlifeActor
extends AlchemyItem
## Actor presentation/timing; movement decisions and animation are authored Resources.
var definition: WildlifeDefinition:
	set(value):
		definition = value

		if value != null:
			card_resource = value.card
var level_occupancy: LevelGridOccupancy
var facing := Vector2.DOWN
var destination := Vector2.INF
var pause_time := 0.0
var age := 0.0
var _random := RandomNumberGenerator.new()

func _ready() -> void:
	super._ready()

	if Engine.is_editor_hint():
		return

	_random.seed = instance_id.hash()

func can_roam() -> bool:
	return definition != null and definition.movement != null

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	var player = PlayerManager.get_player_node()

	if (
		not is_instance_valid(player)
		or converting
		or InteractionHandler.is_blocked()
		or player.get_node("Interact").held_target == self
	):
		return

	age += delta
	_animate()

	if not can_roam() or level_occupancy == null or not is_instance_valid(level_occupancy.scene):
		return

	var context := _movement_context(player.global_position)

	if context == null:
		return

	if destination.is_finite():
		global_position = global_position.move_toward(
			destination, definition.movement.speed(context) * delta
		)

		if global_position.is_equal_approx(destination):
			global_position = destination
			destination = Vector2.INF

			if not AlchemyManager.ledger.move_wildlife(
				instance_id, global_position, level_occupancy.scene.scene_file_path
			):
				pause_time = definition.movement.pause_seconds

		return

	pause_time -= delta

	if pause_time <= 0:
		pause_time = definition.movement.pause_seconds
		destination = definition.movement.choose_destination(context)

		if destination.is_finite() and not destination.is_equal_approx(global_position):
			facing = global_position.direction_to(destination)

func _movement_context(threat: Vector2) -> SpriteMovementContext:
	var context := SpriteMovementContext.new()
	var record: Dictionary = AlchemyManager.ledger.objects.get(instance_id, {})

	if record.is_empty() or record.state != "physical":
		return null

	context.position = global_position
	context.anchor = WorldGrid.position_of(record.get("anchor", record.get("position", [0, 0])))
	context.facing = facing
	context.threat = threat
	context.random = _random
	context.size_in_cells = WorldGrid.get_placed_object_size_in_cells(record)
	context.can_enter = level_occupancy.can_actor_enter_grid_cells.bind(
		instance_id, context.size_in_cells
	)

	return context

func _animate() -> void:
	if definition == null or definition.animation == null:
		return

	var frames := definition.animation
	var index := (
		int(age * frames.get_animation_speed(&"default")) % frames.get_frame_count(&"default")
	)

	visual.texture = frames.get_frame_texture(&"default", index)
