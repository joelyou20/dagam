extends RefCounted
const Stamina = preload("res://Scripts/Player/StaminaSystem.gd")
var state: Dictionary = fresh()

static func fresh() -> Dictionary:
	return {"day": 1, "serial": 0, "stamina": Stamina.MAX_STAMINA, "food_restored": 0, "flags": {}}

func natural_id(entry: Dictionary, renewable: Array, scene: String = "") -> String:
	return (
		scene
		+ "::"
		+ entry.id
		+ ("/day-%d" % state.day if entry.item in renewable and state.day > 1 else "")
	)

func valid(data: Variant) -> bool:
	if not data is Dictionary:
		return false

	for key in ["day", "serial", "stamina", "food_restored"]:
		var number = data.get(key)

		if (
			not (number is int or number is float)
			or not is_finite(float(number))
			or number < 0
			or number != int(number)
		):
			return false

	if not data.get("flags") is Dictionary:
		return false

	for key in data.flags:
		if not key is String or key.is_empty() or not data.flags[key] is bool:
			return false

	return (
		data.day >= 1
		and data.stamina <= Stamina.MAX_STAMINA
		and data.food_restored <= Stamina.FOOD_DAILY_CAP
	)
