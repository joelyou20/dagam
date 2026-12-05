@tool
class_name OverworldLevel
extends Node2D
## Composition boundary. Layout, navigation and placements are saved Godot nodes.
@export var region: WorldRegion
@export var terrain: TileMapLayer
@export var solids: TileMapLayer
@export var spawn: Marker2D

func _enter_tree() -> void:
	if not Engine.is_editor_hint():
		AlchemyManager.region = region

func _ready() -> void:
	if Engine.is_editor_hint():
		return

	if get_parent() == get_tree().root and _has_authored_player():
		SceneManager.register_direct_level(self)

	var player := PlayerManager.get_player_node() as PlayerController

	if player != null:
		configure_player(player)

func _has_authored_player() -> bool:
	for child in get_children():
		if child is PlayerController:
			return true

	return false

func configure_player(player: PlayerController) -> void:
	player.movement.set_walkable_ground(is_walkable)

	var camera := player.get_node_or_null("Camera2D") as Camera2D

	if camera == null or terrain == null:
		return

	var bounds := terrain.get_used_rect()
	var first := terrain.to_global(Vector2(bounds.position) * WorldGrid.CELL_SIZE)
	var last := terrain.to_global(Vector2(bounds.end) * WorldGrid.CELL_SIZE)

	camera.limit_left = floori(first.x)
	camera.limit_top = floori(first.y)
	camera.limit_right = ceili(last.x)
	camera.limit_bottom = ceili(last.y)
	camera.reset_smoothing()

func contains_point(point: Vector2) -> bool:
	return (
		terrain != null
		and terrain.get_cell_source_id(terrain.local_to_map(terrain.to_local(point))) >= 0
	)

func is_walkable(point: Vector2) -> bool:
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

	if region == null:
		warnings.append("Assign this level's WorldRegion Resource.")

	return warnings
