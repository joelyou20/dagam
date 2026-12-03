class_name HexBattleResolution
extends RefCounted
## Explicit handlers replace script wrapping. Weak recipients avoid service cycles.
var error := ""
var _match: HexBattleMatchState
var _queries: HexBattleQueries
var _legality: HexBattleLegality
var _events: HexBattleEvents
var _tasks: Dictionary = {}
var _triggers: Dictionary = {}

func _init(
	match_state: HexBattleMatchState,
	queries: HexBattleQueries,
	legality: HexBattleLegality,
	events: HexBattleEvents
) -> void:
	_match = match_state
	_queries = queries
	_legality = legality
	_events = events

func register_task(
	kind: String, recipient: Object, method: StringName, fields: Dictionary = {}
) -> bool:
	if _tasks.has(kind) or kind.is_empty() or not recipient.has_method(method):
		return false

	_tasks[kind] = {"recipient": weakref(recipient), "method": method, "fields": fields.duplicate()}

	return true

func register_trigger(
	event: String, id: String, priority: int, recipient: Object, method: StringName
) -> bool:
	if id.is_empty() or not recipient.has_method(method):
		return false

	var entries: Array = _triggers.get(event, [])

	if entries.any(func(entry): return entry.id == id):
		return false

	entries.append(
		{"id": id, "priority": priority, "recipient": weakref(recipient), "method": method}
	)
	entries.sort_custom(
		func(a, b): return a.id < b.id if a.priority == b.priority else a.priority < b.priority
	)
	_triggers[event] = entries

	return true

func notify(event: String, details: Dictionary = {}) -> void:
	for handler in _triggers.get(event, []):
		_invoke(handler, details)

func enqueue(task: Dictionary, first := false) -> void:
	if first:
		_match.data.tasks.push_front(task)
	else:
		_match.data.tasks.append(task)

func queue_response(event: Dictionary, job: Dictionary = {"kind": "noop"}) -> void:
	var game := _match.data

	game.serial += 1
	game.stack.append(
		{
			"id": "hf-%d" % game.serial,
			"event": event,
			"job": job,
			"priority": 1 - int(event.actor),
			"passes": 0
		}
	)

func reactions(side: int) -> Array:
	var game := _match.data

	if game.stack.is_empty():
		return []

	var frame: Dictionary = game.stack.back()

	return game.players[side].hand.filter(
		func(card): return not _legality.ambush_options(card, side, frame).is_empty()
	)

func ask(side: int, label: String, options: Array, optional := false, required := false) -> void:
	var game := _match.data
	var available := options.filter(
		func(option):
			var target = _queries.unit(option.get("task", {}).get("target", ""))

			return target == null or _queries.spell_targetable(target)
	)

	if available.is_empty():
		return

	if game.get("effectSource") != null:
		available = available.duplicate(true)

		for option in available:
			if not option.task.get("visualSource"):
				option.task.visualSource = _queries.visual_card(game.effectSource)

	if game.choice != null:
		enqueue(
			{
				"kind": "prompt",
				"owner": side,
				"label": label,
				"options": available,
				"optional": optional,
				"required": required
			},
			true
		)

		return

	if optional:
		available.append({"label": "Skip", "task": {"kind": "noop"}})

	game.choice = {
		"player": side,
		"label": label,
		"options": available,
		"required": required,
		"source": _queries.visual_card(game.get("effectSource"))
	}

func choose(side: int, index: int) -> bool:
	var choice = _match.data.choice

	if choice == null or choice.player != side or index < 0 or index >= choice.options.size():
		return false

	var task: Dictionary = choice.options[index].task

	_match.data.choice = null
	enqueue(task, true)

	return pump()

func pass_response(side: int) -> bool:
	var stack: Array = _match.data.stack

	if stack.is_empty() or stack.back().priority != side:
		return false

	stack.back().passes += 1
	stack.back().priority = 1 - side

	return pump()

func execute(job: Dictionary) -> bool:
	var game := _match.data
	var previous = game.get("effectSource")
	var source = job.get("source")
	var reference = _queries.card(source) if source is String else source

	game.effectSource = (
		job.get("card", reference)
		if job.get("card", reference) != null
		else job.get("visualSource", _queries.unit(job.get("uid", "")))
	)

	if game.effectSource == null:
		game.effectSource = previous

	var batch := _events.begin_batch()

	execute_task(job)
	_events.end_batch(batch)

	if previous != null:
		game.effectSource = previous
	else:
		game.erase("effectSource")

	return error.is_empty()

func supports_task(job: Dictionary) -> bool:
	if not job.get("kind") is String:
		return false

	var key: String = job.kind

	if job.has("op"):
		if not job.op is String:
			return false

		key += "/" + job.op

	return _tasks.has(key)

func task_schema(job: Dictionary) -> Dictionary:
	var key: String = job.kind

	if job.has("op"):
		key += "/" + str(job.op)

	return _tasks.get(key, {}).get("fields", {}).duplicate()

func execute_task(job: Dictionary) -> bool:
	var kind: String = job.kind

	if job.has("op"):
		kind += "/" + str(job.op)

	if not _tasks.has(kind):
		error = "Unsupported native battle task: " + kind

		return false

	_invoke(_tasks[kind], job)

	return error.is_empty()

func pump() -> bool:
	var game := _match.data
	var steps := 0

	error = ""
	notify("refresh")

	while game.winner == null and game.choice == null and steps < 1000:
		steps += 1

		if not game.stack.is_empty():
			var frame: Dictionary = game.stack.back()

			if frame.passes < 2:
				if not reactions(frame.priority).is_empty():
					return true

				frame.passes += 1
				frame.priority = 1 - int(frame.priority)

				continue

			game.stack.pop_back()

			if not execute(frame.job):
				return false
		elif not game.tasks.is_empty():
			if not execute(game.tasks.pop_front()):
				return false
		else:
			break

		notify("refresh")

	if steps >= 1000:
		game.winner = -1
		game.phase = "over"
		_events.log_message("Draw: repeated effect safety limit.")

	return error.is_empty()

func _invoke(handler: Dictionary, payload: Dictionary) -> void:
	var recipient: Object = handler.recipient.get_ref()

	if recipient == null:
		error = "Battle handler was released before resolution"

		return

	recipient.call(handler.method, payload)
