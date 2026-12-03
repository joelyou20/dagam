extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "status"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	status_service: HexBattleStatusService
) -> void:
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

	if target != null and _status.can_affect(job.owner, target, job.card, true, effect.amount < 0):
		_status.buff(target, effect.amount)
