extends RefCounted
var modal: Window
var card_picker: Control

func has_window() -> bool:
	return is_instance_valid(modal)

func open_window(
	parent: Node, close_requested: Callable, title_text: String, size := Vector2i(780, 620)
) -> VBoxContainer:
	modal = Window.new()
	modal.title = title_text
	modal.size = size
	modal.min_size = Vector2i(440, 300)
	parent.add_child(modal)
	modal.close_requested.connect(close_requested)
	var margin := MarginContainer.new()

	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	for edge in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 16)

	modal.add_child(margin)
	var box := VBoxContainer.new()

	margin.add_child(box)
	var heading := Label.new()

	heading.text = title_text
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.custom_minimum_size.x = 160
	box.add_child(heading)

	heading.add_theme_font_size_override("font_size", 22)
	modal.popup_centered()

	return box

func open_picker(
	overlay: Control,
	title_text: String,
	options: Array,
	inspect: Callable,
	dismiss_inspection: Callable,
	close_requested: Callable
) -> Control:
	card_picker = preload("res://Scripts/Battle/BattleCardPicker.gd").new()
	overlay.add_child(card_picker)
	card_picker.configure(title_text, options)
	card_picker.inspect_requested.connect(inspect)
	card_picker.inspection_dismissed.connect(dismiss_inspection)
	card_picker.dismissed.connect(close_requested)

	return card_picker

func close() -> void:
	if is_instance_valid(card_picker):
		card_picker.hide()
		card_picker.queue_free()
		card_picker = null

	if is_instance_valid(modal):
		modal.queue_free()
		modal = null
