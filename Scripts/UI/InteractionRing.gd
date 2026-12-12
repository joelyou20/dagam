extends Control
var progress := 0.0
var tired := false

func _ready() -> void:
	size = Vector2(64, 64)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_progress(value: float, unavailable: bool) -> void:
	progress = clampf(value, 0, 1)
	tired = unavailable
	queue_redraw()

func _draw() -> void:
	draw_circle(Vector2(32, 32), 29, Color(0.08, 0.07, 0.05, 0.9))
	draw_arc(Vector2(32, 32), 26, 0, TAU, 64, Color("806a4c"), 4, true)

	if progress > 0:
		draw_arc(
			Vector2(32, 32),
			26,
			-PI * 0.5,
			-PI * 0.5 + TAU * progress,
			64,
			Color("ee795b") if tired else Color("f2ce70"),
			4,
			true
		)
