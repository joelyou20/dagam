extends UIBase
const Appearance = preload("res://Scripts/Inventory/CompactStyle.gd")
const Slot = preload("res://Scripts/Alchemy/CollectionSlot.gd")
const Card = preload("res://Scripts/Hex/HexCardUI.gd")
var root: Control
var panel: PanelContainer
var grid: GridContainer
var scroll: ScrollContainer
var preview: TextureRect
var feedback: Label
var inventory_button: Button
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
	inventory_button = Button.new()
	Appearance.button(inventory_button)
	inventory_button.icon = load("res://Assets/UI/Compact/bag.svg")
	inventory_button.expand_icon = true
	inventory_button.custom_minimum_size.x = 44
	inventory_button.tooltip_text = "Inventory"
	inventory_button.pressed.connect(func(): MenuManager.menu_ui.open_root(MenuTabs.Tab.INVENTORY))
	header.add_child(inventory_button)
	var title := Label.new()

	title.text = "Collection"
	title.add_theme_color_override("font_color", Color("4a3526"))
	title.add_theme_font_size_override("font_size", 21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()

	Appearance.button(close)
	close.text = "×"
	close.tooltip_text = "Close"
	close.pressed.connect(hide_ui)
	header.add_child(close)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	grid = GridContainer.new()
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	scroll.add_child(grid)
	feedback = Label.new()
	feedback.add_theme_color_override("font_color", Color("7c4230"))
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.hide()
	layout.add_child(feedback)
	preview = TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.hide()
	root.add_child(preview)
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

	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

	for item_id in AlchemyManager.items:
		var card := AlchemyManager.card_for_item(item_id)
		var slot := Slot.new()

		slot.item_id = item_id
		slot.encountered = AlchemyManager.item_seen(item_id)
		slot.unlocked = AlchemyManager.card_known(card.id)
		slot.quantity = AlchemyManager.quantity(card.id)
		slot.inspected.connect(inspect)
		slot.returned.connect(return_item)
		slot.mouse_exited.connect(_leave_slot.bind(item_id))
		grid.add_child(slot)

	_resize()

func _resize() -> void:
	if not is_instance_valid(panel):
		return

	var screen := get_viewport().get_visible_rect().size

	grid.columns = 7 if screen.x >= 900 else 6 if screen.x >= 700 else 4 if screen.x >= 520 else 3
	var cell := clampf((screen.x * 0.58 - 60) / grid.columns, 36, 54)

	for slot in grid.get_children():
		slot.custom_minimum_size = Vector2(cell, cell)

	scroll.custom_minimum_size = Vector2(
		grid.columns * (cell + 5) + 7, minf(3 * (cell + 5), screen.y - 180)
	)
	panel.reset_size()
	var width := minf(320, screen.x - panel.size.x - 44)
	var height := minf(screen.y - 48, width * 1.5)

	preview.size = Vector2(height / 1.5, height)
	preview.position = Vector2(screen.x - preview.size.x - 18, (screen.y - height) * 0.5)
	panel.position = Vector2(
		maxf(12, (screen.x - panel.size.x - width - 48) * 0.5), (screen.y - panel.size.y) * 0.5
	)

func inspect(item_id: String) -> void:
	hovered_item = item_id
	var card := AlchemyManager.card_for_item(item_id)

	preview.visible = AlchemyManager.item_seen(item_id)

	if preview.visible:
		preview.texture = Card.art(card.id)

func _leave_slot(item_id: String) -> void:
	if hovered_item == item_id:
		hovered_item = ""
		preview.hide()

func return_item(item_id: String) -> void:
	if not visible:
		return

	var card := AlchemyManager.card_for_item(item_id)

	if card.is_empty() or AlchemyManager.quantity(card.id) <= 0:
		return

	var result := AlchemyManager.return_card_to_inventory(card.id)

	feedback.text = result.get("message", "")
	feedback.visible = not result.ok

func _unhandled_input(event: InputEvent) -> void:
	if (
		visible
		and event is InputEventKey
		and event.pressed
		and not event.echo
		and (event.physical_keycode == KEY_Q or event.keycode == KEY_Q)
	):
		return_item(hovered_item)
		get_viewport().set_input_as_handled()
	else:
		super._unhandled_input(event)

func _outside_input(event: InputEvent) -> void:
	if (
		visible
		and event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		hide_ui()
		get_viewport().set_input_as_handled()
