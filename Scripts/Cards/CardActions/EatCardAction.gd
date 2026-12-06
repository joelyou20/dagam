class_name EatCardAction
extends CardAction

func can_execute(context: CardActionContext) -> bool:
	return (
		context.card != null
		and context.card.stamina_restore > 0
		and context.eat.is_valid()
		and context.stamina < context.max_stamina
		and context.food_restored < context.food_daily_cap
	)

func execute(context: CardActionContext) -> Dictionary:
	return context.eat.call()
