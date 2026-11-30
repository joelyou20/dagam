extends Interactable
@export_enum("rival", "chest") var conversation := "rival"

func _ready() -> void:
	var area := Area3D.new()
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()

	area.name = "Area3D"
	area.collision_layer = 0
	area.collision_mask = 1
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
	var dialogue = load("res://Scripts/World/WorldConversations.gd")

	if conversation == "rival":
		dialogue.rival()
	else:
		dialogue.chest()
