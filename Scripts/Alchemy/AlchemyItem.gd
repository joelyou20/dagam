@tool
class_name AlchemyItem
extends Interactable
const Inscription = preload("res://Scripts/Alchemy/InscriptionRules.gd")
const Stamina = preload("res://Scripts/Player/PlayerStamina.gd")
## Authored and dynamic world objects share the same interaction and sprite scenes.
@export var source_id := ""
@export var cuttable := false
@export var solid_override := false
@export var card_resource: CardResource:
	set(value):
		card_resource = value

		if value != null:
			item_id = value.world_key

		if is_node_ready():
			_update_visuals()
var item_id := "rock"
var instance_id := ""
var inscribing := false
var visual: Sprite2D
var display_height := 0.0
var resting_position := Vector2.ZERO
var resting_rotation := 0.0
var progress_ring: Control
var feedback := ""
var charge_feedback: Node2D
var card: CardResource

func _ready() -> void:
	if Engine.is_editor_hint():
		_update_visuals()

		return

	add_to_group("alchemy_item")
	card = (card_resource if card_resource != null else AlchemyManager.catalog.source_card(item_id))

	if card == null:
		push_error("Missing card Resource: " + item_id)
		queue_free()

		return

	visual = $Visual
	var body := $Body

	display_height = visual.configure(card, ZoneGrid.CELL_SIZE)
	body.configure(card, ZoneGrid.CELL_SIZE, solid_override)
	$Weight.configure(card.collision_dimensions(ZoneGrid.CELL_SIZE), card.solid)
	resting_position = visual.position
	resting_rotation = visual.rotation
	interaction_priority = card.interaction_priority

	super._ready()

func size_in_grid_cells() -> Vector2i:
	return card_resource.size_in_cells if card_resource != null else Vector2i.ONE

func is_interactable() -> bool:
	return super.is_interactable() if item_id == "bed" else can_inscribe()

func can_inscribe() -> bool:
	return (
		super.is_interactable()
		and not inscribing
		and not AlchemyManager.world_objects.records.get(instance_id, {}).get("inscribed", false)
	)

func _calculate_height() -> float:
	return display_height

func show_action_bubble() -> void:
	AlchemyManager.mark_seen(item_id)

	if not is_instance_valid(charge_feedback):
		_build_prompt()

	charge_feedback.show_feedback(
		feedback, PlayerManager.player.stamina >= Stamina.INSCRIPTION_COST
	)

func _build_prompt() -> void:
	charge_feedback = load("res://Scenes/Interactions/InteractionCharge.tscn").instantiate()
	add_child(charge_feedback)
	charge_feedback.configure(display_height)
	progress_ring = charge_feedback.ring

func hide_action_bubble() -> void:
	super.hide_action_bubble()

	if is_instance_valid(charge_feedback):
		charge_feedback.hide_feedback()

func get_interaction_score(player_position: Vector2, player_direction: Vector2) -> float:
	return super.get_interaction_score(player_position, player_direction) + card.interaction_bias

func set_charge(progress: float, elapsed: float) -> void:
	feedback = ""
	show_action_bubble()
	var tired: bool = PlayerManager.player.stamina < Stamina.INSCRIPTION_COST

	progress_ring.set_progress(progress, tired)

	if elapsed > Inscription.TAP_SECONDS:
		visual.position = resting_position + Vector2(sin(elapsed * 65) * 2, 0)
		visual.rotation = sin(elapsed * 58) * 0.04

func cancel_charge() -> void:
	if is_instance_valid(progress_ring):
		progress_ring.set_progress(0, false)

	if not inscribing and is_instance_valid(visual):
		visual.position = resting_position
		visual.rotation = resting_rotation

func _on_interact() -> void:
	inscribe_card()

func inscribe_card() -> void:
	if not can_inscribe():
		return

	cancel_charge()
	var result: Dictionary = AlchemyManager.inscribe(instance_id, item_id)

	if not result.ok:
		feedback = result.message
		var player = PlayerManager.get_player_node()

		if is_instance_valid(player) and PlayerManager.player.stamina < Stamina.INSCRIPTION_COST:
			player.get_node("Animation").play_action("tired", 1.2)

		return

	inscribing = true
	hide_action_bubble()
	var tween := create_tween()

	tween.tween_property(visual, "modulate", Color(1.6, 1.6, 1.6, 1), 0.15)
	tween.tween_property(visual, "modulate", Color.WHITE, 0.2)
	tween.finished.connect(_finish_inscription)

func _finish_inscription() -> void:
	inscribing = false
	cancel_charge()

func _update_visuals() -> void:
	if card_resource != null and has_node("Visual"):
		$Visual.configure(card_resource, ZoneGrid.CELL_SIZE)
		$Body.configure(card_resource, ZoneGrid.CELL_SIZE, solid_override)
		$Weight.configure(
			card_resource.collision_dimensions(ZoneGrid.CELL_SIZE), card_resource.solid
		)

func refresh_presentation() -> void:
	card = (card_resource if card_resource != null else AlchemyManager.catalog.source_card(item_id))

	if card != null:
		display_height = $Visual.configure(card, ZoneGrid.CELL_SIZE)
		$Body.configure(card, ZoneGrid.CELL_SIZE, solid_override)
		$Weight.configure(card.collision_dimensions(ZoneGrid.CELL_SIZE), card.solid)

func set_source_available(available: bool) -> void:
	visible = available
	is_enabled = available
	var body := get_node_or_null("Body") as CollisionObject2D

	if body != null:
		body.collision_layer = 1 if available else 0
