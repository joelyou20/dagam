extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "status"]
var _match: BattleMatchState
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _status: BattleStatusService

func _init(
	match_service: BattleMatchState,
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	status_service: BattleStatusService
) -> void:
	_match = match_service
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service

func options(_side: int, _card: Dictionary, effect: CardEffect) -> Array:
	var result := []

	for target in _queries.units():
		if not _queries.spell_targetable(target):
			continue

		if not effect.unit_type.is_empty() and not _catalog.has_type(target, effect.unit_type):
			continue

		result.append({"target": target.uid, "label": _queries.name_of(target)})

	return result

func apply_spell(job: Dictionary, effect: CardEffect) -> void:
	var target = _queries.unit(job.option.target)

	if target != null and _status.can_affect(job.owner, target, job.card, true, false):
		var count: int = _match.data.get("townSpells", {}).get("count", 1)

		_status.grant(target, "stalwart", maxi(1, count) * effect.amount)
