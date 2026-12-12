extends TextureRect
## Hit regions come from the same renderer that draws the highlighted keywords.
const Card = preload("res://Scripts/Battle/BattleCardUI.gd")
var combat_mode := false
var hide_countdown := -1.0
var card_id := ""
var descriptions: Dictionary = {}
var regions: Dictionary = {}
var explanation: RichTextLabel

func _ready() -> void:
	descriptions = JSON.parse_string(
		FileAccess.get_file_as_string("res://Resources/Battle/item_keywords.json")
	)
	regions = JSON.parse_string(
		FileAccess.get_file_as_string("res://Resources/Battle/item_keyword_regions.json")
	)
	mouse_filter = Control.MOUSE_FILTER_IGNORE if combat_mode else Control.MOUSE_FILTER_STOP
	explanation = RichTextLabel.new()
	explanation.bbcode_enabled = true
	explanation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	explanation.add_theme_font_size_override("normal_font_size", 16)
	var background := StyleBoxFlat.new()

	background.bg_color = Color(0.02, 0.03, 0.025, 0.78)
	background.set_content_margin_all(10)
	explanation.add_theme_stylebox_override("normal", background)
	explanation.z_index = 30
	explanation.hide()
	add_child(explanation)
	mouse_exited.connect(func(): explanation.hide())

func show_card(id: String) -> void:
	hide_countdown = -1.0
	card_id = id
	texture = Card.art(id)

	if explanation != null:
		explanation.hide()

func keyword_at(point: Vector2) -> String:
	var ratio := minf(size.x / 1024.0, size.y / 1536.0)
	var origin := (size - Vector2(1024, 1536) * ratio) * 0.5
	var local := (point - origin) / ratio

	for region in regions.get(card_id, []):
		var rect: Array = region.rect

		if Rect2(rect[0], rect[1], rect[2], rect[3]).has_point(local):
			return region.keyword

	return ""

func _gui_input(event: InputEvent) -> void:
	if combat_mode or not event is InputEventMouseMotion:
		return

	var keyword := keyword_at(event.position)

	explanation.visible = not keyword.is_empty()
	mouse_default_cursor_shape = (
		Control.CURSOR_HELP if explanation.visible else Control.CURSOR_ARROW
	)

	if explanation.visible:
		explanation.text = "[b]%s[/b]\n%s" % [keyword, descriptions.get(keyword, "")]
		explanation.size = Vector2(245, 130)
		explanation.position = Vector2(
			-250 if global_position.x > 250 else size.x + 5, size.y * 0.55
		)

func request_hide() -> void:
	if combat_mode:
		hide()
	else:
		hide_countdown = 0.25

func _process(delta: float) -> void:
	if not visible or hide_countdown < 0:
		return

	var mouse := get_global_mouse_position()

	if (
		get_global_rect().has_point(mouse)
		or (explanation.visible and explanation.get_global_rect().has_point(mouse))
	):
		hide_countdown = 0.25

		return

	hide_countdown -= delta

	if hide_countdown <= 0:
		hide()
