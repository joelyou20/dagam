extends Node
signal match_restored
signal match_error(message: String)
const Session = preload("res://Scripts/Battle/BattleSession.gd")
var battle_ui: BattleUI
var session: RefCounted = Session.new()
var initialized := false

func initialize() -> bool:
	if initialized:
		return true

	initialized = session.initialize()

	if not initialized:
		match_error.emit(session.last_error)

	return initialized

func selected_deck() -> Array:
	return CardManager.deck.playable(CardManager.has_card, CardManager.quantity)

func ensure_match() -> bool:
	if not initialize():
		return false

	if session.state.is_empty():
		var deck := selected_deck()

		if deck.size() < CardManager.deck.SIZE:
			return false

		session.request({"op": "new", "deck": deck, "seed": int(Time.get_unix_time_from_system())})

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
	var deck := selected_deck()

	if deck.size() < CardManager.deck.SIZE:
		if encounter.loan_deck == null:
			return false

		deck = encounter.loan_deck.cards.duplicate()

	var result: Dictionary = session.request(
		{
			"op": "new",
			"deck": deck,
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

func save_battle() -> Dictionary:
	return session.request({"op": "save"}) if initialized and not session.state.is_empty() else {}

func load_battle(data: Dictionary, _persist := false) -> bool:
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
		battle_ui = load("res://Scenes/Battle/BattleUI.tscn").instantiate()
		get_tree().root.add_child(battle_ui)

	battle_ui.show_ui()

func close_battle(_force := false) -> void:
	if is_battle_open():
		battle_ui.hide_ui()
