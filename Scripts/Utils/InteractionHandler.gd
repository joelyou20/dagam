extends Node

var _blockers: Dictionary = {}

func block(source: String):
	_blockers[source] = true

func unblock(source: String):
	_blockers.erase(source)

func is_blocked() -> bool:
	return _blockers.size() > 0

func is_movement_blocked(source: Object = null) -> bool:
	if source != null and source != self:
		return source.is_blocked()
	# A held placement preview blocks interactions, while walking stays available.

	return _blockers.keys().any(func(key): return key != "Placement")
