extends RefCounted
const TRANSFORM_COST := 10
const MAX_STAMINA := 100
const FOOD_DAILY_CAP := 30
var state: Dictionary

func _init(data: Dictionary) -> void:
	state = data

func eat(definition: String, manager: Node) -> Dictionary:
	var recovery: int = manager.items.get(definition, {}).get("stamina_restore", 0)
	var food: Array = manager.ledger.bag(definition)

	if recovery <= 0 or food.is_empty():
		return failure("You do not have this food in physical definition.")

	if state.stamina >= MAX_STAMINA:
		return failure("Your stamina is already full.")

	if state.food_restored >= FOOD_DAILY_CAP:
		return failure("Food cannot restore more stamina today. Sleep to recover.")

	var restored := mini(
		recovery, mini(MAX_STAMINA - state.stamina, FOOD_DAILY_CAP - state.food_restored)
	)

	food[0].state = "spent"
	state.stamina += restored
	state.food_restored += restored

	return {"ok": true, "restored": restored, "message": "Restored %d stamina." % restored}

func failure(message: String) -> Dictionary:
	return {"ok": false, "message": message}

func spend_transform() -> bool:
	if state.stamina < TRANSFORM_COST:
		return false

	state.stamina -= TRANSFORM_COST

	return true

func reset_day() -> void:
	state.stamina = MAX_STAMINA
	state.food_restored = 0
