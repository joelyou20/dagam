extends RefCounted
## Adapts existing item and Alchemy ownership; arranging slots never moves ownership.
const MINIMUM_SLOTS := 36
var entries: Dictionary = {}
var order: Array[String] = []

func refresh() -> void:
	entries.clear()
	var items := InventoryManager.get_inventory().slots

	for index in range(items.size()):
		var slot: InventorySlotData = items[index]

		if not slot.is_empty():
			var key := "item/%d" % index

			entries[key] = {
				"key": key,
				"kind": "resource",
				"name": slot.item.name,
				"description": slot.item.description,
				"quantity": slot.quantity,
				"texture": slot.item.icon,
				"item": slot.item
			}

	if not AlchemyManager.legacy_catalog_enabled:
		_add_farm_items()

	order.assign(InventoryManager.grid_order)
	var used := {}

	for index in range(order.size()):
		var key := order[index]

		if not entries.has(key) or used.has(key):
			order[index] = ""
		elif key != "":
			used[key] = true

	for key in entries:
		if not used.has(key):
			var empty := order.find("")

			if empty >= 0:
				order[empty] = key
			else:
				order.append(key)

	while order.size() < MINIMUM_SLOTS or order.size() % 12 != 0:
		order.append("")

func _add_farm_items() -> void:
	var seeds: int = AlchemyManager.homestead.state.seeds

	if seeds > 0:
		entries["seed/carrot"] = {
			"key": "seed/carrot",
			"kind": "seed",
			"name": "Carrot seeds",
			"description": "Plant in prepared soil. Grows into a carrot in two days.",
			"quantity": seeds,
			"texture": AlchemyManager.sprite("carrot-seeds")
		}

	for object in AlchemyManager.ledger.bag():
		var key: String = "item/" + object.item

		if not entries.has(key):
			var definition: Dictionary = AlchemyManager.items[object.item]

			entries[key] = {
				"key": key,
				"kind": "item",
				"name": definition.name,
				"card_rules": AlchemyManager.card_for_item(object.item).get("rules", ""),
				"flavour_text": definition.get("flavour_text", ""),
				"description":
				(
					("Restores %d stamina" % definition.stamina_restore)
					if definition.get("stamina_restore", 0) > 0
					else ""
				),
				"quantity": 0,
				"texture": AlchemyManager.sprite(object.item),
				"objects": []
			}

		entries[key].quantity += 1
		entries[key].objects.append(object.id)

func move(from: int, to: int) -> bool:
	if from < 0 or to < 0 or from >= order.size() or to >= order.size() or from == to:
		return false

	if order[from].is_empty():
		return false

	var previous := order.duplicate()
	var key := order[from]

	order[from] = order[to]
	order[to] = key

	if not InventoryManager.arrange_grid(order):
		order.assign(previous)

		return false

	return true

func organize() -> bool:
	var sorted := entries.keys()

	sorted.sort_custom(
		func(a, b): return str(entries[a].name).naturalnocasecmp_to(entries[b].name) < 0
	)
	var arranged: Array[String] = []

	arranged.assign(sorted)
	arranged.resize(order.size())

	if not InventoryManager.arrange_grid(arranged):
		return false

	order = arranged

	return true

func entry(index: int) -> Dictionary:
	return entries.get(order[index], {}) if index >= 0 and index < order.size() else {}
