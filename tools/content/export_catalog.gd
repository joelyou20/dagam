extends SceneTree
const Catalog = preload("res://Scripts/Content/CardCatalog.gd")

func _initialize() -> void:
	var catalog := Catalog.new()

	if not catalog.load_catalog():
		push_error("Invalid card Resources: " + "; ".join(catalog.errors))
		quit(1)

		return

	var output := {
		"version": 2,
		"cards": catalog.card_snapshots().values(),
		"items": catalog.source_snapshots().values()
	}
	var file := FileAccess.open("res://Resources/Cards/Generated/catalog.json", FileAccess.WRITE)

	if file == null:
		push_error("Cannot write the generated card catalog")
		quit(1)

		return

	file.store_string(JSON.stringify(output, "  ", false) + "\n")
	file.flush()
	var error := file.get_error()

	file.close()
	quit(0 if error == OK else 1)
