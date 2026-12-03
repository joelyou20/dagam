@tool
extends StaticBody2D
## The plate identity and safety volume are authored in the scene, not coordinates.
const Puzzle = preload("res://Scripts/Puzzles/PressurePlateReward.gd")
@export var puzzle: Puzzle
@export var safety: Area2D
@onready var collision: CollisionShape2D = $CollisionShape2D

func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or puzzle == null:
		return

	var occupied := (
		safety != null
		and safety.get_overlapping_bodies().any(func(body): return body.is_in_group("Player"))
	)
	var flags: Dictionary = AlchemyManager.progress.state.flags
	var open: bool = (
		occupied or flags.get(puzzle.completion_key, false) or puzzle.pressed(AlchemyManager)
	)

	$Visual.visible = not open
	collision.set_deferred("disabled", open)

func _get_configuration_warnings() -> PackedStringArray:
	return (
		PackedStringArray(["Assign a pressure-plate puzzle Resource."])
		if puzzle == null
		else PackedStringArray()
	)
