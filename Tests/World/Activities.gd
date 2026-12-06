extends "res://Tests/World/CardWorldFixture.gd"

func run() -> void:
	AlchemyManager.save_path = "user://world-activities.json"
	check(AlchemyManager.load_collection({}, false), "Fresh card collection loads")
	check(AlchemyManager.blank_cards.grant(BlankCardInventory.basic(), 20), "Stock fixture blanks")
	world = load("res://Scenes/Root.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(.5)
	player = PlayerManager.get_player_node()
	check(not AlchemyManager.save_collection().has("farm"), "Collection has no farming state")
	check(PlayerManager.rest().ok, "Sleep advances the day without farming")
	var mara := SceneManager.current_scene.get_node("Characters/Mara") as Shopkeeper
	var quest_id := mara.quest.id

	mara.interact()
	_choose_dialog_option("Accept request")
	check(QuestManager.active_quests.has(quest_id), "Mara offers the quest through dialogue")
	check(not QuestManager.complete_quest(quest_id), "Turn-in requires enough cards")
	grant("carrot", 3)
	QuestManager.validate_active_quest_objectives()
	check(not QuestManager.completed_quests.has(quest_id), "Owning cards alone does not pay Mara")
	var carrot_before := AlchemyManager.quantity("IT-002")
	var seeds_before := AlchemyManager.quantity("IT-010")

	var save_path := AlchemyManager.save_path

	AlchemyManager.save_path = "user://missing/activities.json"
	check(not QuestManager.complete_quest(quest_id), "Failed persistence rejects card turn-in")
	check(AlchemyManager.quantity("IT-002") == carrot_before, "Failed turn-in keeps the cards")
	check(AlchemyManager.quantity("IT-010") == seeds_before, "Failed turn-in rolls back rewards")
	AlchemyManager.save_path = save_path
	mara.interact()
	_choose_dialog_option("Turn in request")
	check(QuestManager.completed_quests.has(quest_id), "Mara completes the quest through dialogue")
	DialogManager.dialog_ui.hide_ui()
	check(
		AlchemyManager.quantity("IT-002") == carrot_before - 3,
		"Delivery removes exactly the requested cards"
	)
	check(AlchemyManager.quantity("IT-010") == seeds_before + 3, "Delivery rewards seed cards")
	check(not QuestManager.complete_quest(quest_id), "Delivery cannot pay twice")
	grant("rock")
	HotbarUI.pin(2, "IT-001")
	HotbarUI.select(2)
	var plate: Dictionary = physical("pressure-plate")

	await aim(ZoneGrid.position_of(plate.position) + Vector2(16, 16))
	await press_interact()
	check(
		FlagManager.is_flag_set("garden_gate_open"),
		"A contextual Rock use activates the existing puzzle"
	)

	check(
		AlchemyManager.inscribe(plate.id, plate.item).ok,
		"Pressure plate can still become its own card"
	)
	check(
		FlagManager.is_flag_set("garden_gate_open"),
		"Studying the pressure plate keeps the puzzle active"
	)
	plate = AlchemyManager.world_objects.records[plate.id]
	check(plate.state == "physical" and plate.inscribed, "Plate stays physical after study")
	var weight: Dictionary = {}

	for object in AlchemyManager.world_objects.records.values():
		if object.item == "rock" and object.state == "physical" and object.get("placed", false):
			weight = object
			break

	check(AlchemyManager.inscribe(weight.id, "rock").ok, "Study the placed weight")
	check(weight.state == "physical", "Studying keeps the weight on the plate")
	check(FlagManager.is_flag_set("garden_gate_open"), "The weight still presses the plate")
	check(AlchemyManager.quantity("IT-017") == 1, "Studying grants an independent plate card")
	var saved := AlchemyManager.save_collection()

	check(
		GameStateManager.save_game_to_file("user://world-activities.dat"),
		"Shared game saves world progress"
	)
	AlchemyManager.load_collection({}, false)
	await GameStateManager.load_game_from_file("user://world-activities.dat")
	check(
		AlchemyManager.save_collection() == saved,
		"Cards, spent objects and quick slots round trip together"
	)
	check(
		AlchemyManager.deck.playable(AlchemyManager.has_card, AlchemyManager.quantity).size() == 20,
		"The selected collection deck remains playable"
	)

	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://world-activities.png")

	HotbarUI.selected = -1
	world.queue_free()
	await pause()
	print("World activities, quests and pressure-plate checks passed: ", checks)
	get_tree().quit()

func _choose_dialog_option(label: String) -> void:
	var dialog := DialogManager.dialog_ui
	var options := dialog.options_container.get_children()

	for option: Button in options:
		if option.text == label:
			option.pressed.emit()

			return

	check(false, "Dialogue offers " + label)
