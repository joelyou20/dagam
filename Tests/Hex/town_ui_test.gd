extends SceneTree
var game: Control
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		quit(1)
		assert(value, message)

func frames() -> void:
	await process_frame
	await process_frame

func run() -> void:
	var manager := root.get_node("HexManager")

	manager.training_mode = true
	check(manager.initialize(), "Active item battle runtime initializes")
	var fixture = JSON.parse_string(
		FileAccess.get_file_as_string("res://Tests/Hex/Native/fixtures/town_ui.json")
	)

	check(
		manager.session.request({"op": "load", "game": fixture}).get("ok", false),
		"Load the town battle fixture"
	)
	manager.session.request({"op": "view"})
	game = load("res://Scenes/Hex/HexBattle.tscn").instantiate()
	root.add_child(game)
	await frames()
	game.set_battle_active(true)
	game.paused = false
	game._refresh()
	game.music.stop()
	await frames()
	var state: Dictionary = manager.session.state
	var can: Dictionary = state.players[0].artifacts[0]
	var lynx: Dictionary = state.players[0].hand[0]

	check(
		not game.controls.get_children().any(
			func(child): return child is Button and child.text == "Board abilities"
		),
		"The global Board Abilities button is removed"
	)
	check(
		can.uid in game.stage.activatable_uids,
		"An activatable Garbage Can has a visual board highlight"
	)
	check(
		game.active_abilities.options(can.uid).all(
			func(option): return option.label.begins_with("Garbage Can")
		),
		"Garbage Can actions keep their own label"
	)
	check(
		not game.active_abilities.recycle_options().is_empty(),
		"Recycle remains separately available from discard"
	)
	game._inspect(lynx)
	check(
		game.inspection.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"The battle preview cannot capture or pin the cursor"
	)
	check(
		game.status_display.tooltip.visible, "Keyword descriptions are visible beside the preview"
	)
	check(
		game.inspector.keywords_for(lynx.id).any(func(effect): return effect.name == "Ambush"),
		"Printed card keywords appear in the details section"
	)
	var motion := InputEventMouseMotion.new()

	motion.position = Vector2(50, 100)
	game.inspection._gui_input(motion)
	check(
		not game.inspection.explanation.visible,
		"Combat does not open nested keyword hover tooltips"
	)
	game.inspection.request_hide()
	check(
		not game.inspection.visible and not game.status_display.tooltip.visible,
		"Leaving the source dismisses the card and details immediately"
	)
	var stale := Button.new()

	game.add_child(stale)
	game.positions["ambush-freed"] = stale
	stale.free()
	game.targeting_ui.selection = {
		"source": {"uid": "ambush-freed", "id": "IT-038"}, "destinations": []
	}
	game.targeting_ui._update_target_overlay()
	check(game.target_overlay.active, "Ambush targeting tolerates a freed response card")
	game.targeting_ui._clear_targeting()
	game.positions.erase("ambush-freed")
	var button: Button = game.positions[can.uid]

	root.warp_mouse(button.get_global_rect().get_center())
	await frames()
	mouse_button(true)
	await frames()
	game.active_abilities._process(0.1)
	mouse_button(false)
	await frames()
	check(game.targeting.is_empty(), "A short click does not activate a board ability")
	mouse_button(true)
	await frames()
	game.active_abilities._process(0.5)
	mouse_button(false)
	await frames()
	check(
		not game.targeting.is_empty() and game.targeting.source.uid == can.uid,
		"Holding the highlighted card opens its own direct targets"
	)
	check(
		not game.active_abilities.consume_click(button),
		"Real hold release consumes its click and clears the suppression flag"
	)
	game.targeting_ui._clear_targeting()
	var pile: Button = game.pile_controls["0-discard"]

	check(
		pile.get_theme_stylebox("normal").border_color == Color("d5e89b"),
		"The discard pile highlights available Recycle cards"
	)
	root.warp_mouse(pile.get_global_rect().get_center())
	await frames()
	mouse_button(true)
	await frames()
	game.active_abilities._process(0.5)
	mouse_button(false)
	await frames()
	check(
		is_instance_valid(game.card_picker), "Multiple Recycle cards first use one card choice each"
	)
	check(
		game.card_picker.cards.size() == 2,
		"Recycle does not list one duplicate card per destination slot"
	)
	game._close()
	mouse_button(true)
	await frames()
	mouse_button(false)
	await frames()
	check(
		game.card_picker.cards.size() == 4, "The next short pile click opens its ordinary gallery"
	)
	game._close()

	if DisplayServer.get_name() != "headless":
		game._inspect(lynx)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://town-active-abilities.png")

	game.queue_free()
	await frames()
	manager.training_mode = false
	print("Town battle interaction checks passed: ", checks)
	quit()

func mouse_button(pressed: bool) -> void:
	var event := InputEventMouseButton.new()

	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = root.get_mouse_position()
	Input.parse_input_event(event)
