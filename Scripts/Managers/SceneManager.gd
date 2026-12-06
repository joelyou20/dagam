extends Node
signal scene_loaded
signal transition_finished

const FADE_SCENE = preload("res://Scenes/FadeScene.tscn")
var scene_root: Node
var current_scene: Node
var fade_layer: FadeLayer
var is_loading := false

func _ready() -> void:
	# Enable interpolation for overworld actors that explicitly opt in.
	get_tree().root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	get_tree().physics_interpolation = true

func register_direct_zone(zone: ZoneController) -> void:
	if current_scene == zone:
		return

	scene_root = zone.get_parent()
	current_scene = zone
	_configure_player_for_zone(zone)

func can_load_scene(path: String) -> bool:
	return (
		not is_loading
		and path.begins_with("res://")
		and ResourceLoader.exists(path, "PackedScene")
		and is_instance_valid(_scene_root())
	)

func load_scene(
	path: String,
	should_fade_out := true,
	should_fade_in := true,
	spawn_point_name := "",
	fade_speed := 1.0,
	before_enter: Callable = Callable()
) -> bool:
	while is_loading:
		await transition_finished

	if not can_load_scene(path):
		return false

	var resource := load(path) as PackedScene

	if resource == null:
		return false

	var candidate: Node = resource.instantiate()

	if candidate == null:
		return false

	is_loading = true
	initialize_fade_layer()

	if should_fade_out:
		fade_layer.fade_out(fade_speed)
		await fade_layer.fade_completed

	if not is_instance_valid(scene_root):
		candidate.free()
		is_loading = false
		transition_finished.emit()

		return false

	var previous := current_scene
	var player := PlayerManager.get_player_node() as PlayerController
	var replaces_main_scene := previous != null and get_tree().current_scene == previous

	# Detach the old scene before ready callbacks read the newly loaded zone.

	if is_instance_valid(previous) and previous.get_parent() == scene_root:
		scene_root.remove_child(previous)

	if before_enter.is_valid() and not before_enter.call():
		if is_instance_valid(previous):
			scene_root.add_child(previous)

		candidate.free()
		fade_layer.instant_fade_in()
		is_loading = false
		transition_finished.emit()

		return false

	if player != null:
		for authored_player in candidate.find_children("*", "CharacterBody2D", true, false):
			if authored_player is PlayerController:
				authored_player.free()

		if is_instance_valid(previous) and previous.is_ancestor_of(player):
			player.owner = null
			player.get_parent().remove_child(player)
			candidate.add_child(player)

	current_scene = candidate
	scene_root.add_child(candidate)

	if replaces_main_scene:
		get_tree().current_scene = candidate

	_configure_player_for_zone(candidate as ZoneController)
	_position_player(candidate, spawn_point_name)

	if is_instance_valid(previous):
		previous.queue_free()

	# The tree owns the committed actors; do not retain the packed asset across a fade.

	resource = null
	scene_loaded.emit()

	if should_fade_in:
		fade_layer.fade_in(fade_speed)
		await fade_layer.fade_completed

	is_loading = false
	transition_finished.emit()

	return true

func initialize_fade_layer() -> void:
	if is_instance_valid(fade_layer) and is_instance_valid(fade_layer.color_rect):
		return

	fade_layer = FADE_SCENE.instantiate()
	get_tree().root.add_child(fade_layer)

func _scene_root() -> Node:
	if not is_instance_valid(scene_root):
		var player = PlayerManager.get_player_node()

		if is_instance_valid(player):
			scene_root = player.get_parent().get_node_or_null("SceneRoot")

	return scene_root

func _position_player(new_scene: Node, spawn_point_name: String) -> void:
	var player := PlayerManager.get_player_node() as PlayerController
	var spawn_point: Node = null

	if not spawn_point_name.is_empty():
		spawn_point = new_scene.get_node_or_null(spawn_point_name)
	elif new_scene is ZoneController:
		spawn_point = new_scene.spawn

	if is_instance_valid(player) and spawn_point is Node2D:
		position_player(spawn_point.global_position)

func position_player(point: Vector2) -> void:
	var player := PlayerManager.get_player_node() as PlayerController

	if player == null:
		return

	player.global_position = point
	player.movement.stop()

	player.reset_physics_interpolation()

	if player.camera != null:
		# The first reset samples the destination. Refresh both camera samples after clearing its lag.
		player.camera.offset = Vector2.ZERO
		player.camera.reset_smoothing()
		player.camera.reset_physics_interpolation()

func _configure_player_for_zone(zone: ZoneController) -> void:
	var player := PlayerManager.get_player_node() as PlayerController

	if zone == null or player == null:
		return

	player.movement.set_can_enter(zone.zone_manager().is_ground_walkable_at)
	var bounds := zone.terrain_world_bounds()
	var camera := player.camera

	if camera == null or not bounds.has_area():
		return

	camera.limit_left = floori(bounds.position.x)
	camera.limit_top = floori(bounds.position.y)
	camera.limit_right = ceili(bounds.end.x)
	camera.limit_bottom = ceili(bounds.end.y)
	camera.reset_smoothing()

func set_black_screen() -> void:
	initialize_fade_layer()
	fade_layer.instant_fade_out()
