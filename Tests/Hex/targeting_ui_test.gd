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
	var target := Fixture.unit(table, "carp")
	var source := Fixture.unit(table, "lily", 0, 1)

	target.hp = 1
	table.actions.entry_effects(source)
	table.resolution.pump()
	check(Fixture.install(manager.session, table), "Pending Lily ability loads")
	game = load("res://Scenes/Hex/HexBattle.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_battle_active(true)
	game.paused = false
	game._refresh()
	game.ai_timer.stop()
	await process_frame
	check(
		game.modal == null and not game.targeting.is_empty(), "Healing uses direct board targeting"
	)
	check(game.target_overlay.active, "Pending ability displays an aiming arrow")
	check(game.stage.resolving_uid == source.uid, "Source animates while its ability resolves")
	game._inspect(manager.session.state.players[0].board[1])
	check(game.status_display.tooltip.visible, "Source preview describes its resolving ability")
	game._clicked({}, {"zone": "board", "side": 1, "slot": 2})
	check(
		not game.targeting.is_empty(), "Clicking an empty invalid target leaves the choice intact"
	)
	game._clicked(
		manager.session.state.players[0].board[0], {"zone": "board", "side": 0, "slot": 0}
	)
	check(
		manager.session.state.players[0].board[0].hp == 3,
		"Board click fully heals the selected Carp"
	)
	check(
		game.targeting.is_empty() and not game.target_overlay.active,
		"Resolution clears aiming cues"
	)
	var plate := Fixture.card(table, "pressure-plate")
	var saved: Dictionary = manager.session.request({"op": "save"}).game

	saved.serial = table.match_state.data.serial
	saved.players[0].hand = [plate]
	check(
		manager.session.request({"op": "load", "game": saved}).get("ok", false),
		"Slot spell fixture loads"
	)
	game._refresh()
	game._clicked(manager.session.state.players[0].hand[0], {"zone": "hand"})
	check(
		game.modal == null and game.stage.target_keys.has("board-1-4"),
		"Slot spell highlights legal enemy hexes"
	)
	game._clicked({}, {"zone": "board", "side": 1, "slot": 4})
	check(
		manager.session.request({"op": "save"}).game.itemPlates[1][4] != null,
		"Hex click places Pressure Plate"
	)
	game.set_battle_active(false)
	game.queue_free()
	await create_timer(0.6).timeout
	print("Native direct targeting checks passed: ", checks)
	quit()
