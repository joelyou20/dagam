extends Node
const SaveFile = preload("res://Scripts/Persistence/AtomicSaveFile.gd")
const StartingCollection = preload("res://Scripts/Cards/StartingCollection.gd")
const Validator = preload("res://Scripts/Persistence/GameSnapshotValidator.gd")
const SLOT_COUNT := 3
const LEGACY_SAVE_PATH := "user://savegame.dat"
const STARTING_ZONE := "res://Scenes/Environments/FerryDock.tscn"
var last_error := ""
var _loading := false
var _using_legacy_collection := true

func _ready() -> void:
	for slot in range(1, SLOT_COUNT + 1):
		if FileAccess.file_exists(_slot_path(slot)):
			_using_legacy_collection = false

			return

func uses_legacy_collection_save() -> bool:
	# The old partial autosave has no slot identity and cannot resume a full session.
	return _using_legacy_collection and not _loading

func _slot_path(slot: int) -> String:
	return "user://save-slot-%d.dat" % slot

func _slot_load_path(slot: int) -> String:
	var path := _slot_path(slot)

	if slot == 1 and not FileAccess.file_exists(path) and FileAccess.file_exists(LEGACY_SAVE_PATH):
		return LEGACY_SAVE_PATH

	return path

func slot_details(slot: int) -> Dictionary:
	if slot < 1 or slot > SLOT_COUNT:
		return {}

	var path := _slot_load_path(slot)

	if not FileAccess.file_exists(path):
		return {"occupied": false}

	var candidate := SaveFile.read(path)
	var data := SaveNamingMigration.full_game(candidate.get("data", {}))
	var collection: Variant = data.get("collection")
	var progress: Variant = collection.get("progress") if collection is Dictionary else null
	var day: Variant = progress.get("day") if progress is Dictionary else null

	if not Validator.valid_destination(data) or not Validator.integer(day) or day < 1:
		return {"occupied": true, "readable": false}

	return {
		"occupied": true,
		"readable": true,
		"day": int(day),
		"location": data.player_scene.get_file().get_basename().capitalize(),
	}

func save_game_to_slot(slot: int) -> bool:
	if slot < 1 or slot > SLOT_COUNT:
		last_error = "Invalid save slot."

		return false

	var saved := save_game_to_file(_slot_path(slot))

	if saved:
		_using_legacy_collection = false

	return saved

func load_game_from_slot(slot: int) -> bool:
	if slot < 1 or slot > SLOT_COUNT:
		last_error = "Invalid save slot."

		return false

	var loaded := await load_game_from_file(_slot_load_path(slot))

	if loaded:
		_using_legacy_collection = false

	return loaded

func snapshot() -> Dictionary:
	var player_node = PlayerManager.get_player_node()

	if not is_instance_valid(player_node):
		return {}

	var data := {
		"collection": CardManager.collection_snapshot(),
		"battle": BattleSessionManager.save_battle(),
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

func save_game_to_file(path: String) -> bool:
	if _loading:
		last_error = "Wait for the saved game to finish loading before saving."

		return false

	var data := snapshot()

	if data.is_empty() or not Validator.validate(data, validation_context()):
		last_error = "The current game could not be saved."

		return false

	var success := SaveFile.write(path, data)

	if success:
		print("Game saved to " + path)

	last_error = "" if success else "Unable to write this save."

	return success

func load_game_from_file(path: String) -> bool:
	if _loading:
		last_error = "A game is already loading."

		return false

	var candidate := SaveFile.read(path)

	var data := SaveNamingMigration.full_game(candidate.get("data", {}))

	if not candidate.ok or not Validator.validate(data, validation_context()):
		last_error = candidate.get("message", "The saved game or scene is invalid.")

		return false

	var loaded := await _replace_session(data)

	if loaded:
		print("Game loaded from " + path)

	return loaded

func start_new_game() -> bool:
	if _loading:
		last_error = "A game is already loading."

		return false

	var started := await _replace_session(
		{
			"collection":
			StartingCollection.snapshot(
				PlayerManager.player.max_stamina, CardManager.card_for_item
			),
			"battle": {},
			"dialogs": {},
			"flags": FlagManager.starting_flags(),
			"quests": {},
			"player": PlayerManager.starting_player_snapshot(),
			"player_scene": STARTING_ZONE,
		}
	)

	if started:
		_using_legacy_collection = false

	return started

func _replace_session(data: Dictionary) -> bool:
	_loading = true

	while SceneManager.is_loading:
		await SceneManager.transition_finished

	if not SceneManager.can_load_scene(data.player_scene):
		_loading = false
		last_error = "The saved scene is unavailable."

		return false

	var previous := snapshot()
	# Old actors may continue updating until the fade finishes.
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

	# New games use the zone's authored spawn marker.

	if data.has("player_position"):
		SceneManager.position_player(data.player_position)

	# Only committed loads dismiss current interaction surfaces.

	var match_loaded: bool = BattleSessionManager.load_battle(data.battle, false)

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

	var success := _finish_load(match_loaded)

	_loading = false

	return success

func _recover_previous_game(previous: Dictionary) -> bool:
	if previous.is_empty():
		return false

	var scene_restored := await SceneManager.load_scene(
		previous.player_scene, false, false, "", 1.0, _restore_domains.bind(previous)
	)
	var match_restored := BattleSessionManager.load_battle(previous.battle, false)

	if scene_restored:
		SceneManager.position_player(previous.player_position)
		CardManager.state_restored.emit()

	return scene_restored and match_restored

func _finish_load(match_loaded: bool) -> bool:
	if not match_loaded:
		last_error = "Unable to restore the saved battle."

		return false

	CardManager.state_restored.emit()
	QuestManager.validate_active_quest_objectives()
	BattleManager.resume_encounter()
	last_error = ""

	return true

func _restore_domains(data: Dictionary) -> bool:
	if data.is_empty() or not CardManager.restore_snapshot(data.collection, false):
		return false

	if not QuestManager.load_quests(data.quests):
		return false

	DialogManager.load_dialogs(data.dialogs)
	FlagManager.load_flags(data.flags)
	PlayerManager.load_player(data.player)

	return true

func validation_context() -> Dictionary:
	return {
		"collection": CardManager.valid_collection,
		"quests": QuestManager.valid_quests,
		"dialog_entries": DialogManager.entries_for_npc,
		"flags": FlagManager.valid_flags,
	}
