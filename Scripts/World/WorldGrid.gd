class_name WorldGrid
extends WorldGridMath
## Application queries over the shared grid geometry.

static func get_placed_object_size_in_cells(object: Dictionary) -> Vector2i:
	return WorldPlacement.get_placed_object_size_in_cells(object, AlchemyManager.items)

static func can_place(point: Vector2, size := ONE, ignore := "") -> bool:
	var player = PlayerManager.get_player_node()

	if not is_instance_valid(player) or not point.is_finite() or not aligned(point, size):
		return false

	if (
		player.global_position.distance_to(point) > CELL_SIZE * 5
		or overlap(point, size, snap(player.global_position), ONE)
	):
		return false

	return world_placement().can_actor_enter_grid_cells(point, ignore, size)

static func is_ground_walkable_at(point: Vector2) -> bool:
	return world_placement().is_ground_walkable_at(point)

static func has_placement_obstacle_in_cells(point: Vector2, size: Vector2i, ignore := "") -> bool:
	return world_placement().has_placement_obstacle_in_cells(point, size, ignore)

static func has_ground_tile_at(point: Vector2) -> bool:
	return world_placement().has_ground_tile_at(point)

static func world_placement() -> WorldPlacement:
	return WorldPlacement.new(
		SceneManager.current_scene, AlchemyManager.world_objects.records, AlchemyManager.items
	)
