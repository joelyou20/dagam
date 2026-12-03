extends RefCounted
const DEPENDENCIES := ["catalog", "queries", "status", "resolution"]
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _resolution: HexBattleResolution

func _init(
	catalog_service: HexBattleCardCatalog,
	queries_service: HexBattleQueries,
	status_service: HexBattleStatusService,
	resolution_service: HexBattleResolution
) -> void:
	_catalog = catalog_service
	_queries = queries_service
	_status = status_service
	_resolution = resolution_service

func install() -> bool:
	return _resolution.register_trigger("unit_entered", "shield-on-ally-entry", 9, self, "_entry")

func _entry(event: Dictionary) -> void:
	for ally in _queries.other_allies(event.card):
		for effect in _catalog.matching_effects(ally, "shield-on-ally-entry"):
			if effect.unit_type.is_empty() or _catalog.has_type(event.card, effect.unit_type):
				_status.shield(ally, effect.amount)
