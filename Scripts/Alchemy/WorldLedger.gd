extends RefCounted
const Stamina = preload("res://Scripts/Player/StaminaSystem.gd")
## World sources stay physical; collected cards have independent ledger entries.
var objects: Dictionary = {}

func capture(id: String, object_key: String, manager: Node) -> Dictionary:
	var object: Dictionary = objects.get(id, {})

	if not object.is_empty() and (object.state != "physical" or object.get("studied", false)):
		return failure("That object has already been studied or is unavailable.")

	if object.is_empty():
		object = {
			"id": id,
			"item": object_key,
			"state": "physical",
			"card": "",
			"position": [],
			"scene": ""
		}

	if object.item != object_key:
		return failure("The object's type has changed.")

	if manager.progress.state.stamina < Stamina.TRANSFORM_COST:
		return failure("Not enough stamina to transform. Sleep or eat to recover.")

	var card: Dictionary = manager.card_for_item(object_key)

	if card.is_empty():
		return failure("This object has no matching card yet.")

	Stamina.new(manager.progress.state).spend_transform()
	object.studied = true
	objects[id] = object
	# A copy belongs to the collection; the source keeps its position and collision.
	grant(object_key, 1, manager)

	return {"ok": true, "card": card, "object": id}

func materialize(id: String, point: Vector2, scene: String, manager: Node) -> Dictionary:
	if not objects.has(id) or not objects[id].state == "card":
		return failure("This object is not in your collection.")

	var object: Dictionary = objects[id]

	if object.state == "card":
		manager.collection[object.card] -= 1

		if manager.collection[object.card] == 0:
			manager.collection.erase(object.card)

	object.state = "physical"
	object.position = [point.x, point.y]
	object.scene = scene
	object.placed = true
	manager.consumed.erase(id)

	return {"ok": true, "object": id}

func owned(card_id: String) -> Array:
	return objects.values().filter(
		func(object): return object.state == "card" and object.card == card_id
	)

func rock_at(point: Vector2, radius: float = WorldGrid.CELL_SIZE * 0.64) -> bool:
	for object in objects.values():
		if object.state != "physical" or object.item != "rock" or object.position.size() != 2:
			continue

		var position: Array = object.position

		if Vector2(position[0] - point.x, position[1] - point.y).length() <= radius:
			return true

	return false

func restore(data: Dictionary, _manager: Node) -> void:
	objects = data.get("objects", {}).duplicate(true)

func valid(data: Dictionary, manager: Object) -> bool:
	if not data.get("objects") is Dictionary:
		return false

	var quantities := {}

	for id in data.get("objects", {}):
		var object = data.objects[id]

		if not _valid_object(id, object, manager):
			return false

		if object.state == "card":
			quantities[object.card] = int(quantities.get(object.card, 0)) + 1

	if quantities.size() != data.collection.size():
		return false

	return quantities.keys().all(
		func(id): return int(quantities[id]) == int(data.collection.get(id, -1))
	)

func _valid_object(id: Variant, object: Variant, manager: Object) -> bool:
	if not id is String or not object is Dictionary:
		return false

	if object.get("id") != id or not manager.items.has(object.get("item")):
		return false

	if not object.get("state") in ["card", "physical", "spent"]:
		return false

	if not object.get("position") is Array or not object.get("scene") is String:
		return false

	var card = object.get("card", "")

	if card != "" and not manager.eligible_cards(object.item).any(func(c): return c.id == card):
		return false

	return (
		(object.state != "card" or card != "")
		and _valid_metadata(object)
		and (not object.get("spawned_sprite", false) or _valid_anchor(object.get("anchor")))
		and object.position.size() in [0, 2]
		and object.position.all(
			func(value): return (value is int or value is float) and is_finite(float(value))
		)
	)

func failure(message: String) -> Dictionary:
	return {"ok": false, "message": message}

func item_at(kind: String, point: Vector2) -> bool:
	return objects.values().any(
		func(object):
			return (
				object.state == "physical"
				and object.item == kind
				and object.position.size() == 2
				and (
					WorldGrid.position_of(object.position).distance_to(point)
					< WorldGrid.CELL_SIZE * 0.4
				)
			)
	)

func _valid_anchor(anchor: Variant) -> bool:
	return anchor is Array and anchor.size() == 2 and anchor.all(_finite_coordinate)

func _finite_coordinate(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

func spend(card_id: String, manager: Node, amount := 1) -> bool:
	var copies := owned(card_id)

	if amount < 1 or copies.size() < amount or manager.quantity(card_id) < amount:
		return false

	for object in copies.slice(0, amount):
		object.state = "spent"

	manager.collection[card_id] -= amount

	if manager.collection[card_id] == 0:
		manager.collection.erase(card_id)

	return true

func grant(item_id: String, amount: int, manager: Node) -> bool:
	var card: Dictionary = manager.card_for_item(item_id)

	if card.is_empty() or amount < 0:
		return false

	for index in range(amount):
		manager.progress.state.serial += 1
		var id := "card/grant/%d" % int(manager.progress.state.serial)

		objects[id] = {
			"id": id, "item": item_id, "state": "card", "card": card.id, "position": [], "scene": ""
		}
		manager.collection[card.id] = manager.quantity(card.id) + 1

	manager.discoveries[item_id] = [card.id]
	manager.seen_items[item_id] = true

	return true

func _valid_metadata(object: Dictionary) -> bool:
	var day = object.get("generation_day", 0)

	return (
		["studied", "placed", "spawned_sprite"].all(
			func(key): return object.get(key, false) is bool
		)
		and (day is int or day is float)
		and object.get("source_id", "") is String
		and _valid_footprint(object.get("footprint", [1, 1]))
		and is_finite(float(day))
		and day >= 0
		and day == floorf(float(day))
	)

func _valid_footprint(value: Variant) -> bool:
	if not value is Array or value.size() != 2:
		return false

	for number in value:
		if not (number is int or number is float) or not is_finite(float(number)):
			return false

		if number < 1 or number > 64 or number != int(number):
			return false

	return true

func move_spawned_sprite(id: String, point: Vector2, scene: String) -> bool:
	var record: Dictionary = objects.get(id, {})

	if (
		record.is_empty()
		or not record.get("spawned_sprite", false)
		or record.state != "physical"
		or record.scene != scene
		or not point.is_finite()
		or not WorldGrid.aligned(point, WorldGrid.get_placed_object_size_in_cells(record))
	):
		return false

	record.position = [point.x, point.y]

	return true
