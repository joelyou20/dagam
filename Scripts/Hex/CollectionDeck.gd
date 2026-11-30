extends RefCounted
## One twenty-card deck. Starter copies remain available as training loans.
const SIZE := 20
const COPY_LIMIT := 2
var starter: Array = JSON.parse_string(
	FileAccess.get_file_as_string("res://Resources/Hex/item_starter_deck.json")
)
var cards: Array = []

func _init() -> void:
	cards = starter.duplicate()

func available(id: String, manager: Node) -> int:
	return maxi(manager.quantity(id), COPY_LIMIT if id in starter else 0)

func add(id: String, manager: Node) -> bool:
	if (
		not manager.cards.has(id)
		or cards.size() >= SIZE
		or cards.count(id) >= mini(COPY_LIMIT, available(id, manager))
	):
		return false

	cards.append(id)

	return true

func valid(data: Variant, manager: Node) -> bool:
	if not data is Array or data.size() > SIZE:
		return false

	for id in data:
		if not id is String or not manager.cards.has(id) or data.count(id) > COPY_LIMIT:
			return false

	return true

func playable(manager: Node) -> Array:
	var result: Array = []

	for id in cards:
		if manager.cards.has(id) and result.count(id) < mini(COPY_LIMIT, available(id, manager)):
			result.append(id)

	for id in starter:
		while result.size() < SIZE and result.count(id) < COPY_LIMIT:
			result.append(id)

	return result
