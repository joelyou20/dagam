extends UIBase
const Style = preload("res://Scripts/UI/CompactStyle.gd")
const Art = preload("res://Scripts/Content/CardAssets.gd")
var grid: GridContainer
var page := 0
var count: Label
var preview: TextureRect

func _ready() -> void:
	super._ready()
	var shade := ColorRect.new()

	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := PanelContainer.new()

	panel.position = Vector2(100, 50)
	panel.add_theme_stylebox_override("panel", Style.paper())
	add_child(panel)
	var column := VBoxContainer.new()

	panel.add_child(column)
	var header := HBoxContainer.new()

	column.add_child(header)
	_button(
		header,
		"‹",
		func():
			page = maxi(0, page - 1)
			_refresh()
	)
	count = Label.new()
	header.add_child(count)
	_button(
		header,
		"›",
		func():
			page = mini((AlchemyManager.cards.size() - 1) / 12, page + 1)
			_refresh()
	)
	_button(header, "×", hide_ui)
	grid = GridContainer.new()
	grid.columns = 6
	column.add_child(grid)
	preview = TextureRect.new()
	preview.position = Vector2(890, 20)
	preview.size = Vector2(250, 375)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(preview)
	preview.hide()

func _button(parent: Node, title: String, action: Callable) -> void:
	var button := Button.new()

	button.text = title
	Style.button(button)
	parent.add_child(button)
	button.pressed.connect(action)

func show_ui() -> void:
	_refresh()
	super.show_ui()

func _refresh() -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()

	count.text = "%d / %d" % [page + 1, ceili(AlchemyManager.cards.size() / 12.0)]
	var cards: Array = AlchemyManager.cards.values().slice(page * 12, page * 12 + 12)

	for card in cards:
		var cell := VBoxContainer.new()

		grid.add_child(cell)
		var image := TextureRect.new()

		image.texture = Art.texture(card.id)
		image.custom_minimum_size = Vector2(110, 165)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		cell.add_child(image)
		image.mouse_entered.connect(
			func():
				preview.texture = Art.texture(card.id)
				preview.show()
		)
		image.mouse_exited.connect(preview.hide)
		_button(cell, "Take", func(): ShopManager.buy_single(card.id))
