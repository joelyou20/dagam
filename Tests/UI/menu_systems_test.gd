extends Node
var checks := 0
var failures := 0

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		failures += 1
		push_error(message)

func _ready() -> void:
	call_deferred("run")

func frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func run() -> void:
	CardManager.save_path = "user://menu-systems.json"
	CardManager.load_collection({}, false)
	check(CardManager.blank_cards.grant(BlankCardInventory.basic(), 20), "Stock fixture blanks")
	var world = load("res://Tests/World/Fixtures/MeadowTestWorld.tscn").instantiate()

	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(0.4).timeout
	await _check_escape()
	check(CardManager.inscribe("menu/rock", "rock").ok, "Discover a card for preview")
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	await frames()
	var menu = MenuManager.menu_ui
	var collection_page = menu.content_uis.Collection

	check(not menu.content_uis.has("Inventory"), "Collection replaces Inventory")

	var expected: Rect2 = collection_page.panel.get_global_rect()
	var nav: Vector2 = collection_page.navigation.position

	for tab in [MenuTabs.Tab.COLLECTION, MenuTabs.Tab.JOURNAL, MenuTabs.Tab.OPTIONS]:
		menu.open_root(tab)
		await frames()
		var sheet = UIManager.top()

		check(
			sheet.panel.get_global_rect().is_equal_approx(expected),
			"Every tab keeps the inventory panel size"
		)
		check(sheet.navigation.position.is_equal_approx(nav), "Navigation never moves between tabs")

		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(
				"user://menu-%s.png" % sheet.navigation.selected
			)

	menu.open_root(MenuTabs.Tab.COLLECTION)
	await frames()
	var collection = menu.content_uis.Collection

	collection.inspect("rock")
	collection._leave_slot("rock")
	check(
		collection.preview.visible, "Card remains available when cursor crosses to its effect tags"
	)
	var preview = collection.preview

	preview.show_card("IT-023")
	check(preview.regions.has("IT-023"), "Card renderer exports keyword hit regions")
	var region: Dictionary = preview.regions["IT-023"][0]
	var rect: Array = region.rect
	var ratio: float = minf(preview.size.x / 1024.0, preview.size.y / 1536.0)
	var origin: Vector2 = (preview.size - Vector2(1024, 1536) * ratio) * 0.5
	var point: Vector2 = origin + Vector2(rect[0] + rect[2] / 2, rect[1] + rect[3] / 2) * ratio

	check(
		preview.keyword_at(point) == "Destroy",
		"Hover regions match actual printed keyword positions"
	)
	var motion := InputEventMouseMotion.new()

	motion.position = point
	preview._gui_input(motion)
	check(
		preview.explanation.visible and "Loss" in preview.explanation.text,
		"Keyword hover explains the rule"
	)
	check(CardManager.deck.cards.is_empty(), "Collection starts without a training deck")
	collection.deck_builder.add_card("IT-004")
	check(CardManager.deck.cards.is_empty(), "Unowned cards cannot be added")
	var deck_ids: Array = preload("res://Resources/Battle/Rules/meadow_loan.tres").cards

	for id in deck_ids:
		var item: String = CardManager.cards[id].item_id

		check(CardManager.grant_cards_for_object(item, 1), "A deck card is owned")
		collection.deck_builder.add_card(id)

	check(CardManager.deck.cards.size() == 20, "A complete owned deck can be built")
	collection.deck_builder.remove_card("IT-001")
	check(CardManager.deck.cards.size() == 19, "Click deck sprite to remove one copy")
	collection.deck_builder.add_card("IT-001")
	check(CardManager.deck.cards.size() == 20, "Click collection sprite to add a copy")
	collection.deck_builder.add_card("IT-001")
	check(CardManager.deck.cards.size() == 20, "Deck cannot exceed twenty")

	var builder = collection.deck_builder

	builder.selection.get_child(0).mouse_entered.emit()
	check(collection.preview.visible, "Hovering the selected deck displays its card preview")
	check(
		collection.preview.card_id == CardManager.deck.cards[0], "Deck hover previews its own card"
	)
	builder.deck_action(0)
	await frames()
	check(
		CardManager.deck.entries.size() == 2 and CardManager.deck.cards.is_empty(),
		"New deck starts empty and selected"
	)
	var second: String = CardManager.deck.active

	builder.name_input.text = "River tricks"
	builder.rename_deck()
	check(CardManager.deck.current().name == "River tricks", "Deck can be named")
	builder.add_card("IT-001")
	check(CardManager.deck.cards == ["IT-001"], "The new deck edits independently")
	builder.select_deck(0)
	check(CardManager.deck.cards.size() == 20, "Selecting another deck loads its saved cards")
	builder.select_deck(1)
	check(
		CardManager.deck.active == second and CardManager.deck.cards == ["IT-001"],
		"Dropdown restores the chosen deck"
	)
	var library := CardManager.save_collection()

	check(
		CardManager.load_collection(JSON.parse_string(JSON.stringify(library)), false),
		"Multiple named decks survive JSON persistence"
	)
	builder.delete_dialog.confirmed.emit()
	await frames()
	check(
		CardManager.deck.entries.size() == 1 and CardManager.deck.cards.size() == 20,
		"Deleting a deck selects the remaining deck"
	)
	check(not CardManager.deck.delete(), "The last deck cannot be deleted")

	var saved := CardManager.save_collection()

	check(CardManager.load_collection(saved, false), "Deck round trips through existing save")
	check(
		CardManager.deck.cards == saved.decks.entries[0].cards, "Saved deck selection survives load"
	)
	var bad: Dictionary = saved.duplicate(true)

	bad.decks.entries[0].cards = ["not-a-card"]
	check(not CardManager.load_collection(bad, false), "Malformed deck is rejected")
	check(
		CardManager.deck.cards == saved.decks.entries[0].cards, "Rejected save preserves prior deck"
	)
	bad = saved.duplicate(true)
	bad.decks.entries[0].cards = 7
	check(
		not CardManager.load_collection(bad, false), "Invalid deck value types cannot mutate a save"
	)
	bad.decks.entries[0].cards = ["IT-001", "IT-001", "IT-001"]
	check(not CardManager.load_collection(bad, false), "Three copies are rejected on load")

	var window := get_window()
	var original := window.size
	var scale_size := window.content_scale_size

	for dimensions in [Vector2i(640, 480), Vector2i(560, 420)]:
		window.content_scale_size = dimensions
		window.size = dimensions
		menu.open_root(MenuTabs.Tab.COLLECTION)
		await frames()
		collection_page._resize()
		await frames()
		expected = collection_page.panel.get_global_rect()
		nav = collection_page.navigation.position

		for tab in [MenuTabs.Tab.COLLECTION, MenuTabs.Tab.JOURNAL, MenuTabs.Tab.OPTIONS]:
			menu.open_root(tab)
			await frames()
			var sheet = UIManager.top()

			check(
				sheet.panel.get_global_rect().is_equal_approx(expected),
				"Small viewport tabs share a fixed frame"
			)
			check(
				sheet.navigation.position.is_equal_approx(nav),
				"Small viewport navigation stays fixed"
			)
			check(
				sheet.panel.position.y + sheet.panel.size.y <= dimensions.y,
				"Sheet stays within viewport height"
			)

	window.content_scale_size = scale_size
	window.size = original
	MenuManager.set_menu(false)
	await frames()
	world.queue_free()
	await frames()
	print("Shared menu and deck checks passed: ", checks)
	get_tree().quit(1 if failures else 0)

func _check_escape() -> void:
	FlagManager.set_flag(HotbarUI.UNLOCK_FLAG)
	HotbarUI.select(1)
	check(HotbarUI.selected == 1, "A card is selected before opening Settings")
	_press_escape()
	await frames()
	check(
		MenuManager.current_tab == MenuTabs.Tab.OPTIONS and MenuManager.menu_ui.visible,
		"The first Escape opens Settings even with a selected card"
	)
	check(HotbarUI.selected == -1, "Opening Settings stows the held card")
	_press_escape()
	await frames()
	check(not MenuManager.menu_ui.visible, "Escape closes Settings with one press")
	_press_escape()
	await frames()
	check(MenuManager.menu_ui.visible, "The next Escape opens Settings again")
	_press_escape()
	await frames()

	DialogManager.show_prompt("escape_test", ["A dialogue."])
	_press_escape()
	await frames()
	check(
		not DialogManager.is_showing_dialog() and not MenuManager.menu_ui.visible,
		"Escape dismisses dialogue before opening Settings"
	)

func _press_escape() -> void:
	var event := InputEventKey.new()

	event.physical_keycode = KEY_ESCAPE
	event.keycode = KEY_ESCAPE
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var release := event.duplicate() as InputEventKey

	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
