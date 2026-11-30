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

func ids(form: String) -> Array:
	return AlchemyManager.eligible_cards(form).map(func(card): return card.id)

func total() -> int:
	var value := 0

	for quantity in AlchemyManager.collection.values():
		value += int(quantity)

	return value

func run() -> void:
	AlchemyManager.save_path = "user://alchemy-regression.json"
	check(AlchemyManager.load_collection({}, false), "Fresh collection must load")
	check(not AlchemyManager.legacy_catalog_enabled, "Old catalog must default to archived")
	check(AlchemyManager.cards.size() == 33, "Only the new 33 cards are active")
	check(not HexManager.initialize(), "Archived battle engine must stay inactive")
	check(not ShopManager.buy_booster("first-light").ok, "Archived boosters must be unavailable")
	check("FD-035" in ids("oak") and not "FD-035" in ids("birch"), "Oak restriction")
	check("FD-033" in ids("oak") and "FD-033" in ids("birch"), "Generic Tree inheritance")
	check("FD-046" in ids("sturgeon") and not "FD-046" in ids("river-fish"), "Sturgeon restriction")
	check("FD-043" in ids("sturgeon") and "FD-043" in ids("river-fish"), "Generic Fish inheritance")
	check("FD-050" in ids("oak") and "FD-050" in ids("squirrel"), "Crossover forms are OR")
	check("FD-056" in ids("mattock"), "Mattocks are also Tools")
	check("FD-042" in ids("soil"), "Sodden Behemoth must be obtainable from Soil")
	check("FD-030" in ids("lily") and not "FD-031" in ids("wildflower"), "Lily specialization")
	var reachable := {}

	for form_id in AlchemyManager.forms:
		check(not ids(form_id).is_empty(), "Every world form needs an eligible card")
		check(AlchemyManager.sprite(form_id) != null, "Every form needs a sprite")

		for id in ids(form_id):
			reachable[id] = true

	check(reachable.size() == 33, "Every active card must be obtainable")
	AlchemyManager.random.seed = 82341
	var rolls := {"FD-027": 0, "FD-028": 0, "FD-029": 0}

	for i in range(6000):
		rolls[AlchemyManager.roll_card("rock").id] += 1

	check(rolls["FD-027"] > rolls["FD-029"] * 1.7, "Uncommon must be rarer per card")
	check(rolls["FD-028"] > rolls["FD-029"] * 1.7, "Both Commons retain greater odds")
	check(AlchemyManager.WEIGHTS.Legendary < AlchemyManager.WEIGHTS.Epic, "Legendary rarity")
	var first := AlchemyManager.transform("unit/rock", "rock")

	check(first.ok and total() == 1, "Transformation must grant exactly one card")
	check(not AlchemyManager.transform("unit/rock", "rock").ok, "Same item cannot grant twice")
	check(total() == 1 and AlchemyManager.discoveries.has("rock"), "Discover form once")
	var saved := AlchemyManager.save_collection()
	var crossover := {
		"version": 1,
		"collection": {"FD-050": 1, "FD-033": 1},
		"consumed": {"unit/oak": "oak", "unit/squirrel": "squirrel"},
		"discoveries": {"oak": ["FD-033"], "squirrel": ["FD-050"]}
	}

	check(AlchemyManager.load_collection(crossover, false), "Valid crossover snapshot")
	var oak_entries := AlchemyManager.form_entries("oak")
	var oak_card = oak_entries.filter(func(entry): return entry.id == "FD-050")[0]

	check(oak_card.known, "Known crossover card is recognized in other matching forms")
	check(AlchemyManager.load_collection(saved, false), "Restore original discovery snapshot")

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
	print("Alchemy inheritance, rarity, persistence, UI and world checks passed: ", checks)
	get_tree().quit(0)

func check_ui() -> void:
	MenuManager.ensure_menu_ui()
	var menu := MenuManager.menu_ui

	menu.open_root(MenuTabs.Tab.COLLECTION)
	var ui = menu.content_uis.Collection

	check(ui.visible and not menu.content_uis.has("Hex"), "Collection replaces old deck page")
	check(ui.tabs.tab_count == 1, "Only transformed items receive tabs")
	check(ui.form_types.text.contains("Rock"), "Collection shows the item's form types")
	check(ui.grid.get_child_count() == 3, "Rock must list all three possible card slots")
	var mysteries := 0

	for column in ui.grid.get_children():
		if column.get_child(1).text == "???":
			mysteries += 1

	check(mysteries == 2, "Unknown card names, faces and details must remain hidden")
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

	check(objects.get_child_count() == 26, "All collectible placements must spawn")
	var item = objects.get_children().filter(func(node): return node.form_id == "rock")[0]
	var item_id: String = item.instance_id
	var player = PlayerManager.get_player_node()

	player.global_position = item.global_position + Vector3(0, 0.1, 0.35)
	player.interaction.last_input_vector = Vector3.FORWARD
	await get_tree().create_timer(0.15).timeout
	check(player.interaction.nearby_targets.has(item), "Item must register proximity interaction")
	var before := total()

	Input.action_press("Interact")
	await get_tree().create_timer(AlchemyManager.Homestead.HOLD_SECONDS + 0.15).timeout
	Input.action_release("Interact")
	await get_tree().create_timer(0.5).timeout
	check(AlchemyManager.consumed.has(item_id), "E converts the selected physical item")
	check(total() == before + 1, "World interaction awards exactly one card")
	check(not is_instance_valid(item), "Collected sprite disappears")
	check(objects.get_child_count() == 25, "Only collected object disappears")
	GameStateManager.save_game_to_file("user://alchemy-world.dat")
	var snapshot := AlchemyManager.save_collection()

	check(AlchemyManager.load_collection({}, false), "New game snapshot clears Alchemy")
	await frames()
	check(objects.get_child_count() == 26, "Restoring uncollected state respawns objects")
	await GameStateManager.load_game_from_file("user://alchemy-world.dat")
	await frames()
	meadow = SceneManager.current_scene
	objects = meadow.get_node("Collectibles")
	check(
		AlchemyManager.save_collection() == snapshot,
		"Shared save restores collection and discoveries"
	)
	check(objects.get_child_count() == 25, "Scene reload must not respawn consumed objects")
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
