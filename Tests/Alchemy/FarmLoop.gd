extends "res://Tests/World/CardWorldFixture.gd"
const Wildlife = preload("res://Scripts/Alchemy/ItemWildlife.gd")

func run() -> void:
	AlchemyManager.save_path = "user://card-farm.json"
	check(AlchemyManager.load_collection({}, false), "Fresh card farm loads")
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(.5)
	player = PlayerManager.get_player_node()
	grant("mattock")

	for seed in ["wheat-seeds", "turnip-seeds", "melon-seeds"]:
		grant(seed)

	var scene: String = SceneManager.current_scene.scene_file_path
	var planted: Array = []

	for crop in AlchemyManager.farming.definitions:
		var point := free_point()

		await aim(point)
		HotbarUI.pin(0, "IT-015")
		HotbarUI.selected = -1
		HotbarUI.select(0)
		await press_interact()
		var seed: Dictionary = AlchemyManager.card_for_item(crop.seed_item_id)
		var count := AlchemyManager.quantity(seed.id)

		HotbarUI.pin(1, seed.id)
		HotbarUI.select(1)
		await press_interact()
		var key: String = AlchemyManager.farming.key(point, scene)

		check(
			AlchemyManager.farming.plots[key].has("planted"),
			"All crop resources plant through the same E interaction"
		)
		check(AlchemyManager.quantity(seed.id) == count - 1, "Each seed resource spends one card")
		check(not AlchemyManager.harvest_crop(key).ok, "Growing crops cannot be harvested")
		planted.append({"key": key, "crop": crop, "seeds": count})

	HotbarUI.selected = -1
	check(AlchemyManager.farm_action("sleep").ok, "Sleep advances the farm")

	for entry in planted:
		check(
			not AlchemyManager.farming.ready(entry.key, AlchemyManager.progress.state.day),
			"Two-day crops are not ready after one night"
		)

	check(AlchemyManager.farm_action("sleep").ok, "Second sleep advances the farm")

	for entry in planted:
		var before := AlchemyManager.quantity(AlchemyManager.card_for_item(entry.crop.item_id).id)

		check(AlchemyManager.harvest_crop(entry.key).ok, "Mature crop becomes its card")
		check(
			(
				AlchemyManager.quantity(AlchemyManager.card_for_item(entry.crop.item_id).id)
				== before + 1
			),
			"Harvest adds exactly one produce card"
		)
		check(
			(
				AlchemyManager.quantity(AlchemyManager.card_for_item(entry.crop.seed_item_id).id)
				== entry.seeds
			),
			"Returned seeds are cards too"
		)
		check(not AlchemyManager.harvest_crop(entry.key).ok, "A crop cannot be harvested twice")

	check(
		AlchemyManager.progress.state.stamina == 60, "Only the four transformations spend stamina"
	)
	grant("carrot", 3)
	check(AlchemyManager.farm_action("accept").ok, "The existing farmer request is accepted")
	var carrot_before := AlchemyManager.quantity("IT-002")
	var seeds_before := AlchemyManager.quantity("IT-010")

	check(
		AlchemyManager.farm_action("deliver").ok,
		"Mara accepts carrot cards without a physical inventory"
	)
	check(
		AlchemyManager.quantity("IT-002") == carrot_before - 3,
		"Delivery removes exactly the requested cards"
	)
	check(AlchemyManager.quantity("IT-010") == seeds_before + 3, "Delivery rewards seed cards")
	check(not AlchemyManager.farm_action("deliver").ok, "Delivery cannot pay twice")
	grant("rock")
	HotbarUI.pin(2, "IT-001")
	HotbarUI.select(2)
	var plate: Dictionary = physical("pressure-plate")

	await aim(WorldGrid.position_of(plate.position) + Vector3(.125, 0, .125))
	await press_interact()
	check(
		AlchemyManager.region.puzzle.pressed(AlchemyManager),
		"A contextual Rock use activates the existing puzzle"
	)
	seeds_before = AlchemyManager.quantity("IT-010")
	check(AlchemyManager.farm_action("puzzle").ok, "The existing chest opens")
	check(AlchemyManager.quantity("IT-010") == seeds_before + 2, "The chest gives card rewards")
	check(not AlchemyManager.farm_action("puzzle").ok, "The chest reward is once-only")
	check(
		AlchemyManager.transform(plate.id, plate.item).ok,
		"Pressure plate can still become its own card"
	)
	check(
		not AlchemyManager.region.puzzle.pressed(AlchemyManager),
		"Removing the plate removes the pressure signal"
	)
	var weight: Dictionary = {}

	for object in AlchemyManager.ledger.objects.values():
		if object.item == "rock" and object.state == "physical" and object.get("placed", false):
			weight = object
			break

	force_worm_roll()
	check(
		AlchemyManager.transform(weight.id, "rock").ok,
		"The weight can be collected again as a card"
	)
	var worm_id: String = "wildlife/" + Wildlife.key(AlchemyManager, weight.id, "worm")

	check(
		AlchemyManager.ledger.objects.has(worm_id),
		"The restoration fixture deliberately reveals a Worm"
	)
	AlchemyManager.state_restored.emit()
	HotbarUI.pin(3, "IT-017")
	HotbarUI.select(3)
	await pause()
	await press_interact()
	check(
		AlchemyManager.ledger.objects[plate.id].state == "card",
		"A Worm occupying the socket prevents restoration"
	)
	check(AlchemyManager.quantity("IT-017") == 1, "Blocked restoration keeps the plate card")
	check(
		AlchemyManager.transform(worm_id, "worm").ok,
		"Collect the blocking Worm through the normal card conversion"
	)
	AlchemyManager.state_restored.emit()
	await pause()
	await press_interact()
	check(
		AlchemyManager.ledger.objects[plate.id].state == "physical",
		"A pressure plate card can return to its original puzzle socket"
	)
	check(AlchemyManager.quantity("IT-017") == 0, "Restoring a world fixture spends its card")
	var saved := AlchemyManager.save_collection()

	check(GameStateManager.save_game_to_file("user://card-farm.dat"), "Shared game saves the farm")
	AlchemyManager.load_collection({}, false)
	await GameStateManager.load_game_from_file("user://card-farm.dat")
	check(
		AlchemyManager.save_collection() == saved,
		"Farm, cards, spent objects and quick slots round trip together"
	)
	check(
		AlchemyManager.deck.playable(AlchemyManager).size() == 20,
		"The selected collection deck remains playable"
	)

	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://card-farm.png")

	HotbarUI.selected = -1
	world.queue_free()
	await pause()
	print("Card farming, quests and pressure-plate checks passed: ", checks)
	get_tree().quit()

func force_worm_roll() -> void:
	var random := RandomNumberGenerator.new()

	for candidate in range(100):
		random.seed = candidate

		if random.randf() < Wildlife.WORM_CHANCE:
			AlchemyManager.random.seed = candidate

			return

	check(false, "A deterministic seed must produce the Worm fixture")
