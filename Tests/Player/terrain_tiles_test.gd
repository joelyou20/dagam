extends SceneTree
const BASE := "res://Assets/Sprites/ApprovedTerrain/"
const TILESET := "res://Resources/Terrain/Approved/landscape_connected.tres"
const CORNERS := [
	TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER,
	TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER,
	TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER,
	TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER
]
const PAIRS := [[0, 1], [0, 2], [0, 3], [1, 2], [1, 3], [2, 3], [0, 5], [4, 5], [0, 4]]
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	checks += 1

	if not value:
		failures += 1

		if failures <= 10:
			push_error(message)

func run() -> void:
	# Pin the actual accepted images so a different artwork substitute is not silent.
	check(
		(
			FileAccess.get_sha256(BASE + "Sources/ground.png")
			== "75fec2d3e00269d724743f8ab24b4e38ad2b9b1abc27763e96bdc9b68c035269"
		),
		"Ground source is the accepted image"
	)
	check(
		(
			FileAccess.get_sha256(BASE + "Sources/cliffs.png")
			== "eb32900bf3dc763aff3f91308db81238197878c57382590fd03798dd3ea5c7fa"
		),
		"Cliff source is the accepted image"
	)
	var tiles := load(TILESET) as TileSet

	check(tiles.tile_size == Vector2i(32, 32), "The existing world grid stays 32px")
	check(tiles.get_terrains_count(0) == 6, "Six named ground materials are available")
	var ground := tiles.get_source(0) as TileSetAtlasSource
	var cliffs := tiles.get_source(1) as TileSetAtlasSource
	var connections := tiles.get_source(3) as TileSetAtlasSource

	check(ground.texture.get_size() == Vector2(512, 256), "Ground atlas uses the accepted layout")
	check(cliffs.texture.get_size() == Vector2(256, 256), "Cliff atlas uses the accepted layout")
	check(ground.get_tiles_count() == 128, "All ground cells are registered")
	check(cliffs.get_tiles_count() == 64, "All cliff cells are registered")

	for source: TileSetAtlasSource in [ground, cliffs, connections]:
		var image := source.texture.get_image()

		for index in range(source.get_tiles_count()):
			var cell := source.get_tile_id(index)

			check(
				image.get_region(Rect2i(cell * 32, Vector2i(32, 32))).get_used_rect().has_area(),
				"Registered tiles contain actual artwork"
			)

	for row in range(PAIRS.size()):
		for entry in [[12, [0, 0, 1, 1]], [3, [1, 1, 0, 0]], [10, [0, 1, 0, 1]], [5, [1, 0, 1, 0]]]:
			var data := connections.get_tile_data(Vector2i(entry[0], row), 0)

			for corner in range(4):
				check(
					data.get_terrain_peering_bit(CORNERS[corner]) == PAIRS[row][entry[1][corner]],
					"Opposing top, bottom, left and right connections are configured"
				)

	var dock: Node = load("res://Scenes/Environments/Arrival/Dock.tscn").instantiate()
	var dock_ground: TileMapLayer = dock.get_node("Ground")
	var boundaries := {7: 0, 8: 0}

	for cell in dock_ground.get_used_cells():
		var coordinate := dock_ground.get_cell_atlas_coords(cell)

		if dock_ground.get_cell_source_id(cell) == 3 and coordinate.y in boundaries:
			if coordinate.x > 0 and coordinate.x < 15:
				boundaries[coordinate.y] += 1

	check(boundaries[7] > 0, "Dock shoreline uses sand-water edge and corner tiles")
	check(boundaries[8] > 0, "Dock beach uses grass-sand edge and corner tiles")
	dock.free()
	var water := connections.get_tile_data(Vector2i(15, 6), 0)

	check(not water.get_custom_data("walkable"), "Water is blocked by default")
	check(water.get_collision_polygons_count(0) == 1, "Water has physical collision")
	check(
		connections.get_tile_data(Vector2i.ZERO, 0).get_custom_data("walkable"), "Grass is walkable"
	)

	for index in range(connections.get_tiles_count()):
		var cell := connections.get_tile_id(index)

		for alternative in range(connections.get_alternative_tiles_count(cell)):
			var alt := connections.get_alternative_tile_id(cell, alternative)

			if 4 <= alt and alt <= 9:
				check(
					connections.get_tile_data(cell, alt).probability == 0.0,
					"Saved collision overrides are not random terrain brush choices"
				)

	var layer := TileMapLayer.new()

	layer.tile_set = tiles
	root.add_child(layer)
	var background: Array[Vector2i] = []

	for x in range(16):
		for y in range(12):
			background.append(Vector2i(x, y))

	layer.set_cells_terrain_connect(background, 0, 0)
	var patch: Array[Vector2i] = [Vector2i(5, 5), Vector2i(5, 6), Vector2i(6, 5), Vector2i(6, 6)]

	layer.set_cells_terrain_connect(patch, 0, 1)

	for cell in background:
		check(layer.get_cell_tile_data(cell) != null, "Terrain painting leaves no empty cells")

	layer.free()
	check(
		not DirAccess.dir_exists_absolute("res://Resources/Terrain/Collections"),
		"The rejected procedural TileSets are removed"
	)
	print("Accepted terrain: ", checks, " checks; ", failures, " failures")
	quit(0 if failures == 0 else 1)
