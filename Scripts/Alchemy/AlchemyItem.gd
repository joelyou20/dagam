@tool
class_name AlchemyItem
extends Interactable
const Transformation = preload("res://Scripts/Alchemy/TransformationRules.gd")
const Stamina = preload("res://Scripts/Player/StaminaSystem.gd")
## Authored and dynamic world objects share the same interaction and sprite scenes.
var item_id := "rock"
@export var source_id := ""
@export var authored_definition: AlchemyWorldItemDefinition:
	set(value):
		authored_definition = value

		if value != null:
			item_id = value.id

		if is_node_ready():
			_update_visuals()
var instance_id := ""

var converting := false
var visual: Sprite2D
var display_height := 0.0
var resting_position := Vector2.ZERO
var resting_rotation := 0.0
var progress_ring: Control
var feedback := ""
var charge_feedback: Node2D
var definition: AlchemyWorldItemDefinition

func _ready() -> void:
	if Engine.is_editor_hint():
		_update_visuals()

		return

	add_to_group("alchemy_item")
	definition = AlchemyManager.catalog.item_definition(item_id)

	if definition == null:
		push_error("Missing world-item definition: " + item_id)
		queue_free()

		return

	_ensure_component("Area2D", "res://Scenes/World/InteractionSensor.tscn")
	visual = _ensure_component("Visual", "res://Scenes/World/WorldItemVisual.tscn")
	var body := _ensure_component("Body", "res://Scenes/World/WorldItemCollision.tscn")

	display_height = visual.configure(definition, WorldGrid.CELL_SIZE)
	body.configure(definition, WorldGrid.CELL_SIZE)
	resting_position = visual.position
	resting_rotation = visual.rotation
	interaction_priority = definition.interaction_priority

	super._ready()

func is_interactable() -> bool:
	return (
		super.is_interactable()
		and not converting
		and not AlchemyManager.ledger.objects.get(instance_id, {}).get("studied", false)
	)

func _calculate_height() -> float:
	return display_height

func _ensure_component(title: String, scene: String) -> Node:
	var component := get_node_or_null(title)

	if component == null:
		component = load(scene).instantiate()
		component.name = title
		add_child(component)

	return component

func show_action_bubble() -> void:
	AlchemyManager.mark_seen(item_id)

	if not is_instance_valid(charge_feedback):
		_build_prompt()

	charge_feedback.show_feedback(
		feedback, AlchemyManager.progress.state.stamina >= Stamina.TRANSFORM_COST
	)

func _build_prompt() -> void:
	charge_feedback = load("res://Scenes/World/InteractionCharge.tscn").instantiate()
	add_child(charge_feedback)
	charge_feedback.configure(display_height)
	progress_ring = charge_feedback.ring

func hide_action_bubble() -> void:
	super.hide_action_bubble()

	if is_instance_valid(charge_feedback):
		charge_feedback.hide_feedback()

func get_interaction_score(player_position: Vector2, player_direction: Vector2) -> float:
	return (
		super.get_interaction_score(player_position, player_direction) + definition.interaction_bias
	)

func set_charge(progress: float, elapsed: float) -> void:
	feedback = ""
	show_action_bubble()
	var tired: bool = AlchemyManager.progress.state.stamina < Stamina.TRANSFORM_COST

	progress_ring.set_progress(progress, tired)

	if elapsed > Transformation.TAP_SECONDS:
		visual.position = resting_position + Vector2(sin(elapsed * 65) * 2, 0)
		visual.rotation = sin(elapsed * 58) * 0.04

func cancel_charge() -> void:
	if is_instance_valid(progress_ring):
		progress_ring.set_progress(0, false)

	if not converting and is_instance_valid(visual):
		visual.position = resting_position
		visual.rotation = resting_rotation

func _crop_key() -> String:
	return AlchemyManager.farming.crop_key(instance_id)

func _on_interact() -> void:
	transform_card()

func transform_card() -> void:
	if not is_interactable():
		return

	cancel_charge()
	var crop := _crop_key()
	var result: Dictionary = (
		AlchemyManager.harvest_crop(crop)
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
	hide_action_bubble()
	var tween := create_tween()

	tween.tween_property(visual, "modulate", Color(1.6, 1.6, 1.6, 1), 0.15)
	tween.tween_property(visual, "modulate", Color.WHITE, 0.2)
	tween.finished.connect(_finish_transform)

func _finish_transform() -> void:
	converting = false
	cancel_charge()

func _update_visuals() -> void:
	if authored_definition != null and has_node("Visual"):
		$Visual.configure(authored_definition, WorldGrid.CELL_SIZE)
		$Body.configure(authored_definition, WorldGrid.CELL_SIZE)

func refresh_definition() -> void:
	definition = AlchemyManager.catalog.item_definition(item_id)

	if definition != null:
		display_height = $Visual.configure(definition, WorldGrid.CELL_SIZE)
		$Body.configure(definition, WorldGrid.CELL_SIZE)
