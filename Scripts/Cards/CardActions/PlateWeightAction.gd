extends CardAction
@export var cards: Array[CardResource] = []
@export var plate: CardResource

func applies_to_card(card: CardResource) -> bool:
	return cards.any(func(value): return value.id == card.id)

func can_execute(context: CardActionContext) -> bool:
	if (
		not context.point.is_finite()
		or not context.can_place.is_valid()
		or not context.can_place.call(context.point, context.card.size_in_cells)
	):
		return false

	for source in context.sources:
		if (
			source.item != plate.world_key
			or source.state != "physical"
			or source.position.size() != 2
		):
			continue

		if ZoneGrid.overlap(
			context.point,
			context.card.size_in_cells,
			ZoneGrid.position_of(source.position),
			source.size_in_cells
		):
			return true

	return false

func execute(context: CardActionContext) -> Dictionary:
	if context.owned_copies.is_empty():
		return {"ok": false}

	return context.materialize.call(context.owned_copies[0].id, context.point, context.scene)
