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

func eat_carrot() -> Dictionary:
	var carrot: CardResource = AlchemyManager.catalog.source_card("carrot")

	return PlayerManager.consume_food(carrot)

func run() -> void:
	AlchemyManager.save_path = "user://stamina-test.json"
	check(AlchemyManager.load_collection({}, false), "Fresh collection loads")
	check(AlchemyManager.blank_cards.grant(BlankCardInventory.basic(), 20), "Stock fixture blanks")
	check(PlayerManager.player.stamina == 100, "Fresh stamina is full")
	check(PlayerManager.player.food_restored == 0, "Food allowance starts unused")
	world = load("res://Scenes/Root.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(0.4)
	await check_gestures()
	await check_food_and_saves()
	print("Stamina checks passed: ", checks)
	get_tree().quit()

func check_gestures() -> void:
	var player = PlayerManager.get_player_node()
	var interaction = player.get_node("Interact")
	var items := get_tree().get_nodes_in_group("alchemy_item")
	var item = items.filter(func(node): return node.item_id == "rock")[0]
	var id: String = item.instance_id

	player.global_position = item.global_position + Vector2(0, 32)
	interaction.last_input_vector = Vector2.UP
	await pause(0.3)
	check(interaction.current_target == item, "World item is selected for interaction")
	var inscribe_key := InputEventKey.new()
	var interact_key := InputEventKey.new()

	inscribe_key.physical_keycode = KEY_Q
	interact_key.physical_keycode = KEY_E
	check(InputMap.event_is_action(inscribe_key, "Inscribe"), "Q is mapped to Inscription")
	check(InputMap.event_is_action(interact_key, "Interact"), "E is mapped to Interact")
	Input.action_press("Interact")
	await pause(1.0)
	Input.action_release("Interact")
	await pause(0.2)
	check(
		AlchemyManager.world_objects.records[id].state == "physical",
		"Holding Interact leaves the source physical"
	)
	check(AlchemyManager.quantity("IT-001") == 0, "Holding Interact does not inscribe an object")
	check(PlayerManager.player.stamina == 100, "Interacting with a source spends no stamina")
	# Reload the initial world to exercise the same source with a hold.
	check(AlchemyManager.load_collection({}, false), "Reset gesture fixture")
	check(AlchemyManager.blank_cards.grant(BlankCardInventory.basic(), 20), "Stock fixture blanks")
	await pause(0.3)
	items = get_tree().get_nodes_in_group("alchemy_item")
	item = items.filter(func(node): return node.instance_id == id)[0]
	var original: Vector2 = item.global_position

	Input.action_press("Inscribe")
	await pause(0.42)
	check(item.progress_ring.progress > 0.3, "Hold advances circular progress")
	check(item.global_position == original, "Shake does not move world-grid anchor")
	check(item.visual.position != item.resting_position, "Holding shakes the visible item")
	await capture("stamina-charge")
	Input.action_release("Inscribe")
	await pause(0.15)
	check(item.visual.position == item.resting_position, "Interrupted hold resets shake")
	check(AlchemyManager.quantity("IT-001") == 0, "Interrupted hold does not grant a card")
	check(PlayerManager.player.stamina == 100, "Interrupted hold is free")
	Input.action_press("Inscribe")
	await pause(1.0)
	Input.action_release("Inscribe")
	await pause(0.45)
	check(
		AlchemyManager.world_objects.records[id].state == "physical",
		"Full hold keeps source physical"
	)
	check(
		AlchemyManager.world_objects.records[id].inscribed,
		"Full hold records successful inscription"
	)
	check(AlchemyManager.quantity("IT-001") == 1, "Full hold grants one independent card")
	check(PlayerManager.player.stamina == 90, "Full hold spends exactly ten")

func check_food_and_saves() -> void:
	for index in range(9):
		check(
			AlchemyManager.inscribe("stamina/rock/" + str(index), "rock").ok,
			"Spend remaining stamina"
		)

	check(PlayerManager.player.stamina == 0, "Stamina reaches zero")
	var before := AlchemyManager.save_collection()

	check(
		not AlchemyManager.inscribe("stamina/blocked", "rock").ok, "Exhaustion blocks inscription"
	)
	check(AlchemyManager.save_collection() == before, "Blocked inscription changes nothing")

	var player = PlayerManager.get_player_node()

	await pause(0.3)
	var sources := get_tree().get_nodes_in_group("alchemy_item")
	var source = sources.filter(_physical_rock)[0]

	var source_id: String = source.instance_id

	player.global_position = source.global_position + Vector2(0, 32)
	player.get_node("Interact").last_input_vector = Vector2.UP
	await pause(0.25)
	Input.action_press("Inscribe")
	await pause(0.4)
	Input.action_release("Inscribe")
	await pause(0.1)
	check(
		player.get_node("Sprite").animation.begins_with("tired_"),
		"Exhausted hold shows tired animation"
	)
	check(
		AlchemyManager.world_objects.records[source_id].state == "physical",
		"Exhausted hold keeps physical object"
	)
	check(PlayerManager.player.stamina == 0, "Exhausted hold never overspends")

	AlchemyManager.grant_cards_for_object("carrot", 5)
	HotbarUI.pin(0, "IT-002")
	HotbarUI.select(0)
	check(HotbarUI.use_facing(player), "Held food restores stamina without an inventory menu")
	check(PlayerManager.player.stamina == 10, "Eating a carrot card restores stamina")
	check(AlchemyManager.quantity("IT-002") == 4, "Eating removes one card")
	await capture("stamina-food")
	HotbarUI.select(0)

	for index in range(2):
		check(eat_carrot().ok, "Carrot restores stamina")

	check(PlayerManager.player.stamina == 30, "Three carrots restore thirty")
	check(PlayerManager.player.food_restored == 30, "Daily recovery is tracked")
	before = AlchemyManager.save_collection()
	check(not eat_carrot().ok, "Daily food cap blocks more recovery")
	check(AlchemyManager.save_collection() == before, "Rejected food is not consumed")
	check(
		AlchemyManager.load_collection(JSON.parse_string(JSON.stringify(before)), false),
		"Stamina survives JSON save"
	)
	check(PlayerManager.player.food_restored == 30, "Reload cannot bypass daily cap")
	before = AlchemyManager.save_collection()
	var path: String = AlchemyManager.save_path

	AlchemyManager.save_path = "user://missing-parent/stamina.json"
	check(
		not AlchemyManager.inscribe("stamina/save-failure", "rock").ok,
		"Failed save rejects inscription"
	)
	check(AlchemyManager.save_collection() == before, "Failed save rolls back stamina and card")
	AlchemyManager.save_path = path
	check(PlayerManager.rest().ok, "Sleep succeeds")
	check(PlayerManager.player.stamina == 100, "Sleep restores all stamina")
	check(PlayerManager.player.food_restored == 0, "Sleep resets food allowance")
	check(not eat_carrot().ok, "Full stamina cannot waste food")
	PlayerManager.player.stamina = 97
	check(eat_carrot().restored == 3, "Food only restores missing stamina")
	check(PlayerManager.player.food_restored == 3, "Cap counts actual recovery")
	var old := AlchemyManager.save_collection()

	old.progress.erase("stamina")
	check(not AlchemyManager.load_collection(old, false), "Incomplete current saves are rejected")

func _physical_rock(node: Node) -> bool:
	return (
		node.item_id == "rock"
		and not node.is_queued_for_deletion()
		and AlchemyManager.world_objects.records[node.instance_id].state == "physical"
	)
