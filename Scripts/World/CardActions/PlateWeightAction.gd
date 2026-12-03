extends WorldCardAction
@export var items: Array[String] = ["rock"]
@export var plate_item := "pressure-plate"

func supports(item: String, _manager: Node) -> bool:
	return item in items

func available(context: RefCounted) -> bool:
	if (
		not context.point.is_finite()
		or not WorldGrid.can_place(context.point, WorldGrid.footprint(context.item_id))
	):
		return false

	return context.manager.ledger.objects.values().any(
		func(object):
			return (
				object.state == "physical"
				and object.item == plate_item
				and object.scene == context.scene
				and object.position.size() == 2
				and WorldGrid.overlap(
					context.point,
					WorldGrid.footprint(context.item_id),
					WorldGrid.position_of(object.position),
					WorldGrid.object_footprint(object)
				)
			)
	)

func perform(context: RefCounted) -> Dictionary:
	var copies: Array = context.manager.ledger.owned(context.card_id)

	if copies.is_empty():
		return {"ok": false}

	return context.manager.ledger.materialize(
		copies[0].id, context.point, context.scene, context.manager
	)
