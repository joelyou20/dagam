extends Node
signal match_restored
signal match_error(message: String)
const Session = preload("res://Scripts/Hex/HexSession.gd")
var battle_ui: HexBattleUI
var session: RefCounted = Session.new()
var initialized := false

func initialize() -> bool:
	if initialized:
		return true

	initialized = session.initialize()

	if not initialized:
		match_error.emit(session.last_error)

	return initialized

func ensure_match() -> bool:
	if not initialize():
		return false

	if session.state.is_empty():
		session.request(
			{
				"op": "new",
				"deck":
				AlchemyManager.deck.playable(AlchemyManager.has_card, AlchemyManager.quantity),
				"seed": int(Time.get_unix_time_from_system())
			}
		)

	return not session.state.is_empty()

func start_encounter(encounter: BattleEncounterResource, source := "", seed := 0) -> bool:
	if encounter == null or is_battle_open() or not initialize():
		return false

	var metadata := {
		"deck_id": encounter.deck_id,
		"name": encounter.title,
		"source": source,
		"scene_path": SceneManager.current_scene.scene_file_path,
		"resource_path": encounter.resource_path
	}
	var result: Dictionary = session.request(
		{
			"op": "new",
			"deck": AlchemyManager.deck.playable(AlchemyManager.has_card, AlchemyManager.quantity),
			"enemy": encounter.deck_id,
			"encounter": metadata,
			"seed": seed if seed else int(Time.get_unix_time_from_system())
		}
	)

	return not result.is_empty() and result.get("ok", false)

func is_encounter() -> bool:
	return initialized and session.state.get("encounter") != null

func encounter_metadata() -> Dictionary:
	return session.state.get("encounter", {}) if is_encounter() else {}

func request(command: Dictionary) -> Dictionary:
	return session.request(command) if initialize() else {}

func save_hex() -> Dictionary:
	return session.request({"op": "save"}) if initialized and not session.state.is_empty() else {}

func load_hex(data: Dictionary, _persist := false) -> bool:
	if data.is_empty():
		session.clear()

		return true

	if not initialize() or not data.get("game") is Dictionary:
		return false

	if session.request({"op": "load", "game": data.game}).is_empty():
		return false

	match_restored.emit()

	return true

func is_battle_open() -> bool:
	return is_instance_valid(battle_ui) and battle_ui.visible

func open_battle() -> void:
	ShopManager.close_shop()

	if not ensure_match():
		return

	MenuManager.hide_menu(true)

	if not is_instance_valid(battle_ui):
		battle_ui = load("res://Scenes/Hex/HexBattleUI.tscn").instantiate()
		get_tree().root.add_child(battle_ui)

	battle_ui.show_ui()

func close_battle(_force := false) -> void:
	if is_battle_open():
		battle_ui.hide_ui()
