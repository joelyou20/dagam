extends WorldCardAction
@export var items: Array[String] = ["pressure-plate"]

func supports(item: String, _manager: Node) -> bool:
	return item in items

func origin(context: RefCounted) -> Dictionary:
	for object in context.manager.ledger.owned(context.card_id):
		if object.scene == context.scene and object.position.size() == 3:
			return object

	return {}

func available(context: RefCounted) -> bool:
	var object := origin(context)

	if object.is_empty() or not context.point.is_finite():
		return false

	var anchor := WorldGrid.position_of(object.position)
	var size := WorldGrid.footprint(context.item_id)

	return (
		WorldGrid.overlap(context.point, Vector2i.ONE, anchor, size)
		and WorldGrid.can_place(anchor, size, object.id)
	)

func perform(context: RefCounted) -> Dictionary:
	var object := origin(context)

	return context.manager.ledger.materialize(
		object.id, WorldGrid.position_of(object.position), context.scene, context.manager
	)
