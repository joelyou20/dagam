class_name WorldSpriteResource
extends Resource
## Inspector settings for an actor that can spawn in a level.
@export var sprite_key := ""
@export var size_in_cells := Vector2i.ONE
@export var inscription_card: CardResource
@export var actor_scene: PackedScene
@export var trigger_object_keys: PackedStringArray
@export var spawn_condition: SpawnCondition
@export_range(0.0, 1.0) var spawn_chance := 0.1
@export_range(0, 12) var spawn_radius := 3
@export var allow_source_cell := false
@export var movement: WorldSpriteAI
@export var animation: SpriteFrames

func matches_source(
	source: Dictionary, event: StringName, observer_position := Vector2.INF
) -> bool:
	return (
		spawn_condition != null
		and source.get("position", []).size() == 2
		and spawn_condition.matches(
			event, WorldGridMath.position_of(source.position), observer_position
		)
		and source.item in trigger_object_keys
	)

func spawn_offsets() -> Array[Vector2i]:
	var result: Array[Vector2i] = []

	if allow_source_cell:
		result.append(Vector2i.ZERO)

	for radius in range(1, spawn_radius + 1):
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			result.append(direction * radius)

	return result

func validation_errors() -> Array[String]:
	var errors: Array[String] = []

	if sprite_key.is_empty() or actor_scene == null or not actor_scene.can_instantiate():
		errors.append("A world sprite requires a key and an actor scene")

	if trigger_object_keys.is_empty() or "" in trigger_object_keys:
		errors.append("A world sprite requires valid trigger object keys")

	if (
		spawn_condition == null
		or not is_finite(spawn_chance)
		or spawn_chance < 0
		or spawn_chance > 1
	):
		errors.append("Invalid sprite spawn condition or probability")

	if spawn_radius < 0 or spawn_radius > 12 or (spawn_radius == 0 and not allow_source_cell):
		errors.append("Invalid sprite spawn radius")

	if size_in_cells.x < 1 or size_in_cells.y < 1:
		errors.append("Sprite dimensions in cells must be positive")

	if movement != null:
		errors.append_array(movement.validation_errors())

	if (
		animation != null
		and (not animation.has_animation(&"default") or animation.get_frame_count(&"default") == 0)
	):
		errors.append("World sprites animation requires default frames")

	return errors
