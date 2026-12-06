class_name ZoneManager
extends RefCounted
## Terrain and occupancy queries use only the explicitly supplied zone.
var scene_path: String
var _records: Callable
var _has_ground: Callable
var _is_walkable: Callable
var _authored_obstacles: Callable
var _cards_by_world_key: Dictionary

func _init(
	path: String,
	read_records: Callable,
	cards: Dictionary,
	has_ground: Callable = Callable(),
	is_walkable: Callable = Callable(),
	authored_obstacles: Callable = Callable()
) -> void:
	scene_path = path
	_records = read_records
	_cards_by_world_key = cards
	_has_ground = has_ground
	_is_walkable = is_walkable
	_authored_obstacles = authored_obstacles

func get_zone_object_records() -> Array:
	if not _records.is_valid():
		return []

	var current: Dictionary = _records.call()

	return current.values().filter(func(object): return object.scene == scene_path)

func object_size_in_cells(object: Dictionary) -> Vector2i:
	return get_placed_object_size_in_cells(object, _cards_by_world_key)

static func _configured_object_size_in_cells(world_key: String, cards: Dictionary) -> Vector2i:
	var size: Array = cards.get(world_key, {}).get("size_in_cells", [1, 1])

	return Vector2i(size[0], size[1])

func has_ground_tile_at(point: Vector2) -> bool:
	return _has_ground.is_valid() and _has_ground.call(point)

func has_placement_obstacle_in_cells(point: Vector2, size: Vector2i, ignore := "") -> bool:
	for object in get_zone_object_records():
		if (
			object.id != ignore
			and object.state == "physical"
			and _cards_by_world_key.get(object.item, {}).get("blocks_placement", true)
			and object.position.size() == 2
			and GridMath.overlap(
				point, size, GridMath.position_of(object.position), object_size_in_cells(object)
			)
		):
			return true

	return _authored_obstacles.is_valid() and _authored_obstacles.call(point, size)

func is_ground_walkable_at(point: Vector2) -> bool:
	return _is_walkable.is_valid() and _is_walkable.call(point)

static func terrain_world_bounds(terrain: TileMapLayer) -> Rect2:
	if terrain == null:
		return Rect2()

	var cells := terrain.get_used_rect()
	var first := terrain.to_global(Vector2(cells.position) * GridMath.CELL_SIZE)
	var last := terrain.to_global(Vector2(cells.end) * GridMath.CELL_SIZE)

	return Rect2(first, last - first).abs()

static func layer_has_tile_at(point: Vector2, layer: TileMapLayer) -> bool:
	return (
		layer != null and layer.get_cell_source_id(layer.local_to_map(layer.to_local(point))) >= 0
	)

static func is_terrain_walkable_at(
	point: Vector2, terrain: TileMapLayer, solids: TileMapLayer
) -> bool:
	if not layer_has_tile_at(point, terrain) or layer_has_tile_at(point, solids):
		return false

	var tile := terrain.get_cell_tile_data(terrain.local_to_map(terrain.to_local(point)))

	if tile == null:
		return false

	var layer := terrain.tile_set.get_custom_data_layer_by_name("walkable")

	return layer < 0 or tile.get_custom_data_by_layer_id(layer) == true

static func get_placed_object_size_in_cells(object: Dictionary, cards: Dictionary) -> Vector2i:
	var dimensions: Array = object.get("size_in_cells", [])

	return (
		Vector2i(dimensions[0], dimensions[1])
		if dimensions.size() == 2
		else _configured_object_size_in_cells(object.item, cards)
	)

func can_place_from(
	player_position: Vector2, point: Vector2, size := Vector2i.ONE, ignore := ""
) -> bool:
	if (
		not point.is_finite()
		or player_position.distance_to(point) > GridMath.CELL_SIZE * 5
		or GridMath.overlap(point, size, GridMath.snap(player_position), Vector2i.ONE)
	):
		return false

	return can_actor_enter_grid_cells(point, ignore, size)

func can_actor_enter_grid_cells(point: Vector2, ignore := "", size := Vector2i.ONE) -> bool:
	if not point.is_finite() or not GridMath.aligned(point, size):
		return false

	for index in GridMath.cells(point, size):
		var center := (Vector2(index) + Vector2.ONE * 0.5) * GridMath.CELL_SIZE

		if not is_ground_walkable_at(center):
			return false

	return not has_placement_obstacle_in_cells(point, size, ignore)
