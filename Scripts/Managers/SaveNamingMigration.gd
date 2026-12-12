class_name SaveNamingMigration
extends RefCounted
## Save keys and resource paths used by builds before the terminology update.
const OLD_COLLECTION := "alchemy"
const OLD_BATTLE := "hex"
const OLD_BATTLE_RESOURCES := "res://Resources/Hex/"

static func full_game(data: Dictionary) -> Dictionary:
	var migrated := data.duplicate(true)

	if migrated.has(OLD_COLLECTION) and not migrated.has("collection"):
		migrated["collection"] = migrated[OLD_COLLECTION]
		migrated.erase(OLD_COLLECTION)

	if migrated.has(OLD_BATTLE) and not migrated.has("battle"):
		migrated["battle"] = migrated[OLD_BATTLE]
		migrated.erase(OLD_BATTLE)

	var battle: Variant = migrated.get("battle")

	if battle is Dictionary and battle.get("game") is Dictionary:
		_update_match(battle.game)

	return migrated

static func match_state(data: Dictionary) -> Dictionary:
	var migrated := data.duplicate(true)

	_update_match(migrated)

	return migrated

static func _update_match(data: Dictionary) -> void:
	var context: Variant = data.get("context")

	if not context is Dictionary:
		return

	if context.has(OLD_COLLECTION) and not context.has("collection"):
		context["collection"] = context[OLD_COLLECTION]
		context.erase(OLD_COLLECTION)

	var encounter: Variant = context.get("encounter")

	if encounter is Dictionary:
		var path: Variant = encounter.get("resource_path")

		if path is String and path.begins_with(OLD_BATTLE_RESOURCES):
			encounter.resource_path = (
				"res://Resources/Battle/" + path.trim_prefix(OLD_BATTLE_RESOURCES)
			)

	if context.get("practice_game") is Dictionary:
		_update_match(context.practice_game)
