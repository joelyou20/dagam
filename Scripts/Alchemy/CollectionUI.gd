extends UIBase
## Card-type shelves hide unknown cards and keep archived ownership read-only.
const CARD = preload("res://Scripts/Hex/HexCardUI.gd")

var tabs: TabBar
var grid: HFlowContainer
var summary: Label
var item_types: Label
var preview: TextureRect
var selected_item := ""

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
	item_types = Label.new()
	item_types.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(item_types)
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
	tabs.set_block_signals(true)
	tabs.clear_tabs()

	for kind in ["All", "Unit", "Spell", "Trinket", "Gear", "Battlefield", "Archive"]:
		tabs.add_tab(kind)
		tabs.set_tab_metadata(tabs.tab_count - 1, kind)

	tabs.set_block_signals(false)
	tabs.current_tab = 0
	_select_tab(0)

func _clear_cards() -> void:
	preview.hide()

	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

func _select_tab(index: int) -> void:
	if index < 0 or index >= tabs.tab_count:
		return

	var kind: String = tabs.get_tab_metadata(index)

	_clear_cards()
	item_types.hide()

	if kind == "Archive":
		var old = JSON.parse_string(
			FileAccess.get_file_as_string("res://Resources/Alchemy/Archive/foundations-v1.json")
		)

		summary.text = "Archive"

		for card in old.cards:
			_add_entry(
				{
					"id": card.id,
					"known": true,
					"card": card,
					"archived": true,
					"quantity": int(AlchemyManager.archive.get("collection", {}).get(card.id, 0))
				}
			)

		return

	var entries := AlchemyManager.cards.values().filter(
		func(card): return kind == "All" or card.card_type == kind
	)
	var known := entries.filter(func(card): return AlchemyManager.card_known(card.id)).size()

	summary.text = "%s · %d / %d" % [kind, known, entries.size()]

	for card in entries:
		_add_entry({"id": card.id, "known": AlchemyManager.card_known(card.id), "card": card})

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
			"%s\n%s · ×%d"
			% [
				entry.card.name,
				entry.card.rarity,
				entry.get("quantity", AlchemyManager.quantity(entry.id))
			]
		)
		face.mouse_entered.connect(func(): _show_preview(entry.id))
		face.mouse_exited.connect(func(): preview.hide())

		if not entry.get("archived", false):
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
		options.add_item(AlchemyManager.items[object.item].name)

	column.add_child(options)
	var button := Button.new()

	button.text = "Materialize"
	button.pressed.connect(func(): FarmUI.placement.begin(objects[options.selected].id))
	column.add_child(button)
