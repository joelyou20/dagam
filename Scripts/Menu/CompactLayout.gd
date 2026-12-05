extends RefCounted

## Every page shares the same panel size. Content must scroll rather than resize the shell.

static func columns(screen: Vector2) -> int:
	return 12 if screen.x >= 800 else 8 if screen.x >= 560 else 6

static func cell_size(screen: Vector2) -> float:
	return clampf((screen.x - 70 - (columns(screen) - 1) * 5) / columns(screen), 38, 48)

static func frame(screen: Vector2) -> Rect2:
	var width := columns(screen) * (cell_size(screen) + 5) + 43
	var size := Vector2(minf(width, screen.x - 24), minf(450, screen.y - 110))

	return Rect2((screen - size) * 0.5, size)

static func apply(panel: Control, screen: Vector2) -> void:
	var rect := frame(screen)

	panel.custom_minimum_size = rect.size
	panel.size = rect.size
	panel.position = rect.position
