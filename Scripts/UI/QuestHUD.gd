extends CanvasLayer
var _title: Label
var _objectives: Label

func _ready() -> void:
	layer = 4
	var layout := VBoxContainer.new()

	layout.name = "QuestText"

	add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	layout.offset_left = -280
	layout.offset_right = -18
	layout.offset_top = 16
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title = _label(19, Color("ffe4a9"))
	_title.name = "Title"
	_objectives = _label(14, Color("fff6e1"))
	_objectives.name = "Objectives"
	layout.add_child(_title)
	layout.add_child(_objectives)
	QuestManager.tracking_changed.connect(_refresh)
	CardManager.changed.connect(_refresh)
	CardManager.state_restored.connect(_refresh)
	FlagManager.changed.connect(func(_key: String, _value: bool): _refresh())
	_refresh()

func _process(_delta: float) -> void:
	visible = (
		not _title.text.is_empty()
		and is_instance_valid(PlayerManager.get_player_node())
		and not InteractionHandler.is_blocked()
		and not UIManager.has_open_ui()
	)

func _refresh() -> void:
	var quest := QuestManager.tracked_quest()
	var lines: PackedStringArray = []

	var complete := quest != null and quest.id in QuestManager.completed_quests

	if quest != null and not complete:
		for objective in quest.objectives:
			lines.append(objective.display_description())

	_title.text = (("✓ " if complete else "") + quest.title) if quest != null else ""
	_title.add_theme_color_override("font_color", Color("a5e395") if complete else Color("ffe4a9"))
	_objectives.text = "\n".join(lines)
	_objectives.visible = not lines.is_empty()

func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()

	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("241c22"))
	label.add_theme_constant_override("outline_size", 5)

	return label
