extends Node
var checks := 0
var world: Node

func _ready() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		get_tree().quit(1)
		assert(value, message)

func pause(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return

	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://" + name + ".png")

func run() -> void:
	AlchemyManager.save_path = "user://stamina-test.json"
	check(AlchemyManager.load_collection({}, false), "Fresh farm loads")
	check(AlchemyManager.progress.state.stamina == 100, "Fresh stamina is full")
	check(AlchemyManager.progress.state.food_restored == 0, "Food allowance starts unused")
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(0.4)
	await check_gestures()
	await check_food_and_saves()
	await check_crops()
	print("Stamina checks passed: ", checks)
	get_tree().quit()

func check_gestures() -> void:
	var player = PlayerManager.get_player_node()
	var interaction = player.get_node("Interact")
	var items := get_tree().get_nodes_in_group("alchemy_item")
	var item = items.filter(func(node): return node.item_id == "rock")[0]
	var id: String = item.instance_id

	player.global_position = item.global_position + Vector3(0, 0.14, 0.25)
	interaction.last_input_vector = Vector3.FORWARD
	await pause(0.3)
	check(interaction.current_target == item, "World item is selected for interaction")
	Input.action_press("Interact")
	await pause(0.07)
	Input.action_release("Interact")
	await pause(0.2)
	check(AlchemyManager.ledger.objects[id].state == "bag", "Tap picks up physical item")
	check(AlchemyManager.collection.is_empty(), "Pickup does not roll a card")
	check(AlchemyManager.progress.state.stamina == 100, "Pickup is free")
	# Reload the initial world to exercise the same source with a hold.
	check(AlchemyManager.load_collection({}, false), "Reset gesture fixture")
	await pause(0.3)
	items = get_tree().get_nodes_in_group("alchemy_item")
	item = items.filter(func(node): return node.instance_id == id)[0]
	var original: Vector3 = item.global_position

	Input.action_press("Interact")
	await pause(0.42)
	check(item.progress_ring.progress > 0.3, "Hold advances circular progress")
	check(item.global_position == original, "Shake does not move world-grid anchor")
	check(item.visual.position != item.resting_position, "Holding shakes the visible item")
	await capture("stamina-charge")
	Input.action_release("Interact")
	await pause(0.15)
	check(item.visual.position == item.resting_position, "Interrupted hold resets shake")
	check(AlchemyManager.collection.is_empty(), "Interrupted hold does not grant a card")
	check(AlchemyManager.progress.state.stamina == 100, "Interrupted hold is free")
	Input.action_press("Interact")
	await pause(1.0)
	Input.action_release("Interact")
	await pause(0.45)
	check(AlchemyManager.ledger.objects[id].state == "card", "Full hold grants card")
	check(AlchemyManager.progress.state.stamina == 90, "Full hold spends exactly ten")

func check_food_and_saves() -> void:
	for index in range(9):
		check(
			AlchemyManager.transform("stamina/rock/" + str(index), "rock").ok,
			"Spend remaining stamina"
		)

	check(AlchemyManager.progress.state.stamina == 0, "Stamina reaches zero")
	var before := AlchemyManager.save_collection()

	check(
		not AlchemyManager.transform("stamina/blocked", "rock").ok,
		"Exhaustion blocks transformation"
	)
	check(AlchemyManager.save_collection() == before, "Blocked transformation changes nothing")

	var player = PlayerManager.get_player_node()

	await pause(0.3)
	var sources := get_tree().get_nodes_in_group("alchemy_item")
	var source = sources.filter(_physical_rock)[0]

	var source_id: String = source.instance_id

	player.global_position = source.global_position + Vector3(0, 0.14, 0.25)
	player.get_node("Interact").last_input_vector = Vector3.FORWARD
	await pause(0.25)
	Input.action_press("Interact")
	await pause(0.4)
	Input.action_release("Interact")
	await pause(0.1)
	check(
		player.get_node("Sprite").animation.begins_with("tired_"),
		"Exhausted hold shows tired animation"
	)
	check(
		AlchemyManager.ledger.objects[source_id].state == "physical",
		"Exhausted hold keeps physical object"
	)
	check(AlchemyManager.progress.state.stamina == 0, "Exhausted hold never overspends")

	for index in range(5):
		check(
			AlchemyManager.take_physical("stamina/carrot/" + str(index), "carrot").ok,
			"Pickup works exhausted"
		)

	MenuManager.set_menu(true, MenuTabs.Tab.INVENTORY)
	await pause(0.15)
	var ui = MenuManager.menu_ui.content_uis.Inventory

	ui.select(ui.model.order.find("item/carrot"))
	check(ui.food_action.visible, "Edible physical item exposes Eat action")
	ui.food_action.pressed.emit()
	check(AlchemyManager.progress.state.stamina == 10, "Eat button restores stamina")
	check(ui.hint.text.contains("Restored 10"), "Inventory confirms food recovery")
	await capture("stamina-food")
	MenuManager.hide_menu(true)
	await pause(0.1)

	for index in range(2):
		check(AlchemyManager.eat("carrot").ok, "Carrot restores stamina")

	check(AlchemyManager.progress.state.stamina == 30, "Three carrots restore thirty")
	check(AlchemyManager.progress.state.food_restored == 30, "Daily recovery is tracked")
	before = AlchemyManager.save_collection()
	check(not AlchemyManager.eat("carrot").ok, "Daily food cap blocks more recovery")
	check(AlchemyManager.save_collection() == before, "Rejected food is not consumed")
	check(
		AlchemyManager.load_collection(JSON.parse_string(JSON.stringify(before)), false),
		"Stamina survives JSON save"
	)
	check(AlchemyManager.progress.state.food_restored == 30, "Reload cannot bypass daily cap")
	before = AlchemyManager.save_collection()
	var path: String = AlchemyManager.save_path

	AlchemyManager.save_path = "user://missing-parent/stamina.json"
	check(
		not AlchemyManager.transform("stamina/save-failure", "rock").ok,
		"Failed save rejects transform"
	)
	check(AlchemyManager.save_collection() == before, "Failed save rolls back stamina and card")
	AlchemyManager.save_path = path
	check(AlchemyManager.farm_action("sleep").ok, "Sleep succeeds")
	check(AlchemyManager.progress.state.stamina == 100, "Sleep restores all stamina")
	check(AlchemyManager.progress.state.food_restored == 0, "Sleep resets food allowance")
	check(not AlchemyManager.eat("carrot").ok, "Full stamina cannot waste food")
	AlchemyManager.progress.state.stamina = 97
	check(AlchemyManager.eat("carrot").restored == 3, "Food only restores missing stamina")
	check(AlchemyManager.progress.state.food_restored == 3, "Cap counts actual recovery")
	var old := AlchemyManager.save_collection()

	old.progress.erase("stamina")
	check(not AlchemyManager.load_collection(old, false), "Incomplete current saves are rejected")

func check_crops() -> void:
	var point := Vector3(-0.875, 0.02, 1.125)
	var scene: String = SceneManager.current_scene.scene_file_path
	var id := AlchemyManager.farming.key(point, scene)

	AlchemyManager.farming.plots[id] = {
		"position": [point.x, point.y, point.z],
		"scene": scene,
		"seed": "carrot-seeds",
		"planted": AlchemyManager.progress.state.day,
		"crop": "crop/carrot/stamina"
	}
	check(AlchemyManager.farm_action("sleep").ok, "Grow first day")
	check(AlchemyManager.farm_action("sleep").ok, "Grow second day")
	AlchemyManager.progress.state.stamina = 0
	var before := AlchemyManager.save_collection()

	check(not AlchemyManager.harvest_crop(id, true).ok, "Harvest as card needs stamina")
	check(AlchemyManager.save_collection() == before, "Failed harvest keeps crop and seeds")
	check(AlchemyManager.eat("carrot").ok, "Food restores enough to transform")
	check(AlchemyManager.harvest_crop(id, true).ok, "Harvest card spends recovered stamina")
	check(AlchemyManager.progress.state.stamina == 0, "Harvest card uses same cost")
	await capture("stamina-exhausted")

func _physical_rock(node: Node) -> bool:
	return (
		node.item_id == "rock"
		and not node.is_queued_for_deletion()
		and AlchemyManager.ledger.objects[node.instance_id].state == "physical"
	)
