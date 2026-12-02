extends SceneTree
const Loader = preload("res://Scripts/Content/GameThemeLoader.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var theme := Loader.load_theme()

	assert(theme != null and theme.default_font != null, "Startup must have a usable theme")
	assert(theme.default_font.has_char(65), "Bundled font must render menu text")
	var file := FileAccess.open("user://uncached-font.ttf", FileAccess.WRITE)

	file.store_buffer(FileAccess.get_file_as_bytes(Loader.FONT))
	file.close()
	var uncached := Loader.load_font("user://uncached-font.ttf")

	assert(uncached is FontFile and uncached.has_char(65), "Raw font works without an import cache")
	assert(Loader.load_font("user://missing-font.ttf") != null, "Missing font has a safe fallback")
	DirAccess.remove_absolute("user://uncached-font.ttf")
	print("Theme loading: bundled, uncached and missing-font checks passed")
	quit()
