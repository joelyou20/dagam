extends RefCounted
## Owns individual card copies and their counts.
var _copies: Dictionary = {}
var _counts: Dictionary = {}

func quantity(card_id: String) -> int:
	return int(_counts.get(card_id, 0))

func counts_snapshot() -> Dictionary:
	return _counts.duplicate()

func copies_snapshot() -> Dictionary:
	return _copies.duplicate(true)

func owned_object_keys() -> Array:
	var keys := {}

	for copy in _copies.values():
		keys[copy.item] = true

	return keys.keys()

func owned_copies(card_id: String) -> Array[Dictionary]:
	var copies: Array[Dictionary] = []

	for copy in _copies.values():
		if copy.card == card_id:
			copies.append(copy.duplicate(true))

	return copies

func restore(copies: Dictionary) -> void:
	_copies.clear()
	_counts.clear()

	for copy in copies.values():
		add_copy(copy.duplicate(true))

func add_copy(copy: Dictionary) -> void:
	_copies[copy.id] = copy
	_counts[copy.card] = quantity(copy.card) + 1

func take_copy(id: String) -> Dictionary:
	var copy: Dictionary = _copies.get(id, {})

	if copy.is_empty():
		return {}

	_copies.erase(id)
	var remaining := quantity(copy.card) - 1

	if remaining == 0:
		_counts.erase(copy.card)
	else:
		_counts[copy.card] = remaining

	return copy

func take_copies(card_id: String, amount: int) -> Array[Dictionary]:
	var removed: Array[Dictionary] = []

	if amount < 1 or quantity(card_id) < amount:
		return removed

	for copy in owned_copies(card_id).slice(0, amount):
		removed.append(take_copy(copy.id))

	return removed
