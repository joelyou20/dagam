extends Node3D
## Shared surface materials and a reusable pond surface keep scenery editable.
const WATER_CENTER := Vector3(2.0, 0.014, -0.125)
const WATER_RADIUS := Vector2(0.6, 0.46)

func _ready() -> void:
	var excluded = load("res://Scripts/Farming/UnfarmableArea.gd").new()

	excluded.position = WATER_CENTER
	excluded.radius = WATER_RADIUS
	add_child(excluded)
	var root := get_parent()

	for visual in root.find_children("*", "MeshInstance3D", true, false):
		var surface := ""
		var title := str(visual.name)

		if title.ends_with("Boundary"):
			visual.visible = false

		if title in ["Island", "RaisedClearing"]:
			surface = "cliff"
		elif title.ends_with("Boundary") or title.begins_with("ClearingStone"):
			surface = "rock"
		elif title == "SupplyCrate" or title.begins_with("CardBox"):
			surface = "crate"
		elif title in ["Counter", "Ramp"] or title.begins_with("RampPlank"):
			surface = "bark"

		if title == "SupplyCrate" or title.begins_with("CardBox"):
			var point: Vector3 = visual.global_position

			point.y = 0.02 if title == "SupplyCrate" else point.y
			MeadowSprite.add(
				self, 14, to_local(point), 0.20 if title == "SupplyCrate" else 0.09, 0.22
			)
			visual.visible = false

		if not surface.is_empty():
			visual.material_override = load("res://Resources/World/" + surface + ".tres")
		elif visual.get_active_material(0) is StandardMaterial3D:
			var flat: StandardMaterial3D = visual.get_active_material(0).duplicate()

			flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			visual.material_override = flat

	var environment: Environment = root.get_node("WorldEnvironment").environment
	var sky := Sky.new()
	var material := ShaderMaterial.new()

	material.shader = load("res://Resources/World/meadow_sky.gdshader")
	sky.sky_material = material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	build_pond()

func build_pond() -> void:
	var surface := SurfaceTool.new()

	surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	for index in range(64):
		for angle in [-1.0, index * TAU / 64, (index + 1) * TAU / 64]:
			var point := Vector2.ZERO if angle < 0 else Vector2(cos(angle), sin(angle))

			surface.set_uv(point * 0.5 + Vector2.ONE * 0.5)
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(point.x * WATER_RADIUS.x, 0, point.y * WATER_RADIUS.y))

	var water := MeshInstance3D.new()
	var material := ShaderMaterial.new()

	material.shader = load("res://Resources/World/pond.gdshader")
	water.name = "Pond"
	water.mesh = surface.commit()
	water.material_override = material
	water.position = WATER_CENTER
	add_child(water)
	var bank := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()

	shape.radius = WATER_RADIUS.y * 0.95
	shape.height = 0.1
	collision.shape = shape
	bank.position = WATER_CENTER
	bank.add_child(collision)
	add_child(bank)
