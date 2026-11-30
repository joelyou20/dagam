extends Resource
@export var delivery: Resource
@export var puzzle: Resource
@export var rival_reward: Resource
@export var placement_bounds := Rect2()
@export var plot_positions: Array[Vector3] = []
@export var puzzle_plate := Vector3.ZERO
@export var bed_position := Vector3.ZERO
@export var renewable_items: Array[String] = []
@export_file("*.json") var placements := ""

func contains(point: Vector3) -> bool:
	return (
		placement_bounds.size == Vector2.ZERO
		or placement_bounds.has_point(Vector2(point.x, point.z))
	)
