extends Button
signal chosen(index: int)
signal pinned(index: int, card_id: String)
signal cleared(index: int)
const Appearance = preload("res://Scripts/Inventory/CompactStyle.gd")
var index := 0
var entry: Dictionary = {}

func _ready() -> void:
	Appearance.button(self)
	toggle_mode = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pressed.connect(func(): chosen.emit(index))
	var number := Label.new()

	number.text = str((index + 1) % 10)
	number.position = Vector2(4, 0)
	number.add_theme_font_size_override("font_size", 11)
	number.add_theme_color_override("font_color", Color("624427"))
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(number)

	if entry.is_empty():
		return

	var picture := TextureRect.new()

	picture.texture = entry.texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.offset_left = 6
	picture.offset_right = -6
	picture.offset_top = 7
	picture.offset_bottom = -7
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	modulate.a = 1.0 if entry.quantity > 0 else 0.45
	var count := Label.new()

	count.text = str(entry.quantity)
	count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	count.offset_right = -4
	count.add_theme_font_size_override("font_size", 13)
	count.add_theme_color_override("font_color", Color("4a3524"))
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(count)

func _gui_input(event: InputEvent) -> void:
	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_RIGHT
	):
		accept_event()
		cleared.emit(index)

func _can_drop_data(_point: Vector2, data: Variant) -> bool:
	return HotbarUI.accepts(data)

func _drop_data(point: Vector2, data: Variant) -> void:
	if _can_drop_data(point, data):
		pinned.emit(index, data.card)
