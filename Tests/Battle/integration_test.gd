extends "res://Tests/World/CardWorldFixture.gd"

func run() -> void:
	CardManager.save_path = "user://integration-cards.json"
	check(CardManager.load_collection({}, false), "Current collection initializes")
	world = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(.4)
	player = PlayerManager.get_player_node()
	check(SceneManager.current_scene is Node2D, "Overworld is native 2D")
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	await pause()
	check(MenuManager.menu_ui.content_uis.Collection.visible, "Collection opens without battle")
	MenuManager.hide_menu(true)
	check(not BattleSessionManager.ensure_match(), "No practice deck is available at game start")
	var ids: Array = preload("res://Resources/Battle/Rules/meadow_loan.tres").cards

	for id in ids:
		grant(CardManager.cards[id].item_id)
		check(
			CardManager.deck.add(id, CardManager.has_card, CardManager.quantity),
			"Add an owned card"
		)

	BattleSessionManager.open_battle()
	await pause()
	var ui := BattleSessionManager.battle_ui

	check(ui.visible and UIManager.top() == ui, "Dedicated battle owns input")
	check(InteractionHandler.is_blocked(), "World input is blocked during battle")
	check(
		ui.battle.engine == BattleSessionManager.session,
		"Controller uses the authoritative session"
	)
	check(ui.battle.size == get_viewport().get_visible_rect().size, "Battle fills the viewport")
	var original := BattleSessionManager.save_battle()

	check(GameStateManager.save_game_to_file("user://integration.dat"), "Whole game saves")
	BattleSessionManager.request({"op": "coin", "call": "heads"})
	check(await GameStateManager.load_game_from_file("user://integration.dat"), "Whole game loads")
	check(BattleSessionManager.save_battle() == original, "Battle snapshot round-trips")
	check(
		not BattleSessionManager.is_battle_open(),
		"Standalone battle does not replace overworld after load"
	)
	BattleSessionManager.open_battle()
	await pause()
	check(BattleSessionManager.save_battle() == original, "Reopening retains match")
	BattleSessionManager.close_battle(true)
	check(ui.battle.paused and ui.battle.ai_timer.is_stopped(), "Hidden battle stops AI")
	check(not InteractionHandler.is_blocked(), "Exploration input resumes")
	check(BattleSessionManager.load_battle({}), "An empty match clears only the match")
	ui.queue_free()
	MenuManager.menu_ui.queue_free()
	SceneManager.current_scene.queue_free()
	await pause()
	print("Native world/battle integration checks passed: ", checks)
	get_tree().quit()
