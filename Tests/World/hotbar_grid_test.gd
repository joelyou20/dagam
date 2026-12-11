extends "res://Tests/World/CardWorldFixture.gd"

func run() -> void:
	AlchemyManager.save_path = "user://card-actions.json"
	check(AlchemyManager.load_collection({}, false), "Fresh card collection loads")
	world = load("res://Scenes/Root.tscn").instantiate()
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
	check(
		not AlchemyManager.save_collection().has("farm"),
		"Tools cannot create retired farming state"
	)
	check(AlchemyManager.quantity("IT-015") == 1, "Unsupported tool action keeps its card")
	check(not get_tree().root.has_node("PlacementUI"), "There is no placement overlay")
	HotbarUI.pin(1, "IT-010")
	HotbarUI.select(1)
	var before := AlchemyManager.quantity("IT-010")

	await press_interact()
	check(AlchemyManager.quantity("IT-010") == before, "Seeds have no planting action")
	HotbarUI.pin(2, "IT-001")
	HotbarUI.select(2)
	await press_interact()
	check(AlchemyManager.quantity("IT-001") == 2, "Rock cannot be placed on arbitrary ground")
	var plate: Dictionary = physical("pressure-plate")

	point = ZoneGrid.position_of(plate.position) + Vector2(16, 16)
	await aim(point)
	Input.action_press("Inscribe")
	await pause(.06)
	Input.action_release("Inscribe")
	await pause(.1)
	check(not FlagManager.is_flag_set("garden_gate_open"), "Q does not evoke the selected Rock")
	await press_interact()
	check(
		AlchemyManager.quantity("IT-001") == 1,
		"Using Rock on the faced pressure plate spends one card"
	)
	check(
		FlagManager.is_flag_set("garden_gate_open"),
		"The physical Rock presses the plate without a selection menu"
	)
	check(HotbarUI.held_card().id == "IT-001", "Another owned copy remains selected")
	HotbarUI.select(2)
	check(
		HotbarUI.held_card().is_empty() and AlchemyManager.quantity("IT-001") == 1,
		"Stowing does not add or remove cards"
	)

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
