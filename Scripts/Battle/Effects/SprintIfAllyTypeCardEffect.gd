extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "status", "resolution"]
var _catalog: BattleCardCatalog
var _queries: BattleQueries
var _status: BattleStatusService
var _resolution: BattleResolution

func _init(
	catalog_service: BattleCardCatalog,
	queries_service: BattleQueries,
	status_service: BattleStatusService,
	resolution_service: BattleResolution
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service

func install() -> bool:
	return _resolution.register_trigger("unit_entered", "sprint-if-ally-type", 30, self, "_entry")

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	for effect in _catalog.matching_effects(card, "sprint-if-ally-type"):
		if _queries.other_allies(card).any(
			func(ally): return _catalog.has_type(ally, effect.unit_type)
		):
			_status.grant(card, "sprint", effect.amount, 1000000000)
