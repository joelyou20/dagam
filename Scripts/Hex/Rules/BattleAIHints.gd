class_name HexBattleAIHints
extends RefCounted
## Read-only heuristic boundary. Content may register hints without changing search.
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _observer: int
var _choices: Dictionary = {}
var _spells: Dictionary = {}

func _init(
	match_state: HexBattleMatchState,
	catalog: HexBattleCardCatalog,
	queries: HexBattleQueries,
	observer: int
) -> void:
	_match = match_state
	_catalog = catalog
	_queries = queries
	_observer = observer

func register_choice(kind: String, recipient: Object, method: StringName) -> bool:
	return _register(_choices, kind, recipient, method)

func register_spell(behavior: String, recipient: Object, method: StringName) -> bool:
	return _register(_spells, behavior, recipient, method)

func choice_score(option: Dictionary) -> float:
	if option.label == "Skip":
		return -1.0

	var task: Dictionary = option.get("task", {})

	if _choices.has(task.get("kind", "")):
		return _invoke(_choices[task.kind], option)

	return 0.0 if task.get("kind") == "bottomOne" else 1.0

func spell_score(side: int, card: Dictionary, option: Dictionary) -> float:
	var total := 0.0

	for effect in _catalog.effects(card):
		if _spells.has(effect.key()):
			total += _invoke(
				_spells[effect.key()],
				{"owner": side, "card": card, "option": option, "effect": effect}
			)

	return total

func card_value(card: Dictionary) -> float:
	var definition := _catalog.definition(card)
	var value := 3.0

	if definition.card_type == "Creature":
		value = (
			float(definition.attack) * 1.5
			+ float(definition.hp)
			+ (3.0 if _queries.units(_observer).size() < 3 else 0.0)
		)
	elif definition.subtype == "Equipment":
		value = 5.0
	elif definition.subtype == "Artifact":
		value = 4.0

	return value

func _register(registry: Dictionary, key: String, recipient: Object, method: StringName) -> bool:
	if registry.has(key) or not recipient.has_method(method):
		return false

	registry[key] = {"recipient": weakref(recipient), "method": method}

	return true

func _invoke(handler: Dictionary, payload: Dictionary) -> float:
	var recipient: Object = handler.recipient.get_ref()

	return 0.0 if recipient == null else float(recipient.call(handler.method, payload))
