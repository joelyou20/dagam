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

	sphere.radius = 0.6
	shape.shape = sphere
	area.add_child(shape)
	add_child(area)
	super._ready()

func show_action_bubble() -> void:
	if not has_node("Caption"):
		var label := Label3D.new()

		label.name = "Caption"
		label.text = "E · " + caption
		label.font_size = 24
		label.pixel_size = 0.001
		label.position.y = 0.22
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(label)

	$Caption.show()

func hide_action_bubble() -> void:
	if has_node("Caption"):
		$Caption.hide()

func _on_interact() -> void:
	FarmUI.open(kind, index)
