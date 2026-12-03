extends SceneTree
const Catalog = preload("res://Scripts/Content/ContentCatalog.gd")

func _initialize() -> void:
	var catalog := Catalog.new()
	var source = JSON.parse_string(
		FileAccess.get_file_as_string("res://Resources/Alchemy/catalog.json")
	)
	var manifest := catalog.import_data(source, load("res://Assets/Sprites/MeadowPixel/items.png"))

	if manifest == null:
		push_error("Invalid authored catalog: " + "; ".join(catalog.errors))
		quit(1)

		return

	var error := ResourceSaver.save(manifest, "res://Resources/Content/catalog.tres")

	if error != OK:
		push_error("Unable to export content Resources: " + str(error))

	if error == OK:
		_normalize_external_ids("res://Resources/Content/catalog.tres")
		DirAccess.make_dir_recursive_absolute("res://Resources/Content/Items")

		for item in manifest.items:
			var path := "res://Resources/Content/Items/" + item.id + ".tres"
			var saved := ResourceSaver.save(item, path)

			if saved != OK:
				push_error("Unable to export world item: " + item.id)
				quit(1)

				return

			_normalize_external_ids(path)

	quit(0 if error == OK else 1)

func _normalize_external_ids(path: String) -> void:
	# ResourceSaver chooses random external IDs; stable aliases make exports reproducible.
	var text := FileAccess.get_file_as_string(path)
	var pattern := RegEx.new()

	pattern.compile('\\[ext_resource[^\\n]* id="([^"]+)"\\]')
	var matches := pattern.search_all(text)

	for index in range(matches.size()):
		var old: String = matches[index].get_string(1)
		var stable := "External_%02d" % index

		text = text.replace('id="' + old + '"', 'id="' + stable + '"')
		text = text.replace('ExtResource("' + old + '")', 'ExtResource("' + stable + '")')

	var output := FileAccess.open(path, FileAccess.WRITE)

	output.store_string(text)
	output.close()
