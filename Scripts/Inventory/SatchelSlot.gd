extends Button
signal chosen(index: int)
signal hovered(index: int)
signal moved(source: int, destination: int, key: String)
var index := 0
var bag_id := 0
var entry: Dictionary = {}

func _ready() -> void:
	custom_minimum_size = Vector2(54, 54)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggle_mode = true
	clip_contents = true
	pressed.connect(func(): chosen.emit(index))
	mouse_entered.connect(func(): hovered.emit(index))
	focus_entered.connect(func(): hovered.emit(index))

	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var box := StyleBoxFlat.new()

		box.bg_color = Color("e5c995") if state == "normal" else Color("f8dfa5")
		box.border_color = Color("b8945e") if state == "normal" else Color("8b5832")
		box.set_border_width_all(1 if state == "normal" else 2)
		box.set_corner_radius_all(4)
		add_theme_stylebox_override(state, box)

	if entry.is_empty():
		return

	if entry.texture != null:
		var picture := TextureRect.new()

		picture.texture = entry.texture
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.offset_left = 6
		picture.offset_top = 5
		picture.offset_right = -6
		picture.offset_bottom = -7
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(picture)

	if entry.quantity != 1:
		var count := Label.new()

		count.text = str(entry.quantity)
		count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		count.offset_right = -4
		count.offset_bottom = -1
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		count.add_theme_color_override("font_color", Color("fff9df"))
		count.add_theme_color_override("font_outline_color", Color("513b29"))
		count.add_theme_constant_override("outline_size", 4)
		count.add_theme_font_size_override("font_size", 16)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(count)

func _draw() -> void:
	if entry.get("kind") != "seed":
		return

	var center := size * 0.5

	draw_style_box(_packet(), Rect2(center - Vector2(14, 18), Vector2(28, 34)))
	draw_line(center + Vector2(-12, -11), center + Vector2(12, -11), Color("7f5939"), 2)
	_seed_ellipse(center + Vector2(-4, 3), Vector2(4, 7), Color("9e6834"))
	_seed_ellipse(center + Vector2(5, -1), Vector2(3, 6), Color("c28c49"))

func _packet() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()

	box.bg_color = Color("f6e7bc")
	box.border_color = Color("8d683e")
	box.set_border_width_all(2)
	box.set_corner_radius_all(3)

	return box

func _seed_ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var points := PackedVector2Array()

	for step in range(20):
		points.append(center + Vector2(cos(step * TAU / 20), sin(step * TAU / 20)) * radius)

	draw_colored_polygon(points, color)

func _get_drag_data(_at: Vector2) -> Variant:
	if entry.is_empty():
		return null

	chosen.emit(index)
	var preview := Label.new()

	preview.text = "%s ×%d" % [entry.name, entry.quantity]
	preview.add_theme_color_override("font_color", Color("fff3d6"))
	preview.add_theme_color_override("font_outline_color", Color("392b20"))
	preview.add_theme_constant_override("outline_size", 5)
	set_drag_preview(preview)

	return {"satchel": bag_id, "source": index, "key": entry.key}

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return (
		data is Dictionary
		and data.get("satchel") == bag_id
		and data.get("source") is int
		and data.get("key") is String
		and data.get("source") != index
	)

func _drop_data(_at: Vector2, data: Variant) -> void:
	if _can_drop_data(_at, data):
		moved.emit(data.source, index, data.key)
