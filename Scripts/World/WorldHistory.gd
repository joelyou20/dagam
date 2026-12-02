extends RefCounted

## Prior-day sources expire with their generation, including studied sources.
## Owned cards, discoveries and permanent sources retain their independent history.

static func compact(objects: Dictionary, rolls: Dictionary, day: int) -> void:
	for id in objects.keys():
		var object: Dictionary = objects[id]

		if (
			object.state == "spent"
			and object.get("generation_day", 0) > 0
			and object.generation_day < day
			and not object.get("placed", false)
		):
			objects.erase(id)

	for key in rolls.keys():
		var marker: int = key.rfind("/day-")

		if marker < 0:
			continue

		var generation: String = key.substr(marker + 5)

		if generation.is_valid_int() and int(generation) < day:
			rolls.erase(key)
