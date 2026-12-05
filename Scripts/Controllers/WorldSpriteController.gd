@tool
class_name WorldSpriteController
extends AlchemyItem
## Actor presentation/timing; movement decisions and animation are authored Resources.
@export var sprite_resource: WorldSpriteResource:
	set(value):
		sprite_resource = value

		if value != null:
			card_resource = value.inscription_card
var world_placement: WorldPlacement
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

func size_in_grid_cells() -> Vector2i:
	return sprite_resource.size_in_cells if sprite_resource != null else super.size_in_grid_cells()

func can_roam() -> bool:
	return sprite_resource != null and sprite_resource.movement != null

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	var player := PlayerManager.get_player_node() as PlayerController

	if (
		not is_instance_valid(player)
		or converting
		or InteractionHandler.is_blocked()
		or player.interaction.held_target == self
	):
		return

	age += delta
	_animate()

	if not can_roam() or world_placement == null or not is_instance_valid(world_placement.scene):
		return

	var context := _movement_context(player.global_position)

	if context == null:
		return

	if destination.is_finite():
		global_position = global_position.move_toward(
			destination, sprite_resource.movement.speed(context) * delta
		)

		if global_position.is_equal_approx(destination):
			global_position = destination
			destination = Vector2.INF

			if not AlchemyManager.world_objects.move_spawned_sprite(
				instance_id,
				global_position,
				world_placement.scene.scene_file_path,
				context.size_in_cells
			):
				pause_time = sprite_resource.movement.pause_seconds

		return

	pause_time -= delta

	if pause_time <= 0:
		pause_time = sprite_resource.movement.pause_seconds
		destination = sprite_resource.movement.choose_destination(context)

		if destination.is_finite() and not destination.is_equal_approx(global_position):
			facing = global_position.direction_to(destination)

func _movement_context(threat: Vector2) -> SpriteMovementContext:
	var context := SpriteMovementContext.new()
	var record: Dictionary = AlchemyManager.world_objects.records.get(instance_id, {})

	if record.is_empty() or record.state != "physical":
		return null

	context.position = global_position
	context.anchor = WorldGrid.position_of(record.get("anchor", record.get("position", [0, 0])))
	context.facing = facing
	context.threat = threat
	context.random = _random
	context.size_in_cells = size_in_grid_cells()
	context.can_enter = world_placement.can_actor_enter_grid_cells.bind(
		instance_id, context.size_in_cells
	)

	return context

func _animate() -> void:
	if sprite_resource == null or sprite_resource.animation == null:
		return

	var frames := sprite_resource.animation
	var index := (
		int(age * frames.get_animation_speed(&"default")) % frames.get_frame_count(&"default")
	)

	visual.texture = frames.get_frame_texture(&"default", index)
