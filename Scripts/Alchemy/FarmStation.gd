extends Interactable
var kind := "plot"
var index := 0
var caption := "Farm plot"

func _ready() -> void:
	var area := Area3D.new()

	area.name = "Area3D"
	area.collision_layer = 0
	area.collision_mask = 1
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()

	sphere.radius = 0.38
	shape.shape = sphere
	area.add_child(shape)
	add_child(area)
	super._ready()

func show_action_bubble() -> void:
	pass

func hide_action_bubble() -> void:
	pass

func _on_interact() -> void:
	FarmUI.open(kind, index)
