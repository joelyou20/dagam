extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "status", "resolution"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _resolution: HexBattleResolution
var _choices: HexAbilityChoices

func _init(
	match_service: HexBattleMatchState,
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	status_service: HexBattleStatusService,
	resolution_service: HexBattleResolution
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service
	_choices = HexAbilityChoices.new(_queries, _resolution)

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
