class_name SceneWorldQuery
extends RefCounted
## Terrain and occupancy queries use only the explicitly supplied level.
var scene: Node
var records: Dictionary
var record_source: Callable
var definitions: Dictionary

func _init(world: Node, objects_by_id: Dictionary, card_resources: Dictionary) -> void:
	scene = world
	records = objects_by_id
	definitions = card_resources

func objects() -> Array:
	if not is_instance_valid(scene):
		return []

	var current: Dictionary = record_source.call() if record_source.is_valid() else records

	return current.values().filter(func(object): return object.scene == scene.scene_file_path)

func footprint(item: String) -> Vector2i:
	var size: Array = definitions.get(item, {}).get("footprint", [1, 1])

	return Vector2i(size[0], size[1])

func contains(point: Vector2) -> bool:
	return (
		is_instance_valid(scene)
		and scene.has_method("contains_point")
		and scene.contains_point(point)
	)

func occupied(point: Vector2, size: Vector2i, ignore := "") -> bool:
	for object in objects():
		if (
			object.id != ignore
			and object.state == "physical"
			and definitions.get(object.item, {}).get("blocks_placement", true)
			and object.position.size() == 2
			and WorldGridMath.overlap(
				point, size, WorldGridMath.position_of(object.position), object_footprint(object)
			)
		):
			return true

	if not is_instance_valid(scene):
		return false

	for node in scene.find_children("*", "Node2D", true, false):
		if (
			node.is_in_group("grid_obstacle")
			and WorldGridMath.overlap(
				point, size, node.global_position, node.get_meta("footprint", Vector2i.ONE)
			)
		):
			return true

	return false

func supported(point: Vector2, _player: CharacterBody2D) -> bool:
	return contains(point) and scene.is_walkable(point)

func object_footprint(object: Dictionary) -> Vector2i:
	var dimensions: Array = object.get("footprint", [])

	return (
		Vector2i(dimensions[0], dimensions[1]) if dimensions.size() == 2 else footprint(object.item)
	)

func wildlife_position_valid(point: Vector2, ignore := "", size := Vector2i.ONE) -> bool:
	if not point.is_finite() or not WorldGridMath.aligned(point, size):
		return false

	for index in WorldGridMath.cells(point, size):
		var center := (Vector2(index) + Vector2.ONE * 0.5) * WorldGridMath.CELL_SIZE

		if not contains(center) or not scene.is_walkable(center):
			return false

	return not occupied(point, size, ignore)
