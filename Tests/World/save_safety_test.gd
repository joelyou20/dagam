extends "res://Tests/World/CardWorldFixture.gd"
const SaveFile = preload("res://Scripts/Persistence/AtomicSaveFile.gd")
const Validator = preload("res://Scripts/Persistence/GameSnapshotValidator.gd")

func run() -> void:
	AlchemyManager.save_path = "user://save-safety-cards.json"
	check(AlchemyManager.load_collection({}, false), "Fresh collection initializes")
	world = load("res://Scenes/Root.tscn").instantiate()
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
	check(not snapshot.alchemy.has("story"), "Full saves store story domains once")
	var legacy := snapshot.duplicate(true)

	legacy.alchemy = AlchemyManager.save_collection()
	check(
		Validator.validate(legacy, GameStateManager.validation_context()),
		"Legacy saves with matching embedded story still validate"
	)
	var records: Dictionary = legacy.alchemy.objects
	var authored_ids := records.keys().filter(func(id): return records[id].has("size_in_cells"))
	var authored_id: String = authored_ids[0]
	var authored_size: Array = records[authored_id].size_in_cells

	records[authored_id]["footprint"] = authored_size
	records[authored_id].erase("size_in_cells")
	check(
		AlchemyManager.restore_snapshot(legacy.alchemy),
		"Collection restore accepts historical grid dimensions"
	)
	check(
		(
			AlchemyManager.world_objects.records[authored_id].size_in_cells == authored_size
			and not AlchemyManager.world_objects.records[authored_id].has("footprint")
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

	malformed.alchemy.progress.stamina = -1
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
	var partial_bytes := FileAccess.get_file_as_bytes(AlchemyManager.save_path)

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
		FileAccess.get_file_as_bytes(AlchemyManager.save_path) == partial_bytes,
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
