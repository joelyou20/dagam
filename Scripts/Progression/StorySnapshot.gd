extends RefCounted
## Coordinates the story domains that must commit with a collection reward.
const PLAYER_FIELDS := ["level", "experience", "xp_to_next_level"]

static func capture() -> Dictionary:
	var player_progress := {}

	for field in PLAYER_FIELDS:
		player_progress[field] = PlayerManager.player.get(field)

	return {
		"quests": QuestManager.save_quests(),
		"flags": FlagManager.save_flags(),
		"player_progress": player_progress
	}

static func valid(data: Variant) -> bool:
	if not data is Dictionary or not QuestManager.valid_quests(data.get("quests")):
		return false

	if not data.get("flags") is Dictionary or not data.get("player_progress") is Dictionary:
		return false

	var known_flags := FlagManager.save_flags()

	if data.flags.size() != known_flags.size():
		return false

	for id in data.flags:
		if not known_flags.has(id) or not data.flags[id] is bool:
			return false

	return _valid_player_progress(data.player_progress)

static func _valid_player_progress(data: Dictionary) -> bool:
	for field in PLAYER_FIELDS:
		var value = data.get(field)

		if not (value is int or value is float) or not is_finite(float(value)):
			return false

		if value != int(value) or value < (0 if field == "experience" else 1):
			return false

	return true

static func restore(data: Dictionary) -> void:
	QuestManager.load_quests(data.quests)
	FlagManager.load_flags(data.flags)

	for field in PLAYER_FIELDS:
		PlayerManager.player.set(field, int(data.player_progress[field]))
