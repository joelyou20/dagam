class_name BattleMatchState
extends RefCounted
## Canonical runtime state is separate from authored rules and card cards_by_id.
const RandomSource = preload("res://Scripts/Battle/Rules/BattleRandom.gd")
var data: Dictionary = {}

func create(
	player_deck: Array,
	enemy_deck: Array,
	seed_value: int,
	rules: BattleStandardRules,
	context: Dictionary = {}
) -> void:
	data = {
		"v": 3,
		"rules": rules.snapshot(),
		"context": context.duplicate(true),
		"challengeStats": {"plays": 0, "nonCreature": 0, "spellsByDay": {}},
		"seed": seed_value & RandomSource.MASK,
		"serial": 0,
		"turn": 0,
		"active": 0,
		"phase": "coin",
		"winner": null,
		"players": [],
		"field": null,
		"tasks": [],
		"stack": [],
		"choice": null,
		"attacks": [],
		"log": [],
		"recorded": false,
		"fx": [],
		"fxSerial": 0,
		"fxAck": 0,
		"coin": {"call": null, "face": null, "winner": null}
	}

	for deck in [player_deck, enemy_deck]:
		data.players.append(_create_player(deck, data.players.size(), rules, context))

func snapshot() -> Dictionary:
	return data.duplicate(true)

func _create_player(
	deck: Array, side: int, rules: BattleStandardRules, context: Dictionary
) -> Dictionary:
	var instances := []

	for id in deck:
		data.serial += 1
		instances.append(
			{
				"uid": "hc-%d" % data.serial,
				"id": id,
				"owner": side,
				"originalOwner": side,
				"spent": {}
			}
		)

	var planes := []
	var encounter: Dictionary = context.encounter if context.get("encounter") is Dictionary else {}
	var layout: Array = encounter.get("planes", [])

	for slot in range(rules.slots):
		var locked := false

		if layout.size() > side and layout[side].size() > slot:
			var terrain = layout[side][slot]

			locked = bool(terrain.get("locked", false)) if terrain is Dictionary else false

		planes.append({"types": [], "level": 0, "locked": locked})

	return {
		"deck": RandomSource.shuffled(data, instances),
		"hand": [],
		"board": _empty_slots(rules.slots),
		"artifacts": _empty_slots(rules.artifact_slots),
		"discard": [],
		"losses": 0,
		"exposure": 0,
		"mulligan": false,
		"turns": 0,
		"planePlayed": false,
		"planes": planes
	}

func _empty_slots(count: int) -> Array:
	var slots := []

	slots.resize(count)

	return slots
