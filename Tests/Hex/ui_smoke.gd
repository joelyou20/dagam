extends SceneTree
const Fixture = preload("res://Tests/Hex/Native/support/BattleFixture.gd")
var game

var setup: String

func _initialize():
	call_deferred("_run")

func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)

	return ok

func _run() -> void:
	for phase in [prepare_battle, play_opening, verify_battle_controls]:
		if not await phase.call():
			return

func prepare_battle() -> bool:
	root.get_node("AlchemyManager").legacy_catalog_enabled = true
	game = load("res://Scenes/Hex/HexBattle.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_battle_active(true)

	if not _check(not game.engine.catalog.is_empty(), "Engine unavailable"):
		return false

	game.paused = false
	game._command({"op": "new", "seed": 42})
	game._command({"op": "coin", "call": "heads"})
	var first: int = 0 if game.engine.state.coin.winner == 0 else 1

	game._command({"op": "first", "side": first})

	if not _check(game.hand.get_child_count() == 5, "Opening hand must show five cards"):
		return false

	game._starter()
	await process_frame

	if not _check(is_instance_valid(game.card_picker), "Starter viewer missing"):
		return false

	game._close()
	game._pile(0, "deck")
	await process_frame

	if not _check(is_instance_valid(game.card_picker), "Deck viewer missing"):
		return false

	game._close()
	game._command({"op": "keep"})
	# Complete the opponent's opening turn before setting up the placement check.

	for i in range(50):
		game.ai_timer.stop()

		if game._ai_can_act():
			game._ai_tick()
		elif game.engine.state.response != null and game.engine.state.response.priority == 0:
			game._close()
			game._command({"op": "pass"})
		elif game.engine.state.choice != null and game.engine.state.choice.player == 0:
			game._close()
			game._command({"op": "choice", "index": 0})
		else:
			break

	game.ai_timer.stop()
	game._close()

	if not _check(
		game.engine.state.active == 0 and game.engine.state.phase == "pre",
		"Placement check must reach the player's pre-combat phase"
	):
		return false
	# This UI fixture tests placement, not random opening-hand resource availability.

	var table := Fixture.empty()

	table.match_state.data.players[0].hand.append(Fixture.card(table, "squirrel"))
	setup = "ready" if Fixture.install(game.engine, table) else game.engine.last_error

	return true

func play_opening() -> bool:
	if not _check(setup == "ready", "Placement fixture failed: " + setup):
		return false

	game.engine.request({"op": "view"})
	game._refresh()
	var g: Dictionary = game.engine.state
	var played = false

	for c in g.players[0].hand:
		var options: Array = g.handOptions.get(c.uid, [])

		if game._def(c.id).card_type != "Creature" or options.is_empty():
			continue

		game._clicked(c, {"zone": "hand"})
		await process_frame

		if not _check(
			game.modal == null and not game.targeting.is_empty(),
			"Creature placement must highlight the board without a popup"
		):
			return false

		var slot: int = options[0].slot

		if not _check(
			game.stage.target_keys.has(game.stage.key_for(0, slot)),
			"Legal placement hex must be highlighted"
		):
			return false

		game._clicked({}, {"zone": "board", "side": 0, "slot": slot})

		if not _check(
			(
				game.engine.state.players[0].board[slot] != null
				and game.engine.state.players[0].board[slot].uid == c.uid
			),
			"Selected creature was not placed on the clicked hex"
		):
			return false

		played = true
		break

	if not _check(played, "Placement fixture must provide a playable creature"):
		return false

	game._close()
	game._pause()

	return true

func verify_battle_controls() -> bool:
	if not _check(game.paused, "Save/pause failed"):
		return false

	if not _check(game.engine.save_match(), "Save failed"):
		return false

	game.paused = false
	game.notice.text = "Click a hand card to play it, or drag it to a slot."
	game._refresh()
	await process_frame
	await process_frame
	await create_timer(1.7).timeout

	if DisplayServer.get_name() != "headless":
		var screenshot := root.get_texture().get_image()

		screenshot.save_png("/tmp/hex-godot-screen.png")

	print("Godot battle scene, hand, starter viewer, deck viewer and save/pause passed")
	game.queue_free()
	await create_timer(0.4).timeout
	quit()

	return true
