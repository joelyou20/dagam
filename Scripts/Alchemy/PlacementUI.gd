extends UIBase
var seed_item := "carrot-seeds"
var object_id := ""
var mode := "item"
var item: ItemResource
var size := Vector2i.ONE
var ghost_offset := 0.0
var ghost: Sprite3D
var marker: MeshInstance3D
var lattice: MeshInstance3D
var point := Vector3.ZERO
var valid := false
var wait_release := false
var hint: Label

func _ready() -> void:
	super._ready()
	hint = Label.new()
	hint.text = ""
	hint.add_theme_font_size_override("font_size", 18)
	hint.add_theme_constant_override("outline_size", 4)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -330
	hint.offset_right = 330
	hint.offset_top = -115
	hint.offset_bottom = -85
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)

func begin(id: String) -> void:
	if not AlchemyManager.ledger.objects.has(id) or HexManager.is_battle_open():
		return

	var object: Dictionary = AlchemyManager.ledger.objects[id]

	if not object.state in ["card", "bag"]:
		return

	hide_ui()
	object_id = id
	mode = "item"
	size = WorldGrid.footprint(object.item)
	_start(AlchemyManager.sprite(object.item), float(AlchemyManager.items[object.item].height))

func begin_entry(entry: Dictionary) -> void:
	if entry.get("quantity", 0) <= 0 or HexManager.is_battle_open():
		return

	if entry.get("tool") == "till":
		hide_ui()
		mode = "till"
		size = Vector2i.ONE
		_start(entry.texture, WorldGrid.CELL_SIZE * 0.8)

		return

	var seed := "carrot-seeds" if entry.kind == "seed" else str(entry.get("item_id", ""))

	if AlchemyManager.farming.crop_for_seed(seed) != null:
		hide_ui()
		mode = "seed"
		seed_item = seed
		size = Vector2i.ONE
		_start(AlchemyManager.sprite(seed), WorldGrid.CELL_SIZE * 0.8)

		return

	if entry.kind == "item":
		var objects: Array = entry.objects.filter(
			func(id): return AlchemyManager.ledger.objects.get(id, {}).get("state") == "bag"
		)

		if not objects.is_empty():
			begin(objects[0])

		return

	hide_ui()
	size = Vector2i.ONE
	mode = entry.kind
	item = entry.get("item")
	_start(
		AlchemyManager.sprite("carrot-seeds") if mode == "seed" else item.icon,
		WorldGrid.CELL_SIZE * 0.8
	)

func _start(texture: Texture2D, height: float) -> void:
	MenuManager.hide_menu(true)
	ghost = Sprite3D.new()
	ghost.texture = texture
	ghost.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ghost.pixel_size = height / maxi(1, texture.get_height()) if texture else 0.01

	if texture:
		var used := texture.get_image().get_used_rect()

		ghost.pixel_size = minf(
			ghost.pixel_size, size.x * WorldGrid.CELL_SIZE * 0.92 / maxi(1, used.size.x)
		)

	ghost_offset = 0.0

	if texture:
		var used := texture.get_image().get_used_rect()

		ghost_offset = (used.end.y - texture.get_height() * 0.5) * ghost.pixel_size

	ghost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().root.add_child(ghost)
	marker = MeshInstance3D.new()
	var plane := PlaneMesh.new()

	plane.size = Vector2(size) * WorldGrid.CELL_SIZE
	marker.mesh = plane
	marker.material_override = _material(Color(0.4, 1, 0.5, 0.35))
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().root.add_child(marker)
	lattice = MeshInstance3D.new()
	var lines := ImmediateMesh.new()

	lines.surface_begin(Mesh.PRIMITIVE_LINES)

	for index in range(-2, 4):
		var offset := index * WorldGrid.CELL_SIZE - WorldGrid.CELL_SIZE * 0.5

		lines.surface_add_vertex(Vector3(offset, 0, -WorldGrid.CELL_SIZE * 2.5))
		lines.surface_add_vertex(Vector3(offset, 0, WorldGrid.CELL_SIZE * 2.5))
		lines.surface_add_vertex(Vector3(-WorldGrid.CELL_SIZE * 2.5, 0, offset))
		lines.surface_add_vertex(Vector3(WorldGrid.CELL_SIZE * 2.5, 0, offset))

	lines.surface_end()
	lattice.mesh = lines
	lattice.material_override = _material(Color(1, 1, 0.8, 0.4))
	get_tree().root.add_child(lattice)
	wait_release = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	valid = false
	show_ui()

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()

	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.no_depth_test = false

	return material

func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(ghost):
		return

	if wait_release and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		wait_release = false

	var camera := get_viewport().get_camera_3d()

	if camera == null:
		return

	var mouse := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var ray := PhysicsRayQueryParameters3D.create(
		origin, origin + camera.project_ray_normal(mouse) * 100, 1
	)
	var player = PlayerManager.get_player_node()

	ray.exclude = [player.get_rid()]
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)

	valid = false

	if not hit.is_empty():
		point = WorldGrid.snap(hit.position + Vector3.UP * WorldGrid.SURFACE_OFFSET, size)
		player.get_node("Animation").face_point(point)
		valid = _valid_point()
		ghost.global_position = point + Vector3.UP * ghost_offset

		marker.global_position = point
		lattice.global_position = WorldGrid.snap(point) + Vector3.UP * 0.002

	ghost.modulate = Color(0.7, 1, 0.7, 0.7) if valid else Color(1, 0.4, 0.4, 0.6)
	marker.material_override.albedo_color = (
		Color(0.3, 1, 0.4, 0.3) if valid else Color(1, 0.2, 0.2, 0.3)
	)

func _valid_point() -> bool:
	var scene: String = SceneManager.current_scene.scene_file_path

	if mode == "till":
		return AlchemyManager.farming.can_till(point, scene, AlchemyManager)

	if mode == "seed":
		return AlchemyManager.farming.can_plant(point, scene, seed_item, AlchemyManager)

	if mode == "item":
		return AlchemyManager.valid_placement(object_id, point, scene)

	return WorldGrid.can_place(point) and item != null and InventoryManager.has_item(item)

func confirm() -> bool:
	PlayerManager.get_player_node().get_node("Animation").face_point(point)

	if not _valid_point():
		return false

	var success := false

	if mode == "item":
		success = (
			AlchemyManager
			. materialize(object_id, point, SceneManager.current_scene.scene_file_path)
			. ok
		)
	elif mode == "seed":
		success = AlchemyManager.transact(_plant).ok
	elif mode == "till":
		success = AlchemyManager.transact(_till).ok

	else:
		success = InventoryManager.drop_item(item, point)

	if success and mode != "till":
		hide_ui()

	return success

func _unhandled_input(event: InputEvent) -> void:
	if (
		visible
		and event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and event.pressed
	):
		if not wait_release:
			confirm()

		get_viewport().set_input_as_handled()
	else:
		super._unhandled_input(event)

func hide_ui() -> void:
	for node in [ghost, marker, lattice]:
		if is_instance_valid(node):
			node.queue_free()

	ghost = null
	marker = null
	lattice = null
	super.hide_ui()

func _plant() -> Dictionary:
	return AlchemyManager.farming.plant(
		point, SceneManager.current_scene.scene_file_path, seed_item, AlchemyManager
	)

func _till() -> Dictionary:
	return AlchemyManager.farming.till(
		point, SceneManager.current_scene.scene_file_path, AlchemyManager
	)
