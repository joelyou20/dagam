extends Node
var checks := 0
var world: Node
var bag: InventoryMenuUI
var potion: ItemResource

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
	await get_tree().process_frame

func number(code: int) -> void:
	var event := InputEventKey.new()

	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	HotbarUI._input(event)
	await frames()

func open_bag() -> void:
	if is_instance_valid(MenuManager.menu_ui):
		MenuManager.menu_ui.open_root(MenuTabs.Tab.INVENTORY)
	else:
		MenuManager.set_menu(true, MenuTabs.Tab.INVENTORY)

	bag = HotbarUI.inventory()
	await frames()

func run() -> void:
	AlchemyManager.save_path = "user://hotbar-grid-alchemy.json"
	AlchemyManager.load_collection({}, false)
	InventoryManager.load_inventory({})
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(1.2).timeout
	potion = load("res://Resources/Items/potion.tres")
	InventoryManager.add_item(potion, 7)
	AlchemyManager.take_physical("grid/carrot-1", "carrot")
	AlchemyManager.take_physical("grid/carrot-2", "carrot")
	await open_bag()
	check(
		HotbarUI.visible and HotbarUI.row.get_child_count() == 10,
		"Ten hotbar slots are visible below inventory"
	)
	await check_bindings()
	await check_drag_handoff()
	await check_grid_placement()
	await check_seeds_and_resources()
	await check_save()
	await check_grid_movement()
	PlacementUI.hide_ui()
	MenuManager.hide_menu(true)
	world.queue_free()
	await frames()
	print("Hotbar, drag handoff and world grid checks passed: ", checks)
	get_tree().quit()

func check_bindings() -> void:
	bag._hover(bag.model.order.find("seed/carrot"))
	await number(KEY_1)
	check(InventoryManager.hotbar[0] == "seed/carrot", "Hover + 1 pins seeds")
	check(bag.visible and not PlacementUI.visible, "Assigning does not activate the item")
	check(AlchemyManager.progress.state.seeds == 6, "Assignment never consumes seeds")
	var key: String = bag.model.entries.keys().filter(func(k): return k.begins_with("item/"))[0]
	var data := {"satchel": bag.get_instance_id(), "source": bag.model.order.find(key), "key": key}
	var slot: Button = HotbarUI.row.get_child(9)

	check(slot._can_drop_data(Vector2.ZERO, data), "Hotbar accepts a valid inventory drag")
	slot._drop_data(Vector2.ZERO, data)
	await frames()
	check(
		InventoryManager.hotbar[9] == "resource/" + potion.resource_path,
		"Drops pin a stable resource identity"
	)
	check(
		HotbarUI.resolve(InventoryManager.hotbar[9]).quantity == 7,
		"Hotbar aggregates multiple stacks"
	)
	bag._hover(bag.model.order.find("item/carrot"))
	await number(KEY_0)
	check(InventoryManager.hotbar[9] == "item/carrot", "Zero addresses the tenth slot")
	check(
		AlchemyManager.ledger.bag("carrot").size() == 2,
		"Pinning physical items does not duplicate them"
	)
	HotbarUI.pin(9, key)
	InventoryManager.remove_item(potion, 5)
	InventoryManager.add_item(load("res://Resources/Items/Equipment/sword.tres"))
	check(
		HotbarUI.resolve(InventoryManager.hotbar[9]).quantity == 2,
		"Reusing an inventory slot cannot change a hotbar binding"
	)
	var right := InputEventMouseButton.new()

	right.pressed = true
	right.button_index = MOUSE_BUTTON_RIGHT
	HotbarUI.row.get_child(9).gui_input.emit(right)
	await frames()
	check(InventoryManager.hotbar[9] == "", "Right-click clears only the binding")
	check(InventoryManager.has_item(potion), "Unassigning retains all items")
	HotbarUI.pin(9, "resource/" + potion.resource_path)
	await capture("hotbar-inventory")

func check_drag_handoff() -> void:
	var index: int = bag.model.order.find("item/carrot")
	var data := {"satchel": bag.get_instance_id(), "source": index, "key": "item/carrot"}

	bag.grid.get_child(index).force_drag(data, Control.new())
	bag._update_drag_handoff(0.06, Vector2(10, 10))
	check(bag.visible, "A brief drag outside does not close inventory")
	bag._update_drag_handoff(1.2, HotbarUI.panel.get_global_rect().get_center())
	check(
		bag.visible and bag.outside_time == 0,
		"Hovering hotbar is an assignment target, not a world drag"
	)
	bag._update_drag_handoff(0.06, Vector2(10, 10))
	bag._update_drag_handoff(0.1, bag.grid.get_global_rect().get_center())
	check(bag.outside_time == 0, "Returning to grid resets the handoff timer")
	bag._update_drag_handoff(0.10, Vector2(10, 10))
	bag._update_drag_handoff(0.09, Vector2(10, 10))
	await frames()
	check(not bag.visible and PlacementUI.visible, "Holding outside briefly hands off to placement")
	check(not get_viewport().gui_is_dragging(), "The GUI drag is ended cleanly")
	check(
		AlchemyManager.ledger.bag("carrot").size() == 2, "Handoff does not place or spend the item"
	)
	PlacementUI.set_process(false)
	PlacementUI.point = free_cell()
	PlacementUI.wait_release = true
	var click := InputEventMouseButton.new()

	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	PlacementUI._unhandled_input(click)
	check(
		AlchemyManager.ledger.bag("carrot").size() == 2,
		"Held drag release cannot accidentally place an item"
	)
	PlacementUI.set_process(true)
	PlacementUI.on_cancel()
	check(
		AlchemyManager.ledger.bag("carrot").size() == 2,
		"Cancelling the handoff preserves both objects"
	)

func free_cell(clear_approach := false) -> Vector3:
	var player = PlayerManager.get_player_node()

	var offsets: Array[Vector2i] = []

	for x in range(-3, 4):
		for z in range(-3, 4):
			offsets.append(Vector2i(x, z))

	offsets.sort_custom(func(a, b): return a.length_squared() < b.length_squared())

	for offset in offsets:
		var point := WorldGrid.snap(
			player.global_position + Vector3(offset.x, 0, offset.y) * WorldGrid.CELL_SIZE
		)

		point.y = 0.02

		if (
			WorldGrid.can_place(point)
			and (
				not clear_approach
				or WorldGrid.can_place(point + Vector3.RIGHT * WorldGrid.CELL_SIZE)
			)
		):
			return point

	return Vector3(INF, INF, INF)

func check_grid_placement() -> void:
	var player = PlayerManager.get_player_node()

	player.global_position = Vector3(-0.375, 0.15, 1.625)
	await frames()
	var point := free_cell()

	check(point.is_finite(), "A free nearby grid cell exists")
	check(WorldGrid.aligned(point), "Placement anchors share terrain cell centers")

	for size in [Vector2i.ONE, Vector2i(2, 2)]:
		var snapped := WorldGrid.snap(Vector3(-0.66, 0.02, 1.22), size)

		check(
			WorldGrid.snap(snapped, size) == snapped, "Snapping is stable for every footprint size"
		)
		check(
			WorldGrid.cells(snapped, size).size() == size.x * size.y,
			"Footprints reserve whole terrain cells"
		)

	var object: Dictionary = AlchemyManager.ledger.bag("carrot")[0]

	check(
		not (
			AlchemyManager
			. materialize(
				object.id,
				point + Vector3(0.04, 0.0, 0.0),
				SceneManager.current_scene.scene_file_path
			)
			. ok
		),
		"Server rejects free placement between cells"
	)
	HotbarUI.start_placement("item/carrot")

	if DisplayServer.get_name() != "headless":
		var mouse := InputEventMouseMotion.new()

		mouse.position = get_viewport().get_camera_3d().unproject_position(point)
		Input.parse_input_event(mouse)
		Input.warp_mouse(mouse.position)
		await get_tree().create_timer(0.1).timeout
		await frames()
		await capture("grid-placement-preview")

	PlacementUI.set_process(false)
	PlacementUI.point = point
	check(PlacementUI.confirm(), "Grid placement commits a physical item")
	PlacementUI.set_process(true)
	check(
		AlchemyManager.ledger.bag("carrot").size() == 1,
		"Placement consumes exactly one physical object"
	)
	check(
		WorldGrid.position_of(object.position) == point,
		"The stored object uses the same grid anchor"
	)
	check(not WorldGrid.can_place(point), "An occupied cell cannot accept a second item")
	await capture("grid-placement-result")

func check_seeds_and_resources() -> void:
	MenuManager.hide_menu(true)
	PlayerManager.get_player_node().global_position = Vector3(-0.625, 0.15, 1.625)
	await frames()
	var plant_point := free_cell()
	var scene: String = SceneManager.current_scene.scene_file_path
	var crop_key := AlchemyManager.farming.key(plant_point, scene)

	AlchemyManager.farming.plots[crop_key] = {
		"position": [plant_point.x, plant_point.y, plant_point.z], "scene": scene
	}
	HotbarUI.select(0)
	check(
		PlacementUI.visible and PlacementUI.mode == "seed",
		"Selecting a seed hotbar slot opens grid planting"
	)
	HotbarUI.select(9)
	check(not PlacementUI.visible, "Changing hotbar selection cancels the previous preview")
	HotbarUI.select(0)
	PlacementUI.set_process(false)
	PlacementUI.point = plant_point
	check(PlacementUI.confirm(), "Seed placement plants the selected prepared cell")
	PlacementUI.set_process(true)
	check(AlchemyManager.progress.state.seeds == 5, "Planting spends one seed")
	HotbarUI.select(9)
	PlayerManager.player.current_hp = 1
	var click := InputEventMouseButton.new()

	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	HotbarUI._unhandled_input(click)
	check(
		HotbarUI.resolve(InventoryManager.hotbar[9]).quantity == 1,
		"World use consumes one potion, not the binding"
	)
	check(
		HotbarUI.start_placement(InventoryManager.hotbar[9]),
		"Ordinary items can also enter placement"
	)
	PlacementUI.set_process(false)
	var point := free_cell()

	PlacementUI.point = point
	check(PlacementUI.confirm(), "An ordinary resource can be placed on a grid cell")
	PlacementUI.set_process(true)
	check(
		InventoryManager.world_items.size() == 1, "Placed resources are stored as world instances"
	)
	check(
		HotbarUI.resolve(InventoryManager.hotbar[9]).quantity == 0,
		"Depleted bindings stay visible with zero quantity"
	)
	var id: String = InventoryManager.world_items.keys()[0]

	check(InventoryManager.pick_up(id), "Placed resource can be picked back up")
	check(not InventoryManager.pick_up(id), "A world resource can be picked up only once")
	check(
		HotbarUI.resolve(InventoryManager.hotbar[9]).quantity == 1,
		"Refilling reactivates the same hotbar binding"
	)

func check_save() -> void:
	check(InventoryManager.drop_item(potion, free_cell()), "Place a resource before saving")
	var saved := InventoryManager.save_inventory()

	InventoryManager.load_inventory({})
	InventoryManager.load_inventory(JSON.parse_string(JSON.stringify(saved)))
	check(InventoryManager.save_inventory() == saved, "Hotbar and inventory survive JSON snapshots")
	GameStateManager.save_game_to_file("user://hotbar-grid-world.dat")
	InventoryManager.pin_hotbar(0, "")
	await GameStateManager.load_game_from_file("user://hotbar-grid-world.dat")
	await frames()
	check(InventoryManager.save_inventory() == saved, "Shared saves restore hotbar bindings")
	check(
		AlchemyManager.farming.plots.values().any(func(plot): return plot.has("planted")),
		"Grid crops survive shared saves"
	)
	check(InventoryManager.world_items.size() == 1, "Placed resources survive shared saves")
	var id: String = InventoryManager.world_items.keys()[0]

	check(InventoryManager.pick_up(id), "A loaded world resource returns to inventory exactly once")

func check_grid_movement() -> void:
	var player = PlayerManager.get_player_node()

	player.global_position = Vector3(0.125, 0.15, 1.625)
	await get_tree().create_timer(0.25).timeout
	HotbarUI.select(0)
	check(PlacementUI.visible, "Hold a placement preview")
	check(
		InteractionHandler.is_blocked() and InteractionHandler.is_movement_blocked(),
		"Placement freezes movement and interactions"
	)
	var held_position: Vector3 = player.global_position

	Input.action_press("move_right")
	await get_tree().create_timer(0.16).timeout
	Input.action_release("move_right")
	await get_tree().create_timer(0.25).timeout
	check(
		player.global_position.distance_to(held_position) < 0.005, "WASD cannot move while placing"
	)
	check(WorldGrid.aligned(player.global_position), "Placement keeps the player on the grid")
	check(
		is_zero_approx(player.velocity.x) and is_zero_approx(player.velocity.z),
		"Releasing movement finishes the step and stops"
	)
	check(PlacementUI.visible, "Blocked movement preserves the held preview")
	PlacementUI.hide_ui()
	var obstacle := free_cell(true)
	var start := obstacle + Vector3(WorldGrid.CELL_SIZE, 0, 0)

	check(not WorldGrid.occupied(start, Vector2i.ONE), "The blocked-step approach cell is clear")
	player.global_position = start + Vector3.UP * 0.13
	await get_tree().create_timer(0.25).timeout
	AlchemyManager.take_physical("grid/movement-rock", "rock")
	check(
		(
			AlchemyManager
			. materialize(
				"grid/movement-rock", obstacle, SceneManager.current_scene.scene_file_path
			)
			. ok
		),
		"Put a solid object in the next cell"
	)
	await frames()
	Input.action_press("move_left")
	await get_tree().create_timer(0.2).timeout
	Input.action_release("move_left")
	await get_tree().create_timer(0.15).timeout
	check(
		is_equal_approx(player.global_position.x, start.x),
		"A blocked step stays at its original cell center"
	)

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return

	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://" + name + ".png")
