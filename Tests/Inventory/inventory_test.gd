extends Node
var checks := 0
var world: Node
var ui: InventoryMenuUI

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

func press_inventory() -> void:
	var event := InputEventAction.new()

	event.action = "toggle_inventory_menu"
	event.pressed = true
	Input.parse_input_event(event)
	await frames()
	event = InputEventAction.new()
	event.action = "toggle_inventory_menu"
	event.pressed = false
	Input.parse_input_event(event)

func run() -> void:
	AlchemyManager.save_path = "user://inventory-alchemy.json"
	AlchemyManager.load_collection({}, false)
	InventoryManager.load_inventory({})
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(1.2).timeout
	var potion: ItemResource = load("res://Resources/Items/potion.tres")

	InventoryManager.add_item(potion, 5)
	check(
		AlchemyManager.take_physical("inventory/carrot-1", "carrot").ok,
		"Put physical carrot in bag"
	)
	check(AlchemyManager.take_physical("inventory/carrot-2", "carrot").ok, "Stack physical carrots")
	var inventory := InventoryManager.save_inventory()
	var alchemy := AlchemyManager.save_collection()

	await press_inventory()
	ui = MenuManager.menu_ui.content_uis.Inventory
	check(ui.visible, "I opens the inventory directly")
	check(
		not MenuManager.menu_ui.has_node("VBoxContainer/MenuTopNav"),
		"No large menu navigation above grid"
	)
	check(ui.grid.get_child_count() == 36, "Three rows of visible slots including empty spaces")
	check(ui.grid.columns == 12, "Twelve columns on desktop")
	check(ui.model.entries.size() == 3, "Seeds, physical items and resources share one grid")
	check(
		ui.model.entries["item/carrot"].quantity == 2, "Carrots show one stack with correct count"
	)
	check(ui.model.entries["seed/carrot"].quantity == 6, "Seeds show their real farm quantity")
	check(InventoryManager.save_inventory() == inventory, "Opening does not mutate inventory")
	check(AlchemyManager.save_collection() == alchemy, "Opening does not mutate farm or collection")
	check(InteractionHandler.is_blocked(), "World interaction stops while inventory is open")
	check(ui.panel.size.x < get_viewport().get_visible_rect().size.x * 0.8, "Grid remains compact")
	await capture("inventory-grid")
	await check_arranging()
	await check_actions()
	await check_saving()
	await check_resizing()
	await press_inventory()
	check(not ui.visible and not MenuManager.menu_ui.visible, "I closes the inventory in one press")
	check(not InteractionHandler.is_blocked(), "Closing restores world interaction")
	await press_inventory()
	check(ui.visible, "Inventory reopens cleanly")
	ui.on_cancel()
	check(not ui.visible and not MenuManager.menu_ui.visible, "Escape closes the compact menu")
	check_stacks()
	MenuManager.menu_ui.queue_free()
	world.queue_free()
	await get_tree().create_timer(0.2).timeout
	print("Compact inventory checks passed: ", checks)
	get_tree().quit()

func check_arranging() -> void:
	var seed: int = ui.model.order.find("seed/carrot")
	var destination := 35
	var source: Button = ui.grid.get_child(seed)
	var target: Button = ui.grid.get_child(destination)

	var data: Dictionary = {"satchel": ui.get_instance_id(), "source": seed, "key": "seed/carrot"}

	if DisplayServer.get_name() != "headless":
		get_viewport().warp_mouse(source.get_global_rect().get_center())
		source.force_drag(data, Control.new())
		data = source._get_drag_data(Vector2.ZERO)

	check(target._can_drop_data(Vector2.ZERO, data), "Empty slots accept item drags")
	check(
		not target._can_drop_data(Vector2.ZERO, {"satchel": -1, "source": seed}),
		"Reject unrelated drag data"
	)

	if DisplayServer.get_name() == "headless":
		target._drop_data(Vector2.ZERO, data)
	else:
		get_viewport().warp_mouse(target.get_global_rect().get_center())
		var motion := InputEventMouseMotion.new()

		motion.position = target.get_global_rect().get_center()
		Input.parse_input_event(motion)
		await frames()
		var released := InputEventMouseButton.new()

		released.button_index = MOUSE_BUTTON_LEFT
		released.position = target.get_global_rect().get_center()
		released.pressed = false
		Input.parse_input_event(released)

	await frames()
	check(ui.model.order[destination] == "seed/carrot", "Drop moves stack to requested empty slot")
	check(ui.model.entry(seed).is_empty(), "Source is now empty")
	check(AlchemyManager.homestead.state.seeds == 6, "Dragging cannot spend seeds")
	var carrot: int = ui.model.order.find("item/carrot")

	ui.move(destination, carrot)
	await frames()
	check(ui.model.order[carrot] == "seed/carrot", "Dropping onto another stack swaps slots")
	check(ui.model.order[destination] == "item/carrot", "Swap preserves displaced stack")
	ui.refresh()
	check(ui.model.order[destination] == "item/carrot", "Refreshing keeps arrangement")
	ui._hover(destination)
	check(
		(
			ui.item_details.picture.texture != null
			and ui.item_details.details.text.contains("Carrot")
			and ui.item_details.details.text.contains("Restores")
			and ui.item_details.details.text.contains("[i]")
		),
		"Hover shows a larger sprite, useful item details and flavour text"
	)
	ui.organize()
	await frames()
	check(ui.model.order[0] == "item/carrot", "Organize sorts by name")
	check(ui.model.entries.size() == 3, "Organizing cannot duplicate or remove items")

func check_actions() -> void:
	var keys: Array = ui.model.entries.keys()
	var potion_keys := keys.filter(func(key): return key.begins_with("item/"))
	var potion_key: String = potion_keys[0]

	PlayerManager.player.current_hp = 1
	ui.select(ui.model.order.find(potion_key))
	check(InventoryManager.get_items()[0].quantity == 5, "Selecting a cell never consumes its item")
	check(ui.action.visible and ui.action.text == "Use", "Consumables get an explicit Use action")
	ui.action.pressed.emit()
	await frames()
	check(InventoryManager.get_items()[0].quantity == 4, "Use consumes exactly one potion")
	check(PlayerManager.player.current_hp > 1, "Potion still runs its existing effect")
	ui.select(ui.model.order.find("seed/carrot"))
	check(not ui.action.visible, "Seeds do not offer an invalid consume action")
	ui.select(ui.model.order.find("item/carrot"))
	check(ui.action.visible and ui.action.text == "Place", "Physical items get Place action")
	ui.action.pressed.emit()
	await frames()
	check(FarmUI.placement.visible and not ui.visible, "Place goes directly to world placement")
	FarmUI.placement.on_cancel()
	check(
		AlchemyManager.ledger.bag("carrot").size() == 2,
		"Cancelling placement retains exact physical objects"
	)
	await press_inventory()

func check_saving() -> void:
	ui.move(0, 35)
	await frames()
	var saved := InventoryManager.save_inventory()

	InventoryManager.load_inventory({})
	InventoryManager.load_inventory(JSON.parse_string(JSON.stringify(saved)))
	await frames()
	check(
		InventoryManager.save_inventory() == saved,
		"Quantities and grid order survive JSON save/load"
	)
	GameStateManager.save_game_to_file("user://compact-inventory-world.dat")
	InventoryManager.load_inventory({})
	await GameStateManager.load_game_from_file("user://compact-inventory-world.dat")
	await frames()
	check(
		InventoryManager.save_inventory() == saved,
		"Shared game save restores arrangement and items"
	)
	await press_inventory()
	check(ui.visible, "Compact inventory opens after shared save load")
	var before := AlchemyManager.save_collection()

	InventoryManager.load_inventory(
		{"0": {"item_path": "res://Resources/Items/potion.tres", "quantity": 2}}
	)
	await frames()
	check(InventoryManager.get_items()[0].quantity == 2, "Old inventory saves still load")
	check(
		AlchemyManager.save_collection() == before,
		"Old inventory migration leaves physical objects and farm intact"
	)

func check_resizing() -> void:
	var window := get_tree().root
	var original := window.size
	var original_scale := window.content_scale_size

	window.content_scale_size = Vector2i(640, 480)
	window.size = Vector2i(640, 480)
	await frames()
	ui._resize()
	await frames()
	check(
		ui.panel.position.x >= 0 and ui.panel.position.y >= 0,
		"Compact grid remains inside smaller windows"
	)
	check(
		ui.panel.size.x <= get_viewport().get_visible_rect().size.x,
		"Small window has no horizontal clipping"
	)
	check(ui.grid.columns == 8, "Grid reflows for a smaller viewport")
	await capture("inventory-small")
	window.content_scale_size = original_scale
	window.size = original
	await frames()

func check_stacks() -> void:
	var inventory := Inventory.new()

	inventory.initialize(1)
	var item := ConsumableResource.new()

	item.id = "stack-test"
	item.stackable = true
	item.max_stack = 3
	check(inventory.add_item(item, 8), "Inventory grows rather than dropping overflow")
	check(
		inventory.get_items().map(func(slot): return slot.quantity) == [3, 3, 2],
		"Stacks respect maximum stack size"
	)
	check(not inventory.remove_item(item, 9), "Insufficient removal fails atomically")
	check(inventory.get_items()[0].quantity == 3, "Failed removal cannot partially consume items")
	check(inventory.remove_item(item, 5), "Removal spans multiple stacks")
	check(
		inventory.get_items().map(func(slot): return slot.quantity) == [1, 2],
		"Remaining quantities stay correct"
	)
	InventoryManager.load_inventory(
		{
			"0": {"item_path": "res://Resources/Items/potion.tres", "quantity": 12},
			"1": {"item_path": "res://Resources/Items/Equipment/sword.tres", "quantity": 1}
		}
	)
	var potions := 0

	for slot in InventoryManager.get_items():
		if slot.item.id == "potion":
			potions += slot.quantity

	check(potions == 12, "Migrating oversized legacy stacks retains every potion")
	check(
		InventoryManager.get_items().any(
			func(slot): return slot.item.resource_path.ends_with("sword.tres")
		),
		"Overflow migration cannot overwrite another item"
	)
	var resource := ItemResource.new()

	resource.id = "material-test"
	inventory.add_item(resource, 4)
	check(
		inventory.get_items().filter(func(slot): return slot.item == resource)[0].quantity == 4,
		"Ordinary materials can stack"
	)

	for index in range(37):
		var material := ItemResource.new()

		material.id = "material-%d" % index
		material.name = "Material %d" % index
		InventoryManager.add_item(material)

	ui.refresh()
	check(ui.model.entries.size() > 36, "More than 36 stacks remain accessible")
	check(
		ui.grid.get_child_count() == 48, "Extra stacks add a scrollable row instead of disappearing"
	)

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return

	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
