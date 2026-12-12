class_name SpawnRule
extends Resource
enum TriggerFrequency { ALWAYS, DAILY, ONCE }
@export var actor_scene: PackedScene
@export var spawn_condition: SpawnCondition
@export_range(0.0, 1.0) var spawn_chance := 1.0
@export var frequency := TriggerFrequency.ALWAYS

func matches_event(
	event: StringName, source_position: Vector2, observer_position := Vector2.INF
) -> bool:
	return (
		spawn_condition != null
		and spawn_condition.matches(event, source_position, observer_position)
	)

func validation_errors() -> Array[String]:
	var errors: Array[String] = []

	if actor_scene == null or not actor_scene.can_instantiate():
		errors.append("A spawn requires an actor scene")

	if (
		spawn_condition == null
		or not is_finite(spawn_chance)
		or spawn_chance < 0
		or spawn_chance > 1
	):
		errors.append("Invalid spawn condition or probability")

	return errors
