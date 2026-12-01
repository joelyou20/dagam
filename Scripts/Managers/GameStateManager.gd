extends Node

func save_game_to_file(path: String = "user://savegame.dat") -> bool:
	var player_node = PlayerManager.get_player_node()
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

	var file := FileAccess.open(path, FileAccess.WRITE)

	if file == null:
		return false

	file.store_var(data)
	file.flush()
	var success := file.get_error() == OK

	print("Game saved to " + path)
	file.close()

	return success

func load_game_from_file(path: String = "user://savegame.dat"):
	BattleManager.abort_training()
	HotbarUI.selected = -1
	ShopManager.close_shop()
	HexManager.close_battle(true)
	MenuManager.hide_menu(true)

	if not FileAccess.file_exists(path):
		return

	var file := FileAccess.open(path, FileAccess.READ)
	var data: Variant = file.get_var()

	file.close()

	# Recruitments must be restored before NPC ready callbacks in the destination scene.
	CompanionManager.load_companions(data.get("companions", data.get("party", [])))

	# Scene and position come first
	var scene_path = data.get("player_scene", "")
	var player_position = data.get("player_position", Vector3.ZERO)

	if scene_path != "":
		await SceneManager.load_scene(scene_path, true, false)

		# Defer position assignment until scene loads
		await get_tree().create_timer(0.1).timeout

		var player_node = PlayerManager.get_player_node()

		if player_node:
			player_node.global_transform.origin = player_position  # Use .global_position for 2D

		SceneManager.fade_layer.fade_in()

	AlchemyManager.load_collection(data.get("alchemy", {}))

	# Load systems

	DialogManager.load_dialogs(data.get("dialogs", {}))
	FlagManager.load_flags(data.get("flags", {}))
	QuestManager.load_quests(data.get("quests", {}))
	AlchemyManager.reconcile_farm_quest()
	PlayerManager.load_player(data.get("player", {}))

	if AlchemyManager.legacy_catalog_enabled:
		InventoryManager.load_inventory(data.get("inventory", {}))

	if data.has("shop"):
		ShopManager.load_shop(data.shop)

	HexManager.load_decks(data.get("hex_decks", {}))
	HexManager.load_hex(data.get("hex", {}))
	print("Game loaded from " + path)
