class_name AlchemyItem
extends Interactable
## Reuses the player's existing proximity, facing and E-button interaction.
@export var form_id := "rock"
@export var instance_id := ""

var converting := false
var visual: Sprite3D
var display_height := 0.0

func _ready() -> void:
	if AlchemyManager.consumed.has(instance_id):
		queue_free()

		return

	var form: Dictionary = AlchemyManager.forms[form_id]
	var area := Area3D.new()

	area.name = "Area3D"
	area.collision_layer = 0
	area.collision_mask = 1
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()

	sphere.radius = 0.65
	shape.shape = sphere
	area.add_child(shape)
	add_child(area)
	visual = Sprite3D.new()
	visual.texture = AlchemyManager.sprite(form_id)
	visual.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.pixel_size = float(form.height) / visual.texture.get_height()
	var used := visual.texture.get_image().get_used_rect()

	visual.pixel_size = minf(
		visual.pixel_size,
		WorldGrid.footprint(form_id).x * WorldGrid.CELL_SIZE * 0.92 / maxi(1, used.size.x)
	)
	display_height = used.size.y * visual.pixel_size

	visual.position.y = (used.end.y - visual.texture.get_height() * 0.5) * visual.pixel_size
	add_child(visual)

	if "Tree" in form.types or "Rock" in form.types:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var trunk := BoxShape3D.new()
		var footprint := WorldGrid.footprint(form_id)

		trunk.size = Vector3(
			footprint.x * WorldGrid.CELL_SIZE * 0.8,
			WorldGrid.CELL_SIZE * 0.7,
			footprint.y * WorldGrid.CELL_SIZE * 0.8
		)
		collision.shape = trunk
		collision.position.y = WorldGrid.CELL_SIZE * 0.35
		body.add_child(collision)
		add_child(body)

	interaction_priority = 3
	super._ready()

func is_interactable() -> bool:
	return super.is_interactable() and not converting

func _calculate_height() -> float:
	return display_height

func show_action_bubble() -> void:
	if not has_node("Prompt"):
		var prompt := Label3D.new()

		prompt.name = "Prompt"
		prompt.text = "E · Collect " + AlchemyManager.forms[form_id].name
		prompt.font_size = 24
		prompt.pixel_size = 0.001
		prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		prompt.position.y = _calculate_height() + 0.06
		add_child(prompt)

	$Prompt.show()

func hide_action_bubble() -> void:
	super.hide_action_bubble()

	if has_node("Prompt"):
		$Prompt.hide()

func _on_interact() -> void:
	if form_id == "carrot" and not AlchemyManager.legacy_catalog_enabled:
		FarmUI.open("carrot", 0, instance_id)

		return

	if not is_interactable():
		return

	var result := AlchemyManager.transform(instance_id, form_id)

	if not result.ok:
		return

	converting = true
	is_enabled = false
	hide_action_bubble()
	var tween := create_tween().set_parallel(true)

	tween.tween_property(visual, "position:y", visual.position.y + 0.25, 0.3)
	tween.tween_property(visual, "scale", Vector3.ONE * 0.1, 0.3)
	tween.tween_property(visual, "modulate:a", 0.0, 0.3)
	await tween.finished
	queue_free()
