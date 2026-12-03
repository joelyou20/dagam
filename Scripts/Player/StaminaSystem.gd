extends RefCounted
const TRANSFORM_COST := 10
const MAX_STAMINA := 100
const FOOD_DAILY_CAP := 30
var state: Dictionary

func _init(data: Dictionary) -> void:
	state = data

func eat(card: CardResource, consume_card: Callable) -> Dictionary:
	var recovery := card.stamina_restore if card != null else 0

	if recovery <= 0:
		return failure("You do not have this food card.")

	if state.stamina >= MAX_STAMINA:
		return failure("Your stamina is already full.")

	if state.food_restored >= FOOD_DAILY_CAP:
		return failure("Food cannot restore more stamina today. Sleep to recover.")

	var restored := mini(
		recovery, mini(MAX_STAMINA - state.stamina, FOOD_DAILY_CAP - state.food_restored)
	)

	if not consume_card.call():
		return failure("You do not have this food card.")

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
