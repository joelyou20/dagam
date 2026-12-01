extends WorldCardAction

func supports(item: String, manager: Node) -> bool:
	return manager.farming.crop_for_seed(item) != null

func available(context: RefCounted) -> bool:
	return context.manager.farming.can_plant(
		context.point, context.scene, context.item_id, context.manager
	)

func perform(context: RefCounted) -> Dictionary:
	return context.manager.farming.plant(
		context.point, context.scene, context.item_id, context.manager
	)
