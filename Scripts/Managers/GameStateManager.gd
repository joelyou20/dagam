extends Node
const SaveFile = preload("res://Scripts/Persistence/AtomicSaveFile.gd")
const Validator = preload("res://Scripts/Persistence/GameSnapshotValidator.gd")
var last_error := ""
var _loading := false

func snapshot() -> Dictionary:
	var player_node = PlayerManager.get_player_node()

	if not is_instance_valid(player_node):
		return {}

	var data := {
		"alchemy": AlchemyManager.collection_snapshot(),
		"hex": HexManager.save_hex(),
		"dialogs": DialogManager.save_dialogs(),
		"flags": FlagManager.save_flags(),
		"quests": QuestManager.save_quests(),
		"player": PlayerManager.save_player(),
		"player_scene":
		(  # Older saves/readers still recognize this key.
			SceneManager.current_scene.scene_file_path
			if is_instance_valid(SceneManager.current_scene)
			else get_tree().current_scene.scene_file_path
		),
		"player_position": player_node.global_position
	}

	return data

func save_game_to_file(path: String = "user://savegame.dat") -> bool:
	var data := snapshot()

	if data.is_empty() or not Validator.validate(data, validation_context()):
		return false

	var success := SaveFile.write(path, data)

	if success:
		print("Game saved to " + path)

	return success

func load_game_from_file(path: String = "user://savegame.dat") -> bool:
	if _loading:
		return false

	var candidate := SaveFile.read(path)

	if not candidate.ok or not Validator.validate(candidate.data, validation_context()):
		last_error = candidate.get("message", "The saved game or scene is invalid.")

		return false

	_loading = true

	while SceneManager.is_loading:
		await SceneManager.transition_finished

	if not SceneManager.can_load_scene(candidate.data.player_scene):
		_loading = false
		last_error = "The saved scene is unavailable."

		return false

	var previous := snapshot()
	var data: Dictionary = candidate.data

	# Apply the validated snapshot only after old actors leave the tree. They may
	# still animate or update world objects during fade-out, but cannot touch new state.
	var loaded: bool = await SceneManager.load_scene(
		data.player_scene, true, false, "", 1.0, _restore_domains.bind(data)
	)

	if not loaded:
		var recovered := _restore_domains(previous)

		_loading = false
		last_error = (
			"Unable to restore the saved scene."
			if recovered
			else "Scene load and state recovery both failed."
		)

		return false

	SceneManager.position_player(data.player_position)

	# Only committed loads dismiss current interaction surfaces.

	var match_loaded: bool = HexManager.load_hex(data.hex, false)

	if match_loaded:
		BattleManager.abort_encounter(false)
		HotbarUI.selected = -1
		ShopManager.close_shop()
		MenuManager.hide_menu(true)
	else:
		var recovered := await _recover_previous_game(previous)

		if not recovered:
			_loading = false
			last_error = "Battle load failed and recovery could not restore the previous game."

			if is_instance_valid(SceneManager.fade_layer):
				SceneManager.fade_layer.instant_fade_in()

			return false

	if is_instance_valid(SceneManager.fade_layer):
		SceneManager.fade_layer.instant_fade_in()

	_loading = false

	return _finish_load(match_loaded, path)

func _recover_previous_game(previous: Dictionary) -> bool:
	if previous.is_empty():
		return false

	var scene_restored := await SceneManager.load_scene(
		previous.player_scene, false, false, "", 1.0, _restore_domains.bind(previous)
	)
	var match_restored := HexManager.load_hex(previous.hex, false)

	if scene_restored:
		SceneManager.position_player(previous.player_position)
		AlchemyManager.state_restored.emit()

	return scene_restored and match_restored

func _finish_load(match_loaded: bool, path: String) -> bool:
	if not match_loaded:
		last_error = "Unable to restore the saved battle."

		return false

	AlchemyManager.state_restored.emit()
	QuestManager.validate_active_quest_objectives()
	BattleManager.resume_encounter()
	last_error = ""
	print("Game loaded from " + path)

	return true

func _restore_domains(data: Dictionary) -> bool:
	if data.is_empty() or not AlchemyManager.restore_snapshot(data.alchemy, false):
		return false

	if not QuestManager.load_quests(data.quests):
		return false

	DialogManager.load_dialogs(data.dialogs)
	FlagManager.load_flags(data.flags)
	PlayerManager.load_player(data.player)

	return true

func validation_context() -> Dictionary:
	return {
		"collection": AlchemyManager.valid_collection,
		"quests": QuestManager.valid_quests,
		"dialog_entries": DialogManager.entries_for_npc,
		"flags": FlagManager.valid_flags,
	}
