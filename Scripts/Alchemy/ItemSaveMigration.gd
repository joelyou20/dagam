extends RefCounted
const ALIASES := {"wildflower": "flower", "river-fish": "carp"}

static func upgrade(source: Dictionary, manager: Node) -> Dictionary:
	if source.is_empty():
		return {
			"version": 2,
			"collection": {},
			"consumed": {},
			"discoveries": {},
			"objects": {},
			"homestead": manager.Homestead.fresh(),
			"archive": {},
			"wildlife": {"rolls": {}}
		}

	if source.get("version") != 1:
		return source.duplicate(true)

	for name in ["collection", "consumed", "discoveries"]:
		if not source.get(name) is Dictionary:
			return source

	for name in ["archive", "objects"]:
		if source.has(name) and not source[name] is Dictionary:
			return source

	var old = JSON.parse_string(
		FileAccess.get_file_as_string("res://Resources/Alchemy/Archive/foundations-v1.json")
	)
	var known: Array = old.cards.map(func(card): return card.id)

	for id in source.collection:
		var count = source.collection[id]

		if (
			(not id in known and not manager.cards.has(id))
			or not (count is int or count is float)
			or count <= 0
			or not is_finite(float(count))
			or int(count) != count
		):
			return source

	var data := source.duplicate(true)
	var archive: Dictionary = data.get("archive", {}).duplicate(true)

	for name in ["collection", "objects"]:
		if archive.has(name) and not archive[name] is Dictionary:
			return source

	archive["collection"] = archive.get("collection", {}).duplicate(true)
	archive["objects"] = archive.get("objects", {}).duplicate(true)
	archive["discoveries"] = data.get("discoveries", {}).duplicate(true)
	var active := {}

	for id in data.get("collection", {}):
		if manager.cards.has(id):
			active[id] = data.collection[id]
		else:
			archive.collection[id] = data.collection[id]

	data.collection = active

	if data.has("objects") and not data.objects is Dictionary:
		return source

	var objects: Dictionary = data.get("objects", {}).duplicate(true)

	for id in objects.keys():
		var object = objects[id]

		if not object is Dictionary:
			return source

		var key: String = object.get("item", object.get("form", ""))

		key = ALIASES.get(key, key)
		object.erase("form")
		object.item = key

		if (
			not manager.items.has(key)
			or (object.get("state") == "card" and not manager.cards.has(object.get("card", "")))
		):
			archive.objects[id] = object.duplicate(true)
			objects.erase(id)
		elif not str(object.get("card", "")).is_empty() and not manager.cards.has(object.card):
			object.card = ""

	data.objects = objects
	var consumed := {}

	for id in data.get("consumed", {}):
		var key: String = ALIASES.get(data.consumed[id], data.consumed[id])

		if manager.items.has(key):
			consumed[id] = key

	data.consumed = consumed
	data.discoveries = {}

	for id in active:
		var key: String = manager.cards[id].item_id

		data.discoveries[key] = [id]

	data.archive = archive
	data.wildlife = {"rolls": {}}
	data.version = 2

	return data
