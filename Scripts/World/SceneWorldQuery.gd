class_name SceneWorldQuery
extends RefCounted
## Physics and occupancy are scoped to one authored scene, never the whole tree.
var scene: Node
var records: Dictionary
var definitions: Dictionary

func _init(world: Node, objects_by_id: Dictionary, item_definitions: Dictionary) -> void:
	scene = world
	records = objects_by_id
	definitions = item_definitions

func objects() -> Array:
	if not is_instance_valid(scene):
		return []

	var path := scene.scene_file_path

	return records.values().filter(func(object): return object.scene == path)

func footprint(item: String) -> Vector2i:
	var size: Array = definitions.get(item, {}).get("footprint", [1, 1])

	return Vector2i(size[0], size[1])

func contains(point: Vector3) -> bool:
	var region = (
		scene.get_meta("grid_region")
		if is_instance_valid(scene) and scene.has_meta("grid_region")
		else null
	)

	return region == null or region.contains(point)

func occupied(point: Vector3, size: Vector2i, ignore := "") -> bool:
	for object in objects():
		if (
			object.id != ignore
			and object.state == "physical"
			and definitions.get(object.item, {}).get("blocks_placement", true)
			and object.position.size() == 3
			and WorldGrid.overlap(
				point, size, WorldGrid.position_of(object.position), footprint(object.item)
			)
		):
			return true

	if not is_instance_valid(scene):
		return false

	for node in scene.find_children("*", "Node3D", true, false):
		if (
			node.is_in_group("grid_obstacle")
			and WorldGrid.overlap(
				point, size, node.global_position, node.get_meta("footprint", Vector2i.ONE)
			)
		):
			return true

	return false

func supported(point: Vector3, player: CharacterBody3D) -> bool:
	var hit := _floor_hit(point, player)

	return (
		not hit.is_empty()
		and hit.collider.is_in_group("grid_floor")
		and hit.normal.y > 0.995
		and absf(point.y - hit.position.y - WorldGrid.SURFACE_OFFSET) < 0.035
	)

func farmable(point: Vector3, player: CharacterBody3D) -> bool:
	var hit := _floor_hit(point, player)

	if hit.is_empty() or not hit.collider.is_in_group("farmable_floor"):
		return false

	for node in scene.find_children("*", "Node3D", true, false):
		if node.is_in_group("unfarmable_area") and node.contains(point):
			return false

	return true

func _floor_hit(point: Vector3, player: CharacterBody3D) -> Dictionary:
	if not is_instance_valid(player) or not is_instance_valid(scene):
		return {}

	var ray := PhysicsRayQueryParameters3D.create(
		point + Vector3.UP * 0.1, point - Vector3.UP * 0.15, 1
	)

	ray.exclude = [player.get_rid()]
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)

	if not hit.is_empty() and not scene.is_ancestor_of(hit.collider):
		return {}

	return hit
