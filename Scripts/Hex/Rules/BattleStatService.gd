class_name HexBattleStatService
extends RefCounted
## Ordered modifiers preserve the clamp boundary between base auras and Stalwart.
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _modifiers: Array[Dictionary] = []

func _init(
	match_state: HexBattleMatchState, catalog: HexBattleCardCatalog, queries: HexBattleQueries
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries

func register_modifier(id: String, priority: int, modifier: Callable) -> bool:
	if id.is_empty() or not modifier.is_valid():
		return false

	if _modifiers.any(func(entry): return entry.id == id):
		return false

	_modifiers.append({"id": id, "priority": priority, "apply": modifier})
	_modifiers.sort_custom(
		func(a, b): return a.id < b.id if a.priority == b.priority else a.priority < b.priority
	)

	return true

func stats(card: Dictionary) -> Dictionary:
	var definition := _catalog.definition(card)
	var attack := int(definition.get("attack", 0)) + int(card.get("attackBonus", 0))
	var health := int(card.get("baseHp", definition.get("hp", 0)))
	var minimum_health := 1

	for modifier in card.get("mods", []):
		if modifier.until < _match.data.turn:
			continue

		attack += int(modifier.get("attack", 0))
		health += int(modifier.get("maxHp", 0))

		if modifier.get("maxHp", 0) < 0:
			minimum_health = 0

	var result := {
		"attack": attack, "maxHp": maxi(minimum_health, health - int(card.get("scars", 0)))
	}

	for modifier in _modifiers:
		modifier.apply.call(card, result)

	return result
