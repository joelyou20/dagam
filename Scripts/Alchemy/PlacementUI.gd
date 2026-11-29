extends UIBase
var object_id := ""
var ghost: Sprite3D
var point := Vector3.ZERO
var valid := false
var hint: Label

func _ready() -> void:
	super._ready()
	hint = Label.new()
	hint.text = "Choose nearby ground · Click to place · Esc to cancel"
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_constant_override("outline_size", 4)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_left = -320
	hint.offset_right = 320
	hint.offset_top = -60
	hint.offset_bottom = -20
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)

func begin(id: String) -> void:
	if not AlchemyManager.ledger.objects.has(id) or HexManager.is_battle_open():
		return

	MenuManager.hide_menu(true)
	object_id = id
	var form: Dictionary = AlchemyManager.forms[AlchemyManager.ledger.objects[id].form]

	ghost = Sprite3D.new()
	ghost.texture = AlchemyManager.sprite(form.id)
	ghost.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ghost.pixel_size = float(form.height) / ghost.texture.get_height()
	ghost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	get_tree().root.add_child(ghost)
	show_ui()

func _process(_delta: float) -> void:
	if not visible or not is_instance_valid(ghost):
		return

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

	if not hit.is_empty() and hit.normal.y > 0.8:
		point = hit.position + Vector3(0, 0.02, 0)
		valid = AlchemyManager.valid_placement(
			object_id, point, SceneManager.current_scene.scene_file_path
		)
		var used := ghost.texture.get_image().get_used_rect()

		ghost.global_position = (
			point
			+ Vector3(0, (used.end.y - ghost.texture.get_height() * 0.5) * ghost.pixel_size, 0)
		)

	ghost.modulate = Color(0.6, 1, 0.7, 0.7) if valid else Color(1, 0.35, 0.35, 0.5)

func _unhandled_input(event: InputEvent) -> void:
	if (
		visible
		and event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and event.pressed
	):
		if valid:
			var result := AlchemyManager.materialize(
				object_id, point, SceneManager.current_scene.scene_file_path
			)

			if result.ok:
				hide_ui()
			else:
				hint.text = result.message

		get_viewport().set_input_as_handled()
	else:
		super._unhandled_input(event)

func hide_ui() -> void:
	if is_instance_valid(ghost):
		ghost.queue_free()

	super.hide_ui()
