extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "status", "resolution"]
var _match: BattleMatchState
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _status: BattleStatusService
var _resolution: BattleResolution
var _choices: BattleAbilityChoices

func _init(
	match_service: BattleMatchState,
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	status_service: BattleStatusService,
	resolution_service: BattleResolution
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service
	_choices = BattleAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger(
			"damage_resolved", "heal-combat-damage", 30, self, "_on_damage"
		)
		and _resolution.register_task(
			"effect/heal-with-source",
			self,
			"_heal",
			{"target": "string", "amount": "int", "visualSource": "dictionary"}
		)
	)

func _on_damage(event: Dictionary) -> void:
	if _match.data.winner != null:
		return

	for hit in event.events:
		if (
			hit.get("combat", false)
			and _catalog.has_effect(hit.get("source"), "heal-combat-damage")
			and hit.actual > 0
		):
			_choices.ask_units(
				hit.source.owner,
				"effect",
				"heal-with-source",
				hit.source,
				Callable(),
				{"amount": hit.actual}
			)

func _heal(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if target != null and _status.can_affect(job.owner, target, job.visualSource, true, false):
		_status.heal(target, job.amount)
