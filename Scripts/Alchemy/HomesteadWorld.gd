extends Node3D
const STATION = preload("res://Scripts/Alchemy/FarmStation.gd")
const ITEM = preload("res://Scripts/Alchemy/AlchemyItem.gd")
const FARM = preload("res://Scripts/Alchemy/HomesteadState.gd")
var plots: Node3D
var gate: Node3D
var hud: Label

func _ready() -> void:
	if AlchemyManager.legacy_catalog_enabled:
		return

	plots = Node3D.new()
	add_child(plots)
	station("sleep", FARM.BED, "Rest until tomorrow")
	box(self, Vector3(0.375, 0.06, 2.0), Vector3(0.25, 0.1, 0.5), Color("725039"))
	box(self, Vector3(0.375, 0.125, 2.0), Vector3(0.23, 0.04, 0.25), Color("5f889e"))
	box(self, Vector3(0.375, 0.13, 1.875), Vector3(0.2, 0.04, 0.09), Color("e9dfc1"))
	station("rival", Vector3(0.625, 0.27, -1.125), "Talk to your rival")
	var bed_body := StaticBody3D.new()
	var bed_shape := CollisionShape3D.new()
	var bed_box := BoxShape3D.new()

	bed_box.size = Vector3(WorldGrid.CELL_SIZE * 0.92, 0.12, WorldGrid.CELL_SIZE * 1.9)
	bed_shape.shape = bed_box
	bed_body.position = FARM.BED + Vector3.UP * 0.04
	bed_body.add_child(bed_shape)
	add_child(bed_body)
	build_puzzle()
	var layer := CanvasLayer.new()

	layer.layer = 1
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(18, 15)
	hud.add_theme_font_size_override("font_size", 18)
	hud.add_theme_constant_override("outline_size", 5)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	AlchemyManager.state_restored.connect(refresh)
	refresh()

func refresh() -> void:
	for child in plots.get_children():
		plots.remove_child(child)
		child.queue_free()

	var farm: Dictionary = AlchemyManager.homestead.state

	for index in range(FARM.PLOTS.size()):
		var point: Vector3 = FARM.PLOTS[index]
		var data: Dictionary = farm.plots[index]

		box(
			plots,
			point,
			Vector3(WorldGrid.CELL_SIZE * 0.9, 0.025, WorldGrid.CELL_SIZE * 0.9),
			Color("503a29") if not data.is_empty() else Color("567644")
		)
		var plot := STATION.new()

		plot.kind = "plot"
		plot.index = index
		plot.caption = "Carrot plot"
		plot.position = point
		plots.add_child(plot)

		if data.has("planted"):
			if AlchemyManager.homestead.ready(index):
				var crop := ITEM.new()

				crop.form_id = "carrot"
				crop.instance_id = data.crop
				crop.position = point
				plots.add_child(crop)
			else:
				var sprout := Sprite3D.new()

				sprout.texture = AlchemyManager.sprite("carrot")
				sprout.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				sprout.pixel_size = 0.0005
				sprout.position = point + Vector3.UP * 0.12
				plots.add_child(sprout)

	ensure_obstacle()
	update_gate()

func ensure_obstacle() -> void:
	var id := "farm/clearing-rock"
	var manager := AlchemyManager

	if not manager.ledger.objects.has(id):
		var point: Vector3 = FARM.PLOTS[0]

		manager.ledger.objects[id] = {
			"id": id,
			"form": "rock",
			"state": "physical",
			"card": "",
			"position": [point.x, point.y, point.z],
			"scene": get_parent().scene_file_path,
			"placed": true,
			"farm_obstacle": true
		}

	var object: Dictionary = manager.ledger.objects[id]

	if object.state == "physical":
		var position := WorldGrid.snap(WorldGrid.position_of(object.position))

		object.position = [position.x, position.y, position.z]
		var item := ITEM.new()

		item.form_id = "rock"
		item.instance_id = id
		item.position = Vector3(object.position[0], object.position[1], object.position[2])
		plots.add_child(item)

func _process(_delta: float) -> void:
	if hud == null:
		return

	var manager := AlchemyManager
	var farm: Dictionary = manager.homestead.state

	hud.visible = not UIManager.has_open_ui() and not HexManager.is_battle_open()
	hud.text = ""
	update_gate()

func update_gate() -> void:
	var manager := AlchemyManager
	var farm: Dictionary = manager.homestead.state
	var player = PlayerManager.get_player_node()
	var inside: bool = (
		is_instance_valid(player)
		and player.global_position.z < -0.625
		and player.global_position.x > -2.75
		and player.global_position.x < -1.4
	)
	var open: bool = manager.ledger.rock_at(FARM.PLATE) or farm.puzzle_done or inside

	gate.visible = not open
	gate.get_node("Body").collision_layer = 0 if open else 1
	gate.get_node("Body").collision_mask = 0 if open else 1

func build_puzzle() -> void:
	station("plate", FARM.PLATE, "Inspect the pressure plate")
	box(self, FARM.PLATE, Vector3(0.275, 0.0175, 0.275), Color("b1a671"))
	wall(Vector3(-2.625, 0.125, -1.25), Vector3(0.25, 0.25, 1.5))
	wall(Vector3(-1.375, 0.125, -1.25), Vector3(0.25, 0.25, 1.5))
	wall(Vector3(-2.125, 0.125, -1.875), Vector3(1.5, 0.25, 0.25))
	wall(Vector3(-2.5, 0.125, -0.625), Vector3(0.5, 0.25, 0.25))
	wall(Vector3(-1.625, 0.125, -0.625), Vector3(0.75, 0.25, 0.25))
	gate = wall(Vector3(-2.125, 0.125, -0.625), Vector3(0.25, 0.25, 0.25))
	station("chest", Vector3(-2.125, 0.01, -1.625), "Open the gardener's chest")
	box(self, Vector3(-2.125, 0.08, -1.625), Vector3(0.2, 0.15, 0.15), Color("8c6940"))

func station(kind: String, point: Vector3, caption: String) -> void:
	var node := STATION.new()

	node.kind = kind
	node.caption = caption

	if kind in ["sleep", "chest"]:
		node.add_to_group("grid_obstacle")
		node.set_meta("footprint", Vector2i(1, 2) if kind == "sleep" else Vector2i.ONE)

	node.position = WorldGrid.snap(point, node.get_meta("footprint", Vector2i.ONE))
	add_child(node)

func wall(point: Vector3, size: Vector3) -> Node3D:
	var node := Node3D.new()

	add_child(node)
	box(node, point, size, Color("79725d"))
	var body := StaticBody3D.new()

	body.name = "Body"
	body.position = point
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()

	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	node.add_child(body)

	return node

func box(parent: Node, point: Vector3, size: Vector3, color: Color) -> void:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()

	mesh.size = size
	var material := StandardMaterial3D.new()

	material.albedo_color = color

	if color == Color("79725d"):
		material.albedo_color = Color.WHITE
		material.albedo_texture = load("res://Assets/Textures/Meadow/wall.png")
	elif color == Color("8c6940"):
		material.albedo_color = Color.WHITE
		material.albedo_texture = load("res://Assets/Textures/Meadow/crate.png")

	mesh.material = material
	visual.mesh = mesh
	visual.position = point
	parent.add_child(visual)
