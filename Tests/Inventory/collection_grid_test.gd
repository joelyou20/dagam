extends Node
const Card = preload("res://Scripts/Hex/HexCardUI.gd")
var checks := 0
var world: Node
var collection_ui: CanvasLayer

func _ready() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		get_tree().quit(1)
		assert(value, message)

func frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func slot(item_id: String) -> Button:
	return collection_ui.grid.get_children().filter(func(cell): return cell.item_id == item_id)[0]

func run() -> void:
	AlchemyManager.save_path = "user://compact-collection.json"
	AlchemyManager.load_collection({}, false)
	InventoryManager.load_inventory({})
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(0.4).timeout
	check(AlchemyManager.transform("grid/rock-a", "rock").ok, "Collect Rock card")
	check(AlchemyManager.transform("grid/rock-b", "rock").ok, "Collect duplicate Rock")
	check(
		AlchemyManager.take_physical("grid/carrot", "carrot").ok,
		"Encounter Carrot without its card"
	)
	MenuManager.set_menu(true, MenuTabs.Tab.INVENTORY)
	var menu = MenuManager.menu_ui
	var inventory = menu.content_uis.Inventory

	check(menu.content_uis.keys().size() == 4, "Regular menu pages are absent")
	check(not menu.has_node("VBoxContainer"), "No hidden regular menu shell is constructed")
	check(inventory.collection_button.icon != null, "Card icon switches the inventory sheet")
	inventory.collection_button.pressed.emit()
	await frames()
	collection_ui = menu.content_uis.Collection
	check(collection_ui.visible and not inventory.visible, "Card button switches to collection")
	check(
		UIManager.top() == collection_ui and InteractionHandler.is_blocked(),
		"Only the active sheet receives world input"
	)
	check(MenuManager.current_tab == MenuTabs.Tab.COLLECTION, "Switch updates current sheet")
	check(
		collection_ui.grid.get_child_count() == mini(36, AlchemyManager.items.size()),
		"One page of individual object slots"
	)
	check(
		slot("flower").text == "?" and slot("flower").picture == null,
		"Unknown objects show only a question mark"
	)
	check(slot("carrot").picture.modulate.a == 0.5, "Item-only discovery is half transparent")
	check(
		slot("rock").picture.modulate.a == 1.0 and slot("rock").quantity == 2,
		"Collected cards use solid sprites and owned quantities"
	)
	collection_ui.inspect("flower")
	check(not collection_ui.preview.visible, "Unknown objects do not reveal their card")
	collection_ui.inspect("carrot")
	check(collection_ui.preview.visible, "Encountered items can preview their matching card")
	collection_ui.inspect("rock")
	check(
		collection_ui.preview.texture == Card.art("IT-001"),
		"Hover shows the corresponding full card"
	)
	check(
		(
			collection_ui.preview.position.x
			> collection_ui.panel.position.x + collection_ui.panel.size.x
		),
		"Card preview sits on the right, outside the grid"
	)
	var stamina: int = AlchemyManager.progress.state.stamina
	var click := InputEventMouseButton.new()

	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	slot("rock")._gui_input(click)
	await frames()
	check(
		AlchemyManager.quantity("IT-001") == 1 and AlchemyManager.ledger.bag("rock").size() == 1,
		"Right-click moves exactly one card into inventory"
	)
	collection_ui.inspect("rock")
	var key := InputEventKey.new()

	key.physical_keycode = KEY_Q
	key.pressed = true
	Input.parse_input_event(key)
	await frames()
	check(
		AlchemyManager.quantity("IT-001") == 0 and AlchemyManager.ledger.bag("rock").size() == 2,
		"Q converts the hovered card into the same inventory item"
	)
	check(
		AlchemyManager.progress.state.stamina == stamina,
		"Returning a card does not spend transformation stamina"
	)
	collection_ui.return_item("rock")
	check(
		AlchemyManager.ledger.bag("rock").size() == 2,
		"Returning an unowned card cannot create items"
	)
	check(
		slot("rock").unlocked and slot("rock").quantity == 0,
		"Previously collected cards stay discovered after converting the last copy"
	)
	collection_ui.inventory_button.pressed.emit()
	await frames()
	check(inventory.visible and not collection_ui.visible, "Bag icon returns to inventory")
	check(
		inventory.model.entries["item/rock"].quantity == 2,
		"Converted objects appear in the inventory grid"
	)
	MenuManager.hide_menu(true)
	check(not InteractionHandler.is_blocked(), "Closing the sheet restores world movement")
	await check_navigation_and_pages()
	await persistence_and_rollback()
	await screenshot_states()
	world.queue_free()
	menu.queue_free()
	await frames()
	print("Compact collection checks passed: ", checks)
	get_tree().quit()

func check_navigation_and_pages() -> void:
	MenuManager.set_menu(true, MenuTabs.Tab.INVENTORY)
	var menu = MenuManager.menu_ui
	var inventory = menu.content_uis.Inventory

	check(
		inventory.sort_button.text.is_empty() and inventory.sort_button.icon != null,
		"Sorting uses only an icon"
	)
	check(
		inventory.navigation.buttons.keys().size() == 4,
		"Four compact navigation buttons are available"
	)
	check(
		inventory.navigation.position.y + inventory.navigation.size.y <= inventory.panel.position.y,
		"Navigation sits above the inventory grid"
	)
	inventory.navigation.buttons.Collection.pressed.emit()
	await frames()
	check(
		(
			collection_ui.page_label.text == "1 / 2"
			and collection_ui.previous_button.disabled
			and not collection_ui.next_button.disabled
		),
		"Collection paginates the expanded item roster"
	)
	collection_ui.page_size = 12
	collection_ui.refresh()
	var listed: Array[String] = []

	for page in range(collection_ui.page_count):
		for cell in collection_ui.grid.get_children():
			listed.append(cell.item_id)

		if page < collection_ui.page_count - 1:
			collection_ui.next_button.pressed.emit()

	check(
		(
			listed.size() == AlchemyManager.items.size()
			and listed.all(func(id): return listed.count(id) == 1)
		),
		"Pages cover every item exactly once"
	)
	collection_ui.change_page(100)
	check(
		collection_ui.page == collection_ui.page_count - 1 and collection_ui.next_button.disabled,
		"Last page cannot advance further"
	)
	collection_ui.change_page(-100)
	check(
		collection_ui.page == 0 and collection_ui.previous_button.disabled,
		"First page cannot move backwards"
	)
	collection_ui.page_size = 36
	collection_ui.refresh()
	QuestManager.accept_quest(QuestData.QuestName.FARM_CARROTS)
	collection_ui.navigation.buttons.Quests.pressed.emit()
	await frames()
	var quests = menu.content_uis.Journal

	check(
		(
			quests.visible
			and quests.content.get_children().any(
				func(label): return label.text == "Carrots for the Kitchen"
			)
		),
		"Quests sheet uses existing quest resources"
	)
	quests.navigation.buttons.Settings.pressed.emit()
	await frames()
	var settings = menu.content_uis.Options

	settings.save_path = "user://compact-settings.dat"
	settings.refresh()
	check(
		settings.visible and settings.buttons.keys() == ["Save", "Load", "Quit"],
		"Settings contains exactly Save, Load and Quit"
	)
	check(settings.buttons.Load.disabled, "Load is disabled before a shared save exists")
	settings.perform("Save")
	check(
		FileAccess.file_exists(settings.save_path) and settings.message.text == "Saved",
		"Settings saves through the existing shared save system"
	)
	var seeds: int = AlchemyManager.progress.state.seeds

	AlchemyManager.progress.state.seeds += 7
	await settings.perform("Load")
	await frames()
	check(
		AlchemyManager.progress.state.seeds == seeds and not menu.visible,
		"Settings load restores gameplay state and closes the menu"
	)
	check(not InteractionHandler.is_blocked(), "Loading releases menu input blocking")

func persistence_and_rollback() -> void:
	var before := AlchemyManager.save_collection()

	check(AlchemyManager.load_collection(before, false), "Save can be reloaded")
	check(
		AlchemyManager.item_seen("carrot") and not AlchemyManager.card_known("IT-002"),
		"Item-only discovery persists"
	)
	AlchemyManager.progress.state.stamina -= 10
	check(
		AlchemyManager.eat("carrot").ok and AlchemyManager.item_seen("carrot"),
		"Using up an item retains its discovery"
	)
	check(AlchemyManager.farm_action("sleep").ok, "Advance the day")
	check(
		not AlchemyManager.item_seen("flower"),
		"Uncollected wild objects expiring overnight stay unknown"
	)
	before = AlchemyManager.save_collection()
	var older := before.duplicate(true)

	older.erase("seen_items")
	check(not AlchemyManager.load_collection(older, false), "Incomplete current saves are rejected")
	check(AlchemyManager.item_seen("carrot"), "Rejected saves preserve existing discovery")
	var malformed := before.duplicate(true)

	malformed.seen_items = {"not-a-real-item": true}
	check(
		not AlchemyManager.load_collection(malformed, false), "Unknown discovery IDs are rejected"
	)
	check(AlchemyManager.transform("grid/seeds", "carrot-seeds").ok, "Collect seed card")
	var seeds: int = AlchemyManager.progress.state.seeds

	check(
		AlchemyManager.return_card_to_inventory("IT-010").ok, "Seed card returns to farming stock"
	)
	check(
		(
			AlchemyManager.progress.state.seeds == seeds + 1
			and AlchemyManager.ledger.bag("carrot-seeds").is_empty()
		),
		"Seed conversion never duplicates seed stock"
	)
	check(AlchemyManager.transform("grid/rollback", "rock").ok, "Prepare rollback card")
	before = AlchemyManager.save_collection()
	AlchemyManager.save_path = "user://missing-directory/collection.json"
	check(
		not AlchemyManager.return_card_to_inventory("IT-001").ok, "Failed writes reject conversion"
	)
	check(
		AlchemyManager.save_collection() == before,
		"Failed conversion restores card and inventory atomically"
	)
	AlchemyManager.save_path = "user://compact-collection.json"

func screenshot_states() -> void:
	for item_id in ["lily", "butterfly", "crow", "crate", "bed"]:
		check(
			AlchemyManager.transform("preview/" + item_id, item_id).ok,
			"Prepare card preview fixture"
		)

	for item_id in ["flower", "carp", "sturgeon", "oak", "soil"]:
		check(
			AlchemyManager.take_physical("preview/" + item_id, item_id).ok,
			"Prepare item-only preview fixture"
		)

	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	await frames()
	collection_ui.inspect("lily")
	await capture("compact-collection")
	var window := get_window()
	var original := window.size
	var original_scale := window.content_scale_size

	window.content_scale_size = Vector2i(560, 420)

	window.size = Vector2i(560, 420)
	await frames()
	collection_ui._resize()
	check(
		(
			collection_ui.panel.position.x >= 0
			and collection_ui.preview.position.x + collection_ui.preview.size.x <= 560
		),
		"Compact collection fits a small viewport"
	)
	await capture("compact-collection-small")
	window.content_scale_size = original_scale
	window.size = original
	MenuManager.hide_menu(true)

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return

	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
