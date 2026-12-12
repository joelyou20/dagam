extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "status", "resolution", "lifecycle"]
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _status: BattleStatusService
var _resolution: BattleResolution
var _lifecycle: BattleLifecycle
var _choices: BattleAbilityChoices

func _init(
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	status_service: BattleStatusService,
	resolution_service: BattleResolution,
	lifecycle_service: BattleLifecycle
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service
	_lifecycle = lifecycle_service
	_choices = BattleAbilityChoices.new(_queries, _resolution)

func install() -> bool:
	return (
		_resolution.register_trigger(
			"attack_declared", "return-type-on-attack", 30, self, "_attack"
		)
		and _resolution.register_task(
			"effect/return-type-unit",
			self,
			"_return_unit",
			{"target": "string", "visualSource": "dictionary"}
		)
	)

func _attack(event: Dictionary) -> void:
	for equipment in _queries.gear(event.attacker):
		if _catalog.has_effect(equipment, "return-type-on-attack"):
			_choices.ask_units(
				event.attacker.owner,
				"effect",
				"return-type-unit",
				equipment,
				func(card):
					return _catalog.has_type(
						card, _catalog.effect(equipment, "return-type-on-attack").unit_type
					),
				{},
				true
			)

func _return_unit(job: Dictionary) -> void:
	var target = _queries.unit(job.target)

	if (
		target != null
		and _catalog.has_type(
			target, _catalog.effect(job.visualSource, "return-type-on-attack").unit_type
		)
		and _status.can_affect(job.owner, target, job.visualSource, true, target.owner != job.owner)
	):
		_lifecycle.return_to_hand(target)
