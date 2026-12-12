class_name BattleKeywordCatalog
extends RefCounted
## Presentation metadata is loaded once, independently from mutable match state.
var errors: Array[String] = []
var _entries: Dictionary = {}

func load_catalog() -> bool:
	var base = JSON.parse_string(
		FileAccess.get_file_as_string("res://Resources/Battle/Data/keywords.json")
	)
	var items = JSON.parse_string(
		FileAccess.get_file_as_string("res://Resources/Battle/item_keywords.json")
	)

	errors.clear()

	if not base is Array or not items is Dictionary:
		errors.append("Invalid battle keyword metadata")

		return false

	var entries := {}

	for entry in base:
		if not entry is Dictionary or not entry.get("id") is String:
			errors.append("Invalid battle keyword card_data")

			return false

		entries[entry.id] = entry.duplicate(true)

	for name in items:
		var id: String = name.to_lower().replace(" ", "-")
		var entry: Dictionary = entries.get(id, {"id": id, "name": name})

		entry.description = items[name]
		entries[id] = entry

	_entries = entries

	return true

func entries() -> Array:
	return _entries.values().duplicate(true)

func by_id() -> Dictionary:
	return _entries.duplicate(true)
