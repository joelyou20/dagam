class_name ReturnToOriginCardAction
extends CardAction

func origin(context: CardActionContext) -> Dictionary:
	for copy in context.owned_copies:
		if copy.scene == context.scene and copy.position.size() == 2:
			return copy

	return {}

func can_execute(context: CardActionContext) -> bool:
	var copy := origin(context)

	if copy.is_empty() or not context.point.is_finite() or not context.can_place.is_valid():
		return false

	var anchor := ZoneGrid.position_of(copy.position)

	return (
		ZoneGrid.overlap(context.point, Vector2i.ONE, anchor, context.card.size_in_cells)
		and context.can_place.call(anchor, context.card.size_in_cells, copy.id)
	)

func execute(context: CardActionContext) -> Dictionary:
	var copy := origin(context)

	return context.materialize.call(copy.id, ZoneGrid.position_of(copy.position), context.scene)
