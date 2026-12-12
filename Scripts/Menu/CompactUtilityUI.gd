extends UIBase
const Appearance = preload("res://Scripts/UI/PaperMenuStyle.gd")
const Layout = preload("res://Scripts/Menu/CompactLayout.gd")
const Navigation = preload("res://Scripts/Menu/CompactNavigation.gd")
@export var page_kind := "Quests"
var root: Control
var panel: PanelContainer
var scroll: ScrollContainer
var navigation: HBoxContainer
var content: VBoxContainer
var message: Label
var _overwrite_dialog: ConfirmationDialog
var _new_game_dialog: ConfirmationDialog
var _slot_to_overwrite := 0
var _changing_game := false

func _ready() -> void:
	super._ready()
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var shade := ColorRect.new()

	shade.color = Color(0.03, 0.04, 0.03, 0.22)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(_outside_input)
	root.add_child(shade)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Appearance.paper())
	root.add_child(panel)
	var layout := VBoxContainer.new()

	layout.add_theme_constant_override("separation", 14)
	panel.add_child(layout)
	var header := HBoxContainer.new()

	layout.add_child(header)
	var title := Label.new()

	title.text = page_kind
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", Color("4a3526"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()

	Appearance.button(close)
	close.text = "×"
	close.pressed.connect(hide_ui)
	header.add_child(close)
	scroll = ScrollContainer.new()

	scroll.name = "ContentScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)
	message = Label.new()
	message.add_theme_color_override("font_color", Color("654b34"))
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.hide()
	layout.add_child(message)

	if page_kind == "Settings":
		_overwrite_dialog = ConfirmationDialog.new()
		_overwrite_dialog.title = "Overwrite save?"
		_overwrite_dialog.ok_button_text = "Overwrite"
		_overwrite_dialog.confirmed.connect(_confirm_overwrite)
		add_child(_overwrite_dialog)
		_new_game_dialog = ConfirmationDialog.new()
		_new_game_dialog.title = "Start a new game?"
		_new_game_dialog.dialog_text = "Unsaved progress will be lost. Your save slots will be kept."
		_new_game_dialog.ok_button_text = "New Game"
		_new_game_dialog.confirmed.connect(_start_new_game)
		add_child(_new_game_dialog)

	navigation = Navigation.new()
	navigation.selected = page_kind
	root.add_child(navigation)
	get_viewport().size_changed.connect(_resize)

func show_ui() -> void:
	refresh()
	super.show_ui()

func refresh() -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()

	message.hide()

	if page_kind == "Settings":
		_show_slots()
	else:
		var found := false
		var tracked := QuestManager.tracked_quest()

		for id in QuestManager.active_quests:
			if id in QuestManager.completed_quests:
				continue

			var quest: QuestResource = QuestManager.active_quests[id]

			_text(quest.title, true)
			var caption := "Tracking" if tracked == quest else "Track"
			var tracking_button := _settings_button(content, caption, _track_quest.bind(id))

			tracking_button.disabled = tracked == quest
			_text(quest.description)

			for objective in quest.objectives:
				_text(
					("✓ " if objective.validate_task() else "○ ") + objective.display_description()
				)

			found = true

		if not found:
			_text("No active quests.")

		if not QuestManager.completed_quests.is_empty():
			_text("Completed", true)

			for id in QuestManager.completed_quests:
				var quest = QuestManager.get_quest_by_id(id)

				_text("✓ " + (quest.title if quest != null else str(id).capitalize()))

	_resize()

func _track_quest(id: String) -> void:
	QuestManager.track_quest(id)
	refresh()

func _text(value: String, heading := false) -> void:
	var label := Label.new()

	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 19 if heading else 16)
	label.add_theme_color_override("font_color", Color("4a3526"))
	content.add_child(label)

func _show_slots() -> void:
	_text("Save Slots", true)

	for slot in range(1, GameStateManager.SLOT_COUNT + 1):
		var details := GameStateManager.slot_details(slot)
		var row := HBoxContainer.new()
		var label := Label.new()

		row.name = "Slot%d" % slot
		content.add_child(row)
		label.text = "Slot %d · %s" % [slot, _slot_description(details)]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.add_theme_color_override("font_color", Color("4a3526"))
		row.add_child(label)
		_settings_button(row, "Save", _request_save.bind(slot)).disabled = _changing_game
		_settings_button(row, "Load", _load_slot.bind(slot)).disabled = (
			_changing_game or not details.get("readable", false)
		)

	_settings_button(content, "New Game", _confirm_new_game).disabled = _changing_game
	_settings_button(content, "Quit", get_tree().quit)

func _slot_description(details: Dictionary) -> String:
	if not details.occupied:
		return "Empty"

	if not details.readable:
		return "Unreadable"

	return "Day %d · %s" % [details.day, details.location]

func _settings_button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()

	Appearance.button(button)
	button.name = caption
	button.text = caption
	button.pressed.connect(action)
	parent.add_child(button)

	return button

func _request_save(slot: int) -> void:
	if _changing_game:
		return

	if GameStateManager.slot_details(slot).occupied:
		_slot_to_overwrite = slot
		_overwrite_dialog.dialog_text = "Replace the saved game in Slot %d?" % slot
		_overwrite_dialog.popup_centered()
	else:
		_save_slot(slot)

func _confirm_overwrite() -> void:
	_save_slot(_slot_to_overwrite)

func on_cancel() -> bool:
	for dialog in [_overwrite_dialog, _new_game_dialog]:
		if is_instance_valid(dialog) and dialog.visible:
			dialog.hide()

			return true

	return super.on_cancel()

func _save_slot(slot: int) -> void:
	var saved := GameStateManager.save_game_to_slot(slot)

	refresh()
	message.text = "Saved to Slot %d." % slot if saved else GameStateManager.last_error
	message.show()

func _load_slot(slot: int) -> void:
	await _change_game(GameStateManager.load_game_from_slot.bind(slot), "Loading Slot %d…" % slot)

func _confirm_new_game() -> void:
	if not _changing_game:
		_new_game_dialog.popup_centered()

func _start_new_game() -> void:
	await _change_game(GameStateManager.start_new_game, "Starting a new game…")

func _change_game(action: Callable, pending_message: String) -> void:
	if _changing_game:
		return

	_changing_game = true
	refresh()
	message.text = pending_message
	message.show()
	var loaded: bool = await action.call()

	_changing_game = false

	if visible:
		refresh()

		if not loaded:
			message.text = GameStateManager.last_error
			message.show()

func _resize() -> void:
	if panel == null:
		return

	var screen := get_viewport().get_visible_rect().size

	var rect := Layout.frame(screen)

	scroll.custom_minimum_size = rect.size - Vector2(36, 110)
	Layout.apply(panel, screen)
	navigation.position_above(panel)

func _outside_input(event: InputEvent) -> void:
	if (
		visible
		and event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		hide_ui()
		get_viewport().set_input_as_handled()
