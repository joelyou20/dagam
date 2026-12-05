extends RefCounted
## Selection logic consumes a state snapshot and emits intent through narrow ports.
signal command_requested(command: Dictionary)
signal close_requested
signal actions_restored
signal hint_requested(message: String)
signal reaction_requested(response: Dictionary)
var view: RefCounted
var state: Dictionary = {}
var cards_by_id: Dictionary = {}
var selection: Dictionary = {}
var picker_factory: Callable
var revision := 0

func _init(target_view: RefCounted, picker: Callable) -> void:
	view = target_view
	picker_factory = picker
	view.option_selected.connect(_commit_target)
	view.cancelled.connect(_clear_targeting)

func dispose() -> void:
	_clear_targeting()
	view.option_selected.disconnect(_commit_target)
	view.cancelled.disconnect(_clear_targeting)
	picker_factory = Callable()
	view = null

func synchronize(snapshot: Dictionary, current_cards: Dictionary) -> void:
	_clear_targeting()
	state = snapshot.duplicate(true)
	cards_by_id = current_cards.duplicate(true)

func _card_data(id: String) -> Dictionary:
	return cards_by_id.get(id.trim_suffix("-FA").trim_suffix("-IR"), {})

func destination_for(option: Dictionary, op: String, uid: String) -> Dictionary:
	var task: Dictionary = option.get("task", option)
	var target_uid: String = task.get("target", task.get("take", task.get("uid", "")))
	var card: Dictionary = option.get("card") if option.get("card") != null else {}

	# Effects with two decisions select the creature before its destination.

	if task.has("slot") and task.has("target") and not option.get("_select_slot", false):
		var first = option.duplicate(true)

		first.get("task", first).erase("slot")

		return destination_for(first, op, uid)

	if task.has("column"):
		return {"zone": "board", "side": task.get("owner", 0), "slot": task.column}

	if task.has("slot"):
		var side: int = task.get("side", task.get("owner", 0 if op == "play" else state.active))
		var zone = "board"

		if op == "play":
			for held in state.players[0].hand:
				if held.uid == uid:
					var card_data = _card_data(held.id)

					if card_data.get("subtype", "") == "Artifact":
						zone = "artifact"

					if card_data.id == "FD-024":
						side = 1
		elif not card.is_empty():
			side = card.owner

		return {"zone": zone, "side": side, "slot": task.slot}

	for side in [0, 1]:
		for zone in ["board", "artifact"]:
			var cards: Array = (
				state.players[side].board if zone == "board" else state.players[side].artifacts
			)

			for slot in range(cards.size()):
				if cards[slot] != null and cards[slot].uid == target_uid:
					return {"zone": zone, "side": side, "slot": slot}

	return {}

func _begin_targeting(label: String, options: Array, op: String, uid: String) -> bool:
	if options.is_empty():
		return false

	# Either member of a swap can be chosen first; retain the original engine index.

	var expanded: Array = options.duplicate(true)

	for option in options:
		var task: Dictionary = option.get("task", option)

		if task.has("target") and task.has("other"):
			var alternate: Dictionary = option.duplicate(true)
			var swapped: Dictionary = alternate.get("task", alternate)
			var first = swapped.target

			swapped.target = swapped.other
			swapped.other = first
			expanded.append(alternate)

	options = expanded
	var destinations: Array = []
	var source: Dictionary = {}

	if op == "choice" and state.choice != null:
		source = (state.choice.get("source") if state.choice.get("source") != null else {})

	if source.is_empty() and not uid.is_empty():
		for card in (
			state.players[0].hand
			+ state.players[0].board
			+ state.players[0].artifacts
			+ state.players[0].discard
		):
			if card != null and card.uid == uid:
				source = card

	if source.is_empty() and op == "active":
		var source_uid: String = options[0].get("task", {}).get("source", "")

		if not source_uid.is_empty():
			for side in [0, 1]:
				for card in state.players[side].board + state.players[side].artifacts:
					if card != null and card.uid == source_uid:
						source = card

	if source.is_empty() and options[0].get("task", {}).get("visualSource") is Dictionary:
		source = options[0].task.visualSource

	for option in options:
		var destination = destination_for(option, op, uid)

		if destination.is_empty() and option.get("task", {}).get("kind", "") != "noop":
			return false

		destinations.append(destination)

	close_requested.emit()
	_clear_targeting()
	selection = {
		"label": label,
		"options": options,
		"destinations": destinations,
		"op": op,
		"uid": uid,
		"source": source
	}
	view.show_selection(selection)
	_update_target_overlay()

	return true

func _pick_target(_card: Dictionary, destination: Dictionary) -> void:
	var matches: Array = []

	for index in range(selection.destinations.size()):
		if (
			selection.destinations[index] == destination
			or (
				not selection.destinations[index].is_empty()
				and selection.destinations[index].zone == destination.get("zone", "")
				and selection.destinations[index].side == destination.get("side", -1)
				and selection.destinations[index].slot == destination.get("slot", -1)
			)
		):
			matches.append(index)

	if matches.size() == 1:
		_commit_target(matches[0])
	elif matches.size() > 1:
		var options: Array = matches.map(
			func(index): return selection.options[index].duplicate(true)
		)
		var current = selection.duplicate()
		var next_step := false

		for option in options:
			var task: Dictionary = option.get("task", option)

			if task.has("slot") and not option.get("_select_slot", false):
				option["_select_slot"] = true
				next_step = true
			elif task.has("other"):
				task.target = task.other
				task.erase("other")
				next_step = true

		_clear_targeting()
		show_options(
			"Choose destination" if next_step else "Choose effect",
			options,
			current.op,
			current.uid,
			next_step
		)
	else:
		hint_requested.emit("Choose a highlighted target.")

func _commit_target(index: int) -> void:
	var command = {"op": selection.op, "index": selection.options[index].index}

	if not selection.uid.is_empty():
		command.uid = selection.uid

	command_requested.emit(command)

func _clear_targeting() -> void:
	var had_selection := not selection.is_empty()

	selection = {}
	revision += 1
	view.clear()

	if had_selection:
		actions_restored.emit()

func _update_target_overlay() -> void:
	view.update_overlay(selection)

func _reaction(response: Dictionary) -> void:
	reaction_requested.emit(response)

func show_options(
	title_text: String, options: Array, op: String, uid := "", direct := true
) -> void:
	if op == "play" and options.size() == 1 and destination_for(options[0], op, uid).is_empty():
		close_requested.emit()
		command_requested.emit({"op": op, "uid": uid, "index": options[0].index})

		return

	if direct and _begin_targeting(title_text, options, op, uid):
		return

	var displayed: Array = []
	var grouped := {}

	for option in options:
		if option.get("card") != null and option.get("task", option).has("slot"):
			if grouped.has(option.card.uid):
				continue

			grouped[option.card.uid] = true

		displayed.append(option)

	var picker = picker_factory.call(title_text, displayed)
	var opened_revision := revision

	picker.selected.connect(
		func(index):
			if opened_revision != revision:
				return

			var chosen: Dictionary = options.filter(func(o): return o.index == index)[0]

			if chosen.get("card") != null and chosen.get("task", chosen).has("slot"):
				var placements: Array = (
					options
					. filter(
						func(o): return o.get("card") != null and o.card.uid == chosen.card.uid
					)
					. duplicate(true)
				)

				for placement in placements:
					placement["_select_slot"] = true

				close_requested.emit()
				show_options("Choose destination", placements, op, uid)

				return

			var command := {"op": op, "index": index}

			if not uid.is_empty():
				command.uid = uid

			close_requested.emit()
			command_requested.emit(command)
	)
