extends "res://Tests/World/CardWorldFixture.gd"
const SaveFile = preload("res://Scripts/Utils/AtomicSaveFile.gd")
const Validator = preload("res://Scripts/Managers/GameSnapshotValidator.gd")

func run() -> void:
	CardManager.save_path = "user://save-safety-cards.json"
	check(CardManager.load_collection({}, false), "Fresh collection initializes")
	world = load("res://Tests/World/Fixtures/MeadowTestWorld.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(.4)
	player = PlayerManager.get_player_node()
	var path := "user://save-safety.dat"
	var snapshot: Dictionary = GameStateManager.snapshot()

	check(
		Validator.validate(snapshot, GameStateManager.validation_context()),
		"The current full snapshot validates"
	)
	check(GameStateManager.save_game_to_file(path), "Valid snapshot saves atomically")
	check(not snapshot.collection.has("story"), "Full saves store story domains once")
	var legacy := snapshot.duplicate(true)

	legacy.collection = CardManager.save_collection()
	var renamed_domains := snapshot.duplicate(true)

	renamed_domains[SaveNamingMigration.OLD_COLLECTION] = renamed_domains.collection
	renamed_domains[SaveNamingMigration.OLD_BATTLE] = renamed_domains.battle
	renamed_domains.erase("collection")
	renamed_domains.erase("battle")
	check(
		SaveNamingMigration.full_game(renamed_domains) == snapshot,
		"Earlier save-domain names migrate without losing data"
	)
	check(
		Validator.validate(legacy, GameStateManager.validation_context()),
		"Legacy saves with matching embedded story still validate"
	)
	var records: Dictionary = legacy.collection.objects
	var authored_ids := records.keys().filter(func(id): return records[id].has("size_in_cells"))
	var authored_id: String = authored_ids[0]
	var authored_size: Array = records[authored_id].size_in_cells

	records[authored_id]["footprint"] = authored_size
	records[authored_id].erase("size_in_cells")
	check(
		CardManager.restore_snapshot(legacy.collection),
		"Collection restore accepts historical grid dimensions"
	)
	check(
		(
			CardManager.world_objects.records[authored_id].size_in_cells == authored_size
			and not CardManager.world_objects.records[authored_id].has("footprint")
		),
		"Old grid dimensions are converted on load"
	)
	var original_bytes := FileAccess.get_file_as_bytes(path)
	var original_scene: Node = SceneManager.current_scene

	MenuManager.set_menu(true, MenuTabs.Tab.OPTIONS)
	await pause()
	var menu = MenuManager.menu_ui

	check(
		not await GameStateManager.load_game_from_file("user://missing-save.dat"),
		"Missing save is rejected"
	)
	check(menu.visible, "Rejected load leaves the current menu open")
	check(SceneManager.current_scene == original_scene, "Rejected load keeps the current scene")
	check(GameStateManager.snapshot() == snapshot, "Missing save preserves every domain")
	var file := FileAccess.open("user://malformed-save.dat", FileAccess.WRITE)

	file.store_var("not a snapshot")
	file.close()
	check(
		not await GameStateManager.load_game_from_file("user://malformed-save.dat"),
		"Wrong payload shape is rejected"
	)
	file = FileAccess.open("user://truncated-save.dat", FileAccess.WRITE)
	file.store_32(100)
	file.store_32(0)
	file.close()
	check(
		not await GameStateManager.load_game_from_file("user://truncated-save.dat"),
		"Truncated payload is rejected"
	)
	var malformed := snapshot.duplicate(true)

	malformed.collection.progress.stamina = -1
	check(
		SaveFile.write("user://invalid-domain.dat", malformed),
		"Write a complete envelope with invalid domain"
	)
	check(
		not await GameStateManager.load_game_from_file("user://invalid-domain.dat"),
		"An invalid subsystem blocks the whole load"
	)
	check(
		menu.visible and SceneManager.current_scene == original_scene,
		"Invalid subsystem leaves UI and actors intact"
	)
	check(GameStateManager.snapshot() == snapshot, "Invalid subsystem does not partially restore")
	malformed = snapshot.duplicate(true)
	malformed.player.experience = -1
	check(
		not Validator.validate(malformed, GameStateManager.validation_context()),
		"Invalid player progress is rejected"
	)
	malformed = snapshot.duplicate(true)
	malformed.flags = {"bad": "not a boolean"}
	check(
		not Validator.validate(malformed, GameStateManager.validation_context()),
		"Invalid flag values are rejected"
	)
	check(DirAccess.make_dir_absolute(path + ".tmp") == OK, "Block the temporary destination")
	check(not GameStateManager.save_game_to_file(path), "A failed temporary write rejects saving")
	check(
		FileAccess.get_file_as_bytes(path) == original_bytes,
		"Failed saving preserves the previous file byte-for-byte"
	)
	check(DirAccess.remove_absolute(path + ".tmp") == OK, "Clear the blocked temporary destination")

	if SceneManager.is_loading:
		await SceneManager.transition_finished

	var write := {"ran": false}
	var probe = load("res://Tests/World/Fixtures/SaveMutationProbe.gd").new()

	probe.mutate = func():
		write.ran = true
		FlagManager.set_flag("stale-actor-write")

	SceneManager.current_scene.add_child(probe)
	PlayerManager.player.experience = 1
	check(
		await GameStateManager.load_game_from_file(path), "Validated snapshot restores successfully"
	)
	check(
		PlayerManager.player.experience == snapshot.player.experience,
		"Player state restores with the other domains"
	)
	check(write.ran, "The old actor actually updates during fade-out")
	check(
		not FlagManager.is_flag_set("stale-actor-write"),
		"Old actor updates cannot alter the newly restored snapshot"
	)
	check(GameStateManager.snapshot() == snapshot, "The entire snapshot round-trips coherently")
	await _check_save_slots(snapshot)
	await _check_new_game()
	MenuManager.hide_menu(true)
	world.queue_free()
	await pause()
	print("Full-save safety checks passed: ", checks)
	get_tree().quit()

func _check_save_slots(snapshot: Dictionary) -> void:
	var legacy_path := "user://savegame.dat"
	var second_path := "user://save-slot-2.dat"

	check(SaveFile.write(legacy_path, snapshot), "Write an existing single-file save")
	var legacy_bytes := FileAccess.get_file_as_bytes(legacy_path)
	var partial_bytes := FileAccess.get_file_as_bytes(CardManager.save_path)

	check(GameStateManager.slot_details(1).readable, "Slot 1 shows the old full save")
	check(not GameStateManager.slot_details(2).occupied, "Unused slots appear empty")
	check(not GameStateManager.save_game_to_slot(0), "Slot zero cannot be saved")
	check(not await GameStateManager.load_game_from_slot(4), "Out-of-range slots cannot load")

	PlayerManager.player.experience = 3
	FlagManager.set_flag("save-slot-test")
	MenuManager.set_menu(true, MenuTabs.Tab.OPTIONS)
	var settings = MenuManager.menu_ui.content_uis.Options

	check(settings.content.get_node("Slot2/Load").disabled, "An empty slot cannot be loaded")
	settings.content.get_node("Slot2/Save").pressed.emit()
	check(not settings.content.get_node("Slot2/Load").disabled, "A newly saved slot can be loaded")
	check(
		GameStateManager.slot_details(2).day == PlayerManager.player.day,
		"Slot displays its saved day"
	)
	var saved := GameStateManager.snapshot()
	var second_bytes := FileAccess.get_file_as_bytes(second_path)

	PlayerManager.player.experience = 7
	settings.content.get_node("Slot2/Save").pressed.emit()
	check(settings._overwrite_dialog.visible, "Saving over an occupied slot asks for confirmation")
	check(
		FileAccess.get_file_as_bytes(second_path) == second_bytes,
		"Opening the overwrite prompt does not change the save"
	)
	settings._overwrite_dialog.hide()
	check(PlayerManager.rest().ok, "Progress can change after saving a numbered slot")
	check(
		FileAccess.get_file_as_bytes(CardManager.save_path) == partial_bytes,
		"Numbered slot sessions leave the old partial autosave alone"
	)
	check(
		FileAccess.get_file_as_bytes(second_path) == second_bytes,
		"Play after saving leaves the checkpoint intact"
	)

	check(await GameStateManager.load_game_from_slot(1), "Slot 1 loads the old full save")
	check(GameStateManager.snapshot() == snapshot, "The old save restores independently of Slot 2")
	MenuManager.set_menu(true, MenuTabs.Tab.OPTIONS)
	settings.content.get_node("Slot2/Load").pressed.emit()
	await settings.ui_closed
	await pause()
	check(GameStateManager.snapshot() == saved, "Slot 2 restores the entire game snapshot")
	check(GameStateManager.save_game_to_slot(1), "Saving in Slot 1 creates a numbered checkpoint")
	check(
		FileAccess.get_file_as_bytes(legacy_path) == legacy_bytes,
		"Numbered saves preserve the original single-file save"
	)
	check(
		FileAccess.get_file_as_bytes(second_path) == second_bytes,
		"Saving to Slot 1 leaves Slot 2 unchanged"
	)
	check(await GameStateManager.load_game_from_slot(1), "The numbered Slot 1 takes precedence")
	check(GameStateManager.snapshot() == saved, "Slot 1 restores the newly saved checkpoint")

	check(SaveFile.write("user://save-slot-3.dat", {}), "Write a malformed slot")
	check(
		not GameStateManager.slot_details(3).readable and GameStateManager.slot_details(3).occupied,
		"Invalid saves are visibly distinct from empty slots"
	)
	check(not await GameStateManager.load_game_from_slot(3), "A broken slot is rejected")
	check(GameStateManager.snapshot() == saved, "A failed slot load keeps the previous session")

func _check_new_game() -> void:
	var saved := GameStateManager.snapshot()
	var slot_path := "user://save-slot-2.dat"
	var bytes := FileAccess.get_file_as_bytes(slot_path)
	var before_reset_scene: Node = SceneManager.current_scene

	var deck := load("res://Resources/Battle/Rules/meadow_loan.tres") as BattleDeckResource

	check(
		BattleSessionManager.request({"op": "new", "deck": deck.cards, "seed": 37}).ok,
		"There is battle state to reset"
	)
	check(PlayerManager.rest().ok, "Advance the day before starting over")
	var blank := BlankCardInventory.basic()

	check(CardManager.blank_cards.grant(blank, 3), "Stock blanks before starting over")
	check(CardManager.inscribe("restart/rock", "rock").ok, "Inscribe before starting over")
	QuestManager.accept_quest_id("CARROTS_FOR_KITCHEN")
	FlagManager.set_flag("cottage/cellar-key")
	HotbarUI.selected = 1
	var dialogs := DialogManager.save_dialogs()
	var npc: String = dialogs.keys()[0]
	var entry: String = dialogs[npc].keys()[0]
	var initial_state: int = dialogs[npc][entry]

	dialogs[npc][entry] = (initial_state + 1) % DialogState.State.size()
	DialogManager.load_dialogs(dialogs)
	MenuManager.set_menu(true, MenuTabs.Tab.OPTIONS)
	var settings = MenuManager.menu_ui.content_uis.Options

	settings.content.get_node("New Game").pressed.emit()
	check(settings._new_game_dialog.visible, "New Game asks before discarding progress")
	settings._new_game_dialog.hide()
	check(
		(
			SceneManager.current_scene == before_reset_scene
			and FlagManager.is_flag_set("cottage/cellar-key")
		),
		"Canceling New Game keeps the current playthrough"
	)
	settings.content.get_node("New Game").pressed.emit()
	settings._new_game_dialog.get_ok_button().pressed.emit()
	await settings.ui_closed
	await pause()
	var dock := SceneManager.current_scene as ZoneController

	check(dock.scene_file_path.ends_with("/FerryDock.tscn"), "New Game returns to Ferry Dock")
	check(
		PlayerManager.get_player_node().global_position == dock.spawn.global_position,
		"The player starts at the dock spawn marker"
	)
	check(
		(
			PlayerManager.player.day == 1
			and PlayerManager.player.experience == 0
			and PlayerManager.player.stamina == PlayerManager.player.max_stamina
		),
		"New Game resets player progression and stamina"
	)
	check(
		CardManager.quantity("IT-001") == 0 and HotbarUI.selected == -1,
		"New Game resets the collection and the held card"
	)
	check(
		(
			CardManager.blank_cards.quantity(blank) == 0
			and CardManager.inscribed_item_types.is_empty()
		),
		"New Game clears blank cards and inscription history"
	)
	check(
		(
			QuestManager.active_quests.is_empty()
			and QuestManager.completed_quests.is_empty()
			and not FlagManager.is_flag_set("cottage/cellar-key")
			and DialogManager.save_dialogs()[npc][entry] == initial_state
		),
		"New Game resets quests, flags and dialogue"
	)
	check(
		CardManager.deck.cards.is_empty() and CardManager.quantity("IT-010") == 0,
		"New Game grants no deck or seeds"
	)
	check(not HotbarUI.panel.visible, "New Game hides the hotbar")
	check(BattleSessionManager.save_battle().is_empty(), "New Game clears the current battle state")
	check(not InteractionHandler.is_blocked(), "The player can interact at the dock")
	check(FileAccess.get_file_as_bytes(slot_path) == bytes, "New Game preserves the saved slot")
	check(
		await GameStateManager.load_game_from_slot(2), "The previous playthrough is still loadable"
	)
	check(
		GameStateManager.snapshot() == saved, "Loading the slot restores the previous playthrough"
	)
