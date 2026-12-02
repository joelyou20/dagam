extends "res://Tests/World/CardWorldFixture.gd"
const SaveFile = preload("res://Scripts/Persistence/AtomicSaveFile.gd")
const Validator = preload("res://Scripts/Persistence/GameSnapshotValidator.gd")

func run() -> void:
	AlchemyManager.save_path = "user://save-safety-cards.json"
	check(AlchemyManager.load_collection({}, false), "Fresh collection initializes")
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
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
	malformed.player.current_hp = malformed.player.max_hp + 1
	check(
		not Validator.validate(malformed, GameStateManager.validation_context()),
		"Invalid cross-field HP state is rejected"
	)
	malformed = snapshot.duplicate(true)
	malformed.companions = [{"id": "fake"}]
	check(
		not Validator.validate(malformed, GameStateManager.validation_context()),
		"Invalid companion resource references are rejected"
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
		AlchemyManager.progress.state.flags["stale-actor-write"] = true

	SceneManager.current_scene.add_child(probe)
	PlayerManager.player.current_hp = 1
	check(
		await GameStateManager.load_game_from_file(path), "Validated snapshot restores successfully"
	)
	check(
		PlayerManager.player.current_hp == snapshot.player.current_hp,
		"Player state restores with the other domains"
	)
	check(write.ran, "The old actor actually updates during fade-out")
	check(
		not AlchemyManager.progress.state.flags.get("stale-actor-write", false),
		"Old actor updates cannot alter the newly restored snapshot"
	)
	check(GameStateManager.snapshot() == snapshot, "The entire snapshot round-trips coherently")
	MenuManager.hide_menu(true)
	world.queue_free()
	await pause()
	print("Full-save safety checks passed: ", checks)
	get_tree().quit()
