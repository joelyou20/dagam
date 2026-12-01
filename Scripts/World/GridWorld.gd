extends Node3D

func _ready() -> void:
	if AlchemyManager.legacy_catalog_enabled:
		return

	get_parent().set_meta("world_grid", true)
	var material: ShaderMaterial = load("res://Resources/Terrain/meadow_ground.tres")

	material.set_shader_parameter("cell_size", WorldGrid.CELL_SIZE)

	for path in ["Island/Body", "RaisedClearing/Body", "Ramp/Body"]:
		var body := get_parent().get_node_or_null(path)

		if body != null:
			body.add_to_group("grid_floor")
			body.add_to_group("farmable_floor")

	for node in get_parent().get_children():
		if (
			node is Node3D
			and not node.is_queued_for_deletion()
			and (
				node.name.begins_with("Tree")
				or node.name in ["Market", "Rival", "CaptainRowan", "Liora", "SupplyCrate"]
			)
		):
			node.position = WorldGrid.snap(
				node.position, Vector2i(3, 2) if node.name == "Market" else Vector2i.ONE
			)
			node.add_to_group("grid_obstacle")
			node.set_meta("footprint", Vector2i(3, 2) if node.name == "Market" else Vector2i.ONE)

	var shopkeeper := get_parent().get_node_or_null("Market/Shopkeeper")

	if shopkeeper is Node3D:
		shopkeeper.global_position = WorldGrid.snap(shopkeeper.global_position)
		shopkeeper.add_to_group("grid_obstacle")
