extends RefCounted
## Content-specific activity wiring stays outside collection persistence.

static func accept(region: Resource, flags: Node) -> Dictionary:
	if region.delivery == null or region.delivery.accepted_key.is_empty():
		return {"ok": false, "message": "This region has no delivery request."}

	flags.set_flag(region.delivery.accepted_key)

	return {"ok": true}

static func commands(
	region: Resource, flags: Node, sleep: Callable, delivery: Callable
) -> Dictionary:
	var result := {"sleep": sleep}

	if region.delivery != null:
		result.accept = accept.bind(region, flags)
		result.deliver = delivery

	return result

static func reconcile(
	region: Resource, flags: Node, accept_quest: Callable, validate_quests: Callable
) -> void:
	if region.delivery == null or region.delivery_quest == null:
		return

	if flags.is_flag_set(region.delivery.accepted_key):
		accept_quest.call(region.delivery_quest.id)
		validate_quests.call()
