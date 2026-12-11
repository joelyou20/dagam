extends UIBase
const Layout = preload("res://Scripts/Menu/CompactLayout.gd")
const Appearance = preload("res://Scripts/UI/CompactStyle.gd")
const Navigation = preload("res://Scripts/Menu/CompactNavigation.gd")
const Slot = preload("res://Scripts/Alchemy/CollectionSlot.gd")
const Card = preload("res://Scripts/Hex/HexCardUI.gd")
var deck_builder: VBoxContainer
var page_size := 36
var page := 0
var page_count := 1
var navigation: HBoxContainer
var previous_button: Button
var next_button: Button
var page_label: Label
var owned_filter: CheckButton
var empty_label: Label
var blank_card_labels: Dictionary[String, Label] = {}
var root: Control
var panel: PanelContainer
var grid: GridContainer
var scroll: ScrollContainer
var preview: TextureRect
var feedback: Label
var hovered_item := ""
var pending := false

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

	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)
	var header := HBoxContainer.new()

	layout.add_child(header)
	var title := Label.new()

	title.text = "Collection"
	title.add_theme_color_override("font_color", Color("4a3526"))
	title.add_theme_font_size_override("font_size", 21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	for blank in BlankCardInventory.types():
		var sprite := TextureRect.new()
		var count := Label.new()

		sprite.texture = blank.sprite
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.add_child(sprite)
		count.add_theme_color_override("font_color", Color("4a3526"))
		header.add_child(count)
		blank_card_labels[blank.id] = count

	var close := Button.new()

	Appearance.button(close)
	close.text = "×"
	close.tooltip_text = "Close"
	close.pressed.connect(hide_ui)
	header.add_child(close)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	empty_label = Label.new()
	empty_label.text = "You don’t own any cards yet."
	empty_label.add_theme_color_override("font_color", Color("4a3526"))
	layout.add_child(empty_label)
	grid = GridContainer.new()
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	scroll.add_child(grid)
	var pages := HBoxContainer.new()

	pages.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(pages)
	previous_button = Button.new()
	Appearance.button(previous_button)
	previous_button.text = "‹"
	previous_button.pressed.connect(func(): change_page(-1))
	pages.add_child(previous_button)
	page_label = Label.new()
	page_label.add_theme_color_override("font_color", Color("4a3526"))
	pages.add_child(page_label)
	next_button = Button.new()
	Appearance.button(next_button)
	next_button.text = "›"
	next_button.pressed.connect(func(): change_page(1))
	pages.add_child(next_button)
	owned_filter = CheckButton.new()
	owned_filter.text = "Owned only"
	owned_filter.add_theme_color_override("font_color", Color("4a3526"))
	owned_filter.add_theme_color_override("font_hover_color", Color("4a3526"))
	owned_filter.add_theme_color_override("font_pressed_color", Color("4a3526"))
	owned_filter.toggled.connect(_change_filter)
	pages.add_child(owned_filter)
	deck_builder = load("res://Scripts/Alchemy/CollectionDeckUI.gd").new()
	layout.add_child(deck_builder)
	deck_builder.inspected.connect(inspect_card)
	deck_builder.preview_exited.connect(func(): preview.request_hide())
	feedback = Label.new()
	feedback.add_theme_color_override("font_color", Color("7c4230"))
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.hide()
	layout.add_child(feedback)
	preview = load("res://Scripts/Hex/KeywordCardPreview.gd").new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	preview.mouse_filter = Control.MOUSE_FILTER_STOP
	preview.hide()
	root.add_child(preview)
	navigation = Navigation.new()
	navigation.selected = "Collection"
	root.add_child(navigation)
	AlchemyManager.changed.connect(_queue_refresh)
	get_viewport().size_changed.connect(_resize)

func show_ui() -> void:
	hovered_item = ""
	preview.hide()
	feedback.hide()
	refresh()
	super.show_ui()

func hide_ui() -> void:
	if is_instance_valid(preview):
		preview.hide()

	super.hide_ui()

func _queue_refresh() -> void:
	if visible and not pending:
		pending = true
		refresh.call_deferred()

func refresh() -> void:
	pending = false

	for blank in BlankCardInventory.types():
		var count := AlchemyManager.blank_cards.quantity(blank)

		blank_card_labels[blank.id].text = "%s: %d" % [blank.display_name, count]

	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

	var ids := AlchemyManager.items.keys()

	if owned_filter.button_pressed:
		ids = ids.filter(
			func(item_id): return AlchemyManager.quantity(AlchemyManager.items[item_id].card_id) > 0
		)

	scroll.visible = not ids.is_empty()
	empty_label.visible = ids.is_empty()

	page_count = maxi(1, ceili(float(ids.size()) / page_size))
	page = clampi(page, 0, page_count - 1)
	page_label.text = "%d / %d" % [page + 1, page_count]
	previous_button.disabled = page == 0
	next_button.disabled = page == page_count - 1

	for item_id in ids.slice(page * page_size, (page + 1) * page_size):
		var card := AlchemyManager.card_for_item(item_id)
		var slot := Slot.new()

		slot.item_id = item_id
		slot.encountered = AlchemyManager.item_seen(item_id)
		slot.unlocked = AlchemyManager.card_known(card.id)
		slot.quantity = AlchemyManager.quantity(card.id)
		slot.inspected.connect(inspect)
		slot.pressed.connect(func(): deck_builder.add_card(card.id))
		slot.equipped.connect(equip_item)
		slot.collection_id = get_instance_id()
		slot.mouse_exited.connect(_leave_slot.bind(item_id))
		grid.add_child(slot)

	_resize()

func _resize() -> void:
	if not is_instance_valid(panel):
		return

	var screen := get_viewport().get_visible_rect().size

	grid.columns = Layout.columns(screen)
	var cell := Layout.cell_size(screen)

	for slot in grid.get_children():
		slot.custom_minimum_size = Vector2(cell, cell)

	scroll.custom_minimum_size = Vector2(
		grid.columns * (cell + 5) + 7, minf(3 * (cell + 5), Layout.frame(screen).size.y - 258)
	)
	Layout.apply(panel, screen)
	var width := clampf(screen.x - panel.position.x - panel.size.x - 24, 150, 300)
	var height := minf(screen.y - 48, width * 1.5)

	preview.size = Vector2(height / 1.5, height)
	preview.position = Vector2(
		minf(screen.x - preview.size.x - 8, panel.position.x + panel.size.x + 8),
		(screen.y - height) * 0.5
	)
	deck_builder.refresh()

	navigation.position_above(panel)

func _change_filter(_owned_only: bool) -> void:
	page = 0
	hovered_item = ""
	preview.hide()
	refresh()
	scroll.scroll_vertical = 0

func change_page(delta: int) -> void:
	page = clampi(page + delta, 0, page_count - 1)
	hovered_item = ""
	preview.hide()
	refresh()

func inspect(item_id: String) -> void:
	hovered_item = item_id
	var card := AlchemyManager.card_for_item(item_id)

	preview.visible = AlchemyManager.item_seen(item_id)

	if preview.visible:
		preview.show_card(card.id)

func _leave_slot(item_id: String) -> void:
	# Keep the preview open so the cursor can cross the gap and inspect its keywords.
	if hovered_item == item_id:
		preview.request_hide()

func equip_item(item_id: String) -> void:
	if not visible:
		return

	var card := AlchemyManager.card_for_item(item_id)

	if card.is_empty() or AlchemyManager.quantity(card.id) <= 0:
		return

	HotbarUI.equip_card(card.id)

func _outside_input(event: InputEvent) -> void:
	if (
		visible
		and event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		hide_ui()
		get_viewport().set_input_as_handled()

func inspect_card(id: String) -> void:
	if AlchemyManager.cards.has(id):
		hovered_item = AlchemyManager.cards[id].item_id
		preview.show_card(id)
		preview.show()
