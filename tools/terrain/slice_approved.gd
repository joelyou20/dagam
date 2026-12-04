@tool
extends EditorScript
## Import preparation only: crop accepted artwork; never draw textures or build maps.
const ROOT := "res://Assets/Sprites/ApprovedTerrain/"

func _run() -> void:
	slice()

static func slice() -> void:
	var source := Image.load_from_file(ROOT + "Sources/ground.png")

	assert(not source.is_empty(), "Accepted terrain source could not be loaded")
	source.convert(Image.FORMAT_RGBA8)
	var ground := Image.create(512, 256, false, Image.FORMAT_RGBA8)

	for y in range(8):
		for x in range(16):
			var left := roundi(x * source.get_width() / 16.0) + 6
			var top := roundi(y * source.get_height() / 8.0) + 6
			var right := roundi((x + 1) * source.get_width() / 16.0) - 6
			var bottom := roundi((y + 1) * source.get_height() / 8.0) - 6

			_blit(source, Rect2i(left, top, right - left, bottom - top), ground, Vector2i(x, y))

	assert(ground.save_png(ROOT + "ground.png") == OK)
	_connections(ground)
	source = Image.load_from_file(ROOT + "Sources/cliffs.png")
	assert(not source.is_empty(), "Accepted terrain source could not be loaded")
	source.convert(Image.FORMAT_RGBA8)
	var cliffs := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var columns := [16, 176, 330, 483, 634, 788, 943, 1094, 1248]
	var rows := [24, 188, 340, 491, 628, 762, 890, 1042, 1190]

	for y in range(8):
		for x in range(8):
			var region := Rect2i(
				columns[x] + 2,
				rows[y] + 2,
				columns[x + 1] - columns[x] - 4,
				rows[y + 1] - rows[y] - 4
			)

			_blit(source, region, cliffs, Vector2i(x, y))

	assert(cliffs.save_png(ROOT + "cliffs.png") == OK)

static func _blit(source: Image, region: Rect2i, target: Image, cell: Vector2i) -> void:
	var tile := source.get_region(region)

	tile.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	target.blit_rect(tile, Rect2i(0, 0, 32, 32), cell * 32)

static func _cell(image: Image, column: int, row: int) -> Image:
	return image.get_region(Rect2i(column * 32, row * 32, 32, 32))

static func _connections(ground: Image) -> void:
	# Complete missing corner orientations by reusing quarters of the accepted art.
	# This assembles existing pixels; it does not paint replacement surfaces.
	var result := Image.create(512, 288, false, Image.FORMAT_RGBA8)
	var straight := {3: 3, 12: 2, 5: 5, 10: 4}

	for row in range(8):
		var first := _cell(ground, 0, row)
		var second := _cell(ground, 0, 3) if row == 0 else _cell(ground, 1, row)
		var outside := _cell(ground, 8, row).get_region(Rect2i(16, 16, 16, 16))
		# Shoreline bends sit in the top-left quarter of the accepted arch tile.
		# Its bottom-right quarter is solid water and creates square protrusions.

		if row >= 6:
			outside = _cell(ground, 6, row).get_region(Rect2i(0, 0, 16, 16))

		var inside := second.duplicate()

		inside.blit_rect(_cell(ground, 6, row), Rect2i(0, 0, 16, 16), Vector2i.ZERO)
		inside.blit_rect(_cell(ground, 4, row), Rect2i(16, 0, 16, 16), Vector2i(16, 0))
		inside.blit_rect(_cell(ground, 2, row), Rect2i(0, 16, 16, 16), Vector2i(0, 16))

		for mask in range(16):
			var tile := first.duplicate()

			if mask == 15:
				tile = second.duplicate()
			elif straight.has(mask):
				tile = _cell(ground, straight[mask], row)
			elif row >= 6 and mask in [1, 2, 4, 8]:
				tile = outside.duplicate()
				tile.resize(32, 32, Image.INTERPOLATE_NEAREST)

				if mask in [1, 4]:
					tile.flip_x()

				if mask in [1, 2]:
					tile.flip_y()
			elif mask in [7, 11, 13, 14]:
				tile = inside.duplicate()

				if mask in [7, 13]:
					tile.flip_x()

				if mask in [7, 11]:
					tile.flip_y()
			else:
				for bit in range(4):
					if not mask & (1 << bit):
						continue

					var quarter := outside.duplicate()

					if bit % 2 == 0:
						quarter.flip_x()

					if bit < 2:
						quarter.flip_y()

					tile.blit_rect(quarter, Rect2i(0, 0, 16, 16), Vector2i(bit % 2, bit / 2) * 16)

			result.blit_rect(tile, Rect2i(0, 0, 32, 32), Vector2i(mask, row) * 32)

	# Reuse the existing grass shoreline silhouette with the accepted sand surface.

	var sand := _cell(ground, 0, 7)

	for mask in range(16):
		var tile := _cell(result, mask, 6)

		for y in range(32):
			for x in range(32):
				var pixel := tile.get_pixel(x, y)

				if pixel.b > pixel.r * 1.1 and pixel.g > pixel.r * 1.1:
					tile.set_pixel(x, y, sand.get_pixel(x, y))

		result.blit_rect(tile, Rect2i(0, 0, 32, 32), Vector2i(mask, 8) * 32)

	assert(result.save_png(ROOT + "connections.png") == OK)
