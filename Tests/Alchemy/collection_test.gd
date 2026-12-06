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

	for quantity in AlchemyManager.card_collection.counts_snapshot().values():
		value += int(quantity)

	return value

func run() -> void:
	AlchemyManager.save_path = "user://alchemy-regression.json"
	check(AlchemyManager.load_collection({}, false), "Fresh collection must load")
	check(AlchemyManager.blank_cards.grant(BlankCardInventory.basic(), 20), "Stock fixture blanks")
	check(AlchemyManager.cards.size() == 81, "Exactly 81 item cards are active")

	var reachable := {}

	for item_id in AlchemyManager.items:
		var card := AlchemyManager.card_for_item(item_id)

		check(not card.is_empty(), "Every item maps to a card")
		check(
			AlchemyManager.sprite(item_id).get_image().get_used_rect().has_area(),
			"Every item needs visible sprite pixels"
		)
		check(AlchemyManager.card_for_item(item_id).id == card.id, "Mapping is deterministic")
		check(
			load("res://Scripts/Hex/HexCardUI.gd").art(card.id) != null,
			"Every item has a finished card frame"
		)
		reachable[card.id] = true

	check(reachable.size() == 81, "Every active card is obtainable")
	var first := AlchemyManager.inscribe("unit/rock", "rock")

	check(first.ok and total() == 7, "Inscription must grant exactly one card")
	check(not AlchemyManager.inscribe("unit/rock", "rock").ok, "Same item cannot grant twice")
	check(total() == 7 and AlchemyManager.discoveries.has("rock"), "Discover definition once")
	var saved := AlchemyManager.save_collection()

	check(
		AlchemyManager.world_objects.records["unit/rock"].state == "physical",
		"Source remains physical"
	)
	var copy: Dictionary = AlchemyManager.card_collection.owned_copies(first.card.id)[0]

	check(copy.id != "unit/rock", "Card has its own identity")
	check(
		not AlchemyManager.world_objects.records.has(copy.id), "Held copies are not world objects"
	)
	check(saved.objects[copy.id] == copy, "The existing save includes the held copy")
	check(AlchemyManager.spend_cards(first.card.id), "The impression can be spent")
	check(
		AlchemyManager.world_objects.records["unit/rock"].state == "physical",
		"Spending does not remove source"
	)
	check(AlchemyManager.load_collection(saved, false), "Restore the independent-copy fixture")

	check(
		not AlchemyManager.load_collection({"version": 2}, false),
		"Obsolete save versions are rejected without adapters"
	)
	check(
		AlchemyManager.save_collection() == saved, "Rejected old data leaves current state intact"
	)

	check(not AlchemyManager.load_collection({"version": 1}), "Reject malformed saves")
	var invalid := saved.duplicate(true)

	invalid.collection[first.card.id] = -1
	check(not AlchemyManager.load_collection(invalid), "Reject invalid quantities")
	check(AlchemyManager.save_collection() == saved, "Failed loads must not change state")
	AlchemyManager.save_path = "user://missing-folder/alchemy.json"
	check(not AlchemyManager.inscribe("unit/failure", "rock").ok, "Failed writes grant nothing")
	check(AlchemyManager.save_collection() == saved, "Failed saves retain item and collection")
	AlchemyManager.save_path = "user://alchemy-regression.json"
	check_ui()
	await check_world()
	print("Item mapping, archive, persistence, UI and world checks passed: ", checks)
	get_tree().quit(0)

func check_ui() -> void:
	MenuManager.ensure_menu_ui()
	var menu := MenuManager.menu_ui

	menu.open_root(MenuTabs.Tab.COLLECTION)
	var ui = menu.content_uis.Collection

	check(ui.visible and not menu.content_uis.has("Hex"), "Collection replaces old deck page")
	check(menu.content_uis.size() == 3, "Only Collection, Quests and Settings exist")
	check(not menu.has_node("VBoxContainer"), "Regular menu is not instantiated")
	check(ui.grid.get_child_count() == 36, "Collection displays one page of item slots")
	var mysteries := 0

	for slot in ui.grid.get_children():
		if slot.text == "?":
			mysteries += 1

	check(mysteries == 34, "Only the collected Rock and starting seeds are revealed")
	check(not AlchemyManager.inscribe("unit/modal", "rock").ok, "Modal UI blocks collection")
	menu.open_root(MenuTabs.Tab.COLLECTION)
	check(ui.visible and not HexManager.initialized, "Old Hex hotkey leads to Collection")
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	check(not ui.visible, "Pressing the same old hotkey must also close Collection")
	MenuManager.hide_menu(true)
	check(not InteractionHandler.is_blocked(), "Collection releases world input")

func check_world() -> void:
	world = load("res://Scenes/Root.tscn").instantiate()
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

	Input.action_press("Interact")
	await (
		get_tree()
		. create_timer(load("res://Scripts/Alchemy/InscriptionRules.gd").HOLD_SECONDS + 0.15)
		. timeout
	)
	Input.action_release("Interact")
	await get_tree().create_timer(0.5).timeout
	check(not AlchemyManager.consumed.has(item_id), "Studying does not consume the source")
	check(total() == before + 1, "World interaction awards exactly one card")
	check(is_instance_valid(item), "Studied sprite stays in the world")
	check(not item.is_interactable(), "Studied object cannot grant another card")
	check(
		(
			item.global_position
			== ZoneGrid.position_of(AlchemyManager.world_objects.records[item_id].position)
		),
		"Source keeps its position"
	)
	var remaining_ids: Array = objects.get_children().map(func(node): return node.instance_id)

	check(
		remaining_ids == initial_ids,
		"Studying preserves every world object and spawns no pickup world sprites"
	)
	GameStateManager.save_game_to_file("user://alchemy-world.dat")
	var snapshot := AlchemyManager.save_collection()

	check(AlchemyManager.load_collection({}, false), "New game snapshot clears Alchemy")
	await frames()
	check(
		objects.get_children().any(func(node): return node.instance_id == item_id),
		"Restoring uncollected state respawns the rock"
	)
	await GameStateManager.load_game_from_file("user://alchemy-world.dat")
	await frames()
	meadow = SceneManager.current_scene
	objects = meadow.get_node("Objects")
	check(
		AlchemyManager.save_collection() == snapshot,
		"Shared save restores collection and discoveries"
	)
	check(
		AlchemyManager.world_objects.records[item_id].state == "physical",
		"Scene reload preserves the inscribed physical source"
	)
	check(
		AlchemyManager.world_objects.records[item_id].inscribed,
		"Inscription completion survives save/load"
	)
	var before_repeat := AlchemyManager.save_collection()

	check(
		not AlchemyManager.inscribe(item_id, "rock").ok,
		"Reload cannot duplicate an inscription reward"
	)
	check(AlchemyManager.save_collection() == before_repeat, "Repeated study spends nothing")

	await capture("alchemy-world")
	MenuManager.menu_ui.open_root(MenuTabs.Tab.COLLECTION)
	await capture("alchemy-collection")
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
