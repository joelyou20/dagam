extends Node
var checks := 0

func _ready() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		push_error(message)
		get_tree().quit(1)
		assert(value, message)

func run() -> void:
	var packed: PackedScene = load("res://Scenes/Environments/MeadowTest.tscn")
	var map: OverworldLevel = packed.instantiate()

	check(
		map.terrain.get_used_cells().size() == 1728, "Terrain exists before any ready callback runs"
	)
	check(
		map.get_node("Objects").get_child_count() == 89,
		"Object placements are saved scene instances"
	)
	check(
		map.get_node("Scenery/Pond/Bank/CollisionPolygon2D") != null,
		"Pond geometry is authored, not built at startup"
	)
	check(
		map.get_node("GardenPuzzle/Gate/CollisionShape2D") != null,
		"Puzzle geometry is editable before play"
	)
	var object: AlchemyItem = map.get_node("Objects").get_child(0)
	var path: NodePath = map.get_path_to(object)
	var position := object.position + Vector2(64, 32)

	object.position = position
	object.authored_definition = object.authored_definition.duplicate(true)
	object.authored_definition.height = 64
	var cells: Array[Vector2i] = [Vector2i(2, 2)]

	map.terrain.set_cells_terrain_connect(cells, 0, 2)
	check(
		map.terrain.get_cell_tile_data(cells[0]).terrain == 2,
		"Native terrain painting changes the chosen cell"
	)
	var edited := PackedScene.new()

	check(edited.pack(map) == OK, "An edited level can be packed by Godot")
	check(
		ResourceSaver.save(edited, "user://edited-level.tscn") == OK,
		"An edited scene can be saved normally"
	)
	var reopened = (
		ResourceLoader
		. load("user://edited-level.tscn", "PackedScene", ResourceLoader.CACHE_MODE_IGNORE)
		. instantiate()
	)

	check(
		reopened.get_node(path).position == position,
		"Scene round-trip preserves a dragged prop position"
	)
	check(
		reopened.get_node(path).authored_definition.height == 64,
		"Scene-local appearance edits survive a normal save"
	)
	check(
		reopened.terrain.get_cell_tile_data(cells[0]).terrain == 2,
		"Scene round-trip preserves painted terrain"
	)
	check(
		reopened.get_node(path).authored_definition.id == object.authored_definition.id,
		"Reusable definitions survive normal scene editing"
	)
	var source = packed.instantiate()

	check(
		source.get_node(path).authored_definition.height != 64,
		"Scene-local appearance changes do not mutate the shared definition"
	)

	check(
		source.get_node(path).position != position,
		"Editing one scene instance does not mutate its shared source"
	)
	check(
		source.terrain.get_cell_tile_data(cells[0]).terrain != 2,
		"Painting an instance leaves the original map unchanged"
	)
	source.free()
	reopened.free()
	map.free()
	var painting: PackedScene = load("res://Scenes/Environments/TerrainPainting.tscn")

	check(painting != null, "The existing terrain-painting example remains loadable")
	var starter: OverworldLevel = load("res://Scenes/Environments/StarterLevel.tscn").instantiate()

	check(
		starter.terrain != null and starter.spawn != null,
		"The reusable level template exposes terrain and spawn"
	)
	check(
		starter.get_node("WorldItems").region == starter.region,
		"The starter level uses one configured region"
	)
	starter.free()
	print("Editor-native level authoring checks passed: ", checks)
	get_tree().quit()
