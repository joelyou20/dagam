extends Node3D
const ITEM = preload("res://Scripts/Alchemy/AlchemyItem.gd")

func _ready() -> void:
	AlchemyManager.state_restored.connect(refresh)
	refresh()

func refresh() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var scene: String = get_parent().scene_file_path

	for id in AlchemyManager.farming.plots:
		var plot: Dictionary = AlchemyManager.farming.plots[id]

		if plot.scene != scene:
			continue

		var point := WorldGrid.position_of(plot.position)
		var tile := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		var material := StandardMaterial3D.new()

		plane.size = Vector2.ONE * WorldGrid.CELL_SIZE
		tile.mesh = plane
		tile.position = point + Vector3.UP * 0.003
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_texture = load("res://Assets/Sprites/MeadowPixel/dirt.png")
		material.albedo_color = Color("9a6848")
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		tile.material_override = material
		add_child(tile)

		if not plot.has("planted"):
			continue

		tile.add_to_group("grid_obstacle")

		if AlchemyManager.farming.ready(id, AlchemyManager.progress.state.day):
			var crop := ITEM.new()

			crop.item_id = AlchemyManager.farming.crop_for_seed(plot.seed).item_id
			crop.instance_id = plot.crop
			crop.position = point
			add_child(crop)
		else:
			var sprout := Sprite3D.new()

			sprout.texture = AlchemyManager.sprite(
				AlchemyManager.farming.crop_for_seed(plot.seed).item_id
			)
			sprout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			sprout.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sprout.pixel_size = 0.0005
			sprout.position = point + Vector3.UP * 0.025
			add_child(sprout)
