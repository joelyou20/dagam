extends SceneTree
var game
var checks := 0

var source: Dictionary
var before: float
var plane: Dictionary
var control: Dictionary

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> bool:
	if not value:
		push_error(message)
		quit(1)

		return false

	checks += 1

	return true

func run() -> void:
	for phase in [prepare_targets, verify_target_selection, resolve_selection]:
		if not await phase.call():
			return

func prepare_targets() -> bool:
	root.get_node("AlchemyManager").legacy_catalog_enabled = true
	game = load("res://Scenes/Hex/HexBattle.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_battle_active(true)
	game.ai_timer.stop()
	game.engine.request({"op": "new", "seed": 42})
	game.engine.runtime.evaluate(
		FileAccess.get_file_as_string("res://Tests/Hex/fixtures/targeting_ui_test-1.js")
	)
	game.engine.request({"op": "view"})
	game.paused = false
	game._refresh()
	game.ai_timer.stop()
	await process_frame

	if not check(
		game.modal == null and not game.targeting.is_empty(), "Board choice must not open a modal"
	):
		return false

	if not check(
		game.target_overlay.active and game.target_overlay.points.size() == 1,
		"Choice must show its aiming arrow and target"
	):
		return false

	if not check(game.stage.target_keys == ["board-0-0"], "Only legal target slots should pulse"):
		return false

	source = game.engine.state.players[1].board[0]

	if not check(
		game.stage.resolving_uid == source.uid, "Trigger source must animate separately from target"
	):
		return false

	game._inspect(source)

	if not check(
		game.status_display.tooltip.visible, "Source inspection must show its resolving ability"
	):
		return false

	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://direct-targeting.png")

	before = game.engine.state.players[0].board[0].hp

	game._clicked({}, {"zone": "board", "side": 1, "slot": 2})

	return true

func verify_target_selection() -> bool:
	if not check(not game.targeting.is_empty(), "Invalid target must not resolve a choice"):
		return false

	game._clicked(game.engine.state.players[0].board[0], {"zone": "board", "side": 0, "slot": 0})

	if not check(
		game.engine.state.choice == null and game.engine.state.players[0].board[0].hp == before + 1,
		"Board click must execute the selected engine choice"
	):
		return false

	if not check(
		game.targeting.is_empty() and not game.target_overlay.active,
		"Resolved choices must clear targeting cues"
	):
		return false

	plane = game.engine.state.players[0].hand[0]

	game._clicked(plane, {"zone": "hand"})

	if not check(
		game.modal == null and game.targeting.destinations.size() == 6,
		"Plane placement must select directly from all six friendly hexes"
	):
		return false

	game._clicked({}, {"zone": "board", "side": 0, "slot": 4})

	if not check(
		game.engine.state.players[0].planes[4].types == [],
		"Clicking an empty hex must play the Plane there"
	):
		return false

	game.engine.runtime.evaluate(
		FileAccess.get_file_as_string("res://Tests/Hex/fixtures/targeting_ui_test-2.js")
	)
	game.engine.request({"op": "view"})
	game._refresh()
	control = game.engine.state.players[0].hand[0]

	game._clicked(control, {"zone": "hand"})

	return true

func resolve_selection() -> bool:
	if not check(
		game.modal == null and game.stage.target_keys.has("board-1-0"),
		"Mind Control must begin by selecting its enemy creature"
	):
		return false

	game._clicked(game.engine.state.players[1].board[0], {"zone": "board", "side": 1, "slot": 0})

	if not check(
		game.modal == null and game.stage.target_keys.has("board-0-4"),
		"Mind Control must then select a friendly destination without a list"
	):
		return false

	game._clicked({}, {"zone": "board", "side": 0, "slot": 4})

	if not check(
		(
			game.engine.state.players[0].board[4] != null
			and game.engine.state.players[1].board[0] == null
		),
		"The two-step selection must apply its original engine option"
	):
		return false

	game.set_battle_active(false)
	game.queue_free()
	await create_timer(0.5).timeout
	print("Direct battlefield targeting checks passed: ", checks)
	quit()

	return true
