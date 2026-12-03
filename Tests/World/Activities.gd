extends "res://Tests/World/CardWorldFixture.gd"

func run() -> void:
	AlchemyManager.save_path = "user://world-activities.json"
	check(AlchemyManager.load_collection({}, false), "Fresh card collection loads")
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(.5)
	player = PlayerManager.get_player_node()
	check(not AlchemyManager.save_collection().has("farm"), "Collection has no farming state")
	check(AlchemyManager.world_action("sleep").ok, "Sleep advances the day without farming")
	grant("carrot", 3)
	check(AlchemyManager.world_action("accept").ok, "The existing gathering request is accepted")
	var carrot_before := AlchemyManager.quantity("IT-002")
	var seeds_before := AlchemyManager.quantity("IT-010")

	check(
		AlchemyManager.world_action("deliver").ok,
		"Mara accepts carrot cards without a physical inventory"
	)
	check(
		AlchemyManager.quantity("IT-002") == carrot_before - 3,
		"Delivery removes exactly the requested cards"
	)
	check(AlchemyManager.quantity("IT-010") == seeds_before + 3, "Delivery rewards seed cards")
	check(not AlchemyManager.world_action("deliver").ok, "Delivery cannot pay twice")
	grant("rock")
	HotbarUI.pin(2, "IT-001")
	HotbarUI.select(2)
	var plate: Dictionary = physical("pressure-plate")

	await aim(WorldGrid.position_of(plate.position) + Vector2(16, 16))
	await press_interact()
	check(
		AlchemyManager.region.puzzle.pressed(AlchemyManager),
		"A contextual Rock use activates the existing puzzle"
	)
	seeds_before = AlchemyManager.quantity("IT-010")
	check(AlchemyManager.world_action("puzzle").ok, "The existing chest opens")
	check(AlchemyManager.quantity("IT-010") == seeds_before + 2, "The chest gives card rewards")
	check(not AlchemyManager.world_action("puzzle").ok, "The chest reward is once-only")
	check(
		AlchemyManager.transform(plate.id, plate.item).ok,
		"Pressure plate can still become its own card"
	)
	check(
		AlchemyManager.region.puzzle.pressed(AlchemyManager),
		"Studying the pressure plate keeps the puzzle active"
	)
	plate = AlchemyManager.ledger.objects[plate.id]
	check(plate.state == "physical" and plate.studied, "Plate stays physical after study")
	var weight: Dictionary = {}

	for object in AlchemyManager.ledger.objects.values():
		if object.item == "rock" and object.state == "physical" and object.get("placed", false):
			weight = object
			break

	check(AlchemyManager.transform(weight.id, "rock").ok, "Study the placed weight")
	check(weight.state == "physical", "Studying keeps the weight on the plate")
	check(
		AlchemyManager.region.puzzle.pressed(AlchemyManager), "The weight still presses the plate"
	)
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
		AlchemyManager.deck.playable(AlchemyManager).size() == 20,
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
