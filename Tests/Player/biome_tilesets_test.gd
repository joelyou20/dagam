extends SceneTree
const THEMES := ["beach_dock", "bright_forest", "town", "house_interior", "cave_entrance"]
const ROOT_PATH := "res://Assets/Sprites/TerrainCollections/"
const RESOURCE_PATH := "res://Resources/Terrain/Collections/"
const CORNERS := [
	TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER,
	TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER,
	TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER,
	TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER
]
var _checks := 0
var _failure_count := 0
var _failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for theme in THEMES:
		_check_terrain(theme)

	_check_props()

	for failure in _failures:
		push_error(failure)

	print("Biome TileSet contracts: %d checks; %d failures" % [_checks, _failure_count])
	quit(0 if _failure_count == 0 else 1)

func _read_manifest(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		_check(false, "Missing manifest: " + path)

		return {}

	var data = JSON.parse_string(FileAccess.get_file_as_string(path))

	_check(data is Dictionary, "Valid JSON object: " + path)

	return data if data is Dictionary else {}

func _check_terrain(theme: String) -> void:
	var manifest := _read_manifest(ROOT_PATH + theme + "_terrain.json")

	if manifest.is_empty():
		return

	var tileset = load(RESOURCE_PATH + theme + ".tres") as TileSet

	_check(tileset != null, theme + " is a reusable TileSet")

	if tileset == null:
		return

	_check(tileset.tile_size == Vector2i(32, 32), theme + " uses the shared native grid")
	_check(tileset.get_terrain_sets_count() == 1, theme + " has one coherent material palette")
	_check(
		tileset.get_terrain_set_mode(0) == TileSet.TERRAIN_MODE_MATCH_CORNERS,
		theme + " uses corner terrain connections"
	)
	_check(
		tileset.get_terrains_count(0) == manifest.materials.size(),
		theme + " exposes every material"
	)
	_check(
		tileset.get_custom_data_layer_by_name("walkable") >= 0, theme + " declares movement data"
	)

	for material in range(manifest.materials.size()):
		_check(
			tileset.get_terrain_name(0, material) == manifest.materials[material].name,
			theme + " exposes named editor terrain " + str(material)
		)

	var source := tileset.get_source(0) as TileSetAtlasSource

	_check(source != null, theme + " has an atlas source")

	if source == null:
		return

	_check(
		source.texture_region_size == Vector2i(32, 32), theme + " atlas cells are native resolution"
	)
	_check(
		source.get_tiles_count() == manifest.entries.size(),
		theme + " manifest covers every registered terrain tile"
	)
	var image := source.texture.get_image()
	var horizontal := {}
	var vertical := {}
	var coverage := {}
	var variants := {}
	var material_count: int = manifest.materials.size()

	for entry in manifest.entries:
		var coordinate := Vector2i(int(entry.atlas[0]), int(entry.atlas[1]))

		_check(source.has_tile(coordinate), theme + " registers each declared tile")

		if not source.has_tile(coordinate):
			continue

		var data := source.get_tile_data(coordinate, 0)
		var origin := coordinate * 32

		_check(
			Rect2i(Vector2i.ZERO, image.get_size()).encloses(Rect2i(origin, Vector2i(32, 32))),
			theme + " texture region stays within its atlas"
		)
		_check(
			data.terrain_set == 0 and data.terrain == int(entry.center),
			theme + " default terrain matches raster-center metadata"
		)

		for index in range(4):
			_check(
				data.get_terrain_peering_bit(CORNERS[index]) == int(entry.corners[index]),
				theme + " corner metadata matches its declared neighbors"
			)

		var center: int = entry.center

		_check(
			data.get_custom_data("walkable") == manifest.materials[center].walkable,
			theme + " walkability follows visible terrain"
		)
		_check(
			image.get_pixelv(origin + Vector2i(16, 16)).a > .99,
			theme + " ground has no transparent center holes"
		)

		if int(entry.variant) == 0:
			coverage[str(entry.corners)] = true

		if entry.corners.all(func(value): return int(value) == center):
			if not variants.has(center):
				variants[center] = {}

			variants[center][hash(image.get_region(Rect2i(origin, Vector2i(32, 32))).get_data())] = true

		for alternative_index in range(source.get_alternative_tiles_count(coordinate)):
			var alternative := source.get_tile_data(
				coordinate, source.get_alternative_tile_id(coordinate, alternative_index)
			)

			_check(
				alternative.get_custom_data("walkable") == data.get_custom_data("walkable"),
				theme + " terrain solver alternatives preserve physical meaning"
			)

			if tileset.get_physics_layers_count() > 0:
				_check(
					(
						alternative.get_collision_polygons_count(0)
						== data.get_collision_polygons_count(0)
					),
					theme + " alternatives preserve collision"
				)

		_check_edges(image, origin, entry.corners, horizontal, vertical, theme)

	_check(
		coverage.size() == int(pow(material_count, 4)),
		theme + " covers every four-corner material junction"
	)
	_check(
		horizontal.size() == material_count * material_count,
		theme + " covers every horizontal material edge"
	)
	_check(
		vertical.size() == material_count * material_count,
		theme + " covers every vertical material edge"
	)

	for material in range(material_count):
		_check(
			variants.get(material, {}).size() >= 3,
			theme + " has distinct surface variations for material " + str(material)
		)

	_check_painting(tileset, theme, material_count)

func _check_edges(
	image: Image,
	origin: Vector2i,
	corners: Array,
	horizontal: Dictionary,
	vertical: Dictionary,
	theme: String
) -> void:
	for side in range(4):
		var signature := PackedInt64Array()

		for offset in range(32):
			var point := (
				Vector2i(0 if side == 0 else 31, offset)
				if side < 2
				else Vector2i(offset, 0 if side == 2 else 31)
			)

			signature.append(image.get_pixelv(origin + point).to_rgba32())

		var indices: Array = [[0, 2], [1, 3], [0, 1], [2, 3]][side]
		var key := "%d:%d" % [int(corners[indices[0]]), int(corners[indices[1]])]
		var edges := horizontal if side < 2 else vertical

		if edges.has(key):
			_check(signature == edges[key], theme + " compatible edge pixels match exactly: " + key)
		else:
			edges[key] = signature

func _check_painting(tileset: TileSet, theme: String, material_count: int) -> void:
	var layer := TileMapLayer.new()

	layer.tile_set = tileset
	root.add_child(layer)
	var background: Array[Vector2i] = []

	for x in range(18):
		for y in range(12):
			background.append(Vector2i(x, y))

	layer.set_cells_terrain_connect(background, 0, 0)

	for material in range(1, material_count):
		var cells: Array[Vector2i] = []
		var start := Vector2i(1 + ((material - 1) % 3) * 5, 1 + ((material - 1) / 3) * 5)

		for x in range(3):
			for y in range(3):
				cells.append(start + Vector2i(x, y))

		layer.set_cells_terrain_connect(cells, 0, material)
		var center := layer.get_cell_tile_data(start + Vector2i.ONE)

		_check(
			center != null and center.terrain == material,
			theme + " paints material " + str(material)
		)

	for cell in background:
		var data := layer.get_cell_tile_data(cell)

		_check(data != null, theme + " terrain painting leaves no missing cells")

		if data == null:
			continue

		if cell.x < 17:
			_check_connection(
				data, layer.get_cell_tile_data(cell + Vector2i.RIGHT), [1, 3], [0, 2], theme
			)

		if cell.y < 11:
			_check_connection(
				data, layer.get_cell_tile_data(cell + Vector2i.DOWN), [2, 3], [0, 1], theme
			)

	layer.free()

func _check_connection(
	first: TileData, second: TileData, a: Array, b: Array, theme: String
) -> void:
	if second == null:
		_check(false, theme + " painted neighbor is present")

		return

	for index in range(2):
		_check(
			(
				first.get_terrain_peering_bit(CORNERS[a[index]])
				== second.get_terrain_peering_bit(CORNERS[b[index]])
			),
			theme + " terrain-paint peering values connect"
		)

func _check_props() -> void:
	var manifest := _read_manifest(ROOT_PATH + "props_manifest.json")

	if manifest.is_empty():
		return

	_check(int(manifest.cell_size) == 32, "Props share the terrain cell size")

	for theme in THEMES:
		_check(manifest.sets.has(theme), theme + " includes matching scenery")

		if not manifest.sets.has(theme):
			continue

		var definition: Dictionary = manifest.sets[theme]
		var tileset := load(definition.resource) as TileSet

		_check(
			tileset != null and tileset.tile_size == Vector2i(32, 32),
			theme + " props load as a native TileSet"
		)

		if tileset == null:
			continue

		var source := tileset.get_source(0) as TileSetAtlasSource

		_check(source != null, theme + " has a reusable scenery atlas")

		if source == null:
			continue

		var image := source.texture.get_image()

		_check(
			source.get_tiles_count() == definition.tiles.size(),
			theme + " manifest covers every registered prop"
		)
		_check(
			source.texture_region_size == Vector2i(32, 32),
			theme + " prop cells fit the common grid"
		)
		_check(definition.tiles.size() >= 12, theme + " supplies varied scenery motifs")
		var regions: Array[Rect2i] = []
		var large := 0

		for entry in definition.tiles:
			var coordinate := Vector2i(int(entry.atlas[0]), int(entry.atlas[1]))
			var size := Vector2i(int(entry.size[0]), int(entry.size[1]))
			var footprint := Vector2i(int(entry.footprint[0]), int(entry.footprint[1]))
			var rectangle := Rect2i(coordinate, size)

			_check(source.has_tile(coordinate), theme + " registers scenery " + entry.id)

			if not source.has_tile(coordinate):
				continue

			_check(
				source.get_tile_size_in_atlas(coordinate) == size,
				theme + " preserves scenery cell footprints"
			)
			_check(
				footprint.x > 0 and footprint.y > 0,
				theme + " scenery has a meaningful ground footprint"
			)
			_check(
				regions.all(func(previous): return not previous.intersects(rectangle)),
				theme + " scenery regions do not overlap"
			)
			regions.append(rectangle)

			if size.x > 1 or size.y > 1:
				large += 1

			var data := source.get_tile_data(coordinate, 0)

			_check(
				(
					data.texture_origin
					== Vector2i(int(entry.texture_origin[0]), int(entry.texture_origin[1]))
				),
				theme + " scenery retains its declared anchor"
			)
			_check(
				(
					data.get_custom_data("prop_id") == entry.id
					and data.get_custom_data("footprint") == footprint
				),
				theme + " scenery metadata remains editable"
			)
			var pixels := Rect2i(coordinate * 32, size * 32)

			_check(
				Rect2i(Vector2i.ZERO, image.get_size()).encloses(pixels),
				theme + " scenery stays inside the atlas"
			)
			var used := image.get_region(pixels).get_used_rect()

			_check(used.has_area(), theme + " scenery contains visible pixels")
			var horizontal_padding := used.position.x > 0 and used.end.x < pixels.size.x

			_check(
				(
					(horizontal_padding or entry.get("connectable", false))
					and used.position.y > 0
					and used.end.y < pixels.size.y
				),
				theme + " scenery has transparent padding without clipped artwork: " + entry.id
			)
			_check(
				(
					data.get_collision_polygons_count(0) > 0
					if entry.solid
					else data.get_collision_polygons_count(0) == 0
				),
				theme + " collision follows scenery solidity"
			)

		_check(
			large >= 3, theme + " includes larger scenery instead of oversized single-cell sprites"
		)

func _check(condition: bool, message: String) -> void:
	_checks += 1

	if not condition:
		_failure_count += 1

		if _failures.size() < 24:
			_failures.append(message)
