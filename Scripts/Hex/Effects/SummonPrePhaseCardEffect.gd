extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "actions", "resolution"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _actions: HexBattleActions
var _resolution: HexBattleResolution
var _choices: HexAbilityChoices

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	actions_service: HexBattleActions,
	resolution_service: HexBattleResolution
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_actions = actions_service
	_resolution = resolution_service
	_choices = HexAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger("pre_phase", "summon-pre-phase", 40, self, "_pre")
		and _resolution.register_task(
			"effect/summon", self, "_summon", {"source": "string", "slot": "slot"}
		)
	)

func _pre(event: Dictionary) -> void:
	for coop in _queries.effect_sources(event.owner, "summon-pre-phase"):
		var options := []

		for option in _actions.play_options(
			event.owner, {"id": _catalog.effect(coop, "summon-pre-phase").card_id}
		):
			options.append(
				{
					"label": option.label,
					"task":
					_choices.task(event.owner, "effect", "summon", coop, {"slot": option.slot})
				}
			)

		_resolution.ask(event.owner, "Choose an effect", options)

func _summon(job: Dictionary) -> void:
	var source = _source(job)

	if source == null or not _catalog.has_effect(source, "summon-pre-phase"):
		return

	var id := _catalog.effect(source, "summon-pre-phase").card_id

	if (
		source != null
		and _actions.play_options(job.owner, {"id": id}).any(
			func(option): return option.slot == job.slot
		)
	):
		_actions.summon(job.owner, id, job.slot)

func _source(job: Dictionary) -> Variant:
	var source = _queries.unit(job.source)

	return _queries.artifact(job.source) if source == null else source
