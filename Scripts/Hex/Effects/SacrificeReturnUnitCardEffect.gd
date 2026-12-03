extends RefCounted
const DEPENDENCIES := ["queries", "status", "resolution", "lifecycle"]
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _resolution: HexBattleResolution
var _lifecycle: HexBattleLifecycle
var _choices: HexAbilityChoices

func _init(
	queries_service: HexBattleQueries,
	status_service: HexBattleStatusService,
	resolution_service: HexBattleResolution,
	lifecycle_service: HexBattleLifecycle
) -> void:
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service
	_lifecycle = lifecycle_service
	_choices = HexAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger("active_options", "sacrifice-return-unit", 40, self, "_active")
		and _resolution.register_task(
			"effect/sacrifice-return-unit",
			self,
			"_sacrifice_and_return",
			{"source": "string", "target": "string"}
		)
	)

func _active(event: Dictionary) -> void:
	var side: int = event.owner

	for dollar in _queries.effect_sources(side, "sacrifice-return-unit"):
		for option in _choices.unit_options(side, "effect", "sacrifice-return-unit", dollar):
			option.label = "" + option.label
			event.options.append(option)

func _sacrifice_and_return(job: Dictionary) -> void:
	var source = _source(job)
	var target = _queries.unit(job.target)

	if (
		source != null
		and target != null
		and _lifecycle.sacrifice_trinket(source)
		and _status.can_affect(job.owner, target, source, true, target.owner != job.owner)
	):
		_lifecycle.return_to_hand(target)

func _source(job: Dictionary) -> Variant:
	var source = _queries.unit(job.source)

	return _queries.artifact(job.source) if source == null else source
