extends SceneTree
const Fixture = preload("res://Tests/Battle/Native/support/BattleFixture.gd")
var game
var checks := 0

var ui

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
	for phase in [prepare_warning, resolve_defeat]:
		if not await phase.call():
			return

func prepare_warning() -> bool:
	game = load("res://Scenes/Battle/Battle.tscn").instantiate()
	root.add_child(game)
	await process_frame
	root.get_node("BattleSessionManager").request(
		{
			"op": "new",
			"seed": 42,
			"deck": preload("res://Resources/Battle/Rules/meadow_loan.tres").cards
		}
	)
	game.set_battle_active(true)
	game.ai_timer.stop()
	var table := Fixture.empty("post")

	Fixture.unit(table, "squirrel", 1)
	table.match_state.data.players[0].exposure = 2
	table.match_state.data.players[0].losses = 1
	table.match_state.data.players[1].exposure = 1

	assert(Fixture.install(game.engine, table), game.engine.last_error)

	game.paused = false
	game._refresh()
	game.ai_timer.stop()
	await process_frame
	ui = game.exposure_ui

	if not check(
		ui.markers[0].count == 2 and ui.markers[1].count == 1,
		"Both sides need separate Exposure markers"
	):
		return false

	if not check(
		ui.warning.visible and "avoid defeat" in ui.warning.text,
		"Two Exposure must show a clear warning"
	):
		return false

	if not check(
		"1 / 6" in game.player_summary.text,
		"Exposure must not replace or increment the death counter"
	):
		return false

	if not check(
		ui.markers[0].tooltip_text.contains("both fields empty"),
		"Tooltip must explain empty-field pause"
	):
		return false

	await create_timer(2.2).timeout

	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://exposure-warning.png")

	game._command({"op": "next"})
	game.ai_timer.stop()

	if not check(
		game.engine.state.winner == 1 and game.engine.state.reason == "exposure",
		"Third Exposure must finish the actual UI match"
	):
		return false

	return true

func resolve_defeat() -> bool:
	if not check(
		ui.markers[0].count == 3 and not ui.warning.visible,
		"Defeat must fill all markers and dismiss the warning"
	):
		return false

	if not check(
		game.engine.state.players[0].losses == 1,
		"Exposure loss must preserve actual creature death count"
	):
		return false

	var table := Fixture.empty("post")

	Fixture.unit(table, "squirrel", 0)
	Fixture.unit(table, "squirrel", 1)
	table.match_state.data.players[0].exposure = 2

	if not check(Fixture.install(game.engine, table), "Occupied field fixture loads"):
		return false

	game._command({"op": "next"})
	game.ai_timer.stop()

	if not check(
		ui.markers[0].count == 2 and game.engine.state.winner == null,
		"Ending with a creature must preserve markers and survive"
	):
		return false

	game.paused = true
	game.queue_free()
	await create_timer(0.3).timeout
	print("Exposure UI marker, warning, defeat and recovery checks passed: ", checks)
	quit()

	return true
