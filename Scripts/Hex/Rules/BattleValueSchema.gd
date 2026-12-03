class_name HexBattleValueSchema
extends RefCounted
## Pure checks shared by the native command and save boundaries.

static func integer(value: Variant, minimum := -2147483648) -> bool:
	return (
		(value is int or value is float)
		and is_finite(float(value))
		and value >= minimum
		and float(value) == floorf(float(value))
	)

static func side(value: Variant) -> bool:
	return integer(value, 0) and value <= 1

static func slot(value: Variant, count := 6) -> bool:
	return integer(value, 0) and value < count

static func json_tree(value: Variant, depth := 0) -> bool:
	if depth >= 100:
		return false

	if value == null or value is bool or value is String or value is StringName:
		return true

	if value is int or value is float:
		return is_finite(float(value))

	if value is Array:
		return value.all(func(child): return json_tree(child, depth + 1))

	if value is Dictionary:
		return value.keys().all(
			func(key):
				return (key is String or key is StringName) and json_tree(value[key], depth + 1)
		)

	return false
