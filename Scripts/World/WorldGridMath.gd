class_name WorldGridMath
extends RefCounted
## Shared pixel-grid geometry; no world, scene-tree or singleton dependencies.
const CELL_SIZE := 32.0
const ONE := Vector2i.ONE

static func cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.y / CELL_SIZE))

static func snap(point: Vector2, size := ONE) -> Vector2:
	var origin := Vector2i(
		floori(point.x / CELL_SIZE - size.x * 0.5 + 0.5),
		floori(point.y / CELL_SIZE - size.y * 0.5 + 0.5)
	)

	return (Vector2(origin) + Vector2(size) * 0.5) * CELL_SIZE

static func aligned(point: Vector2, size := ONE) -> bool:
	return point.is_equal_approx(snap(point, size))

static func cells(point: Vector2, size := ONE) -> Array[Vector2i]:
	var first := Vector2i((point / CELL_SIZE - Vector2(size) * 0.5).round())
	var result: Array[Vector2i] = []

	for x in range(size.x):
		for y in range(size.y):
			result.append(first + Vector2i(x, y))

	return result

static func overlap(a: Vector2, a_size: Vector2i, b: Vector2, b_size: Vector2i) -> bool:
	return cells(a, a_size).any(func(index): return index in cells(b, b_size))

static func position_of(data: Array) -> Vector2:
	return Vector2(data[0], data[1])
