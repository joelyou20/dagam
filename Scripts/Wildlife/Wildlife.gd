@tool
class_name WildlifeActor
extends AlchemyItem
## Actor presentation/timing; movement decisions and animation are authored Resources.
var definition: WildlifeDefinition:
	set(value):
		definition = value

		if value != null:
			card_resource = value.card
var world_query: SceneWorldQuery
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

	if not can_roam() or world_query == null or not is_instance_valid(world_query.scene):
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
				instance_id, global_position, world_query.scene.scene_file_path
			):
				pause_time = definition.movement.pause_seconds

		return

	pause_time -= delta

	if pause_time <= 0:
		pause_time = definition.movement.pause_seconds
		destination = definition.movement.choose_destination(context)

func _movement_context(threat: Vector2) -> WildlifeMovementContext:
	var context := WildlifeMovementContext.new()
	var record: Dictionary = AlchemyManager.ledger.objects.get(instance_id, {})

	if record.is_empty() or record.state != "physical":
		return null

	context.position = global_position
	context.anchor = WorldGrid.position_of(record.get("anchor", record.get("position", [0, 0])))
	context.threat = threat
	context.random = _random
	context.footprint = WorldGrid.object_footprint(record)
	context.can_enter = world_query.wildlife_position_valid.bind(instance_id, context.footprint)

	return context

func _animate() -> void:
	if definition == null or definition.animation == null:
		return

	var frames := definition.animation
	var index := (
		int(age * frames.get_animation_speed(&"default")) % frames.get_frame_count(&"default")
	)

	visual.texture = frames.get_frame_texture(&"default", index)
