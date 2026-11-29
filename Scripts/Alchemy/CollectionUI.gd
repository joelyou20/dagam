extends UIBase
## Only transformed forms get tabs; unknown card faces never reveal metadata.
const CARD = preload("res://Scripts/Hex/HexCardUI.gd")

var tabs: TabBar
var grid: HFlowContainer
var summary: Label
var form_types: Label
var preview: TextureRect
var selected_form := ""

func _ready() -> void:
	super._ready()
	var panel := $Panel

	panel.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var background := ColorRect.new()

	background.color = Color("14251f")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(background)
	var margin := MarginContainer.new()

	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	for edge in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 24)

	panel.add_child(margin)
	var layout := VBoxContainer.new()

	layout.add_theme_constant_override("separation", 16)
	margin.add_child(layout)
	summary = Label.new()
	summary.add_theme_font_size_override("font_size", 25)
	layout.add_child(summary)
	tabs = TabBar.new()
	tabs.scrolling_enabled = true
	tabs.tab_changed.connect(_select_tab)
	layout.add_child(tabs)
	form_types = Label.new()
	form_types.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(form_types)
	var scroll := ScrollContainer.new()

	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	grid = HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	scroll.add_child(grid)
	preview = TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	preview.offset_left = -400
	preview.offset_right = -20
	preview.offset_top = -285
	preview.offset_bottom = 285
	preview.hide()
	panel.add_child(preview)
	AlchemyManager.changed.connect(_on_changed)

func show_ui() -> void:
	refresh()
	super.show_ui()

func hide_ui() -> void:
	preview.hide()
	super.hide_ui()

func _on_changed() -> void:
	if visible:
		refresh()

func refresh() -> void:
	var ids := AlchemyManager.discoveries.keys()

	ids.sort()
	tabs.set_block_signals(true)
	tabs.clear_tabs()
	var selected := 0

	for id in ids:
		var entries := AlchemyManager.form_entries(id)
		var known := entries.filter(func(entry): return entry.known).size()

		tabs.add_tab("%s  %d/%d" % [AlchemyManager.forms[id].name, known, entries.size()])
		tabs.set_tab_metadata(tabs.tab_count - 1, id)

		if id == selected_form:
			selected = tabs.tab_count - 1

	tabs.visible = not ids.is_empty()

	if ids.is_empty():
		selected_form = ""
		_clear_cards()
		summary.text = "Your collection starts here"
		form_types.text = "Explore the meadow. Face an item and press E to turn it into a card."
		tabs.set_block_signals(false)

		return

	tabs.current_tab = selected
	tabs.set_block_signals(false)
	_select_tab(selected)

func _clear_cards() -> void:
	preview.hide()

	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

func _select_tab(index: int) -> void:
	if index < 0 or index >= tabs.tab_count:
		return

	selected_form = tabs.get_tab_metadata(index)
	var form: Dictionary = AlchemyManager.forms[selected_form]
	var entries := AlchemyManager.form_entries(selected_form)
	var known := entries.filter(func(entry): return entry.known).size()

	summary.text = "%s · %d / %d cards discovered" % [form.name, known, entries.size()]
	form_types.text = "Form types: " + ", ".join(form.types)
	_clear_cards()

	for entry in entries:
		_add_entry(entry)

func _add_entry(entry: Dictionary) -> void:
	var column := VBoxContainer.new()

	column.custom_minimum_size.x = 160
	grid.add_child(column)
	var face := TextureRect.new()

	face.custom_minimum_size = Vector2(160, 240)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(face)
	var label := Label.new()

	label.custom_minimum_size.x = 160
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(label)

	if entry.known:
		face.texture = CARD.art(entry.id)
		label.text = (
			"%s\n%s · ×%d" % [entry.card.name, entry.card.rarity, AlchemyManager.quantity(entry.id)]
		)
		face.mouse_entered.connect(func(): _show_preview(entry.id))
		face.mouse_exited.connect(func(): preview.hide())
		materialize_option(column, entry.id)
	else:
		var mystery := ColorRect.new()

		mystery.color = Color("22372e")
		mystery.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mystery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.add_child(mystery)
		var question := Label.new()

		question.text = "???"
		question.add_theme_font_size_override("font_size", 30)
		question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		question.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		question.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.add_child(question)
		label.text = "???"

func _show_preview(id: String) -> void:
	preview.texture = CARD.art(id)
	preview.show()

func materialize_option(column: VBoxContainer, id: String) -> void:
	var objects := AlchemyManager.owned_instances(id)

	if objects.is_empty():
		return

	var options := OptionButton.new()

	for object in objects:
		options.add_item(AlchemyManager.forms[object.form].name)

	column.add_child(options)
	var button := Button.new()

	button.text = "Materialize"
	button.pressed.connect(func(): FarmUI.placement.begin(objects[options.selected].id))
	column.add_child(button)
