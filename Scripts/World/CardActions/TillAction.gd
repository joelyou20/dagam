extends WorldCardAction
@export var tool_item := "mattock"

func supports(item: String, _manager: Node) -> bool:
	return item == tool_item

func available(context: RefCounted) -> bool:
	return context.manager.farming.can_till(
		context.point, context.scene, context.manager, tool_item
	)

func perform(context: RefCounted) -> Dictionary:
	return context.manager.farming.till(context.point, context.scene, context.manager, tool_item)
