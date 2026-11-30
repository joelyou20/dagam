class_name FormModel
extends RefCounted

static func attach(sprite: Sprite3D, tree: bool) -> void:
	var root := Node3D.new()

	root.position.y = -sprite.position.y
	sprite.add_child(root)
	sprite.texture = null

	if tree:
		var trunk := CylinderMesh.new()

		trunk.top_radius = 0.035
		trunk.bottom_radius = 0.065
		trunk.height = 0.4
		part(root, trunk, Vector3(0, 0.2, 0), "bark")

		for index in range(3):
			var canopy := SphereMesh.new()

			canopy.radius = 0.24 if index == 0 else 0.19
			canopy.height = canopy.radius * 1.7
			part(root, canopy, Vector3((index - 1) * 0.15, 0.43 + index * 0.045, 0), "foliage")
	else:
		var rock := SphereMesh.new()

		rock.radius = 0.105
		rock.height = 0.15
		rock.radial_segments = 9
		rock.rings = 5
		part(root, rock, Vector3(0, 0.075, 0), "rock")

static func part(root: Node3D, mesh: Mesh, point: Vector3, surface: String) -> void:
	var visual := MeshInstance3D.new()

	visual.mesh = mesh
	visual.position = point
	visual.material_override = load("res://Resources/World/" + surface + ".tres")
	root.add_child(visual)
