class_name PlayerStamina
extends RefCounted
const INSCRIPTION_COST := 10
var state: PlayerResource

func _init(data: PlayerResource) -> void:
	state = data

func eat(card: CardResource, consume_card: Callable) -> Dictionary:
	var recovery := card.stamina_restore if card != null else 0

	if recovery <= 0:
		return failure("You do not have this food card.")

	if state.stamina >= state.max_stamina:
		return failure("Your stamina is already full.")

	if state.food_restored >= state.food_daily_cap:
		return failure("Food cannot restore more stamina today. Sleep to recover.")

	var restored := mini(
		recovery,
		mini(state.max_stamina - state.stamina, state.food_daily_cap - state.food_restored)
	)

	if not consume_card.call():
		return failure("You do not have this food card.")

	state.stamina += restored
	state.food_restored += restored

	return {"ok": true, "restored": restored, "message": "Restored %d stamina." % restored}

func failure(message: String) -> Dictionary:
	return {"ok": false, "message": message}

func spend_inscription() -> bool:
	if state.stamina < INSCRIPTION_COST:
		return false

	state.stamina -= INSCRIPTION_COST

	return true

func reset_day() -> void:
	state.stamina = state.max_stamina
	state.food_restored = 0
