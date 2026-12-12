@tool
class_name ZoneController
extends Node2D
## Composition boundary. Layout, navigation and placements are saved Godot nodes.
@export var terrain: TileMapLayer
@export var solids: TileMapLayer
@export var spawn: Marker2D
@export var entry_flags: Array[ZoneFlag] = []

var _zone_manager: ZoneManager

func zone_manager() -> ZoneManager:
	if _zone_manager == null:
		_zone_manager = ZoneManager.new(
			scene_file_path,
			func(): return CardManager.world_objects.records,
			CardManager.items,
			contains_point,
			can_enter,
			_has_authored_obstacle
		)

	return _zone_manager

func _has_authored_obstacle(point: Vector2, size: Vector2i) -> bool:
	for node in find_children("*", "Node2D", true, false):
		if (
			node.is_in_group("grid_obstacle")
			and GridUtil.overlap(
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

	_activate_entry_flags.call_deferred()

func _activate_entry_flags() -> void:
	while SceneManager.is_loading:
		await SceneManager.transition_finished

	if not _is_current_player_zone():
		return

	for flag in entry_flags:
		if flag == null or flag.zone_scene != scene_file_path:
			continue

		var quest := (
			QuestManager.get_quest_by_id(flag.starts_quest_id)
			if not flag.starts_quest_id.is_empty()
			else null
		)
		var completed := (
			not flag.completion_flag.is_empty() and FlagManager.is_flag_set(flag.completion_flag)
		)
		var quest_unavailable := (
			not flag.starts_quest_id.is_empty()
			and (quest == null or quest.state != QuestResource.QuestState.OPEN)
		)

		if completed or quest_unavailable:
			FlagManager.clear_zone_flag(flag)
		elif flag.prerequisite_flag.is_empty() or FlagManager.is_flag_set(flag.prerequisite_flag):
			FlagManager.arm_zone_flag(flag)

	FlagManager.activate_zone_flags(scene_file_path)

	for flag in entry_flags:
		if (
			flag == null
			or flag.zone_scene != scene_file_path
			or flag.dialogue == null
			or not FlagManager.is_flag_set(flag.saved_key())
		):
			continue

		while _is_current_player_zone() and InteractionHandler.is_blocked():
			await get_tree().process_frame

		if not _is_current_player_zone():
			return

		FlagManager.clear_zone_flag(flag)
		DialogManager.show_resource(flag.dialogue)

func _is_current_player_zone() -> bool:
	return (
		is_inside_tree()
		and SceneManager.current_scene == self
		and is_instance_valid(PlayerManager.get_player_node())
	)

func _has_authored_player() -> bool:
	for child in get_children():
		if child is PlayerController:
			return true

	return false

func terrain_world_bounds() -> Rect2:
	return ZoneManager.terrain_world_bounds(terrain)

func refresh_sprite_spawns() -> void:
	var spawner := WorldSpriteSpawner.for_zone(
		scene_file_path,
		CardManager.world_objects.records,
		zone_manager().can_actor_enter_grid_cells,
		CardManager.sprite_spawn_history.rolls,
		CardManager.random,
		PlayerManager.player.day
	)

	if not spawner.needs_spawns():
		return

	var result := CardManager.apply_and_save(
		func(): return {"ok": true, "spawned": spawner.spawn_for_zone_visit()}, false
	)

	if result.ok and result.spawned > 0:
		CardManager.state_restored.emit()

func contains_point(point: Vector2) -> bool:
	return ZoneManager.layer_has_tile_at(point, terrain)

func can_enter(point: Vector2) -> bool:
	return ZoneManager.is_terrain_walkable_at(point, terrain, solids)

func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()

	if terrain == null:
		warnings.append("Assign the ground TileMapLayer.")

	if spawn == null:
		warnings.append("Assign a player spawn Marker2D.")

	return warnings
