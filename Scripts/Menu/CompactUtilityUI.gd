extends UIBase
const Appearance = preload("res://Scripts/Inventory/CompactStyle.gd")
const Layout = preload("res://Scripts/Menu/CompactLayout.gd")
const Navigation = preload("res://Scripts/Menu/CompactNavigation.gd")
@export var page_kind := "Quests"
var save_path := "user://savegame.dat"
var root: Control
var panel: PanelContainer
var scroll: ScrollContainer
var navigation: HBoxContainer
var content: VBoxContainer
var buttons: Dictionary = {}
var message: Label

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
	message.hide()
	layout.add_child(message)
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

	buttons.clear()
	message.hide()

	if page_kind == "Settings":
		for action in ["Save", "Load", "Quit"]:
			var button := Button.new()

			Appearance.button(button)
			button.text = action
			button.pressed.connect(perform.bind(action))
			button.disabled = action == "Load" and not FileAccess.file_exists(save_path)
			content.add_child(button)
			buttons[action] = button
	else:
		var found := false

		for id in QuestManager.active_quests:
			if id in QuestManager.completed_quests:
				continue

			var quest: QuestResource = QuestManager.active_quests[id]

			_text(quest.title, true)
			_text(quest.description)

			for objective in quest.objectives:
				_text(("✓ " if objective.is_complete() else "○ ") + objective.description)

			found = true

		if not found:
			_text("No active quests.")

		if not QuestManager.completed_quests.is_empty():
			_text("Completed", true)

			for id in QuestManager.completed_quests:
				var index = QuestData.QuestName.get(id)
				var quest = QuestManager.get_quest(index) if index != null else null

				_text("✓ " + (quest.title if quest != null else str(id).capitalize()))

	_resize()

func _text(value: String, heading := false) -> void:
	var label := Label.new()

	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 19 if heading else 16)
	label.add_theme_color_override("font_color", Color("4a3526"))
	content.add_child(label)

func perform(action: String) -> void:
	match action:
		"Save":
			var saved: bool = GameStateManager.save_game_to_file(save_path)

			message.text = "Saved" if saved else "Unable to save"
			message.show()
			buttons.Load.disabled = not FileAccess.file_exists(save_path)
		"Load":
			if FileAccess.file_exists(save_path):
				await GameStateManager.load_game_from_file(save_path)
		"Quit":
			get_tree().quit()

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
