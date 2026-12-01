extends "res://Tests/World/CardWorldFixture.gd"

func run() -> void:
	AlchemyManager.save_path = "user://card-actions.json"
	check(AlchemyManager.load_collection({}, false), "Fresh card collection loads")
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(.5)
	player = PlayerManager.get_player_node()
	grant("mattock")
	grant("rock", 2)
	HotbarUI.pin(0, "IT-015")
	HotbarUI.select(0)
	check(AlchemyManager.quantity("IT-015") == 1, "Selecting a Mattock does not consume its card")
	var point := free_point()

	await aim(point)
	await press_interact()
	var scene: String = SceneManager.current_scene.scene_file_path
	var plot: String = AlchemyManager.farming.key(point, scene)

	check(
		AlchemyManager.farming.plots.has(plot),
		"E tills the ground directly in front of the character"
	)
	check(
		AlchemyManager.quantity("IT-015") == 1 and HotbarUI.selected == 0,
		"Tilling keeps the tool selected and reusable"
	)
	await press_interact()
	check(AlchemyManager.farming.plots.size() == 1, "Repeated E cannot duplicate a tilled cell")
	check(not get_tree().root.has_node("PlacementUI"), "There is no placement overlay")
	HotbarUI.pin(1, "IT-010")
	HotbarUI.select(1)
	var before := AlchemyManager.quantity("IT-010")

	await press_interact()
	check(
		AlchemyManager.farming.plots[plot].has("planted"),
		"E plants held seeds on faced tilled soil"
	)
	check(
		AlchemyManager.quantity("IT-010") == before - 1, "Planting consumes exactly one seed card"
	)
	await press_interact()
	check(
		AlchemyManager.quantity("IT-010") == before - 1,
		"Occupied soil cannot consume another seed card"
	)
	point = free_point()
	await aim(point)
	await press_interact()
	check(AlchemyManager.quantity("IT-010") == before - 1, "Untilled soil cannot consume seeds")
	HotbarUI.pin(2, "IT-001")
	HotbarUI.select(2)
	await press_interact()
	check(AlchemyManager.quantity("IT-001") == 2, "Rock cannot be placed on arbitrary ground")
	var plate: Dictionary = physical("pressure-plate")

	point = WorldGrid.position_of(plate.position) + Vector3(.125, 0, .125)
	await aim(point)
	await press_interact()
	check(
		AlchemyManager.quantity("IT-001") == 1,
		"Using Rock on the faced pressure plate spends one card"
	)
	check(
		AlchemyManager.region.puzzle.pressed(AlchemyManager),
		"The physical Rock presses the plate without a selection menu"
	)
	check(HotbarUI.held_card().id == "IT-001", "Another owned copy remains selected")
	HotbarUI.select(2)
	check(
		HotbarUI.held_card().is_empty() and AlchemyManager.quantity("IT-001") == 1,
		"Stowing does not add or remove cards"
	)

	for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		point = free_point()
		# Select a clear approach cell for each direction.

		while WorldGrid.occupied(point - Vector3(direction.x, 0, direction.y) * .25, Vector2i.ONE):
			point.x += .25

		await aim(point, direction)
		HotbarUI.select(0)
		await press_interact()
		check(
			AlchemyManager.farming.plots.has(AlchemyManager.farming.key(point, scene)),
			"Facing direction determines tool target"
		)
		HotbarUI.select(0)

	check(AlchemyManager.quantity("IT-015") == 1, "Repeated tool use never spends the Mattock")
	var snapshot := AlchemyManager.save_collection()

	check(
		AlchemyManager.load_collection(JSON.parse_string(JSON.stringify(snapshot)), false),
		"Card counts, quick slots and world uses survive reload"
	)
	check(
		AlchemyManager.quick_slots[0] == "IT-015" and AlchemyManager.quantity("IT-001") == 1,
		"Reload restores card-only bindings and counts"
	)
	MenuManager.set_menu(true, MenuTabs.Tab.COLLECTION)
	await pause()
	check(not HotbarUI.use_facing(player), "Open menus block world-card actions")
	MenuManager.hide_menu(true)
	world.queue_free()
	await pause()
	print("Card hotbar and facing actions passed: ", checks)
	get_tree().quit()
