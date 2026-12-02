extends RefCounted
## Content-specific activity wiring stays outside collection persistence.

static func accept(region: Resource, flags: Dictionary) -> Dictionary:
	if region.delivery == null or region.delivery.accepted_key.is_empty():
		return {"ok": false, "message": "This region has no delivery request."}

	flags[region.delivery.accepted_key] = true

	return {"ok": true}

static func commands(
	region: Resource, flags: Dictionary, sleep: Callable, delivery: Callable, puzzle: Callable
) -> Dictionary:
	var result := {"sleep": sleep}

	if region.delivery != null:
		result.accept = accept.bind(region, flags)
		result.deliver = delivery

	if region.puzzle != null:
		result.puzzle = puzzle

	return result

static func reconcile(
	region: Resource, flags: Dictionary, accept_quest: Callable, validate_quests: Callable
) -> void:
	if region.delivery == null or region.delivery_quest == null:
		return

	if flags.get(region.delivery.accepted_key, false):
		accept_quest.call(region.delivery_quest.id)
		validate_quests.call()
