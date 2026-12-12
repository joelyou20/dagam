class_name Spawner
extends RefCounted
## Records frequency-limited rolls inside the caller's save transaction.

var _rolls: Dictionary
var _random: RandomNumberGenerator

func _init(rolls: Dictionary, random: RandomNumberGenerator) -> void:
	_rolls = rolls
	_random = random

static func attempt_key(rule: SpawnRule, key: String, day: int) -> String:
	return "%s/day-%d" % [key, day] if rule.frequency == SpawnRule.TriggerFrequency.DAILY else key

func has_attempted(rule: SpawnRule, key: String) -> bool:
	return rule.frequency != SpawnRule.TriggerFrequency.ALWAYS and _rolls.has(key)

func succeeded(rule: SpawnRule, key: String) -> bool:
	return has_attempted(rule, key) and _passes(rule, _rolls[key])

func attempt(rule: SpawnRule, key: String) -> bool:
	if has_attempted(rule, key):
		return false

	var roll := _random.randf()

	if rule.frequency != SpawnRule.TriggerFrequency.ALWAYS:
		_rolls[key] = roll

	return _passes(rule, roll)

func _passes(rule: SpawnRule, roll: float) -> bool:
	return rule.spawn_chance >= 1.0 or roll < rule.spawn_chance
