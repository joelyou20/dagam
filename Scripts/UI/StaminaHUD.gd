extends Control
const Stamina = preload("res://Scripts/Player/PlayerStamina.gd")

func _ready() -> void:
	size = Vector2(68, 145)
	mouse_filter = Control.MOUSE_FILTER_STOP

	if PlayerManager.player == null:
		PlayerManager.ready.connect(refresh, CONNECT_ONE_SHOT)

	refresh()

func refresh() -> void:
	var state := PlayerManager.player

	if state == null:
		return

	tooltip_text = (
		"Stamina %d / %d\nTransformation: %d\nFood recovery today: %d / %d"
		% [
			state.stamina,
			state.max_stamina,
			Stamina.TRANSFORM_COST,
			state.food_restored,
			state.food_daily_cap
		]
	)
	queue_redraw()

func _draw() -> void:
	var state := PlayerManager.player

	if state == null:
		return

	var font := ThemeDB.fallback_font
	var cream := Color("fff0d1")
	var ratio: float = float(state.stamina) / state.max_stamina

	draw_string(font, Vector2(5, 13), "Stamina", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, cream)
	draw_rect(Rect2(23, 23, 22, 91), Color("4e3a27"))
	draw_rect(Rect2(26, 26, 16, 85), Color("76664b"))
	var tint := (
		Color("96c66d") if ratio > 0.3 else Color("e2b465") if ratio > 0 else Color("bd6d53")
	)

	draw_rect(Rect2(26, 111 - 85 * ratio, 16, 85 * ratio), tint)
	draw_string(
		font, Vector2(20, 130), str(state.stamina), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, cream
	)
	draw_string(
		font,
		Vector2(9, 143),
		"Food +%d" % (state.food_daily_cap - state.food_restored),
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		10,
		cream
	)
