extends Node
const Conversations = preload("res://Scripts/World/WorldConversations.gd")
var checks := 0
var world: Node
var player: CharacterBody3D

func _ready() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		get_tree().quit(1)
		assert(value, message)

func frames() -> void:
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().process_frame

func free_cell() -> Vector3:
	for x in range(-4, 4):
		for z in range(3, 8):
			var point := Vector3(
				(x + 0.5) * WorldGrid.CELL_SIZE, 0.02, (z + 0.5) * WorldGrid.CELL_SIZE
			)

			if (
				WorldGrid.can_place(point)
				and WorldGrid.farmable(point)
				and not AlchemyManager.farming.plots.has(
					AlchemyManager.farming.key(point, SceneManager.current_scene.scene_file_path)
				)
			):
				return point

	return Vector3.INF

func run() -> void:
	AlchemyManager.save_path = "user://direct-farm.json"
	check(AlchemyManager.load_collection({}, false), "Start with the current save schema")
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(0.4).timeout
	player = PlayerManager.get_player_node()
	player.global_position = Vector3(-0.125, 0.15, 1.625)
	await frames()
	check(not get_tree().root.has_node("FarmUI"), "The old action-menu interface is removed")
	check(AlchemyManager.farming.plots.is_empty(), "No fixed pre-created farm plots")
	var mattocks: Array = AlchemyManager.ledger.objects.values().filter(
		func(object): return object.item == "mattock" and object.state == "physical"
	)

	check(not mattocks.is_empty(), "A Mattock is available in the meadow")
	check(AlchemyManager.take_physical(mattocks[0].id, "mattock").ok, "Pick up the Mattock")
	await frames()
	var point := free_cell()
	var scene: String = SceneManager.current_scene.scene_file_path

	check(point.is_finite(), "There is clear farmable ground nearby")
	HotbarUI.pin(0, "item/mattock")
	HotbarUI.select(0)
	check(
		PlacementUI.visible and PlacementUI.mode == "till",
		"Using the Mattock opens the direct ground cursor"
	)
	PlacementUI.set_process(false)
	PlacementUI.point = point
	check(PlacementUI.confirm(), "Mattock tills a chosen grid cell")
	var crop: String = AlchemyManager.farming.key(point, scene)

	check(AlchemyManager.farming.plots.has(crop), "The chosen cell becomes arable")
	check(not PlacementUI.confirm(), "Tilling the same cell does not duplicate it")
	check(PlacementUI.visible, "Mattock stays ready to till another cell")
	PlacementUI.hide_ui()
	PlacementUI.set_process(true)
	HotbarUI.pin(1, "seed/carrot")
	HotbarUI.select(1)
	PlacementUI.set_process(false)
	PlacementUI.point = free_cell()
	var seeds: int = AlchemyManager.progress.state.seeds

	check(not PlacementUI.confirm(), "Seeds cannot be planted on untilled ground")
	check(AlchemyManager.progress.state.seeds == seeds, "Invalid planting spends nothing")
	PlacementUI.point = point
	check(PlacementUI.confirm(), "Held seeds plant directly on tilled ground")
	check(AlchemyManager.progress.state.seeds == seeds - 1, "Planting uses one seed")
	check(not PlacementUI.visible, "Planting returns to the world")
	PlacementUI.set_process(true)
	check(
		not AlchemyManager.harvest_crop(crop, false).ok, "Growing crops cannot be harvested early"
	)
	check(AlchemyManager.farm_action("sleep").ok, "Sleep advances the day")
	check(
		not AlchemyManager.farming.ready(crop, AlchemyManager.progress.state.day),
		"Carrots need two nights"
	)
	check(AlchemyManager.farm_action("sleep").ok, "Sleep a second night")
	check(
		AlchemyManager.farming.ready(crop, AlchemyManager.progress.state.day), "The carrot matures"
	)
	await frames()
	await capture("farm-grown")
	var instance: String = AlchemyManager.farming.plots[crop].crop

	await frames()
	var actors := get_tree().get_nodes_in_group("alchemy_item").filter(
		func(actor): return actor.instance_id == instance
	)

	check(actors.size() == 1, "The crop becomes a normal world item")
	actors[0].pickup_physical()
	check(
		AlchemyManager.ledger.bag("carrot").size() == 1,
		"Tap harvest adds the physical crop to inventory"
	)
	check(
		not AlchemyManager.farming.plots[crop].has("planted"), "Harvest leaves reusable tilled soil"
	)
	check(AlchemyManager.progress.state.seeds == seeds, "Harvest recovers a seed")
	await check_wheat()
	await check_dialogue()
	await check_plate()
	var saved := AlchemyManager.save_collection()

	check(AlchemyManager.farm_action("sleep").ok, "Day can advance after saving")
	check(AlchemyManager.load_collection(saved, false), "Current farm and deck state round trip")
	check(AlchemyManager.save_collection() == saved, "Loading restores every current system")
	var path: String = AlchemyManager.save_path

	AlchemyManager.save_path = "user://missing/farm.json"
	check(not AlchemyManager.farm_action("sleep").ok, "A failed save cannot advance the day")
	check(AlchemyManager.save_collection() == saved, "Failed actions roll back all current state")
	AlchemyManager.save_path = path
	await check_duel()
	world.queue_free()

	if is_instance_valid(HexManager.battle_ui):
		HexManager.battle_ui.queue_free()

	await frames()
	print("Direct farming, dialogue, plate and battle checks passed: ", checks)
	get_tree().quit()

func check_wheat() -> void:
	var point := free_cell()
	var scene: String = SceneManager.current_scene.scene_file_path
	var key: String = AlchemyManager.farming.key(point, scene)

	check(
		(
			AlchemyManager
			. transact(func(): return AlchemyManager.farming.till(point, scene, AlchemyManager))
			. ok
		),
		"Till another arbitrary cell"
	)
	check(
		AlchemyManager.take_physical("farm/wheat-seed", "wheat-seeds").ok,
		"Obtain a physical Wheat Seeds item"
	)
	HotbarUI.pin(2, "item/wheat-seeds")
	HotbarUI.select(2)
	check(
		PlacementUI.mode == "seed" and PlacementUI.seed_item == "wheat-seeds",
		"The crop resource selects the correct seed behaviour"
	)
	PlacementUI.set_process(false)
	PlacementUI.point = point
	check(PlacementUI.confirm(), "Wheat Seeds plant directly on tilled soil")
	PlacementUI.set_process(true)
	check(
		AlchemyManager.ledger.bag("wheat-seeds").is_empty(), "Planting consumes the physical seed"
	)
	AlchemyManager.farm_action("sleep")
	AlchemyManager.farm_action("sleep")
	check(
		AlchemyManager.harvest_crop(key, true).ok,
		"A mature wheat crop can be transformed into its card"
	)
	check(AlchemyManager.quantity("IT-011") == 1, "Wheat transformation grants its matching card")
	check(
		AlchemyManager.ledger.bag("wheat-seeds").size() == 1,
		"Wheat harvest returns its own seed type"
	)

func check_dialogue() -> void:
	Conversations.request()
	check(DialogManager.is_showing_dialog(), "Mara uses the same dialogue UI as Rowan and Liora")
	var ui: DialogUI = DialogManager.dialog_ui

	ui._fast_forward_or_next()
	ui._fast_forward_or_next()
	check(ui.options_container.get_child_count() == 2, "Dialogue offers accept or decline")
	ui.options_container.get_child(0).pressed.emit()
	await frames()
	check(AlchemyManager.progress.state.request_accepted, "Accepting the dialogue starts the quest")
	check(
		QuestManager.is_quest_active(QuestData.QuestName.FARM_CARROTS),
		"The existing quest system tracks delivery"
	)

	for index in range(2):
		check(
			AlchemyManager.take_physical("farm/delivery/%d" % index, "carrot").ok,
			"Prepare physical delivery"
		)

	Conversations.request()
	ui.options_container.get_child(0).pressed.emit()
	check(DialogManager.is_showing_dialog(), "Delivery feedback uses the normal dialogue UI")
	check(InteractionHandler.is_blocked(), "Opening follow-up dialogue preserves the input block")
	check(AlchemyManager.progress.state.request_done, "Delivery completes the existing quest")
	ui.hide_ui()
	await frames()

func check_plate() -> void:
	var puzzle: Resource = AlchemyManager.region.puzzle
	var plates: Array = AlchemyManager.ledger.objects.values().filter(
		func(object): return object.item == "pressure-plate" and object.state == "physical"
	)

	check(plates.size() == 1, "There is one physical pressure plate")
	check(
		WorldGrid.footprint("pressure-plate") == Vector2i(2, 2),
		"Pressure plate has a larger two-by-two footprint"
	)
	var plate: Dictionary = plates[0]

	check(not puzzle.pressed(AlchemyManager), "An empty pressure plate is not pressed")
	player.global_position = Vector3(-2.125, 0.15, 0.375)
	await frames()
	check(
		AlchemyManager.take_physical("farm/weight", "crate").ok,
		"Obtain a physical weight other than Rock"
	)
	PlacementUI.begin("farm/weight")
	PlacementUI.set_process(false)
	PlacementUI.point = Vector3(-2.125, 0.02, -0.125)
	check(
		PlacementUI.confirm(), "Place a weight directly over the plate without selecting the plate"
	)
	PlacementUI.set_process(true)
	check(
		puzzle.pressed(AlchemyManager),
		"The placed object's footprint automatically presses the plate"
	)
	var seeds: int = AlchemyManager.progress.state.seeds

	check(AlchemyManager.farm_action("puzzle").ok, "The weighted plate enables the chest reward")
	check(AlchemyManager.progress.state.seeds == seeds + 2, "Chest uses its configured reward")
	check(not AlchemyManager.farm_action("puzzle").ok, "The chest cannot pay twice")
	await frames()
	var actors := get_tree().get_nodes_in_group("alchemy_item").filter(
		func(actor): return actor.instance_id == plate.id
	)

	check(
		actors.size() == 1 and actors[0].has_method("set_charge"),
		"Plate remains an ordinary transformable item"
	)
	check(
		actors[0].visual.billboard == BaseMaterial3D.BILLBOARD_DISABLED,
		"Plate lies flat on the ground"
	)
	check(
		AlchemyManager.transform(plate.id, "pressure-plate").ok,
		"The plate can be transformed even while a weight occupies it"
	)
	check(not puzzle.pressed(AlchemyManager), "Removing the plate removes its pressure signal")
	await frames()

func check_duel() -> void:
	if DialogManager.is_showing_dialog():
		DialogManager.dialog_ui.hide_ui()

	var collection := AlchemyManager.collection.duplicate(true)
	var discovered := AlchemyManager.discoveries.duplicate(true)

	check(HexManager.training.start(42), "Open the new-card rival encounter")
	await frames()
	check(
		HexManager.session.catalog.cards.size() == 56,
		"Practice exposes only the supported new roster"
	)
	check(HexManager.active_deck.size() == 20, "The practice deck has 20 cards")
	check(
		HexManager.active_deck.all(func(id): return id.begins_with("IT-")),
		"No archived cards enter practice"
	)
	check(
		HexManager.is_battle_open() and BattleManager.hex_encounter_active,
		"Battle uses the existing encounter UI"
	)
	check(InteractionHandler.is_blocked(), "Duel suspends world interaction")
	await capture("farm-practice")
	HexManager.session.runtime.evaluate(
		FileAccess.get_file_as_string("res://Tests/Alchemy/battle_profile.js")
	)
	HexManager.session.runtime.evaluate("AlchemyBattleTests.displayFixture()")
	HexManager.session.request({"op": "view"})
	var battle = HexManager.battle_ui.battle

	battle.paused = true
	battle._refresh()
	await frames()
	check(
		HexManager.session.state.pressurePlates[0][2] != null,
		"Pressure plate is visible on the empty slot"
	)
	check(
		HexManager.session.state.players[0].board[1].statuses.any(
			func(status): return status.id == "sleep"
		),
		"Sleep appears in the unit status display"
	)
	check(battle.stage.pieces.size() >= 12, "Item units render on the hex board")
	await capture("farm-item-battle")
	battle._inspect(HexManager.session.state.players[0].board[3])
	await capture("farm-item-card")

	var seeds: int = AlchemyManager.progress.state.seeds

	HexManager.session.runtime.evaluate(
		"var t=Hex.dispatch({op:'save'}).game;t.winner=0;t.phase='over';"
	)
	HexManager.request({"op": "view"})
	BattleManager.end_battle()
	await frames()
	check(
		not HexManager.training_mode and not HexManager.is_battle_open(),
		"Return to the farm after the duel"
	)
	check(AlchemyManager.progress.state.seeds == seeds + 2, "First rival victory rewards two seeds")
	check(
		AlchemyManager.collection == collection and AlchemyManager.discoveries == discovered,
		"Loaned cards do not unlock discoveries"
	)

	if DialogManager.is_showing_dialog():
		DialogManager.dialog_ui.hide_ui()

	check(not InteractionHandler.is_blocked(), "World controls resume after the duel")
	check(HexManager.training.start(1337), "A second practice match can open")
	await frames()
	HexManager.session.runtime.evaluate(
		"var t=Hex.dispatch({op:'save'}).game;t.winner=0;t.phase='over';"
	)
	HexManager.request({"op": "view"})
	BattleManager.end_battle()

	if DialogManager.is_showing_dialog():
		DialogManager.dialog_ui.hide_ui()

	check(
		AlchemyManager.progress.state.seeds == seeds + 2,
		"Repeated wins cannot farm the first-win reward"
	)

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return

	await get_tree().create_timer(1.1).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
