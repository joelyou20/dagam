extends "res://Tests/World/CardWorldFixture.gd"

func run() -> void:
	CardManager.save_path = "user://encounter-cards.json"
	check(CardManager.load_collection({}, false), "Collection initializes")
	world = load("res://Tests/World/Fixtures/MeadowTestWorld.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(.4)
	player = PlayerManager.get_player_node()
	var encounter: BattleEncounterResource = load("res://Resources/Encounters/meadow_rival.tres")
	var source := "test/rival"
	var before := CardManager.save_collection()

	check(BattleManager.start_encounter(encounter, source, 42), "Authored encounter starts")
	check(
		BattleSessionManager.session.state.playerDeck == encounter.loan_deck.cards,
		"The rival supplies its loan deck for the battle"
	)
	check(
		(
			CardManager.deck.cards.is_empty()
			and CardManager.card_collection.counts_snapshot().is_empty()
		),
		"The loan does not add cards or a deck to the player's collection"
	)
	await pause()
	check(not player.visible and InteractionHandler.is_blocked(), "Encounter freezes exploration")
	check(not BattleManager.start_encounter(encounter, source, 42), "Duplicate start is rejected")
	BattleManager.attempt_to_flee()
	check(player.visible and not InteractionHandler.is_blocked(), "Flee restores exploration")
	check(CardManager.save_collection() == before, "Flee grants nothing")
	check(BattleManager.start_encounter(encounter, source, 43), "Encounter retries after fleeing")
	BattleSessionManager.session._table.match_state.data.winner = 1
	BattleSessionManager.session.state.winner = 1
	BattleManager.end_battle()
	check(
		not FlagManager.is_flag_set(encounter.completion_flag), "Defeat does not complete encounter"
	)
	check(CardManager.save_collection() == before, "Defeat grants nothing")
	check(BattleManager.start_encounter(encounter, source, 44), "Encounter retries after defeat")
	check(GameStateManager.save_game_to_file("user://encounter.dat"), "Active encounter saves")
	BattleManager.abort_encounter()
	check(
		await GameStateManager.load_game_from_file("user://encounter.dat"), "Active encounter loads"
	)
	await pause()
	player = PlayerManager.get_player_node()
	check(BattleManager.encounter_active and not player.visible, "Loading resumes encounter")
	var progress := PlayerManager.save_player()

	BattleSessionManager.session._table.match_state.data.winner = 0
	BattleSessionManager.session.state.winner = 0
	var path: String = CardManager.save_path

	CardManager.save_path = "user://missing/encounter.json"
	BattleManager.end_battle()
	check(BattleManager.encounter_active, "Failed reward keeps encounter retryable")
	check(PlayerManager.save_player() == progress, "Failed reward rolls back XP")
	check(
		not FlagManager.is_flag_set(encounter.completion_flag),
		"Failed reward rolls back completion"
	)
	CardManager.save_path = path
	BattleManager.end_battle()
	check(not BattleManager.encounter_active and player.visible, "Victory restores exploration")
	check(FlagManager.is_flag_set(encounter.completion_flag), "Victory completes encounter")
	var completed := PlayerManager.save_player()

	BattleManager.end_battle()
	check(PlayerManager.save_player() == completed, "Reward cannot pay twice")
	var once := encounter.duplicate(true)

	once.repeatable = false
	check(
		not BattleManager.start_encounter(once, source, 42),
		"Completed one-shot encounter stays complete"
	)
	await _check_encounter_in_save_slot(encounter, source)
	BattleSessionManager.battle_ui.queue_free()
	world.queue_free()
	await pause()
	print("Encounter lifecycle checks passed: ", checks)
	get_tree().quit()

func _check_encounter_in_save_slot(encounter: BattleEncounterResource, source: String) -> void:
	check(BattleManager.start_encounter(encounter, source, 45), "Start an encounter for Slot 2")
	var saved_match: Dictionary = BattleSessionManager.save_battle()

	check(GameStateManager.save_game_to_slot(2), "An active encounter saves to Slot 2")
	BattleManager.abort_encounter()
	check(await GameStateManager.load_game_from_slot(2), "Slot 2 loads the saved encounter")
	check(
		BattleManager.encounter_active and BattleSessionManager.save_battle() == saved_match,
		"Slot 2 resumes the saved match and encounter"
	)
	BattleManager.abort_encounter()
