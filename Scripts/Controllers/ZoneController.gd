@tool
class_name ZoneController
extends Node2D
## Composition boundary. Layout, navigation and placements are saved Godot nodes.
@export var terrain: TileMapLayer
@export var solids: TileMapLayer
@export var spawn: Marker2D

var _zone_manager: ZoneManager

func zone_manager() -> ZoneManager:
	if _zone_manager == null:
		_zone_manager = ZoneManager.new(
			scene_file_path,
			func(): return AlchemyManager.world_objects.records,
			AlchemyManager.items,
			contains_point,
			can_enter,
			_has_authored_obstacle
		)

	return _zone_manager

func _has_authored_obstacle(point: Vector2, size: Vector2i) -> bool:
	for node in find_children("*", "Node2D", true, false):
		if (
			node.is_in_group("grid_obstacle")
			and GridMath.overlap(
				point, size, node.global_position, node.get_meta("size_in_cells", Vector2i.ONE)
			)
		):
			return true

	return false

func _ready() -> void:
	if Engine.is_editor_hint():
		return

	if get_parent() == get_tree().root and _has_authored_player():
		SceneManager.register_direct_zone(self)

func _has_authored_player() -> bool:
	for child in get_children():
		if child is PlayerController:
			return true

	return false

func terrain_world_bounds() -> Rect2:
	if terrain == null:
		return Rect2()

	var cells := terrain.get_used_rect()
	var first := terrain.to_global(Vector2(cells.position) * GridMath.CELL_SIZE)
	var last := terrain.to_global(Vector2(cells.end) * GridMath.CELL_SIZE)

	return Rect2(first, last - first).abs()

func refresh_sprite_spawns() -> void:
	var spawner := WorldSpriteSpawner.for_zone(
		scene_file_path,
		AlchemyManager.world_objects.records,
		zone_manager().can_actor_enter_grid_cells,
		AlchemyManager.sprite_spawn_history.rolls,
		AlchemyManager.random,
		PlayerManager.player.day
	)

	if not spawner.needs_spawns():
		return

	var result := AlchemyManager.apply_and_save(
		func(): return {"ok": true, "spawned": spawner.spawn_for_zone_visit()}, false
	)

	if result.ok and result.spawned > 0:
		AlchemyManager.state_restored.emit()

func contains_point(point: Vector2) -> bool:
	return (
		terrain != null
		and terrain.get_cell_source_id(terrain.local_to_map(terrain.to_local(point))) >= 0
	)

func can_enter(point: Vector2) -> bool:
	if not contains_point(point):
		return false

	if (
		solids != null
		and solids.get_cell_source_id(solids.local_to_map(solids.to_local(point))) >= 0
	):
		return false

	var tile := terrain.get_cell_tile_data(terrain.local_to_map(terrain.to_local(point)))

	return tile != null and _terrain_flag(tile, "walkable", true)

func _terrain_flag(tile: TileData, key: String, fallback: bool) -> bool:
	for layer in range(terrain.tile_set.get_custom_data_layers_count()):
		if terrain.tile_set.get_custom_data_layer_name(layer) == key:
			return tile.get_custom_data_by_layer_id(layer) == true

	return fallback

func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()

	if terrain == null:
		warnings.append("Assign the ground TileMapLayer.")

	if spawn == null:
		warnings.append("Assign a player spawn Marker2D.")

	return warnings
