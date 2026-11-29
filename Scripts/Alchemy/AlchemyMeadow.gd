extends Node3D
## Placements are data, so reloads can reconcile consumed objects without respawning loot.
const ITEM = preload("res://Scripts/Alchemy/AlchemyItem.gd")

func _ready() -> void:
	if AlchemyManager.legacy_catalog_enabled:
		return

	for child in get_parent().get_children():
		if child.name.begins_with("Tree") or child.name.begins_with("Rock"):
			child.queue_free()

	AlchemyManager.state_restored.connect(refresh)
	refresh()

func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var data = JSON.parse_string(
		FileAccess.get_file_as_string("res://Resources/Alchemy/meadow.json")
	)

	for entry in data:
		if AlchemyManager.consumed.has(entry.id):
			continue

		var item := ITEM.new()

		item.name = entry.id.replace("/", "_")
		item.form_id = entry.form
		item.instance_id = entry.id
		item.position = Vector3(entry.position[0], entry.position[1], entry.position[2])
		add_child(item)
