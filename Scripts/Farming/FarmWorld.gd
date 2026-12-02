extends Node3D
const ITEM = preload("res://Scenes/World/AlchemyItem.tscn")
var _views: Dictionary = {}

func _ready() -> void:
	AlchemyManager.state_restored.connect(refresh)
	AlchemyManager.world_changed.connect(refresh)
	refresh()

func refresh() -> void:
	var scene: String = get_parent().scene_file_path
	var desired := {}

	for id in AlchemyManager.farming.plots:
		var plot: Dictionary = AlchemyManager.farming.plots[id]

		if plot.scene != scene:
			continue

		var stage := {
			"seed": plot.get("seed", ""),
			"crop": plot.get("crop", ""),
			"mature": AlchemyManager.farming.ready(id, AlchemyManager.progress.state.day)
		}

		desired[id] = true

		if _views.has(id) and _views[id].stage == stage:
			continue

		_remove_view(id)
		_views[id] = {"node": _build_plot(id, plot, stage.mature), "stage": stage}

	for id in _views.keys():
		if not desired.has(id):
			_remove_view(id)

func _remove_view(id: String) -> void:
	if not _views.has(id):
		return

	var node: Node = _views[id].node

	remove_child(node)
	node.queue_free()
	_views.erase(id)

func _build_plot(id: String, plot: Dictionary, mature: bool) -> Node3D:
	var view := Node3D.new()

	view.name = "Plot_%s" % id.sha256_text().substr(0, 12)
	add_child(view)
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
	view.add_child(tile)

	if not plot.has("planted"):
		return view

	tile.add_to_group("grid_obstacle")

	if mature:
		var crop := ITEM.instantiate()

		crop.item_id = AlchemyManager.farming.crop_for_seed(plot.seed).item_id
		crop.instance_id = plot.crop
		crop.position = point
		view.add_child(crop)
	else:
		var sprout := Sprite3D.new()

		sprout.texture = AlchemyManager.sprite(
			AlchemyManager.farming.crop_for_seed(plot.seed).item_id
		)
		sprout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprout.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprout.pixel_size = 0.0005
		sprout.position = point + Vector3.UP * 0.025
		view.add_child(sprout)

	return view
