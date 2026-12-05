class_name DialogPortraits
extends Resource
## Reusable speaker art with a default portrait for unmarked lines.

@export var default_portrait: Texture2D
@export var expressions: Dictionary[StringName, Texture2D] = {}

func for_line(line_index: int, line_expressions: Array[StringName]) -> Texture2D:
	if line_index < line_expressions.size():
		return expressions.get(line_expressions[line_index], default_portrait)

	return default_portrait
