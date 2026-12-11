extends Button
signal inspected(item_id: String)
signal equipped(item_id: String)
var collection_id := 0
var item_id := ""
var encountered := false
var unlocked := false
var quantity := 0
var picture: TextureRect

func _ready() -> void:
	custom_minimum_size = Vector2(54, 54)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()

		style.bg_color = Color("e5c995") if state == "normal" else Color("f8dfa5")
		style.border_color = Color("b8945e") if state == "normal" else Color("8b5832")
		style.set_border_width_all(1 if state == "normal" else 2)
		style.set_corner_radius_all(4)
		add_theme_stylebox_override(state, style)

	if encountered or unlocked:
		picture = TextureRect.new()
		picture.texture = AlchemyManager.sprite(item_id)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.offset_left = 5
		picture.offset_top = 5
		picture.offset_right = -5
		picture.offset_bottom = -5
		picture.modulate.a = 1.0 if unlocked else 0.5
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(picture)
	else:
		text = "?"
		add_theme_font_size_override("font_size", 25)
		add_theme_color_override("font_color", Color("947750"))

	if unlocked and quantity != 1:
		var count := Label.new()

		count.text = str(quantity)
		count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		count.offset_right = -4
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		count.add_theme_font_size_override("font_size", 15)
		count.add_theme_color_override("font_color", Color("fff9df"))
		count.add_theme_color_override("font_outline_color", Color("513b29"))
		count.add_theme_constant_override("outline_size", 4)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(count)

	tooltip_text = (
		(AlchemyManager.items[item_id].name + " · Add to deck") if encountered or unlocked else ""
	)

	if quantity > 0:
		tooltip_text += " · Drag to hotbar"

	mouse_entered.connect(func(): inspected.emit(item_id))
	focus_entered.connect(func(): inspected.emit(item_id))
	pressed.connect(func(): inspected.emit(item_id))

func _gui_input(event: InputEvent) -> void:
	if (
		event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_RIGHT
	):
		accept_event()
		equipped.emit(item_id)

func _get_drag_data(_point: Vector2) -> Variant:
	if quantity <= 0:
		return null

	var image := TextureRect.new()

	image.texture = AlchemyManager.sprite(item_id)
	image.custom_minimum_size = Vector2(44, 44)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	set_drag_preview(image)

	return {"collection": collection_id, "card": AlchemyManager.card_for_item(item_id).id}
