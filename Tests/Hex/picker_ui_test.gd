extends SceneTree
const Fixture = preload("res://Tests/Hex/Native/support/BattleFixture.gd")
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

func run() -> void:
	var manager := root.get_node("HexManager")

	manager.training_mode = true
	check(manager.initialize(), "Native battle initializes")
	var table := Fixture.empty()
	var ocelot := Fixture.unit(table, "ocelot")

	for index in range(8):
		table.match_state.data.players[0].deck.append(Fixture.card(table, "tomcat"))

	table.actions.entry_effects(ocelot)
	table.resolution.pump()
	check(Fixture.install(manager.session, table), "Ocelot search fixture loads")
	game = load("res://Scenes/Hex/HexBattle.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_battle_active(true)
	game.paused = false
	game._refresh()
	game.ai_timer.stop()
	await process_frame
	await process_frame
	var picker: Control = game.card_picker

	check(is_instance_valid(picker) and game.modal == null, "Deck search uses a dimmed card picker")
	check(picker.cards.size() == 8, "Each eligible card appears once across all destinations")
	check(
		picker.get_child(0) is ColorRect and picker.get_child(0).color.a < 1,
		"Background is translucent"
	)
	check(
		picker.grid.columns > 3 and picker.cards[0].custom_minimum_size.y <= 192,
		"Thumbnails fit a compact grid"
	)
	check(
		picker.cards[0].get_theme_stylebox("normal") is StyleBoxEmpty,
		"Thumbnails have no opaque panel"
	)
	check(picker.footer.get_child_count() == 1, "Selection needs no separate named button")
	var wanted: String = picker.cards[3].card.uid
	var point: Vector2 = picker.cards[3].get_global_rect().get_center()

	for pressed in [true, false]:
		var event := InputEventMouseButton.new()

		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame

	check(
		game.card_picker == null and game.targeting.destinations.size() == 5,
		"Clicking a card begins its legal placement"
	)
	game._clicked({}, {"zone": "board", "side": 0, "slot": 3})
	check(
		manager.session.state.players[0].board[3].uid == wanted,
		"Board click resolves the exact selected card"
	)
	check(
		manager.session.state.players[0].deckCount == 7,
		"Search removes only the chosen card from the deck"
	)
	game.set_battle_active(false)
	game.queue_free()
	await create_timer(0.6).timeout
	print("Native compact picker checks passed: ", checks)
	quit()
