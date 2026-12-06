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
	await get_tree().create_timer(.12).timeout

func run() -> void:
	AlchemyManager.save_path = "user://card-grid.json"
	AlchemyManager.load_collection({}, false)
	check(AlchemyManager.blank_cards.grant(BlankCardInventory.basic(), 20), "Stock fixture blanks")
	world = load("res://Scenes/Root.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause()
	AlchemyManager.mark_seen("rock")
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	await pause()
	var ui = MenuManager.menu_ui.content_uis.Collection

	check(ui.navigation.buttons.size() == 3, "No inventory navigation remains")
	var rock = ui.grid.get_children().filter(func(slot): return slot.item_id == "rock")[0]

	check(
		rock.encountered and not rock.unlocked and rock.picture.modulate.a == .5,
		"Encountered world objects show a translucent sprite"
	)
	MenuManager.hide_menu(true)
	check(AlchemyManager.inscribe("collection/rock", "rock").ok, "Capture the encountered object")
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	await pause()
	rock = ui.grid.get_children().filter(func(slot): return slot.item_id == "rock")[0]
	check(rock.unlocked and rock.picture.modulate.a == 1, "Collected cards show their solid sprite")
	ui.inspect("rock")
	check(ui.preview.visible and ui.preview.card_id == "IT-001", "Hover previews the matching card")
	var drag := {"collection": ui.get_instance_id(), "card": "IT-001"}

	check(HotbarUI.accepts(drag), "Collection cards can be dragged onto quick slots")

	if DisplayServer.get_name() == "headless":
		HotbarUI.row.get_child(0)._drop_data(Vector2.ZERO, drag)
	else:
		var start: Vector2 = rock.get_global_rect().get_center()
		var end: Vector2 = HotbarUI.row.get_child(0).get_global_rect().get_center()

		get_viewport().warp_mouse(start)
		await pause()
		mouse_button(start, true)
		await pause()
		mouse_motion(start + Vector2(24, 0))
		await pause()
		check(get_viewport().gui_is_dragging(), "Mouse movement starts a real Collection drag")
		mouse_motion(end)
		await pause()
		mouse_button(end, false)
		await pause()

	check(AlchemyManager.quick_slots[0] == "IT-001", "A drop binds the chosen card")
	check(
		AlchemyManager.quantity("IT-001") == 1,
		"Dragging a binding is not a transfer or consumption"
	)
	var spoofed: Dictionary = drag.duplicate()

	spoofed.collection = -1
	check(not HotbarUI.accepts(spoofed), "Foreign drag payloads are rejected")
	var key := InputEventKey.new()

	key.physical_keycode = KEY_0
	key.pressed = true
	HotbarUI._input(key)
	check(
		AlchemyManager.quick_slots[9] == "IT-001",
		"Number zero assigns the hovered card to the tenth slot"
	)
	var all_items: Array = []

	for page in range(ui.page_count):
		for cell in ui.grid.get_children():
			all_items.append(cell.item_id)

		if page < ui.page_count - 1:
			ui.change_page(1)
			await pause()

	check(all_items.size() == AlchemyManager.items.size(), "Pagination covers every catalog item")
	check(ui.next_button.disabled, "The final page cannot advance past the catalog")
	ui.change_page(-ui.page_count)
	await pause()
	ui.inspect("rock")
	var quantity := AlchemyManager.quantity("IT-001")

	ui.equip_item("rock")
	await pause()
	check(
		HotbarUI.held_card().id == "IT-001" and AlchemyManager.quantity("IT-001") == quantity,
		"Equipping from Collection keeps the card owned"
	)
	check(not UIManager.has_open_ui(), "Equipping returns directly to world control")
	HotbarUI.select(HotbarUI.selected)
	var window := get_window()
	var original := window.size
	var scale := window.content_scale_size

	window.content_scale_size = Vector2i(560, 420)
	window.size = Vector2i(560, 420)
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	await pause()
	check(
		ui.panel.position.x >= 0 and ui.panel.position.y >= 0,
		"Small layouts keep the compact sheet on-screen"
	)

	if DisplayServer.get_name() != "headless":
		ui.inspect("rock")
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://collection-small.png")

	window.content_scale_size = scale
	window.size = original
	MenuManager.hide_menu(true)
	world.queue_free()
	await pause()
	print("Card collection, pagination and quick-slot checks passed: ", checks)
	get_tree().quit()

func mouse_button(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()

	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = point
	Input.parse_input_event(event)

func mouse_motion(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()

	event.position = point
	event.relative = Vector2(24, 24)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(event)
