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
		"alchemy": AlchemyManager.save_collection(),
		"hex": HexManager.save_hex(),
		"shop": ShopManager.save_shop(),
		"hex_decks": HexManager.save_decks(),
		"dialogs": DialogManager.save_dialogs(),
		"flags": FlagManager.save_flags(),
		"quests": QuestManager.save_quests(),
		"player": PlayerManager.save_player(),
		"companions": CompanionManager.save_companions(),
		"party": PartyManager.save_party(),
		"player_scene":
		(  # Older saves/readers still recognize this key.
			SceneManager.current_scene.scene_file_path
			if is_instance_valid(SceneManager.current_scene)
			else get_tree().current_scene.scene_file_path
		),
		"player_position": player_node.global_transform.origin  # Use .global_position for 2D
	}

	if AlchemyManager.legacy_catalog_enabled:
		data["inventory"] = InventoryManager.save_inventory()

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

	# All subsystem candidates are validated before altering the running session.

	if not _restore_domains(data):
		_restore_domains(previous)
		_loading = false
		last_error = "Unable to restore the saved state."

		return false

	var loaded: bool = await SceneManager.load_scene(data.player_scene, true, false)

	if not loaded:
		_restore_domains(previous)
		_loading = false
		last_error = "Unable to restore the saved scene."

		return false

	var player_node = PlayerManager.get_player_node()

	if is_instance_valid(player_node):
		player_node.global_position = data.player_position

	# Only committed loads dismiss current interaction surfaces.

	BattleManager.abort_training()
	HotbarUI.selected = -1
	ShopManager.close_shop()
	HexManager.close_battle(true)
	MenuManager.hide_menu(true)
	var match_loaded: bool = HexManager.load_hex(data.hex, false)

	if not match_loaded:
		_restore_domains(previous)
		await SceneManager.load_scene(previous.player_scene, false, false)
		PlayerManager.get_player_node().global_position = previous.player_position
		HexManager.load_hex(previous.hex, false)

	if is_instance_valid(SceneManager.fade_layer):
		SceneManager.fade_layer.instant_fade_in()

	_loading = false

	return _finish_load(match_loaded, path)

func _finish_load(match_loaded: bool, path: String) -> bool:
	if not match_loaded:
		last_error = "Unable to restore the saved battle."

		return false

	AlchemyManager.state_restored.emit()
	AlchemyManager.reconcile_farm_quest()
	last_error = ""
	print("Game loaded from " + path)

	return true

func _restore_domains(data: Dictionary) -> bool:
	if data.is_empty() or not AlchemyManager.restore_snapshot(data.alchemy, false):
		return false

	if not QuestManager.load_quests(data.quests) or not ShopManager.load_shop(data.shop, false):
		return false

	DialogManager.load_dialogs(data.dialogs)
	FlagManager.load_flags(data.flags)
	PlayerManager.load_player(data.player)
	CompanionManager.load_companions(data.companions)

	if AlchemyManager.legacy_catalog_enabled:
		InventoryManager.load_inventory(data.inventory, false)

	return HexManager.load_decks(data.hex_decks, false)

func validation_context() -> Dictionary:
	return {
		"alchemy": AlchemyManager,
		"quests": QuestManager,
		"dialogs": DialogManager,
		"flags": FlagManager,
		"shop": ShopManager
	}
