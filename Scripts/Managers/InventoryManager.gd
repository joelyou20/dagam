extends Node

signal changed
const LAYOUT_SAVE := "user://dagam-inventory-layout-v1.json"
var grid_order: Array[String] = []
var _inventory: Inventory = null

func _ready():
	_inventory = Inventory.new()
	_inventory.initialize(maxi(36, PlayerManager.player.inventory_slots))

	if FileAccess.file_exists(LAYOUT_SAVE):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_SAVE))

		if saved is Array and saved.all(func(key): return key is String):
			grid_order.assign(saved)


# --- Item Management ---

func add_item(item: ItemResource, amount: int = 1) -> bool:
	var added := _inventory.add_item(item, amount)

	if added:
		changed.emit()

	return added

func add_item_array(items: Array[ItemResource]) -> void:
	for item in items:
		_inventory.add_item(item)

	changed.emit()

func remove_item(item: ItemResource, amount: int = -1) -> bool:
	var removed := _inventory.remove_item(item, amount)

	if removed:
		changed.emit()

	return removed

func has_item(item: ItemResource) -> bool:
	return _inventory.has_item(item)

func use_item(item: ItemResource, target_resource: EntityResource = null) -> bool:
	if HexManager.is_battle_open() or item == null or not has_item(item):
		return false

	if item is ConsumableResource:
		return use_consumable(
			item, target_resource if target_resource != null else PlayerManager.player
		)

	return false

func use_consumable(item: ItemResource, target_resource: EntityResource = null) -> bool:
	if not item is ConsumableResource or item.effect_script == null or not has_item(item):
		return false

	var effect = item.effect_script.new()
	var used = effect is ItemEffect and effect.run(target_resource)

	if effect is Object and not effect is RefCounted:
		effect.free()

	if used:
		remove_item(item, 1)

	return used


# --- Retrieval ---

func get_items() -> Array[InventorySlotData]:
	return _inventory.get_items()

func get_usable_items() -> Array[InventorySlotData]:
	var items: Array[InventorySlotData] = _inventory.get_items()

	return items.filter(
		func(i: InventorySlotData):
			return i.item is not EquipmentResource and i.item.can_use_in_battle
	)

func get_inventory() -> Inventory:
	return _inventory


# --- Saving / Loading ---

func save_inventory() -> Dictionary:
	var saved := {}

	for index in range(_inventory.slots.size()):
		var slot: InventorySlotData = _inventory.slots[index]

		if not slot.is_empty():
			saved[str(index)] = {"item_path": slot.item.resource_path, "quantity": slot.quantity}

	return {"version": 2, "slots": saved, "grid_order": grid_order.duplicate()}

func load_inventory(data: Dictionary) -> void:
	var restored := Inventory.new()

	restored.initialize(maxi(36, PlayerManager.player.inventory_slots))
	var source: Dictionary = data.get("slots", {}) if data.get("version") == 2 else data

	var overflow: Array = []

	for key in source:
		var entry: Dictionary = source[key]
		var path: String = entry.get("item_path", "")
		var quantity: int = entry.get("quantity", 0)

		if path.is_empty() or quantity <= 0 or not ResourceLoader.exists(path):
			continue

		var item = load(path)

		if not item is ItemResource:
			continue

		var index := int(key)

		if index < 0 or index > 4096:
			continue

		while restored.slots.size() <= index:
			restored.slots.append(InventorySlotData.new())

		var limit := Inventory.stack_limit(item)

		restored.slots[index].item = item
		restored.slots[index].quantity = mini(limit, quantity)

		if quantity > limit:
			overflow.append({"item": item, "quantity": quantity - limit})

	for extra in overflow:
		restored.add_item(extra.item, extra.quantity)

	_inventory = restored
	grid_order.clear()
	var order = data.get("grid_order", [])

	if order is Array and order.all(func(key): return key is String):
		grid_order.assign(order)

	changed.emit()

func arrange_grid(order: Array[String]) -> bool:
	var file := FileAccess.open(LAYOUT_SAVE + ".tmp", FileAccess.WRITE)

	if file == null:
		return false

	file.store_string(JSON.stringify(order))
	file.flush()
	var error := file.get_error()

	file.close()

	if (
		error != OK
		or (
			DirAccess.rename_absolute(
				ProjectSettings.globalize_path(LAYOUT_SAVE + ".tmp"),
				ProjectSettings.globalize_path(LAYOUT_SAVE)
			)
			!= OK
		)
	):
		return false

	grid_order.assign(order)
	changed.emit()

	return true
