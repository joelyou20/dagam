extends Node3D
const STATION = preload("res://Scripts/World/ConversationStation.gd")
var gate: Node3D

func _ready() -> void:
	if AlchemyManager.legacy_catalog_enabled:
		return

	station("rival", Vector3(0.625, 0.27, -1.125))
	wall(Vector3(-2.625, 0.125, -1.25), Vector3(0.25, 0.25, 1.5))
	wall(Vector3(-1.375, 0.125, -1.25), Vector3(0.25, 0.25, 1.5))
	wall(Vector3(-2.125, 0.125, -1.875), Vector3(1.5, 0.25, 0.25))
	wall(Vector3(-2.5, 0.125, -0.625), Vector3(0.5, 0.25, 0.25))
	wall(Vector3(-1.625, 0.125, -0.625), Vector3(0.75, 0.25, 0.25))
	gate = wall(Vector3(-2.125, 0.125, -0.625), Vector3(0.25, 0.25, 0.25))
	station("chest", Vector3(-2.125, 0.02, -1.625))
	MeadowSprite.add(self, 14, Vector3(-2.125, 0.02, -1.625), 0.17, 0.20)

func _process(_delta: float) -> void:
	if gate == null:
		return

	var player = PlayerManager.get_player_node()
	var inside: bool = (
		is_instance_valid(player)
		and player.global_position.z < -0.625
		and player.global_position.x > -2.75
		and player.global_position.x < -1.4
	)
	var open: bool = (
		AlchemyManager.region.puzzle.pressed(AlchemyManager)
		or AlchemyManager.progress.state.flags.get(
			AlchemyManager.region.puzzle.completion_key, false
		)
		or inside
	)

	gate.visible = not open
	gate.get_node("Body").collision_layer = 0 if open else 1
	gate.get_node("Body").collision_mask = 0 if open else 1

func station(conversation: String, point: Vector3) -> void:
	var node := STATION.new()

	node.conversation = conversation
	node.position = WorldGrid.snap(point)

	if conversation == "chest":
		node.add_to_group("grid_obstacle")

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
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	if color in [Color("79725d"), Color("8c6940")]:
		material.albedo_color = Color.WHITE
		material.albedo_texture = load("res://Assets/Sprites/MeadowPixel/wood.png")

	mesh.material = material
	visual.mesh = mesh
	visual.position = point
	parent.add_child(visual)
