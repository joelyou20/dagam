extends Node

var _blockers: Dictionary = {}
var _interaction_consumed_through_frame := -1

func consume_interaction_press() -> void:
	# Physics input polling can still see a press after the UI consumes its event.
	_interaction_consumed_through_frame = Engine.get_process_frames() + 1

func interaction_press_consumed() -> bool:
	return Engine.get_process_frames() <= _interaction_consumed_through_frame

func block(source: String):
	_blockers[source] = true

func unblock(source: String):
	_blockers.erase(source)

func is_blocked() -> bool:
	return _blockers.size() > 0

func is_movement_blocked(source: Object = null) -> bool:
	if source != null and source != self:
		return source.is_blocked()

	return is_blocked()
