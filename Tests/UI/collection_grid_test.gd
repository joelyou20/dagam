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
	CardManager.save_path = "user://card-grid.json"
	CardManager.load_collection({}, false)
	check(CardManager.blank_cards.grant(BlankCardInventory.basic(), 20), "Stock fixture blanks")
	world = load("res://Scenes/Environments/FerryDock.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(1.2).timeout
	check(not HotbarUI.panel.visible, "Hotbar starts hidden")
	FlagManager.set_flag(HotbarUI.UNLOCK_FLAG)
	await pause()
	check(HotbarUI.panel.visible, "An unlock flag reveals the hotbar")
	CardManager.mark_seen("rock")
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	await pause()
	var ui = MenuManager.menu_ui.content_uis.Collection

	check(HotbarUI.visible, "Collection and the hotbar are visible together")

	check(ui.navigation.buttons.size() == 3, "No inventory navigation remains")
	var rock = ui.grid.get_children().filter(func(slot): return slot.item_id == "rock")[0]

	check(
		rock.encountered and not rock.unlocked and rock.picture.modulate.a == .5,
		"Encountered world objects show a translucent sprite"
	)
	ui.owned_filter.button_pressed = true
	check(
		ui.grid.get_children().all(func(slot): return slot.quantity > 0),
		"Owned only excludes discovered cards with no owned copies"
	)
	ui.owned_filter.button_pressed = false
	MenuManager.hide_menu(true)
	check(CardManager.inscribe("collection/rock", "rock").ok, "Capture the encountered object")
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	await pause()
	rock = ui.grid.get_children().filter(func(slot): return slot.item_id == "rock")[0]
	check(rock.unlocked and rock.picture.modulate.a == 1, "Collected cards show their solid sprite")
	ui.owned_filter.button_pressed = true
	rock = ui.grid.get_children().filter(func(slot): return slot.item_id == "rock")[0]
	check(rock.quantity == 1 and ui.page == 0, "Owned only shows the owned copy on page one")
	ui.inspect("rock")
	check(ui.preview.visible and ui.preview.card_id == "IT-001", "Hover previews the matching card")
	var drag := {"collection": ui.get_instance_id(), "card": "IT-001"}

	check(HotbarUI.accepts(drag), "Collection cards can be dragged onto quick slots")

	await pause()
	var start: Vector2 = rock.get_global_rect().get_center()
	var end: Vector2 = HotbarUI.row.get_child(0).get_global_rect().get_center()

	if DisplayServer.get_name() != "headless":
		get_viewport().warp_mouse(start)

	mouse_motion(start, false)
	await pause()
	mouse_button(start, true)
	await pause()
	mouse_motion(start + Vector2(24, 0), true)
	await pause()
	check(get_viewport().gui_is_dragging(), "Mouse movement starts a real Collection drag")
	mouse_motion(end, true)
	await pause()
	mouse_button(end, false)
	await pause()

	check(CardManager.quick_slots[0] == "IT-001", "A drop binds the chosen card")
	check(
		CardManager.quantity("IT-001") == 1, "Dragging a binding is not a transfer or consumption"
	)
	var spoofed: Dictionary = drag.duplicate()

	spoofed.collection = -1
	check(not HotbarUI.accepts(spoofed), "Foreign drag payloads are rejected")
	var key := InputEventKey.new()

	key.physical_keycode = KEY_0
	key.pressed = true
	HotbarUI._input(key)
	check(
		CardManager.quick_slots[9] == "IT-001",
		"Number zero assigns the hovered card to the tenth slot"
	)
	ui.owned_filter.button_pressed = false
	var all_items: Array = []

	for page in range(ui.page_count):
		for cell in ui.grid.get_children():
			all_items.append(cell.item_id)

		if page < ui.page_count - 1:
			ui.change_page(1)
			await pause()

	check(all_items.size() == CardManager.items.size(), "Pagination covers every catalog item")
	check(ui.next_button.disabled, "The final page cannot advance past the catalog")
	ui.change_page(-ui.page_count)
	await pause()
	ui.inspect("rock")
	var quantity := CardManager.quantity("IT-001")

	ui.equip_item("rock")
	await pause()
	check(
		HotbarUI.held_card().id == "IT-001" and CardManager.quantity("IT-001") == quantity,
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

	check(
		HotbarUI.panel.get_global_rect().end.x <= get_viewport().get_visible_rect().end.x,
		"The hotbar fits beside the Collection on a small screen"
	)

	if DisplayServer.get_name() != "headless":
		ui.inspect("rock")
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://collection-small.png")

	ui.owned_filter.button_pressed = true
	check(
		CardManager.apply_and_save(func(): return {"ok": CardManager.spend_cards("IT-001")}).ok,
		"Spend the last owned copy"
	)
	await pause()
	check(
		ui.grid.get_children().all(func(slot): return slot.item_id != "rock"),
		"Owned only refreshes after the last copy is spent"
	)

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
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.position = point
	event.global_position = point
	get_viewport().push_input(event, true)

func mouse_motion(point: Vector2, dragging: bool) -> void:
	var event := InputEventMouseMotion.new()

	event.position = point
	event.global_position = point
	event.relative = Vector2(24, 24)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if dragging else 0
	get_viewport().push_input(event, true)
