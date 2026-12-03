extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "status", "resolution", "lifecycle"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _resolution: HexBattleResolution
var _lifecycle: HexBattleLifecycle
var _choices: HexAbilityChoices

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	status_service: HexBattleStatusService,
	resolution_service: HexBattleResolution,
	lifecycle_service: HexBattleLifecycle
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service
	_lifecycle = lifecycle_service
	_choices = HexAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger("unit_entered", "mark-and-destroy", 40, self, "_entry")
		and _resolution.register_trigger("deaths", "mark-and-destroy", 40, self, "_deaths")
		and _resolution.register_trigger("combat_phase", "mark-and-destroy", 40, self, "_combat")
		and _resolution.register_trigger("active_options", "mark-and-destroy", 40, self, "_active")
		and _resolution.register_task(
			"effect/mark-target", self, "_mark", {"source": "string", "target": "string"}
		)
		and _resolution.register_task(
			"effect/destroy-marked", self, "_inevitable", {"source": "string", "target": "string"}
		)
	)

func _entry(event: Dictionary) -> void:
	if _catalog.has_effect(event.card, "mark-and-destroy"):
		_request_mark(event.card)

	for source in _queries.units():
		if _catalog.has_effect(source, "mark-and-destroy") and not source.get("shoreMark"):
			_request_mark(source)

func _deaths(event: Dictionary) -> void:
	for snail in _queries.units():
		if (
			_catalog.has_effect(snail, "mark-and-destroy")
			and event.units.any(func(dead): return dead.uid == snail.get("shoreMark"))
		):
			snail.erase("shoreMark")
			_request_mark(snail)

func _combat(event: Dictionary) -> void:
	for source in _queries.units(event.owner):
		var effect := _catalog.effect(source, "mark-and-destroy")

		if effect != null:
			_resolution.notify(
				"add_stack", {"unit": source, "name": effect.stack_name, "amount": 1}
			)

func _active(event: Dictionary) -> void:
	for source in _queries.units(event.owner):
		var effect := _catalog.effect(source, "mark-and-destroy")

		if effect == null or source.get("itemStacks", {}).get(effect.stack_name, 0) < effect.amount:
			continue

		var target = _queries.unit(source.get("shoreMark", ""))

		if target != null and target.owner != event.owner:
			event.options.append(
				{
					"label": _queries.name_of(source) + " · destroy marked unit",
					"task":
					_choices.task(
						event.owner, "effect", "destroy-marked", source, {"target": target.uid}
					)
				}
			)

func _request_mark(card: Dictionary) -> void:
	if card.get("shoreMarkPending", false):
		return

	var enemies := _queries.units(1 - int(card.owner)).filter(_queries.spell_targetable)

	if enemies.is_empty():
		return

	card.shoreMarkPending = true
	_choices.ask_units(
		card.owner, "effect", "mark-target", card, func(target): return target.owner != card.owner
	)

func _mark(job: Dictionary) -> void:
	var source = _source(job)
	var target = _queries.unit(job.target)

	if source != null:
		source.erase("shoreMarkPending")

		if target != null and target.owner != job.owner:
			source.shoreMark = target.uid

func _inevitable(job: Dictionary) -> void:
	var source = _source(job)
	var target = _queries.unit(job.target)

	if (
		source == null
		or (
			source.get("itemStacks", {}).get(
				_catalog.effect(source, "mark-and-destroy").stack_name, 0
			)
			< _catalog.amount(source, "mark-and-destroy")
		)
		or target == null
		or target.uid != source.get("shoreMark")
		or target.owner == job.owner
	):
		return

	source.itemStacks[_catalog.effect(source, "mark-and-destroy").stack_name] -= _catalog.amount(
		source, "mark-and-destroy"
	)

	if _status.can_affect(job.owner, target, source, true, true):
		_lifecycle.destroy(target)

func _source(job: Dictionary) -> Variant:
	var source = _queries.unit(job.source)

	return _queries.artifact(job.source) if source == null else source
