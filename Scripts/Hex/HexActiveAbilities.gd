extends Node
signal command_requested(command: Dictionary)
signal options_requested(title: String, options: Array, operation: String, uid: String)
signal close_requested
const HOLD_SECONDS := 0.45
const Ring = preload("res://Scripts/Alchemy/InteractionRing.gd")
var overlay: Control
var picker_factory: Callable
var destination_for: Callable
var active_options: Array = []
var discard: Array = []
var definitions: Dictionary = {}
var revision := 0
var held: Button
var elapsed := 0.0
var activation: Callable
var ring: Control

func configure(layer: Control, picker: Callable, resolve_destination: Callable) -> void:
	overlay = layer
	picker_factory = picker
	destination_for = resolve_destination
	ring = Ring.new()
	ring.size = Vector2(40, 40)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.z_index = 70
	ring.hide()
	overlay.add_child(ring)

func options(uid: String) -> Array:
	return active_options.filter(
		func(option):
			var job: Dictionary = option.get("task", {})

			return job.get("source", "") == uid and job.get("kind") != "discardArtifact"
	)

func recycle_options() -> Array:
	return active_options.filter(func(option): return option.get("task", {}).get("op") == "recycle")

func bind_card(button: Button, card: Dictionary) -> void:
	if card.get("owner", 1) == 0 and not options(card.get("uid", "")).is_empty():
		bind(button, func(): activate_card(card))

func bind(button: Button, action: Callable) -> void:
	button.button_down.connect(
		func():
			held = button
			elapsed = 0.0
			activation = action
			ring.show()
	)
	button.button_up.connect(
		func():
			if held != button:
				return

			var complete := (
				elapsed >= HOLD_SECONDS
				and button.get_global_rect().grow(4).has_point(button.get_global_mouse_position())
			)
			var callback := activation

			held = null
			ring.hide()

			if complete:
				button.set_meta("ability_consumed", true)
				callback.call()
				button.call_deferred("set_meta", "ability_consumed", false)
	)

func consume_click(button: Button) -> bool:
	# Godot can emit pressed before button_up; support either signal order.
	var consumed: bool = (
		button.get_meta("ability_consumed", false) or (held == button and elapsed >= HOLD_SECONDS)
	)

	button.set_meta("ability_consumed", false)

	return consumed

func _process(delta: float) -> void:
	if not is_instance_valid(held) or not held.is_inside_tree() or not held.is_hovered():
		held = null

		if is_instance_valid(ring):
			ring.hide()

		return

	elapsed += delta
	ring.position = held.get_global_rect().get_center() - overlay.global_position - ring.size * 0.5
	ring.set_progress(minf(1.0, elapsed / HOLD_SECONDS), false)

func activate_card(card: Dictionary) -> void:
	var available := options(card.uid)

	if available.size() == 1 and destination_for.call(available[0], "active", card.uid).is_empty():
		command_requested.emit({"op": "active", "index": available[0].index})
	elif not available.is_empty():
		options_requested.emit(
			definitions.get(card.id, {}).get("name", "Ability"), available, "active", card.uid
		)

func activate_discard() -> void:
	var available := recycle_options()
	var unique := {}

	for option in available:
		unique[option.task.cardUid] = true

	if unique.size() == 1:
		options_requested.emit("Recycle", available, "active", unique.keys()[0])

		return

	var choices: Array = []

	for uid in unique:
		var entry: Dictionary = (
			available.filter(func(option): return option.task.cardUid == uid)[0].duplicate(true)
		)
		var cards: Array = discard.filter(func(card): return card.uid == uid)

		if not cards.is_empty():
			entry.card = cards[0]
			choices.append(entry)

	var picker = picker_factory.call("Recycle", choices)
	var opened_revision := revision

	picker.selected.connect(
		func(index):
			if opened_revision != revision:
				return

			var chosen: Dictionary = available.filter(func(option): return option.index == index)[0]
			var uid: String = chosen.task.cardUid
			var placements: Array = available.filter(
				func(option): return option.task.cardUid == uid
			)

			close_requested.emit()
			options_requested.emit("Recycle", placements, "active", uid)
	)

func synchronize(snapshot: Dictionary, card_definitions: Dictionary) -> void:
	revision += 1
	held = null
	activation = Callable()
	ring.hide()
	active_options = snapshot.get("activeOptions", []).duplicate(true)
	var players: Array = snapshot.get("players", [])

	discard = [] if players.is_empty() else players[0].get("discard", []).duplicate(true)
	definitions = card_definitions.duplicate(true)
