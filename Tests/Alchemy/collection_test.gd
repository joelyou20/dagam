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

func ids(definition: String) -> Array:
	return AlchemyManager.eligible_cards(definition).map(func(card): return card.id)

func total() -> int:
	var value := 0

	for quantity in AlchemyManager.collection.values():
		value += int(quantity)

	return value

func run() -> void:
	AlchemyManager.save_path = "user://alchemy-regression.json"
	check(AlchemyManager.load_collection({}, false), "Fresh collection must load")
	check(not AlchemyManager.legacy_catalog_enabled, "Old catalog must default to archived")
	check(AlchemyManager.cards.size() == 79, "Exactly 79 item cards are active")
	check(not HexManager.initialize(), "Archived battle engine must stay inactive")
	check(not ShopManager.buy_booster("first-light").ok, "Archived boosters must be unavailable")

	for seed in ["turnip-seeds", "melon-seeds"]:
		var crop = AlchemyManager.farming.crop_for_seed(seed)

		check(crop != null and crop.growth_days == 2, "New seeds use resource-defined farming")

	var reachable := {}

	for item_id in AlchemyManager.items:
		var matching := ids(item_id)

		check(matching.size() == 1, "Every item maps to exactly one card")
		check(
			AlchemyManager.sprite(item_id).get_image().get_used_rect().has_area(),
			"Every item needs visible sprite pixels"
		)
		check(AlchemyManager.card_for_item(item_id).id == matching[0], "Mapping is deterministic")
		check(
			load("res://Scripts/Hex/HexCardUI.gd").art(matching[0]) != null,
			"Every item has a finished card frame"
		)
		reachable[matching[0]] = true

	check(reachable.size() == 79, "Every active card is obtainable")
	var first := AlchemyManager.transform("unit/rock", "rock")

	check(first.ok and total() == 7, "Transformation must grant exactly one card")
	check(not AlchemyManager.transform("unit/rock", "rock").ok, "Same item cannot grant twice")
	check(total() == 7 and AlchemyManager.discoveries.has("rock"), "Discover definition once")
	var saved := AlchemyManager.save_collection()

	check(AlchemyManager.ledger.objects["unit/rock"].state == "physical", "Source remains physical")
	check(
		AlchemyManager.ledger.owned(first.card.id)[0].id != "unit/rock", "Card has its own identity"
	)
	check(AlchemyManager.ledger.spend(first.card.id, AlchemyManager), "The impression can be spent")
	check(
		AlchemyManager.ledger.objects["unit/rock"].state == "physical",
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
	check(not AlchemyManager.transform("unit/failure", "rock").ok, "Failed writes grant nothing")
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
	check(not AlchemyManager.transform("unit/modal", "rock").ok, "Modal UI blocks collection")
	menu.open_root(MenuTabs.Tab.HEX)
	check(ui.visible and not HexManager.initialized, "Old Hex hotkey leads to Collection")
	MenuManager.set_menu(true, MenuTabs.Tab.HEX)
	check(not ui.visible, "Pressing the same old hotkey must also close Collection")
	MenuManager.hide_menu(true)
	check(not InteractionHandler.is_blocked(), "Collection releases world input")

func check_world() -> void:
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(0.3).timeout
	var meadow = SceneManager.current_scene
	var objects = meadow.get_node("Collectibles")

	var initial_ids: Array = objects.get_children().map(func(node): return node.instance_id)

	check(initial_ids.size() >= 51, "All collectible placements must spawn")

	for object in objects.get_children():
		if object.item_id in ["birch-tree", "oak-tree"]:
			var body = object.get_children().filter(func(child): return child is StaticBody3D)[0]
			var collider = body.get_child(0)

			check(collider.shape.size.x <= 0.2, "Trees use narrow trunk collision")

	var item = objects.get_children().filter(func(node): return node.item_id == "rock")[0]
	var item_id: String = item.instance_id
	var player = PlayerManager.get_player_node()

	player.global_position = item.global_position + Vector3(0, 0.1, 0.25)
	player.get_node("Movement").facing_direction = Vector2.UP
	player.interaction.last_input_vector = Vector3.FORWARD
	await get_tree().create_timer(0.15).timeout
	check(player.interaction.nearby_targets.has(item), "Item must register proximity interaction")
	check(player.interaction.current_target == item, "Facing rock selects it before holding")
	var before := total()

	Input.action_press("Interact")
	await (
		get_tree()
		. create_timer(load("res://Scripts/Alchemy/TransformationRules.gd").HOLD_SECONDS + 0.15)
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
			== WorldGrid.position_of(AlchemyManager.ledger.objects[item_id].position)
		),
		"Source keeps its position"
	)
	var remaining_ids: Array = objects.get_children().map(func(node): return node.instance_id)

	check(
		remaining_ids == initial_ids,
		"Studying preserves every world object and spawns no pickup wildlife"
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
	objects = meadow.get_node("Collectibles")
	check(
		AlchemyManager.save_collection() == snapshot,
		"Shared save restores collection and discoveries"
	)
	check(
		AlchemyManager.ledger.objects[item_id].state == "physical",
		"Scene reload preserves the studied physical source"
	)
	check(AlchemyManager.ledger.objects[item_id].studied, "Study completion survives save/load")
	var before_repeat := AlchemyManager.save_collection()

	check(
		not AlchemyManager.transform(item_id, "rock").ok, "Reload cannot duplicate a study reward"
	)
	check(AlchemyManager.save_collection() == before_repeat, "Repeated study spends nothing")
	var archived := {"version": 1, "decks": [{"id": "old"}], "active": ["legacy"]}

	check(HexManager.load_decks(archived), "Old decks must be preserved as archival data")
	check(HexManager.save_decks() == archived, "Archived deck data round-trips unchanged")
	await capture("alchemy-world")
	MenuManager.menu_ui.open_root(MenuTabs.Tab.COLLECTION)
	await capture("alchemy-collection")
	MenuManager.hide_menu(true)

	var rival = meadow.get_node("Rival")

	rival._on_body_entered(PlayerManager.get_player_node())
	await frames()
	check(not HexManager.is_battle_open(), "Rival cannot start archived-card battles")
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
