extends WorldCardAction
const Stamina = preload("res://Scripts/Player/StaminaSystem.gd")

func supports(item: String, manager: Node) -> bool:
	return manager.items[item].get("stamina_restore", 0) > 0

func available(context: RefCounted) -> bool:
	var state: Dictionary = context.manager.progress.state

	return state.stamina < Stamina.MAX_STAMINA and state.food_restored < Stamina.FOOD_DAILY_CAP

func perform(context: RefCounted) -> Dictionary:
	return Stamina.new(context.manager.progress.state).eat(context.item_id, context.manager)
