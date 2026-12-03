extends RefCounted
const DEPENDENCIES := ["match", "catalog", "queries", "status", "resolution"]
var _match: HexBattleMatchState
var _catalog: HexBattleCardCatalog
var _queries: HexBattleQueries
var _status: HexBattleStatusService
var _resolution: HexBattleResolution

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

func install() -> bool:
	return _resolution.register_trigger("unit_entered", "shield-front-entry", 10, self, "_entry")

func _entry(event: Dictionary) -> void:
	var card: Dictionary = event.card

	if not _catalog.has_effect(card, "shield-front-entry"):
		return

	for ally in _queries.units(card.owner):
		if ally.slot < _match.data.rules.columns:
			_status.shield(ally, _catalog.amount(card, "shield-front-entry"))
