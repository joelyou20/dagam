extends RefCounted
const DIRECTORY := "res://Resources/Wildlife/"
static var registry: Array[Resource] = []

static func definitions() -> Array[Resource]:
	if registry.is_empty():
		for file in ResourceLoader.list_directory(DIRECTORY):
			if file.ends_with(".tres"):
				registry.append(load(DIRECTORY + file))

	return registry.duplicate()

static func definition(item_id: String) -> Resource:
	for entry in definitions():
		if entry.item_id == item_id:
			return entry

	return null

static func create(item_id: String) -> AlchemyItem:
	var entry := definition(item_id)

	return (
		entry.actor_scene.instantiate()
		if entry != null
		else load("res://Scenes/World/AlchemyItem.tscn").instantiate()
	)
