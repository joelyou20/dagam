extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "resolution", "lifecycle"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _resolution: HexBattleResolution
var _lifecycle: HexBattleLifecycle
var _choices: HexAbilityChoices

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	resolution_service: HexBattleResolution,
	lifecycle_service: HexBattleLifecycle
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_resolution = resolution_service
	_lifecycle = lifecycle_service
	_choices = HexAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger(
			"before_turn_draw", "accumulate-lane-buff", 40, self, "_draw_phase"
		)
		and _resolution.register_trigger(
			"active_options", "accumulate-lane-buff", 40, self, "_active"
		)
		and _resolution.register_task(
			"effect/sacrifice-lane-buff",
			self,
			"_sacrifice_and_buff",
			{"source": "string", "target": "string"}
		)
	)

func _draw_phase(event: Dictionary) -> void:
	for source in _queries.units(event.owner):
		for effect in _catalog.matching_effects(source, "accumulate-lane-buff"):
			_resolution.notify(
				"add_stack", {"unit": source, "name": effect.stack_name, "amount": effect.amount}
			)

func _active(event: Dictionary) -> void:
	if _match.data.phase not in ["pre", "post"]:
		return

	for source in _queries.units(event.owner):
		if not _catalog.has_effect(source, "accumulate-lane-buff"):
			continue

		var slot: int = (
			(int(source.slot) + int(_match.data.rules.columns)) % int(_match.data.rules.slots)
		)
		var target = _match.data.players[event.owner].board[slot]

		if target != null:
			event.options.append(
				{
					"label": _queries.name_of(source) + " · sacrifice",
					"task":
					_choices.task(
						event.owner, "effect", "sacrifice-lane-buff", source, {"target": target.uid}
					)
				}
			)

func _sacrifice_and_buff(job: Dictionary) -> void:
	var source = _source(job)
	var target = _queries.unit(job.target)

	if (
		source == null
		or not _catalog.has_effect(source, "accumulate-lane-buff")
		or target == null
		or target.owner != job.owner
		or _queries.lane(target.slot) != _queries.lane(source.slot)
	):
		return

	var amount: int = source.get("itemStacks", {}).get(
		_catalog.effect(source, "accumulate-lane-buff").stack_name, 0
	)

	_lifecycle.destroy(source)

	if _queries.unit(target.uid) != null:
		target.attackBonus = int(target.get("attackBonus", 0)) + amount

func _source(job: Dictionary) -> Variant:
	var source = _queries.unit(job.source)

	return _queries.artifact(job.source) if source == null else source
