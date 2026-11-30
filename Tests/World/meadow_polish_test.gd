extends Node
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

func pause(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return

	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://" + name + ".png")

func run() -> void:
	AlchemyManager.save_path = "user://meadow-polish.json"
	AlchemyManager.load_collection({}, false)
	InventoryManager.load_inventory({})
	world = load("res://Scenes/TerrainTest.tscn").instantiate()
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await pause(0.5)
	player = PlayerManager.get_player_node()
	check(WorldGrid.CELL_SIZE == 0.25, "World uses quarter-unit cells")
	check(WorldGrid.footprint("oak") == Vector2i(3, 3), "Trees reserve nine cells")
	var area = SceneManager.current_scene

	check(
		area.get_node("Island").mesh.size == Vector3(6, 0.25, 5),
		"Terrain and collision use smaller layout"
	)
	var crate_aligned := false

	for object in AlchemyManager.ledger.objects.values():
		if object.item == "crate":
			crate_aligned = WorldGrid.aligned(WorldGrid.position_of(object.position))

	check(crate_aligned, "Crate and collider use a grid anchor")
	check(
		area.get_node("SouthBoundary").position.z == 2.5,
		"Boundary protects the map edge without consuming the last row"
	)
	check(area.has_node("Scenery/Pond"), "Meadow has a real water mesh")
	check(area.get_node("WorldEnvironment").environment.sky != null, "Skybox is installed")
	check(area.get_node("Homestead").hud.text.is_empty(), "World HUD has no tutorial prose")
	var sprite: AnimatedSprite3D = player.get_node("Sprite")

	for action in ["carry", "tired", "drop", "wave"]:
		for facing in ["down", "left", "right", "up"]:
			check(
				sprite.sprite_frames.get_frame_count(action + "_" + facing) == 4,
				"Directional action frames exist"
			)

	check(
		get_viewport().get_camera_3d().projection == Camera3D.PROJECTION_ORTHOGONAL,
		"World uses an orthographic pixel-art view"
	)
	check(
		AlchemyManager.sprite("oak").atlas.get_size() == Vector2(256, 384),
		"Props use the compiled pixel sprite sheet"
	)

	for item in get_tree().get_nodes_in_group("alchemy_item"):
		check(
			item.visual.texture != null and item.visual.get_child_count() == 0,
			"Collectibles remain sprites, not rendered models"
		)

	await check_movement()
	await check_placement()
	await check_dialogue()
	await check_recovery()
	MenuManager.hide_menu(true)
	world.queue_free()
	await pause(0.2)
	print("Meadow polish checks passed: ", checks)
	get_tree().quit()

func check_movement() -> void:
	var start := player.global_position

	Input.action_press("ui_right")
	await pause(0.15)
	Input.action_release("ui_right")
	check(
		player.global_position.distance_to(start) < 0.02,
		"Arrow navigation does not move world character"
	)
	Input.action_press("move_right")
	await pause(0.18)
	Input.action_release("move_right")
	await pause(0.2)
	check(player.global_position.x > start.x + 0.1, "WASD action moves character")
	var obstacle := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()

	shape.size = Vector3(0.1, 1, 1)
	collision.shape = shape
	obstacle.add_child(collision)
	obstacle.position = player.global_position + Vector3(0.17, 0, 0)
	world.add_child(obstacle)
	player.get_node("Movement").facing_direction = Vector2.UP
	player.get_node("Animation").update_motion(Vector3.ZERO, 0.1)
	Input.action_press("move_right")
	await pause(0.3)
	Input.action_release("move_right")
	check(player.get_node("Animation").facing == "right", "Blocked input still turns the character")
	check(
		player.get_node("Interact").last_input_vector == Vector3.RIGHT,
		"Blocked turning also updates interaction facing"
	)
	obstacle.queue_free()

func check_placement() -> void:
	check(AlchemyManager.take_physical("polish/carrot", "carrot").ok, "Prepare placeable item")
	MenuManager.set_menu(true, MenuTabs.Tab.INVENTORY)
	await pause(0.1)
	var bag = MenuManager.menu_ui.content_uis.Inventory
	var data := {
		"satchel": bag.get_instance_id(),
		"source": bag.model.order.find("item/carrot"),
		"key": "item/carrot"
	}

	check(
		bag._world_can_drop(Vector2.ZERO, data), "World drag is accepted without forbidden cursor"
	)
	check(
		not bag.model.entries["item/carrot"].description.contains("Physical item"),
		"Inventory has no physical-item filler"
	)
	bag._world_drop(bag.grid.get_global_rect().get_center(), data)
	check(
		bag.visible and not FarmUI.placement.visible,
		"Dropping back into inventory cancels world handoff"
	)
	bag.grid.get_child(data.source).force_drag(data, Control.new())
	bag._update_drag_handoff(0.1, Vector2(5, 5))
	check(bag.visible, "Brief drag remains cancellable")
	bag._update_drag_handoff(0.09, Vector2(5, 5))
	await pause(0.65)
	check(not bag.visible and FarmUI.placement.visible, "Fast drag hands off to placement")
	check(
		player.get_node("Sprite").animation.begins_with("carry_"),
		"Placement uses overhead carry pose"
	)
	check(player.get_node("Animation").held_item.visible, "Selected item appears in raised hands")
	await capture("meadow-carry")

	for pair in [
		[Vector3.RIGHT, "right"],
		[Vector3.LEFT, "left"],
		[Vector3.FORWARD, "up"],
		[Vector3.BACK, "down"]
	]:
		player.get_node("Animation").face_point(player.global_position + pair[0])
		player.get_node("Animation").update_motion(Vector3.ZERO, 0.016)
		check(
			player.get_node("Animation").facing == pair[1],
			"Placement faces the target cardinal direction"
		)

	FarmUI.placement.hide_ui()
	player.get_node("Animation").play_action("tired", 1)
	await pause(0.4)
	check(player.get_node("Sprite").animation.begins_with("tired_"), "Exhaustion pose is available")
	await capture("meadow-tired")

func check_dialogue() -> void:
	DialogManager.show_dialog_by_npc_id("CaptainRowan")
	player.get_node("Animation").play_action("wave", 0.65)
	await pause(0.3)
	var ui = DialogManager.dialog_ui

	ui._fast_forward_or_next()
	check(ui.dialog_text.get_theme_font_size("font_size") >= 22, "Dialogue has readable type size")
	check(
		ui.dialog_box.size.x <= get_viewport().get_visible_rect().size.x, "Dialogue fits viewport"
	)
	await capture("meadow-dialogue")
	ui.hide_ui()

func check_recovery() -> void:
	player.global_position = Vector3(0.125, 1.2, 0.625)
	player.velocity = Vector3.ZERO
	InteractionHandler.block("fall-regression")
	await pause(0.15)
	check(player.global_position.y < 1.15, "Modal UI does not suspend gravity")
	check(
		player.get_node("Sprite").animation.begins_with("drop_"), "Falling uses dropping animation"
	)
	InteractionHandler.unblock("fall-regression")
	await pause(0.5)
	player.global_position = Vector3(4, -3, 4)
	player.velocity = Vector3(2, -8, 2)
	await pause(0.5)
	check(
		player.is_on_floor() and player.global_position.y > 0,
		"Off-map fall recovers to safe ground"
	)
	check(
		absf(player.global_position.x) < 3 and absf(player.global_position.z) < 2.5,
		"Recovery stays inside meadow"
	)
	await capture("meadow-polished")
	var camera := Camera3D.new()

	world.add_child(camera)
	camera.global_position = Vector3(3.5, 4.5, 5.0)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	await pause(0.1)
	await capture("meadow-overview")
	camera.global_position = Vector3(2.0, 1.5, 1.8)
	camera.look_at(Vector3(2, 0, -0.125))
	await pause(0.15)
	await capture("meadow-water")
