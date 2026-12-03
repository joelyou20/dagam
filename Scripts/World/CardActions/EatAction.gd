extends WorldCardAction
const Stamina = preload("res://Scripts/Player/StaminaSystem.gd")

func supports(card: CardResource) -> bool:
	return card.stamina_restore > 0

func available(context: WorldCardUseContext) -> bool:
	return context.stamina < Stamina.MAX_STAMINA and context.food_restored < Stamina.FOOD_DAILY_CAP

func execute(context: WorldCardUseContext) -> Dictionary:
	return context.eat.call()
