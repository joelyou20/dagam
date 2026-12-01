class_name AlchemyItem
extends Interactable
const Transformation = preload("res://Scripts/Alchemy/TransformationRules.gd")
const Stamina = preload("res://Scripts/Player/StaminaSystem.gd")
## Reuses the player's existing proximity, facing and E-button interaction.
@export var item_id := "rock"
@export var instance_id := ""

var converting := false
var visual: Sprite3D
var display_height := 0.0
var resting_position := Vector3.ZERO
var resting_rotation := Vector3.ZERO
var charge_icon: Sprite3D
var charge_view: SubViewport
var progress_ring: Control
var feedback := ""

func _ready() -> void:
	if AlchemyManager.consumed.has(instance_id):
		queue_free()

		return

	add_to_group("alchemy_item")
	var definition: Dictionary = AlchemyManager.items[item_id]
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
	visual = Sprite3D.new()
	visual.texture = AlchemyManager.sprite(item_id)
	visual.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	visual.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	visual.pixel_size = float(definition.height) / visual.texture.get_height()
	var used := visual.texture.get_image().get_used_rect()

	visual.pixel_size = minf(
		visual.pixel_size,
		WorldGrid.footprint(item_id).x * WorldGrid.CELL_SIZE * 0.92 / maxi(1, used.size.x)
	)
	display_height = used.size.y * visual.pixel_size

	visual.position.y = (used.end.y - visual.texture.get_height() * 0.5) * visual.pixel_size
	add_child(visual)

	if definition.get("ground_sprite", false):
		visual.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		visual.rotation.x = -PI / 2
		visual.pixel_size = (
			WorldGrid.footprint(item_id).x * WorldGrid.CELL_SIZE * 0.92 / maxi(1, used.size.x)
		)
		visual.offset = Vector2(32, 32) - Vector2(used.get_center())
		visual.position = Vector3.UP * 0.006
		display_height = 0.02

	resting_position = visual.position
	resting_rotation = visual.rotation

	if definition.get("solid", false):
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var trunk := BoxShape3D.new()
		var footprint := WorldGrid.footprint(item_id)

		var dimensions: Array = definition.get(
			"collision_size",
			[
				footprint.x * WorldGrid.CELL_SIZE * 0.8,
				WorldGrid.CELL_SIZE * 0.7,
				footprint.y * WorldGrid.CELL_SIZE * 0.8
			]
		)

		trunk.size = Vector3(dimensions[0], dimensions[1], dimensions[2])
		collision.shape = trunk
		collision.position.y = trunk.size.y * 0.5
		body.add_child(collision)
		add_child(body)

	interaction_priority = definition.get("interaction_priority", 3)
	super._ready()

func is_interactable() -> bool:
	return super.is_interactable() and not converting

func _calculate_height() -> float:
	return display_height

func show_action_bubble() -> void:
	if not has_node("Prompt"):
		_build_prompt()

	$Prompt.text = feedback
	$Prompt.visible = (
		not feedback.is_empty() and AlchemyManager.progress.state.stamina >= Stamina.TRANSFORM_COST
	)
	charge_icon.visible = progress_ring.progress > 0
	charge_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func _build_prompt() -> void:
	var prompt := Label3D.new()

	prompt.name = "Prompt"
	prompt.font_size = 28
	prompt.pixel_size = 0.0015
	prompt.outline_size = 4
	prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt.no_depth_test = true
	prompt.position.y = display_height + 0.3
	add_child(prompt)
	charge_view = SubViewport.new()
	charge_view.size = Vector2i(64, 64)
	charge_view.transparent_bg = true
	charge_view.disable_3d = true
	progress_ring = load("res://Scripts/Alchemy/InteractionRing.gd").new()
	charge_view.add_child(progress_ring)
	add_child(charge_view)
	charge_icon = Sprite3D.new()
	charge_icon.texture = charge_view.get_texture()
	charge_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	charge_icon.pixel_size = 0.003
	charge_icon.no_depth_test = true
	charge_icon.position.y = display_height + 0.14
	add_child(charge_icon)

func hide_action_bubble() -> void:
	super.hide_action_bubble()

	if has_node("Prompt"):
		$Prompt.hide()
		charge_icon.hide()
		charge_view.render_target_update_mode = SubViewport.UPDATE_DISABLED

func get_interaction_score(player_position: Vector3, player_direction: Vector3) -> float:
	return (
		super.get_interaction_score(player_position, player_direction)
		+ float(AlchemyManager.items[item_id].get("interaction_bias", 0.1))
	)

func set_charge(progress: float, elapsed: float) -> void:
	feedback = ""
	show_action_bubble()
	var tired: bool = AlchemyManager.progress.state.stamina < Stamina.TRANSFORM_COST

	progress_ring.set_progress(progress, tired)

	if elapsed > Transformation.TAP_SECONDS:
		visual.position = resting_position + Vector3(sin(elapsed * 65) * 0.015, 0, 0)
		visual.rotation.z = sin(elapsed * 58) * 0.04

func cancel_charge() -> void:
	if is_instance_valid(progress_ring):
		progress_ring.set_progress(0, false)

	if not converting and is_instance_valid(visual):
		visual.position = resting_position
		visual.rotation = resting_rotation

func _crop_key() -> String:
	return AlchemyManager.farming.crop_key(instance_id)

func pickup_physical() -> void:
	if not is_interactable():
		return

	var crop := _crop_key()
	var result: Dictionary = (
		AlchemyManager.harvest_crop(crop, false)
		if not crop.is_empty()
		else AlchemyManager.take_physical(instance_id, item_id)
	)

	if not result.ok:
		feedback = result.message

func _on_interact() -> void:
	pickup_physical()

func transform_card() -> void:
	if not is_interactable():
		return

	cancel_charge()
	var crop := _crop_key()
	var result: Dictionary = (
		AlchemyManager.harvest_crop(crop, true)
		if not crop.is_empty()
		else AlchemyManager.transform(instance_id, item_id)
	)

	if not result.ok:
		feedback = result.message
		var player = PlayerManager.get_player_node()

		if is_instance_valid(player) and AlchemyManager.progress.state.stamina < 10:
			player.get_node("Animation").play_action("tired", 1.2)

		return

	converting = true
	is_enabled = false
	hide_action_bubble()
	var tween := create_tween().set_parallel(true)

	tween.tween_property(visual, "position:y", visual.position.y + 0.25, 0.3)
	tween.tween_property(visual, "scale", Vector3.ONE * 0.1, 0.3)
	tween.tween_property(visual, "modulate:a", 0.0, 0.3)
	tween.finished.connect(_finish_transform)

func _finish_transform() -> void:
	queue_free()
	AlchemyManager.state_restored.emit()
