extends "res://Tests/World/CardWorldFixture.gd"
const AREA_ROOT := "res://Scenes/Environments/"
const LESSON_FLAG = preload("res://Resources/Flags/forest_inscription.tres")
const LESSON_QUEST := "FIRST_INSCRIPTIONS"
const AREAS := ["FerryDock", "ForestPath", "HomeExterior", "PlayerHome", "HomeBasement"]
const RETURN_MARKERS := {
	"FerryDock": ["PlayerSpawn", "FromForest"],
	"ForestPath": ["PlayerSpawn", "FromDock", "FromHome", "FromTown"],
	"HomeExterior": ["PlayerSpawn", "FromForest", "FromHome"],
	"PlayerHome": ["PlayerSpawn", "FromGarden", "FromBasement"],
	"HomeBasement": ["PlayerSpawn", "FromHome"]
}
var _visited := {}

func run() -> void:
	CardManager.save_path = "user://ferry_dock-collection.json"
	check(CardManager.load_collection({}, false), "Ferry Dock test starts with a fresh collection")
	CardManager.random.seed = 19

	for area in AREAS:
		_check_authored_scene(area)

	world = load(AREA_ROOT + "FerryDock.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(1.2)
	player = PlayerManager.get_player_node()
	check(player != null and player.get_parent() == world, "Dock owns a reusable Player instance")
	check(SceneManager.current_scene == world, "Dock works when opened directly")
	await _check_locked_forest_exit()
	_check_dock_dialogue()
	await _check_mayor_escort()
	world = SceneManager.current_scene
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
	await _check_mythicat_release()
	await _check_axe_shortcut()
	await _check_town()
	await _check_travel()
	await _check_inscription_and_rest()
	await _check_save_return()
	SceneManager.current_scene.queue_free()
	await pause()
	print("Ferry Dock area navigation and integration checks passed: ", checks)
	get_tree().quit()

func _check_locked_forest_exit() -> void:
	var exit: Interactable = world.get_node("ToForest")
	var barrier: StaticBody2D = world.get_node("ForestPathBarrier")
	var collision := KinematicCollision2D.new()

	check(not exit.is_interactable(), "The forest exit is locked before the greeting")
	check(
		(
			player.test_move(Transform2D(0, Vector2(784, 112)), Vector2(0, -64), collision)
			and collision.get_collider() == barrier
		),
		"The forest gate physically blocks the path"
	)
	exit.interact()
	await pause()
	check(SceneManager.current_scene == world, "A locked exit cannot transition to the forest")

func _check_dock_dialogue() -> void:
	for actor_name in ["Mayor", "FerryCaptain"]:
		var actor := world.get_node("Characters/" + actor_name) as DialogueInteraction
		var visual := actor.get_node("Visual") as AnimatedSprite2D
		var conversation: DialogResource = actor.dialog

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
				conversation.portraits.expressions.get(expression) is Texture2D,
				actor_name + " has a portrait for " + expression
			)

		actor.interact()
		var dialog := DialogManager.dialog_ui

		check(
			(
				dialog.portrait.visible
				and dialog.portrait.texture == conversation.portraits.default_portrait
			),
			actor_name + " opens with the default portrait"
		)
		_press_dialog_advance()
		check(
			(
				dialog.current_index == 0
				and dialog.dialog_text.text == conversation.entries[0].text[0]
			),
			"One advance reveals the current line without skipping it"
		)
		var motion := InputEventMouseMotion.new()

		Input.parse_input_event(motion)
		Input.flush_buffered_events()
		check(dialog.current_index == 0, "Unrelated input cannot advance the dialogue")
		var repeat := InputEventKey.new()

		repeat.physical_keycode = KEY_E
		repeat.pressed = true
		repeat.echo = true
		Input.parse_input_event(repeat)
		Input.flush_buffered_events()
		check(dialog.current_index == 0, "Holding the advance key does not skip to the next line")
		_press_dialog_advance()
		check(
			(
				dialog.portrait.texture
				== conversation.portraits.expressions[conversation.entries[0].line_expressions[1]]
			),
			actor_name + " changes expression when the second line starts"
		)
		dialog.hide_ui()

	DialogManager.show_prompt("unsigned_note", ["An unsigned note."])
	check(
		(
			not DialogManager.dialog_ui.portrait.visible
			and DialogManager.dialog_ui.portrait.texture == null
		),
		"Portrait-free conversations clear the previous speaker's portrait"
	)
	DialogManager.dialog_ui.hide_ui()

func _press_dialog_advance() -> void:
	var press := InputEventAction.new()

	press.action = &"Interact"
	press.pressed = true
	Input.parse_input_event(press)
	Input.flush_buffered_events()
	var release := InputEventAction.new()

	release.action = &"Interact"
	Input.parse_input_event(release)
	Input.flush_buffered_events()

func _check_mayor_escort() -> void:
	var mayor := world.get_node("Characters/Mayor") as FollowerController

	check(
		not FlagManager.is_flag_set("mayor/escort-started"), "Cancelling does not start the escort"
	)
	mayor.interact()

	for press in range(4):
		_press_dialog_advance()

	check(
		FlagManager.is_flag_set("mayor/escort-started"), "Finishing the greeting starts the escort"
	)
	check(not mayor.is_interactable(), "The Mayor does not interrupt the walk with his greeting")
	check(world.get_node("ToForest").visible, "The Mayor's greeting unlocks the forest exit")
	check(
		not FlagManager.save_flags().has(LESSON_FLAG.saved_key()),
		"The forest lesson can start from the escort flag alone"
	)
	var initial := mayor.global_position
	var state_before := CardManager.collection_snapshot()
	var refused := CardManager.inscribe("dock/no-blank", "rock")

	check(
		not refused.ok and refused.reason == "missing_blank" and not refused.has("message"),
		"Inscription requires a blank card"
	)
	check(
		CardManager.collection_snapshot() == state_before,
		"Missing a blank leaves the source, stamina and collection unchanged"
	)

	SceneManager.position_player(initial + Vector2(0, 96))
	await pause(.5)
	check(not DialogManager.is_showing_dialog(), "Closing dialogue consumes the final press")
	check(mayor.global_position.distance_to(initial) > 16.0, "The Mayor walks toward the player")
	check(
		mayor.global_position.distance_to(player.global_position) < 96.0,
		"The Mayor closes the distance"
	)
	await _check_escort_turn(mayor)

	for route in [["ForestPath", "FromDock"], ["HomeExterior", "FromForest"]]:
		check(
			await SceneManager.load_scene(AREA_ROOT + route[0] + ".tscn", false, false, route[1]),
			"The escort route loads " + route[0]
		)
		var escort := SceneManager.current_scene.get_node("Characters/Mayor") as Node2D

		check(escort.visible, "The Mayor accompanies the player into " + route[0])
		check(
			escort.global_position.distance_to(player.global_position) <= 64.0,
			"The Mayor enters near the player"
		)

		if route[0] == "ForestPath":
			await _check_inscription_lesson()
			escort = SceneManager.current_scene.get_node("Characters/Mayor") as Node2D

		var entered_at := escort.global_position

		SceneManager.position_player(player.global_position + Vector2(64, 0))
		await pause(.5)
		check(escort.global_position != entered_at, "The Mayor keeps walking in " + route[0])

	check(
		await SceneManager.load_scene(AREA_ROOT + "PlayerHome.tscn", false, false, "FromGarden"),
		"The player reaches the cottage with the Mayor"
	)
	await pause()
	check(DialogManager.current_dialogue_id() == "cottage_arrival", "The Mayor welcomes you home")

	while DialogManager.is_showing_dialog():
		_press_dialog_advance()

	check(FlagManager.is_flag_set("mayor/escort-finished"), "The farewell ends the escort")
	check(
		await SceneManager.load_scene(AREA_ROOT + "HomeExterior.tscn", false, false, "FromHome"),
		"The player can leave the cottage again"
	)
	check(
		player.global_position == GridUtil.snap(player.global_position, Vector2i.ONE),
		"The cottage exit starts on a grid cell"
	)
	check(
		not SceneManager.current_scene.get_node("Characters/Mayor").visible,
		"The Mayor no longer follows after the player reaches home"
	)
	check(
		await SceneManager.load_scene(AREA_ROOT + "FerryDock.tscn", false, false),
		"The dock remains accessible after the escort"
	)

func _check_inscription_lesson() -> void:
	await pause()
	check(
		DialogManager.current_dialogue_id() == "forest_inscription",
		"Entering Forest Path starts the Mayor's lesson"
	)
	var blanks := BlankCardInventory.basic()

	check(
		not FlagManager.save_flags().has(LESSON_FLAG.saved_key()),
		"The zone consumes the lesson flag when opening the dialogue"
	)
	DialogManager.dialog_ui.hide_ui()
	check(
		GameStateManager.save_game_to_file("user://forest-lesson.dat"),
		"Save before taking the lesson"
	)
	check(
		await GameStateManager.load_game_from_file("user://forest-lesson.dat"),
		"Reload before taking the lesson"
	)
	await pause()
	check(
		DialogManager.current_dialogue_id() == "forest_inscription",
		"Loading a save before acceptance offers the lesson again"
	)
	check(CardManager.blank_cards.quantity(blanks) == 0, "The gift waits for the dialogue")

	for press in range(4):
		_press_dialog_advance()

	check(CardManager.blank_cards.quantity(blanks) == 5, "The Mayor gives five Blank Cards")
	check(QuestManager.active_quests.has(LESSON_QUEST), "The lesson adds a journal quest")
	var quest_hud := UIManager.get_node("QuestHUD") as CanvasLayer

	await pause()
	check(quest_hud.visible, "The tracked lesson appears in the overworld HUD")
	check(quest_hud.get_node("QuestText/Title").text == "First Inscriptions", "HUD names the quest")
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	var collection = MenuManager.menu_ui.content_uis.Collection

	check(collection.blank_card_labels[blanks.id].text.ends_with("5"), "Collection shows the gift")
	MenuManager.hide_menu(true)
	var sources: Dictionary = {}

	for actor in SceneManager.current_scene.get_node("Objects").get_children():
		if actor is InscribableItem:
			if not sources.has(actor.item_id):
				sources[actor.item_id] = []

			sources[actor.item_id].append(actor)

	var rocks: Array = sources["rock"]

	check(CardManager.inscribe(rocks[0].instance_id, "rock").ok, "Inscribe a forest rock")
	check(not CardManager.inscribe(rocks[0].instance_id, "rock").ok, "Reject the same source")
	check(CardManager.blank_cards.quantity(blanks) == 4, "A rejected inscription spends no blank")
	check(CardManager.inscribe(rocks[1].instance_id, "rock").ok, "Inscribe a second forest rock")
	check(CardManager.inscribed_item_types.size() == 1, "Two rocks count as one kind")
	check(
		quest_hud.get_node("QuestText/Objectives").text.ends_with("(1/3)"), "HUD updates progress"
	)

	for item_id in ["flower", "birch"]:
		var source: InscribableItem = sources[item_id][0]

		check(CardManager.inscribe(source.instance_id, item_id).ok, "Inscribe forest " + item_id)
		check(source.visible, "Inscription leaves the forest source in place")

	check(
		LESSON_QUEST in QuestManager.completed_quests, "Three different kinds complete the lesson"
	)
	check(CardManager.blank_cards.quantity(blanks) == 1, "Four inscriptions spend four blanks")
	await pause()
	check(quest_hud.visible, "Completed quest remains tracked")
	var title: Label = quest_hud.get_node("QuestText/Title")

	check(title.text == "✓ First Inscriptions", "Completed quest shows a check mark")
	check(
		title.get_theme_color("font_color").g > title.get_theme_color("font_color").r,
		"Completed quest is green"
	)
	check(QuestManager.valid_quests(QuestManager.save_quests()), "Completed tracking can be saved")
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	check(
		collection.blank_card_labels[blanks.id].text.ends_with("1"), "Collection shows spent blanks"
	)
	MenuManager.hide_menu(true)

func _check_escort_turn(mayor: FollowerController) -> void:
	var corner: Vector2 = player.global_position
	var horizontal := Vector2.RIGHT
	var target := corner + horizontal * GridUtil.CELL_SIZE

	if not world.can_enter(target) or not _clear_at(target):
		horizontal = Vector2.LEFT
		target = corner + horizontal * GridUtil.CELL_SIZE

	check(world.can_enter(target) and _clear_at(target), "The dock provides a clear escort turn")
	var action := "move_right" if horizontal.x > 0.0 else "move_left"

	var cut_corner := false

	Input.action_press(action)

	for frame in range(40):
		if frame == 12:
			Input.action_release(action)

		await get_tree().physics_frame

		if not is_equal_approx(mayor.global_position.x, corner.x):
			cut_corner = cut_corner or not is_equal_approx(mayor.global_position.y, corner.y)

	check(not is_equal_approx(player.global_position.x, corner.x), "The player turns onto the path")
	check(not cut_corner, "The Mayor follows the player's actual corner")
	check(mayor.global_position.y >= corner.y - 16.0, "The Mayor closes the gap along the path")

func _check_authored_scene(area: String) -> void:
	var path := AREA_ROOT + area + ".tscn"
	var packed := load(path) as PackedScene

	check(packed != null, area + " is saved as an editable PackedScene")
	var zone := packed.instantiate() as ZoneController

	check(zone != null, area + " uses the shared overworld zone contract")
	check(zone.terrain != null and zone.spawn != null, area + " assigns terrain and spawn")
	check(zone.terrain.get_used_cells().size() >= 200, area + " contains saved painted terrain")
	check(
		zone.terrain.tile_set.resource_path.begins_with("res://Resources/Terrain/Approved/"),
		area + " uses the accepted artwork TileSet"
	)
	var items := zone.get_node("ItemSources")

	check(items.authored == zone.get_node("Objects"), area + " registers saved object placements")
	check(
		zone.find_children("*", "Node3D", true, false).is_empty(),
		area + " has no hidden 3D scenery or runtime map builder"
	)
	var ids := {}

	for actor in zone.get_node("Objects").find_children("*", "Node2D", true, false):
		if not actor is InscribableItem:
			continue

		check(actor.card_resource != null, area + " sources use reusable card Resources")
		check(
			not actor.source_id.is_empty() and not ids.has(actor.source_id),
			area + " source IDs are authored and unique"
		)
		ids[actor.source_id] = true

	check(ids.size() >= 2, area + " has inscribable subjects")

	for marker_name in RETURN_MARKERS.get(area, ["PlayerSpawn", "FromTown"]):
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
	var zone: ZoneController = SceneManager.current_scene
	var reachable := _reachable_cells(zone)

	check(not reachable.is_empty(), area + " player spawn has physical clearance")
	_visited[area] = reachable.size()

	for marker_name in RETURN_MARKERS.get(area, ["PlayerSpawn", "FromTown"]):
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

	if area == "FerryDock":
		await _check_player_step(zone, reachable)

func _clear_at(point: Vector2) -> bool:
	var query := PhysicsShapeQueryParameters2D.new()

	query.shape = player.get_node("CollisionShape2D").shape
	query.transform = Transform2D(0, point)
	query.collision_mask = 1
	query.exclude = [player.get_rid()]

	return player.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()

func _reachable_cells(zone: ZoneController) -> Dictionary:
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

func _check_auto_exit_clearance(zone: ZoneController, marker: Marker2D) -> void:
	for node in zone.find_children("*", "Node2D", true, false):
		if node.get("auto_transition") != true:
			continue

		var collision := node.get_node("Area2D").get_child(0) as CollisionShape2D
		var local := collision.to_local(marker.global_position)

		check(
			not collision.shape.get_rect().grow(9).has_point(local),
			zone.name + " return spawn cannot immediately re-enter " + node.name
		)

func _can_reach_exit(zone: ZoneController, reached: Dictionary, exit: Node2D) -> bool:
	var collision := exit.get_node("Area2D").get_child(0) as CollisionShape2D
	var automatic: bool = exit.auto_transition

	for cell in reached:
		var point := zone.terrain.to_global(zone.terrain.map_to_local(cell))
		var local := collision.to_local(point)

		if collision.shape.get_rect().grow(0 if automatic else 9).has_point(local):
			return true

	return false

func _check_player_step(zone: ZoneController, reached: Dictionary) -> void:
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
			"Player can complete an actual movement step along the ferry dock jetty"
		)

		return

	check(false, "Ferry Dock jetty has a clear movement step")

func _check_cellar_key() -> void:
	FlagManager.set_flag("cottage/cellar-key", false)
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
	check(not gate.visible, "The cellar transition is hidden until the key is found")
	check(not DialogManager.is_showing_dialog(), "A hidden transition opens no dialogue")
	check(
		await SceneManager.load_scene(AREA_ROOT + "HomeExterior.tscn", false, false, "FromHome"),
		"Garden can be investigated independently"
	)
	var key: Interactable = SceneManager.current_scene.get_node("GardenKey")

	check(key.visible, "The unclaimed garden key is present")
	key.interact()
	await pause(.1)
	check(
		FlagManager.is_flag_set("cottage/cellar-key"),
		"Investigating the garden key latches its persistent flag"
	)
	check(not key.visible, "The claimed key no longer remains as an interactable pickup")
	check(not DialogManager.is_showing_dialog(), "Key pickup is silent")
	check(
		await SceneManager.load_scene(AREA_ROOT + "PlayerHome.tscn", false, false, "FromGarden"),
		"The key does not depend on the garden scene staying loaded"
	)
	gate = SceneManager.current_scene.get_node("ToBasement")
	check(gate.visible, "Finding the key reveals the cellar transition")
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

func _check_town() -> void:
	var forest_path := AREA_ROOT + "ForestPath.tscn"
	var town_path := AREA_ROOT + "Town.tscn"

	check(await SceneManager.load_scene(forest_path, false, false), "Load the forest trail")
	var forest_exit: Interactable = SceneManager.current_scene.get_node("ToTown")

	SceneManager.position_player(forest_exit.global_position)
	await pause(.9)
	check(SceneManager.current_scene.scene_file_path == town_path, "The north trail enters town")
	var houses := [
		"MayorHome",
		"MagicCatHome",
		"NaturalistHome",
		"FamilyHome",
		"FishermanHome",
		"Workshop",
		"GuestHouse"
	]

	for house in houses:
		var town := SceneManager.current_scene as ZoneController
		var door: Interactable = town.get_node("To" + house)

		if house == houses[0]:
			var reachable := _reachable_cells(town)

			for name in houses:
				check(
					_can_reach_exit(town, reachable, town.get_node("To" + name)),
					"The town path reaches " + name
				)

		await aim(door.global_position)
		check(player.get_node("Interact").current_target == door, "E can target " + house)
		check(player.get_node("Interact").can_interact, "The player can interact at " + house)
		check(not InteractionHandler.is_blocked(), "Town exploration input is active")
		player.get_node("Interact")._interact_with_world()
		check(SceneManager.is_loading, "Interaction begins the transition into " + house)

		while SceneManager.is_loading:
			await SceneManager.transition_finished

		var interior := SceneManager.current_scene as ZoneController

		check(
			interior.scene_file_path == AREA_ROOT + "Town/" + house + ".tscn",
			"The door opens " + house
		)
		check(interior.get_node("Objects").get_child_count() >= 3, house + " is furnished")

		if house == "MayorHome":
			var mayor := interior.get_node("Mayor") as DialogueInteraction

			check(mayor.visible, "The Mayor has returned to his own house")
			mayor.interact()
			check(DialogManager.current_dialogue_id() == "mayor_town", "The Mayor talks in town")
			DialogManager.dialog_ui.hide_ui()

		var to_town: Interactable = interior.get_node("ToTown")

		SceneManager.position_player(to_town.global_position)
		await pause(.9)
		check(SceneManager.current_scene.scene_file_path == town_path, house + " exits to town")
		check(
			(
				player.global_position
				== SceneManager.current_scene.get_node("From" + house).global_position
			),
			"Leaving " + house + " returns to its own entrance"
		)

	var to_forest: Interactable = SceneManager.current_scene.get_node("ToForest")

	SceneManager.position_player(to_forest.global_position)
	await pause(.9)
	check(SceneManager.current_scene.scene_file_path == forest_path, "Town returns to the forest")
	check(
		player.global_position == SceneManager.current_scene.get_node("FromTown").global_position,
		"Town returns to the north trail's grid landing"
	)

func _check_mythicat_release() -> void:
	var crystal := SceneManager.current_scene.get_node("Objects/CompanionCrystal") as Interactable
	var companion := crystal.get_node_or_null("Companion") as AnimatedSprite2D

	check(crystal.is_interactable() and companion == null, "The crystal contains the Mythicat")
	crystal.interact()
	await pause(.6)
	companion = crystal.get_node_or_null("Companion") as AnimatedSprite2D
	check(
		companion != null and companion.visible and companion.is_playing(),
		"The Mythicat emerges and hovers"
	)
	check(not crystal.is_interactable(), "The crystal reveal is one-time")
	check(DialogManager.current_dialogue_id() == "mythicat_released", "The reveal opens portraits")
	check(DialogManager.dialog_ui.portrait.texture != null, "The Mythicat has an in-game portrait")
	DialogManager.dialog_ui.hide_ui()
	check(GameStateManager.save_game_to_file("user://mythicat-release.dat"), "Save the reveal")
	check(
		await GameStateManager.load_game_from_file("user://mythicat-release.dat"),
		"Load the released Mythicat"
	)
	crystal = SceneManager.current_scene.get_node("Objects/CompanionCrystal")
	check(crystal.get_node("Companion").visible, "The released companion stays visible after load")
	check(not DialogManager.is_showing_dialog(), "Loading does not replay the reveal")

func _check_axe_shortcut() -> void:
	var pickup := SceneManager.current_scene.get_node("Objects/AxeCard") as CardPickup
	var card_id := pickup.card_resource.id

	check(pickup.visible, "The cellar contains a ready-to-use Axe card")
	await aim(pickup.global_position)
	check(player.get_node("Interact").current_target == pickup, "The Axe card can be targeted")
	pickup.interact()
	check(CardManager.quantity(card_id) == 1, "The actual pickup grants one Axe card")
	check(not pickup.visible, "The claimed Axe pickup disappears")
	pickup.interact()
	check(CardManager.quantity(card_id) == 1, "The Axe pickup cannot be repeated")
	DialogManager.dialog_ui.hide_ui()
	check(
		await SceneManager.load_scene(AREA_ROOT + "ForestPath.tscn", false, false, "FromHome"),
		"Return to the Forest Path with the Axe card"
	)
	var forest: ZoneController = SceneManager.current_scene
	var log_actor := forest.get_node("Objects/LandscapeSource162") as InscribableItem
	var glade: Marker2D = forest.get_node("GladeDiscovery")
	var glade_cell := forest.terrain.local_to_map(forest.terrain.to_local(glade.global_position))
	var log_cell := log_actor.global_position - Vector2(16, 0)

	await pause()
	check(_reachable_cells(forest).has(glade_cell), "The hidden trail still leads to the flower")
	check(not _clear_at(log_cell), "The shortcut is physically blocked by the log")
	FlagManager.set_flag(HotbarUI.UNLOCK_FLAG)
	HotbarUI.equip_card(card_id)
	await aim(log_cell, Vector2.DOWN)
	player.get_node("Movement").facing_direction = Vector2.UP
	check(not HotbarUI.use_facing(player), "Axe refuses empty ground")
	check(CardManager.quantity(card_id) == 1, "An invalid use keeps the Axe card")
	await aim(log_cell)
	check(HotbarUI.use_facing(player), "The equipped Axe can cut the facing log")
	await pause()
	check(CardManager.quantity(card_id) == 0, "Chopping spends exactly one Axe card")
	check(not log_actor.visible and _clear_at(log_cell), "Chopping opens the shortcut")
	check(
		not player.test_move(Transform2D(0, log_cell + Vector2(0, 32)), Vector2(0, -64)),
		"The player can cross the straight route between the path and the glade"
	)
	check(GameStateManager.save_game_to_file("user://cut-glade.dat"), "Save the cleared path")
	check(
		await GameStateManager.load_game_from_file("user://cut-glade.dat"),
		"Reload the cleared path"
	)
	log_actor = SceneManager.current_scene.get_node("Objects/LandscapeSource162")
	check(not log_actor.visible and _clear_at(log_cell), "The cleared path persists after reload")
	check(CardManager.quantity(card_id) == 0, "The spent card stays spent after reload")
	check(FlagManager.is_flag_set("cottage/cellar-axe"), "The pickup stays claimed after reload")
	HotbarUI.stow()

func _check_travel() -> void:
	for connection in [
		["FerryDock", "ToForest"],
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
		check(not DialogManager.is_showing_dialog(), "The finished lesson does not reopen")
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
		await SceneManager.load_scene(AREA_ROOT + "FerryDock.tscn", false, false, "PlayerSpawn"),
		"Dock reloads for inscription"
	)
	await pause()
	var source: InscribableItem

	for actor in SceneManager.current_scene.get_node("Objects").get_children():
		if actor is InscribableItem and actor.item_id == "rock":
			source = actor
			break

	check(source != null, "Ferry Dock beach provides a familiar inscribable rock")
	var quantity: int = CardManager.quantity(source.card_resource.id)
	var identity := source.get_instance_id()
	var stamina: int = PlayerManager.player.stamina

	check(
		CardManager.inscribe(source.instance_id, source.item_id).ok,
		"Ferry Dock subject can be inscribed"
	)
	check(
		CardManager.quantity(source.card_resource.id) == quantity + 1,
		"Inscription grants its exact card"
	)
	check(
		source.get_instance_id() == identity and source.visible,
		"Inscription leaves the physical source in place"
	)
	check(PlayerManager.player.stamina < stamina, "Ferry Dock inscription spends stamina")
	check(
		await SceneManager.load_scene(AREA_ROOT + "PlayerHome.tscn", false, false, "FromGarden"),
		"Cottage can be reached before resting"
	)
	var bed: InscribableItem

	for actor in SceneManager.current_scene.get_node("Objects").get_children():
		if actor is InscribableItem and actor.item_id == "bed":
			bed = actor
			break

	check(bed != null and bed.item_id == "bed", "The cottage uses the shared inscribable bed scene")
	var day: int = PlayerManager.player.day

	check(PlayerManager.rest().ok, "The shared rest action succeeds in the cottage")
	check(PlayerManager.player.day == day + 1, "Cottage rest advances the day")
	check(PlayerManager.player.stamina > stamina - 10, "Cottage rest restores spent stamina")

func _check_save_return() -> void:
	check(
		GameStateManager.save_game_to_file("user://ferry_dock.dat"),
		"Ferry Dock location and collection save"
	)
	var original := player.global_position
	var previous := CardManager.collection_snapshot()

	player.global_position += Vector2(32, 0)
	FlagManager.set_flag("cottage/cellar-key", false)
	check(
		await GameStateManager.load_game_from_file("user://ferry_dock.dat"),
		"Ferry Dock save reloads"
	)
	check(player.global_position == original, "Save restores the cottage return position")
	check(FlagManager.is_flag_set("cottage/cellar-key"), "Save restores the discovered cellar key")
	check(LESSON_QUEST in QuestManager.completed_quests, "Save restores lesson completion")
	check(
		(
			CardManager.blank_cards.snapshot() == previous.blank_cards
			and CardManager.inscribed_item_types == previous.inscribed_item_types
		),
		"Save restores blank cards and distinct inscription history"
	)
