extends WorldCardAction

func applies_to_card(card: CardResource) -> bool:
	return card.stamina_restore > 0

func can_execute(context: WorldCardUseContext) -> bool:
	return context.stamina < context.max_stamina and context.food_restored < context.food_daily_cap

func execute(context: WorldCardUseContext) -> Dictionary:
	return context.eat.call()
