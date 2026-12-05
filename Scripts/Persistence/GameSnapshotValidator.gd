extends RefCounted
const Session = preload("res://Scripts/Hex/HexSession.gd")

static func validate(data: Variant, systems: Dictionary) -> bool:
	if not data is Dictionary:
		return false

	for key in ["alchemy", "hex", "dialogs", "flags", "quests", "player"]:
		if not data.get(key) is Dictionary:
			return false

	return (
		valid_destination(data)
		and systems.alchemy.valid_collection(data.alchemy)
		and valid_story(data)
		and systems.quests.valid_quests(data.quests)
		and valid_player(data.player)
		and valid_dialogs(data.dialogs, systems.dialogs)
		and systems.flags.valid_flags(data.flags)
		and valid_hex(data.hex)
	)

static func valid_destination(data: Dictionary) -> bool:
	var path = data.get("player_scene")
	var point = data.get("player_position")

	return (
		path is String
		and path.begins_with("res://")
		and ResourceLoader.exists(path, "PackedScene")
		and point is Vector2
		and point.is_finite()
	)

static func valid_player(data: Dictionary) -> bool:
	if not data.get("id") is String or not data.get("name") is String:
		return false

	for key in ["level", "experience", "xp_to_next_level"]:
		if not integer(data.get(key)):
			return false

	return (
		data.level >= 1
		and data.xp_to_next_level >= 1
		and number(data.get("xp_growth_rate"))
		and data.xp_growth_rate >= 1
	)

static func valid_dialogs(data: Dictionary, dialogs: Node) -> bool:
	if data.size() != dialogs.dialog_registry.size():
		return false

	for npc in data:
		if not dialogs.dialog_registry.has(npc) or not data[npc] is Dictionary:
			return false

		var dialog_resource: DialogResource = dialogs.dialog_registry[npc]

		if data[npc].size() != dialog_resource.entries.size():
			return false

		for id in data[npc]:
			if (
				not dialog_resource.entries.any(func(entry): return entry.id == id)
				or not integer(data[npc][id], DialogState.State.size() - 1)
			):
				return false

	return true

static func valid_hex(data: Dictionary) -> bool:
	if data.is_empty():
		return true

	if data.get("version") != 1 or not data.get("game") is Dictionary:
		return false

	var context: Dictionary = data.game.get("context", {})
	var encounter = context.get("encounter")

	if encounter != null:
		if not encounter is Dictionary or not encounter.get("resource_path") is String:
			return false

		var path: String = encounter.resource_path

		if (
			not path.begins_with("res://")
			or not ResourceLoader.exists(path)
			or not load(path) is BattleEncounterResource
		):
			return false

	var candidate = Session.new()

	return (
		candidate.initialize()
		and not candidate.request({"op": "load", "game": data.game}).is_empty()
	)

static func number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func integer(value: Variant, maximum := 2147483647) -> bool:
	return number(value) and value >= 0 and value <= maximum and value == int(value)

static func valid_story(data: Dictionary) -> bool:
	var story = data.alchemy.get("story", {})

	if story.is_empty():
		return true

	if story.get("quests") != data.quests or story.get("flags") != data.flags:
		return false

	var progress: Dictionary = story.get("player_progress", {})

	return progress.keys().all(func(key): return data.player.get(key) == progress[key])
