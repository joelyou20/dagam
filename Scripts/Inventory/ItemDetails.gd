extends HBoxContainer
var picture: TextureRect
var details: RichTextLabel

func _ready() -> void:
	custom_minimum_size.y = 105
	add_theme_constant_override("separation", 18)
	picture = TextureRect.new()
	picture.custom_minimum_size = Vector2(92, 92)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	details = RichTextLabel.new()
	details.bbcode_enabled = true
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_color_override("default_color", Color("4a3526"))
	details.add_theme_font_size_override("normal_font_size", 16)
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(details)

func inspect(entry: Dictionary) -> void:
	picture.texture = entry.get("texture")
	details.text = ""

	if entry.is_empty():
		return

	var name_text: String = str(entry.name).replace("[", "[lb]")
	var description: String = entry.get("description", "")
	var lore: String = entry.get("flavour_text", "")
	var card_rules: String = entry.get("card_rules", "")

	details.text = "[b]%s[/b]" % name_text

	if not description.is_empty():
		details.text += "\n" + description

	if not card_rules.is_empty():
		details.text += "\n[b]Card:[/b] " + card_rules

	if not lore.is_empty():
		details.text += "\n[color=#85694c][i]" + lore + "[/i][/color]"
