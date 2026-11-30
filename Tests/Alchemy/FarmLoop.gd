extends Node
var checks := 0
var world: Node
var stone_id := "farm/clearing-rock"
var stone_card := ""

func _ready() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		get_tree().quit(1)
		assert(value, message)

func frames() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame

func choose(text: String) -> void:
	var buttons := FarmUI.layout.get_children().filter(
		func(node): return node is Button and node.text.begins_with(text)
	)

	check(buttons.size() == 1, "Expected farm action: " + text)
	buttons[0].pressed.emit()

func run() -> void:
	AlchemyManager.save_path = "user://farm-loop-regression.json"
	check(AlchemyManager.load_collection({}, false), "Start a fresh homestead")
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(0.3).timeout
	await capture("farm-start")
	check(AlchemyManager.homestead.state.day == 1, "Start on day one")
	check(not AlchemyManager.farm_action("prepare", 0).ok, "A rock blocks preparation")
	var captured := AlchemyManager.transform(stone_id, "rock")

	check(captured.ok, "Clear the farm by collecting its rock")
	stone_card = captured.card.id
	FarmUI.open("plot", 0)
	choose("Prepare")
	check(AlchemyManager.homestead.state.plots[0].prepared, "Soil can be prepared")
	choose("Plant")
	check(AlchemyManager.homestead.state.seeds == 5, "Planting spends exactly one seed")
	FarmUI.hide_ui()
	check(not AlchemyManager.farm_action("harvest", 0).ok, "No early harvest")

	for index in [1, 2]:
		check(AlchemyManager.farm_action("prepare", index).ok, "Prepare another plot")
		check(AlchemyManager.farm_action("plant", index).ok, "Plant another seed")

	await check_identity_and_puzzle()
	FarmUI.open("sleep")
	choose("Sleep")
	check(AlchemyManager.homestead.state.day == 2, "Sleeping advances exactly one day")
	check(not AlchemyManager.homestead.ready(0), "One night is insufficient")
	var data = JSON.parse_string(
		FileAccess.get_file_as_string("res://Resources/Alchemy/meadow.json")
	)
	var natural: Dictionary = data[0]

	check(
		AlchemyManager.homestead.natural_id(natural).ends_with("day-2"),
		"New day gets new natural resources"
	)
	check(
		AlchemyManager.ledger.objects[stone_id].card == stone_card,
		"A placed object's identity survives a day"
	)
	check(AlchemyManager.farm_action("sleep").ok, "Rest a second night")
	check(AlchemyManager.homestead.ready(0), "Crop matures after two nights")
	PlayerManager.get_player_node().global_position = Vector3(-1.05, 0.15, 1.825)
	await frames()
	await capture("farm-grown")
	await check_request()
	await check_saved_world(natural)
	await check_duel()
	world.queue_free()

	if is_instance_valid(HexManager.battle_ui):
		HexManager.battle_ui.queue_free()

	FarmUI.hide_ui()
	await get_tree().create_timer(0.2).timeout
	print("Reversible cards, farm, days, request, puzzle and rival checks passed: ", checks)
	get_tree().quit(0)

func check_identity_and_puzzle() -> void:
	var player = PlayerManager.get_player_node()

	player.global_position = Vector3(-2.075, 0.15, 0.0)
	await frames()
	var point: Vector3 = AlchemyManager.homestead.region.puzzle_plate
	var before := AlchemyManager.quantity(stone_card)

	FarmUI.placement.begin(stone_id)
	check(InteractionHandler.is_blocked(), "Placement blocks accidental world interactions")
	FarmUI.placement.hide_ui()
	check(AlchemyManager.quantity(stone_card) == before, "Cancelling placement spends nothing")
	check(
		not (
			AlchemyManager
			. materialize(
				stone_id, Vector3(100, 0, 100), SceneManager.current_scene.scene_file_path
			)
			. ok
		),
		"Reject distant placement"
	)
	FarmUI.placement.begin(stone_id)
	FarmUI.placement.point = point
	FarmUI.placement.valid = true
	var click := InputEventMouseButton.new()

	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	FarmUI.placement._unhandled_input(click)
	check(not FarmUI.placement.visible, "Clicking valid ground completes placement")
	check(AlchemyManager.quantity(stone_card) == before - 1, "Materialization removes a card copy")
	check(AlchemyManager.card_known(stone_card), "Discovery remains known at zero owned copies")
	await frames()
	check(
		AlchemyManager.ledger.rock_at(AlchemyManager.homestead.region.puzzle_plate),
		"The rock weighs down the plate"
	)
	var home = SceneManager.current_scene.get_node("Homestead")

	check(
		not home.gate.visible and home.gate.get_node("Body").collision_layer == 0,
		"The physical gate opens"
	)
	var seeds: int = AlchemyManager.homestead.state.seeds

	check(AlchemyManager.farm_action("puzzle").ok, "Claim the chamber's reward")
	check(AlchemyManager.homestead.state.seeds == seeds + 2, "Chest grants two seeds once")
	check(not AlchemyManager.farm_action("puzzle").ok, "Chest cannot pay twice")
	var random_state: int = AlchemyManager.random.state
	var recaptured := AlchemyManager.transform(stone_id, "rock")

	check(
		recaptured.ok and recaptured.card.id == stone_card, "Recollecting preserves the exact card"
	)
	check(AlchemyManager.random.state == random_state, "Recollection cannot reroll rarity")
	check(not AlchemyManager.transform(stone_id, "rock").ok, "Duplicate collection is rejected")
	await frames()
	check(not home.gate.visible, "Completed chamber stays safely open")

func check_request() -> void:
	FarmUI.open("request")
	await capture("farm-request")
	FarmUI.hide_ui()
	check(AlchemyManager.farm_action("accept").ok, "Accept Mara's request")
	check(
		QuestManager.is_quest_active(QuestData.QuestName.FARM_CARROTS),
		"Request uses the quest manager"
	)
	check(AlchemyManager.farm_action("harvest_card", 0).ok, "A crop can be harvested as a card")
	check(AlchemyManager.ledger.bag("carrot").is_empty(), "A card is not a physical carrot")
	check(not AlchemyManager.farm_action("deliver").ok, "Cards cannot satisfy the delivery")
	check(AlchemyManager.farm_action("harvest", 1).ok, "Keep the second carrot physically")
	check(AlchemyManager.farm_action("harvest", 2).ok, "Keep the third carrot physically")
	var objects: Array = AlchemyManager.ledger.objects.values()
	var crops := objects.filter(
		func(object): return object.id.begins_with("crop/") and object.state == "card"
	)
	var crop: Dictionary = crops[0]
	var player = PlayerManager.get_player_node()

	player.global_position = Vector3(-0.2, 0.15, 1.2)
	await frames()
	check(
		(
			AlchemyManager
			. materialize(
				crop.id, Vector3(-0.375, 0.02, 1.125), SceneManager.current_scene.scene_file_path
			)
			. ok
		),
		"Restore a carrot card to its original physical form"
	)
	check(AlchemyManager.take_physical(crop.id, "carrot").ok, "Put the restored carrot in the bag")
	check(AlchemyManager.ledger.bag("carrot").size() == 3, "Three physical carrots are ready")
	var seeds: int = AlchemyManager.homestead.state.seeds

	check(AlchemyManager.farm_action("deliver").ok, "Deliver three physical carrots")
	check(AlchemyManager.ledger.bag("carrot").is_empty(), "Delivery consumes exactly three objects")
	check(AlchemyManager.homestead.state.seeds == seeds + 3, "Request grants three seeds")
	check("FARM_CARROTS" in QuestManager.completed_quests, "Journal records completion")
	check(not AlchemyManager.farm_action("deliver").ok, "Delivery rewards cannot repeat")
	check(
		not (
			AlchemyManager
			. materialize(
				crop.id, Vector3(-0.375, 0.02, 1.125), SceneManager.current_scene.scene_file_path
			)
			. ok
		),
		"Delivered objects cannot return"
	)

func check_saved_world(natural: Dictionary) -> void:
	GameStateManager.save_game_to_file("user://farm-loop-world.dat")
	var saved := AlchemyManager.save_collection()
	var id: String = AlchemyManager.homestead.natural_id(natural)

	check(AlchemyManager.farm_action("sleep").ok, "Advance beyond the saved day")
	await GameStateManager.load_game_from_file("user://farm-loop-world.dat")
	await frames()
	check(
		AlchemyManager.save_collection() == saved,
		"World, identities, crops and quest restore together"
	)
	check(
		AlchemyManager.homestead.natural_id(natural) == id,
		"Reloading cannot refresh same-day resources"
	)
	var decoded: Dictionary = JSON.parse_string(JSON.stringify(saved))

	check(AlchemyManager.load_collection(decoded, false), "JSON snapshots preserve bindings")
	check(
		AlchemyManager.homestead.natural_id(natural) == id,
		"JSON number conversion cannot duplicate resources"
	)
	var before := AlchemyManager.save_collection()
	var invalid := decoded.duplicate(true)

	invalid.homestead.plots[0] = {"planted": "bad"}
	check(not AlchemyManager.load_collection(invalid, false), "Malformed crop data is rejected")
	invalid = decoded.duplicate(true)
	invalid.objects[stone_id].position = ["bad", 0, 0]
	check(not AlchemyManager.load_collection(invalid, false), "Malformed positions are rejected")
	check(AlchemyManager.save_collection() == before, "Invalid loads leave the farm unchanged")

	AlchemyManager.save_path = "user://missing-folder/farm.json"
	check(not AlchemyManager.farm_action("sleep").ok, "A failed save cannot advance the day")
	check(AlchemyManager.save_collection() == before, "Failed farm writes roll back everything")
	AlchemyManager.save_path = "user://farm-loop-regression.json"

func check_duel() -> void:
	FarmUI.hide_ui()
	var collection := AlchemyManager.collection.duplicate(true)
	var discovered := AlchemyManager.discoveries.duplicate(true)

	check(HexManager.training.start(42), "Open the new-card rival encounter")
	await frames()
	check(
		HexManager.session.catalog.cards.size() == 36,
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

	var seeds: int = AlchemyManager.homestead.state.seeds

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
	check(
		AlchemyManager.homestead.state.seeds == seeds + 2, "First rival victory rewards two seeds"
	)
	check(
		AlchemyManager.collection == collection and AlchemyManager.discoveries == discovered,
		"Loaned cards do not unlock discoveries"
	)
	FarmUI.hide_ui()
	check(not InteractionHandler.is_blocked(), "World controls resume after the duel")
	check(HexManager.training.start(1337), "A second practice match can open")
	await frames()
	HexManager.session.runtime.evaluate(
		"var t=Hex.dispatch({op:'save'}).game;t.winner=0;t.phase='over';"
	)
	HexManager.request({"op": "view"})
	BattleManager.end_battle()
	FarmUI.hide_ui()
	check(
		AlchemyManager.homestead.state.seeds == seeds + 2,
		"Repeated wins cannot farm the first-win reward"
	)

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return

	await get_tree().create_timer(1.1).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
