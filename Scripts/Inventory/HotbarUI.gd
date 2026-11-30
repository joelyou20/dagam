extends CanvasLayer
const Model = preload("res://Scripts/Inventory/SatchelModel.gd")
const Slot = preload("res://Scripts/Inventory/HotbarSlot.gd")
var model = Model.new()
var row: HBoxContainer
var panel: PanelContainer
var selected := -1
var stamina_hud: Control

func _ready() -> void:
	layer = 4
	panel = PanelContainer.new()
	var paper := StyleBoxFlat.new()

	paper.bg_color = Color("f3dfb4")
	paper.border_color = Color("84603e")
	paper.set_border_width_all(2)
	paper.set_corner_radius_all(7)
	paper.set_content_margin_all(7)
	paper.shadow_color = Color(0, 0, 0, 0.3)
	paper.shadow_size = 6
	panel.add_theme_stylebox_override("panel", paper)
	add_child(panel)
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	panel.add_child(row)
	InventoryManager.changed.connect(refresh)
	AlchemyManager.changed.connect(refresh)
	get_viewport().size_changed.connect(_resize)
	stamina_hud = load("res://Scripts/Inventory/StaminaHUD.gd").new()
	add_child(stamina_hud)
	refresh()

func inventory() -> InventoryMenuUI:
	if not is_instance_valid(MenuManager.menu_ui):
		return null

	return MenuManager.menu_ui.content_uis.get("Inventory")

func _process(_delta: float) -> void:
	var bag := inventory()

	visible = (
		is_instance_valid(get_tree().root.get_node_or_null("World/Player"))
		and not AlchemyManager.legacy_catalog_enabled
		and not HexManager.is_battle_open()
		and (
			not UIManager.has_open_ui() or (bag != null and bag.visible) or FarmUI.placement.visible
		)
	)

func refresh() -> void:
	if row == null:
		return

	model.refresh()

	if is_instance_valid(stamina_hud):
		stamina_hud.refresh()

	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()

	for index in range(10):
		var slot := Slot.new()

		slot.index = index
		slot.entry = resolve(InventoryManager.hotbar[index])
		slot.tooltip_text = (
			"%d · %s\nRight-click to unassign" % [(index + 1) % 10, slot.entry.get("name", "Empty")]
		)
		slot.chosen.connect(select)
		slot.pinned.connect(pin)
		slot.cleared.connect(func(i): pin(i, ""))
		row.add_child(slot)
		slot.set_pressed_no_signal(index == selected)

	_resize()

func _resize() -> void:
	var screen := get_viewport().get_visible_rect().size

	if is_instance_valid(stamina_hud):
		stamina_hud.position = Vector2(screen.x - 72, screen.y - 155)

	var size := minf(48, (screen.x - 35) / 10.0 - 4)

	for slot in row.get_children():
		slot.custom_minimum_size = Vector2(size, size)

	panel.reset_size()
	panel.position = Vector2((screen.x - panel.size.x) * 0.5, screen.y - panel.size.y - 10)

func accepts(data: Variant) -> bool:
	var bag := inventory()

	return (
		bag != null
		and bag.visible
		and data is Dictionary
		and data.get("satchel") == bag.get_instance_id()
		and data.get("source") is int
		and data.source >= 0
		and data.source < bag.model.order.size()
		and bag.model.order[data.source] == data.get("key")
		and not str(data.get("key", "")).is_empty()
	)

func binding(key: String) -> String:
	model.refresh()
	var entry: Dictionary = model.entries.get(key, {})

	return "resource/" + entry.item.resource_path if entry.get("item") is ItemResource else key

func pin(index: int, key: String) -> void:
	if InventoryManager.pin_hotbar(index, binding(key)):
		refresh()

func resolve(key: String) -> Dictionary:
	if key.is_empty():
		return {}

	if not key.begins_with("resource/"):
		if model.entries.has(key):
			return model.entries[key]

		return _empty_binding(key)

	var path := key.trim_prefix("resource/")

	if path.is_empty() or not ResourceLoader.exists(path):
		return {}

	var item = load(path)

	if not item is ItemResource:
		return {}

	var quantity := 0

	for slot in InventoryManager.get_items():
		if slot.item.resource_path == path:
			quantity += slot.quantity

	return {
		"key": key,
		"kind": "resource",
		"name": item.name,
		"quantity": quantity,
		"texture": item.icon,
		"item": item
	}

func _empty_binding(key: String) -> Dictionary:
	if key == "seed/carrot":
		return {
			"key": key,
			"kind": "seed",
			"name": "Carrot seeds",
			"quantity": 0,
			"texture": AlchemyManager.sprite("carrot-seeds")
		}

	if key.begins_with("item/") and AlchemyManager.items.has(key.trim_prefix("item/")):
		var definition: String = key.trim_prefix("item/")

		return {
			"key": key,
			"kind": "item",
			"name": AlchemyManager.items[definition].name,
			"quantity": 0,
			"texture": AlchemyManager.sprite(definition),
			"objects": []
		}

	return {}

func select(index: int) -> void:
	selected = index
	refresh()
	var bag := inventory()

	if bag != null and bag.visible:
		return

	if UIManager.has_open_ui() and not FarmUI.placement.visible:
		return

	if FarmUI.placement.visible:
		FarmUI.placement.hide_ui()

	var entry := resolve(InventoryManager.hotbar[index])

	if entry.get("quantity", 0) > 0 and entry.get("kind") in ["item", "seed"]:
		start_placement(InventoryManager.hotbar[index])

func start_placement(key: String) -> bool:
	model.refresh()
	var entry := resolve(binding(key))

	if entry.get("quantity", 0) <= 0:
		return false

	FarmUI.placement.begin_entry(entry)

	return true

func _input(event: InputEvent) -> void:
	if (
		not visible
		or HexManager.is_battle_open()
		or not event is InputEventKey
		or not event.pressed
		or event.echo
	):
		return

	var code: int = event.physical_keycode if event.physical_keycode else event.keycode
	var index := 9 if code == KEY_0 else int(code - KEY_1)

	if index < 0 or index >= 10:
		return

	var bag := inventory()

	if bag != null and bag.visible:
		var key: String = bag.hotbar_key()

		if not key.is_empty():
			pin(index, key)
	else:
		select(index)

	get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if (
		visible
		and selected >= 0
		and not UIManager.has_open_ui()
		and event is InputEventMouseButton
		and event.pressed
		and event.button_index == MOUSE_BUTTON_LEFT
	):
		var entry := resolve(InventoryManager.hotbar[selected])

		if entry.get("quantity", 0) > 0:
			if entry.get("item") is ConsumableResource:
				InventoryManager.use_item(entry.item)
			else:
				start_placement(InventoryManager.hotbar[selected])

		get_viewport().set_input_as_handled()
