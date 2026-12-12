extends RefCounted
## Reaction cards emit selection intent; they never inspect a controller's internals.
signal response_selected(uid: String)
signal pass_requested
signal inspect_requested(card: Dictionary)
signal inspection_dismissed
const Card = preload("res://Scripts/Battle/BattleCardUI.gd")
var root: Control
var window: Window
var revision := 0

func _init(canvas: Control) -> void:
	root = canvas

func close() -> void:
	revision += 1

	if is_instance_valid(window):
		window.hide()
		window.queue_free()
		window = null

func show_response(response: Dictionary, cards_by_id: Dictionary) -> void:
	close()
	window = Window.new()
	window.title = "Respond to opponent's card"
	window.size = Vector2i(760, 550)
	root.add_child(window)
	window.close_requested.connect(close)
	var margin := MarginContainer.new()

	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	for edge in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 16)

	window.add_child(margin)
	var layout := VBoxContainer.new()

	margin.add_child(layout)
	var row := HBoxContainer.new()

	row.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(row)

	if response.trigger != null:
		_card(row, response.trigger, Vector2(190, 270))

	var shown_revision := revision

	for card in response.reactions:
		var column := VBoxContainer.new()

		row.add_child(column)
		_card(column, card, Vector2(180, 260))
		var button := Button.new()

		button.text = "Use " + cards_by_id.get(card.id, {}).get("name", card.id)
		column.add_child(button)
		button.pressed.connect(
			func():
				if shown_revision == revision:
					close()
					response_selected.emit(card.uid)
		)

	var skip := Button.new()

	skip.text = "Skip response"
	layout.add_child(skip)
	skip.pressed.connect(
		func():
			if shown_revision == revision:
				close()
				pass_requested.emit()
	)
	window.popup_centered()

func _card(parent: Node, card: Dictionary, dimensions: Vector2) -> void:
	var image := Card.new()

	parent.add_child(image)
	image.configure(card, {"zone": "inspect"}, dimensions)
	image.inspect.connect(func(value): inspect_requested.emit(value))
	image.mouse_exited.connect(func(): inspection_dismissed.emit())
