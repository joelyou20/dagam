extends RefCounted
## Per-session quest status. Authored QuestResource assets are never mutated.
var states: Dictionary = {}

func state_of(id: String, initial: int) -> int:
	return int(states.get(id, initial))

func set_state(id: String, value: int) -> void:
	states[id] = value

func restore(active: Array, completed: Array) -> void:
	states.clear()

	for id in active:
		states[id] = QuestResource.QuestState.ACTIVE

	for id in completed:
		states[id] = QuestResource.QuestState.COMPLETED
