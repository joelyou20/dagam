extends RefCounted
## Source-font loading also works before the editor has populated its import cache.
const THEME := "res://Resources/UI/game_theme.tres"
const FONT := "res://Assets/Fonts/DejaVuSans.ttf"

static func load_theme() -> Theme:
	var theme := load(THEME) as Theme

	if theme == null:
		theme = Theme.new()
		theme.default_font_size = 18
	else:
		theme = theme.duplicate()

	theme.default_font = load_font(FONT)

	return theme

static func load_font(source: String) -> Font:
	var settings := ConfigFile.new()

	if settings.load(source + ".import") == OK:
		var imported: String = settings.get_value("remap", "path", "")

		if not imported.is_empty() and FileAccess.file_exists(imported):
			var font := load(source) as Font

			if font != null:
				return font

	if FileAccess.file_exists(source):
		var font := FontFile.new()

		font.data = FileAccess.get_file_as_bytes(source)

		if not font.data.is_empty() and not font.get_supported_chars().is_empty():
			return font

	return ThemeDB.fallback_font
