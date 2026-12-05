class_name WildlifeDefinition
extends Resource
## Shared species configuration. Spawn rolls and positions belong to the session.
@export var card: CardResource
@export var actor_scene: PackedScene
@export var source_cards: Array[CardResource] = []
@export var spawn_condition: SpawnCondition
@export_range(0.0, 1.0) var spawn_chance := 0.1
@export_range(0, 12) var spawn_radius := 3
@export var allow_source_cell := false
@export var movement: WorldSpriteAI
@export var animation: SpriteFrames

func source_key() -> String:
	return card.world_key if card != null else ""

func matches_source(
	source: Dictionary, event: StringName, observer_position := Vector2.INF
) -> bool:
	return (
		spawn_condition != null
		and source.get("position", []).size() == 2
		and spawn_condition.matches(
			event, WorldGridMath.position_of(source.position), observer_position
		)
		and source_cards.any(func(value): return value.world_key == source.item)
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

	if source_key().is_empty() or actor_scene == null or not actor_scene.can_instantiate():
		errors.append("Wildlife requires a card and actor scene")

	if (
		source_cards.is_empty()
		or source_cards.any(func(value): return value == null or value.world_key.is_empty())
	):
		errors.append("Wildlife requires valid source cards")

	if (
		spawn_condition == null
		or not is_finite(spawn_chance)
		or spawn_chance < 0
		or spawn_chance > 1
	):
		errors.append("Invalid wildlife spawn event or probability")

	if spawn_radius < 0 or spawn_radius > 12 or (spawn_radius == 0 and not allow_source_cell):
		errors.append("Wildlife requires a bounded spawn footprint")

	if card != null and (card.footprint.x < 1 or card.footprint.y < 1):
		errors.append("Invalid wildlife card footprint")

	if movement != null:
		errors.append_array(movement.validation_errors())

	if (
		animation != null
		and (not animation.has_animation(&"default") or animation.get_frame_count(&"default") == 0)
	):
		errors.append("Wildlife animation requires default frames")

	return errors
