class_name HexAbilityChoices
extends RefCounted
## Shared structured choices; no UI controls or display-text parsing.
var _queries: HexBattleQueries
var _resolution: HexBattleResolution

func _init(queries: HexBattleQueries, resolution: HexBattleResolution) -> void:
	_queries = queries
	_resolution = resolution

func task(
	side: int, kind: String, op: String, source: Dictionary, extra: Dictionary = {}
) -> Dictionary:
	var result := {
		"kind": kind,
		"owner": side,
		"op": op,
		"source": source.uid,
		"visualSource": _queries.visual_card(source)
	}

	result.merge(extra, true)

	return result

func unit_options(
	side: int,
	kind: String,
	op: String,
	source: Dictionary,
	predicate: Callable = Callable(),
	extra: Dictionary = {}
) -> Array:
	var result := []

	for target in _queries.units():
		if not _queries.spell_targetable(target):
			continue

		if predicate.is_valid() and not predicate.call(target):
			continue

		var details := extra.duplicate(true)

		details.target = target.uid
		result.append(
			{"label": _queries.name_of(target), "task": task(side, kind, op, source, details)}
		)

	return result

func ask_units(
	side: int,
	kind: String,
	op: String,
	source: Dictionary,
	predicate: Callable = Callable(),
	extra: Dictionary = {},
	optional := false
) -> void:
	_resolution.ask(
		side,
		_queries.name_of(source),
		unit_options(side, kind, op, source, predicate, extra),
		optional
	)
