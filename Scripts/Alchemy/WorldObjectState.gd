extends RefCounted
## Tracks objects that exist or have existed in a zone.
var records: Dictionary = {}

func register_source(
	id: String,
	source_id: String,
	item: String,
	scene: String,
	point: Vector2,
	size_in_cells: Vector2i,
	generation_day: int,
	cuttable: bool
) -> void:
	if not records.has(id):
		records[id] = {
			"id": id,
			"source_id": source_id,
			"item": item,
			"scene": scene,
			"state": "physical",
			"card": "",
			"generation_day": generation_day,
		}

	records[id].position = [point.x, point.y]
	records[id].size_in_cells = [size_in_cells.x, size_in_cells.y]

	if cuttable:
		records[id].cuttable = true
	else:
		records[id].erase("cuttable")

func cut(id: String, scene: String) -> bool:
	var record: Dictionary = records.get(id, {})

	if not record.get("cuttable", false) or record.scene != scene or record.state != "physical":
		return false

	record.state = "spent"

	return true

func inscription_error(id: String, object_key: String) -> String:
	var record: Dictionary = records.get(id, {})

	if record.is_empty():
		return ""

	if record.state != "physical" or record.get("inscribed", false):
		return "That object has already been inscribed or is unavailable."

	return "" if record.item == object_key else "The object's type has changed."

func mark_inscribed(id: String, object_key: String) -> void:
	var record: Dictionary = records.get(
		id,
		{"id": id, "item": object_key, "state": "physical", "card": "", "position": [], "scene": ""}
	)

	record.inscribed = true
	records[id] = record

func evoke_object(record: Dictionary, point: Vector2, scene: String) -> void:
	record.state = "physical"
	record.position = [point.x, point.y]
	record.scene = scene
	record.placed = true
	records[record.id] = record

func remember_spent_objects(spent: Array[Dictionary]) -> void:
	for record in spent:
		record.state = "spent"
		records[record.id] = record

func expire_daily_objects() -> void:
	for record in records.values():
		if (
			record.state == "physical"
			and (record.get("generation_day", 0) > 0 or record.get("spawned_sprite", false))
			and not record.get("placed", false)
		):
			record.state = "spent"

func discard_expired_records(day: int) -> void:
	for id in records.keys():
		var record: Dictionary = records[id]
		var generation: int = record.get("generation_day", 0)

		if (
			record.state == "spent"
			and generation > 0
			and generation < day
			and not record.get("placed", false)
		):
			records.erase(id)

static func is_valid_record(id: Variant, object: Variant, items: Dictionary) -> bool:
	if not id is String or not object is Dictionary:
		return false

	if object.get("id") != id or not items.has(object.get("item")):
		return false

	if not object.get("state") in ["card", "physical", "spent"]:
		return false

	if not object.get("position") is Array or not object.get("scene") is String:
		return false

	var card = object.get("card", "")

	if card != "" and items[object.item].get("card_id", "") != card:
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

static func _valid_anchor(anchor: Variant) -> bool:
	return anchor is Array and anchor.size() == 2 and anchor.all(_finite_coordinate)

static func _finite_coordinate(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _valid_metadata(object: Dictionary) -> bool:
	var day = object.get("generation_day", 0)

	return (
		["inscribed", "studied", "placed", "spawned_sprite", "cuttable"].all(
			func(key): return object.get(key, false) is bool
		)
		and (day is int or day is float)
		and object.get("source_id", "") is String
		and _valid_size_in_cells(object.get("size_in_cells", object.get("footprint", [1, 1])))
		and is_finite(float(day))
		and day >= 0
		and day == floorf(float(day))
	)

static func _valid_size_in_cells(value: Variant) -> bool:
	if not value is Array or value.size() != 2:
		return false

	for number in value:
		if not (number is int or number is float) or not is_finite(float(number)):
			return false

		if number < 1 or number > 64 or number != int(number):
			return false

	return true

func move_spawned_sprite(
	id: String, point: Vector2, scene: String, size_in_cells: Vector2i
) -> bool:
	var record: Dictionary = records.get(id, {})

	if (
		record.is_empty()
		or not record.get("spawned_sprite", false)
		or record.state != "physical"
		or record.scene != scene
		or not point.is_finite()
		or not GridMath.aligned(point, size_in_cells)
	):
		return false

	record.position = [point.x, point.y]

	return true
