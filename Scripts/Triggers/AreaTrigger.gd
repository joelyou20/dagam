class_name AreaTrigger
extends Area2D
## Detects a configurable occupancy condition; outputs are connected through signals.
signal condition_changed(active: bool)
@export var required_group: StringName = &"trigger_weight"
@export_range(1, 100, 1) var minimum_count := 1
var active := false
var _bodies: Dictionary = {}

func _ready() -> void:
	body_entered.connect(_entered)
	body_exited.connect(_exited)
	area_entered.connect(_entered)
	area_exited.connect(_exited)

func _entered(body: Node2D) -> void:
	_bodies[body.get_instance_id()] = weakref(body)
	_evaluate()

func _exited(body: Node2D) -> void:
	_bodies.erase(body.get_instance_id())
	_evaluate()

func _evaluate() -> void:
	var count := 0

	for reference in _bodies.values():
		var body = reference.get_ref()

		if (
			is_instance_valid(body)
			and (required_group.is_empty() or body.is_in_group(required_group))
		):
			count += 1

	var next := count >= minimum_count

	if active != next:
		active = next
		condition_changed.emit(active)
