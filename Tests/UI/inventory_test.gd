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

func pause() -> void:
	await get_tree().create_timer(.15).timeout

func run() -> void:
	CardManager.save_path = "user://card-storage.json"
	check(CardManager.load_collection({}, false), "Start with current card-only schema")
	check(CardManager.blank_cards.grant(BlankCardInventory.basic(), 20), "Stock fixture blanks")
	check(CardManager.quantity("IT-010") == 0, "New games grant no seeds")
	check(CardManager.deck.cards.is_empty(), "New games have no cards in the selected deck")
	FlagManager.set_flag(HotbarUI.UNLOCK_FLAG)
	check(not CardManager.save_collection().progress.has("seeds"), "No separate seed stock exists")
	check(
		CardManager.inscribe("storage/rock", "rock").ok,
		"Inscription grants one copy of the object card"
	)
	var resource := CardResource.new()

	resource.name = "A reward with an independent display name"
	resource.id = "IT-001"
	var original := CardManager.quantity("IT-001")

	check(CardManager.grant_resource(resource), "Resource reward APIs grant matching cards")
	check(
		CardManager.quantity("IT-001") == original + 1,
		"Physical rewards cannot enter a second carried inventory"
	)
	check(
		CardManager.spend_cards("IT-001"),
		"Restore ownership fixture after checking the reward route"
	)
	var before := CardManager.save_collection()

	world = load("res://Tests/World/Fixtures/MeadowTestWorld.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause()
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	await pause()
	var menu = MenuManager.menu_ui
	var page = menu.content_uis.Collection

	check(
		page.visible and not menu.content_uis.has("Inventory"),
		"Old menu key opens Collection without Inventory"
	)
	check(
		page.navigation.buttons.keys() == ["Collection", "Quests", "Settings"],
		"Navigation only contains the three supported pages"
	)
	check(page.grid.get_child_count() == 36, "Collection retains a compact grid")
	check(CardManager.quantity("IT-001") == 1, "Opening menus cannot consume cards")
	page.equip_item("rock")
	await pause()
	check(
		not UIManager.has_open_ui() and HotbarUI.held_card().id == "IT-001",
		"Q/right-click equips directly and closes Collection"
	)
	check(CardManager.quantity("IT-001") == 1, "Equipping does not convert or consume ownership")
	var chosen: int = HotbarUI.selected

	HotbarUI.select(chosen)
	check(
		HotbarUI.held_card().is_empty() and CardManager.quantity("IT-001") == 1,
		"Stowing never duplicates a card"
	)
	check(not CardManager.pin_quick_slot(0, "missing"), "Quick slots reject unknown cards")
	check(CardManager.pin_quick_slot(9, "IT-001"), "Slot zero accepts a known card")
	var saved := CardManager.save_collection()

	check(
		CardManager.load_collection(JSON.parse_string(JSON.stringify(saved)), false),
		"Card-only saves round trip"
	)
	check(CardManager.quick_slots[9] == "IT-001", "Quick slot bindings persist with the collection")
	var invalid := saved.duplicate(true)

	invalid.quick_slots = ["IT-001"]
	check(
		not CardManager.load_collection(invalid, false),
		"Malformed quick slot lists cannot mutate a save"
	)
	invalid = saved.duplicate(true)
	invalid.objects["storage/rock"].state = "bag"
	check(
		not CardManager.load_collection(invalid, false),
		"Physical bag states are no longer supported"
	)
	invalid = saved.duplicate(true)
	invalid.version = 3
	check(
		not CardManager.load_collection(invalid, false),
		"Obsolete dual-inventory saves are rejected"
	)
	var file := "user://card-only-game.dat"

	check(GameStateManager.save_game_to_file(file), "The shared game save still works")
	var reader := FileAccess.open(file, FileAccess.READ)
	var game: Dictionary = reader.get_var()

	reader.close()
	check(
		not game.has("inventory") and game.collection.quick_slots[9] == "IT-001",
		"Active game saves only card ownership and quick slots"
	)
	check(
		saved.collection.has("IT-001") and before.collection.has("IT-001"),
		"Bindings never change collection quantities"
	)

	if DisplayServer.get_name() != "headless":
		MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
		await pause()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://card-collection.png")

	MenuManager.hide_menu(true)
	world.queue_free()
	await pause()
	print("Card-only storage and menu checks passed: ", checks)
	get_tree().quit()
