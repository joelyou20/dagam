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
	var deck: Array = []
	var supported: Array = manager.session.catalog.cards.map(func(card): return card.id)

	for id in AlchemyManager.collection:
		if id in supported:
			for count in range(mini(2, AlchemyManager.quantity(id))):
				if deck.size() < 20:
					deck.append(id)

	for id in manager.session.catalog.starter:
		if deck.size() < 20 and deck.count(id) < 2:
			deck.append(id)

	return deck

func finish(outcome: String, show_message := true) -> void:
	manager.training_mode = false
	manager.session.state = {}
	var result := AlchemyManager.transact(
		func(): return AlchemyManager.homestead.finish_duel(outcome == "victory")
	)

	if show_message:
		FarmUI.open("rival")
		FarmUI.refresh(result.get("message", "Practice complete. Your collection is unchanged."))
