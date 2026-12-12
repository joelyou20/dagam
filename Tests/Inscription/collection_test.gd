extends Node
var checks := 0
var world: Node

func _ready() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		get_tree().quit(1)
		assert(value, message)

func frames() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame

func total() -> int:
	var value := 0

	for quantity in CardManager.card_collection.counts_snapshot().values():
		value += int(quantity)

	return value

func run() -> void:
	CardManager.save_path = "user://collection-regression.json"
	check(CardManager.load_collection({}, false), "Fresh collection must load")
	check(CardManager.blank_cards.grant(BlankCardInventory.basic(), 20), "Stock fixture blanks")
	check(CardManager.cards.size() == 81, "Exactly 81 item cards are active")

	var reachable := {}

	for item_id in CardManager.items:
		var card := CardManager.card_for_item(item_id)

		check(not card.is_empty(), "Every item maps to a card")
		check(
			CardManager.sprite(item_id).get_image().get_used_rect().has_area(),
			"Every item needs visible sprite pixels"
		)
		check(CardManager.card_for_item(item_id).id == card.id, "Mapping is deterministic")
		check(
			load("res://Scripts/Battle/BattleCardUI.gd").art(card.id) != null,
			"Every item has a finished card frame"
		)
		reachable[card.id] = true

	check(reachable.size() == 81, "Every active card is obtainable")
	var first := CardManager.inscribe("unit/rock", "rock")

	check(first.ok and total() == 7, "Inscription must grant exactly one card")
	check(not CardManager.inscribe("unit/rock", "rock").ok, "Same item cannot grant twice")
	check(total() == 7 and CardManager.discoveries.has("rock"), "Discover definition once")
	var saved := CardManager.save_collection()

	check(
		CardManager.world_objects.records["unit/rock"].state == "physical",
		"Source remains physical"
	)
	var copy: Dictionary = CardManager.card_collection.owned_copies(first.card.id)[0]

	check(copy.id != "unit/rock", "Card has its own identity")
	check(not CardManager.world_objects.records.has(copy.id), "Held copies are not world objects")
	check(saved.objects[copy.id] == copy, "The existing save includes the held copy")
	check(CardManager.spend_cards(first.card.id), "The impression can be spent")
	check(
		CardManager.world_objects.records["unit/rock"].state == "physical",
		"Spending does not remove source"
	)
	check(CardManager.load_collection(saved, false), "Restore the independent-copy fixture")

	check(
		not CardManager.load_collection({"version": 2}, false),
		"Obsolete save versions are rejected without adapters"
	)
	check(CardManager.save_collection() == saved, "Rejected old data leaves current state intact")

	check(not CardManager.load_collection({"version": 1}), "Reject malformed saves")
	var invalid := saved.duplicate(true)

	invalid.collection[first.card.id] = -1
	check(not CardManager.load_collection(invalid), "Reject invalid quantities")
	check(CardManager.save_collection() == saved, "Failed loads must not change state")
	CardManager.save_path = "user://missing-folder/collection.json"
	check(not CardManager.inscribe("unit/failure", "rock").ok, "Failed writes grant nothing")
	check(CardManager.save_collection() == saved, "Failed saves retain item and collection")
	CardManager.save_path = "user://collection-regression.json"
	check_ui()
	await check_world()
	print("Item mapping, archive, persistence, UI and world checks passed: ", checks)
	get_tree().quit(0)

func check_ui() -> void:
	MenuManager.ensure_menu_ui()
	var menu := MenuManager.menu_ui

	menu.open_root(MenuTabs.Tab.COLLECTION)
	var ui = menu.content_uis.Collection

	check(ui.visible and not menu.content_uis.has("Battle"), "Collection replaces old deck page")
	check(menu.content_uis.size() == 3, "Only Collection, Quests and Settings exist")
	check(not menu.has_node("VBoxContainer"), "Regular menu is not instantiated")
	check(ui.grid.get_child_count() == 36, "Collection displays one page of item slots")
	var mysteries := 0

	for slot in ui.grid.get_children():
		if slot.text == "?":
			mysteries += 1

	check(mysteries == 34, "Only the collected Rock and starting seeds are revealed")
	check(not CardManager.inscribe("unit/modal", "rock").ok, "Modal UI blocks collection")
	menu.open_root(MenuTabs.Tab.COLLECTION)
	check(
		ui.visible and not BattleSessionManager.initialized, "Old Battle hotkey leads to Collection"
	)
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	check(not ui.visible, "Pressing the same old hotkey must also close Collection")
	MenuManager.hide_menu(true)
	check(not InteractionHandler.is_blocked(), "Collection releases world input")

func check_world() -> void:
	world = load("res://Tests/World/Fixtures/MeadowTestWorld.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(0.3).timeout
	var meadow = SceneManager.current_scene
	var objects = meadow.get_node("Objects")

	var initial_ids: Array = objects.get_children().map(func(node): return node.instance_id)

	check(initial_ids.size() >= 51, "All collectible placements must spawn")

	for object in objects.get_children():
		if object.item_id in ["birch", "oak"]:
			var body = object.get_children().filter(func(child): return child is StaticBody2D)[0]
			var collider = body.get_child(0)

			check(collider.shape.size.x <= ZoneGrid.CELL_SIZE, "Trees use narrow trunk collision")

	var item = objects.get_children().filter(func(node): return node.item_id == "rock")[0]
	var item_id: String = item.instance_id
	var player = PlayerManager.get_player_node()

	player.global_position = item.global_position + Vector2(0, 32)
	player.get_node("Movement").facing_direction = Vector2.UP
	player.interaction.last_input_vector = Vector2.UP
	await get_tree().create_timer(0.15).timeout
	check(player.interaction.nearby_targets.has(item), "Item must register proximity interaction")
	check(player.interaction.current_target == item, "Facing rock selects it before holding")
	var before := total()

	Input.action_press("Inscribe")
	await (
		get_tree()
		. create_timer(load("res://Scripts/Cards/InscriptionRules.gd").HOLD_SECONDS + 0.15)
		. timeout
	)
	Input.action_release("Inscribe")
	await get_tree().create_timer(0.5).timeout
	check(not CardManager.consumed.has(item_id), "Studying does not consume the source")
	check(total() == before + 1, "World inscription awards exactly one card")
	check(is_instance_valid(item), "Studied sprite stays in the world")
	check(not item.is_interactable(), "Studied object cannot grant another card")
	check(
		(
			item.global_position
			== ZoneGrid.position_of(CardManager.world_objects.records[item_id].position)
		),
		"Source keeps its position"
	)
	var remaining_ids: Array = objects.get_children().map(func(node): return node.instance_id)

	check(
		remaining_ids == initial_ids,
		"Studying preserves every world object and spawns no pickup world sprites"
	)
	GameStateManager.save_game_to_file("user://collection-world.dat")
	var snapshot := CardManager.save_collection()

	check(CardManager.load_collection({}, false), "New game snapshot clears Inscription")
	await frames()
	check(
		objects.get_children().any(func(node): return node.instance_id == item_id),
		"Restoring uncollected state respawns the rock"
	)
	await GameStateManager.load_game_from_file("user://collection-world.dat")
	await frames()
	meadow = SceneManager.current_scene
	objects = meadow.get_node("Objects")
	check(
		CardManager.save_collection() == snapshot, "Shared save restores collection and discoveries"
	)
	check(
		CardManager.world_objects.records[item_id].state == "physical",
		"Scene reload preserves the inscribed physical source"
	)
	check(
		CardManager.world_objects.records[item_id].inscribed,
		"Inscription completion survives save/load"
	)
	var before_repeat := CardManager.save_collection()

	check(
		not CardManager.inscribe(item_id, "rock").ok,
		"Reload cannot duplicate an inscription reward"
	)
	check(CardManager.save_collection() == before_repeat, "Repeated study spends nothing")

	await capture("collection-world")
	MenuManager.menu_ui.open_root(MenuTabs.Tab.COLLECTION)
	await capture("collection-collection")
	MenuManager.hide_menu(true)

	world.queue_free()
	MenuManager.menu_ui.queue_free()
	await get_tree().create_timer(0.2).timeout

func capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return

	await frames()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://" + filename + ".png")
	print("Screenshot: ", OS.get_user_data_dir(), "/", filename, ".png")
