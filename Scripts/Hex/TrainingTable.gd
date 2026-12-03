extends RefCounted
var manager: Node

func _init(owner: Node) -> void:
	manager = owner

func start(seed := 0) -> bool:
	if manager.is_battle_open() or BattleManager.hex_encounter_active:
		return false

	manager.training_mode = true

	if not manager.initialize():
		manager.training_mode = false

		return false

	manager.active_deck = build_deck()
	var metadata := {
		"deck_id": "meadow-rival",
		"enemy_id": "",
		"xp_reward": 0,
		"scene_path": SceneManager.current_scene.scene_file_path,
		"name": "Meadow Rival"
	}
	var result: Dictionary = manager.session.request(
		{
			"op": "new",
			"deck": manager.active_deck,
			"seed": seed if seed else int(Time.get_unix_time_from_system()),
			"encounter": metadata
		}
	)

	if result.is_empty():
		manager.training_mode = false

		return false

	BattleManager.start_training_encounter()
	manager.open_battle()

	return true

func build_deck() -> Array:
	return AlchemyManager.deck.playable(AlchemyManager)

func finish(outcome: String, show_message := true) -> void:
	manager.training_mode = false
	manager.session.clear()
	var result := {"ok": true}

	if AlchemyManager.region.rival_reward != null:
		result = AlchemyManager.transact(
			func():
				return AlchemyManager.region.rival_reward.claim(
					AlchemyManager.progress.state.flags, outcome == "victory"
				)
		)

	if show_message:
		load("res://Scripts/World/WorldConversations.gd").show(
			"Rival", result.get("message", "Good game. Let's play again soon.")
		)
