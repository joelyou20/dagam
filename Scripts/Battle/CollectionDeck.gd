extends RefCounted
## One twenty-card deck. Starter copies remain available as training loans.
const SIZE := 20
const COPY_LIMIT := 2
var starter: Array = JSON.parse_string(
	FileAccess.get_file_as_string("res://Resources/Battle/item_starter_deck.json")
)
var entries: Array = []
var active := "deck-1"
var next_id := 2
var cards: Array:
	get:
		return current().cards
	set(value):
		current().cards = value

func _init() -> void:
	entries = [{"id": active, "name": "Starter", "cards": starter.duplicate()}]

func current() -> Dictionary:
	for entry in entries:
		if entry.id == active:
			return entry

	return {}

func create() -> bool:
	if entries.size() >= 16:
		return false

	var title := "Deck %d" % next_id

	while entries.any(func(entry): return entry.name.nocasecmp_to(title) == 0):
		next_id += 1
		title = "Deck %d" % next_id

	active = "deck-%d" % next_id
	entries.append({"id": active, "name": title, "cards": []})
	next_id += 1

	return true

func select(id: String) -> bool:
	if not entries.any(func(entry): return entry.id == id):
		return false

	active = id

	return true

func rename(value: String) -> bool:
	value = value.strip_edges()

	if value.is_empty() or value.length() > 32:
		return false

	if entries.any(func(entry): return entry.id != active and entry.name.nocasecmp_to(value) == 0):
		return false

	current().name = value

	return true

func delete() -> bool:
	if entries.size() <= 1:
		return false

	entries.erase(current())
	active = entries[0].id

	return true

func save() -> Dictionary:
	return {"active": active, "next_id": next_id, "entries": entries.duplicate(true)}

func restore(data: Dictionary) -> void:
	active = data.active
	next_id = int(data.next_id)
	entries = data.entries.duplicate(true)

func valid_library(data: Variant, has_card: Callable) -> bool:
	if not data is Dictionary or not data.get("entries") is Array:
		return false

	if data.entries.is_empty() or data.entries.size() > 16 or not data.get("active") is String:
		return false

	var serial = data.get("next_id")
	var used := {}

	if (
		not (serial is int or serial is float)
		or not is_finite(float(serial))
		or serial < 2
		or serial != int(serial)
	):
		return false

	for entry in data.entries:
		if not _valid_entry(entry, int(serial), has_card) or used.has(entry.id):
			return false

		used[entry.id] = true

	return used.has(data.active)

func available(id: String, owned_quantity: Callable) -> int:
	return maxi(int(owned_quantity.call(id)), COPY_LIMIT if id in starter else 0)

func add(id: String, has_card: Callable, owned_quantity: Callable) -> bool:
	if (
		not has_card.call(id)
		or cards.size() >= SIZE
		or cards.count(id) >= mini(COPY_LIMIT, available(id, owned_quantity))
	):
		return false

	cards.append(id)

	return true

func valid(data: Variant, has_card: Callable) -> bool:
	if not data is Array or data.size() > SIZE:
		return false

	for id in data:
		if not id is String or not has_card.call(id) or data.count(id) > COPY_LIMIT:
			return false

	return true

func playable(has_card: Callable, owned_quantity: Callable) -> Array:
	var result: Array = []

	for id in cards:
		if has_card.call(id) and result.count(id) < mini(COPY_LIMIT, available(id, owned_quantity)):
			result.append(id)

	for id in starter:
		while result.size() < SIZE and result.count(id) < COPY_LIMIT:
			result.append(id)

	return result

func _valid_entry(entry: Variant, serial: int, has_card: Callable) -> bool:
	if not entry is Dictionary or not entry.get("id") is String or not entry.get("name") is String:
		return false

	var suffix: String = entry.id.trim_prefix("deck-")

	return (
		entry.id.begins_with("deck-")
		and suffix.is_valid_int()
		and int(suffix) >= 1
		and int(suffix) < serial
		and not entry.name.strip_edges().is_empty()
		and entry.name.length() <= 32
		and valid(entry.get("cards"), has_card)
	)
