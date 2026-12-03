extends WorldCardAction
@export var cards: Array[CardResource] = []

func applies_to_card(card: CardResource) -> bool:
	return cards.any(func(value): return value.id == card.id)

func origin(context: WorldCardUseContext) -> Dictionary:
	for copy in context.owned_copies:
		if copy.scene == context.scene and copy.position.size() == 2:
			return copy

	return {}

func can_execute(context: WorldCardUseContext) -> bool:
	var copy := origin(context)

	if copy.is_empty() or not context.point.is_finite():
		return false

	var anchor := WorldGrid.position_of(copy.position)

	return (
		WorldGrid.overlap(context.point, Vector2i.ONE, anchor, context.card.footprint)
		and context.can_place.call(anchor, context.card.footprint, copy.id)
	)

func execute(context: WorldCardUseContext) -> Dictionary:
	var copy := origin(context)

	return context.materialize.call(copy.id, WorldGrid.position_of(copy.position), context.scene)
