extends RefCounted
## Content-specific activity wiring stays outside collection persistence.

static func accept(request: ItemDelivery, flags: Node) -> Dictionary:
	if request == null or request.accepted_key.is_empty():
		return {"ok": false, "message": "There is no delivery request here."}

	flags.set_flag(request.accepted_key)

	return {"ok": true}

static func commands(
	request: ItemDelivery, flags: Node, sleep: Callable, delivery: Callable
) -> Dictionary:
	var result := {"sleep": sleep}

	if request != null:
		result.accept = accept.bind(request, flags)
		result.deliver = delivery

	return result

static func reconcile(
	request: ItemDelivery, flags: Node, accept_quest: Callable, validate_quests: Callable
) -> void:
	if request == null or request.quest == null:
		return

	if flags.is_flag_set(request.accepted_key):
		accept_quest.call(request.quest.id)
		validate_quests.call()
