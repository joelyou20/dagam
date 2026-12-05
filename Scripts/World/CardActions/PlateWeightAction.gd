extends WorldCardAction
@export var cards: Array[CardResource] = []
@export var plate: CardResource

func applies_to_card(card: CardResource) -> bool:
	return cards.any(func(value): return value.id == card.id)

func can_execute(context: WorldCardUseContext) -> bool:
	if (
		not context.point.is_finite()
		or not context.can_place.call(context.point, context.card.footprint)
	):
		return false

	for source in context.sources:
		if (
			source.item != plate.world_key
			or source.state != "physical"
			or source.position.size() != 2
		):
			continue

		if WorldGrid.overlap(
			context.point,
			context.card.footprint,
			WorldGrid.position_of(source.position),
			WorldGrid.get_placed_object_size_in_cells(source)
		):
			return true

	return false

func execute(context: WorldCardUseContext) -> Dictionary:
	if context.owned_copies.is_empty():
		return {"ok": false}

	return context.materialize.call(context.owned_copies[0].id, context.point, context.scene)
