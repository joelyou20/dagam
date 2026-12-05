class_name ZoneGrid
extends GridMath
## Application queries over the shared grid geometry.

static func is_ground_walkable_at(point: Vector2) -> bool:
	return zone_query().is_ground_walkable_at(point)

static func has_placement_obstacle_in_cells(point: Vector2, size: Vector2i, ignore := "") -> bool:
	return zone_query().has_placement_obstacle_in_cells(point, size, ignore)

static func has_ground_tile_at(point: Vector2) -> bool:
	return zone_query().has_ground_tile_at(point)

static func zone_query() -> ZoneManager:
	var zone := SceneManager.current_scene as WorldZoneController

	return zone.zone_query() if is_instance_valid(zone) else ZoneManager.new(null, {}, {})
