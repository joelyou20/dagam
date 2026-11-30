class_name InventoryMenuUI
extends UIBase
const Model = preload("res://Scripts/Inventory/SatchelModel.gd")
const Cell = preload("res://Scripts/Inventory/SatchelSlot.gd")
var model = Model.new()
var root: Control
var panel: PanelContainer
var grid: GridContainer
var scroll: ScrollContainer
var title: Label
var action: Button
var food_action: Button
var hint: Label
var tooltip: PanelContainer
var tooltip_text: Label
var selected_key := ""
var hovered_key := ""
var outside_time := 0.0
var feedback := ""
var columns := 12
var pending := false

func _ready() -> void:
	super._ready()
	_build()
	InventoryManager.changed.connect(_queue_refresh)
	AlchemyManager.changed.connect(_queue_refresh)
	get_viewport().size_changed.connect(_resize)

func _build() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var shade := ColorRect.new()

	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.04, 0.03, 0.22)
	shade.gui_input.connect(_outside_input)
	root.add_child(shade)
	shade.set_drag_forwarding(Callable(), _world_can_drop.bind(shade), _world_drop.bind(shade))
	panel = PanelContainer.new()
	panel.name = "InventoryGrid"
	panel.add_theme_stylebox_override("panel", _paper())
	root.add_child(panel)
	panel.set_drag_forwarding(Callable(), _world_can_drop.bind(panel), _world_drop.bind(panel))
	var layout := VBoxContainer.new()

	layout.add_theme_constant_override("separation", 12)
	panel.add_child(layout)
	var header := HBoxContainer.new()

	layout.add_child(header)
	title = _label("Inventory", 21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	food_action = _button("Eat", eat_selected)
	food_action.hide()
	header.add_child(food_action)
	action = _button("Use", activate_selected)
	action.custom_minimum_size.x = 76
	action.hide()
	header.add_child(action)
	var tidy := _button("Organize", organize)

	tidy.tooltip_text = "Arrange items by name"
	header.add_child(tidy)
	var close := _button("×", func(): hide_ui())

	close.tooltip_text = "Close · I / Esc"
	close.custom_minimum_size.x = 34
	header.add_child(close)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	layout.add_child(scroll)
	grid = GridContainer.new()
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	scroll.add_child(grid)
	var divider := HSeparator.new()

	divider.modulate = Color("ae8959")
	layout.add_child(divider)
	hint = _label("Hover + 1–0 to pin · Drag outside to place · I / Esc to close", 12)
	hint.modulate = Color(1, 1, 1, 0.75)
	hint.clip_text = true
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	layout.add_child(hint)
	_build_tooltip()

func _paper() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()

	box.bg_color = Color("f3dfb4")
	box.border_color = Color("84603e")
	box.set_border_width_all(3)
	box.set_corner_radius_all(9)
	box.set_content_margin_all(18)
	box.shadow_color = Color(0.05, 0.03, 0.02, 0.4)
	box.shadow_size = 12
	box.shadow_offset = Vector2(0, 5)

	return box

func _label(text: String, font_size: int) -> Label:
	var label := Label.new()

	label.text = text
	label.add_theme_color_override("font_color", Color("4a3526"))
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	return label

func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()

	button.text = text
	button.custom_minimum_size.y = 32
	button.add_theme_color_override("font_color", Color("523824"))
	button.add_theme_color_override("font_hover_color", Color("382413"))
	button.add_theme_color_override("font_pressed_color", Color("382413"))

	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()

		box.bg_color = Color("e6c58c") if state == "normal" else Color("f9e7b8")
		box.border_color = Color("a87d47")
		box.set_border_width_all(1)
		box.set_corner_radius_all(4)
		box.content_margin_left = 12
		box.content_margin_right = 12
		button.add_theme_stylebox_override(state, box)

	button.pressed.connect(callback)

	return button

func _build_tooltip() -> void:
	tooltip = PanelContainer.new()
	tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip.z_index = 20
	var paper := _paper()

	paper.set_content_margin_all(10)
	paper.set_border_width_all(1)
	tooltip.add_theme_stylebox_override("panel", paper)
	root.add_child(tooltip)
	tooltip_text = _label("", 14)
	tooltip_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tooltip_text.custom_minimum_size.x = 230
	tooltip.add_child(tooltip_text)
	tooltip.hide()

func show_ui() -> void:
	if FarmUI.placement.visible:
		FarmUI.placement.hide_ui()

	selected_key = ""
	feedback = ""
	refresh()
	super.show_ui()

	if grid.get_child_count() > 0:
		grid.get_child(0).grab_focus()

	tooltip.hide()

func hide_ui() -> void:
	if is_instance_valid(tooltip):
		tooltip.hide()

	super.hide_ui()

func _queue_refresh() -> void:
	if visible and not pending:
		pending = true
		refresh.call_deferred()

func refresh() -> void:
	pending = false

	if not is_instance_valid(grid):
		return

	model.refresh()

	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

	for index in range(model.order.size()):
		var slot := Cell.new()

		slot.index = index
		slot.bag_id = get_instance_id()
		slot.entry = model.entry(index)
		slot.chosen.connect(select)
		slot.hovered.connect(_hover)
		slot.mouse_exited.connect(
			func():
				hovered_key = ""
				tooltip.hide()
		)
		slot.moved.connect(_drop_stack)
		grid.add_child(slot)

	_resize()
	_update_selection()

func _resize() -> void:
	if not is_instance_valid(panel):
		return

	var screen := get_viewport().get_visible_rect().size

	columns = 12 if screen.x >= 800 else 8 if screen.x >= 560 else 6
	grid.columns = columns
	var cell := clampf((screen.x - 70 - (columns - 1) * 5) / columns, 38, 48)

	for index in range(grid.get_child_count()):
		var slot: Button = grid.get_child(index)

		slot.custom_minimum_size = Vector2(cell, cell)
		var left := index - 1 if index % columns != 0 else index
		var right := index + 1 if index % columns != columns - 1 else index

		slot.focus_neighbor_left = slot.get_path_to(grid.get_child(left))
		slot.focus_neighbor_right = slot.get_path_to(
			grid.get_child(mini(right, grid.get_child_count() - 1))
		)
		slot.focus_neighbor_top = slot.get_path_to(grid.get_child(maxi(0, index - columns)))
		slot.focus_neighbor_bottom = slot.get_path_to(
			grid.get_child(mini(grid.get_child_count() - 1, index + columns))
		)

	scroll.custom_minimum_size = Vector2(
		columns * cell + (columns - 1) * 5 + 12, minf(3 * cell + 10, screen.y - 230)
	)
	panel.size = Vector2.ZERO
	panel.reset_size()
	panel.position = (screen - panel.size) * 0.5

func select(index: int) -> void:
	feedback = ""
	selected_key = model.order[index]
	_update_selection()

func _update_selection() -> void:
	var entry: Dictionary = model.entries.get(selected_key, {})

	for slot in grid.get_children():
		slot.set_pressed_no_signal(
			not selected_key.is_empty() and slot.entry.get("key") == selected_key
		)

	title.text = "Inventory"
	action.visible = entry.get("kind") == "item" or (entry.get("item") is ConsumableResource)
	action.text = "Place" if entry.get("kind") == "item" else "Use"
	var definition: String = selected_key.trim_prefix("item/")

	food_action.visible = (
		entry.get("kind") == "item"
		and AlchemyManager.items.get(definition, {}).get("stamina_restore", 0) > 0
	)
	food_action.tooltip_text = "Restore stamina, within your daily food recovery limit."
	_update_hint()

func eat_selected() -> void:
	var result := AlchemyManager.eat(selected_key.trim_prefix("item/"))

	feedback = result.message
	refresh()

func _update_hint() -> void:
	var entry: Dictionary = model.entries.get(selected_key, {})
	var name := "%s ×%d · " % [entry.name, entry.quantity] if not entry.is_empty() else ""

	hint.text = (feedback if not feedback.is_empty() else name.trim_suffix(" · "))
	action.tooltip_text = (action.text + " " + entry.name) if not entry.is_empty() else ""

func _drop_stack(source: int, destination: int, key: String) -> void:
	if source >= 0 and source < model.order.size() and model.order[source] == key:
		move(source, destination)

func move(source: int, destination: int) -> void:
	if model.move(source, destination):
		refresh()
	else:
		hint.text = "Could not save that arrangement. Your items were kept."

func organize() -> void:
	if model.organize():
		refresh()
	else:
		hint.text = "Could not save that arrangement. Your items were kept."

func activate_selected() -> void:
	var entry: Dictionary = model.entries.get(selected_key, {})

	if entry.get("kind") == "item":
		var objects: Array = entry.objects.filter(
			func(id): return AlchemyManager.ledger.objects.get(id, {}).get("state") == "bag"
		)

		if not objects.is_empty():
			MenuManager.hide_menu(true)
			FarmUI.placement.begin(objects[0])
	elif entry.get("item") is ConsumableResource:
		var used := InventoryManager.use_item(entry.item)

		refresh()

		if not used:
			hint.text = "This item cannot be used right now."

func _hover(index: int) -> void:
	hovered_key = model.order[index]
	var entry: Dictionary = model.entry(index)

	if entry.is_empty():
		tooltip.hide()

		return

	tooltip_text.text = "%s ×%d\n%s" % [entry.name, entry.quantity, entry.description]
	tooltip.reset_size()
	var slot: Control = grid.get_child(index)
	var screen := get_viewport().get_visible_rect().size

	tooltip.position = Vector2(
		clampf(slot.global_position.x, 10, screen.x - tooltip.size.x - 10),
		clampf(slot.global_position.y - tooltip.size.y - 8, 10, screen.y - tooltip.size.y - 10)
	)
	tooltip.show()

func _outside_input(event: InputEvent) -> void:
	if (
		visible
		and event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		hide_ui()
		get_viewport().set_input_as_handled()

func hotbar_key() -> String:
	var data = get_viewport().gui_get_drag_data()

	if HotbarUI.accepts(data):
		return data.key

	return hovered_key if not hovered_key.is_empty() else selected_key

func _world_can_drop(at: Vector2, data: Variant, surface: Control = null) -> bool:
	var mouse := surface.get_global_transform_with_canvas() * at if surface != null else at

	return (
		HotbarUI.accepts(data)
		and not grid.get_global_rect().intersection(scroll.get_global_rect()).has_point(mouse)
		and not HotbarUI.panel.get_global_rect().has_point(mouse)
	)

func _world_drop(at: Vector2, data: Variant, surface: Control = null) -> void:
	if _world_can_drop(at, data, surface):
		HotbarUI.start_placement(data.key)

func _process(delta: float) -> void:
	if not visible or not get_viewport().gui_is_dragging():
		outside_time = 0.0

		return

	var data = get_viewport().gui_get_drag_data()

	if not HotbarUI.accepts(data):
		outside_time = 0.0

		return

	_update_drag_handoff(delta, get_viewport().get_mouse_position())

func _update_drag_handoff(delta: float, mouse: Vector2) -> void:
	var data = get_viewport().gui_get_drag_data()

	if not visible or not HotbarUI.accepts(data):
		outside_time = 0.0

		return

	if (
		grid.get_global_rect().intersection(scroll.get_global_rect()).has_point(mouse)
		or HotbarUI.panel.get_global_rect().grow(12).has_point(mouse)
	):
		outside_time = 0.0

		return

	outside_time += delta

	if outside_time >= 0.18:
		var key: String = data.key

		get_viewport().gui_cancel_drag()
		HotbarUI.start_placement(key)
		outside_time = 0.0
