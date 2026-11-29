class_name AlchemyItem
extends Interactable
## Reuses the player's existing proximity, facing and E-button interaction.
@export var form_id := "rock"
@export var instance_id := ""

var converting := false
var visual: Sprite3D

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
	visual.position.y = float(form.height) * 0.5
	add_child(visual)
	interaction_priority = 3
	super._ready()

func is_interactable() -> bool:
	return super.is_interactable() and not converting

func _calculate_height() -> float:
	return float(AlchemyManager.forms[form_id].height)

func show_action_bubble() -> void:
	super.show_action_bubble()

	if not has_node("Prompt"):
		var prompt := Label3D.new()

		prompt.name = "Prompt"
		prompt.text = "E · Collect " + AlchemyManager.forms[form_id].name
		prompt.font_size = 32
		prompt.pixel_size = 0.0025
		prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		prompt.position.y = _calculate_height() + 0.16
		add_child(prompt)

	$Prompt.show()

func hide_action_bubble() -> void:
	super.hide_action_bubble()

	if has_node("Prompt"):
		$Prompt.hide()

func _on_interact() -> void:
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
