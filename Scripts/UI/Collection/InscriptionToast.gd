extends CanvasLayer
## A non-modal card reveal; collecting never requires dismissing another panel.
const CARD = preload("res://Scripts/Battle/BattleCardUI.gd")
var content: VBoxContainer
var animation: Tween

func _ready() -> void:
	layer = 20
	CardManager.inscribed.connect(reveal)

func reveal(card: Dictionary, item: Dictionary) -> void:
	if animation != null and animation.is_running():
		animation.kill()

	if is_instance_valid(content):
		remove_child(content)
		content.queue_free()

	content = VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	content.offset_left = -225
	content.offset_right = -20
	content.offset_top = -355
	content.offset_bottom = -20
	add_child(content)
	var title := Label.new()

	title.text = "Inscribed " + item.name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", 5)
	title.add_theme_color_override("font_outline_color", Color("14251f"))
	content.add_child(title)
	var image := TextureRect.new()

	image.texture = CARD.art(card.id)
	image.custom_minimum_size = Vector2(180, 270)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(image)
	var label := Label.new()

	label.text = "+1  " + card.name
	label.custom_minimum_size.x = 200
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_outline_color", Color("14251f"))
	content.add_child(label)
	content.modulate.a = 0
	animation = create_tween()
	animation.tween_property(content, "modulate:a", 1.0, 0.2)
	animation.tween_interval(3.0)
	animation.tween_property(content, "modulate:a", 0.0, 0.5)

func _process(_delta: float) -> void:
	if is_instance_valid(content):
		content.visible = not UIManager.has_open_ui()
