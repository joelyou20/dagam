extends WorldCardAction
const Stamina = preload("res://Scripts/Player/StaminaSystem.gd")

func applies_to_card(card: CardResource) -> bool:
	return card.stamina_restore > 0

func can_execute(context: WorldCardUseContext) -> bool:
	return context.stamina < Stamina.MAX_STAMINA and context.food_restored < Stamina.FOOD_DAILY_CAP

func execute(context: WorldCardUseContext) -> Dictionary:
	return context.eat.call()
