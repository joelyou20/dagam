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

	var player := PlayerManager.get_player_node() as CharacterBody2D

	if player != null:
		player.global_position = spawn.global_position
		var camera: Camera2D = player.get_node("Camera2D")
		var bounds := terrain.get_used_rect()

		camera.limit_left = bounds.position.x * int(WorldGrid.CELL_SIZE)
		camera.limit_top = bounds.position.y * int(WorldGrid.CELL_SIZE)
		camera.limit_right = bounds.end.x * int(WorldGrid.CELL_SIZE)
		camera.limit_bottom = bounds.end.y * int(WorldGrid.CELL_SIZE)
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

	return tile != null and tile.get_custom_data("walkable")

func is_farmable(point: Vector2) -> bool:
	var tile := terrain.get_cell_tile_data(terrain.local_to_map(terrain.to_local(point)))

	return is_walkable(point) and tile != null and tile.get_custom_data("farmable")
