extends "res://Tests/World/CardWorldFixture.gd"
const AREA_ROOT := "res://Scenes/Environments/Arrival/"
const AREAS := ["Dock", "ForestPath", "HomeExterior", "PlayerHome", "HomeBasement"]
const RETURN_MARKERS := {
	"Dock": ["PlayerSpawn", "FromForest"],
	"ForestPath": ["PlayerSpawn", "FromDock", "FromHome"],
	"HomeExterior": ["PlayerSpawn", "FromForest", "FromHome"],
	"PlayerHome": ["PlayerSpawn", "FromGarden", "FromBasement"],
	"HomeBasement": ["PlayerSpawn", "FromHome"]
}
var _regions := {}
var _visited := {}

func run() -> void:
	AlchemyManager.save_path = "user://arrival-collection.json"
	check(AlchemyManager.load_collection({}, false), "Arrival test starts with a fresh collection")
	AlchemyManager.random.seed = 19

	for area in AREAS:
		_check_authored_scene(area)

	world = load(AREA_ROOT + "Dock.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(1.2)
	player = PlayerManager.get_player_node()
	check(player != null and player.get_parent() == world, "Dock owns a reusable Player instance")
	check(SceneManager.current_scene == world, "Dock works when opened directly")
	_check_dock_dialogue()
	await _check_player_step(world, _reachable_cells(world))
	var open_collection := InputEventAction.new()

	open_collection.action = &"toggle_inventory_menu"
	open_collection.pressed = true
	Input.parse_input_event(open_collection)
	await pause()
	check(MenuManager.menu_ui != null and MenuManager.menu_ui.visible, "Dock player opens the menu")
	MenuManager.hide_menu(true)

	for area in AREAS:
		await _check_live_area(area)

	await _check_cellar_key()
	await _check_travel()
	await _check_inscription_and_rest()
	await _check_save_return()
	SceneManager.current_scene.queue_free()
	await pause()
	print("Arrival area navigation and integration checks passed: ", checks)
	get_tree().quit()

func _check_dock_dialogue() -> void:
	for actor_name in ["Mayor", "FerryCaptain"]:
		var actor := world.get_node("Characters/" + actor_name) as Interactable
		var visual := actor.get_node("Visual") as AnimatedSprite2D
		var passage: WorldText = actor.passage

		check(world.can_enter(actor.position), actor_name + " stands on walkable dock terrain")

		for animation in ["idle", "walk"]:
			for direction in ["down", "up", "left", "right"]:
				var clip: String = animation + "_" + direction

				check(
					(
						visual.sprite_frames.has_animation(clip)
						and visual.sprite_frames.get_frame_count(clip) == 4
					),
					actor_name + " provides four frames for " + clip
				)

		for expression in [&"surprised", &"thinking", &"angry", &"laughing", &"sad"]:
			check(
				passage.portraits.expressions.get(expression) is Texture2D,
				actor_name + " has a portrait for " + expression
			)

		actor.interact()
		var dialog := DialogManager.dialog_ui

		check(
			(
				dialog.portrait.visible
				and dialog.portrait.texture == passage.portraits.default_portrait
			),
			actor_name + " opens with the default portrait"
		)
		actor.interact()
		actor.interact()
		check(
			dialog.portrait.texture == passage.portraits.expressions[passage.line_expressions[1]],
			actor_name + " changes expression when the second line starts"
		)
		dialog.hide_ui()

	var plain := WorldText.new()

	plain.lines = ["An unsigned note."]
	preload("res://Scripts/World/WorldConversations.gd").show_text(plain)
	check(
		(
			not DialogManager.dialog_ui.portrait.visible
			and DialogManager.dialog_ui.portrait.texture == null
		),
		"Portrait-free conversations clear the previous speaker's portrait"
	)
	DialogManager.dialog_ui.hide_ui()

func _check_authored_scene(area: String) -> void:
	var path := AREA_ROOT + area + ".tscn"
	var packed := load(path) as PackedScene

	check(packed != null, area + " is saved as an editable PackedScene")
	var zone := packed.instantiate() as WorldZoneController

	check(zone != null, area + " uses the shared overworld zone contract")
	check(zone.terrain != null and zone.spawn != null, area + " assigns terrain and spawn")
	check(zone.terrain.get_used_cells().size() >= 200, area + " contains saved painted terrain")
	check(
		zone.terrain.tile_set.resource_path.begins_with("res://Resources/Terrain/Approved/"),
		area + " uses the accepted artwork TileSet"
	)
	check(zone.region != null, area + " has an authored region")
	check(not _regions.has(zone.region.resource_path), area + " owns a distinct region")
	_regions[zone.region.resource_path] = true
	var items := zone.get_node("WorldItems")

	check(items.region == zone.region, area + " uses one region for world-card registration")
	check(items.authored == zone.get_node("Objects"), area + " registers saved object placements")
	check(
		zone.find_children("*", "Node3D", true, false).is_empty(),
		area + " has no hidden 3D scenery or runtime map builder"
	)
	var ids := {}

	for actor in zone.get_node("Objects").find_children("*", "Node2D", true, false):
		if not actor is AlchemyItem:
			continue

		check(actor.card_resource != null, area + " sources use reusable card Resources")
		check(
			not actor.source_id.is_empty() and not ids.has(actor.source_id),
			area + " source IDs are authored and unique"
		)
		ids[actor.source_id] = true

	check(ids.size() >= 2, area + " has inscribable subjects")

	for marker_name in RETURN_MARKERS[area]:
		var marker := zone.get_node_or_null(marker_name) as Marker2D

		check(marker != null, area + " saves return marker " + marker_name)
		check(zone.can_enter(marker.position), area + " return marker lies on walkable ground")

	for node in zone.find_children("*", "Node2D", true, false):
		if node.get("target_scene") == null or str(node.target_scene).is_empty():
			continue

		var target := load(node.target_scene) as PackedScene

		check(target != null, area + " links to an existing zone")
		var destination := target.instantiate()

		check(
			destination.get_node_or_null(node.spawn_point_name) is Marker2D,
			area + " transition resolves its destination marker"
		)
		destination.free()

	zone.free()

func _check_live_area(area: String) -> void:
	check(
		await SceneManager.load_scene(AREA_ROOT + area + ".tscn", false, false, "PlayerSpawn"),
		area + " loads through the shared scene manager"
	)
	await pause(.15)
	var zone: WorldZoneController = SceneManager.current_scene
	var reachable := _reachable_cells(zone)

	check(not reachable.is_empty(), area + " player spawn has physical clearance")
	_visited[area] = reachable.size()

	for marker_name in RETURN_MARKERS[area]:
		var marker: Marker2D = zone.get_node(marker_name)
		var cell := zone.terrain.local_to_map(zone.terrain.to_local(marker.global_position))

		check(
			reachable.has(cell) and _clear_at(marker.global_position),
			area + " return marker is connected and has player-sized clearance: " + marker_name
		)
		_check_auto_exit_clearance(zone, marker)

	for node in zone.find_children("*", "Node2D", true, false):
		if node.get("target_scene") == null or str(node.target_scene).is_empty():
			continue

		check(
			_can_reach_exit(zone, reachable, node), area + " exit can be approached: " + node.name
		)

	if area == "Dock":
		await _check_player_step(zone, reachable)

func _clear_at(point: Vector2) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()

	query.shape = player.get_node("CollisionShape2D").shape
	query.transform = Transform2D(0, point)
	query.collision_mask = 1
	query.exclude = [player.get_rid()]

	return player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()

func _reachable_cells(zone: WorldZoneController) -> Dictionary:
	var clear := {}

	for cell in zone.terrain.get_used_cells():
		var point := zone.terrain.to_global(zone.terrain.map_to_local(cell))

		if zone.can_enter(point) and _clear_at(point):
			clear[cell] = point

	var first := zone.terrain.local_to_map(zone.terrain.to_local(zone.spawn.global_position))
	var reached := {}

	if not clear.has(first):
		return reached

	var pending: Array[Vector2i] = [first]
	var cursor := 0

	reached[first] = true

	while cursor < pending.size():
		var cell := pending[cursor]

		cursor += 1

		for direction in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
			var next: Vector2i = cell + direction

			if reached.has(next) or not clear.has(next):
				continue

			if player.test_move(Transform2D(0, clear[cell]), clear[next] - clear[cell]):
				continue

			reached[next] = true
			pending.append(next)

	return reached

func _check_auto_exit_clearance(zone: WorldZoneController, marker: Marker2D) -> void:
	for node in zone.find_children("*", "Node2D", true, false):
		if node.get("auto_transition") != true:
			continue

		var collision := node.get_node("Area2D").get_child(0) as CollisionShape2D
		var local := collision.to_local(marker.global_position)

		check(
			not collision.shape.get_rect().grow(9).has_point(local),
			zone.name + " return spawn cannot immediately re-enter " + node.name
		)

func _can_reach_exit(zone: WorldZoneController, reached: Dictionary, exit: Node2D) -> bool:
	var collision := exit.get_node("Area2D").get_child(0) as CollisionShape2D
	var automatic: bool = exit.auto_transition

	for cell in reached:
		var point := zone.terrain.to_global(zone.terrain.map_to_local(cell))
		var local := collision.to_local(point)

		if collision.shape.get_rect().grow(0 if automatic else 9).has_point(local):
			return true

	return false

func _check_player_step(zone: WorldZoneController, reached: Dictionary) -> void:
	var first := zone.terrain.local_to_map(zone.terrain.to_local(player.global_position))

	for direction in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var next: Vector2i = first + direction

		if not reached.has(next):
			continue

		var point := zone.terrain.to_global(zone.terrain.map_to_local(first))
		var destination := zone.terrain.to_global(zone.terrain.map_to_local(next))

		if player.test_move(Transform2D(0, point), destination - point):
			continue

		player.global_position = point
		player.get_node("Movement").stop()
		var action: String = {
			Vector2i.UP: "move_up",
			Vector2i.RIGHT: "move_right",
			Vector2i.DOWN: "move_down",
			Vector2i.LEFT: "move_left"
		}[direction]

		Input.action_press(action)
		await pause(.1)
		Input.action_release(action)
		await pause(.3)
		check(
			player.global_position.distance_to(destination) < .5,
			"Player can complete an actual movement step along the arrival jetty"
		)

		return

	check(false, "Arrival jetty has a clear movement step")

func _check_cellar_key() -> void:
	FlagManager.set_flag("arrival/cellar-key", false)
	check(
		await SceneManager.load_scene(AREA_ROOT + "PlayerHome.tscn", false, false, "FromGarden"),
		"Cottage loads with an undiscovered cellar key"
	)
	var cottage := SceneManager.current_scene
	var gate: Interactable = cottage.get_node("ToBasement")

	gate.interact()
	await pause(.1)
	check(
		SceneManager.current_scene == cottage, "The cellar cannot be entered before finding its key"
	)
	check(DialogManager.is_showing_dialog(), "A locked cellar gives ordinary dialogue feedback")
	DialogManager.dialog_ui.hide_ui()
	check(
		await SceneManager.load_scene(AREA_ROOT + "HomeExterior.tscn", false, false, "FromHome"),
		"Garden can be investigated independently"
	)
	var key: Interactable = SceneManager.current_scene.get_node("GardenKey")

	check(key.visible, "The unclaimed garden key is present")
	key.interact()
	await pause(.1)
	check(
		FlagManager.is_flag_set("arrival/cellar-key"),
		"Investigating the garden key latches its persistent flag"
	)
	check(not key.visible, "The claimed key no longer remains as an interactable pickup")
	DialogManager.dialog_ui.hide_ui()
	check(
		await SceneManager.load_scene(AREA_ROOT + "PlayerHome.tscn", false, false, "FromGarden"),
		"The key does not depend on the garden scene staying loaded"
	)
	gate = SceneManager.current_scene.get_node("ToBasement")
	gate.interact()
	await pause(.7)
	check(
		SceneManager.current_scene.scene_file_path == AREA_ROOT + "HomeBasement.tscn",
		"Finding the key unlocks the actual cellar transition"
	)
	check(
		player.global_position == SceneManager.current_scene.get_node("FromHome").global_position,
		"The unlocked cellar transition uses its saved stair landing"
	)

func _check_travel() -> void:
	for connection in [
		["Dock", "ToForest"],
		["ForestPath", "ToHome"],
		["HomeExterior", "ToInterior"],
		["PlayerHome", "ToBasement"],
		["HomeBasement", "ToHome"],
		["PlayerHome", "ToGarden"],
		["HomeExterior", "ToForest"],
		["ForestPath", "ToDock"]
	]:
		check(
			await SceneManager.load_scene(
				AREA_ROOT + connection[0] + ".tscn", false, false, "PlayerSpawn"
			),
			"Route loads " + connection[0]
		)
		var exit: Node2D = SceneManager.current_scene.find_child(connection[1], true, false)
		var destination: String = exit.target_scene
		var marker_name: String = exit.spawn_point_name

		check(
			await SceneManager.load_scene(destination, false, false, marker_name),
			"Route crosses " + connection[0] + ":" + connection[1]
		)
		await pause(.08)
		check(
			(
				player.global_position
				== SceneManager.current_scene.get_node(marker_name).global_position
			),
			"Route places the player at its named destination"
		)
		check(not SceneManager.is_loading, "A return marker does not start another transition")

func _check_inscription_and_rest() -> void:
	check(
		await SceneManager.load_scene(AREA_ROOT + "Dock.tscn", false, false, "PlayerSpawn"),
		"Dock reloads for inscription"
	)
	await pause()
	var source: AlchemyItem

	for actor in SceneManager.current_scene.get_node("Objects").get_children():
		if actor is AlchemyItem and actor.item_id == "rock":
			source = actor
			break

	check(source != null, "Arrival beach provides a familiar inscribable rock")
	var quantity: int = AlchemyManager.quantity(source.card_resource.id)
	var identity := source.get_instance_id()
	var stamina: int = AlchemyManager.progress.state.stamina

	check(
		AlchemyManager.transform(source.instance_id, source.item_id).ok,
		"Arrival subject can be inscribed"
	)
	check(
		AlchemyManager.quantity(source.card_resource.id) == quantity + 1,
		"Inscription grants its exact card"
	)
	check(
		source.get_instance_id() == identity and source.visible,
		"Inscription leaves the physical source in place"
	)
	check(AlchemyManager.progress.state.stamina < stamina, "Arrival inscription spends stamina")
	check(
		await SceneManager.load_scene(AREA_ROOT + "PlayerHome.tscn", false, false, "FromGarden"),
		"Cottage can be reached before resting"
	)
	var bed: AlchemyItem

	for actor in SceneManager.current_scene.get_node("Objects").get_children():
		if actor is AlchemyItem and actor.item_id == "bed":
			bed = actor
			break

	check(bed != null and bed.item_id == "bed", "The cottage uses the shared inscribable bed scene")
	var day: int = AlchemyManager.progress.state.day

	check(AlchemyManager.world_action("sleep").ok, "The shared rest action succeeds in the cottage")
	check(AlchemyManager.progress.state.day == day + 1, "Cottage rest advances the day")
	check(
		AlchemyManager.progress.state.stamina > stamina - 10, "Cottage rest restores spent stamina"
	)

func _check_save_return() -> void:
	check(
		GameStateManager.save_game_to_file("user://arrival.dat"),
		"Arrival location and collection save"
	)
	var original := player.global_position

	player.global_position += Vector2(32, 0)
	FlagManager.set_flag("arrival/cellar-key", false)
	check(await GameStateManager.load_game_from_file("user://arrival.dat"), "Arrival save reloads")
	check(player.global_position == original, "Save restores the cottage return position")
	check(FlagManager.is_flag_set("arrival/cellar-key"), "Save restores the discovered cellar key")
