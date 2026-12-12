class_name CutCardAction
extends CardAction
@export var target_world_keys: Array[String] = []

func can_execute(context: CardActionContext) -> bool:
	return context.cut.is_valid() and not _target_id(context).is_empty()

func execute(context: CardActionContext) -> Dictionary:
	var id := _target_id(context)

	if id.is_empty() or not context.cut.is_valid():
		return {"ok": false}

	return context.cut.call(context.card.id, id, context.scene)

func _target_id(context: CardActionContext) -> String:
	if not context.point.is_finite() or context.owned_copies.is_empty():
		return ""

	for source in context.sources:
		if (
			source.get("cuttable", false)
			and source.item in target_world_keys
			and source.state == "physical"
			and source.position.size() == 2
			and GridUtil.overlap(
				context.point,
				Vector2i.ONE,
				GridUtil.position_of(source.position),
				source.size_in_cells
			)
		):
			return source.id

	return ""
