extends RefCounted

static func paper() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()

	box.bg_color = Color("f3dfb4")
	box.border_color = Color("84603e")
	box.set_border_width_all(3)
	box.set_corner_radius_all(9)
	box.set_content_margin_all(18)
	box.shadow_color = Color(0.05, 0.03, 0.02, 0.4)
	box.shadow_size = 12
	box.shadow_offset = Vector2(0, 5)

	return box

static func button(button: Button) -> void:
	button.custom_minimum_size.y = 32
	button.add_theme_color_override("font_color", Color("523824"))
	button.add_theme_color_override("font_hover_color", Color("382413"))
	button.add_theme_color_override("font_pressed_color", Color("382413"))

	for state in ["normal", "hover", "pressed", "focus"]:
		var box := StyleBoxFlat.new()

		box.bg_color = Color("e6c58c") if state == "normal" else Color("f9e7b8")
		box.border_color = Color("a87d47")
		box.set_border_width_all(1)
		box.set_corner_radius_all(4)
		box.content_margin_left = 12
		box.content_margin_right = 12
		button.add_theme_stylebox_override(state, box)
