extends RefCounted
const Stamina = preload("res://Scripts/Player/StaminaSystem.gd")
## An object keeps its card binding while moving between world, bag and collection.
var objects: Dictionary = {}

func capture(id: String, definition: String, manager: Node) -> Dictionary:
	var object: Dictionary = objects.get(id, {})

	if not object.is_empty() and object.state != "physical":
		return failure("That object is no longer here.")

	if object.is_empty():
		object = {
			"id": id,
			"item": definition,
			"state": "physical",
			"card": "",
			"position": [],
			"scene": ""
		}

	if object.item != definition:
		return failure("The object's definition has changed.")

	if manager.homestead.state.stamina < Stamina.TRANSFORM_COST:
		return failure("Not enough stamina to transform. Sleep or eat to recover.")

	if object.card.is_empty():
		var card: Dictionary = manager.card_for_item(definition)

		if card.is_empty():
			return failure("This object has no card definition yet.")

		object.card = card.id

	Stamina.new(manager.homestead.state).spend_transform()
	object.state = "card"
	objects[id] = object
	manager.collection[object.card] = manager.quantity(object.card) + 1
	manager.consumed[id] = definition

	if not manager.discoveries.has(definition):
		manager.discoveries[definition] = []

	if not object.card in manager.discoveries[definition]:
		manager.discoveries[definition].append(object.card)

	return {"ok": true, "card": manager.cards[object.card], "object": id}

func materialize(id: String, point: Vector3, scene: String, manager: Node) -> Dictionary:
	if not objects.has(id) or not objects[id].state in ["card", "bag"]:
		return failure("This object is not in your collection or bag.")

	var object: Dictionary = objects[id]

	if object.state == "card":
		manager.collection[object.card] -= 1

		if manager.collection[object.card] == 0:
			manager.collection.erase(object.card)

	object.state = "physical"
	object.position = [point.x, point.y, point.z]
	object.scene = scene
	object.placed = true
	manager.consumed.erase(id)

	return {"ok": true, "object": id}

func take(id: String, definition: String, manager: Node) -> Dictionary:
	var object: Dictionary = objects.get(id, {})

	if object.is_empty():
		object = {
			"id": id,
			"item": definition,
			"state": "physical",
			"card": "",
			"position": [],
			"scene": ""
		}

	if object.state != "physical" or object.item != definition:
		return failure("That object is no longer here.")

	object.state = "spent" if definition == "carrot-seeds" else "bag"

	if definition == "carrot-seeds":
		manager.homestead.state.seeds += 1

	objects[id] = object
	manager.consumed[id] = definition

	return {"ok": true, "object": id}

func owned(card_id: String) -> Array:
	return objects.values().filter(
		func(object): return object.state == "card" and object.card == card_id
	)

func bag(definition: String = "") -> Array:
	return objects.values().filter(
		func(object):
			return object.state == "bag" and (definition.is_empty() or object.item == definition)
	)

func rock_at(point: Vector3, radius: float = WorldGrid.CELL_SIZE * 0.64) -> bool:
	for object in objects.values():
		if object.state != "physical" or object.item != "rock" or object.position.size() != 3:
			continue

		var position: Array = object.position

		if (
			absf(position[1] - point.y) <= 0.15
			and Vector2(position[0] - point.x, position[2] - point.z).length() <= radius
		):
			return true

	return false

func restore(data: Dictionary, manager: Node) -> void:
	objects = data.get("objects", {}).duplicate(true)

	if data.has("objects"):
		return
	# Older collection saves did not retain individual bindings. Assign each owned
	# copy a deterministic eligible origin once, without changing its card identity.

	for card_id in manager.collection:
		var matching: Array = manager.items.keys().filter(
			func(definition):
				return manager.eligible_cards(definition).any(func(card): return card.id == card_id)
		)

		matching.sort()
		var recorded := matching.filter(
			func(definition): return card_id in manager.discoveries.get(definition, [])
		)

		if not recorded.is_empty():
			matching = recorded

		for index in range(manager.quantity(card_id)):
			var id := "inherited/%s/%d" % [card_id, index]

			objects[id] = {
				"id": id,
				"item": matching[0],
				"state": "card",
				"card": card_id,
				"position": [],
				"scene": ""
			}

func valid(data: Dictionary, manager: Node) -> bool:
	if not data.get("objects", {}) is Dictionary:
		return false

	var quantities := {}

	for id in data.get("objects", {}):
		var object = data.objects[id]

		if not _valid_object(id, object, manager):
			return false

		if object.state == "card":
			quantities[object.card] = int(quantities.get(object.card, 0)) + 1

	if not data.has("objects"):
		return true

	if quantities.size() != data.collection.size():
		return false

	return quantities.keys().all(
		func(id): return int(quantities[id]) == int(data.collection.get(id, -1))
	)

func _valid_object(id: Variant, object: Variant, manager: Node) -> bool:
	if not id is String or not object is Dictionary:
		return false

	if object.get("id") != id or not manager.items.has(object.get("item")):
		return false

	if not object.get("state") in ["card", "physical", "bag", "spent"]:
		return false

	if not object.get("position") is Array or not object.get("scene") is String:
		return false

	var card = object.get("card", "")

	if card != "" and not manager.eligible_cards(object.item).any(func(c): return c.id == card):
		return false

	return (
		(object.state != "card" or card != "")
		and (not object.get("wildlife", false) or _valid_anchor(object.get("anchor")))
		and object.position.size() in [0, 3]
		and object.position.all(
			func(value): return (value is int or value is float) and is_finite(float(value))
		)
	)

func failure(message: String) -> Dictionary:
	return {"ok": false, "message": message}

func item_at(kind: String, point: Vector3) -> bool:
	return objects.values().any(
		func(object):
			return (
				object.state == "physical"
				and object.item == kind
				and object.position.size() == 3
				and (
					WorldGrid.position_of(object.position).distance_to(point)
					< WorldGrid.CELL_SIZE * 0.4
				)
			)
	)

func _valid_anchor(anchor: Variant) -> bool:
	return anchor is Array and anchor.size() == 3 and anchor.all(_finite_coordinate)

func _finite_coordinate(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

func return_to_bag(card_id: String, manager: Node) -> Dictionary:
	var copies := owned(card_id)

	if copies.is_empty() or manager.quantity(card_id) < 1:
		return failure("You do not own this card.")

	var object: Dictionary = copies[0]

	manager.collection[card_id] -= 1

	if manager.collection[card_id] == 0:
		manager.collection.erase(card_id)

	# Seed packs join the existing farming stock; other objects enter the bag.

	object.state = "spent" if object.item == "carrot-seeds" else "bag"

	if object.item == "carrot-seeds":
		manager.homestead.state.seeds += 1

	return {"ok": true, "object": object.id, "item": object.item}
