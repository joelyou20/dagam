extends UIBase
class_name DialogUI

@onready var dialog_box: Panel = $Panel
@onready var portrait: TextureRect = $Panel/Portrait
@onready var name_container: MarginContainer = $Panel/NameContainer
@onready var dialog_container: MarginContainer = $Panel/DialogContainer
@onready var dialog_text: Label = $Panel/DialogContainer/DialogText
@onready var name_text: Label = $Panel/NameContainer/NameText
@onready var options_container: VBoxContainer = $Panel/DialogOptionsBox/DialogOptionsContainer
@onready var dialog_options_box: Panel = $Panel/DialogOptionsBox

signal dialog_finished
signal option_selected(npc_id: String, option: DialogOption)

var dialog_lines: Array = []
var current_index: int = 0
var char_index: int = 0
var is_typing: bool = false
var current_text: String = ""
var _npc_id: String = ""
var _portraits: DialogPortraits
var _line_expressions: Array[StringName] = []

var typewriter_timer: Timer = Timer.new()

func _ready():
	super._ready()
	typewriter_timer.wait_time = 0.03
	typewriter_timer.one_shot = false
	typewriter_timer.timeout.connect(_on_typewriter_tick)
	add_child(typewriter_timer)
	get_viewport().size_changed.connect(_resize_dialog)
	_resize_dialog()

func show_dialog(
	id: String,
	lines: Array,
	dialog_name: String = "",
	options: Array[DialogOption] = [],
	portraits: DialogPortraits = null,
	line_expressions: Array[StringName] = []
) -> void:
	if lines.size() == 0:
		return

	_npc_id = id
	_portraits = portraits
	_line_expressions = line_expressions
	dialog_lines = lines
	current_index = 0
	_set_name(dialog_name)
	_setup_options(_npc_id, options)
	dialog_options_box.visible = false
	show_ui()
	_start_typing(dialog_lines[current_index])

func advance() -> void:
	_fast_forward_or_next()

func _fast_forward_or_next():
	if is_typing:
		typewriter_timer.stop()
		dialog_text.text = current_text
		is_typing = false
	else:
		current_index += 1
		if current_index < dialog_lines.size():
			_start_typing(dialog_lines[current_index])
		elif options_container.get_child_count() > 0:
			dialog_options_box.visible = true
		else:
			dialog_finished.emit()

func _start_typing(text: String):
	_update_portrait()
	dialog_text.text = ""
	char_index = 0
	current_text = text
	is_typing = not text.is_empty()

	if is_typing:
		typewriter_timer.start()
	else:
		typewriter_timer.stop()

func _set_name(value: String):
	name_text.text = value

func _setup_options(npc_id: String, options: Array[DialogOption]) -> void:
	options_container.theme = null  # Prevent inherited styling from interfering

	for child in options_container.get_children():
		options_container.remove_child(child)
		child.queue_free()

	for option in options:
		var button := Button.new()
		button.text = option.text
		button.add_theme_font_size_override("font_size", 20)
		button.custom_minimum_size.y = 36
		button.focus_mode = Control.FOCUS_NONE
		button.flat = true
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT

		# Theme overrides
		button.add_theme_color_override("font_color", Color.BLACK)
		button.add_theme_color_override("font_hover_color", Color(0.0, 0.0, 0.4))
		button.add_theme_color_override("font_pressed_color", Color(0.0, 0.0, 0.2))
		button.add_theme_color_override("font_focus_color", Color(0.0, 0.0, 0.4))

		var transparent := StyleBoxFlat.new()
		transparent.bg_color = Color(0, 0, 0, 0)
		transparent.set_border_width_all(0)

		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(state, transparent)

		button.pressed.connect(func(): _on_option_selected(npc_id, option))
		options_container.add_child(button)

func _on_option_selected(npc_id: String, option: DialogOption):
	dialog_options_box.visible = false
	option_selected.emit(npc_id, option)

func _on_typewriter_tick():
	if char_index < current_text.length():
		dialog_text.text += current_text[char_index]
		char_index += 1
	if char_index >= current_text.length():
		typewriter_timer.stop()
		is_typing = false

func _input(event: InputEvent) -> void:
	if not visible or dialog_options_box.visible:
		return

	if event.is_action_pressed("ui_accept") or event.is_action_pressed("Interact"):
		get_viewport().set_input_as_handled()
		InteractionHandler.consume_interaction_press()
		advance()

func is_dialog_active() -> bool:
	return visible and (is_typing or current_index < dialog_lines.size() - 1)

func _resize_dialog() -> void:
	var screen := get_viewport().get_visible_rect().size
	var width := minf(1040, screen.x - 48)
	var height := minf(220, screen.y - 80)

	dialog_box.position = Vector2((screen.x - width) * 0.5, screen.y - height - 24)
	dialog_box.size = Vector2(width, height)
	dialog_options_box.position = Vector2(width * 0.35, -190)
	dialog_options_box.size = Vector2(width * 0.65, 174)

	_layout_portrait()

func _update_portrait() -> void:
	portrait.texture = null if _portraits == null else _portraits.for_line(
		current_index, _line_expressions
	)
	_layout_portrait()

func _layout_portrait() -> void:
	var edge := minf(180.0, minf(dialog_box.size.y - 32.0, dialog_box.size.x * 0.28))

	portrait.visible = portrait.texture != null and edge > 0.0
	portrait.size = Vector2.ONE * maxf(0.0, edge)
	portrait.position = Vector2(16.0, (dialog_box.size.y - portrait.size.y) * 0.5)
	var text_left := 28.0 + edge if portrait.visible else 28.0

	name_container.offset_left = text_left
	dialog_container.offset_left = text_left
