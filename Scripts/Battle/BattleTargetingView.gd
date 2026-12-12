extends RefCounted
## The targeting renderer owns cues, not the battle controller or rules state.
signal inspect_requested(card: Dictionary)
signal inspection_dismissed
signal option_selected(index: int)
signal cancelled
const Card = preload("res://Scripts/Battle/BattleCardUI.gd")
var stage: Control
var controls: VBoxContainer
var overlay: Control
var resolving_card: TextureRect
var card_rects: Dictionary = {}

func _init(board_view: Control, action_controls: VBoxContainer, arrow_overlay: Control) -> void:
	stage = board_view
	controls = action_controls
	overlay = arrow_overlay
	resolving_card = TextureRect.new()
	resolving_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	resolving_card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	resolving_card.size = Vector2(112, 168)
	resolving_card.position = Vector2(18, 230)
	resolving_card.z_index = 41
	resolving_card.hide()
	overlay.add_child(resolving_card)
	resolving_card.mouse_exited.connect(func(): inspection_dismissed.emit())

func show_selection(selection: Dictionary) -> void:
	_clear_controls()
	var label := Label.new()

	label.text = selection.label
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls.add_child(label)

	for index in range(selection.options.size()):
		if selection.destinations[index].is_empty():
			_button(selection.options[index].label, func(): option_selected.emit(index))

	if selection.op != "choice":
		_button("Cancel", func(): cancelled.emit())

	stage.target_keys = (
		selection
		. destinations
		. filter(func(d): return not d.is_empty())
		. map(func(d): return stage.key_for(d.side, d.slot, d.zone))
	)
	stage.resolving_uid = selection.source.get("uid", "")

	if (
		not selection.source.is_empty()
		and not is_instance_valid(stage.find_piece(stage.resolving_uid))
	):
		resolving_card.texture = Card.art(selection.source.id)
		resolving_card.show()

	if not resolving_card.mouse_entered.is_connected(_inspect_source):
		resolving_card.mouse_entered.connect(_inspect_source)

	resolving_card.set_meta("source", selection.source)
	update_overlay(selection)

func _inspect_source() -> void:
	inspect_requested.emit(resolving_card.get_meta("source", {}))

func _button(text: String, action: Callable) -> void:
	var button := Button.new()

	button.text = text
	button.custom_minimum_size.y = 34
	controls.add_child(button)
	button.pressed.connect(action)

func _clear_controls() -> void:
	for child in controls.get_children():
		controls.remove_child(child)
		child.queue_free()

func clear() -> void:
	if is_instance_valid(stage):
		stage.target_keys = []
		stage.resolving_uid = ""

	if is_instance_valid(resolving_card):
		resolving_card.hide()

	if is_instance_valid(overlay):
		overlay.points = []
		overlay.active = false
		overlay.queue_redraw()

func update_overlay(selection: Dictionary) -> void:
	if selection.is_empty() or not is_instance_valid(overlay) or not is_instance_valid(stage):
		return

	var source: Dictionary = selection.source
	var uid: String = source.get("uid", "")
	var origin: Vector2 = overlay.size * Vector2(0.5, 0.8)

	if resolving_card.visible:
		var time := Time.get_ticks_msec() * 0.0055

		resolving_card.scale = Vector2.ONE * (1.06 + sin(time) * 0.012)
		resolving_card.position.y = 230 + sin(time) * 3

	if is_instance_valid(stage.find_piece(uid)):
		origin = stage.project(stage.piece_position(uid))
	elif card_rects.has(uid):
		origin = card_rects[uid].get_center() - overlay.global_position
	elif resolving_card.visible:
		origin = resolving_card.position + resolving_card.size * 0.5
	elif source.get("slot") != null:
		origin = stage.slot_rect(source.get("owner", 0), source.slot).get_center()

	overlay.origin = origin
	overlay.points = (
		selection
		. destinations
		. filter(func(d): return not d.is_empty())
		. map(func(d): return stage.slot_rect(d.side, d.slot, d.zone).get_center())
	)
	overlay.active = true
	overlay.queue_redraw()
