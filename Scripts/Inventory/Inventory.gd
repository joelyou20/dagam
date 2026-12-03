class_name Inventory
extends Resource
@export var slots: Array[InventorySlotData] = []

func initialize(slot_count: int) -> void:
	slots.clear()

	for index in range(slot_count):
		slots.append(InventorySlotData.new())

func add_item(item: CardResource, amount: int = 1) -> bool:
	if item == null or amount <= 0:
		return false

	var limit := stack_limit(item)

	for slot in slots:
		if slot.item == item and slot.quantity < limit:
			var added := mini(limit - slot.quantity, amount)

			slot.quantity += added
			amount -= added

			if amount == 0:
				return true

	while amount > 0:
		var empty := slots.find_custom(func(slot): return slot.is_empty())

		if empty < 0:
			empty = slots.size()

			for index in range(12):
				slots.append(InventorySlotData.new())

		var slot: InventorySlotData = slots[empty]

		slot.item = item
		slot.quantity = mini(limit, amount)
		amount -= slot.quantity

	return true

func remove_item(item: CardResource, amount: int = -1) -> bool:
	var matching := slots.filter(func(slot): return slot.item == item and not slot.is_empty())
	var total := 0

	for slot in matching:
		total += slot.quantity

	if item == null or amount == 0 or amount < -1 or total == 0 or amount > total:
		return false

	var remaining := total if amount == -1 else amount

	for slot in matching:
		var removed := mini(slot.quantity, remaining)

		slot.quantity -= removed
		remaining -= removed

		if slot.quantity == 0:
			slot.item = null

		if remaining == 0:
			break

	return true

static func stack_limit(item: CardResource) -> int:
	if item is EquipmentResource:
		return 1

	if item is ConsumableResource:
		return maxi(1, item.max_stack) if item.stackable else 1

	return 999

func get_items() -> Array[InventorySlotData]:
	return slots.filter(func(slot): return not slot.is_empty())

func has_item(item: CardResource) -> bool:
	return (
		item != null
		and slots.any(func(slot): return not slot.is_empty() and slot.item.id == item.id)
	)
