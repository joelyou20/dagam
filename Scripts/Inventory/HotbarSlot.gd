extends "res://Scripts/Inventory/SatchelSlot.gd"
signal pinned(slot: int, key: String)
signal cleared(slot: int)

func _ready() -> void:
	super._ready()
	var number := Label.new()

	number.text = str((index + 1) % 10)
	number.position = Vector2(4, 0)
	number.add_theme_font_size_override("font_size", 11)
	number.add_theme_color_override("font_color", Color("624427"))
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(number)
	gui_input.connect(
		func(event):
			if (
				event is InputEventMouseButton
				and event.pressed
				and event.button_index == MOUSE_BUTTON_RIGHT
			):
				cleared.emit(index)
				accept_event()
	)

	if entry.get("quantity", 1) == 0:
		modulate = Color(1, 1, 1, 0.55)

func _can_drop_data(_point: Vector2, data: Variant) -> bool:
	return HotbarUI.accepts(data)

func _drop_data(point: Vector2, data: Variant) -> void:
	if _can_drop_data(point, data):
		pinned.emit(index, data.key)

func _get_drag_data(_point: Vector2) -> Variant:
	return null
