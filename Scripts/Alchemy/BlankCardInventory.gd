class_name BlankCardInventory
extends RefCounted

static var _basic: BlankCardResource
var _counts: Dictionary = {}

static func basic() -> BlankCardResource:
	if _basic == null:
		_basic = load("res://Resources/BlankCards/basic.tres") as BlankCardResource

	return _basic

static func types() -> Array[BlankCardResource]:
	return [basic()]

func quantity(card: BlankCardResource) -> int:
	return int(_counts.get(card.id, 0))

func grant(card: BlankCardResource, amount: int) -> bool:
	if card not in types() or amount <= 0 or amount > 2147483647 - quantity(card):
		return false

	_counts[card.id] = quantity(card) + amount

	return true

func spend(card: BlankCardResource) -> bool:
	var count := quantity(card)

	if count == 0:
		return false

	if count == 1:
		_counts.erase(card.id)
	else:
		_counts[card.id] = count - 1

	return true

func snapshot() -> Dictionary:
	return _counts.duplicate()

func restore(data: Dictionary) -> void:
	_counts = data.duplicate()

static func valid_snapshot(data: Variant) -> bool:
	if not data is Dictionary:
		return false

	for id in data:
		var amount = data[id]

		if not types().any(func(card): return card.id == id):
			return false

		if not (amount is int or amount is float) or not is_finite(float(amount)):
			return false

		if amount < 1 or amount > 2147483647 or amount != int(amount):
			return false

	return true
