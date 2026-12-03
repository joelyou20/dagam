@tool
class_name Interactable
extends Node2D
@export var flags_enabled: Array[FlagData.FlagName]
@export var player_group := "Player"
@export var interaction_priority := 1
var flag_manager := FlagManager
var is_enabled := true

func _ready() -> void:
	if Engine.is_editor_hint():
		return

	var area: Area2D = $Area2D

	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)

func interact() -> void:
	for flag in flags_enabled:
		flag_manager.set_flag(flag)

	_on_interact()

func _on_interact() -> void:
	push_error("_on_interact() not implemented in " + str(self))

func show_action_bubble() -> void:
	pass

func hide_action_bubble() -> void:
	pass

func is_interactable() -> bool:
	return is_enabled and is_inside_tree() and is_visible_in_tree()

func get_interaction_score(player_position: Vector2, player_direction: Vector2) -> float:
	var offset := global_position - player_position
	var distance := offset.length() / WorldGrid.CELL_SIZE

	return (
		interaction_priority * 0.05
		+ 1.0 / maxf(1.0, distance)
		+ offset.normalized().dot(player_direction) * 2.0
	)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group(player_group):
		body.get_node("Interact").add_target(self)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group(player_group):
		body.get_node("Interact").remove_target(self)
